import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/app_logo.dart';
import '../../core/cloth.dart';
import '../../core/prefs.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../data/library_store.dart';
import '../../services/device.dart';

/// De onde veio o Biblio, a quem é dedicado e quem o criou. O texto é da pessoa
/// que criou o app: não se altera.
class AboutPage extends StatefulWidget {
  const AboutPage({super.key});
  static const dedication = [
    'O Biblio nasceu de uma dificuldade bastante cotidiana. Sempre que eu visitava meu amigo Gualberto e perguntava por algum livro, ele começava uma longa procura pelas estantes. Procurava aqui, procurava ali, mas nem sempre conseguia encontrar o que estava procurando.',
    'Foi dessas buscas que surgiu a ideia de criar um aplicativo simples: bastaria digitar o título de um livro para descobrir em qual estante e prateleira ele estava guardado.',
    'Com o tempo, porém, a ideia cresceu. O que inicialmente seria apenas uma ferramenta para localizar livros transformou-se também em um espaço para catalogar, acompanhar e registrar leituras. Os aplicativos que utilizávamos não ofereciam exatamente a experiência que procurávamos, e o Biblio acabou se tornando nossa própria resposta a essa insatisfação.',
    'O que começou como uma maneira de encontrar livros nas estantes tornou-se um projeto dedicado a tudo aquilo que acontece entre um livro e outro.',
    'Este aplicativo é dedicado a Gualberto, de onde nasceu sua primeira ideia.',
  ];
  static const author = 'Antonio Gabriel Pereira Vasconcelos';
  static const mail = 'gabrielvasconcelos094@gmail.com';
  @override
  State<AboutPage> createState() => _AboutPageState();
}

class _AboutPageState extends State<AboutPage> {
  late final _version = Device.version();
  int _taps = 0;
  Timer? _reset;

  @override
  void dispose() {
    _reset?.cancel();
    super.dispose();
  }

  /// Sete toques seguidos na versão ligam as opções de desenvolvedor; outros sete, desligam.
  void _tap() {
    final store = context.read<LibraryStore>();
    final on = store.devMode;
    _reset?.cancel();
    _reset = Timer(const Duration(seconds: 3), () => setState(() => _taps = 0));
    setState(() => _taps++);
    if (_taps == 7) {
      _reset?.cancel();
      setState(() => _taps = 0);
      store.setDevMode(!on);
      toast(context, on ? 'Opções de desenvolvedor desligadas.' : 'Opções de desenvolvedor ligadas. Elas estão no Perfil.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final body = context.display(TextStyle(fontSize: 17, height: 1.6, color: p.text));
    return Scaffold(
      appBar: ClothBar(title: const Text('Sobre o Biblio')),
      body: SelectionArea(
        child: ListView(padding: EdgeInsets.fromLTRB(24, 28, 24, bottomGap(context)), children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                const Center(child: AppLogo(size: 72)),
                const SizedBox(height: 34),
                Semantics(
                  header: true,
                  child: Text('A Gualberto',
                      textAlign: TextAlign.center,
                      style: context.display(TextStyle(fontSize: 26, fontStyle: FontStyle.italic, fontWeight: FontWeight.w600, color: p.text))),
                ),
                const SizedBox(height: 22),
                for (final t in AboutPage.dedication) Padding(padding: const EdgeInsets.only(bottom: 16), child: Text(t, style: body)),
                const SizedBox(height: 20),
                Center(child: SizedBox(width: 48, child: Divider(color: p.mark, thickness: 1.5))),
                const SizedBox(height: 20),
                Text('Criado por', textAlign: TextAlign.center, style: TextStyle(color: p.muted)),
                const SizedBox(height: 4),
                Text(AboutPage.author, textAlign: TextAlign.center, style: context.display(TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: p.text))),
                const SizedBox(height: 2),
                Text(AboutPage.mail, textAlign: TextAlign.center, style: TextStyle(color: p.muted)),
                const SizedBox(height: 36),
                FutureBuilder(
                  future: _version,
                  // Fora da seleção de texto, que ficaria com os toques.
                  builder: (_, v) => SelectionContainer.disabled(
                    child: GestureDetector(
                      key: const ValueKey('versão'),
                      behavior: HitTestBehavior.opaque,
                      excludeFromSemantics: true,
                      onTap: _tap,
                      // A contagem ocupa o lugar do texto: um aviso embaixo poderia cobri-lo.
                      child: Stack(alignment: Alignment.center, children: [
                        Opacity(
                          opacity: _taps < 4 ? 1 : 0,
                          child: Text(
                              '${v.data == null ? '' : 'Versão ${v.data}. '}Aplicativo independente de organização de leitura. Os dados ficam só neste aparelho.',
                              textAlign: TextAlign.center,
                              style: TextStyle(color: p.muted, fontSize: 13, height: 1.4)),
                        ),
                        if (_taps >= 4)
                          Text(
                              '${_taps == 6 ? 'Falta 1 toque' : 'Faltam ${7 - _taps} toques'} para ${context.read<LibraryStore>().devMode ? 'desligar' : 'ligar'} as opções de desenvolvedor.',
                              textAlign: TextAlign.center,
                              style: TextStyle(color: p.text, fontSize: 13, height: 1.4)),
                      ]),
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                Center(
                  child: TextButton(
                    onPressed: () => showLicensePage(context: context, applicationName: 'Biblio'),
                    child: const Text('Licenças de código aberto'),
                  ),
                ),
              ]),
            ),
          ),
        ]),
      ),
    );
  }
}
