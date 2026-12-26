// Biblioteca de exemplo para capturas e testes de tela: títulos clássicos,
// leituras, sessões, notas e estantes INVENTADAS (nada vem da referência).
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:biblioteca/core/prefs.dart';
import 'package:biblioteca/core/theme.dart';
import 'package:biblioteca/data/app_database.dart';
import 'package:biblioteca/data/book_repository.dart';
import 'package:biblioteca/data/library_store.dart';
import 'package:biblioteca/domain/days.dart';
import 'package:biblioteca/domain/goals.dart';
import 'package:biblioteca/domain/snapshot.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';

class _B {
  final String title, author, lang, publisher;
  final int year, pages;
  final String? original, translator, series;
  final double? index;
  const _B(this.title, this.author, this.lang, this.publisher, this.year, this.pages,
      {this.original, this.translator, this.series, this.index});
}

const _books = [
  _B('Dom Casmurro', 'Machado de Assis', 'pt', 'Editora Clássica', 2019, 256),
  _B('Memórias Póstumas de Brás Cubas', 'Machado de Assis', 'pt', 'Editora Clássica', 2018, 240),
  _B('O Cortiço', 'Aluísio Azevedo', 'pt', 'Editora do Parque', 1997, 304),
  _B('Vidas Secas', 'Graciliano Ramos', 'pt', 'Editora do Parque', 2015, 176),
  _B('Grande Sertão: Veredas', 'João Guimarães Rosa', 'pt', 'Editora Horizonte', 2019, 560),
  _B('A Hora da Estrela', 'Clarice Lispector', 'pt', 'Editora Horizonte', 2020, 88),
  _B('Capitães da Areia', 'Jorge Amado', 'pt', 'Editora do Parque', 2009, 280),
  _B('Quarto de Despejo', 'Carolina Maria de Jesus', 'pt', 'Editora do Parque', 2014, 200),
  _B('Ensaio sobre a Cegueira', 'José Saramago', 'pt', 'Editora Horizonte', 2020, 312),
  _B('Mensagem', 'Fernando Pessoa', 'pt', 'Editora Clássica', 2012, 120),
  _B('Crime e Castigo', 'Fiódor Dostoiévski', 'pt', 'Editora Horizonte', 2016, 592, original: 'ru', translator: 'Tradutora Exemplo'),
  _B('Cem Anos de Solidão', 'Gabriel García Márquez', 'pt', 'Editora Horizonte', 2018, 448, original: 'es', translator: 'Tradutor Exemplo'),
  _B('L’Étranger', 'Albert Camus', 'fr', 'Éditions Exemple', 1972, 184),
  _B('La Peste', 'Albert Camus', 'fr', 'Éditions Exemple', 1972, 336),
  _B('Madame Bovary', 'Gustave Flaubert', 'fr', 'Éditions Exemple', 2001, 528),
  _B('Le Petit Prince', 'Antoine de Saint-Exupéry', 'fr', 'Éditions Exemple', 1999, 96),
  _B('Candide', 'Voltaire', 'fr', 'Éditions Exemple', 2003, 176),
  _B('Les Fleurs du mal', 'Charles Baudelaire', 'fr', 'Éditions Exemple', 1996, 352),
  _B('Die Verwandlung', 'Franz Kafka', 'de', 'Beispiel Verlag', 1999, 96),
  _B('Der Prozess', 'Franz Kafka', 'de', 'Beispiel Verlag', 2005, 272),
  _B('Siddhartha', 'Hermann Hesse', 'de', 'Beispiel Verlag', 1974, 128),
  _B('Der Steppenwolf', 'Hermann Hesse', 'de', 'Beispiel Verlag', 1974, 288),
  _B('Im Westen nichts Neues', 'Erich Maria Remarque', 'de', 'Beispiel Verlag', 2014, 224),
  _B('Pride and Prejudice', 'Jane Austen', 'en', 'Sample House', 2003, 432),
  _B('Frankenstein', 'Mary Shelley', 'en', 'Sample House', 2018, 280),
  _B('To the Lighthouse', 'Virginia Woolf', 'en', 'Sample House', 2000, 224),
  _B('Moby-Dick', 'Herman Melville', 'en', 'Sample House', 2002, 720),
  _B('Dubliners', 'James Joyce', 'en', 'Sample House', 2000, 256),
  _B('Wuthering Heights', 'Emily Brontë', 'en', 'Sample House', 2003, 416),
  _B('A Study in Scarlet', 'Arthur Conan Doyle', 'en', 'Sample House', 2001, 160, series: 'Sherlock Holmes', index: 1),
  _B('The Sign of Four', 'Arthur Conan Doyle', 'en', 'Sample House', 2001, 176, series: 'Sherlock Holmes', index: 2),
  _B('The Hound of the Baskervilles', 'Arthur Conan Doyle', 'en', 'Sample House', 2001, 208, series: 'Sherlock Holmes', index: 5),
];

