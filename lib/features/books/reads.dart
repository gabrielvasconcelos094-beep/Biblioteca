import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/prefs.dart';
import '../../core/text.dart';
import '../../core/theme.dart';
import '../../core/undo.dart';
import '../../core/widgets.dart';
import '../../data/app_database.dart';
import '../../data/library_store.dart';
import '../../domain/book_history.dart';
import '../../domain/days.dart';
import '../../domain/possession.dart';
import '../../domain/reread.dart';
import '../../domain/snapshot.dart';
import '../stats/charts.dart' show decimal;
import 'book_sections.dart';
import 'diary.dart';
import 'finish_date.dart';
import 'finish_sheet.dart';
import 'possession_chips.dart';
import 'reading_card_page.dart';

/// As datas de uma leitura, sem inventar a que falta.
String readSpan(Fmt fmt, ReadRow r) {
  final from = startKnown(r) ? fmt.date(r.startedAt) : null;
  final to = r.finishedAt == null ? null : fmt.finished(r.finishedAt!, yearOnly: r.yearOnly);
  if (isOpen(r)) return from == null ? 'Sem data de início' : 'Desde $from';
  if (from != null && to != null) return from == to ? 'Em $to' : 'De $from a $to';
  if (from != null) return 'Começou em $from, sem data de término';
  return to == null ? 'Sem datas' : 'Terminou em $to';
}

/// As leituras do livro, uma a uma, da mais recente à primeira: cada uma com as
/// próprias datas, o próprio progresso e o próprio diário. Só aparece quando há
/// mais de uma; a única já está inteira no cartão de cima.
class ReadsSection extends StatelessWidget {
  final BookRow book;
  const ReadsSection({super.key, required this.book});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<LibraryStore>();
    final s = store.snap;
    final reads = s.readsOf(book.id);
    if (reads.length < 2) return const SizedBox.shrink();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      BookHeading('Leituras', action: 'Acrescentar', onAction: () => _another(context)),
      SoftCard(
        padding: const EdgeInsets.fromLTRB(16, 6, 4, 6),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (var i = reads.length - 1; i >= 0; i--) _ReadLine(book: book, read: reads[i], number: i + 1),
        ]),
      ),
    ]);
  }

  /// Com uma leitura aberta, só falta registrar a que já passou.
  Future<void> _another(BuildContext context) =>
      context.read<LibraryStore>().snap.readsOf(book.id).any(isOpen) ? markAsRead(context, book.id) : readAgain(context, book.id);
}

class _ReadLine extends StatelessWidget {
  final BookRow book;
  final ReadRow read;
  final int number;
  const _ReadLine({required this.book, required this.read, required this.number});

