import 'package:flutter/material.dart';

import '../data/library_store.dart';

/// Aviso com "Desfazer". Chame com um [BuildContext] que continue na tela (ou o
/// messenger capturado antes de um `await`/`pop`).
void showUndo(BuildContext context, String message, Undo undo) =>
    undoSnack(ScaffoldMessenger.of(context), message, undo);

void undoSnack(ScaffoldMessengerState messenger, String message, Undo undo) {
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Text(message),
      duration: const Duration(seconds: 7),
      persist: false, // com ação, o padrão do Material é ficar para sempre
      action: SnackBarAction(
        label: 'Desfazer',
        onPressed: () async {
          await undo();
          messenger
            ..hideCurrentSnackBar()
            ..showSnackBar(const SnackBar(content: Text('Desfeito.'), duration: Duration(seconds: 2)));
        },
      ),
    ));
}
