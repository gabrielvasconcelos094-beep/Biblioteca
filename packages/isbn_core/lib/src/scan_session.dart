import 'isbn.dart';

/// Leitura bruta entregue pelo motor de reconhecimento (ML Kit via mobile_scanner).
/// É a fronteira do módulo: nada aqui conhece câmera nem plugin.
final class RawDetection {
  final String value;

  /// Nome do formato (ex.: 'ean13'). O módulo só usa para diagnóstico.
  final String format;
  const RawDetection(this.value, {this.format = 'ean13'});
}

/// Parâmetros do consenso (valores aprovados na Consulta 2/3).
final class ScanConfig {
  /// Leituras iguais necessárias para aceitar.
  final int consensusCount;

  /// Janela em que as leituras iguais precisam ocorrer.
  final Duration consensusWindow;

  /// Espera para o mesmo ISBN depois que o usuário cancelou.
  final Duration cooldown;

  /// Tempo sem aceitar nada após o qual mostramos dicas ("falha de leitura"
  /// não é evento: o ML Kit simplesmente não emite nada).
  final Duration hintAfter;

  /// Intervalo mínimo entre feedbacks de "não é um ISBN".
  final Duration rejectFeedbackInterval;

  const ScanConfig({
    this.consensusCount = 2,
    this.consensusWindow = const Duration(seconds: 1),
    this.cooldown = const Duration(seconds: 3),
    this.hintAfter = const Duration(seconds: 8),
    this.rejectFeedbackInterval = const Duration(seconds: 1),
  });
}

/// Eventos emitidos pela sessão de leitura.
sealed class ScanEvent {
  const ScanEvent();
}

/// ISBN confirmado por consenso: a câmera deve pausar e a UI mostrar o card.
final class ScanAccepted extends ScanEvent {
  final Isbn13 isbn;
  const ScanAccepted(this.isbn);
}

/// ISBN válido visto, ainda sem consenso (para o indicador de progresso).
final class ScanProgress extends ScanEvent {
  final Isbn13 isbn;
  final int count;
  const ScanProgress(this.isbn, this.count);
}

/// Código lido que não é ISBN (feedback limitado em frequência).
final class ScanRejected extends ScanEvent {
  final RejectReason reason;
  final String raw;
  const ScanRejected(this.reason, this.raw);
}

/// Dois ou mais ISBNs distintos atingiram o consenso na mesma captura.
final class ScanAmbiguous extends ScanEvent {
  final List<Isbn13> isbns;
  const ScanAmbiguous(this.isbns);
}

/// Estado de uma sessão de leitura: consenso, cooldown e dicas por tempo.
///
/// Determinística: o tempo é sempre passado por quem chama (`now`), o que a
/// torna testável sem relógio real nem câmera.
final class ScanSession {
  final ScanConfig config;
  final DateTime _startedAt;

  final Map<String, _Counter> _counters = {};
  final Map<String, DateTime> _cooldownUntil = {};
  DateTime? _lastRejectFeedback;

  ScanSession({required DateTime now, this.config = const ScanConfig()})
      : _startedAt = now;

  DateTime _hintBase = DateTime.fromMillisecondsSinceEpoch(0);

  /// Processa uma captura (um quadro pode trazer vários códigos).
  /// Retorna o evento mais relevante ou `null` se nada merece reação.
  ScanEvent? onFrame(DateTime now, List<RawDetection> detections) {
    final reached = <Isbn13>[];
    ScanEvent? best;

    for (final d in detections) {
      final result = validateScannedEan13(d.value);
      switch (result) {
        case IsbnRejected(:final reason, :final raw):
          final last = _lastRejectFeedback;
          if (last == null ||
              now.difference(last) >= config.rejectFeedbackInterval) {
            _lastRejectFeedback = now;
            best ??= ScanRejected(reason, raw);
          }
        case IsbnAccepted(:final isbn):
          final until = _cooldownUntil[isbn.value];
          if (until != null && now.isBefore(until)) continue;
          final c = _counters.putIfAbsent(isbn.value, () => _Counter());
          if (c.lastSeen != null &&
              now.difference(c.lastSeen!) > config.consensusWindow) {
            c.count = 0;
          }
          c.count++;
          c.lastSeen = now;
          if (c.count >= config.consensusCount) {
            if (!reached.contains(isbn)) reached.add(isbn);
          } else {
            best = ScanProgress(isbn, c.count);
          }
      }
    }

    if (reached.length == 1) {
      _counters.remove(reached.single.value);
      _hintBase = now;
      return ScanAccepted(reached.single);
    }
    if (reached.length > 1) {
      for (final i in reached) {
        _counters.remove(i.value);
      }
      return ScanAmbiguous(List.unmodifiable(reached));
    }
    return best;
  }

  /// O usuário descartou o ISBN aceito: ignora o mesmo valor por [ScanConfig.cooldown].
  void cancelAccepted(Isbn13 isbn, DateTime now) {
    _cooldownUntil[isbn.value] = now.add(config.cooldown);
    _counters.remove(isbn.value);
    _hintBase = now;
  }

  /// Verdadeiro quando passou [ScanConfig.hintAfter] sem aceitar leitura alguma
  /// desde o início (ou desde a última aceitação/cancelamento).
  bool shouldShowHint(DateTime now) {
    final base = _hintBase.isAfter(_startedAt) ? _hintBase : _startedAt;
    return now.difference(base) >= config.hintAfter;
  }
}

final class _Counter {
  int count = 0;
  DateTime? lastSeen;
}
