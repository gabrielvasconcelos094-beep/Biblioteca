import 'dart:async';

import 'package:book_lookup/book_lookup.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/prefs.dart';
import '../../core/theme.dart';
import '../../core/undo.dart';
import '../../core/widgets.dart';
import '../../data/library_store.dart';
import '../../services/device.dart';
import '../add_book/add_book_flow.dart';
import '../diagnostics/diagnostic_log.dart';

/// O que uma fonte respondeu ao teste.
enum SourceAnswer {
  ok(Icons.check_circle, BibliotecaColors.ok),

  /// Respondeu, mas sem o livro do teste (que ela devia ter).
  empty(Icons.help_outline, Color(0xFFA06F12)),
  limited(Icons.hourglass_bottom, Color(0xFFA06F12)),
  silent(Icons.cloud_off, BibliotecaColors.danger),
  strange(Icons.error_outline, BibliotecaColors.danger),
  noKey(Icons.key_off_outlined, null),
  badKey(Icons.key_off_outlined, BibliotecaColors.danger);

  final IconData icon;
  final Color? color;
  const SourceAnswer(this.icon, this.color);
}

typedef SourceTest = ({SourceAnswer answer, Duration took, Duration? wait});

/// Pergunta a uma fonte por um livro que ela deve ter e mede o tempo.
Future<SourceTest> testSource(BookMetadataProvider p) async {
  if (p is GoogleBooksProvider) {
    if ((p.currentKey ?? '').isEmpty) return (answer: SourceAnswer.noKey, took: Duration.zero, wait: null);
    final sw = Stopwatch()..start();
    final said = switch (await p.checkKey(p.currentKey!)) {
      KeyCheck.works => SourceAnswer.ok,
      KeyCheck.limited => SourceAnswer.limited,
      KeyCheck.offline => SourceAnswer.silent,
      KeyCheck.invalid || KeyCheck.apiOff || KeyCheck.restricted => SourceAnswer.badKey,
    };
    return (answer: said, took: sw.elapsed, wait: null);
  }
  final sw = Stopwatch()..start();
  ProviderResult r;
  try {
    r = await p.lookup(probeIsbn(p.id)).timeout(const Duration(seconds: 12));
  } on Object catch (e) {
    r = ProviderNetworkError(p.id, '$e');
  }
  return (
    answer: switch (r) {
      ProviderFound() => SourceAnswer.ok,
      ProviderNotFound() => SourceAnswer.empty,
      ProviderRateLimited() => SourceAnswer.limited,
      ProviderNetworkError() => SourceAnswer.silent,
      ProviderParseError() => SourceAnswer.strange,
    },
    took: sw.elapsed,
    wait: r is ProviderRateLimited ? r.retryAfter : null,
  );
}

String _secs(Duration d) {
  final t = d.inMilliseconds / 1000;
  return t < .1 ? 'menos de 0,1 s' : '${t.toStringAsFixed(1).replaceAll('.', ',')} s';
}

/// O que o teste mostrou, em palavras.
String sourceTestText(SourceTest t) => switch (t.answer) {
      SourceAnswer.ok => 'Respondeu em ${_secs(t.took)}',
      SourceAnswer.empty => 'Respondeu em ${_secs(t.took)}, mas não achou o livro do teste',
      SourceAnswer.limited => t.wait == null || t.wait!.inSeconds < 1
          ? 'Pediu para esperar: o limite de consultas acabou por enquanto'
          : 'Pediu para esperar ${t.wait!.inSeconds < 90 ? '${t.wait!.inSeconds} s' : '${(t.wait!.inSeconds / 60).ceil()} min'}',
      SourceAnswer.silent => 'Não respondeu',
      SourceAnswer.strange => 'Respondeu de um jeito que o app não entende',
      SourceAnswer.noKey => 'Sem chave, fica de fora das buscas',
      SourceAnswer.badKey => 'Recusou a chave',
    };

/// Por que uma chave do Google não serve, e o que fazer.
String keyTrouble(KeyCheck k) => switch (k) {
      KeyCheck.invalid => 'O Google não reconhece esta chave. Confira se ela veio inteira.',
      KeyCheck.apiOff =>
        'A chave existe, mas a Books API está desligada no projeto dela. Ligue-a no passo 2 e tente de novo em alguns minutos.',
      KeyCheck.restricted => 'Esta chave só vale para outro app ou outro serviço. Nas credenciais, permita a Books API e tire a restrição de aplicativo.',
      KeyCheck.offline => 'O Google não respondeu. Confira a internet ou salve assim mesmo.',
      KeyCheck.limited => 'A chave vale, mas a cota de hoje já acabou.',
      KeyCheck.works => '',
    };

