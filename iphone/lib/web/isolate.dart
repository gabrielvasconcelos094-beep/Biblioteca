import 'dart:async';

/// No navegador não há isolates: o trabalho roda aqui mesmo, depois de dar à tela
/// a chance de mostrar que está ocupada.
abstract final class Isolate {
  static Future<R> run<R>(FutureOr<R> Function() job) async {
    await Future<void>.delayed(const Duration(milliseconds: 30));
    return job();
  }
}
