// Todas as telas, abertas sobre a biblioteca de exemplo.
import 'dart:convert';
import 'dart:math' as math;

import 'package:biblioteca/features/organize/record_books_page.dart';
import 'package:biblioteca/features/organize/ai_names_page.dart';
import 'package:biblioteca/domain/name_answer.dart';
import 'package:biblioteca/domain/suspect_authors.dart';
import 'package:biblioteca/features/stats/holdings_page.dart';
import 'package:biblioteca/features/settings/developer_page.dart';
import 'package:biblioteca/features/settings/skoob_import_page.dart';
import 'package:biblioteca/features/books/skoob_section.dart';
import 'package:biblioteca/domain/goals.dart';
import 'package:biblioteca/domain/skoob_file.dart';
import 'package:biblioteca/domain/skoob_prompt.dart';
import 'package:biblioteca/domain/snapshot.dart';
import 'package:biblioteca/domain/origin_answer.dart';
import 'package:biblioteca/features/profile/about_page.dart';
import 'package:biblioteca/features/stats/ai_origins_page.dart';
import 'package:biblioteca/core/widgets.dart';
import 'package:biblioteca/core/theme.dart';
import 'package:biblioteca/core/world_map.dart';
import 'package:biblioteca/data/app_database.dart';
import 'package:biblioteca/data/book_repository.dart';
import 'package:biblioteca/features/achievements/medals_page.dart';
import 'package:biblioteca/features/add_book/add_book_sheet.dart';
import 'package:biblioteca/features/add_book/book_search_page.dart';
import 'package:biblioteca/features/books/book_edit_page.dart';
import 'package:biblioteca/features/books/calendar_page.dart';
import 'package:biblioteca/features/books/calendar_share_page.dart';
import 'package:biblioteca/features/books/calendar_year_page.dart';
import 'package:biblioteca/features/books/liking.dart';
import 'package:biblioteca/features/books/random_draw_page.dart';
import 'package:biblioteca/features/recovery/recovery_page.dart';
import 'package:biblioteca/services/recovery.dart';
import 'package:biblioteca/domain/epochs.dart';
import 'package:biblioteca/features/rewind/epoch_art.dart';
import 'package:biblioteca/features/rewind/favorites_page.dart';
import 'package:biblioteca/features/rewind/rewind_page.dart';
import 'package:biblioteca/features/welcome/welcome_page.dart';
import 'package:biblioteca/features/goals/goal_ceremony_page.dart';
import 'package:biblioteca/features/goals/goal_widgets.dart' show HoldToConfirm;
import 'package:biblioteca/features/goals/goals_page.dart';
import 'package:biblioteca/features/goals/plan_page.dart';
import 'package:biblioteca/features/library/library_page.dart';
import 'package:biblioteca/features/goals/plan_widgets.dart' show PlanEditPage;
import 'package:biblioteca/features/feed/feed_card.dart';
import 'package:biblioteca/features/feed/feed_page.dart';
import 'package:biblioteca/features/notes/memorize_page.dart';
import 'package:biblioteca/domain/page_text.dart';
import 'package:biblioteca/features/notes/note_edit_page.dart';
import 'package:biblioteca/features/notes/note_page.dart';
import 'package:biblioteca/features/notes/photo_text_page.dart';
import 'package:biblioteca/features/notes/quote_card_page.dart';
import 'package:biblioteca/features/notes/review_page.dart';
import 'package:biblioteca/features/notes/review_settings.dart';
import 'package:biblioteca/features/library/library_view.dart';
import 'package:biblioteca/features/organize/author_check_page.dart';
import 'package:biblioteca/features/organize/index_page.dart';
import 'package:biblioteca/features/organize/collection_page.dart';
import 'package:biblioteca/features/organize/organize_pages.dart';
import 'package:biblioteca/features/organize/roles_page.dart';
import 'package:biblioteca/features/organize/series_page.dart';
import 'package:biblioteca/core/prefs.dart';
import 'package:biblioteca/features/profile/profile_page.dart';
import 'package:biblioteca/features/settings/backup_page.dart';
import 'package:biblioteca/features/settings/data_sources_page.dart';
import 'package:biblioteca/features/settings/export_page.dart';
import 'package:biblioteca/features/settings/import_page.dart';
import 'package:biblioteca/features/settings/pack_page.dart';
import 'package:biblioteca/features/settings/pack_request_page.dart';
import 'package:biblioteca/services/import/book_pack.dart';
import 'package:biblioteca/features/settings/settings_page.dart';
import 'package:biblioteca/features/settings/themes_page.dart';
import 'package:biblioteca/features/books/book_detail_page.dart';
import 'package:biblioteca/features/books/book_list_page.dart';
import 'package:biblioteca/features/scanner/shelf_scan_page.dart';
import 'package:biblioteca/features/shell/main_shell.dart';
import 'package:biblioteca/features/shelves/labels_page.dart';
import 'package:biblioteca/features/shelves/locator_page.dart';
import 'package:biblioteca/features/shelves/shelf_page.dart';
import 'package:biblioteca/features/shelves/shelves_page.dart';
import 'package:biblioteca/features/shelves/spines.dart';
import 'package:biblioteca/domain/favorites.dart';
import 'package:biblioteca/domain/origins.dart';
import 'package:biblioteca/domain/classes.dart' show CrossAxis;
import 'package:biblioteca/domain/stats.dart';
import 'package:biblioteca/domain/reread.dart';
import 'package:biblioteca/domain/class_answer.dart';
import 'package:biblioteca/features/classes/ai_classes_page.dart';
import 'package:biblioteca/features/classes/class_page.dart';
import 'package:biblioteca/features/classes/class_picker.dart';
import 'package:biblioteca/features/classes/explore_page.dart';
import 'package:biblioteca/features/classes/manage_classes_page.dart';
import 'package:biblioteca/features/stats/language_page.dart';
import 'package:biblioteca/features/stats/ratings_page.dart';
import 'package:biblioteca/features/stats/stats_origins.dart';
import 'package:biblioteca/features/stats/stats_page.dart';
import 'package:book_lookup/book_lookup.dart';
import 'package:drift/drift.dart' show Value;
import 'package:biblioteca/domain/record_answer.dart';
import 'package:biblioteca/features/organize/ai_hub_page.dart';
import 'package:biblioteca/features/organize/ai_records_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:isbn_core/isbn_core.dart' show IsbnAccepted, parseManual;
import 'sample_incoming.dart';
import 'sample_page.dart';
import 'screens.dart';

Future<void> _noClasses(Screens s) async {
  final all = {for (final t in s.store.snap.classes) t.id};
  await s.store.changeTags({for (final b in s.store.snap.books) b.id: (add: const <int>{}, remove: all)});
  await s.store.reload();
}

class TourScreen {
  final String name;
  final Widget Function(Screens s) page;
  final List<double> scroll;

  /// Tema da captura (o padrão, se nulo).
  final String? theme;
  final Future<void> Function(Screens s)? before;
  final Future<void> Function(WidgetTester t, Screens s)? then;

  /// Fontes de dados de mentira (sem isto, o app está sem rede).
  final List<BookMetadataProvider> Function()? sources;

  /// Quem diz se um nome escreveu ou traduziu, também de mentira.
  final AuthorRoles? roles;
  const TourScreen(this.name, this.page, {this.scroll = const [], this.theme, this.before, this.then, this.sources, this.roles});

  Future<void> visit(WidgetTester t, Screens s) async {
    final b = before;
    if (b != null) await t.runAsync(() => b(s));
    await s.show(t, page(s), palette: theme == null ? null : paletteById(theme!));
    await s.shot(t, name);
    for (var i = 0; i < scroll.length; i++) {
      await t.drag(find.byType(Scrollable).first, Offset(0, -scroll[i]));
      await s.settle(t, 3);
      await s.shot(t, '${name}_${i + 2}');
    }
    await then?.call(t, s);
    await s.close(t);
  }
}

int _tag(Screens s, String code) => s.store.snap.allTags.firstWhere((t) => t.code == code).id;

/// Uma resposta com um pouco de tudo: certezas, dúvidas, algo a estranhar, o que
/// sairia e uma sugestão.
ClassAnswers _aiClasses(Screens s) {
  final ids = s.ids;
  return readClassAnswer(s.store.snap, jsonEncode({
    'livros': [
      {'id': ids['Siddhartha'], 'titulo': 'Siddhartha', 'classificacoes': ['Ficção', 'Romance', 'Modernismo', 'Literatura europeia', 'Espiritualidade', 'Religião'], 'duvidas': ['Existência'], 'confianca': 'alta'},
      {'id': ids['A Study in Scarlet'], 'titulo': 'A Study in Scarlet', 'classificacoes': ['Ficção', 'Romance policial', 'Justiça'], 'duvidas': [], 'confianca': 'media'},
      {'id': ids['Candide'], 'titulo': 'Candide', 'classificacoes': ['Ficção', 'Novela', 'Sátira', 'Literatura europeia', 'Realismo', 'Filosofia'], 'duvidas': []},
      {'id': ids['Madame Bovary'], 'titulo': 'Madame Bovary', 'classificacoes': ['Ficção', 'Romance psicológico', 'Realismo', 'Literatura europeia'], 'duvidas': [], 'confianca': 'alta'},
    ],
    'sugestoes': [
      {'nome': 'Adultério', 'dimensao': 'Temas e assuntos', 'motivo': 'central em Madame Bovary', 'livros': [ids['Madame Bovary']]},
    ],
  }), again: true);
}

/// Rola a página até [f] aparecer (com letra grande, os botões descem).
Future<void> _reach(WidgetTester t, Finder f) async {
  for (var i = 0; i < 15 && f.evaluate().isEmpty; i++) {
    await t.dragFrom(const Offset(30, 500), const Offset(0, -260));
    await t.pump(const Duration(milliseconds: 400));
  }
  await t.ensureVisible(f);
  await t.pump(const Duration(milliseconds: 400));
}

/// Uma prateleira com livros em pé, uma pilha ao lado e outra em cima.
Future<void> _lying(Screens s) async {
  final snap = s.store.snap;
  final sh = (snap.shelves.toList()..sort((a, b) => snap.locationsOn(b.id).length.compareTo(snap.locationsOn(a.id).length))).first.id;
  final here = [for (final b in snap.booksOnShelf(sh)) b.id];
  for (final b in snap.books) {
    if (here.length >= 13) break;
    if (snap.locationOf(b.id) == null && b.acquisition != 'none') {
      await s.store.assignLocation(b.id, sh);
      here.add(b.id);
    }
  }
  await s.store.setPoses({
    for (final (i, id) in here.indexed) id: const {4: 'hv', 5: 'hv', 8: 'h', 9: 'h', 10: 'h'}[i],
  });
  await s.store.reload();
}

/// Uma prateleira lida pela metade: livros novos, um da biblioteca, um sem dados.
Future<void> _scanDraft(Screens s) async {
  final shelf = s.store.snap.shelves.first.id;
  await s.store.putSetting(
    'scan.draft.$shelf',
    jsonEncode([
      {'isbn': '9788535914849', 'data': {'title': 'Grande Sertão: Veredas', 'authors': ['João Guimarães Rosa'], 'pages': 560, 'lang': 'pt', 'covers': <String>[]}},
      {'isbn': '9782070360024', 'data': {'title': 'La Chute', 'authors': ['Albert Camus'], 'pages': 152, 'covers': <String>[]}, 'read': true},
      {'id': s.ids['Dom Casmurro']},
      {'isbn': '9783518188279'},
      {'data': {'title': 'Poemas da família', 'authors': <String>[], 'covers': <String>[]}},
    ]),
  );
  await s.store.reload();
}

