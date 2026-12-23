// Cadeia real de provedores (Google + BrasilAPI + Open Library) com HTTP simulado:
// reproduz o que o usuário viu no aparelho (Google 429) e prova que um provedor
// que responde salva a consulta, e que o limite só aparece quando NINGUÉM achou.
// Fixtures escritas à mão; não são capturas ao vivo.
import 'package:book_lookup/book_lookup.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:isbn_core/isbn_core.dart';
import 'package:test/test.dart';

import 'brasil_api_test.dart' as ba show body;

final isbn = (parseManual('9786559211319') as IsbnAccepted).isbn;

LookupOrchestrator chain({required http.Response Function(Uri) onBrasil, required http.Response Function(Uri) onOl}) {
  http.Client c(http.Response Function(Uri) f) => MockClient((r) async => f(r.url));
  return LookupOrchestrator(
    [
      GoogleBooksProvider(c((_) => http.Response('{}', 429)), apiKey: 'K', retryDelay: Duration.zero),
      BrasilApiProvider(c(onBrasil)),
      OpenLibraryProvider(c(onOl)),
    ],
    priority: const ['google_books', 'brasil_api', 'open_library'],
  );
}

void main() {
  test('Google 429 (2x) + BrasilAPI acha → encontrado, sem "limite de uso"', () async {
    final snaps = await chain(
      onBrasil: (_) => http.Response(ba.body, 200),
      onOl: (_) => http.Response('{}', 200),
    ).lookup(isbn).toList();
    final last = snaps.last;
    expect(last.done, isTrue);
    expect(last.metadata?.title, 'Um livro de teste');
    expect(last.status, isNot(LookupStatus.failedRateLimited));
    expect(last.status, anyOf(LookupStatus.complete, LookupStatus.partial));
  });

  test('Google 429 + BrasilAPI não achou + Open Library acha → encontrado', () async {
    final ol = '{"ISBN:9786559211319":{"details":{"title":"Do Open Library","authors":[{"name":"A"}],'
        '"isbn_13":["9786559211319"]},"thumbnail_url":"https://covers.openlibrary.org/b/id/1-S.jpg"}}';
    final snaps = await chain(
      onBrasil: (_) => http.Response('{}', 404),
      onOl: (_) => http.Response(ol, 200),
    ).lookup(isbn).toList();
    expect(snaps.last.metadata?.title, 'Do Open Library');
  });

  test('Google 429 + os outros "não existe" → failedRateLimited (UI oferece salvar só com ISBN)', () async {
    final snaps = await chain(
      onBrasil: (_) => http.Response('{}', 404),
      onOl: (_) => http.Response('{}', 200),
    ).lookup(isbn).toList();
    expect(snaps.last.metadata, isNull);
    expect(snaps.last.status, LookupStatus.failedRateLimited);
  });

  test('provedores rodam em paralelo: o retry do Google não atrasa a BrasilAPI', () async {
    final sw = Stopwatch()..start();
    final orch = LookupOrchestrator([
      GoogleBooksProvider(MockClient((_) async => http.Response('{}', 429)), apiKey: 'K', retryDelay: const Duration(seconds: 2)),
      BrasilApiProvider(MockClient((_) async => http.Response(ba.body, 200))),
    ]);
    final first = await orch.lookup(isbn).first;
    expect(first.metadata?.title, 'Um livro de teste');
    expect(sw.elapsedMilliseconds, lessThan(1000));
  });
}
