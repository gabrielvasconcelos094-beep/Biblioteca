# Estado do projeto (v1.38.0)

O que o app faz, como cada parte foi conferida e o que ainda não foi.

## Como as coisas foram conferidas

| Sigla | O que quer dizer |
|---|---|
| **T** | Testes automáticos. Rodam as regras e as telas de verdade, com banco SQLite real em memória, sem câmera e sem internet. |
| **E** | Vista funcionando no APK de release, num Android 9 emulado com câmera virtual apontada para códigos e páginas de verdade. |
| **R** | Conferida com a internet de verdade em 23/12/2026, com os mesmos parsers do app (`packages/book_lookup/tool/live_check.dart`). |
| **A** | Conferida em aparelho físico. |

**Nenhum aparelho físico esteve disponível no desenvolvimento.** O que se sabe de aparelho vem de quem usa o app: na versão 1.8.0, o leitor de ISBN funciona sem problema no celular (Android recente, com três botões de navegação). O roteiro para conferir o leitor num celular está em [`testes/PROTOCOLO-LEITOR.md`](testes/PROTOCOLO-LEITOR.md).

## O que existe

### Cadastro

| Recurso | Conferência |
|---|---|
| Leitor de código de barras ISBN (EAN-13, só livros), com consenso de leituras e dígito verificador | T, E, A |
| ISBN impresso lido pela câmera quando o código está rasgado ou não existe | T, E |
| Prateleira inteira em sequência, com conferência no fim e rascunho salvo | T, E |
| ISBN digitado (10 ou 13), cadastro à mão | T, E |
| Busca por título, autor e editora, no idioma de quem lê, com as edições brasileiras na frente e filtro por idioma | T, R (50 buscas: o livro certo em primeiro em 42, contra 16 na 1.25.1; a edição da editora procurada entre as oito primeiras em 32 de 35, contra 15) |
| Autor que uma fonte errou (o caso "Raphael Montes" da Open Library): não entra mais no cadastro, e os livros que já estavam errados são mostrados com o nome certo para corrigir de uma vez, com desfazer | T, R |
| Livros com ISBN a que faltam páginas, autor, idioma ou capa são perguntados de novo, uma vez, quando o app passa a ter fontes melhores; só o que está em branco é preenchido | T |
| Oito fontes de dados, na ordem do país do ISBN; o livro entra só com o ISBN se nenhuma responder e se completa depois | T, R |
| Editoras brasileiras: 121 pares de título e editora, de 40 casas, procurados só pelo título: 100 entre os cinco primeiros, 7 até o décimo segundo e 6 ausentes (antes, 22 ausentes). As obras da Editora 34 e a Homero da Nova Fronteira vêm de listas dentro do app | T, R |
| Capas de várias fontes, conferidas antes de gravar; capa de outra edição, foto com recorte, galeria ou link | T, R (15 de 15 livros da amostra tinham capa) |
| Capas dos livros do Clube de Literatura Clássica (85) e da TAG (168, desde novembro de 2019), tiradas do catálogo público de cada clube. No Clube só há a foto da caixa: o app recorta a frente do livro e a endireita | T, R (as 253 imagens baixadas em 28/12/2026; as 85 do Clube vistas uma a uma) |
| As edições dos clubes aparecem na busca pelo nome, com capa, mesmo sem internet ("mosqueteiros clube", "memphis tag"). Livro já cadastrado sem capa a recebe pela ficha (título, autor e editora), com ou sem ISBN | T; na versão de iPhone, com as imagens de verdade |
| Pacote de livros: um arquivo com livros prontos, com a capa e a ficha completa de cada um (editora, edição, ano, páginas, ISBN, tradução, idioma original, país e ano da obra, sinopse). A pessoa marca quais tem; os que já estão na biblioteca com alguma coisa em branco vêm marcados. Só preenche o que falta, sem tocar no que foi escrito à mão, e dá para desfazer tudo (`tools/pacote_clubes.py` faz o dos clubes) | T; na versão de iPhone, com o pacote dos 253 livros |
| Pedir livros a uma IA (Trazer uma biblioteca): a pessoa escreve o que procura, como "coleção da Pinard", e o pedido sai pronto, em arquivo ou texto, para qualquer IA. A resposta, em arquivo ou colada, vira um pacote para escolher. O app avisa se a lista veio cortada e onde a IA tem dúvida, e pergunta às fontes se cada ISBN é mesmo daquele livro antes de gravar | T; na versão de iPhone, com uma resposta de teste |
| Capas da lista que uma IA mandou: o app as procura enquanto a pessoa escolhe, pelo endereço que a IA deu, pelo ISBN e pelo título. A de outra edição aparece com aviso, e a de outro idioma não entra. Livro da biblioteca que continua sem capa é perguntado uma vez pelo título, e só recebe a da mesma editora | T, R (uma amostra de 10 títulos em 29/12/2026, só com a Open Library respondendo daqui) |
| Mais de um exemplar do mesmo livro, até com o mesmo ISBN: o app mostra o que já está na biblioteca, com capa, tradução e editora, e pergunta se é outro. Cada um tem capa, tradução, lugar e leituras próprias, e a ficha de um mostra os outros. A leitura em sequência continua ignorando o código repetido | T |
| Os mesmos dados dos clubes chegam pela busca e pelo código de barras, mesmo sem internet (`tools/clubes_dados.py`) | T |
| Campo Edição no livro ("Box #64, agosto de 2025", "2ª edição"): na ficha, na edição do livro e no CSV | T |
| Ao adicionar: entrar na meta de um ano, dizer em que ano terminou de ler, e, se quiser, país de origem e ano em que a obra foi escrita (à mão, sem busca automática) | T |
| Ter o livro e lê-lo são coisas separadas: na estante, no Kindle, nos dois ou em nenhum, com qualquer situação de leitura; no cadastro, na ficha, na edição e em vários livros de uma vez | T, E (no emulador, a ficha) |
| Quando leu: hoje, outro dia, só o ano, início e término (um ou os dois) ou não lembro, sem inventar o que não se sabe | T, E (no emulador, hoje e só o início) |
| Quem traduziu separado de quem escreveu, no cadastro e numa conferência dos livros que já estavam na biblioteca | T, R (25 duplas de nomes) |

