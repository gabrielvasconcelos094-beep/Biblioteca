import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/book_tint.dart';
import '../../core/prefs.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../data/app_database.dart';
import '../../data/library_store.dart';
import '../../domain/reading_pace.dart';
import '../../domain/stats.dart';
import '../../services/device.dart';
import '../notes/note_edit_page.dart';
import 'session_end_sheet.dart';
import 'timer_state.dart';

/// Tela de leitura: relógio grande sobre a cor do livro, feita para ficar aberta
/// na mesa. Sair dela não para a contagem (há a barra do app e a notificação).
class ReadingTimerPage extends StatefulWidget {
  final int bookId;

  /// Já começa a contar ao abrir ("Ler agora").
  final bool autostart;
  const ReadingTimerPage({super.key, required this.bookId, this.autostart = false});
  @override
  State<ReadingTimerPage> createState() => _ReadingTimerPageState();
}

class _ReadingTimerPageState extends State<ReadingTimerPage> {
  Timer? _tick;
  bool? _lastOn;

  LibraryStore get _store => context.read<LibraryStore>();

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(seconds: 1), (_) => mounted ? setState(() {}) : null);
    if (widget.autostart) WidgetsBinding.instance.addPostFrameCallback((_) => _autostart());
  }

  @override
  void dispose() {
    _tick?.cancel();
    unawaited(Device.keepScreenOn(false));
    super.dispose();
  }

  Future<void> _autostart() async {
    if (!mounted) return;
    final t = _store.timer;
    if (t == null) await _store.startTimer(widget.bookId);
  }

  void _syncWake(bool running) {
    final on = running && _store.keepScreenOnTimer;
    if (on == _lastOn) return;
    _lastOn = on;
    unawaited(Device.keepScreenOn(on));
  }

  /// Só um livro por vez: guarda a sessão do outro antes de começar esta.
  Future<void> _start() async {
    final other = _store.timer;
    if (other != null && other.bookId != widget.bookId) {
      final ok = await endReadingSession(context);
      if (!ok || !mounted) return;
    }
    await _store.startTimer(widget.bookId);
  }

  Future<void> _finish() async {
    final t = _store.timer;
    if (t == null) return;
    if (t.elapsed(DateTime.now()) < 10) {
      await _store.discardTimer();
      if (mounted) toast(context, 'Menos de dez segundos: nada foi registrado.');
      return;
    }
    if (await endReadingSession(context) && mounted) Navigator.maybePop(context);
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<LibraryStore>();
    final s = store.snap;
    final b = s.book(widget.bookId);
    if (b == null) return const Scaffold(body: SizedBox());
    final now = DateTime.now();
    final any = store.timer;
    final t = any?.bookId == widget.bookId ? any : null;
    final other = any != null && t == null ? s.book(any.bookId) : null;
    final secs = t?.elapsed(now) ?? 0;
    final running = t?.running ?? false;
    _syncWake(running);

    final ink = bookInk(b, context.pal);
    final goal = store.dailyGoalMinutes * 60;
    final today = secondsToday(s, now) + (any?.elapsed(now) ?? 0);
    final speed = speedFor(s, b, fallback: store.pagesPerHour);
    final from = t?.startPage ?? s.currentPage(b);
    final guess = from + (speed.pagesPerHour * secs / 3600).round();
    final showGuess = running && speed.basis != SpeedBasis.setting && secs >= 300 && (b.pageCount == null || guess < b.pageCount!);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: ink,
        body: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color.lerp(ink, Colors.white, .07)!, ink, Color.lerp(ink, Colors.black, .35)!],
            ),
          ),
          child: SafeArea(
            child: Column(children: [
              Row(children: [
                const BackButton(color: Colors.white),
                const Spacer(),
                TextButton.icon(
                  style: TextButton.styleFrom(foregroundColor: Colors.white),
                  onPressed: () => Navigator.of(context)
                      .push(MaterialPageRoute<void>(builder: (_) => NoteEditPage(bookId: b.id, page: showGuess ? guess : from))),
                  icon: const Icon(Icons.edit_note),
                  label: const Text('Anotar'),
                ),
                const SizedBox(width: 6),
              ]),
              Expanded(
                child: LayoutBuilder(
                  builder: (_, box) => SingleChildScrollView(
                    child: ConstrainedBox(
                      constraints: BoxConstraints(minHeight: box.maxHeight),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 28),
                        child: Column(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
                          Column(children: [
                            DecoratedBox(
                              decoration: const BoxDecoration(
                                  boxShadow: [BoxShadow(color: Colors.black45, blurRadius: 24, offset: Offset(0, 10))]),
                              child: CoverImage(b, width: box.maxHeight < 520 ? 84 : 124, radius: 8),
                            ),
                            const SizedBox(height: 18),
                            Text(b.title,
                                textAlign: TextAlign.center,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: context.display(const TextStyle(
                                    color: Colors.white, fontSize: 21, height: 1.2, fontWeight: FontWeight.w600))),
                            const SizedBox(height: 4),
                            Text(
                                switch (s.percentOf(b)) { final x? when x > 0 => 'De $x%', _ => from == 0 ? 'Do começo' : 'Da página $from' },
                                style: const TextStyle(color: Colors.white70)),
                          ]),
                          Column(children: [
                            FittedBox(
                              child: Text(
                                Fmt.clock(secs),
                                style: TextStyle(
                                    color: Colors.white.withValues(alpha: t == null || running ? 1 : .6),
                                    fontSize: 76,
                                    fontWeight: FontWeight.w300,
                                    height: 1.1,
                                    fontFeatures: const [FontFeature.tabularFigures()]),
                              ),
                            ),
                            Text(
                              t == null
                                  ? 'Quando você quiser'
                                  : running
                                      ? (showGuess ? 'No seu ritmo, você está perto da página $guess' : 'Boa leitura')
                                      : 'Em pausa',
                              textAlign: TextAlign.center,
                              style: const TextStyle(color: Colors.white70),
                            ),
                          ]),
                          if (goal > 0) _DayBar(seconds: today, goal: goal) else const SizedBox(height: 8),
                        ]),
                      ),
                    ),
                  ),
                ),
              ),
              if (other != null) _OtherBook(book: other),
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
                child: t == null
                    ? SizedBox(
                        width: double.infinity,
                        child: _Big(icon: Icons.play_arrow, label: 'Começar a ler', solid: true, onTap: _start),
                      )
                    : Row(children: [
                        Expanded(
                          child: _Big(
                            icon: running ? Icons.pause : Icons.play_arrow,
                            label: running ? 'Pausar' : 'Retomar',
                            onTap: running ? store.pauseTimer : store.resumeTimer,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(child: _Big(icon: Icons.stop, label: 'Terminar', solid: true, onTap: _finish)),
                      ]),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

/// Quanto falta da meta de minutos do dia, contando a sessão em curso.
class _DayBar extends StatelessWidget {
  final int seconds, goal;
  const _DayBar({required this.seconds, required this.goal});
  @override
  Widget build(BuildContext context) {
    final done = seconds >= goal;
    return Column(children: [
      ClipRRect(
        borderRadius: BorderRadius.circular(3),
        child: LinearProgressIndicator(
          value: (seconds / goal).clamp(0.0, 1.0),
          minHeight: 5,
          backgroundColor: Colors.white24,
          color: BibliotecaColors.secondary,
        ),
      ),
      const SizedBox(height: 8),
      Text(
        done ? 'Meta de hoje cumprida: ${Fmt.duration(seconds)} de leitura' : 'Hoje: ${Fmt.duration(seconds)} de ${Fmt.duration(goal)}',
        style: const TextStyle(color: Colors.white70),
      ),
    ]);
  }
}

class _OtherBook extends StatelessWidget {
  final BookRow book;
  const _OtherBook({required this.book});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Text(
          'O cronômetro está contando ${book.title}. Ao começar aqui, você fecha aquela sessão antes.',
          textAlign: TextAlign.center,
          style: const TextStyle(color: Colors.white70, height: 1.35),
        ),
      );
}

class _Big extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool solid;
  final VoidCallback onTap;
  const _Big({required this.icon, required this.label, required this.onTap, this.solid = false});
  @override
  Widget build(BuildContext context) {
    final style = ButtonStyle(
      minimumSize: const WidgetStatePropertyAll(Size.fromHeight(56)),
      backgroundColor: WidgetStatePropertyAll(solid ? Colors.white : Colors.transparent),
      foregroundColor: WidgetStatePropertyAll(solid ? const Color(0xFF1E1A16) : Colors.white),
      side: WidgetStatePropertyAll(BorderSide(color: solid ? Colors.white : Colors.white54)),
      textStyle: WidgetStatePropertyAll(Theme.of(context).textTheme.labelLarge!.copyWith(fontSize: 16, fontWeight: FontWeight.w600)),
    );
    return OutlinedButton.icon(style: style, onPressed: onTap, icon: Icon(icon), label: Text(label));
  }
}
