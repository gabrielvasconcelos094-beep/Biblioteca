import 'package:isbn_core/isbn_core.dart';

import 'metadata.dart';

/// Resultado tipado de um provedor. Cada caso tem tratamento próprio na UI:
/// "não achei" ≠ "sem conexão" ≠ "limite de uso" ≠ "resposta ilegível".
sealed class ProviderResult {
  final String providerId;
  const ProviderResult(this.providerId);
}

final class ProviderFound extends ProviderResult {
  final BookMetadata metadata;

  /// Corpo bruto da resposta (cache por provedor; permite refazer a fusão).
  final String rawPayload;
  const ProviderFound(super.providerId, this.metadata, this.rawPayload);
}

final class ProviderNotFound extends ProviderResult {
  /// `true` quando o provedor devolveu itens, mas nenhum com o ISBN consultado.
  final bool identifierMismatch;
  const ProviderNotFound(super.providerId, {this.identifierMismatch = false});
}

final class ProviderRateLimited extends ProviderResult {
  final Duration? retryAfter;
  const ProviderRateLimited(super.providerId, {this.retryAfter});
}

final class ProviderNetworkError extends ProviderResult {
  final String message;
  const ProviderNetworkError(super.providerId, this.message);
}

final class ProviderParseError extends ProviderResult {
  final String message;
  const ProviderParseError(super.providerId, this.message);
}

abstract interface class BookMetadataProvider {
  String get id;
  Future<ProviderResult> lookup(Isbn13 isbn);

  /// Interpreta um payload bruto já guardado (cache) com as regras atuais.
  ProviderResult parse(Isbn13 isbn, String body);
}
