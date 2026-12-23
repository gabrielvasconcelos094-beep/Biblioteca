import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:isbn_core/isbn_core.dart';
import 'package:path/path.dart' as p;
import 'package:sqlite3/sqlite3.dart' as sql;

import '../../core/languages.dart';
import 'incoming.dart';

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

/// Lê o que o Bookmory guardou, no vocabulário da Biblioteca. Nada é inventado:
/// o que o arquivo não diz (começo ou fim de uma leitura) continua sem data.
IncomingLibrary readBookmory(BookmoryArchive a) {
  final remarks = <String>[];
  DateTime? ms(Object? v) => v is num && v > 0 ? DateTime.fromMillisecondsSinceEpoch(v.toInt()) : null;
  double number(Object? v) => v is num ? v.toDouble() : 0;
  String? text(Object? v) => v is String && v.trim().isNotEmpty ? v.trim() : null;
  List<String> names(Object? v) => [for (final x in (v as List? ?? const [])) ?text(x)];
  Iterable<Map<String, dynamic>> maps(Object? v) => (v as List? ?? const []).whereType<Map<String, dynamic>>();

  final tagsOf = <String, List<String>>{};
  for (final t in a.store('tags').values) {
    final name = text(t['name'])?.replaceFirst(RegExp(r'^#+'), '').trim() ?? '';
    if (name.isEmpty) continue;
    for (final id in (t['bids'] as List? ?? const [])) {
      tagsOf.putIfAbsent('$id', () => []).add(name);
    }
  }
  final collections = {for (final e in a.store('collections').entries) e.key: ?text(e.value['name'])};
  final series = {for (final e in a.store('series').entries) e.key: ?(text(e.value['name']) ?? text(e.value['title']))};

  final notesOf = <String, List<IncomingNote>>{};
  for (final n in a.store('notes').values) {
    final body = quillToText((n['content_quill'] ?? n['book_content'] ?? n['content']) as String?);
    if (body.isEmpty) continue;
    final replies = [
      for (final c in (n['comments'] as List? ?? const []))
        ?(c is Map ? text(c['comment'] ?? c['content'] ?? c['text']) : text(c)),
    ];
    final page = number(n['page']).toInt();
    notesOf.putIfAbsent('${n['bid']}', () => []).add(IncomingNote(
          n['type'] == 'BOOK_CONTENT' ? 'quote' : 'thought',
          [body, ...replies].join('\n\n'),
          page: page > 0 && n['page_type'] != 'TIME' ? page : null,
          liked: n['like'] == true,
          at: ms(n['created_at']),
        ));
  }

  final books = <IncomingBook>[];
  final entries = a.store('books').entries.toList()
    ..sort((x, y) => number(x.value['created_at']).compareTo(number(y.value['created_at'])));
  var badIsbn = 0, audio = 0;
  for (final MapEntry(key: key, value: b) in entries) {
    final title = text(b['title']);
    if (title == null) continue;
    var authors = names(b['authors']);
    if (authors.isEmpty) authors = [?text(b['author'])];

    Isbn13? isbn;
    if (text(b['isbn']) case final raw?) {
      final r = parseManual(raw);
      if (r is IsbnAccepted) {
        isbn = r.isbn;
      } else {
        badIsbn++;
      }
    }

    // O progresso pode vir em páginas, em porcentagem ou, no audiolivro, em
    // segundos; `real_total_page` é sempre o total de páginas da edição.
    final unit = b['page_type'];
    final real = number(b['real_total_page']).toInt();
    final total = unit == 'PAGE' ? number(b['total_page']).toInt() : real;
    if (unit == 'TIME') audio++;
    final declared = languageFromName(text(b['language']) ?? '');
    final guessed = declared == null && isbn != null ? languageHintFromIsbn(isbn) : null;

    final reads = [
      for (final r in maps(b['reads']).toList()..sort((x, y) => number(x['nth']).compareTo(number(y['nth']))))
        _read(r, real, ms, number),
    ];
    // Uma nota por livro: a da última leitura avaliada.
    final stars = [number(b['last_read_done_star']), for (final r in maps(b['reads']).toList().reversed) number(r['star'])];
    final rating = stars.firstWhere((s) => s > 0, orElse: () => 0);

    final image = text(b['image']);
    final file = image == null || image.startsWith('http')
        ? null
        : a.images[image.contains('images/books/') ? image.substring(image.indexOf('images/books/')) : image];
    final wished = b['wishlist'] == true;
    books.add(IncomingBook(
      title: title,
      authors: authors,
      translators: names(b['translators']),
      isbn13: isbn?.value,
      language: declared ?? guessed,
      languageGuessed: guessed != null,
      pages: total > 0 ? total : (real > 0 ? real : null),
      publisher: text(b['publisher']),
      year: int.tryParse(RegExp(r'\d{4}').firstMatch('${b['publication_date'] ?? ''}')?.group(0) ?? ''),
      format: switch (b['book_type']) { 'paperBook' || 'hardCover' => 'print', 'eBook' => 'ebook', 'audioBook' => 'audio', _ => null },
      description: text(b['description']),
      series: series['${b['series_key'] ?? ''}'],
      volume: number(b['series_number_decimal'] ?? b['series_number']) > 0 ? number(b['series_number_decimal'] ?? b['series_number']) : null,
      rating: rating > 0 ? rating : null,
      addedAt: ms(b['created_at']),
      wished: wished,
      reads: reads,
      notes: [
        for (final r in maps(b['reads']))
          if (text(r['comment']) case final c?) IncomingNote('summary', c, at: ms(r['end']) ?? ms(r['updated_at'])),
        ...?notesOf[key],
      ],
      tags: tagsOf[key] ?? const [],
      collections: [for (final k in (b['collection_keys'] as List? ?? const [])) ?collections['$k']],
      cover: file == null ? null : Uint8List.fromList(file),
      coverUrl: image != null && image.startsWith('http') ? image.replaceFirst('http://', 'https://') : null,
    ));
  }

  if (badIsbn > 0) {
    remarks.add(badIsbn == 1
        ? 'Um livro tinha um código que não é ISBN: entra sem ele.'
        : '$badIsbn livros tinham um código que não é ISBN: entram sem ele.');
  }
  if (audio > 0) {
    remarks.add(audio == 1
        ? 'O progresso do audiolivro foi convertido de tempo para páginas.'
        : 'O progresso dos $audio audiolivros foi convertido de tempo para páginas.');
  }
  final daily = a.store('goal')['daily_0'];
  if (daily != null && daily['condition'] == 'page') {
    remarks.add('A meta diária era de ${number(daily['goal']).round()} páginas. Aqui ela é em minutos: defina a sua em Configurações.');
  }
  return IncomingLibrary(
    IncomingSource.bookmory,
    books,
    yearGoals: {
      for (final e in a.store('yearly_goal').entries)
        if (int.tryParse(e.key) case final y? when number(e.value['goal']) > 0) y: number(e.value['goal']).round(),
    },
    remarks: remarks,
  );
}

