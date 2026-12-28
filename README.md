<img src="marca/biblio-icone.svg" width="96" alt="Logotipo do Biblio: a letra fenícia Beth">

# Biblio

Aplicativo Android para cuidar dos próprios livros: cadastrar pela câmera, saber onde cada um está na estante, acompanhar a leitura em vários idiomas e guardar o que ficou dela.

Funciona sem conta, sem anúncio e sem servidor próprio. A internet só é usada para buscar título, autor e capa; o resto vive no aparelho.

Há também uma [versão para iPhone](iphone/README.md), gerada a partir deste mesmo código.

| Início | Biblioteca | Ficha do livro |
|---|---|---|
| ![Início](docs/capturas/inicio.png) | ![Biblioteca](docs/capturas/biblioteca.png) | ![Ficha do livro](docs/capturas/livro.png) |
| **Estante** | **Localizador** | **Busca pelo nome** |
| ![Estante](docs/capturas/estante.png) | ![Localizador](docs/capturas/localizador.png) | ![Busca pelo nome](docs/capturas/busca.png) |
| **Plano do ano** | **Números** | **Retrospectiva** |
| ![Plano do ano](docs/capturas/plano.png) | ![Números](docs/capturas/numeros.png) | ![Retrospectiva](docs/capturas/retrospectiva.png) |
| **Mapa das origens** | **Notas de perto** | **Temas** |
| ![Mapa das origens](docs/capturas/mapa.png) | ![Notas por país](docs/capturas/notas.png) | ![Temas](docs/capturas/temas.png) |
| **O que você lê** | **Combinar classificações** | **Página de uma classificação** |
| ![O que mais aparece nas leituras](docs/capturas/numeros-temas.png) | ![Combinar classificações](docs/capturas/explorar.png) | ![Página de uma classificação](docs/capturas/classificacao.png) |
| **O acervo** | **A estante do ano** | **Portas novas** |
| ![O acervo](docs/capturas/acervo.png) | ![A estante do ano](docs/capturas/retro-estante.png) | ![Portas novas](docs/capturas/retro-portas.png) |
| **Gostômetro** | **Acervo digital** | **Registrar o progresso** |
| ![Gostômetro](docs/capturas/gostometro.png) | ![Acervo digital](docs/capturas/acervo-digital.png) | ![Registrar o progresso](docs/capturas/progresso.png) |
| **Cada leitura do mesmo livro** | **Feed** | **A imagem da leitura** |
| ![Cada leitura do mesmo livro](docs/capturas/releituras.png) | ![Feed](docs/capturas/feed.png) | ![A imagem da leitura](docs/capturas/imagem-da-leitura.png) |
| **A época da humanidade** | | |
| ![A época da humanidade](docs/capturas/retro-epoca.png) | | |

*As capturas usam uma biblioteca de exemplo, com leituras inventadas e capas desenhadas pelo próprio app.*

## O que ele faz

