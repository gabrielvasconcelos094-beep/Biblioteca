import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/prefs.dart';
import '../../core/text.dart';
import '../../core/theme.dart';
import '../../data/library_store.dart';
import '../../domain/goals.dart';
import '../../domain/snapshot.dart';
import '../books/finish_date.dart';
import '../shelves/location_fields.dart';

/// Situação com que o livro entra na biblioteca.
enum AddAs { shelf, wishlist, reading, done }

/// Como um livro novo entra: situação, página, término, meta e lugar.
class EntryChoice {
  AddAs as;

  /// Em leitura: a página em que já está.
  int page = 0;

  /// Já lido: quando terminou (o dia, só o ano, ou "não lembro").
  FinishDate finished = const FinishDate(null);

  /// Entra na lista de leitura deste ano; nulo = em nenhuma.
  int? goalYear;
  LocationChoice location = const LocationChoice(null);
  EntryChoice(this.as);

  Future<void> apply(LibraryStore store, int id) async {
    switch (as) {
      case AddAs.shelf:
        break;
      case AddAs.wishlist:
        await store.setStatus(id, BookStatus.wishlist);
      case AddAs.reading:
        await store.setStatus(id, BookStatus.reading);
        // Páginas lidas antes de o livro entrar no app: progresso, não "hoje".
        if (page > 0) await store.setCurrentPage(id, page, undated: true);
      case AddAs.done:
        await store.addPastRead(id, finishedAt: finished.date, yearOnly: finished.yearOnly);
    }
    if (as != AddAs.wishlist && location.shelfId != null) {
      await store.assignLocation(id, location.shelfId!, position: location.position);
      await store.setLastShelfId(location.shelfId!);
    }
    if (as != AddAs.done && goalYear != null) await store.addToYearGoalList(goalYear!, id);
  }

  /// O que ficou feito, para a tela do fim do cadastro.
  List<String> facts(Snapshot s, int id, Fmt fmt) {
    final code = s.locationCode(id);
    final at = finished.date;
    return [
      switch (as) {
        AddAs.wishlist => 'Está na lista de desejos.',
        AddAs.reading => page > 0 ? 'Em leitura, na página $page.' : 'Em leitura. Boa história!',
        AddAs.done => at == null ? 'Marcado como lido.' : 'Lido em ${fmt.finished(at, yearOnly: finished.yearOnly)}.',
        AddAs.shelf => code == null ? 'Está na sua biblioteca.' : 'Fica no lugar $code.',
      },
      if (as != AddAs.shelf && as != AddAs.wishlist && code != null) 'Fica no lugar $code.',
      if (as != AddAs.done && goalYear != null)
        switch (readGoal(s.settings, goalYear!)) {
          final g? when g.free => 'Entrou na lista de $goalYear.',
          final g? => 'É o ${g.bookIds.where((x) => s.book(x) != null).length}º livro da lista de $goalYear.',
          null => 'Guardado para a meta de $goalYear.',
        },
    ];
  }
}

/// Uma situação: ícone em cima, nome embaixo.
class EntryTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;
  const EntryTile({super.key, required this.icon, required this.label, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Semantics(
      button: true,
      inMutuallyExclusiveGroup: true,
      selected: selected,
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
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 11),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Icon(icon, size: 24, color: selected ? p.accent : p.muted),
              const SizedBox(height: 5),
              Text(label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 13, color: p.text, fontWeight: selected ? FontWeight.w600 : FontWeight.w400)),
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
      Text('Como este livro entra?', style: TextStyle(color: p.muted, fontSize: 13)),
      const SizedBox(height: 4),
      const SizedBox(height: 4),
      LayoutBuilder(builder: (context, box) {
        // Quatro lado a lado; com letra grande, dois e dois.
        final cols = MediaQuery.textScalerOf(context).scale(13) > 16 ? 2 : 4;
        final w = (box.maxWidth - 8 * (cols - 1)) / cols;
        return Wrap(spacing: 8, runSpacing: 8, children: [
          for (final (v, icon, label) in const [
            (AddAs.shelf, Icons.shelves, 'Na estante'),
            (AddAs.reading, Icons.auto_stories_outlined, 'Estou lendo'),
            (AddAs.done, Icons.check_circle_outline, 'Já li'),
            (AddAs.wishlist, Icons.bookmark_border, 'Quero ler'),
          ])
            SizedBox(
              width: w,
              child: EntryTile(
                icon: icon,
                label: label,
                selected: c.as == v,
                onTap: () {
                  setState(() => c.as = v);
                  widget.onChanged?.call();
                },
              ),
            ),
        ]);
      }),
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
      if (c.as != AddAs.wishlist) ...[
        const SizedBox(height: 12),
        LocationFields(initialShelf: c.location.shelfId, initialPosition: c.location.position, onChanged: (x) => c.location = x),
      ],
    ]);
  }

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
