import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/cloth.dart';
import '../../core/prefs.dart';
import '../../core/text.dart';
import '../../core/theme.dart';
import '../../core/undo.dart';
import '../../core/when.dart';
import '../../core/widgets.dart';
import '../../data/app_database.dart';
import '../../data/library_store.dart';
import '../../domain/book_history.dart';
import '../../domain/liking.dart';
import '../../domain/possession.dart';
import '../../domain/snapshot.dart' show isOpen;
import '../notes/note_tile.dart' show quoted;
import '../notes/quote_card_page.dart' show openCommentCard;
import 'book_sections.dart';
import 'comment_box.dart';
import 'history_text.dart';
import 'liking.dart';
import 'possession_chips.dart' show askMedium;
import 'reads.dart' show removeRead;
import 'session_sheet.dart';

/// Na ficha: os últimos registros do diário; o diário inteiro abre numa página.
class DiarySection extends StatelessWidget {
  final BookRow book;
  const DiarySection({super.key, required this.book});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<LibraryStore>().snap;
    final p = context.pal;
    final entries = bookHistory(s, book.id);
    final secs = s.sessionsOf(book.id).fold<int>(0, (a, x) => a + x.seconds);
    // Não esconde só um ou dois registros atrás de um botão.
    final shown = entries.length > 6 ? entries.take(4).toList() : entries;
    final written = entries.where((e) => e.written).length;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      BookHeading('Diário de leitura', action: 'Registrar sessão', onAction: () => addManualSession(context, book.id)),
      SoftCard(
        padding: const EdgeInsets.fromLTRB(12, 14, 4, 4),
        child: entries.isEmpty
            ? Padding(
                padding: const EdgeInsets.fromLTRB(4, 0, 12, 12),
                child: Text('Nada por enquanto. Cada vez que você registrar até onde leu, a data, o progresso e o seu comentário ficam guardados aqui.',
                    style: TextStyle(color: p.muted, height: 1.35)),
              )
            : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                if (likingCurves(s, book).isNotEmpty) Padding(padding: const EdgeInsets.fromLTRB(4, 0, 12, 18), child: LikingChart(book)),
                if (secs >= 60)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(4, 0, 12, 12),
                    child: Text('${Fmt.duration(secs)} de leitura cronometrada', style: TextStyle(color: p.muted)),
                  ),
                for (final (i, e) in shown.indexed) DiaryEntry(e, last: i == shown.length - 1, maxLines: 6),
                if (shown.length < entries.length || written > 0)
                  TextButton(
                    onPressed: () => openDiary(context, book.id),
                    child: Text('Abrir o diário (${plural(entries.length, 'registro', 'registros')}${written == 0 ? '' : ', ${plural(written, 'comentário', 'comentários')}'})'),
                  ),
              ]),
      ),
    ]);
  }
}

/// [readId]: aberto só numa das leituras.
Future<void> openDiary(BuildContext context, int bookId, {int? readId}) =>
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => DiaryPage(bookId: bookId, readId: readId)));

/// A história da leitura de um livro, do primeiro dia ao último.
class DiaryPage extends StatefulWidget {
  final int bookId;
  final int? readId;
  const DiaryPage({super.key, required this.bookId, this.readId});
  @override
  State<DiaryPage> createState() => _DiaryPageState();
}

class _DiaryPageState extends State<DiaryPage> {
  bool _written = false;
  late int? _read = widget.readId;

