import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;

/// Capas em ARQUIVO (nunca BLOB), com caminho RELATIVO no banco para sobreviver
/// a backup/restauração. Nome pelo id do livro (livro manual não tem ISBN e o
/// usuário pode trocar a capa), com sufixo de tempo para invalidar cache de imagem.
class CoverStore {
  final Directory root;
  final http.Client _client;
  CoverStore(this.root, this._client);

  Directory get _dir => Directory(p.join(root.path, 'covers'));

  File resolve(String relative) => File(p.join(_dir.path, relative));

  /// Baixa a capa; devolve o caminho relativo ou `null` se não houver imagem
  /// utilizável (404, corpo pequeno demais, não é imagem).
  Future<String?> download(int bookId, String url) async {
    try {
      final res = await _client.get(Uri.parse(url)).timeout(const Duration(seconds: 10));
      if (res.statusCode != 200) return null;
      final type = res.headers['content-type'] ?? '';
      if (!type.startsWith('image/')) return null;
      if (res.bodyBytes.length < 1024) return null; // pixel/placeholder
      await _dir.create(recursive: true);
      final name = 'book_${bookId}_${DateTime.now().millisecondsSinceEpoch}.jpg';
      await resolve(name).writeAsBytes(res.bodyBytes, flush: true);
      return name;
    } on Exception {
      return null;
    }
  }
}