### Estantes

| Recurso | Conferência |
|---|---|
| Estantes, prateleiras e posição exata, com códigos como `LF-B2-07`; criar, editar, remover, reordenar, transferir | T, E |
| A letra é a coluna e o número é a fileira (B3: segunda coluna, terceira fileira), com as colunas desenhadas lado a lado; a estante nova sai pronta ao dizer quantas colunas e fileiras tem, e a fileira 1 pode ficar em cima ou embaixo | T, E |
| Localizador por título, autor ou ISBN, com a prateleira desenhada e o livro destacado | T, E |
| "Pôr livros aqui" abre a janela da prateleira, com a leitura em sequência, a escolha, a arrumação e o mover | T |
| Mover um livro segurando-o na fileira, também de uma prateleira para outra; o botão Mover dispensa a espera. Desfazer devolve | T |
| Livros deitados, se quiser: V em pé, H deitado na tábua, HV deitado em cima dos que estão em pé, com códigos como `LF-B2-HV01`. Sem nenhum deitado, os códigos são os de sempre | T |
| Cor da lombada tirada da capa, que se pode corrigir ao cadastrar ou depois; arrumar do claro ao escuro, em arco-íris ou com cores alternadas | T |
| Apagar uma estante ou prateleira não apaga livro, leitura, nota nem posse; desfazer devolve tudo ao lugar | T |
| Etiquetas com QR em PDF para imprimir; ler a etiqueta abre a prateleira | T, E |

### Leitura e metas

