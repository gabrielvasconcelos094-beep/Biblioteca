import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:local_auth/local_auth.dart';
import 'package:provider/provider.dart';

import '../core/prefs.dart';
import '../core/theme.dart';
import '../data/library_store.dart';
import 'device.dart';

/// Bloqueio por senha numérica (hash com sal; a senha nunca é guardada) e,
/// opcionalmente, biometria do aparelho.
class LockService {
  final LibraryStore store;
  final LocalAuthentication _auth = LocalAuthentication();
  LockService(this.store);

  static String _hash(String salt, String pin) {
    List<int> d = utf8.encode('$salt:$pin');
    for (var i = 0; i < 2000; i++) {
      d = sha256.convert(d).bytes;
    }
    return base64.encode(d);
  }

  Future<void> setPin(String pin) async {
    final salt = base64.encode(List.generate(16, (_) => Random.secure().nextInt(256)));
    await store.putSetting('lock_salt', salt);
    await store.putSetting('lock_hash', _hash(salt, pin));
    await store.putSetting('lock_enabled', '1');
    await Device.hideInRecents(true);
  }

  bool verify(String pin) {
    final salt = store.setting('lock_salt');
    final h = store.setting('lock_hash');
    return salt != null && h != null && _hash(salt, pin) == h;
  }

  Future<void> disable() async {
    for (final k in ['lock_enabled', 'lock_salt', 'lock_hash', 'lock_biometric', 'lock_grace']) {
      await store.removeSetting(k);
    }
    await Device.hideInRecents(false);
  }

  Future<bool> biometricAvailable() async {
    try {
      return await _auth.canCheckBiometrics && await _auth.isDeviceSupported();
    } on Object {
      return false;
    }
  }

  Future<bool> biometricAuth() async {
    try {
      return await _auth.authenticate(
        localizedReason: 'Desbloqueie a Biblioteca',
        biometricOnly: true,
        persistAcrossBackgrounding: true,
      );
    } on Object {
      return false;
    }
  }

  Future<void> setBiometric(bool on) => store.putSetting('lock_biometric', on ? '1' : '0');
}

/// Envolve o app: bloqueia na abertura e ao voltar do segundo plano, passado o
/// tempo que a pessoa escolheu.
/// Fica por cima do navegador (`MaterialApp.builder`): cobre qualquer tela
/// aberta, que continua como estava ao desbloquear.
class LockGate extends StatefulWidget {
  final Widget child;
  const LockGate({super.key, required this.child});

  static int _external = 0;

  /// A senha está na tela (o botão voltar não pode mexer no que está atrás).
  static bool _covering = false;

  /// Roda [action] que abre outro app (câmera, galeria): o app vai para o
  /// segundo plano, mas isso não deve bloquear — senão a tela de senha cobre
  /// a escolha da capa e a foto se perde.
  static Future<T> whileExternal<T>(Future<T> Function() action) async {
    _external++;
    try {
      return await action();
    } finally {
      _external--;
    }
  }
  @override
  State<LockGate> createState() => _LockGateState();
}

class _LockGateState extends State<LockGate> with WidgetsBindingObserver {
  bool _locked = true;
  bool _decided = false;
  DateTime? _pausedAt;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      _pausedAt = LockGate._external > 0 ? null : DateTime.now();
      return;
    }
    final left = _pausedAt;
    if (left == null) return;
    // Antes de "resumed" vêm "hidden" e "inactive": travar já no primeiro não
    // deixa o que estava aberto aparecer por um instante.
    final store = context.read<LibraryStore>();
    if (store.lockEnabled && !_locked && DateTime.now().difference(left).inSeconds >= store.lockGrace) {
      setState(() => _locked = true);
    }
    if (state == AppLifecycleState.resumed) _pausedAt = null;
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<LibraryStore>();
    if (store.loaded && !_decided) {
      _decided = true;
      _locked = store.lockEnabled;
      unawaited(Device.hideInRecents(store.lockEnabled));
    }
    // Sem os dados ainda não se sabe se há senha: a casca mostra a espera.
    final cover = store.loaded && store.lockEnabled && _locked;
    LockGate._covering = cover;
    return Stack(children: [
      ExcludeSemantics(
        excluding: cover,
        child: ExcludeFocus(excluding: cover, child: Offstage(offstage: cover, child: TickerMode(enabled: !cover, child: widget.child))),
      ),
      if (cover) Positioned.fill(child: LockScreen(onUnlocked: () => setState(() => _locked = false))),
    ]);
  }
}

