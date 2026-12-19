import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:local_auth/local_auth.dart';
import 'package:provider/provider.dart';

import '../core/prefs.dart';
import '../core/theme.dart';
import '../data/library_store.dart';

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
  }

  bool verify(String pin) {
    final salt = store.setting('lock_salt');
    final h = store.setting('lock_hash');
    return salt != null && h != null && _hash(salt, pin) == h;
  }

  Future<void> disable() async {
    for (final k in ['lock_enabled', 'lock_salt', 'lock_hash', 'lock_biometric']) {
      await store.removeSetting(k);
    }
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

/// Envolve o app: bloqueia na abertura e ao voltar do segundo plano (>15 s).
class LockGate extends StatefulWidget {
  final Widget child;
  const LockGate({super.key, required this.child});

  static int _external = 0;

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
    final store = context.read<LibraryStore>();
    if (state == AppLifecycleState.paused) {
      _pausedAt = LockGate._external > 0 ? null : DateTime.now();
    } else if (state == AppLifecycleState.resumed && store.lockEnabled) {
      final p = _pausedAt;
      if (p != null && DateTime.now().difference(p) > const Duration(seconds: 15)) {
        setState(() => _locked = true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<LibraryStore>();
    if (!store.loaded) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    if (!_decided) {
      _decided = true;
      _locked = store.lockEnabled;
    }
    if (!store.lockEnabled || !_locked) return widget.child;
    return LockScreen(onUnlocked: () => setState(() => _locked = false));
  }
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
    final ok = LockService(context.read<LibraryStore>()).verify(_pin);
    if (ok) {
      widget.onUnlocked();
    } else {
      setState(() {
        _pin = '';
        _error = 'Senha incorreta';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final store = context.read<LibraryStore>();
    Widget key(String label, {VoidCallback? onTap, IconData? icon}) => Expanded(
          child: Padding(
            padding: const EdgeInsets.all(6),
            child: SizedBox(
              height: 62,
              child: TextButton(
                onPressed: onTap,
                child: icon != null ? Icon(icon, size: 26) : Text(label, style: const TextStyle(fontSize: 26)),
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
            Icon(Icons.lock_outline, size: 48, color: p.primary),
            const SizedBox(height: 12),
            const Text('Digite a senha', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
            const SizedBox(height: 16),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              for (var i = 0; i < _pin.length; i++) const Padding(padding: EdgeInsets.all(4), child: Icon(Icons.circle, size: 14)),
              if (_pin.isEmpty) const SizedBox(height: 22),
            ]),
            SizedBox(height: 22, child: _error == null ? null : Text(_error!, style: const TextStyle(color: BibliotecaColors.danger))),
            const Spacer(),
            for (final row in [['1', '2', '3'], ['4', '5', '6'], ['7', '8', '9']])
              Row(children: [for (final d in row) key(d, onTap: () => _digit(d))]),
            Row(children: [
              key('', icon: store.lockBiometric ? Icons.fingerprint : null, onTap: store.lockBiometric ? _bio : null),
              key('0', onTap: () => _digit('0')),
              key('', icon: Icons.backspace_outlined, onTap: () => setState(() => _pin = _pin.isEmpty ? '' : _pin.substring(0, _pin.length - 1))),
            ]),
            const SizedBox(height: 8),
            SizedBox(width: double.infinity, child: FilledButton(onPressed: _pin.length >= 4 ? _submit : null, child: const Text('Desbloquear'))),
          ]),
        ),
      ),
    );
  }
}
