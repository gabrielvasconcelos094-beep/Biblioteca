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
| 4 gravação de tela | **Aceita** — pedido ao usuário | Única fonte de fidelidade de UX/animação do leitor |
| 5 infraestrutura | **Aceita, parcialmente** | Não foi possível criar ambiente novo (limite de 10 ambientes pessoais). A sessão foi movida (somente rede) para o ambiente existente `relic-rio-android`, que libera `dl.google.com`, Maven e Gradle → `dl.google.com` passou a 200. Hosts de provedores bibliográficos (Open Library etc.) **continuam bloqueados** nesta sessão |
| Scraping de Goodreads/lojas | **Aceita a recomendação de NÃO reproduzir** | Viola termos de uso dos sites; Biblioteca usará Google Books + Open Library + provedores abertos adicionais |