| Recurso | Conferência |
|---|---|
| Situações, releituras, páginas, notas de 0,5 a 5, histórico editável | T, E |
| Uma nota por leitura: no livro vale a última que se deu, com o histórico das notas; na estante e nos números de um ano, a que ele teve naquele ano. Largar uma releitura sem nota não mexe em nada | T |
| Em que exemplar se lê, para quem tem o livro no papel e na tela: no impresso, no Kindle ou nos dois | T |
| Terminar um livro: a última carinha do Gostômetro (se ele já vinha sendo usado), a festa, a nota e a resenha, que podem ficar para depois, e a imagem da leitura para compartilhar | T, E |
| Imagem da leitura: capa, autor, bandeira, datas, estrelas e a curva do Gostômetro, em três desenhos e na cor que se escolher | T, E |
| Onde cada leitura acontece (no impresso, no digital ou nos dois), seja qual for o exemplar que se tem: na ficha durante e depois da leitura, ao terminar e no menu do diário; a conta fica em Números, Leitura | T, E |
| Feed, numa página própria aberta por um botão do Início: o ritmo dos últimos dias, os livros terminados e começados, comentários, citações, medalhas e o fecho de cada mês, com filtro | T, E (no emulador, o ritmo e a lista) |
| Comentário do diário com citação junto; vira imagem para compartilhar, na cor escolhida | T |
| Nota em estrelas: tocar ou arrastar as anima, com faíscas; com as animações do Android desligadas, só o desenho muda | T, E |
| Biblioteca: os anos em que se leu numa faixa sob a situação, com quantos livros cada um tem; escolher um solta o outro, e as situações continuam à vista | T, E |
| Guias da Biblioteca em ordem: Lido, Lendo, Quero ler, Metas, Pausado, Abandonado, Por começar (o que se tem e não tem marca nenhuma) e, por último, Na estante (tudo o que se tem em papel, lido ou não) | T |
| "Quero ler" inclui os livros escolhidos para uma meta e ainda não começados; de "Por começar" dá para passar todos a "Quero ler" de uma vez, com desfazer | T |
| Metas na Biblioteca, só para olhar: escolhe-se o ano e vêm o ritmo ideal por dia, o gráfico das páginas e todos os livros, com os que faltam em cima e os lidos embaixo, marcados; num ano que passou, o resultado, o gráfico e o que ficou sem ler. O resto está no plano completo | T, E |
| Páginas por dia da meta somadas livro a livro, com o número de páginas dos escolhidos e dos que se está lendo; a média só entra na vaga sem livro e no livro sem número de páginas, e a tela diz de onde ela vem. A mesma conta na criação da meta, no plano e na ficha | T |
| A meta e os livros dela num cartão só do Início: os por ler na frente, os lidos arrastando para a direita; sem meta, some | T |
| Plano do ano em quatro partes: Hoje, Livros, Andamento e Retrato (classificações e mapa só dos livros da meta, com os países novos em outra cor) | T |
| Meta extra de livros em mais de um idioma, cada um com o seu número | T |
| De "Pretendo reler", pôr o livro na meta deste ano ou dos quatro seguintes | T |
| Previsão que abre nas páginas por dia que a meta pede hoje: sobem quando se lê devagar e descem quando se lê depressa | T, E |
| Favoritos: o coração na página do livro, ou em vários de uma vez, enche a coleção Favoritos, que pode mudar de nome | T, E |
| Coleções: um livro pode estar em várias; qualquer uma vira ranking, com a ordem dada arrastando, escolhendo o lugar ou pelas estrelas | T, E (no emulador, arrastando) |
| Qualquer lista em PDF, com capas, posições, bandeiras, autores e notas | T |
| Meta do ano como projeto: escolha dos livros, páginas por dia, quanto falta ou sobra, prazos, previsão, dias de descanso, sugestões | T, E |
| Cerimônia da meta do ano seguinte, com ficha selada para compartilhar; o ano seguinte fica aberto para preparar em qualquer mês | T, E |
| Virada do ano: em 1º de janeiro vale a meta preparada, do zero; nenhum livro que sobrou entra nela sem a pessoa escolher | T, E |
| Fim de ano com a meta longe: em vez de centenas de páginas por dia, quantos dias há e com quantos livros o ano fecha | T |
| O número da meta é uma base: escolher mais livros do que ele o aumenta, e tirar o devolve ao que se tinha dito. A meta por terminar fica guardada a cada toque, e "Salvar e continuar depois" está em cada passo. Os livros escolhidos aparecem em Metas mesmo antes de selar | T |
| Lista da meta sem ordem: os livros do ano, na ordem que der | T |
| Meta em PDF, pelo alto do plano ou pela lista de ações: mapa (países novos em outra cor) com a linha do tempo, livros em duas colunas e, por fim, o retrato em números; escolhe-se o que vai | T |
| Guias da biblioteca na ordem que a pessoa quiser (segurar e arrastar), com Pretendo reler e Nunca mais no fim | T |
| Na estante: Todos, Lidos ou Não lidos, sem quebra por ano | T |
| Calendário, 43 medalhas | T, E |
| Retrospectiva: até 27 quadros que passam sozinhos, em imagens de 1080 por 1920 para enviar ou guardar; a palavra "livro" em cerca de 100 idiomas | T |
| Quadros da retrospectiva feitos com as classificações: a estante do ano, as correntes literárias, o fio de um tema, a conversa entre dois livros distantes, os jeitos de narrar, as portas novas e a ficha do ano. Cada um só aparece quando há livros classificados que o sustentem | T, E (no emulador, as correntes e a ficha) |
| A época da humanidade de quem lê: dezesseis épocas, pelo ano em que as obras do ano foram escritas, cada uma com a sua paisagem e três acontecimentos próximos do ano de um dos livros | T |
| Papel e tela, a maior virada do Gostômetro e o reencontro com um livro relido, quando há dados | T |
| A retrospectiva de cada ano abre em 1º de dezembro dele e fica aberta; no Início, o destaque vai até 10 de janeiro; as estatísticas nunca fecham | T |
| Jeito do ano: 21 emblemas possíveis, um só por ano, o da façanha mais difícil | T |
| Cinco favoritos do ano, escolhidos e ordenados à mão; valem na retrospectiva, na ficha do ano e na cerimônia da meta (sem escolha, valem as notas) | T, E |
| Nome de quem lê, pedido na primeira abertura; aparece no Início, no perfil, na ficha da meta e na retrospectiva | T, E |
| Mapa-múndi de toque, ranking de países e linha do tempo das obras | T, E |
| Na guia Origens, a relação de todos os livros sem país ou ano, preenchida ali mesmo, com o país dos outros livros de quem escreveu como sugestão | T, E |
| País e ano com a ajuda de uma IA à escolha: o app faz o pedido e lê a resposta, que se confere antes de gravar | T, E (o envio a uma IA de verdade, não) |
| Organizar com IA (Perfil, Dados): reúne o que se faz com uma IA e completa as fichas num pedido só, com o que se escolher: série e volume, tradução, páginas, editora, país e ano, idioma original e títulos que trazem a série no nome. A conferência é dado por dado; o que troca alguma coisa ou é duvidoso vem desmarcado, e dá para corrigir e desfazer | T (o envio a uma IA de verdade, não) |
| Fichas conferidas não voltam ao pedido, mesmo com algo em branco: ao conferir a resposta, ou à mão em "Ver os livros"; dá para pedir de novo | T |
| Autores e editoras com IA: o mesmo nome escrito de dois jeitos passa a ser um só, com conferência, cópia de segurança e desfazer | T |
| Arrumar com IA só os livros de uma meta, aberto pelo plano dela | T |
| Previsão do dia em que se termina o livro em leitura, pelas páginas por dia registradas: os dias recentes pesam mais, os parados contam e, no começo, os últimos livros terminados ajudam | T |
| Diário de leitura de cada livro: progresso em páginas ou em %, como a pessoa registrou, com comentário opcional | T, E |
| Gostômetro: em cada registro do diário, se quiser, uma de cinco carinhas; com duas ou mais, a curva do gosto do começo ao fim do livro, uma por leitura | T, E |
| Continente de cada país, identificado pelo app; ranking por continente; no mapa, autores, nota média e anos de cada país | T |
| Notas: mais e menos bem avaliados, médias por país, continente, época, idioma e autor, com o tamanho da amostra | T |
| "Pretendo reler" e "Nunca mais", guardados como etiquetas, com o retrato de quem você quer reencontrar | T, E |
| Números por leitura, idioma e acervo; livros, páginas, horas e ritmo em cada língua | T, E |

