import 'dart:async';

import 'package:book_lookup/book_lookup.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:isbn_core/isbn_core.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';

import 'core/theme.dart';
import 'data/app_database.dart';
import 'data/book_repository.dart';
import 'data/cover_store.dart';
import 'features/add_book/add_book_flow.dart';
import 'features/library/library_page.dart';

/// Chave opcional do Google Books (restrinja por pacote + SHA-1; fica no APK):
/// `flutter build apk --dart-define=GOOGLE_BOOKS_API_KEY=...`
const _googleKey = String.fromEnvironment('GOOGLE_BOOKS_API_KEY');

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final db = AppDatabase();
  final repo = BookRepository(db);
  final client = http.Client();
  final docs = await getApplicationDocumentsDirectory();
  final covers = CoverStore(docs, client);
  final orchestrator = LookupOrchestrator(
    [
      GoogleBooksProvider(client, apiKey: _googleKey.isEmpty ? null : _googleKey),
      OpenLibraryProvider(client),
    ],
    priority: const [GoogleBooksProvider.providerId, OpenLibraryProvider.providerId],
  );
  final flow = AddBookFlow(
    repo: repo,
    orchestrator: orchestrator,
    covers: covers,
    languageHint: languageHintFromIsbn,
  );

  // Preenchimento tardio: ao abrir o app e quando a conectividade voltar.
  unawaited(flow.completePending());
  Connectivity().onConnectivityChanged.listen((r) {
    if (r.any((e) => e != ConnectivityResult.none)) unawaited(flow.completePending());
  });

  runApp(MultiProvider(
    providers: [
      Provider<AppDatabase>.value(value: db),
      Provider<BookRepository>.value(value: repo),
      Provider<CoverStore>.value(value: covers),
      ChangeNotifierProvider<AddBookFlow>.value(value: flow),
    ],
    child: MaterialApp(
      title: 'Biblioteca',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      home: const LibraryPage(),
    ),
  ));
}