/// O mesmo, dentro de uma folha já aberta.
Future<void> _reachIn(WidgetTester t, Finder f) async {
  await t.ensureVisible(f);
  await t.pump(const Duration(milliseconds: 400));
}

/// Fecha a folha aberta, seja qual for a altura dela.
Future<void> _closeSheet(WidgetTester t) async => t.state<NavigatorState>(find.byType(Navigator).last).pop();

/// Onde está um país no mapa que aparece na tela.
Offset onMap(WidgetTester t, String code) {
  final box = t.getRect(find.byType(WorldMapView).first), m = WorldMap.ready!;
  return box.topLeft + (m.countries[code]!.center - WorldMapView.core.topLeft) * (box.width / WorldMapView.core.width);
}

/// A lista do ano passa a não ter ordem.
/// Dois livros com histórico do Skoob, e um arquivo com um livro certo, um talvez
/// repetido, um que não está na biblioteca e um com registros a menos.
Future<void> _fromSkoob(Screens s) async {
  final x = readSkoobFile(kSkoobExample);
  await s.store.importSkoob({s.ids['Dom Casmurro']!: x.books[0].records, s.ids['A Hora da Estrela']!: x.books[1].records}, hash: x.hash);
}

const _skoobFile = """
{"formato":"biblio-skoob","versao":1,"total_de_livros":4,"livros":[
 {"titulo":"Dom Casmurro","autor":"Machado de Assis","total_de_registros":2,"registros":[
  {"data":"2019-02-10","pagina":84,"comentario":"Os olhos de ressaca!!! Reli o cap","incompleto":true},{"data":"2019-02-12","pagina":120,"comentario":"Capitu 😮"}]},
 {"titulo":"O Cortiço","autor":"Aluísio Azevedo","total_de_registros":1,"registros":[{"data":"2018-05-02","percentual":40,"reacao":"👏","comentario":"Que abertura!"}]},
 {"titulo":"Cem anos","autor":"","total_de_registros":1,"registros":[{"pagina":30}]},
 {"titulo":"Vidas Secas","autor":"Graciliano Ramos","total_de_registros":9,"registros":[{"data":"2017-08-20","pagina":60,"comentario":"Baleia."}]}]}
""";

Future<void> _freeList(Screens s) async {
  final y = DateTime.now().year;
  await s.store.setYearGoalList(y, s.store.yearGoal(y)!.bookIds, free: true);
  await s.store.reload();
}

(String, PhotoText)? _photo;

/// Onde está, na tela, uma palavra da foto de exemplo.
Offset _onPhoto(WidgetTester t, String word) {
  final text = _photo!.$2;
  final box = t.getRect(find.byWidgetPredicate((w) => w is CustomPaint && w.painter.runtimeType.toString() == '_MarkPainter'));
  return box.topLeft + text.words.firstWhere((w) => w.text == word).box.center * (box.width / text.size.width);
}

/// As fontes do app, cada uma num estado.
List<BookMetadataProvider> _sources() => [
      GoogleBooksProvider(MockClient((_) async => http.Response('{"error":{"details":[{"reason":"API_KEY_INVALID"}]}}', 400))),
      FakeSource.found('google_volume'),
      FakeSource.found('google_feed'),
      FakeSource.gives('open_library', const ProviderRateLimited('open_library', retryAfter: Duration(minutes: 5))),
      FakeSource.found('brasil_api'),
      FakeSource.gives('dnb', const ProviderNotFound('dnb')),
      FakeSource.gives('bnf', const ProviderNetworkError('bnf', 'tempo esgotado')),
      FakeSource.found('k10plus'),
    ];

/// Só estas duplas assinam edições de fora do Brasil.
AuthorRoles _roles() => AuthorRoles(MockClient((r) async {
      final q = r.url.queryParameters['q']!;
      final names = [for (final m in RegExp('inauthor:"([^"]+)"').allMatches(q)) m[1]!];
      final n = names.length == 1 || q.contains('Pratchett') || q.contains('Robinson') ? 8 : 0;
      return http.Response.bytes(
          utf8.encode('<feed xmlns="http://www.w3.org/2005/Atom" xmlns:dc="http://purl.org/dc/terms">'
              '${[for (var i = 0; i < n; i++) '<entry><id>v$i</id>${names.map((a) => '<dc:creator>$a</dc:creator>').join()}<dc:language>en</dc:language><dc:title>T$i</dc:title></entry>'].join()}</feed>'),
          200);
    }));

/// Busca pelo nome com edições em vários idiomas (o alemão não acha nada).
BookSearch _search() {
  String entry(String title, String by, String lang, int year, String publisher, String isbn, {String? sub}) =>
      '<entry><id>http://www.google.com/books/feeds/volumes/$isbn</id><dc:creator>$by</dc:creator><dc:date>$year</dc:date>'
      '<dc:format>${300 + year % 90} pages</dc:format><dc:identifier>ISBN:$isbn</dc:identifier><dc:language>$lang</dc:language>'
      '<dc:publisher>$publisher</dc:publisher><dc:title>$title</dc:title>${sub == null ? '' : '<dc:title>$sub</dc:title>'}</entry>';
  final all = [
    entry('1984', 'George Orwell', 'en', 2013, 'HarperCollins', '9780547249643'),
    entry('1984', 'George Orwell', 'pt-BR', 2009, 'Companhia das Letras', '9788535914849'),
    entry('1984', 'George Orwell', 'fr', 2018, 'Gallimard', '9782072730030'),
    entry('1984', 'George Orwell', 'pt-BR', 2021, 'Antígona', '9789897843532', sub: 'edição ilustrada'),
    entry('1984', 'George Orwell', 'es', 2021, 'Debolsillo', '9786587921877'),
    entry('The Ministry of Truth', 'Dorian Lynskey', 'en', 2019, 'Doubleday', '9780385544054', sub: 'the biography of Orwell’s 1984'),
  ];
  return BookSearch(
    MockClient((r) async => http.Response.bytes(
        utf8.encode(r.url.host == 'openlibrary.org'
            ? '{"docs":[]}'
            : '<feed xmlns="http://www.w3.org/2005/Atom" xmlns:dc="http://purl.org/dc/terms">'
                '${(r.url.queryParameters['q'] ?? '').contains('eine') ? '' : all.join()}</feed>'),
        200)),
    google: GoogleBooksProvider(MockClient((_) async => http.Response('', 429))),
  );
}

/// Quatro livros com o autor que uma fonte errou, já conferidos com as outras.
Future<void> _wrongAuthors(Screens s) async {
  final repo = BookRepository(s.db);
  var checks = const AuthorChecks();
  for (final (title, was, authors, helpers) in const [
    ('Grande sertão: veredas', 'Raphael Montes', ['João Guimarães Rosa'], <String>[]),
    ('Absalão, Absalão!', 'Raphael Montes', ['William Faulkner'], ['Celso Mauro Paciornik']),
    ('O duplo', 'Фёдор Достоевский', ['Fiódor Dostoiévski'], ['Paulo Bezerra']),
    ('Um livro sem dono', 'Raphael Montes', <String>[], <String>[]),
  ]) {
    final id = await repo.insert(BookDraft(isbn13: null, title: title, authors: [was], languageCode: 'pt', status: MetadataStatus.complete));
    checks = checks.propose(AuthorFix(bookId: id, title: title, was: [was], authors: authors, translators: helpers));
  }
  await s.store.putSetting(AuthorChecks.key, checks.write());
  await s.store.reload();
}

/// Um diário com páginas, porcentagens e comentários.
/// Favoritos com cinco livros e um ranking com sete.
Future<void> _ranked(Screens s) async {
  final read = [for (final b in s.store.snap.books) if (b.rating != null) b.id];
  await s.store.setFavorite(read.take(5), true);
  final id = await s.store.createCollection('Romances da vida');
  await s.store.addBooksToCollection(id, read.reversed.take(7));
  await s.store.setCollectionRanked(id, true);
  await s.store.reload();
}

Future<void> _writtenDiary(Screens s) async {
  final id = s.ids['Der Steppenwolf']!, now = DateTime.now();
  for (final (i, page, mood) in const [(0, 72, 3), (1, 76, 2), (2, 80, 4)]) {
    await s.store.setCurrentPage(id, page, now: now.subtract(Duration(days: 5 - i)), mood: mood);
  }
  await s.store.setCurrentPage(id, 85,
      now: now.subtract(const Duration(days: 1, hours: 5)), comment: 'O tratado muda o livro inteiro: até aqui eu achava que ele falava só da solidão.', mood: 5);
  await s.store.setCurrentPage(id, 0, percent: 42, now: now.subtract(const Duration(hours: 3)), comment: 'Continuei no Kindle. Hermine é um espelho?', mood: 4);
  await s.store.reload();
}

/// A resposta de uma IA aos livros sem país ou ano, com um duvidoso.
OriginAnswers _aiAnswer(Screens s) => readOriginAnswer(
    s.store.snap,
    [
      for (final (i, b) in withoutOrigin(s.store.snap).indexed)
        '{"id": ${b.id}, "titulo": "${b.title}", "pais": "GB", "ano": ${const [1887, 1890, 1902][i]}, "confianca": "${i == 0 ? 'media' : 'alta'}"}',
    ].join());

/// Fichas a completar: uma série nova, um título a arrumar e um livro duvidoso.
RecordAnswers _aiRecords(Screens s) {
  final l = booksToOrganize(s.store.snap, RecordTopic.values.toSet(), all: true);
  return readRecordAnswer(s.store.snap, review: true, jsonEncode([
    for (final (i, b) in l.take(7).indexed)
      {
        'id': b.id,
        'titulo': b.title,
        if (i < 3) ...{'serie': 'Ciclo Inventado da Montanha', 'volume': 3 - i},
        if (i == 1) 'titulo_certo': b.title.split(' ').last,
        'traducao': ['Fulana de Tal'],
        'paginas': 200 + i * 31,
        if (i > 4) 'editora': 'Editora Inventada',
        'confianca': i == 5 ? 'baixa' : 'alta',
      },
  ]));
}

/// A resposta de uma revisão: o primeiro muda de país, o segundo de ano, o terceiro é duvidoso.
OriginAnswers _aiReview(Screens s) {
  final l = [for (final b in s.store.snap.books) if (b.originCountry != null && b.originalYear != null) b];
  Map<String, Object?> row(int i, String? country, int year, String trust) =>
      {'id': l[i].id, 'titulo': l[i].title, 'pais': country, 'ano': year, 'confianca': trust};
  return readOriginAnswer(s.store.snap, review: true, jsonEncode([
    row(0, 'AO', l[0].originalYear!, 'alta'),
    row(1, l[1].originCountry, l[1].originalYear! - 3, 'alta'),
    row(2, 'AR', l[2].originalYear!, 'baixa'),
    row(3, l[3].originCountry, l[3].originalYear!, 'alta'),
  ]));
}

/// Um livro que entrou só com o ISBN.
Future<void> _onlyIsbn(Screens s) async {
  await s.flow.saveWithIsbnOnly((parseManual('9788535914849') as IsbnAccepted).isbn);
  await s.store.reload();
}

/// Fonte que tem a ficha inteira do livro.
final _full = FakeSource('brasil_api', (id, i) async => ProviderFound(id,
    BookMetadata.from(id, i,
        title: 'Grande Sertão: Veredas', authors: const ['João Guimarães Rosa'], publisher: 'Companhia das Letras',
        publishedYear: 2019, pageCount: 560, languageCode: 'pt', format: 'print',
        description: 'Riobaldo, jagunço aposentado, conta a sua vida a um visitante: as guerras do sertão, o pacto e Diadorim.'), ''));

