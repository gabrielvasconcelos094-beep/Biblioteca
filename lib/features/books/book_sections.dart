import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/languages.dart';
import '../../core/prefs.dart';
import '../../core/theme.dart';
import '../../core/undo.dart';
import '../../core/widgets.dart';
import '../../data/app_database.dart';
import '../../data/library_store.dart';
import '../../domain/book_history.dart';
import '../../domain/days.dart';
import '../../domain/snapshot.dart';
import '../notes/note_edit_page.dart';
import '../organize/organize_pages.dart';
import '../shelves/shelf_picker.dart';
import '../shelves/spines.dart';
import 'book_detail_page.dart';
import 'book_edit_page.dart';
import 'finish_sheet.dart' show FinishDate;
import 'loan_sheet.dart';
import 'session_sheet.dart';

/// Título de seção da ficha, com ação opcional à direita.
class _Heading extends StatelessWidget {
  final String text;
  final String? action;
  final VoidCallback? onAction;
  const _Heading(this.text, {this.action, this.onAction});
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
            Icon(Icons.place_outlined, color: p.dark ? p.primaryLight : p.primary),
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

  void _open([NoteRow? n]) => Navigator.of(context)
      .push(MaterialPageRoute<void>(builder: (_) => NoteEditPage(bookId: widget.book.id, note: n)));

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
      _Heading('Notas', action: 'Nova nota', onAction: _open),
      SoftCard(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: notes.isEmpty
            ? InkWell(
                onTap: _open,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text('Guarde aqui os trechos e as ideias que quiser lembrar. Eles voltam para revisão na aba Memorizar.',
                      style: TextStyle(color: p.muted, height: 1.35)),
                ),
              )
            : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                for (final n in shown)
                  InkWell(
                    onTap: () => _open(n),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 10, 6, 10),
                      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(
                              n.kind == 'quote' ? '“${n.body}”' : n.body,
                              maxLines: 5,
                              overflow: TextOverflow.ellipsis,
                              style: n.kind == 'quote'
                                  ? context.display(TextStyle(fontSize: 16, height: 1.42, color: p.text))
                                  : TextStyle(fontSize: 15, height: 1.4, color: p.text),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              [
                                if (n.kind == 'summary') 'Seu resumo' else if (n.kind != 'quote') 'Ideia sua',
                                if (n.page != null) 'página ${n.page}',
                              ].join(', '),
                              style: TextStyle(color: p.muted, fontSize: 12.5),
                            ),
                          ]),
                        ),
                        IconButton(
                          tooltip: n.liked ? 'Tirar das favoritas' : 'Marcar como favorita',
                          icon: Icon(n.liked ? Icons.favorite : Icons.favorite_border, size: 20, color: n.liked ? Colors.redAccent : p.muted),
                          onPressed: () => store.toggleLike(n.id, !n.liked),
                        ),
                      ]),
                    ),
                  ),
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

// ── história ──────────────────────────────────────────────────────────────

class HistorySection extends StatefulWidget {
  final BookRow book;
  const HistorySection({super.key, required this.book});
  @override
  State<HistorySection> createState() => _HistorySectionState();
}

class _HistorySectionState extends State<HistorySection> {
  bool _all = false;

