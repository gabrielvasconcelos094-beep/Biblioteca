import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:isbn_core/isbn_core.dart';
import 'package:provider/provider.dart';

import '../../core/cloth.dart';
import '../../core/book_tint.dart';
import '../../core/heart.dart';
import '../../core/languages.dart';
import '../../core/prefs.dart';
import '../../core/text.dart';
import '../../core/theme.dart';
import '../settings/files.dart' show shareText;
import '../../core/undo.dart';
import '../../core/when.dart';
import '../../core/widgets.dart';
import '../../data/app_database.dart';
import '../../data/library_store.dart';
import '../../domain/book_history.dart' show nthRead, readNumber;
import '../../domain/days.dart';
import '../../domain/found_data.dart';
import '../../domain/reading_pace.dart';
import '../../domain/reading_plan.dart';
import '../../domain/favorites.dart';
import '../../domain/possession.dart';
import '../../domain/snapshot.dart';
import '../stats/ratings_page.dart' show RereadChoice;
import '../rewind/favorites_page.dart';
import '../../domain/goals.dart' show goalKey, parseIdList, plannedYears;
import '../add_book/add_book_sheet.dart';
import '../goals/plan_widgets.dart';
import '../timer/reading_timer_page.dart';
import 'book_edit_page.dart';
import 'book_list_page.dart';
import 'book_sections.dart';
import 'complete_sheet.dart';
import 'cover_picker.dart';
import 'diary.dart';
import 'finish_date.dart';
import 'finish_sheet.dart';
import 'loan_sheet.dart';
import 'pace_sheet.dart';
import 'page_sheet.dart';
import 'reads.dart';
import 'possession_chips.dart';
import 'reading_card_page.dart';
import '../notes/note_edit_page.dart';
import 'skoob_section.dart';

/// Ficha do livro. O topo tem a cor da capa; logo abaixo, o que se faz com ele
/// agora (conforme a situação), e depois lugar, notas, história e dados.
class BookDetailPage extends StatefulWidget {
  final int bookId;

  /// A capa que se tocou para chegar aqui (ver [CoverFlight]).
  final Object? flight;
  const BookDetailPage({super.key, required this.bookId, this.flight});
  @override
  State<BookDetailPage> createState() => _BookDetailPageState();
}

class _BookDetailPageState extends State<BookDetailPage> {
  final _scroll = ScrollController();
  final _titleKey = GlobalKey();

