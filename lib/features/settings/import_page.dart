import 'dart:async';

import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';

import '../../core/cloth.dart';
import '../../core/languages.dart';
import '../../core/text.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../data/cover_store.dart';
import '../../data/library_store.dart';
import '../../domain/snapshot.dart';
import '../../services/auto_backup.dart';
import '../../services/backup.dart';
import '../../services/catch_up.dart';
import '../../services/import/book_pack.dart';
import '../../services/import/importer.dart';
import '../../services/import/incoming.dart';
import '../../services/import/open_file.dart';
import '../../services/launch_actions.dart';
import '../books/book_detail_page.dart';
import '../shelves/spines.dart';
import '../stats/charts.dart';
import 'backup_page.dart';
import 'files.dart';
import 'pack_page.dart';
import 'pack_request_page.dart';

/// Traz uma biblioteca pronta: escolhe o arquivo, reconhece de onde veio e abre
/// a conferência.
class ImportPage extends StatefulWidget {
  const ImportPage({super.key});
  @override
  State<ImportPage> createState() => _ImportPageState();
}

class _ImportPageState extends State<ImportPage> {
  bool _reading = false;
  String? _error;

  Future<void> _pick() async {
    setState(() => _error = null);
    try {
      final bytes = await pickFileBytes();
      if (bytes == null || !mounted) return;
      setState(() => _reading = true);
      final found = await openLibraryFile(bytes, await getTemporaryDirectory());
      if (!mounted) return;
      setState(() => _reading = false);
      if (found is BackupContent) {
        if (await restoreBackup(context, found) && mounted) Navigator.of(context).pop();
      } else {
        await Navigator.of(context).push(
            MaterialPageRoute<void>(builder: (_) => found is BookPack ? PackPage(found) : ImportReviewPage(found as IncomingLibrary)));
      }
    } on FormatException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } on Object {
      if (mounted) setState(() => _error = 'Não deu para ler este arquivo.');
    } finally {
      if (mounted) setState(() => _reading = false);
    }
  }

  static const _ways = [
    (
      'Bookmory',
      'Em Minha página, toque em Exportar e escolha o formato Banco de dados (db).',
      'Vêm os livros, as datas de leitura, o cronômetro, as páginas anotadas, as notas, as tags, as coleções e as metas do ano.',
    ),
    (
      'Goodreads',
      'No site, abra My Books, depois Import and export, e toque em Export Library.',
      'Vêm os livros, a data de término, a nota, a resenha, as anotações e as suas estantes de lá, que viram tags.',
    ),
    (
      'StoryGraph',
      'No site, abra Manage Account, depois Manage Your Data, e peça Export StoryGraph Library.',
      'Vêm os livros, as datas de cada leitura, a nota, a resenha e as tags.',
    ),
    (
      'Planilha',
      'Excel (.xlsx) ou CSV, com o nome das colunas na primeira linha. Só o título é obrigatório.',
      'São aproveitadas as colunas de autor, ISBN, idioma, páginas, editora, ano, formato, situação, nota, início, término, série, volume, tags e localização.',
    ),
    (
      'Pacote de livros',
      'Um arquivo .zip com livros prontos e as capas deles, como o dos clubes do livro, ou a lista que uma IA devolveu.',
      'Você marca quais tem, e só esses entram. Os que já estão aqui incompletos recebem o que falta.',
    ),
    (
      'Outra cópia do Biblio',
      'Escolha o arquivo .zip da cópia de segurança. Ele não se soma ao que há aqui: toma o lugar de tudo, e você confirma antes.',
      null,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final muted = TextStyle(color: p.muted, fontSize: 14, height: 1.4);
    return Scaffold(
      appBar: ClothBar(title: const Text('Trazer uma biblioteca')),
      body: ListView(padding: EdgeInsets.fromLTRB(16, 18, 16, bottomGap(context, 32)), children: [
        Text('Seus livros vêm junto', style: context.display(TextStyle(fontSize: 27, height: 1.15, fontWeight: FontWeight.w600, color: p.text))),
        const SizedBox(height: 8),
        Text('Escolha o arquivo que o outro aplicativo gerou. O que ele contém aparece para conferir, e nada é gravado antes da sua confirmação.',
            style: TextStyle(color: p.text, fontSize: 15.5, height: 1.45)),
        const SizedBox(height: 18),
        FilledButton.icon(
          onPressed: _reading ? null : _pick,
          icon: _reading
              ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
              : const Icon(Icons.folder_open),
          label: Text(_reading ? 'Lendo o arquivo' : 'Escolher o arquivo'),
        ),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(Icons.error_outline, color: Theme.of(context).colorScheme.error, size: 20),
              const SizedBox(width: 8),
              Expanded(child: Text(_error!, style: TextStyle(color: p.text, height: 1.4))),
            ]),
          ),
        const SizedBox(height: 18),
        SoftCard(
          padding: EdgeInsets.zero,
          child: ListTile(
            contentPadding: const EdgeInsets.fromLTRB(16, 6, 12, 6),
            leading: Icon(Icons.auto_awesome_outlined, color: p.primary),
            title: const Text('Pedir livros a uma IA'),
            subtitle: const Text('Diga o que procura, como “coleção da Pinard”. O pedido sai pronto, e a resposta vira um pacote para você escolher.'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const PackRequestPage())),
          ),
        ),
        const SizedBox(height: 26),
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
          child: Text('Como conseguir o arquivo', style: context.display(TextStyle(fontSize: 20, fontWeight: FontWeight.w600, color: p.text))),
        ),
        SoftCard(
          padding: EdgeInsets.zero,
          child: Theme(
            // sem os riscos que o ExpansionTile desenha em volta de si
            data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
            child: Column(children: [
              for (final (name, how, brings) in _ways)
                ExpansionTile(
                  title: Text(name),
                  childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                  expandedCrossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(how, style: TextStyle(color: p.text, fontSize: 15, height: 1.4)),
                    if (brings != null) Padding(padding: const EdgeInsets.only(top: 6), child: Text(brings, style: muted)),
                  ],
                ),
            ]),
          ),
        ),
      ]),
    );
  }
}

