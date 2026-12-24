import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/app_logo.dart';
import '../../core/cloth.dart';
import '../../core/poster.dart';
import '../../core/prefs.dart';
import '../../core/text.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../data/library_store.dart';
import '../../domain/rewind.dart';
import '../goals/goals_page.dart';
import '../stats/charts.dart' show number;
import 'favorites_page.dart';
import 'scenes.dart';
import 'stage.dart';

/// O ano contado em quadros que passam sozinhos, como um livro que alguém
/// folheia para você. Tocar nos lados anda, segurar para, e cada quadro sai como
/// imagem.
class RewindPage extends StatefulWidget {
  final int year;
  final DateTime? now;
  const RewindPage({super.key, required this.year, this.now});
  @override
  State<RewindPage> createState() => _RewindPageState();
}

class _RewindPageState extends State<RewindPage> with TickerProviderStateMixin {
  /// Em que ponto do livro se está: 2,3 = virando a terceira folha.
  late final _turn = AnimationController(vsync: this, upperBound: 99);

  /// Entrada do quadro atual, em segundos.
  late final _enter = AnimationController(vsync: this, upperBound: Stage.end, duration: Duration(milliseconds: (Stage.end * 1000).round()));

  /// Quanto falta para virar sozinho.
  late final _clock = AnimationController(vsync: this)..addStatusListener(_onClock);
  late final _drift = AnimationController(vsync: this, upperBound: 3600, duration: const Duration(hours: 1));

  final _copyKey = GlobalKey();
  int _at = 0;
  bool _paused = false, _started = false, _busy = false;
  int? _copy; // quadro sendo desenhado para virar imagem
  late PaperMarble _marble = marbleOf(widget.year);
  List<Scene> _scenes = const [];

  @override
  void initState() {
    super.initState();
    // Sem quadros (ano vazio ou ainda fechado) ninguém os usa, e nascer já no
    // dispose não pode.
    for (final c in [_turn, _enter, _clock, _drift]) {
      c.value = 0;
    }
  }

  @override
  void dispose() {
    _turn.dispose();
    _enter.dispose();
    _clock.dispose();
    _drift.dispose();
    super.dispose();
  }

  bool get _still => MediaQuery.disableAnimationsOf(context);

  /// Com leitor de tela, ou sem animações, quem vira a folha é a pessoa.
  bool get _auto => !_still && !MediaQuery.accessibleNavigationOf(context);

  void _onClock(AnimationStatus s) {
    if (s == AnimationStatus.completed && _at < _scenes.length - 1) _go(_at + 1);
  }

  void _begin() {
    if (_still) {
      _enter.value = Stage.end;
    } else {
      _enter.forward(from: 0);
      if (_scenes[_at].id == 'abertura') {
        _drift.forward();
      } else {
        _drift.stop();
      }
    }
    _clock.duration = Duration(milliseconds: (_scenes[_at].seconds * 1000).round());
    _clock.value = 0;
    if (_auto && !_paused) _clock.forward();
  }

  void _go(int to) {
    if (to < 0 || to >= _scenes.length) return;
    final back = to < _at;
    setState(() => _at = to);
    if (_still) {
      _turn.value = to.toDouble();
    } else {
      _turn.animateTo(to.toDouble(), duration: Duration(milliseconds: back ? 420 : 620), curve: Curves.easeInOutCubic);
    }
    _begin();
    if (back) _enter.value = Stage.end; // o que já se viu volta inteiro
  }

  void _hold() => _clock.stop();
  void _resume() {
    if (_auto && !_paused && !_busy && !_clock.isAnimating && _clock.value < 1) _clock.forward();
  }

  void _pauseOrPlay() {
    setState(() => _paused = !_paused);
    if (_paused) {
      _hold();
    } else if (_clock.value >= 1) {
      _go(_at < _scenes.length - 1 ? _at + 1 : 0);
    } else {
      _resume();
    }
  }