  Future<void> _medium(BuildContext context) => showSheet<void>(
        context: context,
        builder: (ctx) {
          final r = ctx.watch<LibraryStore>().snap.readsOf(book.id).where((r) => r.id == read.id).firstOrNull ?? read;
          return Padding(
            padding: const EdgeInsets.fromLTRB(22, 22, 22, 16),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text('Em qual foi a ${nthRead(number)}?', style: ctx.display(TextStyle(fontSize: 20, fontWeight: FontWeight.w600, color: ctx.pal.text))),
              const SizedBox(height: 12),
              MediumChoice(book, r),
              const SizedBox(height: 12),
              FilledButton(onPressed: () => Navigator.pop(ctx), child: const Text('Pronto')),
            ]),
          );
        },
      );

  @override
  Widget build(BuildContext context) {
    final store = context.read<LibraryStore>();
    final s = store.snap;
    final p = context.pal;
    final fmt = Fmt.of(store);
    final sessions = s.sessionsOf(book.id).where((x) => x.readId == read.id);
    final marks = s.marksOf(book.id).where((x) => x.readId == read.id);
    final secs = sessions.fold<int>(0, (a, x) => a + x.seconds);
    final comments = sessions.where((x) => (x.comment ?? x.quote) != null).length + marks.where((x) => (x.comment ?? x.quote) != null).length;
    final days = read.finishedAt == null || read.yearOnly || !startKnown(read) ? 0 : daysBetween(read.startedAt, read.finishedAt!) + 1;
    final state = switch (read.status) {
      'reading' => 'em andamento, ${s.placeOf(book).toLowerCase()}',
      'paused' => 'em pausa, ${s.placeOf(book).toLowerCase()}',
      'gaveUp' => read.currentPage > 0 ? 'abandonada na página ${read.currentPage}' : 'abandonada',
      _ => null,
    };
    final more = [
      if (days == 1) 'Um dia' else if (days > 1) '$days dias',
      if (read.medium != null) mediumLabel(book, read.medium!).toLowerCase().replaceFirst('kindle', 'Kindle'),
      if (secs >= 60) '${Fmt.duration(secs)} no cronômetro',
      if (comments > 0) plural(comments, 'comentário', 'comentários'),
    ];
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text.rich(TextSpan(children: [
              TextSpan(text: nthRead(number), style: context.display(TextStyle(fontSize: 16.5, fontWeight: FontWeight.w600, color: p.text))),
              if (state != null) TextSpan(text: '  $state', style: TextStyle(color: p.muted)),
            ])),
            const SizedBox(height: 2),
            if (read.rating case final v?)
              Semantics(
                label: 'Nota ${decimal(v)}. Mudar',
                button: true,
                container: true,
                excludeSemantics: true,
                onTap: () => rateRead(context, book, read, number),
                child: InkWell(
                  borderRadius: BorderRadius.circular(6),
                  onTap: () => rateRead(context, book, read, number),
                  child: Padding(padding: const EdgeInsets.symmetric(vertical: 4), child: MiniStars(v, size: 17)),
                ),
              ),
            Text(readSpan(fmt, read), style: TextStyle(color: p.text, height: 1.35)),
            if (more.isNotEmpty) Text(more.join(', '), style: TextStyle(color: p.muted, fontSize: 13, height: 1.35)),
          ]),
        ),
        PopupMenuButton<VoidCallback>(
          tooltip: 'Opções da ${nthRead(number)}',
          icon: Icon(Icons.more_horiz, size: 20, color: p.muted),
          onSelected: (go) => go(),
          itemBuilder: (_) => [
            PopupMenuItem(value: () => rateRead(context, book, read, number), child: Text(read.rating == null ? 'Dar nota' : 'Mudar a nota')),
            PopupMenuItem(value: () => editReadDates(context, read), child: const Text('Mudar as datas')),
            if (asksMedium(book, read)) PopupMenuItem(value: () => _medium(context), child: const Text('Dizer em qual leu')),
            if (read.status == 'done') PopupMenuItem(value: () => openReadingCard(context, book.id, readId: read.id), child: const Text('Imagem desta leitura')),
            if (sessions.isNotEmpty || marks.isNotEmpty)
              PopupMenuItem(value: () => openDiary(context, book.id, readId: read.id), child: const Text('Ver no diário')),
            PopupMenuItem(value: () => removeRead(context, read), child: const Text('Apagar esta leitura')),
          ],
        ),
      ]),
    );
  }
}

/// A nota de uma leitura, e só dela: as outras ficam com a sua.
Future<void> rateRead(BuildContext context, BookRow book, ReadRow read, int number) => showSheet<void>(
      context: context,
      builder: (ctx) {
        final store = ctx.watch<LibraryStore>();
        final now = store.snap.readsOf(book.id).where((r) => r.id == read.id).firstOrNull;
        final p = ctx.pal;
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 22, 24, 16),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text('Nota da ${nthRead(number)}', style: ctx.display(TextStyle(fontSize: 20, fontWeight: FontWeight.w600, color: p.text))),
              const SizedBox(height: 4),
              Text(readSpan(Fmt.of(store), read), textAlign: TextAlign.center, style: TextStyle(color: p.muted, height: 1.35)),
              const SizedBox(height: 14),
              StarRating(value: now?.rating, size: 42, onChanged: (v) => store.setReadRating(read.id, v)),
              const SizedBox(height: 12),
              Text('Cada leitura guarda a sua. No livro aparece a mais recente.', textAlign: TextAlign.center, style: TextStyle(color: p.muted, fontSize: 13, height: 1.35)),
              const SizedBox(height: 10),
              FilledButton(onPressed: () => Navigator.pop(ctx), child: const Text('Pronto')),
            ]),
          ),
        );
      },
    );

