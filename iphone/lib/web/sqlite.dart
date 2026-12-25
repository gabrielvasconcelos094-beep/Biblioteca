import 'dart:typed_data';

import 'package:drift/drift.dart';
import 'package:drift/wasm.dart';
import 'package:sqlite3/wasm.dart';
import 'package:typed_data/typed_buffers.dart';

import 'io.dart';

/// O banco do Biblio no navegador: o mesmo SQLite, com o arquivo no IndexedDB.
/// Roda na própria página. O iPhone encerra trabalhadores em segundo plano, e uma
/// trava (biblio.js) garante que só uma página de cada vez o abre.
abstract final class WebSqlite {
  static const _file = '/biblioteca.sqlite', _store = 'biblio';
  static WasmSqlite3? _engine;
  static IndexedDbFileSystem? _disk;
  static int _turn = 0;

  static Future<WasmSqlite3> _load() async => _engine ??= await WasmSqlite3.loadFromUrl(Uri.parse('sqlite3.wasm'));

  static Future<IndexedDbFileSystem> _open() async {
    final engine = await _load();
    if (_disk case final d?) return d;
    final d = await IndexedDbFileSystem.open(dbName: _store, vfsName: 'biblio${_turn++}');
    engine.registerVirtualFileSystem(d, makeDefault: true);
    return _disk = d;
  }

  /// Antes de uma versão nova mexer no banco, guarda uma cópia dele como estava.
  /// Ficam as duas últimas.
  static Future<QueryExecutor> open(int version) async {
    final disk = await _open();
    final raw = _bytes(disk);
    if (raw != null && raw.length > 64) {
      final was = ByteData.sublistView(raw, 60, 64).getUint32(0);
      if (was > 0 && was < version) {
        await Disk.write('${Disk.root}/backups/antes-da-versao-$version.sqlite', raw);
        final old = [
          for (final k in Disk.under('${Disk.root}/backups'))
            if (RegExp(r'antes-da-versao-(\d+)\.sqlite$').firstMatch(k) case final m?) (int.parse(m[1]!), k),
        ]..sort((a, b) => b.$1.compareTo(a.$1));
        await Disk.remove([for (final (_, k) in old.skip(2)) k]);
      }
    }
    return WasmDatabase(sqlite3: _engine!, path: _file, fileSystem: disk);
  }

  static Uint8List? _bytes(IndexedDbFileSystem disk) {
    if (disk.xAccess(_file, 0) == 0) return null;
    final f = disk.xOpen(Sqlite3Filename(_file), SqlFlag.SQLITE_OPEN_READWRITE).file;
    try {
      final b = Uint8List(f.xFileSize());
      if (b.isNotEmpty) f.xRead(b, 0);
      return b;
    } finally {
      f.xClose();
    }
  }

  /// Tira do caminho o banco que não abre: guarda o arquivo com outro nome e só
  /// depois começa um vazio.
  static Future<void> setAside(String to) async {
    final disk = await _open();
    final raw = _bytes(disk);
    if (raw != null) await Disk.write(to, raw);
    for (final tail in const ['', '-journal', '-wal']) {
      if (disk.xAccess('$_file$tail', 0) != 0) disk.xDelete('$_file$tail', 0);
    }
    await disk.flush();
  }

  /// Abre um banco solto (backup do Bookmory), só para leitura.
  static CommonDatabase openBytes(Uint8List bytes) {
    final name = 'lido${_turn++}';
    final m = InMemoryFileSystem(name: name)..fileData['/x'] = (Uint8Buffer()..addAll(bytes));
    _engine!.registerVirtualFileSystem(m);
    return _engine!.open('/x', vfs: name, mode: OpenMode.readOnly);
  }
}
