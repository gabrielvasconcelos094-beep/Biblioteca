import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/book_tint.dart';
import '../../core/prefs.dart';
import '../../core/text.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../data/app_database.dart';
import '../../data/library_store.dart';
import '../../domain/days.dart';
import '../../domain/review.dart';
import 'note_tile.dart';

/// Abre a revisão do dia. Sem nada vencido, mostra notas ao acaso, sem mexer no
/// calendário delas.
Future<void> openReview(BuildContext context) {
  final store = context.read<LibraryStore>();
  final plan = reviewPlan(store.snap, DateTime.now(), newPerDay: store.reviewNewPerDay, likedOnly: store.reviewLikedOnly);
  final notes = plan.today;
  final practice = notes.isEmpty;
  final ids = practice ? ([for (final n in store.snap.notes) n.id]..shuffle()).take(kReviewBatch).toList() : [for (final n in notes) n.id];
  if (ids.isEmpty) return Future.value();
  return Navigator.of(context)
      .push(MaterialPageRoute<void>(fullscreenDialog: true, builder: (_) => ReviewPage(ids: ids, practice: practice)));
}

/// Uma nota por vez, na cor do livro dela: tentar lembrar, conferir, responder.
class ReviewPage extends StatefulWidget {
  final List<int> ids;

  /// Só passear pelas notas, sem mudar quando elas voltam.
  final bool practice;
  final DateTime? now;
  const ReviewPage({super.key, required this.ids, this.practice = false, this.now});
  @override
  State<ReviewPage> createState() => _ReviewPageState();
}

class _ReviewPageState extends State<ReviewPage> {
  /// Fila da sessão: o que a pessoa esqueceu volta para o fim, uma vez.
  late final List<({int id, bool again})> _queue = [for (final id in widget.ids) (id: id, again: false)];
  final _undo = <({NoteRow before, bool requeued})>[];
  int _at = 0, _kept = 0;
  bool _shown = false;
  final _peeked = <int>{}; // lacunas abertas com um toque

  DateTime get _now => widget.now ?? DateTime.now();

  void _next() => setState(() {
        _at++;
        _shown = false;
        _peeked.clear();
      });

  Future<void> _answer(NoteRow n, bool remembered) async {
    final store = context.read<LibraryStore>();
    final q = _queue[_at];
    HapticFeedback.selectionClick();
    // Na segunda passagem da mesma sessão, a data já foi marcada.
    if (!widget.practice && !q.again) {
      final g = grade(n, remembered: remembered, now: _now);
      await store.saveReview(n.id, level: g.level, reviewedAt: _now, nextAt: g.next);
      if (remembered) _kept++;
      if (!remembered) _queue.add((id: q.id, again: true));
      _undo.add((before: n, requeued: !remembered));
    } else {
      _undo.add((before: n, requeued: false));
    }
    if (mounted) _next();
  }

