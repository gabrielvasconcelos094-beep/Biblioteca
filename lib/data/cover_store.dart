import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:image/image.dart' as img;
import 'package:path/path.dart' as p;

/// Uma imagem de capa já validada (bytes + dimensões lidas do cabeçalho).
/// É exatamente isto que aparece na prévia e que vai para o disco.
@immutable
class CoverImageData {
  final Uint8List bytes;
  final int width;
  final int height;

  /// `jpg`, `png`, `gif` ou `webp`.
  final String ext;

  /// URL de origem (ou `null` para foto/arquivo do aparelho).
  final String? source;

  const CoverImageData(this.bytes, this.width, this.height, this.ext, {this.source});

  /// Rótulo curto para a grade de escolha ("Google Books · 800×1200").
  String get sourceLabel {
    final s = source;
    if (s == null) return 'Do aparelho';
    final host = Uri.tryParse(s)?.host ?? '';
    if (host.contains('google')) return 'Google Books';
    if (host.contains('openlibrary')) return 'Open Library';
    if (host.contains('amazon')) return 'Amazon';
    if (host.contains('literaturaclassica')) return 'Clube de Literatura Clássica';
    if (host.contains('taglivros')) return 'TAG';
    if (host.contains('brasilapi') || host.contains('cbl')) return 'BrasilAPI';
    return host.isEmpty ? 'Link' : host.replaceFirst('www.', '');
  }

  /// Fingerprint barato para não mostrar a mesma capa duas vezes na grade.
  String get fingerprint {
    var h = 0;
    final step = bytes.length < 4096 ? 1 : bytes.length ~/ 2048;
    for (var i = 0; i < bytes.length; i += step) {
      h = (h * 31 + bytes[i]) & 0x3fffffff;
    }
    return '$width×$height:${bytes.length}:$h';
  }
}

/// Capas em ARQUIVO (nunca BLOB), com caminho RELATIVO no banco para sobreviver
/// a backup/restauração. Nome pelo id do livro (livro manual não tem ISBN e o
/// usuário pode trocar a capa), com sufixo de tempo para invalidar cache de imagem.
class CoverStore {
  final Directory root;
  final http.Client _client;
  CoverStore(this.root, this._client);

  static const fetchTimeout = Duration(seconds: 10);

  /// Menor lado aceitável: elimina o GIF 1×1 da Amazon, pixels de rastreio e
  /// miniaturas inúteis.
  static const minSide = 60;

  Directory get _dir => Directory(p.join(root.path, 'covers'));

  File resolve(String relative) => File(p.join(_dir.path, relative));

  // ── validação ────────────────────────────────────────────────────────────

  /// Lê formato e dimensões do cabeçalho e diz se serve como capa de livro.
  /// `null` = não é imagem conhecida, é minúscula ou tem proporção absurda
  /// (faixa/banner). Não confia só no tamanho em bytes nem no content-type.
  /// [strictRatio] = falso para link colado pelo usuário (ele sabe o que é).
  static CoverImageData? inspect(Uint8List bytes, {String? source, bool strictRatio = true}) {
    final info = _probe(bytes);
    if (info == null) return null;
    final (ext, w, h) = info;
    if (w < minSide || h < minSide) return null;
    final ratio = w / h;
    if (strictRatio && (ratio < .4 || ratio > 1.3)) return null;
    return CoverImageData(bytes, w, h, ext, source: source);
  }

