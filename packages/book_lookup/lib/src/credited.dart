import 'tidy_text.dart';

/// Quem a Open Library diz que escreveu, quando dá para acreditar.
///
/// O registro OL2965820A era o "autor não identificado" dela, ligado a centenas
/// de livros de gente diferente. Em junho de 2026 alguém o renomeou para
/// "Raphael Montes", e "Grande sertão: veredas" e "Absalão, Absalão!" passaram a
/// sair com esse autor. O Raphael Montes de verdade tem outros registros.
const _notAnAuthor = {'OL2965820A'};

/// Como as bases escrevem "não sei quem escreveu".
const _nobody = {
  '', 'na', 'none', 'null', 'noname', 'noauthor', 'unknown', 'unknownauthor', 'authorunknown', 'invalidauthor', //
  'authornotidentified', 'notidentified', 'semautor', 'autordesconhecido', 'autoranaoidentificada', 'autornaoidentificado', 'desconhecido', //
};

final _latin = RegExp(r'\p{Script=Latin}', unicode: true);
final _anyLetter = RegExp(r'\p{L}', unicode: true);

/// [name] é um nome, e não um "sem autor". [key]: o registro na Open Library
/// (`/authors/OL…A`), que decide quando o nome engana.
bool isAuthor(String name, {String? key}) =>
    !_notAnAuthor.contains(key?.split('/').last) && !(_nobody.contains(nameKey(name)) && !_foreignLetters(name));

bool _foreignLetters(String s) => _anyLetter.hasMatch(s) && !_latin.hasMatch(s);

/// Escrito noutro alfabeto ("Фёдор Достоевский"). A Open Library guarda a obra
/// no original: numa edição brasileira, o nome de qualquer outra fonte serve mais.
bool isForeignScript(String name) => _foreignLetters(name);

/// A BrasilAPI repassa os autores da Open Library só pelo nome, sem o registro.
/// Vindo dela, este não prova nada: as outras fontes têm os livros dele.
bool isSuspectWithoutKey(String name) => nameKey(name) == 'raphaelmontes';

/// "Dostoiévski, Fiódor" → "Fiódor Dostoiévski". Só com um sobrenome sozinho
/// antes da vírgula: "Gilles Deleuze, Félix Guattari" são duas pessoas.
String uninverted(String name) {
  final m = RegExp(r'^([^\s,]+),\s*([^,\d]+)$').firstMatch(name.trim());
  if (m == null || const {'jr', 'junior', 'filho', 'neto', 'sobrinho', 'phd', 'md'}.contains(nameKey(m[2]!))) return name;
  return '${m[2]!.trim()} ${m[1]}';
}

/// Páginas que uma fonte pode ter contado. A CBL e o Google usam 0, 1 ou 2
/// quando não sabem.
int? plausiblePages(Object? n) => n is int && n >= 5 && n < 20000 ? n : null;