### Classificações

| Recurso | Conferência |
|---|---|
| Vocabulário de 365 classificações em seis dimensões (área, gênero, movimento, tradição, tema e estilo), com relações entre classificações: quem tem Soneto tem Poesia | T, E |
| Classificar um livro, vários de uma vez, ou a partir do país da ficha e dos outros livros de quem escreveu | T, E |
| Criar, mudar, juntar, desativar, excluir e repor classificações, grupos e dimensões | T, E |
| Explorar combinando classificações, com as contagens que restam; página de cada classificação ou combinação | T, E |
| Filtro por classificação na Biblioteca; ao digitar o nome de uma, a busca oferece os livros dela | T, E |
| Classificar com a ajuda de uma IA à escolha: o app faz o pedido com o vocabulário e lê a resposta, conferida livro por livro | T, E (o envio a uma IA de verdade, não) |
| Números, Temas: o que mais aparece, cruzamentos com país, século, idioma, autor e ano, pares, notas e vontade de reler | T, E |
| Guia Acervo: quantos livros estão lidos, em leitura, pausados, abandonados e por ler, cada número abrindo a lista; a busca "Onde está…?", só dos livros de papel; o botão "Ver suas estantes"; quando os livros chegaram e os tamanhos | T, E |
| Guia Acervo: três abas, tudo, físico e digital, com o total de livros, as estantes, o mapa e o ranking dos países, a linha do tempo e os temas, só com os livros que a pessoa tem; por tema, gênero, movimento, tradição, estilo, país, idioma ou autor, quantos há e quantos já foram lidos; o que já foi lido por inteiro e o que nem foi aberto; sugestões do que ler, com o motivo | T, E |
| O retrato da meta do ano e o resumo dela em PDF, com as mesmas classificações | T |

