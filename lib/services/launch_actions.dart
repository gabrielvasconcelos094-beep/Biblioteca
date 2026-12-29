import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Pedidos de abertura vindos de fora do app: notificação, atalho do ícone ou
/// widget da tela inicial. A casca do app atende e limpa.
///
/// Destinos: `scan`, `search`, `locate`, `library`, `review`, `read`
/// (marcar o progresso do lido por último), `page:<id>`, `home`, `book:<id>`.
class LaunchActions extends ValueNotifier<String?> {
  LaunchActions() : super(null);

  static const _channel = MethodChannel('br.app.biblioteca/launch');

  /// Ouve o Android e busca o pedido que abriu o app, se houve um.
  Future<void> attach() async {
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'open') open(call.arguments as String?);
    });
    try {
      open(await _channel.invokeMethod<String>('initial'));
    } on Object {
      // sem o lado Android (testes): nada a fazer
    }
  }

  void open(String? target) {
    if (target == null || target.isEmpty) return;
    // Mesmo destino duas vezes seguidas também precisa avisar.
    value = null;
    value = target;
  }

  /// Devolve o pedido pendente e o dá por atendido.
  String? take() {
    final v = value;
    value = null;
    return v;
  }
}