/// Onde e quando cada obra foi escrita; as três de Sherlock Holmes ficam sem, de propósito.
const _origins = {
  'Dom Casmurro': ('BR', 1899),
  'Memórias Póstumas de Brás Cubas': ('BR', 1881),
  'O Cortiço': ('BR', 1890),
  'Vidas Secas': ('BR', 1938),
  'Grande Sertão: Veredas': ('BR', 1956),
  'A Hora da Estrela': ('BR', 1977),
  'Capitães da Areia': ('BR', 1937),
  'Quarto de Despejo': ('BR', 1960),
  'Ensaio sobre a Cegueira': ('PT', 1995),
  'Mensagem': ('PT', 1934),
  'Crime e Castigo': ('RU', 1866),
  'Cem Anos de Solidão': ('CO', 1967),
  'L’Étranger': ('FR', 1942),
  'La Peste': ('FR', 1947),
  'Madame Bovary': ('FR', 1856),
  'Le Petit Prince': ('US', 1943),
  'Candide': ('FR', 1759),
  'Les Fleurs du mal': ('FR', 1857),
  'Die Verwandlung': ('CZ', 1912),
  'Der Prozess': ('CZ', 1915),
  'Siddhartha': ('CH', 1922),
  'Der Steppenwolf': ('CH', 1927),
  'Im Westen nichts Neues': ('DE', 1928),
  'Pride and Prejudice': ('GB', 1813),
  'Frankenstein': ('GB', 1818),
  'To the Lighthouse': ('GB', 1927),
  'Moby-Dick': ('US', 1851),
  'Dubliners': ('IE', 1914),
  'Wuthering Heights': ('GB', 1847),
};

/// Classificações, pelos códigos do vocabulário; Siddhartha e as de Sherlock Holmes
/// ficam sem nenhuma, de propósito.
const kSampleClasses = {
  'Dom Casmurro': 'ficcao romance romance_psicologico realismo l_brasileira memoria amor nao_confiavel',
  'Memórias Póstumas de Brás Cubas': 'ficcao romance realismo l_brasileira memoria morte nao_confiavel satira metaficcao',
  'O Cortiço': 'ficcao romance romance_social naturalismo l_brasileira desigualdade urbanizacao trabalho onisciente',
  'Vidas Secas': 'ficcao romance_social romance_30 regionalismo l_brasileira fome familia migracao sertao indireto_livre',
  'Grande Sertão: Veredas': 'ficcao romance modernismo_brasileiro regionalismo l_brasileira memoria amor violencia sertao experimentalismo oral neologismos',
  'A Hora da Estrela': 'ficcao novela modernismo_brasileiro l_brasileira identidade solidao desigualdade metaficcao',
  'Capitães da Areia': 'ficcao romance_social romance_30 regionalismo l_brasileira infancia desigualdade violencia amizade',
  'Quarto de Despejo': 'nao_ficcao diario testemunho periferica l_afro_brasileira fome trabalho maternidade autobiografica primeira_pessoa',
  'Ensaio sobre a Cegueira': 'ficcao romance distopia contemporanea l_portuguesa violencia poder alegoria',
  'Mensagem': 'ficcao poesia modernismo l_portuguesa mitologia',
  'Crime e Castigo': 'ficcao romance_psicologico realismo l_russa justica solidao existencia_tema realismo_psicologico',
  'Cem Anos de Solidão': 'ficcao saga_familiar realismo_magico boom l_hispano_americana memoria solidao familia tempo',
  'L’Étranger': 'ficcao novela existencialismo absurdo l_francesa existencia_tema morte solidao primeira_pessoa',
  'La Peste': 'ficcao romance existencialismo l_francesa existencia_tema morte epidemia alegoria',
  'Madame Bovary': 'ficcao romance realismo l_francesa amor casamento traicao indireto_livre',
  'Le Petit Prince': 'ficcao fabula livro_ilustrado infantil l_francesa infancia amizade alegoria',
  'Candide': 'ficcao novela iluminismo l_francesa satira ironia',
  'Les Fleurs du mal': 'ficcao lirica simbolismo l_francesa morte amor',
  'Die Verwandlung': 'ficcao novela modernismo expressionismo l_alema identidade familia solidao alegoria',
  'Der Prozess': 'ficcao romance modernismo l_alema justica poder existencia_tema alegoria',
  'Der Steppenwolf': 'ficcao romance_psicologico modernismo l_alema solidao identidade existencia_tema',
  'Im Westen nichts Neues': 'ficcao romance l_alema guerra morte amizade',
  'Pride and Prejudice': 'ficcao romance_costumes l_britanica amor familia casamento satira ironia',
  'Frankenstein': 'ficcao romance gotico ficcao_cientifica romantismo l_britanica ciencia solidao',
  'To the Lighthouse': 'ficcao romance modernismo l_britanica memoria tempo familia fluxo',
  'Moby-Dick': 'ficcao romance aventura l_estadunidense mar animais',
  'Dubliners': 'ficcao conto modernismo l_irlandesa morte',
  'Wuthering Heights': 'ficcao romance gotico romantismo l_britanica amor violencia',
};