  void _dragEnd(double velocity) {
    final to = velocity < -250
        ? _at + 1
        : velocity > 250
            ? _at - 1
            : _turn.value.round();
    final target = to.clamp(math.max(0, _at - 1), math.min(_scenes.length - 1, _at + 1)).toInt();
    if (target == _at) {
      _turn.animateTo(_at.toDouble(), duration: const Duration(milliseconds: 260), curve: Curves.easeOut);
      _resume();
    } else {
      _go(target);
    }
  }

  /// Desenha cada quadro inteiro, fora da vista, no tamanho de um story.
  Future<Map<String, List<int>>> _images(Iterable<int> which) async {
    final out = <String, List<int>>{};
    try {
      for (final i in which) {
        setState(() => _copy = i);
        await WidgetsBinding.instance.endOfFrame;
        await _coversReady();
        if (!mounted) break;
        setState(() {}); // mais um quadro, já com as capas abertas
        await WidgetsBinding.instance.endOfFrame;
        if (!mounted) break;
        out['leitura-${widget.year}-${(i + 1).toString().padLeft(2, '0')}-${_scenes[i].id}'] = await posterPng(_copyKey);
      }
    } finally {
      if (mounted) setState(() => _copy = null);
    }
    return out;
  }

  /// Espera cada capa do quadro abrir neste tamanho: sem isso ela sairia vazia.
  Future<void> _coversReady() async {
    final root = _copyKey.currentContext;
    if (root == null) return;
    final images = <ImageProvider>{};
    void look(Element e) {
      if (e.widget case Image(:final image)) images.add(image);
      e.visitChildren(look);
    }

    (root as Element).visitChildren(look);
    await Future.wait([
      for (final x in images) precacheImage(x, root, onError: (_, _) {}).timeout(const Duration(seconds: 4), onTimeout: () {}),
    ]);
  }

  Future<void> _export(Future<void> Function() run) async {
    _hold();
    setState(() => _busy = true);
    await run();
    if (!mounted) return;
    setState(() => _busy = false);
    _resume();
  }

