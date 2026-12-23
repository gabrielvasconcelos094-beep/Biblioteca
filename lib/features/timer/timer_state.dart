import 'dart:convert';

import '../../data/library_store.dart';
import '../../services/device.dart';

/// Estado do cronômetro, persistido em `app_settings` (sobrevive a fechar o app).
class TimerState {
  final int bookId;
  final DateTime startedAt;

  /// Segundos já fechados (antes da última pausa).
  final int accumulated;

  /// Não nulo = rodando desde este instante.
  final DateTime? runFrom;
  final int startPage;
  const TimerState(this.bookId, this.startedAt, this.accumulated, this.runFrom, this.startPage);

  bool get running => runFrom != null;

  TimerState paused(DateTime at) => running ? TimerState(bookId, startedAt, elapsed(at), null, startPage) : this;
  TimerState resumed(DateTime at) => running ? this : TimerState(bookId, startedAt, accumulated, at, startPage);

  /// Nunca negativo: o relógio do aparelho pode ter sido atrasado no meio.
  int elapsed(DateTime now) {
    final live = runFrom == null ? 0 : now.difference(runFrom!).inSeconds;
    return accumulated + (live < 0 ? 0 : live);
  }

  Map<String, dynamic> toJson() => {
        'b': bookId,
        's': startedAt.toIso8601String(),
        'a': accumulated,
        'r': runFrom?.toIso8601String(),
        'p': startPage,
      };

  static TimerState? decode(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    try {
      final j = jsonDecode(raw) as Map<String, dynamic>;
      return TimerState(j['b'] as int, DateTime.parse(j['s'] as String), j['a'] as int,
          j['r'] == null ? null : DateTime.parse(j['r'] as String), j['p'] as int);
    } on Object {
      return null;
    }
  }
}

/// Mais que isto sem pausa quase sempre é cronômetro esquecido ligado.
const kForgottenAfter = Duration(hours: 3);

extension ReadingTimer on LibraryStore {
  static const _key = 'timer';

  /// O cronômetro aberto, se houver, e se o livro dele ainda existir.
  TimerState? get timer {
    final t = TimerState.decode(setting(_key));
    return t == null || snap.book(t.bookId) == null ? null : t;
  }

  Future<void> _put(TimerState t) => putSetting(_key, jsonEncode(t.toJson()));

  Future<void> startTimer(int bookId, {DateTime? now}) {
    final t = now ?? DateTime.now();
    final b = snap.book(bookId);
    return _put(TimerState(bookId, t, 0, t, b == null ? 0 : snap.currentPage(b)));
  }

  Future<void> pauseTimer({DateTime? now}) async {
    final s = timer;
    if (s != null && s.running) await _put(s.paused(now ?? DateTime.now()));
  }

  Future<void> resumeTimer({DateTime? now}) async {
    final s = timer;
    if (s != null && !s.running) await _put(s.resumed(now ?? DateTime.now()));
  }

  Future<void> discardTimer() => removeSetting(_key);

  /// Pausas e retomadas da notificação e do widget, cada uma na hora em que
  /// aconteceu. Um toque de antes desta sessão não vale.
  Future<void> applyTimerTaps(Iterable<TimerTap> taps) async {
    final open = timer;
    if (open == null) return;
    var t = open;
    for (final tap in taps) {
      if (!tap.at.isBefore(t.startedAt)) t = tap.pause ? t.paused(tap.at) : t.resumed(tap.at);
    }
    if (!identical(t, open)) await _put(t);
  }
}
