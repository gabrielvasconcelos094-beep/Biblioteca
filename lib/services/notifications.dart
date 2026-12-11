import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../core/prefs.dart';
import '../data/library_store.dart';

/// Lembrete diário de leitura e aviso de devolução (um dia antes, às 9h).
/// Agendamentos inexatos (sem permissão de alarme exato).
class NotificationService {
  final _plugin = FlutterLocalNotificationsPlugin();
  bool _ready = false;
  static const _daily = 1;

  Future<void> init() async {
    if (_ready) return;
    tzdata.initializeTimeZones();
    try {
      final name = (await FlutterTimezone.getLocalTimezone()).identifier;
      tz.setLocalLocation(tz.getLocation(name));
    } on Object {
      tz.setLocalLocation(tz.UTC);
    }
    await _plugin.initialize(
      settings: const InitializationSettings(android: AndroidInitializationSettings('@mipmap/ic_launcher')),
    );
    _ready = true;
  }

  Future<bool> requestPermission() async {
    await init();
    final a = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    return (await a?.requestNotificationsPermission()) ?? false;
  }

  NotificationDetails _details(String channel, String name) => NotificationDetails(
        android: AndroidNotificationDetails(channel, name, importance: Importance.defaultImportance),
      );

  /// Recalcula TODOS os agendamentos a partir das preferências e dos livros.
  Future<void> sync(LibraryStore store) async {
    await init();
    await _plugin.cancelAllPendingNotifications();
    final now = tz.TZDateTime.now(tz.local);
    if (store.reminderEnabled) {
      final m = store.reminderMinutes;
      var at = tz.TZDateTime(tz.local, now.year, now.month, now.day, m ~/ 60, m % 60);
      if (!at.isAfter(now)) at = at.add(const Duration(days: 1));
      await _plugin.zonedSchedule(
        id: _daily,
        title: 'Hora de ler 📖',
        body: 'Reserve um tempinho para o seu livro hoje.',
        scheduledDate: at,
        notificationDetails: _details('reminder', 'Lembrete de leitura'),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        matchDateTimeComponents: DateTimeComponents.time,
      );
    }
    if (store.returnNoticeEnabled) {
      for (final b in store.snap.books) {
        final due = b.dueAt;
        if (due == null) continue;
        final at = tz.TZDateTime(tz.local, due.year, due.month, due.day, 9).subtract(const Duration(days: 1));
        if (!at.isAfter(now)) continue;
        await _plugin.zonedSchedule(
          id: 1000 + b.id,
          title: 'Devolução amanhã',
          body: '“${b.title}” deve ser devolvido amanhã.',
          scheduledDate: at,
          notificationDetails: _details('return', 'Devolução de livros'),
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        );
      }
    }
  }
}
