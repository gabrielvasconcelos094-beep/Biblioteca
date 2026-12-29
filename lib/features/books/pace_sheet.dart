import 'dart:async';

import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/languages.dart';
import '../../core/prefs.dart';
import '../../core/theme.dart';
import '../../core/undo.dart';
import '../../core/widgets.dart';
import '../../data/app_database.dart';
import '../../data/library_store.dart';
import '../../domain/possession.dart';
import '../../domain/reading_pace.dart';
import '../../core/text.dart';
import '../../services/device.dart';

/// "Meu ritmo": quanto a pessoa leva para ler. Cronometrando uma página, dizendo o tempo
/// ou copiando o que o Kindle mostra. Sem [bookId], vale para os livros em geral.
Future<void> showPaceSheet(BuildContext context, {int? bookId}) async {
  final store = context.read<LibraryStore>();
  final messenger = ScaffoldMessenger.of(context);
  final r = await showSheet<PaceChoice>(context: context, builder: (_) => PaceSheet(bookId: bookId));
  if (r == null) return;
  final before = store.setting(kPageSecondsKey), older = store.setting(kPagesPerHourKey);
  Undo? undo;
  if (bookId != null) {
    undo = await store.undoable(bookId, () async {
      await store.updateBook(bookId, BooksCompanion(pageSeconds: Value(r.pageSeconds), wholeSeconds: Value(r.wholeSeconds)));
      if (r.percent case final x?) await store.setCurrentPage(bookId, store.snap.currentPage(store.snap.book(bookId)!), percent: x);
    });
  }
  if (bookId == null || r.everywhere != null) await store.setPageSeconds(bookId == null ? r.pageSeconds : r.everywhere);
  await store.reload();
  final b = bookId == null ? null : store.snap.book(bookId);
  final left = b == null ? null : Paces(store.snap).left(b);
  final cleared = r.pageSeconds == null && r.wholeSeconds == null;
  undoSnack(
    messenger,
    '${cleared ? 'O app volta a fazer a conta.' : 'Ritmo guardado.'}${left == null || left <= 0 ? '' : ' Falta ${Fmt.about(left)} de leitura.'}',
    () async {
      await undo?.call();
      if (bookId != null && r.everywhere == null) return;
      await store.setPageSeconds(double.tryParse(before ?? ''));
      if (older != null) await store.putSetting(kPagesPerHourKey, older);
    },
  );
}

class PaceChoice {
  /// Só um dos dois; nenhum = voltar à conta do app.
  final double? pageSeconds;
  final int? wholeSeconds;

  /// O mesmo tempo, em segundos por página, para os livros em geral.
  final double? everywhere;

  /// A porcentagem em que a pessoa disse estar, a registrar no progresso.
  final int? percent;
  const PaceChoice({this.pageSeconds, this.wholeSeconds, this.everywhere, this.percent});
}

enum _Way { stopwatch, typed, kindle }

class PaceSheet extends StatefulWidget {
  final int? bookId;
  final DateTime Function() clock;
  const PaceSheet({super.key, this.bookId, this.clock = DateTime.now});
  @override
  State<PaceSheet> createState() => _PaceSheetState();
}

class _PaceSheetState extends State<PaceSheet> {
  late final BookRow? _book;
  late final int? _percentNow;
  late _Way _way;
  final _min = TextEditingController(), _sec = TextEditingController();
  final _pct = TextEditingController(), _hours = TextEditingController(), _mins = TextEditingController();
  bool _everywhere = false, _record = true;

  // O cronômetro de uma página.
  DateTime? _since;
  Timer? _tick;
  int _pages = 0, _timed = 0;

  @override
  void initState() {
    super.initState();
    final store = context.read<LibraryStore>(), s = store.snap;
    final b = _book = widget.bookId == null ? null : s.book(widget.bookId!);
    _percentNow = b == null ? null : s.percentOf(b) ?? (b.pageCount == null ? null : (s.progress(b) * 100).round());
    _way = b != null && (b.wholeSeconds != null || (b.pageSeconds == null && onScreen(b, s.latestRead(b.id)))) ? _Way.kindle : _Way.stopwatch;
    final told = b == null ? Paces.stated(s.settings) : (b.pageSeconds == null ? null : 3600 / b.pageSeconds!);
    if (told != null) {
      final x = (3600 / told).round();
      _min.text = '${x ~/ 60}';
      _sec.text = '${x % 60}';
      _way = _Way.typed;
    }
    if (_percentNow != null) _pct.text = '$_percentNow';
    for (final c in [_min, _sec, _pct, _hours, _mins]) {
      c.addListener(() => setState(() {}));
    }
  }

  @override
  void dispose() {
    _tick?.cancel();
    if (_since != null) unawaited(Device.keepScreenOn(false));
    for (final c in [_min, _sec, _pct, _hours, _mins]) {
      c.dispose();
    }
    super.dispose();
  }

