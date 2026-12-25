import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/cloth.dart';
import '../../core/text.dart';
import '../../core/theme.dart';
import '../../core/undo.dart';
import '../../core/when.dart';
import '../../core/widgets.dart';
import '../../data/app_database.dart';
import '../../data/library_store.dart';
import '../../domain/skoob_file.dart';
import '../../domain/skoob_prompt.dart';
import '../../domain/snapshot.dart';
import '../../services/auto_backup.dart';
import '../../services/import/open_file.dart' show decodeText;
import '../books/book_list_page.dart' show pickBook;
import '../books/skoob_section.dart';
import 'files.dart';

/// Do Skoob para o Biblio: as instruções para a IA que lê as capturas, a entrada do
/// arquivo que ela devolve e o que já foi trazido.
class SkoobImportPage extends StatefulWidget {
  const SkoobImportPage({super.key});
  @override
  State<SkoobImportPage> createState() => _SkoobImportPageState();
}

class _SkoobImportPageState extends State<SkoobImportPage> {
  String? _error;

  Future<void> _read(String text) async {
    try {
      final file = readSkoobFile(text);
      setState(() => _error = null);
      final messenger = ScaffoldMessenger.of(context);
      final done = await Navigator.of(context).push(MaterialPageRoute<(String, Undo)>(builder: (_) => SkoobReviewPage(file)));
      if (done != null) undoSnack(messenger, done.$1, done.$2);
    } on FormatException catch (e) {
      setState(() => _error = e.message);
    }
  }

  Future<void> _paste() async {
    final text = (await Clipboard.getData(Clipboard.kTextPlain))?.text;
    if (!mounted) return;
    if (text == null || text.trim().isEmpty) return setState(() => _error = 'Não há texto copiado. Copie a resposta da IA e toque aqui de novo.');
    await _read(text);
  }

  Future<void> _file() async {
    final bytes = await pickFileBytes();
    if (bytes == null || !mounted) return;
    await _read(decodeText(bytes));
  }

