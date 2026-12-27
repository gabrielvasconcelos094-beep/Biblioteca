import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/cloth.dart';
import '../../core/prefs.dart';
import '../../core/text.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../data/app_database.dart';
import '../../data/library_store.dart';
import '../../domain/days.dart';
import '../../domain/review.dart';
import '../../domain/snapshot.dart';
import '../books/book_detail_page.dart';
import 'note_edit_page.dart';
import 'note_page.dart';
import 'note_tile.dart';
import 'review_page.dart';
import 'review_settings.dart';

/// Escrever uma nota sem ter dito o livro: começa pelo que está em leitura.
Future<void> writeNote(BuildContext context) {
  final s = context.read<LibraryStore>().snap;
  final reading = s.withStatus(BookStatus.reading);
  final b = reading.isEmpty ? null : lastRead(s, reading);
  return Navigator.of(context)
      .push(MaterialPageRoute<void>(builder: (_) => NoteEditPage(bookId: b?.id, page: b == null ? null : s.currentPage(b))));
}

/// As notas numa página própria, com a revisão no alto.
Future<void> openNotes(BuildContext context) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const NotesPage()));

class NotesPage extends StatelessWidget {
  const NotesPage({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
        body: const MemorizePage(back: true),
        floatingActionButton: context.select<LibraryStore, bool>((s) => s.snap.notes.isNotEmpty)
            ? FloatingActionButton(tooltip: 'Escrever uma nota', onPressed: () => writeNote(context), child: const Icon(Icons.edit_outlined, size: 26))
            : null,
      );
}

/// Todas as notas e a revisão do dia.
class MemorizePage extends StatefulWidget {
  final DateTime? now;

  /// Com o botão de voltar.
  final bool back;
  const MemorizePage({super.key, this.now, this.back = false});
  @override
  State<MemorizePage> createState() => _MemorizePageState();
}

class _MemorizePageState extends State<MemorizePage> {
  final _q = TextEditingController();
  bool _search = false;

  /// '' todas, um tipo de nota ou 'liked'.
  String _only = '';

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  void _toggleSearch() => setState(() {
        _search = !_search;
        if (!_search) _q.clear();
      });

