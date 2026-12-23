import 'dart:async';

import 'package:app_settings/app_settings.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:isbn_core/isbn_core.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:provider/provider.dart';

import '../../core/prefs.dart';
import '../../core/theme.dart';
import '../../data/library_store.dart';
import '../../services/device.dart';
import '../add_book/manual_isbn_dialog.dart';
import '../add_book/messages.dart';
import '../../domain/shelf_label.dart';
import '../diagnostics/diagnostic_log.dart';
import 'printed_isbn.dart';
import 'scan_box.dart';

/// O que o leitor faz depois que a tela tratou um ISBN.
enum ScanNext {
  /// A tela se fechou (ou vai se fechar): não ler mais nada.
  stop,

  /// Voltar a procurar outro livro.
  again,

  /// O mesmo, em série: a moldura fica verde por um instante, sem parar a câmera.
  hold,
}

class ScanReply {
  final ScanNext next;

  /// Aviso passageiro sob a moldura.
  final String? message;
  const ScanReply(this.next, [this.message]);
}

/// A câmera do leitor de ISBN: moldura, lanterna, zoom, avisos e digitação.
/// Quem usa decide o que fazer com cada código confirmado em [onIsbn].
///
/// Motor: mobile_scanner 7.4.x (CameraX + ML Kit Barcode embutido — a mesma
/// pilha do original, comprovada por tamanho idêntico de libbarhopper_v3.so e
/// dos modelos .tflite). Só EAN-13; consenso e validação vivem em `isbn_core`.
class IsbnScanner extends StatefulWidget {
  final String title;

  /// O que a tela diz enquanto procura.
  final String idle;
  final Future<ScanReply> Function(Isbn13 isbn) onIsbn;

  /// Em série a câmera não para entre um livro e outro.
  final bool series;

  /// Ocupa a parte de baixo, sob o zoom (na leitura em série, os livros lidos).
  final Widget? tray;
  final VoidCallback? onClose;

  /// Etiqueta de prateleira lida ("SA-A1"). Nulo = o leitor nem procura QR.
  final Future<ScanReply> Function(String code)? onShelf;

  /// O que dizer quando a leitura demora; o padrão fala do código do livro.
  final String? hint;
  const IsbnScanner({
    super.key,
    this.title = 'Lendo códigos de barras…',
    this.idle = 'Aponte para o código de barras do livro (978… / 979…)',
    required this.onIsbn,
    this.series = false,
    this.tray,
    this.onClose,
    this.onShelf,
    this.hint,
  });

  @override
  State<IsbnScanner> createState() => IsbnScannerState();
}

class IsbnScannerState extends State<IsbnScanner> with WidgetsBindingObserver {
  late final MobileScannerController _controller = MobileScannerController(
    // autoStart padrão (true): o widget inicia a câmera sozinho. Só chamamos
    // start() manualmente para RETOMAR depois de pause()/erro.
    // O QR das etiquetas só entra onde é esperado: no cadastro, o ML Kit procura
    // apenas o código do livro.
    formats: [BarcodeFormat.ean13, if (widget.onShelf != null) BarcodeFormat.qrCode],
    detectionSpeed: DetectionSpeed.normal, // NÃO noDuplicates: o consenso precisa repetir
    detectionTimeoutMs: _frameGapMs,
    // Explícito para não depender do padrão do plugin: um EAN-13 pequeno precisa
    // de resolução para as barras finas não se fundirem.
    cameraResolution: const Size(1920, 1080),
    // O ML Kit sugere aproximar quando o código aparece pequeno demais.
    autoZoom: true,
    facing: CameraFacing.back,
    returnImage: false,
  );

  /// Pausa mínima entre quadros analisados.
  static const _frameGapMs = 120;

