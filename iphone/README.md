# Biblio para iPhone

O mesmo Biblio, montado como site que se instala na Tela de Início pelo Safari. Não passa pela App Store e não custa nada.

**O app Android não depende desta pasta e nada aqui o altera.** A receita (`montar.py`) copia o código do Android para fora, troca nessa cópia o que o iPhone faz de outro jeito e gera o site. Uma melhoria feita no Android chega ao iPhone quando a receita roda de novo. Se um ponto que ela ajusta mudou, ela para e diz qual.

## Gerar

```bash
python3 iphone/montar.py
```

Precisa do Flutter no PATH. O resultado é `build/Biblio-iPhone-<versão>.zip`. `--destino PASTA` escolhe outra pasta; `--so-codigo` só monta o código. As bibliotecas externas (SQLite, ZXing e Tesseract em WebAssembly) são baixadas uma vez e conferidas pelo sha256 de `externos.json`.

## Publicar no GitHub Pages

Endereço: `https://gabrielvasconcelos094-beep.github.io/Biblioteca/`. É de graça, sem marca d'água, sem conta nova e sem banco de dados.

Uma vez só: em **Settings, Pages**, na opção **Source**, escolher **GitHub Actions**.

Para publicar uma versão, copie o zip gerado para `iphone/site/Biblio-iPhone.zip` e envie. `.github/workflows/iphone.yml` põe no ar esse pacote, sem recompilar. Mudanças no app Android não publicam nada. A versão nova entra na segunda vez que o app for aberto.

O endereço não pode mudar: a biblioteca de cada pessoa fica presa a ele. Por isso o repositório não pode trocar de nome, de dono, nem virar particular (na conta gratuita, o Pages exige repositório público). Não publique outro site com banco de mesmo nome nesta conta: todas as páginas de `gabrielvasconcelos094-beep.github.io` dividem o mesmo espaço no navegador.

O mesmo zip serve em qualquer hospedagem de arquivos, na raiz ou numa pasta. No Netlify, as capas do Google passam pelo próprio endereço do Biblio (`_redirects`); fora dele, pelo wsrv.nl.

O endereço é público: quem o tiver abre o Biblio, vazio, inclusive a página "Sobre o Biblio". Os livros de cada pessoa ficam só no aparelho dela.

## Instalar no iPhone

1. Abra o endereço no **Safari**.
2. Toque em Compartilhar e em **Adicionar à Tela de Início**.
3. Abra pelo ícone novo e comece por ele. O que for anotado na aba do Safari não aparece no aplicativo.

É preciso iOS 16.4 ou mais novo.

## Levar a biblioteca do Android

No Android, faça uma cópia de segurança e mande o arquivo para o iPhone. No iPhone: Perfil, Trazer uma biblioteca, Escolher o arquivo. Vale também para trazer a biblioteca de um endereço antigo do Biblio. O caminho inverso também funciona. São duas bibliotecas separadas: uma não acompanha a outra.

## O que é diferente do Android