  @override
  Widget build(BuildContext context) {
    final s = context.watch<LibraryStore>().snap;
    final p = context.pal;
    final b = s.book(widget.bookId);
    final reads = b == null ? const <ReadRow>[] : s.readsOf(b.id);
    final one = reads.length > 1 && reads.any((r) => r.id == _read) ? _read : null;
    final all = b == null ? const <HistoryEntry>[] : [for (final d in bookDiary(s, b.id, readId: one)) ...d.entries];
    final written = all.where((e) => e.written).length;
    final only = _written && written > 0;
    final days = b == null ? const <({DateTime? day, List<HistoryEntry> entries})>[] : bookDiary(s, b.id, onlyComments: only, readId: one);
    return Scaffold(
      appBar: ClothBar(title: const Text('Diário de leitura')),
      body: b == null || (all.isEmpty && one == null)
          ? const EmptyState(icon: Icons.auto_stories_outlined, text: 'Nenhum registro de leitura neste livro.')
          : ListView.builder(
              padding: EdgeInsets.fromLTRB(16, 16, 12, bottomGap(context)),
              itemCount: days.length + 1,
              itemBuilder: (context, i) {
                if (i == 0) {
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [
                        CoverImage(b, width: 52, radius: 5),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(b.title,
                                maxLines: 3,
                                overflow: TextOverflow.ellipsis,
                                style: context.display(TextStyle(fontSize: 20, height: 1.2, fontWeight: FontWeight.w600, color: p.text))),
                            if (s.authorsOf(b).isNotEmpty) Text(s.authorsOf(b).join(', '), style: TextStyle(color: p.muted)),
                          ]),
                        ),
                      ]),
                      if (likingCurves(s, b).isNotEmpty) Padding(padding: const EdgeInsets.only(top: 18, right: 4), child: LikingChart(b, readId: one)),
                      if (reads.length > 1)
                        Padding(
                          padding: const EdgeInsets.only(top: 14),
                          child: Wrap(spacing: 8, children: [
                            ChoiceChip(label: const Text('Todas as leituras'), showCheckmark: false, selected: one == null, onSelected: (_) => setState(() => _read = null)),
                            for (final (i, r) in reads.indexed)
                              ChoiceChip(label: Text(nthRead(i + 1)), showCheckmark: false, selected: one == r.id, onSelected: (_) => setState(() => _read = r.id)),
                          ]),
                        ),
                      if (written > 0 && written < all.length)
                        Padding(
                          padding: const EdgeInsets.only(top: 14),
                          child: Wrap(spacing: 8, children: [
                            ChoiceChip(label: CountLabel('Tudo', all.length, one: 'registro', many: 'registros'), showCheckmark: false, selected: !only, onSelected: (_) => setState(() => _written = false)),
                            ChoiceChip(label: CountLabel('Comentários', written, one: 'registro', many: 'registros'), showCheckmark: false, selected: only, onSelected: (_) => setState(() => _written = true)),
                          ]),
                        ),
                    ]),
                  );
                }
                final d = days[i - 1];
                return Padding(
                  padding: const EdgeInsets.only(top: 14),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Text(
                        d.day == null ? 'Sem o dia' : fullDate(d.day!),
                        style: context.display(TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: p.text)),
                      ),
                    ),
                    for (final (k, e) in d.entries.indexed) DiaryEntry(e, last: k == d.entries.length - 1, dated: false),
                  ]),
                );
              },
            ),
    );
  }
}

/// O que se escreveu, com um fio ao lado: a voz de quem leu, separada do registro. O
/// trecho do livro vem antes, entre aspas.
class DiaryComment extends StatelessWidget {
  final String? text, quote;
  final int? maxLines;
  const DiaryComment(this.text, {super.key, this.quote, this.maxLines});
  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Container(
      margin: const EdgeInsets.only(top: 7),
      padding: const EdgeInsets.only(left: 11),
      decoration: BoxDecoration(border: Border(left: BorderSide(color: p.mark, width: 2))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (quote case final q?)
          Text(quoted(q),
              maxLines: maxLines,
              overflow: maxLines == null ? null : TextOverflow.ellipsis,
              style: context.display(TextStyle(fontSize: 16, height: 1.42, fontStyle: FontStyle.italic, color: p.text))),
        if (quote != null && text != null) const SizedBox(height: 5),
        if (text case final t?)
          Text(t,
              maxLines: maxLines,
              overflow: maxLines == null ? null : TextOverflow.ellipsis,
              style: quote == null ? context.display(TextStyle(fontSize: 16, height: 1.42, color: p.text)) : TextStyle(fontSize: 15, height: 1.42, color: p.text)),
      ]),
    );
  }
}

/// Um registro do diário: o que aconteceu, quando e o que se escreveu.
class DiaryEntry extends StatelessWidget {
  final HistoryEntry entry;

  /// O último da coluna: o fio termina aqui.
  final bool last;

  /// Com a data; na página do diário ela já está no título do dia.
  final bool dated;
  final int? maxLines;
  const DiaryEntry(this.entry, {super.key, required this.last, this.dated = true, this.maxLines});

