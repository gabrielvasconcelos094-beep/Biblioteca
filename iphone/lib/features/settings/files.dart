import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../services/lock.dart';
import '../../web/page.dart';

/// A pessoa escolhe um arquivo do aparelho. Nulo = desistiu.
Future<Uint8List?> pickFileBytes() => LockGate.whileExternal(WebPage.pick);

/// Abre o compartilhar do iPhone, que também guarda em Arquivos e imprime.
/// Falso = desistiu.
Future<bool> shareFile(File f, {String? subject}) async {
  final bytes = await f.readAsBytes();
  return LockGate.whileExternal(() => WebPage.share(files: {p.basename(f.path): bytes}, title: subject));
}

Future<bool> shareText(String text, {String? subject}) => LockGate.whileExternal(() => WebPage.share(text: text, title: subject));

Future<File> fileToShare(String name, String content) => bytesToShare(name, utf8.encode(content));

/// Um arquivo pronto para sair do app, só na memória.
Future<File> bytesToShare(String name, Uint8List bytes) async {
  final dir = Directory(p.join((await getTemporaryDirectory()).path, 'enviar'));
  if (await dir.exists()) await dir.delete(recursive: true);
  return File(p.join(dir.path, name)).writeAsBytes(bytes);
}