| No iPhone | Motivo |
|---|---|
| Sem lembretes, widget, atalhos do ícone, vibração, digital ou rosto | O Safari não oferece isso a um site sem servidor. O bloqueio é por senha |
| Sem lanterna nem zoom no leitor | O Safari não garante esse controle. Há o botão "Fotografar", com a câmera do próprio iPhone |
| "Salvar" e "Compartilhar" viraram "Enviar ou guardar" | A folha de compartilhar do iPhone faz as duas coisas |
| As capas do Google e dos clubes do livro passam pelo wsrv.nl | O navegador só deixa um site usar a imagem de outro com autorização, e eles não a dão. O [wsrv.nl](https://wsrv.nl) é público, gratuito e de código aberto: busca a imagem e a entrega com a autorização. Recebe só o endereço da capa, e nada da biblioteca. Vale também para um link colado que o navegador recuse. Se ele sair do ar, a capa vem da Open Library ou da Amazon, ou se põe à mão; as já guardadas ficam |
| Sem o catálogo K10plus | Ele não responde a outro site. O acervo do Google responde; que livro é um ISBN, ele só diz como script, que roda numa moldura isolada, sem acesso aos livros |
| Um cartão no Início lembra de guardar uma cópia fora | Apagar o ícone apaga a biblioteca |
| Só uma janela por vez | Duas gravando no mesmo banco poderiam estragá-lo |

## O que foi conferido

Em 25/12/2026, sem nenhum iPhone:

- **WebKitGTK 2.52** (o motor do Safari, em Linux): restaurar uma cópia do Android, importar do Bookmory, buscar, adicionar e recarregar logo depois, senha, cópia de segurança, exportar o catálogo em PDF, a planilha e as notas, compartilhar a retrospectiva, ler o código numa foto e o texto de uma página.
- **Chromium** no tamanho de um iPhone: câmera ao vivo (vídeo simulado), abrir sem internet, atualização, segunda aba barrada e margens do entalhe.
- **Cópia Android → iPhone → Android**: tabelas e capas iguais, com biblioteca de exemplo.
- **Testes de regras e dados** do app rodados dentro do navegador, com o SQLite de lá. Ficaram de fora os que dependem de arquivos ou do SQLite do Android (migração, segurança do banco, cópia automática) e os de tela.

Em 26/12/2026, na 1.22.0:

- **Toque deslocado**, simulado no Chromium (o dedo num ponto, o toque 62 pontos abaixo, a página mais curta que a tela): botão, campo, barra de baixo, folhas e o gesto de dois dedos, com o deslocamento fixo, com ele sumindo depois do teclado e sem deslocamento.
- **Atualização** por cima da 1.20.0 e da 1.20.0-2: a versão nova entra na primeira abertura, com o nome guardado, e abre depois sem internet.
- **WebKitGTK**: Números (Acervo com mapa e países, Origens, Temas), Localizador, opções de desenvolvedor e a revisão das tags de um ano com uma IA, da saída do pedido à gravação da resposta.

Em 27/12/2026, na 1.23.0, com o site servido numa pasta, como no GitHub Pages:

- **Chromium**: primeira abertura, busca real por título, código lido pela câmera (vídeo simulado) e por foto, com dados e capa; restaurar uma cópia de versão anterior, concluir um livro, enviar a imagem da leitura, a cópia e a lista em PDF com as capas; abrir com o servidor desligado; atualização por cima, com a biblioteca intacta.
- **WebKitGTK**: abrir, restaurar a cópia, concluir um livro e enviar a imagem.
- **No endereço publicado**: os 256 arquivos iguais aos do pacote; abrir, restaurar a cópia e reabrir sem internet, no Chromium.

Em 27/12/2026, na 1.25.1, no Chromium, com o site servido numa pasta:

- **Atualização** por cima da 1.23.0, com uma cópia do Android restaurada antes: a versão nova entra ao fechar e abrir de novo, com livros, leituras, horas e notas iguais.
- **Telas novas**: Acervo na barra, "Ver suas estantes" abrindo as estantes e o botão Feed no Início. Reabrir sem internet.

Em 28/12/2026, na 1.26.0, com o site servido numa pasta e as fontes de verdade:

- **Chromium**: atualização por cima da 1.25.1, com o banco comparado antes e depois. Só mudaram os campos vazios que as fontes completaram e os dois autores corrigidos; leituras, notas, metas, estantes e tags ficaram iguais. O aviso do autor errado, a correção, a busca pelo título, o cadastro e abrir sem internet.
- **WebKitGTK**: busca com a editora ("fausto 34"), a ficha completa e a moldura isolada, que não alcança a página.

Em 28/12/2026, na 1.27.0, no Chromium: atualização por cima da 1.26.0 com o banco comparado antes e depois (leituras, notas, estantes e tags iguais), a guia "Na estante" com lidos e não lidos e o PDF da coleção pelo botão da barra.

**Não foi conferido:** nada num iPhone de verdade. O que mais depende disso é a câmera ao vivo, a folha de compartilhar, o teclado sobre os campos, o ajuste do toque e o desempenho.

## Se o toque falhar ou cair fora do lugar

Aconteceu num iPhone: primeiro o app não respondia (1.20.0), depois os botões só atendiam um pouco acima de onde estão, e nem sempre (1.20.0-2). A causa mais provável, ainda sem confirmação no aparelho: no iOS 26, um ícone criado com manifesto e barra de status transparente, como o da 1.20.0, desenha a página abaixo da faixa do relógio e ouve o toque como se ela começasse no alto da tela (WebKit 301994). Outro projeto em Flutter mediu cerca de 62 pontos de diferença, e viu o toque voltar ao lugar depois que o teclado abre. O iPhone guarda isso no ícone, e trocar o site não o desfaz.

A página não tem como descobrir sozinha o deslocamento. Desde a 1.22.0, `web/toque.js` faz assim:

- na primeira abertura pelo ícone, a pessoa toca duas vezes num círculo. Se o toque cair fora, a diferença é descontada de todos os outros. Num ícone antigo, mede-se de novo depois de abrir o teclado, porque ele pode mudar o deslocamento;
- **dois dedos parados na tela por um segundo** refazem o ajuste, em qualquer tela. No fim aparece uma linha com a versão, o deslocamento e as medidas da tela, para mandar numa captura;
- toques que caem abaixo da página, perto da barra de baixo, são entregues ao app;
- o corpo da página fica preso às quatro bordas, os campos têm letra de 16 pontos (menor que isso, o iPhone amplia a página) e a parte visível que não volta ao topo depois do teclado (WebKit 297779) é empurrada de volta.

O ajuste contorna o defeito. O que o resolve é um ícone novo, e a biblioteca é presa ao ícone, então a ordem importa:

1. No ícone antigo: Perfil, Cópia de segurança, enviar uma cópia para o app Arquivos.
2. No Safari: abrir o endereço e adicionar à Tela de Início outra vez.
3. No ícone novo: Perfil, Trazer uma biblioteca, escolher a cópia.
4. Só depois de ver os livros no ícone novo, apagar o antigo.

Ao mudar só a parte do iPhone, aumente `REVISAO` em `montar.py`.

Em 28/12/2026, na 1.29.0, com o site servido numa pasta e as fontes de verdade:

- **O caso relatado**, no Chromium: "Ratos e homens", da Record, entra sem capa na 1.27.0; depois de atualizar, a capa chega sozinha ao livro que já estava lá.
- **WebKitGTK**: a imagem do Google é recusada direto e aceita pelo wsrv.nl; o mesmo livro, pelo ISBN, já aparece com a capa.
- **Clubes do livro**, no Chromium: um da TAG e um do Clube de Literatura Clássica, pelo ISBN, com a capa certa.

Em 28/12/2026, na 1.30.0, com o site servido numa pasta e as fontes de verdade:

- **WebKitGTK**: a edição do Clube na busca pelo nome, com a capa recortada na lista, na folha e na estante; o pacote com os 253 livros, da escolha à biblioteca.
- **Chromium**: um livro da TAG sem ISBN e sem capa, cadastrado na 1.29.0, ganha a capa depois de atualizar. A versão nova entra ao reabrir, sem fechar o app antes, e o aviso de versão nova aparece e abre a seguinte.
- **Pacote sem internet**, no Chromium com a rede cortada: um livro já cadastrado, sem ISBN e sem capa, vem marcado sozinho e recebe a capa do arquivo, sem ser duplicado.

Em 30/12/2026, na 1.38.0, no WebKitGTK, com o site servido numa pasta e uma biblioteca inventada de 32 livros:

- **Atualização** por cima da 1.37.1: a versão nova entra ao reabrir, com os livros, as leituras em andamento, a meta e as estantes de antes.
- **Progresso**: a página marcada na ficha aparece no Início e na Biblioteca, que estavam abertas por trás, e continua lá ao abrir de novo.

Em 29/12/2026, na 1.37.1, no WebKitGTK, com o site servido numa pasta e uma biblioteca inventada de 32 livros:

- **Atualização** por cima da 1.35.1: a versão nova entra ao reabrir, com os livros, as leituras em andamento e a meta de antes.
- **Meta em PDF**: o botão no alto do plano abre as opções, e "Enviar ou guardar" entrega o arquivo, com o mapa, a linha do tempo, as bandeiras e os livros.

Em 29/12/2026, na 1.35.1, no WebKitGTK, com o site servido numa pasta:

- **Atualização** por cima da 1.32.0, com 253 livros e um pausado: a versão nova entra ao reabrir, os livros são os mesmos, e o pausado continua com "Continuar lendo". O progresso de 30% marcado depois segue lá ao abrir de novo.

Em 28/12/2026, na 1.32.0, no WebKitGTK, com o site servido numa pasta:

- **ISBN que faltava**: com o pacote da 1.31.0 já importado, o novo marca sozinho só os 81 livros que ganharam código, e os completa sem duplicar nenhum.
- **Pedir livros a uma IA**: um arquivo de resposta de teste, com um livro a menos do que dizia e um ISBN de outro livro. O app avisa das duas coisas, deixa o código de fora e traz os livros.

Em 28/12/2026, na 1.31.0, no WebKitGTK, com o site servido numa pasta:

- **O caso relatado**: o pacote antigo importado na 1.30.0, os 253 livros só com a capa. Depois de atualizar, o pacote novo reconhece os 253, eles vêm marcados e ficam completos, sem duplicar nenhum. A ficha mostra sinopse, idioma, país e ano da obra, editora, edição, páginas e ISBN.