- **Lê o ISBN pela câmera**, pelo código de barras ou pelo número impresso, e também uma prateleira inteira em sequência, com conferência no fim. Sem câmera: ISBN digitado, busca por título, autor ou os dois, com a editora junto se quiser ("fausto 34"), e cadastro à mão.
- **Busca os dados em oito fontes**, na ordem do país do ISBN: três caminhos do Google Books, Open Library, BrasilAPI, DNB, BnF e K10plus. Se nenhuma responder, o livro entra só com o ISBN e se completa depois.
- **Acha livros pelo nome** no idioma de quem lê, com filtro por idioma e a edição certa na frente.
- **Diz onde o livro está**: estantes, prateleiras, códigos como `LF-B2-07`, etiquetas com QR para imprimir e um Localizador por título, autor ou ISBN. A letra é a coluna e o número é a fileira.
- **Separa ter de ler**: o livro pode estar na estante, no Kindle, nos dois ou em nenhum, e você pode querer lê-lo, estar lendo ou já ter lido. O acervo tem uma guia só dele, inteiro, físico ou digital: quantos estão lidos e por ler, onde está cada um na estante, as estantes desenhadas, mapa, países e temas.
- **Guarda um diário de cada livro**: o progresso em páginas ou em %, como preferir, com um comentário quando quiser. No Gostômetro, cinco carinhas opcionais desenham como o livro foi agradando.
- **Separa cada leitura do mesmo livro**: a primeira, a segunda e as que vierem, cada uma com as próprias datas (ou só a que você lembra), o próprio progresso, a própria nota e os próprios comentários.
- **Comemora o fim de cada livro**, com nota, resenha e uma imagem bonita da leitura para compartilhar.
- **Conta os seus dias num feed**, no Início: ritmo, livros, comentários, citações e medalhas.
- **Trata a meta do ano como um projeto**: escolha dos livros, páginas por dia, quanto falta ou sobra, prazos, sugestões e recuperação.
- **Mostra a leitura por idioma, país e época**: ritmo em cada língua, mapa-múndi de toque, linha do tempo das obras e, na mesma guia, a relação dos livros sem país ou ano para completar em sequência.
- **Olha as notas de perto**: o melhor e o pior do ano, médias por país, continente, época, idioma e autor, e o que dá vontade de reler.
- **Classifica por gênero, movimento, tradição, tema e estilo**, com um vocabulário que é seu: combina classificações para explorar a biblioteca e mostra o que anda junto, de onde vem e o que você avalia melhor.
- **Conta o ano numa retrospectiva** de até 27 quadros, que abre em 1º de dezembro, com um emblema para o jeito do ano e a época da humanidade de onde você parece ter saído.
- **Imprime**: cada meta, cada lista, o catálogo e as leituras do ano em PDF, com a bandeira de cada livro.
- **Muda de encadernação**: 21 temas claros e escuros, cada um com o seu tecido.
- **Guarda trechos, ideias e lembranças**: texto pela câmera, revisão espaçada e imagens para compartilhar.
- **Protege o que você registrou**: cópia automática diária, conferida depois de feita, cópia antes de cada atualização e de cada operação grande, desfazer em quase tudo e importação do Bookmory, do Goodreads, do StoryGraph e de planilhas.

O que está feito, o que foi conferido e as limitações estão em [`docs/STATUS.md`](docs/STATUS.md).

## Código

```
packages/isbn_core     validação de ISBN, consenso das leituras da câmera, ISBN impresso (Dart puro)
packages/book_lookup   as fontes de dados, a correspondência de edição, a fusão e as capas (Dart puro)
lib/domain             regras sem tela: plano, medalhas, revisão, séries, ordem da estante, números
lib/data               banco (drift/SQLite), leitura e escrita da biblioteca
lib/services           cópias, importação, avisos, bloqueio, widget
lib/features           as telas, uma pasta por assunto
test/                  testes de unidade e de tela, e um passeio por todas as telas
marca/                 o logotipo original, de onde sai o ícone (tools/gen_icon.py)
docs/                  estado do projeto, engenharia reversa e protocolo de testes em aparelho
```

## Compilar

Flutter 3.38.5 (Dart 3.10.4), Android SDK 36, JDK 17 ou mais novo.

```bash
flutter pub get
dart run build_runner build --force-jit --delete-conflicting-outputs   # gera app_database.g.dart
flutter analyze && flutter test
(cd packages/isbn_core && dart test) && (cd packages/book_lookup && dart test)
flutter build apk --release --target-platform android-arm,android-arm64   # exige android/key.properties, fora do git, apontando para a sua keystore
```

`VISUAL=1 VISUAL_DIR=/tmp/telas flutter test test/tour_test.dart --update-goldens` desenha todas as telas em PNG.

A chave do Google Books é opcional e se coloca no próprio app, em Perfil, Configurações, Livros e leitor, Fontes de dados.

## Independência

Nome, logotipo, pacote (`br.app.biblioteca`), código e banco são próprios. Nenhum código, imagem, fonte ou marca do Bookmory é reutilizado; só padrões de organização e as cores do tema Verde-azulado foram observados. As decisões do projeto estão em [`ADVISOR-DECISIONS.md`](ADVISOR-DECISIONS.md).
