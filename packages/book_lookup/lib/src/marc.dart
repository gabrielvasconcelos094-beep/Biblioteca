import 'package:xml/xml.dart';

/// Um campo de dados de um registro MARC (serve para MARC 21 e UNIMARC).
final class MarcField {
  final String tag;
  final String ind1;
  final String ind2;
  final List<(String, String)> subfields;
  const MarcField(this.tag, this.ind1, this.ind2, this.subfields);

  String? operator [](String code) {
    for (final (c, v) in subfields) {
      if (c == code && v.trim().isNotEmpty) return v.trim();
    }
    return null;
  }

  Iterable<String> all(String code) sync* {
    for (final (c, v) in subfields) {
      if (c == code && v.trim().isNotEmpty) yield v.trim();
    }
  }
}

final class MarcRecord {
  final String leader;
  final Map<String, String> control;
  final List<MarcField> fields;

  /// Identificador permanente, quando o invólucro traz (BnF: `ark:/12148/…`).
  final String? id;
  const MarcRecord(this.leader, this.control, this.fields, {this.id});

  Iterable<MarcField> tag(String t) => fields.where((f) => f.tag == t);
  MarcField? first(String t) => tag(t).firstOrNull;

  /// Primeiro subcampo não vazio entre as opções `campo$subcampo`.
  String? pick(List<String> paths) {
    for (final p in paths) {
      for (final f in tag(p.substring(0, 3))) {
        final v = f[p.substring(4)];
        if (v != null) return v;
      }
    }
    return null;
  }
}

/// Extrai os registros de uma resposta SRU, sem depender dos prefixos de
/// namespace (cada biblioteca usa os seus). Lança [FormatException] se o XML
/// for ilegível.
List<MarcRecord> parseMarcXml(String body) {
  final XmlDocument doc;
  try {
    doc = XmlDocument.parse(body);
  } on XmlException catch (e) {
    throw FormatException(e.message);
  }
  bool named(XmlElement e, String n) => e.name.local == n;
  final out = <MarcRecord>[];
  for (final r in doc.descendantElements.where((e) => named(e, 'record'))) {
    final kids = r.childElements.toList();
    if (!kids.any((e) => named(e, 'datafield'))) continue; // invólucro do SRU
    out.add(MarcRecord(
      kids.where((e) => named(e, 'leader')).firstOrNull?.innerText ?? '',
      {
        for (final e in kids)
          if (named(e, 'controlfield')) e.getAttribute('tag') ?? '': e.innerText,
      },
      [
        for (final e in kids)
          if (named(e, 'datafield'))
            MarcField(
              e.getAttribute('tag') ?? '',
              e.getAttribute('ind1') ?? ' ',
              e.getAttribute('ind2') ?? ' ',
              [
                for (final s in e.childElements)
                  if (named(s, 'subfield')) (s.getAttribute('code') ?? '', s.innerText),
              ],
            ),
      ],
      id: r.getAttribute('id'),
    ));
  }
  return out;
}

/// Mensagem de diagnóstico do SRU ("query not supported"…), se houver.
String? sruDiagnostic(String body) {
  try {
    final doc = XmlDocument.parse(body);
    final d = doc.descendantElements.where((e) => e.name.local == 'diagnostic').firstOrNull;
    if (d == null) return null;
    final m = d.descendantElements.where((e) => e.name.local == 'message' || e.name.local == 'details');
    return m.isEmpty ? 'erro do catálogo' : m.map((e) => e.innerText.trim()).join(' — ');
  } on XmlException {
    return null;
  }
}
