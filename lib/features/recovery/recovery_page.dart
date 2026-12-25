import 'package:flutter/material.dart';

import '../../core/text.dart';
import '../../core/theme.dart';
import '../../core/when.dart';
import '../../core/widgets.dart';
import '../../services/auto_backup.dart';
import '../../services/recovery.dart';
import '../settings/files.dart';

/// Aparece no lugar do app quando a biblioteca não abre. Antes disto, ele ficava
/// parado na tela de abertura, sem dizer nada.
class RecoveryPage extends StatefulWidget {
  final Recovery recovery;

  /// Tenta abrir de novo.
  final Future<void> Function() retry;

  /// Guarda o banco que não abre com outro nome e volta a esta cópia.
  final Future<void> Function(SavedBackup) goBack;
  const RecoveryPage({super.key, required this.recovery, required this.retry, required this.goBack});
  @override
  State<RecoveryPage> createState() => _RecoveryPageState();
}

class _RecoveryPageState extends State<RecoveryPage> {
  bool _busy = false;
  late final _copies = widget.recovery.copies();

  Future<void> _do(Future<void> Function() action) async {
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    try {
      await action();
    } on Object {
      messenger.showSnackBar(const SnackBar(content: Text('Não deu certo. Seus dados continuam guardados no aparelho.')));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final last = _copies.firstOrNull;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text('A sua biblioteca não abriu', style: context.display(TextStyle(fontSize: 26, height: 1.2, fontWeight: FontWeight.w600, color: p.text))),
                const SizedBox(height: 10),
                Text('Os dados continuam neste aparelho e nada foi apagado. Não desinstale o app nem limpe os dados dele: isso, sim, os apagaria.',
                    style: TextStyle(color: p.text, height: 1.45)),
                const SizedBox(height: 22),
                FilledButton(onPressed: _busy ? null : () => _do(widget.retry), child: const Text('Tentar de novo')),
                const SizedBox(height: 8),
                OutlinedButton(
                  onPressed: _busy ? null : () => _do(() async => shareFile(widget.recovery.database, subject: 'Biblioteca do Biblio')),
                  child: const Text('Enviar o arquivo da biblioteca'),
                ),
                if (last != null) ...[
                  const SizedBox(height: 8),
                  TextButton(
                    onPressed: _busy
                        ? null
                        : () async {
                            final ok = await confirmDialog(
                              context,
                              'Voltar à cópia de ${dayName(last.at)}?',
                              'Ela tem ${plural(last.books, 'livro', 'livros')}. O que foi registrado depois dela não aparece no app, '
                                  'mas o arquivo de agora fica guardado no aparelho.',
                              ok: 'Voltar à cópia',
                            );
                            if (ok) await _do(() => widget.goBack(last));
                          },
                    child: Text('Voltar à última cópia (${dayName(last.at)}, ${plural(last.books, 'livro', 'livros')})', textAlign: TextAlign.center),
                  ),
                ],
                if (_busy) const Padding(padding: EdgeInsets.only(top: 18), child: Center(child: CircularProgressIndicator())),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
