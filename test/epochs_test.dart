// A época da humanidade e os outros quadros novos da retrospectiva.
import 'package:biblioteca/data/app_database.dart';
import 'package:biblioteca/domain/epochs.dart';
import 'package:biblioteca/domain/rewind.dart';
import 'package:biblioteca/domain/snapshot.dart';
import 'package:biblioteca/features/home/home_rewind.dart';
import 'package:biblioteca/features/rewind/rewind_page.dart';
import 'package:biblioteca/features/rewind/scenes_more.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'domain_rules_test.dart' show book, read;
import 'support/screens.dart';
import 'support/visual.dart';

BookRow _of(int id, int? year, {String? title}) => book(id, title ?? 'L$id').copyWith(originalYear: Value(year));

void main() {
  setUpAll(loadVisualFonts);

  test('as épocas cobrem todos os anos, sem falha nem sobra, e os acontecimentos caem nelas', () {
    for (final (i, e) in Epoch.values.indexed) {
      expect(e.from, i == 0 ? isNull : Epoch.values[i - 1].to! + 1);
      expect(e.to == null, i == Epoch.values.length - 1);
      expect(e.moments.length, greaterThan(2));
      for (final (k, m) in e.moments.indexed) {
        expect(Epoch.of(m.year), e, reason: m.text);
        if (k > 0) expect(m.year, greaterThanOrEqualTo(e.moments[k - 1].year), reason: m.text);
      }
    }
    expect([for (final y in [-3000, -800, -221, 476, 477, 1000, 1001, 1453, 1789, 1899, 1922, 2026]) Epoch.of(y)], [
      Epoch.tablets, Epoch.philosophers, Epoch.wall, Epoch.rome, Epoch.wisdom, Epoch.wisdom, Epoch.cathedrals, Epoch.renaissance, //
      Epoch.revolutions, Epoch.steam, Epoch.modernists, Epoch.screens,
    ]);
    expect([Epoch.tablets.span, Epoch.philosophers.span, Epoch.rome.span, Epoch.steam.span, Epoch.screens.span],
        ['até 801 a.C.', '800 a 324 a.C.', '30 a.C. a 476', '1850 a 1900', 'de 2007 em diante']);
  });

  test('a época pede três livros com ano e dois da mesma; o antigo pesa mais', () {
    expect(epochOf([_of(1, 1899), _of(2, 1881), _of(3, null)]), isNull);
    expect(epochOf([_of(1, 1899), _of(2, 1605), _of(3, 2020)]), isNull);
    expect(epochOf([_of(1, 1899), _of(2, 1881), _of(3, 2020)])!.epoch, Epoch.steam);
    final x = epochOf([_of(1, -400), _of(2, -380), for (var i = 3; i < 8; i++) _of(i, 2015), _of(9, 1300), _of(10, null)])!;
    expect((x.epoch, x.books.length, x.dated), (Epoch.philosophers, 2, 8));
    expect(x.others, [Epoch.screens, Epoch.cathedrals]);
    expect(epochOf([_of(1, -400), _of(2, -380), for (var i = 3; i < 10; i++) _of(i, 2015)])!.epoch, Epoch.screens);
  });

  test('o ano é o de um livro lido, e os três acontecimentos mais próximos vêm em ordem', () {
    final x = epochOf([_of(1, 1922), _of(2, 1934, title: 'O do meio'), _of(3, 1945)])!;
    expect((x.year, x.anchor.title), (1934, 'O do meio'));
    expect([for (final m in x.seen) m.year], [1931, 1932, 1935]);
  });

  test('papel, tela e os dois; tudo no papel não vira quadro', () {
    BookRow b(int id, String acquisition, String? digital) => book(id, 'L$id').copyWith(acquisition: acquisition, digital: Value(digital));
    ReadRow r(int id, int bookId, {String? medium}) => read(id, bookId, 'done', DateTime(2025, 2), to: DateTime(2025, 3, id)).copyWith(medium: Value(medium));
    final books = [b(1, 'owned', null), b(2, 'none', 'kindle'), b(3, 'owned', 'kindle'), b(4, 'owned', 'kindle'), b(5, 'none', null)];
    final y = yearStory(Snapshot(books: books, reads: [r(1, 1), r(2, 2), r(3, 3, medium: 'both'), r(4, 4), r(5, 5)]), 2025);
    expect({for (final e in y.mediums.entries) e.key: [for (final x in e.value) x.id]}, {'print': [1], 'digital': [2], 'both': [3]},
        reason: 'tendo os dois sem dizer qual, ou nenhum, não se adivinha');
    expect(yearStory(Snapshot(books: books, reads: [r(1, 1)]), 2025).mediums, isEmpty);
    final twice = yearStory(Snapshot(books: books, reads: [r(1, 4, medium: 'print'), r(2, 4, medium: 'digital')]), 2025);
    expect(twice.mediums.keys, ['both']);
  });

  test('o reencontro compara com a leitura terminada antes, e escolhe a que mais mudou', () {
    ReadRow r(int id, int b, int year, double? rating, {String status = 'done'}) =>
        read(id, b, status, DateTime(year, 4), to: DateTime(year, 5, id)).copyWith(rating: Value(rating));
    final books = [book(1, 'A'), book(2, 'B'), book(3, 'C')];
    Snapshot snap(List<ReadRow> l) => Snapshot(books: books, reads: l);
    final y = yearStory(snap([r(1, 1, 2018, 2), r(2, 1, 2020, 4), r(3, 1, 2025, 4.5), r(4, 2, 2019, 5), r(5, 2, 2025, 3), r(6, 3, 2025, 5)]), 2025).reunion!;
    expect((y.book.id, y.before.id, y.now.id), (2, 4, 5));
    final one = yearStory(snap([r(1, 1, 2018, 2), r(2, 1, 2020, 4), r(3, 1, 2025, 4.5)]), 2025).reunion!;
    expect(one.before.id, 2);
    expect(yearStory(snap([r(1, 1, 2018, 2, status: 'gaveUp'), r(2, 1, 2025, 4)]), 2025).reunion, isNull);
    expect(yearStory(snap([r(1, 1, 2018, null), r(2, 1, 2025, 4)]), 2025).reunion, isNull);
    expect(yearStory(snap([r(1, 1, 2018, 3), r(2, 1, 2025, 4)]), 2018).reunion, isNull, reason: 'em 2018 ainda não havia releitura');
  });

  test('o convite no Início vai de 1º de dezembro a 10 de janeiro', () {
    final s = Snapshot(books: [book(1, 'A')], reads: [read(1, 1, 'done', DateTime(2026, 4), to: DateTime(2026, 5, 2))]);
    expect([
      for (final d in [DateTime(2026, 11, 30, 23), DateTime(2026, 12, 1), DateTime(2026, 12, 31, 23), DateTime(2027, 1, 10, 23), DateTime(2027, 1, 11)]) rewindInviteYear(s, d),
    ], [null, 2026, 2026, 2026, null]);
    expect(openRewinds(s, DateTime(2027, 1, 11)), [2026], reason: 'e continua na estante das retrospectivas');
  });

  testWidgets('cada época cabe no quadro, também em tela pequena e com título enorme', (t) async {
    for (final size in [const Size(1080, 2400), const Size(720, 1184)]) {
      final s = await Screens.open(t, size: size, ratio: size.width / 360);
      t.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
      final year = DateTime.now().year, ids = [for (final r in s.store.snap.reads) if (r.status == 'done') r.bookId].take(3).toList();
      final others = [for (final b in s.store.snap.books) if (!ids.contains(b.id)) b.id];
      for (final id in others) {
        await s.store.updateBook(id, const BooksCompanion(originalYear: Value(null)));
      }
      for (final e in Epoch.values) {
        for (final id in ids) {
          await s.store.updateBook(id, BooksCompanion(originalYear: Value(e.to ?? 2025), title: const Value('As inacreditáveis e muito compridas memórias de um colecionador de títulos')));
        }
        await s.store.reload();
        await s.show(t, RewindPage(key: UniqueKey(), year: year, now: DateTime(year, 12, 20)));
        for (var i = 0; i < 30 && find.byType(EpochScene).evaluate().isEmpty; i++) {
          await t.tapAt(Offset(size.width / (size.width / 360) * .8, 200));
          await t.pump();
        }
        expect(find.text(e.ofIt), findsOneWidget);
        expect(t.takeException(), isNull, reason: e.name);
        if (size.width == 720 && e == Epoch.tablets) await s.shot(t, 'epoca_pequena');
      }
      await s.close(t);
    }
    t.platformDispatcher.clearAccessibilityFeaturesTestValue();
  });
}