  static (String, int, int)? _probe(Uint8List b) {
    if (b.length < 24) return null;
    int be16(int i) => (b[i] << 8) | b[i + 1];
    int le16(int i) => b[i] | (b[i + 1] << 8);
    int be32(int i) => (b[i] << 24) | (b[i + 1] << 16) | (b[i + 2] << 8) | b[i + 3];
    // PNG
    if (b[0] == 0x89 && b[1] == 0x50 && b[2] == 0x4E && b[3] == 0x47) {
      return ('png', be32(16), be32(20));
    }
    // GIF
    if (b[0] == 0x47 && b[1] == 0x49 && b[2] == 0x46) {
      return ('gif', le16(6), le16(8));
    }
    // WebP (RIFF....WEBP)
    if (b[0] == 0x52 && b[1] == 0x49 && b[2] == 0x46 && b[3] == 0x46 &&
        b[8] == 0x57 && b[9] == 0x45 && b[10] == 0x42 && b[11] == 0x50 && b.length >= 30) {
      final chunk = String.fromCharCodes(b.sublist(12, 16));
      if (chunk == 'VP8 ') return ('webp', le16(26) & 0x3fff, le16(28) & 0x3fff);
      if (chunk == 'VP8L') {
        final v = b[21] | (b[22] << 8) | (b[23] << 16) | (b[24] << 24);
        return ('webp', (v & 0x3fff) + 1, ((v >> 14) & 0x3fff) + 1);
      }
      if (chunk == 'VP8X') {
        final w = (b[24] | (b[25] << 8) | (b[26] << 16)) + 1;
        final h = (b[27] | (b[28] << 8) | (b[29] << 16)) + 1;
        return ('webp', w, h);
      }
      return null;
    }
    // JPEG: percorre os segmentos até um SOFn.
    if (b[0] == 0xFF && b[1] == 0xD8) {
      var i = 2;
      while (i + 9 < b.length) {
        if (b[i] != 0xFF) {
          i++;
          continue;
        }
        final marker = b[i + 1];
        if (marker == 0xFF) {
          i++;
          continue;
        }
        if (marker == 0xD8 || marker == 0x01 || (marker >= 0xD0 && marker <= 0xD7)) {
          i += 2;
          continue;
        }
        final len = be16(i + 2);
        final isSof = marker >= 0xC0 && marker <= 0xCF && marker != 0xC4 && marker != 0xC8 && marker != 0xCC;
        if (isSof) return ('jpg', be16(i + 7), be16(i + 5));
        if (len < 2) return null;
        i += 2 + len;
      }
    }
    return null;
  }

  // ── rede ─────────────────────────────────────────────────────────────────

  /// Baixa e valida UMA URL. `null` em 404, timeout, não-imagem ou placeholder.
  /// [onUnreachable] avisa quando o servidor nem respondeu (vale tentar depois).
  Future<CoverImageData?> fetch(String url, {bool strictRatio = true, void Function()? onUnreachable}) async {
    try {
      final uri = Uri.tryParse(url.trim());
      if (uri == null || !(uri.isScheme('https') || uri.isScheme('http'))) return null;
      // Cleartext é bloqueado no Android: tenta sempre https.
      final safe = uri.isScheme('http') ? uri.replace(scheme: 'https') : uri;
      final res = await _client.get(safe).timeout(fetchTimeout);
      if (res.statusCode != 200) return null;
      final type = (res.headers['content-type'] ?? '').toLowerCase();
      // Alguns servidores mandam octet-stream; aí decide o cabeçalho do arquivo.
      if (type.isNotEmpty && !type.startsWith('image/') && !type.contains('octet-stream')) return null;
      if (_corners(uri.fragment) case final q?) return await compute(_straighten, (res.bodyBytes, q, url));
      return inspect(res.bodyBytes, source: url, strictRatio: strictRatio);
    } on Object {
      onUnreachable?.call();
      return null;
    }
  }

  /// `#cantos=` no fim do endereço: a imagem é uma foto do livro, e a capa são estes
  /// quatro cantos dela, em milésimos (alto à esquerda, alto à direita, baixo à direita,
  /// baixo à esquerda).
  static List<double>? _corners(String fragment) {
    if (!fragment.startsWith('cantos=')) return null;
    final v = [for (final n in fragment.substring(7).split(',')) ?int.tryParse(n)];
    return v.length == 8 ? [for (final n in v) n / 1000] : null;
  }

  /// Primeira capa válida na ORDEM da lista. As URLs são consultadas em
  /// paralelo (não soma 10 s por URL ruim), mas a preferência é respeitada.
  /// [memo] evita baixar de novo a mesma URL quando a lista é recalculada
  /// (cada provedor que responde pode acrescentar candidatas).
  Future<CoverImageData?> fetchFirst(List<String> urls,
      {Map<String, Future<CoverImageData?>>? memo}) async {
    if (urls.isEmpty) return null;
    final futures = [for (final u in urls) memo == null ? fetch(u) : memo.putIfAbsent(u, () => fetch(u))];
    for (final f in futures) {
      final r = await f;
      if (r != null) return r;
    }
    return null;
  }

  /// Todas as capas válidas e distintas (para o usuário escolher).
  Future<List<CoverImageData>> fetchAll(List<String> urls) async {
    final all = await Future.wait([for (final u in urls) fetch(u)]);
    final seen = <String>{};
    return [
      for (final c in all)
        if (c != null && seen.add(c.fingerprint)) c,
    ];
  }

