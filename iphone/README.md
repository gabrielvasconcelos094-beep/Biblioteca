# Biblio para iPhone

O mesmo Biblio, montado como site que se instala na Tela de Início pelo Safari. Não passa pela App Store e não custa nada.

**O app Android não depende desta pasta e nada aqui o altera.** A receita (`montar.py`) copia o código do Android para fora, troca nessa cópia o que o iPhone faz de outro jeito e gera o site. Uma melhoria feita no Android chega ao iPhone quando a receita roda de novo. Se um ponto que ela ajusta mudou, ela para e diz qual.

## Gerar

```bash
python3 iphone/montar.py
```

Precisa do Flutter no PATH. O resultado é `build/Biblio-iPhone-<versão>.zip`. `--destino PASTA` escolhe outra pasta; `--so-codigo` só monta o código. As bibliotecas externas (SQLite, ZXing e Tesseract em WebAssembly) são baixadas uma vez e conferidas pelo sha256 de `externos.json`.

## Publicar no Netlify

1. Crie uma conta gratuita em netlify.com e entre nela.
2. Na lista de projetos (**Projects**; antes, **Sites**), use a opção de publicar à mão (*Deploy manually*) e solte ali a pasta extraída do zip.
3. Copie o endereço que aparece.

Para atualizar, solte a pasta nova **no mesmo site**, na guia **Deploys**. O endereço não pode mudar: a biblioteca de cada pessoa fica presa a ele. A versão nova entra na segunda vez que o app for aberto.

O endereço é público: quem o tiver abre o Biblio, vazio, inclusive a página "Sobre o Biblio". Os livros de cada pessoa ficam só no aparelho dela.

## Instalar no iPhone

1. Abra o endereço no **Safari**.
2. Toque em Compartilhar e em **Adicionar à Tela de Início**.
3. Abra pelo ícone novo e comece por ele. O que for anotado na aba do Safari não aparece no aplicativo.

É preciso iOS 16.4 ou mais novo.

## Levar a biblioteca do Android

No Android, faça uma cópia de segurança e mande o arquivo para o iPhone. No iPhone: Perfil, Trazer uma biblioteca, Escolher o arquivo. O caminho inverso também funciona. São duas bibliotecas separadas: uma não acompanha a outra.

## O que é diferente do Android

| No iPhone | Motivo |
|---|---|
| Sem lembretes, widget, atalhos do ícone, vibração, digital ou rosto | O Safari não oferece isso a um site sem servidor. O bloqueio é por senha |
| Sem lanterna nem zoom no leitor | O Safari não garante esse controle. Há o botão "Fotografar", com a câmera do próprio iPhone |
| "Salvar" e "Compartilhar" viraram "Enviar ou guardar" | A folha de compartilhar do iPhone faz as duas coisas |
| Um cartão no Início lembra de guardar uma cópia fora | Apagar o ícone apaga a biblioteca |
| Só uma janela por vez | Duas gravando no mesmo banco poderiam estragá-lo |

## O que foi conferido

Em 25/12/2026, sem nenhum iPhone:

- **WebKitGTK 2.52** (o motor do Safari, em Linux): restaurar uma cópia do Android, importar do Bookmory, buscar, adicionar e recarregar logo depois, senha, cópia de segurança, exportar o catálogo em PDF, a planilha e as notas, compartilhar a retrospectiva, ler o código numa foto e o texto de uma página.
- **Chromium** no tamanho de um iPhone: câmera ao vivo (vídeo simulado), abrir sem internet, atualização, segunda aba barrada e margens do entalhe.
- **Cópia Android → iPhone → Android**: tabelas e capas iguais, com biblioteca de exemplo.
- **Testes de regras e dados** do app rodados dentro do navegador, com o SQLite de lá. Ficaram de fora os que dependem de arquivos ou do SQLite do Android (migração, segurança do banco, cópia automática) e os de tela.

**Não foi conferido:** nada num iPhone de verdade nem no Netlify. O que mais depende disso é a câmera ao vivo, a folha de compartilhar, o teclado sobre os campos, o desempenho e as buscas que passam pelo desvio do Netlify (Google Books e K10plus).

## Se o app não responder ao toque

Aconteceu com a primeira versão (1.20.0) num iPhone. A causa provável, ainda sem confirmação no aparelho, é a página ser desenhada num lugar e o toque ser ouvido em outro. A 1.20.0-2 tirou o que pode causar isso:

- o manifesto e as etiquetas de aplicativo não são usados do iOS 26 em diante, onde levam a um caminho com defeito (WebKit 301994);
- a página não ocupa mais a faixa do relógio, e a etiqueta de tela já nasce igual à que o Flutter põe;
- ao fechar o teclado, a rolagem que o iPhone deixa para trás é desfeita.

O iPhone guarda parte disso no ícone: é preciso **apagar o ícone antigo e adicionar de novo**. Isso apaga a biblioteca daquele ícone; se houver livros, envie uma cópia antes. A versão aparece no pé da tela que ensina a instalar.

Ao mudar só a parte do iPhone, aumente `REVISAO` em `montar.py`.
