import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/prefs.dart';
import '../../core/text.dart' show plural, thousands;
import '../../core/theme.dart';
import '../../core/undo.dart';
import '../../core/widgets.dart';
import '../../data/library_store.dart';
import '../../domain/medals.dart';
import '../../domain/reading_pace.dart';
import '../books/finish_sheet.dart';
import 'timer_state.dart';

const kEndRoute = 'fim-da-sessao';

/// Fecha o cronômetro: pergunta a página e o tempo de verdade, grava a sessão e,
/// se o livro acabou, abre a conclusão. Devolve `true` se a sessão foi guardada.
Future<bool> endReadingSession(BuildContext context) async {
  final store = context.read<LibraryStore>();
  final messenger = ScaffoldMessenger.of(context);
  final open = store.timer;
  if (open == null) return false;
  final wasRunning = open.running;
  await store.pauseTimer();
  await store.reload();
  final t = store.timer;
  if (t == null || !context.mounted) return false;
  final r = await showModalBottomSheet<_End>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    routeSettings: const RouteSettings(name: kEndRoute),
    builder: (_) => _EndSheet(timer: t, unbroken: wasRunning && open.accumulated == 0),
  );
  switch (r) {
    case null:
      // Fechou sem decidir: volta a contar de onde estava.
      if (wasRunning) await store.resumeTimer();
      return false;
    case _Discard():
      await store.discardTimer();
      undoSnack(messenger, 'Sessão descartada.', () => store.putSetting('timer', _encoded(t)));
      return true;
    case _Save(:final page, :final seconds, :final finished):
      final had = medalStates(store.snap);
      final undo = await store.undoable(
          t.bookId,
          () => store.addSession(t.bookId,
              startedAt: t.startedAt, seconds: seconds, startPage: t.startPage, endPage: page));
      await store.discardTimer();
      await store.reload();
      if (finished && context.mounted) {
        await finishBook(context, t.bookId);
      } else {
        final n = page - t.startPage;
        final medals = newMedals(had, medalStates(store.snap));
        undoSnack(
            messenger,
            [
              n > 0 ? 'Mais ${plural(n, 'página', 'páginas')} em ${Fmt.duration(seconds)}.' : 'Sessão de ${Fmt.duration(seconds)} guardada.',
              if (medals.isNotEmpty) '${medals.length == 1 ? 'Nova medalha' : 'Novas medalhas'}: ${medals.map((m) => m.medal.title).join(', ')}.',
            ].join(' '),
            undo);
      }
      return true;
  }
}

String _encoded(TimerState t) => '{"b":${t.bookId},"s":"${t.startedAt.toIso8601String()}","a":${t.accumulated},"r":null,"p":${t.startPage}}';

sealed class _End {}

class _Discard extends _End {}

class _Save extends _End {
  final int page, seconds;
  final bool finished;
  _Save(this.page, this.seconds, {this.finished = false});
}

class _EndSheet extends StatefulWidget {
  final TimerState timer;

  /// Rodou sem nenhuma pausa: candidato a cronômetro esquecido.
  final bool unbroken;
  const _EndSheet({required this.timer, required this.unbroken});
  @override
  State<_EndSheet> createState() => _EndSheetState();
}

class _EndSheetState extends State<_EndSheet> {
  late int _seconds = widget.timer.accumulated;
  late int _page = widget.timer.startPage;
  late final _c = TextEditingController.fromValue(allSelected(widget.timer.startPage == 0 ? '' : '${widget.timer.startPage}'));
  late final bool _forgotten = widget.unbroken && widget.timer.accumulated >= kForgottenAfter.inSeconds;
  bool _editTime = false;

