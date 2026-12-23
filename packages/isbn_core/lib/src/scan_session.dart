import 'isbn.dart';

/// Leitura bruta entregue pelo motor de reconhecimento (ML Kit via mobile_scanner).
/// É a fronteira do módulo: nada aqui conhece câmera nem plugin.
final class RawDetection {
  final String value;

  /// Nome do formato (ex.: 'ean13'). O módulo só usa para diagnóstico.
  final String format;
  const RawDetection(this.value, {this.format = 'ean13'});
}

/// Parâmetros do consenso.
///
/// Histórico: a primeira versão exigia 2 leituras em 1 s. Num aparelho lento
/// (ou com o foco "caçando"), o ML Kit entrega menos de uma leitura por segundo:
/// o contador zerava a cada quadro e a tela ficava em "Segure firme…" para
/// sempre. Hoje a janela acompanha a velocidade real do aparelho e uma leitura
/// sozinha também conclui, se nada a contradisser ([soloAfter]).
final class ScanConfig {
  /// Leituras iguais que confirmam na hora.
  final int consensusCount;

  /// Por quanto tempo uma leitura continua valendo para o consenso.
  final Duration consensusWindow;

  /// Uma leitura única (dígito verificador e prefixo 978/979 já conferidos) é
  /// aceita depois deste tempo se nenhum OUTRO ISBN apareceu na janela.
  final Duration soloAfter;

  /// O livro recém-lido costuma continuar na frente da câmera; só volta a contar
  /// depois de sumir do quadro por este tempo.
  final Duration releaseAfter;

  /// Num aparelho lento as leituras chegam espaçadas, e a espera acima cresce
  /// com o ritmo dele (ver [ScanSession.release]) até este limite.
  final Duration releaseAtMost;

  /// Tempo sem aceitar nada após o qual mostramos dicas ("falha de leitura"
  /// não é evento: o ML Kit simplesmente não emite nada).
  final Duration hintAfter;

  /// Intervalo mínimo entre feedbacks de "não é um ISBN".
  final Duration rejectFeedbackInterval;

