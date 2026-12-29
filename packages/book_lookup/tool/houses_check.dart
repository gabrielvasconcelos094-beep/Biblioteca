// Mede a busca por título para as editoras mais lidas no Brasil, com as fontes de
// verdade: em que lugar da lista aparece a edição de cada uma.
//
//   dart run tool/houses_check.dart [--nome] [parte/total] [filtro]
//
// --nome escreve a editora junto do título, como faria quem a procura.
import 'dart:io';

import 'package:book_lookup/book_lookup.dart';
import 'package:book_lookup/src/search_query.dart';
import 'package:book_lookup/src/search_ranking.dart';
import 'package:http/http.dart' as http;

const cases = <(String, String, String)>[
  // (título, editora como se escreve, como a ficha pode dizê-la)
  ('Ilíada', 'Nova Fronteira', 'nova fronteira|ediouro|saraiva de bolso'),
  ('Odisseia', 'Nova Fronteira', 'nova fronteira|ediouro|saraiva de bolso'),
  ('Grande sertão: veredas', 'Nova Fronteira', 'nova fronteira'),
  ('Memórias de Adriano', 'Nova Fronteira', 'nova fronteira'),
  ('Ilíada', 'Penguin', 'penguin|companhia'),
  ('Odisseia', 'Penguin', 'penguin|companhia'),
  ('Dom Casmurro', 'Penguin', 'penguin|companhia'),
  ('Crime e castigo', 'Editora 34', r'\b34\b'),
  ('Os irmãos Karamázov', 'Editora 34', r'\b34\b'),
  ('Fausto', 'Editora 34', r'\b34\b'),
  ('Ilíada', 'Editora 34', r'\b34\b'),
  ('Eneida', 'Editora 34', r'\b34\b'),
  ('Noites brancas', 'Editora 34', r'\b34\b'),
  ('O idiota', 'Editora 34', r'\b34\b'),
  ('A morte de Ivan Ilitch', 'Editora 34', r'\b34\b'),
  ('O mestre e Margarida', 'Editora 34', r'\b34\b'),
  ('A metamorfose', 'Companhia das Letras', 'companhia|schwarcz'),
  ('Ensaio sobre a cegueira', 'Companhia das Letras', 'companhia|schwarcz'),
  ('Torto arado', 'Todavia', 'todavia'),
  ('O avesso da pele', 'Companhia das Letras', 'companhia|schwarcz'),
  ('Tudo é rio', 'Record', 'record'),
  ('Marrom e amarelo', 'Todavia', 'alfaguara|todavia'),
  ('Os supridores', 'Todavia', 'todavia'),
  ('Mrs. Dalloway', 'Autêntica', 'autentica'),
  ('Ao farol', 'Autêntica', 'autentica'),
  ('O pequeno príncipe', 'Autêntica', 'autentica'),
  ('Cem anos de solidão', 'Record', 'record'),
  ('Ratos e homens', 'Record', 'record|l&?pm'),
  ('A hora da estrela', 'Rocco', 'rocco'),
  ('A paixão segundo G.H.', 'Rocco', 'rocco'),
  ('Vidas secas', 'Record', 'record'),
  ('A rosa do povo', 'Record', 'record|companhia'),
  ('As vinhas da ira', 'Record', 'record'),
  ('O quinze', 'José Olympio', 'olympio'),
  ('Fogo morto', 'José Olympio', 'olympio|global'),
  ('Menino de engenho', 'José Olympio', 'olympio|global'),
  ('Dom Casmurro', 'Antofágica', 'antofagica'),
  ('Memórias póstumas de Brás Cubas', 'Antofágica', 'antofagica'),
  ('O médico e o monstro', 'Antofágica', 'antofagica'),
  ('Neuromancer', 'Aleph', 'aleph'),
  ('Duna', 'Aleph', 'aleph'),
  ('Laranja mecânica', 'Aleph', 'aleph'),
  ('Frankenstein', 'DarkSide', 'darkside|dark side'),
  ('Drácula', 'DarkSide', 'darkside|dark side'),
  ('Edgar Allan Poe: medo clássico', 'DarkSide', 'darkside|dark side'),
  ('Orgulho e preconceito', 'Martin Claret', 'claret'),
  ('A divina comédia', 'Martin Claret', 'claret'),
  ('O hobbit', 'HarperCollins', 'harper|harlequin'),
  ('O senhor dos anéis: a sociedade do anel', 'HarperCollins', 'harper|harlequin'),
  ('A menina que roubava livros', 'Intrínseca', 'intrinseca'),
  ('Belo mundo, onde você está', 'Companhia das Letras', 'companhia|schwarcz'),
  ('Um dia', 'Intrínseca', 'intrinseca'),
  ('O acontecimento', 'Fósforo', 'fosforo'),
  ('O lugar', 'Fósforo', 'fosforo'),
  ('Os anos', 'Fósforo', 'fosforo'),
  ('Admirável mundo novo', 'Biblioteca Azul', 'azul|globo'),
  ('Fahrenheit 451', 'Biblioteca Azul', 'azul|globo'),
  ('Musashi', 'Estação Liberdade', 'liberdade'),
  ('O país das neves', 'Estação Liberdade', 'liberdade'),
  ('Eu sou um gato', 'Estação Liberdade', 'liberdade'),
  ('Kindred', 'Morro Branco', 'morro branco'),
  ('A quinta estação', 'Morro Branco', 'morro branco'),
  ('Homens imprudentemente poéticos', 'Biblioteca Azul', 'azul|globo'),
  ('Salvar o fogo', 'Todavia', 'todavia'),
  ('Assassinato no Expresso do Oriente', 'HarperCollins', 'harper|harlequin'),
  ('Oblómov', 'Companhia das Letras', 'companhia|schwarcz|cosac'),
  ('O homem sem qualidades', 'Nova Fronteira', 'nova fronteira'),
  ('A arte da guerra', 'L&PM', r'l ?& ?pm|l pm'),
  ('On the road', 'L&PM', r'l ?& ?pm|l pm'),
  ('Os sofrimentos do jovem Werther', 'L&PM', r'l ?& ?pm|l pm'),
  ('Os sertões', 'Ateliê Editorial', 'atelie|ubu'),
  ('Memórias póstumas de Brás Cubas', 'Ateliê Editorial', 'atelie'),
  ('O príncipe', 'Vozes', 'vozes'),
  ('Ser e tempo', 'Vozes', 'vozes'),
  ('Vigiar e punir', 'Vozes', 'vozes'),
  ('Fenomenologia do espírito', 'Vozes', 'vozes'),
  ('Os três mosqueteiros', 'Zahar', 'zahar'),
  ('O conde de Monte Cristo', 'Zahar', 'zahar'),
  ('Alice', 'Zahar', 'zahar'),
  ('O diário de Bridget Jones', 'Record', 'record|paralela'),
  ('Capitães da areia', 'Bertrand Brasil', 'bertrand|record|companhia'),
  ('O velho e o mar', 'Bertrand Brasil', 'bertrand'),
  ('O sol é para todos', 'José Olympio', 'olympio'),
  ('Os sertões', 'Ubu', 'ubu'),
  ('Pele negra, máscaras brancas', 'Ubu', 'ubu'),
  ('A queda do céu', 'Companhia das Letras', 'companhia|schwarcz'),
  ('O capital', 'Boitempo', 'boitempo'),
  ('Mulheres, raça e classe', 'Boitempo', 'boitempo'),
  ('A sociedade do cansaço', 'Vozes', 'vozes'),
  ('Manifesto comunista', 'Boitempo', 'boitempo'),
  ('A distinção', 'Zouk', 'zouk|edusp'),
  ('Investigação sobre o entendimento humano', 'Unesp', 'unesp'),
  ('Ensaios morais, políticos e literários', 'Unesp', 'unesp|topbooks'),
  ('A utilidade do inútil', 'Zahar', 'zahar'),
  ('Obra aberta', 'Perspectiva', 'perspectiva'),
  ('A estrutura das revoluções científicas', 'Perspectiva', 'perspectiva'),
  ('Mimesis', 'Perspectiva', 'perspectiva'),
  ('Quem tem medo do feminismo negro', 'Companhia das Letras', 'companhia|schwarcz'),
  ('Lugar de fala', 'Jandaíra', 'jandaira|polen|letramento'),
  ('Racismo estrutural', 'Jandaíra', 'jandaira|polen|letramento'),
  ('Interseccionalidade', 'Jandaíra', 'jandaira|polen|boitempo'),
  ('A cachorra', 'Intrínseca', 'intrinseca'),
  ('Se Deus me chamar não vou', 'Nós', r'\bnos\b'),
  ('O corpo interminável', 'Record', 'record'),
  ('Tomates verdes fritos', 'Globo', 'globo'),
  ('A redoma de vidro', 'Biblioteca Azul', 'azul|globo'),
  ('A bolsa amarela', 'Casa Lygia Bojunga', 'bojunga|agir'),
  ('Vozes de Tchernóbil', 'Companhia das Letras', 'companhia|schwarcz'),
  ('Garota exemplar', 'Intrínseca', 'intrinseca'),
  ('Eu, Tituba', 'Rosa dos Tempos', 'rosa dos tempos|record'),
  ('Hibisco roxo', 'Companhia das Letras', 'companhia|schwarcz'),
  ('Um teto todo seu', 'Tordesilhas', 'tordesilhas'),
  ('Quarto de despejo', 'Ática', 'atica'),
  ('Ájax', 'Editora 34', r'\b34\b'),
  ('Contos de Kolimá', 'Editora 34', r'\b34\b'),
  ('Anna Kariênina', 'Editora 34', r'\b34\b'),
  ('Mil platôs', 'Editora 34', r'\b34\b'),
  ('Salões de Paris', 'Carambaia', 'carambaia'),
  ('Kallocaína', 'Carambaia', 'carambaia'),
  ('Tempestades de aço', 'Carambaia', 'carambaia'),
  ('Cartas a um jovem poeta', 'Biblioteca Azul', 'azul|globo'),
];

