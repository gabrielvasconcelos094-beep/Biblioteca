/// Motivos pelos quais um código lido (ou digitado) não é aceito como ISBN.
enum RejectReason {
  /// Vazio / sem dígitos.
  empty,

  /// Leitura de câmera que não é um EAN-13 de 13 dígitos.
  notEan13,

  /// Tamanho inválido na digitação manual (nem 10 nem 13 dígitos).
  wrongLength,

  /// Dígito verificador não confere.
  badChecksum,

  /// EAN-13 válido, porém sem prefixo Bookland (978/979) — ex.: produto comum.
  notBookland,

  /// Prefixo 977: ISSN (periódico), não é livro.
  issn,

  /// Prefixo 979-0: ISMN (partitura musical), não é livro.
  ismn,
}

/// ISBN-13 canônico: exatamente 13 dígitos, prefixo 978/979, dígito verificador válido.
///
/// É a chave de identidade de um livro em todo o app. Só se obtém uma instância
/// por [validateScannedEan13] ou [parseManual]; nunca por construção direta.
final class Isbn13 {
  /// Os 13 dígitos, sem hífens.
  final String value;

  const Isbn13._(this.value);

  /// Prefixo (978 ou 979).
  String get prefix => value.substring(0, 3);

  /// ISBN-10 equivalente — só existe para o prefixo 978.
  String? get isbn10 {
    if (prefix != '978') return null;
    final body = value.substring(3, 12);
    final check = isbn10CheckDigit(body);
    return '$body$check';
  }

  @override
  bool operator ==(Object other) => other is Isbn13 && other.value == value;

  @override
  int get hashCode => value.hashCode;

  @override
  String toString() => value;
}

/// Resultado tipado da validação de um código.
sealed class IsbnResult {
  const IsbnResult();
}

final class IsbnAccepted extends IsbnResult {
  final Isbn13 isbn;
  const IsbnAccepted(this.isbn);
}

final class IsbnRejected extends IsbnResult {
  final RejectReason reason;

  /// Valor original (para diagnóstico e mensagem ao usuário).
  final String raw;
  const IsbnRejected(this.reason, this.raw);
}

bool _isDigits(String s) {
  if (s.isEmpty) return false;
  for (final c in s.codeUnits) {
    if (c < 0x30 || c > 0x39) return false;
  }
  return true;
}

/// Dígito verificador EAN-13/ISBN-13 para os 12 primeiros dígitos.
int ean13CheckDigit(String first12) {
  assert(first12.length == 12 && _isDigits(first12));
  var sum = 0;
  for (var i = 0; i < 12; i++) {
    final d = first12.codeUnitAt(i) - 0x30;
    sum += i.isEven ? d : d * 3;
  }
  return (10 - sum % 10) % 10;
}

/// Dígito verificador ISBN-10 ('X' = 10) para os 9 primeiros dígitos.
String isbn10CheckDigit(String first9) {
  assert(first9.length == 9 && _isDigits(first9));
  var sum = 0;
  for (var i = 0; i < 9; i++) {
    sum += (first9.codeUnitAt(i) - 0x30) * (10 - i);
  }
  final check = (11 - sum % 11) % 11;
  return check == 10 ? 'X' : '$check';
}

bool _isbn10Valid(String s) {
  if (s.length != 10) return false;
  var sum = 0;
  for (var i = 0; i < 10; i++) {
    final c = s.codeUnitAt(i);
    int v;
    if (i == 9 && (c == 0x58 || c == 0x78)) {
      v = 10;
    } else if (c >= 0x30 && c <= 0x39) {
      v = c - 0x30;
    } else {
      return false;
    }
    sum += v * (10 - i);
  }
  return sum % 11 == 0;
}

/// Classifica o prefixo de um EAN-13 já com dígito verificador válido.
RejectReason? _prefixRejection(String ean) {
  if (ean.startsWith('977')) return RejectReason.issn;
  if (ean.startsWith('9790')) return RejectReason.ismn;
  if (ean.startsWith('978') || ean.startsWith('979')) return null;
  return RejectReason.notBookland;
}

/// Valida um valor lido da câmera (ML Kit já entrega só dígitos para EAN-13).
///
/// Câmera nunca produz ISBN-10: livros trazem sempre EAN-13 978/979.
IsbnResult validateScannedEan13(String raw) {
  final v = raw.trim();
  if (v.isEmpty) return IsbnRejected(RejectReason.empty, raw);
  if (v.length != 13 || !_isDigits(v)) {
    return IsbnRejected(RejectReason.notEan13, raw);
  }
  if (ean13CheckDigit(v.substring(0, 12)) != v.codeUnitAt(12) - 0x30) {
    return IsbnRejected(RejectReason.badChecksum, raw);
  }
  final rejection = _prefixRejection(v);
  if (rejection != null) return IsbnRejected(rejection, raw);
  return IsbnAccepted(Isbn13._(v));
}

final RegExp _isbnLabel = RegExp(r'^\s*(?:isbn(?:[-\s]?1[03])?\s*:?\s*)', caseSensitive: false);

/// Interpreta ISBN digitado ou vindo de provedores: ISBN-10 ou ISBN-13, com
/// hífens, espaços e rótulo "ISBN"/"ISBN-13:". ISBN-10 é convertido para 13.
IsbnResult parseManual(String raw) {
  var s = raw.replaceFirst(_isbnLabel, '');
  s = s.replaceAll(RegExp(r'[\s\-–—]'), '');
  if (s.isEmpty) return IsbnRejected(RejectReason.empty, raw);

  if (s.length == 10) {
    if (!_isbn10Valid(s)) return IsbnRejected(RejectReason.badChecksum, raw);
    final body = '978${s.substring(0, 9)}';
    final ean = '$body${ean13CheckDigit(body)}';
    return IsbnAccepted(Isbn13._(ean));
  }
  if (s.length == 13 && _isDigits(s)) {
    if (ean13CheckDigit(s.substring(0, 12)) != s.codeUnitAt(12) - 0x30) {
      return IsbnRejected(RejectReason.badChecksum, raw);
    }
    final rejection = _prefixRejection(s);
    if (rejection != null) return IsbnRejected(rejection, raw);
    return IsbnAccepted(Isbn13._(s));
  }
  return IsbnRejected(RejectReason.wrongLength, raw);
}
