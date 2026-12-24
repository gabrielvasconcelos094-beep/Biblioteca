import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/cloth.dart';
import '../../core/prefs.dart';
import '../../core/text.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../data/library_store.dart';
import '../../domain/review.dart';
import '../../services/notifications.dart';

/// Quantas notas novas por dia, quais entram e o aviso da revisão.
class ReviewSettingsPage extends StatelessWidget {
  const ReviewSettingsPage({super.key});
  @override
  Widget build(BuildContext context) {
    final store = context.watch<LibraryStore>();
    final p = context.pal;
    final m = store.reviewReminderMinutes;
    final fmt = Fmt.of(store);
    final time = fmt.time(DateTime(2000, 1, 1, m ~/ 60, m % 60));
    Future<void> reminder(bool on, int minutes) async {
      final svc = context.read<NotificationService>();
      if (on && !store.reviewReminderEnabled && !await svc.requestPermission()) {
        if (context.mounted) toast(context, 'Permita as notificações nas configurações do Android.');
        return;
      }
      await store.setReviewReminder(on, minutes);
      await store.reload();
      await svc.sync(store);
    }

    return Scaffold(
      appBar: ClothBar(title: const Text('Revisão das notas')),
      body: ListView(padding: EdgeInsets.fromLTRB(16, 16, 16, bottomGap(context, 32)), children: [
        Text(
          'Cada nota volta depois de ${kReviewSteps.take(kReviewSteps.length - 1).join(', ')} e ${kReviewSteps.last} dias, se você se lembrar dela. '
          'Se esquecer, volta no dia seguinte. Nos trechos, a cada volta somem mais palavras para você completar.',
          style: TextStyle(color: p.muted, height: 1.45),
        ),
        const SizedBox(height: 18),
        SoftCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('Notas novas por dia', style: TextStyle(color: p.text, fontSize: 16)),
            const SizedBox(height: 10),
            Wrap(spacing: 8, children: [
              for (final n in {0, 3, 5, 10, 20, store.reviewNewPerDay}.toList()..sort())
                ChoiceChip(
                    showCheckmark: false,
                    label: Text(n == 0 ? 'Nenhuma' : '$n'),
                    selected: store.reviewNewPerDay == n,
                    onSelected: (_) => store.setReviewNewPerDay(n)),
            ]),
          ]),
        ),
        const SizedBox(height: 12),
        SoftCard(
          padding: EdgeInsets.zero,
          child: Column(children: [
            SwitchListTile(
              title: const Text('Só as favoritas'),
              subtitle: Text('Entram na revisão ${plural(store.snap.notes.where((n) => n.liked).length, 'nota favorita', 'notas favoritas')}'),
              value: store.reviewLikedOnly,
              onChanged: store.setReviewLikedOnly,
            ),
            SwitchListTile(
              title: const Text('Avisar quando houver revisão'),
              subtitle: Text('Às $time, com uma das notas do dia'),
              value: store.reviewReminderEnabled,
              onChanged: (v) => reminder(v, m),
            ),
            ListTile(
              enabled: store.reviewReminderEnabled,
              title: const Text('Horário do aviso'),
              trailing: Text(time, style: TextStyle(color: store.reviewReminderEnabled ? p.text : p.muted, fontSize: 15)),
              onTap: () async {
                final t = await showTimePicker(context: context, initialTime: TimeOfDay(hour: m ~/ 60, minute: m % 60));
                if (t != null) await reminder(true, t.hour * 60 + t.minute);
              },
            ),
          ]),
        ),
      ]),
    );
  }
}
