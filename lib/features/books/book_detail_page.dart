import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/languages.dart';
import '../../core/prefs.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../data/app_database.dart';
import '../../data/book_repository.dart';
import '../../data/library_store.dart';
import '../../domain/snapshot.dart';
import '../../domain/reading_plan.dart';
import '../goals/goals_page.dart';
import '../goals/plan_widgets.dart';
import '../notes/note_edit_page.dart';
import '../organize/organize_pages.dart';
import '../shelves/shelves_page.dart';
import '../timer/reading_timer_page.dart';
import 'book_edit_page.dart';
import 'cover_picker.dart';

class BookDetailPage extends StatelessWidget {
  final int bookId;
  const BookDetailPage({super.key, required this.bookId});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<LibraryStore>();
    final s = store.snap;
    final b = s.book(bookId);
    if (b == null) {
      return Scaffold(appBar: AppBar(), body: const EmptyState(icon: Icons.book_outlined, text: 'Livro não encontrado.'));
    }
    final fmt = Fmt.of(store);
    final status = s.statusOf(b);
    final authors = BookRepository.decodeList(b.authors);
    final p = context.pal;
    final reads = s.readsOf(bookId).reversed.toList();
    final sessions = [...s.sessionsOf(bookId)]..sort((a, c) => c.startedAt.compareTo(a.startedAt));
    final notes = s.notes.where((n) => n.bookId == bookId).toList();
    final tags = s.tagNamesOf(bookId);
    final cols = s.collectionBooks.where((c) => c.bookId == bookId).map((c) => s.collections.where((x) => x.id == c.collectionId)).expand((e) => e).toList();
    final code = s.locationCode(bookId);
    final total = sessions.fold<int>(0, (a, e) => a + e.seconds);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Livro'),
        actions: [
          IconButton(
            tooltip: 'Compartilhar',
            icon: const Icon(Icons.share),
            onPressed: () => SharePlus.instance.share(ShareParams(
                text: '${b.title}${authors.isEmpty ? '' : ' — ${authors.join(', ')}'}${b.rating == null ? '' : '  ★ ${b.rating}'}')),
          ),
          PopupMenuButton<String>(
            onSelected: (v) async {
              if (v == 'edit') {
                Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => BookEditPage(bookId: bookId)));
              } else if (v == 'cover') {
                await changeBookCover(context, b);
              } else if (v == 'delete') {
                final ok = await confirmDialog(context, 'Excluir livro?',
                    'Leituras, sessões e notas de “${b.title}” também serão apagadas. Isso não pode ser desfeito.',
                    ok: 'Excluir');
                if (ok && context.mounted) {
                  await context.read<LibraryStore>().deleteBook(bookId);
                  if (context.mounted) Navigator.pop(context);
                }
              }
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'edit', child: Text('Editar dados')),
              PopupMenuItem(value: 'cover', child: Text('Trocar capa')),
              PopupMenuItem(value: 'delete', child: Text('Excluir livro')),
            ],
          ),
        ],
      ),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 16, 16, 40), children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Semantics(
            button: true,
            excludeSemantics: true,
            label: b.coverFile == null ? 'Adicionar capa' : 'Trocar capa',
            child: GestureDetector(
              onTap: () => changeBookCover(context, b),
              child: Stack(children: [
                CoverImage(b, width: 110, radius: 12),
                Positioned(
                  right: 6,
                  bottom: 6,
                  child: Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: .55),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(b.coverFile == null ? Icons.add_a_photo_outlined : Icons.photo_camera_outlined,
                        size: 15, color: Colors.white),
                  ),
                ),
              ]),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(b.title, style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w800)),
              if (b.subtitle != null) Text(b.subtitle!, style: TextStyle(color: p.muted)),
              const SizedBox(height: 4),
              if (authors.isNotEmpty)
                Text(authors.map((a) => Fmt.author(a, store.authorLastFirst)).join(', '), style: TextStyle(color: p.muted)),
              const SizedBox(height: 8),
              StatusChip(status),
              const SizedBox(height: 8),
              StarRating(value: b.rating, onChanged: (v) => store.setRating(bookId, v)),
            ]),
          ),
        ]),
        const SizedBox(height: 16),
        _StatusActions(book: b, status: status),
        if (status == BookStatus.reading || status == BookStatus.paused) ...[
          const SizedBox(height: 10),
          _ProgressCard(book: b),
        ],
        _PlanMembership(book: b, status: status),
        const SizedBox(height: 10),
        Card(
          child: Column(children: [
            _row(Icons.place_outlined, 'Localização', code ?? 'Sem lugar definido', context,
                trailing: TextButton(onPressed: () => editBookLocation(context, bookId), child: Text(code == null ? 'Definir' : 'Alterar')),
                strong: code != null),
            _row(Icons.translate, 'Idioma', languageLabel(b.languageCode), context),
            if (b.isbn13 != null) _row(Icons.qr_code, 'ISBN', b.isbn13!, context),
            if (b.publisher != null) _row(Icons.business, 'Editora', '${b.publisher}${b.publishedYear == null ? '' : ' (${b.publishedYear})'}', context),
            if (b.pageCount != null) _row(Icons.menu_book, 'Páginas', '${b.pageCount}', context),
            if (b.seriesName != null)
              _row(Icons.format_list_numbered, 'Série', '${b.seriesName}${b.seriesIndex == null ? '' : ' #${b.seriesIndex!.toStringAsFixed(b.seriesIndex! % 1 == 0 ? 0 : 1)}'}', context),
            _row(Icons.shopping_bag_outlined, 'Aquisição', _acq(b), context),
          ]),
        ),
        if (b.description != null && b.description!.trim().isNotEmpty) ...[
          const SectionTitle('Sinopse'),
          Card(child: Padding(padding: const EdgeInsets.all(14), child: Text(b.description!))),
        ],
        const SectionTitle('Tags e coleções'),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Wrap(spacing: 8, runSpacing: 6, children: [
              for (final t in tags) Chip(avatar: const Icon(Icons.sell_outlined, size: 16), label: Text(t)),
              for (final c in cols) Chip(avatar: const Icon(Icons.collections_bookmark_outlined, size: 16), label: Text(c.name)),
              ActionChip(
                avatar: const Icon(Icons.edit, size: 16),
                label: const Text('Editar'),
                onPressed: () => showOrganizeBookDialog(context, bookId),
              ),
            ]),
          ),
        ),
        SectionTitle('Leituras (${reads.length})'),
        if (reads.isEmpty)
          Card(child: Padding(padding: const EdgeInsets.all(14), child: Text('Nenhuma leitura registrada.', style: TextStyle(color: p.muted))))
        else
          Card(
            child: Column(children: [
              for (final r in reads)
                ListTile(
                  leading: Icon(r.status == 'done' ? Icons.check_circle : Icons.auto_stories, color: r.status == 'done' ? BibliotecaColors.ok : p.primary),
                  title: Text('${fmt.date(r.startedAt)}${r.finishedAt == null ? '' : '  →  ${fmt.date(r.finishedAt!)}'}'),
                  subtitle: Text(statusLabel(_st(r.status))),
                  trailing: IconButton(
                    icon: const Icon(Icons.edit_calendar),
                    tooltip: 'Editar datas',
                    onPressed: () => _editDates(context, r),
                  ),
                ),
            ]),
          ),
        SectionTitle('Sessões de leitura (${sessions.length})',
            trailing: Text(Fmt.duration(total), style: TextStyle(color: p.muted))),
        Card(
          child: Column(children: [
            if (sessions.isEmpty)
              Padding(padding: const EdgeInsets.all(14), child: Align(alignment: Alignment.centerLeft, child: Text('Nenhuma sessão ainda.', style: TextStyle(color: p.muted)))),
            for (final x in sessions.take(8))
              ListTile(
                dense: true,
                leading: const Icon(Icons.timer_outlined),
                title: Text('${fmt.dateTime(x.startedAt)} • ${Fmt.duration(x.seconds)}'),
                subtitle: Text('págs. ${x.startPage} → ${x.endPage}'),
                trailing: IconButton(
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () => store.deleteSession(x.id),
                ),
              ),
            Padding(
              padding: const EdgeInsets.all(8),
              child: Wrap(spacing: 8, children: [
                OutlinedButton.icon(
                  onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => ReadingTimerPage(bookId: bookId))),
                  icon: const Icon(Icons.timer_outlined),
                  label: const Text('Cronômetro'),
                ),
                OutlinedButton.icon(
                  onPressed: () => addManualSession(context, bookId),
                  icon: const Icon(Icons.add),
                  label: const Text('Registrar manualmente'),
                ),
              ]),
            ),
          ]),
        ),
        SectionTitle('Notas (${notes.length})'),
        Card(
          child: Column(children: [
            for (final n in notes)
              ListTile(
                leading: Icon(n.kind == 'quote' ? Icons.format_quote : Icons.lightbulb_outline, color: p.primary),
                title: Text(n.body, maxLines: 3, overflow: TextOverflow.ellipsis),
                subtitle: Text('${n.page == null ? '' : 'pág. ${n.page} • '}${fmt.date(n.createdAt)}'),
                trailing: Icon(n.liked ? Icons.favorite : Icons.favorite_border, color: n.liked ? Colors.redAccent : null),
                onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => NoteEditPage(bookId: bookId, note: n))),
              ),
            ListTile(
              leading: const Icon(Icons.add),
              title: const Text('Nova nota'),
              onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => NoteEditPage(bookId: bookId))),
            ),
          ]),
        ),
      ]),
    );
  }

  static BookStatus _st(String s) => switch (s) {
        'reading' => BookStatus.reading,
        'paused' => BookStatus.paused,
        'done' => BookStatus.done,
        'gaveUp' => BookStatus.gaveUp,
        _ => BookStatus.notStarted,
      };

  static String _acq(BookRow b) {
    final base = switch (b.acquisition) {
      'purchased' => 'Comprado',
      'rented' => 'Alugado',
      'borrowed' => 'Emprestado',
      _ => 'Tenho',
    };
    final price = b.price == null ? '' : ' • R\$ ${b.price!.toStringAsFixed(2).replaceAll('.', ',')}';
    return '$base$price';
  }

  Widget _row(IconData i, String k, String v, BuildContext context, {Widget? trailing, bool strong = false}) => ListTile(
        dense: true,
        leading: Icon(i, size: 20, color: context.pal.muted),
        title: Text(k, style: TextStyle(fontSize: 12, color: context.pal.muted)),
        subtitle: Text(v, style: TextStyle(fontSize: 15, fontWeight: strong ? FontWeight.w800 : FontWeight.w500, color: context.pal.text)),
        trailing: trailing,
      );

  Future<void> _editDates(BuildContext context, ReadRow r) async {
    final store = context.read<LibraryStore>();
    final start = await showDatePicker(
      context: context,
      initialDate: r.startedAt,
      firstDate: DateTime(1970),
      lastDate: DateTime.now().add(const Duration(days: 1)),
      helpText: 'Data de início',
    );
    if (start == null || !context.mounted) return;
    DateTime? end = r.finishedAt;
    if (r.finishedAt != null) {
      end = await showDatePicker(
        context: context,
        initialDate: r.finishedAt!.isBefore(start) ? start : r.finishedAt!,
        firstDate: start,
        lastDate: DateTime.now().add(const Duration(days: 1)),
        helpText: 'Data de término',
      );
    }
    await store.updateReadDates(r.id, start, end);
  }
}