  Future<void> _back() async {
    final store = context.read<LibraryStore>();
    final last = _undo.removeLast();
    final q = _queue[_at - 1];
    if (!widget.practice && !q.again) {
      await store.restoreNote(last.before);
      if (last.requeued) {
        _queue.removeLast();
      } else {
        _kept--;
      }
    }
    if (mounted) {
      setState(() {
        _at--;
        _shown = false;
        _peeked.clear();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<LibraryStore>();
    final s = store.snap;
    final p = context.pal;
    final byId = {for (final n in s.notes) n.id: n};
    // Nota apagada no meio da sessão: passa adiante.
    while (_at < _queue.length && !byId.containsKey(_queue[_at].id)) {
      _queue.removeAt(_at);
    }
    final note = _at < _queue.length ? byId[_queue[_at].id] : null;
    final book = note == null ? null : s.book(note.bookId);
    final back = book == null ? p.primaryDark : bookInk(book, p);
    final quick = MediaQuery.disableAnimationsOf(context);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: AnimatedContainer(
        duration: Duration(milliseconds: quick ? 0 : 320),
        color: back,
        child: Scaffold(
          backgroundColor: Colors.transparent,
          body: SafeArea(
            child: Column(children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 4, 4, 0),
                child: Row(children: [
                  IconButton(tooltip: 'Fechar', color: Colors.white, icon: const Icon(Icons.close), onPressed: () => Navigator.pop(context)),
                  Expanded(child: _Steps(done: _at, total: _queue.length)),
                  IconButton(
                    tooltip: 'Voltar uma',
                    color: Colors.white,
                    disabledColor: Colors.white30,
                    icon: const Icon(Icons.undo),
                    onPressed: _undo.isEmpty ? null : _back,
                  ),
                ]),
              ),
              Expanded(
                child: AnimatedSwitcher(
                  duration: Duration(milliseconds: quick ? 0 : 260),
                  transitionBuilder: (child, a) => FadeTransition(
                    opacity: a,
                    child: SlideTransition(position: Tween(begin: const Offset(.08, 0), end: Offset.zero).animate(a), child: child),
                  ),
                  child: note == null
                      ? _End(key: const ValueKey('fim'), practice: widget.practice, total: widget.ids.length, kept: _kept, now: _now)
                      : _CardOf(
                          key: ValueKey(_at),
                          note: note,
                          again: _queue[_at].again,
                          practice: widget.practice,
                          shown: _shown,
                          peeked: _peeked,
                          onPeek: (i) => setState(() => _peeked.add(i)),
                          onShow: () => setState(() => _shown = true),
                          onAnswer: (ok) => _answer(note, ok),
                        ),
                ),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

/// Um traço por nota da sessão.
class _Steps extends StatelessWidget {
  final int done, total;
  const _Steps({required this.done, required this.total});
  @override
  Widget build(BuildContext context) => Semantics(
        label: 'Nota ${math.min(done + 1, total)} de $total',
        child: Row(children: [
          for (var i = 0; i < total; i++)
            Expanded(
              child: Container(
                height: 4,
                margin: EdgeInsets.symmetric(horizontal: total > 14 ? 1 : 2),
                decoration: BoxDecoration(
                    color: i < done ? BibliotecaColors.secondary : (i == done ? Colors.white : Colors.white24), borderRadius: BorderRadius.circular(2)),
              ),
            ),
        ]),
      );
}

class _CardOf extends StatelessWidget {
  final NoteRow note;
  final bool again, practice, shown;
  final Set<int> peeked;
  final ValueChanged<int> onPeek;
  final VoidCallback onShow;
  final ValueChanged<bool> onAnswer;
  const _CardOf(
      {super.key,
      required this.note,
      required this.again,
      required this.practice,
      required this.shown,
      required this.peeked,
      required this.onPeek,
      required this.onShow,
      required this.onAnswer});

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final s = context.read<LibraryStore>().snap;
    final n = note;
    final b = s.book(n.bookId);
    final first = n.reviewLevel <= 0 && !practice;
    final q = n.kind == 'question' ? splitQuestion(n.body) : null;
    final bits = n.kind == 'quote' ? cloze(n.body.trim(), level: practice ? 2 : n.reviewLevel, seed: n.id) : const <ClozeBit>[];
    final gaps = bits.any((x) => x.hidden);
    // Ideias e resumos: a pergunta é o próprio livro. Lembrança não é prova: vem inteira.
    final recall = (n.kind == 'thought' || n.kind == 'summary' || n.kind == 'review') && !first;
    final open = shown || (q != null ? q.answer.isEmpty : (!gaps && !recall));
    final size = n.body.length < 90 ? 25.0 : (n.body.length < 220 ? 21.0 : (n.body.length < 500 ? 18.5 : 16.5));

    final body = <Widget>[
      if (q != null) ...[
        Text(q.question, style: noteStyle(context, n.kind, size).copyWith(fontWeight: FontWeight.w600)),
        if (open && q.answer.isNotEmpty) ...[
          Padding(padding: const EdgeInsets.symmetric(vertical: 16), child: Divider(height: 1, color: p.muted.withValues(alpha: .4))),
          Text(q.answer, style: TextStyle(fontSize: size * .9, height: 1.45, color: p.text)),
        ],
      ] else if (recall && !open)
        Text(
          n.kind == 'summary' ? 'Como você resumiu este livro?' : n.kind == 'review' ? 'O que você achou deste livro?' : 'O que você anotou aqui${n.page == null ? '' : ', na página ${n.page}'}?',
          style: context.display(TextStyle(fontSize: 22, height: 1.35, fontWeight: FontWeight.w600, color: p.text)),
        )
      else if (gaps)
        _Gaps(bits: bits, open: open, peeked: peeked, onPeek: onPeek, style: noteStyle(context, n.kind, size))
      else
        Text(n.body.trim(), style: noteStyle(context, n.kind, size)),
    ];

    final days = daysIfRemembered(n);
    return Column(children: [
      Expanded(
        child: LayoutBuilder(
          builder: (context, c) => SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: c.maxHeight - 36),
              child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                if (b != null)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(4, 0, 4, 14),
                    child: Row(children: [
                      CoverImage(b, width: 38, radius: 3),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(b.title,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: context.display(const TextStyle(color: Colors.white, fontSize: 17, height: 1.2, fontWeight: FontWeight.w600))),
                          if (n.page != null) Text('Página ${n.page}', style: const TextStyle(color: Colors.white70, fontSize: 13.5)),
                        ]),
                      ),
                    ]),
                  ),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.fromLTRB(22, 24, 22, 26),
                  decoration: BoxDecoration(
                    color: p.card,
                    borderRadius: BorderRadius.circular(6),
                    boxShadow: const [BoxShadow(color: Color(0x59000000), blurRadius: 18, offset: Offset(0, 8))],
                  ),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: body),
                ),
              ]),
            ),
          ),
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 18),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (!open) ...[
            Text(gaps ? 'Complete de cabeça. Toque numa lacuna para espiar.' : 'Tente lembrar antes de conferir.',
                textAlign: TextAlign.center, style: const TextStyle(color: Colors.white70, height: 1.3)),
            const SizedBox(height: 12),
            _Big('Mostrar', onShow),
          ] else if (practice)
            _Big('Próxima', () => onAnswer(true))
          else if (again)
            _Big('Seguir', () => onAnswer(true))
          else if (first) ...[
            const Text('Primeira vez desta nota. Leia com calma: amanhã ela volta.',
                textAlign: TextAlign.center, style: TextStyle(color: Colors.white70, height: 1.3)),
            const SizedBox(height: 12),
            _Big('Continuar', () => onAnswer(true)),
          ] else
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(child: _Big('Esqueci', () => onAnswer(false), quiet: true, note: 'volta amanhã')),
              const SizedBox(width: 12),
              Expanded(child: _Big('Lembrei', () => onAnswer(true), note: days == 1 ? 'volta amanhã' : 'volta em $days dias')),
            ]),
        ]),
      ),
    ]);
  }
}

