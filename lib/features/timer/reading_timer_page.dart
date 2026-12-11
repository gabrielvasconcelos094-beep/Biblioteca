import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/prefs.dart';
import '../../core/widgets.dart';
import '../../data/library_store.dart';
import '../../domain/snapshot.dart';

/// Estado do cronômetro, persistido em `app_settings` (sobrevive a fechar o app).
class TimerState {
  final int bookId;
  final DateTime startedAt;
  final int accumulated; // segundos já fechados
  final DateTime? runFrom; // não nulo = rodando
  final int startPage;
  const TimerState(this.bookId, this.startedAt, this.accumulated, this.runFrom, this.startPage);

  int elapsed(DateTime now) => accumulated + (runFrom == null ? 0 : now.difference(runFrom!).inSeconds);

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

class ReadingTimerPage extends StatefulWidget {
  final int bookId;
  const ReadingTimerPage({super.key, required this.bookId});
  @override
  State<ReadingTimerPage> createState() => _ReadingTimerPageState();
}

const _screen = MethodChannel('br.app.biblioteca/screen');

Future<void> _keepOn(bool on) async {
  try {
    await _screen.invokeMethod<void>('keepOn', on);
  } on PlatformException {/* sem suporte: ignora */}
}

class _ReadingTimerPageState extends State<ReadingTimerPage> {
  Timer? _tick;
  TimerState? _st;

  LibraryStore get _store => context.read<LibraryStore>();

  @override
  void initState() {
    super.initState();
    final existing = TimerState.decode(_store.setting('timer'));
    if (existing != null && existing.bookId == widget.bookId) _st = existing;
    _tick = Timer.periodic(const Duration(seconds: 1), (_) => mounted ? setState(() {}) : null);
    _syncWake();
  }

  @override
  void dispose() {
    _tick?.cancel();
    _keepOn(false);
    super.dispose();
  }

  void _syncWake() {
    final on = _st?.runFrom != null && _store.keepScreenOnTimer;
    _keepOn(on);
  }

  Future<void> _save(TimerState? s) async {
    setState(() => _st = s);
    if (s == null) {
      await _store.removeSetting('timer');
    } else {
      await _store.putSetting('timer', jsonEncode(s.toJson()));
    }
    _syncWake();
  }

  Future<void> _start() async {
    final other = TimerState.decode(_store.setting('timer'));
    if (other != null && other.bookId != widget.bookId) {
      final ok = await confirmDialog(context, 'Cronômetro em andamento',
          'Há um cronômetro aberto para outro livro. Descartá-lo e começar este?', ok: 'Descartar e começar');
      if (!ok) return;
    }
    final now = DateTime.now();
    await _save(TimerState(widget.bookId, now, 0, now, _store.snap.currentPage(_store.snap.book(widget.bookId)!)));
  }

  Future<void> _pause() async {
    final s = _st!;
    await _save(TimerState(s.bookId, s.startedAt, s.elapsed(DateTime.now()), null, s.startPage));
  }

  Future<void> _resume() async {
    final s = _st!;
    await _save(TimerState(s.bookId, s.startedAt, s.accumulated, DateTime.now(), s.startPage));
  }

  Future<void> _finish() async {
    final s = _st!;
    final secs = s.elapsed(DateTime.now());
    if (s.runFrom != null) await _pause();
    if (!mounted) return;
    if (secs < 10) {
      final ok = await confirmDialog(context, 'Sessão muito curta', 'Menos de 10 segundos. Descartar?', ok: 'Descartar');
      if (ok) await _save(null);
      return;
    }
    final book = _store.snap.book(widget.bookId)!;
    final endC = TextEditingController(text: s.startPage.toString());
    var finished = false;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => AlertDialog(
          title: const Text('Terminar sessão'),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            Text('Você leu por ${Fmt.duration(secs)}.'),
            const SizedBox(height: 12),
            TextField(
              controller: endC,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: 'Em que página parou?',
                helperText: book.pageCount == null ? null : 'Livro tem ${book.pageCount} páginas',
              ),
            ),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              value: finished,
              onChanged: (v) => set(() => finished = v ?? false),
              title: const Text('Terminei o livro'),
            ),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Voltar')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Salvar')),
          ],
        ),
      ),
    );
    if (ok != true) return;
    var end = int.tryParse(endC.text.trim()) ?? s.startPage;
    if (end < s.startPage) end = s.startPage;
    if (finished && book.pageCount != null) end = book.pageCount!;
    await _store.addSession(book.id, startedAt: s.startedAt, seconds: secs, startPage: s.startPage, endPage: end);
    if (finished) await _store.setStatus(book.id, BookStatus.done);
    await _save(null);
    if (!mounted) return;
    toast(context, 'Sessão salva: ${Fmt.duration(secs)}.');
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<LibraryStore>();
    final b = store.snap.book(widget.bookId);
    if (b == null) return const Scaffold(body: SizedBox());
    final s = _st;
    final secs = s?.elapsed(DateTime.now()) ?? 0;
    final running = s?.runFrom != null;
    return Scaffold(
      appBar: AppBar(title: const Text('Cronômetro de leitura')),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(children: [
          CoverImage(b, width: 110, radius: 12),
          const SizedBox(height: 12),
          Text(b.title, textAlign: TextAlign.center, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
          const Spacer(),
          Text(Fmt.clock(secs), style: const TextStyle(fontSize: 64, fontWeight: FontWeight.w300, fontFeatures: [FontFeature.tabularFigures()])),
          Text(s == null ? 'Pronto para começar' : (running ? 'Lendo…' : 'Em pausa')),
          const Spacer(),
          if (s == null)
            FilledButton.icon(onPressed: _start, icon: const Icon(Icons.play_arrow), label: const Text('Começar a ler'))
          else
            Row(children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: running ? _pause : _resume,
                  icon: Icon(running ? Icons.pause : Icons.play_arrow),
                  label: Text(running ? 'Pausar' : 'Retomar'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(child: FilledButton.icon(onPressed: _finish, icon: const Icon(Icons.stop), label: const Text('Terminar'))),
            ]),
          if (s != null)
            TextButton(
              onPressed: () async {
                if (await confirmDialog(context, 'Descartar sessão?', 'O tempo contado será perdido.', ok: 'Descartar')) {
                  await _save(null);
                }
              },
              child: const Text('Descartar'),
            ),
        ]),
      ),
    );
  }
}