  @override
  Widget build(BuildContext context) {
    final store = context.watch<LibraryStore>();
    final s = store.snap;
    final p = context.pal;
    final now = widget.now ?? DateTime.now();
    final kinds = <String, int>{};
    var liked = 0;
    for (final n in s.notes) {
      kinds[n.kind] = (kinds[n.kind] ?? 0) + 1;
      if (n.liked) liked++;
    }
    if (_only.isNotEmpty && (_only == 'liked' ? liked : kinds[_only] ?? 0) == 0) _only = '';
    final words = fold(_q.text).split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
    final notes = [
      for (final n in s.notes)
        if ((_only.isEmpty || (_only == 'liked' ? n.liked : n.kind == _only)) && _matches(s, n, words)) n,
    ];
    final byBook = store.notesByBook;
    if (byBook) {
      final last = <int, DateTime>{};
      for (final n in notes) {
        final d = last[n.bookId];
        if (d == null || n.createdAt.isAfter(d)) last[n.bookId] = n.createdAt;
      }
      notes.sort((a, b) {
        if (a.bookId != b.bookId) {
          final c = last[b.bookId]!.compareTo(last[a.bookId]!);
          return c != 0 ? c : a.bookId.compareTo(b.bookId);
        }
        final c = (a.page ?? 1 << 30).compareTo(b.page ?? 1 << 30);
        return c != 0 ? c : a.createdAt.compareTo(b.createdAt);
      });
    } else {
      notes.sort((a, b) {
        final c = b.createdAt.compareTo(a.createdAt);
        return c != 0 ? c : b.id.compareTo(a.id);
      });
    }
    // Lista achatada: um cabeçalho (o id do livro) antes das notas dele.
    final rows = <Object>[];
    for (var i = 0; i < notes.length; i++) {
      if (byBook && (i == 0 || notes[i].bookId != notes[i - 1].bookId)) rows.add(notes[i].bookId);
      rows.add(notes[i]);
    }
    final any = s.notes.isNotEmpty;

    return CustomScrollView(slivers: [
      SliverToBoxAdapter(
        child: Stack(children: [
          Positioned(
              left: 0, right: 0, top: 0, bottom: any ? 78 : 0, child: ClipPath(clipper: const HeaderShape(), child: const Cloth())),
          Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Padding(
              padding: EdgeInsets.fromLTRB(widget.back ? 6 : 22, MediaQuery.paddingOf(context).top + 14, 8, any ? 14 : 48),
              child: Row(children: [
                if (widget.back) const Padding(padding: EdgeInsets.only(right: 4), child: BackButton(color: Colors.white)),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('Notas',
                        style: context.display(const TextStyle(color: Colors.white, fontSize: 29, fontWeight: FontWeight.w600, height: 1.15))),
                    Text(any ? noteCount(s.notes.length) : 'O que vale a pena lembrar', style: TextStyle(color: p.soft, fontSize: 14)),
                  ]),
                ),
                if (any) ...[
                  IconButton(
                      tooltip: _search ? 'Fechar a busca' : 'Buscar nas notas',
                      icon: Icon(_search ? Icons.search_off : Icons.search, color: Colors.white),
                      onPressed: _toggleSearch),
                  PopupMenuButton<int>(
                    tooltip: 'Mais opções',
                    iconColor: Colors.white,
                    onSelected: (v) => v == 0
                        ? store.setNotesByBook(!byBook)
                        : Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const ReviewSettingsPage())),
                    itemBuilder: (_) => [
                      PopupMenuItem(value: 0, child: Text(byBook ? 'Ordenar pelas mais recentes' : 'Agrupar por livro')),
                      const PopupMenuItem(value: 1, child: Text('Ajustes da revisão')),
                    ],
                  ),
                ],
              ]),
            ),
            if (any) Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 6), child: ReviewInvite(now: now)),
          ]),
        ]),
      ),
      if (_search)
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
            child: TextField(
              textAlignVertical: TextAlignVertical.center,
              controller: _q,
              autofocus: true,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(hintText: 'Palavra da nota, título ou autor', prefixIcon: Icon(Icons.search)),
            ),
          ),
        ),
      if (any)
        SliverToBoxAdapter(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 2),
            child: Row(children: [
              for (final (id, label, n) in [
                ('', 'Todas', s.notes.length),
                for (final e in kNoteKinds.entries) (e.key, e.value.$3, kinds[e.key] ?? 0),
                ('liked', 'Favoritas', liked),
              ])
                if (n > 0)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      showCheckmark: false,
                      label: id.isEmpty ? Text(label) : CountLabel(label, n, one: 'nota', many: 'notas'),
                      selected: _only == id,
                      onSelected: (_) => setState(() => _only = id),
                    ),
                  ),
            ]),
          ),
        ),
      if (!any)
        SliverFillRemaining(
          hasScrollBody: false,
          child: EmptyState(
            icon: Icons.format_quote,
            text: s.books.isEmpty
                ? 'Guarde aqui os trechos e as ideias dos seus livros.\nPrimeiro, cadastre um livro.'
                : 'Guarde um trecho que você não quer esquecer. Ele volta de tempos em tempos, até ficar de cor.',
            action: s.books.isEmpty
                ? null
                : FilledButton.icon(onPressed: () => writeNote(context), icon: const Icon(Icons.edit_outlined), label: const Text('Escrever uma nota')),
          ),
        )
      else if (notes.isEmpty)
        const SliverFillRemaining(hasScrollBody: false, child: EmptyState(icon: Icons.search_off, text: 'Nenhuma nota com essas palavras.'))
      else
        SliverPadding(
          padding: EdgeInsets.fromLTRB(16, 8, 16, bottomGap(context, 110)),
          sliver: SliverList.builder(
            itemCount: rows.length,
            itemBuilder: (_, i) => switch (rows[i]) {
              final int bookId => _BookHeader(bookId, first: i == 0),
              final NoteRow n => Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: SoftCard(padding: EdgeInsets.zero, child: NoteTile(n, showBook: !byBook, onTap: () => openNote(context, n, among: notes))),
                ),
              _ => const SizedBox.shrink(),
            },
          ),
        ),
    ]);
  }

  static bool _matches(Snapshot s, NoteRow n, List<String> words) {
    if (words.isEmpty) return true;
    final b = s.book(n.bookId);
    final text = fold('${n.body} ${b?.title ?? ''} ${b == null ? '' : s.authorsOf(b).join(' ')}');
    return words.every(text.contains);
  }
}

