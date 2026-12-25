// Na tela: as opções de desenvolvedor, a conferência, a importação e a ficha do livro.
import 'package:biblioteca/core/prefs.dart';
import 'package:biblioteca/data/app_database.dart';
import 'package:biblioteca/domain/skoob_file.dart';
import 'package:biblioteca/domain/skoob_prompt.dart';
import 'package:biblioteca/features/books/book_detail_page.dart';
import 'package:biblioteca/features/books/skoob_section.dart';
import 'package:biblioteca/features/profile/about_page.dart';
import 'package:biblioteca/features/profile/profile_page.dart';
import 'package:biblioteca/features/settings/skoob_import_page.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/screens.dart';

void main() {
  const tool = 'Opções de desenvolvedor';

  testWidgets('sete toques na versão ligam as opções; outros sete desligam; desligadas, não aparecem', (t) async {
    final s = await Screens.open(t);
    await s.show(t, const Scaffold(body: ProfilePage()));
    expect(find.text(tool, skipOffstage: false), findsNothing);

    Future<void> taps(int n) async {
      await s.show(t, const AboutPage());
      final v = find.byKey(const ValueKey('versão'));
      await t.scrollUntilVisible(v, 300, scrollable: find.byType(Scrollable).first);
      await s.settle(t, 2);
      for (var i = 0; i < n; i++) {
        await t.tap(v, warnIfMissed: true);
        await t.pump(const Duration(milliseconds: 120));
      }
      await s.settle(t, 14);
    }

    await taps(6);
    expect(s.store.devMode, isFalse);
    expect(find.textContaining('Falta 1 toque'), findsOneWidget);
    await t.pump(const Duration(seconds: 4));
    await taps(1);
    expect(s.store.devMode, isFalse, reason: 'os toques têm de ser seguidos');
    await t.pump(const Duration(seconds: 4));
    await taps(7);
    expect(s.store.devMode, isTrue);

    await s.show(t, const Scaffold(body: ProfilePage()));
    await t.scrollUntilVisible(find.text(tool), 300, scrollable: find.byType(Scrollable).first);
    await t.ensureVisible(find.text(tool));
    await s.settle(t, 2);
    await t.tap(find.text(tool));
    await s.settle(t, 6);
    expect(find.text('Importar histórico do Skoob'), findsOneWidget);
    Navigator.of(t.element(find.text('Importar histórico do Skoob'))).pop();
    await s.settle(t, 6);
    await t.pump(const Duration(seconds: 4));
    await taps(7);
    expect(s.store.devMode, isFalse);
    await s.close(t);
  });

  /// Confirma e espera a cópia de segurança e a gravação, que são de verdade.
  Future<void> save(WidgetTester t, Screens s) async {
    await t.tap(find.text('Importar').last);
    for (var i = 0; i < 60; i++) {
      await s.settle(t, 2);
      if (find.byType(SkoobReviewPage).evaluate().isEmpty) break;
    }
    await s.settle(t, 5);
    expect(find.textContaining('Importado:'), findsOneWidget);
    expect([for (final b in await t.runAsync(s.autoBackup.list) ?? const []) b.file.path.split('/').last], contains(startsWith('antes-de-importar')));
  }

  /// Cola [text] e abre a conferência.
  Future<void> paste(WidgetTester t, Screens s, String text) async {
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform, (c) async => c.method == 'Clipboard.getData' ? {'text': text} : null);
    await s.show(t, const SkoobImportPage());
    final b = find.text('Colar a resposta copiada');
    await t.scrollUntilVisible(b, 300, scrollable: find.byType(Scrollable).first);
    await s.settle(t, 2);
    await t.tap(b);
    await s.settle(t, 8);
  }

  testWidgets('do arquivo à ficha: reconhece, confirma, guarda, mostra à parte, não repete e desfaz', (t) async {
    final s = await Screens.open(t);
    final dom = s.ids['Dom Casmurro']!, hora = s.ids['A Hora da Estrela']!;
    final reads = '${s.store.snap.reads}', marks = '${s.store.snap.marks}', notes = '${s.store.snap.notes}';
    await paste(t, s, 'Pronto!\n```json\n$kSkoobExample```');
    expect(find.byType(SkoobReviewPage), findsOneWidget);
    expect(find.text('2 livros, 4 registros'), findsOneWidget);
    await t.tap(find.text('Importar 4 registros'));
    await s.settle(t, 4);
    expect(s.store.snap.skoob, isEmpty, reason: 'espera a confirmação');
    await save(t, s);
    expect(find.byType(SkoobReviewPage), findsNothing);
    expect((s.store.snap.skoobOf(dom).length, s.store.snap.skoobOf(hora).length), (3, 1));
    expect(('${s.store.snap.reads}', '${s.store.snap.marks}', '${s.store.snap.notes}'), (reads, marks, notes));
    expect(find.text('Desfazer'), findsOneWidget);

    // De novo o mesmo arquivo: avisa, e não há o que importar.
    await paste(t, s, kSkoobExample);
    expect(find.textContaining('Este arquivo já foi importado hoje'), findsOneWidget);
    expect(find.text('Nada a importar'), findsOneWidget);

    Navigator.of(t.element(find.byType(SkoobReviewPage))).pop();
    await s.settle(t, 6);
    await s.show(t, BookDetailPage(bookId: dom));
    await t.scrollUntilVisible(find.text('Histórico do Skoob'), 400, scrollable: find.byType(Scrollable).first);
    expect(find.byType(SkoobSection), findsOneWidget);
    await s.show(t, SkoobPage(bookId: dom));
    expect(find.textContaining('já tinha decidido tudo'), findsOneWidget);
    expect(find.textContaining('Registro incompleto.'), findsOneWidget);
    await t.tap(find.byTooltip('Opções do registro').first);
    await s.settle(t, 4);
    await t.tap(find.text('Apagar registro'));
    await s.settle(t, 14);
    expect(s.store.snap.skoobOf(dom).length, 2);
    await t.tap(find.text('Desfazer'));
    await s.settle(t, 14);
    expect(s.store.snap.skoobOf(dom).length, 3);
    expect(t.takeException(), isNull);
    await s.close(t);
  });

  testWidgets('um livro duvidoso espera a escolha; um que não existe fica de fora; o arquivo com falta começa desligado', (t) async {
    final s = await Screens.open(t);
    final first = s.ids['Dom Casmurro']!;
    late int second;
    await t.runAsync(() async {
      // Uma segunda edição: já não dá para saber qual é.
      second = await s.db.into(s.db.books).insert(BooksCompanion.insert(
          title: 'Dom Casmurro', authors: const Value('["Machado de Assis"]'), publisher: const Value('Outra Editora'), metadataStatus: 'manual', createdAt: DateTime(2020), updatedAt: DateTime(2020)));
      await s.store.reload();
    });
    await paste(t, s, '''
{"formato":"biblio-skoob","versao":1,"total_de_livros":3,"livros":[
 {"titulo":"Dom Casmurro","autor":"Machado de Assis","total_de_registros":1,"registros":[{"pagina":5,"comentario":"Um"}]},
 {"titulo":"Livro Que Não Existe Zz","autor":"Ninguém","total_de_registros":1,"registros":[{"pagina":6}]},
 {"titulo":"A Hora da Estrela","autor":"Clarice Lispector","total_de_registros":4,"registros":[{"pagina":7}]}]}''');
    expect(find.text('Nada a importar'), findsOneWidget, reason: 'nada entra sem certeza');
    expect(find.text('Não dá para ter certeza de qual é. É um destes?'), findsOneWidget);
    await t.tap(find.textContaining('Outra Editora'));
    await s.settle(t, 4);
    expect(find.text('Vai para o livro que você escolheu'), findsOneWidget);
    expect(find.text('Importar 1 registro'), findsOneWidget);
    await t.scrollUntilVisible(find.textContaining('O arquivo diz que este livro tem 4 registros'), 200, scrollable: find.byType(Scrollable).first);
    expect(find.text('Não encontrei este livro na sua biblioteca.', skipOffstage: false), findsOneWidget);
    await t.tap(find.text('Importar 1 registro'));
    await s.settle(t, 4);
    expect(find.textContaining('2 livros do arquivo ficam de fora'), findsOneWidget);
    await save(t, s);
    expect((s.store.snap.skoobOf(first).length, s.store.snap.skoobOf(second).length, s.store.snap.skoob.length), (0, 1, 1));
    await s.close(t);
  });

  testWidgets('um texto que não serve diz por quê e não abre a conferência', (t) async {
    final s = await Screens.open(t);
    await paste(t, s, kSkoobExample.substring(0, 700));
    expect(find.byType(SkoobReviewPage), findsNothing);
    expect(find.textContaining('O arquivo está cortado'), findsOneWidget);
    await s.close(t);
  });

  testWidgets('talvez repetido: mostra os dois e respeita a escolha', (t) async {
    final s = await Screens.open(t);
    final id = s.ids['Dom Casmurro']!;
    await t.runAsync(() async {
      await s.store.importSkoob({id: [const SkoobRecord(day: '2020-01-01', page: 9, comment: 'Uma frase inteira, com fim')]}, hash: 'x');
      await s.store.reload();
    });
    await paste(t, s, '''
{"formato":"biblio-skoob","versao":1,"livros":[{"titulo":"Dom Casmurro","autor":"Machado de Assis","total_de_registros":1,
"registros":[{"data":"2020-01-01","pagina":9,"comentario":"Uma frase inteira","incompleto":true}]}]}''');
    expect(find.text('Parece este, que já está no Biblio:'), findsOneWidget);
    expect(find.text('Nada a importar'), findsOneWidget);
    await t.ensureVisible(find.text('Importar mesmo assim'));
    await s.settle(t, 2);
    await t.tap(find.text('Importar mesmo assim'));
    await s.settle(t, 3);
    expect(find.text('Importar 1 registro'), findsOneWidget);
    await s.close(t);
  });
}