  Future<void> _favorites() async {
    _hold();
    await openFavorites(context, widget.year);
    if (!mounted) return;
    // o quadro entra de novo, já com a escolha
    _begin();
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<LibraryStore>();
    final now = widget.now ?? DateTime.now();
    final year = widget.year;
    if (!rewindOpen(year, now)) {
      return Scaffold(
        appBar: ClothBar(title: Text('Retrospectiva de $year')),
        body: EmptyState(icon: Icons.auto_awesome_outlined, text: 'A retrospectiva de $year abre em 1º de dezembro.'),
      );
    }
    final story = yearStory(store.snap, year, now: now);
    if (story.isEmpty) {
      return Scaffold(
        appBar: ClothBar(title: Text('Retrospectiva de $year')),
        body: EmptyState(icon: Icons.auto_awesome_outlined, text: 'Ainda não há leituras registradas em $year.'),
      );
    }
    List<Scene> scenes(ValueChanged<PaperMarble>? pick, [VoidCallback? favorites]) => scenesOf(
          y: story,
          s: store.snap,
          now: now,
          goal: store.yearGoal(year, now: now)?.books,
          reader: store.readerName.trim(),
          marble: _marble,
          onMarble: pick,
          onFavorites: favorites,
        );
    _scenes = scenes((m) => setState(() => _marble = m), _favorites);
    _at = _at.clamp(0, _scenes.length - 1);
    if (!_started) {
      _started = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _begin();
      });
    }
    final scene = _scenes[_at], n = _scenes.length;
    final last = _at == n - 1;
    final askGoal = last && year >= now.year && store.yearGoal(year + 1) == null;
    final text = _summary(story);
    final button = TextButton.styleFrom(foregroundColor: scene.ink, disabledForegroundColor: scene.ink.withValues(alpha: .75), disabledIconColor: scene.ink.withValues(alpha: .75), padding: const EdgeInsets.symmetric(horizontal: 12), minimumSize: const Size(48, 48));

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: scene.ink == paper ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      child: Scaffold(
        backgroundColor: scene.ground,
        body: LayoutBuilder(builder: (context, box) {
          final safe = MediaQuery.paddingOf(context);
          return Stack(fit: StackFit.expand, children: [
            if (_copy case final i?)
              Align(
                alignment: Alignment.topLeft,
                child: OverflowBox(
                  alignment: Alignment.topLeft,
                  minWidth: 0,
                  minHeight: 0,
                  maxWidth: Stage.width,
                  maxHeight: 640,
                  child: RepaintBoundary(key: _copyKey, child: _Copy(scenes(null)[i], year)),
                ),
              ),
            Positioned.fill(
              child: Semantics(
                container: true,
                explicitChildNodes: true,
                label: 'Quadro ${_at + 1} de $n',
                value: ' ',
                increasedValue: ' ',
                decreasedValue: ' ',
                onIncrease: last ? null : () => _go(_at + 1),
                onDecrease: _at == 0 ? null : () => _go(_at - 1),
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTapDown: (_) => _hold(),
                  onTapUp: (d) => d.localPosition.dx < box.maxWidth * .32 ? _go(_at - 1) : (last ? _resume() : _go(_at + 1)),
                  onLongPressEnd: (_) => _resume(),
                  onLongPressCancel: _resume,
                  onHorizontalDragStart: (_) => _hold(),
                  onHorizontalDragUpdate: (d) => _turn.value = (_turn.value - d.delta.dx / box.maxWidth).clamp(math.max(0.0, _at - 1.0), math.min(n - 1.0, _at + 1.0)),
                  onHorizontalDragEnd: (d) => _dragEnd(d.primaryVelocity ?? 0),
                  child: AnimatedBuilder(
                    animation: _turn,
                    builder: (context, _) {
                      final i = _turn.value.floor().clamp(0, n - 1), f = _turn.value - i;
                      return Stack(fit: StackFit.expand, children: [
                        if (f > 0 && i + 1 < n) _sheet(i + 1, box.biggest, safe),
                        _Turning(f, key: ValueKey('folha $i'), child: _sheet(i, box.biggest, safe)),
                      ]);
                    },
                  ),
                ),
              ),
            ),
            Positioned(
              top: safe.top + 4,
              left: 14,
              right: 4,
              child: Row(children: [
                Expanded(child: ExcludeSemantics(child: _Segments(n: n, at: _at, clock: _clock, auto: _auto, ink: scene.ink))),
                const SizedBox(width: 4),
                if (_auto)
                  IconButton(
                    tooltip: _paused ? 'Continuar' : 'Pausar',
                    onPressed: _pauseOrPlay,
                    icon: Icon(_paused ? Icons.play_arrow_rounded : Icons.pause_rounded, color: scene.ink),
                  ),
                IconButton(tooltip: 'Fechar', onPressed: () => Navigator.maybePop(context), icon: Icon(Icons.close_rounded, color: scene.ink)),
              ]),
            ),
            Positioned(
              left: 8,
              right: 8,
              bottom: safe.bottom + 6,
              child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                Flexible(
                  flex: 4,
                  child: TextButton.icon(
                    style: button,
                    onPressed: _busy
                        ? null
                        : () => _export(() => last
                            ? _choose(context, text)
                            : shareImages(context, () => _images([_at]), text: text)),
                    icon: _busy ? SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2.4, color: scene.ink)) : const Icon(Icons.ios_share_rounded),
                    label: Text(_busy ? 'Desenhando' : 'Compartilhar', maxLines: 1, overflow: TextOverflow.ellipsis),
                  ),
                ),
                if (askGoal)
                  Flexible(
                    flex: 5,
                    child: FilledButton(
                      style: FilledButton.styleFrom(backgroundColor: gold, foregroundColor: night, minimumSize: const Size(48, 46)),
                      onPressed: () {
                        _hold();
                        openGoalCeremony(context, year + 1);
                      },
                      child: FittedBox(fit: BoxFit.scaleDown, child: Text('Definir a meta de ${year + 1}', maxLines: 1)),
                    ),
                  )
                else
                  Flexible(
                    flex: 4,
                    child: TextButton.icon(
                      style: button,
                      onPressed: _busy ? null : () => _export(() => saveImages(context, () => _images([_at]))),
                      icon: const Icon(Icons.download_rounded),
                      label: const Text('Guardar', maxLines: 1, overflow: TextOverflow.ellipsis),
                    ),
                  ),
              ]),
            ),
          ]);
        }),
      ),
    );
  }

  /// No fim, dá para levar só a ficha ou o ano inteiro.
  Future<void> _choose(BuildContext context, String text) async {
    final whole = [for (final (i, x) in _scenes.indexed) if (x.id != kAskFavorites) i], n = whole.length;
    final all = await showSheet<({bool all, bool save})>(
      context: context,
      showDragHandle: true,
      builder: (c) => Column(mainAxisSize: MainAxisSize.min, children: [
        ListTile(leading: const Icon(Icons.ios_share_rounded), title: const Text('Compartilhar esta ficha'), onTap: () => Navigator.pop(c, (all: false, save: false))),
        ListTile(leading: const Icon(Icons.auto_stories_outlined), title: Text('Compartilhar os $n quadros'), onTap: () => Navigator.pop(c, (all: true, save: false))),
        ListTile(leading: const Icon(Icons.download_rounded), title: const Text('Guardar esta ficha na galeria'), onTap: () => Navigator.pop(c, (all: false, save: true))),
        ListTile(leading: const Icon(Icons.photo_library_outlined), title: Text('Guardar os $n quadros na galeria'), onTap: () => Navigator.pop(c, (all: true, save: true))),
        const SizedBox(height: 8),
      ]),
    );
    if (all == null || !context.mounted) return;
    Future<Map<String, List<int>>> make() => _images(all.all ? whole : [_at]);
    await (all.save ? saveImages(context, make) : shareImages(context, make, text: text));
  }

  Widget _sheet(int i, Size size, EdgeInsets safe) => KeyedSubtree(
        key: ValueKey('quadro $i'),
        child: _SceneView(
          _scenes[i],
          size: size,
          safe: safe,
          // O que já passou está inteiro; o que vem, ainda não entrou.
          clock: i == _at ? _enter : AlwaysStoppedAnimation(i < _at || _still ? Stage.end : 0),
          drift: _drift,
        ),
      );

  static String _summary(YearStory y) => [
        'Minha leitura em ${y.year}: ${plural(y.totals.books, 'livro', 'livros')}',
        if (y.totals.pages > 0) ', ${number(y.totals.pages)} páginas',
        if (y.languages.length > 1) ', em ${y.languages.length} idiomas',
        '.',
      ].join();
}

