import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/theme.dart';
import '../core/widgets.dart';
import '../data/library_store.dart';
import '../features/settings/backup_page.dart';
import '../services/auto_backup.dart';

/// No iPhone, apagar o ícone apaga a biblioteca, e nenhuma cópia fica de fora
/// sozinha. O Início lembra de mandar uma, e se cala por uma semana se pedirem.
class KeepSafeCard extends StatelessWidget {
  final DateTime now;
  const KeepSafeCard({super.key, required this.now});

  static const later = 'copia_fora_depois';

  static bool due(LibraryStore store, DateTime now) {
    if (store.snap.books.length < 5) return false;
    DateTime? at(String k) => DateTime.tryParse(store.setting(k) ?? '');
    final sent = at('backup_sent_last'), wait = at(later);
    return (sent == null || now.difference(sent).inDays >= 30) && (wait == null || now.isAfter(wait));
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final store = context.read<LibraryStore>();
    final sent = context.read<AutoBackup>().lastSent;
    return SoftCard(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 8),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('Guarde uma cópia fora do iPhone', style: context.display(TextStyle(fontSize: 19, fontWeight: FontWeight.w600, color: p.text))),
        const SizedBox(height: 4),
        Text(
          '${sent == null ? 'Sua biblioteca só existe neste aparelho.' : 'A última foi enviada há ${now.difference(sent).inDays} dias.'} '
          'Se o ícone do Biblio for apagado, ela vai junto.',
          style: TextStyle(color: p.muted, height: 1.4),
        ),
        const SizedBox(height: 4),
        Wrap(alignment: WrapAlignment.end, spacing: 4, children: [
          TextButton(onPressed: () => store.putSetting(later, now.add(const Duration(days: 7)).toIso8601String()), child: const Text('Agora não')),
          TextButton(
            onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const BackupPage())),
            child: const Text('Fazer a cópia'),
          ),
        ]),
      ]),
    );
  }
}
