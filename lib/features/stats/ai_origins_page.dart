import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/cloth.dart';
import '../../core/country_field.dart';
import '../../core/countries.dart';
import '../../core/text.dart';
import '../../core/theme.dart';
import '../../data/app_database.dart';
import '../../data/library_store.dart';
import '../../domain/origin_answer.dart';
import '../../domain/origins.dart';
import '../settings/ai_exchange.dart';

/// O que a pessoa conferiu: país e ano por livro, e quais ela mesma corrigiu.
typedef CheckedOrigins = ({Map<int, (String?, int?)> found, Set<int> byHand});

/// Um pedido pronto para qualquer IA e a volta da resposta. Devolve o que a pessoa
/// aprovou; quem chama é que grava.
class AiOriginsPage extends StatefulWidget {
  const AiOriginsPage({super.key});
  @override
  State<AiOriginsPage> createState() => _AiOriginsPageState();
}

class _AiOriginsPageState extends State<AiOriginsPage> {
  Future<String?> _read(String text) async {
    final a = readOriginAnswer(context.read<LibraryStore>().snap, text);
    if (a.total == 0) return 'Não encontrei a lista de livros nesta resposta. Peça à IA: “devolva a lista inteira em JSON”.';
    if (a.found.isEmpty) {
      return a.blank > 0
          ? 'Os livros vieram sem país nem ano. Este deve ser o arquivo do pedido: escolha o que a IA devolveu.'
          : a.unknown.isNotEmpty
              ? 'Nenhum livro desta resposta foi reconhecido na sua biblioteca.'
              : 'Os livros desta resposta já estão completos.';
    }
    final ok = await Navigator.of(context).push(MaterialPageRoute<CheckedOrigins>(builder: (_) => CheckOriginsPage(answers: a)));
    if (ok != null && mounted) Navigator.pop(context, ok);
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<LibraryStore>().snap;
    final all = withoutOrigin(s);
    return Scaffold(
      appBar: ClothBar(title: const Text('Ajuda de uma IA')),
      body: AiExchange(
        books: all,
        perRequest: kBooksPerRequest,
        about: 'os títulos e os autores de ${plural(math.min(all.length, kBooksPerRequest), 'livro', 'livros')} sem país ou ano',
        fileName: 'biblio-pais-e-ano.txt',
        subject: 'País e ano dos livros',
        request: (l) => originRequest(s, l),
        onAnswer: _read,
      ),
    );
  }
}

/// A resposta, livro por livro, antes de gravar. O que é duvidoso vem primeiro e
/// desmarcado.
class CheckOriginsPage extends StatefulWidget {
  final OriginAnswers answers;
  const CheckOriginsPage({super.key, required this.answers});
  @override
  State<CheckOriginsPage> createState() => _CheckOriginsPageState();
}

class _CheckOriginsPageState extends State<CheckOriginsPage> {
  late final _doubtful = [for (final a in widget.answers.found) if (!a.sure) a];
  late final _sure = [for (final a in widget.answers.found) if (a.sure) a];
  late final _use = {for (final a in _sure) a.book.id};
  late final _choice = {
    for (final a in widget.answers.found) a.book.id: OriginChoice(a.book.originCountry ?? a.country, a.book.originalYear ?? a.year),
  };
  final _byHand = <int>{};
  int? _editing;

  /// Marcado e com alguma coisa a gravar.
  bool _useful(BookRow b) {
    final c = _choice[b.id]!;
    return c.country != b.originCountry || c.year != b.originalYear;
  }

  Widget _row(OriginAnswer a) {
    final p = context.pal;
    final s = context.read<LibraryStore>().snap;
    final id = a.book.id;
    final c = _choice[id]!;
    final on = _use.contains(id);
    final what = [if (c.country != null) countryName(c.country!) else 'sem país', if (c.year != null) originalYearText(c.year!) else 'sem ano'].join(', ');
    return DecoratedBox(
      key: ValueKey(id),
      decoration: BoxDecoration(border: Border(top: BorderSide(color: p.muted.withValues(alpha: .28)))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          controlAffinity: ListTileControlAffinity.leading,
          value: on,
          onChanged: (v) => setState(() => v! ? _use.add(id) : _use.remove(id)),
          title: Text(a.book.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(color: p.text, fontWeight: FontWeight.w600)),
          subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(s.authorsOf(a.book).join(', '), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: p.muted, fontSize: 13)),
            const SizedBox(height: 4),
            Row(children: [
              if (c.country != null) Padding(padding: const EdgeInsets.only(right: 8), child: Flag(c.country!, size: 18)),
              Flexible(child: Text(what, style: TextStyle(color: p.text, fontSize: 15))),
            ]),
            for (final d in a.doubts) Padding(padding: const EdgeInsets.only(top: 3), child: Text(d, style: TextStyle(color: p.danger, fontSize: 13))),
          ]),
          secondary: IconButton(
            tooltip: _editing == id ? 'Fechar' : 'Corrigir',
            icon: Icon(_editing == id ? Icons.expand_less : Icons.edit_outlined, size: 20, color: p.muted),
            onPressed: () => setState(() => _editing = _editing == id ? null : id),
          ),
        ),
        if (_editing == id)
          Padding(
            padding: const EdgeInsets.fromLTRB(0, 4, 0, 14),
            child: OriginFields(
              choice: c,
              authors: s.authorsOf(a.book),
              bookId: id,
              onChanged: () => setState(() {
                _byHand.add(id);
                _use.add(id);
              }),
            ),
          ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final a = widget.answers;
    final ids = [for (final x in a.found) if (_use.contains(x.book.id) && _useful(x.book)) x.book.id];
    final rest = [
      if (a.blank > 0) '${plural(a.blank, 'livro veio', 'livros vieram')} sem resposta e ${a.blank == 1 ? 'continua' : 'continuam'} na lista.',
      if (a.complete > 0) '${plural(a.complete, 'já estava completo', 'já estavam completos')} e não ${a.complete == 1 ? 'muda' : 'mudam'}.',
      if (a.unknown.isNotEmpty) unknownTitles(a.unknown),
    ];
    final rows = <Widget Function()>[
      if (_doubtful.isNotEmpty)
        () => CheckHead('Olhe com atenção', '${plural(_doubtful.length, 'livro tem', 'livros têm')} algo a estranhar. Marque só o que estiver certo.'),
      for (final x in _doubtful) () => _row(x),
      if (_sure.isNotEmpty) () => CheckHead('Prontos para preencher', plural(_sure.length, 'livro', 'livros')),
      for (final x in _sure) () => _row(x),
      if (rest.isNotEmpty) () => Padding(padding: const EdgeInsets.fromLTRB(4, 18, 4, 0), child: Text(rest.join('\n'), style: TextStyle(color: p.muted, height: 1.4))),
    ];
    return Scaffold(
      appBar: ClothBar(title: const Text('Conferir a resposta')),
      body: ListView.builder(padding: const EdgeInsets.fromLTRB(16, 0, 16, 24), itemCount: rows.length, itemBuilder: (_, i) => rows[i]()),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: FilledButton(
            onPressed: ids.isEmpty
                ? null
                : () => Navigator.pop<CheckedOrigins>(context, (
                      found: {for (final id in ids) id: (_choice[id]!.country, _choice[id]!.year)},
                      byHand: _byHand.intersection(ids.toSet()),
                    )),
            child: Text(ids.isEmpty ? 'Marque o que preencher' : 'Preencher ${plural(ids.length, 'livro', 'livros')}'),
          ),
        ),
      ),
    );
  }
}
