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
      LookupFailure.network => 'Sem conexão com os serviços de livros',
      LookupFailure.rateLimited => 'Limite de consultas atingido',
      LookupFailure.notFound => 'Não encontrei dados para este ISBN',
    };

String failureBody(LookupFailure f) => switch (f) {
      LookupFailure.network =>
        'O ISBN foi lido corretamente e está guardado. Você pode tentar de novo, '
            'preencher à mão ou salvar só com o ISBN e completar depois.',
      LookupFailure.rateLimited =>
        'Os serviços pediram para esperar um pouco. O ISBN está guardado: '
            'tente de novo em instantes ou salve para completar depois.',
      LookupFailure.notFound =>
        'Os serviços consultados não têm este livro. O ISBN está guardado: '
            'preencha os dados à mão.',
    };