Future<void> main(List<String> args) async {
  final named = args.contains('--nome');
  final part = args.where((a) => RegExp(r'^\d+/\d+$').hasMatch(a)).firstOrNull?.split('/').map(int.parse).toList() ?? [0, 1];
  final want = args.where((a) => !a.startsWith('--') && !a.contains('/')).firstOrNull?.toLowerCase();
  final client = http.Client();
  final search = BookSearch(client, google: GoogleBooksProvider(client), timeout: const Duration(seconds: 15));
  var i = -1;
  for (final (title, house, says) in cases) {
    if (want != null && !house.toLowerCase().contains(want)) continue;
    if (++i % part[1] != part[0]) continue;
    final l = await search.search(named ? '$title $house' : title, clubs: true);
    final asked = SearchRanking(SearchQuery(title), const ['pt']);
    final hits = [
      for (final (n, r) in l.indexed)
        if (r.publisher != null && RegExp(says).hasMatch(foldText(r.publisher!)) && asked.fits(r) && asked.isAsked(r)) (n + 1, r),
    ];
    final first = hits.firstOrNull;
    stdout.writeln('${(first?.$1 ?? 0).toString().padLeft(3)}  ${house.padRight(20)} ${title.padRight(42)} de ${l.length}'
        '${first == null ? '' : '  ${first.$2.publisher}, ${first.$2.year}, ${first.$2.isbn?.value}'}');
  }
  client.close();
}