### Notas

| Recurso | Conferência |
|---|---|
| Trechos, ideias, perguntas, lembranças e resumos; busca, curtir, revisão espaçada | T, E |
| Texto copiado da página pela câmera | T, E |
| Trecho em imagem, para enviar ou guardar | T, E |
| Corretor ortográfico no idioma de cada livro, também no texto que não foi digitado, com as sugestões ao lado da palavra | T, E |
| Nota pela metade volta na próxima vez, mesmo se o celular apagar | T |

### Dados e aparelho

| Recurso | Conferência |
|---|---|
| Cópia automática diária, também em Downloads: as três últimas datas, duas semanas e dois meses anteriores, e sempre a que tem mais livros se a biblioteca encolheu. Cada cópia é relida e conferida antes de tomar o lugar de outra | T, E |
| Cópia antes de restaurar, de importar, de excluir cinco livros ou mais e de cada mudança do banco numa versão nova | T, E (a da versão nova) |
| Atualização do banco tudo ou nada: interrompida, recomeça na próxima abertura | T |
| Se o banco não abre: tela que explica, tenta de novo, envia o arquivo ou volta à última cópia, sem apagar nada | T |
| Importar do Bookmory, Goodreads, StoryGraph, planilha ou outra cópia do Biblio, com conferência e desfazer | T, E |
| Catálogo e relatório de leitura do ano em PDF | T |
| Mudar o nome de um autor ou de uma tag em todos os livros de uma vez, com cópia de segurança antes e desfazer; um nome que já existe junta os dois | T |
| Exportar os livros em planilha (em português), com as datas de todas as leituras, os favoritos e o lugar em cada ranking, e as notas em texto, para enviar ou guardar em Downloads | T, E |
| Lembrete diário na hora marcada, aviso de devolução na véspera, aviso de revisão | T, E |
| Próximos livros: os da meta do ano, na ordem dela; depois os da meta do ano seguinte; sem nenhum, os das estantes por ler. No cartão da meta, só os dela | T |
| Início: escolher os quadros que aparecem e arrastá-los para a ordem que quiser | T, E |
| Histórico do Skoob: ferramenta nas opções de desenvolvedor (sete toques na versão), do arquivo feito por uma IA à ficha de cada livro, com conferência, sem repetir e sem contar como leitura. Protocolo, formato e viabilidade em [`skoob/`](skoob/LEIA-ME.md) | T, E (a extração de capturas reais por uma IA, não) |
| Rever com uma IA as tags, os países e os anos já preenchidos, por ano de leitura: com as opções de desenvolvedor ligadas, em Números (Temas e Origens). A IA responde sem ver o que há hoje, e nada é trocado sem a pessoa marcar; antes da primeira troca fica uma cópia de segurança | T |
| Widget, atalhos do ícone | T, E |
| Bloqueio por senha ou biometria, com escolha de quando pedir de novo | T, E (biometria só em T) |
| 21 temas, claros e escuros, cada um com o desenho do seu tecido, com contraste mínimo de 4,5:1 nos textos; letra grande do Android | T, E |
| Leitor de tela: tudo o que se toca tem nome e pode ser acionado por ele, e as estrelas se ajustam sem arrastar | T |
| Nada que se toca fica embaixo dos botões de navegação do celular, conferido em todas as telas | T |
| Banco v13, com migração a partir das versões 1 a 12; a passagem para a 13 dá a cada leitura terminada a nota que o livro já mostrava | T, E (no emulador, da 12 para a 13: todas as tabelas iguais, linha por linha) |

