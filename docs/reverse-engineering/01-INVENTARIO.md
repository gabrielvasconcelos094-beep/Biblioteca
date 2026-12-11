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
- **[H]** Para o Biblioteca, um esquema **relacional** (SQLite) é mais adequado que documentos JSON, dadas as consultas por idioma/localização. A decisão é para revisão (Consulta 5/6).

## 5. Câmera e leitura de código de barras (evidências)

- **[F]** Plugin Flutter **`mobile_scanner`** (`dev.steenbakker.mobile_scanner`): canais `.../scanner/method`, `/event`, `/deviceOrientation` em `F3/M.java` e `F3/C0375f.java`; registrado em `GeneratedPluginRegistrant`.
- **[F]** Métodos do canal: `start`, `stop`, `pause`, `setScale`, `resetScale`, `updateScanWindow`, `analyzeImage`, torch. Argumentos de `start`: `torch`, `facing`, `formats`, `returnImage`, `speed` (0 NO_DUPLICATES / 1 NORMAL / outro UNRESTRICTED), `timeout`, `cameraResolution`, `autoZoom`, `invertImage`, `initialZoom` → versão recente do plugin (≥ 7.x).
- **[F]** Pilha nativa: **CameraX** (`androidx.camera.*`, `libimage_processing_util_jni.so`, `libsurface_util_jni.so`) + **ML Kit Barcode *bundled*** (`BarcodeRegistrar`, `ThickBarcodeScannerCreator`, `libbarhopper_v3.so` 4,9 MB, modelos `.tflite` em `assets/mlkit_barcode_models/`: `barcode_ssd_mobilenet_v1_dmp25_quant` (detector), `oned_feature_extractor_mobile` + `oned_auto_regressor_mobile` (decodificador 1D por deep learning)). Funciona **offline**, sem Google Play Services.
- **[F]** `libbarhopper_v3.so` contém decodificadores 1D clássicos (símbolos Code 39/93/128 etc.) e o caminho `BarhopperV3::Recognize` / `AutoRegress` / `Crop_OnedDecode`.
- **[F]** Dart (nomes): `book/barcode/barcode_scan_page.dart`, `state/book_barcode_scan_state(_notifier).dart`, `widget/barcode_scan_box_widget.dart` (com `SingleTickerProviderStateMixin` → **animação** na caixa de leitura), `widget/barcode_edge_painter.dart` (`CustomPainter` → desenha bordas/contorno do código detectado). Símbolos: `BookBarcodeScanStateNotifier`, `initMobileScanner`, `disposeMobileScanner`, `_onBarcodeListen`, `_onTapBarcode`, `TorchState`, `MobileScannerController`, string de UI `barcodeScanning` = "Scanning barcodes...", permissão "Please allow camera permission to use functions such as book cover shooting, text extraction, and barcode recognition."
- **[F]** Lógica de ISBN (nomes): `IsbnUtil`, `getISBN_13`, `getIsbn10`, `extractISBN`, regex `^ISBN\s*`, `^ISBN13\s*`, `\s*ISBN\s*:?\s*`, `SearchNewBookIsbnUseCase`, `searchIsbn`, `_getIsbnFromVolumeInfo` (Google Books), `_getIsbnFromDetailLink`.
- **[F]** Busca bibliográfica do original: Google Books API (`googleapis.com/books/v1/volumes`), OpenAPIs (Aladin, Naver, Ridi, Dangdang, Hugendubel) e **crawlers** (HTML scraping) de ~17 lojas (Goodreads, Amazon JP, Kyobo, Yes24, Rakuten, Honto, Kinokuniya, Thalia, Labirint, Libraccio, BuscaLibre, Agapea…), orientados a mercados KR/JP/CN/RU/DE/ES/IT. **Não** há Open Library nem provedores brasileiros.
- **[H]** O leitor original provavelmente: abre `MobileScanner` com formatos restritos a EAN-13 (e talvez outros), recebe `BarcodeCapture`, aplica `IsbnUtil` (validação/normalização), chama `SearchNewBookIsbnUseCase` e navega ao detalhe/seleção do resultado. A **lista exata de formatos, a velocidade de detecção, o uso de `scanWindow`, a política de confirmação e a validação do dígito verificador não foram comprovadas** (estão no AOT).
- **[L]** Textos exatos de erro/estados do scanner e a sequência de telas só podem ser confirmados rodando o app original (não disponível aqui).

## 6. Restrições do ambiente de desenvolvimento (desta sessão)

- **[F]** Sem Flutter/Android SDK instalados. `storage.googleapis.com` acessível (dá para baixar o Flutter SDK); **`dl.google.com` bloqueado pela rede da sessão** → sem Android SDK (platform-tools, build-tools, platforms) → **sem `flutter build apk` aqui** até o host ser liberado. `maven.google.com` e `services.gradle.org` acessíveis.
- **[F]** Não há dispositivo Android físico ligado a esta sessão. "Teste em aparelho físico" depende do usuário (ou de uma máquina dele conectada).
- Consequência: a prova de conceito do leitor será escrita e validada por testes unitários (validação ISBN, provedores, cache, dedupe) neste ambiente; **a validação de câmera real exige APK instalado em aparelho do usuário**.
