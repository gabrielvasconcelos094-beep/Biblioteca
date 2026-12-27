import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/prefs.dart';
import '../../core/theme.dart';
import '../../core/undo.dart';
import '../../core/widgets.dart';
import '../../data/app_database.dart';
import '../../data/library_store.dart';
import '../../domain/goals.dart';
import '../../domain/medals.dart';
import '../../domain/possession.dart';
import '../../domain/stats.dart';
import '../../domain/snapshot.dart';
import '../achievements/medals_page.dart' show NewMedals;
import '../goals/goals_page.dart' show maybeCelebrateYearGoal;
import '../stats/ratings_page.dart' show RereadChoice;
import 'book_sections.dart' show askReadDates;
import 'finish_date.dart';
import 'finish_party.dart';
import 'possession_chips.dart';
import 'reading_card_page.dart';

export 'finish_date.dart' show FinishDate;

/// Pergunta quando um livro foi lido, com a precisão que a pessoa tiver.
Future<FinishDate?> askFinishDate(BuildContext context, {bool many = false}) => showSheet<FinishDate>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 6),
            child: Text(many ? 'Quando você terminou estes livros?' : 'Quando você terminou este livro?',
                style: ctx.display(TextStyle(fontSize: 19, fontWeight: FontWeight.w600, color: ctx.pal.text))),
          ),
          for (final d in DatePrecision.values)
            ListTile(
              leading: Icon(d.icon),
              title: Text(d.label),
              subtitle: d == DatePrecision.today ? null : Text(d.hint),
              onTap: () async {
                final r = await pickPrecision(ctx, d);
                if (r != null && ctx.mounted) Navigator.pop(ctx, r);
              },
            ),
          const SizedBox(height: 8),
        ]),
      ),
    );

/// "Já li" num livro sem leitura em andamento: pergunta quando.
Future<void> markAsRead(BuildContext context, int bookId) async {
  final store = context.read<LibraryStore>();
  final messenger = ScaffoldMessenger.of(context);
  final page = Navigator.of(context).context;
  final d = await askFinishDate(context);
  if (d == null) return;
  final undo = await store.undoable(bookId, () => store.addPastRead(bookId, finishedAt: d.date, yearOnly: d.yearOnly, startedAt: d.start));
  await store.reload();
  undoSnack(messenger, 'Marcado como lido.', undo);
  if (page.mounted) await maybeCelebrateYearGoal(page, year: d.date?.year);
}

/// Conclui a leitura em andamento e se despede do livro: o último ponto do Gostômetro
/// (se o caminho já estava começado), a festa, a nota com a resenha e a imagem para
/// mandar. Tudo se pode pular e fazer depois.
/// [percent], [comment] e [mood]: o que foi registrado no diário ao chegar ao fim. [total]:
/// o número de páginas, se a pessoa acabou de informar. [liked]: o Gostômetro do fim já
/// foi dado (na sessão que acaba de ser guardada).
Future<void> finishBook(BuildContext context, int bookId, {DateTime? when, int? percent, String? comment, String? quote, int? mood, int? total, bool liked = false}) async {
  // Terminado o livro, o cartão de onde se tocou some da tela: a despedida e a
  // festa da meta abrem sobre o navegador, que fica.
  final page = Navigator.of(context).context;
  final store = context.read<LibraryStore>();
  final messenger = ScaffoldMessenger.of(context);
  if (mood == null && !liked && needsLastLiking(store, bookId)) {
    mood = await askLastLiking(page, bookId);
    if (!page.mounted) return;
  }
  final had = medalStates(store.snap);
  final undo = await store.undoable(bookId, () async {
    if (total != null) await store.updateBook(bookId, BooksCompanion(pageCount: Value(total)), edited: {'pageCount'});
    await store.finishWith(bookId, now: when, percent: percent, comment: comment, quote: quote, mood: mood);
  });
  await store.reload();
  if (!page.mounted || !store.congrats) {
    undoSnack(messenger, 'Livro concluído.', undo);
    return;
  }
  final s = store.snap, book = s.book(bookId), read = s.latestRead(bookId);
  if (book == null || read == null) return;
  final now = DateTime.now();
  await showFinishParty(page, book, finishFacts(s, book, read, now: now, goal: store.yearGoal((read.finishedAt ?? now).year, now: now)?.books));
  if (!page.mounted) return;
  final undone = await showSheet<bool>(
    context: page,
    builder: (_) => FinishSheet(bookId: bookId, undo: undo, medals: newMedals(had, medalStates(store.snap))),
  );
  // Quem fechou a folha sem guardar não quer a imagem agora; ela fica na ficha do livro.
  if (undone == false && page.mounted) await openReadingCard(page, bookId, readId: read.id, fresh: true);
  // A data pode ter sido mudada na folha.
  if (undone != true && page.mounted) await maybeCelebrateYearGoal(page, year: store.snap.latestRead(bookId)?.finishedAt?.year);
}

