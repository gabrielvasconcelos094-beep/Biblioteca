import 'dart:math';

import '../data/app_database.dart';
import 'days.dart';
import 'snapshot.dart';

/// Dias até a próxima volta, por degrau. Lembrou: sobe um degrau e o intervalo
/// cresce. Esqueceu: volta amanhã e recomeça mais perto do início.
const kReviewSteps = [1, 3, 7, 16, 35, 80, 180];

/// Degrau de uma nota que a pessoa tirou da revisão.
const kNeverReview = -1;

/// Quantas notas cabem numa sessão antes de cansar.
const kReviewBatch = 20;

/// O que há para rever hoje.
class ReviewPlan {
  /// Já vistas antes, com a volta vencida (a mais atrasada primeiro).
  final List<NoteRow> due;

  /// Nunca vistas, no limite de novidades por dia (favoritas e recentes antes).
  final List<NoteRow> fresh;

  /// Nunca vistas que ficam para os próximos dias.
  final int waiting;

  /// Próximo dia com alguma nota, quando hoje não há nada.
  final DateTime? next;
  final int nextCount;
  const ReviewPlan({required this.due, required this.fresh, required this.waiting, required this.next, required this.nextCount});

  List<NoteRow> get today => [...due, ...fresh].take(kReviewBatch).toList();
  int get count => due.length + fresh.length;
}

bool inReview(NoteRow n, {bool likedOnly = false}) => n.reviewLevel != kNeverReview && (!likedOnly || n.liked);

ReviewPlan reviewPlan(Snapshot s, DateTime now, {int newPerDay = 5, bool likedOnly = false}) {
  final today = dayOf(now);
  final due = <NoteRow>[], fresh = <NoteRow>[], later = <DateTime, int>{};
  var startedToday = 0;
  for (final n in s.notes) {
    if (!inReview(n, likedOnly: likedOnly)) continue;
    if (n.reviewedAt == null) {
      fresh.add(n);
      continue;
    }
    if (n.reviewLevel == 1 && dayOf(n.reviewedAt!) == today) startedToday++;
    final next = dayOf(n.nextReviewAt ?? now);
    next.isAfter(today) ? later[next] = (later[next] ?? 0) + 1 : due.add(n);
  }
  due.sort((a, b) => (a.nextReviewAt ?? now).compareTo(b.nextReviewAt ?? now));
  fresh.sort((a, b) => a.liked != b.liked ? (a.liked ? -1 : 1) : b.createdAt.compareTo(a.createdAt));
  final room = max(0, newPerDay - startedToday);
  final waiting = max(0, fresh.length - room);
  if (waiting > 0 && newPerDay > 0) {
    final tomorrow = addDays(today, 1);
    later[tomorrow] = (later[tomorrow] ?? 0) + min(waiting, newPerDay);
  }
  final next = later.isEmpty ? null : later.keys.reduce((a, b) => a.isBefore(b) ? a : b);
  return ReviewPlan(due: due, fresh: fresh.take(room).toList(), waiting: waiting, next: next, nextCount: later[next] ?? 0);
}

/// Degrau e data da próxima volta depois da resposta.
({int level, DateTime next}) grade(NoteRow n, {required bool remembered, required DateTime now}) {
  final level = remembered ? min(max(n.reviewLevel, 0) + 1, kReviewSteps.length) : max(1, n.reviewLevel ~/ 2);
  return (level: level, next: addDays(dayOf(now), remembered ? kReviewSteps[level - 1] : 1));
}

/// Dias até a volta se a resposta for "lembrei" (para mostrar no botão).
int daysIfRemembered(NoteRow n) => kReviewSteps[min(max(n.reviewLevel, 0), kReviewSteps.length - 1)];

// ── perguntas ─────────────────────────────────────────────────────────────

/// Uma pergunta guarda a resposta depois de uma linha em branco.
({String question, String answer}) splitQuestion(String body) {
  final m = RegExp(r'\n\s*\n').firstMatch(body);
  return m == null
      ? (question: body.trim(), answer: '')
      : (question: body.substring(0, m.start).trim(), answer: body.substring(m.end).trim());
}

String joinQuestion(String question, String answer) =>
    answer.trim().isEmpty ? question.trim() : '${question.trim().replaceAll(RegExp(r'\n\s*\n'), '\n')}\n\n${answer.trim()}';

