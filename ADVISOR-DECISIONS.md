# ADVISOR-DECISIONS

Registro das consultas ao Opus Advisor (ferramenta `advisor`, habilitada nesta sessão — verificada no início: o comando `/advisor` confirmou "Advisor set to Opus 5.5" e a ferramenta respondeu à Consulta 1).
Somente consultas **realmente feitas** constam aqui.

---

## Consulta 1 — Revisão do inventário da engenharia reversa (Etapa 1)

**Data/etapa:** 2026-12-11 · Etapa 1 (antes de qualquer arquitetura).

**Problema analisado:** o inventário (`docs/reverse-engineering/01-INVENTARIO.md`) está correto e completo o bastante para fechar a Etapa 1? Que evidências foram ignoradas ou mal interpretadas?

**Evidências apresentadas:** `mobile_scanner` 7.x (canais e argumentos de `start` em `F3/M.java`), CameraX, ML Kit Barcode *bundled* (`libbarhopper_v3.so` + 3 `.tflite`), 107 falhas do JADX só em bibliotecas de terceiros, Dart 3.10.4 AOT, símbolos Dart de `book/barcode/*`, `IsbnUtil`, 17+ crawlers de lojas, Google Books, banco Sembast, ausência de estantes no original, bloqueio de `dl.google.com`.

**Orientação recebida (resumo):**
1. Corrigir interpretações: (a) `_getIsbn@<hash>` são funções privadas de *parsers de provedor*, não validação do código lido; (b) `_onTapBarcode` + `barcode_edge_painter` sugerem que o usuário **toca** no código detectado — conflito com o fluxo "detecta → busca" automático; (c) idioma por livro **já existe** no original (só a estatística por idioma é nova); (d) `new_bookmory.db` é asset embarcado (seed/teste), não backup de usuário; (e) rebaixar "decodificação 1D por deep learning" para hipótese.
2. Evidências baratas a coletar antes da Consulta 2: lista completa de plugins, strings de erro/duplicata, capturas de tela do ZIP, paleta/temas, esquema de sessões (`reads[]`), ausência de "shelf/location", roteamento de provedores.
3. Tentar **blutter** em `libapp.so` (limite ≈ 60 min) para recuperar formatos, `detectionSpeed`, `scanWindow`, `_onBarcodeListen`, `_onTapBarcode`.
4. Pedir ao usuário uma gravação de tela do fluxo "Adicionar livro → Por código de barras" no Bookmory real.
5. Resolver já o bloqueio de infraestrutura (`dl.google.com`) e avisar que o teste em aparelho físico depende do usuário.

**Decisão final do executor:**
| Item | Decisão | Justificativa |
|---|---|---|
| 1a–e correções | **Aceitas** e aplicadas ao inventário | Verificadas: `_getIsbn@*` aparece com 10 sufixos distintos; `new_bookmory.db` fica em `flutter_assets/res/temp/`; `language`, `book_language_list`, `default_language`, `search_book_language` existem no original |
| 2 evidências | **Aceitas e coletadas** | Resultados: plugins nativos (sem plugin `camera`; `mobile_scanner` presente), `whenDuplicated` (manter existente / sobrescrever), `errorSearchBook`, `errorNetwork`, `errorNoData`; sessões em `reads[].page_log_list` e `reads[].read_timer_list`; "Shelf" no app só vem do import Goodreads → **sem localização física no original [F]**; stores de cache `isbn_smart_store`, `image_smart_store`, `page_smart_store`, `cache_store`, `kv_store`, `data_store` |
| 3 blutter | **Adiada / não executada** | Exige clonar `worksthatwork/blutter` e `dart-lang/sdk` do GitHub; o acesso GitHub desta sessão é restrito ao repositório do projeto. Mantida como lacuna [L]; compensada pelo item 4 |
| 4 gravação de tela | **Aceita** — será pedida ao usuário na mensagem de encerramento desta etapa (**ainda não enviada** no momento desta consulta; ver Consulta 2, §Pendências) | Única fonte de fidelidade de UX/animação do leitor |
| 5 infraestrutura | **Aceita, parcialmente** | Não foi possível criar ambiente novo (limite de 10 ambientes pessoais). A sessão foi movida (somente rede) para o ambiente existente `relic-rio-android`, que libera `dl.google.com`, Maven e Gradle → `dl.google.com` passou a 200. Hosts de provedores bibliográficos (Open Library etc.) **continuam bloqueados** nesta sessão |
| Scraping de Goodreads/lojas | **Aceita a recomendação de NÃO reproduzir** | Viola termos de uso dos sites; Biblioteca usará Google Books + Open Library + provedores abertos adicionais |