/// "Fontes de dados": de onde vêm título, autor e capa, se cada fonte está
/// respondendo agora, e a chave do Google Books.
class DataSourcesPage extends StatefulWidget {
  const DataSourcesPage({super.key});
  @override
  State<DataSourcesPage> createState() => _DataSourcesPageState();
}

class _DataSourcesPageState extends State<DataSourcesPage> {
  final Map<String, SourceTest> _tests = {};
  bool _running = false;
  int _round = 0;

  List<BookMetadataProvider> get _sources => context.read<AddBookFlow>().orchestrator.providers;

  @override
  void initState() {
    super.initState();
    unawaited(_test());
  }

  Future<void> _test() async {
    final round = ++_round;
    final sources = _sources;
    setState(() {
      _running = true;
      _tests.clear();
    });
    await Future.wait([
      for (final p in sources)
        testSource(p).then((r) {
          DiagnosticLog.instance.add('source_test', {'source': p.id, 'answer': r.answer.name, 'ms': r.took.inMilliseconds});
          if (mounted && round == _round) setState(() => _tests[p.id] = r);
        }),
    ]);
    if (mounted && round == _round) setState(() => _running = false);
  }

  Future<void> _openKey() async {
    final saved = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => const GoogleKeyPage()));
    if (saved ?? false) await _test();
  }

  Future<void> _removeKey() async {
    final store = context.read<LibraryStore>();
    final messenger = ScaffoldMessenger.of(context);
    final old = store.googleBooksKey;
    await store.setGoogleBooksKey('');
    undoSnack(messenger, 'Chave removida', () => store.setGoogleBooksKey(old));
    if (mounted) await _test();
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<LibraryStore>();
    final flow = context.read<AddBookFlow>();
    final p = context.pal;
    final ids = [for (final s in flow.orchestrator.providers) s.id];
    final ok = _tests.values.where((t) => t.answer == SourceAnswer.ok || t.answer == SourceAnswer.empty).length;
    final asked = ids.length - _tests.values.where((t) => t.answer == SourceAnswer.noKey).length;
    final summary = _running
        ? 'Perguntando a cada uma…'
        : ok == 0
            ? 'Nenhuma respondeu. Confira a internet do aparelho.'
            : ok == asked
                ? 'Todas estão respondendo.'
                : '$ok de $asked ${ok == 1 ? 'está' : 'estão'} respondendo.';
    return Scaffold(
      appBar: AppBar(title: const Text('Fontes de dados')),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 16, 16, 32), children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Text(
              'Título, autor e capa vêm destes catálogos. Primeiro o app pergunta aos do país do ISBN; se o livro não estiver neles, aos outros.',
              style: TextStyle(color: p.text, height: 1.4)),
        ),
        const SizedBox(height: 16),
        if (flow.google != null) ...[
          _KeyCard(google: flow.google!, ownKey: store.googleBooksKey.isNotEmpty, onOpen: _openKey, onRemove: _removeKey),
          const SizedBox(height: 14),
        ],
        SoftCard(
          padding: const EdgeInsets.fromLTRB(16, 6, 8, 8),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Expanded(child: Text(summary, style: TextStyle(color: p.text, fontWeight: FontWeight.w700, fontSize: 15))),
              IconButton(tooltip: 'Testar de novo', onPressed: _running ? null : _test, icon: const Icon(Icons.refresh)),
            ]),
            for (final (i, id) in ids.indexed) ...[
              if (i > 0) Divider(height: 1, color: p.muted.withValues(alpha: .22)),
              _SourceRow(id: id, test: _tests[id]),
            ],
          ]),
        ),
      ]),
    );
  }
}

class _SourceRow extends StatelessWidget {
  final String id;
  final SourceTest? test;
  const _SourceRow({required this.id, required this.test});
  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final t = test;
    final base = t?.answer.color ?? p.muted;
    final color = p.dark && t?.answer.color != null ? Color.lerp(base, Colors.white, .35)! : base;
    return MergeSemantics(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 11),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: SizedBox.square(
              dimension: 20,
              child: t == null
                  ? Padding(padding: const EdgeInsets.all(2), child: CircularProgressIndicator(strokeWidth: 2, color: p.muted))
                  : Icon(t.answer.icon, size: 20, color: color),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(sourceLabel(id), style: TextStyle(color: p.text, fontWeight: FontWeight.w600, fontSize: 15)),
              const SizedBox(height: 1),
              Text(sourceAbout(id), style: TextStyle(color: p.muted, fontSize: 13, height: 1.35)),
              const SizedBox(height: 2),
              Text(t == null ? 'Perguntando…' : sourceTestText(t),
                  style: TextStyle(color: t == null ? p.muted : p.text, fontSize: 13, height: 1.35)),
            ]),
          ),
        ]),
      ),
    );
  }
}