// ── lacunas ───────────────────────────────────────────────────────────────

/// Um pedaço do trecho: texto que aparece ou uma palavra escondida.
class ClozeBit {
  final String text;
  final bool hidden;
  const ClozeBit(this.text, {this.hidden = false});
}

/// Parte das palavras que some em cada degrau. No primeiro contato, nenhuma.
const _share = [0.0, .16, .26, .4, .6, .8, 1.0, 1.0];

/// O trecho com lacunas: quanto mais alto o degrau, mais palavras somem. Só
/// somem palavras que carregam sentido; a escolha é sempre a mesma no degrau.
List<ClozeBit> cloze(String text, {required int level, required int seed}) {
  final word = RegExp(r"[\p{L}][\p{L}\p{M}'’-]*", unicode: true);
  final words = word.allMatches(text).toList();
  final heavy = [
    for (var i = 0; i < words.length; i++)
      if (words[i][0]!.length >= 4 && !_light.contains(words[i][0]!.toLowerCase())) i,
  ];
  final share = _share[level.clamp(0, _share.length - 1)];
  final n = share == 0 ? 0 : max(heavy.isEmpty ? 0 : 1, (heavy.length * share).round());
  // Embaralhar uma vez por nota e crescer pela mesma ordem: o que já estava
  // escondido continua escondido no degrau seguinte.
  final hidden = ([...heavy]..shuffle(Random(seed))).take(n).toSet();
  final out = <ClozeBit>[];
  var at = 0;
  for (var i = 0; i < words.length; i++) {
    if (!hidden.contains(i)) continue;
    if (words[i].start > at) out.add(ClozeBit(text.substring(at, words[i].start)));
    out.add(ClozeBit(words[i][0]!, hidden: true));
    at = words[i].end;
  }
  if (at < text.length) out.add(ClozeBit(text.substring(at)));
  return out;
}

/// Palavras de ligação em português, inglês, francês, alemão e espanhol.
const _light = {
  'para', 'pelo', 'pela', 'pelos', 'pelas', 'como', 'mais', 'esse', 'essa', 'este', 'esta', 'isso', 'isto', 'aquele', 'aquela', //
  'aquilo', 'quando', 'porque', 'onde', 'todo', 'toda', 'cada', 'entre', 'sobre', 'depois', 'antes', 'ainda', 'também', 'muito', 'muita',
  'quem', 'qual', 'está', 'estava', 'eram', 'foram', 'seja', 'dele', 'dela', 'deles', 'delas', 'nele', 'nela', 'numa', 'seus', 'suas', 'mesmo', 'mesma',
  'that', 'this', 'with', 'from', 'have', 'been', 'were', 'they', 'them', 'then', 'than', 'when', 'what', 'which', 'would', 'could', 'should', 'there',
  'their', 'your', 'into', 'some', 'such', 'only', 'also', 'will', 'more',
  'dans', 'avec', 'pour', 'nous', 'vous', 'elle', 'elles', 'cette', 'plus', 'leur', 'leurs', 'sont', 'était', 'être', 'avoir', 'tout', 'tous', 'comme',
  'nicht', 'eine', 'einen', 'einem', 'einer', 'eines', 'oder', 'aber', 'auch', 'sich', 'sind', 'wird', 'wenn', 'dass', 'diese', 'dieser', 'dieses', 'ihre', 'ihrer',
  'nach', 'noch', 'über', 'durch', 'habe', 'hatte', 'waren', 'werden', 'kann',
  'pero', 'cuando', 'donde', 'desde', 'hasta', 'estaba', 'había', 'ella', 'ellos',
};

/// A nota que representa o dia, sempre a mesma até a meia-noite. Prefere as
/// favoritas e trechos que cabem numa olhada.
NoteRow? noteOfTheDay(Snapshot s, DateTime now) {
  bool short(NoteRow n) => n.body.trim().length >= 20 && n.body.trim().length <= 320;
  final quotes = [for (final n in s.notes) if (n.kind == 'quote' && short(n)) n]..sort((a, b) => a.id.compareTo(b.id));
  if (quotes.isEmpty) return null;
  final pool = [...quotes, for (final n in quotes) if (n.liked) ...[n, n]];
  final day = DateTime.utc(now.year, now.month, now.day).millisecondsSinceEpoch ~/ Duration.millisecondsPerDay;
  return pool[Random(day * 7919).nextInt(pool.length)];
}
