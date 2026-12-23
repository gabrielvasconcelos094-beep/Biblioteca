import 'dart:async';
import 'dart:convert';

import '../core/book_tint.dart';
import '../core/prefs.dart';
import '../core/theme.dart';
import '../data/cover_store.dart';
import '../data/library_store.dart';
import '../domain/snapshot.dart';
import '../domain/stats.dart';
import '../features/timer/timer_state.dart';
import 'device.dart';

/// O que o widget da tela inicial mostra: o livro do cronômetro, ou o lido por
/// último, a página e o tempo de hoje. `{'id': 0}` = nenhuma leitura em curso.
Map<String, Object?> widgetData(LibraryStore store, DateTime now, {String? Function(String relative)? coverPath}) {
  final s = store.snap;
  final pal = paletteById(store.themeId);
  final reading = s.withStatus(BookStatus.reading);
  final open = store.timer;
  if (reading.isEmpty && open == null) return {'id': 0, 'ink': pal.primaryDark.toARGB32()};
  final b = open == null ? lastRead(s, reading) : s.book(open.bookId)!;
  final page = s.currentPage(b), total = b.pageCount;
  final minutes = secondsToday(s, now) ~/ 60, goal = store.dailyGoalMinutes;
  String two(int v) => v.toString().padLeft(2, '0');
  return {
    'id': b.id,
    'title': b.title,
    'ink': bookInk(b, pal).toARGB32(),
    'page': total == null ? 'Página $page' : 'Página $page de $total',
    'percent': total == null ? -1 : (s.progress(b) * 100).round(),
    'cover': b.coverFile == null ? '' : coverPath?.call(b.coverFile!) ?? '',
    'day': '${now.year}-${two(now.month)}-${two(now.day)}',
    'today': goal > 0 ? '$minutes de $goal min hoje' : (minutes > 0 ? '$minutes min hoje' : ''),
  };
}

/// Atualiza o widget quando algo que ele mostra muda.
class HomeWidgetSync {
  final LibraryStore store;
  final CoverStore covers;
  HomeWidgetSync(this.store, this.covers);

  String? _last;

  void start() {
    store.addListener(_check);
    _check();
  }

  void _check() {
    if (!store.loaded) return;
    final d = widgetData(store, DateTime.now(), coverPath: (r) => covers.resolve(r).path);
    final key = jsonEncode(d);
    if (key == _last) return;
    _last = key;
    unawaited(Device.updateWidget(d));
  }
}
