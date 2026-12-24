import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/prefs.dart';
import '../../core/theme.dart';
import '../../core/undo.dart';
import '../../core/widgets.dart';
import '../../data/app_database.dart';
import '../../data/library_store.dart';
import '../../domain/goals.dart';
import '../../domain/medals.dart';
import '../../domain/stats.dart';
import '../../domain/snapshot.dart';
import '../achievements/medals_page.dart' show NewMedals;
import '../goals/goals_page.dart' show maybeCelebrateYearGoal;
import '../stats/ratings_page.dart' show RereadChoice;
import 'finish_date.dart';

export 'finish_date.dart' show FinishDate;

/// Pergunta a data de término de um livro lido fora do app.
Future<FinishDate?> askFinishDate(BuildContext context, {bool many = false}) => showSheet<FinishDate>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 6),
            child: Text(many ? 'Quando você terminou estes livros?' : 'Quando você terminou este livro?',
                style: ctx.display(TextStyle(fontSize: 19, fontWeight: FontWeight.w600, color: ctx.pal.text))),
          ),
          ListTile(
            leading: const Icon(Icons.today),
            title: const Text('Hoje'),
            onTap: () => Navigator.pop(ctx, FinishDate(DateTime.now())),
          ),
          ListTile(
            leading: const Icon(Icons.calendar_month),
            title: const Text('Escolher a data'),
            onTap: () async {
              final d = await showDatePicker(
                context: ctx,
                initialDate: DateTime.now(),
                firstDate: DateTime(1920),
                lastDate: DateTime.now(),
                helpText: 'Data de término',
              );
              if (d != null && ctx.mounted) Navigator.pop(ctx, FinishDate(d.add(const Duration(hours: 12))));
            },
          ),
          ListTile(
            leading: const Icon(Icons.event_repeat_outlined),
            title: const Text('Só sei o ano'),
            subtitle: const Text('Conta no ano, sem entrar em nenhum mês'),
            onTap: () async {
              final y = await askYear(ctx);
              if (y != null && ctx.mounted) Navigator.pop(ctx, FinishDate.year(y));
            },
          ),
          ListTile(
            leading: const Icon(Icons.help_outline),
            title: const Text('Não lembro'),
            subtitle: const Text('Conta como lido, sem entrar em nenhum mês ou ano'),
            onTap: () => Navigator.pop(ctx, const FinishDate(null)),
          ),
          const SizedBox(height: 8),
        ]),
      ),
    );

/// "Já li" num livro sem leitura em andamento: pergunta quando.
Future<void> markAsRead(BuildContext context, int bookId) async {
  final store = context.read<LibraryStore>();
  final messenger = ScaffoldMessenger.of(context);
  final page = Navigator.of(context).context;
  final d = await askFinishDate(context);
  if (d == null) return;
  final undo = await store.undoable(bookId, () => store.addPastRead(bookId, finishedAt: d.date, yearOnly: d.yearOnly));
  await store.reload();
  undoSnack(messenger, 'Marcado como lido.', undo);
  if (page.mounted) await maybeCelebrateYearGoal(page);
}

/// Conclui a leitura em andamento e abre a folha de despedida do livro.
/// [percent] e [comment]: o que foi escrito no diário ao chegar ao fim. [total]:
/// o número de páginas, se a pessoa acabou de informar.
Future<void> finishBook(BuildContext context, int bookId, {DateTime? when, int? percent, String? comment, int? total}) async {
  // Terminado o livro, o cartão de onde se tocou some da tela: a despedida e a
  // festa da meta abrem sobre o navegador, que fica.
  final page = Navigator.of(context).context;
  final store = context.read<LibraryStore>();
  final messenger = ScaffoldMessenger.of(context);
  final had = medalStates(store.snap);
  final undo = await store.undoable(bookId, () async {
    if (total != null) await store.updateBook(bookId, BooksCompanion(pageCount: Value(total)), edited: {'pageCount'});
    await store.finishWith(bookId, now: when, percent: percent, comment: comment);
  });
  await store.reload();
  if (!page.mounted || !store.congrats) {
    undoSnack(messenger, 'Livro concluído.', undo);
    return;
  }
  final undone = await showSheet<bool>(
    context: page,
    builder: (_) => FinishSheet(bookId: bookId, undo: undo, medals: newMedals(had, medalStates(store.snap))),
  );
  if (undone != true && page.mounted) await maybeCelebrateYearGoal(page);
}

/// Resumo da leitura em frases: duração, tempo e lugar no ano.
List<String> finishFacts(Snapshot s, BookRow b, ReadRow r, {required DateTime now, int? goal}) {
  final end = r.finishedAt ?? now;
  final known = [
    if (startKnown(r)) r.startedAt,
    for (final x in s.sessionsOf(b.id))
      if (x.readId == r.id) x.startedAt,
    for (final x in s.marksOf(b.id))
      if (x.readId == r.id && !x.undated) x.at,
  ]..sort();
  final days = known.isEmpty || r.yearOnly ? 0 : daysBetween(known.first, end) + 1;
  final secs = s.sessionsOf(b.id).where((x) => x.readId == r.id).fold<int>(0, (a, x) => a + x.seconds);
  final nth = s.reads
      .where((x) => x.status == 'done' && x.finishedAt?.year == end.year && !x.finishedAt!.isAfter(end))
      .length;
  final span = days == 1 ? 'Lido em um dia' : (days > 1 ? 'Lido em $days dias' : 'Leitura concluída');
  final missing = goal == null ? null : goal - booksDoneInYear(s, end.year);
  return [
    secs >= 60 ? '$span, com ${Fmt.duration(secs)} no cronômetro.' : '$span.',
    nth <= 1 ? 'É o primeiro livro de ${end.year}.' : 'É o $nthº livro de ${end.year}.',
    if (missing != null && missing > 0)
      missing == 1 ? 'Falta um para a sua meta.' : 'Faltam $missing para a sua meta.',
  ];
}

