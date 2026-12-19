import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:drift/drift.dart';
import 'package:isbn_core/isbn_core.dart';
import 'package:path/path.dart' as p;
import 'package:sqlite3/sqlite3.dart' as sql;

import '../data/app_database.dart';
import '../domain/goals.dart';
import '../data/cover_store.dart';

/// Conteúdo de um backup do Bookmory (zip "Database_bookmory_…"): banco Sembast
/// em `new_bookmory.db` (SQLite, versões novas) ou `bookmory.db` (JSON por
/// linha, versões antigas) + capas locais em `images/books/`.
class BookmoryArchive {
  /// store → chave → valor (registros apagados já removidos).
  final Map<String, Map<String, Map<String, dynamic>>> stores;

  /// Caminho dentro do zip (ex.: `images/books/book_1.jpg`) → bytes.
  final Map<String, List<int>> images;
  BookmoryArchive(this.stores, this.images);

  Map<String, Map<String, dynamic>> store(String name) => stores[name] ?? const {};

  /// Lê o zip. [tmp] recebe uma cópia temporária do banco SQLite (o leitor
  /// SQLite precisa de um arquivo); ela é apagada no fim.
  static BookmoryArchive fromZip(List<int> bytes, Directory tmp) {
    final Archive zip;
    try {
      zip = ZipDecoder().decodeBytes(bytes);
    } on Object {
      throw const FormatException('O arquivo não é um backup do Bookmory (zip inválido).');
    }
    ArchiveFile? find(String name) {
      for (final f in zip.files) {
        if (f.isFile && p.basename(f.name) == name) return f;
      }
      return null;
    }

    final images = <String, List<int>>{};
    for (final f in zip.files) {
      final n = f.name.replaceAll('\\', '/');
      if (f.isFile && n.contains('images/books/')) {
        images[n.substring(n.indexOf('images/books/'))] = f.content as List<int>;
      }
    }

    final sqliteDb = find('new_bookmory.db');
    if (sqliteDb != null) {
      tmp.createSync(recursive: true);
      final file = File(p.join(tmp.path, 'bookmory_import_${DateTime.now().microsecondsSinceEpoch}.db'));
      file.writeAsBytesSync(sqliteDb.content as List<int>, flush: true);
      try {
        return BookmoryArchive(readSembastSqlite(file.path), images);
      } finally {
        try {
          file.deleteSync();
        } on Object {/* nada a fazer */}
      }
    }
    final jsonDb = find('bookmory.db');
    if (jsonDb != null) {
      return BookmoryArchive(readSembastJsonLines(utf8.decode(jsonDb.content as List<int>)), images);
    }
    throw const FormatException('Não encontrei o banco do Bookmory dentro do arquivo.');
  }

  /// Sembast sobre SQLite: tabela `entry(store, key, value, deleted)`.
  static Map<String, Map<String, Map<String, dynamic>>> readSembastSqlite(String path) {
    final db = sql.sqlite3.open(path, mode: sql.OpenMode.readOnly);
    try {
      final out = <String, Map<String, Map<String, dynamic>>>{};
      for (final r in db.select('SELECT store, key, value, deleted FROM entry')) {
        if ((r['deleted'] as int? ?? 0) != 0 || r['value'] == null) continue;
        final v = jsonDecode(r['value'] as String);
        if (v is! Map<String, dynamic>) continue;
        out.putIfAbsent(r['store'] as String, () => {})['${r['key']}'] = v;
      }
      return out;
    } finally {
      db.dispose();
    }
  }

  /// Sembast em arquivo: 1ª linha = cabeçalho; depois um registro por linha
  /// (o último registro de cada chave vale; `deleted` apaga).
  static Map<String, Map<String, Map<String, dynamic>>> readSembastJsonLines(String text) {
    final out = <String, Map<String, Map<String, dynamic>>>{};
    final lines = const LineSplitter().convert(text);
    for (var i = 1; i < lines.length; i++) {
      if (lines[i].trim().isEmpty) continue;
      final r = jsonDecode(lines[i]) as Map<String, dynamic>;
      final st = (r['store'] as String?) ?? '_main';
      final key = '${r['key']}';
      final m = out.putIfAbsent(st, () => {});
      if (r['deleted'] == true) {
        m.remove(key);
      } else if (r['value'] is Map<String, dynamic>) {
        m[key] = r['value'] as Map<String, dynamic>;
      }
    }
    return out;
  }
}

