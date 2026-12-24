import 'package:flutter/material.dart';

import '../../core/theme.dart';

/// O que se escreveu e ainda não se guardou, por livro: fechar a folha sem querer
/// não perde o comentário.
final _drafts = <int, String>{};
void forgetComment(int bookId) => _drafts.remove(bookId);

/// O comentário do diário: um botão discreto que se abre num campo quando a pessoa
/// quer escrever. Quem só marca o progresso nem passa por ele.
class CommentBox extends StatefulWidget {
  final int bookId;
  final TextEditingController controller;
  const CommentBox({super.key, required this.bookId, required this.controller});
  @override
  State<CommentBox> createState() => _CommentBoxState();
}

class _CommentBoxState extends State<CommentBox> {
  late bool _open = _drafts[widget.bookId]?.isNotEmpty ?? false;
  bool _asked = false;

  @override
  void initState() {
    super.initState();
    if (_open) widget.controller.text = _drafts[widget.bookId]!;
    widget.controller.addListener(_keep);
  }

  void _keep() => _drafts[widget.bookId] = widget.controller.text;

  @override
  void dispose() {
    widget.controller.removeListener(_keep);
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

class CommentField extends StatelessWidget {
  final TextEditingController controller;
  final bool autofocus;
  const CommentField({super.key, required this.controller, this.autofocus = false});
  @override
  Widget build(BuildContext context) => TextField(
        controller: controller,
        autofocus: autofocus,
        minLines: 3,
        maxLines: 8,
        textCapitalization: TextCapitalization.sentences,
        style: TextStyle(color: context.pal.text, height: 1.4),
        decoration: const InputDecoration(hintText: 'O que você está achando? O que não quer esquecer?', hintMaxLines: 3, contentPadding: EdgeInsets.all(14)),
      );
}

/// Escreve ou corrige o comentário de um registro já feito. Nulo = desistiu; texto
/// vazio = tirar.
Future<String?> askComment(BuildContext context, {String? initial}) async {
  final c = TextEditingController(text: initial);
  final r = await showDialog<String>(
    context: context,
    barrierDismissible: false,
    builder: (ctx) => AlertDialog(
      title: Text(initial == null ? 'Comentário' : 'Editar comentário'),
      scrollable: true,
      content: SizedBox(width: 420, child: CommentField(controller: c, autofocus: true)),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
        FilledButton(onPressed: () => Navigator.pop(ctx, c.text.trim()), child: const Text('Salvar')),
      ],
    ),
  );
  WidgetsBinding.instance.addPostFrameCallback((_) => c.dispose());
  return r;
}
