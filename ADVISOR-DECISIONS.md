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

---

## Consulta 3 — Arquitetura do leitor ISBN (Etapa 2→3)

**Data/etapa:** 2026-12-11 · antes de implementar a PoC. Documento base: `docs/reverse-engineering/03-ARQUITETURA-LEITOR.md`.

**Problema analisado:** a arquitetura captura→validação→consulta→persistência→offline→erros é a solução mais robusta? Comparar sqflite×drift, paralelo×cascata de provedores, salvar antes×depois dos metadados, capas em arquivo×BLOB.

**Evidências apresentadas:** fluxo em 4 etapas; provedores Google Books/Open Library/BrasilAPI; esquema SQLite mínimo; modelo de erros; 7 perguntas específicas.

**Orientação recebida (resumo) e decisão do executor por item:**
| # | Orientação do Advisor | Decisão | Justificativa |
|---|---|---|---|
| A1 | Nunca gravar sem **Confirmar**; offline mostra "Salvar com ISBN e completar depois" e só esse botão cria `pending` | **Aceita** | Pedido do usuário §5.2 ("usuário confirma ou corrige") + evita lixo por leitura acidental; corrige erro do §8 |
| A2 | Unicidade por `CREATE UNIQUE INDEX … WHERE isbn13 IS NOT NULL` (reversível); livro/edição × exemplar fica para a Consulta 5; PoC: duplicata = Abrir existente/Cancelar | **Aceita** | Original tem "Copy this book" (`books.copy`) [F]; localização física pode exigir exemplares |
| A3 | `user_edited_fields` (proteção de campos editados no preenchimento tardio) | **Aceita** | Sem isso o esquema não sustenta a regra "nunca sobrescrever" |
| A4 | **drift + `sqlite3_flutter_libs`** em vez de sqflite | **Aceita** | SQLite do sistema na API 24 ≈ 3.9 (sem window functions, JSON1 incerto); estatísticas por idioma/mês precisam; migrações testáveis; testes em memória neste contêiner. Versão exata do SQLite do sistema **não verificada aqui** — a decisão não depende dela, pois embarcar o SQLite elimina a variação |
| A5 | Só aceitar resultado de provedor cujo identificador contenha o ISBN-13 (ou ISBN-10 equivalente) consultado | **Aceita** | Evita fusão de edições diferentes |
| A6 | "Falha de reconhecimento" = **estado por tempo** (~8 s sem leitura aceita → dicas) | **Aceita** | ML Kit não emite evento de falha |
| A7 | Testar em **release**, com **keystore do projeto** estável, `applicationId` próprio; entregar keystore ao usuário | **Aceita** | Debug (JIT) distorce desempenho; keystore efêmera quebraria atualização e apagaria o banco |
| B1 | Consenso: contador por valor, vence quem chegar a N=2 primeiro; dois valores em N na mesma captura → "mais de um código" | **Aceita** (descarta "mais central") | Mais simples e determinístico |
| B2 | Mostrar card no 1º resultado válido, enriquecer ~1,5 s; BrasilAPI já agrega Google/OL → evitar tráfego duplicado; chave do Google restrita por pacote+SHA-1 | **Aceita**; verificação da documentação da BrasilAPI **pendente** (host bloqueado nesta sessão) | Não é possível confirmar o comportamento da BrasilAPI sem acesso; PoC usa Google Books + Open Library atrás da interface e deixa BrasilAPI como 3.º provedor opcional |
| B3 | Cachear **payload bruto por provedor**, não o resultado fundido | **Aceita** | Permite refazer a fusão |
| B6 | Capas em **arquivo**, caminho **relativo**, nome por id/hash (não ISBN), incluir pasta no backup | **Aceita** | Evita quebra no restore |
| B7 | `initialZoom` ≈ 1,5–2×, retrato fixo, proteção contra `start()` duplo, reiniciar em `resumed`, logar zoom/modelo | **Aceita** | Casos reais de foco curto; original também trata "already running" [F] |
| Idioma | Idioma editável e pré-preenchido: provedor → grupo do ISBN (85/65→pt, 2→fr, 3→de, 84→es, 0/1→en) → `default_language`; MARC→ISO 639-1; definir como "idioma da edição lida" | **Aceita** | Campo central da nova estatística |
| C | PoC já na estrutura final: `packages/isbn_core` (Dart puro) + `lib/features/*`; diagnóstico atrás de toggle oculto | **Aceita** | Evita protótipo descartável |
| D | `gradle.properties` com retries/backoff, `--max-workers=2`, `parallel=false` | **Aceita** | 429 do Maven Central confirmado nos logs |
| E | Enviar mensagem ao usuário **já** | **Aceita e feita** (mensagem enviada nesta etapa) | — |

**Pendência:** a regra de prioridade por ISBN (78 vs 65/85) da fusão ficou "a validar" — só decidirá com respostas reais dos provedores.

---

## Consulta 6 (+ cobre a Consulta 5) — Arquitetura geral e banco v2

**Etapa:** pós-queixa do usuário sobre o APK da PoC ("sem abas, leitor não funciona, sem configurações").
**Problema:** sair da PoC (lista + leitor) para o app completo; esquema v2 do banco; ordem dos marcos.
**Evidências:** inventário de 126 páginas (`docs/reverse-engineering/04-TELAS.md`); original guarda leituras em `books[].reads[]` (sessões embutidas); APK v1 já instalado no aparelho do usuário (migração 1→2 será real).
**Plano apresentado:** drift v2 (reading_sessions, notes, tags, collections, bookcases/shelves/book_locations, app_settings, goals), 4 abas + botão central, marcos M1–M6.

| Orientação do Advisor | Decisão |
|---|---|
| Não editar `lib/` enquanto o build release em curso não terminar; entregar esse APK antes do M1; pedir ao usuário a leitura da linha de estado do leitor | **Aceita** |
| `_start()` do scanner não pode iniciar a câmera duas vezes | **Aceita** — verificado: `_start()` já retorna se `_starting`/`isRunning`/`isStarting`; erro já exibido na linha de estado |
| Tabela `reads` (book_id, início, fim, status) com `reading_sessions` penduradas nela; status do livro derivado da leitura atual (suporta "ler de novo") | **Aceita** — substitui status/datas direto em `books` |
| Teste de migração 1→2 abrindo banco v1 com linhas | **Aceita** |
| Marcos reordenados: M1 já com 4 abas, leitor no botão central, Configurações mínimas **reais** e Início com cards; um APK por marco | **Aceita** |
| Adicionar `local_auth` e `flutter_local_notifications` já no M1 (risco do 429 do Maven em um build só) | **Aceita** |
| Estantes: unicidade (prateleira, posição); transferir/reorganizar em transação; uma localização por livro (exemplares múltiplos continuam adiados) | **Aceita** |
| Consulta 5 não pode sumir | Registrada aqui como coberta junto com a 6 |

---

## Consulta 7 — Problema crítico: consulta de ISBN falhando no aparelho + fidelidade visual

**Etapa:** após o usuário testar o APK 1.1.0 (duas capturas de tela + pedido de "ficar igual ao apk original").
**Problema:** (a) a câmera leu corretamente 978-65-5921-131-9 ("leituras: 2 • último: 9786559211319"), mas a consulta mostrou "Limite de consultas atingido" (HTTP 429); (b) interface "muito distante" do Bookmory original.
**Evidências:** captura do usuário (leitura correta + folha de limite); logs do ambiente (Google Books sem chave → 429; Open Library bloqueado aqui e sem cobertura de livros brasileiros); capturas do original (teal `#008081`, fundo bege, barra de 4 ícones com círculo ativo, carrossel com cartão "Adicionar um livro").

| Orientação do Advisor | Decisão / resultado |
|---|---|
| Os testes do pacote só provavam que a BrasilAPI *parseia*; provar na cadeia completa que um 429 do Google **cai para** BrasilAPI/Open Library, com três casos (BrasilAPI acha; BrasilAPI não acha + OL acha; todos falham → mensagem de limite com "Salvar com ISBN e completar depois" e "Preencher à mão") | **Aceita** — `packages/book_lookup/test/fallback_chain_test.dart` (4 testes; o 4º prova que os provedores rodam em paralelo, então o retry de 1,2 s do Google não atrasa a BrasilAPI). O teste achou um bug real: a decodificação UTF-8 da resposta da BrasilAPI lançava exceção com bytes inválidos → agora `allowMalformed: true` |
| Verificar latência dos provedores em sequência | **Verificado** — o orquestrador já consulta em paralelo; o primeiro resultado válido é exibido de imediato |
| Esconder a faixa "câmera: parada • leituras: N • último: …" do leitor (o original não tem; parece inacabado) | **Aceita** — só aparece depois de ativada no Diagnóstico (5 toques no título do Início → ícone de inseto) |
| Nenhuma verificação visual foi feita: renderizar capturas (golden) com fontes reais e comparar com as referências antes de gerar APK | **Aceita** — `test/visual_golden_test.dart` (VISUAL=1) gera `test/goldens/*.png` (Início, Início rolado, Conquista, Memorizar, Perfil, 1080×2400 @2,75). Corrigidos pelo que se viu: sombras duras, capas pequenas com texto ilegível, grade da Conquista, ícone de embaralhar invisível |
| Memorizar/Perfil sem referência: só reaproveitar tokens, sem inventar | **Aceita** |
| Versão 1.2.0+3; pedir ao usuário que reescaneie o mesmo livro (evidência de aparelho para a Consulta 4) | **Aceita** |

**Limitação registrada:** a BrasilAPI/Open Library não puderam ser testadas em rede real neste ambiente; os testes usam fixtures escritas à mão. A validação real depende do reteste do usuário. Referências visuais: apenas as capturas do usuário, sem acesso a mais telas do original.

---

## Consulta extra — Meta de leitura do próximo ano (v1.4.0)

**Etapa:** pedido do usuário por uma "opção bem caprichada de criar uma meta de leitura do ano seguinte", tratada como um evento.
**Plano apresentado:** metas guardadas por ano (`goal_yearly_<tipo>_<ano>`, migrando a chave única antiga) e uma cerimônia em passos (retrospectiva → número com sugestões e tradução em ritmo → extras opcionais → ficha de compromisso selada ao segurar → comemoração), com convite sazonal no Início.

| Orientação do Advisor | Decisão / resultado |
|---|---|
| Plano aprovado | **Aceita** — implementado como descrito |
| Verificar como no calendário: capturas `VISUAL=1` de cada passo com histórico de 2026 no seed, ler os PNGs e corrigir o que estiver estranho antes do build | **Aceita** — `test/goals_golden_test.dart` (12 capturas). Corrigido pelo que se viu: estilos de texto de botão e de seleção de idioma que descartavam a fonte do tema, "Faltaram 1" → "Faltou 1", "Falta 1: um a cada…" → "Falta 1 livro, e ainda há N dias no ano.", extras cortados na ficha (forma curta + redução automática), frase de duas linhas fora da pauta |
| Rodar analyze e testes, subir para `1.4.0+5`, build, `apksigner`/`aapt2` e conferir as bibliotecas nativas antes de enviar | **Aceita** |
| Dizer claramente ao usuário que a comemoração e o fluxo só foram conferidos em renderizações e testes, não em aparelho | **Aceita** — registrado em `docs/STATUS.md` |

---

## Consulta extra — Plano de leitura: escolher os livros da meta (v1.5.0)

**Etapa:** o usuário achou a cerimônia "muito simples": quer escolher os livros da meta e ter estatísticas (páginas por dia para terminar, adiantado ou atrasado e outras ajudas), "pensando à frente".
**Plano apresentado:** lista ordenada por ano, cálculo do plano em funções puras, passo de escolha na cerimônia, painel do plano, atalhos no Início e no detalhe do livro.