/// Conferência do que o arquivo trouxe e, depois de gravar, o que aconteceu.
class ImportReviewPage extends StatefulWidget {
  final IncomingLibrary library;
  const ImportReviewPage(this.library, {super.key});
  @override
  State<ImportReviewPage> createState() => _ImportReviewPageState();
}

class _ImportReviewPageState extends State<ImportReviewPage> {
  IncomingLibrary get lib => widget.library;
  late var _plan = _planned();
  ImportPlan _planned() => LibraryImporter.plan(context.read<LibraryStore>().snap, lib.books, join: _join, copies: LibraryImporter.copiesApart(lib.source));
  late final _shelf = [for (final (i, b) in lib.books.take(80).indexed) b.preview(i)];

  bool _complete = true, _owned = false, _join = true;
  int? _saved;
  ImportReport? _report;

  /// Livros à espera de internet, depois da primeira tentativa.
  int _waiting = 0;

  Future<void> _run() async {
    final importer = LibraryImporter(context.read<LibraryStore>(), context.read<CoverStore>());
    final catchUp = context.read<CatchUp>();
    final auto = context.read<AutoBackup?>();
    setState(() => _saved = 0);
    try {
      // Uma importação mexe em muitos livros de uma vez: antes, a cópia do que há.
      await auto?.protect(BackupReason.import);
      final r = await importer.run(lib, complete: _complete, joinEditions: _join, wishedAreOwned: _owned, onProgress: (n) {
        if (mounted) setState(() => _saved = n);
      });
      unawaited(catchUp.run(force: true).then((_) => catchUp.waiting()).then((n) {
        if (mounted) setState(() => _waiting = n);
      }).catchError((Object _) {}));
      if (mounted) setState(() => _report = r);
    } on Object {
      if (!mounted) return;
      setState(() => _saved = null);
      toast(context, 'Não deu para gravar. Nada foi alterado.');
    }
  }

