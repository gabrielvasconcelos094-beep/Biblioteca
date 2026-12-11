# Biblioteca — Etapa 1: Inventário da engenharia reversa do Bookmory 1.3.70

> Material analisado (somente leitura, fora do repositório): `Biblioteca.zip` → `resources/`, `sources/` (JADX), `smali/`, `jadx-report.json`, `ANDROID-RECONSTRUCTION.txt`.
> Legenda: **[F]** fato comprovado por artefato · **[H]** hipótese/inferência · **[L]** lacuna.
> Nenhum dado do banco de exemplo (livros/notas de uma pessoa real) é copiado para este repositório.

## 1. Limitações da decompilação

- **[F]** JADX 1.5.6: 119 713 métodos gerados, 22 134 não emitidos, 11 197 sem bytecode, **107 falhos**.
- **[F]** Os 107 falhos estão em bibliotecas de terceiros (`com.google.android` 54, `com.google.firebase` 7, `com.google.protobuf` 6, `J0.*` ~11, …). **Nenhum** em `F3.*` (plugin do scanner) nem em `androidx.camera`. O caminho de leitura de código de barras foi decompilado sem falhas.
- **[F]** O app é **Flutter** (Dart 3.10.4 stable, AOT). Toda a lógica do app (telas, estado, ISBN, estatísticas) está em `lib/arm64-v8a/libapp.so` (snapshot AOT) — **o Java decompilado quase não contém lógica de negócio**. Só há Java do embedder Flutter + plugins.
- **[L]** O código Dart **não é recuperável** como fonte. Só recuperamos: nomes de arquivos/classes/símbolos (`strings`), strings de UI (`res/langs/*.json`), esquema de dados (banco de exemplo) e chamadas de plugin (Java). Fluxos internos ficam como hipótese.

## 2. Estrutura do app original

- **[F]** Package `net.tonysoft.bookmory`, versionCode 268, minSdk 24, targetSdk 35, compileSdk 36.
- **[F]** Permissões: INTERNET, CAMERA, POST_NOTIFICATIONS, SCHEDULE_EXACT_ALARM, USE_BIOMETRIC/FINGERPRINT, VIBRATE, WAKE_LOCK, FOREGROUND_SERVICE, READ/WRITE_EXTERNAL_STORAGE, BILLING, AD_ID.
- **[F]** Arquitetura Dart (de 1 226 caminhos `package:bookmory/...`): `app/presentation/page` (493), `app/domain/use_case` (399), `app/presentation/widget` (90), `app/data/service` (81), `app/domain/entity` (57), `app/data/repository` (40) → **Clean Architecture** (presentation / domain / data), eventos via streams (`event/*_event_stream.dart`), estado via `StateNotifier` + `Provider` (`*StateNotifier&StateNotifier&LocatorMixin`) e alguns `bloc` (`global_state/bloc`).
- **[F]** Pacotes Dart relevantes (contagem de referências no snapshot): `sembast`/`sembast_sqflite` (banco), `mobile_scanner`, `fl_chart` (gráficos), `flutter_quill` (notas ricas), `easy_localization` + `intl`, `flutter_local_notifications`, `local_auth` (biometria/bloqueio), `file_picker`/`csv`/`excel`/`archive` (import/export), `share_plus`, `image_picker`/`image_cropper`, `cached_network_image`, `google_fonts`, `confetti`, `tutorial_coach_mark`, `wakelock_plus`, `permission_handler`, e **backends proprietários** (Firebase Auth/Firestore/Storage/Functions/Crashlytics/Remote Config, AdMob, in_app_purchase, google_sign_in, icloud_storage) — **estes não serão reproduzidos** (conta/nuvem/anúncios/premium são identidade comercial e infraestrutura do original).

## 3. Telas e funcionalidades (inventário)

Fontes: nomes de arquivos Dart, `res/langs/en.json` (172 chaves de topo), configurações do usuário no banco de exemplo.