class BookmoryImportReport {
  int books = 0, skippedDuplicates = 0, reads = 0, sessions = 0, notes = 0, tags = 0, collections = 0;
  int coversLocal = 0, coversDownloaded = 0, coversMissing = 0;
  int languageFromField = 0, languageFromIsbn = 0, languageUnknown = 0;
  final List<String> warnings = [];

  @override
  String toString() => 'livros $books (repetidos ignorados $skippedDuplicates), leituras $reads, registros de página $sessions, '
      'notas $notes, tags $tags, coleções $collections, capas: $coversLocal do arquivo + $coversDownloaded baixadas, '
      '$coversMissing sem capa; idioma: $languageFromField informado, $languageFromIsbn pelo ISBN, $languageUnknown sem idioma';
}

/// Converte os dados do Bookmory para o banco da Biblioteca, SOMANDO à
/// biblioteca atual: livros já existentes (mesmo ISBN, ou mesmo título e
/// primeiro autor) são ignorados; tags e coleções com o mesmo nome são reaproveitadas.
class BookmoryImporter {
  final AppDatabase db;
  final CoverStore covers;
  BookmoryImporter(this.db, this.covers);

  static const _languageNames = {
    'português': 'pt', 'portugues': 'pt', 'portuguese': 'pt',
    'inglês': 'en', 'ingles': 'en', 'english': 'en',
    'francês': 'fr', 'frances': 'fr', 'french': 'fr', 'français': 'fr',
    'alemão': 'de', 'alemao': 'de', 'german': 'de', 'deutsch': 'de',
    'italiano': 'it', 'italian': 'it',
    'espanhol': 'es', 'spanish': 'es', 'español': 'es',
    'japonês': 'ja', 'japanese': 'ja', 'russo': 'ru', 'russian': 'ru',
    'chinês': 'zh', 'chinese': 'zh', 'coreano': 'ko', 'korean': 'ko',
    'húngaro': 'hu', 'hungarian': 'hu', 'holandês': 'nl', 'dutch': 'nl',
    'polonês': 'pl', 'polish': 'pl', 'sueco': 'sv', 'swedish': 'sv',
    'tcheco': 'cs', 'czech': 'cs', 'grego': 'el', 'greek': 'el',
    'latim': 'la', 'latin': 'la', 'catalão': 'ca', 'catalan': 'ca',
  };

  static String? languageCodeOf(String raw) {
    final s = raw.trim().toLowerCase();
    if (s.isEmpty) return null;
    if (RegExp(r'^[a-z]{2}$').hasMatch(s)) return s;
    if (RegExp(r'^[a-z]{2}[-_][a-z]{2}$').hasMatch(s)) return s.substring(0, 2);
    return _languageNames[s];
  }

  /// Texto puro de um documento Quill (lista de `{insert: ...}`).
  static String quillToText(String? raw) {
    if (raw == null || raw.trim().isEmpty) return '';
    try {
      final ops = jsonDecode(raw);
      if (ops is List) {
        final b = StringBuffer();
        for (final op in ops) {
          if (op is Map && op['insert'] is String) b.write(op['insert']);
        }
        return b.toString().trim();
      }
    } on FormatException {/* não é Quill: devolve o texto */}
    return raw.trim();
  }

  static String _fold(String s) => s.toLowerCase().replaceAll(RegExp(r'[^a-z0-9à-ÿ]'), '');

