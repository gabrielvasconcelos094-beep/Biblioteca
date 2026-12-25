import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

/// O pedaço de `dart:io` que o Biblio usa, sobre o armazenamento do navegador.
///
/// Os arquivos ficam no IndexedDB, em dois lugares: `meta` (tamanho e data de cada
/// um, lidos todos ao abrir) e `bytes` (o conteúdo, lido só quando é pedido). Cada
/// mudança mexe nos dois na mesma transação: ou vale inteira, ou não vale.
/// O que está em [temporary] fica só na memória.
abstract final class Disk {
  static const root = '/biblio', temporary = '/tmp';

  static late web.IDBDatabase _db;
  static final _meta = <String, ({int size, int time})>{};
  static final _memory = <String, Uint8List>{};
  static final _folders = <String>{root, temporary};

  /// Chamado se o navegador derrubar a ligação com o armazenamento.
  static void Function()? onLost;

  static bool _isTemporary(String path) => path.startsWith('$temporary/');

  static Future<JSAny?> _done(web.IDBRequest r) {
    final c = Completer<JSAny?>();
    r.onsuccess = ((web.Event _) => c.complete(r.result)).toJS;
    r.onerror = ((web.Event _) => c.completeError(FileSystemException(r.error?.message ?? 'O armazenamento não respondeu.'))).toJS;
    return c.future;
  }

  static Future<void> open() async {
    final r = web.window.indexedDB.open('biblio-arquivos', 1);
    r.onupgradeneeded = ((web.Event _) {
      final db = r.result! as web.IDBDatabase;
      db.createObjectStore('meta');
      db.createObjectStore('bytes');
    }).toJS;
    _db = (await _done(r))! as web.IDBDatabase;
    _db.onclose = ((web.Event _) => onLost?.call()).toJS;
    _meta.clear();
    final s = _db.transaction('meta'.toJS, 'readonly').objectStore('meta');
    final keys = _done(s.getAllKeys()), values = _done(s.getAll());
    final k = (await keys)! as JSArray<JSString>, v = (await values)! as JSArray<JSString>;
    for (var i = 0; i < k.length; i++) {
      final [size, time] = v.toDart[i].toDart.split(' ').map(int.parse).toList();
      _meta[k.toDart[i].toDart] = (size: size, time: time);
    }
  }

  /// Uma transação de escrita. Só termina quando o navegador confirma a gravação.
  static Future<void> _write(void Function(web.IDBObjectStore meta, web.IDBObjectStore bytes) job) {
    final c = Completer<void>();
    final t = _db.transaction(['meta'.toJS, 'bytes'.toJS].toJS, 'readwrite', web.IDBTransactionOptions(durability: 'strict'));
    void fail(web.Event _) {
      if (!c.isCompleted) c.completeError(FileSystemException(t.error?.message ?? 'Não deu para gravar. Veja se há espaço livre.'));
    }

    t.oncomplete = ((web.Event _) => c.complete()).toJS;
    t.onabort = fail.toJS;
    t.onerror = fail.toJS;
    job(t.objectStore('meta'), t.objectStore('bytes'));
    return c.future;
  }

  static bool has(String path) => _memory.containsKey(path) || _meta.containsKey(path);
  static int size(String path) => _memory[path]?.length ?? _meta[path]?.size ?? (throw FileSystemException('Arquivo não encontrado', path));
  static DateTime time(String path) => switch (_meta[path]) { final m? => DateTime.fromMillisecondsSinceEpoch(m.time), _ => DateTime.now() };
  static Uint8List? inMemory(String path) => _memory[path];

  static Future<Uint8List> read(String path) async {
    if (path.startsWith('blob:')) {
      // Foto que acabou de ser escolhida.
      final r = await web.window.fetch(path.toJS).toDart;
      return (await r.arrayBuffer().toDart).toDart.asUint8List();
    }
    if (_memory[path] case final b?) return b;
    if (!_meta.containsKey(path)) throw FileSystemException('Arquivo não encontrado', path);
    final v = await _done(_db.transaction('bytes'.toJS, 'readonly').objectStore('bytes').get(path.toJS));
    if (v == null) throw FileSystemException('Arquivo não encontrado', path);
    return (v as JSArrayBuffer).toDart.asUint8List();
  }

  static Future<void> write(String path, Uint8List bytes) async {
    if (_isTemporary(path)) {
      _memory[path] = bytes;
      return;
    }
    // Uma cópia justa: [bytes] pode ser uma janela de um bloco bem maior.
    final own = Uint8List.fromList(bytes).buffer.toJS;
    final m = (size: bytes.length, time: DateTime.now().millisecondsSinceEpoch);
    await _write((meta, data) {
      data.put(own, path.toJS);
      meta.put('${m.size} ${m.time}'.toJS, path.toJS);
    });
    _meta[path] = m;
  }

