import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/app_logo.dart';
import '../../core/cloth.dart';
import '../../core/prefs.dart';
import '../../core/text.dart';
import '../../core/theme.dart';
import '../../data/library_store.dart';

/// Pergunta o nome uma vez, na primeira abertura; depois mostra [child].
class WelcomeGate extends StatelessWidget {
  final Widget child;
  const WelcomeGate({super.key, required this.child});
  @override
  Widget build(BuildContext context) {
    final ask = context.select<LibraryStore, bool>((s) => s.loaded && s.readerName.isEmpty && !s.nameAsked);
    return AnimatedSwitcher(
      duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 450),
      child: ask ? const WelcomePage() : child,
    );
  }
}

/// A primeira tela do app: quem lê diz como quer ser chamado, e o cumprimento já
/// responde enquanto a pessoa escreve.
class WelcomePage extends StatefulWidget {
  const WelcomePage({super.key});
  @override
  State<WelcomePage> createState() => _WelcomePageState();
}

class _WelcomePageState extends State<WelcomePage> {
  final _name = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _enter(String name) async {
    if (_busy) return;
    setState(() => _busy = true);
    FocusScope.of(context).unfocus();
    await context.read<LibraryStore>().answerName(name);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final name = _name.text.trim();
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        body: Stack(fit: StackFit.expand, children: [
          const Cloth(),
          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(24, 24, 24, 24),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 460),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
                    const Center(child: AppLogo(size: 76)),
                    const SizedBox(height: 26),
                    Text(greeting(DateTime.now(), name),
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: context.display(const TextStyle(color: Colors.white, fontSize: 32, height: 1.2, fontWeight: FontWeight.w600))),
                    const SizedBox(height: 24),
                    Material(
                      color: p.background,
                      elevation: 6,
                      shadowColor: Colors.black45,
                      borderRadius: BorderRadius.circular(22),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(20, 22, 20, 12),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                          Text('Como você se chama?', style: context.display(TextStyle(fontSize: 22, fontWeight: FontWeight.w600, color: p.text))),
                          const SizedBox(height: 6),
                          Text('O nome aparece no Início, no perfil e na sua retrospectiva. Dá para trocar depois, nas configurações.', style: TextStyle(color: p.muted, height: 1.35)),
                          const SizedBox(height: 16),
                          TextField(
                            controller: _name,
                            textCapitalization: TextCapitalization.words,
                            textInputAction: TextInputAction.done,
                            autofillHints: const [AutofillHints.givenName],
                            inputFormatters: [LengthLimitingTextInputFormatter(40)],
                            decoration: const InputDecoration(labelText: 'Seu nome'),
                            onChanged: (_) => setState(() {}),
                            onSubmitted: (v) => v.trim().isEmpty ? null : _enter(v),
                          ),
                          const SizedBox(height: 16),
                          FilledButton(onPressed: name.isEmpty || _busy ? null : () => _enter(name), child: const Text('Entrar na biblioteca')),
                          TextButton(onPressed: _busy ? null : () => _enter(''), child: const Text('Prefiro não dizer')),
                        ]),
                      ),
                    ),
                  ]),
                ),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}
