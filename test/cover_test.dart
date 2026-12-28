// Capas: validação real da imagem, várias fontes com ordem de preferência,
// prévia = arquivo gravado, busca tardia, capa manual e busca em lote.
// Rede sempre falsa (MockClient).
import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:biblioteca/data/app_database.dart';
import 'package:biblioteca/data/book_repository.dart';
import 'package:biblioteca/data/cover_store.dart';
import 'package:biblioteca/data/library_store.dart';
import 'package:biblioteca/features/add_book/add_book_flow.dart';
import 'package:book_lookup/book_lookup.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:image/image.dart' as img;
import 'package:isbn_core/isbn_core.dart';

final isbn = (parseManual('9780140328721') as IsbnAccepted).isbn;
const olUrl = 'https://covers.openlibrary.org/b/isbn/9780140328721-L.jpg?default=false';
const amzUrl = 'https://m.media-amazon.com/images/P/0140328726.01.L.jpg';

Uint8List jpg(int w, int h, {int shade = 120}) =>
    Uint8List.fromList(img.encodeJpg(img.Image(width: w, height: h)..clear(img.ColorRgb8(shade, 80, 40))));
Uint8List png(int w, int h) => Uint8List.fromList(img.encodePng(img.Image(width: w, height: h)));
Uint8List gif1x1() => Uint8List.fromList(img.encodeGif(img.Image(width: 1, height: 1)));

http.Response image(Uint8List b, [String type = 'image/jpeg']) =>
    http.Response.bytes(b, 200, headers: {'content-type': type});

class FakeProvider implements BookMetadataProvider {
  @override
  final String id;
  final Future<ProviderResult> Function(Isbn13) handler;
  FakeProvider(this.id, this.handler);
  @override
  Future<ProviderResult> lookup(Isbn13 i) async => await handler(i);
  @override
  ProviderResult parse(Isbn13 i, String body) => ProviderNotFound(id);
}

BookMetadata meta({String? cover}) =>
    BookMetadata(isbn13: isbn, title: 'Fantastic Mr Fox', authors: const ['Roald Dahl'], coverUrl: cover);

