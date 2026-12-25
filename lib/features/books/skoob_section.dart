import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../core/cloth.dart';
import '../../core/prefs.dart';
import '../../core/text.dart';
import '../../core/theme.dart';
import '../../core/undo.dart';
import '../../core/widgets.dart';
import '../../data/app_database.dart';
import '../../data/library_store.dart';
import '../../domain/skoob_file.dart';
import 'book_sections.dart' show BookHeading;

/// Quando foi, com a precisão que se tem: o dia, o mês, o ano, ou o que estava escrito.
String skoobWhen(Fmt fmt, SkoobRecord r) {
  final d = r.day;
  final day = switch (d?.length) {
    10 => fmt.date(DateTime.parse(d!)),
    7 => toSentence(DateFormat("MMMM 'de' y", 'pt_BR').format(DateTime.parse('$d-01'))),
    4 => 'Em $d',
    _ => r.whenText == null ? 'Sem data' : '“${r.whenText}”',
  };
  if (r.time == null) return day;
  final [h, m] = [for (final x in r.time!.split(':')) int.parse(x)];
  return '$day, às ${fmt.time(DateTime(2000, 1, 1, h, m))}';
}

/// "Página 84 de 256, 33%", tal como estava lá.
String? skoobProgress(SkoobRecord r) {
  final n = r.percent;
  final parts = [
    if (r.page != null) 'Página ${r.page}${r.pages == null ? '' : ' de ${r.pages}'}' else if (r.pages != null) plural(r.pages!, 'página', 'páginas'),
    if (n != null) '${n == n.roundToDouble() ? n.round() : '$n'.replaceAll('.', ',')}%',
  ];
  return parts.isEmpty ? null : parts.join(', ');
}

/// Um registro do Skoob, para ler. O texto é o original, sem um retoque.
class SkoobEntry extends StatelessWidget {
  final SkoobRecord record;
  final int? maxLines;
  final Widget? trailing;
  const SkoobEntry(this.record, {super.key, this.maxLines, this.trailing});

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final r = record;
    final fmt = Fmt.of(context.read<LibraryStore>());
    final what = [?r.status, ?skoobProgress(r)].join('. ');
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(skoobWhen(fmt, r), style: TextStyle(color: p.text, fontWeight: FontWeight.w600)),
          if (what.isNotEmpty) Text(what, style: TextStyle(color: p.muted, fontSize: 13.5, height: 1.35)),
          if (r.reaction != null || r.comment != null)
            Padding(
              padding: const EdgeInsets.only(top: 5),
              child: Text(
                [?r.reaction, ?r.comment].join(r.reaction != null && r.reaction!.runes.length > 4 ? '\n' : ' '),
                maxLines: maxLines,
                overflow: maxLines == null ? null : TextOverflow.ellipsis,
                style: TextStyle(color: p.text, fontSize: 15, height: 1.45),
              ),
            ),
          if (r.partial || r.note != null)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Padding(
                  padding: const EdgeInsets.only(top: 2, right: 6),
                  child: Icon(r.partial ? Icons.content_cut : Icons.info_outline, size: 14, color: r.partial ? p.warn : p.muted),
                ),
                Expanded(
                  child: Text([if (r.partial) 'Registro incompleto.', ?r.note].join(' '), style: TextStyle(color: p.muted, fontSize: 13, height: 1.35)),
                ),
              ]),
            ),
        ]),
      ),
      ?trailing,
    ]);
  }
}

/// O que veio do Skoob, na ficha do livro. Fica à parte do diário e num fundo de
/// arquivo: é a memória de outro lugar, e nada aqui conta como leitura no Biblio.
class SkoobSection extends StatelessWidget {
  final BookRow book;
  const SkoobSection({super.key, required this.book});
  static const about = 'Veio do Skoob e é só para ler: não conta nas suas leituras, páginas nem notas.';

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final all = context.watch<LibraryStore>().snap.skoobOf(book.id);
    if (all.isEmpty) return const SizedBox.shrink();
    final shown = all.length > 4 ? all.take(3).toList() : all;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const BookHeading('Histórico do Skoob'),
      Container(
        decoration: BoxDecoration(color: p.sunken, borderRadius: BorderRadius.circular(18), border: Border.all(color: p.hairline)),
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _About(plural(all.length, 'registro', 'registros')),
          for (final r in shown) ...[
            Divider(height: 24, color: p.hairline),
            SkoobEntry(SkoobRecord.of(r), maxLines: 5),
          ],
          const SizedBox(height: 8),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton(
              onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => SkoobPage(bookId: book.id))),
              child: Text(shown.length < all.length ? 'Ver os ${all.length} registros' : 'Abrir o histórico'),
            ),
          ),
        ]),
      ),
    ]);
  }
}

class _About extends StatelessWidget {
  final String count;
  const _About(this.count);
  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Padding(padding: const EdgeInsets.only(top: 1), child: Icon(Icons.inventory_2_outlined, size: 18, color: p.muted)),
      const SizedBox(width: 10),
      Expanded(child: Text('$count. ${SkoobSection.about}', style: TextStyle(color: p.muted, fontSize: 13.5, height: 1.4))),
    ]);
  }
}

/// O histórico inteiro, do primeiro registro ao último.
class SkoobPage extends StatelessWidget {
  final int bookId;
  const SkoobPage({super.key, required this.bookId});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<LibraryStore>();
    final p = context.pal;
    final b = store.snap.book(bookId);
    final all = store.snap.skoobOf(bookId);
    final messenger = ScaffoldMessenger.of(context);
    return Scaffold(
      appBar: ClothBar(title: const Text('Histórico do Skoob')),
      body: b == null || all.isEmpty
          ? const EmptyState(icon: Icons.inventory_2_outlined, text: 'Nenhum registro do Skoob neste livro.')
          : SelectionArea(
              child: ListView.separated(
                padding: EdgeInsets.fromLTRB(20, 18, 8, bottomGap(context)),
                itemCount: all.length + 1,
                separatorBuilder: (_, _) => Padding(padding: const EdgeInsets.only(right: 12), child: Divider(height: 30, color: p.hairline)),
                itemBuilder: (_, i) {
                  if (i == 0) {
                    return Padding(
                      padding: const EdgeInsets.only(right: 12),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        Row(children: [
                          CoverImage(b, width: 52, radius: 5),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text(b.title,
                                  maxLines: 3,
                                  overflow: TextOverflow.ellipsis,
                                  style: context.display(TextStyle(fontSize: 20, height: 1.2, fontWeight: FontWeight.w600, color: p.text))),
                              if (store.snap.authorsOf(b).isNotEmpty) Text(store.snap.authorsOf(b).join(', '), style: TextStyle(color: p.muted)),
                            ]),
                          ),
                        ]),
                        const SizedBox(height: 14),
                        _About(plural(all.length, 'registro', 'registros')),
                      ]),
                    );
                  }
                  final r = all[i - 1];
                  return SkoobEntry(
                    key: ValueKey(r.id),
                    SkoobRecord.of(r),
                    trailing: PopupMenuButton<String>(
                      tooltip: 'Opções do registro',
                      icon: Icon(Icons.more_horiz, size: 20, color: p.muted),
                      onSelected: (_) async => undoSnack(messenger, 'Registro do Skoob apagado.', await store.deleteSkoob([r])),
                      itemBuilder: (_) => const [PopupMenuItem(value: 'delete', child: Text('Apagar registro'))],
                    ),
                  );
                },
              ),
            ),
    );
  }
}