String _isbn(String lang, int i) {
  final base = '${switch (lang) { 'pt' => '97885', 'fr' => '97820', 'de' => '97831', _ => '97801' }}${(4000000 + i * 7919).toString().padLeft(7, '0')}';
  var sum = 0;
  for (var k = 0; k < 12; k++) {
    sum += int.parse(base[k]) * (k.isEven ? 1 : 3);
  }
  return '$base${(10 - sum % 10) % 10}';
}

/// Preenche [db]. Com [covers] (pasta das capas), desenha capas para a maioria
/// dos livros. Devolve título → id.
Future<Map<String, int>> fillSampleLibrary(AppDatabase db, LibraryStore store, {Directory? covers, DateTime? now}) async {
  final repo = BookRepository(db);
  final n = now ?? DateTime.now();
  final rnd = math.Random(7);
  final ids = <String, int>{};
  for (var i = 0; i < _books.length; i++) {
    final b = _books[i];
    final id = await repo.insert(BookDraft(
      isbn13: _isbn(b.lang, i),
      title: b.title,
      authors: [b.author],
      publisher: b.publisher,
      publishedYear: b.year,
      pageCount: b.pages,
      languageCode: b.lang,
      originalLanguage: b.original,
      translators: b.translator == null ? const [] : [b.translator!],
      seriesName: b.series,
      seriesIndex: b.index,
      originCountry: _origins[b.title]?.$1,
      originalYear: _origins[b.title]?.$2,
      status: MetadataStatus.complete,
    ), now: n);
    ids[b.title] = id;
    if (covers != null && i % 7 != 5) {
      final f = await drawCover(covers, id, b.title, b.author, i);
      await repo.setCover(id, f);
    }
  }

  // lidos: espalhados pelos dois últimos anos, com sessões e páginas do dia
  final done = [
    'Dom Casmurro', 'O Cortiço', 'Vidas Secas', 'A Hora da Estrela', 'Capitães da Areia', 'Quarto de Despejo',
    'L’Étranger', 'La Peste', 'Le Petit Prince', 'Candide', 'Die Verwandlung', 'Siddhartha', 'Im Westen nichts Neues',
    'Frankenstein', 'To the Lighthouse', 'Dubliners', 'A Study in Scarlet', 'The Sign of Four', 'Mensagem',
  ];
  for (var i = 0; i < done.length; i++) {
    final id = ids[done[i]]!;
    final pages = _books.firstWhere((b) => b.title == done[i]).pages;
    final end = addDays(n, -(6 + i * 19)).add(const Duration(hours: 21));
    final days = 3 + rnd.nextInt(8);
    await store.setStatus(id, BookStatus.reading, now: addDays(end, -days));
    var page = 0;
    for (var d = 0; d < days; d++) {
      final to = math.min(pages, page + (pages / days).ceil());
      if (to <= page) break;
      final at = addDays(end, -days + d).add(Duration(hours: d.isEven ? 21 : 8));
      await store.addSession(id, startedAt: at, seconds: ((to - page) * (70 + rnd.nextInt(50))), startPage: page, endPage: to);
      page = to;
    }
    await store.setStatus(id, BookStatus.done, now: end.add(const Duration(minutes: 90)));
    await store.setRating(id, [4.0, 5.0, 3.5, 4.5, 5.0, 3.0][i % 6]);
  }

  // em andamento
  Future<void> reading(String t, int started, List<(int, int, int)> sessions) async {
    final id = ids[t]!;
    await store.setStatus(id, BookStatus.reading, now: addDays(n, -started));
    for (final (daysAgo, from, to) in sessions) {
      await store.addSession(id,
          startedAt: addDays(n, -daysAgo).add(const Duration(hours: 20, minutes: 30)), seconds: (to - from) * 88, startPage: from, endPage: to);
    }
  }

  await reading('Crime e Castigo', 12, [(11, 0, 48), (9, 48, 92), (6, 92, 141), (3, 141, 188), (1, 188, 232)]);
  await reading('Der Steppenwolf', 5, [(4, 0, 34), (2, 34, 71)]);
  await reading('Madame Bovary', 60, [(58, 0, 40), (50, 40, 96)]);
  await store.setStatus(ids['Madame Bovary']!, BookStatus.paused);
  await store.setStatus(ids['Moby-Dick']!, BookStatus.reading, now: addDays(n, -200));
  await store.setStatus(ids['Moby-Dick']!, BookStatus.gaveUp, now: addDays(n, -170));
  await store.setStatus(ids['The Hound of the Baskervilles']!, BookStatus.wishlist);
  await store.setStatus(ids['Wuthering Heights']!, BookStatus.wishlist);

  // estantes
  final sala = await store.createBookcase('Sala', 'SA');
  final quarto = await store.createBookcase('Quarto', 'QU');
  final a1 = await store.addShelf(sala, 'A1', up: true);
  final a2 = await store.addShelf(sala, 'A2');
  await store.shapeBookcase(sala, add: ['A3', 'B1'], up: true);
  await store.reload();
  final b1 = store.snap.shelves.firstWhere((x) => x.label == 'B1').id;
  final q1 = await store.addShelf(quarto, '1');
  final order = ids.keys.toList();
  for (var i = 0; i < 28; i++) {
    if (i == 26) continue;
    await store.assignLocation(ids[order[i]]!, i < 13 ? a1 : (i < 19 ? a2 : (i < 23 ? b1 : q1)));
  }
  await store.setLastShelfId(a2);

  // notas, tags, coleções, empréstimo, compra
  final cc = ids['Crime e Castigo']!;
  await store.addNote(cc, 'O homem se acostuma a tudo, e isso talvez seja o que ele tem de pior.', page: 112, now: addDays(n, -6));
  await store.addNote(cc, 'Reparar em como o calor da cidade aparece sempre que ele está prestes a decidir.', kind: 'thought', page: 143, now: addDays(n, -3));
  await store.addNote(ids['Dom Casmurro']!, 'A dúvida é a verdadeira narradora do livro.', kind: 'thought', page: 201, now: addDays(n, -8));
  // Machado de Assis, 1899: domínio público.
  final cas = await store.addNote(
      ids['Dom Casmurro']!, 'Não consultes dicionários. Casmurro não está aqui no sentido que eles lhe dão, mas no que lhe pôs o vulgo de homem calado e metido consigo.',
      page: 14, now: addDays(n, -12));
  await store.toggleLike(cas, true);
  await store.saveReview(cas, level: 3, reviewedAt: addDays(n, -8), nextAt: addDays(n, -1));
  final ask = await store.addNote(ids['Dom Casmurro']!, 'Quem conta a história, e por que isso importa?\n\nO próprio Bento, já velho. Só temos a versão dele.', kind: 'question', now: addDays(n, -9));
  await store.saveReview(ask, level: 1, reviewedAt: addDays(n, -2), nextAt: addDays(n, -1));
  await store.addNote(ids['Siddhartha']!, 'Procurar significa ter um objetivo; encontrar significa estar livre.', page: 140, now: addDays(n, -80));
  await store.addNote(ids['La Peste']!, 'On s’aperçoit que la fatigue est une forme de folie.', page: 87, now: addDays(n, -90));
  final notes = await db.select(db.notes).get();
  await store.toggleLike(notes.first.id, true);
  await store.setBookTags(cc, ['clássico russo', 'relido com calma']);
  await store.setBookTags(ids['La Peste']!, ['clube de leitura']);
  await store.setBookTags(ids['Vidas Secas']!, ['clube de leitura', 'sertão']);
  final code = {for (final x in await db.select(db.tags).get()) if (x.code != null) x.code!: x.id};
  await store.changeTags({
    for (final e in kSampleClasses.entries) ids[e.key]!: (add: {for (final c in e.value.split(' ')) code[c]!}, remove: const <int>{}),
  });
  final col = await store.createCollection('Prateleira de poesia');
  await store.setBookCollections(ids['Mensagem']!, {col});
  await store.setBookCollections(ids['Les Fleurs du mal']!, {col});
  await store.lend(ids['Capitães da Areia']!, 'Marina', at: addDays(n, -20));
  await store.updateBook(ids['Pride and Prejudice']!, const BooksCompanion(acquisition: Value('purchased'), price: Value(49.9)));

  await store.saveYearGoal(YearGoal(
    year: n.year,
    books: 24,
    bookIds: [cc, ids['Der Steppenwolf']!, ids['Der Prozess']!, ids['Pride and Prejudice']!, ids['Mensagem']!],
    setAt: DateTime(n.year, 1, 2),
  ));
  await store.reload();
  return ids;
}

