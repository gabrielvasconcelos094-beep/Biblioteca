import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/prefs.dart';
import '../../core/theme.dart';
import '../../core/undo.dart';
import '../../core/widgets.dart';
import '../../data/app_database.dart';
import '../../data/library_store.dart';
import '../../domain/possession.dart';
import '../../domain/days.dart';
import 'comment_box.dart';
import 'finish_sheet.dart';
import 'liking.dart';
import 'place_input.dart';

/// "Até onde você leu?" Registra a página ou a porcentagem, com o dia em que foi
/// lida e, se a pessoa quiser, um comentário: é o diário do livro. Chegar ao fim
/// abre a conclusão.
Future<void> showPageSheet(BuildContext context, int bookId) async {
  final store = context.read<LibraryStore>();
  final messenger = ScaffoldMessenger.of(context);
  final page = Navigator.of(context).context;
  final r = await showSheet<_PageResult>(
    context: context,
    builder: (_) => PageSheet(bookId: bookId),
  );
  if (r == null) return;
  if (r.finished) {
    forgetComment(bookId);
    if (page.mounted) await finishBook(page, bookId, when: r.at, percent: r.percent, comment: r.comment, quote: r.quote, mood: r.mood, total: r.total);
    return;
  }
  final book = store.snap.book(bookId);
  if (book == null) return;
  final undo = await store.undoable(bookId, () async {
    if (r.total != null) await store.updateBook(bookId, BooksCompanion(pageCount: Value(r.total)), edited: {'pageCount'});
    await store.setCurrentPage(bookId, r.page, now: r.at, undated: r.undated, percent: r.percent, comment: r.comment, quote: r.quote, mood: r.mood);
  });
  forgetComment(bookId);
  await store.reload();
  final total = store.snap.book(bookId)?.pageCount;
  final where = r.percent != null
      ? '${r.percent}% registrado'
      : total == null
          ? 'Página ${r.page} registrada'
          : 'Página ${r.page} de $total (${(r.page * 100 / total).round()}%)';
  undoSnack(messenger, '$where${(r.comment ?? r.quote) == null ? '' : ', com o comentário no diário'}.', undo);
}

class _PageResult {
  final int page;
  final DateTime at;
  final bool undated;
  final bool finished;
  final int? total, percent, mood;
  final String? comment, quote;
  const _PageResult(this.page, this.at, {this.undated = false, this.finished = false, this.total, this.percent, this.comment, this.quote, this.mood});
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
  late final int? _fromPercent;
  late final bool _inPercent;
  late Place _place;
  late int? _total;
  final _totalC = TextEditingController();
  final _comment = WritingController();
  int? _mood;
  _When _when = _When.today;
  DateTime? _day;
  DateTime? _lastRecord;

  @override
  void initState() {
    super.initState();
    final s = context.read<LibraryStore>().snap;
    _book = s.book(widget.bookId)!;
    _from = s.currentPage(_book);
    _fromPercent = s.percentOf(_book);
    // Começa como no último registro; num livro digital sem nenhum, em %.
    final marks = s.marksOf(widget.bookId);
    _inPercent = _fromPercent != null || (_from == 0 && (marks.isEmpty ? onScreen(_book, s.latestRead(widget.bookId)) : marks.last.percent != null));
    _place = Place(_from, percent: _inPercent ? _fromPercent ?? 0 : null);
    _total = _book.pageCount;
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
    _totalC.dispose();
    _comment.dispose();
    super.dispose();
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

  /// O total também pode ter sido digitado aqui, depois da página.
  bool get _over => _place.over || (_place.percent == null && _total != null && _place.page > _total!);

  void _save({bool finished = false}) {
    final typedTotal = _book.pageCount == null ? _total : null;
    if (_over) return;
    final done = finished || _place.atEnd(_total);
    if (!done && !_place.moved && typedTotal == null && _comment.isEmpty && _mood == null) {
      Navigator.pop(context);
      return;
    }
    Navigator.pop(
        context,
        _PageResult(_place.page, _at,
            undated: _when == _When.before,
            finished: done,
            total: typedTotal,
            percent: _place.percent == null ? null : (done ? 100 : _place.percent),
            comment: _comment.said.comment,
            quote: _comment.said.quote,
            mood: _mood));
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final fmt = Fmt.of(context.read<LibraryStore>());
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    final now = DateTime.now();
    final yesterdayOk = _lastRecord == null || daysBetween(_lastRecord!, now) >= 1;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 18, 20, keyboard + (keyboard > 0 ? 8 : 20)),
      // O botão de guardar fica sempre à vista, também com o teclado aberto.
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Flexible(
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                CoverImage(_book, width: 46),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('Até onde você leu?',
                        style: context.display(TextStyle(fontSize: 19, fontWeight: FontWeight.w600, color: p.text, height: 1.2))),
                    Text(_book.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: p.muted)),
                  ]),
                ),
              ]),
              const SizedBox(height: 16),
              PlaceInput(
                inputKey: const ValueKey('page-input'),
                from: _from,
                fromPercent: _fromPercent,
                total: _total,
                percent: _inPercent,
                onChanged: (v) => setState(() => _place = v),
                onSubmitted: _save,
              ),
              if (_book.pageCount == null)
                _place.percent != null
                    ? Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Text('Sem o número de páginas do livro, este avanço não entra nas contas de páginas.',
                            textAlign: TextAlign.center, style: TextStyle(color: p.muted, fontSize: 13)),
                      )
                    : Padding(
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
              const SizedBox(height: 8),
              LikingPicker(value: _mood, onChanged: (v) => setState(() => _mood = v)),
              CommentBox(bookId: widget.bookId, controller: _comment),
              const SizedBox(height: 8),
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
            ]),
          ),
        ),
        const SizedBox(height: 10),
        FilledButton(onPressed: _over ? null : _save, child: const Text('Salvar progresso')),
        if (keyboard == 0) TextButton(onPressed: () => _save(finished: true), child: const Text('Terminei o livro')),
      ]),
    );
  }
}
