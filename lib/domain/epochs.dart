import '../data/app_database.dart';
import 'origins.dart';

/// A época da humanidade em que cada livro nasceu, pelo ano em que a obra foi
/// escrita, e a época que mais marcou as leituras de um ano. É brincadeira feita com
/// dado de verdade: só entram os livros em que a pessoa anotou o ano.
///
/// As quatro idades são as dos livros de escola (476, 1453 e 1789 separam uma da
/// outra; o ano 1000 divide a Média em Alta e Baixa). As repartições de dentro delas
/// são do app. Datas aproximadas levam [Moment.about].

class Moment {
  final int year;
  final String text;
  final bool about;
  const Moment(this.year, this.text, {this.about = false});

  /// "1455", "c. 1200 a.C.".
  String get when => '${about ? 'c. ' : ''}${originalYearText(year)}';
}

enum Epoch {
  tablets('Primeiras escritas', 'das primeiras escritas', 'Antiguidade', null, -801, 3, [
    Moment(-3200, 'a escrita surgir na Mesopotâmia', about: true),
    Moment(-2560, 'a Grande Pirâmide de Gizé ficar pronta', about: true),
    Moment(-1750, 'o Código de Hamurábi ser gravado na pedra', about: true),
    Moment(-1323, 'Tutancâmon ser sepultado', about: true),
    Moment(-1200, 'Gilgamesh ganhar a sua versão clássica', about: true),
  ]),
  philosophers('Tempo dos filósofos', 'do tempo dos filósofos', 'Antiguidade', -800, -324, 3, [
    Moment(-776, 'os primeiros Jogos Olímpicos de que há registro'),
    Moment(-551, 'Confúcio nascer na China, segundo a tradição'),
    Moment(-490, 'a batalha de Maratona'),
    Moment(-447, 'o Partenon começar a subir em Atenas'),
    Moment(-399, 'Sócrates ir a julgamento'),
    Moment(-331, 'Alexandre fundar Alexandria'),
  ]),
  wall('Tempo da Grande Muralha', 'do tempo da Grande Muralha', 'Antiguidade', -323, -31, 3, [
    Moment(-300, 'Euclides escrever os Elementos', about: true),
    Moment(-280, 'a Biblioteca de Alexandria juntar os seus rolos', about: true),
    Moment(-215, 'a China unir os seus muros na Grande Muralha', about: true),
    Moment(-196, 'a Pedra de Roseta ser gravada'),
    Moment(-44, 'Júlio César ser morto no Senado'),
  ]),
  rome('Império Romano', 'dos dias do Império Romano', 'Antiguidade', -30, 476, 3, [
    Moment(-19, 'Roma receber a Eneida, que Virgílio não terminou'),
    Moment(79, 'o Vesúvio cobrir Pompeia'),
    Moment(80, 'o Coliseu abrir as portas'),
    Moment(105, 'o papel ser apresentado à corte da China'),
    Moment(300, 'o livro de páginas tomar o lugar do rolo', about: true),
    Moment(330, 'Constantinopla virar capital'),
    Moment(476, 'o último imperador de Roma cair'),
  ]),
  wisdom('Alta Idade Média', 'da Alta Idade Média', 'Idade Média', 477, 1000, 3, [
    Moment(537, 'Santa Sofia ficar pronta em Constantinopla'),
    Moment(622, 'Maomé partir para Medina'),
    Moment(800, 'Carlos Magno ser coroado imperador'),
    Moment(830, 'a Casa da Sabedoria reunir sábios em Bagdá', about: true),
    Moment(868, 'a China imprimir o Sutra do Diamante'),
    Moment(1000, 'os vikings chegarem à América', about: true),
  ]),
  cathedrals('Tempo das catedrais', 'do tempo das catedrais', 'Idade Média', 1001, 1452, 3, [
    Moment(1008, 'a corte do Japão ler O Romance do Genji', about: true),
    Moment(1088, 'a universidade nascer em Bolonha, segundo a tradição'),
    Moment(1163, 'Notre-Dame de Paris começar a ser erguida', about: true),
    Moment(1215, 'o rei da Inglaterra selar a Magna Carta'),
    Moment(1271, 'Marco Polo sair de Veneza'),
    Moment(1347, 'a peste negra chegar à Europa'),
    Moment(1377, 'a Coreia imprimir com tipos de metal'),
    Moment(1420, 'Machu Picchu começar a ser erguida', about: true),
  ]),
  renaissance('Renascimento', 'do Renascimento', 'Idade Moderna', 1453, 1599, 2, [
    Moment(1455, 'Gutenberg terminar a sua Bíblia', about: true),
    Moment(1492, 'Colombo cruzar o Atlântico'),
    Moment(1500, 'a frota de Cabral chegar à costa do Brasil'),
    Moment(1512, 'o teto da Capela Sistina ser mostrado'),
    Moment(1522, 'a primeira volta ao mundo se completar'),
    Moment(1543, 'Copérnico pôr o Sol no centro'),
    Moment(1572, 'Os Lusíadas saírem em Lisboa'),
    Moment(1599, 'o teatro Globe abrir em Londres'),
  ]),
  baroque('Tempo do Barroco', 'do tempo do Barroco', 'Idade Moderna', 1600, 1714, 2, [
    Moment(1605, 'Dom Quixote sair à venda em Madri'),
    Moment(1609, 'Galileu apontar a luneta para o céu'),
    Moment(1632, 'o Taj Mahal começar a ser erguido', about: true),
    Moment(1666, 'Londres pegar fogo'),
    Moment(1687, 'Newton publicar os Principia'),
    Moment(1703, 'São Petersburgo ser fundada'),
  ]),
  enlightenment('Século das Luzes', 'do Século das Luzes', 'Idade Moderna', 1715, 1788, 2, [
    Moment(1719, 'Robinson Crusoé chegar às livrarias'),
    Moment(1751, 'a Enciclopédia de Diderot começar a sair'),
    Moment(1755, 'um terremoto derrubar Lisboa'),
    Moment(1763, 'o Rio virar a capital da colônia'),
    Moment(1776, 'os Estados Unidos declararem independência'),
    Moment(1783, 'o primeiro voo de balão com gente dentro'),
  ]),
  revolutions('Era das revoluções', 'da era das revoluções', 'Idade Contemporânea', 1789, 1849, 1.4, [
    Moment(1789, 'a Bastilha cair em Paris'),
    Moment(1804, 'o Haiti se tornar independente'),
    Moment(1808, 'a Imprensa Régia abrir no Rio de Janeiro'),
    Moment(1822, 'o Brasil se tornar independente'),
    Moment(1824, 'a Nona de Beethoven estrear em Viena'),
    Moment(1825, 'o trem a vapor levar passageiros na Inglaterra'),
    Moment(1839, 'o daguerreótipo ser mostrado ao mundo'),
  ]),
  steam('Era do vapor', 'da era do vapor', 'Idade Contemporânea', 1850, 1900, 1.4, [
    Moment(1859, 'Darwin publicar A Origem das Espécies'),
    Moment(1865, 'Alice cair na toca do coelho'),
    Moment(1869, 'o Canal de Suez ser aberto'),
    Moment(1876, 'o telefone falar pela primeira vez'),
    Moment(1888, 'a escravidão ser abolida no Brasil'),
    Moment(1889, 'a Torre Eiffel ser inaugurada'),
    Moment(1895, 'os Lumière projetarem o seu cinema em Paris'),
    Moment(1897, 'a Academia Brasileira de Letras ser fundada'),
  ]),
  belleEpoque('Belle Époque', 'da Belle Époque', 'Idade Contemporânea', 1901, 1918, 1, [
    Moment(1901, 'o primeiro Nobel de Literatura ser entregue'),
    Moment(1905, 'Einstein publicar a relatividade restrita'),
    Moment(1906, 'o 14-Bis de Santos Dumont voar em Paris'),
    Moment(1912, 'o Titanic afundar'),
    Moment(1914, 'a Primeira Guerra começar'),
    Moment(1918, 'a Primeira Guerra terminar'),
  ]),
  modernists('Anos modernistas', 'dos anos modernistas', 'Idade Contemporânea', 1919, 1945, 1, [
    Moment(1922, 'a Semana de Arte Moderna em São Paulo'),
    Moment(1927, 'o cinema começar a falar'),
    Moment(1928, 'Fleming encontrar a penicilina'),
    Moment(1931, 'o Cristo Redentor ser inaugurado'),
    Moment(1932, 'as mulheres conquistarem o voto no Brasil'),
    Moment(1935, 'os livros de bolso da Penguin custarem seis pence'),
    Moment(1939, 'a Segunda Guerra começar'),
    Moment(1945, 'a Segunda Guerra terminar'),
  ]),
  space('Corrida espacial', 'dos anos da corrida espacial', 'Idade Contemporânea', 1946, 1989, 1, [
    Moment(1950, 'a televisão estrear no Brasil'),
    Moment(1953, 'o DNA revelar a sua dupla hélice'),
    Moment(1957, 'o Sputnik dar a volta na Terra'),
    Moment(1960, 'Brasília ser inaugurada'),
    Moment(1969, 'alguém pisar na Lua pela primeira vez'),
    Moment(1977, 'as sondas Voyager partirem'),
    Moment(1985, 'a ditadura acabar no Brasil'),
    Moment(1989, 'o Muro de Berlim cair'),
  ]),
  millennium('Virada do milênio', 'da virada do milênio', 'Idade Contemporânea', 1990, 2006, 1, [
    Moment(1991, 'a web ser aberta ao público'),
    Moment(1994, 'o real começar a circular no Brasil'),
    Moment(1997, 'a ovelha Dolly ser apresentada'),
    Moment(1998, 'José Saramago receber o Nobel'),
    Moment(2001, 'a Wikipédia entrar no ar'),
    Moment(2003, 'o genoma humano ser dado por completo'),
  ]),
  screens('Era das telas', 'da era das telas', 'Idade Contemporânea', 2007, null, 1, [
    Moment(2007, 'o iPhone e o Kindle chegarem às lojas'),
    Moment(2012, 'o bóson de Higgs ser encontrado'),
    Moment(2015, 'as ondas gravitacionais serem ouvidas'),
    Moment(2019, 'a primeira foto de um buraco negro'),
    Moment(2020, 'o mundo se fechar em casa na pandemia'),
    Moment(2022, 'as primeiras imagens do telescópio Webb'),
  ]);