  // ── disco ────────────────────────────────────────────────────────────────

  /// Grava a capa e devolve o caminho relativo.
  Future<String> save(int bookId, CoverImageData c) async {
    await _dir.create(recursive: true);
    final name = 'book_${bookId}_${DateTime.now().microsecondsSinceEpoch}.${c.ext}';
    await resolve(name).writeAsBytes(c.bytes, flush: true);
    return name;
  }

  Future<void> deleteFile(String? relative) async {
    if (relative == null) return;
    try {
      final f = resolve(relative);
      if (await f.exists()) await f.delete();
    } on Object {/* já não existe */}
  }

  /// Apaga capas que nenhum livro usa ([used] = caminhos relativos em uso).
  /// Arquivos dos últimos 7 dias ficam: pode haver uma gravação em andamento.
  Future<int> deleteOrphans(Set<String> used, {DateTime? now}) async {
    if (!await _dir.exists()) return 0;
    final limit = (now ?? DateTime.now()).subtract(const Duration(days: 7));
    var n = 0;
    await for (final f in _dir.list()) {
      if (f is! File || used.contains(p.basename(f.path))) continue;
      try {
        if ((await f.lastModified()).isAfter(limit)) continue;
        await f.delete();
        n++;
      } on FileSystemException {/* em uso ou já apagado */}
    }
    return n;
  }

  /// Compatibilidade: baixa a primeira URL válida e grava.
  Future<String?> download(int bookId, String url) async {
    final c = await fetch(url);
    return c == null ? null : save(bookId, c);
  }

  // ── foto/arquivo do aparelho ─────────────────────────────────────────────

  /// Prepara uma imagem escolhida pelo usuário: aplica a rotação do EXIF,
  /// recorta (retângulo normalizado 0–1, opcional), reduz para no máximo
  /// [maxHeight] px de altura e grava em JPEG — uma foto de 10 MB viraria
  /// 13 MB de base64 em cada backup. Roda fora da thread da interface.
  static Future<CoverImageData?> prepareLocal(Uint8List raw,
      {RectFraction? crop, int maxHeight = 1200}) {
    return compute(_prepare, (raw, crop, maxHeight));
  }
}

/// Retângulo em frações da imagem (0–1), independente da resolução.
@immutable
class RectFraction {
  final double left, top, width, height;
  const RectFraction(this.left, this.top, this.width, this.height);
}

CoverImageData? _prepare((Uint8List, RectFraction?, int) a) {
  final (raw, crop, maxHeight) = a;
  final decoded = img.decodeImage(raw);
  if (decoded == null) return null;
  var im = img.bakeOrientation(decoded);
  if (crop != null) {
    final x = (crop.left * im.width).round().clamp(0, im.width - 1);
    final y = (crop.top * im.height).round().clamp(0, im.height - 1);
    final w = (crop.width * im.width).round().clamp(1, im.width - x);
    final h = (crop.height * im.height).round().clamp(1, im.height - y);
    im = img.copyCrop(im, x: x, y: y, width: w, height: h);
  }
  if (im.height > maxHeight) {
    im = img.copyResize(im, height: maxHeight, interpolation: img.Interpolation.average);
  }
  if (im.width < CoverStore.minSide || im.height < CoverStore.minSide) return null;
  final out = Uint8List.fromList(img.encodeJpg(im, quality: 86));
  return CoverImageData(out, im.width, im.height, 'jpg');
}

/// Recorta a frente do livro de uma foto em perspectiva e a deixa reta, em 2:3.
CoverImageData? _straighten((Uint8List, List<double>, String) a) {
  final (raw, q, source) = a;
  final photo = img.decodeImage(raw);
  if (photo == null) return null;
  img.Point at(int i) => img.Point(q[i * 2] * photo.width, q[i * 2 + 1] * photo.height);
  final tall = math.max(at(3).y - at(0).y, at(2).y - at(1).y).round();
  if (tall < CoverStore.minSide * 2) return null;
  final flat = img.copyRectify(photo,
      topLeft: at(0), topRight: at(1), bottomRight: at(2), bottomLeft: at(3),
      interpolation: img.Interpolation.cubic, toImage: img.Image(width: (tall * 2 / 3).round(), height: tall));
  return CoverImageData(Uint8List.fromList(img.encodeJpg(flat, quality: 90)), flat.width, flat.height, 'jpg', source: source);
}
