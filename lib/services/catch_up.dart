import 'dart:async';
import 'dart:convert';

import 'package:book_lookup/book_lookup.dart' show BookSearch, clubCovers;
import 'package:flutter/foundation.dart';
import 'package:isbn_core/isbn_core.dart';

import '../data/app_database.dart';
import '../data/book_repository.dart';
import '../data/cover_store.dart';
import '../domain/found_data.dart';
import '../features/add_book/add_book_flow.dart';
import 'author_check.dart';
import 'import/book_pack.dart' show PackBook;
import 'import/pack_covers.dart';

/// O que o app completa sozinho, em segundo plano: primeiro as capas que um
/// arquivo importado só apontava (um endereço na internet), depois os dados e as
/// capas dos livros que entraram sem eles. Uma rodada de cada vez. O que não
/// terminar fica guardado e continua na próxima abertura ou quando a internet
/// voltar.
class CatchUp extends ChangeNotifier {
  static const _key = 'covers.queue';

  /// Muda quando as fontes passam a saber mais. Na primeira vez que uma versão do
  /// app abre com outro número, os livros a que falta algo são perguntados de novo.
  static const _sourcesKey = 'lookup.sources', _sources = '5';

  final AppDatabase db;
  final CoverStore covers;
  final AddBookFlow flow;
  late final BookRepository _repo = BookRepository(db);
  final AuthorCheck authors;
  final BookSearch? search;
  CatchUp(this.db, this.covers, this.flow, {this.search}) : authors = AuthorCheck(db, flow, search) {
    flow.completing.addListener(notifyListeners);
  }

  Future<void>? _running;
  bool get running => _running != null;

  int _done = 0, _total = 0;
  bool _again = false;

  /// Quantos já foram vistos, de quantos; nulo quando não há nada em andamento.
  ({int done, int total})? get progress {
    if (_total > 0) return (done: _done, total: _total);
    final f = flow.completing.value;
    return f == null ? null : (done: f.$1, total: f.$2);
  }

  static Future<Map<int, String>> _read(AppDatabase db) async {
    final v = await (db.select(db.appSettings)..where((s) => s.key.equals(_key))).getSingleOrNull();
    if (v == null) return {};
    try {
      return {for (final e in (jsonDecode(v.value) as Map<String, dynamic>).entries) int.parse(e.key): e.value as String};
    } on Object {
      return {}; // ilegível: a busca pelo ISBN ainda pode achar a capa
    }
  }

  static Future<void> _write(AppDatabase db, Map<int, String> urls) => urls.isEmpty
      ? (db.delete(db.appSettings)..where((s) => s.key.equals(_key))).go()
      : db.into(db.appSettings).insertOnConflictUpdate(
          AppSettingsCompanion.insert(key: _key, value: jsonEncode({for (final e in urls.entries) '${e.key}': e.value})));

  /// Guarda os endereços para baixar depois (dentro da transação da importação).
  static Future<void> enqueue(AppDatabase db, Map<int, String> urls) async {
    if (urls.isNotEmpty) await _write(db, {...await _read(db), ...urls});
  }

  static Future<void> forget(AppDatabase db, Iterable<int> bookIds) async =>
      _write(db, (await _read(db))..removeWhere((id, _) => bookIds.contains(id)));

  /// Quantos livros ainda esperam capa ou dados da internet.
  Future<int> waiting() async {
    final looked = await db.select(db.pendingLookups).get();
    final ids = {...(await _read(db)).keys};
    if (looked.isNotEmpty) {
      final rows = await (db.select(db.books)..where((b) => b.isbn13.isIn([for (final l in looked) l.isbn13]))).get();
      ids.addAll(rows.map((b) => b.id));
    }
    return ids.length;
  }

  Future<void> run({bool force = false}) {
    if (_running != null) {
      _again |= force; // o que entrou no meio de uma rodada é visto na seguinte
      return _running!;
    }
    return _running = _round(force).whenComplete(() {
      _running = null;
      _total = _done = 0;
      notifyListeners();
      if (_again) {
        _again = false;
        unawaited(run());
      }
    });
  }

  Future<void> _round(bool force) async {
    await _askAgain();
    await _downloadCovers();
    await authors.run();
    await flow.completePending(force: force);
    await _coversByTitle();
  }