const _inks = [
  (Color(0xFF1F3A5F), Color(0xFFE9B44C)),
  (Color(0xFFB23A48), Color(0xFFFCEFEF)),
  (Color(0xFFEFE6D8), Color(0xFF22333B)),
  (Color(0xFF2A6F5B), Color(0xFFF2E8CF)),
  (Color(0xFFE07A5F), Color(0xFF3D405B)),
  (Color(0xFF14213D), Color(0xFFFCA311)),
  (Color(0xFFF4D35E), Color(0xFF0D3B66)),
  (Color(0xFF6D597A), Color(0xFFFFE5D9)),
  (Color(0xFFDDE5DB), Color(0xFF6B2737)),
  (Color(0xFF3A3335), Color(0xFFF0CB69)),
];

/// Capa desenhada (formas simples + título), gravada na pasta das capas.
Future<String> drawCover(Directory root, int id, String title, String author, int seed) async {
  const w = 240.0, h = 356.0;
  final (bg, ink) = _inks[seed % _inks.length];
  final rec = ui.PictureRecorder();
  final c = Canvas(rec);
  c.drawRect(const Rect.fromLTWH(0, 0, w, h), Paint()..color = bg);
  final soft = Paint()..color = ink.withValues(alpha: .9);
  switch (seed % 5) {
    case 0:
      c.drawCircle(const Offset(w * .5, h * .66), 74, soft);
      c.drawRect(const Rect.fromLTWH(0, h * .66, w, h * .34), Paint()..color = bg);
      c.drawRect(const Rect.fromLTWH(24, h * .66, w - 48, 3), soft);
    case 1:
      for (var i = 0; i < 7; i++) {
        c.drawRect(Rect.fromLTWH(24, h * .56 + i * 16, w - 48 - i * 22, 6), soft);
      }
    case 2:
      final p = Path()
        ..moveTo(0, h * .82)
        ..lineTo(w * .34, h * .56)
        ..lineTo(w * .58, h * .74)
        ..lineTo(w * .78, h * .6)
        ..lineTo(w, h * .78)
        ..lineTo(w, h)
        ..lineTo(0, h)
        ..close();
      c.drawPath(p, soft);
    case 3:
      for (var x = 0; x < 5; x++) {
        for (var y = 0; y < 4; y++) {
          if ((x + y + seed) % 3 != 0) c.drawCircle(Offset(40.0 + x * 40, h * .58 + y * 32), 9, soft);
        }
      }
    case 4:
      c.drawRect(const Rect.fromLTWH(0, h * .54, w, 10), soft);
      c.drawRect(const Rect.fromLTWH(w * .62, h * .54, 26, h), soft);
  }
  TextPainter tp(String s, double size, FontWeight fw, {String family = kSerifFamily}) => TextPainter(
        text: TextSpan(text: s, style: TextStyle(fontFamily: family, fontSize: size, fontWeight: fw, color: ink, height: 1.12)),
        textDirection: TextDirection.ltr,
        maxLines: 5,
      )..layout(maxWidth: w - 44);
  // A palavra mais longa cabe inteira: a capa de mentira não quebra "Frankenstein".
  final longest = title.split(' ').fold(1, (a, x) => math.max(a, x.length));
  final t = tp(title, math.min(title.length > 22 ? 25 : 31, (w - 44) / (longest * .62)), FontWeight.w600)..paint(c, const Offset(24, 30));
  tp(author, 14, FontWeight.w400, family: 'Roboto').paint(c, Offset(24, 30 + t.height + 12));
  final img = await rec.endRecording().toImage(w.toInt(), h.toInt());
  final png = await img.toByteData(format: ui.ImageByteFormat.png);
  final f = File('${root.path}/covers/$id.png')..parent.createSync(recursive: true);
  f.writeAsBytesSync(png!.buffer.asUint8List());
  return '$id.png';
}
