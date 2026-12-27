import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/prefs.dart';
import '../../core/text.dart';
import '../../core/theme.dart';
import '../../data/app_database.dart';
import '../../data/library_store.dart';
import '../../domain/goals.dart';
import '../../domain/snapshot.dart';
import '../books/finish_date.dart';
import '../shelves/location_fields.dart';
import '../shelves/spine_color.dart';

/// Situação de leitura com que o livro entra na biblioteca. Ter ou não o livro é
/// outra pergunta (veja [EntryChoice.acquisition] e [EntryChoice.digital]).
enum AddAs { none, wishlist, reading, done }

/// Como um livro novo entra: posse, situação, página, término, meta e lugar.
class EntryChoice {
  AddAs as;

  /// O impresso: owned | purchased | borrowed | rented | none.
  String acquisition;

  /// O digital: kindle | other; nulo = não tenho.
  String? digital;

  /// A pessoa já disse se tem o livro? Até lá vale o palpite: quem só escolhe
  /// "Quero ler" ainda não o tem; nos outros casos ele está na mão.
  bool _said = false;

  /// Em leitura: a página em que já está.
  int page = 0;

  /// Já lido: quando terminou (o dia, só o ano, ou "não lembro").
  FinishDate finished = const FinishDate(null);

  /// Entra na lista de leitura deste ano; nulo = em nenhuma.
  int? goalYear;
  LocationChoice location = const LocationChoice(null);

  /// Cor da lombada; nula = a da capa.
  int? spine;
  EntryChoice(this.as) : acquisition = as == AddAs.wishlist ? 'none' : 'owned';

  /// A posse de um livro que já existe.
  EntryChoice.of(BookRow b)
      : as = AddAs.none,
        acquisition = b.acquisition,
        digital = b.digital,
        _said = true;

  bool get printed => acquisition == 'owned' || acquisition == 'purchased';

  /// Escolhe a situação; tocar na que está escolhida a tira.
  void pick(AddAs v) {
    as = as == v ? AddAs.none : v;
    if (!_said) acquisition = as == AddAs.wishlist ? 'none' : 'owned';
  }

  void togglePrint() => acquire(printed ? 'none' : 'owned');

  void acquire(String v) {
    acquisition = v;
    _said = true;
  }

  /// O Kindle e o impresso se somam; só o palpite cede o lugar: quem começa pelo
  /// Kindle costuma ter o livro ali, e não na estante.
  void toggleDigital(String key) {
    if (!_said && digital == null) acquisition = 'none';
    digital = digital == key ? null : key;
    _said = true;
  }

  Future<void> apply(LibraryStore store, int id) async {
    if (acquisition != 'owned' || digital != null) {
      await store.updateBook(id, BooksCompanion(acquisition: Value(acquisition), digital: Value(digital)));
    }
    switch (as) {
      case AddAs.none:
        break;
      case AddAs.wishlist:
        await store.setStatus(id, BookStatus.wishlist);
      case AddAs.reading:
        await store.setStatus(id, BookStatus.reading);
        // Páginas lidas antes de o livro entrar no app: progresso, não "hoje".
        if (page > 0) await store.setCurrentPage(id, page, undated: true);
      case AddAs.done:
        await store.addPastRead(id, finishedAt: finished.date, yearOnly: finished.yearOnly, startedAt: finished.start);
    }
    if (acquisition != 'none' && location.shelfId != null) {
      await store.assignLocation(id, location.shelfId!, position: location.position);
      await store.setLastShelfId(location.shelfId!);
    }
    if (acquisition != 'none' && spine != null) await store.setSpineColor(id, spine);
    if (as != AddAs.done && goalYear != null) await store.addToYearGoalList(goalYear!, id);
  }

  /// O que ficou feito, para a tela do fim do cadastro.
  List<String> facts(Snapshot s, int id, Fmt fmt) {
    final code = s.locationCode(id);
    return [
      ?switch (as) {
        AddAs.wishlist => 'Está em “Quero ler”.',
        AddAs.reading => page > 0 ? 'Em leitura, na página $page.' : 'Em leitura. Boa história!',
        AddAs.done => finished.said(fmt),
        AddAs.none => null,
      },
      if (code != null)
        'Fica no lugar $code.'
      else if (printed && (as == AddAs.none || as == AddAs.wishlist))
        'Está na sua estante.',
      if (digital != null) digital == 'kindle' ? 'Está no seu Kindle.' : 'Está no seu acervo digital.',
      if (as == AddAs.none && acquisition == 'none' && digital == null) 'Está na biblioteca, fora do seu acervo.',
      if (as != AddAs.done && goalYear != null)
        switch (readGoal(s.settings, goalYear!)) {
          final g? when g.free => 'Entrou na lista de $goalYear.',
          final g? => 'É o ${g.bookIds.where((x) => s.book(x) != null).length}º livro da lista de $goalYear.',
          null => 'Guardado para a meta de $goalYear.',
        },
    ];
  }
}