  @override
  void initState() {
    super.initState();
    _editTime = _forgotten;
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _set(int v, {bool typed = false}) {
    final total = context.read<LibraryStore>().snap.book(widget.timer.bookId)?.pageCount;
    setState(() => _page = v < 0 ? 0 : (total != null && v > total ? total : v));
    if (!typed) _c.value = allSelected('$_page');
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<LibraryStore>();
    final s = store.snap;
    final b = s.book(widget.timer.bookId);
    if (b == null) return const SizedBox.shrink();
    final p = context.pal;
    final from = widget.timer.startPage;
    final total = b.pageCount;
    final typed = int.tryParse(_c.text.trim());
    final over = total != null && (typed ?? 0) > total;
    final n = _page - from;
    final speed = speedFor(s, b, fallback: store.pagesPerHour);
    final guess = from + (speed.pagesPerHour * _seconds / 3600).round();
    final guessOk = speed.basis != SpeedBasis.setting && guess > from + 1 && (total == null || guess < total);
    final perHour = _seconds >= 60 && n > 0 ? (n * 3600 / _seconds).round() : null;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 18, 20, MediaQuery.viewInsetsOf(context).bottom + 20),
      child: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            CoverImage(b, width: 46),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Em que página você parou?',
                    style: context.display(TextStyle(fontSize: 19, fontWeight: FontWeight.w600, color: p.text, height: 1.2))),
                Text('Você começou na $from', style: TextStyle(color: p.muted)),
              ]),
            ),
          ]),
          const SizedBox(height: 14),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            IconButton(tooltip: 'Uma página a menos', onPressed: () => _set(_page - 1), icon: const Icon(Icons.remove_circle_outline)),
            SizedBox(
              width: 130,
              child: TextField(
                key: const ValueKey('end-page'),
                controller: _c,
                autofocus: !_forgotten,
                keyboardType: TextInputType.number,
                textAlign: TextAlign.center,
                onChanged: (v) => _set(int.tryParse(v.trim()) ?? from, typed: true),
                style: context.display(TextStyle(fontSize: 34, fontWeight: FontWeight.w600, color: p.text)),
                decoration: const InputDecoration(hintText: '0'),
              ),
            ),
            IconButton(tooltip: 'Uma página a mais', onPressed: () => _set(_page + 1), icon: const Icon(Icons.add_circle_outline)),
          ]),
          const SizedBox(height: 6),
          Text(
            over
                ? 'O livro tem ${thousands(total)} páginas'
                : n < 0
                    ? 'Antes da página em que começou'
                    : [
                        if (n > 0) '$n ${n == 1 ? 'página' : 'páginas'} em ${Fmt.duration(_seconds)}' else '${Fmt.duration(_seconds)} de leitura',
                        if (perHour != null) '$perHour por hora',
                      ].join(', '),
            textAlign: TextAlign.center,
            style: TextStyle(color: over || n < 0 ? (p.dark ? const Color(0xFFFF9E94) : BibliotecaColors.danger) : p.muted),
          ),
          const SizedBox(height: 8),
          Wrap(alignment: WrapAlignment.center, spacing: 8, children: [
            for (final k in const [5, 10, 25]) ActionChip(label: Text('+$k'), onPressed: () => _set(_page + k)),
            if (guessOk)
              ActionChip(
                label: Text('Perto da $guess'),
                tooltip: 'Pelo seu ritmo de leitura',
                onPressed: () => _set(guess),
              ),
          ]),
          const SizedBox(height: 10),
          if (_editTime) ...[
            Text(
              _forgotten
                  ? 'O cronômetro ficou ligado por ${Fmt.duration(widget.timer.accumulated)} sem pausa. Quanto disso foi leitura?'
                  : 'Tempo de leitura',
              style: TextStyle(color: _forgotten ? p.text : p.muted, height: 1.35),
            ),
            const SizedBox(height: 6),
            Wrap(spacing: 8, runSpacing: 2, children: [
              for (final m in const [15, 30, 45, 60, 90, 120])
                if (m * 60 < widget.timer.accumulated)
                  ChoiceChip(
                    label: Text(Fmt.duration(m * 60)),
                    selected: _seconds == m * 60,
                    onSelected: (_) => setState(() => _seconds = m * 60),
                  ),
              ChoiceChip(
                label: Text('Tudo (${Fmt.duration(widget.timer.accumulated)})'),
                selected: _seconds == widget.timer.accumulated,
                onSelected: (_) => setState(() => _seconds = widget.timer.accumulated),
              ),
              ActionChip(
                label: const Text('Outro tempo'),
                onPressed: () async {
                  final m = await askNumber(context, 'Minutos de leitura',
                      initial: _seconds ~/ 60, max: widget.timer.accumulated ~/ 60 + 1, suffix: 'min');
                  if (m != null && m > 0) setState(() => _seconds = m * 60);
                },
              ),
            ]),
          ] else
            Align(
              alignment: Alignment.center,
              child: TextButton(onPressed: () => setState(() => _editTime = true), child: const Text('Corrigir o tempo')),
            ),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: over || n < 0
                ? null
                : () => Navigator.pop(context, _Save(_page, _seconds, finished: total != null && _page >= total)),
            child: const Text('Guardar sessão'),
          ),
          Wrap(alignment: WrapAlignment.center, spacing: 8, children: [
            TextButton(
              onPressed: () => Navigator.pop(context, _Save(total ?? (n > 0 ? _page : from), _seconds, finished: true)),
              child: const Text('Terminei o livro'),
            ),
            TextButton(onPressed: () => Navigator.pop(context, _Discard()), child: const Text('Descartar')),
          ]),
        ]),
      ),
    );
  }
}
