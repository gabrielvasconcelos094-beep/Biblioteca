import 'dart:convert';
import 'dart:typed_data';

import '../../data/app_database.dart' show BookRow;
import '../../domain/collections.dart';
import '../../domain/snapshot.dart' show BookStatus;

enum IncomingSource {
  bookmory('Bookmory'),
  goodreads('Goodreads'),
  storygraph('StoryGraph'),
  biblioteca('Biblioteca'),
  pack('pacote'),
  sheet('planilha');

  final String label;
  const IncomingSource(this.label);
}

/// Uma leitura contada pelo outro app. Datas nulas = o arquivo não dizia.
class IncomingRead {
  /// `done`, `gaveUp`, `paused` ou `reading`, como em `Reads.status`.
  final String status;
  final DateTime? start, end;
  final int page;

  /// (momento, página em que estava)
  final List<(DateTime, int)> pages;

  /// Sessões do cronômetro; `page` = onde a sessão terminou, se o arquivo diz.
  final List<({DateTime at, int seconds, int? page})> timed;

  /// Do término só se sabe o ano.
  final bool yearOnly;

  /// A nota desta leitura, se o arquivo guarda uma por leitura.
  final double? rating;
  const IncomingRead(this.status, {this.start, this.end, this.page = 0, this.pages = const [], this.timed = const [], this.yearOnly = false, this.rating});
}

class IncomingNote {
  /// `quote`, `thought`, `summary` ou `question`, como em `Notes.kind`.
  final String kind;
  final String body;
  final int? page;
  final bool liked;
  final DateTime? at;
  const IncomingNote(this.kind, this.body, {this.page, this.liked = false, this.at});
}

/// Um livro de outro app ou de uma planilha, já interpretado e ainda não gravado.
class IncomingBook {
  final String title;
  final String? subtitle;
  final List<String> authors, translators;
  final String? isbn13;
  final String? language, originalLanguage;

  /// O arquivo não dizia o idioma: veio do grupo do ISBN.
  final bool languageGuessed;
  final int? pages;
  final String? publisher;

  /// "Bilíngue", "2ª edição".
  final String? edition;
  final int? year;

  /// Sobre a obra: país (duas letras) e ano em que foi escrita.
  final String? originCountry;
  final int? originalYear;

  /// print | ebook | audio
  final String? format;
  final String? description;
  final String? series;
  final double? volume;
  final double? rating;
  final DateTime? addedAt;

  /// "Quero ler".
  final bool wished;

  /// O arquivo diz se a pessoa tem o impresso (como em `Books.acquisition`) e o
  /// digital ('kindle', 'other')? Nulo = não diz.
  final String? acquisition, digital;
  final List<IncomingRead> reads;
  final List<IncomingNote> notes;
  final List<String> tags, collections;

  /// Marcado como favorito no arquivo.
  final bool favorite;

  /// Coleção → lugar no ranking dela (1 = o primeiro).
  final Map<String, int> ranks;
  final Uint8List? cover;
  final String? coverUrl;

  /// Código da prateleira ("LF-B2").
  final String? shelf;

  /// O livro da biblioteca que é este, quando a pessoa já disse qual.
  final int? here;

  /// O exemplar [here] é esta mesma edição? Nulo = decidir pelo ISBN.
  final bool? sameEdition;

  const IncomingBook({
    required this.title,
    this.subtitle,
    this.authors = const [],
    this.translators = const [],
    this.isbn13,
    this.language,
    this.originalLanguage,
    this.languageGuessed = false,
    this.pages,
    this.publisher,
    this.edition,
    this.year,
    this.originCountry,
    this.originalYear,
    this.format,
    this.description,
    this.series,
    this.volume,
    this.rating,
    this.addedAt,
    this.wished = false,
    this.acquisition,
    this.digital,
    this.reads = const [],
    this.notes = const [],
    this.tags = const [],
    this.collections = const [],
    this.favorite = false,
    this.ranks = const {},
    this.cover,
    this.coverUrl,
    this.shelf,
    this.here,
    this.sameEdition,
  });

  /// Quer ler, e o arquivo não diz se já tem.
  bool get wishedOnly => wished && reads.isEmpty && acquisition == null && digital == null;

  /// Onde o livro entra: o que o arquivo diz; na falta, o formato. [owned]: os
  /// "quero ler" são livros que a pessoa já tem.
  ({String print, String? digital}) possession({bool owned = false}) {
    if (acquisition != null || digital != null) return (print: acquisition ?? 'none', digital: digital);
    if (wishedOnly && !owned) return (print: 'none', digital: null);
    return format == 'ebook' || format == 'audio' ? (print: 'none', digital: 'other') : (print: 'owned', digital: null);
  }

  /// Como o livro aparece antes de ser gravado (lombada, capa gerada).
  BookRow preview(int i) => BookRow(
        id: -1 - i,
        isbn13: isbn13,
        title: title,
        subtitle: subtitle,
        authors: jsonEncode(authors),
        translators: jsonEncode(translators),
        publisher: publisher,
        edition: edition,
        publishedYear: year,
        pageCount: pages,
        languageCode: language,
        format: format,
        rating: rating,
        metadataStatus: 'complete',
        userEditedFields: '[]',
        createdAt: addedAt ?? DateTime(2000),
        updatedAt: addedAt ?? DateTime(2000),
        wishlist: wished,
        acquisition: 'owned',
      );

  BookStatus get status => switch (reads.lastOrNull?.status) {
        'done' => BookStatus.done,
        'gaveUp' => BookStatus.gaveUp,
        'paused' => BookStatus.paused,
        'reading' => BookStatus.reading,
        _ => wished ? BookStatus.wishlist : BookStatus.notStarted,
      };
}

/// O conteúdo de um arquivo, pronto para ser conferido e gravado.
class IncomingLibrary {
  final IncomingSource source;
  final List<IncomingBook> books;

  /// Ano → livros da meta.
  final Map<int, int> yearGoals;

  /// O que ficou de fora ou foi entendido de outro jeito, em frases prontas.
  final List<String> remarks;
  const IncomingLibrary(this.source, this.books, {this.yearGoals = const {}, this.remarks = const []});

  Map<BookStatus, int> get byStatus {
    final out = <BookStatus, int>{};
    for (final b in books) {
      out[b.status] = (out[b.status] ?? 0) + 1;
    }
    return out;
  }

  int get reads => books.fold(0, (n, b) => n + b.reads.length);
  int get notes => books.fold(0, (n, b) => n + b.notes.length);
  Set<String> get tags => {for (final b in books) ...b.tags};
  Set<String> get collections => {for (final b in books) ...b.collections};

  /// O nome que o arquivo dá à coleção dos favoritos: a que tem exatamente os livros
  /// marcados com o coração. Só a planilha do Biblio diz isso: nela, a coleção pode
  /// ter sido rebatizada; noutras listas, vale o nome.
  String? get favoritesName {
    final loved = books.where((b) => b.favorite).toList();
    if (loved.isEmpty || source != IncomingSource.biblioteca) return null;
    final same = [
      for (final n in loved.first.collections)
        if (books.every((b) => b.favorite == b.collections.contains(n))) n,
    ];
    return same.where(isFavoritesName).firstOrNull ?? same.firstOrNull;
  }
  int get favorites => books.where((b) => b.favorite || b.collections.any(isFavoritesName)).length;
}
