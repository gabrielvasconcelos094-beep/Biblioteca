import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/countries.dart';
import '../../core/languages.dart';
import '../../core/prefs.dart';
import '../../core/text.dart';
import '../../core/theme.dart';
import '../../core/undo.dart';
import '../../core/widgets.dart';
import '../../data/app_database.dart';
import '../../data/library_store.dart';
import '../../domain/classes.dart' show shortName;
import '../../domain/days.dart';
import '../../domain/found_data.dart';
import '../../domain/origins.dart' show originalYearText;
import '../../domain/snapshot.dart';
import '../classes/class_page.dart';
import '../classes/class_picker.dart';
import '../notes/note_edit_page.dart';
import '../notes/note_page.dart';
import '../notes/note_tile.dart';
import '../organize/organize_sheet.dart';
import '../shelves/shelf_picker.dart';
import '../shelves/spines.dart';
import 'book_detail_page.dart';
import 'book_edit_page.dart';
import 'book_list_page.dart';
import 'complete_sheet.dart';
import 'finish_date.dart';
import 'loan_sheet.dart';

/// Título de seção da ficha, com ação opcional à direita.
class BookHeading extends StatelessWidget {
  final String text;
  final String? action;
  final VoidCallback? onAction;
  const BookHeading(this.text, {super.key, this.action, this.onAction});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 20, 0, 6),
        child: Row(children: [
          Expanded(
            child: Text(text,
                style: context.display(TextStyle(fontSize: 19, fontWeight: FontWeight.w600, color: context.pal.text))),
          ),
          if (action != null) TextButton(onPressed: onAction, child: Text(action!)),
        ]),
      );
}

// ── lugar na estante ──────────────────────────────────────────────────────

class PlaceSection extends StatelessWidget {
  final BookRow book;
  const PlaceSection({super.key, required this.book});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<LibraryStore>().snap;
    final p = context.pal;
    final now = DateTime.now();
    final loc = s.locationOf(book.id);
    final code = s.locationCode(book.id);
    final loan = s.openLoan(book.id);
    final shelf = loc == null ? null : s.shelf(loc.shelfId);
    final near = shelfNeighbors(s, book.id);
    return Material(
      color: p.card,
      elevation: 1.5,
      shadowColor: Colors.black26,
      borderRadius: BorderRadius.circular(18),
      clipBehavior: Clip.antiAlias,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (loan != null)
          Container(
            color: BibliotecaColors.secondary.withValues(alpha: p.dark ? .18 : .28),
            padding: const EdgeInsets.fromLTRB(16, 6, 6, 6),
            child: Row(children: [
              Expanded(
                child: Text(
                  'Com ${loan.person} há ${loanDays(loan, now)}${loan.dueAt == null ? '' : ', para devolver em ${Fmt.of(context.read<LibraryStore>()).date(loan.dueAt!)}'}',
                  style: TextStyle(color: p.text, fontWeight: FontWeight.w600),
                ),
              ),
              TextButton(onPressed: () => bookReturned(context, loan), child: const Text('Voltou')),
            ]),
          ),
        Padding(
          padding: EdgeInsets.fromLTRB(16, 8, 6, shelf == null ? 8 : 2),
          child: Row(children: [
            Icon(Icons.place_outlined, color: p.accent),
            const SizedBox(width: 12),
            Expanded(
              child: shelf == null
                  ? Text('Sem lugar definido na estante', style: TextStyle(color: p.muted))
                  : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(code!, style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800, letterSpacing: .6, color: p.text)),
                      Text('${shelfName(s, shelf)}${near == null ? '' : ', $near'}',
                          maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(color: p.muted, fontSize: 13)),
                    ]),
            ),
            TextButton(onPressed: () => editBookLocation(context, book.id), child: Text(shelf == null ? 'Escolher' : 'Mudar')),
          ]),
        ),
        if (shelf != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 14, left: 8, right: 8),
            child: ShelfStrip(
              shelfId: shelf.id,
              highlight: book.id,
              height: 120,
              onTap: (b) => b.id == book.id
                  ? null
                  : Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => BookDetailPage(bookId: b.id))),
            ),
          ),
      ]),
    );
  }
}

