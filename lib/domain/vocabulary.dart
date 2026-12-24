/// O vocabulário de partida das classificações: seis dimensões, os grupos de cada
/// uma e as classificações. Vai para o banco uma vez só; dali em diante é da
/// pessoa, que renomeia, cria, desativa e exclui o que quiser.
///
/// Os códigos nunca mudam: é por eles que o app reconhece uma classificação cujo
/// nome a pessoa trocou.
library;

/// Uma classificação de partida.
class SeedTag {
  final String code, name;

  /// O que quer dizer, quando o nome sozinho deixa dúvida.
  final String? hint;

  /// Código da mais ampla de que esta faz parte: quem tem Soneto tem Poesia.
  final String? within;

  /// Ano em que o movimento nasceu: antes dele nenhuma obra pode pertencer.
  final int? since;
  const SeedTag(this.code, this.name, {this.hint, this.within, this.since});
}

class SeedGroup {
  final String? code, name;
  final List<SeedTag> tags;
  const SeedGroup(this.code, this.name, this.tags);

  /// As classificações ficam direto na dimensão.
  const SeedGroup.bare(this.tags)
      : code = null,
        name = null;
}

class SeedDimension {
  final String code, name;

  /// Para os chips e as linhas estreitas.
  final String short;
  final String about;
  final List<SeedGroup> groups;
  const SeedDimension(this.code, this.name, this.short, this.about, this.groups);
}

const kDimNature = 'area', kDimForm = 'genero', kDimMovement = 'movimento', kDimTradition = 'tradicao', kDimTheme = 'tema', kDimStyle = 'estilo';
const kFiction = 'ficcao', kNonFiction = 'nao_ficcao';