  @override
  Widget build(BuildContext context) {
    final store = context.watch<LibraryStore>();
    final s = store.snap;
    final p = context.pal;
    final fmt = Fmt.of(store);
    final entries = bookHistory(s, widget.book.id);
    // Não esconde só uma ou duas linhas atrás de um botão.
    final fold = entries.length > 7;
    final shown = _all || !fold ? entries : entries.take(5).toList();
    final secs = s.sessionsOf(widget.book.id).fold<int>(0, (a, x) => a + x.seconds);
    final messenger = ScaffoldMessenger.of(context);

    Widget row(HistoryEntry e, bool last) {
      IconData icon;
      String text;
      String? detail;
      Future<Undo> Function()? remove;
      var said = 'Registro apagado.';
      VoidCallback? edit;
      switch (e) {
        case ReadStarted(:final number, :final read):
          icon = Icons.play_arrow;
          text = number == 1 ? 'Começou a ler' : 'Começou a ${number}ª leitura';
          edit = () => editReadDates(context, read);
          remove = () => store.deleteRead(read);
          said = 'Leitura apagada.';
        case ReadEnded(:final read, :final days):
          final done = read.status == 'done';
          icon = done ? Icons.check : Icons.flag_outlined;
          text = done ? 'Terminou o livro' : 'Desistiu na página ${read.currentPage}';
          if (days == 1) detail = 'Em um dia';
          if (days > 1) detail = '${done ? 'Em' : 'Depois de'} $days dias';
          edit = () => editReadDates(context, read);
          remove = () => store.deleteRead(read);
          said = 'Leitura apagada.';
        case SessionDone(:final session):
          icon = Icons.timer_outlined;
          final n = session.endPage - session.startPage;
          text = n > 0 ? 'Leu da página ${session.startPage} à ${session.endPage}' : 'Leu por ${Fmt.duration(session.seconds)}';
          if (n > 0) {
            final v = session.seconds >= 60 ? (n * 3600 / session.seconds).round() : null;
            detail = '${Fmt.duration(session.seconds)}${v == null ? '' : ', $v pág/h'}';
          }
          remove = () => store.deleteSession(session);
          said = 'Sessão apagada.';
        case PageMarked(:final mark):
          icon = Icons.bookmark_outline;
          final n = mark.toPage - mark.fromPage;
          text = 'Marcou a página ${mark.toPage}';
          detail = n < 0 ? 'Voltou ${-n} páginas' : '$n ${n == 1 ? 'página' : 'páginas'}${mark.undated ? ' lidas aos poucos' : ''}';
          remove = () => store.deleteMark(mark);
          said = 'Marcação apagada.';
        case LentOut(:final loan):
          icon = Icons.north_east;
          text = 'Emprestado para ${loan.person}';
        case LoanBack(:final loan):
          icon = Icons.south_west;
          text = '${loan.person} devolveu';
          detail = 'Ficou ${loanDays(loan, loan.returnedAt!)}';
      }
      final accent = p.dark ? p.primaryLight : p.primary;
      final strong = e is ReadEnded || e is ReadStarted;
      return IntrinsicHeight(
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          SizedBox(
            width: 34,
            child: Stack(alignment: Alignment.topCenter, children: [
              if (!last) Positioned(top: 20, bottom: -6, child: Container(width: 1.5, color: p.muted.withValues(alpha: .35))),
              Container(
                width: 26,
                height: 26,
                margin: const EdgeInsets.only(top: 2),
                decoration: BoxDecoration(color: strong ? accent : p.sunken, shape: BoxShape.circle),
                child: Icon(icon, size: 15, color: strong ? (p.dark ? p.card : Colors.white) : p.muted),
              ),
            ]),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 14, top: 3),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(text, style: TextStyle(color: p.text, fontWeight: strong ? FontWeight.w700 : FontWeight.w500)),
                Text(
                  [
                    if (e.at == null) 'Sem data' else '${fmt.date(e.at!)}${e is SessionDone ? ', às ${fmt.time(e.at!)}' : ''}',
                    ?detail,
                  ].join('. '),
                  style: TextStyle(color: p.muted, fontSize: 13),
                ),
              ]),
            ),
          ),
          if (remove != null || edit != null)
            SizedBox(
              width: 40,
              child: Align(
                alignment: Alignment.topCenter,
                child: PopupMenuButton<String>(
                  tooltip: 'Opções do registro',
                  icon: Icon(Icons.more_horiz, size: 20, color: p.muted),
                  padding: EdgeInsets.zero,
                  onSelected: (v) async {
                    if (v == 'edit') return edit!();
                    undoSnack(messenger, said, await remove!());
                  },
                  itemBuilder: (_) => [
                    if (edit != null) const PopupMenuItem(value: 'edit', child: Text('Mudar as datas')),
                    if (remove != null)
                      PopupMenuItem(value: 'delete', child: Text(e is ReadStarted || e is ReadEnded ? 'Apagar esta leitura' : 'Apagar')),
                  ],
                ),
              ),
            ),
        ]),
      );
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _Heading('História', action: 'Registrar sessão', onAction: () => addManualSession(context, widget.book.id)),
      SoftCard(
        padding: const EdgeInsets.fromLTRB(12, 14, 4, 4),
        child: entries.isEmpty
            ? Padding(
                padding: const EdgeInsets.fromLTRB(4, 0, 12, 12),
                child: Text('Nada por enquanto. As sessões, as páginas que você marcar e os empréstimos aparecem aqui.',
                    style: TextStyle(color: p.muted, height: 1.35)),
              )
            : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                if (secs >= 60)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(4, 0, 12, 12),
                    child: Text('${Fmt.duration(secs)} de leitura cronometrada', style: TextStyle(color: p.muted)),
                  ),
                for (var i = 0; i < shown.length; i++) row(shown[i], i == shown.length - 1),
                if (fold)
                  TextButton(
                    onPressed: () => setState(() => _all = !_all),
                    child: Text(_all ? 'Mostrar menos' : 'Mostrar tudo (${entries.length})'),
                  ),
              ]),
      ),
    ]);
  }
}