// ── notas ─────────────────────────────────────────────────────────────────

class NotesSection extends StatefulWidget {
  final BookRow book;
  const NotesSection({super.key, required this.book});
  @override
  State<NotesSection> createState() => _NotesSectionState();
}

class _NotesSectionState extends State<NotesSection> {
  bool _all = false;

  void _write() {
    final s = context.read<LibraryStore>().snap;
    final reading = s.statusOf(widget.book) == BookStatus.reading;
    Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => NoteEditPage(bookId: widget.book.id, page: reading ? s.currentPage(widget.book) : null)));
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<LibraryStore>();
    final p = context.pal;
    final notes = [...store.snap.notesOf(widget.book.id)]
      ..sort((a, b) => (a.page ?? 1 << 30).compareTo(b.page ?? 1 << 30) != 0
          ? (a.page ?? 1 << 30).compareTo(b.page ?? 1 << 30)
          : a.createdAt.compareTo(b.createdAt));
    final fold = notes.length > 4;
    final shown = _all || !fold ? notes : notes.take(3).toList();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      BookHeading('Notas', action: 'Nova nota', onAction: _write),
      SoftCard(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: notes.isEmpty
            ? InkWell(
                onTap: _write,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text('Guarde aqui os trechos e as ideias que quiser lembrar. Eles voltam para revisão na aba Memorizar.',
                      style: TextStyle(color: p.muted, height: 1.35)),
                ),
              )
            : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                for (final n in shown) NoteTile(n, showBook: false, maxLines: 5, onTap: () => openNote(context, n, among: notes)),
                if (fold)
                  TextButton(
                    onPressed: () => setState(() => _all = !_all),
                    child: Text(_all ? 'Mostrar menos' : 'Mostrar as ${notes.length} notas'),
                  ),
              ]),
      ),
    ]);
  }
}

// ── datas da leitura ──────────────────────────────────────────────────────

/// Muda início e fim de uma leitura; "não lembro" vale para os dois.
Future<void> editReadDates(BuildContext context, ReadRow read) async {
  final store = context.read<LibraryStore>();
  final messenger = ScaffoldMessenger.of(context);
  final r = await showSheet<(DateTime, FinishDate)>(
    context: context,
    builder: (_) => _DatesSheet(read: read),
  );
  if (r == null) return;
  final undo = await store.undoable(read.bookId, () => store.updateReadDates(read.id, r.$1, r.$2.date, yearOnly: r.$2.yearOnly));
  undoSnack(messenger, 'Datas atualizadas.', undo);
}

class _DatesSheet extends StatefulWidget {
  final ReadRow read;
  const _DatesSheet({required this.read});
  @override
  State<_DatesSheet> createState() => _DatesSheetState();
}

class _DatesSheetState extends State<_DatesSheet> {
  late DateTime? _start = startKnown(widget.read) ? widget.read.startedAt : null;
  late FinishDate _end = FinishDate.of(widget.read);
  bool get _closed => widget.read.status == 'done' || widget.read.status == 'gaveUp';

