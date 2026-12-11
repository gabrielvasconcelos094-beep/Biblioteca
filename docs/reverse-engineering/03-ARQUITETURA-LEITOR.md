# Biblioteca — Arquitetura do leitor ISBN (proposta para a Consulta 3)

Princípio: **reconhecer ≠ validar ≠ consultar ≠ persistir**. Cada etapa é um módulo separado, com contrato de erro próprio, para que "falha de leitura", "ISBN inválido", "sem conexão" e "livro não encontrado" nunca se confundam.

```
Câmera (mobile_scanner) ─ RawDetection ─▶ ScanSession (consenso) ─ Isbn13 ─▶ AddBookByIsbn (caso de uso)
                                                                               │ 1 duplicata local (isbn13 UNIQUE)
                                                                               │ 2 cache de metadados (SQLite)
                                                                               │ 3 rede (provedores em paralelo + fusão)
                                                                               └ 4 pendente offline (livro salvo só com ISBN, retry)
```

## 1. Estratégia de captura da câmera
- `mobile_scanner` 7.4.x (CameraX). `MobileScannerController(formats:[ean13], detectionSpeed: normal, detectionTimeoutMs: 250, returnImage:false, autoStart:false)`; ciclo de vida via `WidgetsBindingObserver` (pause em `inactive/paused`, start em `resumed`); `dispose()` sempre libera a câmera.
- `scanWindow` = retângulo da moldura (reduz capturas de livros vizinhos). Lanterna (`toggleTorch`, oculta se `hasTorch=false`), zoom (`setZoomScale`, slider), `autoZoom` ligado.
- Permissão: estados `granted / denied / permanentlyDenied / restricted` → tela explicativa + atalho às configurações do app + entrada manual.
- Interrupção (chamada, app em segundo plano, câmera ocupada): `MobileScannerException` → estado `cameraError` com botão "Tentar de novo", **sem perder** o ISBN já aceito.
- Fronteira de teste: o scanner emite `Stream<RawDetection>{value, format, timestamp}`; nada acima dele conhece `mobile_scanner`.

## 2. Biblioteca de reconhecimento
ML Kit Barcode *bundled* via `mobile_scanner` (mesma pilha do original, [F]). Decisão: **não** acoplar um 2.º motor agora; a fronteira `RawDetection` permite acrescentar ZXing-C++ em foto estática se os testes físicos mostrarem falhas sistemáticas.

## 3. Processamento das imagens
Sem pré-processamento próprio na v1. Alavancas: `scanWindow`, `autoZoom`, lanterna, resolução padrão do plugin (ajustável por `cameraResolution` se o diagnóstico mostrar latência). Foto estática (`analyzeImage` da galeria) como alternativa para código danificado/baixa luz.

## 4. Validação do ISBN (`isbn_core`, Dart puro)
- Normalização: remove espaços/hífens/prefixo "ISBN"; aceita dígitos e `X` final (ISBN-10).
- ISBN-13: 13 dígitos + dígito verificador (pesos 1/3). **Prefixo 978 ou 979**; `979-0` (ISMN) e `977` (ISSN) rejeitados com motivo específico. Outros EAN/UPC → "não é um ISBN".
- ISBN-10: verificador mod-11 (`X`=10); converte para 978+…+novo dígito; 978-ISBN-13 → ISBN-10 quando possível.
- **Chave canônica** do livro = ISBN-13 (13 dígitos, sem hífens). Hifenização só para exibição.
- **Consenso**: N = 2 leituras idênticas consecutivas em ≤ 1 s; valor diferente zera o contador; após aceitar → pausar, vibrar, período de espera (3 s) para o mesmo ISBN se o usuário cancelar. Se houver 2+ ISBNs distintos no quadro, o mais central/estável vence; sem desempate → pedir enquadramento.
- Resultado tipado: `IsbnReadResult = Accepted(isbn13) | Rejected(reason: notEan13|badChecksum|notBookland|ismn|issn)`; UI mostra feedback com limite de frequência (1/s).

## 5. Consulta bibliográfica
- Interface `BookMetadataProvider { Future<ProviderResult> lookup(Isbn13) }` com resultado tipado: `Found(metadata) | NotFound | RateLimited(retryAfter) | NetworkError | ParseError`.
- Provedores v1 (todos legítimos/APIs públicas, sem scraping): **Google Books** (`/books/v1/volumes?q=isbn:`; chave opcional por `--dart-define`; trata HTTP 429), **Open Library** (`/api/books?bibkeys=ISBN:…&jscmd=data` + capa `covers.openlibrary.org/b/isbn/{isbn}-L.jpg?default=false`), **BrasilAPI** (`/api/isbn/v1/{isbn}`, agrega CBL/Mercado Editorial/Open Library/Google Books; útil para edições PT-BR).
- Orquestração: consulta em **paralelo** com timeout (6 s) por provedor; **fusão por campo** com prioridade (título/autor/editora/ano/páginas/idioma/descrição/capa: primeiro valor não vazio na ordem BrasilAPI → Google → Open Library para ISBNs 978-85/65; Google → Open Library caso contrário — a validar); marca de proveniência por campo. Estado final: `complete | partial | notFound | failed(network|rateLimited)`.
- Mapeamento de idioma: ISO-639-1 (`pt`, `en`…) normalizado em `languageCode`.