| Orientação do Advisor | Decisão / resultado |
|---|---|
| Guardar a lista como configuração ordenada (`goal_yearly_list_<ano>`), sem tabela nova; filtrar livros apagados | **Aceita** |
| Cuidado: em `toSettings`, `null` apaga a chave; o caminho de edição e `setYearGoalBooks` precisam preservar a lista; testar | **Aceita** — `copyWith`; testes "ajustar preserva a lista" (widget) e "mudar o número não apaga a lista" (domínio). O teste achou um bug: duas mudanças seguidas na lista liam o snapshot antigo; as funções agora recarregam antes de ler |
| Cálculo em páginas (contínuas), não em livros: restante por livro, vagas livres pela média, páginas/dia, adiantado/atrasado em dias, ritmo real de 30 dias, previsão de término, recuperação, prazos por livro, meta de hoje | **Aceita** — `lib/domain/reading_plan.dart` |
| Verificar se `setCurrentPage` cria sessão; se não, as sessões subcontam e é preciso outra fonte | **Verificado: não cria.** Decisão própria (a orientação pedia uma alternativa): tabela `page_marks` (banco v3) com cada avanço de página datado; entra no backup; teste de migração v2→v3. O que não tem data entra na conclusão |
| Dezembro com meta do ano seguinte: mostrar só a prévia, sem adiantado/atrasado; livro lido no ano anterior não conta; livros fora da lista contam como vagas/bônus | **Aceita** — testado com datas fixas |
| UI em ordem: passo "Monte sua lista" (seletor com filtros e ISBN, ordem arrastável, total vivo, alerta de realismo), depois o painel, depois Início/detalhe | **Aceita** — os três feitos |
| Capturas `VISUAL=1` do seletor e do painel, ler os PNGs | **Aceita** — corrigido pelo que se viu: filtros ilegíveis (cor do tema), "✓" sem glifo na fonte, rótulos "0/1" confusos no mês a mês, selo "começar já" poluindo a lista, cartão da meta com ritmo em livros contradizendo o plano em páginas |
| Versão 1.5.0+6; dizer que nada foi testado em aparelho | **Aceita** |

---

## Consulta extra — Capas: busca melhor e capa manual (v1.6.0)

**Etapa:** o usuário relatou que "às vezes a capa não vai" ao adicionar e pediu uma opção para adicionar a capa à mão.
**Diagnóstico apresentado:** o app tentava uma única URL (a escolhida na fusão) e desistia; a validação era só "≥ 1 KB e content-type image/"; a prévia carregava a URL e o salvamento baixava de novo; não havia como trocar a capa depois. A CDN da Amazon respondeu para o ISBN de teste do usuário.

| Orientação do Advisor | Decisão / resultado |
|---|---|
| Não pedir liberação de `covers.openlibrary.org` neste ambiente: as capas baixam no aparelho; testar com `MockClient` | **Aceita** |
| A sondagem da Amazon usou o dígito verificador errado (…318 em vez de …312) — refazer antes de concluir; 979 não tem ISBN-10 | **Aceita** — refeita: 317×500 JPEG; Amazon só para 978, testado |
| `coverUrls` em `BookMetadata` (mantendo `coverUrl`), fusão juntando as capas de todos os provedores; derivadas: Google https/sem dobra/maior, Open Library `default=false`, Amazon por último | **Aceita** — `cover_candidates.dart`, `googleCoverVariants` |
| Validar pelo cabeçalho (dimensões e proporção), não só pelo tamanho; `fetchFirst` devolvendo bytes | **Aceita** — leitura de JPEG/PNG/GIF/WebP sem decodificar; paralelo com ordem preservada |
| Prévia e arquivo gravado devem ser os mesmos bytes; resolver a capa uma vez no fluxo | **Aceita** — `AddBookFlow.autoCover` + `Image.memory` |
| Corrida do enriquecimento: provedor que chega depois pode trazer a capa; tentar de novo em segundo plano após salvar | **Aceita** — e um cuidado próprio: a busca tardia só aproveita o resultado em andamento se ainda for do mesmo livro (o usuário pode já estar no próximo ISBN); senão consulta de novo. Testado |
| Capa manual também dentro da folha de cadastro, não só no detalhe; galeria, link, "buscar de novo" com grade, remover | **Aceita** — mais "Outras edições" (busca por título no Google Books) e a busca em lote "Buscar capas que faltam" |
| Câmera: com `CAMERA` no manifesto, `ACTION_IMAGE_CAPTURE` falha sem a permissão concedida | **Verificado no código do plugin** (`image_picker_android` 0.8.13): ele mesmo pede a permissão e devolve `camera_access_denied`, que o app trata com aviso. Galeria também via `image_picker` (seletor de fotos do Android, sem permissão) |
| Reduzir fotos (~800–1200 px, JPEG) por causa do backup em base64; apagar o arquivo antigo ao trocar | **Aceita** — 1200 px de altura, JPEG 86; `LibraryStore.setCover` apaga o anterior |
| Testes com `MockClient` dos casos (placeholder, 404 → próxima, primeira válida, provedor tardio, bytes manuais) e capturas da folha | **Aceita** — 13 + 5 + 2 testes; capturas lidas. Os testes acharam um bug: a busca de capa notificava a interface depois de o fluxo ser descartado |

**Revisão final (com o APK já em build):**

| Orientação do Advisor | Decisão / resultado |
|---|---|
| Conferir se o `LibraryStore` do `main.dart` recebe o `CoverStore` (senão trocar a capa no detalhe/edição lança erro) | **Verificado: recebe** (`LibraryStore(db, covers: covers)`) |
| Teste de widget do caminho "livro já cadastrado → tocar na capa → escolher" com a montagem do `main.dart` | **Aceita** — feito; o rótulo de acessibilidade da capa se misturava ao título desenhado no marcador e foi isolado |
| Com bloqueio por senha, voltar da câmera/galeria depois de 15 s bloqueava o app por cima da escolha | **Aceita** — `LockGate.whileExternal` em volta do `pickImage`. Morte do processo durante a câmera (`retrieveLostData`) ficou como limitação |
| Tentar a API do Google (permitida aqui) para ver o `imageLinks` real | **Feito: 429** (cota diária do endereço compartilhado). Registrado nas limitações |
| Refazer o build depois dessas mudanças e conferir horário, versão, assinatura e as 9 bibliotecas nativas | **Aceita** |

---

## v1.7.0 — Temas, aparência e busca pelo nome (sem Advisor)

**Etapa:** o usuário pediu "use todas as skills que puder para melhorar o design do app e adicione uma variedade de temas" e, no meio do trabalho, uma forma de **buscar livros sem digitar código**, também na escolha dos livros da meta.
**Advisor:** **desligado pelo usuário** (`/advisor off`) antes desta etapa. Nenhuma consulta foi feita ou simulada; as decisões abaixo vieram das skills de design usadas e do próprio código.

| Fonte | Orientação | Decisão / resultado |
|---|---|---|
| skill *frontend-design* | Plano de tokens antes do código; evitar clichês (rótulos em caixa alta, pontos medianos em metadados, mono para dados); gastar a ousadia num elemento só | **Aceita** — tokens por tema (`AppPalette` com `note`, `onPrimary`, `sunken`, `hairline`); títulos em Literata (serifa feita para leitura de livros); o elemento marcante é a **encadernação gerada** para livros sem capa |
| skill *frontend-design* | Qualidade mínima: contraste e modo escuro | **Aceita** — contraste de cada tema conferido por script; cores fixas (preto 54/87 %) trocadas pelas do tema nas telas que quebravam no escuro |
| skill *dataviz* | Cor categórica fixa por entidade (nunca por ordem), com variante escura validada; texto nas cores de texto; 2 px entre segmentos; rótulos seletivos | **Aceita** — 8 cores fixas por idioma (`kLanguageSlots`), idioma desconhecido em cinza; barras rotulam só o máximo; números em vírgula decimal |
| Decisão própria | Busca pelo nome: Google Books + Open Library em paralelo, resultado com ISBN passa pela folha de cadastro normal (a mesma do leitor), sem ISBN tem confirmação própria | **Implementada** — e o "seed" da busca completa o que a consulta por ISBN não trouxer (`BookMetadata.filledFrom`) |
| Decisão própria | Na meta, a busca fica ao lado de "Escolher da biblioteca" e "Ler ISBN", aparece como atalho quando a busca local não acha e é a ação principal com a biblioteca vazia | **Implementada** — testada com a biblioteca vazia |


---

## v1.8.0 — "Leve o app o mais longe possível" (sem Advisor)

**Etapa:** o usuário pediu, com liberdade de escopo: "Improve this app. Take it as far as it can possibly go."
**Advisor:** continua **desligado pelo usuário** (`/advisor off`). Nenhuma consulta foi feita ou simulada. Tudo abaixo é decisão própria, tomada com o código, com medições ou com o que se viu no emulador.

### Leitor e cadastro
| Decisão | Por quê |
|---|---|
| Depois de lido, um livro só conta de novo quando **sai do quadro**; o tempo sem vê-lo se adapta ao ritmo do aparelho (de 2,5 s a 10 s) | Num emulador que entrega 1–2 quadros por segundo, a espera fixa reabria o mesmo livro. Conferido ao vivo |
| Um leitor novo espera a câmera do anterior fechar (20 tentativas de 150 ms) | A troca rápida de tela dava "controlador já iniciado" e câmera preta |
| ISBN **impresso** lido por reconhecimento de texto (ML Kit embutido, sem internet) como saída para código rasgado ou ausente; o leitor principal continua só EAN-13 | A foto passa pela mesma validação do dígito verificador; nenhum número entra sem conferir |
| Leitura em série de uma prateleira: lê livro atrás de livro e **confere tudo no fim**, com rascunho salvo | Confirmar um a um torna impossível cadastrar 200 livros |
| Os livros de uma prateleira guardada de uma vez ficam com a mesma data de cadastro | Cada um com o seu segundo, a ordem "mais recentes" espalhava a prateleira em grupos meio alfabéticos |
| Sete fontes, na ordem do **grupo do ISBN** (Brasil, Alemanha, França, inglês) | Nenhuma fonte sozinha cobre livros brasileiros, franceses e alemães. Eram oito: o Mercado Editorial saiu do ar (HTTP 410 em 23/12/2026) e foi removido |
| Sem chave, a API do Google Books é **pulada** (a cota anônima é zero, visto na resposta de erro em 2026-12-23) e o catálogo antigo do Google entra no lugar; com chave, ela é conferida antes de salvar e, se for recusada, sai de uso sozinha | Insistir numa cota zero só atrasa a leitura |
| Página "Fontes de dados" testa cada catálogo ao abrir, com um livro conhecido de cada um | "Não achei o livro" e "a fonte caiu" são problemas diferentes, e a pessoa precisa distinguir |
| Completar uma ficha que já existe: o vazio vem marcado, o diferente **nunca** é trocado sem a pessoa marcar, e dá para desfazer | A ficha pode ter sido corrigida à mão |
| Os nomes que já estão na biblioteca só mudam de autor para tradução **depois de a pessoa conferir**, livro a livro, com desfazer | A regra acerta quase sempre, e "quase" não basta para mexer sozinha no que já está guardado |
| Editar um livro sem idioma não preenche o idioma padrão | Quem não viu o campo não o escolheu, e o erro iria para as estatísticas por idioma |

### Dados dos livros, conferidos com a internet de verdade
| Decisão | Por quê |
|---|---|
| Uma ferramenta (`packages/book_lookup/tool/live_check.dart`) consulta cada fonte com os parsers do app | Até aqui as respostas eram gravadas a partir da documentação. Ao vivo apareceram erros que os testes não mostravam |
| Se uma fonte liga o código a **outro livro** (o Google dizia "Das Glasperlenspiel" para o ISBN de "Der Steppenwolf"), ela não empresta nenhum dado. Vence a maioria e, no empate, a prioridade | Misturar capa e páginas de dois livros é pior que ficar sem elas |
| Cada campo pode ser marcado como de segunda mão, e qualquer outra fonte vence nele | A BrasilAPI trouxe da Open Library um autor errado que ganhava do certo |
| Para livros brasileiros, o registro nacional vem primeiro na fusão | É quem emite o ISBN |
| Na BnF, o app procura pelo ISBN de 13 **e** pelo de 10 dígitos | Registros antigos só têm o de 10 |
| Quem traduziu sai da lista de autores quando o primeiro nome é publicado no exterior e a outra pessoa não assina nenhuma edição de fora com ele | O Google e o registro brasileiro dão uma lista só. Medido em 25 duplas reais; na dúvida, a lista fica como veio |
| Na busca pelo nome, uma segunda consulta leva uma palavra comum do idioma de quem lê ("uma", "the", "les") | O feed do Google ignora o filtro de idioma. "1984 orwell" foi de nenhuma edição em português entre as primeiras 60 para quatro no topo |
| Da Open Library, mostra-se a edição no idioma de quem lê, e não a obra com o título original | "Animal Farm" aparece como "O Triunfo dos Porcos" |
| O que já apareceu na lista de resultados não muda de lugar quando outra fonte responde | Tocar no livro errado porque a lista andou é um erro do app |