/// Resumo da leitura em frases: duração, tempo e lugar no ano.
List<String> finishFacts(Snapshot s, BookRow b, ReadRow r, {required DateTime now, int? goal}) {
  final end = r.finishedAt ?? now;
  // O início que a pessoa disse manda; sem ele, o primeiro registro.
  final known = startKnown(r)
      ? [r.startedAt]
      : ([
          for (final x in s.sessionsOf(b.id))
            if (x.readId == r.id) x.startedAt,
          for (final x in s.marksOf(b.id))
            if (x.readId == r.id && !x.undated) x.at,
        ]..sort());
  final days = known.isEmpty || r.yearOnly ? 0 : daysBetween(known.first, end) + 1;
  final secs = s.sessionsOf(b.id).where((x) => x.readId == r.id).fold<int>(0, (a, x) => a + x.seconds);
  final nth = s.reads
      .where((x) => x.status == 'done' && x.finishedAt?.year == end.year && !x.finishedAt!.isAfter(end))
      .length;
  final span = days == 1 ? 'Lido em um dia' : (days > 1 ? 'Lido em $days dias' : 'Leitura concluída');
  final missing = goal == null ? null : goal - booksDoneInYear(s, end.year);
  return [
    secs >= 60 ? '$span, com ${Fmt.duration(secs)} no cronômetro.' : '$span.',
    nth <= 1 ? 'É o primeiro livro de ${end.year}.' : 'É o $nthº livro de ${end.year}.',
    if (missing != null && missing > 0)
      missing == 1 ? 'Falta um para a sua meta.' : 'Faltam $missing para a sua meta.',
  ];
}

/// O próximo da lista da meta: o primeiro ainda por ler, tirando o que acaba de
/// terminar. Lista sem ordem não tem próximo.
BookRow? nextInList(Snapshot s, YearGoal? goal, {required int after}) {
  if (goal == null || goal.free) return null;
  bool waiting(BookRow b) => const {BookStatus.notStarted, BookStatus.wishlist}.contains(s.statusOf(b));
  return [for (final id in goal.bookIds) if (id != after) ?s.book(id)].where(waiting).firstOrNull;
}

class FinishSheet extends StatefulWidget {
  final int bookId;
  final Undo undo;

  /// As que esta leitura acaba de dar.
  final List<MedalState> medals;
  const FinishSheet({super.key, required this.bookId, required this.undo, this.medals = const []});
  @override
  State<FinishSheet> createState() => _FinishSheetState();
}

class _FinishSheetState extends State<FinishSheet> {
  final _note = TextEditingController();

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _changeDate(ReadRow r) async {
    final store = context.read<LibraryStore>();
    final d = await askReadDates(context, r);
    if (d != null) await store.updateReadDates(r.id, d.$1, d.$2.date, yearOnly: d.$2.yearOnly);
  }

