import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../data/library_store.dart';
import 'theme.dart';
import 'undo.dart';

/// O vermelho do coração: claro o bastante no escuro, firme no papel.
Color heartColor(BuildContext context) => context.pal.dark ? const Color(0xFFFF7A8A) : const Color(0xFFCF2F4A);

/// O coração de quem já é favorito, para as listas.
class MiniHeart extends StatelessWidget {
  final double size;
  const MiniHeart({super.key, this.size = 14});
  @override
  Widget build(BuildContext context) => Icon(Icons.favorite, size: size, color: heartColor(context), semanticLabel: 'Favorito');
}

/// Marca e desmarca o livro como favorito. Ao marcar, dá um pulinho.
class HeartButton extends StatefulWidget {
  final int bookId;

  /// Cor do contorno, sobre o fundo em que está.
  final Color color;
  const HeartButton(this.bookId, {super.key, required this.color});
  @override
  State<HeartButton> createState() => _HeartButtonState();
}

class _HeartButtonState extends State<HeartButton> with SingleTickerProviderStateMixin {
  late final AnimationController _pop;
  static final _scale = TweenSequence<double>([
    TweenSequenceItem(tween: Tween(begin: 1.0, end: .75), weight: 20),
    TweenSequenceItem(tween: Tween(begin: .75, end: 1.35), weight: 35),
    TweenSequenceItem(tween: Tween(begin: 1.35, end: 1.0), weight: 45),
  ]).chain(CurveTween(curve: Curves.easeOut));

  /// O que se acabou de escolher, enquanto o banco grava.
  bool? _chosen;

  @override
  void initState() {
    super.initState();
    _pop = AnimationController(vsync: this, duration: const Duration(milliseconds: 380));
  }

  @override
  void dispose() {
    _pop.dispose();
    super.dispose();
  }

  Future<void> _tap(LibraryStore store, bool on) async {
    if (_chosen != null) return;
    final messenger = ScaffoldMessenger.of(context);
    final still = MediaQuery.disableAnimationsOf(context);
    setState(() => _chosen = !on);
    if (!on && !still) _pop.forward(from: 0);
    try {
      final undo = await store.undoable(widget.bookId, () => store.setFavorite([widget.bookId], !on));
      await store.reload();
      undoSnack(messenger, on ? 'Saiu dos favoritos.' : 'Está em ${store.snap.favorites?.name ?? 'Favoritos'}.', undo);
    } finally {
      if (mounted) setState(() => _chosen = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<LibraryStore>();
    final saved = store.snap.isFavorite(widget.bookId);
    final on = _chosen ?? saved;
    return IconButton(
      tooltip: on ? 'Tirar dos favoritos' : 'Marcar como favorito',
      isSelected: on,
      onPressed: () => _tap(store, saved),
      icon: ScaleTransition(
        scale: _pop.drive(_scale),
        child: Icon(on ? Icons.favorite : Icons.favorite_border, color: on ? const Color(0xFFFF7A8A) : widget.color),
      ),
    );
  }
}
