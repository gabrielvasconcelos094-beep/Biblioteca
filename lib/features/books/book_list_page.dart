import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../data/app_database.dart';
import '../../data/library_store.dart';
import '../../domain/library_query.dart';
import '../../domain/series.dart';
import '../library/library_view.dart';
import '../organize/series_page.dart' show SeriesCard;

export '../../core/text.dart' show fold;
export '../../domain/library_query.dart' show BookFilter;

/// Livros de um recorte (autor, série, tag, coleção, situação…).
class BookListPage extends StatelessWidget {
  final BookFilter filter;
  final String title;
  final bool autofocusSearch;

  /// Filtros já marcados ao abrir (dá para tirar).
  final Map<Facet, Set<String>> picked;
  const BookListPage({super.key, required this.filter, required this.title, this.autofocusSearch = false, this.picked = const {}});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<LibraryStore>().snap;
    final series = s.series[filter.series];
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: LibraryView(
        filter: filter,
        autofocusSearch: autofocusSearch,
        picked: picked,
        header: series == null
            ? null
            : Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
                child: SeriesCard(seriesView(s, filter.series!, series), titled: false),
              ),
      ),
    );
  }
}

/// Seletor de livro (devolve o escolhido).
Future<BookRow?> pickBook(BuildContext context, {String title = 'Escolher livro', bool Function(BookRow)? where}) =>
    showModalBottomSheet<BookRow>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => _BookPicker(title: title, where: where),
    );

class _BookPicker extends StatefulWidget {
  final String title;
  final bool Function(BookRow)? where;
  const _BookPicker({required this.title, this.where});
  @override
  State<_BookPicker> createState() => _BookPickerState();
}

class _BookPickerState extends State<_BookPicker> {
  final _q = TextEditingController();
  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<LibraryStore>().snap;
    final books = [
      for (final b in s.books)
        if ((widget.where?.call(b) ?? true) && LibraryQuery.matchesText(s, b, _q.text)) b,
    ];
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 10),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(widget.title, style: context.display(TextStyle(fontWeight: FontWeight.w600, fontSize: 20, color: context.pal.text))),
            const SizedBox(height: 10),
            TextField(
              textAlignVertical: TextAlignVertical.center,
              controller: _q,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(hintText: 'Título ou autor', prefixIcon: Icon(Icons.search)),
            ),
          ]),
        ),
        Expanded(
          child: books.isEmpty
              ? const EmptyState(icon: Icons.search_off, text: 'Nenhum livro encontrado.')
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
                  itemCount: books.length,
                  itemBuilder: (_, i) => BookLine(
                    books[i],
                    first: i == 0,
                    last: i == books.length - 1,
                    onTap: () => Navigator.pop(context, books[i]),
                  ),
                ),
        ),
      ]),
    );
  }
}
