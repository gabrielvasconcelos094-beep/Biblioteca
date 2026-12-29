import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/cloth.dart';
import '../../core/text.dart';
import '../../core/theme.dart';
import '../../core/undo.dart';
import '../../core/widgets.dart';
import '../../data/app_database.dart' show BookRow;
import '../../data/book_repository.dart';
import '../../data/library_store.dart';
import '../../domain/found_data.dart';
import '../../domain/record_answer.dart';
import '../../domain/series.dart' show volumeText;
import '../settings/ai_exchange.dart';
import '../settings/ai_review.dart';

/// O que a pessoa aprovou: os dados de cada livro e, deles, os que ela mesma escreveu.
typedef CheckedRecords = ({Map<BookRow, ({Map<String, Object?> values, Set<String> keys, Set<String> byHand})> books, bool replaces});

/// Completar as fichas com uma IA: um pedido só, com o que se escolher. A página grava o
/// que se aprovou e continua aberta, para a parte seguinte.
class AiRecordsPage extends StatefulWidget {
  const AiRecordsPage({super.key});
  @override
  State<AiRecordsPage> createState() => _AiRecordsPageState();
}

class _AiRecordsPageState extends State<AiRecordsPage> {
  late final Set<RecordTopic> _topics = {
    for (final t in RecordTopic.values)
      if (t != RecordTopic.title && countLacking(context.read<LibraryStore>().snap, t) > 0) t,
  };
  bool _all = false;
  final _backup = ReviewBackup();

  Future<String?> _read(String text) async {
    final store = context.read<LibraryStore>();
    final a = readRecordAnswer(store.snap, text, review: _all);
    if (a.total == 0) return 'Não encontrei a lista de livros nesta resposta. Peça à IA: “devolva a lista inteira em JSON”.';
    if (a.found.isEmpty) {
      await _keepNone(a);
      return a.blank > 0 && a.complete == 0
          ? 'Os livros vieram sem nada preenchido. Este deve ser o arquivo do pedido: escolha o que a IA devolveu.'
          : a.unknown.isNotEmpty && a.complete == 0
              ? 'Nenhum livro desta resposta foi reconhecido na sua biblioteca.'
              : 'A resposta não traz nada além do que você já tem.';
    }
    final ok = await Navigator.of(context).push(MaterialPageRoute<CheckedRecords>(builder: (_) => CheckRecordsPage(answers: a)));
    if (ok != null && mounted) await _save(ok, a);
    return null;
  }

  /// Quem não tem série, ou não é tradução, deixa de ser perguntado.
  Future<String?> _keepNone(RecordAnswers a) async {
    final store = context.read<LibraryStore>();
    final before = store.setting(kNoneKey);
    if (a.none.isEmpty) return before;
    final all = {for (final e in saidNone(store.snap).entries) e.key: {...e.value}};
    for (final e in a.none.entries) {
      (all[e.key] ??= {}).addAll(e.value);
    }
    await store.putSetting(kNoneKey, writeNone(all));
    await store.reload();
    return before;
  }

  Future<void> _save(CheckedRecords ok, RecordAnswers a) async {
    final store = context.read<LibraryStore>(), repo = context.read<BookRepository>(), messenger = ScaffoldMessenger.of(context);
    if (ok.replaces && !await _backup.keep(context)) return;
    final undo = await store.undoableAll([for (final b in ok.books.keys) b.id], () => store.db.transaction(() async {
          for (final MapEntry(key: b, value: v) in ok.books.entries) {
            // A ficha pode ter mudado enquanto se conferia: vale a de agora.
            final now = await repo.byId(b.id);
            if (now == null) continue;
            await repo.applyChosen(now, draftOf(now, v.values), v.keys);
            if (v.byHand.isNotEmpty) await repo.markEdited(b.id, v.byHand);
          }
        }));
    final before = await _keepNone(a);
    await store.reload();
    originsRewritten.value++;
    undoSnack(messenger, '${plural(ok.books.length, 'ficha completada', 'fichas completadas')}.', () async {
      await undo();
      before == null ? await store.removeSetting(kNoneKey) : await store.putSetting(kNoneKey, before);
      await store.reload();
      originsRewritten.value++;
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<LibraryStore>().snap;
    final p = context.pal;
    final books = _topics.isEmpty ? const <BookRow>[] : booksToOrganize(s, _topics, all: _all);
    return Scaffold(
      appBar: ClothBar(title: const Text('Completar as fichas')),
      body: AiExchange(
        key: ValueKey((_all, _topics.map((t) => t.index).join())),
        books: books,
        perRequest: kRecordsPerRequest,
        about: '${plural(math.min(books.length, kRecordsPerRequest), 'livro', 'livros')}, com o que pedir de cada um',
        fileName: 'biblio-completar-fichas.txt',
        subject: 'Fichas dos livros',
        request: (l) => recordRequest(s, l, _topics, fresh: _all),
        onAnswer: _read,
        choice: Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('O que pedir', style: TextStyle(color: p.muted)),
            const SizedBox(height: 4),
            Wrap(spacing: 8, runSpacing: 2, children: [
              for (final t in RecordTopic.values)
                FilterChip(
                  label: CountLabel(t.label, countLacking(s, t)),
                  selected: _topics.contains(t),
                  onSelected: (on) => setState(() => on ? _topics.add(t) : _topics.remove(t)),
                ),
            ]),
            const SizedBox(height: 10),
            Text('De que livros', style: TextStyle(color: p.muted)),
            const SizedBox(height: 4),
            Wrap(spacing: 8, runSpacing: 2, children: [
              for (final all in [false, true])
                ChoiceChip(
                  label: CountLabel(all ? 'Todos' : 'Com algo em branco', _topics.isEmpty ? 0 : booksToOrganize(s, _topics, all: all).length),
                  selected: _all == all,
                  showCheckmark: false,
                  onSelected: (_) => setState(() => _all = all),
                ),
            ]),
            const SizedBox(height: 6),
            Text(
                _all
                    ? 'A IA responde do zero, sem ver o que está preenchido. O que vier diferente aparece ao lado do que você tem hoje, e só muda se você marcar.'
                    : 'O número ao lado é quantos livros têm isso em branco ou por arrumar. Páginas, editora e tradução mudam a cada edição: use uma IA que pesquise na internet.',
                style: TextStyle(color: p.muted, height: 1.35)),
          ]),
        ),
      ),
    );
  }
}