  // ── cronômetro ──────────────────────────────────────────────────────────
  int get _running => _since == null ? 0 : widget.clock().difference(_since!).inSeconds;

  void _start() {
    HapticFeedback.selectionClick();
    setState(() {
      _since = widget.clock();
      _pages = _timed = 0;
    });
    _tick?.cancel();
    _tick = Timer.periodic(const Duration(seconds: 1), (_) => setState(() {}));
    unawaited(Device.keepScreenOn(true));
  }

  /// Virou a página: ela entra na média, e a próxima já está contando.
  void _turn() {
    HapticFeedback.selectionClick();
    setState(() {
      _timed += _running;
      _pages++;
      _since = widget.clock();
    });
  }

  void _stop() {
    _tick?.cancel();
    unawaited(Device.keepScreenOn(false));
    setState(() => _since = null);
  }

  // ── o que se disse ──────────────────────────────────────────────────────
  static int? _n(TextEditingController c) => c.text.trim().isEmpty ? 0 : int.tryParse(c.text.trim());

  int? get _percent => _pct.text.trim().isEmpty ? null : switch (int.tryParse(_pct.text.trim())) { final v? when v >= 0 && v < 100 => v, _ => null };

  int? get _whole {
    final h = _n(_hours), m = _n(_mins), p = _percent;
    if (h == null || m == null || p == null) return null;
    final left = h * 3600 + m * 60;
    return left <= 0 || left > 1000 * 3600 ? null : wholeFromLeft(left, p);
  }

  /// Segundos por página, do jeito escolhido.
  double? get _page {
    final double? v;
    switch (_way) {
      case _Way.stopwatch:
        v = _pages == 0 ? null : _timed / _pages;
      case _Way.typed:
        final m = _n(_min), s = _n(_sec);
        v = m == null || s == null ? null : (m * 60 + s).toDouble();
      case _Way.kindle:
        final n = _book?.pageCount, w = _whole;
        v = n == null || w == null ? null : w / n;
    }
    // Um toque por engano ou uma pausa esquecida não são uma página.
    return v == null || v < 5 || (_way != _Way.kindle && v > 3600) ? null : v;
  }

  bool get _ready => _way == _Way.kindle ? _whole != null : _page != null;

  /// A porcentagem dita é outra, e o progresso pode ir junto.
  bool get _moved => _way == _Way.kindle && (_percent ?? 0) > 0 && _percent != _percentNow;

  void _save() {
    if (!_ready) return;
    final kindle = _way == _Way.kindle;
    Navigator.pop(
      context,
      PaceChoice(
        pageSeconds: kindle ? null : _page,
        wholeSeconds: kindle ? _whole : null,
        everywhere: _book != null && _everywhere ? _page : null,
        percent: _moved && _record ? _percent : null,
      ),
    );
  }

