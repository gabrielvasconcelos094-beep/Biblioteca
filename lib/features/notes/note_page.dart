import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/cloth.dart';
import '../../core/prefs.dart';
import '../../core/text.dart';
import '../../core/theme.dart';
import '../../core/undo.dart';
import '../../core/widgets.dart';
import '../../data/app_database.dart';
import '../../data/library_store.dart';
import '../../domain/days.dart';
import '../../domain/review.dart';
import '../../domain/snapshot.dart';
import '../books/book_detail_page.dart';
import '../settings/files.dart';
import 'note_edit_page.dart';
import 'note_tile.dart';
import 'quote_card_page.dart';

/// Abre a nota para ler; deslizar passa às outras da mesma lista.
Future<void> openNote(BuildContext context, NoteRow note, {List<NoteRow>? among}) {
  final ids = [for (final n in among ?? [note]) n.id];
  final at = ids.indexOf(note.id);
  return Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => NotePage(ids: at < 0 ? [note.id] : ids, start: at < 0 ? 0 : at)));
}

/// Texto da nota com a origem, para copiar ou mandar a alguém.
String noteToShare(Snapshot s, NoteRow n) {
  final b = s.book(n.bookId);
  final authors = b == null ? const <String>[] : s.authorsOf(b);
  return [
    noteText(n),
    if (b != null) [b.title, if (authors.isNotEmpty) authors.join(', '), if (n.page != null) 'p. ${n.page}'].join(', '),
  ].join('\n\n');
}

class NotePage extends StatefulWidget {
  final List<int> ids;
  final int start;
  const NotePage({super.key, required this.ids, this.start = 0});
  @override
  State<NotePage> createState() => _NotePageState();
}

class _NotePageState extends State<NotePage> {
  late final _pages = PageController(initialPage: widget.start);
  late int _at = widget.start;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  Future<void> _delete(NoteRow n) async {
    final store = context.read<LibraryStore>();
    final messenger = ScaffoldMessenger.of(context);
    final undo = await store.deleteNote(n.id);
    if (!mounted) return;
    Navigator.pop(context);
    undoSnack(messenger, 'Nota apagada.', undo);
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<LibraryStore>();
    final s = store.snap;
    final p = context.pal;
    final notes = {for (final n in s.notes) n.id: n};
    final note = notes[widget.ids[_at]];
    void go(Widget page) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
    return Scaffold(
      appBar: ClothBar(
        title: Text(widget.ids.length > 1 ? '${_at + 1} de ${widget.ids.length}' : (note == null ? 'Nota' : noteKind(note.kind).$2)),
        actions: note == null
            ? null
            : [
                IconButton(
                  tooltip: note.liked ? 'Tirar das favoritas' : 'Marcar como favorita',
                  icon: Icon(note.liked ? Icons.favorite : Icons.favorite_border),
                  onPressed: () => store.toggleLike(note.id, !note.liked),
                ),
                PopupMenuButton<int>(
                  tooltip: 'Mais opções',
                  onSelected: (v) => switch (v) {
                    0 => store.setInReview(note.id, note.reviewLevel == kNeverReview),
                    _ => _delete(note),
                  },
                  itemBuilder: (_) => [
                    PopupMenuItem(value: 0, child: Text(note.reviewLevel == kNeverReview ? 'Pôr na revisão' : 'Tirar da revisão')),
                    const PopupMenuItem(value: 1, child: Text('Apagar a nota')),
                  ],
                ),
              ],
      ),
      body: PageView.builder(
        controller: _pages,
        itemCount: widget.ids.length,
        onPageChanged: (i) => setState(() => _at = i),
        itemBuilder: (_, i) {
          final n = notes[widget.ids[i]];
          return n == null ? Center(child: Text('Esta nota foi apagada.', style: TextStyle(color: p.muted))) : _Reading(n);
        },
      ),
      bottomNavigationBar: note == null
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(8, 4, 8, 6),
                child: Row(children: [
                  _action(Icons.image_outlined, 'Imagem', () => go(QuoteCardPage(noteId: note.id))),
                  _action(Icons.share_outlined, 'Enviar', () => shareText(noteToShare(s, note))),
                  _action(Icons.copy, 'Copiar', () async {
                    await Clipboard.setData(ClipboardData(text: noteToShare(s, note)));
                    if (context.mounted) toast(context, 'Copiado.');
                  }),
                  _action(Icons.edit_outlined, 'Editar', () => go(NoteEditPage(note: note))),
                ]),
              ),
            ),
    );
  }

  Widget _action(IconData icon, String label, VoidCallback go) => Expanded(
        child: TextButton(
          style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 8)),
          onPressed: go,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, size: 24),
            const SizedBox(height: 3),
            Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
          ]),
        ),
      );
}

