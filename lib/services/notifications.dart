import 'dart:async';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../core/prefs.dart';
import '../data/library_store.dart';
import '../domain/review.dart';
import '../domain/snapshot.dart';
import '../domain/stats.dart';
import '../features/timer/timer_state.dart';
import 'device.dart';

/// Lembrete diário, avisos de devolução (um dia antes, às 9h) e o cronômetro na
/// barra de notificações. Os avisos saem no minuto escolhido quando o Android
/// permite ([exactAllowed]); sem a permissão, ele pode atrasá-los.
class NotificationService {
  final _plugin = FlutterLocalNotificationsPlugin();
  Future<void>? _init;
  // O 2 é o cronômetro (TimerControl.kt). De 10 a 16: um por dia da semana à frente.
  static const _daily = 1, _review = 10;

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

  /// Até o Android 11 não há o que pedir; no 12 e no 13 a permissão já vem dada;
  /// do 14 em diante é preciso autorizar em "Alarmes e lembretes".
  Future<bool> exactAllowed() async {
    await init();
    return (await _android?.canScheduleExactNotifications()) ?? true;
  }

  /// Abre a tela do Android que autoriza a hora exata; devolve se ficou autorizada.
  Future<bool> askExact() async {
    await init();
    return (await _android?.requestExactAlarmsPermission()) ?? false;
  }

  NotificationDetails _details(String channel, String name) => NotificationDetails(
        android: AndroidNotificationDetails(channel, name, importance: Importance.defaultImportance),
      );

  /// Recalcula TODOS os agendamentos a partir das preferências e dos livros.
  Future<void> sync(LibraryStore store) async {
    await init();
    final mode = await exactAllowed() ? AndroidScheduleMode.exactAllowWhileIdle : AndroidScheduleMode.inexactAllowWhileIdle;
    await _plugin.cancelAllPendingNotifications();
    final s = store.snap;
    final now = tz.TZDateTime.now(tz.local);
    if (store.reminderEnabled) {
      final at = nextReminder(DateTime.now(), store.reminderMinutes, skipToday: reminderSkipsToday(store, DateTime.now()));
      final (title, body) = reminderText(s, private: store.lockEnabled);
      await _plugin.zonedSchedule(
        id: _daily,
        title: title,
        body: body,
        scheduledDate: tz.TZDateTime(tz.local, at.year, at.month, at.day, at.hour, at.minute),
        notificationDetails: _details('reminder', 'Lembrete de leitura'),
        androidScheduleMode: mode,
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
          androidScheduleMode: mode,
          payload: 'book:${n.bookId}',
        );
      }
    }
    for (final (i, n) in reviewNotices(store, now).indexed) {
      await _plugin.zonedSchedule(
        id: _review + i,
        title: n.title,
        body: n.body,
        scheduledDate: tz.TZDateTime(tz.local, n.at.year, n.at.month, n.at.day, n.at.hour, n.at.minute),
        notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails('review', 'Revisão das notas',
              importance: Importance.defaultImportance, styleInformation: BigTextStyleInformation(n.body)),
        ),
        androidScheduleMode: mode,
        payload: 'review',
      );
    }
  }

  /// Cronômetro na barra de avisos e no widget: conta, pausa e retoma sem o app
  /// aberto. Com senha no app, o nome do livro não sai dele.
  Future<void> showTimer(LibraryStore store) {
    final t = store.timer;
    final b = t == null ? null : store.snap.book(t.bookId);
    if (t == null || b == null) return hideTimer();
    return Device.showTimer({
      'book': b.id,
      'title': store.lockEnabled ? 'Leitura em curso' : b.title,
      'running': t.running,
      'since': t.running ? t.runFrom!.millisecondsSinceEpoch - t.accumulated * 1000 : 0,
      'elapsed': t.accumulated,
    });
  }

  Future<void> hideTimer() => Device.showTimer(null);
}

/// Próximo lembrete: hoje, se a hora ainda não passou; senão, amanhã. Com
/// [skipToday], hoje fica de fora.
DateTime nextReminder(DateTime now, int minutes, {bool skipToday = false}) {
  final today = DateTime(now.year, now.month, now.day, minutes ~/ 60, minutes % 60);
  if (!skipToday && today.isAfter(now)) return today;
  return DateTime(now.year, now.month, now.day + 1, minutes ~/ 60, minutes % 60);
}

