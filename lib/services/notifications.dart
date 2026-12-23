import 'dart:async';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../core/prefs.dart';
import '../data/library_store.dart';
import '../domain/snapshot.dart';
import '../features/timer/timer_state.dart';

/// Lembrete diário, avisos de devolução (um dia antes, às 9h) e o cronômetro na
/// barra de notificações. Agendamentos inexatos (sem permissão de alarme exato).
class NotificationService {
  final _plugin = FlutterLocalNotificationsPlugin();
  Future<void>? _init;
  static const _daily = 1, _timer = 2;

  /// Toque numa notificação: recebe o destino ("timer", "book:12"…).
  void Function(String target)? onOpen;

  Future<void> init() => _init ??= _doInit();

  Future<void> _doInit() async {
    tzdata.initializeTimeZones();
    try {
      final name = (await FlutterTimezone.getLocalTimezone()).identifier;
      tz.setLocalLocation(tz.getLocation(name));
    } on Object {
      tz.setLocalLocation(tz.UTC);
    }
    await _plugin.initialize(
      settings: const InitializationSettings(android: AndroidInitializationSettings('ic_stat_book')),
      onDidReceiveNotificationResponse: (r) => _open(r.payload),
    );
    final launch = await _plugin.getNotificationAppLaunchDetails();
    if (launch?.didNotificationLaunchApp ?? false) _open(launch!.notificationResponse?.payload);
  }

  void _open(String? payload) {
    if (payload != null && payload.isNotEmpty) onOpen?.call(payload);
  }

  AndroidFlutterLocalNotificationsPlugin? get _android =>
      _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();

  Future<bool> requestPermission() async {
    await init();
    return (await _android?.requestNotificationsPermission()) ?? false;
  }

  NotificationDetails _details(String channel, String name) => NotificationDetails(
        android: AndroidNotificationDetails(channel, name, importance: Importance.defaultImportance),
      );

  /// Recalcula TODOS os agendamentos a partir das preferências e dos livros.
  Future<void> sync(LibraryStore store) async {
    await init();
    await _plugin.cancelAllPendingNotifications();
    final s = store.snap;
    final now = tz.TZDateTime.now(tz.local);
    if (store.reminderEnabled) {
      final m = store.reminderMinutes;
      var at = tz.TZDateTime(tz.local, now.year, now.month, now.day, m ~/ 60, m % 60);
      if (!at.isAfter(now)) at = tz.TZDateTime(tz.local, now.year, now.month, now.day + 1, m ~/ 60, m % 60);
      final (title, body) = reminderText(s);
      await _plugin.zonedSchedule(
        id: _daily,
        title: title,
        body: body,
        scheduledDate: at,
        notificationDetails: _details('reminder', 'Lembrete de leitura'),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        matchDateTimeComponents: DateTimeComponents.time,
        payload: 'home',
      );
    }
    if (store.returnNoticeEnabled) {
      for (final n in returnNotices(s)) {
        // Véspera no calendário (e não "24 h antes": o horário de verão muda isso).
        final at = tz.TZDateTime(tz.local, n.due.year, n.due.month, n.due.day - 1, 9);
        if (!at.isAfter(now)) continue;
        await _plugin.zonedSchedule(
          id: n.id,
          title: 'Devolução amanhã',
          body: n.text,
          scheduledDate: at,
          notificationDetails: _details('return', 'Devolução de livros'),
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          payload: 'book:${n.bookId}',
        );
      }
    }
  }

  /// Cronômetro na barra: conta sozinho, sem o app aberto.
  Future<void> showTimer(LibraryStore store) async {
    final t = store.timer;
    final b = t == null ? null : store.snap.book(t.bookId);
    if (t == null || b == null) return hideTimer();
    await init();
    final now = DateTime.now();
    await _plugin.show(
      id: _timer,
      title: b.title,
      body: t.running ? 'Lendo' : 'Em pausa, ${Fmt.duration(t.elapsed(now))}',
      payload: 'timer',
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          'timer',
          'Cronômetro de leitura',
          importance: Importance.low,
          priority: Priority.low,
          ongoing: t.running,
          autoCancel: false,
          onlyAlertOnce: true,
          playSound: false,
          enableVibration: false,
          category: AndroidNotificationCategory.stopwatch,
          showWhen: t.running,
          usesChronometer: t.running,
          when: t.running ? now.millisecondsSinceEpoch - t.elapsed(now) * 1000 : null,
        ),
      ),
    );
  }

  Future<void> hideTimer() async {
    await init();
    await _plugin.cancel(id: _timer);
  }
}

/// Texto do lembrete diário: fala do livro em curso, se houver.
(String, String) reminderText(Snapshot s) {
  final reading = s.withStatus(BookStatus.reading);
  if (reading.isEmpty) {
    final next = s.withStatus(BookStatus.notStarted);
    return ('Hora de ler', next.isEmpty ? 'Reserve um tempo para um livro hoje.' : 'Que tal começar ${next.first.title}?');
  }
  final b = lastRead(s, reading);
  final page = s.currentPage(b);
  return ('Hora de ler', page > 0 ? 'Você parou na página $page de ${b.title}.' : '${b.title} espera por você.');
}

class ReturnNotice {
  final int id, bookId;
  final DateTime due;
  final String text;
  const ReturnNotice(this.id, this.bookId, this.due, this.text);
}

/// Devoluções nos dois sentidos: livro de alguém comigo e livro meu com alguém.
List<ReturnNotice> returnNotices(Snapshot s) => [
      for (final b in s.books)
        if (b.dueAt != null) ReturnNotice(100000 + b.id, b.id, b.dueAt!, 'Amanhã vence o prazo para devolver ${b.title}.'),
      for (final l in s.loans)
        if (l.returnedAt == null && l.dueAt != null && s.book(l.bookId) != null)
          ReturnNotice(500000 + l.id, l.bookId, l.dueAt!, '${l.person} combinou de devolver ${s.book(l.bookId)!.title} amanhã.'),
    ];

/// Mantém as notificações em dia com os dados: refaz os agendamentos quando algo
/// que os afeta muda, e mostra ou esconde o cronômetro.
class NotificationSync {
  final LibraryStore store;
  final NotificationService service;
  NotificationSync(this.store, this.service);

  String? _plan, _clock;
  Future<void> _queue = Future.value();

  void start() {
    store.addListener(_check);
    _check();
  }

  void _run(Future<void> Function() job) => _queue = _queue.then((_) => job()).catchError((Object _) {});

  void _check() {
    if (!store.loaded) return;
    final plan = [
      if (store.reminderEnabled) '${store.reminderMinutes} ${reminderText(store.snap)}',
      if (store.returnNoticeEnabled)
        for (final n in returnNotices(store.snap)) '${n.id} ${n.due} ${n.text}',
    ].join('|');
    if (plan != _plan) {
      _plan = plan;
      _run(() => service.sync(store));
    }
    final t = store.timer;
    final clock = t == null ? '' : '${t.bookId} ${t.runFrom} ${t.accumulated}';
    if (clock != (_clock ?? '')) {
      _clock = clock;
      _run(() async {
        if (t == null) return service.hideTimer();
        // Só na primeira vez: sem a permissão o cronômetro funciona igual.
        if (store.setting('timer_notice_asked') == null) {
          await store.putSetting('timer_notice_asked', '1');
          await service.requestPermission();
        }
        await service.showTimer(store);
      });
    }
  }
}
