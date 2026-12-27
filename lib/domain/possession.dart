import '../data/app_database.dart';

/// A posse de um livro, que nada tem a ver com a situação de leitura: pode-se ter
/// o impresso, o digital, os dois ou nenhum, e querer ler, estar lendo ou já ter
/// lido em qualquer um dos casos.

/// Na estante: o impresso é da pessoa.
bool hasPrint(BookRow b) => b.acquisition == 'owned' || b.acquisition == 'purchased';

/// No Kindle ou em outro formato digital.
bool hasDigital(BookRow b) => b.digital != null;

/// Está em algum dos dois acervos.
bool isOwned(BookRow b) => hasPrint(b) || hasDigital(b);

/// Comprado, em qualquer um dos formatos.
bool isBought(BookRow b) => b.acquisition == 'purchased' || (hasDigital(b) && (b.digitalBought ?? false));

/// De outra pessoa ou alugado: está por perto, mas não é do acervo.
bool isBorrowed(BookRow b) => b.acquisition == 'borrowed' || b.acquisition == 'rented';

/// Dá para começar a ler agora: é da pessoa ou está emprestado a ela.
bool atHand(BookRow b) => b.acquisition != 'none' || hasDigital(b);

/// Lido numa tela: o progresso começa em porcentagem. Vale o que se disse da leitura
/// [r]; sem isso, o exemplar que há.
bool onScreen(BookRow b, [ReadRow? r]) => switch (r?.medium) {
      'digital' => true,
      'print' => false,
      _ => b.format == 'ebook' || (b.acquisition == 'none' && hasDigital(b)),
    };

const kDigitalLabels = {'kindle': 'Kindle', 'other': 'Outro digital'};
String digitalLabel(String key) => kDigitalLabels[key] ?? 'Digital';

/// "Na estante e no Kindle", "Emprestado de alguém", "Não tenho".
String possessionText(BookRow b) {
  final print = switch (b.acquisition) { 'owned' || 'purchased' => 'Na estante', 'borrowed' => 'Emprestado de alguém', 'rented' => 'Alugado', _ => null };
  final screen = switch (b.digital) { null => null, 'kindle' => 'no Kindle', _ => 'em formato digital' };
  if (print == null) return screen == null ? 'Não tenho' : screen[0].toUpperCase() + screen.substring(1);
  return screen == null ? print : '$print e $screen';
}

/// Em que exemplar se lê: o de papel, o da tela ou os dois.
const kMediums = {'print': 'No impresso', 'digital': 'No Kindle', 'both': 'Nos dois'};

/// O exemplar de uma leitura: o que a pessoa disse ou, se só há um, ele. Tendo os dois
/// e nada dito, não se sabe.
String? mediumOf(BookRow b, ReadRow r) {
  if (r.medium case final m? when kMediums.containsKey(m)) return m;
  final print = b.acquisition != 'none', screen = hasDigital(b);
  return print == screen ? null : (print ? 'print' : 'digital');
}

/// Vale perguntar: o livro está no papel e na tela, e não se disse em qual se lê. Nos
/// outros casos o app supõe pelo exemplar que há, e a pessoa corrige se foi diferente.
bool asksMedium(BookRow b, ReadRow r) => r.medium == null && b.acquisition != 'none' && hasDigital(b);

/// "No impresso", "No Kindle", "Nos dois". Sem o digital no acervo, não se sabe qual foi a tela.
String mediumLabel(BookRow b, String m) => m == 'digital' && b.digital != 'kindle' ? 'No digital' : kMediums[m]!;

/// O mesmo, no meio de uma frase.
String mediumInline(BookRow b, String m) => mediumLabel(b, m).toLowerCase().replaceFirst('kindle', 'Kindle');
