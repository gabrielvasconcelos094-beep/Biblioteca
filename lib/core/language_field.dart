import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../data/library_store.dart';
import 'languages.dart';
import 'text.dart';
import 'theme.dart';

/// Escolhe um idioma: os que a biblioteca já usa vêm primeiro, os outros em
/// ordem alfabética, com busca. Devolve `(null,)` para [none] (sem ele, um
/// idioma é obrigatório) e `null` se a pessoa desistiu.
Future<(String?,)?> pickLanguage(BuildContext context, {String? current, String title = 'Idioma', String? none = 'Não informado'}) =>
    showModalBottomSheet<(String?,)>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => _LanguageSheet(current: current, title: title, none: none),
    );

class _LanguageSheet extends StatefulWidget {
  final String? current, none;
  final String title;
  const _LanguageSheet({required this.current, required this.title, required this.none});
  @override
  State<_LanguageSheet> createState() => _LanguageSheetState();
}

class _LanguageSheetState extends State<_LanguageSheet> {
  final _q = TextEditingController();

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final n = <String, int>{};
    for (final b in context.read<LibraryStore>().snap.books) {
      for (final c in {?b.languageCode, ?b.originalLanguage}) {
        n[c] = (n[c] ?? 0) + 1;
      }
    }
    final q = fold(_q.text.trim());
    bool hit(String c) => q.isEmpty || fold(languageLabel(c)).contains(q);
    final used = n.keys.where(hit).toList()..sort((a, b) => n[b] != n[a] ? n[b]!.compareTo(n[a]!) : languageLabel(a).compareTo(languageLabel(b)));
    final rest = [for (final c in kLanguageNames.keys) if (!n.containsKey(c) && hit(c)) c]
      ..sort((a, b) => fold(languageLabel(a)).compareTo(fold(languageLabel(b))));
    Widget head(String t) => Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 4),
          child: Text(t, style: TextStyle(color: p.muted, fontWeight: FontWeight.w600, fontSize: 13.5)),
        );
    Widget option(String? c) => ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 20),
          visualDensity: VisualDensity.compact,
          title: Text(c == null ? widget.none! : languageLabel(c)),
          trailing: c == widget.current ? Icon(Icons.check, color: p.accent) : null,
          selected: c == widget.current,
          onTap: () => Navigator.pop(context, (c,)),
        );
    return SizedBox(
      height: MediaQuery.sizeOf(context).height * .82,
      child: Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
            child: Text(widget.title, style: context.display(TextStyle(fontSize: 21, fontWeight: FontWeight.w600, color: p.text))),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: TextField(
              textAlignVertical: TextAlignVertical.center,
              controller: _q,
              onChanged: (_) => setState(() {}),
              onSubmitted: (_) {
                final l = [...used, ...rest];
                if (l.length == 1) Navigator.pop(context, (l.single,));
              },
              decoration: const InputDecoration(hintText: 'Procurar idioma', prefixIcon: Icon(Icons.search)),
            ),
          ),
          Expanded(
            child: ListView(padding: const EdgeInsets.only(bottom: 20), children: [
              if (q.isEmpty && widget.none != null) option(null),
              if (used.isNotEmpty) head('Na sua biblioteca'),
              for (final c in used) option(c),
              if (rest.isNotEmpty && used.isNotEmpty) head('Outros'),
              for (final c in rest) option(c),
              if (used.isEmpty && rest.isEmpty)
                Padding(padding: const EdgeInsets.all(20), child: Text('Nenhum idioma com esse nome.', style: TextStyle(color: p.muted))),
            ]),
          ),
        ]),
      ),
    );
  }
}

/// Campo de formulário que abre [pickLanguage].
class LanguageField extends StatelessWidget {
  final String label;
  final String? value, helper;
  final ValueChanged<String?> onChanged;
  const LanguageField({super.key, required this.label, required this.value, required this.onChanged, this.helper});

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () async {
            FocusScope.of(context).unfocus();
            final r = await pickLanguage(context, current: value, title: label);
            if (r != null) onChanged(r.$1);
          },
          child: InputDecorator(
            isEmpty: value == null,
            decoration: InputDecoration(labelText: label, helperText: helper, suffixIcon: const Icon(Icons.expand_more)),
            child: value == null ? null : Text(languageLabel(value), maxLines: 1, overflow: TextOverflow.ellipsis),
          ),
        ),
      );
}
