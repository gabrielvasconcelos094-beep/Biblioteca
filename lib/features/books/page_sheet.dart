import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/prefs.dart';
import '../../core/theme.dart';
import '../../core/undo.dart';
import '../../core/widgets.dart';
import '../../data/app_database.dart';
import '../../data/library_store.dart';
import '../../domain/days.dart';
import 'finish_sheet.dart';

/// "Em que página você está?" Registra a página atual, com o dia em que foi
/// lida. Chegar à última página abre a conclusão do livro.
Future<void> showPageSheet(BuildContext context, int bookId) async {
  final store = context.read<LibraryStore>();
  final messenger = ScaffoldMessenger.of(context);
  final r = await showModalBottomSheet<_PageResult>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => PageSheet(bookId: bookId),
  );
  if (r == null) return;
  if (r.finished) {
    if (context.mounted) await finishBook(context, bookId, when: r.at);
    return;
  }
  final book = store.snap.book(bookId);
  if (book == null) return;
  final undo = await store.undoable(bookId, () async {
    if (r.total != null) await store.updateBook(bookId, BooksCompanion(pageCount: Value(r.total)), edited: {'pageCount'});
    await store.setCurrentPage(bookId, r.page, now: r.at, undated: r.undated);
  });
  await store.reload();
  final total = store.snap.book(bookId)?.pageCount;
  undoSnack(
    messenger,
    total == null ? 'Página ${r.page} registrada.' : 'Página ${r.page} de $total (${(r.page * 100 / total).round()}%).',
    undo,
  );
}

class _PageResult {
  final int page;
  final DateTime at;
  final bool undated;
  final bool finished;
  final int? total;
  const _PageResult(this.page, this.at, {this.undated = false, this.finished = false, this.total});
}

enum _When { today, yesterday, other, before }

class PageSheet extends StatefulWidget {
  final int bookId;
  const PageSheet({super.key, required this.bookId});
  @override
  State<PageSheet> createState() => _PageSheetState();
}

class _PageSheetState extends State<PageSheet> {
  late final BookRow _book;
  late final int _from;
  late int _page;
  late int? _total;
  late final TextEditingController _c;
  final _totalC = TextEditingController();
  bool _percent = false;
  _When _when = _When.today;
  DateTime? _day;
  DateTime? _lastRecord;

  @override
  void initState() {
    super.initState();
    final s = context.read<LibraryStore>().snap;
    _book = s.book(widget.bookId)!;
    _from = _page = s.currentPage(_book);
    _total = _book.pageCount;
    _c = TextEditingController(text: _from == 0 ? '' : '$_from');
    final read = s.latestRead(widget.bookId);
    if (read != null) {
      for (final x in s.sessionsOf(widget.bookId)) {
        if (x.readId == read.id) _seen(x.startedAt);
      }
      for (final m in s.marksOf(widget.bookId)) {
        if (m.readId == read.id) _seen(m.at);
      }
    }
  }

  void _seen(DateTime d) {
    if (_lastRecord == null || d.isAfter(_lastRecord!)) _lastRecord = d;
  }

  @override
  void dispose() {
    _c.dispose();
    _totalC.dispose();
    super.dispose();
  }

  void _setPage(int v, {bool fromText = false}) {
    final p = v < 0 ? 0 : (_total != null && v > _total! ? _total! : v);
    setState(() => _page = p);
    if (!fromText) {
      final t = _percent && _total != null ? '${(p * 100 / _total!).round()}' : '$p';
      _c.value = TextEditingValue(text: t, selection: TextSelection.collapsed(offset: t.length));
    }
  }

  void _typed(String v) {
    final n = int.tryParse(v.trim());
    if (n == null) {
      setState(() => _page = _from);
      return;
    }
    _setPage(_percent && _total != null ? (n.clamp(0, 100) * _total! / 100).round() : n, fromText: true);
  }

  DateTime get _at {
    final now = DateTime.now();
    return switch (_when) {
      _When.today || _When.before => now,
      _When.yesterday => addDays(now, -1).add(const Duration(hours: 21)),
      _When.other => (_day ?? dayOf(now)).add(const Duration(hours: 21)),
    };
  }

