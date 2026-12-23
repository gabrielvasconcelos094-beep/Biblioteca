// Lembretes: a hora certa, os dias em que ele cala e a permissão de hora exata.
import 'package:biblioteca/core/prefs.dart';
import 'package:biblioteca/data/library_store.dart';
import 'package:biblioteca/domain/snapshot.dart';
import 'package:biblioteca/features/settings/settings_page.dart';
import 'package:biblioteca/features/timer/timer_state.dart';
import 'package:biblioteca/services/notifications.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'support/screens.dart';

class _FakeNotices extends NotificationService {
  bool exact;
  int syncs = 0, asked = 0;
  _FakeNotices({this.exact = true});
  @override
  Future<bool> requestPermission() async => true;
  @override
  Future<bool> exactAllowed() async => exact;
  @override
  Future<bool> askExact() async {
    asked++;
    return exact = true;
  }

  @override
  Future<void> sync(LibraryStore store) async => syncs++;
}

void main() {
  test('próximo lembrete: hoje, amanhã, e a virada do ano', () {
    final now = DateTime(2026, 12, 31, 19, 30);
    expect(nextReminder(now, 20 * 60), DateTime(2026, 12, 31, 20));
    expect(nextReminder(now, 20 * 60, skipToday: true), DateTime(2027, 1, 1, 20));
    expect(nextReminder(now, 8 * 60 + 5), DateTime(2027, 1, 1, 8, 5));
    expect(nextReminder(DateTime(2026, 6, 1, 20), 20 * 60), DateTime(2026, 6, 2, 20), reason: 'no próprio minuto já passou');
  });

  testWidgets('o lembrete cala no dia em que já houve leitura, ou com o cronômetro rodando', (t) async {
    final s = await Screens.open(t);
    final now = DateTime.now();
    // um dia sem nada registrado
    final quiet = DateTime(now.year + 1, now.month, 10, 12);
    expect(reminderSkipsToday(s.store, quiet), isFalse);
    final book = s.store.snap.withStatus(BookStatus.reading).first;
    await t.runAsync(() async {
      await s.store.addSession(book.id, startedAt: quiet.subtract(const Duration(hours: 3)), seconds: 600, startPage: 10, endPage: 14);
      await s.store.reload();
    });
    expect(reminderSkipsToday(s.store, quiet), isTrue);
    await t.runAsync(() async {
      await s.store.setReminderSkipsRead(false);
      await s.store.reload();
    });
    expect(reminderSkipsToday(s.store, quiet), isFalse);
    final other = quiet.add(const Duration(days: 1));
    await t.runAsync(() async {
      await s.store.setReminderSkipsRead(true);
      await s.store.reload();
    });
    expect(reminderSkipsToday(s.store, other), isFalse);
    await t.runAsync(() async {
      await s.store.startTimer(book.id);
      await s.store.reload();
    });
    expect(reminderSkipsToday(s.store, other), isTrue, reason: 'quem está lendo agora não precisa de lembrete');
    await s.close(t);
  });

  testWidgets('página de notificações: liga, pula dias lidos e pede a hora exata só quando falta', (t) async {
    final s = await Screens.open(t);
    final svc = _FakeNotices(exact: false);
    await s.show(t, Provider<NotificationService>.value(value: svc, child: const NotificationSettings()));
    expect(find.text('Às 20:00, nos dias ainda sem leitura'), findsOneWidget);
    await t.tap(find.text('Lembrete de leitura'));
    await s.settle(t, 4);
    expect(s.store.reminderEnabled, isTrue);
    expect(svc.syncs, 1);
    await t.tap(find.text('Pular os dias com leitura'));
    await s.settle(t, 4);
    expect(find.text('Todos os dias às 20:00'), findsOneWidget);
    expect(svc.syncs, 2);
    expect(find.text('Avisos na hora exata'), findsOneWidget);
    await t.tap(find.text('Permitir'));
    await s.settle(t, 4);
    expect(svc.asked, 1);
    expect(svc.syncs, 3, reason: 'os agendamentos são refeitos com a hora exata');
    expect(find.text('Avisos na hora exata'), findsNothing);
    await s.close(t);
  });
}
