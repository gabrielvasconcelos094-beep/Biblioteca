import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/prefs.dart';
import '../../core/text.dart';
import '../../core/theme.dart';
import '../../core/undo.dart';
import '../../core/widgets.dart';
import '../../data/library_store.dart';
import '../../domain/days.dart';
import '../../domain/snapshot.dart';
import 'comment_box.dart';
import 'liking.dart';

/// Registra à mão uma sessão que não passou pelo cronômetro, em [day] ou agora.
Future<void> addManualSession(BuildContext context, int bookId, {DateTime? day}) async {
  final store = context.read<LibraryStore>();
  final messenger = ScaffoldMessenger.of(context);
  final r = await showSheet<(DateTime, int, int, int, ({String? comment, String? quote}), int?)>(
    context: context,
    builder: (_) => _SessionSheet(bookId: bookId, day: day),
  );
  if (r == null) return;
  final (at, minutes, from, to, said, mood) = r;
  final undo = await store.undoable(
      bookId, () => store.addSession(bookId, startedAt: at, seconds: minutes * 60, startPage: from, endPage: to, comment: said.comment, quote: said.quote, mood: mood));
  forgetComment(bookId);
  undoSnack(messenger, 'Sessão registrada.', undo);
}

class _SessionSheet extends StatefulWidget {
  final int bookId;
  final DateTime? day;
  const _SessionSheet({required this.bookId, this.day});
  @override
  State<_SessionSheet> createState() => _SessionSheetState();
}

class _SessionSheetState extends State<_SessionSheet> {
  final _minutes = TextEditingController(text: '30');
  late final TextEditingController _from;
  final _to = TextEditingController();
  late DateTime _when = switch (widget.day) {
    final d? when daysBetween(d, DateTime.now()) > 0 => DateTime(d.year, d.month, d.day, 20),
    _ => DateTime.now().subtract(const Duration(minutes: 30)),
  };
  final _comment = WritingController();
  int? _mood;
  String? _error;

  @override
  void initState() {
    super.initState();
    final s = context.read<LibraryStore>().snap;
    final b = s.book(widget.bookId)!;
    // De um livro já lido, a página atual é a última: não é dela que se parte.
    _from = TextEditingController(text: '${s.statusOf(b) == BookStatus.done ? 0 : s.currentPage(b)}');
  }

  @override
  void dispose() {
    _minutes.dispose();
    _from.dispose();
    _to.dispose();
    _comment.dispose();
    super.dispose();
  }

  void _save() {
    final total = context.read<LibraryStore>().snap.book(widget.bookId)?.pageCount;
    final m = int.tryParse(_minutes.text.trim()) ?? 0;
    final from = int.tryParse(_from.text.trim()) ?? 0;
    final to = int.tryParse(_to.text.trim());
    String? e;
    if (m <= 0 || m > 24 * 60) {
      e = 'Informe quantos minutos você leu.';
    } else if (to == null) {
      e = 'Informe em que página parou.';
    } else if (to < from) {
      e = 'A página em que parou vem antes da página em que começou.';
    } else if (total != null && to > total) {
      e = 'O livro tem ${thousands(total)} páginas.';
    }
    if (e != null) {
      setState(() => _error = e);
      return;
    }
    Navigator.pop(context, (_when, m, from, to!, _comment.said, _mood));
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final fmt = Fmt.of(context.read<LibraryStore>());
    final now = DateTime.now();
    Widget number(TextEditingController c, String label, {bool focus = false}) => Expanded(
          child: TextField(
            controller: c,
            autofocus: focus,
            // Tocar num número já preenchido é para trocá-lo.
            onTap: () => c.selection = TextSelection(baseOffset: 0, extentOffset: c.text.length),
            keyboardType: TextInputType.number,
            onChanged: (_) => _error == null ? null : setState(() => _error = null),
            decoration: InputDecoration(labelText: label),
          ),
        );
    final gap = daysBetween(_when, now);
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 18, 20, MediaQuery.viewInsetsOf(context).bottom + 20),
      child: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('Registrar uma sessão', style: context.display(TextStyle(fontSize: 20, fontWeight: FontWeight.w600, color: p.text))),
          const SizedBox(height: 14),
          Row(children: [number(_from, 'Da página'), const SizedBox(width: 10), number(_to, 'À página', focus: true)]),
          const SizedBox(height: 10),
          Row(children: [
            number(_minutes, 'Minutos'),
            const SizedBox(width: 10),
            Expanded(
              child: OutlinedButton(
                onPressed: () async {
                  final d = await showDatePicker(
                      context: context, initialDate: _when, firstDate: DateTime(1970), lastDate: now, helpText: 'Dia da leitura');
                  if (d == null || !context.mounted) return;
                  final t = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(_when), helpText: 'Hora em que começou');
                  setState(() {
                    _when = DateTime(d.year, d.month, d.day, t?.hour ?? _when.hour, t?.minute ?? _when.minute);
                    if (_when.isAfter(now)) _when = now;
                  });
                },
                child: Text('${gap == 0 ? 'Hoje' : (gap == 1 ? 'Ontem' : fmt.date(_when))}, ${fmt.time(_when)}', textAlign: TextAlign.center),
              ),
            ),
          ]),
          const SizedBox(height: 8),
          LikingPicker(value: _mood, onChanged: (v) => setState(() => _mood = v)),
          CommentBox(bookId: widget.bookId, controller: _comment),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Text(_error!, style: TextStyle(color: p.danger)),
            ),
          const SizedBox(height: 10),
          FilledButton(onPressed: _save, child: const Text('Registrar sessão')),
        ]),
      ),
    );
  }
}
