import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:biblioteca/core/languages.dart';
import 'package:biblioteca/domain/snapshot.dart' show BookStatus;
import 'package:biblioteca/services/import/incoming.dart';
import 'package:biblioteca/services/import/list_reader.dart';
import 'package:biblioteca/services/import/open_file.dart';
import 'package:flutter_test/flutter_test.dart';

const goodreads = 'Book Id,Title,Author,Author l-f,Additional Authors,ISBN,ISBN13,My Rating,Average Rating,Publisher,Binding,'
    'Number of Pages,Year Published,Original Publication Year,Date Read,Date Added,Bookshelves,Bookshelves with positions,'
    'Exclusive Shelf,My Review,Spoiler,Private Notes,Read Count,Owned Copies\n'
    '1,"O Livro de Teste (Série Exemplo, #2)",Autora Exemplo,"Exemplo, Autora","Outro Autor, Mais Um","=""""","=""9780140328721""",4,3.9,'
    'Editora,Kindle Edition,310,2001,1988,2024/03/10,2024/01/02,"favoritos, clube","favoritos (#1), clube (#3)",read,'
    '"Gostei &amp; muito.<br/>Fim <b>ótimo</b>.",,emprestei do clube,2,1\n'
    '2,Quero Este,Alguém,"Alguém","","=""""","=""""",0,4.0,,Paperback,120,2010,,,2024/05/05,to-read,to-read (#1),to-read,,,,0,0\n'
    '3,Tenho e Quero,Alguém,"Alguém","","=""""","=""""",0,4.0,,Paperback,120,2010,,,2024/05/05,to-read,to-read (#2),to-read,,,,0,1\n'
    '4,Lendo Agora,Alguém,"Alguém","","=""""","=""""",0,4.0,,Audible Audio,,2010,,,2024/05/05,currently-reading,,currently-reading,,,,1,0\n';

const storygraph = 'Title,Authors,Contributors,ISBN/UID,Format,Read Status,Date Added,Last Date Read,Dates Read,Read Count,Moods,Pace,'
    'Character- or Plot-Driven?,Strong Character Development?,Loveable Characters?,Diverse Characters?,Flawed Characters?,Star Rating,Review,'
    'Content Warnings,Content Warning Description,Tags,Owned?\n'
    'Duas Vezes,"Uma Autora, Outra Autora",,9780140328721,paperback,read,2023/01/01,2024/02/20,"2023/01/05-2023/01/20, 2024/02/01-2024/02/20",2,,,,,,,,4.25,,,,"praia, férias",Yes\n'
    'Larguei,Alguém,,abc123,digital,did-not-finish,2023/01/01,,2023/03/01-2023/03/09,1,,,,,,,,,,,,,No\n';