## Fontes de dados, vistas ao vivo

| Fonte | Situação em 28/12/2026 |
|---|---|
| Google Books (API) | Sem chave, a cota é zero: o app nem tenta. Com chave, o caminho só foi testado com respostas gravadas. |
| Google Books (feed antigo) | Responde sem chave, inclusive na busca por nome. É a fonte principal de quem não tem chave. |
| Google Books (pelo código exato) | Responde sem chave. É a fonte que mais traz páginas e autor dos livros daqui, inclusive dos que a busca do Google esconde. |
| BrasilAPI (registro brasileiro de ISBN) | Responde. Registros antigos vêm sem autor e sem páginas, e o que ela repassa da Open Library pode trazer o autor errado; o app completa e corrige pelas outras fontes. |
| Open Library | Responde. Um registro dela, o antigo "autor não identificado", hoje se chama Raphael Montes e está em centenas de livros de outras pessoas; o app o recusa. |
| DNB (Alemanha) | Responde. |
| BnF (França) | Responde. Livros antigos só são achados pelo ISBN de 10 dígitos, e o app procura pelos dois. |
| K10plus | Não respondeu nenhuma vez do ambiente de desenvolvimento. Testada só com respostas gravadas. |
| Mercado Editorial | Fora do ar (HTTP 410). Removida. |

A página "Fontes de dados" (Perfil, Configurações, Livros e leitor) testa cada uma no próprio aparelho.

## Limitações