  final ScanSession _session = ScanSession(now: DateTime.now());
  final _log = DiagnosticLog.instance;
  Timer? _tickTimer;
  bool _wasRunning = false;
  Timer? _clearTimer;
  bool _starting = false;
  bool _busy = false; // a tela está tratando um código: ignorar leituras
  DateTime? _greenUntil;
  bool _hint = false;
  bool _broken = false; // a câmera não abriu: some tudo o que é de mirar
  bool _waiting = false; // a câmera ainda é de outro leitor
  int _turn = 0;
  Timer? _turnTimer;
  bool _toldStill = false; // já avisou que o livro na frente foi lido
  ScanBoxState _boxState = ScanBoxState.searching;
  String? _message;
  DateTime? _startedAt;
  DateTime? _firstDetectionAt;
  int _detections = 0;
  String? _lastRaw;
  String? _label; // última etiqueta de prateleira lida, e quando foi vista
  DateTime? _labelAt;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
    _log.add('session_start', {
      'formats': ['ean13', if (widget.onShelf != null) 'qr'],
      'speed': 'normal',
      'timeout_ms': _frameGapMs,
      'consensus': '${_session.config.consensusCount}/${_session.config.consensusWindow.inMilliseconds}ms'
          ' ou 1 em ${_session.config.soloAfter.inMilliseconds}ms',
    });
    _controller.addListener(_onCameraState);
    _tickTimer = Timer.periodic(const Duration(milliseconds: 200), (_) => _tick());
  }

  /// A dica "não consegui ler" conta a partir da câmera ABERTA: o tempo no
  /// pedido de permissão ou iniciando não é falha de leitura.
  void _onCameraState() {
    if (_controller.value.isStarting) return;
    final error = _controller.value.error?.errorCode;
    // Um leitor que acabou de fechar ainda segura a câmera: espera a vez.
    _waiting = _turn < 20 &&
        (error == MobileScannerErrorCode.controllerAlreadyInitialized || error == MobileScannerErrorCode.controllerInitializing);
    if (_waiting) {
      _turn++;
      _turnTimer?.cancel();
      _turnTimer = Timer(const Duration(milliseconds: 150), _start);
    }
    final broken = error != null && !_waiting;
    if (broken != _broken) {
      _broken = broken;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) setState(() {});
      });
    }
    final running = _controller.value.isRunning;
    if (running == _wasRunning) return;
    _wasRunning = running;
    if (running) {
      _startedAt ??= DateTime.now();
      _session.restartHint(DateTime.now());
      _log.add('camera_running', {'size': '${_controller.value.size.width.round()}x${_controller.value.size.height.round()}'});
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _tickTimer?.cancel();
    _clearTimer?.cancel();
    _turnTimer?.cancel();
    _controller.removeListener(_onCameraState);
    SystemChrome.setPreferredOrientations(DeviceOrientation.values);
    unawaited(_controller.dispose());
    super.dispose();
  }

  Future<void> _start() async {
    // Quem já saiu da tela não reabre a câmera: ela pode ser do próximo leitor.
    if (!mounted || !(ModalRoute.of(context)?.isActive ?? true)) return;
    if (_starting || _controller.value.isRunning || _controller.value.isStarting) return;
    _starting = true;
    _startedAt = DateTime.now();
    _firstDetectionAt = null;
    try {
      await _controller.start();
      _log.add('camera_started', {
        'ms': DateTime.now().difference(_startedAt!).inMilliseconds,
        'zoom': _controller.value.zoomScale,
      });
    } on MobileScannerException catch (e) {
      _log.add('camera_error', {'code': e.errorCode.name, 'detail': e.errorDetails?.message});
    } finally {
      _starting = false;
      if (mounted) setState(() {});
    }
  }

  /// Plugin trata pause/resume (`useAppLifecycleState`); aqui só retomamos
  /// após o usuário voltar das configurações com a permissão concedida.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed &&
        !_busy &&
        _controller.value.error?.errorCode == MobileScannerErrorCode.permissionDenied) {
      _log.add('resume_after_permission');
      unawaited(_start());
    }
  }

  /// 5×/s: conclui a leitura única que ninguém contradisse, tira o "Segure
  /// firme…" quando a leitura se perde e mostra a dica na hora certa.
  void _tick() {
    if (_busy || !_controller.value.isRunning) return;
    final now = DateTime.now();
    if (_greenUntil != null && now.isBefore(_greenUntil!)) return;
    final ev = _session.onTick(now);
    if (ev is ScanAccepted) {
      _onAccepted(ev.isbn, now, solo: true);
      return;
    }
    // Em série, quem ainda está trocando de livro não precisa ouvir isso logo.
    final still = _session.stillThere(now) > Duration(seconds: widget.series ? 6 : 2);
    if (still && !_toldStill) {
      _flash(widget.series ? 'Este já está na lista. Aponte para o próximo.' : 'Este livro já foi lido. Aponte para outro, ou afaste a câmera e volte.',
          d: const Duration(seconds: 5));
    }
    _toldStill = still;
    final box = _session.isReading(now) ? ScanBoxState.reading : ScanBoxState.searching;
    final show = _session.shouldShowHint(now);
    if (show == _hint && box == _boxState) return;
    if (show && !_hint) _log.add('hint_shown');
    setState(() {
      _hint = show;
      _boxState = box;
    });
  }

  void _flash(String text, {Duration d = const Duration(seconds: 2)}) {
    _clearTimer?.cancel();
    setState(() => _message = text);
    _clearTimer = Timer(d, () {
      if (mounted) setState(() => _message = null);
    });
  }

  void _onDetect(BarcodeCapture capture) {
    if (_busy) return;
    final now = DateTime.now();
    if (widget.onShelf != null) {
      for (final b in capture.barcodes) {
        final code = b.format == BarcodeFormat.qrCode ? shelfCodeIn(b.rawValue ?? '') : null;
        if (code != null) return _onLabel(code, now);
      }
    }
    final dets = <RawDetection>[
      for (final b in capture.barcodes)
        if (b.rawValue != null && b.format != BarcodeFormat.qrCode) RawDetection(b.rawValue!, format: b.format.name),
    ];
    if (dets.isEmpty) return;
    _firstDetectionAt ??= now;
    setState(() {
      _detections += dets.length;
      _lastRaw = dets.last.value;
    });
    final latency = _startedAt == null ? null : now.difference(_startedAt!).inMilliseconds;
    for (final d in dets) {
      _log.add('detect', {
        'value': d.value,
        'format': d.format,
        'since_start_ms': latency,
        'zoom': _controller.value.zoomScale,
        'torch': _controller.value.torchState.name,
      });
    }

    final ev = _session.onFrame(now, dets);
    switch (ev) {
      case null:
        break;
      case ScanProgress(:final isbn, :final count):
        _log.add('progress', {'isbn': isbn.value, 'count': count});
        if (_boxState != ScanBoxState.reading) setState(() => _boxState = ScanBoxState.reading);
      case ScanRejected(:final reason, :final raw):
        _log.add('rejected', {'raw': raw, 'reason': reason.name});
        _flash(rejectMessage(reason));
      case ScanAmbiguous(:final isbns):
        _log.add('ambiguous', {'isbns': isbns.map((e) => e.value).toList()});
        _flash('Há mais de um código no quadro. Enquadre só um livro.');
      case ScanAccepted(:final isbn):
        _onAccepted(isbn, now);
    }
  }

  void _onAccepted(Isbn13 isbn, DateTime now, {bool solo = false}) {
    final base = _startedAt ?? now;
    _log.add('accepted', {
      'isbn': isbn.value,
      if (solo) 'single_reading': true,
      'first_detection_ms': _firstDetectionAt?.difference(base).inMilliseconds,
      'accepted_ms': now.difference(base).inMilliseconds,
    });
    unawaited(_handleAccepted(isbn, 'camera'));
  }

  /// Etiqueta de prateleira: o QR se corrige sozinho, uma leitura basta. Vale de
  /// novo só depois de sair da frente da câmera.
  void _onLabel(String code, DateTime now) {
    final still = code == _label && now.difference(_labelAt!) < _session.release;
    _label = code;
    _labelAt = now;
    if (still) return;
    _log.add('shelf_label', {'code': code});
    unawaited(_handle('camera', () => widget.onShelf!(code), (now) => _labelAt = now));
  }

  /// O livro tratado quase sempre continua na frente da câmera: só vale de novo
  /// depois de sair do quadro.
  Future<void> _handleAccepted(Isbn13 isbn, String source) =>
      _handle(source, () => widget.onIsbn(isbn), (now) => _session.hold(isbn, now));

  /// Confirma a leitura, deixa a tela tratar e volta a procurar.
  Future<void> _handle(String source, Future<ScanReply> Function() act, void Function(DateTime) settle) async {
    if (_busy) return;
    _busy = true;
    final store = context.read<LibraryStore>();
    if (store.scannerHaptic) HapticFeedback.mediumImpact();
    if (source == 'camera' && store.scannerSound) unawaited(Device.beep());
    setState(() {
      _boxState = ScanBoxState.accepted;
      _hint = false;
    });
    if (source == 'camera' && !widget.series) await _controller.pause();
    if (!mounted) return;
    final reply = await act();
    _log.add('handled', {'next': reply.next.name});
    if (!mounted || reply.next == ScanNext.stop) return;
    final now = DateTime.now();
    if (reply.message != null) _flash(reply.message!);
    settle(now);
    if (reply.next == ScanNext.hold) {
      // A moldura fica verde por um instante: é a confirmação de cada livro.
      _greenUntil = now.add(const Duration(milliseconds: 700));
    } else {
      setState(() => _boxState = ScanBoxState.searching);
    }
    _busy = false;
    if (_controller.value.isRunning) return;
    await _start();
    if (!_busy) settle(DateTime.now()); // reabrir a câmera demora: conta daqui
  }

  /// Aviso passageiro sob a moldura.
  void say(String text) => _flash(text, d: const Duration(seconds: 4));

  /// Abre a digitação do ISBN e trata o número como se tivesse sido lido.
  Future<void> typeIsbn() async {
    if (_busy) return;
    final isbn = await showManualIsbnDialog(context);
    if (isbn == null || !mounted) return;
    _log.add('manual_isbn', {'isbn': isbn.value});
    await _handleAccepted(isbn, 'manual');
  }

  /// Livro sem código de barras: fotografa o número impresso.
  Future<void> photographIsbn() async {
    if (_busy) return;
    final isbn = await during(() => isbnFromPhoto(context));
    if (isbn == null || !mounted) return;
    _log.add('printed_isbn', {'isbn': isbn.value});
    await _handleAccepted(isbn, 'printed');
  }

  /// Para quem abre outra tela por cima (escolher um livro sem código, por
  /// exemplo): a câmera descansa e volta depois.
  Future<T> during<T>(Future<T> Function() other) async {
    _busy = true;
    await _controller.pause();
    try {
      return await other();
    } finally {
      _busy = false;
      if (mounted) {
        _session.restartHint(DateTime.now());
        await _start();
      }
    }
  }

  Rect _windowFor(Size size) {
    final w = size.width * 0.84;
    final h = w * (widget.series ? .44 : .52);
    return Rect.fromCenter(
      center: Offset(size.width / 2, size.height * (widget.series ? .31 : .40)),
      width: w,
      height: h,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: LayoutBuilder(builder: (context, c) {
        final window = _windowFor(Size(c.maxWidth, c.maxHeight));
        return Stack(fit: StackFit.expand, children: [
          // Tocar para focar não diz nada a quem ouve a tela; o aviso de erro, sim.
          ExcludeSemantics(
            excluding: !_broken,
            child: MobileScanner(
              controller: _controller,
              fit: BoxFit.cover,
              tapToFocus: true,
              onDetect: _onDetect,
              placeholderBuilder: (_) => const _Loading(),
              errorBuilder: (_, error) => _waiting
                  ? const _Loading()
                  : _CameraError(
                      error: error,
                      onRetry: () {
                        _turn = 0;
                        return _start();
                      },
                    ),
            ),
          ),
          if (!_broken) ...[
            ScanScrim(hole: window),
            Positioned.fromRect(rect: window, child: ScanBox(state: _boxState)),
          ],
          if (DiagnosticLog.showScannerHud)
          Positioned(
            left: 12,
            right: 12,
            top: MediaQuery.of(context).padding.top + 52,
            child: ValueListenableBuilder<MobileScannerState>(
              valueListenable: _controller,
              builder: (_, st, _) => Text(
                'câmera: ${st.error != null ? 'ERRO ${st.error!.errorCode.name}' : st.isRunning ? 'ativa' : st.isStarting ? 'iniciando' : 'parada'}'
                '  •  leituras: $_detections'
                '${_lastRaw == null ? '' : '  •  último: $_lastRaw'}',
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white54, fontSize: 11),
              ),
            ),
          ),
          // Positioned: num Stack "expand" um filho solto ocupa a tela toda e a
          // barra ia parar no meio, por cima do código de barras.
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: _TopBar(title: widget.title, controller: _controller, onClose: widget.onClose ?? () => Navigator.of(context).maybePop()),
          ),
          if (!_broken || _message != null) Positioned(
            left: 24,
            right: 24,
            top: window.bottom + 18,
            child: _StatusText(message: _message, hint: _hint ? widget.hint ?? _isbnHint : null, reading: _boxState == ScanBoxState.reading, idle: widget.idle),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: SafeArea(
              top: false,
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                // Ligado ao zoom real: o automático também move o controle.
                if (!_broken) Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: ValueListenableBuilder<MobileScannerState>(
                  valueListenable: _controller,
                  builder: (_, st, _) => Row(children: [
                    const Icon(Icons.zoom_out, color: Colors.white70),
                    Expanded(
                      child: Slider(
                        value: st.zoomScale.clamp(0.0, 1.0),
                        onChanged: st.isRunning ? (v) => unawaited(_controller.setZoomScale(v)) : null,
                        onChangeEnd: (v) => _log.add('zoom', {'value': v}),
                        activeColor: BibliotecaColors.secondary,
                        semanticFormatterCallback: (v) => 'Zoom ${(v * 100).round()}%',
                      ),
                    ),
                    const Icon(Icons.zoom_in, color: Colors.white70),
                  ]),
                  ),
                ),
                const SizedBox(height: 6),
                if (widget.tray != null)
                  widget.tray!
                else
                  Padding(
                    padding: const EdgeInsets.only(bottom: 28),
                    child: Wrap(alignment: WrapAlignment.center, spacing: 12, runSpacing: 8, children: [
                      FilledButton.icon(
                        onPressed: typeIsbn,
                        icon: const Icon(Icons.keyboard),
                        label: const Text('Digitar ISBN'),
                      ),
                      FilledButton.icon(
                        style: FilledButton.styleFrom(backgroundColor: Colors.white24, foregroundColor: Colors.white),
                        onPressed: photographIsbn,
                        icon: const Icon(Icons.document_scanner_outlined),
                        label: const Text('Número impresso'),
                      ),
                    ]),
                  ),
              ]),
            ),
          ),
        ]);
      }),
    );
  }
}

