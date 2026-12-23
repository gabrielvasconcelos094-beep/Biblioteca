
import 'package:flutter/services.dart';

import '../domain/page_text.dart';

/// Um toque em Pausar ou Retomar na notificação ou no widget.
typedef TimerTap = ({bool pause, DateTime at});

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

  /// Versão instalada: "1.8.0".
  static Future<String?> version() => _call<String>('version');

  /// Mantém a tela acesa durante a leitura cronometrada.
  static Future<void> keepScreenOn(bool on) => _call<void>('keepOn', on);

  /// Com senha, a lista de apps recentes não mostra o conteúdo (Android 13+).
  static Future<void> hideInRecents(bool on) => _call<void>('hideInRecents', on);

  /// Bipe curto de leitura confirmada; obedece ao modo silencioso.
  static Future<void> beep() => _call<void>('beep');

  /// Abre um endereço no navegador. Falso se não há navegador.
  static Future<bool> openUrl(String url) async => await _call<bool>('openUrl', url) ?? false;

  /// Até o Android 9, pede acesso aos arquivos para guardar em Downloads e na
  /// galeria; do 10 em diante não é preciso pedir nada.
  static Future<bool> askStorage() async => await _call<bool>('askStorage') ?? false;

  /// Copia o arquivo para Downloads/Biblioteca. Falso sem esse acesso.
  static Future<bool> copyToDownloads(String path, String name) async =>
      await _call<bool>('copyToDownloads', {'path': path, 'name': name}) ?? false;

  /// Apaga as cópias mais antigas que este app gravou em Downloads/Biblioteca.
  static Future<void> pruneDownloads(String prefix, int keep) => _call<void>('pruneDownloads', {'prefix': prefix, 'keep': keep});

  /// Guarda a imagem em Imagens/Biblioteca, à vista na galeria. Falso sem
  /// [askStorage].
  static Future<bool> saveImage(String path, String name) async => await _call<bool>('saveImage', {'path': path, 'name': name}) ?? false;

  /// Abre a impressão do Android com um PDF pronto.
  static Future<bool> printPdf(String path, String name) async => await _call<bool>('printPdf', {'path': path, 'name': name}) ?? false;

  /// O que o corretor do aparelho estranha em [text]: início ("at"), tamanho
  /// ("length") e sugestões ("words") de cada palavra. Nulo se ele não tem o
  /// idioma [language] ("fr", "pt-BR") ou não respondeu.
  static Future<List<Object?>?> spelling(String language, String text) =>
      _call<List<Object?>>('spelling', {'language': language, 'text': text}).timeout(const Duration(seconds: 6), onTimeout: () => null);

  /// As palavras de uma foto, lidas no próprio aparelho (sem internet).
  static Future<PhotoText?> readText(String path) async {
    final r = await _call<Map<Object?, Object?>>('readText', path);
    if (r == null) return null;
    final words = (r['words']! as List).cast<String>();
    final b = r['boxes']! as List<int>;
    return PhotoText.arranged(Size((r['width']! as int).toDouble(), (r['height']! as int).toDouble()), [
      for (final (i, w) in words.indexed)
        PageWord(w, Rect.fromLTRB(b[i * 6].toDouble(), b[i * 6 + 1].toDouble(), b[i * 6 + 2].toDouble(), b[i * 6 + 3].toDouble()),
            line: b[i * 6 + 4], block: b[i * 6 + 5]),
    ]);
  }

  /// O cronômetro na barra de avisos e no widget (TimerControl.kt); `null` = nenhum aberto.
  static Future<void> showTimer(Map<String, Object?>? timer) => _call<void>('timer', timer);

  /// Pausas e retomadas feitas fora do app, com a hora de cada uma. Só saem uma vez.
  static Future<List<TimerTap>> takeTimerTaps() async => [
        for (final m in (await _call<List<Object?>>('timerTaps') ?? const []).cast<Map<Object?, Object?>>())
          (pause: m['pause']! as bool, at: DateTime.fromMillisecondsSinceEpoch(m['at']! as int)),
      ];

  /// [job] roda quando um desses botões é tocado com o app aberto.
  static void onTimerTap(Future<void> Function() job) => _c.setMethodCallHandler((c) async {
        if (c.method == 'timerTap') await job();
      });

  /// Dados do widget da tela inicial.
  static Future<void> updateWidget(Map<String, Object?> data) => _call<void>('widget', data);
}