  Future<void> _undo() async {
    final r = _report!;
    final ok = await confirmDialog(
      context,
      'Desfazer?',
      [
        if (r.added.isNotEmpty) r.added.length == 1 ? 'O livro que veio do arquivo sai da biblioteca.' : 'Os ${r.added.length} livros que vieram do arquivo saem da biblioteca.',
        if (r.completed.isNotEmpty) r.completed.length == 1 ? 'O que foi completado volta a ser como era.' : 'Os ${r.completed.length} que foram completados voltam a ser como eram.',
      ].join(' '),
      ok: 'Desfazer',
    );
    if (!ok || !mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    final nav = Navigator.of(context);
    await r.undo();
    messenger.showSnackBar(const SnackBar(content: Text('Desfeito. A biblioteca voltou a ser como era.')));
    nav.pop();
  }

  @override
  Widget build(BuildContext context) => _report == null ? _review(context) : _result(context, _report!);

  TextStyle _head(BuildContext context, double size) =>
      context.display(TextStyle(fontSize: size, height: 1.18, fontWeight: FontWeight.w600, color: context.pal.text));

  // ── antes ────────────────────────────────────────────────────────────────

  Widget _review(BuildContext context) {
    final p = context.pal;
    final muted = TextStyle(color: p.muted, fontSize: 14, height: 1.4);
    final n = lib.books.length, fresh = _plan.fresh.length, known = _plan.known.length;
    final by = lib.byStatus;
    final langs = <String?, int>{};
    for (final b in lib.books) {
      langs[b.language] = (langs[b.language] ?? 0) + 1;
    }
    final byLang = langs.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    final guessed = lib.books.where((b) => b.languageGuessed).length;
    final working = _saved != null;
    final extras = [
      if (lib.reads > 0) plural(lib.reads, 'leitura', 'leituras'),
      if (lib.notes > 0) plural(lib.notes, 'anotação', 'anotações'),
      if (lib.tags.length case final t when t > 0) plural(t, 'tag', 'tags'),
      if (lib.favorites case final f when f > 0) plural(f, 'favorito', 'favoritos'),
      if (lib.collections.length case final c when c > 0) plural(c, 'coleção', 'coleções'),
      if (lib.yearGoals.isNotEmpty)
        '${lib.yearGoals.length == 1 ? 'a meta' : 'as metas'} de ${_and([for (final y in lib.yearGoals.keys.toList()..sort()) '$y'])}',
    ];
    final remarks = [
      if (guessed > 0)
        guessed == n
            ? 'O arquivo não diz o idioma dos livros: ele foi deduzido do ISBN.'
            : 'O arquivo não diz o idioma de ${plural(guessed, 'livro', 'livros')}: ele foi deduzido do ISBN.',
      ...lib.remarks,
    ];
    final action = fresh > 0
        ? 'Trazer ${plural(fresh, 'livro', 'livros')}'
        : known > 0 && _complete
            ? 'Completar ${plural(known, 'livro', 'livros')}'
            : 'Nada de novo neste arquivo';

    return Scaffold(
      appBar: ClothBar(title: const Text('Conferir')),
      body: AbsorbPointer(
        absorbing: working,
        child: ListView(padding: EdgeInsets.only(top: 18, bottom: bottomGap(context, 24)), children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18),
            child: Text(
                lib.source == IncomingSource.sheet
                    ? '${plural(n, 'livro', 'livros')} na planilha'
                    : '${plural(n, 'livro veio', 'livros vieram')} ${lib.source == IncomingSource.biblioteca ? 'da' : 'do'} ${lib.source.label}',
                style: _head(context, 27)),
          ),
          const SizedBox(height: 16),
          SpineStrip(_shelf, more: n - _shelf.length),
          const SizedBox(height: 18),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              SoftCard(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  for (final (st, one, many) in const [
                    (BookStatus.done, 'lido', 'lidos'),
                    (BookStatus.reading, 'em leitura', 'em leitura'),
                    (BookStatus.paused, 'pausado', 'pausados'),
                    (BookStatus.gaveUp, 'abandonado', 'abandonados'),
                    (BookStatus.notStarted, 'por começar', 'por começar'),
                    (BookStatus.wishlist, 'marcado “quero ler”', 'marcados “quero ler”'),
                  ])
                    if (by[st] case final k?) _Count(k, k == 1 ? one : many, width: 14.0 * '$n'.length),
                  if (extras.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Text('Junto com eles: ${_and(extras)}.', style: muted),
                  ],
                ]),
              ),
              const SizedBox(height: 12),
              SoftCard(
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  ShareBar(parts: [for (final e in byLang) (languageColor(e.key, dark: p.dark), e.value.toDouble())]),
                  const SizedBox(height: 12),
                  Wrap(spacing: 16, runSpacing: 6, children: [
                    for (final e in byLang)
                      Row(mainAxisSize: MainAxisSize.min, children: [
                        LanguageDot(e.key, size: 10),
                        const SizedBox(width: 6),
                        Flexible(child: Text('${languageLabel(e.key)}: ${e.value}', style: TextStyle(fontSize: 14, color: p.text))),
                      ]),
                  ]),
                ]),
              ),
              if (_plan.editions.isNotEmpty) ...[
                const SizedBox(height: 12),
                SoftCard(
                  padding: EdgeInsets.zero,
                  child: SwitchListTile(
                    contentPadding: const EdgeInsets.fromLTRB(18, 8, 14, 8),
                    title: Text(_plan.editions.length == 1 ? 'Juntar com a edição daqui' : 'Juntar com as edições daqui'),
                    subtitle: Text('${_titles([for (final b in _plan.editions.keys) b.title])} já ${_plan.editions.length == 1 ? 'está' : 'estão'} '
                        'na biblioteca com outro ISBN. Juntar leva para lá as leituras, a nota e as anotações, sem repetir o livro.'),
                    value: _join,
                    onChanged: (v) => setState(() {
                      _join = v;
                      _plan = _planned();
                    }),
                  ),
                ),
              ],
              if (known > 0) ...[
                const SizedBox(height: 12),
                SoftCard(
                  padding: EdgeInsets.zero,
                  child: SwitchListTile(
                    contentPadding: const EdgeInsets.fromLTRB(18, 8, 14, 8),
                    title: Text(known == 1 ? 'Completar o que já está aqui' : 'Completar os $known que já estão aqui'),
                    subtitle: const Text('Recebem as leituras, a nota, as anotações e os dados que faltam. O que você já preencheu não muda.'),
                    value: _complete,
                    onChanged: (v) => setState(() => _complete = v),
                  ),
                ),
              ],
              if (lib.books.where((b) => b.wishedOnly).length case final w when w > 0) ...[
                const SizedBox(height: 12),
                SoftCard(
                  padding: const EdgeInsets.fromLTRB(18, 14, 18, 8),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(w == 1 ? 'O livro marcado “quero ler”' : 'Os $w marcados “quero ler”', style: _head(context, 18)),
                    RadioGroup<bool>(
                      groupValue: _owned,
                      onChanged: (v) => setState(() => _owned = v!),
                      child: Column(children: [
                        for (final (v, label) in [
                          (false, 'Ainda não tenho'),
                          (true, 'Já tenho: ${w == 1 ? 'entra' : 'entram'} também no meu acervo'),
                        ])
                          RadioListTile(value: v, dense: true, contentPadding: EdgeInsets.zero, title: Text(label, style: const TextStyle(fontSize: 15))),
                      ]),
                    ),
                  ]),
                ),
              ],
              if (remarks.isNotEmpty) ...[
                const SizedBox(height: 18),
                for (final r in remarks)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
                    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Padding(padding: const EdgeInsets.only(top: 1), child: Icon(Icons.info_outline, size: 18, color: p.muted)),
                      const SizedBox(width: 8),
                      Expanded(child: Text(r, style: muted)),
                    ]),
                  ),
              ],
            ]),
          ),
        ]),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
          child: working
              ? Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Text('Gravando $_saved de $n', textAlign: TextAlign.center, style: TextStyle(color: p.text)),
                  const SizedBox(height: 10),
                  LinearProgressIndicator(value: n == 0 ? null : _saved! / n, minHeight: 6, borderRadius: BorderRadius.circular(3)),
                  const SizedBox(height: 8),
                ])
              : FilledButton(onPressed: fresh > 0 || (known > 0 && _complete) ? _run : null, child: Text(action)),
        ),
      ),
    );
  }

  // ── depois ───────────────────────────────────────────────────────────────

  Widget _result(BuildContext context, ImportReport r) {
    final p = context.pal;
    final s = context.watch<LibraryStore>().snap;
    final books = [for (final id in [...r.added, ...r.completed].take(80)) ?s.book(id)];
    final progress = context.watch<CatchUp>().progress;
    final body = TextStyle(color: p.text, fontSize: 15.5, height: 1.45);
    final came = [
      if (r.reads > 0) plural(r.reads, 'leitura', 'leituras'),
      if (r.notes > 0) plural(r.notes, 'anotação', 'anotações'),
    ];
    return PopScope(
      child: Scaffold(
        appBar: ClothBar(title: const Text('Biblioteca trazida')),
        body: ListView(padding: EdgeInsets.only(top: 18, bottom: bottomGap(context, 24)), children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18),
            child: Text(
              r.added.isNotEmpty
                  ? plural(r.added.length, 'livro chegou', 'livros chegaram')
                  : r.completed.isNotEmpty
                      ? plural(r.completed.length, 'livro ficou mais completo', 'livros ficaram mais completos')
                      : 'Não havia nada de novo',
              style: _head(context, 27),
            ),
          ),
          if (books.isNotEmpty) ...[
            const SizedBox(height: 16),
            SpineStrip(
              books,
              more: r.added.length + r.completed.length - books.length,
              onTap: (b) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => BookDetailPage(bookId: b.id))),
            ),
          ],
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 0),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if (came.isNotEmpty) Text('Vieram também ${_and(came)}.', style: body),
              if (r.added.isNotEmpty && r.completed.isNotEmpty)
                Text('${plural(r.completed.length, 'livro que já estava aqui foi completado', 'livros que já estavam aqui foram completados')}.', style: body),
              if (progress != null) ...[
                const SizedBox(height: 18),
                Text('Buscando capas e dados: ${progress.done} de ${progress.total}', style: TextStyle(color: p.text, fontWeight: FontWeight.w600)),
                const SizedBox(height: 8),
                LinearProgressIndicator(
                    value: progress.total == 0 ? null : progress.done / progress.total, minHeight: 6, borderRadius: BorderRadius.circular(3)),
                const SizedBox(height: 8),
                Text('Pode sair desta tela: a busca continua, e recomeça de onde parou se o app for fechado.',
                    style: TextStyle(color: p.muted, fontSize: 13.5, height: 1.4)),
              ],
              if (progress == null && _waiting > 0) ...[
                const SizedBox(height: 12),
                Text(
                    '${_waiting == 1 ? 'Um livro ainda espera' : '$_waiting livros ainda esperam'} capa ou dados. '
                    'O app volta a procurar quando houver internet.',
                    style: TextStyle(color: p.muted, fontSize: 14, height: 1.4)),
              ],
              const SizedBox(height: 24),
              FilledButton(
                onPressed: () {
                  final launch = context.read<LaunchActions?>();
                  Navigator.of(context).popUntil((route) => route.isFirst);
                  launch?.open('library');
                },
                child: const Text('Ver a biblioteca'),
              ),
              if (r.added.isNotEmpty || r.completed.isNotEmpty) ...[
                const SizedBox(height: 8),
                TextButton(onPressed: _undo, child: const Text('Desfazer')),
              ],
            ]),
          ),
        ]),
      ),
    );
  }
}

/// Os primeiros títulos e quantos mais: "Emma, Drácula e mais 3".
String _titles(List<String> l) => _and(l.length <= 3 ? l : [...l.take(2), 'mais ${l.length - 2}']);

/// "a, b e c".
String _and(List<String> l) => l.length < 2 ? l.join() : '${l.sublist(0, l.length - 1).join(', ')} e ${l.last}';

/// "  201  lidos": os números alinhados pela direita, como numa ficha.
class _Count extends StatelessWidget {
  final int n;
  final String label;
  final double width;
  const _Count(this.n, this.label, {required this.width});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
          ConstrainedBox(
            constraints: BoxConstraints(minWidth: width),
            child: Text(number(n),
                textAlign: TextAlign.right,
                style: context.display(TextStyle(fontSize: 23, height: 1.25, fontWeight: FontWeight.w600, color: context.pal.text))),
          ),
          const SizedBox(width: 12),
          Expanded(child: Text(label, style: TextStyle(fontSize: 16, color: context.pal.text))),
        ]),
      );
}