- **[F]** Navegação: `main/tab/bottom_app_bar.dart` + abas `home` (42 arquivos), `achievement`, `memorize` (notas), `user` (Meu Página). Pop-ups de evento (`main_popup_event`, 23).
- **[F]** Livros: status (`notYet/ing/done/pause/giveUp`), tipo (`paperBook/hardCover/eBook/audioBook`), tipo de página (`PAGE/PERCENT/TIME/EPISODE`), listas (todos, lendo, para ler, pausados, desistidos, desejos, comprados), coleções, séries, tags (`#tag`), releitura (`reads[]` com nth/início/fim/estrelas/comentário), compras, empréstimos (com avisos D-day/D-1/D-3), sorteio aleatório de livro, planos de ação.
- **[F]** Adicionar livro: `books.addMenu` = `search` · `barcode` · `input` · `inMyBooks`.
- **[F]** Leitura: timer (`read_timer`), sessões (`read_session`), metas diária/anual (`goal`, `yearly_goal`), streak, calendário (`book_calendar`), estatísticas (`stat/*`: diária, anual, tags, páginas, tempo, compras, empréstimos), retrospectiva anual (`rewind`).
- **[F]** Notas: tipos `BOOK_CONTENT/SUMMARY/THOUGHT/QUESTION`, editor rico (Quill, delta JSON), curtidas, comentários, intervalo de página, **OCR de texto** (câmera/galeria) — **[F] o OCR é feito por Cloud Function** (`.../ocr_google`), **não** por ML Kit local (não há `text_recognition` nos registrars do manifesto).
- **[F]** Compartilhamento como imagem (notas, calendário, resultado de sessão), temas (`Classic Light` + customizados, cores primária/secundária/bg), bloqueio biométrico, notificações/lembrete diário, backup automático (24 h, máx. 5), import (Bookmory, Goodreads, CSV/Excel), export, idiomas: ar, de, en, es, fr, id, it, ja, ko, pt, ru, tr, uk, zh.

## 4. Banco de dados (referência)

- **[F]** `res/temp/new_bookmory.db` é um **Sembast sobre SQLite** (tabelas `info`, `entry(store,key,value JSON,deleted)`), não um esquema relacional. Stores: `books`, `notes`, `tags`, `collections`, `goal`, `yearly_goal`, `streak_caches`, `_main` (versão e preferências do usuário).
- **[F]** Campos de `books` (74 amostras): image, title, author(s), translators/illustrators/narrators, publisher, **isbn**, publication_date, **language**, description, link, tags, page_type, total_page, cur_page, wishlist, series_key/number, collection_keys, **reads[]**, purchases, rentals, status_list, datas derivadas (first/last read start/end/done), book_type, last_read_done_star, created_at/updated_at.
- **[F]** Em 74 livros da amostra: ISBN preenchido em apenas 32; `language` em 14 (`''` 60). Isso mostra que o original **não garante** ISBN/idioma — requisito do Biblioteca (idioma por livro + estatística por idioma) é **novo**.
- **[F]** Não existe nada de "estante/prateleira/posição" no original — funcionalidade nova.
- **[F]** (correção) `new_bookmory.db` está em `flutter_assets/res/temp/` → **asset embarcado (seed/teste)**, não backup de usuário. Contém dados de uma pessoa real; não copiado.
- **[F]** Sessões de leitura **não** são um store próprio: ficam dentro de `books[].reads[]` como `page_log_list` (`{page, created_at}`), `read_timer_list` (`{read_started_at, elapsed_sec}`) e `read_pause_list`. Base para "páginas/horas por idioma": juntar `reads[]` ao `language` do livro.
- **[F]** (correção) Idioma por livro **já existe** no original (`language`, `book_language_list`, `default_language`, `search_book_language`, tela de entrada manual). Nova é só a **estatística por idioma**.
- **[F]** Plugins nativos registrados (lista completa): app_settings, cloud_firestore, cloud_functions, connectivity_plus, device_info_plus, file_picker, firebase_*, flutter_archive, flutter_email_sender, flutter_image_gallery_saver, flutter_local_notifications, flutter_timezone, fluttertoast, google_mobile_ads, google_sign_in, image_cropper, image_picker, in_app_purchase, in_app_review, local_auth, **mobile_scanner**, package_info_plus, path_provider, permission_handler, quill_native_bridge, share_plus, shared_preferences, sign_in_with_apple, sqflite, url_launcher, vibration, wakelock_plus, webview_flutter. **Não há plugin `camera`** → a "Silent Camera" (OCR) é **[H]** implementada sobre o próprio `mobile_scanner`/CameraX.
- **[F]** Duplicatas: `whenDuplicated` = "Manter dados existentes" / "Sobrescrever" (aplica-se a import/restauração). Erros de busca: `errorSearchBook` ("Livro não encontrado: 1. confira a rede; 2. cadastre manualmente"), `errorNetwork`, `errorNoData`, `search.empty`.
- **[H]** Para o Biblioteca, um esquema **relacional** (SQLite) é mais adequado que documentos JSON, dadas as consultas por idioma/localização. A decisão é para revisão (Consulta 5/6).

