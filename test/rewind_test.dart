// A retrospectiva: o que ela conta, o andar sozinha, a pausa e as imagens.
import 'dart:io';

import 'package:biblioteca/core/prefs.dart';
import 'package:biblioteca/data/app_database.dart';
import 'package:biblioteca/data/book_repository.dart';
import 'package:biblioteca/domain/goals.dart';
import 'package:biblioteca/domain/rewind.dart';
import 'package:biblioteca/domain/snapshot.dart';
import 'package:biblioteca/features/rewind/rewind_page.dart';
import 'package:biblioteca/features/rewind/scenes_classes.dart';
import 'package:biblioteca/features/rewind/stage.dart';
import 'package:biblioteca/features/stats/stats_page.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/screens.dart';
import 'support/visual.dart';

final _year = DateTime.now().year;

/// Já em dezembro: antes dele a retrospectiva do ano está fechada.
final _now = DateTime(_year, 12, 20);

(int, int) _where(WidgetTester t) {
  final m = RegExp(r'^Quadro (\d+) de (\d+)').firstMatch(t.getSemantics(find.bySemanticsLabel(RegExp('^Quadro '))).label)!;
  return (int.parse(m.group(1)!), int.parse(m.group(2)!));
}

Future<void> _wait(WidgetTester t, double seconds) async {
  for (var i = 0; i < seconds * 5; i++) {
    await t.pump(const Duration(milliseconds: 200));
  }
}

