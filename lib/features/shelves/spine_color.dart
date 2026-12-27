import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/book_tint.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../data/library_store.dart';

/// As cores que uma lombada costuma ter, em três tons cada.
const kSpineColors = <(String, List<int>)>[
  ('Branco e cinza', [0xFFF7F4EC, 0xFFA9A7A2, 0xFF2A2829]),
  ('Creme e marrom', [0xFFE6D5B0, 0xFFA3754A, 0xFF54351F]),
  ('Vermelho', [0xFFE98B82, 0xFFC9302C, 0xFF6E1420]),
  ('Laranja', [0xFFF6B983, 0xFFE87722, 0xFF9A4413]),
  ('Amarelo', [0xFFF8E596, 0xFFF0C02E, 0xFFA87F14]),
  ('Verde', [0xFFB4D6A0, 0xFF4C9A4B, 0xFF1C4A2E]),
  ('Verde-água', [0xFFA6D9D2, 0xFF1F9A92, 0xFF0F4C50]),
  ('Azul', [0xFFA9CBEA, 0xFF2C6FBB, 0xFF162C55]),
  ('Roxo', [0xFFCDBCE8, 0xFF7B4FB0, 0xFF3A1F5C]),
  ('Rosa', [0xFFF5C3D3, 0xFFDD5C8F, 0xFF8A2353]),
];

String _toneName(String family, int i) => family == 'Branco e cinza'
    ? const ['Branco', 'Cinza', 'Preto'][i]
    : family == 'Creme e marrom'
    ? const ['Creme', 'Marrom', 'Marrom-escuro'][i]
    : const ['$_f claro', _f, '$_f escuro'][i].replaceFirst(_f, family);
const _f = '\u0001';

/// Escolhe a cor da lombada. `null` = desistiu; `(null,)` = volta à da capa.
Future<(int?,)?> pickSpineColor(BuildContext context, {int? value}) => showSheet<(int?,)>(
      context: context,
      builder: (ctx) {
        final p = ctx.pal;
        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 14),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text('Cor da lombada', style: ctx.display(TextStyle(fontSize: 20, fontWeight: FontWeight.w600, color: p.text))),
              const SizedBox(height: 4),
              Text('A que mais aparece quando o livro está na estante.', style: TextStyle(color: p.muted)),
              const SizedBox(height: 14),
              // Uma cor por coluna, do tom claro ao escuro, quando cabem todas.
              LayoutBuilder(builder: (ctx, box) {
                final cols = box.maxWidth >= 480 ? 10 : 5;
                final w = box.maxWidth / cols;
                return Column(children: [
                  for (var from = 0; from < kSpineColors.length; from += cols)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        for (final (name, tones) in kSpineColors.skip(from).take(cols))
                          SizedBox(
                            width: w,
                            child: Column(children: [
                              for (final (i, c) in tones.indexed)
                                Semantics(
                                  button: true,
                                  selected: c == value,
                                  label: _toneName(name, i),
                                  excludeSemantics: true,
                                  onTap: () => Navigator.pop(ctx, (c,)),
                                  child: InkWell(
                                    onTap: () => Navigator.pop(ctx, (c,)),
                                    child: Container(
                                      height: 48,
                                      margin: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                                      alignment: Alignment.center,
                                      decoration: BoxDecoration(
                                        color: Color(c),
                                        borderRadius: BorderRadius.vertical(top: Radius.circular(i == 0 ? 7 : 2), bottom: Radius.circular(i == 2 ? 7 : 2)),
                                        border: Border.all(color: p.text.withValues(alpha: .16)),
                                      ),
                                      child: c == value ? Icon(Icons.check, color: inkOn(Color(c))) : null,
                                    ),
                                  ),
                                ),
                            ]),
                          ),
                      ]),
                    ),
                ]);
              }),
              TextButton.icon(
                onPressed: () => Navigator.pop(ctx, (null,)),
                icon: const Icon(Icons.auto_awesome_outlined, size: 18),
                label: const Text('Deixar o Biblio escolher pela capa'),
              ),
            ]),
          ),
        );
      },
    );

/// A linha de cadastro e de edição: como a lombada está e o botão para mudá-la.
class SpineColorField extends StatelessWidget {
  /// A que a pessoa disse; nula = a da capa.
  final int? value;

  /// A cor que vale sem escolha nenhuma, se já se sabe.
  final Color? own;
  final ValueChanged<int?> onChanged;
  const SpineColorField({super.key, required this.value, this.own, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final shown = value != null ? Color(value!) : own;
    Future<void> pick() async {
      FocusScope.of(context).unfocus();
      final got = await pickSpineColor(context, value: value);
      if (got != null) onChanged(got.$1);
    }

    return MergeSemantics(
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: pick,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(children: [
            Container(
              width: 20,
              height: 46,
              decoration: BoxDecoration(
                color: shown ?? p.sunken,
                gradient: shown == null
                    ? null
                    : LinearGradient(colors: [Color.lerp(shown, Colors.black, .25)!, Color.lerp(shown, Colors.white, .12)!, shown, Color.lerp(shown, Colors.black, .2)!], stops: const [0, .25, .6, 1]),
                borderRadius: const BorderRadius.vertical(top: Radius.circular(3), bottom: Radius.circular(1)),
                border: Border.all(color: p.text.withValues(alpha: .2)),
              ),
              child: shown == null ? Icon(Icons.auto_awesome_outlined, size: 13, color: p.muted) : null,
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Cor da lombada', style: TextStyle(color: p.text, fontSize: 15.5)),
                Text(value == null ? 'Automática, pela capa' : 'Escolhida por você', style: TextStyle(color: p.muted, fontSize: 13)),
              ]),
            ),
            Text('Mudar', style: TextStyle(color: p.accent, fontWeight: FontWeight.w600)),
            const SizedBox(width: 6),
          ]),
        ),
      ),
    );
  }
}

/// A mesma linha, de um livro que já existe: grava na hora.
class BookSpineColor extends StatelessWidget {
  final int bookId;
  const BookSpineColor(this.bookId, {super.key});
  @override
  Widget build(BuildContext context) {
    final store = context.watch<LibraryStore>();
    final b = store.snap.book(bookId);
    if (b == null) return const SizedBox.shrink();
    return SpineColorField(value: b.spineColor, own: spineOf(b), onChanged: (c) => store.setSpineColor(bookId, c));
  }
}