  /// O título já rolou para fora: a barra de cima passa a mostrá-lo.
  final _solid = ValueNotifier(false);

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      final box = _titleKey.currentContext?.findRenderObject() as RenderBox?;
      if (box == null || !box.hasSize) return;
      final bottom = box.localToGlobal(Offset(0, box.size.height)).dy;
      _solid.value = bottom < MediaQuery.paddingOf(context).top + kToolbarHeight;
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    _solid.dispose();
    super.dispose();
  }

  Future<void> _delete(BookRow b) async {
    final store = context.read<LibraryStore>();
    final s = store.snap;
    final kept = s.readsOf(b.id).length + s.sessionsOf(b.id).length + s.marksOf(b.id).length + s.notesOf(b.id).length;
    if (kept > 0) {
      final ok = await confirmDialog(
        context,
        'Excluir ${b.title}?',
        'As leituras, o diário e as notas do livro vão junto. Logo depois ainda dá para desfazer.',
        ok: 'Excluir livro',
      );
      if (!ok || !mounted) return;
    }
    final messenger = ScaffoldMessenger.of(context);
    final nav = Navigator.of(context);
    final undo = await store.deleteBook(b.id);
    nav.pop();
    undoSnack(messenger, 'Livro excluído.', undo);
  }

  Future<void> _menu(String v, BookRow b) async {
    switch (v) {
      case 'edit':
        await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => BookEditPage(bookId: b.id)));
      case 'complete':
        await completeBook(context, b);
      case 'cover':
        await changeBookCover(context, b);
      case 'copy':
        final parsed = parseManual(b.isbn13 ?? '');
        // Sem ISBN, não há o que perguntar às fontes: a ficha abre pronta para escrever.
        if (parsed is! IsbnAccepted) {
          await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => BookEditPage(copyOf: b)));
          return;
        }
        final out = await showAddBookSheet(context, parsed.isbn, copyOf: b);
        if (out != null && out.added && out.next == AfterAdd.open && mounted) {
          await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => BookDetailPage(bookId: out.bookId)));
        }
      case 'lend':
        await lendBook(context, b.id);
      case 'delete':
        await _delete(b);
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<LibraryStore>();
    final s = store.snap;
    final b = s.book(widget.bookId);
    if (b == null) {
      return Scaffold(
        appBar: ClothBar(),
        body: const EmptyState(icon: Icons.book_outlined, text: 'Este livro não está mais na biblioteca.'),
      );
    }
    final p = context.pal;
    final ink = bookInk(b, p);
    final top = MediaQuery.paddingOf(context).top;
    final status = s.statusOf(b);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        body: Stack(
          children: [
            SingleChildScrollView(
              controller: _scroll,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _Header(book: b, ink: ink, titleKey: _titleKey, flight: widget.flight),
                  Transform.translate(
                    offset: const Offset(0, -40),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (onlyIsbn(b)) ...[_OnlyIsbn(book: b), const SizedBox(height: 14)],
                          _NowPanel(book: b, status: status),
                          const SizedBox(height: 14),
                          PlaceSection(book: b),
                          _PlanMembership(book: b, status: status),
                          ReadsSection(book: b),
                          DiarySection(book: b),
                          SkoobSection(book: b),
                          NotesSection(book: b),
                          ClassesSection(book: b),
                          AboutSection(book: b),
                          CopiesSection(book: b),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              top: 0,
              child: ValueListenableBuilder<bool>(
                valueListenable: _solid,
                builder: (_, solid, _) => AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  padding: EdgeInsets.only(top: top),
                  color: solid ? ink : ink.withValues(alpha: 0),
                  child: SizedBox(
                    height: kToolbarHeight,
                    child: Row(
                      children: [
                        const BackButton(color: Colors.white),
                        Expanded(
                          child: AnimatedOpacity(
                            duration: const Duration(milliseconds: 160),
                            opacity: solid ? 1 : 0,
                            child: ExcludeSemantics(
                              child: Text(
                                b.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: context.display(const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w600)),
                              ),
                            ),
                          ),
                        ),
                        HeartButton(b.id, color: Colors.white),
                        IconButton(
                          tooltip: 'Compartilhar',
                          icon: const Icon(Icons.share_outlined, color: Colors.white),
                          onPressed: () => _share(context, s, b),
                        ),
                        PopupMenuButton<String>(
                          iconColor: Colors.white,
                          tooltip: 'Mais opções',
                          onSelected: (v) => _menu(v, b),
                          itemBuilder: (_) => [
                            const PopupMenuItem(value: 'edit', child: Text('Editar dados')),
                            const PopupMenuItem(value: 'complete', child: Text('Buscar dados nas fontes')),
                            PopupMenuItem(value: 'cover', child: Text(b.coverFile == null ? 'Adicionar capa' : 'Trocar capa')),
                            if (!onlyIsbn(b)) const PopupMenuItem(value: 'copy', child: Text('Cadastrar outro exemplar')),
                            if (b.acquisition != 'none' && s.openLoan(b.id) == null)
                              const PopupMenuItem(value: 'lend', child: Text('Emprestar para alguém')),
                            const PopupMenuItem(value: 'delete', child: Text('Excluir livro')),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Com uma leitura terminada há o que mostrar: a imagem dela ou só as palavras.
  static Future<void> _share(BuildContext context, Snapshot s, BookRow b) async {
    if (!s.readsOf(b.id).any((r) => r.status == 'done')) {
      await shareText(_shareText(s, b));
      return;
    }
    final how = await showSheet<String>(
      context: context,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(
            leading: const Icon(Icons.image_outlined),
            title: const Text('Imagem da leitura'),
            subtitle: const Text('Com a capa, as datas, as estrelas e o Gostômetro'),
            onTap: () => Navigator.pop(ctx, 'image'),
          ),
          ListTile(leading: const Icon(Icons.notes), title: const Text('Só o texto'), onTap: () => Navigator.pop(ctx, 'text')),
        ]),
      ),
    );
    if (how == 'text') await shareText(_shareText(s, b));
    if (how == 'image' && context.mounted) await openReadingCard(context, b.id);
  }

  static String _shareText(Snapshot s, BookRow b) {
    final a = s.authorsOf(b);
    final stars = b.rating == null
        ? ''
        : '\nMinha nota: ${b.rating!.toStringAsFixed(b.rating! % 1 == 0 ? 0 : 1).replaceAll('.', ',')} de 5';
    return '${b.title}${a.isEmpty ? '' : ', de ${a.join(' e ')}'}$stars';
  }
}

class _Header extends StatelessWidget {
  final BookRow book;
  final Color ink;
  final Key titleKey;
  final Object? flight;
  const _Header({required this.book, required this.ink, required this.titleKey, this.flight});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<LibraryStore>();
    final s = store.snap;
    final b = book;
    final authors = s.authorsOf(b);
    final status = s.statusOf(b);
    final rated = b.rating != null || status == BookStatus.done || status == BookStatus.reading || status == BookStatus.gaveUp;
    final facts = [
      if (b.pageCount case final n?) plural(n, 'página', 'páginas'),
      if (b.languageCode != null) languageLabel(b.languageCode).toLowerCase(),
    ].join(', em ');
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color.lerp(ink, Colors.white, .07)!, ink, Color.lerp(ink, Colors.black, .18)!],
        ),
      ),
      child: CustomPaint(painter: ClothPainter(context.pal.weave, context.pal.clothInk(ink)), child: Padding(
        padding: EdgeInsets.fromLTRB(20, MediaQuery.paddingOf(context).top + kToolbarHeight + 2, 20, 74),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Semantics(
              button: true,
              excludeSemantics: true,
              onTap: () => changeBookCover(context, b),
              label: b.coverFile == null ? 'Adicionar capa' : 'Trocar capa',
              child: GestureDetector(
                onTap: () => changeBookCover(context, b),
                child: Stack(
                  children: [
                    CoverFlight(
                      tag: flight,
                      child: DecoratedBox(
                        decoration: const BoxDecoration(
                          boxShadow: [BoxShadow(color: Colors.black45, blurRadius: 18, offset: Offset(0, 8))],
                        ),
                        child: CoverImage(b, width: 118, radius: 8),
                      ),
                    ),
                    if (b.coverFile == null)
                      Positioned(
                        right: 6,
                        bottom: 6,
                        child: Container(
                          width: 28,
                          height: 28,
                          decoration: BoxDecoration(color: Colors.black.withValues(alpha: .55), shape: BoxShape.circle),
                          child: const Icon(Icons.add_a_photo_outlined, size: 15, color: Colors.white),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 18),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    b.title,
                    key: titleKey,
                    maxLines: 5,
                    overflow: TextOverflow.ellipsis,
                    style: context.display(const TextStyle(color: Colors.white, fontSize: 24, height: 1.16, fontWeight: FontWeight.w600)),
                  ),
                  if (b.subtitle != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 3),
                      child: Text(
                        b.subtitle!,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: Colors.white70),
                      ),
                    ),
                  for (final a in authors)
                    _Link(
                      Fmt.author(a, store.authorLastFirst),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => BookListPage(
                            filter: BookFilter(author: a),
                            title: a,
                          ),
                        ),
                      ),
                    ),
                  if (b.seriesName != null)
                    _Link(
                      '${b.seriesName}${b.seriesIndex == null ? '' : ', volume ${_num(b.seriesIndex!)}'}',
                      faint: true,
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => BookListPage(
                            filter: BookFilter(series: b.seriesName),
                            title: b.seriesName!,
                          ),
                        ),
                      ),
                    ),
                  const SizedBox(height: 8),
                  if (rated) StarRating(value: b.rating, size: 30, onDark: true, onChanged: (v) => store.setRating(b.id, v)),
                  if (_ratedIn(s, b) case final x?)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(x, style: const TextStyle(color: Colors.white70, fontSize: 13)),
                    ),
                  if (facts.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(facts, style: const TextStyle(color: Colors.white70, fontSize: 13.5)),
                    ),
                ],
              ),
            ),
          ],
        ),
      )),
    );
  }
}