  Future<void> _remove(SkoobImport x) async {
    final store = context.read<LibraryStore>();
    final messenger = ScaffoldMessenger.of(context);
    final ok = await confirmDialog(context, 'Apagar esta importação?',
        '${x.rows.length == 1 ? 'O registro que veio' : 'Os ${x.rows.length} registros que vieram'} nela ${x.rows.length == 1 ? 'sai' : 'saem'} dos livros. As suas leituras e o seu diário não mudam.',
        ok: 'Apagar');
    if (ok) undoSnack(messenger, 'Importação apagada.', await store.deleteSkoob(x.rows));
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final store = context.watch<LibraryStore>();
    final s = store.snap;
    final past = skoobImports(s.skoob);
    Widget step(int n, String title, String about, List<Widget> children) => Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: SoftCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text('$n. $title', style: context.display(TextStyle(fontSize: 19, fontWeight: FontWeight.w600, color: p.text))),
              const SizedBox(height: 6),
              Text(about, style: TextStyle(color: p.muted, height: 1.4)),
              if (children.isNotEmpty) const SizedBox(height: 14),
              ...children,
            ]),
          ),
        );
    return Scaffold(
      appBar: ClothBar(title: const Text('Importar histórico do Skoob')),
      body: ListView(padding: EdgeInsets.fromLTRB(16, 16, 16, bottomGap(context)), children: [
        Text(
            'Uma IA que lê imagens copia o seu histórico das capturas de tela para um arquivo, e o Biblio guarda cada registro na ficha do livro. O texto não é alterado, e as suas leituras, datas e notas não mudam.',
            style: TextStyle(color: p.text, height: 1.4)),
        const SizedBox(height: 16),
        step(1, 'Leve as instruções', 'Abra uma conversa nova na IA da sua preferência e comece por este texto. Ele explica o que copiar, como não misturar os livros e o formato do arquivo.', [
          FilledButton.icon(
            onPressed: () async {
              await Clipboard.setData(const ClipboardData(text: kSkoobPrompt));
              if (context.mounted) toast(context, 'Instruções copiadas. Cole na conversa com a IA.');
            },
            icon: const Icon(Icons.copy, size: 19),
            label: const Text('Copiar as instruções'),
          ),
          const SizedBox(height: 4),
          TextButton(
            onPressed: () async => shareFile(await fileToShare('biblio-instrucoes-skoob.txt', kSkoobPrompt), subject: 'Instruções para copiar o histórico do Skoob'),
            child: const Text('Compartilhar como arquivo'),
          ),
        ]),
        step(2, 'Mande as capturas',
            'Aos poucos, um livro de cada vez, em quantas mensagens precisar. Abra os comentários longos antes de capturar. A IA responde com um resumo a cada envio; quando acabar, escreva FINALIZAR. Com muitos livros, finalize de três em três: arquivos pequenos saem melhores, e o Biblio aceita um depois do outro.',
            const []),
        step(3, 'Traga o arquivo', 'Você confere tudo antes de guardar. Se um registro já estiver no Biblio, ele não entra de novo.', [
          OutlinedButton.icon(onPressed: _file, icon: const Icon(Icons.file_open_outlined, size: 19), label: const Text('Escolher o arquivo')),
          const SizedBox(height: 8),
          OutlinedButton.icon(onPressed: _paste, icon: const Icon(Icons.content_paste, size: 19), label: const Text('Colar a resposta copiada')),
          if (_error != null) Padding(padding: const EdgeInsets.only(top: 12), child: Text(_error!, style: TextStyle(color: p.danger, height: 1.35))),
        ]),
        if (past.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 12, 4, 8),
            child: Text('Já importado', style: context.display(TextStyle(fontSize: 19, fontWeight: FontWeight.w600, color: p.text))),
          ),
          Card(
            margin: EdgeInsets.zero,
            clipBehavior: Clip.antiAlias,
            child: Column(children: [
              for (final x in past)
                if ({for (final r in x.rows) ?s.book(r.bookId)?.title} case final titles)
                  ListTile(
                    title: Text('${plural(x.rows.length, 'registro', 'registros')} em ${plural(titles.length, 'livro', 'livros')}'),
                    subtitle: Text('${toSentence(dayName(x.at))}: ${titles.take(3).join(', ')}${titles.length > 3 ? ' e mais ${titles.length - 3}' : ''}'),
                    trailing: IconButton(tooltip: 'Apagar esta importação', icon: const Icon(Icons.delete_outline), onPressed: () => _remove(x)),
                  ),
            ]),
          ),
        ],
      ]),
    );
  }
}

/// O que o arquivo traz, livro por livro, antes de guardar qualquer coisa.
class SkoobReviewPage extends StatefulWidget {
  final SkoobFile file;
  const SkoobReviewPage(this.file, {super.key});
  @override
  State<SkoobReviewPage> createState() => _SkoobReviewPageState();
}

/// Para onde vai um livro do arquivo.
class _Choice {
  int? book;
  bool byHand = false, on;
  bool open = false;

  /// Registros talvez repetidos em que a pessoa mudou a sugestão.
  final Map<int, bool> take = {};
  _Choice(this.book, this.on);
}

