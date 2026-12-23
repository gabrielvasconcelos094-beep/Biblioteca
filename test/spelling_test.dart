// O corretor das notas: no idioma do livro, também para o texto que a foto de uma
// página trouxe, com as sugestões ao lado da palavra, na barra de copiar e colar.
import 'dart:async';

import 'package:biblioteca/core/spelling.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Conhece as palavras erradas de antemão.
class _Checker implements SpellCheckService {
  final Map<String, List<String>> wrong;
  const _Checker(this.wrong);
  @override
  Future<List<SuggestionSpan>?> fetchSpellCheckSuggestions(Locale locale, String text) async => [
        for (final MapEntry(:key, :value) in wrong.entries)
          if (text.contains(key)) SuggestionSpan(TextRange(start: text.indexOf(key), end: text.indexOf(key) + key.length), value),
      ];
}

void main() {
  late TextEditingController text;

  Future<void> type(WidgetTester t, String value) async {
    text = TextEditingController();
    await t.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Padding(
          padding: const EdgeInsets.only(top: 200),
          child: TextField(
            controller: text,
            maxLines: 3,
            spellCheckConfiguration: const SpellCheckConfiguration(
                spellCheckService: _Checker({'cazinha': ['casinha', 'cozinha'], 'Bentinhu': []}), spellCheckSuggestionsToolbarBuilder: correctionBar),
          ),
        ),
      ),
    ));
    await t.enterText(find.byType(TextField), value);
    await t.pumpAndSettle();
  }

  /// Toca no meio da palavra.
  Future<void> touch(WidgetTester t, String word) async {
    final box = t.state<EditableTextState>(find.byType(EditableText)).renderEditable;
    final at = text.text.indexOf(word) + word.length ~/ 2;
    await t.tapAt(box.localToGlobal(box.getLocalRectForCaret(TextPosition(offset: at)).center));
    await t.pumpAndSettle();
  }

  testWidgets('tocar na palavra mostra as sugestões, e escolher troca só ela', (t) async {
    await type(t, 'uma cazinha azul');
    await touch(t, 'cazinha');
    expect(find.text('casinha'), findsOneWidget);
    expect(find.text('cozinha'), findsOneWidget);
    final word = t.getRect(find.byType(EditableText));
    expect(t.getRect(find.text('casinha')).bottom, lessThanOrEqualTo(word.top + 1), reason: 'não cobre a palavra');
    await t.tap(find.text('casinha'));
    await t.pumpAndSettle();
    expect(text.text, 'uma casinha azul');
    expect(find.text('cozinha'), findsNothing);
  });

  testWidgets('apagar leva junto o espaço que sobraria', (t) async {
    await type(t, 'uma cazinha azul');
    await touch(t, 'cazinha');
    await t.tap(find.text('Apagar'));
    await t.pumpAndSettle();
    expect(text.text, 'uma azul');
    await type(t, 'cazinha azul');
    await touch(t, 'cazinha');
    await t.tap(find.text('Apagar'));
    await t.pumpAndSettle();
    expect(text.text, 'azul');
  });

  testWidgets('palavra sem sugestão (um nome): nada aparece', (t) async {
    await type(t, 'disse Bentinhu ontem');
    await touch(t, 'Bentinhu');
    expect(find.text('Apagar'), findsNothing);
  });

  group('no idioma do livro', () {
    late List<(String, String)> asked;
    late TextEditingController note;
    Completer<void>? hold;

    /// O corretor de um celular com inglês e francês.
    setUp(() {
      asked = [];
      hold = null;
      note = TextEditingController();
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(const MethodChannel('br.app.biblioteca/device'), (call) async {
        final language = call.arguments['language'] as String, text = call.arguments['text'] as String;
        asked.add((language, text));
        await hold?.future;
        // O que cada um conhece; o resto ele estranha.
        final known = {'en': 'it was the snow general', 'fr': 'le chat est la neige', 'pt-BR': 'a neve era geral'}[language]?.split(' ');
        if (known == null) return null;
        return [
          for (final w in RegExp(r'[a-z]+\.?', caseSensitive: false).allMatches(text))
            if (!known.contains(w[0]!.toLowerCase()))
              {
                'at': w.start,
                'length': w[0]!.length,
                'words': <String>[known.contains(w[0]!.toLowerCase().replaceAll('.', '')) ? w[0]!.replaceAll('.', '') : 'outra'],
              },
        ];
      });
    });
    tearDown(() => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('br.app.biblioteca/device'), null));

    Future<void> show(WidgetTester t, List<String?> languages) async {
      t.platformDispatcher.nativeSpellCheckServiceDefinedTestValue = true;
      addTearDown(t.platformDispatcher.clearNativeSpellCheckServiceDefined);
      await t.pumpWidget(MaterialApp(
        home: Scaffold(
          body: Spelled(text: note, languages: languages, builder: (_, spelling) => TextField(controller: note, spellCheckConfiguration: spelling)),
        ),
      ));
      await t.pump(const Duration(milliseconds: 600));
      await t.pump();
    }

    List<String> marked(WidgetTester t) {
      final r = t.state<EditableTextState>(find.byType(EditableText)).spellCheckResults;
      return [for (final x in r?.suggestionSpans ?? const <SuggestionSpan>[]) x.range.textInside(r!.spellCheckedText)];
    }

    testWidgets('confere a nota antiga e o texto da foto, que não vêm do teclado', (t) async {
      note.text = 'It was genrall';
      await show(t, ['en']);
      expect(marked(t), ['genrall']);
      note.text = 'It was genrall\nthe snow was genral'; // o que a foto acrescenta
      await t.pump(const Duration(milliseconds: 600));
      await t.pump();
      expect(asked.last, ('en', note.text));
      expect(marked(t), ['genrall', 'genral']);
    });

    testWidgets('trocar o livro troca o idioma, e o que não tem corretor fica sem marcas', (t) async {
      note.text = 'chatt snow';
      await show(t, ['fr']);
      expect(marked(t), ['chatt', 'snow']);
      await show(t, ['en']);
      expect(marked(t), ['chatt']);
      await show(t, ['el']);
      expect(marked(t), isEmpty);
      await show(t, [null]);
      expect(asked.last.$1, 'en-US', reason: 'sem idioma, vale o do app');
    });

    testWidgets('o trecho traduzido de um livro estrangeiro não fica todo sublinhado', (t) async {
      note.text = 'A neve era gerall';
      await show(t, ['fr', 'pt-BR']);
      expect([for (final a in asked) a.$1], ['fr', 'pt-BR']);
      expect(marked(t), ['gerall']);
      note.text = 'Dit is geen Portugees'; // nem num, nem no outro
      await t.pump(const Duration(milliseconds: 600));
      await t.pump();
      expect(marked(t), isEmpty);
    });

    testWidgets('a pontuação fica fora da palavra', (t) async {
      note.text = 'It was general. The snow.';
      await show(t, ['en']);
      expect(marked(t), isEmpty);
      note.text = 'It was the genrall.';
      await t.pump(const Duration(milliseconds: 600));
      await t.pump();
      expect(marked(t), ['genrall']);
    });

    testWidgets('uma pergunta por vez: digitando rápido, só a última espera', (t) async {
      hold = Completer();
      await show(t, ['en']);
      for (final x in ['a', 'a g', 'was genrall']) {
        await t.enterText(find.byType(TextField), x);
      }
      expect(asked, [('en', 'a')]);
      hold!.complete();
      hold = null;
      await t.pump();
      await t.pump();
      expect(asked, [('en', 'a'), ('en', 'was genrall')]);
      expect(marked(t), ['genrall']);
      await t.pump(const Duration(seconds: 7)); // o limite de espera das perguntas
      expect(asked, hasLength(2), reason: 'não pergunta de novo o que já sabe');
    });

    testWidgets('corretor desligado no Android: nada acontece', (t) async {
      note.text = 'genrall';
      await t.pumpWidget(MaterialApp(
        home: Scaffold(
          body: Spelled(text: note, languages: const ['en'], builder: (_, spelling) => TextField(controller: note, spellCheckConfiguration: spelling)),
        ),
      ));
      await t.pump(const Duration(seconds: 1));
      expect(asked, isEmpty);
    });
  });
}
