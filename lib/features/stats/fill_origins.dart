import 'dart:async';

import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:provider/provider.dart';

import '../../core/country_field.dart';
import '../../core/text.dart';
import '../../core/theme.dart';
import '../../core/undo.dart';
import '../../core/widgets.dart';
import '../../data/app_database.dart';
import '../../data/library_store.dart';
import '../../domain/origins.dart';
import '../settings/ai_review.dart' show originsRewritten;
import 'ai_origins_page.dart';

/// A relação de TODOS os livros que ainda não dizem o país ou o ano, com os dois
/// campos à mão, dentro da guia Origens. Vale para a biblioteca inteira: não
/// depende do período escolhido nas contas acima. O que se preenche fica guardado
/// na hora.
///
/// É um sliver: só monta as linhas à vista, por maior que seja a biblioteca.
class FillOrigins extends StatefulWidget {
  /// A pessoa tocou na relação (ver [SteadySliver]).
  final VoidCallback? onTouched;
  const FillOrigins({super.key, this.onTouched});
  @override
  State<FillOrigins> createState() => _FillOriginsState();
}

class _FillOriginsState extends State<FillOrigins> {
  /// A lista não encolhe enquanto se preenche: o livro sairia de baixo do dedo.
  /// Os completos saem na próxima visita.
  List<int> _ids = const [];
  final _choice = <int, OriginChoice>{};
  final _late = <int, Timer>{};
  final _years = <int, FocusNode>{};
  late final LibraryStore _store = context.read<LibraryStore>();
  int _visit = 0;
  bool? _shown;

  @override
  void initState() {
    super.initState();
    _list();
    originsRewritten.addListener(_refresh);
  }