class _SkoobReviewPageState extends State<SkoobReviewPage> {
  late final List<SkoobMatch> _match;
  late final List<_Choice> _choice;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final s = context.read<LibraryStore>().snap;
    _match = [for (final b in widget.file.books) matchSkoobBook(s, b)];
    // Um livro com registros a menos do que o arquivo promete só entra se a pessoa quiser.
    _choice = [for (final (i, b) in widget.file.books.indexed) _Choice(_match[i].sure?.id, !b.mismatch)];
  }

  /// A conferência de cada livro do arquivo que tem destino, na ordem do arquivo.
  /// Dois que vão para o mesmo livro são comparados entre si.
  List<List<SkoobCheck>> _checks(LibraryStore store) {
    final had = <int, List<SkoobRecord>>{};
    return [
      for (final (i, b) in widget.file.books.indexed)
        if (_choice[i].book case final id?)
          () {
            final stored = had[id] ??= [for (final r in store.snap.skoobOf(id)) SkoobRecord.of(r)];
            final l = checkSkoob(stored, b.records);
            if (_choice[i].on) stored.addAll([for (final (k, c) in l.indexed) if (_takes(i, k, c)) c.record]);
            return l;
          }()
        else
          const <SkoobCheck>[],
    ];
  }

  bool _takes(int i, int k, SkoobCheck c) => c.state != SkoobState.same && (_choice[i].take[k] ?? c.take);

  Future<void> _save(Map<int, List<SkoobRecord>> byBook, int left) async {
    final n = byBook.values.fold(0, (a, l) => a + l.length);
    final store = context.read<LibraryStore>();
    final auto = context.read<AutoBackup?>();
    final what = '${plural(n, 'registro', 'registros')} em ${plural(byBook.length, 'livro', 'livros')}';
    final ok = await confirmDialog(
        context,
        'Importar?',
        '$what. Antes, o Biblio guarda uma cópia de segurança.'
            '${left > 0 ? ' ${left == 1 ? 'Um livro do arquivo fica' : '$left livros do arquivo ficam'} de fora.' : ''}',
        ok: 'Importar');
    if (!ok || !mounted) return;
    setState(() => _saving = true);
    try {
      await auto?.protect(BackupReason.import);
      final before = {for (final r in store.snap.skoob) r.id};
      await store.importSkoob(byBook, hash: widget.file.hash);
      await store.reload();
      final added = [for (final r in store.snap.skoob) if (!before.contains(r.id)) r];
      if (!mounted) return;
      Navigator.of(context).pop<(String, Undo)>(('Importado: $what.', () async => (await store.deleteSkoob(added), null).$2));
    } on Object {
      if (!mounted) return;
      setState(() => _saving = false);
      toast(context, 'Não deu para importar. Nada foi alterado.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final store = context.watch<LibraryStore>();
    final s = store.snap;
    final file = widget.file;
    final checks = _checks(store);
    final byBook = <int, List<SkoobRecord>>{};
    for (final (i, l) in checks.indexed) {
      final c = _choice[i];
      final take = [for (final (k, x) in l.indexed) if (c.on && _takes(i, k, x)) x.record];
      if (take.isNotEmpty) (byBook[c.book!] ??= []).addAll(take);
    }
    final n = byBook.values.fold(0, (a, l) => a + l.length);
    final left = [for (final (i, c) in _choice.indexed) if (c.book == null || !c.on) i].length;
    final lost = _choice.where((c) => c.book == null).length;
    final before = skoobImports(s.skoob).where((x) => x.hash == file.hash).firstOrNull;
    final partial = file.books.fold(0, (a, b) => a + b.partial);
    final warnings = [
      if (before != null) 'Este arquivo já foi importado ${onDay(before.at)}. O que já está nos livros não entra de novo.',
      if (file.declaredBooks != null) 'O arquivo diz que traz ${plural(file.declaredBooks!, 'livro', 'livros')}, mas ${file.books.length == 1 ? 'só há 1' : 'há ${file.books.length}'}. Talvez esteja incompleto.',
      if (file.unknown.isNotEmpty) 'O arquivo tem campos que o Biblio não conhece e que ficam de fora: ${file.unknown.join(', ')}.',
    ];
    return PopScope(
      canPop: !_saving,
      child: Scaffold(
        appBar: ClothBar(title: const Text('Conferir antes de importar')),
        body: Column(children: [
          Expanded(
            child: ListView(padding: const EdgeInsets.fromLTRB(16, 16, 16, 20), children: [
              Text('${plural(file.books.length, 'livro', 'livros')}, ${plural(file.records, 'registro', 'registros')}',
                  style: context.display(TextStyle(fontSize: 24, fontWeight: FontWeight.w600, color: p.text))),
              const SizedBox(height: 4),
              Text(
                [
                  if (partial > 0) '${partial == 1 ? 'Um está incompleto e entra' : '$partial estão incompletos e entram'} assim, com o aviso do que falta.',
                  if (lost > 0) '${lost == 1 ? 'Um livro espera' : '$lost livros esperam'} que você diga qual é.',
                  'Nada foi guardado ainda.',
                ].join(' '),
                style: TextStyle(color: p.muted, height: 1.4),
              ),
              for (final w in warnings) Padding(padding: const EdgeInsets.only(top: 10), child: _Warn(w)),
              const SizedBox(height: 16),
              for (final (i, b) in file.books.indexed) Padding(padding: const EdgeInsets.only(bottom: 12), child: _bookCard(s, i, b, checks[i])),
              Text('Um livro que ainda não está no Biblio não é criado aqui. Cadastre-o e traga este mesmo arquivo de novo: só entra o que faltar.',
                  style: TextStyle(color: p.muted, fontSize: 13, height: 1.4)),
            ]),
          ),
          DecoratedBox(
            decoration: BoxDecoration(color: p.card, border: Border(top: BorderSide(color: p.hairline))),
            child: Padding(
              padding: EdgeInsets.fromLTRB(16, 12, 16, bottomGap(context, 12)),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: n == 0 || _saving ? null : () => _save(byBook, left),
                  child: Text(_saving
                      ? 'Importando…'
                      : n == 0
                      ? 'Nada a importar'
                      : 'Importar ${plural(n, 'registro', 'registros')}'),
                ),
              ),
            ),
          ),
        ]),
      ),
    );
  }

  Widget _bookCard(Snapshot s, int i, SkoobBook b, List<SkoobCheck> l) {
    final p = context.pal;
    final c = _choice[i];
    final book = c.book == null ? null : s.book(c.book!);
    final near = _match[i].near;
    final fresh = [for (final (k, x) in l.indexed) if (_takes(i, k, x)) x].length;
    final same = l.where((x) => x.state == SkoobState.same).length;
    final maybe = l.where((x) => x.state == SkoobState.maybe).length;
    final shared = book != null && _choice.indexed.any((x) => x.$1 != i && x.$2.book == book.id);
    void choose(BookRow? x) => setState(() {
          c.book = x?.id;
          c.byHand = x != null;
          c.take.clear();
        });
    Future<void> search() async {
      final x = await pickBook(context, title: 'De que livro é?');
      if (x != null && mounted) choose(x);
    }

    return SoftCard(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(b.title, style: context.display(TextStyle(fontSize: 18, height: 1.2, fontWeight: FontWeight.w600, color: p.text))),
              Text([if (b.author.isNotEmpty) b.author, plural(b.records.length, 'registro', 'registros'), if (b.partial > 0) plural(b.partial, 'incompleto', 'incompletos')].join(', '),
                  style: TextStyle(color: p.muted, fontSize: 13.5, height: 1.4)),
            ]),
          ),
          if (book != null)
            Semantics(
              label: 'Importar ${b.title}',
              child: Switch(value: c.on, onChanged: (v) => setState(() => c.on = v)),
            ),
        ]),
        if (b.mismatch)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: _Warn('O arquivo diz que este livro tem ${plural(b.declared!, 'registro', 'registros')}, mas traz ${b.records.length + b.blank}. '
                'Peça à IA para conferir, ou ligue a chave para importar assim mesmo.'),
          ),
        if (b.blank > 0)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: _Warn('${b.blank == 1 ? 'Um registro veio vazio e fica' : '${b.blank} registros vieram vazios e ficam'} de fora.'),
          ),
        const SizedBox(height: 12),
        if (book == null) ...[
          Text(
            near.isEmpty ? 'Não encontrei este livro na sua biblioteca.' : 'Não dá para ter certeza de qual é. É um destes?',
            style: TextStyle(color: p.text, fontWeight: FontWeight.w600),
          ),
          for (final x in near) _Target(x, onTap: () => choose(x), trailing: const Icon(Icons.add_link)),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton.icon(onPressed: search, icon: const Icon(Icons.search, size: 19), label: const Text('Procurar na biblioteca')),
          ),
        ] else ...[
          Text(c.byHand ? 'Vai para o livro que você escolheu' : 'Vai para', style: TextStyle(color: p.muted, fontSize: 13)),
          _Target(
            book,
            onTap: search,
            trailing: Row(mainAxisSize: MainAxisSize.min, children: [
              TextButton(onPressed: search, child: const Text('Trocar')),
              if (c.byHand) IconButton(tooltip: 'Não é este', icon: const Icon(Icons.close, size: 20), onPressed: () => choose(null)),
            ]),
          ),
          if (shared) const Padding(padding: EdgeInsets.only(top: 6), child: _Warn('Outro livro deste arquivo também vai para este.')),
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              [
                if (!c.on) 'Fica de fora' else fresh == 0 ? 'Nada novo' : plural(fresh, 'registro entra', 'registros entram'),
                if (same > 0) same == 1 ? '1 já existe e não entra de novo' : '$same já existem e não entram de novo',
                if (maybe > 0) maybe == 1 ? '1 talvez seja repetido' : '$maybe talvez sejam repetidos',
              ].join('. '),
              style: TextStyle(color: p.text, height: 1.4),
            ),
          ),
          for (final (k, x) in l.indexed)
            if (x.state == SkoobState.maybe) _maybe(i, k, x),
        ],
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: TextButton.icon(
            onPressed: () => setState(() => c.open = !c.open),
            icon: Icon(c.open ? Icons.expand_less : Icons.expand_more, size: 20),
            label: Text(c.open ? 'Esconder os registros' : 'Ver os registros'),
          ),
        ),
        if (c.open)
          for (final r in b.records) ...[
            Divider(height: 20, color: p.hairline),
            SkoobEntry(r),
          ],
        if (c.open) const SizedBox(height: 10),
      ]),
    );
  }

  /// Dois registros parecidos: a pessoa vê os dois e decide.
  Widget _maybe(int i, int k, SkoobCheck x) {
    final p = context.pal;
    return Container(
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 4),
      decoration: BoxDecoration(color: p.sunken, borderRadius: BorderRadius.circular(14), border: Border.all(color: p.hairline)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SkoobEntry(x.record),
        Padding(
          padding: const EdgeInsets.only(top: 12, bottom: 4),
          child: Text(x.stored ? 'Parece este, que já está no Biblio:' : 'Parece este, do mesmo arquivo:', style: TextStyle(color: p.muted, fontSize: 13)),
        ),
        SkoobEntry(x.twin!),
        CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          controlAffinity: ListTileControlAffinity.leading,
          value: _takes(i, k, x),
          title: const Text('Importar mesmo assim', style: TextStyle(fontSize: 14.5)),
          onChanged: (v) => setState(() => _choice[i].take[k] = v!),
        ),
      ]),
    );
  }
}

class _Target extends StatelessWidget {
  final BookRow book;
  final VoidCallback onTap;
  final Widget trailing;
  const _Target(this.book, {required this.onTap, required this.trailing});
  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final s = context.read<LibraryStore>().snap;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(children: [
          CoverImage(book, width: 34, radius: 4),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(book.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(color: p.text, fontWeight: FontWeight.w600, height: 1.25)),
              Text([s.authorsOf(book).join(', '), ?book.publisher].where((x) => x.isNotEmpty).join(', '),
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: p.muted, fontSize: 13)),
            ]),
          ),
          trailing,
        ]),
      ),
    );
  }
}

class _Warn extends StatelessWidget {
  final String text;
  const _Warn(this.text);
  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Padding(padding: const EdgeInsets.only(top: 2), child: Icon(Icons.warning_amber_rounded, size: 18, color: p.warn)),
      const SizedBox(width: 8),
      Expanded(child: Text(text, style: TextStyle(color: p.text, height: 1.4))),
    ]);
  }
}