/// De que leitura é a nota que se vê, quando não é da última: "Nota de 2022".
String? _ratedIn(Snapshot s, BookRow b) {
  final reads = s.readsOf(b.id);
  final from = reads.where((r) => r.rating != null).lastOrNull;
  if (from == null || from == reads.last) return null;
  final at = from.finishedAt;
  return at == null ? 'Nota da ${nthRead(reads.indexOf(from) + 1)}' : 'Nota de ${at.year}';
}

String _num(double v) => v % 1 == 0 ? '${v.toInt()}' : v.toStringAsFixed(1).replaceAll('.', ',');

/// Livro que entrou só com o ISBN: completar a ficha vem antes de tudo.
class _OnlyIsbn extends StatelessWidget {
  final BookRow book;
  const _OnlyIsbn({required this.book});
  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return SoftCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Só o ISBN é conhecido', style: context.display(TextStyle(fontSize: 19, fontWeight: FontWeight.w600, color: p.text))),
        const SizedBox(height: 4),
        Text('Título, autor e capa entram sozinhos quando uma fonte responder.', style: TextStyle(color: p.muted, height: 1.35)),
        const SizedBox(height: 12),
        Wrap(spacing: 8, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
          FilledButton(onPressed: () => completeBook(context, book), child: const Text('Buscar agora')),
          TextButton(
            onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => BookEditPage(bookId: book.id))),
            child: const Text('Preencher à mão'),
          ),
        ]),
      ]),
    );
  }
}