/// A resposta, livro por livro e dado por dado, antes de gravar.
class CheckRecordsPage extends StatefulWidget {
  final RecordAnswers answers;
  const CheckRecordsPage({super.key, required this.answers});
  @override
  State<CheckRecordsPage> createState() => _CheckRecordsPageState();
}

class _CheckRecordsPageState extends State<CheckRecordsPage> {
  late final _look = [for (final a in widget.answers.found) if (!a.ready) a];
  late final _ready = [for (final a in widget.answers.found) if (a.ready) a];

  /// (livro, campo) marcado.
  late final _use = <(int, String)>{
    for (final a in widget.answers.found)
      if (a.doubts.isEmpty)
        for (final c in a.changes)
          if (c.ready) (a.book.id, c.key),
  };
  final _typed = <int, Map<String, Object?>>{};
  final _byHand = <(int, String)>{};

  Map<String, Object?> _values(RecordAnswer a) => {...a.values, ...?_typed[a.book.id]};

  Future<void> _correct(RecordAnswer a, RecordChange c) async {
    final v = _values(a);
    final r = await showDialog<Map<String, Object?>>(
      context: context,
      builder: (_) => _Correct(
        label: c.field.label,
        name: c.key,
        text: c.key == 'seriesName' ? v['seriesName'] as String : _text(a, c),
        volume: c.key == 'seriesName' ? switch (v['seriesIndex']) { final double n => volumeText(n), _ => '' } : null,
      ),
    );
    if (r == null || !mounted) return;
    setState(() {
      (_typed[a.book.id] ??= {}).addAll(r);
      _byHand.add((a.book.id, c.key));
      _use.add((a.book.id, c.key));
    });
  }

  String _text(RecordAnswer a, RecordChange c) =>
      !_byHand.contains((a.book.id, c.key))
          ? c.field.found
          : foundFields(a.book, draftOf(a.book, _values(a))).where((f) => f.key == c.key).firstOrNull?.found ?? c.field.now ?? c.field.found;

