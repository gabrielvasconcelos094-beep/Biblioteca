import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:isbn_core/isbn_core.dart';
import 'package:path/path.dart' as p;

import 'incoming.dart';

/// Um livro oferecido por um pacote, com a capa junto.
class PackBook {
  /// De que parte do pacote é ("TAG").
  final String group;
  final String title;
  final List<String> authors, translators;
  final String? publisher, language, isbn13;

  /// Outros códigos do mesmo exemplar: os dos volumes de uma caixa, por exemplo.
  final List<String> otherIsbns;

  /// "Box #64, agosto de 2025", "TAG Inéditos, maio de 2024".
  final String? edition;
  final int? year, pages;

  /// Sobre a obra: idioma, país (duas letras) e ano em que foi escrita, e a sinopse.
  final String? originalLanguage, country, synopsis;
  final int? written;
  final Uint8List? cover;

  /// De onde baixar a capa que o arquivo não traz.
  final String? coverUrl;

  /// Quem fez a lista não tem certeza destes dados.
  final bool unsure;
  const PackBook({
    required this.group,
    required this.title,
    this.authors = const [],
    this.translators = const [],
    this.publisher,
    this.language,
    this.isbn13,
    this.otherIsbns = const [],
    this.edition,
    this.year,
    this.pages,
    this.originalLanguage,
    this.country,
    this.written,
    this.synopsis,
    this.cover,
    this.coverUrl,
    this.unsure = false,
  });

  PackBook copyWith({required String group, required String? isbn13, required bool unsure}) => PackBook(
        group: group,
        title: title,
        authors: authors,
        translators: translators,
        publisher: publisher,
        language: language,
        isbn13: isbn13,
        otherIsbns: otherIsbns,
        edition: edition,
        year: year,
        pages: pages,
        originalLanguage: originalLanguage,
        country: country,
        written: written,
        synopsis: synopsis,
        cover: cover,
        coverUrl: coverUrl,
        unsure: unsure,
      );

  /// [here]: o livro da biblioteca que é este; [sameEdition]: e é este exemplar, e não
  /// outra edição da mesma obra.
  /// [wrongIsbn]: o código é de outro livro, e fica de fora.
  /// [found]: a capa que se achou para um livro que veio sem ela.
  IncomingBook incoming({Uint8List? found, int? here, bool? sameEdition, bool wrongIsbn = false}) => IncomingBook(
        title: title,
        authors: authors,
        translators: translators,
        publisher: publisher,
        language: language,
        isbn13: wrongIsbn ? null : isbn13,
        edition: edition,
        year: year,
        pages: pages,
        originalLanguage: originalLanguage,
        originCountry: country,
        originalYear: written,
        description: synopsis,
        cover: cover ?? found,
        coverUrl: coverUrl,
        here: here,
        sameEdition: sameEdition,
      );
}

/// Livros prontos num arquivo, para a pessoa marcar quais tem: um zip com
/// `pacote.json` e as capas. Não é a biblioteca de ninguém, e por isso nada dele
/// entra sem ser escolhido.
class BookPack {
  final String name;
  final List<PackBook> books;

  /// Feito por uma IA: os códigos são conferidos antes de entrar.
  final bool fromAi;

  /// Livros que a lista diz ter e que não chegaram.
  final int missing;
  const BookPack(this.name, this.books, {this.fromAi = false, this.missing = 0});

  List<String> get groups => {for (final b in books) b.group}.toList();

  static const entry = 'pacote.json', version = 1;

  static BookPack read(Archive zip) {
    const broken = FormatException('Este pacote de livros está danificado.');
    try {
      final files = {for (final f in zip.files) if (f.isFile) p.basename(f.name): f};
      final j = jsonDecode(utf8.decode(files[entry]!.content)) as Map<String, dynamic>;
      if ((j['versao'] as int) > version) {
        throw const FormatException('Este pacote foi feito para uma versão mais nova do Biblio. Atualize o app e tente de novo.');
      }
      String? text(Object? v) => v is String && v.trim().isNotEmpty ? v.trim() : null;
      List<String> list(Object? v) => [for (final x in v is List ? v : const []) ?text(x)];
      String? isbn(Object? v) => switch (parseManual(text(v) ?? '')) { IsbnAccepted(:final isbn) => isbn.value, _ => null };
      final books = [
        for (final b in (j['livros'] as List).cast<Map<String, dynamic>>())
          if (text(b['titulo']) case final title?)
            PackBook(
              group: text(b['grupo']) ?? '',
              title: title,
              authors: list(b['autores']),
              translators: list(b['traducao']),
              publisher: text(b['editora']),
              language: text(b['idioma']),
              isbn13: isbn(b['isbn']),
              otherIsbns: [for (final i in list(b['outros_isbn'])) ?isbn(i)],
              edition: text(b['edicao']),
              year: b['ano'] as int?,
              pages: b['paginas'] as int?,
              originalLanguage: text(b['idioma_original']),
              country: text(b['pais']),
              written: b['ano_obra'] as int?,
              synopsis: text(b['sinopse']),
              // Uma cópia: `content` é um trecho do zip, e o navegador decodifica a
              // memória inteira a que a lista aponta.
              cover: switch (files[text(b['capa'])]) { final f? => Uint8List.fromList(f.content), _ => null },
              coverUrl: text(b['endereco']),
            ),
      ];
      if (books.isEmpty) throw const FormatException('Este pacote não tem nenhum livro.');
      return BookPack(text(j['nome']) ?? 'Pacote de livros', books);
    } on FormatException catch (e) {
      throw e.source == null ? e : broken; // com `source`, é o erro do JSON
    } on Object {
      throw broken;
    }
  }
}
