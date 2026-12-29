// Capturas de telas com a biblioteca de exemplo. Uso (só com VISUAL=1):
//   final s = await Screens.open(t);  await s.show(t, Pagina());  await s.shot(t, 'nome');
// Vão para $VISUAL_DIR (padrão: build/telas).
import 'dart:io';

import 'package:biblioteca/core/theme.dart';
import 'package:biblioteca/core/world_map.dart';
import 'package:biblioteca/core/week.dart';
import 'package:biblioteca/data/app_database.dart';
import 'package:biblioteca/data/book_repository.dart';
import 'package:biblioteca/data/cover_color.dart';
import 'package:biblioteca/data/cover_store.dart';
import 'package:biblioteca/data/library_store.dart';
import 'package:biblioteca/features/add_book/add_book_flow.dart';
import 'package:biblioteca/services/auto_backup.dart';
import 'package:biblioteca/services/backup.dart';
import 'package:biblioteca/services/catch_up.dart';
import 'package:biblioteca/services/notifications.dart';
import 'package:book_lookup/book_lookup.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:isbn_core/isbn_core.dart';
import 'package:provider/provider.dart';

import 'fake_camera.dart';
import 'sample_library.dart';
import 'visual.dart';

bool get visual => Platform.environment['VISUAL'] == '1';

/// Fonte que nunca responde.
class _Offline implements BookMetadataProvider {
  const _Offline();
  @override
  String get id => 'offline';
  @override
  Future<ProviderResult> lookup(Isbn13 isbn) async => const ProviderNetworkError('offline', 'sem rede');
  @override
  ProviderResult parse(Isbn13 isbn, String body) => const ProviderNotFound('offline');
}

/// Fonte de mentira com a resposta que o teste quiser.
class FakeSource implements BookMetadataProvider {
  @override
  final String id;
  final Future<ProviderResult> Function(String id, Isbn13 isbn) answer;

  /// Os ISBNs consultados.
  final List<String> asked = [];
  FakeSource(this.id, this.answer);

  /// Uma fonte que tem qualquer livro.
  FakeSource.found(String id) : this(id, (id, i) async => ProviderFound(id, BookMetadata.from(id, i, title: 'Um livro'), ''));
  FakeSource.gives(String id, ProviderResult r) : this(id, (_, _) async => r);

  @override
  Future<ProviderResult> lookup(Isbn13 isbn) {
    asked.add(isbn.value);
    return answer(id, isbn);
  }

  @override
  ProviderResult parse(Isbn13 isbn, String body) => ProviderNotFound(id);
}

/// Altura da barra de navegação de três botões.
const kNavBar = 48.0;

class Screens {
  final AppDatabase db;
  final LibraryStore store;
  final CoverStore covers;
  final Directory dir;
  final Map<String, int> ids;

  /// Fontes de dados: sem rede, a não ser que o teste ponha outras.
  final AddBookFlow flow;
  final FakeCamera camera;

  /// Busca pelo nome: sem rede, a não ser que o teste ponha outra.
  BookSearch search = BookSearch(MockClient((_) async => throw http.ClientException('sem rede')));
  late final CatchUp catchUp = CatchUp(db, covers, flow, search: search);
  late final AutoBackup autoBackup = AutoBackup(store, BackupService(db, covers), dir);
  Screens._(this.db, this.store, this.covers, this.dir, this.ids, this.flow, this.camera);