  static Future<void> remove(Iterable<String> paths) async {
    final l = paths.toList();
    for (final p in l) {
      _memory.remove(p);
    }
    final kept = l.where(_meta.containsKey).toList();
    if (kept.isEmpty) return;
    await _write((meta, data) {
      for (final p in kept) {
        data.delete(p.toJS);
        meta.delete(p.toJS);
      }
    });
    kept.forEach(_meta.remove);
  }

  static Future<void> move(String from, String to) => moveAll({from: to});

  /// Todos numa transação só: ou mudam todos de lugar, ou nenhum.
  static Future<void> moveAll(Map<String, String> paths) async {
    if (paths.isEmpty) return;
    final own = [for (final from in paths.keys) Uint8List.fromList(await read(from)).buffer.toJS];
    if (paths.entries.any((e) => _isTemporary(e.key) || _isTemporary(e.value))) {
      for (final (i, to) in paths.values.indexed) {
        await write(to, own[i].toDart.asUint8List());
      }
      return remove(paths.keys);
    }
    final kept = {for (final e in paths.entries) e.value: _meta[e.key]!};
    await _write((meta, data) {
      for (final (i, MapEntry(key: from, value: to)) in paths.entries.indexed) {
        data.put(own[i], to.toJS);
        meta.put('${kept[to]!.size} ${kept[to]!.time}'.toJS, to.toJS);
        data.delete(from.toJS);
        meta.delete(from.toJS);
      }
    });
    paths.keys.forEach(_meta.remove);
    _meta.addAll(kept);
  }

  static Iterable<String> under(String folder) => [..._meta.keys, ..._memory.keys].where((k) => k.startsWith('$folder/'));
}

class FileSystemException implements Exception {
  final String message;
  final String? path;
  const FileSystemException([this.message = '', this.path]);
  @override
  String toString() => 'FileSystemException: $message${path == null ? '' : ' ($path)'}';
}

abstract class FileSystemEntity {
  final String path;
  const FileSystemEntity(this.path);
  Directory get parent => Directory(path.substring(0, path.lastIndexOf('/').clamp(0, path.length)));
}

class File extends FileSystemEntity {
  const File(super.path);

  Future<bool> exists() async => Disk.has(path);
  bool existsSync() => Disk.has(path);
  int lengthSync() => Disk.size(path);
  Future<int> length() async => Disk.size(path);
  Future<DateTime> lastModified() async => Disk.time(path);

  Future<Uint8List> readAsBytes() => Disk.read(path);
  Future<String> readAsString() async => utf8.decode(await readAsBytes());

  /// Só para o que está na pasta temporária.
  Uint8List readAsBytesSync() => Disk.inMemory(path) ?? (throw FileSystemException('Só dá para ler assim um arquivo temporário', path));

  Future<File> writeAsBytes(List<int> bytes, {bool flush = false}) async {
    await Disk.write(path, bytes is Uint8List ? bytes : Uint8List.fromList(bytes));
    return this;
  }

  Future<File> writeAsString(String text) => writeAsBytes(utf8.encode(text));

  /// Só na pasta temporária, onde gravar é imediato.
  void writeAsBytesSync(List<int> bytes, {bool flush = false}) => unawaited(writeAsBytes(bytes));
  void createSync({bool recursive = false}) => writeAsBytesSync(Uint8List(0));

  Future<void> delete() => Disk.remove([path]);
  void deleteSync() => unawaited(delete());

  Future<File> rename(String to) async {
    await Disk.move(path, to);
    return File(to);
  }
}

class Directory extends FileSystemEntity {
  const Directory(super.path);

  Future<bool> exists() async => existsSync();
  bool existsSync() => Disk._folders.contains(path) || Disk.under(path).isNotEmpty;
  Future<Directory> create({bool recursive = false}) async {
    createSync();
    return this;
  }

  void createSync({bool recursive = false}) => Disk._folders.add(path);

  /// Só os arquivos diretamente nesta pasta.
  List<FileSystemEntity> listSync() => [
        for (final k in Disk.under(path))
          if (!k.substring(path.length + 1).contains('/')) File(k),
      ];
  Stream<FileSystemEntity> list() => Stream.fromIterable(listSync());

  Future<void> delete({bool recursive = false}) async {
    await Disk.remove(Disk.under(path).toList());
    Disk._folders.remove(path);
  }
}
