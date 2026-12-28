import '../core/countries.dart';
import '../core/languages.dart';
import '../data/app_database.dart' show ReadRow;
import '../domain/days.dart';
import '../domain/found_data.dart';
import '../domain/origins.dart' show originalYearText;
import '../domain/possession.dart';
import '../domain/snapshot.dart';

/// CSV (UTF-8): exportação da biblioteca e leitura de listas de outros apps.
///
/// A planilha é para gente ler: nomes e valores em português, ponto e vírgula
/// entre as colunas e vírgula nos decimais (com vírgula entre as colunas, o Excel
/// em português joga tudo na primeira). O leitor de listas entende tudo de volta.
class CsvService {
  static const header = [
    'Título', 'Subtítulo', 'Autores', 'Tradução', 'ISBN', 'Idioma', 'Idioma original', 'Páginas', 'Editora', 'Ano',
    'Formato', 'Situação', 'Nota', 'Início', 'Fim', 'Vezes lido', 'Página atual', 'Localização', 'Série', 'Volume', 'Coleções', 'Tags',
    'Preço', 'Comprado em', 'Adicionado em',
    'País de origem', 'Escrito em',
    'Acervo', 'Preço do digital', 'Digital desde', 'Datas das leituras', 'Favorito', 'Ranking', 'Edição', //
  ];

  /// Todas as leituras do livro, da primeira à última: "2020-01-02 a 2020-02-03",
  /// "? a 2021" (só o ano), "2024-05-01 a ? (lendo)". O leitor de listas entende.
  static String cycles(Iterable<ReadRow> reads) {
    String d(DateTime x) => x.toIso8601String().substring(0, 10);
    return [
      for (final r in reads)
        '${startKnown(r) ? d(r.startedAt) : '?'} a ${r.finishedAt == null ? '?' : r.yearOnly ? r.finishedAt!.year : d(r.finishedAt!)}'
            '${switch (r.status) { 'reading' => ' (lendo)', 'paused' => ' (em pausa)', 'gaveUp' => ' (abandonado)', _ => '' }}',
    ].join('; ');
  }

  /// Tags e coleções numa célula só: o ponto e vírgula do nome não pode virar outro.
  static String _names(Iterable<String> names) => names.map((n) => n.replaceAll(RegExp(r'\s*;\s*'), ', ')).join('; ');

  static String _q(String? v) {
    final s = v ?? '';
    // Planilhas executam o que começa com = + - @; um apóstrofo desarma.
    final safe = RegExp(r'^[=+@]').hasMatch(s) ? "'$s" : s;
    return RegExp('[;"\n\r]').hasMatch(safe) ? '"${safe.replaceAll('"', '""')}"' : safe;
  }

  static String export(Snapshot s) {
    final b = StringBuffer('${header.join(';')}\n');
    String d(DateTime? x) => x == null || !isKnownDate(x) ? '' : x.toIso8601String().substring(0, 10);
    String n(double? x) => x == null ? '' : (x == x.roundToDouble() ? '${x.round()}' : '$x'.replaceAll('.', ','));
    String language(String? code) => code == null ? '' : languageLabel(code);
    for (final k in s.books) {
      final r = s.latestRead(k.id);
      final inside = [for (final c in s.collections) if (s.collectionIdsOf(k.id).contains(c.id)) c];
      final times = s.readsOf(k.id).where((x) => x.status == 'done').length;
      b.writeln([
        for (final v in [k.title, k.subtitle, s.authorsOf(k).join('; '), s.translatorsOf(k).join('; ')]) _q(v),
        // Como texto: solto, o Excel mostraria 9,78854E+12.
        k.isbn13 == null ? '' : '"=""${k.isbn13}"""',
        for (final v in [
          language(k.languageCode), language(k.originalLanguage), k.pageCount, k.publisher, k.publishedYear,
          k.format == null ? '' : formatLabel(k.format!), s.situationOf(k), n(k.rating),
          d(r != null && startKnown(r) ? r.startedAt : null), r != null && r.yearOnly ? '${r.finishedAt?.year ?? ''}' : d(r?.finishedAt), times == 0 ? '' : times, r?.currentPage, s.locationCode(k.id),
          k.seriesName, n(k.seriesIndex), _names([for (final c in inside) c.name]), _names(s.tagNamesOf(k.id)),
          k.price?.toStringAsFixed(2).replaceAll('.', ','), d(k.acquiredAt), d(k.createdAt),
          k.originCountry == null ? '' : countryName(k.originCountry!), k.originalYear == null ? '' : originalYearText(k.originalYear!),
          [
            ?switch (k.acquisition) { 'owned' || 'purchased' => 'Na estante', 'borrowed' => 'Emprestado', 'rented' => 'Alugado', _ => null },
            if (k.digital case final d?) digitalLabel(d),
            if (!atHand(k)) 'Não tenho',
          ].join('; '),
          k.digitalPrice?.toStringAsFixed(2).replaceAll('.', ','), d(k.digitalAt), cycles(s.readsOf(k.id)),
          s.isFavorite(k.id) ? 'Sim' : '', _names([for (final c in inside) if (s.rankIn(c.id, k.id) case final n?) '${c.name}: $n']), k.edition, //
        ])
          _q(v?.toString()),
      ].join(';'));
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