/// A chave do Google Books: por que vale a pena, ou como ela está.
class _KeyCard extends StatelessWidget {
  final GoogleBooksProvider google;

  /// A chave é da pessoa (e não uma que veio com o app).
  final bool ownKey;
  final VoidCallback onOpen, onRemove;
  const _KeyCard({required this.google, required this.ownKey, required this.onOpen, required this.onRemove});

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final has = (google.currentKey ?? '').isNotEmpty;
    final trouble = google.refusal;
    final accent = p.dark ? p.primaryLight : p.primary;
    final (icon, title, body) = switch ((has, trouble)) {
      (false, _) => (
          Icons.key_outlined,
          'O Google Books precisa de uma chave',
          'É o maior acervo, com sinopse e capa, mas hoje só responde a quem tem uma chave. Criar a sua é de graça e leva alguns minutos.'
        ),
      (true, null) => (
          Icons.key,
          'Chave do Google Books em uso',
          ownKey ? 'Termina em ${_tail(google.currentKey!)}. Fica neste aparelho e nas suas cópias de segurança.' : 'Veio com o app.'
        ),
      (true, final k?) => (Icons.key_off_outlined, 'A chave do Google Books não está valendo', keyTrouble(k)),
    };
    return SoftCard(
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(icon, color: trouble == null ? accent : BibliotecaColors.danger, size: 26),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: context.display(TextStyle(fontSize: 17.5, fontWeight: FontWeight.w600, color: p.text, height: 1.25))),
            const SizedBox(height: 5),
            Text(body, style: TextStyle(color: p.text, height: 1.4)),
            const SizedBox(height: 10),
            Wrap(spacing: 8, runSpacing: 4, children: [
              if (!has || trouble != null)
                FilledButton(onPressed: onOpen, child: Text(has ? 'Trocar a chave' : 'Criar ou colar a chave'))
              else if (ownKey)
                OutlinedButton(onPressed: onOpen, child: const Text('Trocar a chave')),
              if (has && ownKey) TextButton(onPressed: onRemove, child: const Text('Remover')),
            ]),
          ]),
        ),
      ]),
    );
  }

  static String _tail(String k) => k.length <= 4 ? k : k.substring(k.length - 4);
}

/// No momento em que um livro não aparece: lembra que falta a chave do Google.
/// Some quando a chave existe, ou se a pessoa dispensar.
class GoogleKeyHint extends StatelessWidget {
  /// Depois de salvar uma chave (para refazer a busca).
  final VoidCallback onSaved;
  final EdgeInsets margin;
  const GoogleKeyHint({super.key, required this.onSaved, this.margin = EdgeInsets.zero});

  static const _off = 'google_key_hint_off';

  @override
  Widget build(BuildContext context) {
    final store = context.watch<LibraryStore?>();
    final google = context.read<AddBookFlow?>()?.google;
    if (store == null || google == null || google.hasKey) return const SizedBox.shrink();
    final refused = google.refusal != null;
    if (!refused && store.setting(_off) == '1') return const SizedBox.shrink();
    final p = context.pal;
    final accent = p.dark ? p.primaryLight : p.primary;
    return Container(
      margin: margin,
      padding: const EdgeInsets.fromLTRB(14, 6, 4, 6),
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(14), color: accent.withValues(alpha: p.dark ? .16 : .08)),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Icon(refused ? Icons.key_off_outlined : Icons.key_outlined, size: 20, color: accent),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const SizedBox(height: 6),
            Text(
                refused
                    ? 'A sua chave do Google Books não está valendo, e ele ficou de fora desta busca.'
                    : 'O Google Books ficou de fora desta busca: ele só responde com uma chave, que é de graça.',
                style: TextStyle(color: p.text, fontSize: 13.5, height: 1.35)),
            TextButton(
              style: TextButton.styleFrom(padding: EdgeInsets.zero, alignment: Alignment.centerLeft, minimumSize: const Size(0, 40)),
              onPressed: () async {
                final saved = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => const GoogleKeyPage()));
                if (saved ?? false) onSaved();
              },
              child: Text(refused ? 'Trocar a chave' : 'Como criar a chave'),
            ),
          ]),
        ),
        if (!refused)
          IconButton(
            tooltip: 'Não mostrar mais',
            icon: Icon(Icons.close, size: 18, color: p.muted),
            onPressed: () => store.putSetting(_off, '1'),
          ),
      ]),
    );
  }
}

/// Passo a passo da chave do Google Books. Fecha com `true` se salvou.
class GoogleKeyPage extends StatefulWidget {
  const GoogleKeyPage({super.key});
  @override
  State<GoogleKeyPage> createState() => _GoogleKeyPageState();
}

