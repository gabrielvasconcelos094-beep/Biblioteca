# 04 — Inventário de telas do original e mapa para o Biblioteca

Fonte: símbolos Dart do AOT (`libapp.so`, nomes de páginas/classes), `res/langs/*.json` (strings),
`images/app_guide/*.png` (capturas de referência). **O código Dart do original não é recuperável**:
o inventário abaixo é de *o que existe e como se organiza*, não de como foi implementado.
Tudo é reimplementado do zero, com textos próprios em pt-BR (strings do original só como referência de cobertura).

Legenda: **[F]** fato observado no material · **[H]** hipótese · ✔ entra no Biblioteca · ✖ não reproduzido (motivo).

## Estrutura principal [F]
`MainPage` com `bottom_app_bar` de 4 abas: **Início (home)**, **Conquistas (achievement)**, **Memorizar (memorize = notas)**, **Perfil (user)**; menu "Adicionar livro" em bottom sheet.

## Módulos [F] e destino
| Módulo original | Biblioteca |
|---|---|
| home (cards: lendo agora em PageView, estatística diária, anual, sequência, calendário de livros, todos, desejos, pausados, desistidos, comprados, alugados, tags, coleções, séries, não iniciados, rewind) | ✔ Início com cards configuráveis |
| book: all / by_status (lido, desistido, lendo, não iniciado, pausado) / calendar / collection select / detail / input new+edit / image_search / purchase+rental log / random_draw / read_again / refetch_images / search mine+new / streak / tag edit / timeline / wishlist | ✔ (sorteio, ler de novo, buscar capas, linha do tempo, calendário, sequência, desejos, compras/aluguéis) |
| barcode (scanner) | ✔ **prioridade absoluta** — já implementado e mantido |
| collection, series | ✔ |
| note: edit / liked / list / random / search | ✔ |
| ocr (Cloud Function proprietária) | ✖ backend proprietário; extração de texto por foto fica como limitação documentada |
| goal (input + confete) | ✔ |
| read_timer, read_session (+result) | ✔ cronômetro com pausa e registro de páginas |
| stat: daily, yearly, tag, read_time, purchase, rental, books_by_pages/stars/sections | ✔ + **estatísticas por idioma** (novo) |
| rewind (retrospectiva anual) | ✔ versão simples |
| share | ✔ compartilhar resumo (share_plus) |
| premium, ads, IAP | ✖ monetização proprietária — sem equivalente |
| backup / auto_backup / backup_request / sync / sign_in / sign_up | ✖ nuvem proprietária → ✔ **backup local** (arquivo JSON + compartilhar/importar) |
| import (bookmory / outros serviços CSV), export (txt/csv/…) | ✔ CSV/JSON próprios |
| settings/*: auto_backup, book (formato do nome do autor, métodos de adicionar, calendário, tela de cadastro, busca, sessão de leitura, livros em leitura), congrats, formato de data, laboratório, idioma, bloqueio, notas (métodos, fundo, exibição, fonte, parágrafo, OCR), notificações (devolução, lembrete), timer, velocidade de leitura, tema (custom), formato de hora | ✔ telas reais para tudo que tem função local; ✖ OCR, nuvem |
| help / how_to_use / splash / backdrop | ✔ tutorial inicial + splash |

## Novo (pedido do projeto, inexistente no original)
- **Estatísticas por idioma** (livros/páginas/horas por idioma; mensal/anual; evolução; comparação; % ; filtro de período; gráficos).
- **Organização física**: estantes (nome + prefixo), prateleiras (A1, B2…), posição, identificador `LF-B2-07`, **Localizador** (busca título/autor/ISBN → capa/estante/prateleira/posição), criar/editar/remover/reorganizar/transferir, integrado ao cadastro.