  Future<void> _done() async {
    final store = context.read<LibraryStore>();
    final t = _note.text.trim();
    if (t.isNotEmpty) await store.addNote(widget.bookId, t, kind: 'review');
    if (mounted) Navigator.pop(context, false);
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<LibraryStore>();
    final s = store.snap;
    final p = context.pal;
    final b = s.book(widget.bookId);
    final r = s.latestRead(widget.bookId);
    if (b == null || r == null) return const SizedBox.shrink();
    final now = DateTime.now();
    final goal = store.yearGoal((r.finishedAt ?? now).year, now: now);
    final facts = finishFacts(s, b, r, now: now, goal: goal?.books);
    final next = nextInList(s, store.yearGoal(now.year, now: now), after: widget.bookId);
    return Padding(
      padding: EdgeInsets.fromLTRB(24, 24, 24, MediaQuery.viewInsetsOf(context).bottom + 20),
      child: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            CoverImage(b, width: 62, radius: 6),
            const SizedBox(width: 16),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('O que você achou?', style: context.display(TextStyle(fontSize: 22, fontWeight: FontWeight.w600, color: p.text, height: 1.2))),
                Text(b.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(color: p.text, fontSize: 15.5, height: 1.35)),
                const SizedBox(height: 4),
                Text(facts.join(' '), style: TextStyle(color: p.muted, height: 1.4)),
              ]),
            ),
          ]),
          const SizedBox(height: 20),
          // A nota desta leitura; a de antes continua na leitura de antes.
          Center(child: StarRating(value: r.rating, size: 44, onChanged: (v) => store.setReadRating(r.id, v))),
          const SizedBox(height: 16),
          TextField(
            controller: _note,
            minLines: 2,
            maxLines: 5,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
                labelText: 'Sua resenha, se quiser', helperText: 'Fica na ficha do livro. Dá para escrever depois.', alignLabelWithHint: true),
          ),
          const SizedBox(height: 10),
          RereadChoice(b.id, alignment: WrapAlignment.center),
          if (asksMedium(b, r)) ...[
            const SizedBox(height: 8),
            Text('Você leu em qual?', textAlign: TextAlign.center, style: TextStyle(color: p.muted)),
            const SizedBox(height: 4),
            MediumChoice(b, r, alignment: WrapAlignment.center),
          ],
          if (widget.medals.isNotEmpty) ...[const SizedBox(height: 14), NewMedals(widget.medals)],
          const SizedBox(height: 6),
          Row(children: [
            Expanded(
              child: Text(r.finishedAt == null ? 'Sem data de término' : 'Terminado em ${Fmt.of(store).finished(r.finishedAt!, yearOnly: r.yearOnly)}', style: TextStyle(color: p.muted)),
            ),
            TextButton(onPressed: () => _changeDate(r), child: const Text('Mudar datas')),
          ]),
          if (next != null)
            Padding(
              padding: const EdgeInsets.only(top: 4, bottom: 6),
              child: SoftCard(
                padding: const EdgeInsets.all(10),
                color: p.sunken,
                child: Row(children: [
                  CoverImage(next, width: 36),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('O próximo da lista', style: TextStyle(color: p.muted, fontSize: 13)),
                      Text(next.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: p.text, fontWeight: FontWeight.w600)),
                    ]),
                  ),
                  TextButton(
                    onPressed: () async {
                      await store.setStatus(next.id, BookStatus.reading);
                      await _done();
                    },
                    child: const Text('Começar'),
                  ),
                ]),
              ),
            ),
          const SizedBox(height: 8),
          FilledButton(onPressed: _done, child: const Text('Guardar')),
          TextButton(
            onPressed: () async {
              await widget.undo();
              if (context.mounted) Navigator.pop(context, true);
            },
            child: const Text('Ainda não terminei'),
          ),
        ]),
      ),
    );
  }
}