  static Future<Screens> open(WidgetTester t,
      {bool sample = true, List<BookMetadataProvider>? sources, AuthorRoles? roles, http.Client? images, Size size = const Size(1080, 2400), double ratio = 2.75}) async {
    t.view.physicalSize = size;
    t.view.devicePixelRatio = ratio;
    // Um celular com os três botões do Android, desenhados por cima do app (é o
    // que o Android 15 faz com todos os apps).
    final bars = FakeViewPadding(top: 24 * ratio, bottom: kNavBar * ratio);
    t.view.padding = bars;
    t.view.viewPadding = bars;
    addTearDown(t.view.reset);
    final s = (await t.runAsync(() async {
      await initializeDateFormatting('pt_BR');
      if (visual) await loadVisualFonts();
      await WorldMap.load();
      final dir = Directory.systemTemp.createTempSync('bib_screens');
      final db = AppDatabase(NativeDatabase.memory());
      final covers = CoverStore(dir, images ?? MockClient((_) async => http.Response('', 404)));
      final store = LibraryStore(db, covers: covers);
      final ids = sample ? await fillSampleLibrary(db, store, covers: visual ? dir : null) : <String, int>{};
      await store.start();
      if (visual) await CoverColorWorker(store, covers).run();
      final from = sources ?? const [_Offline()];
      final flow = AddBookFlow(
          repo: BookRepository(db),
          orchestrator: LookupOrchestrator(from, priority: [for (final p in from) p.id], roles: roles),
          covers: covers,
          autoRetry: const []);
      return Screens._(db, store, covers, dir, ids, flow, FakeCamera.install());
    }))!;
    addTearDown(() async {
      s.catchUp.dispose();
      s.flow.dispose();
      s.store.dispose();
      await s.db.close();
      s.dir.deleteSync(recursive: true);
    });
    return s;
  }

  Widget app(Widget home, {AppPalette? palette}) => MultiProvider(
        providers: [
          Provider<AppDatabase>.value(value: db),
          Provider<BookRepository>.value(value: BookRepository(db)),
          Provider<CoverStore>.value(value: covers),
          Provider<BookSearch>.value(value: search),
          ChangeNotifierProvider<LibraryStore>.value(value: store),
          ChangeNotifierProvider<AddBookFlow>.value(value: flow),
          ChangeNotifierProvider<CatchUp>.value(value: catchUp),
          Provider<BackupService>.value(value: autoBackup.service),
          ChangeNotifierProvider<AutoBackup>.value(value: autoBackup),
          Provider<NotificationService>.value(value: NotificationService()),
        ],
        child: MaterialApp(
          key: ValueKey(palette?.id),
          theme: buildTheme(palette ?? kPalettes.first),
          locale: const Locale('pt', 'BR'),
          supportedLocales: const [Locale('pt', 'BR')],
          localizationsDelegates: appTexts,
          debugShowCheckedModeBanner: false,
          builder: (context, child) => withClock24(context, child!),
          home: home,
        ),
      );

  Future<void> show(WidgetTester t, Widget home, {AppPalette? palette}) async {
    if (visual) debugDisableShadows = false;
    await t.pumpWidget(app(home, palette: palette));
    await settle(t);
  }

  /// Alterna tempo falso e E/S real (banco, arquivos de capa).
  Future<void> settle(WidgetTester t, [int n = 5]) async {
    for (var i = 0; i < n; i++) {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 12)));
      await t.pump(const Duration(milliseconds: 150));
    }
  }

  /// Conferência extra em cada tela do passeio.
  Future<void> Function(WidgetTester t, String name)? onShot;

  Future<void> shot(WidgetTester t, String name) async {
    await onShot?.call(t, name);
    if (!visual) return;
    final ctx = t.element(find.byType(Scaffold).first);
    // Uma imagem pedida durante o pump só avança com outro pump: esperar por
    // ela sem limite travaria o teste.
    for (var i = 0, waiting = true; waiting && i < 30; i++) {
      final images = {for (final w in t.widgetList<Image>(find.byType(Image, skipOffstage: false))) w.image};
      waiting = false;
      await t.runAsync(() => Future.wait([
            for (final p in images)
              precacheImage(p, ctx, onError: (_, _) {}).timeout(const Duration(milliseconds: 60), onTimeout: () => waiting = true),
          ]));
      await t.pump(const Duration(milliseconds: 20));
    }
    await t.pump(const Duration(milliseconds: 260));
    final out = Platform.environment['VISUAL_DIR'];
    await expectLater(
        find.byType(MaterialApp), matchesGoldenFile(Uri.file('${out ?? '${Directory.current.path}/build/telas'}/$name.png')));
  }

  /// Desmonta tudo (encerra temporizadores) antes do fim do teste.
  Future<void> close(WidgetTester t) async {
    debugDisableShadows = true;
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 1));
  }
}
