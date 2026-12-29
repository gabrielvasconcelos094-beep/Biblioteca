// Testes do caso de uso "adicionar livro por ISBN" com SQLite REAL em memória
// e provedores falsos (sem rede). Camera/ML Kit NÃO são exercitados aqui.
import 'dart:convert';
import 'dart:io';

import 'package:biblioteca/data/app_database.dart';
import 'package:biblioteca/data/book_repository.dart';
import 'package:biblioteca/data/cover_store.dart';
import 'package:biblioteca/features/add_book/add_book_flow.dart';
import 'package:book_lookup/book_lookup.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:isbn_core/isbn_core.dart';

final isbn = (parseManual('9780140328721') as IsbnAccepted).isbn;

class FakeProvider implements BookMetadataProvider {
  @override
  final String id;
  ProviderResult Function(Isbn13) handler;
  int calls = 0;
  FakeProvider(this.id, this.handler);
  @override
  Future<ProviderResult> lookup(Isbn13 i) async {
    calls++;
    return handler(i);
  }

  @override
  ProviderResult parse(Isbn13 i, String body) => ProviderFound(
        id,
        BookMetadata(
          isbn13: i,
          title: 'Cached $body',
          authors: const ['Autor'],
          coverUrl: 'https://x/c.jpg',
          languageCode: 'en',
          // "sem páginas": a ficha que uma fonte deu pela metade.
          pageCount: body == 'sem páginas' ? null : 90,
        ),
        body,
      );
}

/// Fonte que dá uma lista só de nomes, como o Google.
class _Mixed implements BookMetadataProvider {
  int calls = 0;
  @override
  String get id => 'google_feed';
  @override
  Future<ProviderResult> lookup(Isbn13 i) async {
    calls++;
    return parse(i, '1984');
  }

  @override
  ProviderResult parse(Isbn13 i, String body) => ProviderFound(
      id,
      BookMetadata.from(id, i,
          title: body, authors: const ['George Orwell', 'Heloisa Jahn'], languageCode: 'pt', pageCount: 416, coverUrls: const ['https://x/c.jpg']),
      body);
}

BookMetadata fullMeta({String title = 'Fantastic Mr Fox'}) => BookMetadata(
      isbn13: isbn,
      title: title,
      authors: const ['Roald Dahl'],
      publisher: 'Puffin',
      publishedYear: 1988,
      pageCount: 96,
      languageCode: 'en',
      coverUrl: 'https://x/c.jpg',
    );