const kVocabulary = <SeedDimension>[
  SeedDimension(kDimNature, 'Natureza e área', 'Área', 'O que a obra é e a que campo pertence', [
    SeedGroup('natureza', 'Natureza', [
      SeedTag(kFiction, 'Ficção', within: 'literatura'),
      SeedTag(kNonFiction, 'Não-ficção'),
    ]),
    SeedGroup('conhecimento', 'Áreas do conhecimento', [
      SeedTag('literatura', 'Literatura', hint: 'Obras literárias, e também estudos e crítica sobre elas'),
      SeedTag('filosofia', 'Filosofia'),
      SeedTag('historia', 'História', hint: 'Estudos de história; para um romance passado em outra época, use Romance histórico'),
      SeedTag('psicologia', 'Psicologia', hint: 'Livros da área; para o tratamento da mente num romance, use Realismo psicológico'),
      SeedTag('psicanalise', 'Psicanálise'),
      SeedTag('sociologia', 'Sociologia'),
      SeedTag('antropologia', 'Antropologia'),
      SeedTag('politica', 'Política', hint: 'Teoria, análise e história política'),
      SeedTag('ciencias_naturais', 'Ciências naturais'),
      SeedTag('biologia', 'Biologia', within: 'ciencias_naturais'),
      SeedTag('fisica', 'Física', within: 'ciencias_naturais'),
      SeedTag('matematica', 'Matemática'),
      SeedTag('astronomia', 'Astronomia', within: 'ciencias_naturais'),
      SeedTag('geografia', 'Geografia'),
      SeedTag('linguistica', 'Linguística', within: 'linguagem'),
      SeedTag('ciencias_religiao', 'Ciências da religião', hint: 'A religião como campo de estudo; para livros que apenas tratam dela, use o tema Religião', within: 'religiao'),
      SeedTag('teologia', 'Teologia', within: 'religiao'),
      SeedTag('artes', 'Artes', hint: 'Livros sobre artes visuais, música, cinema e outras', within: 'arte'),
      SeedTag('pedagogia', 'Pedagogia', hint: 'A educação como campo de estudo; para livros que apenas tratam dela, use o tema Educação', within: 'educacao'),
      SeedTag('economia', 'Economia'),
    ]),
  ]),
  SeedDimension(kDimForm, 'Gêneros e formas', 'Gênero', 'A forma do texto e o gênero da história', [
    SeedGroup('prosa', 'Prosa', [
      SeedTag('romance', 'Romance', hint: 'Narrativa longa de ficção'),
      SeedTag('novela', 'Novela', hint: 'Narrativa de tamanho entre o conto e o romance'),
      SeedTag('conto', 'Conto'),
      SeedTag('cronica', 'Crônica'),
      SeedTag('microconto', 'Microconto', within: 'conto'),
      SeedTag('fabula', 'Fábula'),
      SeedTag('parabola', 'Parábola'),
      SeedTag('epistolar', 'Literatura epistolar', hint: 'Cartas, ou ficção contada por cartas'),
      SeedTag('memorias', 'Memórias', hint: 'Relato de quem viveu; a memória como assunto é o tema Memória'),
      SeedTag('autobiografia', 'Autobiografia'),
      SeedTag('biografia', 'Biografia', hint: 'A vida de alguém contada por outra pessoa'),
      SeedTag('ensaio', 'Ensaio'),
      SeedTag('diario', 'Diário'),
    ]),
    SeedGroup('poesia_teatro', 'Poesia e teatro', [
      SeedTag('poesia', 'Poesia'),
      SeedTag('epico', 'Poema épico', within: 'poesia'),
      SeedTag('lirica', 'Poesia lírica', within: 'poesia'),
      SeedTag('soneto', 'Soneto', within: 'lirica'),
      SeedTag('teatro', 'Teatro'),
      SeedTag('tragedia', 'Tragédia', hint: 'A peça trágica, não uma história triste', within: 'teatro'),
      SeedTag('comedia', 'Comédia', hint: 'A peça cômica', within: 'teatro'),
      SeedTag('drama', 'Drama', hint: 'A peça dramática moderna, não uma história comovente', within: 'teatro'),
    ]),
    SeedGroup('narrativos', 'Gêneros narrativos', [
      SeedTag('fantasia', 'Fantasia', within: 'especulativa'),
      SeedTag('ficcao_cientifica', 'Ficção científica', within: 'especulativa'),
      SeedTag('distopia', 'Distopia', within: 'especulativa'),
      SeedTag('utopia', 'Utopia', within: 'especulativa'),
      SeedTag('realismo_magico', 'Realismo mágico'),
      SeedTag('romance_historico', 'Romance histórico', hint: 'Ficção que recria uma época anterior à de quem escreve', within: 'romance'),
      SeedTag('policial', 'Romance policial', within: 'misterio'),
      SeedTag('misterio', 'Mistério'),
      SeedTag('terror', 'Terror'),
      SeedTag('gotico', 'Gótico'),
      SeedTag('aventura', 'Aventura'),
      SeedTag('romance_psicologico', 'Romance psicológico', hint: 'O centro da história é a vida interior', within: 'romance'),
      SeedTag('especulativa', 'Ficção especulativa', hint: 'Mundos que não são o nosso: reúne fantasia, ficção científica, distopia e utopia'),
    ]),
  ]),
  SeedDimension(kDimMovement, 'Movimentos e períodos', 'Movimento', 'A escola ou a tradição estética, que não é a data da edição', [
    SeedGroup.bare([
      SeedTag('classica', 'Literatura clássica', hint: 'Grécia e Roma antigas; não quer dizer "um clássico"'),
      SeedTag('medieval', 'Literatura medieval', since: 400),
      SeedTag('renascimento', 'Renascimento', since: 1300),
      SeedTag('humanismo', 'Humanismo', hint: 'O movimento dos séculos XIV a XVI, não a visão humanista de uma obra', since: 1300),
      SeedTag('classicismo', 'Classicismo', since: 1450),
      SeedTag('barroco', 'Barroco', since: 1570),
      SeedTag('neoclassicismo', 'Neoclassicismo', since: 1640),
      SeedTag('arcadismo', 'Arcadismo', within: 'neoclassicismo', since: 1690),
      SeedTag('romantismo', 'Romantismo', hint: 'O movimento, não as histórias de amor', since: 1765),
      SeedTag('realismo', 'Realismo', hint: 'O movimento do século XIX', since: 1820),
      SeedTag('naturalismo', 'Naturalismo', since: 1860),
      SeedTag('simbolismo', 'Simbolismo', since: 1850),
      SeedTag('parnasianismo', 'Parnasianismo', since: 1850),
      SeedTag('modernismo', 'Modernismo', since: 1880),
      SeedTag('vanguardas', 'Vanguardas europeias', since: 1900),
      SeedTag('surrealismo', 'Surrealismo', within: 'vanguardas', since: 1917),
      SeedTag('expressionismo', 'Expressionismo', within: 'vanguardas', since: 1900),
      SeedTag('dadaismo', 'Dadaísmo', within: 'vanguardas', since: 1914),
      SeedTag('existencialismo', 'Existencialismo', hint: 'A corrente de pensamento e as obras ligadas a ela', since: 1840),
      SeedTag('neorrealismo', 'Neorrealismo', since: 1925),
      SeedTag('pos_modernismo', 'Pós-modernismo', since: 1939),
      SeedTag('minimalismo', 'Minimalismo literário', since: 1920),
      SeedTag('contemporanea', 'Literatura contemporânea', hint: 'Obras escritas nas últimas décadas, seja qual for a data da edição', since: 1960),
    ]),
  ]),
  SeedDimension(kDimTradition, 'Tradições literárias', 'Tradição', 'O espaço cultural da obra; o país continua na ficha', [
    SeedGroup.bare([
      SeedTag('l_brasileira', 'Literatura brasileira', within: 'l_latino_americana'),
      SeedTag('l_portuguesa', 'Literatura portuguesa', within: 'l_europeia'),
      SeedTag('l_africana', 'Literatura africana'),
      SeedTag('l_latino_americana', 'Literatura latino-americana'),
      SeedTag('l_hispano_americana', 'Literatura hispano-americana', within: 'l_latino_americana'),
      SeedTag('l_caribenha', 'Literatura caribenha'),
      SeedTag('l_norte_americana', 'Literatura norte-americana'),
      SeedTag('l_europeia', 'Literatura europeia'),
      SeedTag('l_arabe', 'Literatura árabe'),
      SeedTag('l_persa', 'Literatura persa'),
      SeedTag('l_indiana', 'Literatura indiana'),
      SeedTag('l_chinesa', 'Literatura chinesa'),
      SeedTag('l_japonesa', 'Literatura japonesa'),
      SeedTag('l_coreana', 'Literatura coreana'),
      SeedTag('l_russa', 'Literatura russa', within: 'l_europeia'),
      SeedTag('l_escandinava', 'Literatura escandinava', within: 'l_europeia'),
    ]),
  ]),
  SeedDimension(kDimTheme, 'Temas e assuntos', 'Tema', 'Do que a obra trata', [
    SeedGroup('existencia', 'Existência e subjetividade', [
      SeedTag('memoria', 'Memória', hint: 'Lembrar e esquecer como assunto; o relato de uma vida é o gênero Memórias'),
      SeedTag('identidade', 'Identidade'),
      SeedTag('morte', 'Morte'),
      SeedTag('luto', 'Luto'),
      SeedTag('solidao', 'Solidão'),
      SeedTag('existencia_tema', 'Existência', hint: 'O sentido da vida, o absurdo, a condição humana'),
      SeedTag('liberdade', 'Liberdade'),
      SeedTag('tempo', 'Tempo'),
      SeedTag('infancia', 'Infância'),
      SeedTag('envelhecimento', 'Envelhecimento'),
      SeedTag('amor', 'Amor'),
      SeedTag('amizade', 'Amizade'),
      SeedTag('familia', 'Família'),
      SeedTag('religiao', 'Religião', hint: 'Fé, igrejas e crenças como assunto da obra'),
      SeedTag('espiritualidade', 'Espiritualidade', hint: 'A busca interior, com ou sem religião'),
      SeedTag('sonhos', 'Sonhos'),
    ]),
    SeedGroup('sociedade', 'Sociedade e política', [
      SeedTag('desigualdade', 'Desigualdade social'),
      SeedTag('capitalismo', 'Capitalismo'),
      SeedTag('socialismo', 'Socialismo'),
      SeedTag('colonialismo', 'Colonialismo', hint: 'A colônia: ocupação, colonizados e o que ficou depois'),
      SeedTag('imperialismo', 'Imperialismo', hint: 'O poder de um país sobre outros, com ou sem colônia'),
      SeedTag('racismo', 'Racismo'),
      SeedTag('feminismo', 'Feminismo'),
      SeedTag('revolucao', 'Revolução'),
      SeedTag('guerra', 'Guerra'),
      SeedTag('violencia', 'Violência'),
      SeedTag('migracao', 'Migração'),
      SeedTag('exilio', 'Exílio'),
      SeedTag('poder', 'Poder'),
      SeedTag('justica', 'Justiça'),
      SeedTag('totalitarismo', 'Totalitarismo'),
      SeedTag('trabalho', 'Trabalho'),
    ]),
    SeedGroup('natureza_ciencia', 'Natureza e ciência', [
      SeedTag('natureza_tema', 'Natureza', hint: 'A paisagem, o mar, a mata como presença na obra'),
      SeedTag('meio_ambiente', 'Meio ambiente', hint: 'A ação humana sobre o ambiente'),
      SeedTag('ecologia', 'Ecologia', hint: 'As relações entre os seres vivos e o lugar em que vivem', within: 'natureza_tema'),
      SeedTag('animais', 'Animais'),
      SeedTag('evolucao', 'Evolução'),
      SeedTag('tecnologia', 'Tecnologia'),
      SeedTag('ciencia', 'Ciência', hint: 'O fazer científico como assunto'),
      SeedTag('universo', 'Universo'),
      SeedTag('corpo', 'Corpo humano'),
      SeedTag('saude', 'Saúde', hint: 'Doença, medicina e saúde mental'),
      SeedTag('clima', 'Clima'),
      SeedTag('agricultura', 'Agricultura'),
    ]),
    SeedGroup('cultura', 'Cultura e sociedade', [
      SeedTag('arte', 'Arte'),
      SeedTag('musica', 'Música', within: 'arte'),
      SeedTag('cinema', 'Cinema', within: 'arte'),
      SeedTag('educacao', 'Educação', hint: 'Escola, formação e aprendizado como assunto'),
      SeedTag('linguagem', 'Linguagem', hint: 'As palavras, a escrita e a comunicação como assunto'),
      SeedTag('folclore', 'Folclore'),
      SeedTag('mitologia', 'Mitologia'),
      SeedTag('tradicao_oral', 'Tradição oral', hint: 'As histórias passadas de boca em boca como assunto; o jeito de contar é Narrativa oral'),
      SeedTag('religiao_sociedade', 'Religião e sociedade', hint: 'O papel da religião na vida pública', within: 'religiao'),
      SeedTag('urbanizacao', 'Urbanização', hint: 'A cidade e o seu crescimento'),
      SeedTag('cultura_popular', 'Cultura popular'),
    ]),
  ]),
  SeedDimension(kDimStyle, 'Narrativa e estilo', 'Estilo', 'Como a obra é construída, e não do que trata', [
    SeedGroup.bare([
      SeedTag('fluxo', 'Fluxo de consciência', hint: 'O pensamento em estado bruto, sem ordem nem pontuação de sempre'),
      SeedTag('nao_confiavel', 'Narrador não confiável'),
      SeedTag('fragmentada', 'Narrativa fragmentada', hint: 'Em pedaços: cenas, documentos ou vozes soltas'),
      SeedTag('nao_linear', 'Narrativa não linear', hint: 'Fora da ordem do tempo'),
      SeedTag('metaficcao', 'Metaficção', hint: 'Ficção que se mostra como ficção'),
      SeedTag('autorreferencia', 'Autorreferencialidade', hint: 'A obra fala de si ou de quem a escreve'),
      SeedTag('intertextualidade', 'Intertextualidade', hint: 'O diálogo com outras obras faz parte do sentido'),
      SeedTag('perspectivas', 'Multiplicidade de perspectivas'),
      SeedTag('realismo_psicologico', 'Realismo psicológico', hint: 'A mente das personagens retratada em detalhe, em qualquer gênero'),
      SeedTag('experimentalismo', 'Experimentalismo formal'),
      SeedTag('prosa_poetica', 'Prosa poética'),
      SeedTag('autobiografica', 'Narrativa autobiográfica', hint: 'Construída a partir da vida de quem escreve, mesmo sendo ficção'),
      SeedTag('monologo', 'Monólogo interior', hint: 'O pensamento de uma personagem, em ordem'),
      SeedTag('alegoria', 'Alegoria'),
      SeedTag('satira', 'Sátira'),
      SeedTag('oral', 'Narrativa oral', hint: 'Escrita como quem conta em voz alta'),
    ]),
  ]),
];

