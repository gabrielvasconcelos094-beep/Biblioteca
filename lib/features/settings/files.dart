import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../services/device.dart';
import '../../services/lock.dart';

/// A pessoa escolhe um arquivo do aparelho. Nulo = desistiu.
Future<Uint8List?> pickFileBytes() async {
  final files = await LockGate.whileExternal(() => FilePicker.pickFiles(type: FileType.any));
  final path = files.isEmpty ? null : files.first.path;
  return path == null ? null : File(path).readAsBytes();
}

/// Abre o "compartilhar" do Android. Verdadeiro se um destino foi escolhido.
Future<bool> shareFile(File f, {String? subject}) async {
  final r = await LockGate.whileExternal(() => SharePlus.instance.share(ShareParams(files: [XFile(f.path)], subject: subject)));
  return r.status == ShareResultStatus.success;
}

Future<bool> shareText(String text, {String? subject}) async {
  final r = await LockGate.whileExternal(() => SharePlus.instance.share(ShareParams(text: text, subject: subject)));
  return r.status == ShareResultStatus.success;
}

/// Guarda em Downloads/Biblioteca, pedindo acesso se for preciso (até o Android
/// 9). Falso = não deu.
Future<bool> saveToDownloads(File f) async =>
    await LockGate.whileExternal(Device.askStorage) && await Device.copyToDownloads(f.path, p.basename(f.path));

/// Grava um texto para compartilhar.
Future<File> fileToShare(String name, String content) => bytesToShare(name, utf8.encode(content));

/// Grava um arquivo para sair do app. A pasta é esvaziada antes: exportações
/// antigas não ficam ocupando espaço.
Future<File> bytesToShare(String name, Uint8List bytes) async {
  final dir = Directory(p.join((await getTemporaryDirectory()).path, 'enviar'));
  if (await dir.exists()) await dir.delete(recursive: true);
  await dir.create(recursive: true);
  return File(p.join(dir.path, name)).writeAsBytes(bytes, flush: true);
}
