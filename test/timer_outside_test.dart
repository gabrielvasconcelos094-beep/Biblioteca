// O cronômetro fora do app: botões da notificação e do widget, com o app fechado
// ou aberto, e o "Terminar" que cai na pergunta da página.
import 'package:biblioteca/data/library_store.dart';
import 'package:biblioteca/domain/snapshot.dart';
import 'package:biblioteca/features/shell/main_shell.dart';
import 'package:biblioteca/features/timer/timer_state.dart';
import 'package:biblioteca/services/home_widget.dart';
import 'package:biblioteca/services/launch_actions.dart';
import 'package:biblioteca/services/notifications.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'support/screens.dart';

const _channel = MethodChannel('br.app.biblioteca/device');

/// O lado Android de mentira: guarda o que o app manda e devolve os toques.
class _Android {
  final List<Map<Object?, Object?>?> shown = [];
  List<Map<String, Object>> taps = [];
  final WidgetTester t;
  _Android(this.t) {
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(_channel, (c) async {
      if (c.method == 'timer') shown.add(c.arguments as Map<Object?, Object?>?);
      if (c.method == 'timerTaps') {
        final l = taps;
        taps = [];
        return l;
      }
      return null;
    });
    addTearDown(() => t.binding.defaultBinaryMessenger.setMockMethodCallHandler(_channel, null));
  }

  Future<void> ping() => t.binding.defaultBinaryMessenger
      .handlePlatformMessage(_channel.name, const StandardMethodCodec().encodeMethodCall(const MethodCall('timerTap')), (_) {});
}

/// Sem o plugin de notificações, que não existe nos testes.
class _Quiet extends NotificationService {
  @override
  Future<void> sync(LibraryStore store) async {}
  @override
  Future<bool> requestPermission() async => true;
}

void main() {
  testWidgets('pausa e retomada feitas com o app fechado valem na hora em que aconteceram', (t) async {
    final s = await Screens.open(t);
    final id = s.store.snap.withStatus(BookStatus.reading).first.id;
    final t0 = DateTime(2026, 6, 1, 20);
    await t.runAsync(() async {
      await s.store.startTimer(id, now: t0);
      await s.store.reload();
      await s.store.applyTimerTaps([
        (pause: false, at: t0.subtract(const Duration(days: 1))), // de outra sessão
        (pause: true, at: t0.add(const Duration(minutes: 10))),
        (pause: true, at: t0.add(const Duration(minutes: 12))), // já estava em pausa
        (pause: false, at: t0.add(const Duration(minutes: 30))),
        (pause: true, at: t0.add(const Duration(minutes: 35))),
      ]);
      await s.store.reload();
    });
    expect((s.store.timer!.running, s.store.timer!.accumulated), (false, 15 * 60));
    expect(s.store.timer!.startedAt, t0);
    await t.runAsync(() async {
      await s.store.discardTimer();
      await s.store.reload();
      await s.store.applyTimerTaps([(pause: false, at: t0)]);
      await s.store.reload();
    });
    expect(s.store.timer, isNull, reason: 'um toque atrasado não ressuscita a sessão');
    await s.close(t);
  });

  testWidgets('ao abrir, aplica o que foi tocado; aberto, obedece na hora', (t) async {
    final s = await Screens.open(t);
    final android = _Android(t);
    final book = s.store.snap.withStatus(BookStatus.reading).first;
    // o Android anota em milissegundos
    final t0 = DateTime.fromMillisecondsSinceEpoch(DateTime.now().millisecondsSinceEpoch - 40 * 60 * 1000);
    await t.runAsync(() async {
      await s.store.startTimer(book.id, now: t0);
      await s.store.reload();
      android.taps = [
        {'pause': true, 'at': t0.add(const Duration(minutes: 25)).millisecondsSinceEpoch}
      ];
      await NotificationSync(s.store, _Quiet()).start();
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    expect((s.store.timer!.running, s.store.timer!.accumulated), (false, 25 * 60));
    expect(android.shown.last, containsPair('running', false));
    expect(android.shown.last, containsPair('elapsed', 25 * 60));
    expect(android.shown.last!['title'], book.title);

    final back = DateTime.now();
    await t.runAsync(() async {
      android.taps = [
        {'pause': false, 'at': back.millisecondsSinceEpoch}
      ];
      await android.ping();
      await Future<void>.delayed(const Duration(milliseconds: 200));
    });
    expect(s.store.timer!.running, isTrue);
    expect(android.shown.last, containsPair('since', back.millisecondsSinceEpoch - 25 * 60 * 1000));

    // com senha no app, o nome do livro não aparece na barra
    await t.runAsync(() async {
      await s.store.putSetting('lock_enabled', '1');
      await s.store.reload();
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    expect(android.shown.last!['title'], 'Leitura em curso');

    await t.runAsync(() async {
      await s.store.discardTimer();
      await s.store.reload();
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    expect(android.shown.last, isNull);
    await s.close(t);
  });

  testWidgets('o widget acompanha o livro do cronômetro', (t) async {
    final s = await Screens.open(t);
    final now = DateTime.now();
    final other = s.store.snap.withStatus(BookStatus.reading).firstWhere((b) => b.id != widgetData(s.store, now)['id']);
    await t.runAsync(() async {
      await s.store.startTimer(other.id);
      await s.store.reload();
    });
    expect(widgetData(s.store, now)['id'], other.id);
    await s.close(t);
  });

  testWidgets('"Terminar" fora do app abre a pergunta da página, uma vez só', (t) async {
    final s = await Screens.open(t);
    final launch = LaunchActions();
    addTearDown(launch.dispose);
    final id = s.store.snap.withStatus(BookStatus.reading).first.id;
    await t.runAsync(() async {
      await s.store.startTimer(id, now: DateTime.now().subtract(const Duration(minutes: 5)));
      await s.store.reload();
    });
    await s.show(t, ChangeNotifierProvider<LaunchActions>.value(value: launch, child: const MainShell()));
    launch.open('finish');
    await s.settle(t, 6);
    expect(find.text('Em que página você parou?'), findsOneWidget);
    launch.open('finish');
    await s.settle(t, 6);
    expect(find.text('Em que página você parou?'), findsOneWidget);
    expect(s.store.timer, isNotNull);
    await t.binding.handlePopRoute();
    await s.settle(t, 8);
    expect(s.store.timer!.running, isTrue, reason: 'fechou sem decidir: continua contando');
    await s.close(t);
  });
}
