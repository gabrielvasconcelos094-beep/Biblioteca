import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/cloth.dart';
import '../../core/text.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../data/library_store.dart';
import '../../domain/classes.dart';
import '../books/book_list_page.dart';
import '../library/library_view.dart' show BookLine;
import '../stats/stats_reading.dart' show CoverStrip;
import 'ai_classes_page.dart';
import 'class_page.dart';
import 'class_picker.dart';
import 'manage_classes_page.dart';

/// Explorar a biblioteca pelas classificações: cada toque soma um critério, e os
/// números das outras passam a contar só o que restou.
class ExplorePage extends StatefulWidget {
  final Set<int> start;
  const ExplorePage({super.key, this.start = const {}});
  @override
  State<ExplorePage> createState() => _ExplorePageState();
}

class _ExplorePageState extends State<ExplorePage> {
  late final _picked = {...widget.start};

  @override
  Widget build(BuildContext context) {
    final s = context.watch<LibraryStore>().snap;
    final p = context.pal;
    _picked.removeWhere((id) => s.tag(id) == null);
    final books = withAll(s, s.books, _picked);
    final counts = classCounts(s, books);
    final todo = withoutClasses(s).length;
    final name = [for (final t in s.classes) if (_picked.contains(t.id)) t.name].join(' + ');

    if (s.books.isEmpty || (counts.isEmpty && _picked.isEmpty)) {
      return Scaffold(
        appBar: ClothBar(title: const Text('Classificações'), actions: const [_Manage()]),
        body: ListView(padding: EdgeInsets.fromLTRB(24, 36, 24, bottomGap(context)), children: [
          Text('Do que trata a sua biblioteca?', style: context.display(TextStyle(fontSize: 27, height: 1.15, fontWeight: FontWeight.w600, color: p.text))),
          const SizedBox(height: 10),
          Text(
              'Gênero, movimento, tradição, temas e jeito de narrar. Classifique alguns livros e combine: Memória com Literatura brasileira, Ficção científica com Distopia.',
              style: TextStyle(color: p.text, fontSize: 16, height: 1.45)),
          const SizedBox(height: 24),
          if (todo > 0) ...[
            FilledButton(onPressed: () => openPage(context, const ToClassifyPage()), child: const Text('Escolher um livro para começar')),
            const SizedBox(height: 10),
            OutlinedButton(onPressed: () => openPage(context, const AiClassesPage()), child: const Text('Classificar com ajuda de uma IA')),
          ] else
            Text('Adicione livros para começar.', style: TextStyle(color: p.muted)),
        ]),
      );
    }

    return Scaffold(
      appBar: ClothBar(title: const Text('Classificações'), actions: const [_Manage()]),
      body: ListView(
        padding: EdgeInsets.fromLTRB(16, 16, 16, bottomGap(context, 24)),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        children: [
          ClassPicker(
            picked: _picked,
            counts: counts,
            onChanged: (id, on) => setState(() => on ? _picked.add(id) : _picked.remove(id)),
            above: _picked.isEmpty
                ? (todo == 0
                    ? null
                    : Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: TextButton.icon(
                            style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 4)),
                            onPressed: () => openPage(context, const ToClassifyPage()),
                            icon: const Icon(Icons.category_outlined, size: 18),
                            label: Text('Classificar ${todo == 1 ? 'o livro que falta' : 'os $todo que faltam'}'),
                          ),
                        ),
                      ))
                : Padding(
                    padding: const EdgeInsets.only(top: 14),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      if (books.isEmpty)
                        Text('Nenhum livro tem todas estas. Tire uma para continuar.', style: TextStyle(color: p.muted))
                      else
                        CoverStrip(books.take(30).toList(), width: 62),
                    ]),
                  ),
          ),
        ],
      ),
      bottomNavigationBar: _picked.isEmpty
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: Row(children: [
                  Expanded(child: OutlinedButton(onPressed: books.isEmpty ? null : () => openPage(context, ClassPage(ids: {..._picked})), child: const Text('Números'))),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 2,
                    child: FilledButton(
                      onPressed: books.isEmpty ? null : () => openPage(context, BookListPage(filter: BookFilter(classes: {..._picked}), title: name)),
                      child: Text(books.isEmpty ? 'Nenhum livro' : 'Ver ${plural(books.length, 'livro', 'livros')}'),
                    ),
                  ),
                ]),
              ),
            ),
    );
  }
}

class _Manage extends StatelessWidget {
  const _Manage();
  @override
  Widget build(BuildContext context) => IconButton(
        tooltip: 'Administrar as classificações',
        icon: const Icon(Icons.tune),
        onPressed: () => openPage(context, const ManageClassesPage()),
      );
}

/// Os livros sem nenhuma classificação: um por um, ou com ajuda de uma IA.
class ToClassifyPage extends StatelessWidget {
  const ToClassifyPage({super.key});
  @override
  Widget build(BuildContext context) {
    final s = context.watch<LibraryStore>().snap;
    final p = context.pal;
    final books = withoutClasses(s);
    return Scaffold(
      appBar: ClothBar(title: const Text('A classificar')),
      body: books.isEmpty
          ? const EmptyState(icon: Icons.check, text: 'Todos os livros têm classificação.')
          : ListView.builder(
              padding: EdgeInsets.fromLTRB(16, 16, 16, bottomGap(context)),
              itemCount: books.length + 1,
              itemBuilder: (_, i) {
                if (i == 0) {
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 16),
                    child: SoftCard(
                      onTap: () => openPage(context, const AiClassesPage()),
                      child: Row(children: [
                        Icon(Icons.auto_awesome_outlined, color: p.accent),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text('Pedir ajuda a uma IA', style: TextStyle(color: p.text, fontWeight: FontWeight.w600, fontSize: 16)),
                            Text('Você leva a lista, ela sugere, e você confere antes de gravar', style: TextStyle(color: p.muted, height: 1.3)),
                          ]),
                        ),
                        Icon(Icons.chevron_right, color: p.muted),
                      ]),
                    ),
                  );
                }
                final b = books[i - 1];
                return BookLine(b, first: i == 1, last: i == books.length, onTap: () => openPage(context, ClassifyPage(bookId: b.id)));
              },
            ),
    );
  }
}