## 6. Tratamento dos resultados (UI)
Card "Livro encontrado": capa, título, subtítulo, autor, editora, ano, páginas, idioma, ISBN; botões **Confirmar** e **Editar**; campos faltantes destacados; mensagens distintas: "não consegui ler o código" (câmera) · "isto não é um ISBN" (validação) · "sem conexão — ISBN guardado" (rede) · "não encontrei dados para este ISBN" (provedores) · "já cadastrado" (duplicata).

## 7. Persistência
- SQLite relacional. `books(id, isbn13 UNIQUE NULL, title, subtitle, authors, publisher, year, pages, language_code, description, cover_path, metadata_status{complete|partial|pending|manual}, source, created_at, updated_at)`; `metadata_cache(isbn13 PK, payload_json, providers, fetched_at, ttl)`; `pending_lookups(isbn13 PK, attempts, last_error, next_try_at)`.
- Capas: baixadas para o diretório do app (`covers/<isbn13>.jpg`), caminho em `cover_path`; miniatura e fallback tipográfico quando ausente.
- Livros sem ISBN (entrada manual) permitidos: `isbn13 NULL` (UNIQUE parcial ignora NULL).

## 8. Funcionamento offline
Leitura e validação 100 % locais. Sem rede: o livro é **salvo na hora** com `metadata_status=pending` e o ISBN; `pending_lookups` reprocessa ao abrir o app, ao recuperar conectividade (`connectivity_plus`) e por ação manual; usuário informado ("sem conexão — dados serão completados depois"). Campos preenchidos manualmente **nunca** são sobrescritos pelo preenchimento tardio.

## 9. Tratamento de erros
Taxonomia: `CameraPermission`, `CameraUnavailable`, `RejectedCode(reason)`, `Duplicate(bookId)`, `Network`, `RateLimited`, `NotFound`, `Parse`, `Storage`. Cada uma tem texto, ação (tentar de novo/entrada manual/abrir configurações) e log no diagnóstico. Nenhuma falha de consulta apaga o ISBN lido.

## Ordem do caso de uso `AddBookByIsbn`
1. **Duplicata local** (`isbn13` já existe → oferecer abrir o livro / adicionar nova cópia?) — nunca bloquear em silêncio.
2. **Cache** (`metadata_cache` válido → usa e dispensa rede).
3. **Rede** (provedores) → grava cache e capa.
4. **Falha** → salva `pending` e informa.

## Tela de diagnóstico (build de teste)
Exibe e exporta CSV/JSON por leitura: instante, formato, rawValue, aceito/rejeitado + motivo, contagem de consenso, latência, torch/zoom, modelo do aparelho, versão do Android. Base da evidência para a Consulta 4.

## Pontos explícitos para o Advisor (Consulta 3)
1. Estado do consenso (N=2/1 s/250 ms/período de espera 3 s) e desempate de múltiplos ISBNs.
2. Paralelo × cascata de provedores; regra de fusão por campo; tratamento de 429; quota/chave do Google Books.
3. Ordem duplicata → cache → rede → pendente; semântica de "duplicata" (mesmo ISBN = mesma cópia ou nova cópia?).
4. Salvar o livro antes dos metadados (status `pending`) × só confirmar depois da consulta.
5. `sqflite` com migrações manuais × `drift` — para o restante do app (estatísticas por idioma, localização física).
6. Armazenamento de capas em arquivo × BLOB; política de cache/TTL.
7. O que mais pode falhar em aparelhos reais que esta arquitetura não cobre?

---
## Revisão pós-Consulta 3 (decisões incorporadas — ver `ADVISOR-DECISIONS.md`)
- **Nunca gravar sem Confirmar.** Offline: card "Sem conexão" + botão **Salvar com ISBN e completar depois** (único caminho que cria `pending`). *(substitui o §8 original, que salvava na hora)*
- **Unicidade reversível:** `CREATE UNIQUE INDEX … WHERE isbn13 IS NOT NULL` (não `UNIQUE` na coluna). Exemplares: Consulta 5.
- **`user_edited_fields`** protege campos editados contra o preenchimento tardio.
- **drift + SQLite embarcado** (`sqlite3_flutter_libs`). *Nota de implementação:* `drift_flutter` e `drift ≥ 2.34.2` exigem `sqlite3 3.x` (build hooks), incompatível com `build_runner` AOT neste toolchain → fixados `drift 2.31`, `sqlite3 2.9`, `sqlite3_flutter_libs 0.5.x` (a 0.6.0+eol NÃO embarca SQLite — descoberto ao inspecionar o APK: sem libsqlite3.so), `build_runner --force-jit`.
- **Correspondência de edição** (A5): provedor só vale se o ISBN-13/10 consultado constar nos identificadores devolvidos.
- **"Falha de reconhecimento" = estado por tempo** (≈ 8 s → dicas), registrado no diagnóstico.
- **Release + keystore própria** (fora do git) + `applicationId` `br.app.biblioteca`.
- **Cache = payload bruto por provedor** (refaz a fusão com as regras atuais).
- **Capas em arquivo**, caminho relativo, nome por id do livro.
- **Idioma:** pré-preenchido (provedor → grupo do ISBN) e editável; **nunca gravado sem o usuário ver** (corrigido ao testar: livro `pending` fica sem idioma).
- Consenso: contador **por valor**, vence quem chegar a N=2 em 1 s; dois valores no mesmo quadro → "mais de um código".
- Pendente de verificação: regra de prioridade BrasilAPI × Google × Open Library (hosts bloqueados nesta sessão).