  Widget _row(RecordAnswer a) {
    final p = context.pal;
    final s = context.read<LibraryStore>().snap;
    return Container(
      key: ValueKey(a.book.id),
      decoration: BoxDecoration(border: Border(top: BorderSide(color: p.muted.withValues(alpha: .28)))),
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        CoverImage(a.book, width: 44, radius: 4),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(a.book.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(color: p.text, fontWeight: FontWeight.w600)),
            Text(s.authorsOf(a.book).join(', '), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: p.muted, fontSize: 13)),
            for (final d in a.doubts) Padding(padding: const EdgeInsets.only(top: 3), child: Text(d, style: TextStyle(color: p.danger, fontSize: 13))),
            const SizedBox(height: 4),
            for (final c in a.changes) _change(a, c),
          ]),
        ),
      ]),
    );
  }

  Widget _change(RecordAnswer a, RecordChange c) {
    final p = context.pal;
    final at = (a.book.id, c.key), on = _use.contains(at);
    void flip() => setState(() => on ? _use.remove(at) : _use.add(at));
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Expanded(
        child: MergeSemantics(
          child: InkWell(
            onTap: flip,
            borderRadius: BorderRadius.circular(8),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Checkbox(value: on, onChanged: (_) => flip()),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(c.field.label, style: TextStyle(color: p.muted, fontSize: 13)),
                    Text(_text(a, c), maxLines: 3, overflow: TextOverflow.ellipsis, style: TextStyle(color: p.text, height: 1.3)),
                    if (c.field.now case final now?)
                      Text('Hoje: $now', maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(color: p.muted, fontSize: 13, height: 1.3)),
                    for (final d in c.doubts) Text(d, style: TextStyle(color: p.danger, fontSize: 13, height: 1.3)),
                  ]),
                ),
              ),
            ]),
          ),
        ),
      ),
      IconButton(tooltip: 'Corrigir', icon: Icon(Icons.edit_outlined, size: 19, color: p.muted), onPressed: () => _correct(a, c)),
    ]);
  }

  void _done() {
    final out = <BookRow, ({Map<String, Object?> values, Set<String> keys, Set<String> byHand})>{};
    var replaces = false;
    for (final a in widget.answers.found) {
      final keys = {for (final c in a.changes) if (_use.contains((a.book.id, c.key))) c.key};
      if (keys.isEmpty) continue;
      replaces |= a.changes.any((c) => keys.contains(c.key) && c.field.now != null);
      out[a.book] = (
        values: _values(a),
        keys: keys,
        byHand: {for (final k in keys) if (_byHand.contains((a.book.id, k))) ...{k, if (k == 'seriesName') 'seriesIndex'}},
      );
    }
    Navigator.pop<CheckedRecords>(context, (books: out, replaces: replaces));
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final a = widget.answers;
    final n = {for (final (id, _) in _use) id}.length;
    final none = a.none[RecordTopic.series]?.length ?? 0;
    final rest = [
      if (none > 0) '${plural(none, 'livro não faz', 'livros não fazem')} parte de nenhuma série, segundo a resposta.',
      if (a.blank > 0) '${plural(a.blank, 'livro veio', 'livros vieram')} sem resposta e ${a.blank == 1 ? 'fica como estava' : 'ficam como estavam'}.',
      if (a.unknown.isNotEmpty) unknownTitles(a.unknown),
    ];
    final looked = {for (final x in _look) for (final c in x.changes) (x.book.id, c.key)};
    final all = _use.containsAll(looked);
    final rows = <Widget Function()>[
      if (_look.isNotEmpty) ...[
        () => CheckHead('Olhe com atenção', '${plural(_look.length, 'livro tem', 'livros têm')} algo que troca o que está na ficha ou que convém estranhar. Só entra o que você marcar.'),
        () => Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: OutlinedButton(
                onPressed: () => setState(() => all ? _use.removeAll(looked) : _use.addAll(looked)),
                child: Text(all ? 'Desmarcar todos' : 'Marcar todos'),
              ),
            ),
      ],
      for (final x in _look) () => _row(x),
      if (_ready.isNotEmpty) () => CheckHead('Prontos para preencher', '${plural(_ready.length, 'livro', 'livros')}. Só completam o que está em branco.'),
      for (final x in _ready) () => _row(x),
      if (rest.isNotEmpty) () => Padding(padding: const EdgeInsets.fromLTRB(4, 18, 4, 0), child: Text(rest.join('\n'), style: TextStyle(color: p.muted, height: 1.4))),
    ];
    return Scaffold(
      appBar: ClothBar(title: const Text('Conferir a resposta')),
      body: ListView.builder(padding: const EdgeInsets.fromLTRB(16, 0, 16, 24), itemCount: rows.length, itemBuilder: (_, i) => rows[i]()),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: FilledButton(
            onPressed: n == 0 ? null : _done,
            child: Text(n == 0 ? 'Marque o que gravar' : 'Gravar em ${plural(n, 'livro', 'livros')}'),
          ),
        ),
      ),
    );
  }
}

/// Corrigir à mão um dado da resposta.
class _Correct extends StatefulWidget {
  final String label, name, text;

  /// O volume, quando o dado é a série.
  final String? volume;
  const _Correct({required this.label, required this.name, required this.text, this.volume});
  @override
  State<_Correct> createState() => _CorrectState();
}

class _CorrectState extends State<_Correct> {
  late final _c = TextEditingController(text: widget.text), _v = TextEditingController(text: widget.volume);
  bool _wrong = false;

  @override
  void dispose() {
    _c.dispose();
    _v.dispose();
    super.dispose();
  }

  void _ok() {
    final v = typedValue(widget.name, _c.text, volume: _v.text);
    v == null ? setState(() => _wrong = true) : Navigator.pop(context, v);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(widget.label),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(
            controller: _c,
            autofocus: true,
            textCapitalization: TextCapitalization.sentences,
            keyboardType: const {'pageCount', 'publishedYear'}.contains(widget.name) ? TextInputType.number : null,
            decoration: InputDecoration(errorText: _wrong ? 'Não dá para usar este valor' : null),
            onSubmitted: (_) => _ok(),
          ),
          if (widget.volume != null) ...[
            const SizedBox(height: 10),
            TextField(controller: _v, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'Volume')),
          ],
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
          TextButton(onPressed: _ok, child: const Text('Usar')),
        ],
      );
}
