import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme.dart';
import '../../core/undo.dart';
import '../../core/widgets.dart';
import '../../data/app_database.dart';
import '../../data/library_store.dart';
import '../../domain/possession.dart';
import '../../domain/snapshot.dart';

/// Onde o livro está com a pessoa: no papel, na tela, nos dois ou em nenhum. Um
/// toque muda, qualquer que seja a situação de leitura.
class PossessionChips extends StatelessWidget {
  final BookRow book;
  const PossessionChips(this.book, {super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.read<LibraryStore>();
    final messenger = ScaffoldMessenger.of(context);
    final b = book;
    Future<void> own(String said, {bool? print, Value<String?> digital = const Value.absent()}) async =>
        undoSnack(messenger, said, await store.setPossession([b.id], print: print, digital: digital));
    final borrowed = isBorrowed(b);
    return Wrap(spacing: 8, runSpacing: 2, children: [
      FilterChip(
        label: Text(borrowed ? possessionText(b).split(' e ').first : 'Na estante'),
        tooltip: borrowed ? 'Toque se o livro agora é seu' : 'Tenho o livro impresso',
        selected: b.acquisition != 'none',
        onSelected: (_) => hasPrint(b)
            ? own('Saiu do acervo físico.', print: false)
            : own(borrowed ? 'Agora é seu, no acervo físico.' : 'No seu acervo físico.', print: true),
      ),
      FilterChip(
        label: Text(b.digital == null ? 'Kindle' : digitalLabel(b.digital!)),
        tooltip: 'Tenho o livro digital',
        selected: hasDigital(b),
        onSelected: (_) => hasDigital(b)
            ? own('Saiu do acervo digital.', digital: const Value(null))
            : own('No seu acervo digital, no Kindle.', digital: const Value('kindle')),
      ),
    ]);
  }
}

const _icons = {'print': Icons.menu_book_outlined, 'digital': Icons.tablet_android, 'both': Icons.sync_alt};

/// Onde esta leitura acontece (ou aconteceu), numa linha: "Lendo no impresso". O app
/// supõe pelo exemplar que a pessoa tem, e um toque corrige: o livro é seu no papel e se
/// lê no Kindle, ou o contrário. Só pergunta de fato quando ela tem os dois.
class MediumLine extends StatelessWidget {
  final BookRow book;
  final ReadRow read;
  final bool centered;
  const MediumLine(this.book, this.read, {super.key, this.centered = false});

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final store = context.read<LibraryStore>();
    final open = isOpen(read);
    if (asksMedium(book, read)) {
      return Column(crossAxisAlignment: centered ? CrossAxisAlignment.center : CrossAxisAlignment.start, children: [
        Text(open ? 'Lendo em qual?' : 'Você leu em qual?', style: TextStyle(color: p.muted, height: 1.35)),
        const SizedBox(height: 4),
        Wrap(alignment: centered ? WrapAlignment.center : WrapAlignment.start, spacing: 8, runSpacing: 2, children: [
          for (final m in kMediums.keys)
            ActionChip(
              avatar: Icon(_icons[m], size: 18),
              label: Text(mediumLabel(book, m)),
              onPressed: () => store.setReadMedium(read.id, m),
            ),
        ]),
      ]);
    }
    final m = mediumOf(book, read);
    final said = m == null ? (open ? 'Dizer onde está lendo' : 'Dizer onde leu') : '${open ? 'Lendo' : 'Lido'} ${mediumInline(book, m)}';
    return Align(
      alignment: centered ? Alignment.center : Alignment.centerLeft,
      child: Semantics(
        container: true,
        button: true,
        onTapHint: 'mudar onde ${open ? 'lê' : 'leu'}',
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: () => askMedium(context, book, read),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(_icons[m] ?? Icons.menu_book_outlined, size: 19, color: p.accent),
              const SizedBox(width: 8),
              Flexible(child: Text(said, style: TextStyle(color: p.accent, fontWeight: FontWeight.w600))),
              Icon(Icons.arrow_drop_down, color: p.accent),
            ]),
          ),
        ),
      ),
    );
  }
}

/// Onde foi (ou é) uma leitura: vale só para ela, e o acervo não muda.
Future<void> askMedium(BuildContext context, BookRow book, ReadRow read) async {
  final store = context.read<LibraryStore>();
  final messenger = ScaffoldMessenger.of(context);
  final open = isOpen(read), now = mediumOf(book, read);
  final picked = await showSheet<(String?,)>(
    context: context,
    builder: (ctx) {
      final p = ctx.pal;
      Widget option(String m, String hint) => ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 24),
            leading: Icon(_icons[m], color: m == now ? p.accent : p.muted),
            title: Text(m == 'digital' && !hasDigital(book) ? 'No Kindle ou em outra tela' : mediumLabel(book, m)),
            subtitle: Text(hint),
            selected: m == now,
            trailing: m == now ? const Icon(Icons.check) : null,
            onTap: () => Navigator.pop(ctx, (m,)),
          );
      return SingleChildScrollView(
        padding: const EdgeInsets.only(top: 22, bottom: 12),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(open ? 'Onde você está lendo?' : 'Onde você leu?', style: ctx.display(TextStyle(fontSize: 20, fontWeight: FontWeight.w600, color: p.text))),
              const SizedBox(height: 4),
              Text('Vale só para esta leitura. O seu acervo não muda.', style: TextStyle(color: p.muted, height: 1.35)),
            ]),
          ),
          option('print', hasPrint(book) ? 'O livro da sua estante' : isBorrowed(book) ? possessionText(book).split(' e ').first : 'De outra pessoa ou de uma biblioteca'),
          option('digital', hasDigital(book) ? 'Do seu acervo digital' : 'Mesmo sem ter o digital no acervo'),
          option('both', 'Um pouco no papel, um pouco na tela'),
          if (read.medium != null)
            Align(
              alignment: Alignment.centerLeft,
              child: Padding(padding: const EdgeInsets.only(left: 12), child: TextButton(onPressed: () => Navigator.pop(ctx, (null,)), child: const Text('Tirar a resposta'))),
            ),
        ]),
      );
    },
  );
  if (picked == null || picked.$1 == read.medium) return;
  final undo = await store.undoable(book.id, () => store.setReadMedium(read.id, picked.$1));
  undoSnack(messenger, picked.$1 == null ? 'Resposta tirada.' : '${open ? 'Lendo' : 'Lido'} ${mediumInline(book, picked.$1!)}.', undo);
}
