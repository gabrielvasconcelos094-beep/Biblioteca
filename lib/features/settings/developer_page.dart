import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/cloth.dart';
import '../../core/prefs.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../data/library_store.dart';
import '../diagnostics/diagnostics_page.dart';
import 'skoob_import_page.dart';

/// Ferramentas que não são do dia a dia. Só se chega aqui depois de sete toques na
/// versão, em Sobre o Biblio.
class DeveloperPage extends StatelessWidget {
  const DeveloperPage({super.key});

  @override
  Widget build(BuildContext context) {
    void go(Widget w) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => w));
    return Scaffold(
      appBar: ClothBar(title: const Text('Opções de desenvolvedor')),
      body: ListView(padding: EdgeInsets.fromLTRB(16, 16, 16, bottomGap(context)), children: [
        Card(
          margin: EdgeInsets.zero,
          clipBehavior: Clip.antiAlias,
          child: Column(children: [
            ListTile(
              leading: const Icon(Icons.inventory_2_outlined),
              title: const Text('Importar histórico do Skoob'),
              subtitle: const Text('Das capturas de tela para a ficha de cada livro, com a ajuda de uma IA'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => go(const SkoobImportPage()),
            ),
            ListTile(
              leading: const Icon(Icons.bug_report_outlined),
              title: const Text('Diagnóstico do leitor'),
              subtitle: const Text('O registro técnico da câmera'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => go(const DiagnosticsPage()),
            ),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 16, 4, 8),
          child: Text('Desligar esconde estas ferramentas. O que já foi importado continua nos livros.', style: TextStyle(color: context.pal.muted, height: 1.4)),
        ),
        OutlinedButton(
          onPressed: () async {
            await context.read<LibraryStore>().setDevMode(false);
            if (context.mounted) Navigator.of(context).pop();
          },
          child: const Text('Desligar as opções de desenvolvedor'),
        ),
      ]),
    );
  }
}