  /// A aba voltou a aparecer: a relação se refaz com o que mudou lá fora.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final on = TickerMode.of(context);
    if (on && _shown == false) unawaited(_refresh());
    _shown = on;
  }

  void _list() {
    final l = withoutOrigin(_store.snap);
    _ids = [for (final b in l) b.id];
    _choice
      ..clear()
      ..addAll({for (final b in l) b.id: OriginChoice(b.originCountry, b.originalYear)});
    _visit++;
  }

  Future<void> _refresh() async {
    await _flush();
    await _store.reload();
    if (mounted) setState(_list);
  }

  /// Grava já o que esperava a pessoa terminar de digitar.
  Future<void> _flush() async {
    for (final id in _late.keys.toList()) {
      final t = _late.remove(id)!;
      if (!t.isActive) continue;
      t.cancel();
      await _save(id);
    }
  }

  @override
  void dispose() {
    originsRewritten.removeListener(_refresh);
    unawaited(_flush());
    for (final f in _years.values) {
      f.dispose();
    }
    super.dispose();
  }

  Future<void> _save(int id) {
    final c = _choice[id]!;
    return _store.updateBook(id, BooksCompanion(originCountry: Value(c.country), originalYear: Value(c.year)));
  }

  void _changed(int id, String? countryBefore) {
    _late.remove(id)?.cancel();
    if (_choice[id]!.country != countryBefore) {
      // Os outros livros do autor já podem sugerir este país.
      unawaited(_save(id));
    } else {
      _late[id] = Timer(const Duration(milliseconds: 600), () => _save(id));
    }
    setState(() {});
  }

  bool _complete(int id) => _choice[id]!.country != null && _choice[id]!.year != null;

  /// Do ano de um livro ao do próximo que ainda não o tem.
  void _nextYear(int id) {
    for (final next in _ids.skip(_ids.indexOf(id) + 1)) {
      if (_choice[next]!.year != null) continue;
      final f = _years[next];
      f?.context == null ? FocusManager.instance.primaryFocus?.unfocus() : f!.requestFocus();
      return;
    }
    FocusManager.instance.primaryFocus?.unfocus();
  }

  /// Preenche vários de uma vez, com desfazer.
  Future<void> _fillAll(String done, Map<int, (String?, int?)> found, {Set<int> byHand = const {}}) async {
    final messenger = ScaffoldMessenger.of(context);
    await _flush();
    final undo = await _store.fillOrigins(found, byHand: byHand);
    await _refresh();
    undoSnack(messenger, '$done em ${plural(found.length, 'livro', 'livros')}.', () async {
      await _flush();
      await undo();
      await _refresh();
    });
  }

  Future<void> _askAi() async {
    final nav = Navigator.of(context);
    // O pedido leva só o que falta mesmo.
    await _flush();
    await _store.reload();
    final r = await nav.push(MaterialPageRoute<CheckedOrigins>(builder: (_) => const AiOriginsPage()));
    if (r != null && mounted) await _fillAll('País e ano preenchidos', r.found, byHand: r.byHand);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final s = context.watch<LibraryStore>().snap;
    if (_ids.isEmpty) return const SliverToBoxAdapter(child: SizedBox.shrink());
    final done = _ids.where(_complete).length;
    final sure = s.authorCountry;
    final known = <int, String>{
      for (final id in _ids)
        if (_choice[id]!.country == null)
          id: ?switch (s.book(id)) { null => null, final b => sureCountry(sure, s.authorsOf(b)) },
    };

    final head = Padding(
      padding: const EdgeInsets.fromLTRB(4, 28, 4, 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('Livros sem país ou ano', style: context.display(TextStyle(fontSize: 21, fontWeight: FontWeight.w600, color: p.text))),
        const SizedBox(height: 4),
        Text('Sem os dois, o livro não entra em todas as contas acima. O que você preenche fica guardado na hora.', style: TextStyle(color: p.muted, height: 1.35)),
        const SizedBox(height: 12),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(value: done / _ids.length, minHeight: 7, color: p.mark, backgroundColor: p.muted.withValues(alpha: .2)),
        ),
        const SizedBox(height: 6),
        Text('$done de ${_ids.length} completos', style: TextStyle(color: p.muted)),
        if (known.length > 1)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: OutlinedButton(
              onPressed: () => _fillAll('País preenchido', {for (final e in known.entries) e.key: (e.value, null)}),
              child: Text('Usar o país do autor em ${known.length} livros', textAlign: TextAlign.center),
            ),
          ),
        if (done < _ids.length)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 4)),
              onPressed: _askAi,
              icon: const Icon(Icons.auto_awesome_outlined, size: 18),
              label: const Text('Preencher com a ajuda de uma IA'),
            ),
          ),
      ]),
    );

    return SliverList.builder(
        itemCount: _ids.length + 1,
        itemBuilder: (context, i) {
          if (i == 0) return _touch(head);
          final id = _ids[i - 1];
          final b = s.book(id);
          if (b == null) return const SizedBox.shrink();
          final country = _choice[id]!.country;
          return _touch(
            DecoratedBox(
              key: ValueKey((id, _visit)),
              decoration: BoxDecoration(border: Border(top: BorderSide(color: p.muted.withValues(alpha: .28)))),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(0, 14, 0, 18),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Row(children: [
                    CoverImage(b, width: 38, radius: 4),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(b.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(color: p.text, fontWeight: FontWeight.w600)),
                        Text(s.authorsOf(b).join(', '), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: p.muted, fontSize: 13)),
                      ]),
                    ),
                    if (_complete(id)) Icon(Icons.check_circle, color: p.ok, semanticLabel: 'Completo'),
                  ]),
                  const SizedBox(height: 12),
                  OriginFields(
                    choice: _choice[id]!,
                    authors: s.authorsOf(b),
                    bookId: id,
                    yearFocus: _years[id] ??= FocusNode(),
                    onYearDone: () => _nextYear(id),
                    onChanged: () => _changed(id, country),
                  ),
                ]),
              ),
            ),
          );
        },
      );
  }

  Widget _touch(Widget child) => Listener(onPointerDown: (_) => widget.onTouched?.call(), child: child);
}

/// As contas acima da relação crescem quando um livro ganha país. Com [hold], essa
/// mudança não empurra a relação: o campo continua debaixo do dedo.
class SteadySliver extends SingleChildRenderObjectWidget {
  final bool Function() hold;
  const SteadySliver({super.key, required this.hold, required super.child});
  @override
  RenderObject createRenderObject(BuildContext context) => _RenderSteady(hold);
  @override
  void updateRenderObject(BuildContext context, covariant RenderObject renderObject) => (renderObject as _RenderSteady).hold = hold;
}

class _RenderSteady extends RenderSliverToBoxAdapter {
  _RenderSteady(this.hold);
  bool Function() hold;
  double? _height;

  @override
  void performLayout() {
    super.performLayout();
    final before = _height, now = child?.size.height ?? 0;
    _height = now;
    if (before == null || before == now || constraints.scrollOffset <= 0 || !hold()) return;
    final by = now - before;
    geometry = SliverGeometry(scrollOffsetCorrection: by < -constraints.scrollOffset ? -constraints.scrollOffset : by);
  }
}
