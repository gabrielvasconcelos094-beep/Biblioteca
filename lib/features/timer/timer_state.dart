import 'dart:convert';

import '../../data/library_store.dart';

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
    if (s == null || !s.running) return;
    await _put(TimerState(s.bookId, s.startedAt, s.elapsed(now ?? DateTime.now()), null, s.startPage));
  }

  Future<void> resumeTimer({DateTime? now}) async {
    final s = timer;
    if (s == null || s.running) return;
    await _put(TimerState(s.bookId, s.startedAt, s.accumulated, now ?? DateTime.now(), s.startPage));
  }

  Future<void> discardTimer() => removeSetting(_key);
}