  Future<DateTime?> _pick(DateTime? initial, String help, {DateTime? first, DateTime? last}) {
    final now = DateTime.now();
    final lo = first ?? DateTime(1920), hi = last ?? now;
    var at = initial ?? hi;
    if (at.isBefore(lo)) at = lo;
    if (at.isAfter(hi)) at = hi;
    return showDatePicker(context: context, initialDate: at, firstDate: lo, lastDate: hi, helpText: help);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final fmt = Fmt.of(context.read<LibraryStore>());
    Widget line(String label, String value, VoidCallback pick, VoidCallback? forget) => Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Row(children: [
            SizedBox(width: 74, child: Text(label, style: TextStyle(color: p.muted))),
            Expanded(child: OutlinedButton(onPressed: pick, child: Text(value))),
            if (_closed) TextButton(onPressed: forget, child: const Text('Não lembro')),
          ]),
        );
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 18, 14, 20),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('Datas da leitura', style: context.display(TextStyle(fontSize: 20, fontWeight: FontWeight.w600, color: p.text))),
        const SizedBox(height: 14),
        line('Início', _start == null ? 'Sem data' : fmt.date(_start!), () async {
          final d = await _pick(_start, 'Data de início', last: _closed && !_end.yearOnly ? _end.date : null);
          if (d != null) setState(() => _start = d);
        }, _start == null ? null : () => setState(() => _start = null)),
        if (_closed)
          line('Término', _end.date == null ? 'Sem data' : fmt.finished(_end.date!, yearOnly: _end.yearOnly), () async {
            final d = await _pick(_end.date, 'Data de término', first: _start == null ? null : dayOf(_start!));
            if (d != null) setState(() => _end = FinishDate(d.add(const Duration(hours: 12))));
          }, _end.date == null ? null : () => setState(() => _end = const FinishDate(null))),
        if (_closed && widget.read.status == 'done')
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              onPressed: () async {
                final y = await askYear(context, selected: _end.date?.year);
                if (y == null) return;
                setState(() {
                  _end = FinishDate.year(y);
                  if (_start?.isAfter(_end.date!) ?? false) _start = null;
                });
              },
              child: const Text('Só sei o ano do término'),
            ),
          ),
        const SizedBox(height: 6),
        FilledButton(
          onPressed: () {
            // Sem início conhecido, ele repete o fim (ver `startKnown`).
            final end = _closed ? _end.date : null;
            final start = _start == null ? (_end.date ?? kUnknownDate) : (end == null ? _start! : startFor(_start!, end));
            Navigator.pop(context, (start, _closed ? _end : const FinishDate(null)));
          },
          child: const Text('Salvar datas'),
        ),
      ]),
    );
  }
}

// ── sobre o livro ─────────────────────────────────────────────────────────

/// As classificações do livro, uma linha por dimensão. Sem nenhuma, não ocupa
/// lugar: o convite fica entre as tags, em "Sobre o livro".
class ClassesSection extends StatelessWidget {
  final BookRow book;
  const ClassesSection({super.key, required this.book});
  @override
  Widget build(BuildContext context) {
    final s = context.watch<LibraryStore>().snap;
    final p = context.pal;
    final mine = s.classesOf(book.id);
    if (mine.isEmpty) return const SizedBox.shrink();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      BookHeading('Classificações', action: 'Editar', onAction: () => openPage(context, ClassifyPage(bookId: book.id))),
      SoftCard(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (final d in s.dimensions)
            if ([for (final t in mine) if (s.rootOf(t)!.id == d.id) t] case final l when l.isNotEmpty)
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                SizedBox(
                  width: 92,
                  child: Padding(padding: const EdgeInsets.only(top: 9, right: 8), child: Text(shortName(d), style: TextStyle(color: p.muted))),
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 3),
                    child: Wrap(spacing: 8, runSpacing: 6, children: [
                      for (final t in l)
                        ActionChip(
                          label: Text(t.name),
                          visualDensity: VisualDensity.compact,
                          materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          onPressed: () => openPage(context, ClassPage(ids: {t.id})),
                        ),
                    ]),
                  ),
                ),
              ]),
        ]),
      ),
    ]);
  }
}

class AboutSection extends StatefulWidget {
  final BookRow book;
  const AboutSection({super.key, required this.book});
  @override
  State<AboutSection> createState() => _AboutSectionState();
}

class _AboutSectionState extends State<AboutSection> {
  bool _more = false;