void main() {
  test('Goodreads: série no título, estante exclusiva, nota, resenha e releitura', () {
    final lib = readList(goodreads);
    expect(lib.source, IncomingSource.goodreads);
    expect(lib.books, hasLength(4));
    final b = lib.books.first;
    expect((b.title, b.series, b.volume), ('O Livro de Teste', 'Série Exemplo', 2.0));
    expect(b.authors, ['Autora Exemplo', 'Outro Autor', 'Mais Um']);
    expect((b.isbn13, b.language, b.languageGuessed), ('9780140328721', 'en', true));
    expect((b.format, b.pages, b.year, b.rating), ('ebook', 310, 2001, 4.0));
    expect(b.addedAt, DateTime(2024, 1, 2));
    expect(b.tags, ['favoritos', 'clube']);
    expect(b.notes.map((n) => (n.kind, n.body)), [('summary', 'Gostei & muito.\nFim ótimo.'), ('thought', 'emprestei do clube')]);
    // lido duas vezes: a primeira sem data
    expect(b.reads.map((r) => (r.status, r.end)), [('done', null), ('done', DateTime(2024, 3, 10))]);

    expect(lib.books.map((b) => b.status), [BookStatus.done, BookStatus.wishlist, BookStatus.wishlist, BookStatus.reading]);
    // Quer ler, e o arquivo diz que já tem.
    expect(lib.books.map((b) => (b.wishedOnly, b.acquisition)), [(false, null), (true, null), (false, 'owned'), (false, null)]);
    expect(lib.books.map((b) => b.tags.length), [2, 0, 0, 0]);
    expect((lib.books[1].rating, lib.books[3].format), (null, 'audio'));
  });

  test('StoryGraph: datas de cada leitura e quem parou no meio', () {
    final lib = readList(storygraph);
    expect(lib.source, IncomingSource.storygraph);
    final [a, b] = lib.books;
    expect(a.authors, ['Uma Autora', 'Outra Autora']);
    expect(a.reads.map((r) => (r.start, r.end)), [
      (DateTime(2023, 1, 5), DateTime(2023, 1, 20)),
      (DateTime(2024, 2, 1), DateTime(2024, 2, 20)),
    ]);
    expect((a.rating, a.tags.join('|')), (4.25, 'praia|férias'));
    expect((b.status, b.isbn13, b.format), (BookStatus.gaveUp, null, 'ebook'));
    expect((b.reads.single.start, b.reads.single.end), (DateTime(2023, 3, 1), DateTime(2023, 3, 9)));
    expect(lib.remarks.single, contains('não é ISBN'));
  });

  test('planilha brasileira: ponto e vírgula, acentos, datas e situação em português', () {
    final lib = readList('Título;Autor;Idioma;Páginas;Situação;Data de início;Data de término;Nota;Editora\n'
        'Um;"Assis, Machado de";Português;1.020;Lido;05/01/2024;20/01/2024;9,5;Casa\n'
        'Dois;Fulano; Sicrano;alemão;;Quero ler;;;;\n');
    expect(lib.source, IncomingSource.sheet);
    final b = lib.books.first;
    expect(b.authors, ['Assis, Machado de']);
    expect((b.language, b.pages, b.rating, b.publisher), ('pt', 1020, 4.75, 'Casa'));
    expect((b.reads.single.start, b.reads.single.end), (DateTime(2024, 1, 5), DateTime(2024, 1, 20)));
  });

  test('datas de vários jeitos', () {
    for (final (raw, d, exact) in [
      ('2024-03-05', DateTime(2024, 3, 5), true),
      ('2024/3/5', DateTime(2024, 3, 5), true),
      ('2024-03-05T22:10:00Z', DateTime(2024, 3, 5), true),
      ('05/03/2024', DateTime(2024, 3, 5), true),
      ('03/25/2024', DateTime(2024, 3, 25), true), // só existe como mês/dia
      ('5 de março de 2024', DateTime(2024, 3, 5), true),
      ('Mar 5, 2024', DateTime(2024, 3, 5), true),
      ('março de 2024', DateTime(2024, 3), false),
      ('03/2024', DateTime(2024, 3), false),
      ('2024', DateTime(2024), false),
    ]) {
      expect(parseDate(raw), (d, exact), reason: raw);
    }
    expect(parseDate('31/02/2024').$1, isNull);
    expect(parseDate('ontem').$1, isNull);
  });

  test('nomes de idioma de outros apps', () {
    for (final (raw, code) in [
      ('Portuguese', 'pt'), ('pt-BR', 'pt'), ('PORTUGUÊS', 'pt'), ('eng', 'en'), ('German', 'de'), ('Deutsch', 'de'), //
      ('Francês', 'fr'), ('Grego antigo', 'grc'), ('grc', 'grc'), ('klingon', null), ('', null), //
    ]) {
      expect(languageFromName(raw), code, reason: raw);
    }
  });

  test('texto do Excel: Windows-1252 e UTF-16', () {
    expect(decodeText(latin1.encode('Título;Coração')), 'Título;Coração');
    final s = 'Título\tAutor';
    final utf16 = Uint8List.fromList([0xFF, 0xFE, for (final c in s.codeUnits) ...[c & 0xff, c >> 8]]);
    expect(decodeText(utf16), s);
  });

  test('Excel: acha a aba e o cabeçalho, junta textos, converte número e data', () {
    String sheet(String rows) => '<worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main"><sheetData>$rows</sheetData></worksheet>';
    final zip = Archive();
    void put(String name, String xml) => zip.addFile(ArchiveFile.string(name, '<?xml version="1.0" encoding="UTF-8"?>$xml'));
    put('xl/workbook.xml', '<workbook/>');
    put('xl/sharedStrings.xml', '<sst><si><t>Título</t></si><si><r><t>Cora</t></r><r><t>ção</t></r></si><si><t>ISBN</t></si><si><t>Término</t></si></sst>');
    put('xl/worksheets/sheet1.xml', sheet('<row r="1"><c r="A1" t="inlineStr"><is><t>Resumo</t></is></c></row>'));
    put('xl/worksheets/sheet2.xml', sheet('<row r="1"><c r="A1" t="inlineStr"><is><t>Minha lista de 2024</t></is></c></row>'
        '<row r="3"><c r="A3" t="s"><v>0</v></c><c r="B3" t="s"><v>2</v></c><c r="D3" t="s"><v>3</v></c></row>'
        '<row r="4"><c r="A4" t="s"><v>1</v></c><c r="B4"><v>9.788535914849E12</v></c><c r="D4" s="1"><v>45356</v></c></row>'));
    final lib = openLibraryFileSync(Uint8List.fromList(ZipEncoder().encodeBytes(zip)), Directory.systemTemp) as IncomingLibrary;
    final b = lib.books.single;
    expect((b.title, b.isbn13, b.language), ('Coração', '9788535914849', 'pt'));
    expect((b.status, b.reads.single.end), (BookStatus.done, DateTime(2024, 3, 5)));
  });

  test('sem coluna de título, ou sem linhas, explica o que falta', () {
    expect(() => readList('a;b\n1;2'), throwsA(isA<FormatException>().having((e) => e.message, 'mensagem', contains('coluna do título'))));
    expect(() => readList('Título;Autor\n'), throwsFormatException);
    expect(() => readList('Título;Autor\n;Fulano'), throwsFormatException);
  });
}
