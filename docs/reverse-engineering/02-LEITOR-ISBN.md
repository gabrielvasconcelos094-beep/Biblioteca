# Biblioteca — Etapa 2: Investigação do leitor ISBN do Bookmory

Legenda: **[F]** fato (artefato) · **[H]** hipótese · **[L]** lacuna. Base: `01-INVENTARIO.md` §5.

## 1. Como o reconhecimento original funciona

### Comprovado [F]
| Camada | Evidência |
|---|---|
| Widget/Plugin | Plugin Flutter `mobile_scanner` 7.x (`dev.steenbakker.mobile_scanner`), canais `method/event/deviceOrientation`; `autoZoom`, `initialZoom`, `invertImage`, `cameraResolution` no `start` |
| Câmera | CameraX (`androidx.camera.camera2`, `core`; `libimage_processing_util_jni.so`, `libsurface_util_jni.so`) |
| Reconhecimento | ML Kit Barcode **bundled** (`BarcodeRegistrar`, `ThickBarcodeScannerCreator`, `libbarhopper_v3.so`, modelos `barcode_ssd_mobilenet_v1_dmp25_quant`, `oned_feature_extractor_mobile`, `oned_auto_regressor_mobile`) → **offline, sem Play Services** |
| Controles do plugin | `start/stop/pause/setScale/resetScale/updateScanWindow/analyzeImage`, lanterna (`torch`, `TorchState`), `speed` ∈ {NO_DUPLICATES, NORMAL, UNRESTRICTED} |
| UI própria (nomes Dart) | `barcode_scan_page`, `BookBarcodeScanStateNotifier` (`initMobileScanner`, `disposeMobileScanner`, `_onBarcodeListen`, `_onTapBarcode`), `BarcodeScanBoxWidget` (animada), `BarcodeEdgePainter` (CustomPainter) |
| Strings | `barcodeScanning` = "Scanning barcodes..."; permissão de câmera cita "barcode recognition"; `books.addMenu.barcode` = "By barcode"; `errorSearchBook`, `errorNetwork` |
| Busca por ISBN | `SearchNewBookIsbnUseCase`, `searchIsbn`; Google Books `volumes` + OpenAPIs + crawlers (não reproduzir) |
| Configuração | `book_add_methods` = `[search, barcode, input]` (usuário liga/desliga) |

### Hipóteses [H]
1. Controller com `formats` restritos (provável EAN-13, possivelmente EAN-8/UPC-A) — **não comprovado**.
2. `_onBarcodeListen` filtra/valida (via `IsbnUtil`) e `_onTapBarcode` permite **toque no contorno** desenhado pelo `BarcodeEdgePainter` — **conflita** com um fluxo 100 % automático; **conflito aberto**.
3. A "Silent Camera" do OCR é sobre `mobile_scanner`/CameraX (não existe plugin `camera`).
4. `isbn_smart_store` é um cache ISBN → resultado.

### Lacunas [L]
Formatos/velocidade/`scanWindow`/timeout exatos; política de confirmação (automática × toque); comportamento com não-ISBN; mensagens de erro do leitor; animação e posição exata da caixa. Recuperáveis por: (a) blutter (adiado, GitHub fora de escopo), (b) **gravação de tela do usuário** (pedida).

## 2. O que preservar conceitualmente
Câmera ao vivo + caixa de enquadramento animada + contorno do código + lanterna + zoom + leitura 100 % **offline** no aparelho + busca bibliográfica desacoplada da leitura + entrada manual como alternativa + configuração para esconder o método.

## 3. Alternativas independentes para o reconhecimento
| # | Alternativa | Prós | Contras |
|---|---|---|---|
| A | `mobile_scanner` 7.4.x (CameraX + ML Kit bundled) | Mesma pilha do original (fidelidade de comportamento); offline; mantido; zoom/torch/scanWindow/analyzeImage prontos; EAN-13 de 1D robusto (DL + clássicos) | Dependência de modelo Google; falsos positivos possíveis → exige validação própria; APK +≈ 5 MB por ABI |
| B | `camera` + `google_mlkit_barcode_scanning` | Controle do pipeline de frames | Muito mais código; mesma engine; pior manutenção do ciclo de vida |
| C | ZXing-C++ via FFI (`flutter_zxing`) | Independente do Google; ótimo p/ EAN | Build NDK/CMake; mais lento sem tuning; pouca manutenção |
| D | **A + fallbacks**: foto estática (`analyzeImage`, galeria), digitação manual com validação, consenso de leituras | Cobre códigos danificados/baixa luz | Mais telas |

**Proposta (a validar):** A como motor primário, D como cobertura; módulo ISBN **isolável** (`isbn_core`: Dart puro — validação, normalização, ISBN-10↔13, política de consenso) para ser testável sem câmera; C só como plano B se os testes físicos mostrarem falhas sistemáticas.

## 4. Riscos
- **Leitura ≠ ISBN:** qualquer EAN/UPC/QR é detectado. Prefixo 978/979 + dígito verificador; rejeitar 977 (ISSN), 979-0 (ISMN), UPC.
- **Falso positivo com checksum válido** (≈ 1/10 das leituras erradas passam): exigir **consenso** (N leituras idênticas em janela curta) + opcionalmente confirmação visual do resultado antes de gravar.
- **Códigos suplementares (EAN-5 de preço)** ao lado do EAN-13: ignorar.
- **Ciclo de vida da câmera:** pause/resume, permissão negada permanente, câmera ocupada, rotação, flash em aparelhos sem lanterna.
- **Dispositivos reais:** foco em modelos de baixo custo, ISO alto, reflexo em capas plastificadas — **não testável neste ambiente** (sem aparelho).
- **Provedores:** Google Books sem chave → 429 (observado); Open Library sem cobertura de edições recentes/PT-BR; ausência de capa.
- **Tempo/consumo:** `speed` NORMAL vs UNRESTRICTED; `autoZoom` para códigos pequenos.

## 5. Como garantir confiabilidade (plano)
1. `isbn_core` com testes exaustivos (vetores 978/979, ISBN-10 com 'X', ruído, espaços/hífens, inválidos).
2. Tela interna **"Diagnóstico do leitor"** (build de teste): mostra e exporta log por frame (formato, rawValue, latência, estado do consenso, torch/zoom) para que os testes do usuário em aparelho **gerem evidência objetiva**.
3. Teste de decodificação com **imagens sintéticas** de EAN-13 degradadas (rotação, blur, ruído, contraste) usando `analyzeImage` num aparelho/emulador — neste contêiner só valida-se a camada Dart.
4. Matriz de testes físicos (§5.7 do pedido) executada pelo usuário com o APK; resultados registrados em `docs/testes/`.

## 6. Questões para o Advisor (Consulta 2)
1. A conclusão "original = mobile_scanner + ML Kit bundled" é suficientemente comprovada? Que alternativa de interpretação estou ignorando?
2. Conflito `_onTapBarcode` × fluxo automático: como decidir sem o registro de tela? Projetar o leitor para suportar **ambos** (auto-aceite com consenso + toque no contorno) ou apostar em um?
3. A estratégia de consenso (N leituras idênticas) e os filtros de prefixo são adequados? Qual N/janela?
4. Dado que não há aparelho nesta sessão, como estruturar a "prova de conceito" para ela ser honesta e útil?
5. Vale incluir ZXing-C++ como segundo motor desde já, ou só após evidência física?