/// A folha de cadastro, aberta como o leitor a abre.
class _Cadastro extends StatelessWidget {
  final String isbn;
  const _Cadastro(this.isbn);
  @override
  Widget build(BuildContext context) => Scaffold(
        body: Center(
          child: TextButton(
            onPressed: () => showAddBookSheet(context, (parseManual(isbn) as IsbnAccepted).isbn, onAnother: (_) {}),
            child: const Text('Cadastrar'),
          ),
        ),
      );
}

/// Calendário e relógio do Android com as cores do tema.
class _Pickers extends StatelessWidget {
  const _Pickers();
  @override
  Widget build(BuildContext context) => Scaffold(
        body: Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextButton(
              onPressed: () => showDatePicker(
                  context: context, initialDate: DateTime(2026, 12, 15), firstDate: DateTime(1920), lastDate: DateTime(2027), helpText: 'Data de término'),
              child: const Text('data'),
            ),
            TextButton(
              onPressed: () => showTimePicker(context: context, initialTime: const TimeOfDay(hour: 20, minute: 0)),
              child: const Text('hora'),
            ),
          ]),
        ),
      );
}

int _noteAt(Screens s, String part) => s.store.snap.notes.indexWhere((n) => n.body.contains(part));

Future<void> _pickFive(Screens s) async {
  final y = DateTime.now().year;
  final l = favoriteCandidates(s.store.snap, y).reversed.take(5);
  await s.store.setReaderName('Ana Clara');
  await s.store.setFavorites(y, [for (final b in l) b.id]);
  await s.store.reload();
}

/// Leituras de anos atrás: só com um antes há o que ler pela primeira vez.
Future<void> _readBefore(Screens s) async {
  final y = DateTime.now().year;
  await s.store.setReaderName('Ana Clara');
  for (final (i, t) in ['Memórias Póstumas de Brás Cubas', 'Grande Sertão: Veredas', 'Ensaio sobre a Cegueira', 'Pride and Prejudice', 'Der Prozess'].indexed) {
    await s.store.setStatus(s.ids[t]!, BookStatus.done, now: DateTime(y - 1, 3 + i, 10));
  }
  await s.store.reload();
}

/// Os dois exemplares, um Gostômetro que virou e uma releitura.
Future<void> _yearExtras(Screens s) async {
  final y = DateTime.now().year, store = s.store;
  Future<void> digital(String t, String acquisition, String? medium) async {
    final id = s.ids[t]!;
    await store.updateBook(id, BooksCompanion(digital: const Value('kindle'), acquisition: Value(acquisition)));
    if (medium != null) {
      await (store.db.update(store.db.reads)..where((r) => r.bookId.equals(id))).write(ReadsCompanion(medium: Value(medium)));
    }
  }

  for (final t in ['Candide', 'Dubliners', 'Frankenstein', 'The Sign of Four', 'Mensagem']) {
    await digital(t, 'none', null);
  }
  await digital('Dom Casmurro', 'owned', 'both');
  await digital('La Peste', 'owned', 'both');
  final path = store.snap.sessionsOf(s.ids['O Cortiço']!).toList()..sort((a, b) => a.startedAt.compareTo(b.startedAt));
  for (final (i, x) in path.indexed) {
    await store.setSessionMood(x, i == path.length - 1 ? 5 : const [2, 1, 3, 2, 4, 3, 4][i % 7]);
  }
  await store.addPastRead(s.ids['Vidas Secas']!, finishedAt: DateTime(y - 6, 5, 3));
  final old = store.snap.readsOf(s.ids['Vidas Secas']!);
  await store.reload();
  final first = store.snap.readsOf(s.ids['Vidas Secas']!).firstWhere((r) => !old.any((o) => o.id == r.id));
  await (store.db.update(store.db.reads)..where((r) => r.id.equals(first.id))).write(const ReadsCompanion(rating: Value(3)));
  await _readBefore(s);
}

/// Anda até o quadro que mostra [text] e o fotografa inteiro.
Future<void> _scene(WidgetTester t, Screens s, String text, String name) async {
  for (var i = 0; i < 34 && find.textContaining(text).evaluate().isEmpty; i++) {
    await t.tapAt(const Offset(300, 420));
    await t.pump();
    await t.pump(const Duration(milliseconds: 900));
    await t.pump();
  }
  expect(find.textContaining(text), findsWidgets);
  for (var i = 0; i < 20; i++) {
    await t.pump(const Duration(milliseconds: 250));
  }
  await s.shot(t, name);
}

