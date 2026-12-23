import 'package:flutter/material.dart';
import 'package:intl/intl.dart' hide TextDirection;
import 'package:provider/provider.dart';

import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../data/library_store.dart';
import '../../domain/medals.dart';
import '../../domain/snapshot.dart';
import '../books/book_detail_page.dart';
import 'seal.dart';

/// Medalhas: as conquistadas, coladas na capa do livro que as deu, e as que
/// estão mais perto.
class MedalsPage extends StatelessWidget {
  const MedalsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<LibraryStore>().snap;
    final p = context.pal;
    final all = medalStates(s);
    final won = [for (final m in all) if (m.done) m]..sort((a, b) {
        final x = a.won!.at, y = b.won!.at;
        if (x == null || y == null) return x == y ? 0 : (x == null ? 1 : -1);
        final c = y.compareTo(x);
        return c != 0 ? c : b.medal.goal.compareTo(a.medal.goal);
      });
    // De cada tipo, só a próxima da fila; as mais adiantadas primeiro.
    final open = <MedalKind, MedalState>{};
    for (final m in all) {
      if (!m.done) open.putIfAbsent(m.medal.kind, () => m);
    }
    final ahead = open.values.toList()..sort((a, b) => b.progress.compareTo(a.progress));
    final near = ahead.where((m) => m.progress >= .3).take(3).toList();
    final rest = [for (final m in all) if (!m.done && !near.contains(m)) m];
    Widget title(String t) => Padding(
          padding: const EdgeInsets.fromLTRB(4, 22, 4, 10),
          child: Text(t, style: context.display(TextStyle(fontSize: 19, fontWeight: FontWeight.w600, color: p.text))),
        );
    return Scaffold(
      appBar: AppBar(title: const Text('Medalhas')),
      body: LayoutBuilder(builder: (context, box) {
        final columns = (box.maxWidth / 124).floor().clamp(2, 6);
        final cell = (box.maxWidth - 32) / columns;
        return ListView(padding: const EdgeInsets.fromLTRB(16, 16, 16, 40), children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Text.rich(TextSpan(children: [
              TextSpan(text: '${won.length}', style: context.display(TextStyle(fontSize: 34, fontWeight: FontWeight.w600, color: p.text))),
              TextSpan(text: ' de ${all.length} medalhas', style: TextStyle(fontSize: 16, color: p.text)),
            ])),
          ),
          if (near.isNotEmpty) ...[
            title('Mais perto'),
            SoftCard(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Column(children: [for (final m in near) _Row(m)]),
            ),
          ],
          if (won.isNotEmpty) ...[
            title('Conquistadas'),
            Wrap(runSpacing: 18, children: [for (final m in won) SizedBox(width: cell, child: _Won(m))]),
          ],
          if (rest.isNotEmpty) ...[
            title('Ainda por vir'),
            SoftCard(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Column(children: [for (final m in rest) _Row(m, bar: false)]),
            ),
          ],
        ]);
      }),
    );
  }
}

String? _when(MedalState m, {bool long = false}) => switch (m.won?.at) {
      final d? => DateFormat(long ? "d 'de' MMMM 'de' yyyy" : 'd MMM yyyy', 'pt_BR').format(d).replaceAll('.', ''),
      null => null,
    };

/// A medalha colada na capa do livro que a completou (ou sozinha, quando não
/// foi um livro só).
class MedalOnCover extends StatelessWidget {
  final MedalState state;
  final double width;
  const MedalOnCover(this.state, {super.key, this.width = 78});
  @override
  Widget build(BuildContext context) {
    final s = context.read<LibraryStore>().snap;
    final b = switch (state.won?.bookId) { final id? => s.book(id), null => null };
    final h = width * 1.46, seal = width * .66;
    if (b == null) return SizedBox(width: width + seal * .3, height: h, child: Center(child: MedalSeal.of(state, size: width * 1.06)));
    return SizedBox(
      width: width + seal * .3,
      height: h,
      child: Stack(clipBehavior: Clip.none, children: [
        DecoratedBox(
          decoration: const BoxDecoration(boxShadow: [BoxShadow(color: Colors.black26, blurRadius: 6, offset: Offset(0, 3))]),
          child: CoverImage(b, width: width, radius: 6),
        ),
        Positioned(right: 0, bottom: -seal * .12, child: MedalSeal.of(state, size: seal)),
      ]),
    );
  }
}