/// Trecho com palavras escondidas; o espaço delas tem a largura da palavra.
class _Gaps extends StatelessWidget {
  final List<ClozeBit> bits;
  final bool open;
  final Set<int> peeked;
  final ValueChanged<int> onPeek;
  final TextStyle style;
  const _Gaps({required this.bits, required this.open, required this.peeked, required this.onPeek, required this.style});

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Text.rich(
      TextSpan(style: style, children: [
        for (final (i, b) in bits.indexed)
          if (!b.hidden)
            TextSpan(text: b.text)
          else if (open || peeked.contains(i))
            TextSpan(text: b.text, style: TextStyle(backgroundColor: const Color(0xFFFFE45C).withValues(alpha: p.dark ? .28 : .8)))
          else
            WidgetSpan(
              alignment: PlaceholderAlignment.baseline,
              baseline: TextBaseline.alphabetic,
              child: Semantics(
                button: true,
                label: 'palavra escondida',
                excludeSemantics: true,
                onTap: () => onPeek(i),
                child: GestureDetector(
                  onTap: () => onPeek(i),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: p.text.withValues(alpha: .09),
                      border: Border(bottom: BorderSide(color: p.text.withValues(alpha: .5), width: 1.4)),
                    ),
                    child: Text(b.text, style: style.copyWith(color: Colors.transparent)),
                  ),
                ),
              ),
            ),
      ]),
    );
  }
}

class _Big extends StatelessWidget {
  final String label;
  final String? note;
  final VoidCallback onTap;
  final bool quiet;
  const _Big(this.label, this.onTap, {this.quiet = false, this.note});
  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        FilledButton(
          style: FilledButton.styleFrom(
            minimumSize: const Size(0, 52),
            backgroundColor: quiet ? Colors.white.withValues(alpha: .16) : BibliotecaColors.secondary,
            foregroundColor: quiet ? Colors.white : const Color(0xFF1E1E1E),
          ),
          onPressed: onTap,
          child: Text(label),
        ),
        if (note != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(note!, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white70, fontSize: 13)),
          ),
      ]);
}

class _End extends StatelessWidget {
  final bool practice;
  final int total, kept;
  final DateTime now;
  const _End({super.key, required this.practice, required this.total, required this.kept, required this.now});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<LibraryStore>();
    final plan = reviewPlan(store.snap, now, newPerDay: store.reviewNewPerDay, likedOnly: store.reviewLikedOnly);
    final when = plan.next == null ? null : daysBetween(now, plan.next!);
    return Center(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(32, 32, 32, bottomGap(context, 32)),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(practice ? 'Fim do passeio' : 'Revisão feita',
              textAlign: TextAlign.center,
              style: context.display(const TextStyle(color: Colors.white, fontSize: 32, height: 1.15, fontWeight: FontWeight.w600))),
          const SizedBox(height: 14),
          Text(
            [
              if (practice) 'Você passou por ${noteCount(total)}.' else '${noteCount(total)} em dia${kept < total ? ', $kept de primeira' : ''}.',
              if (!practice && plan.count == 0 && when != null)
                '${toSentence(when == 1 ? 'amanhã' : 'em ${plural(when, 'dia', 'dias')}')} ${plan.nextCount == 1 ? 'volta uma' : 'voltam ${plan.nextCount}'}.',
            ].join('\n'),
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.white, fontSize: 17, height: 1.5),
          ),
          const SizedBox(height: 28),
          if (!practice && plan.count > 0) ...[
            SizedBox(
              width: 260,
              child: _Big('Rever mais ${math.min(plan.count, kReviewBatch)}', () {
                Navigator.pop(context);
                openReview(context);
              }),
            ),
            const SizedBox(height: 8),
            TextButton(style: TextButton.styleFrom(foregroundColor: Colors.white), onPressed: () => Navigator.pop(context), child: const Text('Parar por aqui')),
          ] else
            SizedBox(width: 220, child: _Big('Fechar', () => Navigator.pop(context))),
        ]),
      ),
    );
  }
}