SeedDimension? seedDimension(String? code) => kVocabulary.where((d) => d.code == code).firstOrNull;

/// Todas, por código.
final Map<String, SeedTag> kSeedTags = {
  for (final d in kVocabulary)
    for (final g in d.groups)
      for (final t in g.tags) t.code: t,
};

/// Tradições de cada país, para sugerir e para estranhar o que não combina. Só os
/// casos sem discussão.
final kTraditionOf = <String, Set<String>>{
  'BR': {'l_brasileira'},
  'PT': {'l_portuguesa'},
  'RU': {'l_russa'},
  'JP': {'l_japonesa'},
  'CN': {'l_chinesa'},
  'KR': {'l_coreana'},
  'KP': {'l_coreana'},
  'IN': {'l_indiana'},
  'IR': {'l_persa'},
  'SE': {'l_escandinava'},
  'NO': {'l_escandinava'},
  'DK': {'l_escandinava'},
  'IS': {'l_escandinava'},
  'US': {'l_norte_americana'},
  'CA': {'l_norte_americana'},
  'CU': {'l_hispano_americana', 'l_caribenha'},
  'DO': {'l_hispano_americana', 'l_caribenha'},
  'PR': {'l_hispano_americana', 'l_caribenha'},
  for (final c in ['AR', 'BO', 'CL', 'CO', 'CR', 'EC', 'SV', 'GT', 'HN', 'MX', 'NI', 'PA', 'PY', 'PE', 'UY', 'VE']) c: {'l_hispano_americana'},
  for (final c in ['HT', 'JM', 'TT', 'BB', 'LC', 'GP', 'MQ']) c: {'l_caribenha'},
  for (final c in ['SA', 'LB', 'SY', 'IQ', 'JO', 'PS', 'YE', 'OM', 'KW', 'AE', 'QA', 'BH']) c: {'l_arabe'},
  for (final c in ['EG', 'DZ', 'MA', 'TN', 'LY', 'SD']) c: {'l_arabe', 'l_africana'},
  for (final c in ['AO', 'MZ', 'CV', 'GW', 'ST', 'NG', 'ZA', 'KE', 'GH', 'SN', 'CM', 'ZW', 'ET', 'SO', 'UG', 'TZ', 'CD', 'CG', 'CI', 'ML', 'RW', 'BW', 'NA', 'ZM', 'MW', 'GN', 'BF', 'BJ', 'TG', 'DJ']) c: {'l_africana'},
  for (final c in ['FR', 'DE', 'GB', 'IE', 'ES', 'IT', 'AT', 'CH', 'BE', 'NL', 'LU', 'PL', 'CZ', 'SK', 'HU', 'RO', 'BG', 'GR', 'RS', 'HR', 'SI', 'BA', 'ME', 'MK', 'AL', 'FI', 'EE', 'LV', 'LT', 'UA', 'BY', 'MD', 'MT']) c: {'l_europeia'},
};