  @override
  Widget build(BuildContext context) {
    final store = context.read<LibraryStore>();
    final p = context.pal;
    final fmt = Fmt.of(store);
    final messenger = ScaffoldMessenger.of(context);
    final e = entry;
    final (:icon, :text, :detail) = historyText(e);
    Future<Undo> Function()? remove;
    Future<Undo> Function(({String? comment, String? quote}))? write;
    Future<Undo> Function(int?)? rate;
    const said = 'Registro apagado.';
    final ReadRow? whole = switch (e) { ReadStarted(:final read) || ReadEnded(:final read) => read, _ => null };
    final about = whole == null ? null : store.snap.book(whole.bookId);
    // De qual leitura, se o livro teve mais de uma.
    final bookId = switch (e) { SessionDone(:final session) => session.bookId, PageMarked(:final mark) => mark.bookId, _ => null };
    final number = bookId == null ? null : readNumber(store.snap, bookId, e.readId);
    VoidCallback? edit;
    switch (e) {
      case ReadStarted(:final read) || ReadEnded(:final read):
        edit = () => editReadDates(context, read);
      case SessionDone(:final session):
        remove = () => store.deleteSession(session);
        write = (w) => store.setSessionComment(session, w.comment, quote: w.quote);
        rate = (m) => store.setSessionMood(session, m);
      case PageMarked(:final mark):
        remove = () => store.deleteMark(mark);
        write = (w) => store.setMarkComment(mark, w.comment, quote: w.quote);
        rate = (m) => store.setMarkMood(mark, m);
      case LentOut() || LoanBack():
    }
    final strong = e is ReadEnded || e is ReadStarted;
    final onlyYear = switch (e) { ReadEnded(:final read) => read.yearOnly && e.at != null, PageMarked(:final yearOnly) => yearOnly, _ => false };
    final when = [
      if (dated)
        if (e.at == null) 'Sem data' else if (onlyYear) 'Em ${e.at!.year}' else '${fmt.date(e.at!)}${e is SessionDone ? ', às ${fmt.time(e.at!)}' : ''}',
      if (!dated)
        if (onlyYear) 'Em ${e.at!.year}' else if (e is SessionDone) 'Às ${fmt.time(e.at!)}',
      ?detail,
      if (number != null) nthRead(number),
      // Onde foi, se a pessoa disse; uma vez só por leitura.
      if (whole?.medium case final m? when whole != null && about != null && kMediums.containsKey(m) && (e is ReadEnded || isOpen(whole)))
        '${isOpen(whole) ? 'Lendo' : 'Lido'} ${mediumInline(about, m)}',
    ].join('. ');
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
              decoration: BoxDecoration(color: strong ? p.mark : p.sunken, shape: BoxShape.circle),
              child: Icon(icon, size: 15, color: strong ? (p.dark ? p.card : Colors.white) : p.muted),
            ),
          ]),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(bottom: 14, top: 3),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              if (e.liking case final l?)
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Flexible(child: Text(text, style: TextStyle(color: p.text, fontWeight: FontWeight.w500))),
                  const SizedBox(width: 7),
                  Tooltip(
                    message: l.label,
                    child: LikingFace(l, size: 19, spoken: true),
                  ),
                ])
              else
                Text(text, style: TextStyle(color: p.text, fontWeight: strong ? FontWeight.w700 : FontWeight.w500)),
              if (when.isNotEmpty) Text(when, style: TextStyle(color: p.muted, fontSize: 13)),
              if (e.written) DiaryComment(e.comment, quote: e.quote, maxLines: maxLines),
            ]),
          ),
        ),
        if (remove != null || whole != null)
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
                  if (v == 'where') return askMedium(context, about!, whole!);
                  if (whole != null) return removeRead(context, whole);
                  if (v == 'write') {
                    final w = await askComment(context, comment: e.comment, quote: e.quote);
                    if (w == null || w == (comment: e.comment, quote: e.quote)) return;
                    return undoSnack(messenger, w == (comment: null, quote: null) ? 'Comentário tirado.' : 'Comentário guardado.', await write!(w));
                  }
                  if (v == 'image') return openCommentCard(context, bookId!, comment: e.comment, quote: e.quote, page: pageOf(e));
                  if (v == 'rate') {
                    final m = await askLiking(context, e.liking?.level);
                    if (m == null || m.$1 == e.liking?.level) return;
                    return undoSnack(messenger, m.$1 == null ? 'Gostômetro tirado.' : 'Gostômetro guardado.', await rate!(m.$1));
                  }
                  undoSnack(messenger, said, await remove!());
                },
                itemBuilder: (_) => [
                  if (write != null) PopupMenuItem(value: 'write', child: Text(e.written ? 'Editar comentário' : 'Adicionar comentário')),
                  if (e.written) const PopupMenuItem(value: 'image', child: Text('Compartilhar em imagem')),
                  if (rate != null) PopupMenuItem(value: 'rate', child: Text(e.liking == null ? 'Marcar no Gostômetro' : 'Mudar o Gostômetro')),
                  if (whole != null && about != null) PopupMenuItem(value: 'where', child: Text(isOpen(whole) ? 'Onde está lendo' : 'Onde você leu')),
                  if (edit != null) const PopupMenuItem(value: 'edit', child: Text('Mudar as datas')),
                  if (remove != null || whole != null)
                    PopupMenuItem(
                        value: 'delete',
                        child: Text(whole != null
                            ? 'Apagar esta leitura'
                            : !e.written
                            ? 'Apagar'
                            : 'Apagar registro e comentário')),
                ],
              ),
            ),
          ),
      ]),
    );
  }
}

/// A página em que o registro foi feito, se foi em páginas.
int? pageOf(HistoryEntry e) => switch (e) {
      SessionDone(:final session) when session.percent == null && session.endPage > 0 => session.endPage,
      PageMarked(:final mark) when mark.percent == null && mark.toPage > 0 => mark.toPage,
      _ => null,
    };
