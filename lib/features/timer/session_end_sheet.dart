import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/prefs.dart';
import '../../core/text.dart' show plural;
import '../../core/theme.dart';
import '../../core/undo.dart';
import '../../core/widgets.dart';
import '../../data/library_store.dart';
import '../../domain/possession.dart';
import '../../domain/medals.dart';
import '../../domain/reading_pace.dart';
import '../books/comment_box.dart';
import '../books/finish_sheet.dart';
import '../books/liking.dart';
import '../books/place_input.dart';
import 'timer_state.dart';

const kEndRoute = 'fim-da-sessao';

/// Fecha o cronômetro: pergunta a página e o tempo de verdade, grava a sessão e,
/// se o livro acabou, abre a conclusão. Devolve `true` se a sessão foi guardada.
Future<bool> endReadingSession(BuildContext context) async {
  final store = context.read<LibraryStore>();
  final messenger = ScaffoldMessenger.of(context);
  // Guardada a sessão, a barra do cronômetro some com o seu contexto.
  final host = Navigator.of(context).context;
  final open = store.timer;
  if (open == null) return false;
  final wasRunning = open.running;
  await store.pauseTimer();
  await store.reload();
  final t = store.timer;
  if (t == null || !host.mounted) return false;
  final r = await showSheet<_End>(
    context: host,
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
    case _Save(:final page, :final seconds, :final finished, :final percent, :final comment, :final quote, :final mood):
      final had = medalStates(store.snap);
      final undo = await store.undoable(
          t.bookId,
          () => store.addSession(t.bookId,
              startedAt: t.startedAt, seconds: seconds, startPage: t.startPage, endPage: page, percent: percent, comment: comment, quote: quote, mood: mood));
      forgetComment(t.bookId);
      await store.discardTimer();
      await store.reload();
      if (finished && host.mounted) {
        await finishBook(host, t.bookId, liked: mood != null);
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
  final int? percent, mood;
  final String? comment, quote;
  _Save(this.page, this.seconds, {this.finished = false, this.percent, this.comment, this.quote, this.mood});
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
  late final bool _inPercent = _fromPercent != null ||
      (widget.timer.startPage == 0 && switch (context.read<LibraryStore>().snap) { final s => switch (s.book(widget.timer.bookId)) { final b? => onScreen(b, s.latestRead(b.id)), _ => false } });
  late Place _place = Place(widget.timer.startPage, percent: _inPercent ? _fromPercent ?? 0 : null);

  /// A porcentagem a guardar; zero é não ter informado.
  int? get _percent => _place.moved || _fromPercent != null ? _place.percent : null;
  late final int? _fromPercent = switch (context.read<LibraryStore>().snap) {
    final s => switch (s.book(widget.timer.bookId)) { final b? => s.percentOf(b), _ => null },
  };
  final _comment = WritingController();
  int? _mood;
  late final bool _forgotten = widget.unbroken && widget.timer.accumulated >= kForgottenAfter.inSeconds;
  bool _editTime = false;

  @override
  void initState() {
    super.initState();
    _editTime = _forgotten;
  }

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<LibraryStore>();
    final s = store.snap;
    final b = s.book(widget.timer.bookId);
    if (b == null) return const SizedBox.shrink();
    final p = context.pal;
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    final from = widget.timer.startPage;
    final total = b.pageCount;
    final over = _place.over;
    final n = _place.page - from;
    // Em %, voltar um pouco é arredondamento, não engano.
    final back = _place.percent == null && n < 0;
    final speed = speedFor(s, b, fallback: store.pagesPerHour);
    final guess = from + (speed.pagesPerHour * _seconds / 3600).round();
    final guessOk = speed.basis != SpeedBasis.setting && guess > from + 1 && (total == null || guess < total);
    final perHour = _seconds >= 60 && n > 0 ? (n * 3600 / _seconds).round() : null;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 18, 20, keyboard + (keyboard > 0 ? 8 : 20)),
      // O botão de guardar fica sempre à vista, também com o teclado aberto.
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Flexible(
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                CoverImage(b, width: 46),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('Até onde você leu?',
                        style: context.display(TextStyle(fontSize: 19, fontWeight: FontWeight.w600, color: p.text, height: 1.2))),
                    Text(_fromPercent != null ? 'Você começou em $_fromPercent%' : 'Você começou na página $from', style: TextStyle(color: p.muted)),
                  ]),
                ),
              ]),
              const SizedBox(height: 14),
              PlaceInput(
                inputKey: const ValueKey('end-page'),
                from: from,
                fromPercent: _fromPercent,
                total: total,
                percent: _inPercent,
                autofocus: !_forgotten,
                guess: guessOk ? guess : null,
                onChanged: (v) => setState(() => _place = v),
                says: (v) => v.percent != null
                    ? [
                        if (total != null) 'perto da página ${v.page} de $total',
                        '${Fmt.duration(_seconds)} de leitura',
                      ].join(', ')
                    : n < 0
                        ? 'Antes da página em que começou'
                        : [
                            if (n > 0) '$n ${n == 1 ? 'página' : 'páginas'} em ${Fmt.duration(_seconds)}' else '${Fmt.duration(_seconds)} de leitura',
                            if (perHour != null) '$perHour por hora',
                          ].join(', '),
              ),
              const SizedBox(height: 8),
              LikingPicker(value: _mood, onChanged: (v) => setState(() => _mood = v)),
              CommentBox(bookId: b.id, controller: _comment),
              const SizedBox(height: 4),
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
            ]),
          ),
        ),
        const SizedBox(height: 10),
        FilledButton(
          onPressed: over || back
              ? null
              : () => Navigator.pop(
                  context,
                  _Save(n < 0 ? from : _place.page, _seconds,
                      finished: _place.atEnd(total), percent: _percent, comment: _comment.said.comment, quote: _comment.said.quote, mood: _mood)),
          child: const Text('Guardar sessão'),
        ),
        if (keyboard == 0) Wrap(alignment: WrapAlignment.center, spacing: 8, children: [
          TextButton(
            onPressed: () => Navigator.pop(
                context,
                _Save(total ?? (n > 0 ? _place.page : from), _seconds,
                    finished: true, percent: _place.percent == null ? null : 100, comment: _comment.said.comment, quote: _comment.said.quote, mood: _mood)),
            child: const Text('Terminei o livro'),
          ),
          TextButton(onPressed: () => Navigator.pop(context, _Discard()), child: const Text('Descartar')),
        ]),
      ]),
    );
  }
}
