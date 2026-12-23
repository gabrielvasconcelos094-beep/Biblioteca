import 'dart:convert';

import 'package:archive/archive.dart';
import 'package:xml/xml.dart';

/// Planilhas de um .xlsx, cada uma como linhas de texto. Datas saem como o número
/// de série do Excel: quem lê a coluna sabe que é data.
List<List<List<String>>> readXlsx(Archive zip) {
  XmlDocument? open(String name) {
    final f = zip.findFile(name);
    return f == null ? null : XmlDocument.parse(utf8.decode(f.content, allowMalformed: true));
  }

  Iterable<XmlElement> all(XmlNode n, String name) => n.descendantElements.where((e) => e.name.local == name);
  String texts(XmlElement e) => [
        // `rPh` é o furigana, não o texto
        for (final t in all(e, 't')) if (!t.ancestorElements.any((a) => a.name.local == 'rPh')) t.innerText,
      ].join();

  final shared = [
    if (open('xl/sharedStrings.xml') case final d?) for (final si in all(d, 'si')) texts(si),
  ];
  int number(String name) => int.tryParse(RegExp(r'(\d+)\.xml$').firstMatch(name)?.group(1) ?? '') ?? 0;
  final names = [
    for (final f in zip.files) if (RegExp(r'^xl/worksheets/[^/]+\.xml$').hasMatch(f.name)) f.name,
  ]..sort((a, b) => number(a).compareTo(number(b)));

  return [
    for (final n in names)
      [
        for (final row in all(open(n)!, 'row')) _row(row, shared, texts),
      ].where((r) => r.any((c) => c.isNotEmpty)).toList(),
  ];
}

List<String> _row(XmlElement row, List<String> shared, String Function(XmlElement) texts) {
  final out = <String>[];
  for (final c in row.childElements.where((e) => e.name.local == 'c')) {
    final at = _column(c.getAttribute('r')) ?? out.length;
    while (out.length < at) {
      out.add(''); // células vazias nem são gravadas
    }
    final raw = c.childElements.where((e) => e.name.local == 'v').firstOrNull?.innerText ?? '';
    out.add(switch (c.getAttribute('t')) {
      's' => shared.elementAtOrNull(int.tryParse(raw) ?? -1) ?? '',
      'inlineStr' => texts(c),
      'str' || 'e' => raw,
      'b' => raw == '1' ? 'sim' : 'não',
      _ => _plain(raw),
    }.trim());
  }
  return out;
}

/// "BC12" → 54.
int? _column(String? ref) {
  final letters = RegExp('^[A-Z]+').stringMatch(ref ?? '');
  if (letters == null) return null;
  return letters.codeUnits.fold(0, (n, c) => n * 26 + c - 64) - 1;
}

/// O Excel guarda um ISBN como 9.788535914849E12.
String _plain(String raw) {
  final n = num.tryParse(raw);
  return n == null || n.abs() > 1e15 || n != n.roundToDouble() ? raw : '${n.round()}';
}
