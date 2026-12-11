import 'package:flutter/material.dart';
import 'package:isbn_core/isbn_core.dart';

import 'messages.dart';

/// Digitação manual: aceita ISBN-10 ou 13 (com hífens/rótulo) e valida o
/// dígito verificador. ISBN-10 é convertido para o ISBN-13 canônico.
Future<Isbn13?> showManualIsbnDialog(BuildContext context) {
  final controller = TextEditingController();
  String? error;
  return showDialog<Isbn13>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) => AlertDialog(
        title: const Text('Digitar ISBN'),
        content: TextField(
          controller: controller,
          autofocus: true,
          keyboardType: TextInputType.visiblePassword, // permite o "X" do ISBN-10
          decoration: InputDecoration(
            hintText: '978-85-… ou ISBN-10',
            errorText: error,
            errorMaxLines: 3,
          ),
          onSubmitted: (_) => _submit(ctx, controller, (e) => setState(() => error = e)),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
          FilledButton(
            onPressed: () => _submit(ctx, controller, (e) => setState(() => error = e)),
            child: const Text('Continuar'),
          ),
        ],
      ),
    ),
  );
}

void _submit(BuildContext ctx, TextEditingController c, void Function(String) onError) {
  switch (parseManual(c.text)) {
    case IsbnAccepted(:final isbn):
      Navigator.pop(ctx, isbn);
    case IsbnRejected(:final reason):
      onError(rejectMessage(reason));
  }
}