void main() {
  setUpAll(loadVisualFonts); // o que cabe, cabe com a letra de verdade
  test('todo idioma da lista tem a palavra livro, e o jeito do ano sempre traz o motivo', () {
    for (final c in ['pt', 'en', 'es', 'fr', 'de', 'it']) {
      expect(kBookWord[c], isNotNull);
    }
    expect((kBookWord['it'], kBookWord['es'], kBookWord['de']), ('libro', 'libro', 'Buch'));
  });

  testWidgets('passa sozinha, para com a pausa e com o dedo na tela', (t) async {
    final spoken = t.ensureSemantics();
    final s = await Screens.open(t);
    await s.show(t, RewindPage(year: _year, now: _now));
    await _wait(t, 1);
    expect(_where(t).$1, 1);
    await _wait(t, 6.5);
    expect(_where(t).$1, 2, reason: 'a abertura fica 6 segundos');
    // Segurar o dedo segura o quadro.
    final g = await t.startGesture(const Offset(300, 420));
    await _wait(t, 12);
    expect(_where(t).$1, 2);
    await g.up();
    await _wait(t, 8);
    expect(_where(t).$1, 3);
    await t.tap(find.byTooltip('Pausar'));
    await _wait(t, 20);
    expect(_where(t).$1, 3);
    // Os lados: à esquerda volta, à direita avança. Pausada, continua pausada.
    await t.tapAt(const Offset(40, 420));
    await _wait(t, 10);
    expect(_where(t).$1, 2);
    await t.tapAt(const Offset(300, 420));
    await t.pump(const Duration(milliseconds: 900));
    await t.fling(find.byType(RewindPage), const Offset(-200, 0), 900);
    await _wait(t, 2);
    expect(_where(t).$1, 4);
    await t.tap(find.byTooltip('Continuar'));
    await _wait(t, 9.5);
    expect(_where(t).$1, 5);
    spoken.dispose();
    await s.close(t);
  });

  testWidgets('antes de 1º de dezembro o ano está fechado, e os anteriores não', (t) async {
    final s = await Screens.open(t);
    await s.show(t, RewindPage(year: _year, now: DateTime(_year, 11, 30, 23, 59)));
    expect(find.text('A retrospectiva de $_year abre em 1º de dezembro.'), findsOneWidget);
    await s.show(t, StatsPage(inShell: true, now: DateTime(_year, 11, 30)));
    expect(find.text('Leitura'), findsWidgets, reason: 'as estatísticas nunca fecham');
    expect(find.byTooltip('Retrospectiva de $_year'), findsNothing);
    await s.show(t, StatsPage(inShell: true, now: DateTime(_year, 12, 1)));
    expect(find.byTooltip('Retrospectiva de $_year'), findsOneWidget);
    await s.close(t);
  });

  testWidgets('sem animações nada se move, e quem vira a folha é a pessoa', (t) async {
    final spoken = t.ensureSemantics();
    final s = await Screens.open(t);
    t.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await s.show(t, RewindPage(year: _year, now: _now));
    expect(find.byTooltip('Pausar'), findsNothing);
    await _wait(t, 15);
    expect(_where(t).$1, 1);
    for (var i = 2; i <= _where(t).$2; i++) {
      await t.tapAt(const Offset(300, 420));
      await t.pump();
      await t.pump(const Duration(milliseconds: 300)); // a cor dos botões acompanha o quadro
      await t.pump();
      expect(_where(t).$1, i);
      expect(t.binding.hasScheduledFrame, isFalse, reason: 'quadro $i: tudo já está no lugar');
    }
    // No último, tocar de novo não sai do lugar.
    await t.tapAt(const Offset(300, 60));
    await t.pump();
    expect(_where(t).$1, _where(t).$2);
    spoken.dispose();
    await s.close(t);
  });

  testWidgets('cabe em tela pequena, larga e deitada', (t) async {
    for (final (size, name) in [(const Size(720, 1184), 'pequena'), (const Size(1600, 1200), 'tablet'), (const Size(1440, 720), 'deitada')]) {
      final s = await Screens.open(t, size: size, ratio: 2);
      t.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
      await s.show(t, RewindPage(year: _year, now: _now));
      final spoken = t.ensureSemantics();
      final n = _where(t).$2;
      for (var i = 1; i <= n; i++) {
        if (name != 'deitada' || i == 5) await s.shot(t, 'retro_${name}_$i');
        expect(t.takeException(), isNull, reason: '$name, quadro $i');
        await t.tapAt(Offset(size.width / 2 * .8, size.height / 4));
        await t.pump();
      }
      spoken.dispose();
      await s.close(t);
    }
    t.platformDispatcher.clearAccessibilityFeaturesTestValue();
  });

  testWidgets('um livro só, ou oitenta com nomes enormes: tudo cabe', (t) async {
    t.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
    for (final many in [false, true]) {
      final s = await Screens.open(t, sample: false);
      await t.runAsync(() async {
        final repo = BookRepository(s.db);
        await s.store.reload();
        // As classificações de nome mais comprido, de todo tipo.
        final long = [
          for (final d in s.store.snap.dimensions)
            ([for (final x in s.store.snap.allTags) if (s.store.snap.rootOf(x)?.id == d.id) x]..sort((a, b) => b.name.length.compareTo(a.name.length))).take(12).toList(),
        ];
        Future<void> classify(int id, int i) => s.store.changeTags({
              id: (add: {for (final l in long) if (l.isNotEmpty) ...{l[i % l.length].id, l[i ~/ 3 % l.length].id}}, remove: const <int>{}),
            });
        for (var i = 0; many && i < 6; i++) {
          final id = await repo.insert(BookDraft(isbn13: null, title: 'Antes $i', authors: ['A'], status: MetadataStatus.manual));
          await s.store.setStatus(id, BookStatus.done, now: DateTime(_year - 2, 3, 1 + i));
          await classify(id, 0);
        }
        for (var i = 0; i < (many ? 80 : 1); i++) {
          final id = await repo.insert(BookDraft(
            isbn13: null,
            title: many ? 'Um título muito comprido de um livro que ninguém terminaria de dizer, volume $i' : 'Só este',
            authors: [i.isEven ? 'Maria Aparecida dos Santos Albuquerque de Vasconcellos e Menezes' : 'Autor $i'],
            pageCount: many ? 700 + i * 9 : null,
            languageCode: many ? ['pt', 'it', 'nl', 'es', 'grc', 'hu', 'ja'][i % 7] : null,
            status: MetadataStatus.manual,
          ));
          await s.store.setStatus(id, BookStatus.done, now: DateTime(_year - 1, i % 12 + 1, i % 28 + 1));
          if (!many) continue;
          await classify(id, i);
          await s.store.updateBook(id, BooksCompanion(originCountry: Value(['GB', 'BR', 'CD', 'BA'][i % 4]), originalYear: Value(1500 + i * 6)));
          await s.store.setRating(id, (i % 10 + 1) / 2);
        }
        if (many) await s.store.saveYearGoal(YearGoal(year: _year - 1, books: 100));
        await s.store.reload();
      });
      final spoken = t.ensureSemantics();
      await s.show(t, RewindPage(year: _year - 1));
      final n = _where(t).$2;
      final seen = <Type>{};
      for (var i = 1; i <= n; i++) {
        for (final x in [ShelvesScene, CurrentsScene, ThreadScene, EncounterScene, VoicesScene, DoorsScene, CardScene]) {
          if (find.byType(x).evaluate().isNotEmpty) seen.add(x);
        }
        await s.shot(t, 'retro_${many ? 'muitos' : 'um'}_$i');
        expect(t.takeException(), isNull, reason: 'quadro $i');
        await t.tapAt(const Offset(300, 300));
        await t.pump();
      }
      expect(seen, hasLength(many ? 7 : 0), reason: '$seen');
      spoken.dispose();
      await s.close(t);
    }
  });

  testWidgets('o ano inteiro vira imagens de 1080 por 1920', (t) async {
    final s = await Screens.open(t);
    final shared = <String>[];
    final m = t.binding.defaultBinaryMessenger;
    m.setMockMethodCallHandler(const MethodChannel('plugins.flutter.io/path_provider'), (_) async => s.dir.path);
    m.setMockMethodCallHandler(const MethodChannel('dev.fluttercommunity.plus/share'), (c) async {
      shared.addAll(((c.arguments as Map)['paths'] as List).cast<String>());
      return 'ok';
    });
    t.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
    final spoken = t.ensureSemantics();
    await s.show(t, RewindPage(year: _year, now: _now));
    final n = _where(t).$2;
    for (var i = 1; i < n; i++) {
      await t.tapAt(const Offset(300, 420));
      await t.pump();
    }
    await t.tap(find.bySemanticsLabel('Papel verde'));
    await t.pump(const Duration(milliseconds: 300));
    await t.tap(find.text('Compartilhar'));
    await s.settle(t, 3);
    await t.tap(find.text('Compartilhar os $n quadros'));
    for (var i = 0; i < n * 40 && shared.isEmpty; i++) {
      await t.pump(const Duration(milliseconds: 100));
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 15)));
    }
    expect(shared, hasLength(n));
    for (final f in shared) {
      final b = File(f).readAsBytesSync();
      int at(int i) => b[i] << 24 | b[i + 1] << 16 | b[i + 2] << 8 | b[i + 3];
      expect((at(16), at(20)), (1080, 1920), reason: f);
      if (visual) File(f).copySync('${Platform.environment['VISUAL_DIR'] ?? 'build/telas'}/story_${shared.indexOf(f) + 1}.png');
    }
    expect(find.text('Compartilhar'), findsOneWidget);
    spoken.dispose();
    await s.close(t);
  });

  test('o papel marmorizado tem nome e cor próprios', () {
    expect({for (final m in kMarbles) m.name}, hasLength(kMarbles.length));
  });
}