void main() {
  late AppDatabase db;
  late BookRepository repo;
  late Directory tmp;
  late FakeProvider provider;
  late AddBookFlow flow;

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    repo = BookRepository(db);
    tmp = await Directory.systemTemp.createTemp('bib_test');
    provider = FakeProvider(
      'p1',
      (i) => ProviderFound('p1', fullMeta(), 'RAW'),
    );
    final client = MockClient((_) async => http.Response('', 404));
    flow = AddBookFlow(
      repo: repo,
      orchestrator: LookupOrchestrator([provider], priority: const ['p1']),
      covers: CoverStore(tmp, client),
      languageHint: languageHintFromIsbn,
    );
  });

  tearDown(() async {
    flow.dispose();
    await db.close();
    await tmp.delete(recursive: true);
  });

  Future<AddBookState> settle(AddPhase phase) async {
    for (var i = 0; i < 100; i++) {
      if (flow.state.phase == phase && (flow.state.lookupDone || phase != AddPhase.result)) {
        return flow.state;
      }
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    fail('não chegou a $phase (está em ${flow.state.phase})');
  }

  test('NÃO grava nada sem confirmação (leitura acidental)', () async {
    await flow.start(isbn);
    await settle(AddPhase.result);
    expect(await db.select(db.books).get(), isEmpty);
  });

  test('fluxo feliz: rede → resultado → confirmar grava e cacheia payload bruto', () async {
    await flow.start(isbn);
    final s = await settle(AddPhase.result);
    expect(s.metadata?.title, 'Fantastic Mr Fox');
    final id = await flow.confirm(BookDraft(
      isbn13: isbn.value,
      title: 'Fantastic Mr Fox',
      authors: const ['Roald Dahl'],
      languageCode: 'en',
      status: MetadataStatus.complete,
    ));
    final row = (await repo.byId(id))!;
    expect(row.isbn13, isbn.value);
    expect(row.languageCode, 'en');
    expect((await repo.freshCache(isbn))['p1'], 'RAW');
  });

  test('duplicata local é detectada ANTES de qualquer consulta de rede', () async {
    await repo.insert(BookDraft(
        isbn13: isbn.value, title: 'Já tenho', status: MetadataStatus.manual));
    await flow.start(isbn);
    final s = await settle(AddPhase.duplicate);
    expect(s.existing?.title, 'Já tenho');
    expect(provider.calls, 0);
  });

  test('outro exemplar com o mesmo ISBN: só depois do aviso, e cada um com o que é seu', () async {
    final first = await repo.insert(BookDraft(
        isbn13: isbn.value, title: 'O Sr. Raposo', authors: const ['Roald Dahl'], translators: const ['Fulana'], status: MetadataStatus.manual));
    await flow.start(isbn);
    await settle(AddPhase.duplicate);
    expect(provider.calls, 0);
    await flow.addAnother();
    await settle(AddPhase.result);
    expect(flow.copyOf?.id, first);
    final id = await flow.confirm(BookDraft(
        isbn13: isbn.value, title: 'O Sr. Raposo', authors: const ['Roald Dahl'], translators: const ['Beltrano'], status: MetadataStatus.partial, userEditedFields: const {'translators'}));
    final all = await repo.allByIsbn(isbn);
    expect([for (final b in all) b.id], [first, id]);
    expect([for (final b in all) BookRepository.decodeList(b.translators).single], ['Fulana', 'Beltrano']);
    expect((await repo.findByIsbn(isbn))!.id, first, reason: 'com dois, o primeiro responde pelo código');

    // O que falta entra nos dois; o que cada um tem de seu fica.
    await repo.addPending(isbn);
    await flow.completePending(force: true);
    for (final b in await repo.allByIsbn(isbn)) {
      expect(b.pageCount, isNotNull, reason: b.title);
    }
    expect([for (final b in await repo.allByIsbn(isbn)) BookRepository.decodeList(b.translators).single], ['Fulana', 'Beltrano']);
    await flow.reset();
    expect(flow.copyOf, isNull);
  });

  test('cache completo evita a rede', () async {
    await repo.putCache(isbn, 'p1', 'XYZ');
    await flow.start(isbn);
    final s = await settle(AddPhase.result);
    expect(s.fromCache, isTrue);
    expect(s.metadata?.title, 'Cached XYZ');
    expect(provider.calls, 0);
  });

  test('cache sem as páginas: mostra o que há e pergunta de novo', () async {
    await repo.putCache(isbn, 'p1', 'sem páginas');
    provider.handler = (_) => ProviderFound('p1', fullMeta(), 'p');
    final seen = <(String?, int?)>[];
    flow.addListener(() {
      if (flow.state.phase == AddPhase.result) seen.add((flow.state.metadata?.title, flow.state.metadata?.pageCount));
    });
    await flow.start(isbn);
    await pumpEventQueue(times: 50);
    expect(seen.first, ('Cached sem páginas', null));
    expect((flow.state.metadata?.pageCount, provider.calls), (96, 1));
    // Sem internet, vale o que já se sabia.
    provider.handler = (_) => const ProviderNetworkError('p1', 'sem rede');
    await repo.putCache(isbn, 'p1', 'sem páginas');
    expect((await flow.find(isbn)).metadata?.title, 'Cached sem páginas');
  });

  test('sem rede → failed(network), ISBN preservado; salvar só com ISBN cria pending', () async {
    provider.handler = (_) => const ProviderNetworkError('p1', 'sem rede');
    await flow.start(isbn);
    final s = await settle(AddPhase.failed);
    expect(s.failure, LookupFailure.network);
    expect(s.isbn, isbn);
    expect(await db.select(db.books).get(), isEmpty, reason: 'nunca grava sozinho');

    final id = await flow.saveWithIsbnOnly(isbn);
    final row = (await repo.byId(id))!;
    expect(row.metadataStatus, 'pending');
    expect(row.isbn13, isbn.value);
    expect(row.languageCode, isNull, reason: 'idioma não é chutado sem o usuário ver');
    expect((await repo.duePending(force: true)).length, 1);
  });

  test('"não encontrado" só quando TODOS dizem não existe; 429 vira rateLimited', () async {
    provider.handler = (_) => const ProviderNotFound('p1');
    await flow.start(isbn);
    expect((await settle(AddPhase.failed)).failure, LookupFailure.notFound);

    provider.handler = (_) => const ProviderRateLimited('p1');
    await flow.start(isbn);
    expect((await settle(AddPhase.failed)).failure, LookupFailure.rateLimited);
  });

  test('preenchimento tardio completa o pendente e NÃO sobrescreve campo editado', () async {
    provider.handler = (_) => const ProviderNetworkError('p1', 'x');
    final id = await flow.saveWithIsbnOnly(isbn);
    // usuário edita o título manualmente enquanto está offline
    await (db.update(db.books)..where((b) => b.id.equals(id))).write(BooksCompanion(
      title: const Value('Meu título'),
      userEditedFields: Value(jsonEncode(['title'])),
    ));

    provider.handler = (_) => ProviderFound('p1', fullMeta(title: 'Título do provedor'), 'RAW2');
    final n = await flow.completePending(force: true);
    expect(n, 1);
    final row = (await repo.byId(id))!;
    expect(row.title, 'Meu título', reason: 'campo editado é protegido');
    expect(BookRepository.decodeList(row.authors), ['Roald Dahl']);
    expect(row.publisher, 'Puffin');
    expect(row.pageCount, 96);
    expect(row.metadataStatus, 'complete');
    expect(await repo.duePending(force: true), isEmpty);
  });

  test('quem traduziu sai da lista de autores e continua fora dela depois do cache', () async {
    final br = (parseManual('9788535914849') as IsbnAccepted).isbn;
    var asked = 0;
    // O Google de mentira: o primeiro nome é publicado lá fora, a dupla não.
    final google = MockClient((r) async {
      asked++;
      final pair = 'inauthor'.allMatches(r.url.queryParameters['q']!).length > 1;
      return http.Response.bytes(
          utf8.encode('<feed xmlns="http://www.w3.org/2005/Atom" xmlns:dc="http://purl.org/dc/terms">'
              '${[for (var i = 0; i < 8; i++) if (!pair) '<entry><id>v$i</id><dc:creator>George Orwell</dc:creator><dc:language>en</dc:language><dc:title>T$i</dc:title></entry>'].join()}</feed>'),
          200);
    });
    final source = _Mixed();
    final f = AddBookFlow(
      repo: repo,
      orchestrator: LookupOrchestrator([source], roles: AuthorRoles(google)),
      covers: CoverStore(tmp, MockClient((_) async => http.Response('', 404))),
    );
    addTearDown(f.dispose);
    final first = (await f.find(br)).metadata!;
    expect(first.authors, ['George Orwell']);
    expect(first.translators, ['Heloisa Jahn']);
    expect(asked, 2);

    final again = (await f.find(br)).metadata!;
    expect((source.calls, asked), (1, 2), reason: 'veio tudo do cache');
    expect(again.authors, ['George Orwell']);
    expect(again.translators, ['Heloisa Jahn']);

    await f.start(br);
    for (var i = 0; i < 50 && !f.state.lookupDone; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    expect(f.state.metadata!.authors, ['George Orwell']);
    expect(f.state.sources.keys, isNot(contains(AuthorRoles.providerId)), reason: 'não é uma fonte para mostrar');
  });

  test('salvo antes de saber quem traduziu: o nome sai dos autores quando a resposta chega', () async {
    Future<BookRow> late({Set<String> edited = const {}}) async {
      final id = await repo.insert(BookDraft(
          isbn13: null, title: '1984', authors: const ['George Orwell', 'Heloisa Jahn'], userEditedFields: edited, status: MetadataStatus.partial));
      await repo.applyLateMetadata((await repo.byId(id))!,
          BookMetadata.from('google_feed', isbn, title: '1984', authors: const ['George Orwell'], translators: const ['Heloisa Jahn']));
      return (await repo.byId(id))!;
    }

    final row = await late();
    expect(BookRepository.decodeList(row.authors), ['George Orwell']);
    expect(BookRepository.decodeList(row.translators), ['Heloisa Jahn']);
    // A lista que a pessoa escreveu fica como ela deixou.
    expect(BookRepository.decodeList((await late(edited: {'authors'})).authors), ['George Orwell', 'Heloisa Jahn']);
  });

  test('pendente sem resposta continua pendente (backoff), não some', () async {
    provider.handler = (_) => const ProviderNetworkError('p1', 'x');
    await flow.saveWithIsbnOnly(isbn);
    expect(await flow.completePending(force: true), 0);
    final due = await repo.duePending(force: true);
    expect(due.single.attempts, 1);
    expect(due.single.nextTryAt.isAfter(DateTime.now()), isTrue);
  });
}