  @override
  Widget build(BuildContext context) {
    final store = context.watch<LibraryStore>();
    final s = store.snap;
    final b = widget.book;
    final p = context.pal;
    final fmt = Fmt.of(store);
    final translators = s.translatorsOf(b);
    final tags = s.freeTagsOf(b.id);
    final cols = [for (final id in s.collectionIdsOf(b.id)) for (final c in s.collections) if (c.id == id) c];
    void list(BookFilter filter, String title) =>
        Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => BookListPage(filter: filter, title: title)));
    final text = b.description?.trim() ?? '';
    final missing = missingData(b);
    final original = b.originalLanguage;
    final from = [
      if (b.originCountry case final c?) countryName(c),
      ?continentOf(b.originCountry),
      if (b.originalYear case final y?) originalYearText(y),
    ];
    final facts = <(String, String)>[
      ('Idioma', '${languageLabel(b.languageCode)}${original != null && original != b.languageCode ? ', traduzido do ${languageLabel(original).toLowerCase()}' : ''}'),
      if (from.isNotEmpty) ('Escrito em', from.join(', ')),
      if (translators.isNotEmpty) (helpersLabel(translators.length), joinWords(translators)),
      if (b.publisher != null || b.publishedYear != null)
        ('Editora', [?b.publisher, if (b.publishedYear != null) '${b.publishedYear}'].join(', ')),
      if (b.pageCount != null) ('Páginas', '${b.pageCount}'),
      if (b.format != null) ('Formato', formatLabel(b.format!)),
      ('Aquisição', _acq(b, fmt)),
      ('Cadastro', fmt.date(b.createdAt)),
    ];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      BookHeading('Sobre o livro',
          action: 'Editar',
          onAction: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => BookEditPage(bookId: b.id)))),
      SoftCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (text.isNotEmpty) ...[
            Text(text, maxLines: _more ? null : 5, overflow: _more ? null : TextOverflow.fade, style: TextStyle(color: p.text, height: 1.45)),
            if (text.length > 220)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                    style: TextButton.styleFrom(padding: EdgeInsets.zero),
                    onPressed: () => setState(() => _more = !_more),
                    child: Text(_more ? 'Mostrar menos' : 'Ler a sinopse toda')),
              ),
            const SizedBox(height: 10),
          ],
          for (final (k, v) in facts)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                SizedBox(width: 92, child: Text(k, style: TextStyle(color: p.muted))),
                Expanded(child: Text(v, style: TextStyle(color: p.text))),
              ]),
            ),
          if (b.isbn13 != null)
            InkWell(
              onTap: () async {
                await Clipboard.setData(ClipboardData(text: b.isbn13!));
                if (context.mounted) toast(context, 'ISBN copiado.');
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(children: [
                  SizedBox(width: 92, child: Text('ISBN', style: TextStyle(color: p.muted))),
                  Expanded(child: Text(b.isbn13!, style: TextStyle(color: p.text))),
                  Icon(Icons.copy, size: 16, color: p.muted),
                ]),
              ),
            ),
          if (missing.isNotEmpty && !onlyIsbn(b))
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Row(children: [
                Expanded(child: Text(missingText(missing), style: TextStyle(color: p.muted, height: 1.3))),
                TextButton(onPressed: () => completeBook(context, b), child: const Text('Completar')),
              ]),
            ),
          const SizedBox(height: 10),
          Wrap(spacing: 8, runSpacing: 4, children: [
            for (final c in cols)
              ActionChip(
                avatar: const Icon(Icons.collections_bookmark_outlined, size: 16),
                label: Text(c.name),
                onPressed: () => list(BookFilter(collectionId: c.id), c.name),
              ),
            for (final t in tags) ActionChip(label: Text('#${t.name}'), onPressed: () => list(BookFilter(tagId: t.id), '#${t.name}')),
            if (s.classesOf(b.id).isEmpty)
              ActionChip(
                  avatar: const Icon(Icons.category_outlined, size: 16), label: const Text('Classificar'), onPressed: () => openPage(context, ClassifyPage(bookId: b.id))),
            ActionChip(
              avatar: const Icon(Icons.add, size: 16),
              label: Text(tags.isEmpty && cols.isEmpty ? 'Tags e coleções' : 'Editar'),
              onPressed: () => showOrganizeBook(context, b.id),
            ),
          ]),
        ]),
      ),
    ]);
  }

  static String _acq(BookRow b, Fmt fmt) {
    final base = switch (b.acquisition) {
      'purchased' => 'Comprado',
      'rented' => 'Alugado',
      'borrowed' => 'Emprestado de alguém',
      'none' => 'Não tenho',
      _ => 'Tenho',
    };
    return [
      base,
      if (b.price != null) 'por R\$ ${b.price!.toStringAsFixed(2).replaceAll('.', ',')}',
      if (b.acquiredAt != null) 'em ${fmt.date(b.acquiredAt!)}',
      if (b.dueAt != null) 'com devolução em ${fmt.date(b.dueAt!)}',
    ].join(' ');
  }
}