/// A folha que vira para a esquerda, presa na lombada.
class _Turning extends StatelessWidget {
  final double f;
  final Widget child;
  const _Turning(this.f, {super.key, required this.child});
  @override
  Widget build(BuildContext context) => Transform(
        alignment: Alignment.centerLeft,
        transform: Matrix4.identity()
          ..setEntry(3, 2, .00045)
          ..rotateY(f * math.pi / 2),
        child: Stack(fit: StackFit.expand, children: [
          child,
          if (f > 0)
            IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(colors: [Colors.black.withValues(alpha: .5 * f), Colors.black.withValues(alpha: .12 * f), Colors.white.withValues(alpha: .16 * f)]),
                ),
              ),
            ),
        ]),
      );
}

/// Um quadro no tamanho da tela: 360 de largura, com a altura que sobrar.
class _SceneView extends StatelessWidget {
  final Scene scene;
  final Size size;
  final EdgeInsets safe;
  final Animation<double> clock, drift;
  const _SceneView(this.scene, {required this.size, required this.safe, required this.clock, required this.drift});
  @override
  Widget build(BuildContext context) {
    final fit = size.width / Stage.width;
    // Deitada ou baixa demais, o quadro encolhe para o miolo não faltar.
    final bars = safe.top + 58 + safe.bottom + 62;
    final height = math.max(size.height / fit, 390 / math.max(.2, 1 - bars / size.height));
    final scale = math.min(fit, size.height / height);
    return ColoredBox(
      color: scene.ground,
      child: Stack(fit: StackFit.expand, children: [
        if (scene.marble case final m?) ...[
          RepaintBoundary(child: CustomPaint(painter: MarblePainter(m))),
          // Atrás dos comandos a tinta assenta, para que se leiam.
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [m.ground, m.ground.withValues(alpha: .85), m.ground.withValues(alpha: 0), m.ground.withValues(alpha: 0), m.ground.withValues(alpha: .9), m.ground],
                stops: [0, (safe.top + 44) / size.height, (safe.top + 84) / size.height, 1 - (safe.bottom + 100) / size.height, 1 - (safe.bottom + 58) / size.height, 1],
              ),
            ),
          ),
        ],
        _SoftSides(
          on: size.width - Stage.width * scale > 24,
          child: FittedBox(
            child: SizedBox(
              width: Stage.width,
              height: height,
              child: _Dressed(scene, clock: clock, drift: drift, insets: EdgeInsets.only(top: (safe.top + 58) / scale, bottom: (safe.bottom + 62) / scale)),
            ),
          ),
        ),
      ]),
    );
  }
}

