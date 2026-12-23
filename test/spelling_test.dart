// A correção de uma palavra das notas: sugestões ao lado dela, na barra de
// copiar e colar.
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
}
