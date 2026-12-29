// O leitor de ponta a ponta com uma câmera de mentira: do quadro lido ao livro
// na biblioteca, pelos mesmos caminhos do plugin.
import 'dart:async';

import 'package:biblioteca/data/app_database.dart';
import 'package:biblioteca/domain/shelf_label.dart';
import 'package:biblioteca/features/scanner/scan_box.dart';
import 'package:biblioteca/features/scanner/scanner_page.dart';
import 'package:biblioteca/features/scanner/shelf_scan.dart';
import 'package:biblioteca/features/scanner/shelf_scan_page.dart';
import 'package:biblioteca/features/shelves/locator_page.dart';
import 'package:biblioteca/features/shelves/shelf_page.dart';
import 'package:biblioteca/features/shelves/shelf_picker.dart';
import 'package:book_lookup/book_lookup.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:isbn_core/isbn_core.dart';
import 'package:mobile_scanner/mobile_scanner.dart' show BarcodeFormat, MobileScannerErrorCode;

import 'support/screens.dart';

class _Catalog implements BookMetadataProvider {
  static const titles = {'9788535914849': 'Livro Um', '9780140328721': 'Livro Dois', '9782070360024': 'Livro Três'};
  @override
  String get id => 'catalog';
  @override
  Future<ProviderResult> lookup(Isbn13 i) async => titles[i.value] == null ? const ProviderNotFound('catalog') : parse(i, titles[i.value]!);
  @override
  ProviderResult parse(Isbn13 i, String body) => ProviderFound(
      'catalog', BookMetadata(isbn13: i, title: body, authors: const ['Autora'], pageCount: 200, languageCode: 'pt'), body);
}