## 5. Câmera e leitura de código de barras (evidências)

- **[F]** Plugin Flutter **`mobile_scanner`** (`dev.steenbakker.mobile_scanner`): canais `.../scanner/method`, `/event`, `/deviceOrientation` em `F3/M.java` e `F3/C0375f.java`; registrado em `GeneratedPluginRegistrant`.
- **[F]** Métodos do canal: `start`, `stop`, `pause`, `setScale`, `resetScale`, `updateScanWindow`, `analyzeImage`, torch. Argumentos de `start`: `torch`, `facing`, `formats`, `returnImage`, `speed` (0 NO_DUPLICATES / 1 NORMAL / outro UNRESTRICTED), `timeout`, `cameraResolution`, `autoZoom`, `invertImage`, `initialZoom` → versão recente do plugin (≥ 7.x).
- **[F]** Pilha nativa: **CameraX** (`androidx.camera.*`, `libimage_processing_util_jni.so`, `libsurface_util_jni.so`) + **ML Kit Barcode *bundled*** (`BarcodeRegistrar`, `ThickBarcodeScannerCreator`, `libbarhopper_v3.so` 4,9 MB, modelos `.tflite` em `assets/mlkit_barcode_models/`: `barcode_ssd_mobilenet_v1_dmp25_quant` (detector), `oned_feature_extractor_mobile` + `oned_auto_regressor_mobile` (decodificador 1D por deep learning)). Funciona **offline**, sem Google Play Services.
- **[F]** `libbarhopper_v3.so` contém decodificadores 1D clássicos (símbolos Code 39/93/128 etc.) e o caminho `BarhopperV3::Recognize` / `AutoRegress` / `Crop_OnedDecode`.
- **[F]** Dart (nomes): `book/barcode/barcode_scan_page.dart`, `state/book_barcode_scan_state(_notifier).dart`, `widget/barcode_scan_box_widget.dart` (com `SingleTickerProviderStateMixin` → **animação** na caixa de leitura), `widget/barcode_edge_painter.dart` (`CustomPainter` → desenha bordas/contorno do código detectado). Símbolos: `BookBarcodeScanStateNotifier`, `initMobileScanner`, `disposeMobileScanner`, `_onBarcodeListen`, `_onTapBarcode`, `TorchState`, `MobileScannerController`, string de UI `barcodeScanning` = "Scanning barcodes...", permissão "Please allow camera permission to use functions such as book cover shooting, text extraction, and barcode recognition."
- **[F]** Lógica de ISBN (nomes). Dois conceitos distintos (correção da Consulta 1): (1) **validar/normalizar o código lido** — candidatos `IsbnUtil`, `getISBN_13`, `getIsbn10`, `extractISBN`, regex `^ISBN\s*`, `^ISBN13\s*`, `\s*ISBN\s*:?\s*` (usadas também para limpar texto de lojas); (2) **extrair ISBN dos metadados de provedores** — `_getIsbn@<hash>` (≈10 sufixos = funções privadas de cada parser), `_getIsbnFromVolumeInfo` (Google Books), `_getIsbnFromDetailLink`. Casos de uso: `SearchNewBookIsbnUseCase`, `searchIsbn`. Caches: `isbn_smart_store`, `image_smart_store`, `page_smart_store`, `cache_store`, `kv_store`, `data_store` **[H: caches de consulta]**.
- **[F]** Busca bibliográfica do original: Google Books API (`googleapis.com/books/v1/volumes`), OpenAPIs (Aladin, Naver, Ridi, Dangdang, Hugendubel) e **crawlers** (HTML scraping) de ~17 lojas (Goodreads, Amazon JP, Kyobo, Yes24, Rakuten, Honto, Kinokuniya, Thalia, Labirint, Libraccio, BuscaLibre, Agapea…), orientados a mercados KR/JP/CN/RU/DE/ES/IT. **Não** há Open Library nem provedores brasileiros.
- **[F] (conflito resolvido na Consulta 2)** O sufixo `@<n>` dos símbolos Dart AOT identifica a *biblioteca*. `_onTapBarcode@1911193562` pertence ao **menu "Adicionar livro"** (com `_onTapSearch/_onTapInput/_onTapInMyBooks/_scanBarcode`), **não** à página do scanner (`@1830208206`: `_buildCamera/_buildLoading/_buildTitle/_buildTopOverlay/_onBarcodeListen/_increaseBarcodeCount`). Logo **não há evidência de "toque no contorno"**. `_increaseBarcodeCount` sugere contador de leituras repetidas **[H]**. `BarcodeScanBoxWidget` tem `_animationController` e `_barRatio` → barra/linha animada **[H]**.
- **[H]** O leitor original provavelmente: abre `MobileScanner` com formatos restritos a EAN-13 (e talvez outros), recebe `BarcodeCapture`, aplica `IsbnUtil` (validação/normalização), chama `SearchNewBookIsbnUseCase` e navega ao detalhe/seleção do resultado. A **lista exata de formatos, a velocidade de detecção, o uso de `scanWindow`, a política de confirmação e a validação do dígito verificador não foram comprovadas** (estão no AOT).
- **[L]** Textos exatos de erro/estados do scanner e a sequência de telas só podem ser confirmados rodando o app original (não disponível aqui).