### Leitura e metas
| Decisão | Por quê |
|---|---|
| Início desconhecido fica guardado como "terminou em…", sem duração inventada (`startKnown`) | "Já li em 2019" não pode virar uma leitura de um dia nas médias |
| O plano do ano conta só os **dias de leitura escolhidos**, guarda a linha original para dizer quanto falta ou sobra e recalcula os prazos a partir de hoje | Prazo vencido no papel não ajuda; a linha original mostra a verdade |
| "Fechar o ano com N livros" passa o resto para a lista do ano seguinte, com desfazer | Fechar o ano com honestidade é melhor que uma meta impossível |
| Sugestões saem só da própria biblioteca, cada uma com o motivo, um autor por vez | Não inventar gosto nem depender de servidor |
| Medalhas são calculadas do histórico, não gravadas | Corrigir um registro corrige a medalha |
| No calendário, a trilha de um livro termina no último dia registrado | Não prolongar uma leitura parada |
| A semana começa na segunda, no calendário e em todos os seletores de data | É assim no calendário do Bookmory que veio como referência. Os seletores do Flutter começavam no domingo, e o mesmo app tinha duas ordens |
| Na cerimônia do ano seguinte, os livros vêm antes do número: a quantidade sai da escolha, com a conta de páginas por dia ao lado | "Só escolher a quantidade" foi a crítica de quem usa |
| Pausar, retomar e terminar também na notificação e no widget; a hora gravada é a do **toque**, não a de quando o app acorda | O Android pode levar minutos para abrir o app em segundo plano |
| Lembrete diário com alarme exato quando o Android permite, e a opção de não avisar nos dias em que já houve leitura | O agendamento comum atrasava, e aviso repetido vira ruído |
| Hora sempre em 24 h, inclusive no relógio de escolher | É como se diz a hora em português |

### Notas
| Decisão | Por quê |
|---|---|
| Revisão espaçada em 1, 3, 7, 16, 35, 80 e 180 dias; 5 notas novas por dia; 20 por sessão; esquecer volta amanhã | Intervalos crescentes comuns em revisão espaçada, com limite para não virar obrigação |
| Pergunta e resposta na mesma nota | Uma nota só, um lugar só para editar |
| Texto pela câmera: palavras coladas **não** são separadas por espaço medido | Medido na página de teste: o espaço entre palavras justificadas varia demais e a regra estragava mais do que consertava. Em troca, corretor ortográfico no idioma do livro |
| Corretor com ligação própria ao Android, uma sessão por idioma, que confere também o texto vindo da foto | O do Flutter abre uma sessão só, no idioma das configurações: num celular em português, um trecho em francês ficava sem correção ou inteiro sublinhado. E só conferia o que era digitado, justo o contrário do que o texto de uma foto pede |
| Se mais da metade das palavras parece errada, o corretor tenta o outro idioma provável (o do livro ou o do app); se nenhum serve, não marca nada | Visto no emulador: a tradução para o português de um trecho de livro alemão ficava quase toda sublinhada |
| Sugestões do corretor na barra de copiar e colar, ao lado da palavra; sem sugestão, nada aparece | Visto no emulador: a caixa padrão do Flutter cobria a palavra que se quer corrigir, e o "Excluir" dela não fazia nada quando o teclado não estava naquela palavra |
| O rascunho de uma nota se guarda dois segundos depois da última letra, além de quando o app sai da frente | Um celular que apaga não avisa o app. Apagar o texto todo e sair descarta o rascunho |
| Avisos de revisão só 7 dias à frente; com o bloqueio ligado, nem eles nem o lembrete diário mostram título de livro | O aviso aparece na tela bloqueada |

### Organização
| Decisão | Por quê |
|---|---|
| Etiqueta da prateleira: QR com **o próprio código visível** (`LF-B2-07`), gerador de PDF próprio e impressão do Android | O QR continua legível por qualquer app, e a etiqueta vale mesmo sem ele. O pacote `pdf` não resolve com as dependências atuais |
| QR só é lido onde uma prateleira é esperada | O leitor de livros continua só EAN-13 |
| Volumes que faltam numa série só aparecem quando **todos** os que existem têm número | Sem numeração completa, seria adivinhação |
| Renomear uma tag para o nome de outra junta as duas; nomes quase iguais ("ficção", "ficcao") reaproveitam a existente | Evita tags gêmeas |
| Em "por autor", uma série fica junta no lugar do nome dela | A regra antiga se contradizia (série por volume, resto por título) e a ordem mudava entre aberturas |

### Segurança dos dados
| Decisão | Por quê |
|---|---|
| Uma cópia automática por dia em que algo mudou, três guardadas; também em Downloads/Biblioteca (sozinha do Android 10 em diante; antes dele, depois da permissão); cópia de segurança antes de restaurar | A pasta do app some na desinstalação; Downloads não |
| Permissão de armazenamento só no Android 9 ou anterior, e só na hora de guardar em Downloads ou na galeria | Sem ela, o botão não fazia nada nesses aparelhos |
| Edições repetidas dentro do arquivo importado entram como um livro só, com as leituras das duas | A mesma obra marcada duas vezes no Bookmory dobrava os números |
| Um pedido antigo de abertura (atalho, widget) não reabre a tela quando o Android recria o app | Voltar ao app abria o leitor sem ninguém pedir |
| Importação reconhece o arquivo **pelo conteúdo** (Bookmory, Goodreads, CSV, cópia da Biblioteca), mostra o que vai entrar e dá para desfazer | O nome do arquivo não diz nada |
| A planilha exportada fala português, usa ponto e vírgula e vírgula decimal, e o ISBN entra como texto | É assim que o Excel em português abre sem estragar: com vírgulas vinha tudo numa coluna, e o ISBN virava 9,78E+12 |
| Exportar também guarda direto em Downloads | No emulador, nenhum app aceitava o arquivo, e a folha de compartilhar era um beco sem saída |
| A pessoa escolhe quando a senha é pedida de novo: na hora, ou depois de 15 segundos, 1 ou 5 minutos; a tela trava antes de voltar a aparecer | Havia uma folga fixa de 15 segundos que a configuração não contava |
| Depois de 5 senhas erradas, 30 segundos de espera, só na memória | Atrasa tentativas sem poder trancar a pessoa para sempre fora dos próprios dados |

### Leitura da tela
| Decisão | Por quê |
|---|---|
| Cada paleta tem uma versão de texto da sua cor, calculada para dar 4,5:1 na superfície mais difícil; barras e traços continuam na cor original | Medido: no tema padrão, o cinza direto no fundo bege dava 3,3:1 e o petróleo, 2,9:1. O matiz fica, e só muda o tom onde precisa |
| A cor tirada da capa escurece até o texto branco se ler | Uma capa amarela dava um cabeçalho em que o nome do autor sumia |
| No "Preto total", o cabeçalho é quase preto | Uma faixa azul acesa desmentia o nome |
| Nos chips, a quantidade vem em tom mais leve que o nome e é dita por extenso | "Sala 23" parecia uma sala de número 23 |
| O contorno que o Android desenha em volta do que está em foco fica desligado | Com um teclado físico, o foco é o app inteiro, e ele ganhava uma moldura verde |
| As estrelas aceitam arrastar o dedo, só gravam ao soltar e são um controle de ajustar para o leitor de tela | Antes, tocar nelas para rolar a página mudava a nota, e quem usa o TalkBack não conseguia avaliar |

### Conferência
| Decisão | Por quê |
|---|---|
| As imagens de referência antigas (`test/goldens/`) saíram; entrou um passeio que abre **todas** as telas (`tour_test`) e outro com letra grande (`large_text_test`) | As 49 imagens envelheciam a cada mudança e só cobriam parte das telas; o passeio falha quando uma tela quebra ou transborda |
| O mesmo passeio confere se tudo o que se toca tem nome, se o que se diz botão pode ser acionado pelo leitor de tela e se nenhum nome tem sobras de campo vazio; as paletas têm teste de contraste (`theme_test`) | Um botão mudo ou um texto apagado não quebra nada, então ninguém percebe. A barra de baixo inteira dizia o nome das guias e não abria nenhuma |

## v1.9.0 — Retrospectiva, origens e temas (sem Advisor)

| Decisão | Por quê |
|---|---|
| País de origem e ano em que a obra foi escrita são preenchidos à mão, numa parte opcional do cadastro; a busca automática continua igual | Pedido expresso. As fontes dão o ano da edição, não o da obra, e mais consultas deixariam o cadastro lento |
| O app sugere a origem só quando outro livro da mesma autoria já a tem | É um dado da própria pessoa, não um palpite |
| Mapa próprio, desenhado a partir do Natural Earth 1:50m (domínio público), pelo pacote `world-atlas` (licença ISC), gerado por `tools/build_world_map.py` | Funciona sem internet e aceita toque. País pequeno demais para o dedo vira um ponto |
| Bandeiras embutidas no app (pacote `flag-icons`, licença MIT), e não o emoji do celular | Visto no emulador: em Android 9 o emoji de bandeira saía em branco |
| Uma cor só no mapa, mais forte onde há mais livros | A quantidade é uma grandeza: cores diferentes sugeririam categorias |
| Depois de salvar, a folha para de esperar a rede: mostra que terminou e oferece o próximo passo | O giro sem fim era a folha esperando uma capa que podia nunca chegar |
| O passeio de testes simula os três botões do Android e falha se algo que se toca ficar embaixo deles | O defeito aparecia em telas soltas; conferir todas a cada mudança impede que volte |
| "Sem ordem" é uma opção da lista da meta, ao lado de "Em ordem"; sem ordem, o app não dá prazo por livro, só o ritmo do ano | Um prazo por livro pressupõe uma fila |
| A retrospectiva é um livro que se folheia: passa sozinha, pausa ao segurar, anda com toque ou arrasto; com "reduzir movimento" ou leitor de tela, espera o toque | Inspirada no hábito das retrospectivas de fim de ano, com desenho próprio (papel marmorizado, lombadas, marca-texto). Nenhum texto, marca ou desenho de outro app |
| Cada quadro só existe se há dado para ele; o "jeito do ano" só aparece com cinco livros e diz o fato em que se baseia | Não inventar traço de personalidade a partir de dois livros |
| Cada tema tem um desenho de tecido, sempre mais escuro que a cor (mais claro só nos cabeçalhos quase pretos) | Os temas só trocavam de cor. Escurecer nunca tira contraste do texto branco, e `theme_test` confere |
| Quatro temas novos (Azulejo, Cordel, Constelações, Vitral), nenhum removido | Tirar um tema mudaria o app de quem o usa |
| O convite da retrospectiva aparece no Início de dezembro ao fim de janeiro | É quando se olha para o ano. No resto do tempo, os volumes de cada ano ficam no fim da página |

## v1.10.0 — Favoritos do ano e nome (sem Advisor)

| Decisão | Por quê |
|---|---|
| Os cinco favoritos de cada ano são escolhidos e ordenados por quem leu; o primeiro é o livro do ano | Pedido expresso: notas empatam, e só a pessoa sabe desempatar |
| Sem escolha, continuam valendo as maiores notas | A retrospectiva não perde o quadro de quem não escolheu |
| A escolha não exige nota, e fica em `app_settings` (`favorites_<ano>`) | Vai junto na cópia de segurança, sem mudar o banco |
| O nome é pedido uma vez, na primeira abertura, e dá para não dizer | O app vai ser usado por mais gente. Quem já tinha o app responde uma vez, se ainda não tinha posto o nome |

## v1.11.0 — Biblio: identidade, dados e retrospectiva (sem Advisor)

### Identidade
| Decisão | Por quê |
|---|---|
| O logotipo recebido fica intacto em `marca/biblio-icone.svg`, e ícone, abertura, barra de status e assinatura saem dos pontos dele | É o desenho definitivo: nada é redesenhado à mão |
| Nas imagens, só o traço e o nome, pequenos e na tinta da própria imagem; no trecho, só o traço, ao lado do crédito do livro | Assinatura, não marca-d'água |
| A guia "Biblioteca", o pacote `br.app.biblioteca` e as pastas `Downloads/Biblioteca` e `Pictures/Biblioteca` continuam | A guia nomeia o acervo. Trocar o pacote faria do app outro app, sem os dados; trocar a pasta deixaria as cópias antigas para trás |
| O tema Biblio (e o par noturno) passa a ser o padrão; quem já tinha escolhido um tema fica com ele | Pedido expresso. Só cores e o tecido mudam |

