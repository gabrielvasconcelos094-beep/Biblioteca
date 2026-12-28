import 'package:book_lookup/book_lookup.dart';
import 'package:http/http.dart' as http;

/// Monta as fontes de dados de livros na ordem e com o plano do app. Fica num
/// lugar só para o app, a tela "Fontes de dados" e as conferências usarem o
/// mesmo conjunto.
LookupOrchestrator buildOrchestrator(http.Client client, GoogleBooksProvider google) => LookupOrchestrator(
      [
        google,
        GoogleVolumeProvider(client),
        GoogleFeedProvider(client),
        OpenLibraryProvider(client),
        BrasilApiProvider(client),
        DnbProvider(client),
        BnfProvider(client),
        K10plusProvider(client),
      ],
      plan: (isbn) => planByIsbnGroup(isbn, googleKey: google.hasKey),
      providerTimeout: const Duration(seconds: 10),
      roles: AuthorRoles(client),
    );