final tourScreens = <TourScreen>[
  TourScreen('epocas_arte', (_) => Scaffold(
        body: GridView.count(crossAxisCount: 2, childAspectRatio: 1.32, children: [
          for (final e in Epoch.values) ColoredBox(color: epochInk(e).sky, child: CustomPaint(painter: EpochPainter(e, 1))),
        ]),
      ), scroll: [560, 560]),
  TourScreen('retro_novas', (_) => RewindPage(year: DateTime.now().year, now: DateTime(DateTime.now().year, 12, 20)), before: _yearExtras, then: (t, s) async {
    await t.tap(find.byTooltip('Pausar'));
    await _scene(t, s, 'Papel e tela', 'retro_exemplares');
    await _scene(t, s, 'Pelo que leu, você é', 'retro_epoca');
    await _scene(t, s, 'que conquistou você', 'retro_virada');
    await _scene(t, s, 'Um reencontro', 'retro_reencontro');
  }),
  TourScreen('leitura_em_serie', (s) => ShelfScanPage(shelfId: s.store.snap.shelves.first.id), before: _scanDraft, then: (t, s) async {
    await t.tap(find.text('Conferir'));
    await s.settle(t, 6);
    await s.shot(t, 'leitura_em_serie_conferir');
    await t.drag(find.byType(Scrollable).first, const Offset(0, -500));
    await s.settle(t, 3);
    await s.shot(t, 'leitura_em_serie_conferir_2');
  }),
  TourScreen('inicio_bordo', (_) => const MainShell(), theme: 'bordeaux'),
  TourScreen('inicio_azulejo', (_) => const MainShell(), theme: 'azulejo'),
  TourScreen('inicio_cordel', (_) => const MainShell(), theme: 'cordel'),
  TourScreen('inicio_ceu', (_) => const MainShell(), theme: 'stars'),
  TourScreen('inicio_vitral', (_) => const MainShell(), theme: 'vitral'),
  TourScreen('inicio', (_) => const MainShell(), scroll: [760, 760, 900]),
  TourScreen('livro_lendo', (s) => BookDetailPage(bookId: s.ids['Crime e Castigo']!), scroll: [700, 700]),
  TourScreen('diario', (s) => BookDetailPage(bookId: s.ids['Der Steppenwolf']!), before: _writtenDiary, then: (t, s) async {
    final open = find.textContaining('Abrir o diário');
    await _reach(t, open);
    await Scrollable.ensureVisible(t.element(open), alignment: .9);
    await s.settle(t, 2);
    await s.shot(t, 'diario_ficha');
    await t.tap(open);
    await s.settle(t, 6);
    await s.shot(t, 'diario_pagina');
  }),
  TourScreen('progresso', (s) => BookDetailPage(bookId: s.ids['Der Steppenwolf']!), before: _writtenDiary, then: (t, s) async {
    await t.tap(find.text('Atualizar progresso'));
    await s.settle(t, 5);
    await s.shot(t, 'progresso_folha');
    await t.tap(find.byTooltip('Estou adorando').last);
    await t.tap(find.text('Adicionar comentário'));
    await s.settle(t, 4);
    await t.enterText(find.byType(TextField).last, 'O teatro mágico, enfim. Preciso reler este capítulo com calma.');
    await s.settle(t, 2);
    await s.shot(t, 'progresso_comentario');
  }),
  TourScreen('livro_lido', (s) => BookDetailPage(bookId: s.ids['Dom Casmurro']!), scroll: [700]),
  TourScreen('lista', (_) => const BookListPage(filter: BookFilter(), title: 'Minha biblioteca')),
  TourScreen('biblioteca', (_) => const MainShell(), then: (t, s) async {
    await t.tap(find.text('Biblioteca').last);
    await s.settle(t);
    await s.shot(t, 'biblioteca');
    await t.longPress(find.byType(BookCell).first);
    await s.settle(t, 2);
    await s.shot(t, 'biblioteca_selecao');
    await t.tap(find.byTooltip('Sair da seleção'));
    await s.settle(t, 2);
    await t.tap(find.byTooltip('Filtrar'));
    await s.settle(t, 3);
    await s.shot(t, 'biblioteca_filtros');
  }),
  // Em ordem de leitura: os anos sob a situação, e um marcado.
  for (final theme in ['biblio', 'night'])
    TourScreen('biblioteca_leitura_$theme', (_) => const Scaffold(body: LibraryPage()), theme: theme, before: (s) async {
      await s.store.setLibrarySort('read:desc');
      final now = DateTime.now();
      for (final (i, b) in s.store.snap.books.where((b) => s.store.snap.statusOf(b) == BookStatus.notStarted).take(5).toList().indexed) {
        await s.store.addPastRead(b.id, finishedAt: DateTime(now.year - 1 - i, 5, 9, 12));
      }
    }, then: (t, s) async {
      await t.tap(find.byWidgetPredicate((w) => w is FilterChip && '${w.key}'.contains('ano ')).first);
      await s.settle(t);
      await s.shot(t, 'biblioteca_leitura_${theme}_ano');
    }),
  // A guia Metas: o ano que vem, e um que passou.
  for (final theme in ['biblio', 'night'])
    TourScreen('biblioteca_metas_$theme', (_) => const Scaffold(body: LibraryPage()), theme: theme, before: (s) async {
      final y = DateTime.now().year;
      final ids = [for (final b in s.store.snap.books) if (s.store.snap.readsOf(b.id).isEmpty) b.id];
      for (final (year, from, n, goal) in [(y - 1, 0, 8, 10), (y + 1, 4, 9, 11)]) {
        await s.store.putSetting('goal_yearly_books_$year', '$goal');
        await s.store.putSetting('goal_yearly_list_$year', ids.skip(from).take(n).join(','));
      }
      for (final (i, id) in ids.take(4).indexed) {
        await s.store.addPastRead(id, finishedAt: DateTime(y - 1, 2 + 2 * i, 9, 12));
      }
    }, then: (t, s) async {
      Future<void> go(Finder f) async {
        await t.tap(f);
        await s.settle(t, 8);
      }

      final y = DateTime.now().year;
      await s.shot(t, 'biblioteca_guias_$theme');
      await t.dragUntilVisible(find.byKey(const ValueKey('metas'), skipOffstage: false), find.byWidgetPredicate((w) => w is FilterChip).first, const Offset(-60, 0));
      await s.settle(t, 2);
      await go(find.byKey(const ValueKey('metas'), skipOffstage: false));
      await s.shot(t, 'biblioteca_metas_$theme');
      await go(find.byKey(ValueKey('meta ${y + 1}')));
      await s.shot(t, 'biblioteca_metas_${theme}_proxima');
      await go(find.textContaining('Ir aos'));
      await s.shot(t, 'biblioteca_metas_${theme}_livros');
      // Com letra larga, o ano que passou está mais adiante na faixa.
      final last = find.byKey(ValueKey('meta ${y - 1}'));
      await t.scrollUntilVisible(last, 120, scrollable: find.ancestor(of: find.byKey(ValueKey('meta ${y + 1}')), matching: find.byType(Scrollable)).first);
      await s.settle(t, 2);
      await go(last);
      await s.shot(t, 'biblioteca_metas_${theme}_passada');
      await go(find.textContaining('Ir aos'));
      await s.shot(t, 'biblioteca_metas_${theme}_passada_livros');
    }),
  // As estrelas: paradas, sob o dedo e ao dar a nota.
  for (final theme in ['biblio', 'night'])
    TourScreen('estrelas_$theme', (_) => const _StarSheet(), theme: theme, then: (t, s) async {
      final box = t.getRect(find.byKey(const ValueKey('estrelas')));
      final g = await t.startGesture(box.centerLeft + const Offset(10, 0));
      await g.moveBy(const Offset(30, 0));
      await g.moveTo(box.centerLeft + Offset(box.width * .68, 0));
      for (var i = 0; i < 12; i++) {
        await t.pump(const Duration(milliseconds: 16));
      }
      await s.shot(t, 'estrelas_${theme}_dedo');
      await g.moveTo(box.centerRight - const Offset(4, 0));
      await g.up();
      for (var i = 0; i < 17; i++) {
        await t.pump(const Duration(milliseconds: 16));
      }
      await s.shot(t, 'estrelas_${theme}_cinco');
      await s.settle(t);
    }),
  for (final v in ['list', 'spines'])
    TourScreen('lista_$v', (_) => const BookListPage(filter: BookFilter(), title: 'Minha biblioteca'),
        before: (s) => s.store.setLibraryView(v)),
  TourScreen('indices', (_) => const IndexPage()),
  TourScreen('estantes', (_) => const ShelvesPage(), scroll: [500]),
  TourScreen('estante', (s) => BookcasePage(bookcaseId: s.store.snap.bookcases.first.id), then: (t, s) async {
    await t.tap(find.text('Prateleiras'));
    await s.settle(t);
    await s.shot(t, 'estante_forma');
    await t.tap(find.byTooltip('Mais uma coluna'));
    await s.settle(t);
    await t.tap(find.textContaining('Salvar com'));
    await s.settle(t);
    await s.shot(t, 'estante_tres');
  }),
  TourScreen('estante_sem_letra', (s) => BookcasePage(bookcaseId: s.store.snap.bookcases.last.id), then: (t, s) async {
    await t.tap(find.text('Prateleiras'));
    await s.settle(t);
    await t.tap(find.byTooltip('Mais uma coluna'));
    await s.settle(t);
    await s.shot(t, 'estante_sem_letra_forma');
  }),
  TourScreen('estante_nova', (s) => const ShelvesPage(), then: (t, s) async {
    await t.tap(find.text('Nova estante'));
    await s.settle(t);
    await s.shot(t, 'estante_nova_forma');
  }),
  TourScreen('estante_deitados', (s) => BookcasePage(bookcaseId: s.store.snap.bookcases.first.id), before: _lying, then: (t, s) async {
    final sh = s.store.snap.shelves.firstWhere((x) => s.store.snap.hasLying(x.id));
    await s.show(t, ShelfPage(shelfId: sh.id));
    await s.settle(t);
    await s.shot(t, 'prateleira_deitados');
    final g = await t.startGesture(t.getCenter(find.byType(BookSpine).first));
    await t.pump(const Duration(milliseconds: 500));
    await g.moveBy(const Offset(60, -10));
    await t.pump(const Duration(milliseconds: 60));
    await g.moveBy(const Offset(40, 0));
    await s.settle(t, 2);
    await s.shot(t, 'prateleira_arrastando');
    await g.up();
    await s.settle(t, 6);
    await s.shot(t, 'prateleira_arrastado');
    await t.pump(const Duration(seconds: 8));
    await s.settle(t, 2);
    await t.tap(find.byTooltip('Mais opções da prateleira'));
    await s.settle(t);
    await t.tap(find.textContaining('Livros deitados'));
    await s.settle(t);
    await s.shot(t, 'prateleira_poses');
    await _closeSheet(t);
    await s.settle(t);
    await t.tap(find.text('Arrumar por…'));
    await s.settle(t);
    await s.shot(t, 'prateleira_arrumar');
    await _closeSheet(t);
    await s.settle(t);
    await t.tap(find.byType(BookSpine).first);
    await s.settle(t);
    await s.shot(t, 'prateleira_livro');
    await _reachIn(t, find.text('Cor da lombada'));
    await t.tap(find.text('Cor da lombada'));
    await s.settle(t);
    await s.shot(t, 'cor_lombada');
  }),
  TourScreen('prateleira', (s) => ShelfPage(shelfId: s.store.snap.shelves.first.id), then: (t, s) async {
    await t.tap(find.text('Pôr livros'));
    await s.settle(t);
    await s.shot(t, 'por_livros');
  }),
  TourScreen('etiquetas', (_) => const LabelsPage(), then: (t, s) async {
    await t.tap(find.textContaining('Cartão'));
    await s.settle(t, 2);
    await s.shot(t, 'etiquetas_cartao');
  }),
  TourScreen('localizador', (_) => const LocatorPage(), then: (t, s) async {
    await t.enterText(find.byType(TextField), 'machado');
    await s.settle(t);
    await s.shot(t, 'localizador_achado');
  }),
  TourScreen('estatisticas', (_) => const StatsPage(), scroll: [800, 800, 800]),
  TourScreen('estatisticas_mes', (_) => const StatsPage(), then: (t, s) async {
    await t.tap(find.text('${DateTime.now().year}').first);
    await s.settle(t);
    await s.shot(t, 'estatisticas_periodo');
    final m = find.widgetWithText(ActionChip, 'Dezembro');
    await t.ensureVisible(m);
    await s.settle(t, 2);
    await t.tap(m);
    await s.settle(t);
    await s.shot(t, 'estatisticas_mes');
  }),
  TourScreen('estatisticas_todos', (_) => const StatsPage(), then: (t, s) async {
    await t.tap(find.text('${DateTime.now().year}').first);
    await s.settle(t);
    final all = find.text('Ver todos os anos');
    await t.ensureVisible(all);
    await s.settle(t, 2);
    await t.tap(all);
    await s.settle(t);
    await s.shot(t, 'estatisticas_todos');
  }),
  TourScreen('origens', (_) => const StatsPage(start: StatsSection.origins), then: (t, s) async {
    await t.tapAt(onMap(t, 'BR'));
    await s.settle(t, 3);
    await s.shot(t, 'origens_brasil');
    await _reach(t, find.byType(BookTimeline));
    await s.shot(t, 'origens_tempo');
    await t.tap(find.bySemanticsLabel(RegExp(r'^Anos 1920')));
    await s.settle(t, 4);
    await t.drag(find.byType(Scrollable).first, const Offset(0, -300));
    await s.settle(t, 2);
    await s.shot(t, 'origens_epoca');
  }),
  TourScreen('continentes', (_) => const StatsPage(start: StatsSection.origins), then: (t, s) async {
    await _reach(t, find.text('Continentes'));
    await t.tap(find.text('Continentes'));
    await s.settle(t, 3);
    await s.shot(t, 'continentes');
  }),
  TourScreen('notas_medias', (s) => RatingsPage(books: {for (final b in s.store.snap.books) b.id}, period: 'Todos os anos'), then: (t, s) async {
    await _reach(t, find.text('Época'));
    await t.tap(find.text('Época'));
    await s.settle(t, 3);
    await s.shot(t, 'notas_epoca');
  }),
  TourScreen('releitura', (_) => const StatsPage(), before: (s) async {
    for (final (title, r) in [('Dom Casmurro', Reread.again), ('L’Étranger', Reread.again), ('La Peste', Reread.again), ('Candide', Reread.never), ('Siddhartha', Reread.never)]) {
      await s.store.setReread(s.ids[title]!, r);
    }
  }, then: (t, s) async {
    await _reach(t, find.text('Vontade de reler'));
    await s.shot(t, 'releitura');
  }),
  TourScreen('mapa', (s) => WorldMapPage(origins: originsOf(s.store.snap, const DateRange.all()), title: 'O mundo que você leu', about: (l) => '${l.length} livros lidos')),
  TourScreen('mapa_escuro', (_) => const StatsPage(start: StatsSection.origins), theme: 'night'),
  TourScreen('preencher_origens', (_) => const StatsPage(start: StatsSection.origins), then: (t, s) async {
    await t.tap(find.textContaining('sem país ou ano').first);
    await s.settle(t, 6);
    await s.shot(t, 'preencher_origens_lista');
  }),
  TourScreen('num_temas', (_) => const StatsPage(start: StatsSection.themes), scroll: [600, 600, 600, 700]),
  TourScreen('num_temas_tudo', (_) => const StatsPage(start: StatsSection.themes), theme: 'lamp', then: (t, s) async {
    await t.tap(find.text('Toda a biblioteca'));
    await s.settle(t, 3);
    await s.shot(t, 'num_temas_tudo_2');
    await _reach(t, find.byType(DropdownButtonFormField<CrossAxis>).first);
    await t.tap(find.byType(DropdownButtonFormField<CrossAxis>).last);
    await s.settle(t, 3);
    await t.tap(find.text('Século').last);
    await s.settle(t, 3);
    await s.shot(t, 'num_temas_tudo_cruzar');
  }),
  TourScreen('num_temas_vazio', (_) => const StatsPage(start: StatsSection.themes), before: _noClasses),
  TourScreen('explorar', (_) => const ExplorePage(), then: (t, s) async {
    await t.tap(find.text('Tema'));
    await s.settle(t, 3);
    await s.shot(t, 'explorar_tema');
    await _reach(t, find.widgetWithText(FilterChip, 'Memória  5'));
    await t.tap(find.widgetWithText(FilterChip, 'Memória  5'));
    await s.settle(t, 4);
    await s.shot(t, 'explorar_combinar');
  }),
  TourScreen('meta_temas', (_) => ReadingPlanPage(year: DateTime.now().year, start: PlanPart.portrait), then: (t, s) async {
    await _reach(t, find.text('O mapa desta meta'));
    await s.shot(t, 'meta_temas_2');
  }),
  TourScreen('biblioteca_classe', (_) => const Scaffold(body: LibraryPage()), then: (t, s) async {
    await t.enterText(find.byType(TextField).first, 'memó');
    await s.settle(t, 3);
    await s.shot(t, 'biblioteca_classe_2');
    await t.tap(find.widgetWithIcon(ActionChip, Icons.category_outlined).first);
    await s.settle(t, 3);
    await s.shot(t, 'biblioteca_classe_3');
    await t.tap(find.byTooltip('Filtrar'));
    await s.settle(t, 5);
    await _reach(t, find.textContaining('Ver as '));
    await t.tap(find.textContaining('Ver as '));
    await s.settle(t, 5);
    await s.shot(t, 'biblioteca_classe_4');
  }),
  TourScreen('explorar_vazio', (_) => const ExplorePage(), before: _noClasses),
  TourScreen('a_classificar', (_) => const ToClassifyPage()),
  TourScreen('classificacao', (s) => ClassPage(ids: {_tag(s, 'solidao')}), scroll: [600, 700]),
  TourScreen('classificacao_ampla', (s) => ClassPage(ids: {_tag(s, 'poesia')})),
  TourScreen('combinacao', (s) => ClassPage(ids: {_tag(s, 'memoria'), _tag(s, 'l_brasileira')})),
  TourScreen('classificar', (s) => ClassifyPage(bookId: s.ids['Siddhartha']!), then: (t, s) async {
    await t.enterText(find.byType(TextField).first, 'relig');
    await s.settle(t, 3);
    await s.shot(t, 'classificar_busca');
  }),
  TourScreen('livro_classes', (s) => BookDetailPage(bookId: s.ids['Grande Sertão: Veredas']!), then: (t, s) async {
    await _reach(t, find.text('Classificações'));
    await s.shot(t, 'livro_classes_2');
  }),
  TourScreen('administrar', (_) => const ManageClassesPage(), before: (s) async {
    await s.store.saveTag(id: _tag(s, 'microconto'), name: 'Microconto', categoryId: s.store.snap.allTags.firstWhere((t) => t.code == 'conto').categoryId, hidden: true);
    await s.store.reload();
  }, then: (t, s) async {
    await t.tap(find.text('Gênero'));
    await s.settle(t, 3);
    await s.shot(t, 'administrar_genero');
    await t.tap(find.text('Soneto'));
    await s.settle(t, 5);
    await s.shot(t, 'administrar_editar');
  }),
  TourScreen('ia_classes', (_) => const AiClassesPage(), then: (t, s) async {
    await t.tap(find.textContaining('Avaliar de novo'));
    await s.settle(t, 3);
    await s.shot(t, 'ia_classes_de_novo');
  }),
  TourScreen('ia_classes_conferir', (s) => CheckClassesPage(answers: _aiClasses(s)), scroll: [600, 500]),
  TourScreen('sobre', (_) => const AboutPage(), scroll: [700]),
  TourScreen('ia', (_) => const AiOriginsPage()),
  TourScreen('organizar_ia', (_) => const AiHubPage(), scroll: [500]),
  TourScreen('organizar_fichas', (_) => const AiRecordsPage(), scroll: [500]),
  TourScreen('organizar_meta', (s) => AiRecordsPage(scope: (ids: {...s.store.yearGoal(DateTime.now().year)!.bookIds}, title: 'Arrumar a meta de ${DateTime.now().year}'))),
  TourScreen('organizar_livros', (_) => RecordBooksPage(topics: RecordTopic.values.toSet())),
  TourScreen('organizar_nomes', (_) => const AiNamesPage()),
  TourScreen('organizar_nomes_conferir', (s) => CheckNamesPage([
        for (final (i, e) in nameCounts(s.store.snap, NameKind.person).entries.take(3).indexed)
          NameFix(NameKind.person, e.key, i < 2 ? 'Nome Inventado da Autora' : 'Outro Nome', e.value, doubts: [if (i == 2) 'Os nomes não se parecem']),
        for (final e in nameCounts(s.store.snap, NameKind.publisher).entries.take(1)) NameFix(NameKind.publisher, e.key, 'Editora Inventada', e.value),
      ])),
  TourScreen('reler_meta', (s) => Scaffold(body: Center(child: RereadChoice(s.store.snap.books.first.id))), before: (s) => s.store.setReread(s.store.snap.books.first.id, Reread.again), then: (t, s) async {
    await t.tap(find.byIcon(Icons.flag_outlined));
    await s.settle(t, 4);
    await s.shot(t, 'reler_meta_2');
  }),
  TourScreen('organizar_conferir', (s) => CheckRecordsPage(answers: _aiRecords(s)), scroll: [500, 600], then: (t, s) async {
    await t.tap(find.byTooltip('Corrigir').first);
    await s.settle(t, 3);
    await s.shot(t, 'organizar_corrigir');
  }),
  TourScreen('ia_rever_tags', (_) => const AiClassesPage.review()),
  TourScreen('ia_rever_tags_conferir', (s) => CheckClassesPage(answers: _aiClasses(s), review: true), scroll: [500]),
  TourScreen('ia_rever_origens', (_) => const AiOriginsPage.review()),
  TourScreen('ia_rever_origens_conferir', (s) => CheckOriginsPage(answers: _aiReview(s), review: true)),
  TourScreen('temas_revisao', (_) => const StatsPage(start: StatsSection.themes), before: (s) => s.store.setDevMode(true)),
  TourScreen('origens_revisao', (_) => const StatsPage(start: StatsSection.origins), before: (s) => s.store.setDevMode(true)),
  TourScreen('ia_conferir', (s) => CheckOriginsPage(answers: _aiAnswer(s)), then: (t, s) async {
    await t.tap(find.byTooltip('Corrigir').first);
    await s.settle(t, 3);
    await s.shot(t, 'ia_conferir_corrigir');
  }),
  TourScreen('idiomas', (_) => const StatsPage(), before: (s) async {}, then: (t, s) async {
    await t.tap(find.text('Idiomas'));
    await s.settle(t);
    await s.shot(t, 'idiomas');
    for (var i = 2; i <= 3; i++) {
      await t.drag(find.byType(Scrollable).first, const Offset(0, -800));
      await s.settle(t, 3);
      await s.shot(t, 'idiomas_$i');
    }
  }),
  TourScreen('idioma_frances', (_) => const LanguagePage(code: 'fr'), scroll: [700]),
  TourScreen('acervo', (_) => const Scaffold(body: HoldingsPage()), before: (s) async {
    // Datas de chegada inventadas, para o crescimento do acervo.
    final all = [...s.store.snap.books];
    for (final (i, b) in all.indexed) {
      await (s.db.update(s.db.books)..where((x) => x.id.equals(b.id))).write(BooksCompanion(acquiredAt: Value(DateTime(2020 + i * 7 % 13 % 7, 1 + i % 12, 4))));
    }
    await s.store.reload();
  }, then: (t, s) async {
    await s.settle(t);
    await s.shot(t, 'acervo');
    for (final i in [2, 3, 4, 5, 6, 7, 8, 9]) {
      await t.drag(find.byType(Scrollable).first, const Offset(0, -620));
      await s.settle(t, 3);
      await s.shot(t, 'acervo_$i');
    }
  }),
  TourScreen('acervo_digital', (_) => const Scaffold(body: HoldingsPage()), before: (s) async {
    await s.store.setPossession([for (final n in ['Crime e Castigo', 'Dom Casmurro', 'Der Steppenwolf', 'Siddhartha', 'Dubliners', 'Candide', 'Vidas Secas']) s.ids[n]!], digital: const Value('kindle'));
    await s.store.setPossession([s.ids['Dubliners']!], digital: const Value('other'));
    await s.store.reload();
  }, then: (t, s) async {
    await s.settle(t);
    await t.tap(find.text('Digital'));
    await s.settle(t, 4);
    await s.shot(t, 'acervo_digital');
    for (final i in [2, 3]) {
      await t.drag(find.byType(Scrollable).first, const Offset(0, -620));
      await s.settle(t, 3);
      await s.shot(t, 'acervo_digital_$i');
    }
  }),
  TourScreen('acervo_digital_vazio', (_) => const Scaffold(body: HoldingsPage()), theme: 'night', then: (t, s) async {
    await s.settle(t);
    await t.tap(find.text('Digital'));
    await s.settle(t, 4);
    await s.shot(t, 'acervo_digital_vazio');
  }),
  TourScreen('gostometro', (s) => BookDetailPage(bookId: s.ids['Der Steppenwolf']!), before: (s) async {
    final b = s.store.snap.book(s.ids['Der Steppenwolf']!)!, now = DateTime.now(), n = b.pageCount!;
    for (final (i, x, mood) in const [(0, .27, 3), (1, .33, 2), (2, .4, 2), (3, .52, 4), (4, .63, 3), (5, .74, 4), (6, .88, 5)]) {
      await s.store.setCurrentPage(b.id, (n * x).round(), now: now.subtract(Duration(days: 9 - i)), mood: mood, comment: i == 3 ? 'Agora sim: a história pegou.' : null);
    }
    await s.store.reload();
  }, then: (t, s) async {
    await _reach(t, find.text('Atualizar progresso'));
    await Scrollable.ensureVisible(t.element(find.text('Atualizar progresso')), alignment: .5);
    await s.settle(t, 2);
    await t.tap(find.text('Atualizar progresso'));
    await s.settle(t, 5);
    await _reachIn(t, find.text('Terminei o livro'));
    await t.tap(find.text('Terminei o livro'));
    await s.settle(t, 6);
    await s.shot(t, 'fim_carinha');
    await t.tap(find.text('Estou\nadorando'));
    await s.settle(t, 2);
    await t.tap(find.text('Continuar'));
    await s.settle(t, 10);
    await s.shot(t, 'fim_festa');
    await t.tapAt(const Offset(180, 90));
    await s.settle(t, 6);
    await s.shot(t, 'fim_nota');
    await t.runAsync(() => s.store.setReadRating(s.store.snap.latestRead(s.ids['Der Steppenwolf']!)!.id, 4.5));
    await t.ensureVisible(find.text('Guardar').last);
    await s.settle(t, 3);
    await t.tap(find.text('Guardar').last);
    await s.settle(t, 10);
    await s.shot(t, 'fim_imagem');
    await t.tap(find.text('Capa'));
    await s.settle(t, 3);
    await s.shot(t, 'fim_imagem_capa');
    await t.tap(find.text('Ficha'));
    await t.tap(find.bySemanticsLabel('Mostarda'));
    await s.settle(t, 3);
    await s.shot(t, 'fim_imagem_ficha');
    await t.tap(find.text('Cor'));
    await t.tap(find.byTooltip('Retrato'));
    await s.settle(t, 3);
    await s.shot(t, 'fim_imagem_retrato');
    await t.tap(find.text('Agora não'));
    await s.settle(t, 6);
    final chart = find.byType(LikingChart);
    await _reach(t, chart);
    await Scrollable.ensureVisible(t.element(chart), alignment: .3);
    await s.settle(t, 2);
    await s.shot(t, 'gostometro_ficha');
    await t.tapAt(t.getTopLeft(chart) + const Offset(160, 90));
    await s.settle(t, 2);
    await s.shot(t, 'gostometro_ponto');
  }),
  TourScreen('datas_leitura', (s) => BookDetailPage(bookId: s.store.snap.waiting.first.id), then: (t, s) async {
    await t.tap(find.text('Já li').first);
    await s.settle(t, 5);
    await s.shot(t, 'datas_leitura_opcoes');
    await t.tap(find.text('Dia certo'));
    await s.settle(t, 4);
    await s.shot(t, 'datas_leitura_certo');
  }),
  TourScreen('releituras', (s) => BookDetailPage(bookId: s.ids['Dom Casmurro']!), before: (s) async {
    final id = s.ids['Dom Casmurro']!, now = DateTime.now();
    for (final r in s.store.snap.readsOf(id)) {
      await s.store.deleteRead(r);
    }
    await s.store.addPastRead(id, startedAt: DateTime(now.year - 9, 3, 4), finishedAt: DateTime(now.year - 9, 3, 29, 12));
    await s.store.addPastRead(id, finishedAt: DateTime(now.year - 4, 12, 31, 12), yearOnly: true);
    await s.store.reload();
  }, then: (t, s) async {
    await t.tap(find.text('Ler de novo'));
    await s.settle(t, 5);
    await s.shot(t, 'releituras_comecar');
    await t.tap(find.text('Começo hoje'));
    await s.settle(t, 10);
    await t.runAsync(() async {
      await s.store.setCurrentPage(s.ids['Dom Casmurro']!, 60, mood: 5, comment: 'Desta vez, os olhos de ressaca são outros.');
      await s.store.reload();
    });
    await s.settle(t, 5);
    await _reach(t, find.text('Leituras'));
    await Scrollable.ensureVisible(t.element(find.text('Leituras')), alignment: .1);
    await s.settle(t, 2);
    await s.shot(t, 'releituras_ficha');
    await t.tap(find.byTooltip('Opções da 1ª leitura'));
    await s.settle(t, 4);
    await t.tap(find.text('Mudar as datas').last);
    await s.settle(t, 5);
    await s.shot(t, 'releituras_datas');
  }),
  TourScreen('recuperar', (s) => RecoveryPage(recovery: Recovery(s.dir), retry: () async {}, goBack: (_) async {}), before: (s) => s.autoBackup.save()),
  // Fim de um ano em que a meta já não cabe, e o ano seguinte por preparar.
  for (final (name, page) in [
    ('metas_fim_plano', (DateTime now) => ReadingPlanPage(year: now.year, now: now)),
    ('metas_fim', (DateTime now) => GoalsPage(now: now)),
    ('metas_fim_biblioteca', (DateTime now) => Scaffold(body: LibraryPage(now: now))),
  ])
    TourScreen(name, (_) => page(DateTime(DateTime.now().year, 12, 27, 12)), before: (s) async {
      final y = DateTime.now().year;
      await s.store.saveYearGoal(YearGoal(year: y, books: 54, setAt: DateTime(y), bookIds: [for (final b in s.store.snap.books) if (s.store.snap.statusOf(b) == BookStatus.notStarted) b.id]));
      await s.store.removeYearGoal(y + 1);
      await s.store.reload();
    }, then: (t, s) async {
      if (name == 'metas_fim_biblioteca') {
        await t.ensureVisible(find.byKey(const ValueKey('metas'), skipOffstage: false));
        await s.settle(t, 2);
        await t.tap(find.byKey(const ValueKey('metas'), skipOffstage: false));
      } else {
        await t.drag(find.byType(ListView).first, const Offset(0, -600));
      }
      await s.settle(t, 5);
      await s.shot(t, '${name}_2');
    }),
  TourScreen('acervo_idiomas', (_) => const Scaffold(body: HoldingsPage()), before: (s) async {
    await s.store.setPossession([s.ids['Vidas Secas']!, s.ids['Dubliners']!], print: false);
    await s.store.reload();
  }, then: (t, s) async {
    await s.settle(t);
    final chip = find.widgetWithText(ChoiceChip, 'Idioma');
    await t.scrollUntilVisible(chip, 300, scrollable: find.byType(Scrollable).first, maxScrolls: 60);
    await t.ensureVisible(chip);
    await s.settle(t, 2);
    await t.tap(chip);
    await s.settle(t, 4);
    await s.shot(t, 'acervo_idiomas_2');
  }),
  TourScreen('calendario', (_) => const CalendarPage(), then: (t, s) async {
    await t.drag(find.byType(ListView).first, const Offset(0, -500));
    await s.settle(t, 2);
    await s.shot(t, 'calendario_2');
  }),
  TourScreen('calendario_dia', (_) => const CalendarPage(), then: (t, s) async {
    await t.tap(find.text('${DateTime.now().day - 1}').first, warnIfMissed: false);
    await s.settle(t, 4);
    await s.shot(t, 'calendario_dia_2');
  }),
  TourScreen('calendario_ano', (_) => CalendarYearPage(year: DateTime.now().year), scroll: [500]),
  TourScreen('calendario_imagem', (_) => CalendarSharePage(month: DateTime(DateTime.now().year, DateTime.now().month))),
  TourScreen('meta_pdf', (_) => ReadingPlanPage(year: DateTime.now().year), then: (t, s) async {
    await _reach(t, find.text('Meta em PDF'));
    await t.tap(find.text('Meta em PDF'));
    await s.settle(t, 5);
    await s.shot(t, 'meta_pdf_escolha');
  }),
  TourScreen('biblioteca_estante', (_) => const Scaffold(body: LibraryPage()), before: (s) async {
    final read = [for (final b in s.store.snap.books) if (s.store.snap.wasRead(b)) b.id];
    await s.store.setReread(read[0], Reread.again);
    await s.store.setReread(read[1], Reread.never);
    await s.store.setLibrarySort('read:desc');
    await s.store.reload();
  }, then: (t, s) async {
    Finder tab(String id) => find.byKey(ValueKey('guia $id'), skipOffstage: false);
    await t.ensureVisible(tab('shelf').first);
    await s.settle(t, 2);
    await t.tap(find.descendant(of: tab('shelf').first, matching: find.byType(FilterChip)));
    await s.settle(t, 4);
    await s.shot(t, 'biblioteca_estante_todos');
    final g = await t.startGesture(t.getCenter(tab('shelf').first));
    await t.pump(const Duration(milliseconds: 700));
    await g.moveBy(const Offset(30, 0));
    await t.pump(const Duration(milliseconds: 300));
    await s.shot(t, 'biblioteca_estante_arrastando');
    await g.up();
    await s.settle(t, 5);
    await t.tap(find.byTooltip('Ordem e aparência'));
    await s.settle(t, 5);
    await s.shot(t, 'biblioteca_estante_ordem');
  }),
  TourScreen('metas', (_) => const GoalsPage(), scroll: [700]),
  TourScreen('retrospectiva_folha', (_) => RewindPage(year: DateTime.now().year, now: DateTime(DateTime.now().year, 12, 20)), then: (t, s) async {
    await t.pump(const Duration(seconds: 3));
    final g = await t.startGesture(const Offset(330, 420));
    await g.moveBy(const Offset(-30, 0));
    await g.moveBy(const Offset(-150, 0));
    await t.pump();
    await s.shot(t, 'retrospectiva_virando');
    await g.up();
    await t.pump(const Duration(seconds: 1));
  }),
  TourScreen('retrospectiva', (_) => RewindPage(year: DateTime.now().year, now: DateTime(DateTime.now().year, 12, 20)), then: (t, s) async {
    await t.tap(find.byTooltip('Pausar'));
    for (var i = 2; i <= 30; i++) {
      final n = RegExp(r'de (\d+)').firstMatch(t.getSemantics(find.bySemanticsLabel(RegExp('^Quadro '))).label)!.group(1)!;
      if (i > int.parse(n)) break;
      await t.tapAt(const Offset(300, 420));
      for (var k = 0; k < 24; k++) {
        await t.pump(const Duration(milliseconds: 200));
      }
      await s.shot(t, 'retrospectiva_$i');
    }
  }),
  TourScreen('boas_vindas', (_) => const WelcomeGate(child: MainShell()), then: (t, s) async {
    await t.enterText(find.byType(TextField), 'Ana Clara');
    await s.settle(t, 2);
    await s.shot(t, 'boas_vindas_nome');
    await t.ensureVisible(find.text('Entrar na biblioteca'));
    await t.tap(find.text('Entrar na biblioteca'));
    await s.settle(t, 8);
    await s.shot(t, 'boas_vindas_inicio');
  }),
  TourScreen('favoritos', (_) => FavoritesPage(year: DateTime.now().year), then: (t, s) async {
    for (final i in [1, 0]) {
      await t.ensureVisible(find.byType(MiniStars).at(i));
      await t.tap(find.byType(MiniStars).at(i));
      await s.settle(t, 2);
    }
    await t.drag(find.byType(CustomScrollView), const Offset(0, 1500));
    await s.settle(t, 2);
    await s.shot(t, 'favoritos_escolhidos');
  }),
  TourScreen('retro_escolhida', (_) => RewindPage(year: DateTime.now().year, now: DateTime(DateTime.now().year, 12, 20)), before: _pickFive, then: (t, s) async {
    await t.tap(find.byTooltip('Pausar'));
    for (var i = 0; i < 30 && find.text('Trocar os favoritos').evaluate().isEmpty; i++) {
      await t.tapAt(const Offset(300, 420));
      await t.pump();
      await t.pump(const Duration(milliseconds: 900));
      await t.pump();
    }
    await t.pump(const Duration(seconds: 4));
    await s.shot(t, 'retro_escolhida_quadro');
  }),
  TourScreen('retro_portas', (_) => RewindPage(year: DateTime.now().year, now: DateTime(DateTime.now().year, 12, 20)), before: _readBefore, then: (t, s) async {
    await t.tap(find.byTooltip('Pausar'));
    for (var i = 0; i < 30 && find.textContaining('portas novas').evaluate().isEmpty; i++) {
      await t.tapAt(const Offset(300, 420));
      await t.pump();
      await t.pump(const Duration(milliseconds: 900));
      await t.pump();
    }
    await t.pump(const Duration(seconds: 1));
    await s.shot(t, 'retro_portas_abrindo');
    await t.pump(const Duration(seconds: 4));
    await s.shot(t, 'retro_portas_quadro');
  }),
  TourScreen('medalhas', (_) => const MedalsPage(), scroll: [620], then: (t, s) async {
    await t.drag(find.byType(Scrollable).first, const Offset(0, 900));
    await s.settle(t, 2);
    await t.tap(find.byType(MedalOnCover).first);
    await s.settle(t, 4);
    await s.shot(t, 'medalha');
  }),
  TourScreen('onde_leu', (_) => const StatsPage(), before: _yearExtras, then: (t, s) async {
    await t.scrollUntilVisible(find.text('Onde você leu'), 300, scrollable: find.byType(Scrollable).first);
    await Scrollable.ensureVisible(t.element(find.text('Onde você leu')), alignment: .3);
    await s.settle(t, 4);
    await s.shot(t, 'onde_leu');
    await s.show(t, BookDetailPage(bookId: s.ids['Crime e Castigo']!));
    await t.tap(find.text('Lendo no impresso'));
    await s.settle(t, 5);
    await s.shot(t, 'onde_le');
  }),
  TourScreen('feed', (_) => Scaffold(body: SingleChildScrollView(padding: const EdgeInsets.fromLTRB(16, 40, 16, 90), child: FeedCard(now: DateTime.now()))), before: (s) async {
    final id = s.ids['Der Steppenwolf']!, now = DateTime.now();
    await s.store.setCurrentPage(id, 120, now: now, mood: 5, quote: 'Só para loucos.', comment: 'Volto a esta frase desde o começo do livro.');
    await s.store.reload();
  }, then: (t, s) async {
    await s.shot(t, 'feed_recolhido');
    await s.show(t, const FeedPage());
    await s.shot(t, 'feed');
    await t.tap(find.text('Anotações'));
    await s.settle(t, 3);
    await s.shot(t, 'feed_anotacoes');
    await _reachIn(t, find.byTooltip('Compartilhar em imagem').first);
    await t.tap(find.byTooltip('Compartilhar em imagem').first);
    await s.settle(t, 6);
    await s.shot(t, 'comentario_imagem');
    await _reach(t, find.text('Só a cor'));
    await _reachIn(t, find.text('Só a cor'));
    await t.tap(find.text('Só a cor'));
    await _reach(t, find.bySemanticsLabel('Noite'));
    await t.tap(find.bySemanticsLabel('Noite'));
    await s.settle(t, 3);
    await s.shot(t, 'comentario_imagem_cor');
  }),
  TourScreen('memorizar', (_) => const Scaffold(body: MemorizePage()), scroll: [500], then: (t, s) async {
    await t.runAsync(() => s.store.setNotesByBook(true));
    await s.settle(t, 4);
    await s.shot(t, 'memorizar_por_livro');
  }),
  TourScreen('nota_ler', (s) => NotePage(ids: [for (final n in s.store.snap.notes) n.id], start: _noteAt(s, 'Casmurro não está'))),
  TourScreen('revisao', (s) => ReviewPage(ids: [for (final t in ['Casmurro não está', 'Quem conta', 'acostuma']) s.store.snap.notes[_noteAt(s, t)].id]),
      then: (t, s) async {
    await t.tap(find.text('Mostrar'));
    await s.settle(t, 3);
    await s.shot(t, 'revisao_2');
    await t.tap(find.text('Lembrei'));
    await s.settle(t, 6);
    await t.tap(find.text('Mostrar'));
    await s.settle(t, 3);
    await s.shot(t, 'revisao_3');
    await t.tap(find.text('Lembrei'));
    await s.settle(t, 6);
    await s.shot(t, 'revisao_4');
    await t.tap(find.text('Continuar'));
    await s.settle(t, 6);
    await s.shot(t, 'revisao_5');
  }),
  TourScreen('imagem', (s) => QuoteCardPage(noteId: s.store.snap.notes[_noteAt(s, 'Casmurro não está')].id), then: (t, s) async {
    for (final (i, look) in ['Estante', 'Capa', 'Só a cor'].indexed) {
      await t.tap(find.text(look));
      await s.settle(t, 6);
      await s.shot(t, 'imagem_${i + 2}');
    }
    await t.tap(find.byTooltip('Tela cheia'));
    await s.settle(t, 6);
    await s.shot(t, 'imagem_5');
  }),
  TourScreen('ajustes_revisao', (_) => const ReviewSettingsPage()),
  TourScreen('foto_texto', (s) => PhotoTextPage(path: _photo!.$1, read: (_) async => _photo!.$2), before: (s) async => _photo = await samplePage(s.dir),
      then: (t, s) async {
    await t.tapAt(_onPhoto(t, 'consultes'));
    await s.settle(t, 2);
    await t.tapAt(_onPhoto(t, 'consigo.'));
    await s.settle(t, 3);
    await s.shot(t, 'foto_texto_2');
  }),
  TourScreen('plano', (_) => ReadingPlanPage(year: DateTime.now().year), scroll: [640]),
  TourScreen('plano_livros', (_) => ReadingPlanPage(year: DateTime.now().year, start: PlanPart.books), scroll: [640]),
  TourScreen('plano_andamento', (_) => ReadingPlanPage(year: DateTime.now().year, start: PlanPart.progress), scroll: [640]),
  TourScreen('plano_escuro', (_) => ReadingPlanPage(year: DateTime.now().year), theme: 'night', scroll: [640]),
  // Um dia de descanso, com as páginas da semana em dia.
  TourScreen('plano_descanso', (_) => ReadingPlanPage(year: 2027, now: DateTime(2027, 1, 3, 10)), before: (s) async {
    final ids = [for (final t in ['Grande Sertão: Veredas', 'Der Prozess', 'Pride and Prejudice', 'Cem Anos de Solidão']) ?s.ids[t]];
    await s.store.putSetting('goal_yearly_books_2027', '4');
    await s.store.putSetting('goal_yearly_list_2027', ids.join(','));
    await s.store.putSetting('goal_yearly_days_2027', '1,2,3,4,5');
  }, scroll: [500]),
  TourScreen('lista_sem_ordem', (_) => PlanEditPage(year: DateTime.now().year), before: (s) => _freeList(s), then: (t, s) async {
    await _reach(t, find.text('Sem ordem'));
    await s.shot(t, 'lista_sem_ordem_capas');
    await t.tap(find.text('Em ordem'));
    await s.settle(t, 2);
    await s.shot(t, 'lista_em_ordem');
  }),
  TourScreen('plano_sem_ordem', (_) => ReadingPlanPage(year: DateTime.now().year, start: PlanPart.books), before: (s) => _freeList(s), scroll: const [900]),
  TourScreen('metas_seguinte', (_) => const GoalsPage(), before: (s) async {
    final y = DateTime.now().year + 1;
    final ids = [for (final t in ['Grande Sertão: Veredas', 'Der Prozess', 'Pride and Prejudice', 'Cem Anos de Solidão', 'Ensaio sobre a Cegueira', 'Les Fleurs du mal']) ?s.ids[t]];
    await s.store.putSetting('goal_yearly_books_$y', '20');
    await s.store.putSetting('goal_yearly_list_$y', ids.join(','));
    await s.store.putSetting('goal_yearly_days_$y', '1,2,3,4,5');
    await s.store.putSetting('goal_yearly_lang_$y', 'de:4');
    await s.store.putSetting('goal_yearly_motto_$y', 'Ler o que já está na estante');
    await s.store.putSetting('goal_yearly_set_at_$y', '${DateTime.now().year}-12-20T10:00:00');
  }, scroll: [520]),
  TourScreen('plano_proximo', (_) => ReadingPlanPage(year: DateTime.now().year + 1), before: (s) async {
    final ids = [for (final t in ['Grande Sertão: Veredas', 'Der Prozess', 'Pride and Prejudice', 'Cem Anos de Solidão']) ?s.ids[t]];
    await s.store.putSetting('goal_yearly_books_${DateTime.now().year + 1}', '12');
    await s.store.putSetting('goal_yearly_list_${DateTime.now().year + 1}', ids.join(','));
  }, scroll: [640]),
  TourScreen('meta_1', (_) => GoalCeremonyPage(year: DateTime.now().year + 1), scroll: [700], then: (t, s) async {
    await t.tap(find.textContaining('Planejar'));
    await s.settle(t, 5);
    await s.shot(t, 'meta_2');
    await t.tap(find.text('Continuar'));
    await s.settle(t, 5);
    await s.shot(t, 'meta_3');
    await _reach(t, find.text('Escolher da biblioteca'));
    await t.tap(find.text('Escolher da biblioteca'));
    await s.settle(t, 5);
    // A busca acha o livro onde quer que ele esteja: a lista só monta o que aparece.
    final field = find.widgetWithText(TextField, 'Buscar por título ou autor');
    for (final b in ['Grande Sertão: Veredas', 'Der Prozess', 'Pride and Prejudice']) {
      await t.enterText(field, b);
      await t.pump(const Duration(milliseconds: 100));
      await t.tap(find.descendant(of: find.byType(ListView), matching: find.text(b)).last);
      await t.pump(const Duration(milliseconds: 100));
    }
    await t.enterText(field, '');
    await s.settle(t, 3);
    await s.shot(t, 'meta_3_escolher');
    await t.tap(find.text('Usar estes livros'));
    await s.settle(t, 5);
    await s.shot(t, 'meta_3_lista');
    // A lista reordenável não rola sozinha: quem rola é a página.
    await t.dragFrom(const Offset(30, 600), const Offset(0, -560));
    await s.settle(t, 3);
    await s.shot(t, 'meta_3_ideias');
    await t.dragFrom(const Offset(30, 600), const Offset(0, -560));
    await s.settle(t, 3);
    await s.shot(t, 'meta_3_ideias2');
    await t.tap(find.text('Continuar'));
    await s.settle(t, 5);
    await s.shot(t, 'meta_4');
    // Mais de um idioma na meta.
    await _reach(t, find.text('Livros em outro idioma'));
    await t.tap(find.text('Livros em outro idioma'));
    await s.settle(t, 3);
    if (find.text('Mais um idioma').evaluate().isEmpty) {
      await _reachIn(t, find.byType(Switch).last);
      await t.tap(find.byType(Switch).last);
      await s.settle(t, 3);
    }
    await _reach(t, find.text('Mais um idioma'));
    await t.tap(find.text('Mais um idioma'));
    await s.settle(t, 4);
    await t.enterText(find.byType(TextField).last, 'italian');
    await s.settle(t, 3);
    await t.tap(find.text('Italiano').last);
    await s.settle(t, 4);
    expect(find.text('Italiano'), findsOneWidget);
    await s.shot(t, 'meta_4_idiomas');
    await t.tap(find.text('Continuar'));
    await s.settle(t, 5);
    await s.shot(t, 'meta_5');
    final g = await t.startGesture(t.getCenter(find.byType(HoldToConfirm)));
    for (var i = 0; i < 16; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    await g.up();
    await s.settle(t, 6);
    await t.pump(const Duration(seconds: 5));
    await s.shot(t, 'meta_6');
  }),
  TourScreen('perfil', (_) => const Scaffold(body: ProfilePage()), scroll: [600]),
  TourScreen('config', (_) => const SettingsPage()),
  TourScreen('temas', (_) => const ThemesPage(), scroll: [620, 620, 620]),
  TourScreen('ajuste_aparencia', (_) => const AppearanceSettings()),
  // O Skoob: a ferramenta, a conferência e a ficha do livro.
  for (final theme in ['biblio', 'night']) ...[
    TourScreen('skoob_ferramenta_$theme', (_) => const SkoobImportPage(), theme: theme, before: _fromSkoob, scroll: const [700]),
    TourScreen('skoob_conferir_$theme', (_) => SkoobReviewPage(readSkoobFile(_skoobFile)), theme: theme, before: _fromSkoob, scroll: const [560, 560]),
    TourScreen('skoob_livro_$theme', (s) => SkoobPage(bookId: s.ids['Dom Casmurro']!), theme: theme, before: _fromSkoob),
    TourScreen('skoob_ficha_$theme', (s) => BookDetailPage(bookId: s.ids['A Hora da Estrela']!), theme: theme, before: _fromSkoob, then: (t, s) async {
      await _reach(t, find.textContaining('Abrir o histórico'));
      await t.ensureVisible(find.text('Histórico do Skoob'));
      await s.settle(t, 2);
      await s.shot(t, 'skoob_ficha_$theme');
    }),
  ],
  TourScreen('desenvolvedor', (_) => const DeveloperPage()),
  TourScreen('ajuste_inicio', (_) => const HomeSettings(), before: (s) => s.store.setHomeCardOrder(['yearly', 'streak', 'collections']), scroll: const [500]),
  TourScreen('inicio_ordem', (_) => const MainShell(), before: (s) => s.store.setHomeCardOrder(['collections', 'yearly', 'streak'])),
  TourScreen('ajuste_avisos', (_) => const NotificationSettings()),
  TourScreen('ajuste_senha', (_) => const LockSettings()),
  TourScreen('ajuste_parabens', (_) => const CongratsSettings()),
  TourScreen('config_livros', (_) => const BooksSettings(), sources: _sources),
  TourScreen('busca', (_) => const BookSearchPage(), before: (s) async => s.search = _search(), then: (t, s) async {
    await t.enterText(find.byType(TextField), '1984 orwell');
    await s.settle(t, 8);
    await s.shot(t, 'busca_achou');
    await t.tap(find.text('Francês'));
    await s.settle(t, 6);
    await s.shot(t, 'busca_frances');
    await t.ensureVisible(find.text('Alemão'));
    await s.settle(t, 2);
    await t.tap(find.text('Alemão'));
    await s.settle(t, 6);
    await s.shot(t, 'busca_nada');
  }),
  TourScreen('quem_traduziu', (_) => const RolesPage(), roles: _roles(), before: (s) async {
    final repo = BookRepository(s.db);
    for (final (title, names) in const [
      ('1984', ['George Orwell', 'Alexandre Hubner', 'Heloisa Jahn']),
      ('Sapiens: uma breve história da humanidade', ['Yuval Noah Harari', 'Janaína Marcoantonio']),
      ('Belas maldições', ['Neil Gaiman', 'Terry Pratchett', 'Fábio Fernandes']),
      ('Por que as nações fracassam', ['Daron Acemoglu', 'James A. Robinson']),
    ]) {
      await repo.insert(BookDraft(isbn13: null, title: title, authors: names, languageCode: 'pt', status: MetadataStatus.complete));
    }
    await s.store.reload();
  }, then: (t, s) async {
    await t.tap(find.textContaining('Conferir'));
    await s.settle(t, 8);
    await t.tap(find.widgetWithText(FilterChip, 'Fábio Fernandes'));
    await s.settle(t, 2);
    await s.shot(t, 'quem_traduziu_nomes');
  }),
  TourScreen('autores_errados', (_) => const AuthorCheckPage(), before: _wrongAuthors, then: (t, s) async {
    await t.scrollUntilVisible(find.text('Nas fontes: Fiódor Dostoiévski'), 200, scrollable: find.byType(Scrollable).first);
    await t.tap(find.text('Nas fontes: Fiódor Dostoiévski'));
    await s.settle(t, 2);
    await s.shot(t, 'autores_errados_escolha');
  }),
  TourScreen('autores_aviso', (_) => const MainShell(), before: _wrongAuthors, scroll: const [500]),
  TourScreen('autores_certos', (_) => const AuthorCheckPage()),
  TourScreen('preto_inicio', (_) => const MainShell(), theme: 'amoled'),
  TourScreen('preto_calendario', (_) => const CalendarPage(), theme: 'amoled'),
  TourScreen('fontes', (_) => const DataSourcesPage(), sources: _sources, scroll: [500], then: (t, s) async {
    await t.drag(find.byType(Scrollable).first, const Offset(0, 900));
    await s.settle(t, 2);
    await t.tap(find.text('Criar ou colar a chave'));
    await s.settle(t);
    await s.shot(t, 'fontes_chave');
    await _reach(t, find.byType(TextField));
    await t.enterText(find.byType(TextField), 'AIzaSyErrada');
    await t.pump();
    await _reach(t, find.text('Conferir e salvar'));
    await t.tap(find.text('Conferir e salvar'));
    await s.settle(t);
    await s.shot(t, 'fontes_chave_erro');
  }),
  TourScreen('backup', (_) => const BackupPage(), before: (s) async {
    final now = DateTime.now();
    await s.autoBackup.save(now: addDays(now, -9).add(const Duration(hours: 9, minutes: 12)));
    await s.store.addTags([s.ids['Dom Casmurro']!], ['clube']);
    await s.autoBackup.save(now: addDays(now, -1).add(const Duration(hours: 21, minutes: 5)));
    await s.autoBackup.markSent(addDays(now, -9));
  }, scroll: [500]),
  TourScreen('importar', (_) => const ImportPage(), then: (t, s) async {
    await t.scrollUntilVisible(find.text('Goodreads'), 200, scrollable: find.byType(Scrollable).first);
    await t.ensureVisible(find.text('Goodreads'));
    await t.pump();
    await t.tap(find.text('Goodreads'));
    await s.settle(t);
    await s.shot(t, 'importar_como');
  }),
  TourScreen('importar_conferir', (_) => ImportReviewPage(sampleIncoming()), scroll: [600], then: (t, s) async {
    await t.tap(find.textContaining('Trazer '));
    await s.settle(t, 12);
    await s.shot(t, 'importar_pronto');
  }),
  TourScreen('pacote', (_) => PackPage(BookPack('Livros dos clubes', [
        for (final (i, b) in sampleIncoming().books.indexed)
          PackBook(group: i.isEven ? 'Clube' : 'TAG', title: b.title, authors: b.authors, publisher: b.publisher, language: b.language),
      ])), scroll: const [400]),
  TourScreen('pedir_livros', (_) => const PackRequestPage(), then: (t, s) async {
    await t.enterText(find.byType(TextField), 'Livros do Thomas Mann da Companhia das Letras');
    await s.settle(t);
    await s.shot(t, 'pedir_livros_pronto');
  }),
  TourScreen('pacote_ia', (_) => PackPage(BookPack('Thomas Mann', [
        for (final (i, b) in sampleIncoming().books.indexed) PackBook(group: '', title: b.title, authors: b.authors, unsure: i % 5 == 4),
      ], fromAi: true, missing: 3))),
  TourScreen('exportar', (_) => const ExportPage()),
  TourScreen('sortear', (_) => RandomDrawPage(random: math.Random(7)), then: (t, s) async {
    await t.tap(find.text('Sortear um livro'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 500));
    await s.shot(t, 'sortear_correndo');
    await t.pump(const Duration(seconds: 3));
    await s.settle(t, 3);
    await s.shot(t, 'sortear_escolhido');
  }),
  TourScreen('editar', (s) => BookEditPage(bookId: s.ids['Crime e Castigo']!), scroll: [700], then: (t, s) async {
    await _reach(t, find.widgetWithText(ChoiceChip, 'Kindle'));
    await t.tap(find.widgetWithText(ChoiceChip, 'Kindle'));
    await s.settle(t, 3);
    await s.shot(t, 'editar_aquisicao');
    await _reach(t, find.text('Idioma original'));
    await t.tap(find.text('Idioma original'));
    await s.settle(t, 4);
    await s.shot(t, 'idioma_escolher');
  }),
  for (final (name, theme) in const [('seletores', null), ('seletores_escuro', 'lamp')])
    TourScreen(name, (_) => const _Pickers(), theme: theme, then: (t, s) async {
      await t.tap(find.text('data'));
      await s.settle(t, 4);
      await s.shot(t, '${name}_data');
      await t.tap(find.text('Cancelar'));
      await s.settle(t, 4);
      await t.tap(find.text('hora'));
      await s.settle(t, 4);
      await s.shot(t, '${name}_hora');
    }),
  TourScreen('cadastro', (_) => const _Cadastro('9788535914849'), sources: () => [_full], then: (t, s) async {
    await t.tap(find.text('Cadastrar'));
    await s.settle(t, 8);
    await s.shot(t, 'cadastro_folha');
    await _reachIn(t, find.widgetWithText(ChoiceChip, 'Meta de ${DateTime.now().year}'));
    await t.tap(find.widgetWithText(ChoiceChip, 'Meta de ${DateTime.now().year}'));
    await s.settle(t, 2);
    await s.shot(t, 'cadastro_meta');
    await t.ensureVisible(find.text('Já li').last);
    await s.settle(t, 2);
    await t.tap(find.text('Já li').last);
    await s.settle(t, 2);
    await s.shot(t, 'cadastro_ja_li');
    await _reachIn(t, find.text('Dia certo'));
    await t.tap(find.text('Dia certo'));
    await s.settle(t, 4);
    await s.shot(t, 'cadastro_dia_certo');
    await t.tap(find.text('Cancelar').last);
    await s.settle(t, 4);
    await _reachIn(t, find.text('Estou lendo').last);
    await t.tap(find.text('Estou lendo').last);
    await s.settle(t, 2);
    await _reachIn(t, find.text('País de origem'));
    await s.settle(t, 2);
    await s.shot(t, 'cadastro_fim');
    await t.tap(find.text('País de origem'));
    await s.settle(t, 4);
    await s.shot(t, 'cadastro_pais');
    await t.tap(find.text('Brasil').hitTestable().first);
    await s.settle(t, 4);
    await s.settle(t, 2);
    await t.tap(find.text('Adicionar à biblioteca'));
    for (var i = 0; i < 80 && find.text('Livro adicionado').evaluate().isEmpty; i++) {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await t.pump(const Duration(milliseconds: 5));
    }
    await t.pump(const Duration(milliseconds: 1000));
    await s.shot(t, 'cadastro_foguetes');
    await t.pump(const Duration(milliseconds: 350));
    await s.shot(t, 'cadastro_faiscas');
    await s.settle(t, 8);
    await s.shot(t, 'cadastro_pronto');
  }),
  TourScreen('livro_novo', (_) => const BookEditPage(), then: (t, s) async {
    await t.enterText(find.widgetWithText(TextFormField, 'Título'), 'Esaú e Jacó');
    await t.tap(find.widgetWithText(TextFormField, 'Autores'));
    await t.enterText(find.widgetWithText(TextFormField, 'Autores'), 'mach');
    await s.settle(t, 3);
    await s.shot(t, 'livro_novo_sugestao');
    await _reach(t, find.text('Já li').last);
    await t.tap(find.text('Já li').last);
    await s.settle(t, 3);
    await s.shot(t, 'livro_novo_fim');
  }),
  TourScreen('so_isbn', (s) => BookDetailPage(bookId: s.store.snap.books.firstWhere((b) => b.isbn13 == '9788535914849').id),
      before: _onlyIsbn, sources: () => [_full], then: (t, s) async {
    await t.tap(find.text('Buscar agora'));
    await s.settle(t, 8);
    await s.shot(t, 'completar');
  }),
  TourScreen('completar_nada', (s) => BookDetailPage(bookId: s.store.snap.books.firstWhere((b) => b.isbn13 == '9788535914849').id),
      before: _onlyIsbn, then: (t, s) async {
    await t.tap(find.text('Buscar agora'));
    await s.settle(t, 8);
    await s.shot(t, 'completar_sem_resposta');
  }),
  TourScreen('organizar', (s) => BookDetailPage(bookId: s.ids['Dom Casmurro']!), then: (t, s) async {
    final edit = find.byWidgetPredicate((w) => w is ActionChip && w.avatar is Icon && (w.avatar! as Icon).icon == Icons.add);
    await _reach(t, edit);
    await t.tap(edit);
    await s.settle(t, 4);
    await s.shot(t, 'organizar_folha');
  }),
  TourScreen('nota', (s) => NoteEditPage(bookId: s.ids['Crime e Castigo']!)),
  TourScreen('colecoes_vazias', (_) => const CollectionsPage()),
  TourScreen('colecoes', (_) => const CollectionsPage(), before: _ranked),
  TourScreen('ranking', (s) => CollectionPage(s.store.snap.collections.firstWhere((c) => c.ranked).id), before: _ranked, then: (t, s) async {
    await t.tap(find.text('2'));
    await s.settle(t, 4);
    await s.shot(t, 'ranking_lugar');
  }),
  TourScreen('ranking_escuro', (s) => CollectionPage(s.store.snap.collections.firstWhere((c) => c.ranked).id), before: _ranked, theme: 'night'),
  TourScreen('livro_favorito', (s) => BookDetailPage(bookId: s.store.snap.booksInCollection(s.store.snap.favorites!.id).first.id), before: _ranked, scroll: [1500]),
  TourScreen('inicio_colecoes', (_) => const MainShell(), before: _ranked, scroll: [900, 900]),
  TourScreen('favoritos', (s) => CollectionPage(s.store.snap.favorites!.id), before: _ranked),
  TourScreen('series', (_) => const SeriesPage(), then: (t, s) async {
    await t.tap(find.byTooltip('Editar a série').first);
    await s.settle(t, 4);
    await s.shot(t, 'serie_editar');
  }),
  TourScreen('tags', (_) => const TagsPage()),
];

/// As estrelas da nota nos fundos em que aparecem.
class _StarSheet extends StatefulWidget {
  const _StarSheet();
  @override
  State<_StarSheet> createState() => _StarSheetState();
}

class _StarSheetState extends State<_StarSheet> {
  double? _v;
  @override
  Widget build(BuildContext context) => Scaffold(
        body: Center(
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            SoftCard(
              padding: const EdgeInsets.all(40),
              child: StarRating(key: const ValueKey('estrelas'), value: _v, size: 40, onChanged: (x) => setState(() => _v = x)),
            ),
            const SizedBox(height: 24),
            for (final v in <double?>[null, 2.5, 4, 5])
              ColoredBox(
                color: const Color(0xFF451A38),
                child: Padding(padding: const EdgeInsets.all(12), child: StarRating(value: v, size: 30, onDark: true, onChanged: (_) {})),
              ),
            const SizedBox(height: 24),
            for (final v in [1.5, 3.0, 4.5]) Padding(padding: const EdgeInsets.all(4), child: MiniStars(v)),
            const MiniStars(3.5, size: 18),
          ]),
        ),
      );
}
