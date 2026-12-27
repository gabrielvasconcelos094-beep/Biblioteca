// Mudar o nome de um autor ou de uma tag em todos os livros.
import 'package:biblioteca/features/organize/names_page.dart';
import 'package:biblioteca/services/auto_backup.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/screens.dart';

void main() {
  test('o mesmo nome escrito de jeitos diferentes', () {
    expect(nameKey('J.R.R. Tolkien'), nameKey('J. R. R. Tolkien'));
    expect(nameKey('Tolkien, J. R. R.'), nameKey('J.R.R. Tolkien'));
    expect(nameKey('Érico Verissimo'), nameKey('Erico Veríssimo'));
    expect(nameKey('Machado de Assis'), isNot(nameKey('Joaquim Maria Machado de Assis')));
  });

  testWidgets('autor: muda em todos os livros, junta com quem já existe e desfaz', (t) async {
    final s = await Screens.open(t);
    final store = s.store;
    int of(String a) => store.snap.books.where((b) => store.snap.authorsOf(b).contains(a)).length;
    final from = of('Arthur Conan Doyle');
    expect(from, greaterThan(1));
    await s.show(t, const NamesPage());
    await t.enterText(find.byType(TextField), 'doyle');
    await s.settle(t, 2);
    await t.tap(find.text('Arthur Conan Doyle'));
    await s.settle(t, 3);
    expect(find.text('Muda nos $from livros em que aparece.'), findsOneWidget);
    await t.enterText(find.byType(TextField).last, 'Franz Kafka');
    await s.settle(t, 1);
    expect(find.textContaining('os livros dos dois ficam juntos'), findsOneWidget);
    await t.enterText(find.byType(TextField).last, '  Sir Arthur  Conan Doyle ');
    await s.settle(t, 1);
    await t.tap(find.text('Mudar'));
    await s.settle(t, 4);
    await t.runAsync(store.reload);
    expect((of('Arthur Conan Doyle'), of('Sir Arthur Conan Doyle')), (0, from));

    await t.runAsync(() async {
      final kafka = of('Franz Kafka');
      final undo = await store.renameAuthor('Sir Arthur Conan Doyle', 'Franz Kafka');
      await store.reload();
      expect(of('Franz Kafka'), kafka + from);
      await undo();
      await store.reload();
      expect((of('Franz Kafka'), of('Sir Arthur Conan Doyle')), (kafka, from));
      // Quem já estava na lista não aparece duas vezes, e a internet não desfaz.
      await store.renameAuthor('Sir Arthur Conan Doyle', 'Arthur Conan Doyle');
      await store.reload();
      final b = store.snap.books.firstWhere((b) => store.snap.authorsOf(b).contains('Arthur Conan Doyle'));
      expect(b.userEditedFields, contains('authors'));
      expect(await s.autoBackup.list(), isEmpty, reason: 'mudar poucos livros se desfaz sem cópia');
    });

    // Juntar dois nomes não se separa depois: antes fica uma cópia.
    await s.settle(t, 2);
    await t.tap(find.text('Arthur Conan Doyle'));
    await s.settle(t, 3);
    await t.enterText(find.byType(TextField).last, 'Franz Kafka');
    await s.settle(t, 1);
    await t.tap(find.text('Mudar'));
    for (var i = 0; i < 40 && of('Arthur Conan Doyle') > 0; i++) {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 60)));
      await s.settle(t, 1);
    }
    await t.runAsync(() async {
      await store.reload();
      expect(of('Arthur Conan Doyle'), 0);
      expect((await s.autoBackup.list()).map((b) => b.before), [BackupReason.names]);
    });
    await s.close(t);
  });

  testWidgets('tag: muda o nome em todos os livros', (t) async {
    final s = await Screens.open(t);
    await t.runAsync(() async {
      await s.store.addTags([s.ids['Dom Casmurro']!, s.ids['Siddhartha']!], ['clube']);
      await s.store.reload();
    });
    await s.show(t, const NamesPage(tags: true));
    await t.tap(find.text('#clube'));
    await s.settle(t, 3);
    await t.enterText(find.byType(TextField).last, 'clube do livro');
    await s.settle(t, 1);
    await t.tap(find.text('Mudar'));
    await s.settle(t, 4);
    await t.runAsync(s.store.reload);
    final tag = s.store.snap.freeTags.firstWhere((x) => x.name == 'clube do livro');
    expect(s.store.snap.booksWithTag(tag.id).length, 2);
    expect(s.store.snap.freeTags.any((x) => x.name == 'clube'), isFalse);
    expect(t.takeException(), isNull);
    await s.close(t);
  });
}