IncomingRead _read(Map<String, dynamic> r, int bookPages, DateTime? Function(Object?) ms, double Function(Object?) number) {
  final status = switch (r['status']) { 'DONE' => 'done', 'GIVE_UP' => 'gaveUp', 'READING' => 'reading', _ => 'paused' };
  final unit = r['page_type'];
  final real = number(r['real_total_page']) > 0 ? number(r['real_total_page']) : bookPages.toDouble();
  final total = number(r['total_page']);
  int page(Object? v) {
    if (unit == 'PAGE') return number(v).round();
    return total <= 0 ? 0 : (number(v) / total * real).clamp(0, real).round();
  }

  // A página anotada no fim de uma sessão traz o mesmo instante dela: juntas,
  // dizem de quantas páginas foi a sessão (e a velocidade de leitura).
  final logs = {
    for (final l in (r['page_log_list'] as List? ?? const []).whereType<Map<String, dynamic>>())
      if (ms(l['created_at']) case final at?) at: page(l['page']),
  };
  final timed = <({DateTime at, int seconds, int? page})>[];
  for (final t in (r['read_timer_list'] as List? ?? const []).whereType<Map<String, dynamic>>()) {
    final saved = ms(t['created_at']);
    final at = ms(t['read_started_at']) ?? saved;
    final seconds = number(t['elapsed_sec']).round();
    if (at == null || seconds < 1) continue;
    final same = saved == null ? null : logs.keys.where((x) => x.difference(saved).inSeconds.abs() <= 5).firstOrNull;
    timed.add((at: at, seconds: seconds, page: same == null ? null : logs.remove(same)));
  }

  return IncomingRead(
    status,
    start: ms(r['start']),
    end: status == 'done' || status == 'gaveUp' ? ms(r['end']) : null,
    page: page(r['page']),
    pages: [for (final e in logs.entries) (e.key, e.value)]..sort((x, y) => x.$1.compareTo(y.$1)),
    timed: timed..sort((x, y) => x.at.compareTo(y.at)),
  );
}

/// Texto puro de um documento Quill (lista de `{insert: ...}`).
String quillToText(String? raw) {
  if (raw == null || raw.trim().isEmpty) return '';
  try {
    final ops = jsonDecode(raw);
    if (ops is List) return [for (final op in ops) if (op is Map && op['insert'] is String) op['insert'] as String].join().trim();
  } on FormatException {/* não é Quill: devolve o texto */}
  return raw.trim();
}