  /// "Renascimento" e "do Renascimento", como em "Você é do Renascimento".
  final String name, ofIt, age;

  /// Primeiro e último ano; nulo = sem limite daquele lado.
  final int? from, to;

  /// O antigo pesa mais: quase todo mundo lê mais livros recentes, e sem isso todas as
  /// pessoas seriam do século XX.
  final double weight;

  /// O que se podia ver, para completar "Você teria visto…", do mais antigo ao mais novo.
  final List<Moment> moments;
  const Epoch(this.name, this.ofIt, this.age, this.from, this.to, this.weight, this.moments);

  static Epoch of(int year) => values.firstWhere((e) => e.to == null || year <= e.to!);

  /// "1453 a 1599", "até 801 a.C.", "de 2007 em diante".
  String get span => from == null ? 'até ${originalYearText(to!)}' : (to == null ? 'de $from em diante' : '${from! < 0 && to! < 0 ? -from! : originalYearText(from!)} a ${originalYearText(to!)}');
}

/// A época de um ano de leitura.
class EpochPick {
  final Epoch epoch;

  /// Os livros nascidos nela, do mais antigo ao mais novo, entre os [dated] com ano.
  final List<BookRow> books;
  final int dated;

  /// As outras em que houve livro, da que mais pesou à que menos pesou.
  final List<Epoch> others;
  const EpochPick(this.epoch, this.books, this.dated, this.others);

