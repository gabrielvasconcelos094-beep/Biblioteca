import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/book_tint.dart';
import '../../core/text.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../data/app_database.dart';
import '../../data/library_store.dart';
import '../../domain/review.dart';

/// Os tipos de nota: ícone, nome no singular e no plural.
const kNoteKinds = <String, (IconData, String, String)>{
  'quote': (Icons.format_quote, 'Trecho', 'Trechos'),
  'thought': (Icons.lightbulb_outline, 'Ideia', 'Ideias'),
  'question': (Icons.help_outline, 'Pergunta', 'Perguntas'),
  'memory': (Icons.local_florist_outlined, 'Lembrança', 'Lembranças'),
  'summary': (Icons.subject, 'Resumo', 'Resumos'),
  'review': (Icons.rate_review_outlined, 'Resenha', 'Resenhas'),
};

(IconData, String, String) noteKind(String kind) => kNoteKinds[kind] ?? kNoteKinds['thought']!;

/// Cor do livro ajustada para se ler sobre o cartão, claro ou escuro.
Color noteTint(BookRow? b, AppPalette p) {
  if (b == null) return p.muted;
  final h = HSLColor.fromColor(bookColor(b));
  return h.withLightness(p.dark ? h.lightness.clamp(.62, .8) : h.lightness.clamp(.22, .42)).toColor();
}

/// Letra do corpo da nota: trechos na serifada dos livros, o resto na comum.
TextStyle noteStyle(BuildContext context, String kind, double size) => kind == 'quote'
    ? context.display(TextStyle(fontSize: size, height: 1.45, color: context.pal.text))
    : TextStyle(fontSize: size * .95, height: 1.45, color: context.pal.text);

/// O texto para mostrar ou compartilhar: trecho entre aspas, pergunta com resposta.
String noteText(NoteRow n) => n.kind == 'quote' ? quoted(n.body) : n.body;

/// Põe aspas só se o trecho ainda não veio com elas.
String quoted(String body) {
  final t = body.trim();
  return t.isNotEmpty && '“"«‘—–'.contains(t[0]) ? t : '“$t”';
}

/// Sinal do tipo da nota. No trecho, aspas que abrem (o ícone do Material fecha).
class NoteMark extends StatelessWidget {
  final String kind;
  final Color color;
  final double size;
  const NoteMark(this.kind, {super.key, required this.color, this.size = 21});
  @override
  Widget build(BuildContext context) {
    final k = noteKind(kind);
    final icon = Icon(k.$1, size: kind == 'quote' ? size * 1.24 : size, color: color, semanticLabel: k.$2);
    return kind == 'quote' ? RotatedBox(quarterTurns: 2, child: icon) : icon;
  }
}

/// Uma nota numa lista. Na margem, o tipo dela na cor do livro.
class NoteTile extends StatelessWidget {
  final NoteRow note;

  /// Mostra capa e título; numa lista de um livro só, não precisa.
  final bool showBook;
  final int maxLines;
  final VoidCallback onTap;
  const NoteTile(this.note, {super.key, this.showBook = true, this.maxLines = 7, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final store = context.read<LibraryStore>();
    final p = context.pal;
    final n = note;
    final b = store.snap.book(n.bookId);
    final tint = noteTint(b, p);
    final question = n.kind == 'question' ? splitQuestion(n.body) : null;
    final where = [
      if (showBook && b != null) b.title,
      if (n.page != null) showBook ? 'página ${n.page}' : 'Página ${n.page}',
    ].join(', ');
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 4, 12),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(width: 30, child: Align(alignment: Alignment.topLeft, child: NoteMark(n.kind, color: tint))),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(question?.question ?? n.body.trim(),
                  maxLines: maxLines,
                  overflow: TextOverflow.ellipsis,
                  style: noteStyle(context, n.kind, 16.5).copyWith(fontWeight: question != null ? FontWeight.w600 : null)),
              if (question != null && question.answer.isNotEmpty) ...[
                const SizedBox(height: 2),
                Text('Toque para ver a resposta', style: TextStyle(color: p.muted, fontSize: 13)),
              ],
              if (where.isNotEmpty) ...[
                const SizedBox(height: 8),
                Row(children: [
                  if (showBook && b != null) ...[CoverImage(b, width: 18, radius: 2), const SizedBox(width: 8)],
                  Expanded(
                    child: Text(where,
                        maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: p.muted, fontSize: 13)),
                  ),
                ]),
              ],
            ]),
          ),
          IconButton(
            tooltip: n.liked ? 'Tirar das favoritas' : 'Marcar como favorita',
            icon: Icon(n.liked ? Icons.favorite : Icons.favorite_border, size: 20, color: n.liked ? Colors.redAccent : p.muted),
            onPressed: () => store.toggleLike(n.id, !n.liked),
          ),
        ]),
      ),
    );
  }
}

/// "3 trechos", "1 ideia", "5 notas".
String noteCount(int n, [String? kind]) {
  if (kind == null) return plural(n, 'nota', 'notas');
  final k = noteKind(kind);
  return plural(n, k.$2.toLowerCase(), k.$3.toLowerCase());
}
