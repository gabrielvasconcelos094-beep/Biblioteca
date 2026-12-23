import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/book_tint.dart';
import '../../core/prefs.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../data/library_store.dart';
import 'reading_timer_page.dart';
import 'session_end_sheet.dart';
import 'timer_state.dart';

/// Barra da sessão em curso, acima das abas: mostra o tempo, pausa e termina
/// sem sair de onde se está.
class MiniTimer extends StatefulWidget {
  const MiniTimer({super.key});
  @override
  State<MiniTimer> createState() => _MiniTimerState();
}

class _MiniTimerState extends State<MiniTimer> {
  Timer? _tick;

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  void _sync(bool running) {
    if (running && _tick == null) {
      _tick = Timer.periodic(const Duration(seconds: 1), (_) => mounted ? setState(() {}) : null);
    } else if (!running && _tick != null) {
      _tick!.cancel();
      _tick = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<LibraryStore>();
    final t = store.timer;
    _sync(t?.running ?? false);
    final b = t == null ? null : store.snap.book(t.bookId);
    if (t == null || b == null) return const SizedBox.shrink();
    final ink = bookInk(b, context.pal);
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
      child: Material(
        color: ink,
        elevation: 6,
        shadowColor: Colors.black54,
        borderRadius: BorderRadius.circular(18),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => ReadingTimerPage(bookId: b.id))),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(10, 8, 4, 8),
            child: Row(children: [
              CoverImage(b, width: 30, radius: 4),
              const SizedBox(width: 12),
              Expanded(
                child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(b.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.display(const TextStyle(color: Colors.white, fontWeight: FontWeight.w600, height: 1.2))),
                  Text(
                    '${Fmt.clock(t.elapsed(DateTime.now()))}${t.running ? '' : ', em pausa'}',
                    style: const TextStyle(color: Colors.white70, fontFeatures: [FontFeature.tabularFigures()]),
                  ),
                ]),
              ),
              IconButton(
                tooltip: t.running ? 'Pausar' : 'Retomar',
                color: Colors.white,
                onPressed: t.running ? store.pauseTimer : store.resumeTimer,
                icon: Icon(t.running ? Icons.pause : Icons.play_arrow),
              ),
              IconButton(
                tooltip: 'Terminar a sessão',
                color: Colors.white,
                onPressed: () => endReadingSession(context),
                icon: const Icon(Icons.stop),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}