void main() {
  Future<Screens> open(WidgetTester t, Widget page) async {
    final s = await Screens.open(t, sources: [_Catalog()]);
    await s.show(
        t,
        Builder(
            builder: (c) => Scaffold(
                body: TextButton(
                    onPressed: () => Navigator.of(c).push(MaterialPageRoute<void>(builder: (_) => page)), child: const Text('abrir')))));
    await t.tap(find.text('abrir'));
    await s.settle(t, 4);
    return s;
  }

  /// O relógio do leitor é o real: os quadros chegam com pausa de verdade.
  Future<void> see(WidgetTester t, Screens s, String code, {int frames = 3, BarcodeFormat format = BarcodeFormat.ean13}) async {
    for (var i = 0; i < frames; i++) {
      s.camera.see([code], format: format);
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
      await t.pump(const Duration(milliseconds: 120));
    }
    await s.settle(t, 4);
  }

  testWidgets('lê o código, mostra o livro, grava e fecha', (t) async {
    final s = await open(t, const ScannerPage());
    expect(s.camera.running, isTrue);
    expect(find.textContaining('Aponte para o código'), findsOneWidget);
    await see(t, s, '9788535914849');
    expect(find.text('Livro Um'), findsWidgets);
    expect(s.camera.running, isFalse, reason: 'a câmera descansa enquanto a pessoa confere');
    await t.tap(find.text('Adicionar à biblioteca'));
    await s.settle(t, 8);
    expect(s.store.snap.books.map((b) => b.title), contains('Livro Um'));
    await s.close(t);
  });

  testWidgets('ler outro: o livro que continua na frente da câmera não abre de novo', (t) async {
    final s = await open(t, const ScannerPage());
    await see(t, s, '9788535914849');
    await t.tap(find.text('Adicionar e ler outro'));
    await s.settle(t, 5);
    expect(s.camera.running, isTrue);
    // O mesmo livro parado na frente por mais de quatro segundos.
    var told = 0;
    for (var i = 0; i < 14; i++) {
      await see(t, s, '9788535914849', frames: 2);
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
      expect(find.text('Você já tem este livro'), findsNothing);
      if (find.textContaining('já foi lido').evaluate().isNotEmpty) told++;
    }
    expect(told, inInclusiveRange(1, 13), reason: 'avisa uma vez, por alguns segundos');
    // O próximo abre na hora.
    await see(t, s, '9780140328721');
    expect(find.text('Livro Dois'), findsWidgets);
    await s.close(t);
  });

  testWidgets('um leitor que se fecha passa a câmera ao seguinte', (t) async {
    final s = await open(t, const ScannerPage());
    expect(s.camera.running, isTrue);
    // O atalho do ícone fecha o que está aberto e abre o leitor na mesma hora.
    final nav = t.state<NavigatorState>(find.byType(Navigator).first)..popUntil((r) => r.isFirst);
    unawaited(nav.push(MaterialPageRoute<void>(builder: (_) => const ScannerPage())));
    await s.settle(t, 8);
    expect(find.byType(ScannerPage), findsOneWidget);
    expect(find.text('Não foi possível abrir a câmera'), findsNothing);
    expect(s.camera.running, isTrue);
    await see(t, s, '9788535914849');
    expect(find.text('Livro Um'), findsWidgets);
    await s.close(t);
  });

  testWidgets('câmera que não abre: o aviso fica legível e dá para tentar de novo', (t) async {
    final s = await Screens.open(t);
    s.camera.failure = MobileScannerErrorCode.genericError;
    await s.show(t, const ScannerPage());
    expect(find.text('Não foi possível abrir a câmera'), findsOneWidget);
    expect(find.byType(ScanBox), findsNothing, reason: 'a moldura não cobre o aviso');
    expect(find.byType(Slider), findsNothing);
    expect(find.text('Digitar ISBN'), findsOneWidget);
    s.camera.failure = null;
    await t.tap(find.text('Tentar de novo'));
    await s.settle(t, 4);
    expect(s.camera.running, isTrue);
    expect(find.byType(ScanBox), findsOneWidget);
    await s.close(t);
  });

  testWidgets('código que não é de livro avisa e continua lendo', (t) async {
    final s = await open(t, const ScannerPage());
    await see(t, s, '7891234567895', frames: 1);
    expect(find.textContaining('não é'), findsOneWidget);
    expect(s.camera.running, isTrue);
    await see(t, s, '9780140328721');
    expect(find.text('Livro Dois'), findsWidgets);
    await s.close(t);
  });

  testWidgets('o X fecha o leitor', (t) async {
    final s = await open(t, const ScannerPage());
    await t.tap(find.byIcon(Icons.close));
    await s.settle(t, 8);
    expect(find.text('abrir'), findsOneWidget);
    expect(s.camera.running, isFalse);
    await s.close(t);
  });

  testWidgets('sem permissão da câmera ainda dá para digitar o ISBN', (t) async {
    final s = await Screens.open(t, sources: [_Catalog()]);
    s.camera.failure = MobileScannerErrorCode.permissionDenied;
    await s.show(t, const ScannerPage());
    expect(find.textContaining('Digitar'), findsWidgets);
    await s.close(t);
  });

  testWidgets('em série: três livros seguidos sem confirmar um a um', (t) async {
    final s = await open(t, const ShelfScanPage());
    final before = s.store.snap.books.length;
    await see(t, s, '9788535914849');
    expect(find.text('1 livro'), findsOneWidget);
    expect(s.camera.running, isTrue, reason: 'a câmera não para entre um livro e outro');
    // o mesmo livro continua na frente da câmera: não conta de novo
    await see(t, s, '9788535914849', frames: 5);
    expect(find.text('1 livro'), findsOneWidget);
    await see(t, s, '9780140328721');
    await see(t, s, '9782070360024');
    expect(find.text('3 livros'), findsOneWidget);

    await t.tap(find.text('Conferir'));
    await s.settle(t, 5);
    expect(find.text('Conferir 3 livros'), findsOneWidget);
    expect(find.text('Livro Dois'), findsOneWidget);
    await t.tap(find.text('Guardar 3 livros'));
    await s.settle(t, 8);
    expect(find.text('abrir'), findsOneWidget, reason: 'volta para onde estava');
    expect(s.store.snap.books, hasLength(before + 3));
    expect(find.text('3 livros guardados.'), findsOneWidget);
    await t.tap(find.text('Desfazer'));
    await s.settle(t, 8);
    expect(s.store.snap.books, hasLength(before));
    await s.close(t);
  });

  testWidgets('sair no meio da série guarda o que foi lido', (t) async {
    final s = await open(t, const ShelfScanPage());
    await see(t, s, '9788535914849');
    await see(t, s, '9783518188279'); // nenhuma fonte conhece
    await t.tap(find.byIcon(Icons.close));
    await s.settle(t, 5);
    expect(find.text('abrir'), findsOneWidget);
    expect(find.textContaining('2 livros lidos ficam guardados'), findsOneWidget);
    expect(ShelfScan.pendingIn(s.store, null), 2);

    await t.tap(find.text('abrir'));
    await s.settle(t, 5);
    expect(find.text('2 livros'), findsOneWidget);
    // a capa do que ninguém conhece abre as opções
    await t.tap(find.byIcon(Icons.question_mark));
    await s.settle(t, 4);
    expect(find.text('Procurar pelo título'), findsOneWidget);
    await t.tap(find.text('Tirar da lista'));
    await s.settle(t, 4);
    expect(find.text('1 livro'), findsOneWidget);
    await s.close(t);
  });

  testWidgets('livro que já é da biblioteca mostra o título na hora', (t) async {
    final s = await open(t, const ShelfScanPage());
    final BookRow own = s.store.snap.books.firstWhere((b) => b.isbn13 != null);
    await see(t, s, own.isbn13!);
    expect(find.textContaining('1. ${own.title}'), findsOneWidget);
    await s.close(t);
  });

  testWidgets('etiquetas: a da prateleira recebe os livros, a seguinte pede para guardar antes', (t) async {
    final s = await open(t, const ShelfScanPage());
    final snap = s.store.snap;
    final one = snap.shelves[0], two = snap.shelves[1];
    Future<void> label(ShelfRow sh) => see(t, s, shelfLabelData(snap.shelfCode(sh)), format: BarcodeFormat.qrCode);

    await see(t, s, 'https://editora.example/promo', format: BarcodeFormat.qrCode); // propaganda na capa
    await see(t, s, shelfLabelData('ZZ-9'), format: BarcodeFormat.qrCode);
    expect(find.textContaining('Nenhuma prateleira tem o código ZZ-9'), findsOneWidget);

    await label(one);
    expect(find.text(shelfName(snap, one)), findsOneWidget, reason: 'o título passa a dizer onde os livros entram');
    await see(t, s, '9788535914849');
    await see(t, s, '9780140328721');
    expect(find.text('2 livros'), findsOneWidget);

    await label(two);
    expect(find.text('Conferir 2 livros'), findsOneWidget);
    await t.tap(find.text('Guardar 2 livros'));
    await s.settle(t, 8);
    expect([for (final b in s.store.snap.booksOnShelf(one.id)) b.title], containsAllInOrder(['Livro Um', 'Livro Dois']));
    expect(find.text(shelfName(snap, two)), findsOneWidget, reason: 'continua na prateleira seguinte');
    expect(find.text('Nenhum livro ainda'), findsOneWidget);

    await see(t, s, '9782070360024');
    expect(find.text('1 livro'), findsOneWidget);
    await t.pump(const Duration(seconds: 6));
    await s.close(t);
  });

  testWidgets('etiqueta lida depois dos livros diz para onde eles vão', (t) async {
    final s = await open(t, const ShelfScanPage());
    final sh = s.store.snap.shelves.first;
    await see(t, s, '9788535914849');
    await see(t, s, shelfLabelData(s.store.snap.shelfCode(sh)), format: BarcodeFormat.qrCode);
    expect(find.text('Este livro vai para ${shelfName(s.store.snap, sh)}.'), findsOneWidget);
    expect(find.text('1 livro'), findsOneWidget);
    await s.close(t);
  });

  testWidgets('Localizador: a etiqueta abre a prateleira, o livro mostra onde ele fica', (t) async {
    final s = await open(t, const LocatorPage());
    final sh = s.store.snap.shelves.first;
    await t.tap(find.byTooltip('Ler o código do livro'));
    await s.settle(t, 4);
    await see(t, s, shelfLabelData(s.store.snap.shelfCode(sh)), format: BarcodeFormat.qrCode);
    await s.settle(t, 4);
    expect(find.byType(ShelfPage), findsOneWidget);
    await s.close(t);
  });

  testWidgets('no cadastro, o QR de uma capa não atrapalha o código do livro', (t) async {
    final s = await open(t, const ScannerPage());
    s.camera.see(['9788535914849']);
    await see(t, s, 'BIBLIOTECA:SA-A1', format: BarcodeFormat.qrCode);
    await see(t, s, '9788535914849');
    expect(find.text('Livro Um'), findsWidgets);
    await s.close(t);
  });
}
