import 'dart:async';
import 'dart:js_interop';
import 'dart:typed_data';

import 'package:flutter/widgets.dart';

import 'io.dart';

/// O que só a página sabe fazer (ver web/biblio.js).
@JS('biblio')
external _Page get _page;

extension type _Page._(JSObject _) implements JSObject {
  external JSPromise<JSBoolean> own();
  external void persist();
  external void reload();
  external JSArray<JSNumber> insets();
  external set onInsets(JSFunction? f);
  external JSPromise<JSBoolean> share(JSArray<_Item> files, String text, String title);
  external JSPromise<JSUint8Array?> pick();
  external bool openUrl(String url);
  external JSPromise<JSString?> askScript(String url);
  external void keepOn(bool on);
  external void beep();
  external JSPromise<JSArray<JSString>> barcodes(String url);
  external JSPromise<_Words?> read(String url);
  external bool cameraStuck();
}

extension type _Item._(JSObject _) implements JSObject {
  external factory _Item({String name, String type, JSUint8Array bytes});
}

extension type _Words._(JSObject _) implements JSObject {
  external int get width;
  external int get height;
  external JSArray<JSString> get words;
  external JSArray<JSNumber> get boxes;
}

abstract final class WebPage {
  /// Abre o armazenamento. Falso = o Biblio já está aberto em outra aba, e a página
  /// já avisou.
  static Future<bool> start() async {
    if (!(await _page.own().toDart).toDart) return false;
    await Disk.open();
    // Com a ligação perdida, nada mais seria gravado: recomeça daqui.
    Disk.onLost = () => _page.reload();
    _page.persist();
    return true;
  }

  static String _type(String name) => switch (name.split('.').last.toLowerCase()) {
        'png' => 'image/png',
        'pdf' => 'application/pdf',
        'zip' => 'application/zip',
        'csv' => 'text/csv',
        'json' => 'application/json',
        _ => 'text/plain',
      };

  /// Abre o compartilhar do iPhone, que também salva em Arquivos ou nas Fotos e
  /// imprime. Falso = a pessoa desistiu.
  static Future<bool> share({Map<String, Uint8List> files = const {}, String? text, String? title}) async =>
      (await _page
              .share([for (final e in files.entries) _Item(name: e.key, type: _type(e.key), bytes: e.value.toJS)].toJS, text ?? '', title ?? '')
              .toDart)
          .toDart;

  static Future<Uint8List?> pick() async => (await _page.pick().toDart)?.toDart;

  static bool openUrl(String url) => _page.openUrl(url);

  /// O que um endereço que só responde como script disse, em JSON. O endereço deve
  /// chamar a função `biblioOuve`. Nulo = não respondeu.
  static Future<String?> askScript(Uri url) async => (await _page.askScript('$url').toDart)?.toDart;
  static void keepOn(bool on) => _page.keepOn(on);
  static void beep() => _page.beep();

  /// Códigos de barras e QR de uma foto.
  static Future<List<String>> barcodes(String path) async => [for (final c in (await _page.barcodes(path).toDart).toDart) c.toDart];

  static Future<Map<Object?, Object?>?> readText(String path) async {
    final r = await _page.read(path).toDart;
    if (r == null) return null;
    return {
      'width': r.width,
      'height': r.height,
      'words': [for (final w in r.words.toDart) w.toDart],
      'boxes': [for (final n in r.boxes.toDart) n.toDartInt],
    };
  }

  /// A imagem da câmera congelou ou ficou preta (acontece no iPhone ao voltar de
  /// outro app).
  static bool get cameraStuck => _page.cameraStuck();
}

/// Relógio em cima e barra de início embaixo: o Flutter não os conhece na web, e
/// sem isto os botões ficariam sob eles.
class SafeEdges extends StatefulWidget {
  final Widget child;
  const SafeEdges({super.key, required this.child});
  @override
  State<SafeEdges> createState() => _SafeEdgesState();
}

class _SafeEdgesState extends State<SafeEdges> {
  late EdgeInsets _edges = _read();

  static EdgeInsets _read() {
    final [t, r, b, l] = [for (final n in _page.insets().toDart) n.toDartDouble];
    return EdgeInsets.fromLTRB(l, t, r, b);
  }

  @override
  void initState() {
    super.initState();
    _page.onInsets = (() {
      if (mounted) setState(() => _edges = _read());
    }).toJS;
  }

  @override
  void dispose() {
    _page.onInsets = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final m = MediaQuery.of(context);
    final keyboard = m.viewInsets.bottom;
    return MediaQuery(
      data: m.copyWith(
        viewPadding: _edges,
        // Com o teclado aberto, a barra de baixo está sob ele.
        padding: _edges.copyWith(bottom: (_edges.bottom - keyboard).clamp(0, double.infinity)),
      ),
      child: widget.child,
    );
  }
}