class _StatusActions extends StatelessWidget {
  final BookRow book;
  final BookStatus status;
  const _StatusActions({required this.book, required this.status});
  @override
  Widget build(BuildContext context) {
    final store = context.read<LibraryStore>();
    Future<void> set(BookStatus s) async {
      await store.setStatus(book.id, s);
      if (s == BookStatus.done && store.congrats && context.mounted) {
        toast(context, 'Parabéns por terminar “${book.title}”! 🎉');
      }
      if (s == BookStatus.done && context.mounted) await maybeCelebrateYearGoal(context);
    }

    Widget btn(String label, IconData icon, BookStatus s, {bool primary = false}) => primary
        ? FilledButton.icon(onPressed: () => set(s), icon: Icon(icon, size: 18), label: Text(label))
        : OutlinedButton.icon(onPressed: () => set(s), icon: Icon(icon, size: 18), label: Text(label));

    final List<Widget> actions = switch (status) {
      BookStatus.notStarted || BookStatus.wishlist => [
          btn('Começar a ler', Icons.play_arrow, BookStatus.reading, primary: true),
          btn('Já li', Icons.check, BookStatus.done),
          if (status == BookStatus.notStarted) btn('Quero ler', Icons.favorite_border, BookStatus.wishlist),
          if (status == BookStatus.wishlist) btn('Já tenho', Icons.inventory_2_outlined, BookStatus.notStarted),
        ],
      BookStatus.reading => [
          FilledButton.icon(
            onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => ReadingTimerPage(bookId: book.id))),
            icon: const Icon(Icons.timer_outlined, size: 18),
            label: const Text('Ler agora'),
          ),
          btn('Pausar', Icons.pause, BookStatus.paused),
          btn('Concluir', Icons.check, BookStatus.done),
          btn('Abandonar', Icons.cancel_outlined, BookStatus.gaveUp),
        ],
      BookStatus.paused => [
          btn('Retomar', Icons.play_arrow, BookStatus.reading, primary: true),
          btn('Concluir', Icons.check, BookStatus.done),
          btn('Abandonar', Icons.cancel_outlined, BookStatus.gaveUp),
        ],
      BookStatus.done || BookStatus.gaveUp => [
          btn('Ler de novo', Icons.replay, BookStatus.reading, primary: true),
          btn('Marcar como não iniciado', Icons.undo, BookStatus.notStarted),
        ],
    };
    return Wrap(spacing: 8, runSpacing: 8, children: actions);
  }
}