### Dados e números
| Decisão | Por quê |
|---|---|
| O continente vem de uma tabela interna (divisão da ONU, Américas juntas) e nunca é gravado | Um dado derivado não pode discordar do país, e o banco não muda |
| As médias por país, continente, época, idioma e autor ficam numa página própria, aberta pelo cartão "Notas" | O painel não cresce para quem não quer olhar |
| Toda média diz quantos livros a sustentam, e grupos com menos de três avaliados vêm à parte | Uma nota 5 solitária pareceria o melhor país do mundo |
| "Pretendo reler" e "Nunca mais" são etiquetas comuns, com dois botões na ficha do livro lido e na folha de término | O app não tinha esses registros. As etiquetas já entram na busca, nos filtros, na planilha e na cópia; quem as criou à mão (tag ou coleção) vê os mesmos livros |
| Não há porcentagem de "chance de reler" nem correlação calculada | Com poucas marcas seria número inventado; as duas médias lado a lado dizem o que dá para dizer |

### Retrospectiva
| Decisão | Por quê |
|---|---|
| A de cada ano abre em 1º de dezembro dele e não fecha mais; antes disso ela não aparece em lugar nenhum | Pedido expresso. As estatísticas não dependem dela |
| "Favoritos do ano" continua disponível o ano todo | É uma escolha de quem lê, não a retrospectiva |
| O jeito do ano é um emblema só, o da façanha mais difícil numa régua comum de 0 a 100 (`domain/year_style.dart`) | Quatro idiomas (88) valem mais que doze países (64): país se atravessa em tradução, idioma não |
| Quantidade de livros não dá emblema | Já aparece no resto da retrospectiva, e premiaria só o volume |

### PDF
| Decisão | Por quê |
|---|---|
| Gerador próprio (`core/pdf_book.dart`), com a Literata embutida, e não o pacote `pdf` | A versão que aceita o Dart do projeto exige um `archive` mais antigo que o das cópias de segurança |
| Título em escrita que a Literata não tem vai como imagem, desenhada pela fonte do aparelho | Melhor um título japonês nítido, ainda que não pesquisável, do que quadradinhos |
| O PDF da meta fica na página do plano; catálogo e relatório do ano, em Exportar | Cada um onde já se procura |

## v1.11.1 — revisão de lógica (sem Advisor)

Cada defeito virou um caso em `test/logic_review_test.dart` ou no teste da tela, e os de regra foram rodados também no código da 1.11.0.

| Decisão | Por quê |
|---|---|
| O plano de um ano olha a leitura daquele ano, e não a mais recente do livro | Reler em 2026 desfazia a meta cumprida de 2025, e ler em 2026 contava em 2025 |
| Livro lido no ano, antes de a meta ser criada, entra como lido e não soma páginas ao plano | Já está lido, mas não é avanço nem atraso de um plano que ainda não existia |
| Livro abandonado antes do plano e escolhido de novo está por ler | Escolher é querer tentar outra vez |
| Quem só sabe o ano não conta em mês nenhum, nem no dia 31 de dezembro | O último dia do ano só serve para ordenar; aparecia como leitura de dezembro |
| Dia em que um livro terminou é dia de leitura em todas as telas | O início já contava; o mapa do ano e a retrospectiva, não |
| Se o término vem antes do início anotado, vale o término | É a data que a pessoa acabou de informar; no mesmo dia só a hora estava errada |
| Sessão anotada depois, num dia anterior ao término, fica na leitura já encerrada | Abria uma leitura nova, e o livro lido voltava para "Lendo" |
| Com o ano correndo, a cerimônia e o editor da lista falam do que falta, de hoje em diante | Diziam o ritmo de um ano inteiro, e o plano pedia outro número no dia seguinte |
| Os emblemas de um ano que passou julgam o que estava lido no fim dele | Reler hoje tirava a "saga" de 2023 |

## v1.12.0 — Origens de volta, diário e ajuda de IA (sem Advisor)

### Origens
| Decisão | Por quê |
|---|---|
| A relação dos livros sem país ou ano fica na própria guia, abaixo das contas, e vale para a biblioteca inteira | Ela dependia de um cartão que só olhava os lidos do período: completos os do ano, o caminho sumia |
| O livro preenchido continua na lista, com o visto, até a próxima visita | Se saísse na hora, o próximo pularia para baixo do dedo |
| O país grava na hora; o ano, ao parar de digitar; o "próximo" do teclado vai ao ano do livro seguinte | São muitos livros seguidos, sem abrir ficha nem confirmar |
| Preencher o país de vários livros de uma vez só com autores de um país só | Quem tem livros de dois países precisa de alguém para decidir |

### Diário de leitura
| Decisão | Por quê |
|---|---|
| O diário é o histórico que o livro já tinha, com porcentagem e comentário, e não uma lista nova | Duas histórias do mesmo livro discordariam, e os registros antigos já aparecem nele |
| Página e porcentagem ficam como foram escritas; as contas usam a página correspondente quando se sabe o total | O registro é da pessoa, a conversão é do app |
| Só 100% termina o livro | 99% de um livro de 40 páginas arredondaria para a última |
| Apagar uma leitura guarda os comentários, sem contar em nenhuma estatística | "Jamais deverá apagar as anotações anteriores"; quem quiser apaga o comentário, um a um |
| Comentário começado e não salvo volta ao abrir a folha de novo, enquanto o app está aberto | Fechar sem querer não pode perder o texto |
| A cópia de segurança passou à versão 4 | Versões antigas do app recusam a cópia, em vez de perder o diário ao ler |

### Ajuda de uma IA
| Decisão | Por quê |
|---|---|
| Um arquivo de texto só, com o pedido e a lista em JSON | Todas as IAs aceitam anexar ou colar texto; dois arquivos confundem |
| A resposta é lida livro por livro | Texto em volta, vírgula sobrando ou fim cortado não perdem o resto |
| Número e título têm de combinar; só o título, com aviso; nenhum dos dois, fica de fora | Um ano no livro errado é pior que um ano em branco |
| O duvidoso vem primeiro e desmarcado; o que já estava preenchido não muda nem na gravação | A conferência é da pessoa, e o que ela escreveu vale mais |
| Até 80 livros por pedido | Respostas longas a IA corta ou resume |
| Discreto, abaixo do progresso da relação | É um atalho; o preenchimento à mão é o caminho principal |

### Folhas de progresso
| Decisão | Por quê |
|---|---|
| "Salvar progresso" e "Guardar sessão" ficam sempre à vista, também com o teclado aberto | Com o comentário e a escolha de medida, o botão desceria para trás do teclado: marcar a página ficaria mais demorado que antes |
| A despedida do livro e a festa da meta abrem sobre o navegador, e não sobre o cartão onde se tocou | Terminado pelo Início, o cartão some, e no aparelho elas não abriam |

## v1.13.0 — Classificações, exploração e estatísticas temáticas (sem Advisor)

### Dados
| Decisão | Por quê |
|---|---|
| Classificações e tags livres são a mesma tabela; ter categoria é o que faz de uma tag uma classificação | Um sistema só para livro, busca, metas e números, e as tags antigas continuam onde estavam |
| Seis dimensões aprovadas, com grupos dentro; Metaficção ficou só em Narrativa e estilo | Estava em dois lugares, e o nome é um só |
| As áreas Religião e Educação chamam-se Ciências da religião e Pedagogia | Os temas têm os mesmos nomes; duas "Religião" fariam escolher ao acaso |
| "Faz parte de": Soneto, Poesia lírica, Poesia. Marca-se a mais específica, e as mais amplas valem nas contas e nos filtros | Quem procura Poesia quer os sonetos, e marcar as três em cada livro seria trabalho repetido |
| Tag livre com o nome de uma classificação vira a classificação, com os livros dela | Sem isso haveria "poesia" e Poesia lado a lado |
| Desativar esconde e guarda a ligação com os livros; excluir tem desfazer; as originais podem ser repostas | Arrumar o vocabulário não pode custar o que já foi classificado |
| O país e o ano da ficha não mudam com a tradição nem com o movimento | São dados independentes; a contradição só aparece como aviso na conferência da IA |

### Uso
| Decisão | Por quê |
|---|---|
| Uma dimensão de cada vez, com busca no alto | São mais de cem nomes; todos juntos seriam uma parede |
| O que se marca vale ao sair da tela, com desfazer | Um botão a menos para esquecer |
| O país e os outros livros do autor viram sugestões de um toque, nunca gravadas sozinhas | Adianta o trabalho sem classificar por associação |
| A busca da Biblioteca não procura dentro das classificações; oferece a classificação à parte | "Morte" traria todos os livros sobre morte antes de A Morte de Ivan Ilitch |
| Explorar fica na Biblioteca, no Início e no Perfil, sem aba nova embaixo | A barra já tem as cinco coisas de todo dia |

### Números
| Decisão | Por quê |
|---|---|
| Guia Temas dentro de Números, com a escolha entre lidos no período e toda a biblioteca | A pergunta "o que leio" é diferente de "o que tenho" |
| O cruzamento é uma grade só, com linhas e colunas à escolha | Responde a dezenas de perguntas sem dezenas de gráficos |
| Pares pelo que passa do acaso, sem os que andam juntos por definição | Ficção com Romance não é descoberta |
| Médias só com três notas ou mais, sempre com quantas; na ordem, poucas notas pesam menos | Um livro com 5 não faz de um tema o preferido |
| Na retrospectiva entram temas e tags livres, e não gêneros nem áreas | "Romance" no ano inteiro não conta nada |

### Ajuda de uma IA
| Decisão | Por quê |
|---|---|
| Quarenta livros por pedido, com o vocabulário e o sentido das ambíguas | Cada resposta é longa, e Memória não é Memórias |
| Nome fora do vocabulário vira sugestão, que só existe se a pessoa criar | O vocabulário é dela |
| Ao reavaliar, a IA pode propor tirar, desmarcado; o que já estava não sai sozinho | O que a pessoa marcou vale mais |
| Movimento anterior ao seu tempo e tradição diferente do país vão para "Talvez", com o motivo | São os erros mais comuns de uma classificação apressada |

## v1.14.0 — Vocabulário maior, retrospectiva temática e Acervo (sem Advisor)

### Vocabulário
| Decisão | Por quê |
|---|---|
| De 166 para 365 classificações, no mesmo mecanismo e nas mesmas seis dimensões, agora repartidas em grupos | O mecanismo funciona; com mais nomes, o que faltava era achá-los |
| Quem já usa o app recebe só as novas; as excluídas não voltam, e as criadas à mão ficam | O vocabulário é da pessoa |
| Cópia da 1.13 restaurada na 1.14 também recebe as novas | Trocar de celular não pode deixar o vocabulário para trás |
| O país sugere a tradição mais específica (França: Literatura francesa) | "Europeia" diz pouco, e continua valendo nas contas |
| Literatura indígena, judaica e da diáspora africana não são comparadas com o país da ficha | São de povos, não de um país |

### Retrospectiva
| Decisão | Por quê |
|---|---|
| Sete quadros novos entre os antigos, que continuam; só o de temas dá lugar ao fio quando um tema se destaca | O que já agradava não se mexe, e dois quadros sobre temas seriam repetição |
| Cada quadro tem um mínimo de livros classificados, e some sem ele | Um ano com dois livros classificados não tem correntes nem perfil |
| Uma conversa: dois livros de autores diferentes, distantes no tempo e no espaço, com temas em comum | É o que só a biblioteca da pessoa pode dizer |
| Portas novas só com cinco leituras classificadas em anos anteriores | Sem um antes, tudo seria novidade |
| O perfil do ano é uma ficha de biblioteca, sem adjetivos | Descreve o que se leu; não julga quem leu |
| As tradições aparecem nas portas e na ficha, sem quadro próprio | O mapa dos países já conta essa parte |

### Acervo
| Decisão | Por quê |
|---|---|
| Acervo é o que se tem: "Já tenho" e "Comprei". Emprestados, alugados e desejados ficam fora, com a contagem à vista | Antes todo livro que não fosse desejado contava como da pessoa |
| Novo "Não tenho" em "Como chegou", e uma lista para marcar vários de uma vez, com desfazer | Livro de biblioteca, vendido ou dado foi lido, mas não está na estante |
| Um cartão só, com a escolha do lado por onde olhar; cada barra tem o total e a parte lida | Oito gráficos em sequência seriam uma parede |
| "Lidos em cada idioma" entrou nesse cartão | Era a mesma conta |
| Esperando por você: até três livros por ler, com duas coisas em comum com um de que a pessoa gostou, e o motivo escrito | Sugestão sem motivo é sorteio, e uma coisa só em comum é coincidência |

