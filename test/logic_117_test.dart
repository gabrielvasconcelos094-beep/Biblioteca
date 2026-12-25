import 'package:biblioteca/data/app_database.dart';
import 'package:biblioteca/data/book_repository.dart';
import 'package:biblioteca/data/library_store.dart';
import 'package:biblioteca/domain/insights.dart';
import 'package:biblioteca/domain/library_query.dart';
import 'package:biblioteca/domain/medals.dart';
import 'package:biblioteca/domain/reading_calendar.dart';
import 'package:biblioteca/domain/rewind.dart';
import 'package:biblioteca/domain/series.dart';
import 'package:biblioteca/domain/snapshot.dart';
import 'package:biblioteca/domain/stats.dart';
import 'package:biblioteca/features/library/library_view.dart' show bookBrief;
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

/// Defeitos de lógica encontrados na revisão da 1.17: cada um tem aqui o caso em
/// que a pessoa veria a informação errada.
void main() {
  late AppDatabase db;
  late LibraryStore store;
  late BookRepository repo;

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    store = LibraryStore(db);
    repo = BookRepository(db);
    await store.reload();
  });
  tearDown(() async {
    store.dispose();
    await db.close();
  });

  Future<int> book(String t, {int? pages = 200, String? series, double? volume}) async {
    final id = await repo.insert(BookDraft(isbn13: null, title: t, authors: const ['A'], pageCount: pages, status: MetadataStatus.manual));
    if (series != null) await store.updateBook(id, BooksCompanion(seriesName: Value(series), seriesIndex: Value(volume)));
    return id;
  }

  Future<void> read(int id, DateTime from, DateTime to) async {
    await store.setStatus(id, BookStatus.reading, now: from);
    await store.setStatus(id, BookStatus.done, now: to);
  }

  final dec31 = DateTime(2020, 12, 31, 12);

  group('quem só sabe o ano', () {
    test('não tem quantos dias o livro levou', () async {
      final a = await book('Só o ano', pages: 400), b = await book('Com os dias', pages: 300);
      await store.addPastRead(a, startedAt: DateTime(2020, 3, 1), finishedAt: dec31, yearOnly: true);
      await read(b, DateTime(2020, 5, 1), DateTime(2020, 5, 10));
      await store.reload();
      expect([for (final t in finishTimes(store.snap, DateRange.year(2020))) (t.book.title, t.days)], [('Com os dias', 10)]);
      expect(yearStory(store.snap, 2020).fastest, isNull, reason: 'um só não é o mais rápido de nada');
    });

    test('ganha a medalha no ano, sem um 31 de dezembro que ninguém disse', () async {
      final a = await book('A', pages: 1200);
      await store.addPastRead(a, finishedAt: dec31, yearOnly: true);
      await store.reload();
      final won = {for (final m in medalStates(store.snap)) if (m.done) m.medal.id: m.won!};
      for (final id in ['books-1', 'thick-1000', 'pages-1000']) {
        expect((won[id]!.at?.year, won[id]!.yearOnly), (2020, true), reason: id);
      }
    });

    test('o comentário do fim não faz de 31 de dezembro um dia de leitura', () async {
      final a = await book('Sem páginas', pages: null);
      await store.setStatus(a, BookStatus.reading, now: DateTime(2020, 3, 1));
      await store.finishWith(a, now: DateTime(2020, 4, 1), percent: 100, comment: 'Gostei');
      await store.reload();
      await store.updateReadDates(store.snap.latestRead(a)!.id, null, dec31, yearOnly: true);
      await store.reload();
      expect(activeDays(store.snap), isNot(contains(DateTime(2020, 12, 31))));
      expect(dayStory(store.snap, dec31), isEmpty);
      expect(bookTrails(store.snap, DateRange.month(2020, 12)), isEmpty);
    });
  });

  group('reler não desfaz o que já se leu', () {
    test('a série continua lida, e a medalha também', () async {
      final v = [for (var i = 1; i <= 3; i++) await book('Vol $i', series: 'Saga', volume: i.toDouble())];
      for (final (i, id) in v.indexed) {
        await read(id, DateTime(2024, i + 1, 1), DateTime(2024, i + 1, 20));
      }
      await store.startReread(v.first, startedAt: DateTime(2025, 1, 5));
      await store.reload();
      final x = seriesViews(store.snap).single;
      expect((x.read, x.complete, x.reading?.id, x.next, x.nextMissing), (3, true, v.first, null, null));
      expect(medalStates(store.snap).firstWhere((m) => m.medal.kind == MedalKind.series).done, isTrue);
    });

    test('o livro em releitura segue entre os que já se leram', () async {
      final a = await book('A');
      await read(a, DateTime(2024, 1, 1), DateTime(2024, 1, 9));
      await store.startReread(a, startedAt: DateTime(2025, 1, 5));
      await store.reload();
      expect(store.snap.statusOf(store.snap.book(a)!), BookStatus.reading);
      expect(store.snap.wasRead(store.snap.book(a)!), isTrue);
    });

    test('marcar vários como abandonados não desfaz uma leitura terminada', () async {
      final a = await book('A');
      await read(a, DateTime(2024, 1, 1), DateTime(2024, 1, 9));
      await store.setStatus(a, BookStatus.gaveUp, now: DateTime(2025, 5, 5));
      await store.reload();
      final r = store.snap.readsOf(a).single;
      expect((r.status, r.finishedAt), ('done', DateTime(2024, 1, 9)));
    });
  });

  group('biblioteca por data de leitura', () {
    late Map<String, int> id;
    setUp(() async {
      id = {for (final t in ['Lido 2024', 'Relido', 'Lendo', 'Abandonado', 'Sem data', 'Por ler']) t: await book(t)};
      await read(id['Lido 2024']!, DateTime(2024, 2, 1), DateTime(2024, 3, 1));
      await read(id['Relido']!, DateTime(2020, 2, 1), DateTime(2020, 3, 1));
      await read(id['Relido']!, DateTime(2025, 2, 1), DateTime(2025, 3, 1));
      await store.setStatus(id['Lendo']!, BookStatus.reading, now: DateTime(2026, 1, 1));
      await store.setStatus(id['Abandonado']!, BookStatus.reading, now: DateTime(2026, 1, 1));
      await store.setStatus(id['Abandonado']!, BookStatus.gaveUp, now: DateTime(2026, 2, 1));
      await store.addPastRead(id['Sem data']!);
      await store.reload();
    });
    Map<String, List<String>> by(LibraryQuery q) => {for (final x in q.sections(store.snap, store.snap.books)) x.title: [for (final b in x.books) b.title]};

    test('nos anos, só o que se leu até o fim', () {
      expect(by(const LibraryQuery(sort: LibrarySort.read)).entries.map((e) => '${e.key}: ${e.value.join(', ')}'), [
        'Em andamento: Lendo', '2025: Relido', '2024: Lido 2024', 'Lidos sem data: Sem data', 'Abandonados: Abandonado', 'Ainda não lidos: Por ler', //
      ]);
      expect(by(const LibraryQuery(sort: LibrarySort.read, desc: false)).keys,
          ['2024', '2025', 'Em andamento', 'Lidos sem data', 'Abandonados', 'Ainda não lidos']);
    });

    test('com um ano escolhido, o livro relido fica nele, e não no da última vez', () {
      expect(by(const LibraryQuery(sort: LibrarySort.read, picked: {Facet.readYear: {'2020'}})), {'2020': ['Relido']});
      expect(by(const LibraryQuery(sort: LibrarySort.read, picked: {Facet.readYear: {'2020', '2024'}})), {'2024': ['Lido 2024'], '2020': ['Relido']});
    });

    test('a contagem de cada ano é a de quem aparece nele', () {
      for (final o in const LibraryQuery().options(Facet.readYear, store.snap, store.snap.books)) {
        final l = LibraryQuery(sort: LibrarySort.read, picked: {Facet.readYear: {o.key}}).sections(store.snap, store.snap.books);
        expect((l.single.title, l.single.books.length), (o.key.isEmpty ? 'Lidos sem data' : o.label, o.count));
      }
    });

    test('"Lido em" é o ano em que se leu, e não o em que se largou', () async {
      final b = await book('Largado e lido');
      await store.setStatus(b, BookStatus.reading, now: DateTime(2020, 1, 1));
      await store.setStatus(b, BookStatus.gaveUp, now: DateTime(2020, 2, 1));
      await store.addPastRead(b);
      await store.reload();
      expect(bookBrief(store.snap, store.snap.book(b)!), 'Lido');
    });
  });
}
