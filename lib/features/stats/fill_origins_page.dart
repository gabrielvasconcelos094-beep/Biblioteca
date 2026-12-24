import 'dart:async';

import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/cloth.dart';
import '../../core/country_field.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../data/app_database.dart';
import '../../data/library_store.dart';
import '../../domain/snapshot.dart';

/// Os livros que ainda não dizem onde e quando foram escritos, todos numa lista
/// só. O que se preenche fica guardado na hora.
class FillOriginsPage extends StatefulWidget {
  const FillOriginsPage({super.key});
  @override
  State<FillOriginsPage> createState() => _FillOriginsPageState();
}

class _FillOriginsPageState extends State<FillOriginsPage> {
  /// A lista não encolhe enquanto se preenche: o livro sairia de baixo do dedo.
  late final List<int> _ids;
  final _choice = <int, OriginChoice>{};
  final _late = <int, Timer>{};
  late final LibraryStore _store = context.read<LibraryStore>();

  @override
  void initState() {
    super.initState();
    final s = _store.snap;
    // Os lidos primeiro: são os que aparecem no mapa.
    int rank(BookRow b) => switch (s.statusOf(b)) { BookStatus.done => 0, BookStatus.reading => 1, BookStatus.wishlist => 3, _ => 2 };
    final l = [for (final b in s.books) if ((b.originCountry == null || b.originalYear == null) && b.metadataStatus != 'pending') b]
      ..sort((a, b) => rank(a) != rank(b) ? rank(a).compareTo(rank(b)) : s.authorsOf(a).join().compareTo(s.authorsOf(b).join()));
    _ids = [for (final b in l) b.id];
    for (final b in l) {
      _choice[b.id] = OriginChoice(b.originCountry, b.originalYear);
    }
  }

  @override
  void dispose() {
    for (final e in _late.entries) {
      if (e.value.isActive) {
        e.value.cancel();
        unawaited(_save(e.key));
      }
    }
    super.dispose();
  }

  Future<void> _save(int id) {
    final c = _choice[id]!;
    return _store.updateBook(id, BooksCompanion(originCountry: Value(c.country), originalYear: Value(c.year)));
  }

  void _changed(int id) {
    _late[id]?.cancel();
    _late[id] = Timer(const Duration(milliseconds: 600), () => _save(id));
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final s = context.watch<LibraryStore>().snap;
    final done = _ids.where((i) => _choice[i]!.country != null && _choice[i]!.year != null).length;
    return Scaffold(
      appBar: ClothBar(title: const Text('Origem das obras')),
      body: _ids.isEmpty
          ? const EmptyState(icon: Icons.public, text: 'Todos os livros já dizem onde e quando foram escritos.')
          : ListView.builder(
              padding: EdgeInsets.fromLTRB(16, 16, 16, bottomGap(context) + MediaQuery.viewInsetsOf(context).bottom),
              itemCount: _ids.length + 1,
              itemBuilder: (context, i) {
                if (i == 0) {
                  return Padding(
                    padding: const EdgeInsets.fromLTRB(4, 0, 4, 14),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      Text('$done de ${_ids.length} completos', style: context.display(TextStyle(fontSize: 21, fontWeight: FontWeight.w600, color: p.text))),
                      const SizedBox(height: 8),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(value: done / _ids.length, minHeight: 7, color: p.mark, backgroundColor: p.muted.withValues(alpha: .2)),
                      ),
                      const SizedBox(height: 8),
                      Text('O que você preenche fica guardado na hora. Pode parar quando quiser.', style: TextStyle(color: p.muted, height: 1.35)),
                    ]),
                  );
                }
                final id = _ids[i - 1];
                final b = s.book(id);
                if (b == null) return const SizedBox.shrink();
                return Padding(
                  key: ValueKey(id),
                  padding: const EdgeInsets.only(bottom: 10),
                  child: DecoratedBox(
                    decoration: BoxDecoration(border: Border(top: BorderSide(color: p.muted.withValues(alpha: .28)))),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(0, 14, 0, 8),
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
                        if (_choice[id]!.country != null && _choice[id]!.year != null) Icon(Icons.check_circle, color: p.ok, semanticLabel: 'Completo'),
                      ]),
                      const SizedBox(height: 12),
                      OriginFields(choice: _choice[id]!, authors: s.authorsOf(b), bookId: id, onChanged: () => _changed(id)),
                      ]),
                    ),
                  ),
                );
              },
            ),
    );
  }
}
