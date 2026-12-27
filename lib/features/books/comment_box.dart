import 'package:flutter/material.dart';

import '../../core/photo.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart' show showSheet;
import '../notes/photo_text_page.dart';

/// O que se escreve num registro do diário: um trecho do livro, o que se tem a dizer,
/// ou um sobre o outro.
class WritingController {
  final comment = TextEditingController(), quote = TextEditingController();
  WritingController({String? comment, String? quote}) {
    this.comment.text = comment ?? '';
    this.quote.text = quote ?? '';
  }
  static String? _said(TextEditingController c) => c.text.trim().isEmpty ? null : c.text.trim();

  ({String? comment, String? quote}) get said => (comment: _said(comment), quote: _said(quote));
  bool get isEmpty => said == (comment: null, quote: null);
  void dispose() {
    comment.dispose();
    quote.dispose();
  }
}

/// O que se escreveu e ainda não se guardou, por livro: fechar a folha sem querer
/// não perde o comentário.
final _drafts = <int, ({String? comment, String? quote})>{};
void forgetComment(int bookId) => _drafts.remove(bookId);

/// O comentário do diário: um botão discreto que se abre num campo quando a pessoa
/// quer escrever. Quem só marca o progresso nem passa por ele.
class CommentBox extends StatefulWidget {
  final int bookId;
  final WritingController controller;
  const CommentBox({super.key, required this.bookId, required this.controller});
  @override
  State<CommentBox> createState() => _CommentBoxState();
}

class _CommentBoxState extends State<CommentBox> {
  late bool _open;
  bool _asked = false;

  @override
  void initState() {
    super.initState();
    final draft = _drafts[widget.bookId];
    _open = draft?.comment != null || draft?.quote != null;
    if (_open) {
      widget.controller.comment.text = draft!.comment ?? '';
      widget.controller.quote.text = draft.quote ?? '';
    }
    widget.controller.comment.addListener(_keep);
    widget.controller.quote.addListener(_keep);
  }

  void _keep() => _drafts[widget.bookId] = widget.controller.said;

  @override
  void dispose() {
    widget.controller.comment.removeListener(_keep);
    widget.controller.quote.removeListener(_keep);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedSize(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOutCubic,
        alignment: Alignment.topCenter,
        child: _open
            ? Padding(
                padding: const EdgeInsets.only(top: 6, bottom: 4),
                child: CommentField(controller: widget.controller, autofocus: _asked),
              )
            : Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 6)),
                  onPressed: () => setState(() => _open = _asked = true),
                  icon: const Icon(Icons.add_comment_outlined, size: 19),
                  label: const Text('Adicionar comentário'),
                ),
              ),
      );
}

/// O campo do comentário e, se a pessoa quiser citar, o do trecho, acima dele: copiado
/// à mão ou lido de uma foto da página.
class CommentField extends StatefulWidget {
  final WritingController controller;
  final bool autofocus;
  const CommentField({super.key, required this.controller, this.autofocus = false});
  @override
  State<CommentField> createState() => _CommentFieldState();
}

class _CommentFieldState extends State<CommentField> {
  late bool _quoting = widget.controller.quote.text.isNotEmpty;
  bool _asked = false;

  Future<void> _photo() async {
    final r = await passageFromPhoto(context, ImageSource.camera);
    if (r == null || !mounted) return;
    final had = widget.controller.quote.text.trimRight();
    setState(() => widget.controller.quote.text = had.isEmpty ? r.text : '$had\n${r.text}');
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (_quoting) ...[
        TextField(
          key: const ValueKey('quote-input'),
          controller: widget.controller.quote,
          autofocus: _asked,
          minLines: 2,
          maxLines: 7,
          textCapitalization: TextCapitalization.sentences,
          style: context.display(TextStyle(color: p.text, fontSize: 17, height: 1.4)),
          decoration: InputDecoration(
            hintText: 'O trecho do livro',
            contentPadding: const EdgeInsets.all(14),
            prefixIcon: Icon(Icons.format_quote, color: p.mark),
            suffixIcon: Column(mainAxisSize: MainAxisSize.min, children: [
              IconButton(tooltip: 'Fotografar o trecho', icon: const Icon(Icons.photo_camera_outlined, size: 21), onPressed: _photo),
              IconButton(
                tooltip: 'Tirar o trecho',
                icon: const Icon(Icons.close, size: 20),
                onPressed: () => setState(() {
                  widget.controller.quote.clear();
                  _quoting = false;
                }),
              ),
            ]),
          ),
        ),
        const SizedBox(height: 8),
      ],
      TextField(
        key: const ValueKey('comment-input'),
        controller: widget.controller.comment,
        autofocus: widget.autofocus,
        minLines: _quoting ? 2 : 3,
        maxLines: 8,
        textCapitalization: TextCapitalization.sentences,
        style: TextStyle(color: p.text, height: 1.4),
        decoration: InputDecoration(
            hintText: _quoting ? 'O que este trecho fez você pensar?' : 'O que você está achando? O que não quer esquecer?',
            hintMaxLines: 3,
            contentPadding: const EdgeInsets.all(14)),
      ),
      if (!_quoting)
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 6)),
            onPressed: () => setState(() => _quoting = _asked = true),
            icon: const Icon(Icons.format_quote, size: 20),
            label: const Text('Citar um trecho'),
          ),
        ),
    ]);
  }
}

/// Escreve ou corrige o que se disse num registro já feito. Nulo = desistiu; os dois
/// nulos = tirar.
Future<({String? comment, String? quote})?> askComment(BuildContext context, {String? comment, String? quote}) async {
  final c = WritingController(comment: comment, quote: quote);
  final r = await showSheet<({String? comment, String? quote})>(
    context: context,
    builder: (ctx) => Padding(
      padding: EdgeInsets.fromLTRB(20, 18, 20, MediaQuery.viewInsetsOf(ctx).bottom + 16),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(comment == null && quote == null ? 'Comentário' : 'Editar comentário',
            style: ctx.display(TextStyle(fontSize: 20, fontWeight: FontWeight.w600, color: ctx.pal.text))),
        const SizedBox(height: 12),
        Flexible(child: SingleChildScrollView(child: CommentField(controller: c, autofocus: true))),
        const SizedBox(height: 10),
        FilledButton(onPressed: () => Navigator.pop(ctx, c.said), child: const Text('Salvar')),
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
      ]),
    ),
  );
  // A folha ainda desce com o texto dentro: só depois o campo pode ir embora.
  Future<void>.delayed(const Duration(milliseconds: 600), c.dispose);
  return r;
}
