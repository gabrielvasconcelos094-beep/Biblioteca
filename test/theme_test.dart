// O que se lê, se lê bem: contraste WCAG de todas as paletas e das telas que
// pegam a cor do livro.
import 'package:biblioteca/core/book_tint.dart';
import 'package:biblioteca/core/cloth.dart';
import 'package:biblioteca/core/theme.dart';
import 'package:biblioteca/core/widgets.dart' show CountLabel;
import 'package:biblioteca/data/app_database.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final p in kPalettes) {
    test('${p.name}: textos e ícones legíveis no fundo, no cartão e nos campos', () {
      void reads(String what, Color c, Color on, double min) =>
          expect(contrastOf(c, on), greaterThanOrEqualTo(min), reason: '$what em ${p.name}');
      for (final (where, on) in [('fundo', p.background), ('cartão', p.card), ('campo', p.sunken)]) {
        reads('texto no $where', p.text, on, 7);
        reads('texto de apoio no $where', p.muted, on, 4.5);
        reads('cor do tema no $where', p.accent, on, 4.5);
        reads('erro no $where', p.danger, on, 4.5);
        reads('certo no $where', p.ok, on, 4.5);
        reads('atenção no $where', p.warn, on, 4.5);
      }
      reads('barras no cartão', p.mark, p.card, 3);
      for (final (where, on) in [('chip', p.card), ('chip escolhido', p.chosen)]) {
        reads('nome no $where', p.text, on, 4.5);
        reads('quantidade no $where', Color.alphaBlend(p.text.withValues(alpha: CountLabel.ink), on), on, 4.5);
      }
      for (final (where, on) in [('cor do tema', p.primary), ('cabeçalho', p.header), ('cor funda', p.primaryDark)]) {
        reads('branco na $where', p.onPrimary, on, 4.5);
        reads('apoio na $where', p.soft, on, 4.5);
        final weave = Color.alphaBlend(p.clothInk(on), on);
        reads('branco no tecido da $where', p.onPrimary, weave, 4.5);
        reads('apoio no tecido da $where', p.soft, weave, 4.5);
      }
    });
  }

  test('cada tema tem o seu tecido, e nenhum id se repete', () {
    expect({for (final p in kPalettes) p.id}, hasLength(kPalettes.length));
    final weaves = [for (final p in kPalettes) p.weave];
    expect(weaves, isNot(contains(Weave.none)));
    expect(weaves.toSet().length, greaterThanOrEqualTo(kPalettes.length - 2), reason: 'só o quadriculado e a letra do logotipo servem a dois');
  });

  test('o tom só muda onde precisa, e o matiz fica', () {
    final ocean = paletteById('ocean'), teal = paletteById('teal');
    expect(ocean.accent, ocean.primary);
    expect(teal.accent, isNot(teal.primary));
    expect(HSLColor.fromColor(teal.accent).hue, closeTo(HSLColor.fromColor(teal.primary).hue, 2));
    expect(teal.mark, teal.primary);
  });

  final range = [
    for (var h = 0.0; h < 360; h += 15)
      for (final s in const [0.0, .3, .7, 1.0])
        for (final l in const [.05, .2, .35, .5, .65, .8, .95]) HSLColor.fromAHSL(1, h, s, l).toColor(),
  ];

  test('sobre a cor de qualquer capa, o texto branco e o de apoio se leem', () {
    for (final p in [kPalettes.first, paletteById('lamp'), paletteById('amoled')]) {
      for (final c in range) {
        final top = Color.lerp(bookInk(_book(c), p), Colors.white, .07)!;
        expect(contrastOf(Color.lerp(top, Colors.white, .7)!, top), greaterThanOrEqualTo(4.5), reason: '$c em ${p.name}');
      }
    }
  });

  test('título de lombada: claro ou escuro, sempre com contraste', () {
    for (final c in range) {
      expect(contrastOf(inkOn(c), c), greaterThanOrEqualTo(4.1), reason: '$c');
    }
  });
}

BookRow _book(Color c) => BookRow(
    id: 1, title: 'Livro', coverColor: c.toARGB32(), authors: '[]', translators: '[]', metadataStatus: 'manual', userEditedFields: '[]',
    createdAt: DateTime(2026), updatedAt: DateTime(2026), wishlist: false, acquisition: 'owned');
