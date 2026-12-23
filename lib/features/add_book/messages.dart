import 'package:isbn_core/isbn_core.dart';

import 'add_book_flow.dart';

/// Textos ao usuário: cada causa de falha tem a sua mensagem — reconhecimento,
/// validação, rede e consulta bibliográfica nunca se confundem.
String rejectMessage(RejectReason r) => switch (r) {
      RejectReason.empty => 'Digite um ISBN.',
      RejectReason.notEan13 => 'Isto não parece um código de barras de livro.',
      RejectReason.wrongLength => 'O ISBN deve ter 10 ou 13 dígitos.',
      RejectReason.badChecksum =>
        'Dígito verificador inválido — leia de novo ou confira a digitação.',
      RejectReason.notBookland => 'Este código não é de um livro (não começa com 978/979).',
      RejectReason.issn => 'Código de revista/periódico (ISSN), não de livro.',
      RejectReason.ismn => 'Código de partitura musical (ISMN), não de livro.',
    };

String failureTitle(LookupFailure f) => switch (f) {
      LookupFailure.network => 'Sem conexão com as fontes de livros',
      LookupFailure.rateLimited => 'As fontes pediram para esperar',
      LookupFailure.notFound => 'Nenhuma fonte conhece este ISBN',
      LookupFailure.inconclusive => 'Nem todas as fontes responderam',
    };

String failureBody(LookupFailure f) => switch (f) {
      LookupFailure.network => 'O código foi lido certo. Falta só a internet para buscar título, autor e capa.',
      LookupFailure.rateLimited =>
        'O código foi lido certo, mas o limite de consultas gratuitas de uma das fontes acabou por enquanto.',
      LookupFailure.notFound =>
        'O código foi lido certo, mas este livro não está nos catálogos consultados. Procure pelo título ou preencha à mão.',
      LookupFailure.inconclusive =>
        'O código foi lido certo. As fontes que responderam não têm este livro; as outras podem ter.',
    };