/// Autor ou série no cabeçalho: leva à lista correspondente.
class _Link extends StatelessWidget {
  final String text;
  final bool faint;
  final VoidCallback onTap;
  const _Link(this.text, {required this.onTap, this.faint = false});
  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Text(
        text,
        style: TextStyle(
          color: faint ? Colors.white70 : Colors.white,
          fontSize: faint ? 13.5 : 15.5,
          decoration: TextDecoration.underline,
          decorationColor: Colors.white30,
        ),
      ),
    ),
  );
}

/// O que fazer com o livro agora, conforme a situação dele.
class _NowPanel extends StatelessWidget {
  final BookRow book;
  final BookStatus status;
  const _NowPanel({required this.book, required this.status});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<LibraryStore>();
    final s = store.snap;
    final p = context.pal;
    final fmt = Fmt.of(store);
    final now = DateTime.now();
    final id = book.id;

    Future<void> set(BookStatus target, String said) async {
      final messenger = ScaffoldMessenger.of(context);
      final undo = await store.undoable(id, () => store.setStatus(id, target));
      undoSnack(messenger, said, undo);
    }

    void readNow() => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => ReadingTimerPage(bookId: id, autostart: true)));

    Widget title(String t) => Text(
      t,
      style: context.display(TextStyle(fontSize: 20, fontWeight: FontWeight.w600, color: p.text, height: 1.2)),
    );
    Widget line(String t) => Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Text(t, style: TextStyle(color: p.muted, height: 1.35)),
    );
    Widget main(IconData icon, String label, VoidCallback go) =>
        FilledButton.icon(onPressed: go, icon: Icon(icon, size: 19), label: Text(label));
    Widget second(String label, VoidCallback go) => OutlinedButton(onPressed: go, child: Text(label));
    Widget small(String label, VoidCallback go) => TextButton(onPressed: go, child: Text(label));
    Widget actions(List<Widget> big, [List<Widget> little = const []]) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 14),
        Wrap(spacing: 10, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: big),
        if (little.isNotEmpty) Wrap(spacing: 2, children: little),
      ],
    );

    final paces = Paces(s), speed = paces.of(book);
    final r = s.latestRead(id);
    final page = s.currentPage(book);
    final total = book.pageCount;
    final percent = s.percentOf(book);

    final List<Widget> body;
    switch (status) {
      case BookStatus.reading:
      case BookStatus.paused:
        final paused = status == BookStatus.paused;
        final left = total == null ? null : total - page;
        final end = paused ? null : finishForecast(s, book, now);
        final since = r != null && startKnown(r) ? daysBetween(r.startedAt, now) + 1 : null;
        final again = r == null ? null : readNumber(s, id, r.id);
        body = [
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(child: title(s.placeOf(book))),
              if (total != null && percent == null)
                Text(
                  '${(s.progress(book) * 100).round()}%',
                  style: TextStyle(color: p.muted, fontSize: 16, fontWeight: FontWeight.w600),
                ),
            ],
          ),
          if (s.knowsProgress(book))
            Padding(
              padding: const EdgeInsets.only(top: 10, bottom: 4),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(5),
                child: LinearProgressIndicator(
                  value: s.progress(book),
                  minHeight: 9,
                  backgroundColor: p.muted.withValues(alpha: .2),
                  color: p.mark,
                ),
              ),
            ),
          if (again != null) line('${nthRead(again)} deste livro.'),
          if (percent != null && total != null) line('Perto da página $page de $total.'),
          if (paces.left(book) case final secs? when secs > 0 && store.showRemainingTime)
            line(
              '${left == null ? 'Falta' : '${remaining(left, 'página', 'páginas')},'} ${Fmt.about(secs)}${switch (speed.basis) {
                SpeedBasis.book => ' no seu ritmo neste livro',
                SpeedBasis.language => ' no seu ritmo em ${languageLabel(book.languageCode).toLowerCase()}',
                SpeedBasis.overall || SpeedBasis.stated => ' no seu ritmo',
                SpeedBasis.setting => ' a ${Fmt.perPage(speed.secondsPerPage)} por página',
              }}.',
            ),
          if (paused)
            line('Leitura em pausa${switch (since) {
              null => '',
              1 => ', começada hoje',
              2 => ', começada ontem',
              final n => ', começada há ${n - 1} dias',
            }}.')
          else if (end != null)
            line('Lendo como nos últimos dias, termina por volta de ${_day(end, now)}.')
          else if (since != null)
            line(since == 1 ? 'Você começou hoje.' : 'Dia $since de leitura.'),
          actions(
            [
              if (paused)
                main(Icons.play_arrow, 'Retomar', () => set(BookStatus.reading, 'Leitura retomada.'))
              else
                main(Icons.bookmark_outline, 'Atualizar progresso', () => showPageSheet(context, id)),
              if (paused)
                second('Atualizar progresso', () => showPageSheet(context, id))
              else
                second('Meu ritmo', () => showPaceSheet(context, bookId: id)),
            ],
            [
              if (paused) small('Meu ritmo', () => showPaceSheet(context, bookId: id)) else small('Cronômetro', readNow),
              if (!paused) small('Pausar', () => set(BookStatus.paused, 'Leitura em pausa.')),
              small('Terminei', () => finishBook(context, id)),
              if (r != null) small(startKnown(r) ? 'Mudar o início' : 'Informar o início', () => editReadDates(context, r)),
              small('Desistir', () => set(BookStatus.gaveUp, percent != null ? 'Leitura abandonada em $percent%.' : 'Leitura abandonada na página $page.')),
            ],
          ),
        ];
      case BookStatus.notStarted:
      case BookStatus.wishlist:
        final wanted = status == BookStatus.wishlist;
        final lists = plannedYears(s.settings, id);
        body = [
          title(wanted ? 'Quero ler' : atHand(book) ? 'Por começar' : 'Ainda não começou'),
          if (!atHand(book)) line(wanted ? 'Você ainda não tem este livro.' : 'Você não tem este livro.'),
          if (lists.isNotEmpty) line('Está na lista de leitura de ${lists.join(' e de ')}.'),
          if (paces.whole(book) case final secs?)
            line(
              '${total == null ? 'Leva' : '${thousands(total)} páginas,'} ${Fmt.about(secs)} de leitura${speed.basis == SpeedBasis.language ? ' no seu ritmo em ${languageLabel(book.languageCode).toLowerCase()}' : ''}.',
            ),
          actions(
            [
              main(Icons.play_arrow, 'Começar a ler', () => set(BookStatus.reading, 'Boa leitura!')),
              second('Já li', () => markAsRead(context, id)),
            ],
            [
              small('Meu ritmo', () => showPaceSheet(context, bookId: id)),
              if (book.wishlist)
                small('Tirar de “Quero ler”', () => set(BookStatus.notStarted, lists.isEmpty ? 'Saiu de “Quero ler”.' : 'Marca tirada. O livro segue em “Quero ler” por estar numa meta.'))
              else if (!wanted)
                small('Quero ler', () => set(BookStatus.wishlist, 'Está em “Quero ler”.')),
            ],
          ),
        ];
      case BookStatus.done:
        final days = r == null || r.finishedAt == null || r.yearOnly || !startKnown(r) ? 0 : daysBetween(r.startedAt, r.finishedAt!) + 1;
        final secs = s.sessionsOf(id).where((x) => x.readId == r?.id).fold<int>(0, (a, x) => a + x.seconds);
        final n = s.readsOf(id).where((x) => x.status == 'done').length;
        final notes = s.notesOf(id);
        final reviews = notes.where((x) => x.kind == 'review').toList()..sort((a, b) => a.createdAt.compareTo(b.createdAt));
        final summary = reviews.lastOrNull ?? notes.where((x) => x.kind == 'summary').firstOrNull;
        body = [
          title(r?.finishedAt == null ? 'Você já leu este livro' : 'Terminado em ${fmt.finished(r!.finishedAt!, yearOnly: r.yearOnly)}'),
          line(
            [
              if (n > 1) 'Lido $n vezes.',
              if (days == 1)
                'Em um dia só.'
              else if (days > 1)
                'Em $days dias${secs >= 60 ? ', com ${Fmt.duration(secs)} no cronômetro' : ''}.',
              if (r?.finishedAt == null) r != null && startKnown(r) ? 'Começou em ${fmt.date(r.startedAt)}, sem data de término.' : 'Sem data de término registrada.',
            ].join(' '),
          ),
          if (summary != null)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Text(summary.body, style: context.display(TextStyle(fontSize: 16, height: 1.45, color: p.text))),
            ),
          Padding(padding: const EdgeInsets.only(top: 10), child: RereadChoice(id)),
          actions(
            [main(Icons.replay, 'Ler de novo', () => readAgain(context, id)), second('Imagem da leitura', () => openReadingCard(context, id))],
            [
              if (reviews.isEmpty)
                small('Escrever resenha', () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => NoteEditPage(bookId: id, kind: 'review')))),
              small(r?.finishedAt == null ? 'Informar as datas' : 'Mudar as datas', () => editReadDates(context, r!)),
              // Com mais de uma, cada leitura se apaga na lista delas.
              if (s.readsOf(id).length == 1) small('Não li', () => removeRead(context, r!)),
            ],
          ),
        ];
      case BookStatus.gaveUp:
        body = [
          title(percent != null ? 'Abandonado em $percent%' : page > 0 ? 'Abandonado na página $page' : 'Leitura abandonada'),
          if (r?.finishedAt != null) line('Em ${fmt.finished(r!.finishedAt!, yearOnly: r.yearOnly)}.'),
          actions([
            main(Icons.play_arrow, 'Dar outra chance', () async {
              final messenger = ScaffoldMessenger.of(context);
              final undo = await store.undoable(id, () => store.resumeRead(r!.id));
              undoSnack(messenger, 'De volta à leitura${percent != null ? ', de $percent%' : page > 0 ? ', da página $page' : ''}.', undo);
            }),
            second('Recomeçar do início', () => readAgain(context, id)),
          ]),
        ];
    }
    return SoftCard(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 10),
      radius: 22,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        ...body,
        // Depois dos botões, que ficam onde sempre estiveram.
        if (r != null && status != BookStatus.notStarted && status != BookStatus.wishlist) MediumLine(book, r),
      ]),
    );
  }

  static String _day(DateTime d, DateTime now) {
    const m = ['janeiro', 'fevereiro', 'março', 'abril', 'maio', 'junho', 'julho', 'agosto', 'setembro', 'outubro', 'novembro', 'dezembro'];
    final gap = daysBetween(now, d);
    if (gap <= 1) return 'amanhã';
    return '${d.day} de ${m[d.month - 1]}${d.year == now.year || gap < 90 ? '' : ' de ${d.year}'}';
  }
}

