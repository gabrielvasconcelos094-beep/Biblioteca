import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../data/app_database.dart';
import '../../data/library_store.dart';
import '../../domain/classes.dart';
import '../../domain/favorites.dart' show yearsWithBooks;
import '../../domain/origins.dart' show originsOf;
import '../../domain/snapshot.dart';
import '../../domain/stats.dart' show DateRange;
import '../../services/auto_backup.dart';

/// Rever com uma IA o que já está preenchido, um ano de cada vez. Só aparece com as
/// opções de desenvolvedor ligadas. No dia a dia, a IA só completa o que falta.

/// Os livros a rever: os terminados em [year] ou, sem ano, todos os que têm título.
List<BookRow> booksToReview(Snapshot s, int? year) =>
    inShelfOrder(s, [for (final b in year == null ? s.books : originsOf(s, DateRange.year(year)).all) if (!isPending(b)) b]);

/// O ano em que a revisão abre: o que se estava vendo, se tem livros terminados.
int? reviewYear(Snapshot s, int? seen) {
  final years = yearsWithBooks(s);
  return years.contains(seen) ? seen : years.firstOrNull;
}

/// Mudou o país ou o ano de vários livros fora da relação da guia Origens, que
/// guarda o que mostra e precisa se refazer.
final originsRewritten = ValueNotifier(0);

/// Escolhe o ano dos livros que vão no pedido.
class ReviewYears extends StatelessWidget {
  final int? year;
  final ValueChanged<int?> onPick;

  /// O que acontece com o que já está preenchido.
  final String note;
  const ReviewYears({super.key, required this.year, required this.onPick, required this.note});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<LibraryStore>().snap;
    final p = context.pal;
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Livros lidos em', style: TextStyle(color: p.muted)),
        const SizedBox(height: 4),
        Wrap(spacing: 8, runSpacing: 2, children: [
          for (final y in <int?>[...yearsWithBooks(s), null])
            ChoiceChip(
              label: CountLabel(y == null ? 'Toda a biblioteca' : '$y', booksToReview(s, y).length),
              selected: y == year,
              showCheckmark: false,
              onSelected: (_) => onPick(y),
            ),
        ]),
        const SizedBox(height: 6),
        Text(note, style: TextStyle(color: p.muted, height: 1.35)),
      ]),
    );
  }
}

/// A cópia de segurança de antes da primeira mudança. Uma por visita: numa revisão em
/// várias partes, vale a biblioteca de antes da primeira.
class ReviewBackup {
  bool _kept = false;

  /// Falso = não deu para guardar, e nada deve mudar.
  Future<bool> keep(BuildContext context) async {
    if (_kept) return true;
    final auto = context.read<AutoBackup?>();
    try {
      await auto?.protect(BackupReason.review);
      return _kept = true;
    } on Object {
      if (context.mounted) toast(context, 'Não deu para guardar a cópia de segurança. Nada foi alterado.');
      return false;
    }
  }
}

/// A porta da revisão dentro das guias de Números.
class ReviewCard extends StatelessWidget {
  final String title, about;
  final Widget page;
  const ReviewCard({super.key, required this.title, required this.about, required this.page});

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Padding(
      padding: const EdgeInsets.only(top: 4, bottom: 12),
      child: SoftCard(
        onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page)),
        child: Row(children: [
          Icon(Icons.auto_awesome_outlined, color: p.accent),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: TextStyle(color: p.text, fontWeight: FontWeight.w600, fontSize: 16)),
              Text(about, style: TextStyle(color: p.muted, height: 1.3)),
            ]),
          ),
          Icon(Icons.chevron_right, color: p.muted),
        ]),
      ),
    );
  }
}