## v1.15.0 — Ter e ler, acervo digital, datas e Gostômetro (sem Advisor)

### Posse e situação de leitura
| Decisão | Por quê |
|---|---|
| O impresso continua em `acquisition` (tenho, comprei, emprestado, alugado, não tenho); o digital ganha campos próprios, com preço e data | Um livro pode estar nos dois formatos, e o preço de um não é o do outro |
| "Quero ler" deixa de dizer que a pessoa não tem o livro. Quem quer ler e não tem fica fora da biblioteca, da pilha e das contagens do acervo | São duas perguntas; juntas, uma apagava a resposta da outra |
| A fila para ler, o sorteio e as sugestões usam o que está com a pessoa e não foi começado, com os "quero ler" na frente | Marcar "quero ler" num livro da estante não pode tirá-lo da fila |
| "Quero ler" num livro já começado ou lido não faz nada; antes, apagava as leituras | Vontade não desfaz história. Para reler há "Pretendo reler" |
| Migração: desejado sem leitura nem lugar vira "quero ler" e "não tenho"; o digital que era "tenho" ou "comprei" vai para o acervo digital, com preço e data; com lugar na estante ou já emprestado a alguém, fica nos dois | É o que os dados antigos diziam, sem adivinhar mais nada |
| Os e-books antigos entram como "Outro digital", e uma lista marca vários como Kindle de uma vez | O app nunca soube se eram do Kindle |
| Cópias feitas antes desta versão passam pela mesma separação ao restaurar | Trocar de celular não pode trazer a mistura de volta |
| Sem o impresso, o lugar na estante fica livre; pôr num lugar é dizer que se tem | Um livro não ocupa a prateleira sem estar nela |
| No cadastro rápido, só Kindle; "Outro digital" fica na edição | É o que se usa todo dia; o resto não precisa ocupar a tela |

### Datas
| Decisão | Por quê |
|---|---|
| As mesmas cinco opções no cadastro, na ficha e em vários livros de uma vez | Uma pergunta só, com as mesmas palavras |
| Só o início informado: o livro é lido, sem ano. As páginas não vão para o mês do começo | Começar em março não diz que se leu em março |
| Lidos sem data de término passam a contar em "Todos os anos" e nos números por idioma | O app já prometia isso, e contava só as páginas |

### Gostômetro
| Decisão | Por quê |
|---|---|
| Um campo opcional nos registros que já existiam (página e sessão) | Um histórico só; o que foi marcado aparece junto do comentário e da página |
| Detestando, Não estou gostando, Neutro, Estou gostando, Estou adorando; tocar de novo tira | Cinco passos iguais em torno do neutro, e nenhuma obrigação |
| A curva passa por todos os pontos e não sobe nem desce além deles | Uma curva suave comum inventaria picos que ninguém registrou |
| As carinhas são desenhadas pelo app, não pela fonte de emojis do sistema | No Android 9 emulado, o app instalado não mostrava os emojis; desenhadas, são iguais em todo celular |
| O eixo é a parte do livro, em páginas ou em %, como a pessoa registra; no mesmo ponto vale a última indicação | Datas diriam quando se leu, não onde o livro mudou |
| Não entra na nota, nas médias nem na retrospectiva | É o caminho, não o veredito |

## v1.16.0 — Datas, releituras e segurança dos dados (sem Advisor)

### O defeito das datas
| Constatação | Correção |
|---|---|
| "Não sei quando comecei" era guardado como início igual ao término. Quem informava o começo no próprio dia do término (sobretudo em livros importados, com as duas datas à meia-noite) via o campo voltar vazio | Coluna própria, `start_known`. A data de início deixa de ter dois sentidos |
| Registrar uma leitura passada com outra em andamento descartava o início informado, para não trocar a ordem | A ordem não depende mais disso: a leitura aberta é sempre a de agora |
| O calendário aceitava um início posterior ao fim do ano escolhido em "só o ano", e o descartava ao salvar | O calendário não passa do término |

### Releituras
| Decisão | Por quê |
|---|---|
| Cada leitura é um ciclo numerado, com datas, progresso, tempo e comentários próprios; a lista só aparece a partir da segunda | Com uma só, o cartão da ficha já diz tudo |
| "Ler de novo" pergunta de quando: hoje, outro dia, não lembro, ou já reli | É a hora em que se sabe a data |
| Começar uma releitura tira o livro de "Pretendo reler", e o aviso o diz. O desfazer devolve | A vontade se cumpriu; ao terminar, a pergunta volta |
| O diário se filtra por leitura, e cada registro diz de qual é | Sem isso, comentários de anos diferentes se misturam |
| Uma leitura aberta de cada vez | Duas abertas não teriam uma página atual |
| A numeração segue as datas; a leitura sem data nenhuma fica depois das que já havia quando foi registrada | É o que se sabe, sem inventar data |

### Dados
| Decisão | Por quê |
|---|---|
| O desfazer tira só o que a ação fez | Antes trazia o livro inteiro de volta, e levava junto a nota escrita nesse meio-tempo |
| Dados e capas da internet conferem a ficha de novo antes de entrar; a edição grava só o que mudou no formulário | O que a pessoa digita vale mais do que o que estava a caminho |
| Migração numa transação, com o número da versão dentro, e uma cópia do arquivo antes | O app fechado no meio deixava um banco que não abria mais |
| Banco que não abre: tela com saída, e o arquivo com defeito guardado | Antes, o app parava na abertura; desinstalar apagaria tudo |
| Restaurar aceita registro solto e ISBN repetido (o segundo livro entra sem o código) e confere a contagem no fim | Uma linha ruim não pode impedir o resto de voltar, nem sumir calada |
| Apagar uma leitura com registros, ou várias de uma vez, pergunta antes | O desfazer dura poucos segundos |

### Aparência
| Decisão | Por quê |
|---|---|
| Carinhas do Gostômetro: um rosto só, tinta cor de ameixa, e a cor que esquenta do lilás ao coral | Família com a cara do Biblio; a boca e as sobrancelhas dizem o mesmo a quem não distingue as cores |
| Desenhadas já no tamanho final | Ampliadas, as bocas saíam quebradas em retas em alguns celulares |

## v1.17.0 — Lembranças, anos à mão, estrelas e revisão da lógica (sem Advisor)

### Pedidos
| Decisão | Por quê |
|---|---|
| Lembrança é mais um tipo de nota, ao lado de trecho, ideia, pergunta e resumo | Já tem busca, curtir, revisão e exportação; não precisa de tela própria |
| Na revisão, a lembrança vem inteira, sem pergunta antes | Não é coisa que se cobre de memória |
| Os anos ficam numa segunda faixa, na segunda cor do tema, com a contagem de livros; dá para marcar mais de um | Foi o lugar pedido, e a cor diz que é outra pergunta |
| A faixa da situação fica mesmo quando só resta uma opção | Sumindo, faria os anos subirem debaixo do dedo |
| Em ordem de leitura, o ano na lista passa a ser um fio com o nome pequeno | O título grande repetia o que a faixa já diz |
| Uma estrela desenhada pelo app, a mesma em todas as telas | Antes havia três desenhos de ícone diferentes |
| A estrela sob o dedo cresce; ao soltar, elas saltam em onda, e as cinco soltam faíscas. Com as animações do Android desligadas, nada se mexe | Responde ao gesto e acaba sozinha, sem gastar bateria |

### Erros de lógica corrigidos
| O que acontecia | Como ficou |
|---|---|
| Reler um volume tirava a série de "completa" e apagava a medalha | O que se leu até o fim continua lido durante a releitura; vale para séries, índices, coleções e classificações |
| Livro abandonado ou em andamento aparecia sob um ano de leitura, e a ficha curta dizia "Lido em" | Nos anos, só leituras terminadas; o resto vem em grupos próprios |
| Livro relido aparecia no ano da última leitura, mesmo ao filtrar por outro | Fica no ano escolhido |
| De quem só sabia o ano, contavam-se dias até 31 de dezembro: nos tempos de leitura, nas medalhas e no calendário | Do ano não se tira dia nenhum |
| Marcar vários como abandonados mudava também os já lidos, e trocava a data do término | A leitura terminada fica como está, e o aviso conta só os que mudaram |
| Na exportação em texto, toda nota própria saía como "reflexão" | Sai com o nome do seu tipo |

A nova regra dos grupos muda de propósito um teste antigo: em ordem de leitura, do mais recente ao mais antigo, o que está em andamento vem primeiro.

## v1.18.0 — Um ano por vez, favoritos e ranking (sem Advisor)

### Pedidos
| Decisão | Por quê |
|---|---|
| Escolher um ano solta o outro; tocar no mesmo mostra todos. Os demais filtros continuam a somar | Foi o pedido, e só o ano atrapalhava |
| Favoritos é uma coleção de verdade, com uma marca própria, e não um campo à parte no livro | Entra sozinha nos filtros, na página inicial e nas cópias, e pode mudar de nome sem deixar de ser a do coração |
| Uma coleção que já se chame Favoritos (ou Meus favoritos) passa a ser a do coração | Quem já a tinha feito à mão não fica com duas |
| Os cinco favoritos do ano continuam à parte | São outra escolha: a de um ano, para a retrospectiva |
| O ranking é um modo de ver qualquer coleção; a ordem fica guardada também fora dele | Desligar não pode apagar o trabalho de ordenar |
| "Por estrelas" é um botão, com desfazer, e nunca acontece sozinho | A ordem é de quem a deu |
| Além de arrastar, dá para tocar no número e escolher o lugar | Arrastar do 40º ao 2º é penoso, e nem todo mundo consegue |

### Importar e exportar
| O que se viu | Como ficou |
|---|---|
| A cópia de segurança não tinha onde levar a marca dos favoritos, o ranking e a ordem | Formato 8. As cópias antigas continuam a abrir: os livros ficam na ordem em que entraram, e a coleção Favoritos é reconhecida |
| Uma ligação solta (livro ou coleção que não existe) numa cópia impedia a restauração inteira | A ligação é deixada de lado e o resto entra |
| A planilha não dizia favorito nem lugar no ranking | Duas colunas novas no fim; as planilhas antigas continuam a ser lidas |
| Tag com vírgula no nome voltava da planilha como duas | Na planilha do Biblio, só o ponto e vírgula separa |
| Importar uma lista antiga podia mexer na ordem de um ranking daqui | O ranking do arquivo só vale numa coleção que chega com ele; numa que já existia, os livros novos vão para o fim |
| Salvar tags e coleções de um livro tirava-o e punha-o de volta em cada coleção | Só muda o que mudou, e o lugar de cada um fica |

A tela de anos muda de propósito um teste da 1.17: dois anos já não ficam marcados juntos.

## v1.19.0 — Metas à mão, Início em ordem e histórico do Skoob (sem Advisor)

### Biblioteca e Início
| Decisão | Motivo |
|---|---|
| As situações ficam sempre à vista; tocar numa que não é "Lido" solta o ano, e tocar num ano solta a situação que não é "Lido" | As duas faixas respondem a perguntas diferentes, e nenhuma deve sumir com a outra |
| "Metas" abre na meta do ano; se não há uma, no ano mais próximo que tenha | Abrir numa tela vazia seria um passo a mais |
| No ano corrente, o gráfico das páginas fica no "Plano completo"; nos anteriores, ele aparece e a previsão sai | Foi o que as imagens marcadas mostraram |
| Com "Lido" e um ano marcados, quem decide é o ano: o livro terminado nele e já em releitura continua na lista | A faixa dizia 22 e a lista mostrava 21. Achado no emulador |
| Os anos usam a cor principal do tema | Valem para os 21 temas sem uma cor à parte |
| A ordem do Início é uma lista de nomes; um quadro que surgir numa versão nova entra no lugar padrão | A ordem de quem a escolheu não se perde numa atualização |

