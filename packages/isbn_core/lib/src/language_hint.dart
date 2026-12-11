import 'isbn.dart';

/// Dica de idioma (ISO 639-1) pelo grupo de registro do ISBN.
///
/// É só uma **pista** para pré-preencher o campo "idioma da edição" quando os
/// provedores não informam; o usuário sempre pode editar. Um grupo cobre uma
/// região/língua, não necessariamente o idioma do livro (ex.: grupo 0/1 = área
/// anglófona; 85/65 = Brasil; 972/989 = Portugal).
String? languageHintFromIsbn(Isbn13 isbn) {
  final v = isbn.value;
  if (v.startsWith('9790')) return null;
  if (v.startsWith('979')) {
    final rest = v.substring(3);
    if (rest.startsWith('10')) return 'fr';
    if (rest.startsWith('11')) return 'ko';
    if (rest.startsWith('12')) return 'it';
    if (rest.startsWith('8')) return 'en'; // 979-8: EUA
    return null;
  }
  final g = v.substring(3); // após 978
  // Grupos de 1 dígito.
  switch (g[0]) {
    case '0' || '1':
      return 'en';
    case '2':
      return 'fr';
    case '3':
      return 'de';
    case '4':
      return 'ja';
    case '5':
      return 'ru';
    case '7':
      return 'zh';
  }
  // Grupos de 2 dígitos (80–94).
  final g2 = g.substring(0, 2);
  const two = {
    '84': 'es',
    '85': 'pt',
    '88': 'it',
    '89': 'ko',
    '65': 'pt', // Brasil (978-65, desde 2020)
  };
  final t = two[g2];
  if (t != null) return t;
  // Grupos de 3 dígitos.
  final g3 = g.substring(0, 3);
  const three = {
    '972': 'pt', // Portugal
    '989': 'pt', // Portugal
    '950': 'es', // Argentina
    '956': 'es', // Chile
    '958': 'es', // Colômbia
    '607': 'es', // México
    '980': 'es', // Venezuela
    '975': 'tr',
    '977': 'ar', // Egito
  };
  return three[g3];
}