  const ScanConfig({
    this.consensusCount = 2,
    this.consensusWindow = const Duration(seconds: 4),
    this.soloAfter = const Duration(milliseconds: 1200),
    this.releaseAfter = const Duration(milliseconds: 2500),
    this.releaseAtMost = const Duration(seconds: 10),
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

/// Estado de uma sessão de leitura: consenso, livro já lido e dicas por tempo.
///
/// Determinística: o tempo é sempre passado por quem chama (`now`), o que a
/// torna testável sem relógio real nem câmera. Quem usa chama [onFrame] a cada
/// captura e [onTick] algumas vezes por segundo (é o que garante que a leitura
/// sempre termina, mesmo que o aparelho não entregue um segundo quadro).
final class ScanSession {
  final ScanConfig config;

  final Map<String, _Counter> _counters = {};
  final Map<String, ({DateTime since, DateTime seen})> _held = {};
  DateTime? _lastRejectFeedback;
  DateTime _hintBase;

  /// Intervalo entre duas leituras seguidas do mesmo código: o ritmo deste
  /// aparelho. Sobe na hora e desce aos poucos.
  Duration _pace = Duration.zero;

  ScanSession({required DateTime now, this.config = const ScanConfig()}) : _hintBase = now;

  /// Reinicia o relógio das dicas (a câmera acabou de abrir ou de voltar): o
  /// tempo gasto no pedido de permissão não é "falha de leitura".
  void restartHint(DateTime now) => _hintBase = now;

  /// Quanto tempo sem ver um código basta para dizer que ele saiu do quadro.
  /// Quem lê vinte quadros por segundo sabe logo; quem lê um a cada três
  /// segundos ainda não pode concluir nada depois de dois e meio.
  Duration get release {
    final r = _pace * 3;
    if (r < config.releaseAfter) return config.releaseAfter;
    return r > config.releaseAtMost ? config.releaseAtMost : r;
  }

  void _learnPace(Duration gap) => _pace = gap > _pace ? gap : (_pace * 3 + gap) ~/ 4;

  void _forgetOld(DateTime now) {
    _counters.removeWhere((_, c) => now.difference(c.lastSeen) > config.consensusWindow);
    final r = release;
    _held.removeWhere((_, h) => now.difference(h.seen) > r);
  }

  /// Há uma leitura válida em andamento (para o "Segure firme…").
  bool isReading(DateTime now) {
    _forgetOld(now);
    return _counters.isNotEmpty;
  }

  /// Processa uma captura (um quadro pode trazer vários códigos).
  /// Retorna o evento mais relevante ou `null` se nada merece reação.
  ScanEvent? onFrame(DateTime now, List<RawDetection> detections) {
    _forgetOld(now);
    final reached = <Isbn13>[];
    final seenNow = <String>{};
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
          // O mesmo código impresso duas vezes no quadro (capa e sobrecapa) é
          // UMA leitura: consenso é entre quadros diferentes.
          if (!seenNow.add(isbn.value)) continue;
          final held = _held[isbn.value];
          if (held != null) {
            _learnPace(now.difference(held.seen));
            _held[isbn.value] = (since: held.since, seen: now);
            _hintBase = now; // a câmera está lendo bem: não é falha de leitura
            continue;
          }
          final before = _counters[isbn.value];
          if (before != null) _learnPace(now.difference(before.lastSeen));
          final c = _counters.putIfAbsent(isbn.value, () => _Counter(isbn, now));
          c.count++;
          c.lastSeen = now;
          if (c.count >= config.consensusCount) {
            reached.add(isbn);
          } else {
            best = ScanProgress(isbn, c.count);
          }
      }
    }

    if (reached.length == 1) return _accept(reached.single, now);
    if (reached.length > 1) {
      for (final i in reached) {
        _counters.remove(i.value);
      }
      return ScanAmbiguous(List.unmodifiable(reached));
    }
    return best;
  }

  /// Conclui uma leitura única que ninguém contradisse. Chamar com frequência
  /// (≈5×/s) enquanto a câmera estiver ativa.
  ScanEvent? onTick(DateTime now) {
    _forgetOld(now);
    if (_counters.length != 1) return null; // nada, ou ISBNs em conflito
    final c = _counters.values.single;
    if (now.difference(c.firstSeen) < config.soloAfter) return null;
    // Não veio uma segunda leitura: o ritmo é, no melhor caso, o dobro disto.
    _learnPace(now.difference(c.lastSeen) * 2);
    return _accept(c.isbn, now);
  }

  ScanAccepted _accept(Isbn13 isbn, DateTime now) {
    _counters.clear();
    _hintBase = now;
    return ScanAccepted(isbn);
  }

  /// Este livro já foi tratado: ignora-o enquanto continuar na frente da câmera
  /// e volta a aceitá-lo depois que sair do quadro.
  void hold(Isbn13 isbn, DateTime now) {
    _held[isbn.value] = (since: now, seen: now);
    _counters.remove(isbn.value);
    _hintBase = now;
  }

  /// Há quanto tempo um livro já tratado continua na frente da câmera (zero se
  /// nenhum está): para dizer que ele já foi lido.
  Duration stillThere(DateTime now) {
    _forgetOld(now);
    var longest = Duration.zero;
    for (final h in _held.values) {
      final d = h.seen.difference(h.since);
      if (d > longest) longest = d;
    }
    return longest;
  }

  /// Verdadeiro quando passou [ScanConfig.hintAfter] sem aceitar leitura alguma
  /// desde o início (ou desde que o último livro tratado foi visto).
  bool shouldShowHint(DateTime now) => now.difference(_hintBase) >= config.hintAfter;
}

final class _Counter {
  final Isbn13 isbn;
  final DateTime firstSeen;
  int count = 0;
  DateTime lastSeen;
  _Counter(this.isbn, this.firstSeen) : lastSeen = firstSeen;
}