### Histórico do Skoob
| Decisão | Motivo |
|---|---|
| O documento supunha sete toques na versão para as opções de desenvolvedor. O app não tinha isso, só cinco toques no título do Início para o diagnóstico. Foi feito como descrito | Aproveitar o que não existe não era possível; os cinco toques ficam como estavam |
| A contagem dos sete toques aparece no lugar do texto da versão | Um aviso no pé da tela poderia cobrir o que se está tocando |
| Uma tabela própria, que nenhum cálculo lê | Isolamento por construção, em vez de uma exceção em cada conta |
| Um arquivo cortado é recusado por inteiro; um livro com registros a menos começa desligado | Uma importação parcial não pode parecer completa |
| Só associa sozinho com título e autor iguais e um único candidato | Na dúvida, quem sabe é a pessoa |
| Registro parecido não é descartado nem somado: aparecem os dois | Capturas sobrepostas são comuns, e apagar um comentário seria pior do que perguntar |
| A identidade do arquivo é a do conteúdo, não a do texto | O mesmo histórico chega como anexo ou colado da conversa |
| O registro só com mês ou ano fica depois do vizinho que tinha no arquivo | A ordem não é inventada nem perdida |
| A seção do livro aparece mesmo com as opções desligadas | O que esconde é a ferramenta, não a memória da pessoa |

## v1.20.0 — Guias em ordem e metas mais simples (sem Advisor)

| Decisão | Motivo |
|---|---|
| "Não iniciado" saiu. Sem leitura, o livro está em "Quero ler" (marcado, ou escolhido para uma meta) ou em "Na estante" (sem marca nenhuma) | As duas situações antigas diziam quase a mesma coisa |
| Estar na lista de uma meta conta como "Quero ler", mas nada é gravado no livro | Quem escolheu um livro para o ano já disse que quer lê-lo; e tirá-lo da lista desfaz isso sozinho |
| A atualização não marca sozinha os outros livros sem marca; em "Na estante" há um botão que passa todos, com desfazer | Só a pessoa sabe quais ela quer ler |
| O livro que não se tem, sem marca e fora de meta, não aparece em nenhuma guia de situação (na planilha e no catálogo, "Sem marca") | "Na estante" seria falso |
| Na planilha, "Na estante" substitui "Não iniciado"; as planilhas antigas continuam a ser lidas | Nada do que já foi exportado se perde |
| A previsão abre no que a meta pede hoje, e não no ritmo recente; "Seu ritmo" fica como opção | Com pouca leitura recente, ela abria em 1 página por dia e numa data décadas à frente |
| Quando a lista levaria mais de um ano além do prazo, diz-se em quantos anos, e não o dia | Uma data tão longe não informa nada |
| Na Biblioteca, as metas só mostram: ritmo ideal, gráfico e livros | O plano completo está a um toque |
| O "+" some ao descer uma lista e na guia Metas; volta ao subir | Ele cobria o fim do gráfico e dos cartões |
| Relógio e bateria sempre claros, e a faixa dos botões do Android na cor da tela | Os cabeçalhos são escuros em todos os temas, e o relógio ficava preto sobre roxo |

## v1.21.0 — Estantes em colunas, acervo com mapa e virada do ano (sem Advisor)

| Decisão | Motivo |
|---|---|
| Nas prateleiras, a letra é a coluna e o número é a fileira | É como se fala de uma estante, e B2 fica ao lado de A2, não embaixo |
| Se a fileira 1 fica em cima ou embaixo, vale o que cada estante já mostrava | A atualização não pode virar de cabeça para baixo a estante de ninguém |
| Prateleiras com outro nome ("Topo") ficam à parte, na ordem da pessoa | Nem toda estante é uma grade |
| Diminuir uma estante nunca apaga uma prateleira com livros | O lugar dos livros foi anotado à mão |
| Uma situação por vez nos chips da biblioteca e no filtro | Três abas acesas ao mesmo tempo não diziam o que se estava vendo |
| O Acervo abre em "Todos"; o livro que se tem no papel e no Kindle conta uma vez | A primeira pergunta é quantos livros há |
| "Fechar o ano com N livros" pergunta o que fazer com os que não cabem | Antes eles iam sozinhos para a lista do ano seguinte e subiam a meta dele |
| Acima de cinco horas por dia, e bem acima do que se lê, o ritmo ideal dá lugar aos dias que restam e a com quantos livros o ano fecha | "908 páginas por dia" não ajuda ninguém |
| A meta diária desligada continua desligada ao selar a meta do ano | Ela voltava sozinha |
| O último livro de dezembro, registrado em janeiro, ainda dá a festa da meta do ano dele; e a meta que sobe volta a ter festa | A comemoração olhava só o ano do relógio, e uma vez só |
| De volta ao app em outro dia, as telas se refazem | Aberto por trás desde 31 de dezembro, ele mostrava o ano velho |
| Páginas além da última do livro não contam | Corrigido o número de páginas para menos, o ano somava páginas que não existem |

## v1.22.0: rever com uma IA (sem Advisor)

| Decisão | Motivo |
|---|---|
| O pedido da revisão não diz à IA as tags, o país nem o ano de hoje | Vendo o que está marcado, ela tende a repetir o que pode estar errado |
| Um botão tira de uma vez tudo o que a IA deixou de fora, mas começa desligado | Tirar uma a uma num ano inteiro é trabalho demais; tirar sem pedir seria apagar o que a pessoa marcou |
| País e ano diferentes dos de hoje aparecem lado a lado, desmarcados | O que se preencheu à mão não se troca sozinho |
| Uma cópia de segurança por visita, antes da primeira troca | Num ano com várias partes, a que interessa é a de antes de tudo, e só três ficam guardadas |
| A revisão fica nas opções de desenvolvedor; completar o que falta continua para todos | Foi o pedido, e a troca em massa não é coisa do dia a dia |

## Biblio para iPhone (sem Advisor)

| Decisão | Motivo |
|---|---|
| Site instalável pelo Safari, e não app da App Store | A loja exige conta paga e um Mac; o pedido era uma opção gratuita |
| Uma receita que copia o código do Android e ajusta a cópia, em vez de mexer no app ou manter dois projetos | O Android não pode mudar, e as melhorias dele precisam chegar ao iPhone |
| A receita para quando um trecho esperado mudou, ou quando sobra uma biblioteca que o navegador não tem | O compilador da web aceita `dart:io` e só falha no uso: foi assim que o PDF quebrou no primeiro teste |
| O mesmo SQLite, em WebAssembly, e o mesmo formato de cópia | A biblioteca passa de um aparelho ao outro sem conversão |
| Leitor (ZXing) e texto da foto (Tesseract) vão junto do site | Funcionam sem internet e nenhuma foto sai do aparelho |
| "Fotografar" ao lado da câmera ao vivo | A câmera ao vivo num site instalado é a parte menos garantida do iPhone |
| Google Books e K10plus passam por um desvio no próprio endereço | Eles não respondem a pedidos feitos por outro site |
| Do iOS 26 em diante, sem manifesto nem barra de status transparente; antes dele, com manifesto | No 26 eles podem deslocar o toque; antes, sem eles o ícone abriria uma aba do Safari |
| Da 1.20.0 para a seguinte, a troca de versão é imediata, com recarga | Quem não consegue tocar em nada não tem como fechar e abrir para atualizar |
| O deslocamento do toque é medido com a pessoa, tocando num círculo, e descontado | Nenhum número da página o denuncia, e trocar o site não muda o que o iPhone guardou no ícone |
| Endereço novo no GitHub Pages, com o pacote pronto no repositório | Sem marca d'água, sem conta nem banco de dados. O que vai ao ar é o que foi conferido, e mexer no Android não publica nada |
| Acervo do Google pedido em JSON e entregue ao app em Atom | Em JSON ele responde a outros sites, e a busca deixa de depender do desvio da hospedagem |
| Dois dedos parados refazem o ajuste, em vez de um item nos ajustes | Com o toque fora do lugar, chegar a um item de menu é justamente o que não funciona |
| A 1.20.0-2 também é trocada na hora | Nela o toque ainda caía fora do lugar |

## v1.23.0: nota por leitura, Feed, estantes à mão e épocas (sem Advisor)

| Decisão | Motivo |
|---|---|
| A nota passa a ser de cada leitura, e a do livro é a última que alguém deu | Largar uma releitura apagava a nota de anos antes; e o que foi 5 num ano tem de continuar 5 nele |
| Na atualização, cada leitura terminada herda a nota que o livro mostrava | Nenhum número de ano muda sozinho; quem lembrar de outra a corrige |
| Mudar o nome de um autor é uma troca em todos os livros, com aviso quando o nome já existe | Juntar dois nomes é o que se quer quase sempre, mas não dá para separar depois sem desfazer |
| Só se pergunta em que exemplar se lê a quem tem os dois | Nos outros casos o app já sabe |
| A última carinha do Gostômetro só é pedida se a leitura já tinha alguma | Quem não usa não deve ganhar um passo a mais |
| Nota, resenha e imagem do fim do livro se podem pular | Terminar um livro continua sendo um toque |
| O Feed toma o lugar de Memorizar; as notas e a revisão ficam em Perfil, Notas | A guia era pouco usada, mas nada do que se guardou pode sumir |
| "Arrumar" sai, e "Pôr livros aqui" abre a mesma janela | Era o botão grande que as pessoas tocavam, e a leitura em sequência ficava escondida no outro |
| Mover exige segurar; um botão à parte dispensa a espera | Rolar a prateleira não pode tirar livro do lugar |
| V, H e HV são ajuste manual, depois da leitura em sequência, e os códigos só mudam na prateleira que tem livro deitado | A leitura em sequência não podia mudar, e quase todo livro está em pé |
| Ao arrumar por cor ou por nome, os deitados ficam onde estão | São apoio ou pilha: a posição deles é de propósito |
| A cor da lombada é guardada à parte da cor da capa | Corrigir a lombada não deve repintar a página do livro |
| Dezesseis épocas dentro das quatro idades da escola | Com quatro, quase todo mundo seria contemporâneo |
| Livro antigo pesa mais na conta da época (até três vezes), e a época precisa de dois livros | Todo mundo lê mais livros recentes; e um livro só não diz de onde alguém é |
| O ano de "nascimento" é o do livro do meio daquela época, e não uma média | É um ano que a pessoa leu de verdade, com nome e capa |
| Acontecimentos de datas discutidas levam "c." | Nem a Grande Muralha nem Gilgamesh têm um dia certo |
| Paisagens desenhadas em código | Nenhuma imagem de terceiros, nítidas em qualquer tamanho, e sem peso no app |

## v1.24.0: Acervo na barra, Feed no Início e próximos livros da meta (sem Advisor)

| Decisão | Motivo |
|---|---|
| "Próximos livros" traz só os que faltam da meta do ano, na ordem dela, também os que ainda não estão com a pessoa, no fim | Foi o que se pediu; e o livro escolhido para a meta continua sendo dela, mesmo por comprar |
| Lidos todos os da meta do ano, vêm os da meta do ano seguinte, se houver; só depois as estantes | Em dezembro, a meta que interessa já é a próxima |
| "Ver os N" abre exatamente aqueles livros, e "Sortear" começa neles | A lista maior por trás do botão contradizia o que se via |
| O Feed sempre abre recolhido, e aberto mostra doze acontecimentos por vez | O Início não pode ficar comprido por causa dele |
| Quem já tinha mudado a ordem do Início recebe o Feed logo abaixo do mês | É o lugar pedido, sem desfazer a arrumação de ninguém |
| Escrever uma nota, o calendário e as notas ficam no card do Feed; na guia Acervo, o botão é o de adicionar livro | Nada do que havia na guia antiga se perde |
| Na estante do Acervo, tocar numa situação filtra as lombadas; o livro lido que está sendo relido conta como lido | É a mesma conta da frase de cima ("Você já leu…") |
| O crescimento do acervo usa só a data de chegada que a pessoa registrou, e diz quantos livros entraram na conta | O dia do cadastro no app não é o dia em que o livro chegou |

## v1.25.0: Acervo por escrito, Feed numa página e onde cada leitura acontece (sem Advisor)