class _Loading extends StatelessWidget {
  const _Loading();
  @override
  Widget build(BuildContext context) => const ColoredBox(
        color: Colors.black,
        child: Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            CircularProgressIndicator(color: Colors.white),
            SizedBox(height: 14),
            Text('Iniciando a câmera…', style: TextStyle(color: Colors.white70)),
          ]),
        ),
      );
}

class _TopBar extends StatelessWidget {
  final String title;
  final MobileScannerController controller;
  final VoidCallback onClose;
  const _TopBar({required this.title, required this.controller, required this.onClose});

  @override
  Widget build(BuildContext context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          child: Row(children: [
            IconButton(
              onPressed: onClose,
              icon: const Icon(Icons.close, color: Colors.white),
              tooltip: 'Fechar',
            ),
            Expanded(
              child: Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w600),
              ),
            ),
            ValueListenableBuilder<MobileScannerState>(
              valueListenable: controller,
              builder: (_, s, _) {
                final unavailable = s.torchState == TorchState.unavailable;
                return IconButton(
                  onPressed: unavailable ? null : () => controller.toggleTorch(),
                  tooltip: unavailable ? 'Lanterna indisponível' : 'Lanterna',
                  icon: Icon(
                    s.torchState == TorchState.on ? Icons.flash_on : Icons.flash_off,
                    color: unavailable
                        ? Colors.white24
                        : (s.torchState == TorchState.on
                            ? BibliotecaColors.secondary
                            : Colors.white),
                  ),
                );
              },
            ),
          ]),
        ),
      );
}