/// Em tela larga sobra fundo dos lados: o desenho some aos poucos em vez de
/// acabar numa linha reta.
class _SoftSides extends StatelessWidget {
  final bool on;
  final Widget child;
  const _SoftSides({required this.on, required this.child});
  @override
  Widget build(BuildContext context) => !on
      ? child
      : Center(
          child: ShaderMask(
              blendMode: BlendMode.dstIn,
              shaderCallback: (r) => const LinearGradient(colors: [Color(0x00000000), Color(0xFF000000), Color(0xFF000000), Color(0x00000000)], stops: [0, .06, .94, 1]).createShader(r),
              child: child,
          ),
        );
}

class _Dressed extends StatelessWidget {
  final Scene scene;
  final Animation<double> clock, drift;
  final EdgeInsets insets;
  const _Dressed(this.scene, {required this.clock, required this.drift, required this.insets});
  @override
  Widget build(BuildContext context) => MediaQuery.withNoTextScaling(
        // Cartaz: o desenho é o mesmo com qualquer tamanho de letra.
        child: DefaultTextStyle.merge(
          style: TextStyle(color: scene.ink, decoration: TextDecoration.none),
          child: Stage(clock: clock, drift: drift, insets: insets, ink: scene.ink, pop: scene.pop, child: scene.child),
        ),
      );
}

/// O quadro que vira imagem: 360 por 640, tudo no lugar, com a assinatura.
class _Copy extends StatelessWidget {
  final Scene scene;
  final int year;
  const _Copy(this.scene, this.year);
  @override
  Widget build(BuildContext context) => SizedBox(
        width: Stage.width,
        height: 640,
        child: ColoredBox(
          color: scene.ground,
          child: Stack(fit: StackFit.expand, children: [
            if (scene.marble case final m?) ...[
              CustomPaint(painter: MarblePainter(m)),
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(begin: Alignment.bottomCenter, end: Alignment.topCenter, colors: [m.ground, m.ground.withValues(alpha: .9), m.ground.withValues(alpha: 0)], stops: const [0, .05, .11]),
                ),
              ),
            ],
            _Dressed(scene, clock: const AlwaysStoppedAnimation(Stage.end), drift: const AlwaysStoppedAnimation(0), insets: const EdgeInsets.only(top: 28, bottom: 42)),
            Positioned(
              left: 26,
              right: 26,
              bottom: 13,
              child: MediaQuery.withNoTextScaling(
                child: DefaultTextStyle.merge(
                  style: context.display(TextStyle(fontSize: 13, color: scene.ink.withValues(alpha: .8))),
                  child: Row(children: [const BiblioSignature(), const Spacer(), Text('$year')]),
                ),
              ),
            ),
          ]),
        ),
      );
}

class _Segments extends StatelessWidget {
  final int n, at;
  final Animation<double> clock;
  final bool auto;
  final Color ink;
  const _Segments({required this.n, required this.at, required this.clock, required this.auto, required this.ink});
  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: clock,
        builder: (_, _) => Row(children: [
          for (var i = 0; i < n; i++)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(right: 3),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(2),
                  child: LinearProgressIndicator(
                    minHeight: 3,
                    value: i < at ? 1 : (i > at ? 0 : (auto ? clock.value : 1)),
                    color: ink,
                    backgroundColor: ink.withValues(alpha: .28),
                  ),
                ),
              ),
            ),
        ]),
      );
}
