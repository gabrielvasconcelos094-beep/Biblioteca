/// Os cards do Início: id e nome, na ordem de fábrica. Ids antigos que saíram daqui
/// (guardados como ocultos ou na ordem) são ignorados.
const kHomeCards = <String, String>{
  'streak': 'Hoje: sequência, minutos e páginas',
  'yearly': 'Livros e meta do ano',
  'later': 'Próximos livros',
  'quote': 'Um trecho por dia',
  'shelves': 'Onde está…?',
  'calendar': 'Páginas por dia do mês',
  'feed': 'Feed: o seu dia a dia com os livros',
  'lists': 'Quero ler, emprestados, pausados…',
  'collections': 'Coleções',
  'tags': 'Autores, séries, tags e idiomas',
  'rewind': 'Retrospectivas',
};

/// A ordem guardada ("later,streak,…"), completa: um card que ela não conhece, de uma
/// versão mais nova, entra logo depois do que vem antes dele de fábrica.
List<String> homeOrder(String? saved) {
  final out = <String>[
    for (final id in {...?saved?.split(',')})
      if (kHomeCards.containsKey(id)) id,
  ];
  String? before;
  for (final id in kHomeCards.keys) {
    if (!out.contains(id)) out.insert(before == null ? 0 : out.indexOf(before) + 1, id);
    before = id;
  }
  return out;
}
