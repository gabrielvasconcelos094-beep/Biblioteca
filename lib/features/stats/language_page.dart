import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/cloth.dart';
import '../../core/languages.dart';
import '../../core/text.dart';
import '../../core/theme.dart';
import '../../core/prefs.dart';
import '../../data/app_database.dart';
import '../../data/library_store.dart';
import '../../domain/insights.dart';
import '../../domain/reading_pace.dart';
import '../../domain/snapshot.dart';
import '../../domain/stats.dart';
import '../books/book_list_page.dart';
import 'charts.dart';
import 'stats_page.dart';
import 'stats_reading.dart' show CoverStrip;

/// Tudo sobre a leitura em um idioma: o quanto já se leu, se o ritmo está
/// melhorando e o que ainda espera na estante.
class LanguagePage extends StatelessWidget {
  final String code;
  final DateTime? now;
  const LanguagePage({super.key, required this.code, this.now});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<LibraryStore>();
    final s = store.snap;
    final p = context.pal;
    final now = this.now ?? DateTime.now();
    final name = languageLabel(code), lower = name.toLowerCase();
    final color = languageColor(code, dark: p.dark);
    final m = languageStats(s, const DateRange.all()).where((x) => x.code == code).firstOrNull?.m ?? Metrics();
    final owned = [for (final b in s.books) if (b.languageCode == code && s.statusOf(b) != BookStatus.wishlist) b];
    // releitura não repete o livro
    final done = {for (final f in finishedIn(s, const DateRange.all()).reversed) if (f.book.languageCode == code) f.book.id: f.book}.values.toList();
    final reading = [for (final b in s.withStatus(BookStatus.reading)) if (b.languageCode == code) b];
    final next = [for (final b in owned) if (s.statusOf(b) == BookStatus.notStarted) b];
    final byYear = yearlyByLanguage(s);
    final years = [for (final y in byYear.keys) if ((byYear[y]![code]?.pages ?? 0) > 0 || (byYear[y]![code]?.books ?? 0) > 0) y]..sort();
    final share = originalShare(s, const DateRange.all(), language: code);
    final speeds = [
      for (final y in years)
        if (measuredSpeed(s.sessions.where((x) => x.startedAt.year == y && s.book(x.bookId)?.languageCode == code), minPages: 60) case final v?) (y, v),
    ];
    final all = measuredSpeed(s.sessions.where((x) => s.book(x.bookId)?.languageCode == code), minPages: 40);
    final sized = [for (final b in next) if (b.pageCount != null) b];
    final pages = sized.fold(0, (a, b) => a + b.pageCount!);
    final secs = sized.isEmpty ? 0 : speedFor(s, sized.first, fallback: store.pagesPerHour).secondsFor(pages);

    void list(BookFilter f, String title) =>
        Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => BookListPage(filter: f, title: title)));

    return Scaffold(
      appBar: ClothBar(title: Text(name)),
      body: ListView(padding: EdgeInsets.fromLTRB(16, 14, 16, MediaQuery.paddingOf(context).bottom + 28), children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text.rich(TextSpan(children: [
              TextSpan(text: '${done.length}', style: context.display(TextStyle(fontSize: 56, height: 1.05, fontWeight: FontWeight.w600, color: p.text))),
              TextSpan(text: done.length == 1 ? '  livro lido em $lower' : '  livros lidos em $lower', style: TextStyle(fontSize: 18, color: p.text)),
            ])),
            const SizedBox(height: 4),
            Text(
              [
                if (m.pages > 0) '${number(m.pages)} páginas${years.isEmpty ? '' : ' desde ${years.first}'}',
                if (m.seconds >= 60) '${Fmt.span(m.seconds)} no cronômetro',
                if (all != null) '${number(all)} páginas por hora',
              ].join(', '),
              style: TextStyle(fontSize: 15, height: 1.4, color: p.text),
            ),
          ]),
        ),
        if (reading.isNotEmpty) StatCard(title: 'Lendo agora', child: CoverStrip(reading, width: 64)),
        if (years.length > 1)
          StatCard(
            title: 'Páginas por ano',
            child: Bars(
              values: [for (final y in years) byYear[y]![code]!.pages.toDouble()],
              labels: [for (final y in years) years.length > 8 ? "${y % 100}".padLeft(2, '0') : '$y'],
              names: [for (final y in years) '$y'],
              color: color,
            ),
          ),
        if (speeds.length > 1)
          StatCard(
            title: 'Seu ritmo em $lower',
            says: () {
              final d = ((speeds.last.$2 / speeds.first.$2 - 1) * 100).round();
              return d.abs() < 4
                  ? 'Estável desde ${speeds.first.$1}'
                  : 'Em ${speeds.last.$1} você leu ${d.abs()}% mais ${d > 0 ? 'rápido' : 'devagar'} que em ${speeds.first.$1}';
            }(),
            child: Bars(
              values: [for (final x in speeds) x.$2],
              labels: [for (final x in speeds) '${x.$1}'],
              names: [for (final x in speeds) '${x.$1}, páginas por hora'],
              color: color,
              height: 80,
            ),
          ),
        if (next.isNotEmpty)
          StatCard(
            title: 'Para ler em $lower',
            says: '${plural(next.length, 'livro espera', 'livros esperam')} por você'
                '${pages > 0 ? ': ${number(pages)} páginas, cerca de ${Fmt.span(secs)} no seu ritmo' : ''}',
            child: CoverStrip(next, width: 64),
          ),
        if (share.original + share.translated > 0)
          StatCard(
            title: 'Original e tradução',
            says: '${share.original} ${share.original == 1 ? 'escrito' : 'escritos'} em $lower e ${share.translated} em tradução'
                '${share.unknown > 0 ? '. ${share.unknown} sem essa informação' : ''}',
            child: ShareBar(parts: [(color, share.original.toDouble()), (color.withValues(alpha: .4), share.translated.toDouble()), (p.muted.withValues(alpha: .25), share.unknown.toDouble())]),
          ),
        if (done.isNotEmpty) StatCard(title: 'Já lidos', says: 'Do mais recente ao mais antigo', child: CoverStrip(done, width: 64)),
        const SizedBox(height: 18),
        OutlinedButton.icon(
          onPressed: () => list(BookFilter(languageCode: code), name),
          icon: const Icon(Icons.menu_book_outlined),
          label: Text(switch (s.books.where((BookRow b) => b.languageCode == code).length) {
            1 => 'O livro em $lower',
            final n => 'Todos os $n livros em $lower',
          }),
        ),
        SizedBox(height: now.year > 0 ? 4 : 0),
      ]),
    );
  }
}