## 5b. Identidade visual (evidências)

- **[F]** Capturas do ZIP (`images/app_guide/*.png`, **marca do original — só referência, não reutilizar**): cabeçalho azul (~`#3B739F`), destaque amarelo (~`#F3C11D`), fundo creme (~`#F8F0E5`), cartões creme-claro de cantos bem arredondados, pílula azul flutuante com ícones de cronômetro e nota, gráfico de barras cinzas com a barra atual em azul + tooltip, anel de progresso da meta, calendário com capas dos livros e estrelas, fonte sans-serif geométrica (Inter-like).
- **[F]** Tema padrão salvo: primary 0xFF3B739F-like (`4282086303`), secondary `4294164765`, bg `4294504677`, cardBg `4294769141`; temas customizáveis (primary/secondary/bg/card/text/onPrimary/onSecondary). Nomes: "Classic Light", "Classic Dark" (+ custom).

## 6. Restrições do ambiente de desenvolvimento (desta sessão)

- **[F]** Inicialmente sem Flutter/Android SDK e com `dl.google.com` bloqueado. **Resolvido**: a sessão foi movida (rede) para o ambiente `relic-rio-android` (libera `dl.google.com`, Maven, Gradle). Flutter 3.38.5 (= Dart 3.10.4 do original) em `/home/user/sdk`.
- **[F]** Ainda bloqueados: `openlibrary.org`, `covers.openlibrary.org`, `brasilapi.com.br`, GitHub fora do escopo (impede blutter). Google Books sem chave responde **HTTP 429** neste IP compartilhado.
- **[F]** Não há dispositivo Android físico ligado a esta sessão. "Teste em aparelho físico" depende do usuário (ou de uma máquina dele conectada).
- Consequência: a prova de conceito do leitor será escrita e validada por testes unitários (validação ISBN, provedores, cache, dedupe) neste ambiente; **a validação de câmera real exige APK instalado em aparelho do usuário**.
