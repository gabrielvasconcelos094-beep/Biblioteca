import 'dart:convert';
import 'dart:io';

import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Uma linha do log de leitura. Base da evidência objetiva dos testes em
/// aparelho físico (Consulta 4): o usuário exporta e devolve o arquivo.
final class DiagnosticEntry {
  final DateTime at;
  final String kind; // session_start, detect, progress, accepted, rejected, ambiguous, hint, camera_error, lookup, saved…
  final Map<String, Object?> data;
  DiagnosticEntry(this.kind, this.data) : at = DateTime.now();

  Map<String, Object?> toJson() => {'t': at.toIso8601String(), 'kind': kind, ...data};
}

class DiagnosticLog extends ChangeNotifier {
  DiagnosticLog._();
  static final DiagnosticLog instance = DiagnosticLog._();

  /// Faixa de depuração sobre a câmera: só depois de abrir o Diagnóstico (5 toques no título do Início).
  static bool showScannerHud = false;

  static const _max = 3000;
  final List<DiagnosticEntry> entries = [];

  void add(String kind, [Map<String, Object?> data = const {}]) {
    entries.add(DiagnosticEntry(kind, data));
    if (entries.length > _max) entries.removeRange(0, entries.length - _max);
    notifyListeners();
  }

  void clear() {
    entries.clear();
    notifyListeners();
  }

  Future<Map<String, Object?>> deviceInfo() async {
    try {
      final a = await DeviceInfoPlugin().androidInfo;
      return {
        'model': '${a.manufacturer} ${a.model}',
        'android': a.version.release,
        'sdk': a.version.sdkInt,
        'is_physical': a.isPhysicalDevice,
      };
    } on Object catch (e) {
      return {'error': e.toString()};
    }
  }

  /// Grava `diagnostics/leitor-<timestamp>.json` e devolve o arquivo.
  Future<File> export() async {
    final dir = await getApplicationDocumentsDirectory();
    final out = Directory(p.join(dir.path, 'diagnostics'));
    await out.create(recursive: true);
    final stamp = DateTime.now().toIso8601String().replaceAll(':', '-');
    final f = File(p.join(out.path, 'leitor-$stamp.json'));
    await f.writeAsString(const JsonEncoder.withIndent(' ').convert({
      'app': 'Biblioteca (PoC leitor ISBN)',
      'device': await deviceInfo(),
      'entries': entries.map((e) => e.toJson()).toList(),
    }));
    return f;
  }
}