/// O próximo da lista da meta: o primeiro ainda por ler, tirando o que acaba de
/// terminar. Lista sem ordem não tem próximo.
BookRow? nextInList(Snapshot s, YearGoal? goal, {required int after}) {
  if (goal == null || goal.free) return null;
  bool waiting(BookRow b) => const {BookStatus.notStarted, BookStatus.wishlist}.contains(s.statusOf(b));
  return [for (final id in goal.bookIds) if (id != after) ?s.book(id)].where(waiting).firstOrNull;
}

class FinishSheet extends StatefulWidget {
  final int bookId;
  final Undo undo;

  /// As que esta leitura acaba de dar.
  final List<MedalState> medals;
  const FinishSheet({super.key, required this.bookId, required this.undo, this.medals = const []});
  @override
  State<FinishSheet> createState() => _FinishSheetState();
}

class _FinishSheetState extends State<FinishSheet> {
  final _note = TextEditingController();

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _changeDate(ReadRow r) async {
    final store = context.read<LibraryStore>();
    final d = await showDatePicker(
      context: context,
      initialDate: r.finishedAt ?? DateTime.now(),
      firstDate: DateTime(1920),
      lastDate: DateTime.now(),
      helpText: 'Data de término',
    );
    if (d == null) return;
    final end = d.add(const Duration(hours: 12));
    await store.updateReadDates(r.id, startKnown(r) ? startFor(r.startedAt, end) : end, end);
  }

  Future<void> _done() async {
    final store = context.read<LibraryStore>();
    final t = _note.text.trim();
    if (t.isNotEmpty) await store.addNote(widget.bookId, t, kind: 'summary');
    if (mounted) Navigator.pop(context, false);
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<LibraryStore>();
    final s = store.snap;
    final p = context.pal;
    final b = s.book(widget.bookId);
    final r = s.latestRead(widget.bookId);
    if (b == null || r == null) return const SizedBox.shrink();
    final now = DateTime.now();
    final goal = store.yearGoal((r.finishedAt ?? now).year, now: now);
    final facts = finishFacts(s, b, r, now: now, goal: goal?.books);
    final next = nextInList(s, store.yearGoal(now.year, now: now), after: widget.bookId);
    return Padding(
      padding: EdgeInsets.fromLTRB(24, 24, 24, MediaQuery.viewInsetsOf(context).bottom + 20),
      child: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Center(
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(10),
                boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 18, offset: Offset(0, 8))],
              ),
              child: CoverImage(b, width: 104, radius: 10),
            ),
          ),
          const SizedBox(height: 16),
          Text('Você terminou ${b.title}',
              textAlign: TextAlign.center,
              style: context.display(TextStyle(fontSize: 23, fontWeight: FontWeight.w600, color: p.text, height: 1.2))),
          const SizedBox(height: 8),
          Text(facts.join(' '), textAlign: TextAlign.center, style: TextStyle(color: p.muted, height: 1.4)),
          if (widget.medals.isNotEmpty) ...[const SizedBox(height: 14), NewMedals(widget.medals)],
          const SizedBox(height: 14),
          Center(child: StarRating(value: b.rating, size: 40, onChanged: (v) => store.setRating(b.id, v))),
          const SizedBox(height: 8),
          RereadChoice(b.id, alignment: WrapAlignment.center),
          const SizedBox(height: 14),
          TextField(
            controller: _note,
            minLines: 2,
            maxLines: 5,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
                labelText: 'O que ficou deste livro?', helperText: 'Vira o seu resumo, na ficha do livro', alignLabelWithHint: true),
          ),
          const SizedBox(height: 6),
          Row(children: [
            Expanded(
              child: Text('Terminado em ${Fmt.of(store).finished(r.finishedAt ?? now, yearOnly: r.yearOnly)}', style: TextStyle(color: p.muted)),
            ),
            TextButton(onPressed: () => _changeDate(r), child: const Text('Mudar data')),
          ]),
          if (next != null)
            Padding(
              padding: const EdgeInsets.only(top: 4, bottom: 6),
              child: SoftCard(
                padding: const EdgeInsets.all(10),
                color: p.sunken,
                child: Row(children: [
                  CoverImage(next, width: 36),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('O próximo da lista', style: TextStyle(color: p.muted, fontSize: 13)),
                      Text(next.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: p.text, fontWeight: FontWeight.w600)),
                    ]),
                  ),
                  TextButton(
                    onPressed: () async {
                      await store.setStatus(next.id, BookStatus.reading);
                      await _done();
                    },
                    child: const Text('Começar'),
                  ),
                ]),
              ),
            ),
          const SizedBox(height: 8),
          FilledButton(onPressed: _done, child: const Text('Guardar')),
          TextButton(
            onPressed: () async {
              await widget.undo();
              if (context.mounted) Navigator.pop(context, true);
            },
            child: const Text('Ainda não terminei'),
          ),
        ]),
      ),
    );
  }
}