  /// O livro do meio dá o ano de "nascimento": é um ano que a pessoa leu de verdade.
  BookRow get anchor => books[(books.length - 1) ~/ 2];
  int get year => anchor.originalYear!;

  /// Os três acontecimentos mais próximos desse ano, em ordem.
  List<Moment> get seen {
    final l = [...epoch.moments]..sort((a, b) {
        final d = (a.year - year).abs().compareTo((b.year - year).abs());
        return d != 0 ? d : a.year.compareTo(b.year);
      });
    return l.take(3).toList()..sort((a, b) => a.year.compareTo(b.year));
  }
}

/// Precisa de três livros com o ano da obra e de uma época com dois: um só não diz de
/// onde alguém é.
EpochPick? epochOf(Iterable<BookRow> books) {
  final dated = [for (final b in books) if (b.originalYear != null) b]
    ..sort((a, b) => a.originalYear != b.originalYear ? a.originalYear!.compareTo(b.originalYear!) : a.id.compareTo(b.id));
  if (dated.length < 3) return null;
  final by = <Epoch, List<BookRow>>{};
  for (final b in dated) {
    (by[Epoch.of(b.originalYear!)] ??= []).add(b);
  }
  // Em empate, a mais antiga.
  int order(Epoch a, Epoch b) {
    final d = (by[b]!.length * b.weight).compareTo(by[a]!.length * a.weight);
    return d != 0 ? d : a.index.compareTo(b.index);
  }

  final firm = [for (final e in by.keys) if (by[e]!.length > 1) e]..sort(order);
  if (firm.isEmpty) return null;
  return EpochPick(firm.first, by[firm.first]!, dated.length, [for (final e in by.keys) if (e != firm.first) e]..sort(order));
}