/// Muda início e fim de uma leitura; "não lembro" vale para os dois.
Future<void> editReadDates(BuildContext context, ReadRow read) async {
  final store = context.read<LibraryStore>();
  final messenger = ScaffoldMessenger.of(context);
  final r = await showModalBottomSheet<(DateTime, DateTime?)>(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    builder: (_) => _DatesSheet(read: read),
  );
  if (r == null) return;
  final undo = await store.undoable(read.bookId, () => store.updateReadDates(read.id, r.$1, r.$2));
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
  late FinishDate _end = FinishDate(widget.read.finishedAt);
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
          final d = await _pick(_start, 'Data de início', last: _closed ? _end.date : null);
          if (d != null) setState(() => _start = d);
        }, _start == null ? null : () => setState(() => _start = null)),
        if (_closed)
          line('Término', _end.date == null ? 'Sem data' : fmt.date(_end.date!), () async {
            final d = await _pick(_end.date, 'Data de término', first: _start == null ? null : dayOf(_start!));
            if (d != null) setState(() => _end = FinishDate(d.add(const Duration(hours: 12))));
          }, _end.date == null ? null : () => setState(() => _end = const FinishDate(null))),
        const SizedBox(height: 6),
        FilledButton(
          onPressed: () {
            // Sem início conhecido, ele repete o fim (ver `startKnown`).
            final start = _start ?? (_end.date ?? kUnknownDate);
            Navigator.pop(context, (start, _closed ? _end.date : null));
          },
          child: const Text('Salvar datas'),
        ),
      ]),
    );
  }
}

// ── sobre o livro ─────────────────────────────────────────────────────────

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
    final tags = s.tagNamesOf(b.id);
    final cols = [for (final id in s.collectionIdsOf(b.id)) for (final c in s.collections) if (c.id == id) c.name];
    final text = b.description?.trim() ?? '';
    final original = b.originalLanguage;
    final facts = <(String, String)>[
      ('Idioma', '${languageLabel(b.languageCode)}${original != null && original != b.languageCode ? ', traduzido do ${languageLabel(original).toLowerCase()}' : ''}'),
      if (translators.isNotEmpty) ('Tradução', translators.join(', ')),
      if (b.publisher != null || b.publishedYear != null)
        ('Editora', [?b.publisher, if (b.publishedYear != null) '${b.publishedYear}'].join(', ')),
      if (b.pageCount != null) ('Páginas', '${b.pageCount}'),
      if (b.format != null) ('Formato', b.format!),
      ('Aquisição', _acq(b, fmt)),
      ('Cadastro', fmt.date(b.createdAt)),
    ];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _Heading('Sobre o livro',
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
          const SizedBox(height: 10),
          Wrap(spacing: 8, runSpacing: 4, children: [
            for (final c in cols) Chip(avatar: const Icon(Icons.collections_bookmark_outlined, size: 16), label: Text(c)),
            for (final t in tags) Chip(label: Text('#$t')),
            ActionChip(
              avatar: const Icon(Icons.add, size: 16),
              label: Text(tags.isEmpty && cols.isEmpty ? 'Tags e coleções' : 'Editar'),
              onPressed: () => showOrganizeBookDialog(context, b.id),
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