/// Acima do `MaterialApp`, para receber o botão voltar antes do navegador: com
/// a senha na tela, voltar sai do app em vez de fechar o que está atrás.
class LockBackGuard extends StatefulWidget {
  final Widget child;
  const LockBackGuard({super.key, required this.child});
  @override
  State<LockBackGuard> createState() => _LockBackGuardState();
}

class _LockBackGuardState extends State<LockBackGuard> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Future<bool> didPopRoute() async {
    if (!LockGate._covering) return false;
    await SystemNavigator.pop();
    return true;
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

class LockScreen extends StatefulWidget {
  final VoidCallback onUnlocked;
  const LockScreen({super.key, required this.onUnlocked});
  @override
  State<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends State<LockScreen> {
  String _pin = '';
  String? _error;

  /// Erros seguidos e até quando esperar: a senha é curta, tentar todas não pode
  /// ser rápido.
  int _misses = 0;
  DateTime? _waitUntil;

  @override
  void initState() {
    super.initState();
    final store = context.read<LibraryStore>();
    if (store.lockBiometric) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _bio());
    }
  }

  Future<void> _bio() async {
    final ok = await LockService(context.read<LibraryStore>()).biometricAuth();
    if (ok && mounted) widget.onUnlocked();
  }

  void _digit(String d) {
    if (_pin.length >= 8) return;
    setState(() {
      _pin += d;
      _error = null;
    });
  }

  void _submit() {
    final now = DateTime.now();
    final wait = _waitUntil?.difference(now).inSeconds ?? 0;
    if (wait > 0) {
      setState(() {
        _pin = '';
        _error = 'Espere $wait segundos para tentar de novo';
      });
      return;
    }
    if (LockService(context.read<LibraryStore>()).verify(_pin)) {
      widget.onUnlocked();
      return;
    }
    _misses++;
    if (_misses >= 5) _waitUntil = now.add(const Duration(seconds: 30));
    setState(() {
      _pin = '';
      _error = _misses >= 5 ? 'Senha incorreta. Espere 30 segundos' : 'Senha incorreta';
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final store = context.read<LibraryStore>();
    // Com ícone, [label] é o nome dito pelo leitor de tela.
    Widget key(String label, {VoidCallback? onTap, IconData? icon}) => Expanded(
          child: Padding(
            padding: const EdgeInsets.all(6),
            child: SizedBox(
              height: 62,
              child: TextButton(
                onPressed: onTap,
                child: icon != null ? Icon(icon, size: 26, semanticLabel: label) : Text(label, style: const TextStyle(fontSize: 26)),
              ),
            ),
          ),
        );
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(children: [
            const Spacer(),
            Icon(Icons.lock_outline, size: 48, color: p.accent),
            const SizedBox(height: 12),
            const Text('Digite a senha', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
            const SizedBox(height: 16),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              for (var i = 0; i < _pin.length; i++) const Padding(padding: EdgeInsets.all(4), child: Icon(Icons.circle, size: 14)),
              if (_pin.isEmpty) const SizedBox(height: 22),
            ]),
            SizedBox(height: 22, child: _error == null ? null : Semantics(liveRegion: true, child: Text(_error!, style: TextStyle(color: p.danger)))),
            const Spacer(),
            for (final row in [['1', '2', '3'], ['4', '5', '6'], ['7', '8', '9']])
              Row(children: [for (final d in row) key(d, onTap: () => _digit(d))]),
            Row(children: [
              key(store.lockBiometric ? 'Usar biometria' : '', icon: store.lockBiometric ? Icons.fingerprint : null, onTap: store.lockBiometric ? _bio : null),
              key('0', onTap: () => _digit('0')),
              key('Apagar o último número', icon: Icons.backspace_outlined, onTap: () => setState(() => _pin = _pin.isEmpty ? '' : _pin.substring(0, _pin.length - 1))),
            ]),
            const SizedBox(height: 8),
            SizedBox(width: double.infinity, child: FilledButton(onPressed: _pin.length >= 4 ? _submit : null, child: const Text('Desbloquear'))),
          ]),
        ),
      ),
    );
  }
}
