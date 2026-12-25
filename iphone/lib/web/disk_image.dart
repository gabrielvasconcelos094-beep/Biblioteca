import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import 'io.dart';

/// `Image.file`, para arquivos do navegador.
Widget diskImage(
  File file, {
  Key? key,
  int? cacheWidth,
  BoxFit? fit,
  String? semanticLabel,
  bool gaplessPlayback = false,
  ImageErrorWidgetBuilder? errorBuilder,
}) =>
    Image(
      key: key,
      image: ResizeImage.resizeIfNeeded(cacheWidth, null, DiskImage(file.path)),
      fit: fit,
      semanticLabel: semanticLabel,
      gaplessPlayback: gaplessPlayback,
      errorBuilder: errorBuilder,
    );

@immutable
class DiskImage extends ImageProvider<DiskImage> {
  final String path;
  const DiskImage(this.path);

  @override
  Future<DiskImage> obtainKey(ImageConfiguration configuration) => SynchronousFuture(this);

  @override
  ImageStreamCompleter loadImage(DiskImage key, ImageDecoderCallback decode) =>
      MultiFrameImageStreamCompleter(codec: _load(key, decode), scale: 1, debugLabel: path);

  Future<ui.Codec> _load(DiskImage key, ImageDecoderCallback decode) async {
    try {
      return await decode(await ui.ImmutableBuffer.fromUint8List(await File(path).readAsBytes()));
    } on Object {
      // Quem falhou não fica na memória: a capa pode chegar depois.
      Future.microtask(() => PaintingBinding.instance.imageCache.evict(key));
      rethrow;
    }
  }

  @override
  bool operator ==(Object other) => other is DiskImage && other.path == path;
  @override
  int get hashCode => path.hashCode;
}