/// Uma escolha: ícone em cima, nome embaixo; com [side], um ao lado do outro.
class EntryTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  /// Escolha que se soma às vizinhas (ter o impresso e o digital).
  final bool side;
  const EntryTile({super.key, required this.icon, required this.label, required this.selected, required this.onTap, this.side = false});

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final name = Text(label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(fontSize: side ? 14 : 13, color: p.text, fontWeight: selected ? FontWeight.w600 : FontWeight.w400));
    return Semantics(
      button: !side,
      inMutuallyExclusiveGroup: !side,
      selected: side ? null : selected,
      checked: side ? selected : null,
      child: Material(
        color: selected ? p.chosen : p.card,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: selected ? p.accent : p.hairline, width: selected ? 1.6 : 1),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: side ? 10 : 4, vertical: 11),
            child: side
                ? Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    Icon(selected ? Icons.check_circle : icon, size: 21, color: selected ? p.accent : p.muted),
                    const SizedBox(width: 8),
                    Flexible(child: name),
                  ])
                : Column(mainAxisSize: MainAxisSize.min, children: [
              Icon(icon, size: 24, color: selected ? p.accent : p.muted),
              const SizedBox(height: 5),
              name,
            ]),
          ),
        ),
      ),
    );
  }
}

/// Os campos de [EntryChoice], para o fim de qualquer cadastro.
class EntryFields extends StatefulWidget {
  final EntryChoice choice;

  /// Chamado quando a situação muda.
  final VoidCallback? onChanged;

  /// Oferecer a lista da meta (não faz sentido quando o cadastro já veio dela).
  final bool goals;
  const EntryFields({super.key, required this.choice, this.onChanged, this.goals = true});
  @override
  State<EntryFields> createState() => _EntryFieldsState();
}

class _EntryFieldsState extends State<EntryFields> {
  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final c = widget.choice;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text('Você tem este livro?', style: TextStyle(color: p.muted, fontSize: 13)),
      const SizedBox(height: 8),
      _tiles([
        for (final (on, icon, label, tap) in [
          (c.printed, Icons.shelves, 'Na estante', c.togglePrint),
          (c.digital == 'kindle', Icons.tablet_android_outlined, 'Kindle', () => c.toggleDigital('kindle')),
        ])
          EntryTile(icon: icon, label: label, selected: on, side: true, onTap: () => _change(tap)),
      ], 2),
      const SizedBox(height: 14),
      Text('E a leitura?', style: TextStyle(color: p.muted, fontSize: 13)),
      const SizedBox(height: 8),
      _tiles([
        for (final (v, icon, label) in const [
          (AddAs.wishlist, Icons.bookmark_border, 'Quero ler'),
          (AddAs.reading, Icons.auto_stories_outlined, 'Estou lendo'),
          (AddAs.done, Icons.check_circle_outline, 'Já li'),
        ])
          EntryTile(icon: icon, label: label, selected: c.as == v, onTap: () => _change(() => c.pick(v))),
      ], 3),
      if (c.as == AddAs.reading)
        Padding(
          padding: const EdgeInsets.only(top: 10),
          child: TextFormField(
            initialValue: c.page == 0 ? '' : '${c.page}',
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            onChanged: (v) => c.page = int.tryParse(v) ?? 0,
            decoration: const InputDecoration(labelText: 'Já está em que página?', helperText: 'Vazio se vai começar agora'),
          ),
        ),
      if (c.as == AddAs.done)
        Padding(
          padding: const EdgeInsets.only(top: 10),
          child: FinishDateChips(value: c.finished, onChanged: (d) => setState(() => c.finished = d)),
        ),
      if (widget.goals && c.as != AddAs.done) _goal(),
      if (c.acquisition != 'none') ...[
        const SizedBox(height: 12),
        LocationFields(initialShelf: c.location.shelfId, initialPosition: c.location.position, onChanged: (x) => c.location = x),
        const SizedBox(height: 4),
        SpineColorField(value: c.spine, onChanged: (x) => setState(() => c.spine = x)),
      ],
    ]);
  }

  void _change(VoidCallback change) {
    setState(change);
    widget.onChanged?.call();
  }

  /// Lado a lado, com a mesma largura; com letra grande, um por linha.
  Widget _tiles(List<Widget> tiles, int cols) => LayoutBuilder(builder: (context, box) {
        final n = MediaQuery.textScalerOf(context).scale(13) > 17 ? 1 : cols;
        final w = (box.maxWidth - 8 * (n - 1)) / n;
        return Wrap(spacing: 8, runSpacing: 8, children: [for (final t in tiles) SizedBox(width: w, child: t)]);
      });

  /// A lista de leitura de um ano, sem precisar ir até a meta depois.
  Widget _goal() {
    final c = widget.choice;
    final p = context.pal;
    final s = context.watch<LibraryStore>().snap;
    final now = DateTime.now();
    final years = {now.year, now.year + 1, ...goalYears(s.settings).where((y) => y > now.year)}.toList()..sort();
    final y = c.goalYear;
    final g = y == null ? null : readGoal(s.settings, y);
    final n = g?.bookIds.where((x) => s.book(x) != null).length ?? 0;
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('Entra na meta de leitura?', style: TextStyle(color: p.muted, fontSize: 13)),
        const SizedBox(height: 4),
        Wrap(spacing: 8, runSpacing: 2, children: [
          ChoiceChip(label: const Text('Não'), selected: y == null, showCheckmark: false, onSelected: (_) => setState(() => c.goalYear = null)),
          for (final x in years)
            ChoiceChip(label: Text('Meta de $x'), selected: y == x, showCheckmark: false, onSelected: (_) => setState(() => c.goalYear = x)),
        ]),
        if (y != null)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              g == null
                  ? '$y ainda não tem meta. O livro fica guardado e já entra escolhido quando você criar.'
                  : n >= g.books
                      ? 'A lista de $y já tem ${plural(n, 'livro', 'livros')}: a meta sobe para ${n + 1}.'
                      : 'Será o ${n + 1}º livro da lista, que vai até ${g.books}.',
              style: TextStyle(color: p.muted, fontSize: 13, height: 1.35),
            ),
          ),
      ]),
    );
  }
}
