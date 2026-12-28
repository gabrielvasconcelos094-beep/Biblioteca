import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:path/path.dart' as p;

import '../backup.dart';
import 'book_pack.dart';
import 'bookmory_reader.dart';
import 'incoming.dart';
import 'list_reader.dart';
import 'pack_request.dart';
import 'xlsx.dart';

/// Descobre o que é o arquivo pelo CONTEÚDO (o nome não importa) e o lê: uma
/// [IncomingLibrary] para conferir e somar, um [BookPack] para escolher, ou um
/// [BackupContent] nosso para restaurar. Lança [FormatException] com uma frase para a pessoa.
Future<Object> openLibraryFile(Uint8List bytes, Directory tmp) {
  final dir = tmp.path;
  return Isolate.run(() => openLibraryFileSync(bytes, Directory(dir)));
}

Object openLibraryFileSync(Uint8List bytes, Directory tmp) {
  if (bytes.isEmpty) throw const FormatException('O arquivo está vazio.');
  bool starts(List<int> m) => bytes.length >= m.length && [for (var i = 0; i < m.length; i++) bytes[i] == m[i]].every((x) => x);
  if (starts(const [0x50, 0x4B])) {
    final Archive zip;
    try {
      zip = ZipDecoder().decodeBytes(bytes);
    } on Object {
      throw const FormatException('O arquivo compactado está danificado.');
    }
    final names = {for (final f in zip.files) if (f.isFile) p.basename(f.name).toLowerCase(): f};
    if (names.containsKey('biblioteca.json')) return BackupService.openSync(bytes);
    if (names.containsKey(BookPack.entry)) return BookPack.read(zip);
    if (names.containsKey('new_bookmory.db') || names.containsKey('bookmory.db')) return readBookmory(BookmoryArchive.fromZip(bytes, tmp));
    final lists = [for (final e in names.entries) if (e.key.endsWith('.csv') || e.key.endsWith('.tsv')) e.value];
    if (lists.length == 1) return readList(decodeText(lists.single.content));
    if (names.containsKey('workbook.xml')) {
      final sheets = readXlsx(zip).where((s) => s.isNotEmpty).toList();
      if (sheets.isEmpty) throw const FormatException('A planilha está vazia.');
      // A que tem a coluna do título; se nenhuma tem, a primeira explica o erro.
      return readRows(sheets.firstWhere((s) => s.take(10).any(hasTitleColumn), orElse: () => sheets.first));
    }
    throw const FormatException('Não reconheço o conteúdo deste arquivo compactado.');
  }
  if (starts(ascii.encode('SQLite format 3'))) {
    final f = File(p.join(tmp.path, 'importar_${DateTime.now().microsecondsSinceEpoch}.db'))..createSync(recursive: true);
    try {
      f.writeAsBytesSync(bytes, flush: true);
      return readBookmory(BookmoryArchive(BookmoryArchive.readSembastSqlite(f.path), const {}));
    } on Object {
      throw const FormatException('Este banco de dados não é do Bookmory.');
    } finally {
      if (f.existsSync()) f.deleteSync();
    }
  }
  final text = decodeText(bytes);
  if (isPackAnswer(text)) return readPackAnswer(text);
  if (text.trimLeft().startsWith('{')) return BackupService.openSync(bytes);
  if (starts(ascii.encode('%PDF')) || text.contains('\u0000')) {
    throw const FormatException('Este tipo de arquivo não traz uma lista de livros. Use CSV, Excel, o backup do Bookmory ou uma cópia de segurança do Biblio.');
  }
  return readList(text);
}

/// UTF-8, UTF-16 (Excel, "texto Unicode") ou Windows-1252.
String decodeText(Uint8List b) {
  if (b.length > 1 && ((b[0] == 0xFF && b[1] == 0xFE) || (b[0] == 0xFE && b[1] == 0xFF))) {
    final little = b[0] == 0xFF;
    return String.fromCharCodes([for (var i = 2; i + 1 < b.length; i += 2) little ? b[i] | (b[i + 1] << 8) : (b[i] << 8) | b[i + 1]]);
  }
  try {
    return utf8.decode(b);
  } on FormatException {
    return latin1.decode(b);
  }
}