class _ProgressCard extends StatelessWidget {
  final BookRow book;
  const _ProgressCard({required this.book});
  @override
  Widget build(BuildContext context) {
    final store = context.watch<LibraryStore>();
    final s = store.snap;
    final page = s.currentPage(book);
    return Card(
      child: ListTile(
        leading: RingProgress(value: s.progress(book), size: 44, child: Text('${(s.progress(book) * 100).round()}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800))),
        title: Text(book.pageCount == null ? 'Página $page' : 'Página $page de ${book.pageCount}'),
        subtitle: const Text('Toque para atualizar'),
        trailing: const Icon(Icons.edit),
        onTap: () async {
          final v = await askNumber(context, 'Página atual', initial: page, max: book.pageCount);
          if (v != null) await store.setCurrentPage(book.id, v);
        },
      ),
    );
  }
}

Future<int?> askNumber(BuildContext context, String title, {int? initial, int? max, String? suffix}) {
  final c = TextEditingController(text: initial?.toString() ?? '');
  return showDialog<int>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: TextField(
        controller: c,
        autofocus: true,
        keyboardType: TextInputType.number,
        decoration: InputDecoration(suffixText: suffix, helperText: max == null ? null : 'Máximo: $max'),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
        FilledButton(
          onPressed: () {
            final v = int.tryParse(c.text.trim());
            if (v == null || v < 0 || (max != null && v > max)) return;
            Navigator.pop(ctx, v);
          },
          child: const Text('Salvar'),
        ),
      ],
    ),
  );
}