  /// [downloadCover] baixa capas remotas (no aparelho: `CoverStore.download`).
  /// [onProgress] recebe (feito, total) durante o download das capas.
  Future<BookmoryImportReport> run(
    BookmoryArchive a, {
    Future<String?> Function(int bookId, String url)? downloadCover,
    void Function(int done, int total)? onProgress,
  }) async {
    final rep = BookmoryImportReport();
    final now = DateTime.now();
    DateTime? ms(Object? v) {
      if (v is num && v > 0) return DateTime.fromMillisecondsSinceEpoch(v.toInt());
      return null;
    }

    final rawBooks = a.store('books').entries.toList()
      ..sort((x, y) => ((x.value['created_at'] as num?) ?? 0).compareTo((y.value['created_at'] as num?) ?? 0));
    final idOf = <String, int>{};
    final remoteCovers = <int, String>{};

    await db.transaction(() async {
      // Existentes, para não duplicar.
      final existing = await db.select(db.books).get();
      final isbns = {for (final b in existing) if (b.isbn13 != null) b.isbn13!};
      String sig(String title, List<String> authors) => '${_fold(title)}|${authors.isEmpty ? '' : _fold(authors.first)}';
      // assinatura título+autor → ISBNs já vistos (null = sem ISBN)
      final sigs = <String, Set<String?>>{};
      for (final b in existing) {
        sigs.putIfAbsent(sig(b.title, (jsonDecode(b.authors) as List).cast<String>()), () => {}).add(b.isbn13);
      }
      // Mesmo ISBN = mesmo livro. Mesmo título e autor só conta como repetido
      // quando um dos dois não tem ISBN (edições diferentes têm ISBNs diferentes).
      bool isDuplicate(String? isbn, String s) {
        if (isbn != null && isbns.contains(isbn)) return true;
        final seen = sigs[s];
        if (seen == null) return false;
        return isbn == null || seen.contains(null);
      }

      for (final e in rawBooks) {
        final b = e.value;
        final title = (b['title'] as String? ?? '').trim();
        if (title.isEmpty) continue;
        var authors = <String>[
          for (final x in (b['authors'] as List? ?? const []))
            if (x is String && x.trim().isNotEmpty) x.trim(),
        ];
        final author = (b['author'] as String? ?? '').trim();
        if (authors.isEmpty && author.isNotEmpty) authors = [author];

        String? isbn;
        final rawIsbn = (b['isbn'] as String? ?? '').trim();
        if (rawIsbn.isNotEmpty) {
          final r = parseManual(rawIsbn);
          if (r is IsbnAccepted) {
            isbn = r.isbn.value;
          } else {
            rep.warnings.add('“$title”: código “$rawIsbn” não é um ISBN válido; o livro entrou sem ISBN.');
          }
        }
        if (isDuplicate(isbn, sig(title, authors))) {
          rep.skippedDuplicates++;
          continue;
        }

        final percent = b['page_type'] == 'PERCENT';
        final total = ((b['total_page'] as num?) ?? 0).toInt();
        final real = ((b['real_total_page'] as num?) ?? 0).toInt();
        final pages = percent ? (real > 0 ? real : null) : (total > 0 ? total : (real > 0 ? real : null));

        var lang = languageCodeOf(b['language'] as String? ?? '');
        if (lang != null) {
          rep.languageFromField++;
        } else if (isbn != null) {
          lang = languageHintFromIsbn((parseManual(isbn) as IsbnAccepted).isbn);
          lang == null ? rep.languageUnknown++ : rep.languageFromIsbn++;
        } else {
          rep.languageUnknown++;
        }

        final year = int.tryParse(RegExp(r'\d{4}').firstMatch('${b['publication_date'] ?? ''}')?.group(0) ?? '');
        final reads = [for (final r in (b['reads'] as List? ?? const [])) if (r is Map<String, dynamic>) r]
          ..sort((x, y) => ((x['nth'] as num?) ?? 0).compareTo((y['nth'] as num?) ?? 0));
        double? rating;
        final lastStar = b['last_read_done_star'];
        if (lastStar is num && lastStar > 0) rating = lastStar.toDouble();
        for (final r in reads.reversed) {
          if (rating != null) break;
          final s = r['star'];
          if (s is num && s > 0) rating = s.toDouble();
        }
        final desc = (b['description'] as String? ?? '').trim();
        final created = ms(b['created_at']) ?? now;
        final image = (b['image'] as String? ?? '').trim();

        final id = await db.into(db.books).insert(BooksCompanion.insert(
              isbn13: Value(isbn),
              title: title,
              authors: Value(jsonEncode(authors)),
              publisher: Value(_nz(b['publisher'])),
              publishedYear: Value(year),
              pageCount: Value(pages),
              languageCode: Value(lang),
              description: Value(desc.isEmpty ? null : desc),
              metadataStatus: (authors.isNotEmpty && image.isNotEmpty) ? 'complete' : 'partial',
              createdAt: created,
              updatedAt: ms(b['updated_at']) ?? created,
              rating: Value(rating),
              wishlist: Value(b['wishlist'] == true),
              seriesName: Value(_seriesName(a, b['series_key'])),
              seriesIndex: Value(((b['series_number'] as num?) ?? 0) > 0 ? (b['series_number'] as num).toDouble() : null),
            ));
        rep.books++;
        idOf[e.key] = id;
        if (isbn != null) isbns.add(isbn);
        sigs.putIfAbsent(sig(title, authors), () => {}).add(isbn);

        // Capa: arquivo do zip, senão URL para baixar depois.
        if (image.isNotEmpty && !image.startsWith('http')) {
          final rel = image.contains('images/books/') ? image.substring(image.indexOf('images/books/')) : image;
          final bytes = a.images[rel];
          if (bytes != null) {
            final name = 'book_${id}_bookmory${p.extension(rel).isEmpty ? '.jpg' : p.extension(rel)}';
            final f = covers.resolve(name);
            await f.parent.create(recursive: true);
            await f.writeAsBytes(bytes, flush: true);
            await (db.update(db.books)..where((x) => x.id.equals(id))).write(BooksCompanion(coverFile: Value(name)));
            rep.coversLocal++;
          } else {
            rep.coversMissing++;
          }
        } else if (image.startsWith('http')) {
          remoteCovers[id] = image.replaceFirst('http://', 'https://');
        } else {
          rep.coversMissing++;
        }

        // Leituras + registros de página.
        for (final r in reads) {
          final status = switch (r['status']) {
            'DONE' => 'done',
            'GIVE_UP' => 'gaveUp',
            'READING' => 'reading',
            _ => 'paused',
          };
          final end = ms(r['end']);
          final start = ms(r['start']) ?? end ?? ms(r['created_at']) ?? created;
          final rPercent = r['page_type'] == 'PERCENT';
          final rReal = ((r['real_total_page'] as num?) ?? real).toInt();
          int toPage(num v) => rPercent ? (rReal > 0 ? (v / 100 * rReal).round() : 0) : v.round();
          final readId = await db.into(db.reads).insert(ReadsCompanion.insert(
                bookId: id,
                status: status,
                startedAt: start,
                finishedAt: Value(status == 'done' || status == 'gaveUp' ? (end ?? start) : null),
                currentPage: Value(toPage((r['page'] as num?) ?? 0)),
              ));
          rep.reads++;
          final logs = [for (final l in (r['page_log_list'] as List? ?? const [])) if (l is Map<String, dynamic>) l]
            ..sort((x, y) => ((x['created_at'] as num?) ?? 0).compareTo((y['created_at'] as num?) ?? 0));
          var prev = 0;
          for (final l in logs) {
            final at = ms(l['created_at']);
            if (at == null) continue;
            final pg = toPage((l['page'] as num?) ?? 0);
            await db.into(db.readingSessions).insert(ReadingSessionsCompanion.insert(
                  readId: readId,
                  bookId: id,
                  startedAt: at,
                  seconds: 0,
                  startPage: Value(pg >= prev ? prev : pg),
                  endPage: Value(pg),
                ));
            rep.sessions++;
            prev = pg;
          }
          for (final t in (r['read_timer_list'] as List? ?? const [])) {
            if (t is! Map) continue;
            final s = ms(t['start'] ?? t['created_at']);
            final secs = ((t['duration'] ?? t['seconds'] ?? 0) as num).toInt();
            if (s == null || secs <= 0) continue;
            await db.into(db.readingSessions).insert(ReadingSessionsCompanion.insert(
                readId: readId, bookId: id, startedAt: s, seconds: secs));
            rep.sessions++;
          }
        }
      }

      // Tags (sem o “#” do Bookmory).
      final tagIds = {for (final t in await db.select(db.tags).get()) t.name.toLowerCase(): t.id};
      for (final t in a.store('tags').values) {
        final name = (t['name'] as String? ?? '').trim().replaceFirst(RegExp(r'^#+'), '');
        if (name.isEmpty) continue;
        final books = [for (final bid in (t['bids'] as List? ?? const [])) if (idOf['$bid'] != null) idOf['$bid']!];
        if (books.isEmpty) continue;
        var tid = tagIds[name.toLowerCase()];
        if (tid == null) {
          tid = await db.into(db.tags).insert(TagsCompanion.insert(name: name));
          tagIds[name.toLowerCase()] = tid;
          rep.tags++;
        }
        for (final bid in books) {
          await db.into(db.bookTags).insert(BookTagsCompanion.insert(bookId: bid, tagId: tid), mode: InsertMode.insertOrIgnore);
        }
      }

      // Coleções.
      final colIds = {for (final c in await db.select(db.collections).get()) c.name.toLowerCase(): c.id};
      final colOf = <String, int>{};
      for (final e in a.store('collections').entries) {
        final name = (e.value['name'] as String? ?? '').trim();
        if (name.isEmpty) continue;
        var cid = colIds[name.toLowerCase()];
        if (cid == null) {
          cid = await db.into(db.collections).insert(
              CollectionsCompanion.insert(name: name, createdAt: ms(e.value['created_at']) ?? now));
          colIds[name.toLowerCase()] = cid;
          rep.collections++;
        }
        colOf[e.key] = cid;
      }
      for (final e in rawBooks) {
        final id = idOf[e.key];
        if (id == null) continue;
        for (final ck in (e.value['collection_keys'] as List? ?? const [])) {
          final cid = colOf['$ck'];
          if (cid != null) {
            await db.into(db.collectionBooks).insert(CollectionBooksCompanion.insert(collectionId: cid, bookId: id),
                mode: InsertMode.insertOrIgnore);
          }
        }
      }

      // Notas.
      for (final n in a.store('notes').values) {
        final id = idOf['${n['bid']}'];
        if (id == null) continue;
        final body = quillToText((n['content_quill'] ?? n['book_content'] ?? n['content']) as String?);
        if (body.isEmpty) continue;
        final page = (n['page'] as num?)?.toInt();
        await db.into(db.notes).insert(NotesCompanion.insert(
              bookId: id,
              kind: Value(n['type'] == 'BOOK_CONTENT' ? 'quote' : 'thought'),
              body: body,
              page: Value(page != null && page > 0 ? page : null),
              liked: Value(n['like'] == true),
              createdAt: ms(n['created_at']) ?? now,
            ));
        rep.notes++;
      }

      // Metas anuais (uma por ano; a chave do Bookmory é o ano).
      for (final e in a.store('yearly_goal').entries) {
        final year = int.tryParse(e.key);
        final goal = (e.value['goal'] as num?)?.toInt();
        if (year == null || goal == null || goal <= 0) continue;
        await db.into(db.appSettings).insert(AppSettingsCompanion.insert(key: goalKey('books', year), value: '$goal'),
            mode: InsertMode.insertOrReplace);
      }
      final daily = a.store('goal')['daily_0'];
      if (daily != null && daily['condition'] == 'page') {
        rep.warnings.add('A meta diária do Bookmory era de ${(daily['goal'] as num?)?.round()} páginas; a Biblioteca mede a meta diária em minutos, então ela não foi copiada.');
      }
    });

    // Capas remotas (fora da transação: rede).
    if (downloadCover != null && remoteCovers.isNotEmpty) {
      var done = 0;
      for (final e in remoteCovers.entries) {
        final name = await downloadCover(e.key, e.value);
        if (name != null) {
          await (db.update(db.books)..where((x) => x.id.equals(e.key))).write(BooksCompanion(coverFile: Value(name)));
          rep.coversDownloaded++;
        } else {
          rep.coversMissing++;
        }
        onProgress?.call(++done, remoteCovers.length);
      }
    } else {
      rep.coversMissing += remoteCovers.length;
    }
    return rep;
  }

  static String? _seriesName(BookmoryArchive a, Object? key) {
    final k = _nz(key);
    if (k == null) return null;
    return _nz(a.store('series')[k]?['name'] ?? a.store('series')[k]?['title']);
  }

  static String? _nz(Object? v) {
    final s = (v is String ? v : '').trim();
    return s.isEmpty ? null : s;
  }
}
