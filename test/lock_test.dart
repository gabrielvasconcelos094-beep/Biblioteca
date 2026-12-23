// Bloqueio por senha: criar, errar, trocar e desligar; nada disso guarda a
// senha em claro nem fecha o diálogo com um erro mudo.
import 'package:biblioteca/core/prefs.dart';
import 'package:biblioteca/features/settings/settings_page.dart';
import 'package:biblioteca/services/lock.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/screens.dart';

void main() {
  setUp(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    // Biometria e "esconder dos recentes" não existem aqui.
    for (final c in ['br.app.biblioteca/device', 'plugins.flutter.io/local_auth']) {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(MethodChannel(c), (_) async => null);
    }
  });

  testWidgets('cria, troca e desliga a senha; erro aparece no próprio diálogo', (t) async {
    final s = await Screens.open(t, sample: false);
    await s.show(t, const LockSettings());
    final lock = LockService(s.store);

    await t.tap(find.text('Proteger com senha'));
    await s.settle(t, 3);
    FilledButton save() => t.widget<FilledButton>(find.ancestor(of: find.text('Salvar a senha'), matching: find.byType(FilledButton)));
    expect(save().onPressed, isNull, reason: 'sem senha não há o que salvar');
    await t.enterText(find.byType(TextField).at(0), '12a34');
    await t.enterText(find.byType(TextField).at(1), '9999');
    await t.pump();
    await t.tap(find.text('Salvar a senha'));
    await s.settle(t, 2);
    expect(find.text('As duas não são iguais'), findsOneWidget);
    expect(s.store.lockEnabled, isFalse);
    await t.enterText(find.byType(TextField).at(1), '1234');
    await t.pump();
    await t.tap(find.text('Salvar a senha'));
    await s.settle(t, 4);
    expect(s.store.lockEnabled, isTrue);
    expect(lock.verify('1234'), isTrue, reason: 'a letra não entra');
    expect(s.store.snap.settings.values, isNot(contains('1234')));

    await t.tap(find.text('Alterar senha'));
    await s.settle(t, 3);
    await t.enterText(find.byType(TextField), '0000');
    await t.pump();
    await t.tap(find.text('Continuar'));
    await s.settle(t, 2);
    expect(find.text('Senha incorreta'), findsOneWidget);
    await t.enterText(find.byType(TextField), '1234');
    await t.pump();
    await t.tap(find.text('Continuar'));
    await s.settle(t, 4);
    await t.enterText(find.byType(TextField).at(0), '567890');
    await t.enterText(find.byType(TextField).at(1), '567890');
    await t.pump();
    await t.tap(find.text('Salvar a senha'));
    await s.settle(t, 4);
    expect(find.text('Senha alterada.'), findsOneWidget);
    expect([lock.verify('1234'), lock.verify('567890')], [false, true]);

    await t.tap(find.text('Proteger com senha'));
    await s.settle(t, 3);
    await t.enterText(find.byType(TextField), '567890');
    await t.pump();
    await t.tap(find.text('Continuar'));
    await s.settle(t, 4);
    expect(s.store.lockEnabled, isFalse);
    expect(s.store.snap.settings.keys.where((k) => k.startsWith('lock_')), isEmpty);
    await t.pump(const Duration(seconds: 6));
    await s.close(t);
  });

  testWidgets('a tela de senha cobre o app e, depois de cinco erros, faz esperar', (t) async {
    final s = await Screens.open(t, sample: false);
    await t.runAsync(() => LockService(s.store).setPin('4321'));
    await t.runAsync(() => s.store.reload());
    await s.show(t, const LockGate(child: Scaffold(body: Text('segredo'))));
    Future<void> type(String pin) async {
      for (final d in pin.split('')) {
        await t.tap(find.text(d));
        await t.pump();
      }
      await t.tap(find.text('Desbloquear'));
      await t.pump();
    }

    expect(find.text('Digite a senha'), findsOneWidget);
    expect(find.text('segredo'), findsNothing);
    for (var i = 0; i < 5; i++) {
      await type('1111');
    }
    expect(find.text('Senha incorreta. Espere 30 segundos'), findsOneWidget);
    await type('4321');
    expect(find.text('segredo'), findsNothing, reason: 'a certa também espera');
    await s.close(t);

    await s.show(t, const LockGate(child: Scaffold(body: Text('segredo'))));
    await type('4321');
    expect(find.text('segredo'), findsOneWidget);
    await s.close(t);
  });

  testWidgets('ao voltar: 15 segundos de folga, ou na hora se a pessoa escolher', (t) async {
    final s = await Screens.open(t, sample: false);
    await t.runAsync(() => LockService(s.store).setPin('4321'));
    await t.runAsync(s.store.reload);
    await s.show(t, const LockSettings());
    expect(find.text('Depois de 15 segundos'), findsOneWidget);
    await t.tap(find.text('Ao voltar, pedir a senha'));
    await s.settle(t, 3);
    await t.tap(find.text('Na hora'));
    await s.settle(t, 4);
    await t.runAsync(s.store.reload);
    expect(s.store.lockGrace, 0);
    await s.close(t);

    Future<void> go(List<AppLifecycleState> way) async {
      for (final x in way) {
        t.binding.handleAppLifecycleStateChanged(x);
      }
      await t.pump();
    }

    const out = [AppLifecycleState.inactive, AppLifecycleState.hidden, AppLifecycleState.paused];
    Future<void> unlock() async {
      for (final d in '4321'.split('')) {
        await t.tap(find.text(d));
        await t.pump();
      }
      await t.tap(find.text('Desbloquear'));
      await t.pump();
    }

    await s.show(t, const LockGate(child: Scaffold(body: Text('segredo'))));
    await unlock();
    expect(find.text('segredo'), findsOneWidget);
    await go(out);
    await go([AppLifecycleState.hidden, AppLifecycleState.inactive]);
    expect(find.text('Digite a senha'), findsOneWidget, reason: 'já coberto antes de o app voltar à frente');
    await go([AppLifecycleState.resumed]);
    await unlock();
    expect(find.text('segredo'), findsOneWidget);

    // Com a folga, uma ida rápida a outro app não pede nada.
    await t.runAsync(() async {
      await s.store.putSetting('lock_grace', '15');
      await s.store.reload();
    });
    await t.pump();
    await go(out);
    await go([AppLifecycleState.hidden, AppLifecycleState.inactive, AppLifecycleState.resumed]);
    expect(find.text('segredo'), findsOneWidget);

    // Escolher uma foto abre outro app, mas faz parte do uso: não trava.
    await t.runAsync(() async {
      await s.store.putSetting('lock_grace', '0');
      await s.store.reload();
    });
    await LockGate.whileExternal(() async {
      await go(out);
      await go([AppLifecycleState.hidden, AppLifecycleState.inactive, AppLifecycleState.resumed]);
    });
    expect(find.text('segredo'), findsOneWidget);
    await s.close(t);
  });
}
