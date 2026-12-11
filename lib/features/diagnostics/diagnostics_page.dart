import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import 'diagnostic_log.dart';

/// Tela de diagnóstico do leitor (oculta: 5 toques no título da biblioteca).
/// Mostra o log por leitura e exporta JSON para ser devolvido após os testes
/// em aparelho físico.
class DiagnosticsPage extends StatelessWidget {
  const DiagnosticsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final log = DiagnosticLog.instance;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Diagnóstico do leitor'),
        actions: [
          StatefulBuilder(
            builder: (_, set) => IconButton(
              tooltip: 'Faixa de depuração na câmera',
              icon: Icon(DiagnosticLog.showScannerHud ? Icons.bug_report : Icons.bug_report_outlined),
              onPressed: () => set(() => DiagnosticLog.showScannerHud = !DiagnosticLog.showScannerHud),
            ),
          ),
          IconButton(
            tooltip: 'Limpar',
            icon: const Icon(Icons.delete_outline),
            onPressed: log.clear,
          ),
          IconButton(
            tooltip: 'Exportar e compartilhar',
            icon: const Icon(Icons.ios_share),
            onPressed: () async {
              final f = await log.export();
              await SharePlus.instance.share(ShareParams(
                files: [XFile(f.path)],
                text: 'Log do leitor ISBN — Biblioteca',
              ));
            },
          ),
        ],
      ),
      body: ListenableBuilder(
        listenable: log,
        builder: (_, _) {
          final items = log.entries.reversed.toList();
          if (items.isEmpty) {
            return const Center(child: Text('Nenhum evento ainda. Abra o leitor e escaneie.'));
          }
          return ListView.separated(
            itemCount: items.length,
            separatorBuilder: (_, _) => const Divider(height: 1),
            itemBuilder: (_, i) {
              final e = items[i];
              final t = e.at.toIso8601String().substring(11, 23);
              return ListTile(
                dense: true,
                title: Text('$t  ${e.kind}',
                    style: const TextStyle(fontFamily: 'monospace', fontWeight: FontWeight.w600)),
                subtitle: Text(e.data.entries.map((x) => '${x.key}=${x.value}').join('  '),
                    style: const TextStyle(fontFamily: 'monospace', fontSize: 11)),
              );
            },
          );
        },
      ),
    );
  }
}
