import 'package:biblioteca/core/prefs.dart';
import 'package:biblioteca/data/app_database.dart';
import 'package:biblioteca/domain/page_text.dart';
import 'package:biblioteca/domain/review.dart';
import 'package:biblioteca/features/notes/memorize_page.dart';
import 'package:biblioteca/features/notes/note_edit_page.dart';
import 'package:biblioteca/features/notes/note_page.dart';
import 'package:biblioteca/features/notes/note_tile.dart';
import 'package:biblioteca/features/notes/photo_text_page.dart';
import 'package:biblioteca/features/notes/quote_card_page.dart';
import 'package:biblioteca/features/notes/review_page.dart';
import 'package:biblioteca/services/notifications.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/sample_page.dart';
import 'support/screens.dart';

void main() {
  NoteRow note(Screens s, String part) => s.store.snap.notes.firstWhere((n) => n.body.contains(part));

  Future<void> tap(WidgetTester t, Screens s, Finder f, [int n = 4]) async {
    await t.ensureVisible(f);
    await t.pump();
    await t.tap(f);
    await s.settle(t, n);
  }

  testWidgets('revisão: esquecer volta no fim da sessão; “voltar uma” desfaz tudo', (t) async {
    final s = await Screens.open(t);
    final a = note(s, 'Casmurro não está'), b = note(s, 'Quem conta');
    await s.show(t, ReviewPage(ids: [a.id, b.id]));
    // O trecho aparece com lacunas; nada foi respondido ainda.
    expect(find.text('Lembrei'), findsNothing);
    await tap(t, s, find.text('Mostrar'));
    await tap(t, s, find.text('Esqueci'));
    var x = note(s, 'Casmurro não está');
    expect((x.reviewLevel, x.reviewedAt != null), (1, true));
    expect(x.nextReviewAt!.isAfter(DateTime.now()), isTrue);

    await tap(t, s, find.byTooltip('Voltar uma'));
    x = note(s, 'Casmurro não está');
    expect((x.reviewLevel, x.nextReviewAt), (a.reviewLevel, a.nextReviewAt));

    await tap(t, s, find.text('Mostrar'));
    await tap(t, s, find.text('Esqueci'));
    await tap(t, s, find.text('Mostrar'));
    expect(find.textContaining('Só temos a versão dele'), findsOneWidget);
    await tap(t, s, find.text('Lembrei'));
    // A esquecida reaparece, e agora já não muda a data.
    await tap(t, s, find.text('Mostrar'));
    expect(find.text('Lembrei'), findsNothing);
    await tap(t, s, find.text('Seguir'));
    expect(find.text('Revisão feita'), findsOneWidget);
    expect(find.textContaining('2 notas em dia, 1 de primeira'), findsOneWidget);
    expect((note(s, 'Casmurro não está').reviewLevel, note(s, 'Quem conta').reviewLevel), (1, 2));
    await s.close(t);
  });

  testWidgets('passeio ao acaso não mexe nas datas', (t) async {
    final s = await Screens.open(t);
    final a = note(s, 'Casmurro não está');
    await s.show(t, ReviewPage(ids: [a.id], practice: true));
    await tap(t, s, find.text('Mostrar'));
    await tap(t, s, find.text('Próxima'));
    expect(find.text('Fim do passeio'), findsOneWidget);
    expect(note(s, 'Casmurro não está'), a);
    await s.close(t);
  });

  testWidgets('escrever: pergunta com resposta, e texto pela metade que volta', (t) async {
    final s = await Screens.open(t);
    final book = s.ids['Crime e Castigo']!;
    await s.show(t, NoteEditPage(bookId: book, page: 200));
    await tap(t, s, find.text('Pergunta'));
    await t.enterText(find.byType(TextField).at(0), 'O que o sonho anuncia?');
    await t.enterText(find.byType(TextField).at(1), 'O crime.');
    // Uma ligação no meio: o app vai para segundo plano e é fechado.
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await s.settle(t, 4);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await s.show(t, const SizedBox());
    await s.settle(t, 3);

    await s.show(t, NoteEditPage(bookId: book));
    expect(find.text('O que o sonho anuncia?'), findsOneWidget);
    expect(find.text('Este texto tinha ficado pela metade.'), findsOneWidget);
    await tap(t, s, find.text('Guardar'), 6);
    final n = note(s, 'O que o sonho anuncia');
    expect((n.kind, n.page, n.bookId), ('question', 200, book));
    expect(splitQuestion(n.body).answer, 'O crime.');
    expect(s.store.setting('note_draft'), isNull);
    await t.pump(const Duration(seconds: 6));
    await s.close(t);
  });

  testWidgets('o que se escreve é guardado enquanto se escreve; o que se apagou não volta', (t) async {
    final s = await Screens.open(t);
    final book = s.ids['Crime e Castigo']!;
    await s.show(t, NoteEditPage(bookId: book));
    await t.enterText(find.byType(TextField).first, 'A neve cobria a rua');
    await t.pump(const Duration(seconds: 2));
    await s.settle(t, 3);
    await s.show(t, const SizedBox()); // o celular apagou: nada avisou o app
    await s.show(t, NoteEditPage(bookId: book));
    expect(find.text('A neve cobria a rua'), findsOneWidget);
    await t.pump(const Duration(seconds: 6));

    await t.enterText(find.byType(TextField).first, '');
    await s.show(t, const SizedBox());
    await s.settle(t, 3);
    expect(s.store.setting('note_draft'), isNull);
    await s.show(t, NoteEditPage(bookId: book));
    expect(find.text('Este texto tinha ficado pela metade.'), findsNothing);
    await s.close(t);
  });

  testWidgets('trocar o livro da nota troca a página sugerida, não a escrita', (t) async {
    final s = await Screens.open(t);
    final book = s.ids['Crime e Castigo']!;
    Finder page(String v) => find.widgetWithText(TextField, v);
    Future<void> change(String title) async {
      await tap(t, s, find.byIcon(Icons.expand_more));
      await t.enterText(find.byType(TextField).last, title);
      await s.settle(t, 3);
      await tap(t, s, find.text(title).last);
    }

    await s.show(t, NoteEditPage(bookId: book, page: 262));
    expect(page('262'), findsOneWidget);
    await change('Dom Casmurro'); // já lido
    expect(page('262'), findsNothing);
    await t.enterText(find.byType(TextField).last, '31');
    await change('Crime e Castigo');
    expect(page('31'), findsOneWidget);
    await s.close(t);
  });

  testWidgets('foto da página: tocar na primeira e na última palavra', (t) async {
    final s = await Screens.open(t);
    late (String, PhotoText) photo;
    await t.runAsync(() async => photo = await samplePage(s.dir));
    PagePassage? got;
    await s.show(
        t,
        Builder(
          builder: (context) => TextButton(
            onPressed: () async => got = await Navigator.of(context).push<PagePassage>(
                MaterialPageRoute(builder: (_) => PhotoTextPage(path: photo.$1, read: (_) async => photo.$2))),
            child: const Text('abrir'),
          ),
        ));
    await tap(t, s, find.text('abrir'), 8);
    final text = photo.$2;
    final box = t.getRect(find.byWidgetPredicate((w) => w is CustomPaint && w.painter.runtimeType.toString() == '_MarkPainter'));
    Offset at(String w) => box.topLeft + text.words.firstWhere((x) => x.text == w).box.center * (box.width / text.size.width);
    expect(t.widget<FilledButton>(find.widgetWithText(FilledButton, 'Usar este trecho')).onPressed, isNull);
    await t.tapAt(at('bairro,'));
    await t.pump();
    await t.tapAt(at('mentou-me,'));
    await s.settle(t, 2);
    await tap(t, s, find.text('Usar este trecho'), 6);
    expect(got, (text: 'bairro, que eu conheço de vista e de chapéu. Cumprimentou-me,', page: 14));
    await s.close(t);
  });

  testWidgets('lista: filtros, busca pelo autor e apagar com desfazer', (t) async {
    final s = await Screens.open(t);
    await s.show(t, const Scaffold(body: MemorizePage()));
    await tap(t, s, find.text('Favoritas  2'));
    expect(find.byType(NoteTile), findsNWidgets(2));
    await tap(t, s, find.text('Todas'));
    await tap(t, s, find.byTooltip('Buscar nas notas'));
    await t.enterText(find.byType(TextField), 'machado vulgo');
    await s.settle(t, 2);
    expect(find.byType(NoteTile), findsOneWidget);
    FocusManager.instance.primaryFocus?.unfocus();
    await tap(t, s, find.byType(NoteTile), 6);
    expect(find.byType(NotePage), findsOneWidget);
    await tap(t, s, find.byTooltip('Mais opções'));
    await tap(t, s, find.text('Apagar a nota'), 8);
    expect(s.store.snap.notes.any((n) => n.body.contains('vulgo')), isFalse);
    await tap(t, s, find.text('Desfazer'), 6);
    expect(note(s, 'vulgo').liked, isTrue);
    await t.pump(const Duration(seconds: 8));
    await s.close(t);
  });

  testWidgets('imagem do trecho: a letra encolhe até caber; texto enorme é avisado', (t) async {
    final s = await Screens.open(t);
    late int long;
    await t.runAsync(() async {
      long = await s.store.addNote(s.ids['Dom Casmurro']!, List.filled(60, 'uma frase comprida que se repete').join(' '));
      await s.store.reload();
    });
    await s.show(t, QuoteCardPage(noteId: note(s, 'Casmurro não está').id));
    for (final look in ['Estante', 'Capa', 'Cor do livro', 'Página']) {
      await tap(t, s, find.text(look));
      expect(find.textContaining('não coube'), findsNothing, reason: look);
    }
    await s.show(t, QuoteCardPage(key: const ValueKey('longa'), noteId: long));
    await s.settle(t, 4);
    expect(find.textContaining('não coube'), findsOneWidget);
    await s.close(t);
  });

  test('ajuste da letra: maior que cabe, sem partir palavra', () {
    TestWidgetsFlutterBinding.ensureInitialized();
    const style = TextStyle(height: 1.2);
    final a = fitText('curto', style, const Size(300, 300), max: 30);
    expect((a.size, a.cut), (30, false));
    final b = fitText(List.filled(40, 'palavra').join(' '), style, const Size(300, 300), max: 30);
    expect(b.cut, isFalse);
    expect(b.size, inExclusiveRange(12.5, 30));
    expect(fitText(List.filled(400, 'palavra').join(' '), style, const Size(300, 300)).cut, isTrue);
  });

  testWidgets('avisos de revisão: um por dia com nota, sem texto quando há senha', (t) async {
    final s = await Screens.open(t);
    await t.runAsync(() async {
      expect(reviewNotices(s.store, DateTime.now()), isEmpty);
      await s.store.setReviewReminder(true, 8 * 60);
      await s.store.reload();
      final now = DateTime.now(), morning = DateTime(now.year, now.month, now.day, 7);
      final list = reviewNotices(s.store, morning);
      expect(list, hasLength(7));
      expect(list.first.at, DateTime(now.year, now.month, now.day, 8));
      expect(list.first.title, matches(RegExp(r'^\d+ notas para rever$')));
      expect(reviewNotices(s.store, DateTime(now.year, now.month, now.day, 9)).first.at, DateTime(now.year, now.month, now.day + 1, 8));
      await s.store.putSetting('lock_enabled', '1');
      await s.store.reload();
      expect(reviewNotices(s.store, morning).first.body, 'Toque para abrir a revisão.');
    });
    await s.close(t);
  });
}