class _Won extends StatelessWidget {
  final MedalState m;
  const _Won(this.m);
  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final when = _when(m);
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () => showMedal(context, m),
      child: Column(children: [
        MedalOnCover(m),
        const SizedBox(height: 14),
        Text(m.medal.title,
            textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 13.5, height: 1.2, fontWeight: FontWeight.w600, color: p.text)),
        if (when != null) Text(when, textAlign: TextAlign.center, style: TextStyle(fontSize: 12.5, color: p.text.withValues(alpha: .72))),
      ]),
    );
  }
}

class _Row extends StatelessWidget {
  final MedalState m;
  final bool bar;
  const _Row(this.m, {this.bar = true});
  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return InkWell(
      onTap: () => showMedal(context, m),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 8, 16, 8),
        child: Row(children: [
          MedalSeal.of(m, size: bar ? 58 : 48),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(m.medal.title, style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600, color: p.text)),
              Text(bar ? medalRemaining(m) : m.medal.how, style: TextStyle(fontSize: 13.5, height: 1.3, color: p.muted)),
            ]),
          ),
        ]),
      ),
    );
  }
}

/// A medalha de perto: como se conquista e, se já veio, quando e com que livro.
Future<void> showMedal(BuildContext context, MedalState m) => showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      builder: (ctx) {
        final p = ctx.pal;
        final s = ctx.read<LibraryStore>().snap;
        final b = switch (m.won?.bookId) { final id? => s.book(id), null => null };
        final when = _when(m, long: true);
        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 26, 24, 20),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              m.done && b != null ? MedalOnCover(m, width: 104) : MedalSeal.of(m, size: 116),
              const SizedBox(height: 26),
              Text(m.medal.title,
                  textAlign: TextAlign.center,
                  style: ctx.display(TextStyle(fontSize: 23, fontWeight: FontWeight.w600, color: p.text))),
              const SizedBox(height: 4),
              Text('${m.medal.how}.', textAlign: TextAlign.center, style: TextStyle(color: p.text, height: 1.4)),
              const SizedBox(height: 10),
              if (m.done)
                Text(
                  [
                    when == null ? 'Conquistada em data que não se sabe' : 'Conquistada em $when',
                    if (b != null) 'com ${b.title}',
                  ].join(', '),
                  textAlign: TextAlign.center,
                  style: TextStyle(color: p.muted, height: 1.4),
                )
              else ...[
                if (m.value > 0) Text('${medalRemaining(m)}.', textAlign: TextAlign.center, style: TextStyle(color: p.muted, height: 1.4)),
                const SizedBox(height: 12),
                SizedBox(
                  width: 220,
                  child: LinearProgressIndicator(value: m.progress, minHeight: 7, borderRadius: BorderRadius.circular(4)),
                ),
              ],
              if (b != null) ...[
                const SizedBox(height: 14),
                TextButton(
                  onPressed: () {
                    Navigator.pop(ctx);
                    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => BookDetailPage(bookId: b.id)));
                  },
                  child: const Text('Abrir o livro'),
                ),
              ],
            ]),
          ),
        );
      },
    );

/// Faixa "Nova medalha", nas folhas de fim de leitura.
class NewMedals extends StatelessWidget {
  final List<MedalState> medals;
  const NewMedals(this.medals, {super.key});
  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Column(children: [
      for (final m in medals.take(3))
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: SoftCard(
            color: p.sunken,
            padding: const EdgeInsets.fromLTRB(12, 10, 14, 10),
            child: Row(children: [
              MedalSeal.of(m, size: 50),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Nova medalha', style: TextStyle(color: p.muted, fontSize: 13)),
                  Text(m.medal.title, style: TextStyle(color: p.text, fontWeight: FontWeight.w600)),
                ]),
              ),
            ]),
          ),
        ),
    ]);
  }
}

/// Medalhas ganhas entre dois momentos.
List<MedalState> medalsWonSince(List<MedalState> before, Snapshot now) => newMedals(before, medalStates(now));
