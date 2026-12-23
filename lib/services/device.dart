import 'package:flutter/services.dart';

/// O lado Android pequeno demais para um plugin (ver MainActivity.kt). Fora do
/// Android (testes), nada acontece.
abstract final class Device {
  static const _c = MethodChannel('br.app.biblioteca/device');

  static Future<T?> _call<T>(String method, [Object? args]) async {
    try {
      return await _c.invokeMethod<T>(method, args);
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  /// Mantém a tela acesa durante a leitura cronometrada.
  static Future<void> keepScreenOn(bool on) => _call<void>('keepOn', on);

  /// Com senha, a lista de apps recentes não mostra o conteúdo (Android 13+).
  static Future<void> hideInRecents(bool on) => _call<void>('hideInRecents', on);

  /// Bipe curto de leitura confirmada; obedece ao modo silencioso.
  static Future<void> beep() => _call<void>('beep');

  /// Copia o arquivo para Downloads/Biblioteca. Devolve falso se este Android
  /// não permite gravar ali sem pedir acesso aos arquivos (até o 9).
  static Future<bool> copyToDownloads(String path, String name) async =>
      await _call<bool>('copyToDownloads', {'path': path, 'name': name}) ?? false;

  /// Apaga as cópias mais antigas que este app gravou em Downloads/Biblioteca.
  static Future<void> pruneDownloads(String prefix, int keep) => _call<void>('pruneDownloads', {'prefix': prefix, 'keep': keep});

  /// Dados do widget da tela inicial.
  static Future<void> updateWidget(Map<String, Object?> data) => _call<void>('widget', data);
}
