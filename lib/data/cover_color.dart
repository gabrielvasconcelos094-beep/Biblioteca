import 'dart:async';
import 'dart:io';

import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';

import 'cover_store.dart';
import 'library_store.dart';

/// Cor predominante de uma imagem RGBA pequena, com peso dobrado na borda (a
/// lombada de um livro costuma continuar o fundo da capa).
int dominantArgb(Uint8List rgba, int width, int height) {
  // histograma grosseiro: 16 níveis por canal
  final weight = <int, int>{};
  final sum = <int, List<int>>{};
  for (var y = 0; y < height; y++) {
    for (var x = 0; x < width; x++) {
      final i = (y * width + x) * 4;
      final r = rgba[i], g = rgba[i + 1], b = rgba[i + 2];
      if (rgba[i + 3] < 128) continue;
      final edge = x <= 1 || x >= width - 2 || y <= 1 || y >= height - 2;
      final w = edge ? 2 : 1;
      final k = (r >> 4) << 8 | (g >> 4) << 4 | (b >> 4);
      weight[k] = (weight[k] ?? 0) + w;
      final t = sum[k] ??= [0, 0, 0];
      t[0] += r * w;
      t[1] += g * w;
      t[2] += b * w;
    }
  }
  if (weight.isEmpty) return 0xFF6B6B6B;
  // soma os vizinhos: um degradê não pode perder para uma mancha chapada menor
  int near(int k) {
    var n = 0;
    for (var dr = -1; dr <= 1; dr++) {
      for (var dg = -1; dg <= 1; dg++) {
        for (var db = -1; db <= 1; db++) {
          final r = (k >> 8) + dr, g = (k >> 4 & 15) + dg, b = (k & 15) + db;
          if (r < 0 || g < 0 || b < 0 || r > 15 || g > 15 || b > 15) continue;
          n += weight[r << 8 | g << 4 | b] ?? 0;
        }
      }
    }
    return n;
  }

  var best = weight.keys.first;
  var bestScore = -1;
  for (final k in weight.keys) {
    final score = near(k) * 4 + weight[k]!;
    if (score > bestScore) {
      best = k;
      bestScore = score;
    }
  }
  final w = weight[best]!, t = sum[best]!;
  return 0xFF000000 | (t[0] ~/ w) << 16 | (t[1] ~/ w) << 8 | (t[2] ~/ w);
}

/// Lê a capa em miniatura e devolve sua cor, ou `null` se não abrir.
Future<int?> coverColorOf(File f) async {
  try {
    final buffer = await ui.ImmutableBuffer.fromUint8List(await f.readAsBytes());
    final codec = await ui.instantiateImageCodecFromBuffer(buffer, targetWidth: 20, targetHeight: 30);
    final image = (await codec.getNextFrame()).image;
    final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    final argb = data == null ? null : dominantArgb(data.buffer.asUint8List(), image.width, image.height);
    image.dispose();
    codec.dispose();
    return argb;
  } on Object {
    return null;
  }
}

/// Calcula em segundo plano a cor das capas que ainda não têm (lombadas da
/// estante e cabeçalho da ficha). Em lotes, para não disputar com a tela.
class CoverColorWorker {
  final LibraryStore store;
  final CoverStore covers;
  CoverColorWorker(this.store, this.covers);

  bool _running = false;
  bool _disposed = false;
  final _failed = <String>{};

  void start() {
    store.addListener(_kick);
    _kick();
  }

  void dispose() {
    _disposed = true;
    store.removeListener(_kick);
  }

  void _kick() => unawaited(run());

  @visibleForTesting
  Future<void> run() async {
    if (_running || _disposed) return;
    _running = true;
    try {
      while (!_disposed) {
        final todo = [
          for (final b in store.snap.books)
            if (b.coverFile != null && b.coverColor == null && !_failed.contains(b.coverFile)) b,
        ].take(12).toList();
        if (todo.isEmpty) return;
        final found = <int, int>{};
        for (final b in todo) {
          final c = await coverColorOf(covers.resolve(b.coverFile!));
          c == null ? _failed.add(b.coverFile!) : found[b.id] = c;
        }
        if (_disposed) return;
        if (found.isNotEmpty) {
          await store.setCoverColors(found);
          await store.reload();
        }
      }
    } finally {
      _running = false;
    }
  }
}