| Decisão | Motivo |
|---|---|
| A estante de lombadas sai da abertura do Acervo; lidos, lendo, pausados, abandonados e por ler viram números escritos, e tocar num deles abre a lista | Foi o que se pediu, e a lista que a estante filtrava continua a um toque |
| "Onde está…?" sai do Início e toma o lugar da estante, já com o caminho para as estantes; não aparece na aba Digital | Um card só em vez de dois com a mesma função |
| O Localizador procura só o que está em papel com a pessoa (seu, emprestado a ela ou por ela); achando só digitais, diz isso e abre a ficha | Livro no Kindle não tem lugar na estante, mas uma busca vazia pareceria erro |
| O Feed volta a ser uma página, aberta por um botão do tamanho de uma linha no Início | Aberto no lugar, alongava o Início |
| O app supõe onde se lê pelo exemplar que a pessoa tem, mostra "Lendo no impresso" na ficha, abaixo dos botões, e um toque corrige; nada se grava enquanto ela não disser | A maioria lê o que tem: perguntar a cada leitura daria trabalho por nada |
| Só há pergunta, com três botões, quando o livro está no papel e no digital | É o único caso em que não dá para supor |
| No diário, a mesma escolha fica no menu do começo e do fim da leitura | Foi a ideia de quem pediu, e serve para leituras antigas |
| A resposta é da leitura, e o acervo não muda | Ler o exemplar de alguém não é ter o livro; e uma releitura pode ser noutro lugar |
| O que se diz da leitura vale no resto: na tela o progresso começa em porcentagem, e o livro lido no digital não consta como fora da estante | Sem isso a informação ficaria isolada |
| "No Kindle" só quando o Kindle está no acervo; nos outros casos, "No digital" | O app não sabe em que aparelho foi |

## v1.25.1: as estantes de volta à vista no Acervo (sem Advisor)

| Decisão | Motivo |
|---|---|
| "Ver suas estantes" volta como botão grande, logo abaixo de "Onde está…?", e o ícone do alto sai | Na 1.25.0 o caminho ficou reduzido a um link e a um ícone que quase não se viam. Foi erro: o pedido era trocar só a estante de lombadas |
| "Destaques do acervo" sai | Pedido de quem usa |
| Sem estante montada, só aparece o convite a montar a primeira | Não há onde procurar ainda |

## v1.26.0: autor certo, edições brasileiras e páginas (sem Advisor)

O que se viu ao vivo, em 27 e 28/12/2026:

- O registro `OL2965820A` da Open Library era o "autor não identificado", ligado a umas 270 obras. Em junho de 2026 alguém o renomeou para "Raphael Montes". A BrasilAPI repassa o nome sem o registro. O Raphael Montes de verdade tem outros dois registros.
- A busca do Google esconde muitas edições brasileiras. A ficha delas existe e se acha pelo código exato (`jscmd=viewapi`, o recurso documentado para sites).
- Em 48 ISBNs de editoras daqui: sem páginas em 7 na 1.25.1 e em 2 agora; sem autor em 2 e agora em nenhum; dois com autor errado ou noutro alfabeto, e agora nenhum.

| Decisão | Motivo |
|---|---|
| O registro errado é recusado pelo número, não pelo nome; só na BrasilAPI, que não traz o número, vale o nome | Os livros dele continuam a entrar com o autor certo |
| Nome noutro alfabeto perde para o de qualquer outra fonte, mas serve se for o único | A Open Library guarda a obra no original |
| Nova fonte: Google Books pelo código exato, consultada junto com as outras | É a que mais tem páginas e autor dos livros daqui |
| Quando a ficha do código não tem páginas, procura-se outra ficha do mesmo ISBN | O "Fausto" da Editora 34 tem duas, e só uma diz 413 |
| Uma, duas ou quatro páginas contam como "não sei" | A CBL preenche assim o que não sabe |
| Na folha de cadastro, a fonte que responde depois pode corrigir a primeira; o que se digitou fica | O nome errado que chegava antes ficava na tela e ainda era gravado como escrito à mão |
| Um resultado guardado sem páginas ou idioma é mostrado e perguntado de novo | Antes bastava ter título, autor e capa, e as páginas nunca vinham |
| A busca pelo nome pergunta em ondas: o que se escreveu, com e sem editora brasileira; depois as edições da obra reconhecida; por fim as fichas dos primeiros resultados | Uma consulta só traz as edições de fora e adaptações |
| A primeira lista espera 0,6 s; depois ela melhora, e para de mudar de lugar quando se toca nela | Rápida, sem fugir debaixo do dedo |
| A editora escrita junto do título filtra a edição, e no Brasil a Penguin é a Companhia das Letras | É como se pede um livro numa livraria |
| Editoras com nome de palavra comum (Planeta, Aleph, Seguinte) só contam como editora com "editora" escrito antes | "O dia seguinte" e "Viagem ao planeta" são títulos |
| Ficha sem editora: os prefixos só da Editora 34 e da Companhia das Letras dizem de quem é | O Google deixa a editora em branco em boa parte delas |
| Nome a que falta a última letra perde para o completo de outra fonte | A CBL registra "Johann Wolfgang von Goeth", e assim o tradutor não se separava |
| Resultados da Open Library sem edição apontada não mostram editora, ano nem páginas | Eram de outra edição ("Crime e castigo" da Editora 34 aparecia como "Read Books, 2009") |
| O app pergunta sozinho pelos livros com autor suspeito, mas só corrige com um toque, mostrando o antes e o depois | A ficha é de quem usa; os livros do próprio Raphael Montes não aparecem |
| Um livro suspeito é mostrado mesmo se o autor consta como escrito à mão | O erro da folha de cadastro punha essa marca sem ninguém ter digitado |
| Conferir a biblioteca inteira é um botão, e nada vem marcado | Pseudônimo e organizador também dão diferença |

O que continua sem solução: algumas edições não aparecem pelo nome porque nenhuma fonte aberta as lista (o "Mrs. Dalloway" de papel da Penguin, por exemplo, só pelo ISBN; pelo nome vem a edição digital da mesma casa).

## v1.27.0: "Na estante" é o que se tem, e o PDF à vista (sem Advisor)

| Decisão | Motivo |
|---|---|
| A guia "Na estante" mostra todos os livros marcados como tidos em papel, lidos ou não | Pedido de quem usa: o nome fala de posse, mas a guia só trazia os sem leitura. Muda o que se decidiu na 1.20.0 |
| Emprestado de alguém, alugado e só no Kindle ficam fora dela | Não são livros que a pessoa possui em papel |
| Os que se tem e não têm marca nenhuma passam a "Por começar", com o botão que os leva a "Quero ler" | Essa lista e esse botão continuam a servir |
| Na folha de filtros, "Na estante" fica só em Posse, onde se soma à situação ("Lido" e "Na estante") | A mesma opção duas vezes confundiria |
| O botão de compartilhar a coleção sai dos três pontos para a barra | Pedido de quem usa |
| Planilhas antigas, com "Na estante" na coluna da situação, continuam a ser lidas | Nada do que já foi exportado se perde |

## v1.28.0: conferência de todas as contas (sem Advisor)

| Decisão | Motivo |
|---|---|
| Criar ou ajustar a meta usa a conta do plano: a soma das páginas dos livros escolhidos. Antes multiplicava a meta pela média | Pedido de quem usa. As duas telas podiam dizer números diferentes para a mesma meta |
| Livro em leitura fora da lista ocupa uma vaga com as páginas dele, e aparece no plano | Contava como um livro médio, fosse qual fosse o tamanho |
| Antes de o ano começar, nenhum livro em leitura ocupa vaga do ano seguinte | Pode acabar até lá |
| Média: dos lidos; sem eles, dos cadastrados; 250 só sem nenhum número de páginas. A tela diz qual | Um número de fábrica só quando não há outro |
| O tempo das metas usa a velocidade medida pelo cronômetro; sem registro bastante, a das configurações | O app já media e não usava na meta |
| Metas extras de páginas e horas sugerem o ano inteiro, e não só o que falta | São comparadas com o total do ano |
| A curva do plano termina sempre nas páginas lidas que o resumo diz | Livro sem número de páginas ou lido além dele fazia os dois divergirem |
| Dia de leitura registrado só em % conta no mapa e no calendário, como já contava na sequência | Três telas, três contagens |
| Página atual nunca passa da última; zero páginas é não saber | Número corrigido para menos dava "320 de 300" |
| Releitura não repete o livro em original e tradução nem na média de tamanho | São contas de livros, e não de leituras |
| Velocidade por idioma mostra só as páginas que mediu | Mostrava também as de sessões descartadas da medida |
| Ritmo recente divide pelos dias desde o primeiro registro, no mínimo 14 e no máximo 90 | Quem começou há um mês via um terço do ritmo |
| Com livros do ano anterior sem data certa, compara com o ano inteiro | "Até esta data" os deixava de fora sem dizer |

## v1.29.0: capas que faltavam no iPhone, e as da TAG e do Clube (sem Advisor)

| Decisão | Motivo |
|---|---|
| No iPhone, as capas do Google passam pelo wsrv.nl | Num teste com 49 livros, 17 só tinham capa no Google, que não deixa outro site usar a imagem. No Android isso não existe |
| Um serviço público, e não um servidor próprio | O site é só de arquivos e gratuito. O serviço recebe o endereço da capa e mais nada, e é a primeira opção só onde o caminho direto é impossível |
| Qualquer capa que o navegador recuse tenta uma vez o mesmo desvio | Link colado, arquivo importado e a Open Library, que às vezes manda para outro servidor |
| Os livros já cadastrados sem capa são perguntados de novo, uma vez | Quem usa não precisa refazer nada. Capa tirada à mão continua tirada |
| No repositório ficam só título, autor e endereço das capas dos clubes | As imagens são deles; o app as busca no site de cada um, como faz com as outras fontes |
| Do Clube, o app recorta e endireita a frente do livro na foto da caixa | É a única imagem que existe. Os cantos foram achados pela transparência da foto e conferidos um a um |
| Pelo ISBN sempre que possível; pela editora, só com título e autor iguais | Os livretos das caixas têm o mesmo prefixo, e um deles também se chama "Ifigênia" |
| TAG com ISBN da editora parceira: capa por último, e só com o ano da caixinha | Pode ser a edição da livraria. A outra capa fica a um toque, em "Outras edições" |

## v1.30.0: os clubes na busca, o pacote de livros e a atualização no iPhone (sem Advisor)

As capas da TAG e do Clube continuavam sem chegar num iPhone de verdade. Pelo ISBN, elas chegam no motor do Safari. Ficavam de fora o livro cadastrado pelo nome (as fontes quase não têm as edições dos clubes, e a pessoa acaba com outra edição ou nenhuma capa), o livro sem ISBN ou que nenhuma fonte conhece, e quem ainda estava numa versão anterior do site sem saber. Qual dos três foi o caso, não há como ver daqui; os três foram resolvidos.

| Decisão | Motivo |
|---|---|
| As edições dos clubes são resultados da busca pelo nome, vindos da tabela do app | É como quem não tem o código cadastra. Só aparecem quando têm tudo o que se escreveu |
| A tabela não opina na correção de autores | Ela conhece um livro de cada nome, e "Honra" ou "Mama" também são de outras pessoas |
| Sem capa em nenhuma fonte, a ficha da pessoa também serve para reconhecer o clube | A ficha pode dizer "TAG" quando nenhuma fonte sabe |
| O pacote pergunta quais livros a pessoa tem | Importar 253 livros que ela não tem estragaria a biblioteca e as contas. Quem quiser todos tem "Marcar todos" |
| Vêm marcados só os que já estão aqui, sem capa, e são a mesma edição | É o único caso em que não há dúvida. Uma edição da Penguin não ganha a capa do Clube sozinha |
| O pacote não entra no repositório nem no site | As capas são dos clubes. O repositório tem só a ferramenta que o faz |
| Número de páginas redondo no registro do ISBN fica de fora do pacote | O registro é feito antes de o livro existir, e o número é uma previsão |
| No iPhone, a versão nova entra na próxima abertura, sem precisar fechar o app por completo, e um aviso oferece abri-la na hora | Quem só sai do app ficava na versão antiga sem saber. Recarregar sem perguntar perderia o que estivesse sendo escrito |

## v1.31.0: o pacote com a ficha completa (sem Advisor)

O pacote da 1.30.0 só levava a capa a quem já tinha os livros. Eram três causas: um livro com ISBN era tratado como outra edição, e editora, ano e páginas ficavam de fora; o arquivo tinha páginas de 30 livros e ISBN de 63, e nada de edição, tradução ou sinopse; e não havia campo para a edição.