const _isbnHint = 'Não consegui ler. Ligue a lanterna, afaste e aproxime o livro. '
    'Sem código de barras? Digite ou fotografe o número.';

class _StatusText extends StatelessWidget {
  final String? message;
  final String? hint;
  final bool reading;
  final String idle;
  const _StatusText({this.message, this.hint, required this.reading, required this.idle});
  @override
  Widget build(BuildContext context) {
    String text;
    var emphasize = false;
    if (message != null) {
      text = message!;
      emphasize = true;
    } else if (reading) {
      text = 'Segure firme…';
    } else if (hint != null) {
      text = hint!;
      emphasize = true;
    } else {
      text = idle;
    }
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 180),
      child: Container(
        key: ValueKey(text),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: emphasize ? BibliotecaColors.secondary : Colors.black45,
          borderRadius: BorderRadius.circular(16),
        ),
        // Os avisos são ditos na hora pelo leitor de tela; "Segure firme" vai e
        // volta demais para isso.
        child: Semantics(
          liveRegion: emphasize,
          child: Text(
            text,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: emphasize ? Colors.black : Colors.white,
              fontWeight: emphasize ? FontWeight.w600 : FontWeight.w400,
            ),
          ),
        ),
      ),
    );
  }
}

/// Erros de câmera tipados: permissão, aparelho sem câmera, câmera ocupada…
class _CameraError extends StatelessWidget {
  final MobileScannerException error;
  final Future<void> Function() onRetry;
  const _CameraError({required this.error, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    final denied = error.errorCode == MobileScannerErrorCode.permissionDenied;
    final unsupported = error.errorCode == MobileScannerErrorCode.unsupported;
    final title = denied
        ? 'Permissão da câmera negada'
        : unsupported
            ? 'Este aparelho não tem câmera utilizável'
            : 'Não foi possível abrir a câmera';
    final body = denied
        ? 'Para ler o código de barras do livro, permita o uso da câmera nas '
            'configurações. Você também pode digitar o ISBN.'
        : unsupported
            ? 'Você ainda pode cadastrar digitando o ISBN.'
            : 'A câmera pode estar em uso por outro app. Feche-o e tente de novo.\n'
                '(${error.errorCode.name})';
    // Escuro como o resto do leitor: os botões de baixo continuam valendo.
    return ColoredBox(
      color: const Color(0xFF1C1A18),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            const Icon(Icons.no_photography, size: 56, color: Colors.white54),
            const SizedBox(height: 16),
            Text(title,
                textAlign: TextAlign.center,
                style: context.display(const TextStyle(fontSize: 22, fontWeight: FontWeight.w600, color: Colors.white))),
            const SizedBox(height: 10),
            Text(body, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white70, height: 1.4)),
            const SizedBox(height: 22),
            if (denied)
              FilledButton(
                onPressed: () => AppSettings.openAppSettings(type: AppSettingsType.settings),
                child: const Text('Abrir configurações'),
              ),
            if (!unsupported) ...[
              const SizedBox(height: 8),
              OutlinedButton(
                style: OutlinedButton.styleFrom(foregroundColor: Colors.white, side: const BorderSide(color: Colors.white38)),
                onPressed: onRetry,
                child: const Text('Tentar de novo'),
              ),
            ],
          ]),
        ),
      ),
    );
  }
}
