import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/prefs.dart';
import '../../core/theme.dart';
import '../../core/undo.dart';
import '../../data/app_database.dart';
import '../../data/library_store.dart';
import '../../domain/days.dart';

/// Empresta o livro a alguém, com data de devolução opcional.
Future<void> lendBook(BuildContext context, int bookId) async {
  final store = context.read<LibraryStore>();
  final messenger = ScaffoldMessenger.of(context);
  final r = await showModalBottomSheet<(String, DateTime?)>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => const _LendSheet(),
  );
  if (r == null) return;
  final undo = await store.undoable(bookId, () => store.lend(bookId, r.$1, dueAt: r.$2));
  undoSnack(messenger, 'Emprestado para ${r.$1}.', undo);
}

/// O livro voltou.
Future<void> bookReturned(BuildContext context, LoanRow loan) async {
  final store = context.read<LibraryStore>();
  final messenger = ScaffoldMessenger.of(context);
  await store.returnLoan(loan.id);
  undoSnack(messenger, 'De volta. Emprestado por ${loanDays(loan, DateTime.now())}.', () => store.reopenLoan(loan.id));
}

/// "20 dias", "1 dia", "menos de um dia".
String loanDays(LoanRow l, DateTime now) {
  final d = daysBetween(l.lentAt, l.returnedAt ?? now);
  return d <= 0 ? 'menos de um dia' : (d == 1 ? '1 dia' : '$d dias');
}

class _LendSheet extends StatefulWidget {
  const _LendSheet();
  @override
  State<_LendSheet> createState() => _LendSheetState();
}

class _LendSheetState extends State<_LendSheet> {
  final _who = TextEditingController();
  DateTime? _due;

  @override
  void dispose() {
    _who.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final store = context.read<LibraryStore>();
    final p = context.pal;
    final fmt = Fmt.of(store);
    final now = DateTime.now();
    // Quem já pegou livro antes, do mais recente ao mais antigo.
    final people = <String>[];
    for (final l in [...store.snap.loans]..sort((a, b) => b.lentAt.compareTo(a.lentAt))) {
      if (!people.contains(l.person)) people.add(l.person);
    }
    final ok = _who.text.trim().isNotEmpty;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 18, 20, MediaQuery.viewInsetsOf(context).bottom + 20),
      child: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('Emprestar para quem?', style: context.display(TextStyle(fontSize: 20, fontWeight: FontWeight.w600, color: p.text))),
          const SizedBox(height: 12),
          TextField(
            controller: _who,
            autofocus: true,
            textCapitalization: TextCapitalization.words,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(labelText: 'Nome'),
          ),
          if (people.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Wrap(spacing: 8, children: [
                for (final n in people.take(6)) ActionChip(label: Text(n), onPressed: () => setState(() => _who.text = n)),
              ]),
            ),
          const SizedBox(height: 14),
          Text('Combinou de devolver?', style: TextStyle(color: p.muted, fontSize: 13)),
          const SizedBox(height: 4),
          Wrap(spacing: 8, runSpacing: 2, children: [
            ChoiceChip(label: const Text('Sem data'), selected: _due == null, onSelected: (_) => setState(() => _due = null)),
            for (final (label, days) in const [('Em 15 dias', 15), ('Em um mês', 30)])
              ChoiceChip(
                label: Text(label),
                selected: _due != null && daysBetween(now, _due!) == days,
                onSelected: (_) => setState(() => _due = addDays(now, days)),
              ),
            ChoiceChip(
              label: Text(_due != null && ![15, 30].contains(daysBetween(now, _due!)) ? fmt.date(_due!) : 'Outra data'),
              selected: _due != null && ![15, 30].contains(daysBetween(now, _due!)),
              onSelected: (_) async {
                final d = await showDatePicker(
                    context: context, initialDate: _due ?? addDays(now, 7), firstDate: now, lastDate: addDays(now, 3650), helpText: 'Data de devolução');
                if (d != null) setState(() => _due = d);
              },
            ),
          ]),
          if (_due != null)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text('O app avisa um dia antes, se os avisos de devolução estiverem ligados.', style: TextStyle(color: p.muted, fontSize: 13)),
            ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: ok ? () => Navigator.pop(context, (_who.text.trim(), _due)) : null,
            child: const Text('Emprestar'),
          ),
        ]),
      ),
    );
  }
}