/// Registro manual de uma sessão (data, duração, páginas).
Future<void> addManualSession(BuildContext context, int bookId) async {
  final store = context.read<LibraryStore>();
  final book = store.snap.book(bookId)!;
  final minutes = TextEditingController(text: '30');
  final start = TextEditingController(text: store.snap.currentPage(book).toString());
  final end = TextEditingController();
  var when = DateTime.now();
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, set) => AlertDialog(
        title: const Text('Registrar sessão'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(Fmt.of(store).date(when)),
            trailing: const Icon(Icons.calendar_today),
            onTap: () async {
              final d = await showDatePicker(context: ctx, initialDate: when, firstDate: DateTime(1970), lastDate: DateTime.now());
              if (d != null) set(() => when = DateTime(d.year, d.month, d.day, 20));
            },
          ),
          TextField(controller: minutes, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Duração (minutos)')),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(child: TextField(controller: start, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Página inicial'))),
            const SizedBox(width: 8),
            Expanded(child: TextField(controller: end, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Página final'))),
          ]),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Salvar')),
        ],
      ),
    ),
  );
  if (ok != true) return;
  final m = int.tryParse(minutes.text.trim()) ?? 0;
  final sp = int.tryParse(start.text.trim()) ?? 0;
  final ep = int.tryParse(end.text.trim()) ?? sp;
  if (m <= 0) return;
  await store.addSession(bookId, startedAt: when, seconds: m * 60, startPage: sp, endPage: ep < sp ? sp : ep);
}

/// "Na meta de AAAA": entra ou sai da lista do plano (ano corrente e próximo).
class _PlanMembership extends StatelessWidget {
  final BookRow book;
  final BookStatus status;
  const _PlanMembership({required this.book, required this.status});
  @override
  Widget build(BuildContext context) {
    final store = context.watch<LibraryStore>();
    final now = DateTime.now();
    final p = context.pal;
    final rows = <Widget>[];
    for (final y in [now.year, now.year + 1]) {
      final g = store.yearGoal(y, now: now);
      if (g == null) continue;
      final inList = g.bookIds.contains(book.id);
      if (!inList && (status == BookStatus.done || status == BookStatus.gaveUp) && y == now.year) continue;
      String sub;
      if (inList) {
        final plan = buildPlan(store.snap, g, now, pagesPerHour: store.pagesPerHour);
        final e = plan.entries.where((x) => x.book.id == book.id).firstOrNull;
        final pos = g.bookIds.indexOf(book.id) + 1;
        sub = e == null
            ? '$posº da lista'
            : e.state == EntryState.done
            ? '$posº da lista · lido'
            : '$posº da lista · prazo ${fmtDay(e.dueBy)}';
      } else {
        sub = 'Adicionar ao roteiro de $y';
      }
      rows.add(
        SwitchListTile(
          dense: true,
          secondary: Icon(Icons.route, color: p.primary),
          title: Text('Na meta de $y', style: const TextStyle(fontWeight: FontWeight.w600)),
          subtitle: Text(sub),
          value: inList,
          onChanged: (_) => togglePlanBook(context, y, book.id),
        ),
      );
    }
    if (rows.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Card(child: Column(children: rows)),
    );
  }
}
