// A capa voa da lista para a página do livro, e volta, sem se desmontar no ar.
import 'package:biblioteca/core/prefs.dart';
import 'package:biblioteca/core/widgets.dart';
import 'package:biblioteca/features/books/book_detail_page.dart';
import 'package:biblioteca/features/books/book_list_page.dart';
import 'package:biblioteca/features/library/library_view.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/screens.dart';

void main() {
  for (final view in ['covers', 'list']) {
    testWidgets('da lista ($view) para o livro e de volta', (t) async {
      final s = await Screens.open(t);
      await t.runAsync(() => s.store.setLibraryView(view));
      await s.show(t, const BookListPage(filter: BookFilter(), title: 'Minha biblioteca'));
      final from = find.byType(view == 'list' ? BookLine : BookCell).first;
      final start = t.getRect(find.descendant(of: from, matching: find.byType(CoverImage)));
      await t.tap(from);
      await t.pump();
      await t.pump(const Duration(milliseconds: 90));
      expect(t.takeException(), isNull);
      for (var i = 0; i < 12; i++) {
        await t.pump(const Duration(milliseconds: 60));
      }
      expect(find.byType(BookDetailPage), findsOneWidget);
      final end = t.getRect(find.descendant(of: find.byType(BookDetailPage), matching: find.byType(CoverImage)).first);
      expect(end.width, 118);
      expect(end.width, isNot(start.width));
      t.state<NavigatorState>(find.byType(Navigator).first).pop();
      for (var i = 0; i < 14; i++) {
        await t.pump(const Duration(milliseconds: 60));
      }
      expect(t.takeException(), isNull);
      expect(find.byType(BookDetailPage), findsNothing);
      expect(t.getRect(find.descendant(of: from, matching: find.byType(CoverImage))), start);
      await s.close(t);
    });
  }
}
