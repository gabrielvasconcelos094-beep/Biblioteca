import 'dart:async';

import 'package:book_lookup/book_lookup.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:isbn_core/isbn_core.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';

import 'core/prefs.dart';
import 'core/theme.dart';
import 'core/week.dart';
import 'data/app_database.dart';
import 'data/book_repository.dart';
import 'data/cover_color.dart';
import 'data/cover_store.dart';
import 'data/library_store.dart';
import 'features/add_book/add_book_flow.dart';
import 'features/recovery/recovery_page.dart';
import 'features/shell/main_shell.dart';
import 'features/welcome/welcome_page.dart';
import 'services/app_http.dart';
import 'services/auto_backup.dart';
import 'services/backup.dart';
import 'services/book_sources.dart';
import 'services/catch_up.dart';
import 'services/home_widget.dart';
import 'services/launch_actions.dart';
import 'services/lock.dart';
import 'services/notifications.dart';
import 'services/recovery.dart';

/// Chave opcional do Google Books (restrinja por pacote + SHA-1; fica no APK):
/// `flutter build apk --dart-define=GOOGLE_BOOKS_API_KEY=...`
const _googleKey = String.fromEnvironment('GOOGLE_BOOKS_API_KEY');

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('pt_BR');
  final db = AppDatabase();
  final repo = BookRepository(db);
  final client = AppHttpClient();
  final docs = await getApplicationDocumentsDirectory();
  final covers = CoverStore(docs, client);
  final store = LibraryStore(db, covers: covers);
  try {
    await store.start();
  } on Object catch (e) {
    debugPrint('a biblioteca não abriu: $e');
    store.dispose();
    try {
      await db.close();
    } on Object {/* nem chegou a abrir */}
    final recovery = Recovery(docs);
    runApp(MaterialApp(
      title: 'Biblio',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(kPalettes.first, true),
      locale: const Locale('pt', 'BR'),
      supportedLocales: const [Locale('pt', 'BR')],
      localizationsDelegates: appTexts,
      home: RecoveryPage(
        recovery: recovery,
        retry: main,
        goBack: (copy) async {
          // Confere a cópia antes de mexer no arquivo de agora.
          final content = await BackupService.open(await copy.file.readAsBytes());
          recovery.setAside();
          final fresh = AppDatabase();
          try {
            await BackupService(fresh, covers).restore(content);
          } finally {
            await fresh.close();
          }
          await main();
        },
      ),
    ));
    return;
  }
  await store.migrateLegacyGoal(DateTime.now());
  final notifications = NotificationService();
  final google = GoogleBooksProvider(
    client,
    apiKey: _googleKey.isEmpty ? null : _googleKey,
    apiKeyProvider: () => store.googleBooksKey,
  );
  final orchestrator = buildOrchestrator(client, google);
  final search = BookSearch(client, google: google);
  final flow = AddBookFlow(
    repo: repo,
    orchestrator: orchestrator,
    covers: covers,
    titleCovers: search.coversByTitle,
    // dica do grupo do ISBN; se não houver, o idioma padrão das configurações
    languageHint: (isbn) {
      final d = store.defaultLanguage;
      return languageHintFromIsbn(isbn) ?? (d.isEmpty ? null : d);
    },
  );

  // Preenchimento tardio: ao abrir o app e quando a conectividade voltar.
  final catchUp = CatchUp(db, covers, flow, search: search);
  final backup = BackupService(db, covers);
  await backup.finishRestore().catchError((Object _) {});
  unawaited(store.forgetMissingCovers().catchError((Object _) => 0).whenComplete(catchUp.run));
  unawaited(store.sweepCovers().catchError((Object _) => 0));
  CoverColorWorker(store, covers).start();
  Connectivity().onConnectivityChanged.listen((r) {
    if (r.any((e) => e != ConnectivityResult.none)) unawaited(catchUp.run());
  });
  // Lembretes, devoluções e o cronômetro na barra acompanham os dados.
  await NotificationSync(store, notifications).start();
  HomeWidgetSync(store, covers).start();
  final autoBackup = AutoBackup(store, backup, docs)..start();
  // Notificação, atalho do ícone ou widget que abriu o app.
  final launch = LaunchActions();
  notifications.onOpen = launch.open;
  unawaited(launch.attach());

  runApp(MultiProvider(
    providers: [
      Provider<AppDatabase>.value(value: db),
      Provider<BookRepository>.value(value: repo),
      Provider<CoverStore>.value(value: covers),
      Provider<BackupService>.value(value: backup),
      ChangeNotifierProvider<AutoBackup>.value(value: autoBackup),
      Provider<NotificationService>.value(value: notifications),
      ChangeNotifierProvider<LibraryStore>.value(value: store),
      ChangeNotifierProvider<LaunchActions>.value(value: launch),
      ChangeNotifierProvider<AddBookFlow>.value(value: flow),
      ChangeNotifierProvider<CatchUp>.value(value: catchUp),
      Provider<BookSearch>.value(value: search),
    ],
    child: const LockBackGuard(child: BibliotecaApp()),
  ));
}

class BibliotecaApp extends StatelessWidget {
  const BibliotecaApp({super.key});
  @override
  Widget build(BuildContext context) {
    // Só o que diz respeito ao tema: gravar uma página não refaz o app inteiro.
    final (id, darkId, auto, serif) =
        context.select<LibraryStore, (String, String, bool, bool)>((s) => (s.themeId, s.darkThemeId, s.themeFollowSystem, s.serifTitles));
    final palette = paletteById(id);
    return MaterialApp(
      title: 'Biblio',
      debugShowCheckedModeBanner: false,
      // No automático, o tema de dia precisa ser claro; o escuro vem à parte.
      theme: buildTheme(auto && palette.dark ? kPalettes.first : palette, serif),
      darkTheme: auto ? buildTheme(paletteById(darkId), serif) : null,
      themeMode: auto ? ThemeMode.system : ThemeMode.light,
      themeAnimationDuration: const Duration(milliseconds: 380),
      themeAnimationCurve: Curves.easeOutCubic,
      locale: const Locale('pt', 'BR'),
      supportedLocales: const [Locale('pt', 'BR')],
      localizationsDelegates: appTexts,
      // Por cima de todas as telas: um aviso ou atalho nunca abre algo sem a senha.
      builder: (context, child) => AnnotatedRegion<SystemUiOverlayStyle>(
        // Os cabeçalhos são escuros em todos os temas: relógio e bateria, claros.
        value: barsOver(context),
        child: withClock24(context, LockGate(child: child!)),
      ),
      home: const WelcomeGate(child: MainShell()),
    );
  }
}
