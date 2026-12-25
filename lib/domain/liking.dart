import '../data/app_database.dart';
import 'snapshot.dart';

/// O Gostômetro: o quanto se está gostando do livro num momento da leitura. É uma
/// anotação do próprio registro do diário, sempre opcional; não é a nota do livro.
enum Liking {
  hating('😖', 'Detestando'),
  notLiking('🙁', 'Não estou gostando'),
  neutral('😐', 'Neutro'),
  liking('🙂', 'Estou gostando'),
  loving('😍', 'Estou adorando');

  final String emoji, label;
  const Liking(this.emoji, this.label);

  /// Como é guardado: de 1 a 5.
  int get level => index + 1;
  static Liking? of(int? level) => level == null || level < 1 || level > 5 ? null : values[level - 1];
}

/// Uma indicação do Gostômetro, no ponto do livro em que foi dada.
class LikingPoint {
  /// Que parte do livro estava lida, de 0 a 1.
  final double x;
  final Liking liking;
  final int page;
  final int? percent;
  final DateTime at;
  final String? comment;
  const LikingPoint({required this.x, required this.liking, required this.page, required this.percent, required this.at, this.comment});

  String get place => percent != null ? '$percent%' : 'página $page';
}

/// O caminho de uma leitura, do começo do livro para o fim.
class LikingCurve {
  final ReadRow read;
  final List<LikingPoint> points;

  /// O eixo vai em porcentagem (a pessoa registra assim, ou não se sabe quantas
  /// páginas há); senão, em páginas, até [pages].
  final bool inPercent;
  final int pages;
  const LikingCurve(this.read, this.points, {required this.inPercent, required this.pages});

  /// Um ponto só não faz caminho.
  bool get draws => points.length > 1;

  /// A oscilação em palavras; é também o que se ouve no lugar do desenho.
  String get story {
    final a = points.first.liking, b = points.last.liking;
    final low = points.reduce((m, x) => x.liking.level < m.liking.level ? x : m);
    final high = points.reduce((m, x) => x.liking.level > m.liking.level ? x : m);
    String q(Liking l) => '“${l.label}”';
    final done = read.status == 'done' || read.status == 'gaveUp';
    if (low.liking == high.liking) return '${done ? 'Do começo ao fim' : 'Até aqui, sempre'} em ${q(a)}.';
    final way = a == b ? 'Começou e ${done ? 'terminou' : 'segue'} em ${q(a)}' : 'Começou em ${q(a)} e ${done ? 'terminou' : 'agora está'} em ${q(b)}';
    final turn = low.liking.level < a.level && low.liking.level < b.level
        ? ', depois de cair a ${q(low.liking)} ${_at(low)}'
        : high.liking.level > a.level && high.liking.level > b.level
        ? ', depois de chegar a ${q(high.liking)} ${_at(high)}'
        : '';
    return '$way$turn.';
  }

  /// Na medida do eixo, mesmo que aquele registro tenha sido feito na outra.
  String _at(LikingPoint p) => inPercent ? 'em ${(p.x * 100).round()}%' : 'na página ${(p.x * pages).round()}';
}

/// As indicações de uma leitura. Mais de uma no mesmo ponto do livro: vale a última.
LikingCurve likingCurve(Snapshot s, BookRow b, ReadRow r) {
  final raw = <({int page, int? percent, Liking liking, DateTime at, String? comment})>[
    for (final x in s.sessionsOf(b.id))
      if (x.readId == r.id)
        if (Liking.of(x.mood) case final m?)
          (page: x.endPage, percent: x.percent, liking: m, at: x.startedAt.add(Duration(seconds: x.seconds)), comment: x.comment),
    for (final x in s.marksOf(b.id))
      if (x.readId == r.id)
        if (Liking.of(x.mood) case final m?) (page: x.toPage, percent: x.percent, liking: m, at: x.at, comment: x.comment),
  ]..sort((a, b) => a.at.compareTo(b.at));
  final total = (b.pageCount ?? 0) > 0 ? b.pageCount! : null;
  final inPercent = raw.isNotEmpty && (raw.last.percent != null || (total == null && raw.any((x) => x.percent != null)));
  // Sem o número de páginas, o livro vai até onde se chegou.
  final top = total ?? raw.fold<int>(r.currentPage, (m, x) => x.page > m ? x.page : m);
  final by = <double, LikingPoint>{};
  for (final x in raw) {
    // Página e porcentagem só se comparam sabendo o tamanho do livro.
    if (total == null && inPercent && x.percent == null) continue;
    final at = x.percent != null ? x.percent! / 100 : (top <= 0 ? 0.0 : x.page / top);
    final p = at.clamp(0.0, 1.0);
    by[p] = LikingPoint(x: p, liking: x.liking, page: x.page, percent: x.percent, at: x.at, comment: x.comment);
  }
  final points = by.values.toList()..sort((a, b) => a.x.compareTo(b.x));
  return LikingCurve(r, points, inPercent: inPercent, pages: top);
}

/// Os caminhos que dá para desenhar, um por leitura do livro.
List<LikingCurve> likingCurves(Snapshot s, BookRow b) => [
      for (final r in s.readsOf(b.id))
        if (likingCurve(s, b, r) case final c when c.draws) c,
    ];