---

## Consulta 2 — Investigação do leitor ISBN (Etapa 2)

**Data/etapa:** 2026-12-11 · Etapa 2. Documento base: `docs/reverse-engineering/02-LEITOR-ISBN.md`.

**Problema analisado:** a pilha do reconhecimento original está comprovada? Como tratar o conflito `_onTapBarcode` × fluxo automático? Parâmetros de consenso, formatos, PoC honesta sem aparelho, segundo motor (ZXing).

**Evidências apresentadas:** as de `01-INVENTARIO.md` §5 + alternativas A–D, riscos e plano de confiabilidade.

**Orientação recebida (resumo):**
1. O Advisor **corrigiu a própria orientação da Consulta 1**: o sufixo `@<n>` dos símbolos Dart AOT identifica a *biblioteca*; `_onTapBarcode@1911193562` não está no mesmo arquivo que `_onBarcodeListen@1830208206`. Mandou verificar por mapeamento de sufixos.
2. Pilha do original: comprovada. Confirmar `libbarhopper`/modelos no APK do spike.
3. Consenso: **não** usar `DetectionSpeed.noDuplicates`; usar `normal` ≈ 250 ms, **N = 2** leituras idênticas consecutivas em 1 s, zerar ao mudar o valor; após aceitar: pausar, vibrar, período de espera. Formatos: **somente EAN-13**. Feedback visível e limitado para EAN-13 não-ISBN (977, 979-0, outros). ISBN-10 só em digitação manual/provedores.
4. PoC honesta = APK + `isbn_core` testado + tela de diagnóstico + protocolo; **Consulta 4 só com resultados de aparelho**. Checar `/dev/kvm` e `list_computer_folders`.
5. ZXing: **agora não**; manter fronteira "códigos brutos detectados → `isbn_core`" para encaixar depois.
6. Pendências: enviar o pedido ao usuário (gravação de tela, dependência de aparelho, computador conectado, limite de ambientes); **não fundir** Consultas 2 e 3 → escrever `03-ARQUITETURA-LEITOR.md` com os 9 itens e a ordem duplicata local → cache → rede → pendente offline; conferir o build do spike.

**Verificação do executor (evidência):**
- Mapeamento por sufixo (`grep -F "@<hash>" libapp_strings.txt`): `@1830208206` = página do scanner (`_buildCamera`, `_buildLoading`, `_buildTitle`, `_buildTopOverlay`, `_onBarcodeListen`, `_increaseBarcodeCount`); `@1911193562` = **menu de adicionar livro** (`_onTapBarcode`, `_onTapSearch`, `_onTapInput`, `_onTapInMyBooks`, `_onTapMethod`, `_scanBarcode`); `@1836166776` = caixa de leitura animada (`_animationController`, `_barRatio`).
- `/dev/kvm` **não existe** → sem emulador acelerado. `list_computer_folders` → **vazio** (nenhum computador do usuário conectado).
- Spike: 1ª tentativa de build falhou por HTTP 429 do Maven Central (limite de taxa do proxy compartilhado), repetida com backoff.

**Decisão final do executor:**
| Ponto | Decisão | Justificativa |
|---|---|---|
| Conflito do toque | **Resolvido [F]**: não há "toque no contorno"; `_onTapBarcode` é do menu. Fluxo do scanner = detectar → contar leituras (`_increaseBarcodeCount` ≈ consenso, [H]) → seguir | Mapeamento de sufixos acima |
| Fluxo pós-leitura | Mantido como **[H]/[L]**: pode ir a uma lista de resultados reaproveitada da busca por texto (`books.select`) ou direto ao preenchimento. Biblioteca fará: card de resultado com confirmar/corrigir (atende §5.2 do pedido) | Sem blutter/gravação não há como comprovar |
| Motor | `mobile_scanner` 7.4.x, **só EAN-13**, `normal` + 250 ms, consenso N=2/1 s | Aceito integralmente; coerente com a evidência |
| ZXing | Adiado; fronteira de código bruto preservada | Aceito |
| Tela de diagnóstico | **Aceita** (build de teste exporta log por leitura) | Única forma de produzir evidência objetiva dos testes do usuário |
| Aparelho | **Bloqueio real**: sem KVM e sem computador do usuário → validação de câmera depende do usuário | Reportado ao usuário |
