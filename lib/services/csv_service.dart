import 'dart:convert';

import '../domain/days.dart';
import '../domain/snapshot.dart';

/// CSV (UTF-8): exportação da biblioteca e leitura de listas de outros apps.
class CsvService {
  static const header = [
    'titulo', 'subtitulo', 'autores', 'tradutores', 'isbn13', 'idioma', 'idioma_original', 'paginas', 'editora', 'ano',
    'formato', 'status', 'nota', 'inicio', 'fim', 'pagina_atual', 'localizacao', 'serie', 'volume', 'colecoes', 'tags', //
  ];

  static String _q(String? v) {
    final s = v ?? '';
    // Planilhas executam o que começa com = + - @; um apóstrofo desarma.
    final safe = RegExp(r'^[=+@]').hasMatch(s) ? "'$s" : s;
    return (safe.contains(',') || safe.contains('"') || safe.contains('\n') || safe.contains('\r'))
        ? '"${safe.replaceAll('"', '""')}"'
        : safe;
  }

  static String export(Snapshot s) {
    final b = StringBuffer('${header.join(',')}\n');
    String d(DateTime? x) => x == null ? '' : x.toIso8601String().substring(0, 10);
    final collections = {for (final c in s.collections) c.id: c.name};
    for (final k in s.books) {
      final r = s.latestRead(k.id);
      b.writeln([
        k.title, k.subtitle, s.authorsOf(k).join('; '), (jsonDecode(k.translators) as List).join('; '), k.isbn13,
        k.languageCode, k.originalLanguage, k.pageCount, k.publisher, k.publishedYear, k.format,
        s.statusOf(k).name, k.rating, d(r != null && isKnownDate(r.startedAt) ? r.startedAt : null), d(r?.finishedAt), r?.currentPage, s.locationCode(k.id),
        k.seriesName, k.seriesIndex, [for (final c in s.collectionIdsOf(k.id)) ?collections[c]].join('; '),
        s.tagNamesOf(k.id).join('; '), //
      ].map((e) => _q(e?.toString())).join(','));
    }
    return b.toString();
  }

  /// Separador provável: o mais frequente FORA das aspas na primeira linha
  /// (planilhas em português gravam com ponto e vírgula).
  static String guessSeparator(String text) {
    final n = {',': 0, ';': 0, '\t': 0};
    var q = false;
    for (var i = 0; i < text.length; i++) {
      final c = text[i];
      if (c == '"') q = !q;
      if (!q && (c == '\n' || c == '\r')) break;
      if (!q && n.containsKey(c)) n[c] = n[c]! + 1;
    }
    return (n.entries.toList()..sort((a, b) => b.value.compareTo(a.value))).first.value == 0
        ? ','
        : (n.entries.toList()..sort((a, b) => b.value.compareTo(a.value))).first.key;
  }

  /// Parser de CSV com aspas (RFC 4180 simplificado).
  static List<List<String>> parse(String input, {String? separator}) {
    final text = input.startsWith('﻿') ? input.substring(1) : input;
    final sep = separator ?? guessSeparator(text);
    final rows = <List<String>>[];
    var row = <String>[];
    final cur = StringBuffer();
    var inQ = false;
    void endRow() {
      row.add(cur.toString());
      cur.clear();
      if (row.any((e) => e.isNotEmpty)) rows.add(row);
      row = <String>[];
    }

    for (var i = 0; i < text.length; i++) {
      final c = text[i];
      if (inQ) {
        if (c != '"') {
          cur.write(c);
        } else if (i + 1 < text.length && text[i + 1] == '"') {
          cur.write('"');
          i++;
        } else {
          inQ = false;
        }
      } else if (c == '"') {
        inQ = true;
      } else if (c == sep) {
        row.add(cur.toString());
        cur.clear();
      } else if (c == '\n' || c == '\r') {
        if (c == '\r' && i + 1 < text.length && text[i + 1] == '\n') i++;
        endRow();
      } else {
        cur.write(c);
      }
    }
    endRow();
    return rows;
  }
}
