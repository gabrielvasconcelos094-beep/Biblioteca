// Câmera de mentira para os testes: entrega ao leitor os códigos que o teste
// manda, pelo mesmo caminho do plugin (a imagem é um verso de livro desenhado).
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
// ignore: implementation_imports
import 'package:mobile_scanner/src/mobile_scanner_platform_interface.dart';
// ignore: implementation_imports
import 'package:mobile_scanner/src/mobile_scanner_view_attributes.dart';
// ignore: implementation_imports
import 'package:mobile_scanner/src/objects/start_options.dart';

class FakeCamera extends MobileScannerPlatform {
  final _codes = StreamController<BarcodeCapture?>.broadcast();
  final _torch = StreamController<TorchState>.broadcast();
  final _zoom = StreamController<double>.broadcast();
  bool running = false;
  int starts = 0;
  double zoom = 0;
  TorchState torch = TorchState.off;

  /// Falha ao abrir (permissão negada, por exemplo).
  MobileScannerErrorCode? failure;

  static FakeCamera install() {
    final c = FakeCamera();
    MobileScannerPlatform.instance = c;
    // ignore: invalid_use_of_visible_for_testing_member
    MobileScannerController.resetPlatformSessionOwner();
    return c;
  }

  /// Um quadro com estes códigos.
  void see(List<String> codes, {BarcodeFormat format = BarcodeFormat.ean13}) {
    if (running) _codes.add(BarcodeCapture(barcodes: [for (final c in codes) Barcode(rawValue: c, format: format)]));
  }

  @override
  Stream<BarcodeCapture?> get barcodesStream => _codes.stream;
  @override
  Stream<TorchState> get torchStateStream => _torch.stream;
  @override
  Stream<double> get zoomScaleStateStream => _zoom.stream;

  @override
  Future<MobileScannerViewAttributes> start(StartOptions startOptions) async {
    if (failure case final f?) throw MobileScannerException(errorCode: f);
    // Como no plugin: enquanto um leitor a segura, outro não abre a câmera.
    if (running) throw const MobileScannerException(errorCode: MobileScannerErrorCode.controllerAlreadyInitialized);
    starts++;
    running = true;
    scheduleMicrotask(() => _zoom.add(zoom));
    return MobileScannerViewAttributes(
        cameraDirection: CameraFacing.back, currentTorchMode: torch, size: const Size(1080, 1920), numberOfCameras: 1);
  }

  @override
  Future<void> stop() async => running = false;
  @override
  Future<void> pause() async => running = false;
  @override
  Future<void> dispose() async => running = false;
  @override
  Future<void> updateScanWindow(Rect? window) async {}
  @override
  Future<void> setFocusPoint(Offset position) async {}
  @override
  Future<void> resetZoomScale() => setZoomScale(0);
  @override
  Future<void> setZoomScale(double zoomScale) async => _zoom.add(zoom = zoomScale);
  @override
  Future<void> toggleTorch() async => _torch.add(torch = torch == TorchState.on ? TorchState.off : TorchState.on);
  @override
  Future<Set<CameraLensType>> getSupportedLenses({CameraFacing? facing}) async => {CameraLensType.any};

  @override
  Widget buildCameraView() => const CustomPaint(painter: _BackCover(), size: Size.infinite);
}

class _BackCover extends CustomPainter {
  const _BackCover();
  @override
  void paint(Canvas canvas, Size s) {
    canvas.drawRect(Offset.zero & s, Paint()..color = const Color(0xFF6B5B4B));
    final book = Rect.fromLTWH(s.width * .08, s.height * .04, s.width * .84, s.height * .62);
    canvas.drawRect(book, Paint()..color = const Color(0xFFE9DFC9));
    final label = Rect.fromCenter(center: Offset(s.width / 2, s.height * .31), width: s.width * .5, height: s.width * .28);
    canvas.drawRect(label, Paint()..color = Colors.white);
    var x = label.left + 12;
    for (var i = 0; x < label.right - 12; i++) {
      final w = const [2.0, 4.0, 2.0, 6.0, 3.0, 2.0, 5.0][i % 7] * s.width / 1080;
      if (i.isEven) canvas.drawRect(Rect.fromLTWH(x, label.top + 10, w, label.height - 26), Paint()..color = Colors.black);
      x += w + 1.5 * s.width / 1080;
    }
  }

  @override
  bool shouldRepaint(_BackCover oldDelegate) => false;
}