  /// Põe na fila, uma vez só, os livros com ISBN a que falta página, autor, idioma
  /// ou capa. Os que não têm ISBN não são perguntados a ninguém, mas podem ser de um
  /// clube do livro. Só o que está em branco é preenchido.
  Future<void> _askAgain() => db.transaction(() async {
        final v = await (db.select(db.appSettings)..where((s) => s.key.equals(_sourcesKey))).getSingleOrNull();
        if (v?.value == _sources) return;
        final clubs = <int, String>{}, queued = (await _read(db)).keys.toSet();
        for (final b in await db.select(db.books).get()) {
          final own = BookRepository.decodeList(b.userEditedFields);
          final lacks = [
            if (!own.contains('pageCount') && b.pageCount == null) 'pageCount',
            if (!own.contains('authors') && b.authors == '[]') 'authors',
            if (!own.contains('languageCode') && b.languageCode == null) 'languageCode',
            if (b.coverFile == null && !BookRepository.coverEditedByUser(b)) 'cover',
          ];
          if (b.isbn13 == null && lacks.contains('cover')) {
            final c = clubCovers(title: b.title, authors: BookRepository.decodeList(b.authors), publisher: b.publisher, year: b.publishedYear);
            if (c.sure.followedBy(c.likely).firstOrNull case final url?) clubs[b.id] = url;
          }
          if (b.isbn13 == null || lacks.isEmpty || onlyIsbn(b)) continue;
          if (parseManual(b.isbn13!) case IsbnAccepted(:final isbn)) await _repo.addPending(isbn);
        }
        await enqueue(db, clubs..removeWhere((id, _) => queued.contains(id)));
        await db.into(db.appSettings).insertOnConflictUpdate(AppSettingsCompanion.insert(key: _sourcesKey, value: _sources));
      });

  /// Livros por cuja capa já se perguntou pelo título.
  static const _titledKey = 'covers.titled';

  /// Os que continuam sem capa, muitos deles sem ISBN: pergunta uma vez pelo título e
  /// autor. Aqui ninguém está olhando, e por isso só serve a capa da mesma editora.
  Future<void> _coversByTitle() async {
    final search = this.search;
    if (search == null) return;
    final v = await (db.select(db.appSettings)..where((s) => s.key.equals(_titledKey))).getSingleOrNull();
    final asked = {...?v?.value.split(',').map(int.tryParse).nonNulls};
    // Um ISBN que já se perguntou duas vezes, nenhuma fonte tem.
    final waiting = {for (final l in await db.select(db.pendingLookups).get()) if (l.attempts < 2) l.isbn13}, queued = await _read(db);
    final todo = [
      for (final b in await db.select(db.books).get())
        if (b.coverFile == null && b.publisher != null && b.authors != '[]' && !onlyIsbn(b) && !BookRepository.coverEditedByUser(b) && !asked.contains(b.id) && !waiting.contains(b.isbn13) && !queued.containsKey(b.id)) b,
    ].take(60).toList();
    var failed = 0;
    for (final b in todo) {
      if (failed >= 3) break;
      final r = await PackCovers.byTitle(search, covers,
          PackBook(group: '', title: b.title, authors: BookRepository.decodeList(b.authors), publisher: b.publisher, language: b.languageCode), sameEdition: true);
      if (r.cover case final c?) await _repo.fillCover(b.id, () => covers.save(b.id, c.image));
      if (r.failed) {
        failed++;
        continue;
      }
      failed = 0;
      asked.add(b.id);
    }
    if (todo.isNotEmpty) {
      await db.into(db.appSettings).insertOnConflictUpdate(AppSettingsCompanion.insert(key: _titledKey, value: asked.join(',')));
    }
  }

  Future<void> _downloadCovers() async {
    final left = await _read(db);
    if (left.isEmpty) return;
    final todo = left.entries.toList();
    _seen
      ..clear()
      ..addAll(left.keys);
    _total = todo.length;
    _done = 0;
    notifyListeners();
    var unreachable = 0;
    Future<void> worker() async {
      // Quatro seguidas sem resposta: não há internet, fica para depois.
      while (todo.isNotEmpty && unreachable < 4) {
        final e = todo.removeAt(0);
        var failed = false;
        final c = await covers.fetch(e.value, onUnreachable: () => failed = true);
        unreachable = failed ? unreachable + 1 : 0;
        if (!failed) left.remove(e.key);
        final row = c == null ? null : await _repo.byId(e.key);
        if (c != null && row != null && await _repo.fillCover(row.id, () => covers.save(row.id, c))) {
          // A consulta pelo ISBN era só pela capa.
          if (row.isbn13 != null && row.pageCount != null && row.languageCode != null && row.authors != '[]') {
            await _repo.removePending(row.isbn13!);
          }
        }
        _done++;
        if (_done % 10 == 0) await _save(left);
        notifyListeners();
      }
    }

    await Future.wait([for (var i = 0; i < 4; i++) worker()]);
    await _save(left);
    _total = _done = 0;
  }

  /// Só tira da fila o que esta rodada resolveu: outra importação pode ter
  /// acrescentado livros no meio dela.
  Future<void> _save(Map<int, String> left) => db.transaction(() async {
        final now = await _read(db);
        await _write(db, {for (final e in now.entries) if (left.containsKey(e.key) || !_seen.contains(e.key)) e.key: e.value});
      });

  /// Livros da rodada em andamento.
  final _seen = <int>{};

  @override
  void dispose() {
    flow.completing.removeListener(notifyListeners);
    super.dispose();
  }
}
