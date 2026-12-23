// Confere as fontes AO VIVO, com o mesmo código do app:
//   dart run tool/live_check.dart [ISBN …]            o que cada fonte respondeu e a ficha final
//   dart run tool/live_check.dart --busca "1984 orwell" [idioma]   a busca pelo nome
// Com a variável GOOGLE_BOOKS_KEY, inclui a API do Google. Precisa de internet;
// não é teste.
import 'dart:io';

import 'package:book_lookup/book_lookup.dart';
import 'package:http/http.dart' as http;
import 'package:isbn_core/isbn_core.dart';

const _samples = ['9788535914849', '9788545702870', '9783518366752', '9782070360024', '9780140328721'];

String _short(String? s, [int n = 60]) => s == null ? '-' : (s.length <= n ? s : '${s.substring(0, n)}…');

String _card(BookMetadata m) => [
      '"${m.title}"${m.subtitle == null ? '' : ' : ${_short(m.subtitle)}'}',
      'autores: ${m.authors.join('; ')}${m.translators.isEmpty ? '' : ' | tradução: ${m.translators.join('; ')}'}',
      'editora: ${m.publisher ?? '-'}, ${m.publishedYear ?? '-'}, ${m.pageCount ?? '-'} p., ${m.languageCode ?? '-'}'
          '${m.originalLanguage == null ? '' : ' (original ${m.originalLanguage})'}, ${m.format ?? 'formato -'}'
          '${m.seriesName == null ? '' : ', série ${m.seriesName} ${m.seriesIndex ?? ''}'}',
      'capas: ${m.allCoverUrls.length}, sinopse: ${_short(m.description)}',
    ].map((l) => '      $l').join('\n');

Future<void> _search(http.Client client, GoogleBooksProvider google, String text, String? only) async {
  final t = Stopwatch()..start();
  await for (final s in BookSearch(client, google: google).watch(text, only: only)) {
    if (!s.done) {
      stdout.writeln('   ${t.elapsedMilliseconds} ms: ${s.results.length} resultados, responderam ${s.answered.join(', ')}');
      continue;
    }
    stdout.writeln('== $text${only == null ? '' : ' [$only]'}: ${s.results.length} em ${t.elapsedMilliseconds} ms; falhas ${s.failures}');
    for (final r in s.results.take(12)) {
      stdout.writeln('   ${r.languageCode ?? '--'} ${r.year ?? '----'} ${r.isbn?.value ?? 'sem ISBN     '} ${r.coverUrls.isEmpty ? '  ' : 'C '}'
          '${_short(r.title, 46)}${r.subtitle == null ? '' : ' : ${_short(r.subtitle, 24)}'} | ${_short(r.authors.join(', '), 50)}');
    }
  }
}

Future<void> main(List<String> args) async {
  final client = http.Client();
  final google = GoogleBooksProvider(client, apiKey: Platform.environment['GOOGLE_BOOKS_KEY']);
  if (args.firstOrNull == '--busca') {
    await _search(client, google, args[1], args.elementAtOrNull(2));
    return client.close();
  }
  final roles = AuthorRoles(client);
  final all = <BookMetadataProvider>[
    if (google.hasKey) google,
    GoogleFeedProvider(client),
    OpenLibraryProvider(client),
    BrasilApiProvider(client),
    DnbProvider(client),
    BnfProvider(client),
    K10plusProvider(client),
  ];
  for (final raw in args.isEmpty ? _samples : args) {
    final parsed = parseManual(raw);
    if (parsed is! IsbnAccepted) {
      stdout.writeln('$raw não é um ISBN');
      continue;
    }
    final isbn = parsed.isbn;
    stdout.writeln('\n== ${isbn.value} (${isbnRegion(isbn).label})');
    final found = <ProviderFound>[];
    await Future.wait([
      for (final p in all)
        () async {
          final t = Stopwatch()..start();
          final r = await p.lookup(isbn).timeout(const Duration(seconds: 20), onTimeout: () => ProviderNetworkError(p.id, 'tempo esgotado'));
          final say = switch (r) {
            ProviderFound(:final metadata) => 'ACHOU\n${_card(metadata)}',
            _ => '$r',
          };
          if (r is ProviderFound) found.add(r);
          stdout.writeln('   ${p.id} (${t.elapsedMilliseconds} ms): $say');
        }(),
    ]);
    final priority = planByIsbnGroup(isbn, googleKey: google.hasKey).priority;
    var m = mergeMetadata(isbn, found, priority: priority);
    final t = Stopwatch()..start();
    final split = m == null ? null : await roles.ask(m)?.catchError((_) => null);
    if (split != null) {
      stdout.writeln('   ${split.providerId} (${t.elapsedMilliseconds} ms): ${split.metadata.translators.join('; ')} não assinam fora daqui');
      m = mergeMetadata(isbn, [...found, split], priority: priority);
    }
    stdout.writeln('   FICHA:\n${m == null ? '      nenhuma fonte achou' : _card(m)}');
  }
  client.close();
}