- **Aparelho físico:** ver acima. O que mais depende dele é a câmera (foco, luz, reflexo), a vibração, o bipe, a biometria e o desempenho.
- **Chave do Google Books:** opcional e de graça, mas é preciso criar a sua. Sem ela, livros raros podem vir sem sinopse.
- **Edições que nenhuma fonte lista pelo nome:** algumas só são achadas pelo ISBN. É o caso do "Mrs. Dalloway" de papel da Penguin: pelo nome vem a edição digital da mesma casa. De 50 buscas de prova, 5 não trouxeram o livro certo só com o título; com o autor junto, a maioria aparece.
- **Páginas:** alguns livros não têm o número em nenhuma fonte (2 de 48 na amostra). O cadastro pede, e pode ficar para depois.
- **Quem traduziu:** a separação compara com as edições de outros países. Se a pessoa que escreveu não é publicada fora, a lista de nomes fica como a fonte mandou. Prefácio e organização podem aparecer junto com a tradução.
- **Capa pelo ISBN na Amazon:** é um endereço sem documentação oficial e só existe para ISBN que começa com 978.
- **Idioma da interface:** só português do Brasil. O Bookmory tem 14 idiomas de interface.
- **Sem conta e sem nuvem:** os dados vivem no aparelho. Para não perder tudo com o celular, é preciso guardar uma cópia fora dele (a tela da cópia de segurança lembra disso).
- **Países e épocas:** só contam os livros em que alguém preencheu a origem. O app sugere, a partir de outro livro da mesma autoria, mas não busca.
- **Diário em %:** num livro sem o número de páginas, o dia conta como de leitura, mas não soma páginas até que o total seja informado.
- **Kindle:** o app não fala com a Amazon. O que está no Kindle é o que a pessoa marca.
- **Começo de leitura perdido até a 1.15:** se o início informado era o próprio dia do término, a versão antiga o gravava de um jeito igual a "não sei". Não há como distinguir os dois casos agora: esse início precisa ser informado de novo.
- **Desfazer:** dura alguns segundos. Depois disso, a volta é pela cópia de segurança.
- **Lido sem data de término:** entra na conta de todos os anos e em nenhum ano ou mês. O começo sozinho não diz quando as páginas foram lidas.
- **Ajuda de uma IA:** a qualidade das respostas é da IA usada. O app confere formato, título, datas impossíveis e contradições com a biblioteca, não se o ano está certo.
- **Histórico do Skoob:** depende do que a IA consegue ler nas capturas. O app percebe arquivo cortado, registros a menos e datas impossíveis, não uma palavra trocada. Convém comparar alguns registros com as telas.
- **Emojis no emulador:** no Android 9 emulado, os emojis dos comentários saem em branco no app, embora o texto esteja guardado certo. Fora dele, a mesma tela com a mesma fonte os desenha. Num aparelho, ainda não foi conferido.
- **Capas dos clubes:** a tabela (`tools/clubes.py`) vai até a caixa de dezembro de 2026. Livro de caixa nova só ganha a capa depois de uma atualização do app. Nas capas do Clube, um objeto da foto ainda cobre um pedaço em poucas delas (Invenção de Orfeu, Moby Dick, Obras Completas de Rimbaud). Os livretos que acompanham as caixas não têm foto própria.
- **TAG com o ISBN da editora parceira:** nenhuma ficha diz que o exemplar é da TAG. Se outra fonte tiver capa, vale ela, e a da TAG fica em "Outras edições". Só entra sozinha quando nenhuma fonte tem capa, o título e o autor combinam e o ano da ficha não diz outra coisa.
- **Dados dos clubes (253 livros):** faltam as páginas de 4, o ISBN de 5 (A Morte de Arthur, Quase todos os homens de Lagos são loucos, A Ghostwriter, Maria Altamira e O voo da guará vermelha), quem traduziu de uns 40 e o ano da obra de 8 (quase todos coletâneas), porque nenhuma fonte os dá. Dos ISBNs, a maior parte está no registro da CBL como edição da TAG ou em catálogos de leitores que dizem ser a do clube; alguns foram deduzidos pela sequência do registro ou pela data (A Vida Nova, Trópico da violência, O parque das irmãs magníficas, Toda caixa-preta é laranja, No rastro da mentira, Um oceano de coisas não ditas, O verão em que mamãe teve olhos verdes). Em alguns livros da TAG as páginas são as da edição da livraria (marcados com `~` em `tools/clubes_edicoes.txt`). País, idioma original e ano da obra foram preenchidos por conhecimento da obra, e se corrigem na ficha.
- **Pacote feito por uma IA:** o que vem depende da IA usada, e nenhuma foi testada daqui: o formato foi conferido com respostas de teste, boas e estragadas. O app confere o formato, os números impossíveis e o título de cada ISBN; não confere editora, ano, páginas nem se faltou um livro. Capa, só se a IA achar o endereço ou se as fontes a tiverem pelo ISBN.
- **Organizar com IA:** a IA que não pesquisa na internet inventa páginas, tradução e editora. O app não tem como saber: confere o formato, os números impossíveis, volume repetido, país que contradiz os outros livros de quem escreveu e a dúvida que a própria IA declara.
- **Capas pelo título:** as fontes nem sempre dizem a editora de cada capa. Sem ela, a capa conta como de outra edição.
- **Dois exemplares com o mesmo ISBN:** as fontes descrevem uma edição por código. Tradução e capa do segundo precisam ser conferidas por quem cadastra. Uma cópia de segurança com dois deles, aberta na 1.32 ou anterior, deixa o segundo sem o ISBN.
- **Tempo de leitura:** o app não tem cronômetro. As estimativas em horas usam as horas já registradas (também as importadas), se houver ao menos meia hora delas e até 120 páginas por hora; sem elas, 40 páginas por hora, número que se muda em Configurações > Início. A previsão do dia do término não usa horas: sai das páginas por dia. Livros com muitas figuras fogem dessas contas.
- **Pausa:** não há mais como pausar um livro. Os pausados antes, ou importados assim, seguem na guia Pausado, com "Continuar lendo".
- **1.35.1 no Android:** testes automáticos e assinatura do APK. Nem emulador nem aparelho físico foram usados.
- **1.36.0 no Android:** testes automáticos e assinatura do APK. Nem emulador nem aparelho físico foram usados.
- **1.37.0 no Android:** testes automáticos e assinatura do APK. Nem emulador nem aparelho físico foram usados.
- **1.37.1 e 1.38.0 no Android:** testes automáticos e assinatura do APK. Nem emulador nem aparelho físico foram usados. A versão web da 1.38.0 foi conferida no WebKitGTK e publicada em 30/12/2026.
- **Velocidade com biblioteca grande:** medida em teste, com dados inventados (2.332 livros, 523 leituras e 6 mil registros de página), nunca num celular. Os tempos servem para comparar o antes e o depois, não para prever o do aparelho. A contar da gravação de uma página até a tela pronta: cerca de 1,4 s antes e 0,25 s depois com as cinco guias já abertas. A folheada das estantes desenhadas ainda é o ponto mais pesado.
- **1.34.0 no Android:** testes automáticos e assinatura do APK. Nem emulador nem aparelho físico foram usados.
- **1.33.1 no Android:** testes automáticos e assinatura do APK. Nem emulador nem aparelho físico foram usados.
- **1.33.0 no Android:** testes automáticos e assinatura do APK. Nem emulador nem aparelho físico foram usados.
- **1.32.0 no Android:** testes automáticos e assinatura do APK. Nem emulador nem aparelho físico foram usados.
- **1.31.0 no Android:** testes automáticos e assinatura do APK. O pacote foi visto na versão de iPhone, que usa o mesmo código, em navegadores. Nem emulador nem aparelho físico foram usados.
- **1.30.0 no Android:** testes automáticos e assinatura do APK. A busca, a capa e o pacote foram vistos na versão de iPhone, que usa o mesmo código, em navegadores. Nem emulador nem aparelho físico foram usados.
- **1.29.0 no Android:** testes automáticos e assinatura do APK. As capas foram vistas na versão de iPhone, que usa o mesmo código, num navegador. Nem emulador nem aparelho físico foram usados.
- **1.28.0:** as contas foram conferidas por testes que as refazem por outro caminho, com meses de uso ao acaso (`test/calculations_test.dart`), e vistas em imagens geradas das telas. Nem emulador nem aparelho físico foram usados; o banco é o mesmo.
- **Correção de página para trás:** desconta no mês em que foi feita, e um mês nunca fica negativo.
- **1.27.0 no Android:** testes automáticos e assinatura do APK; o emulador não foi usado (a mudança é só de tela e o banco é o mesmo). As duas telas foram vistas na versão de iPhone, que usa o mesmo código.
- **Emulador na 1.26.0:** atualização por cima da 1.25.1, com as fontes de verdade: aviso no Início, correção de dois autores trocados, páginas e capas completadas, busca e cadastro. Todo o resto do banco ficou idêntico.
- **Emulador na 1.23.0:** o Android 9 emulado travou duas vezes no código de janelas do próprio sistema ao abrir ou fechar o teclado, com o app parado à espera. O fluxo do fim de leitura foi visto com o teclado emulado desligado; a digitação, só nos testes.
- **Classificações:** as contas valem para os livros classificados, e o app diz quantos são. A ficha de origem não muda com a tradição literária, nem o contrário.
- **Cópia de segurança:** a desta versão (formato 10) não abre em versões anteriores do app.
- **PDF:** títulos em escritas que a fonte do app não tem (japonês, cirílico, grego) entram como imagem e não podem ser pesquisados no arquivo.
- **Nota e releitura:** até a 1.22 a nota era uma só por livro. Na atualização, todas as leituras já terminadas ficam com ela; se uma delas teve outra nota, dá para corrigir na página do livro, em cada leitura.
- **Época da humanidade:** é uma brincadeira com dado de verdade. As quatro idades são as dos livros de escola; as repartições de dentro delas e o peso maior dos livros antigos são escolhas do app. Só contam os livros com o ano da obra preenchido.
- **Livros deitados:** a leitura em sequência continua registrando todos em pé; deitar é um ajuste feito depois, à mão.
- **Um lugar por livro:** dois exemplares da mesma edição em lugares diferentes são dois cadastros.
- **Ritmo:** só conta o que foi registrado. Um livro marcado como lido sem páginas registradas entra inteiro no dia em que terminou.
- **Texto pela câmera:** palavras muito coladas na página podem sair juntas. O corretor marca, a pessoa separa.
- **Android 9 ou anterior:** guardar em Downloads ou na galeria pede permissão de armazenamento na hora.