  Future<void> _pickDay() async {
    final now = DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate: _day ?? addDays(now, -1),
      firstDate: _lastRecord == null ? DateTime(1970) : dayOf(_lastRecord!),
      lastDate: now,
      helpText: 'Quando você leu',
    );
    if (d == null) return;
    setState(() {
      _day = d;
      _when = daysBetween(d, now) == 0 ? _When.today : _When.other;
    });
  }

  void _save({bool finished = false}) {
    final typedTotal = _book.pageCount == null ? _total : null;
    final done = finished || (_total != null && _page >= _total!);
    if (!done && _page == _from && typedTotal == null) {
      Navigator.pop(context);
      return;
    }
    Navigator.pop(context, _PageResult(_page, _at, undated: _when == _When.before, finished: done, total: typedTotal));
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final fmt = Fmt.of(context.read<LibraryStore>());
    final diff = _page - _from;
    final now = DateTime.now();
    final yesterdayOk = _lastRecord == null || daysBetween(_lastRecord!, now) >= 1;
    final total = _total;
    final overshoot = total != null && (int.tryParse(_c.text.trim()) ?? 0) > (_percent ? 100 : total);
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 18, 20, MediaQuery.viewInsetsOf(context).bottom + 20),
      child: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            CoverImage(_book, width: 46),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Em que página você está?',
                    style: context.display(TextStyle(fontSize: 19, fontWeight: FontWeight.w600, color: p.text, height: 1.2))),
                Text(_book.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: p.muted)),
              ]),
            ),
          ]),
          const SizedBox(height: 16),
          Row(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.center, children: [
            IconButton(tooltip: 'Uma página a menos', onPressed: () => _setPage(_page - 1), icon: const Icon(Icons.remove_circle_outline)),
            SizedBox(
              width: 130,
              child: TextField(
                key: const ValueKey('page-input'),
                controller: _c,
                autofocus: true,
                keyboardType: TextInputType.number,
                textAlign: TextAlign.center,
                onChanged: _typed,
                onSubmitted: (_) => _save(),
                style: context.display(TextStyle(fontSize: 34, fontWeight: FontWeight.w600, color: p.text)),
                decoration: InputDecoration(hintText: '0', suffixText: _percent ? '%' : null),
              ),
            ),
            IconButton(tooltip: 'Uma página a mais', onPressed: () => _setPage(_page + 1), icon: const Icon(Icons.add_circle_outline)),
          ]),
          const SizedBox(height: 4),
          Text(
            overshoot
                ? 'O livro tem $total páginas'
                : [
                    if (total != null) _percent ? 'página $_page de $total' : 'de $total páginas (${(_page * 100 / total).round()}%)',
                    if (diff > 0) '$diff ${diff == 1 ? 'nova' : 'novas'}' else if (diff < 0) 'volta ${-diff}',
                  ].join(', '),
            textAlign: TextAlign.center,
            style: TextStyle(color: overshoot ? BibliotecaColors.danger : p.muted),
          ),
          if (total != null && total > 0)
            Slider(
              value: _page.toDouble().clamp(0, total.toDouble()),
              max: total.toDouble(),
              onChanged: (v) {
                FocusManager.instance.primaryFocus?.unfocus();
                _setPage(v.round());
              },
            )
          else
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: TextField(
                controller: _totalC,
                keyboardType: TextInputType.number,
                onChanged: (v) => setState(() {
                  final n = int.tryParse(v.trim());
                  _total = n != null && n > 0 ? n : null;
                }),
                decoration: const InputDecoration(
                    labelText: 'Quantas páginas o livro tem?', helperText: 'Falta esta informação para calcular o progresso'),
              ),
            ),
          Wrap(alignment: WrapAlignment.center, spacing: 8, children: [
            for (final n in const [5, 10, 25]) ActionChip(label: Text('+$n'), onPressed: () => _setPage(_page + n)),
            if (total != null)
              FilterChip(
                label: const Text('Em %'),
                selected: _percent,
                onSelected: (v) {
                  _percent = v;
                  _setPage(_page);
                },
              ),
          ]),
          const SizedBox(height: 12),
          Text('Quando você leu?', style: TextStyle(color: p.muted, fontSize: 13)),
          const SizedBox(height: 4),
          Wrap(spacing: 8, runSpacing: 2, children: [
            ChoiceChip(label: const Text('Hoje'), selected: _when == _When.today, onSelected: (_) => setState(() => _when = _When.today)),
            if (yesterdayOk)
              ChoiceChip(
                  label: const Text('Ontem'),
                  selected: _when == _When.yesterday,
                  onSelected: (_) => setState(() => _when = _When.yesterday)),
            ChoiceChip(
                label: Text(_when == _When.other && _day != null ? fmt.date(_day!) : 'Outro dia'),
                selected: _when == _When.other,
                onSelected: (_) => _pickDay()),
            ChoiceChip(
                label: const Text('Aos poucos, antes'),
                tooltip: 'Conta no progresso do livro, mas não nas páginas de hoje',
                selected: _when == _When.before,
                onSelected: (_) => setState(() => _when = _When.before)),
          ]),
          if (_when == _When.before)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text('Conta no progresso do livro, mas não como leitura de um dia só.',
                  style: TextStyle(color: p.muted, fontSize: 13)),
            ),
          const SizedBox(height: 16),
          FilledButton(onPressed: overshoot ? null : _save, child: const Text('Salvar página')),
          TextButton(onPressed: () => _save(finished: true), child: const Text('Terminei o livro')),
        ]),
      ),
    );
  }
}