/// "Na meta de AAAA" e "Favorito de AAAA": entra ou sai da lista do plano (ano corrente e próximo).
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
      if (g == null) {
        // Guardado para uma meta que ainda não foi feita: dá para ver e desistir.
        if (!parseIdList(store.setting(goalKey('list', y))).contains(book.id)) continue;
        rows.add(SwitchListTile(
          dense: true,
          secondary: Icon(Icons.route, color: p.accent),
          title: Text('Guardado para a meta de $y', style: const TextStyle(fontWeight: FontWeight.w600)),
          subtitle: const Text('Já entra escolhido quando você criar a meta'),
          value: true,
          onChanged: (_) => togglePlanBook(context, y, book.id),
        ));
        continue;
      }
      final inList = g.bookIds.contains(book.id);
      if (!inList && (status == BookStatus.done || status == BookStatus.gaveUp) && y == now.year) continue;
      String sub;
      if (inList) {
        final plan = buildPlan(store.snap, g, now);
        final e = plan.entries.where((x) => x.book.id == book.id).firstOrNull;
        final pos = g.bookIds.indexOf(book.id) + 1;
        sub = e == null
            ? '$posº da lista'
            : e.state == EntryState.done
            ? (g.free ? 'Na lista, já lido' : '$posº da lista, já lido')
            : e.state == EntryState.gaveUp
            ? 'Abandonado; a vaga dele voltou a abrir'
            : y == now.year && status == BookStatus.done && store.snap.latestRead(book.id)?.finishedAt == null
            ? 'Já lido, mas sem data: informe o término para contar'
            : g.free
            ? 'Na lista, para ler quando quiser'
            : '$posº da lista, para terminar até ${dayMonth(e.until ?? e.dueBy)}';
      } else {
        sub = 'Pôr na lista de $y';
      }
      rows.add(
        SwitchListTile(
          dense: true,
          secondary: Icon(Icons.route, color: p.accent),
          title: Text('Na meta de $y', style: const TextStyle(fontWeight: FontWeight.w600)),
          subtitle: Text(sub),
          value: inList,
          onChanged: (_) => togglePlanBook(context, y, book.id),
        ),
      );
    }
    // Terminado: pode estar entre os cinco do ano.
    final ended = [for (final r in store.snap.readsOf(book.id)) if (r.status == 'done') ?r.finishedAt?.year];
    if (ended.isNotEmpty) {
      final y = ended.reduce((a, b) => a > b ? a : b);
      final ids = [for (final b in pickedFavorites(store.snap, y)) b.id];
      final at = ids.indexOf(book.id);
      final full = at < 0 && ids.length >= kFavorites;
      rows.add(
        SwitchListTile(
          dense: true,
          secondary: Icon(Icons.emoji_events_outlined, color: p.accent),
          title: Text('Favorito de $y', style: const TextStyle(fontWeight: FontWeight.w600)),
          subtitle: Text(at == 0
              ? 'É o livro do ano'
              : at > 0
              ? 'Em ${at + 1}º lugar'
              : full
              ? 'Os cinco lugares já têm dono; toque para trocar'
              : 'Pôr entre os cinco melhores do ano'),
          value: at >= 0,
          onChanged: (on) => full ? openFavorites(context, y) : store.setFavorites(y, on ? [...ids, book.id] : [for (final i in ids) if (i != book.id) i]),
        ),
      );
    }
    if (rows.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Material(
        color: p.card,
        elevation: 1.5,
        shadowColor: Colors.black26,
        borderRadius: BorderRadius.circular(18),
        clipBehavior: Clip.antiAlias,
        child: Column(children: rows),
      ),
    );
  }
}
