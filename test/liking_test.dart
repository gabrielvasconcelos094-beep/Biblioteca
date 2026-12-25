// Gostômetro: opcional, dentro do próprio registro do diário, e desenhado do começo
// do livro para o fim.
import 'package:biblioteca/data/app_database.dart';
import 'package:biblioteca/data/book_repository.dart';
import 'package:biblioteca/data/library_store.dart';
import 'package:biblioteca/domain/book_history.dart';
import 'package:biblioteca/domain/liking.dart';
import 'package:biblioteca/domain/snapshot.dart';
import 'package:biblioteca/features/books/book_detail_page.dart';
import 'package:biblioteca/features/books/liking.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'support/screens.dart';

void main() {
  setUpAll(() => initializeDateFormatting('pt_BR'));

  group('registro e caminho', () {
    late AppDatabase db;
    late LibraryStore store;
    setUp(() async {
      db = AppDatabase(NativeDatabase.memory());
      store = LibraryStore(db);
      await store.reload();
    });
    tearDown(() async {
      store.dispose();
      await db.close();
    });
    Future<int> add({int? pages}) async {
      final id = await BookRepository(db).insert(BookDraft(isbn13: null, title: 'L', authors: const ['A'], pageCount: pages, status: MetadataStatus.manual));
      await store.reload();
      return id;
    }

    LikingCurve curve(int id) => likingCurve(store.snap, store.snap.book(id)!, store.snap.latestRead(id)!);
    List<(double, Liking)> points(int id) => [for (final p in curve(id).points) (double.parse(p.x.toStringAsFixed(2)), p.liking)];

    test('páginas, porcentagem, sessões e o fim entram no mesmo caminho; quem não respondeu fica de fora', () async {
      final id = await add(pages: 200);
      await store.setCurrentPage(id, 20, now: DateTime(2026, 5, 1), mood: 2);
      await store.setCurrentPage(id, 50, now: DateTime(2026, 5, 2), comment: 'Só um comentário.');
      await store.addSession(id, startedAt: DateTime(2026, 5, 3), seconds: 1800, startPage: 50, endPage: 100, mood: 4);
      await store.setCurrentPage(id, 150, percent: 75, now: DateTime(2026, 5, 4), mood: 3, comment: 'Caiu.');
      await store.finishWith(id, now: DateTime(2026, 5, 6), mood: 5);
      await store.reload();
      expect(points(id), [(.1, Liking.notLiking), (.5, Liking.liking), (.75, Liking.neutral), (1, Liking.loving)]);
      expect((curve(id).draws, curve(id).inPercent, curve(id).pages), (true, false, 200));
      expect(curve(id).story, 'Começou em “Não estou gostando” e terminou em “Estou adorando”.');
      expect(store.snap.statusOf(store.snap.book(id)!), BookStatus.done);
      expect(store.snap.book(id)!.rating, isNull, reason: 'o Gostômetro não é a nota do livro');
      // O diário continua um só, com o que cada registro já dizia.
      expect([for (final e in bookHistory(store.snap, id)) if (e.liking != null) (e.liking, e.comment)],
          containsAll([(Liking.neutral, 'Caiu.'), (Liking.notLiking, null)]));
    });

    test('marcar, mudar e tirar depois, sem perder a página nem o comentário; desfazer tira só o que a ação fez', () async {
      final id = await add(pages: 100);
      await store.setCurrentPage(id, 30, now: DateTime(2026, 5, 1), comment: 'Aqui.');
      await store.reload();
      final m = store.snap.marksOf(id).single;
      final undo = await store.setMarkMood(m, 1);
      await store.reload();
      expect((store.snap.marksOf(id).single.mood, store.snap.marksOf(id).single.comment, store.snap.marksOf(id).single.toPage), (1, 'Aqui.', 30));
      await store.setMarkComment(store.snap.marksOf(id).single, '');
      await store.reload();
      expect((store.snap.marksOf(id).single.mood, store.snap.marksOf(id).single.comment), (1, null));
      await undo();
      await store.reload();
      final end = store.snap.marksOf(id).single;
      expect((end.mood, end.comment, end.toPage), (null, null, 30), reason: 'o comentário foi tirado depois, por vontade da pessoa');
    });

    test('só o Gostômetro, na mesma página: guarda sem inventar leitura', () async {
      final id = await add(pages: 100);
      await store.setCurrentPage(id, 40, now: DateTime(2026, 5, 1), mood: 3);
      await store.setCurrentPage(id, 40, now: DateTime(2026, 5, 2), mood: 5);
      await store.reload();
      expect(store.snap.currentPage(store.snap.book(id)!), 40);
      expect(points(id), [(.4, Liking.loving)], reason: 'no mesmo ponto do livro vale a última');
      expect(curve(id).draws, isFalse);
    });

    test('Kindle sem número de páginas: o eixo vai em porcentagem', () async {
      final id = await add();
      await store.setCurrentPage(id, 0, percent: 10, now: DateTime(2026, 5, 1), mood: 4);
      await store.setCurrentPage(id, 0, percent: 60, now: DateTime(2026, 5, 2), mood: 1);
      await store.setCurrentPage(id, 0, percent: 90, now: DateTime(2026, 5, 3), mood: 4);
      await store.reload();
      expect(points(id), [(.1, Liking.liking), (.6, Liking.hating), (.9, Liking.liking)]);
      expect(curve(id).inPercent, isTrue);
      expect(curve(id).story, 'Começou e segue em “Estou gostando”, depois de cair a “Detestando” em 60%.');
    });

    test('cada leitura tem o seu caminho; apagar a leitura não deixa um caminho solto', () async {
      final id = await add(pages: 100);
      for (final (y, a, b) in [(2024, 2, 3), (2026, 5, 4)]) {
        await store.setStatus(id, BookStatus.reading, now: DateTime(y));
        await store.setCurrentPage(id, 20, now: DateTime(y, 2), mood: a);
        await store.setCurrentPage(id, 60, now: DateTime(y, 3), mood: b);
        await store.finishWith(id, now: DateTime(y, 4));
        await store.reload();
      }
      final all = likingCurves(store.snap, store.snap.book(id)!);
      expect([for (final c in all) [for (final p in c.points) p.liking.level]], [[2, 3], [5, 4]]);
      await store.setStatus(id, BookStatus.notStarted);
      await store.reload();
      expect([for (final c in likingCurves(store.snap, store.snap.book(id)!)) c.points.length], [2], reason: 'só a leitura apagada sai');
      expect(store.snap.marksOf(id).where((m) => m.mood != null), hasLength(4), reason: 'o que se registrou fica no diário');
    });
  });

  testWidgets('no registro: opcional, cinco carinhas; escolher, trocar e tirar', (t) async {
    final s = await Screens.open(t);
    final id = s.ids['Der Steppenwolf']!;
    await t.runAsync(() => s.store.updateBook(id, const BooksCompanion(pageCount: Value(240))));
    await s.show(t, BookDetailPage(bookId: id));
    final marks = s.store.snap.marksOf(id).length;
    Future<void> register(String page, {List<String> faces = const []}) async {
      await t.tap(find.text('Atualizar progresso'));
      await s.settle(t, 5);
      expect(find.byType(LikingPicker), findsOneWidget);
      await t.enterText(find.byType(TextField).first, page);
      for (final f in faces) {
        await t.tap(find.descendant(of: find.byType(LikingPicker), matching: find.byTooltip(f)));
        await s.settle(t, 2);
      }
      await t.tap(find.text('Salvar progresso'));
      await s.settle(t, 10);
    }

    await register('120');
    expect(s.store.snap.marksOf(id).length, marks + 1);
    expect(s.store.snap.marksOf(id).every((m) => m.mood == null), isTrue, reason: 'não responder não registra nada');
    await register('130', faces: ['Neutro', 'Estou adorando']);
    await register('140', faces: ['Estou gostando', 'Estou gostando']);
    expect({for (final m in s.store.snap.marksOf(id)) m.toPage: m.mood}, containsPair(130, 5));
    expect({for (final m in s.store.snap.marksOf(id)) m.toPage: m.mood}, containsPair(140, null));
    await s.close(t);
  });
}