/// Já houve leitura hoje, ou o cronômetro está rodando: lembrar seria ruído.
bool reminderSkipsToday(LibraryStore store, DateTime now) =>
    store.reminderSkipsRead && ((store.timer?.running ?? false) || activeDays(store.snap).contains(dayOf(now)));

/// Texto do lembrete diário: fala do livro em curso, se houver. Com senha no
/// app ([private]), nada do que se lê aparece fora dele.
(String, String) reminderText(Snapshot s, {bool private = false}) {
  if (private) return ('Hora de ler', 'Reserve um tempo para a leitura hoje.');
  final reading = s.withStatus(BookStatus.reading);
  if (reading.isEmpty) {
    final next = s.withStatus(BookStatus.notStarted);
    return ('Hora de ler', next.isEmpty ? 'Reserve um tempo para um livro hoje.' : 'Que tal começar ${next.first.title}?');
  }
  final b = lastRead(s, reading);
  final page = s.currentPage(b), percent = s.percentOf(b);
  if (percent != null && percent > 0) return ('Hora de ler', 'Você parou em $percent% de ${b.title}.');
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

class ReviewNotice {
  final DateTime at;
  final String title, body;
  const ReviewNotice(this.at, this.title, this.body);
}

/// Avisos de revisão dos próximos sete dias, cada um com uma nota do dia. Quem
/// passa uma semana sem abrir o app deixa de ser avisado.
List<ReviewNotice> reviewNotices(LibraryStore store, DateTime now) {
  if (!store.reviewReminderEnabled) return const [];
  final s = store.snap;
  final m = store.reviewReminderMinutes;
  final out = <ReviewNotice>[];
  for (var d = 0; out.length < 7 && d < 8; d++) {
    final at = DateTime(now.year, now.month, now.day + d, m ~/ 60, m % 60);
    if (!at.isAfter(now)) continue;
    final plan = reviewPlan(s, at, newPerDay: store.reviewNewPerDay, likedOnly: store.reviewLikedOnly);
    if (plan.count == 0) continue;
    final n = plan.today.first;
    final title = s.book(n.bookId)?.title ?? '';
    final text = n.kind == 'question' ? splitQuestion(n.body).question : n.body.trim();
    out.add(ReviewNotice(
      at,
      plan.count == 1 ? 'Uma nota para rever' : '${plan.count} notas para rever',
      // Com senha no app, o texto das notas não aparece fora dele.
      store.lockEnabled ? 'Toque para abrir a revisão.' : '${text.length > 220 ? '${text.substring(0, 219)}…' : text}${title.isEmpty ? '' : '\n$title'}',
    ));
  }
  return out;
}

/// Mantém as notificações em dia com os dados: refaz os agendamentos quando algo
/// que os afeta muda, e mostra ou esconde o cronômetro.
class NotificationSync {
  final LibraryStore store;
  final NotificationService service;
  NotificationSync(this.store, this.service);

  String? _plan, _clock;
  Future<void> _queue = Future.value();

  /// Primeiro o que foi tocado com o app fechado; depois, os próximos toques.
  Future<void> start() async {
    await _taps();
    Device.onTimerTap(_taps);
    store.addListener(_check);
    _check();
  }

  Future<void> _taps() async {
    final taps = await Device.takeTimerTaps();
    if (taps.isEmpty) return;
    await store.applyTimerTaps(taps);
    await store.reload();
  }

  void _run(Future<void> Function() job) => _queue = _queue.then((_) => job()).catchError((Object _) {});

  void _check() {
    if (!store.loaded) return;
    final plan = [
      if (store.reminderEnabled)
        '${store.reminderMinutes} ${reminderSkipsToday(store, DateTime.now())} ${reminderText(store.snap, private: store.lockEnabled)}',
      if (store.returnNoticeEnabled)
        for (final n in returnNotices(store.snap)) '${n.id} ${n.due} ${n.text}',
      for (final n in reviewNotices(store, DateTime.now())) '${n.at} ${n.title} ${n.body}',
    ].join('|');
    if (plan != _plan) {
      _plan = plan;
      _run(() => service.sync(store));
    }
    final t = store.timer;
    final clock = t == null ? '' : '${t.bookId} ${t.runFrom} ${t.accumulated} ${store.lockEnabled} ${store.snap.book(t.bookId)?.title}';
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