/// Apaga uma leitura, e só ela. Com registros dentro, pergunta antes: o desfazer
/// dura poucos segundos.
Future<void> removeRead(BuildContext context, ReadRow read) async {
  final store = context.read<LibraryStore>();
  final messenger = ScaffoldMessenger.of(context);
  final s = store.snap;
  final written = hasComments(s, read);
  final n = s.sessionsOf(read.bookId).where((x) => x.readId == read.id).length + s.marksOf(read.bookId).where((x) => x.readId == read.id).length;
  if (n > 0) {
    final reads = s.readsOf(read.bookId);
    final ok = await confirmDialog(
      context,
      reads.length > 1 ? 'Apagar a ${nthRead(reads.indexWhere((r) => r.id == read.id) + 1)}?' : 'Apagar a leitura?',
      'As datas e o progresso dela saem do histórico (${plural(n, 'registro', 'registros')}). '
          '${written ? 'Os comentários ficam no diário. ' : ''}${reads.length > 1 ? 'As outras leituras não mudam.' : ''}'
          .trim(),
      ok: 'Apagar',
    );
    if (!ok) return;
  }
  undoSnack(messenger, written ? 'Leitura apagada. Os comentários ficam no diário.' : 'Leitura apagada.', await store.deleteRead(read));
}

/// "Ler de novo": outro ciclo, com a data em que ele começou. As leituras de antes
/// ficam como estão.
Future<void> readAgain(BuildContext context, int bookId) async {
  final store = context.read<LibraryStore>();
  final messenger = ScaffoldMessenger.of(context);
  final page = Navigator.of(context).context;
  final s = store.snap;
  final book = s.book(bookId);
  if (book == null) return;
  final number = s.readsOf(bookId).length + 1;
  final now = DateTime.now();
  // (começou agora ou antes, desde quando) ou nulo = já terminou também.
  final pick = await showSheet<({bool finished, DateTime? start})>(
    context: context,
    builder: (ctx) => SafeArea(
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 6),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(nthRead(number), style: ctx.display(TextStyle(fontSize: 20, fontWeight: FontWeight.w600, color: ctx.pal.text))),
            const SizedBox(height: 4),
            Text('Ela tem as próprias datas e o próprio diário. O que você já registrou continua como está.',
                style: TextStyle(color: ctx.pal.muted, height: 1.35)),
          ]),
        ),
        ListTile(
          leading: const Icon(Icons.play_arrow),
          title: const Text('Começo hoje'),
          onTap: () => Navigator.pop(ctx, (finished: false, start: now)),
        ),
        ListTile(
          leading: const Icon(Icons.calendar_month),
          title: const Text('Comecei em outro dia'),
          subtitle: const Text('Escolher no calendário'),
          onTap: () async {
            final d = await showDatePicker(
                context: ctx, initialDate: now, firstDate: DateTime(1920), lastDate: now, helpText: 'Início da ${nthRead(number)}');
            if (d != null && ctx.mounted) Navigator.pop(ctx, (finished: false, start: d));
          },
        ),
        ListTile(
          leading: const Icon(Icons.help_outline),
          title: const Text('Estou lendo, não lembro desde quando'),
          onTap: () => Navigator.pop(ctx, (finished: false, start: null)),
        ),
        ListTile(
          leading: const Icon(Icons.check),
          title: const Text('Já reli'),
          subtitle: const Text('Registrar uma leitura que já terminou'),
          onTap: () => Navigator.pop(ctx, (finished: true, start: null)),
        ),
        const SizedBox(height: 8),
      ]),
    ),
  );
  if (pick == null || !page.mounted) return;
  if (pick.finished) return markAsRead(page, bookId);
  // A vontade de reler se cumpriu: ao terminar, pergunta-se de novo.
  final wanted = rereadOf(s, book) == Reread.again;
  final undo = await store.undoable(bookId, () async {
    await store.startReread(bookId, startedAt: pick.start);
    if (wanted) await store.setReread(bookId, null);
  });
  await store.reload();
  undoSnack(messenger, '${nthRead(number)} começada.${wanted ? ' O livro saiu de “Pretendo reler”.' : ''}', undo);
}