  // ── a tela ──────────────────────────────────────────────────────────────
  Widget _number(TextEditingController c, String label, {int max = 3}) => Expanded(
        child: TextField(
          controller: c,
          keyboardType: TextInputType.number,
          textAlign: TextAlign.center,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(max)],
          decoration: InputDecoration(labelText: label),
        ),
      );

  List<Widget> _watch(AppPalette p) {
    final on = _since != null;
    return [
      Text(
        on
            ? 'Toque quando virar a página. Quanto mais páginas, mais certa a média.'
            : _pages > 0
                ? '${plural(_pages, 'página cronometrada', 'páginas cronometradas')}.'
                : 'Abra o livro, toque em começar e leia uma página no seu passo de sempre.',
        textAlign: TextAlign.center,
        style: TextStyle(color: p.muted, height: 1.35),
      ),
      const SizedBox(height: 10),
      Text(
        on ? Fmt.clock(_running) : (_page == null ? '00:00' : Fmt.perPage(_page!)),
        textAlign: TextAlign.center,
        style: context.display(TextStyle(fontSize: 40, fontWeight: FontWeight.w600, color: p.text, fontFeatures: const [FontFeature.tabularFigures()])),
      ),
      if (on && _pages > 0)
        Text('${plural(_pages, 'página', 'páginas')}, ${Fmt.perPage(_timed / _pages)} cada', textAlign: TextAlign.center, style: TextStyle(color: p.muted)),
      const SizedBox(height: 10),
      if (!on)
        OutlinedButton.icon(onPressed: _start, icon: const Icon(Icons.timer_outlined), label: Text(_pages == 0 ? 'Começar a página' : 'Cronometrar de novo'))
      else ...[
        FilledButton.icon(onPressed: _turn, icon: const Icon(Icons.auto_stories_outlined), label: const Text('Virei a página')),
        TextButton(onPressed: _stop, child: Text(_pages == 0 ? 'Cancelar' : 'Parar por aqui')),
      ],
    ];
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final store = context.watch<LibraryStore>();
    final s = store.snap;
    final b = _book;
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    final paces = Paces(s);
    final now = b == null ? paces.general : paces.of(b);
    final own = b == null ? Paces.stated(s.settings) != null : b.pageSeconds != null || b.wholeSeconds != null;
    final page = _page, total = b?.pageCount;
    final done = b == null ? 0.0 : (_way == _Way.kindle ? (_percent ?? 0) / 100 : s.progress(b));
    final whole = _way == _Way.kindle ? _whole : (page == null || total == null ? null : (page * total).round());

    final basis = switch (now.basis) {
      SpeedBasis.book => 'o seu tempo neste livro',
      SpeedBasis.stated => 'o tempo que você informou',
      SpeedBasis.language => 'o seu tempo em ${languageLabel(b?.languageCode).toLowerCase()}',
      SpeedBasis.overall => 'a média dos seus registros',
      SpeedBasis.setting => 'a média de um adulto',
    };
    final hoursOnly = b != null && b.pageCount == null && b.wholeSeconds != null;

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 18, 20, keyboard + (keyboard > 0 ? 8 : 20)),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Flexible(
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(b == null ? 'Meu ritmo' : 'Meu ritmo neste livro', style: context.display(TextStyle(fontSize: 21, fontWeight: FontWeight.w600, color: p.text))),
              if (b != null) Text(b.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: p.muted)),
              const SizedBox(height: 6),
              Text(
                hoursOnly
                    ? 'Hoje a conta é de ${Fmt.near(b.wholeSeconds!)} para o livro todo.'
                    : 'Hoje a conta é de ${Fmt.perPage(now.secondsPerPage)} por página, $basis.',
                style: TextStyle(color: p.text, height: 1.35),
              ),
              const SizedBox(height: 12),
              Wrap(spacing: 8, runSpacing: 2, children: [
                for (final (w, label) in [
                  (_Way.stopwatch, 'Cronometrar uma página'),
                  (_Way.typed, 'Já sei o tempo'),
                  if (b != null) (_Way.kindle, 'Pelo Kindle'),
                ])
                  ChoiceChip(
                    label: Text(label),
                    selected: _way == w,
                    onSelected: (_) {
                      if (_since != null) _stop();
                      setState(() => _way = w);
                    },
                  ),
              ]),
              const SizedBox(height: 14),
              ...switch (_way) {
                _Way.stopwatch => _watch(p),
                _Way.typed => [
                    Text('Quanto você costuma levar numa página?', style: TextStyle(color: p.muted)),
                    const SizedBox(height: 10),
                    Row(children: [_number(_min, 'Minutos', max: 2), const SizedBox(width: 12), _number(_sec, 'Segundos', max: 2)]),
                  ],
                _Way.kindle => [
                    Text('Copie o que o Kindle mostra: a porcentagem e o tempo que falta para terminar o livro, não o capítulo.', style: TextStyle(color: p.muted, height: 1.35)),
                    const SizedBox(height: 10),
                    Row(children: [
                      _number(_pct, 'Estou em %', max: 2),
                      const SizedBox(width: 10),
                      _number(_hours, 'Faltam horas'),
                      const SizedBox(width: 10),
                      _number(_mins, 'e minutos', max: 2),
                    ]),
                    if (_moved)
                      CheckboxListTile(
                        contentPadding: EdgeInsets.zero,
                        controlAffinity: ListTileControlAffinity.leading,
                        value: _record,
                        onChanged: (v) => setState(() => _record = v ?? false),
                        title: Text('Registrar também que estou em $_percent%'),
                      ),
                  ],
              },
              if (_ready && _since == null) ...[
                const SizedBox(height: 14),
                Text(
                  [
                    if (page != null) '${Fmt.perPage(page)} por página',
                    if (whole != null) '${Fmt.near(whole)} para o livro todo',
                    if (whole != null && done > 0) 'faltam ${Fmt.near((whole * (1 - done)).round())}',
                  ].join(', '),
                  textAlign: TextAlign.center,
                  style: TextStyle(color: p.text, fontWeight: FontWeight.w700, height: 1.35),
                ),
                if (b != null && whole == null)
                  Text('Sem o número de páginas do livro, não dá para saber quanto falta.', textAlign: TextAlign.center, style: TextStyle(color: p.muted, fontSize: 13)),
                if (page != null && page < 30)
                  Text('É bem mais rápido do que quase todo mundo lê. Era uma página inteira?', textAlign: TextAlign.center, style: TextStyle(color: p.muted, fontSize: 13)),
                if (b != null && page != null)
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: _everywhere,
                    onChanged: (v) => setState(() => _everywhere = v),
                    title: const Text('Usar também nos outros livros'),
                    subtitle: const Text('Menos nos que têm um tempo próprio'),
                  ),
              ],
            ]),
          ),
        ),
        const SizedBox(height: 12),
        FilledButton(onPressed: _ready && _since == null ? _save : null, child: const Text('Guardar')),
        if (own && keyboard == 0) TextButton(onPressed: () => Navigator.pop(context, const PaceChoice()), child: const Text('Deixar o app calcular')),
      ]),
    );
  }
}
