import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';

import '../data/library_store.dart';

/// Uma tela que fica montada por trás (outra guia aberta, ou outra página por cima) não
/// se refaz a cada registro: espera e se atualiza de uma vez, ao voltar a aparecer.
/// Numa biblioteca grande, refazer as cinco guias a cada página marcada travava o app.
class WhenShown extends StatefulWidget {
  final Widget child;
  const WhenShown({super.key, required this.child});
  @override
  State<WhenShown> createState() => _WhenShownState();
}

class _WhenShownState extends State<WhenShown> {
  bool _shown = true, _late = false;
  VoidCallback? _tell;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Desligado nas guias escondidas e no que uma página inteira cobre.
    _shown = TickerMode.of(context);
    if (_shown && _late) {
      _late = false;
      _tell?.call();
    }
  }

  @override
  Widget build(BuildContext context) => InheritedProvider<LibraryStore>.value(
        value: context.read<LibraryStore>(),
        startListening: (e, store) {
          void changed() => _shown ? e.markNeedsNotifyDependents() : _late = true;
          _tell = e.markNeedsNotifyDependents;
          store.addListener(changed);
          return () {
            store.removeListener(changed);
            _tell = null;
          };
        },
        child: widget.child,
      );
}