class _GoogleKeyPageState extends State<GoogleKeyPage> {
  late final _c = TextEditingController(text: context.read<LibraryStore>().googleBooksKey);
  bool _busy = false;
  KeyCheck? _said;

  static const _api = 'https://console.cloud.google.com/apis/library/books.googleapis.com';
  static const _credentials = 'https://console.cloud.google.com/apis/credentials';

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  Future<void> _open(String url) async {
    if (await Device.openUrl(url)) return;
    await Clipboard.setData(ClipboardData(text: url));
    if (mounted) toast(context, 'Nenhum navegador abriu. O endereço foi copiado.');
  }

  Future<void> _paste() async {
    final d = await Clipboard.getData(Clipboard.kTextPlain);
    final t = (d?.text ?? '').trim();
    if (!mounted) return;
    if (t.isEmpty) return toast(context, 'Não há texto copiado.');
    setState(() {
      _c.text = t;
      _said = null;
    });
  }

  Future<void> _save({bool check = true}) async {
    final key = _c.text.trim();
    if (key.isEmpty) return;
    FocusScope.of(context).unfocus();
    final google = context.read<AddBookFlow>().google;
    final store = context.read<LibraryStore>();
    final nav = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    var said = KeyCheck.works;
    if (check && google != null) {
      setState(() {
        _busy = true;
        _said = null;
      });
      said = await google.checkKey(key);
      DiagnosticLog.instance.add('google_key', {'answer': said.name});
      if (!mounted) return;
      setState(() => _busy = false);
      if (said != KeyCheck.works && said != KeyCheck.limited) return setState(() => _said = said);
    }
    await store.setGoogleBooksKey(key);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
          content: Text(!check
              ? 'Chave salva, sem conferir'
              : said == KeyCheck.limited
                  ? 'Chave salva. A cota de hoje já acabou; ela volta amanhã.'
                  : 'Chave conferida e salva. O Google Books já está valendo.')));
    if (mounted) nav.pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    Widget step(int n, String title, String text, {(String, String)? link}) => Padding(
          padding: const EdgeInsets.only(bottom: 18),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SizedBox(
              width: 34,
              child: Text('$n', style: context.display(TextStyle(fontSize: 26, height: 1.05, fontWeight: FontWeight.w600, color: p.dark ? p.primaryLight : p.primary))),
            ),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: TextStyle(color: p.text, fontWeight: FontWeight.w700, fontSize: 15.5, height: 1.3)),
                const SizedBox(height: 3),
                Text(text, style: TextStyle(color: p.text, height: 1.4)),
                if (link != null) ...[
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: () => _open(link.$2),
                    icon: const Icon(Icons.open_in_new, size: 17),
                    label: Text(link.$1),
                  ),
                ],
              ]),
            ),
          ]),
        );
    return Scaffold(
      appBar: AppBar(title: const Text('Chave do Google Books')),
      body: ListView(padding: const EdgeInsets.fromLTRB(20, 20, 20, 32), children: [
        step(1, 'Entre no Google Cloud', 'Use a sua conta do Google. Se for a primeira vez, aceite os termos e crie um projeto; o nome pode ser qualquer um.'),
        step(2, 'Ligue a Books API', 'Na página que abre, toque em “Ativar”.', link: ('Abrir a página da Books API', _api)),
        step(3, 'Crie a chave', 'Em “Criar credenciais”, escolha “Chave de API” e copie o código que aparece.', link: ('Abrir as credenciais', _credentials)),
        step(4, 'Cole aqui', 'O app pergunta ao Google se ela vale antes de salvar.'),
        TextField(
          controller: _c,
          autocorrect: false,
          enableSuggestions: false,
          enabled: !_busy,
          onChanged: (_) => setState(() => _said = null),
          onSubmitted: (_) => _save(),
          decoration: InputDecoration(
            labelText: 'Chave',
            errorText: _said == null ? null : keyTrouble(_said!),
            errorMaxLines: 5,
            suffixIcon: IconButton(tooltip: 'Colar', icon: const Icon(Icons.content_paste), onPressed: _busy ? null : _paste),
          ),
        ),
        const SizedBox(height: 14),
        FilledButton.icon(
          onPressed: _busy || _c.text.trim().isEmpty ? null : _save,
          icon: _busy
              ? const SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2))
              : const Icon(Icons.verified_outlined),
          label: Text(_busy ? 'Conferindo…' : 'Conferir e salvar'),
        ),
        if (_said == KeyCheck.offline)
          TextButton(onPressed: () => _save(check: false), child: const Text('Salvar sem conferir')),
      ]),
    );
  }
}
