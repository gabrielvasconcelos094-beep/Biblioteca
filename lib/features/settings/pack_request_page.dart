import 'package:flutter/material.dart';

import '../../core/cloth.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../services/import/book_pack.dart';
import '../../services/import/pack_request.dart';
import 'ai_exchange.dart';
import 'pack_page.dart';

/// "Coleção da Pinard" vira um pedido pronto para qualquer IA, e a resposta dela, um
/// pacote para escolher.
class PackRequestPage extends StatefulWidget {
  const PackRequestPage({super.key});
  @override
  State<PackRequestPage> createState() => _PackRequestPageState();
}

class _PackRequestPageState extends State<PackRequestPage> {
  final _what = TextEditingController();

  @override
  void dispose() {
    _what.dispose();
    super.dispose();
  }

  Future<String?> _read(String text) async {
    final BookPack pack;
    try {
      pack = readPackAnswer(text);
    } on FormatException catch (e) {
      return e.message;
    }
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => PackPage(pack)));
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final what = _what.text.trim();
    return Scaffold(
      appBar: ClothBar(title: const Text('Pedir livros a uma IA')),
      body: AiSteps(
        top: Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: SoftCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('Que livros você procura?', style: context.display(TextStyle(fontSize: 19, fontWeight: FontWeight.w600, color: p.text))),
            const SizedBox(height: 12),
            TextField(
              controller: _what,
              minLines: 1,
              maxLines: 4,
              maxLength: 300,
              textCapitalization: TextCapitalization.sentences,
              textInputAction: TextInputAction.done,
              onChanged: (_) => setState(() {}),
              // No cartão, o campo tem a cor do fundo da tela, para se ver onde escrever.
              decoration: InputDecoration(hintText: 'Coleção da Pinard', counterText: '', fillColor: p.background),
            ),
            const SizedBox(height: 10),
            Text('Escreva como falaria com alguém: “livros do Thomas Mann da Companhia das Letras”. Dizer a editora ou a coleção ajuda a vir a edição certa.',
                style: TextStyle(color: p.muted, fontSize: 14, height: 1.4)),
          ]),
        )),
        about: 'As instruções vão prontas: que livros procurar, os dados de cada um e o formato que o Biblio lê. Use uma IA que pesquise na internet. As capas, que as IAs quase nunca conseguem mandar, o Biblio procura sozinho quando você abre a resposta.',
        fileName: packRequestFile(what),
        subject: 'Pedido de livros',
        text: what.isEmpty ? null : () => packRequest(what),
        onAnswer: _read,
      ),
    );
  }
}