class _BookHeader extends StatelessWidget {
  final int bookId;
  final bool first;
  const _BookHeader(this.bookId, {required this.first});
  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final s = context.read<LibraryStore>().snap;
    final b = s.book(bookId);
    if (b == null) return const SizedBox.shrink();
    return Padding(
      padding: EdgeInsets.fromLTRB(2, first ? 4 : 18, 2, 10),
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => BookDetailPage(bookId: b.id))),
        child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          CoverImage(b, width: 36, radius: 3),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(b.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: context.display(TextStyle(fontSize: 18, height: 1.2, fontWeight: FontWeight.w600, color: p.text))),
              Text(noteCount(s.notesOf(b.id).length), style: TextStyle(color: p.muted, fontSize: 13)),
            ]),
          ),
        ]),
      ),
    );
  }
}

/// A pilha de fichas do dia: quantas há para rever e a primeira delas.
class ReviewInvite extends StatelessWidget {
  final DateTime now;
  const ReviewInvite({super.key, required this.now});
  @override
  Widget build(BuildContext context) {
    final store = context.watch<LibraryStore>();
    final s = store.snap;
    final p = context.pal;
    final plan = reviewPlan(s, now, newPerDay: store.reviewNewPerDay, likedOnly: store.reviewLikedOnly);
    final n = plan.count;
    final top = plan.today.firstOrNull;
    final book = top == null ? null : s.book(top.bookId);
    final days = plan.next == null ? null : daysBetween(now, plan.next!);
    final sheets = n >= 3 ? 2 : (n == 2 ? 1 : 0);

    // Do trecho de cima só o começo: é um convite, não a resposta.
    String peek(NoteRow x) => switch (x.kind) {
          'quote' => x.body.trim(),
          'question' => splitQuestion(x.body).question,
          _ => 'Uma ${switch (x.kind) { 'summary' => 'leitura resumida', 'review' => 'resenha', 'memory' => 'lembrança', _ => 'ideia' }} sua',
        };

    return Padding(
      padding: EdgeInsets.only(bottom: sheets * 7.0),
      child: Stack(clipBehavior: Clip.none, children: [
        for (var i = sheets; i > 0; i--)
          Positioned(
            left: 10.0 * i,
            right: 10.0 * i,
            top: 20,
            bottom: -7.0 * i,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: Color.lerp(p.card, p.dark ? Colors.white : Colors.black, .05 * i),
                borderRadius: BorderRadius.circular(16),
                boxShadow: const [BoxShadow(color: Colors.black12, blurRadius: 3, offset: Offset(0, 1))],
              ),
            ),
          ),
        SoftCard(
          padding: const EdgeInsets.fromLTRB(18, 16, 16, 16),
          onTap: () => openReview(context),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (top != null) ...[
              Text(
                peek(top),
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: noteStyle(context, top.kind == 'quote' ? 'quote' : 'thought', 19),
              ),
              if (book != null)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(book.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: p.muted, fontSize: 13)),
                ),
              const SizedBox(height: 14),
            ],
            Row(children: [
              Expanded(
                child: Text(
                  n > 0
                      ? '$n para rever hoje'
                      : [
                          'Tudo revisto por hoje.',
                          if (days != null)
                            '${days == 1 ? 'Amanhã' : 'Em ${plural(days, 'dia', 'dias')}'} ${plan.nextCount == 1 ? 'volta uma' : 'voltam ${plan.nextCount}'}.',
                        ].join(' '),
                  style: n > 0
                      ? TextStyle(color: p.text, fontSize: 16, fontWeight: FontWeight.w600)
                      : TextStyle(color: p.text, fontSize: 15, height: 1.35),
                ),
              ),
              const SizedBox(width: 12),
              if (n > 0)
                FilledButton(onPressed: () => openReview(context), child: const Text('Rever'))
              else
                OutlinedButton(onPressed: () => openReview(context), child: const Text('Ver ao acaso')),
            ]),
          ]),
        ),
      ]),
    );
  }
}