void main() {
  group('validação da imagem (cabeçalho, não só bytes)', () {
    test('JPEG/PNG de capa passam com as dimensões certas', () {
      final j = CoverStore.inspect(jpg(320, 480))!;
      expect((j.ext, j.width, j.height), ('jpg', 320, 480));
      final p = CoverStore.inspect(png(200, 300))!;
      expect((p.ext, p.width, p.height), ('png', 200, 300));
    });

    test('GIF 1×1 da Amazon, miniatura minúscula, faixa e lixo são rejeitados', () {
      expect(CoverStore.inspect(gif1x1()), isNull);
      expect(CoverStore.inspect(jpg(40, 60)), isNull);
      expect(CoverStore.inspect(jpg(900, 200)), isNull, reason: 'proporção de banner');
      expect(CoverStore.inspect(Uint8List.fromList(List.filled(5000, 7))), isNull);
      // link colado pelo usuário: proporção livre, mas tamanho mínimo vale
      expect(CoverStore.inspect(jpg(900, 200), strictRatio: false), isNotNull);
    });
  });

  group('rede', () {
    late Directory tmp;
    setUp(() async => tmp = await Directory.systemTemp.createTemp('cov'));
    tearDown(() async => tmp.delete(recursive: true));

    test('primeira VÁLIDA na ordem da lista, mesmo que outra responda antes', () async {
      final good = jpg(300, 450, shade: 10);
      final faster = jpg(300, 450, shade: 200);
      final store = CoverStore(tmp, MockClient((req) async {
        switch (req.url.path) {
          case '/404.jpg':
            return http.Response('', 404);
          case '/pixel.gif':
            return image(gif1x1(), 'image/gif');
          case '/html':
            return http.Response('<html>', 200, headers: {'content-type': 'text/html'});
          case '/good.jpg':
            await Future<void>.delayed(const Duration(milliseconds: 30));
            return image(good);
          default:
            return image(faster);
        }
      }));
      final c = await store.fetchFirst([
        'https://x/404.jpg',
        'https://x/pixel.gif',
        'https://x/html',
        'https://x/good.jpg',
        'https://x/faster.jpg',
      ]);
      expect(c!.source, 'https://x/good.jpg');
      expect(c.bytes, good);
      expect(await store.fetchFirst(['https://x/404.jpg', 'https://x/pixel.gif']), isNull);
    });

    test('http vira https; octet-stream vale se o arquivo for imagem', () async {
      final asked = <Uri>[];
      final store = CoverStore(tmp, MockClient((req) async {
        asked.add(req.url);
        return image(jpg(300, 450), 'application/octet-stream');
      }));
      expect(await store.fetch('http://x/a.jpg'), isNotNull);
      expect(asked.single.scheme, 'https');
    });

    test('memo não baixa a mesma URL duas vezes', () async {
      var calls = 0;
      final store = CoverStore(tmp, MockClient((_) async {
        calls++;
        return http.Response('', 404);
      }));
      final memo = <String, Future<CoverImageData?>>{};
      await store.fetchFirst(['https://x/a', 'https://x/b'], memo: memo);
      await store.fetchFirst(['https://x/a', 'https://x/b', 'https://x/c'], memo: memo);
      expect(calls, 3);
    });

    test('fetchAll devolve capas distintas', () async {
      final a = jpg(300, 450, shade: 10);
      final store = CoverStore(tmp, MockClient((req) async => switch (req.url.path) {
            '/a' || '/a2' => image(a),
            '/b' => image(jpg(310, 460, shade: 90)),
            _ => http.Response('', 404),
          }));
      final all = await store.fetchAll(['https://x/a', 'https://x/a2', 'https://x/b', 'https://x/c']);
      expect(all.length, 2);
    });

    test('foto do aparelho: recorte + redução + JPEG', () async {
      final raw = png(800, 1200);
      final out = (await CoverStore.prepareLocal(raw,
          crop: const RectFraction(.25, .25, .5, .5), maxHeight: 400))!;
      expect((out.ext, out.width, out.height), ('jpg', 267, 400));
      expect(CoverStore.inspect(out.bytes)!.height, 400);
      final whole = (await CoverStore.prepareLocal(raw))!;
      expect((whole.width, whole.height), (800, 1200));
      expect(await CoverStore.prepareLocal(Uint8List.fromList([1, 2, 3])), isNull);
    });
  });

  test('foto do clube: só a frente do livro, reta, com a proporção de uma capa', () async {
    // Fundo cinza; o livro é um quadrilátero torto, vermelho em cima e azul embaixo.
    final photo = img.Image(width: 800, height: 800)..clear(img.ColorRgb8(90, 90, 90));
    for (var x = 200; x <= 520; x++) {
      final t = (x - 200) / 320, top = (100 - 40 * t).round(), bottom = (700 - 60 * t).round();
      for (var y = top; y <= bottom; y++) {
        photo.setPixelRgb(x, y, y < (top + bottom) / 2 ? 220 : 10, 10, y < (top + bottom) / 2 ? 10 : 220);
      }
    }
    final store = CoverStore(Directory.systemTemp, MockClient((r) async => image(Uint8List.fromList(img.encodePng(photo)), 'image/png')));
    const base = 'https://literaturaclassica.com.br/images/catalogo/box-99.webp';
    final c = (await store.fetch('$base#cantos=250,125,650,75,650,800,250,875'))!;
    expect(c.width / c.height, closeTo(2 / 3, .01));
    expect((c.ext, c.sourceLabel), ('jpg', 'Clube de Literatura Clássica'));
    final flat = img.decodeJpg(c.bytes)!;
    for (final x in [6, flat.width ~/ 2, flat.width - 7]) {
      expect(flat.getPixel(x, 8).r, greaterThan(180), reason: 'nada do fundo em cima');
      expect(flat.getPixel(x, flat.height - 9).b, greaterThan(180), reason: 'nem embaixo');
    }
    // Sem os cantos, ou com eles incompletos, a imagem é a que veio.
    expect((await store.fetch('$base#cantos=1,2,3'))!.width, 800);
  });

  group('fluxo de cadastro', () {
    late AppDatabase db;
    late BookRepository repo;
    late Directory tmp;
    late Map<String, http.Response Function()> web;
    late List<String> asked;
    late AddBookFlow flow;
    late CoverStore covers;

    AddBookFlow makeFlow(List<BookMetadataProvider> providers) => AddBookFlow(
          repo: repo,
          orchestrator: LookupOrchestrator(providers, priority: [for (final p in providers) p.id]),
          covers: covers,
        );

    setUp(() async {
      db = AppDatabase(NativeDatabase.memory());
      repo = BookRepository(db);
      tmp = await Directory.systemTemp.createTemp('cov');
      web = {};
      asked = [];
      covers = CoverStore(tmp, MockClient((req) async {
        asked.add(req.url.toString());
        return (web[req.url.toString()] ?? () => http.Response('', 404))();
      }));
    });

    tearDown(() async {
      flow.dispose();
      await db.close();
      await tmp.delete(recursive: true);
    });

    Future<void> until(bool Function() ok) async {
      for (var i = 0; i < 200; i++) {
        if (ok()) return;
        await Future<void>.delayed(const Duration(milliseconds: 5));
      }
      fail('condição não atingida');
    }

    test('capa do provedor dá 404 → usa a Amazon; a prévia é o que vai para o disco', () async {
      final amazon = jpg(317, 500);
      web[amzUrl] = () => image(amazon);
      flow = makeFlow([FakeProvider('p1', (_) async => ProviderFound('p1', meta(cover: 'https://p1/c.jpg'), 'RAW'))]);
      await flow.start(isbn);
      await until(() => flow.state.lookupDone && !flow.coverSearching);
      expect(flow.autoCover?.source, amzUrl);
      expect(asked, containsAll(['https://p1/c.jpg', olUrl, amzUrl]));
      final id = await flow.confirm(BookDraft(isbn13: isbn.value, title: 'Fantastic Mr Fox', status: MetadataStatus.complete));
      final row = (await repo.byId(id))!;
      expect(await covers.resolve(row.coverFile!).readAsBytes(), amazon);
      expect(BookRepository.coverEditedByUser(row), isFalse);
    });

    test('livro não encontrado em nenhum provedor ainda ganha capa pelo ISBN', () async {
      web[olUrl] = () => image(jpg(300, 460));
      flow = makeFlow([FakeProvider('p1', (_) async => ProviderNotFound('p1'))]);
      await flow.start(isbn);
      await until(() => flow.state.phase == AddPhase.failed && !flow.coverSearching && flow.autoCover != null);
      expect(flow.autoCover!.source, olUrl);
    });

    test('salvo antes da capa chegar: a busca continua e grava depois', () async {
      final late = Completer<ProviderResult>();
      final p2Cover = jpg(400, 600);
      web['https://p2/c.jpg'] = () => image(p2Cover);
      flow = makeFlow([
        FakeProvider('p1', (_) async => ProviderFound('p1', meta(), 'RAW')),
        FakeProvider('p2', (_) => late.future),
      ]);
      await flow.start(isbn);
      await until(() => flow.state.phase == AddPhase.result);
      final id = await flow.confirm(BookDraft(isbn13: isbn.value, title: 'Fantastic Mr Fox', status: MetadataStatus.partial));
      await flow.reset(); // a folha fecha
      expect((await repo.byId(id))!.coverFile, isNull);
      late.complete(ProviderFound('p2', meta(cover: 'https://p2/c.jpg'), 'RAW2'));
      await flow.lateCover;
      final row = (await repo.byId(id))!;
      expect(await covers.resolve(row.coverFile!).readAsBytes(), p2Cover);
    });

    test('capa escolhida pelo usuário vence; "sem capa" é respeitado pela busca em lote', () async {
      web[amzUrl] = () => image(jpg(317, 500));
      flow = makeFlow([FakeProvider('p1', (_) async => ProviderFound('p1', meta(), 'RAW'))]);
      await flow.start(isbn);
      await until(() => flow.state.lookupDone && !flow.coverSearching);
      final mine = (await CoverStore.prepareLocal(png(300, 450)))!;
      final id = await flow.confirm(
          BookDraft(isbn13: isbn.value, title: 'Fantastic Mr Fox', status: MetadataStatus.complete),
          cover: mine);
      final row = (await repo.byId(id))!;
      expect(await covers.resolve(row.coverFile!).readAsBytes(), mine.bytes);
      expect(BookRepository.coverEditedByUser(row), isTrue);

      // outro livro, salvo SEM capa de propósito
      final other = (parseManual('9788535914849') as IsbnAccepted).isbn;
      await flow.start(other);
      await until(() => flow.state.lookupDone && !flow.coverSearching);
      final id2 = await flow.confirm(BookDraft(isbn13: other.value, title: 'Outro', status: MetadataStatus.complete),
          noCover: true);
      web['https://m.media-amazon.com/images/P/8535914846.01.L.jpg'] = () => image(jpg(317, 500));
      expect(await flow.findMissingCovers(), 0);
      expect((await repo.byId(id2))!.coverFile, isNull);
    });

    test('buscar capas que faltam: preenche quem está sem capa', () async {
      flow = makeFlow([FakeProvider('p1', (_) async => ProviderFound('p1', meta(), 'RAW'))]);
      final id = await repo.insert(BookDraft(isbn13: isbn.value, title: 'Fox', status: MetadataStatus.complete));
      await repo.insert(BookDraft(isbn13: null, title: 'Sem ISBN', status: MetadataStatus.manual));
      web[olUrl] = () => image(jpg(300, 450));
      final progress = <(int, int)>[];
      expect(await flow.findMissingCovers(onProgress: (d, t) => progress.add((d, t))), 1);
      expect((await repo.byId(id))!.coverFile, isNotNull);
      expect(progress.last, (1, 1));
    });

    test('trocar ou tirar a capa: o arquivo antigo só sai na limpeza, dias depois', () async {
      flow = makeFlow([FakeProvider('p1', (_) async => ProviderNotFound('p1'))]);
      final store = LibraryStore(db, covers: covers);
      final id = await repo.insert(BookDraft(isbn13: null, title: 'Manual', status: MetadataStatus.manual));
      await store.setCover(id, CoverStore.inspect(jpg(300, 450)));
      final first = (await repo.byId(id))!.coverFile!;
      expect(covers.resolve(first).existsSync(), isTrue);
      await store.setCover(id, CoverStore.inspect(png(300, 450)));
      final second = (await repo.byId(id))!.coverFile!;
      expect(second, endsWith('.png'));
      expect(covers.resolve(first).existsSync(), isTrue, reason: 'um desfazer ainda pode precisar dele');
      await store.setCover(id, null);
      final row = (await repo.byId(id))!;
      expect(row.coverFile, isNull);
      expect(BookRepository.coverEditedByUser(row), isTrue);
      await store.reload();
      await store.sweepCovers(now: DateTime.now().add(const Duration(days: 8)));
      expect([for (final f in [first, second]) covers.resolve(f).existsSync()], [false, false]);
      store.dispose();
    });
  });
}