class _Reading extends StatefulWidget {
  final NoteRow note;
  const _Reading(this.note);
  @override
  State<_Reading> createState() => _ReadingState();
}

class _ReadingState extends State<_Reading> {
  bool _answer = false;

  @override
  Widget build(BuildContext context) {
    final store = context.watch<LibraryStore>();
    final s = store.snap;
    final p = context.pal;
    final n = widget.note;
    final b = s.book(n.bookId);
    final tint = noteTint(b, p);
    final q = n.kind == 'question' ? splitQuestion(n.body) : null;
    final text = q?.question ?? n.body.trim();
    final size = text.length < 90 ? 27.0 : (text.length < 220 ? 23.0 : (text.length < 600 ? 20.0 : 17.5));
    return LayoutBuilder(
      builder: (context, box) => SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(26, 20, 26, bottomGap(context, 24)),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: box.maxHeight - 44),
          child: Column(mainAxisAlignment: MainAxisAlignment.spaceBetween, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              NoteMark(n.kind, size: n.kind == 'quote' ? 42 : 32, color: tint),
              const SizedBox(height: 8),
              SelectableText(text, style: noteStyle(context, n.kind, size).copyWith(fontWeight: q == null ? null : FontWeight.w600)),
              if (q != null && q.answer.isNotEmpty) ...[
                const SizedBox(height: 18),
                if (_answer)
                  SelectableText(q.answer, style: TextStyle(fontSize: 18, height: 1.45, color: p.text))
                else
                  OutlinedButton(onPressed: () => setState(() => _answer = true), child: const Text('Mostrar a resposta')),
              ],
            ]),
            Padding(
              padding: const EdgeInsets.only(top: 28),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                if (b != null)
                  SoftCard(
                    padding: const EdgeInsets.all(12),
                    onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => BookDetailPage(bookId: b.id))),
                    child: Row(children: [
                      CoverImage(b, width: 40, radius: 4),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(b.title,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: context.display(TextStyle(fontSize: 16.5, fontWeight: FontWeight.w600, color: p.text))),
                          if (s.authorsOf(b) case final a when a.isNotEmpty)
                            Text(a.join(', '), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: p.muted, fontSize: 13.5)),
                        ]),
                      ),
                      if (n.page != null) ...[const SizedBox(width: 10), Text('p. ${n.page}', style: TextStyle(color: p.muted))],
                    ]),
                  ),
                const SizedBox(height: 12),
                Text(_whenLine(n, Fmt.of(store)), textAlign: TextAlign.center, style: TextStyle(color: p.muted, fontSize: 13)),
              ]),
            ),
          ]),
        ),
      ),
    );
  }

  static String _whenLine(NoteRow n, Fmt fmt) {
    final now = DateTime.now();
    final wrote = 'Anotado em ${fmt.date(n.createdAt)}.';
    final next = n.nextReviewAt;
    if (n.reviewLevel == kNeverReview) return '$wrote Fora da revisão.';
    if (n.reviewedAt == null || next == null) return wrote;
    final days = daysBetween(now, next);
    return days <= 0 ? '$wrote Está na revisão de hoje.' : '$wrote Volta para revisão ${days == 1 ? 'amanhã' : 'em ${plural(days, 'dia', 'dias')}'}.';
  }
}