| Decisão | Motivo |
|---|---|
| Campo novo, Edição (banco v14) | É o que diz de que caixa o livro veio. Serve também para "2ª edição" em qualquer livro |
| Vem marcado todo livro daqui a que falte algo que o pacote tem | Quem importou o primeiro pacote já tem a capa, e o resto não chegaria sozinho |
| O que a pessoa escreveu, ou apagou, não muda, e um ISBN que já está noutro livro não é repetido | Preencher o que falta não pode custar o que já existe |
| Outra edição da mesma obra só recebe a capa (se marcada à mão) e o que é da obra: país, ano, idioma original, sinopse | Páginas e editora são do exemplar |
| Os dados ficam também no app, e valem na busca e no código de barras | Quem cadastra um livro de clube por outro caminho merece a mesma ficha |
| Num código do próprio clube a ficha dele manda; no da editora parceira, só completa | O registro do parceiro é o da edição da livraria |
| Dado que nenhuma fonte dá fica em branco; páginas da edição da livraria só onde a da TAG não se achou | Um número errado é pior do que nenhum. Estes ficam marcados com `~` na tabela |
| Sinopses do Clube escritas para o app; as da TAG, só no pacote | As da TAG são texto dela, e o repositório é público |

## v1.32.0: pedir livros a uma IA, e o ISBN dos livros dos clubes (sem Advisor)

| Decisão | Motivo |
|---|---|
| Uma caixa de texto livre, e não campos de autor, editora e coleção | É como a pessoa falaria, e quem interpreta é a IA |
| A resposta abre a mesma tela do pacote, e nada vem marcado além do que já está aqui incompleto e sem dúvida da IA | Uma coleção inteira quase nunca é o que a pessoa tem |
| Antes de gravar, cada ISBN é perguntado às fontes; o que é de outro título não entra | É o erro mais comum das IAs, e o pior: traria a capa e as páginas de outro livro |
| Pela mesma razão, um código errado em qualquer ficha deixa de completar o livro, se título e autor forem outros | O livro ganhava dados alheios em silêncio |
| O pedido traz "total", e o app avisa quando chegam menos livros | Listas longas são cortadas no meio sem aviso |
| Na dúvida, em branco: o pedido manda deixar null, e o app tira o ano, a página e o código impossíveis | Um dado errado é pior do que um que falta |
| Os ISBNs dos clubes aceitam mais de um código por livro (volumes, segundo registro) | Quem lê o código de qualquer volume da caixa chega ao livro |
| O ISBN da edição da livraria não entra no lugar do da TAG | É outro exemplar |

## v1.33.0: mais de um exemplar, organizar com IA, capas dos pacotes e meta aos poucos (sem Advisor)

| Decisão | Motivo |
|---|---|
| Dois livros podem ter o mesmo ISBN (banco v15), e não um livro com "quantidade 2" | Capa, tradução, lugar na estante e leituras são de cada exemplar |
| O aviso vem antes, com a capa, a tradução e a editora do que já está aqui; na leitura em sequência, o código repetido continua ignorado | Evitar duplicação por engano era a razão da regra antiga |
| O exemplar novo herda o que é da obra (série, país, ano, classificações), e não editora, tradução e capa | São justamente o que o distingue |
| Ao trazer de outro app, dois iguais no arquivo são dois; na lista de uma planilha ou de uma IA, um só | No primeiro caso alguém cadastrou os dois; no segundo é descuido |
| O número da meta é o maior entre o que se disse e a lista, com a base lembrada | Tirar um livro devolve o número que a pessoa tinha escolhido |
| A meta por terminar se guarda sozinha, além do botão | Quem fecha o app sem tocar em nada também não deve perder |
| Um pedido só para as fichas, com o que se escolher, e não uma tela por assunto | Dez idas e vindas com a IA ninguém faz |
| Temas continuam num pedido à parte | O vocabulário é longo e tomaria o lugar dos livros |
| O livro que a IA diz não ter série não é perguntado de novo | A lista do que falta nunca acabaria |
| As capas quem procura é o app; não há dois tipos de pedido | As IAs de conversa devolvem texto, e uma escolha a mais só atrapalharia |
| Sem ninguém olhando, só entra capa da mesma editora; na escolha, a de outra edição entra com aviso | Quem escolhe vê a capa antes |

## v1.33.1: tempo de leitura plausível (sem Advisor)

| Decisão | Motivo |
|---|---|
| Sessão acima de 120 páginas por hora não mede velocidade (o limite era 400) | Poucas sessões de acerto de página faziam o plano dizer 41 páginas em 13 min |
| Ao menos 30 min cronometrados antes de trocar o número das configurações pelo medido | Uma sessão curta diz pouco |
| O padrão continua 40 por hora | 184 palavras por minuto na média de 17 idiomas (IReST, 2012), 238 a 260 em inglês (Brysbaert, 2019), cerca de 280 palavras por página: de 40 a 55 |
| A Previsão diz a quantas páginas por hora fez a conta | Um número estranho se percebe, e se corrige, na hora |

## v1.34.0: meu ritmo (sem Advisor)

| Decisão | Motivo |
|---|---|
| O tempo dito para um livro vale mais do que tudo; o geral, mais do que o do idioma e o dos registros | Quem sabe é a pessoa, e o que ela diz tem de aparecer na conta |
| O do Kindle fica guardado como o tempo do livro inteiro | Funciona sem o número de páginas, e continua certo se ele for corrigido |
| A porcentagem dita junto vai ao progresso, com a caixa marcada e à vista | São os mesmos dados; ninguém quer digitar duas vezes, nem ser surpreendido |
| A meta usa a velocidade média do que falta, livro a livro | Um livro de 3 min por página pesa mais do que um de 1 min |
| "Ler agora" sai do Início e dá lugar a "Ritmo"; o cronômetro de sessão fica na página do livro | Pedido de quem usa; o histórico de quem o usou continua |
| Os minutos do dia só aparecem no Início para quem usou o cronômetro nos últimos 30 dias | Sem ele, eram sempre zero |

## v1.35.0: menos coisas (sem Advisor)

| Decisão | Motivo |
|---|---|
| "Meu ritmo" sai inteiro; as duas colunas ficam no banco, sem uso | Quem usa achou complexo. Tirar colunas exigiria mexer nos dados sem ganho |
| O cronômetro sai do app, da barra de avisos, do widget e do atalho, que passam a marcar o progresso | Pedido repetido de quem usa |
| Sessões e horas já registradas ficam, e o diário ainda aceita uma leitura com duração dita à mão | Dado registrado não se apaga |
| A meta diária em minutos sai junto; a de horas no ano só aparece para quem tem horas registradas | Sem cronômetro ficariam sempre em zero |
| Pausar sai da página do livro e das ações em massa; a situação continua existindo | Há livros pausados em bibliotecas e em importações |
| A previsão passa a pesar mais os dias recentes, a espalhar o que se registra de uma vez e a usar os últimos livros no começo | A média simples de 14 dias demorava a acompanhar quem acelera |

## v1.35.1 (sem Advisor)

| Decisão | Motivo |
|---|---|
| "Progresso" cheio, na cor do tema, no cartão do Início | Pedido de quem usa: é mais importante que a nota |

## v1.36.0: a meta inteira num lugar, conferidos que não voltam, busca brasileira (sem Advisor)

| Decisão | Motivo |
|---|---|
| Meta e Próximos livros são um cartão só; a fila começa no próximo a ler e os lidos ficam para a esquerda | Pedido de quem usa. O que falta ler interessa todo dia; o lido, de vez em quando |
| Sem meta neste ano nem no próximo, o cartão some. Só com a do próximo, ele fala dela | Pedido de quem usa; no fim do ano já se planeja o seguinte |
| O plano em quatro partes: Hoje, Livros, Andamento e Retrato; os ícones do alto viraram linhas com nome e explicação | Era uma página só, com sete quadros e três ícones sem nome. Nada saiu |
| No Retrato, a lista abre só com os livros da meta | O quadro fala da meta; antes abria a classificação da biblioteca inteira |
| País novo é o de que nada se leu antes do ano da meta, mesmo que já lido dentro dele. Sem leitura anterior nenhuma, não há cor à parte | A descoberta é da meta, e não some quando o livro é lido. Se tudo é novo, a cor não diz nada |
| Depois de conferir a resposta, os livros contam como conferidos nos assuntos perguntados, por padrão, com chave para não contar | O que a IA deixou em branco uma vez ela deixa de novo, e o pedido tem limite. Em "Ver os livros" dá para marcar à mão e voltar atrás |
| Autores e editoras: a IA recebe todos os nomes, com um título de exemplo, e devolve só os que mudam | Cabe num pedido só; o exemplo separa homônimos. Selo não se junta à editora |
| Troca de nome recusada volta desmarcada, com aviso, em vez de sumir | Quem recusou por engano não fica sem ela |
| Pôr na meta aparece junto de "Pretendo reler", para este ano e os quatro seguintes, mesmo sem meta feita | É ali que se decide reler; o livro espera a meta ser criada |
| Lista das obras da Editora 34 e da Homero da Nova Fronteira dentro do app | As fontes abertas quase não as têm. É a lista oficial da editora para livrarias, com ISBN |
| Edição brasileira sobe mais só para quem lê em português; as estrangeiras continuam | Calibrar não é filtrar |

## v1.37.0: só os livros da meta, guias que mudam de lugar, PDF novo (sem Advisor)

| Decisão | Motivo |
|---|---|
| O cartão da meta mostra só os livros dela, mesmo com todos lidos; os da meta seguinte ficam na dela | Pedido de quem usa: somava as duas metas na mesma fileira e no mesmo número |
| O livro aberto entra na frente da fileira | Sem ele, faltava um livro da meta à vista |
| "Pretendo reler" só sai quando a pessoa desmarca; começar a releitura não o tira mais | Pedido de quem usa |
| A ordem das guias se muda na própria faixa, segurando; a original volta em "Ordem e aparência" | Não pede tela nova |
| Os anos só aparecem em "Lido" e sem situação escolhida; nas outras a lista não se parte por ano | Só o que se leu tem ano |
| No PDF, "Idiomas originais" virou "Traduções", só com os livros lidos em outro idioma que não o da obra | Duas listas de idiomas lado a lado se confundiam. Livro sem idioma na ficha aparece como tal, e o idioma nunca se deduz do país |
| Livros em duas colunas no PDF, e toda quantidade por extenso ("2 livros") | Comparado em folha: metade das páginas e leitura mais fácil. "Século XVIII 2" confundia |
| No PDF, o mesmo autor com e sem acento conta uma vez | É a mesma pessoa; a ficha não muda |

## v1.37.1: a ordem do PDF da meta (sem Advisor)

| Decisão | Motivo |
|---|---|
| No PDF: mapa e linha do tempo, livros, retrato em números. Os países por extenso, com os novos assinalados, foram para o retrato | Pedido de quem usa: as bandeiras já aparecem na lista |
| Na linha do tempo do alto, cada livro é um ponto, sem nome; o ano de cada obra vem no fim do retrato | O alto é para ver de relance |
| Séculos da mesma largura, e os vazios saltados | Em escala fiel, um livro antigo espremeria todos os outros num canto |
| Acima de 150 obras com ano, o PDF não as lista de novo | O catálogo já é a lista |
| O idioma de que o livro foi traduzido saiu da linha dele | Pedido de quem usa; continua no quadro Traduções e na ficha |
| O PDF também no alto do plano; no Retrato, o mapa vem primeiro | Pedido de quem usa |

## v1.38.0: dez anos de uso e mais de dois mil livros (sem Advisor)

| Decisão | Motivo |
|---|---|
| A faixa da meta no Início vai dos que estão sendo lidos aos por ler e, no fim, os já lidos; nada fica escondido à esquerda | Pedido de quem usa |
| Guia escondida, ou coberta por outra página, não se refaz a cada gravação: atualiza-se de uma vez ao reaparecer (`WhenShown`) | Era o maior peso: marcar uma página refazia as cinco guias |
| Depois de gravar, só as tabelas que mudaram são relidas, na mesma transação. Sem a escuta ligada, ou se a leitura falhar, lê-se tudo o que faltar | A biblioteca inteira era relida a cada toque |
| As contas de cada cópia da biblioteca são feitas uma vez (`Snapshot.once`) | A cópia é imutável, e o resultado também. Um teste compara mês a mês com a conta feita livro a livro |
| Índices por livro nas tabelas de registros, criados ao abrir, sem mudar a versão do banco | Não tocam em dado nenhum, e a versão anterior do app continua abrindo o banco |
| Renumerar uma prateleira grava só os livros que mudaram de lugar | Mudar 300 livros de uma vez regravava a prateleira inteira a cada um |
| Nenhuma função, tela ou limite novo | Pedido de quem usa: melhorar sem tirar nada |
