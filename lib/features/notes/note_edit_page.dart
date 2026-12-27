import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/cloth.dart';
import '../../core/photo.dart';
import '../../core/spelling.dart';
import '../../core/theme.dart';
import '../../core/undo.dart';
import '../../core/widgets.dart';
import '../../data/app_database.dart';
import '../../data/library_store.dart';
import '../../domain/review.dart';
import '../../domain/snapshot.dart';
import '../books/book_list_page.dart';
import 'note_tile.dart';
import 'photo_text_page.dart';

/// Escrever ou corrigir uma nota. Um texto novo que ficou pela metade (ligação,
/// bateria no fim, app fechado pelo Android enquanto a câmera estava aberta) volta
/// na próxima vez.
class NoteEditPage extends StatefulWidget {
  final int? bookId;
  final NoteRow? note;

  /// Página sugerida numa nota nova (onde a leitura está).
  final int? page;

  /// O tipo com que uma nota nova começa.
  final String kind;
  const NoteEditPage({super.key, this.bookId, this.note, this.page, this.kind = 'quote'});
  @override
  State<NoteEditPage> createState() => _NoteEditPageState();
}

class _NoteEditPageState extends State<NoteEditPage> with WidgetsBindingObserver {
  static const _draftKey = 'note_draft';
  final _body = TextEditingController(), _answer = TextEditingController(), _page = TextEditingController();
  final _bodyFocus = FocusNode();
  late final LibraryStore _store = context.read<LibraryStore>();
  String _kind = 'quote';
  int? _bookId;
  bool _saved = false;
  late String _start; // para saber se algo mudou
  late String _suggested; // a página, enquanto ninguém a mudou
  Timer? _draft;

  /// O rascunho guardado é desta nota.
  bool _drafted = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final n = widget.note;
    _kind = n?.kind ?? widget.kind;
    _bookId = n?.bookId ?? widget.bookId;
    if (n != null) {
      final q = _kind == 'question' ? splitQuestion(n.body) : null;
      _body.text = q?.question ?? n.body;
      _answer.text = q?.answer ?? '';
    }
    final page = n == null ? widget.page : n.page;
    _page.text = _suggested = (page ?? 0) > 0 ? '$page' : '';
    _start = _state;
    if (n == null) _restoreDraft();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _draft?.cancel();
    // Apagou tudo e saiu: não é um texto pela metade.
    if (_drafted && !_saved && _body.text.trim().isEmpty) unawaited(_store.removeSetting(_draftKey));
    _body.dispose();
    _answer.dispose();
    _page.dispose();
    _bodyFocus.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) unawaited(_keepDraft());
  }

  /// O rascunho também se guarda enquanto se escreve: o celular pode apagar no
  /// meio da frase.
  void _typed() {
    setState(() {});
    _draft?.cancel();
    _draft = Timer(const Duration(seconds: 2), _keepDraft);
  }

  String get _state => jsonEncode([_bookId, _kind, _body.text, _answer.text, _page.text]);
  bool get _changed => _state != _start && (_body.text.trim().isNotEmpty || widget.note != null);

  void _restoreDraft() {
    final raw = _store.setting(_draftKey);
    if (raw == null) return;
    try {
      final d = jsonDecode(raw) as Map<String, dynamic>;
      final book = d['b'] as int?;
      // Só volta se a nota é do mesmo livro (ou se ainda não se escolheu um).
      if (book != null && (_store.snap.book(book) == null || (widget.bookId != null && widget.bookId != book))) return;
      _bookId ??= book;
      _kind = d['k'] as String;
      _body.text = d['t'] as String;
      _answer.text = d['a'] as String;
      if ((d['p'] as String).isNotEmpty) _page.text = d['p'] as String;
      _drafted = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: const Text('Este texto tinha ficado pela metade.'),
          persist: false,
          action: SnackBarAction(
            label: 'Começar outro',
            onPressed: () {
              unawaited(_store.removeSetting(_draftKey));
              if (mounted) {
                setState(() {
                  _body.clear();
                  _answer.clear();
                });
              }
            },
          ),
        ));
      });
    } on Object {
      unawaited(_store.removeSetting(_draftKey));
    }
  }

  Future<void> _keepDraft() async {
    if (widget.note != null || _saved || _body.text.trim().isEmpty) return;
    _drafted = true;
    await _store.putSetting(_draftKey,
        jsonEncode({'b': _bookId, 'k': _kind, 't': _body.text, 'a': _answer.text, 'p': _page.text}));
  }

  Future<void> _save() async {
    final text = _body.text.trim();
    if (_bookId == null || text.isEmpty) {
      toast(context, _bookId == null ? 'Escolha o livro da nota.' : 'Escreva a nota.');
      return;
    }
    final body = _kind == 'question' ? joinQuestion(text, _answer.text) : text;
    final page = int.tryParse(_page.text.trim());
    _saved = true;
    final n = widget.note;
    if (n == null) {
      await _store.addNote(_bookId!, body, kind: _kind, page: page);
      await _store.removeSetting(_draftKey);
    } else {
      await _store.updateNote(n.id, body: body, kind: _kind, page: page);
    }
    if (mounted) Navigator.pop(context);
  }

  Future<void> _delete() async {
    final messenger = ScaffoldMessenger.of(context);
    final undo = await _store.deleteNote(widget.note!.id);
    _saved = true;
    if (!mounted) return;
    Navigator.pop(context);
    undoSnack(messenger, 'Nota apagada.', undo);
  }

  /// Outro livro. A página sugerida era a da leitura do anterior; a que a pessoa
  /// escreveu, ou a foto trouxe, fica.
  void _change(BookRow b) {
    final s = _store.snap;
    setState(() {
      if (b.id != _bookId && _page.text == _suggested) {
        final page = s.statusOf(b) == BookStatus.reading ? s.currentPage(b) : 0;
        _page.text = _suggested = page > 0 ? '$page' : '';
      }
      _bookId = b.id;
    });
  }

  Future<void> _fromPhoto(ImageSource src) async {
    await _keepDraft(); // o Android pode fechar o app enquanto a câmera está aberta
    if (!mounted) return;
    final r = await passageFromPhoto(context, src);
    if (r == null || !mounted) return;
    setState(() {
      final had = _body.text.trimRight();
      _body.text = had.isEmpty ? r.text : '$had\n${r.text}';
      _body.selection = TextSelection.collapsed(offset: _body.text.length);
      if (r.page != null) _page.text = '${r.page}';
    });
    _typed();
  }

  Future<void> _leave() async {
    final what = widget.note == null ? 'Descartar esta nota?' : 'Descartar as mudanças?';
    if (!await confirmDialog(context, what, 'O que você escreveu não será guardado.', ok: 'Descartar')) return;
    _saved = true;
    if (widget.note == null) await _store.removeSetting(_draftKey);
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final s = context.watch<LibraryStore>().snap;
    final book = _bookId == null ? null : s.book(_bookId!);
    final question = _kind == 'question';
    Widget field(TextEditingController c, String hint, {int lines = 5, FocusNode? focus}) => Spelled(
          text: c,
          // Um trecho costuma estar no idioma do livro; o que a pessoa escreve, no dela.
          languages: _kind == 'quote' ? [?book?.languageCode, null] : [null, ?book?.languageCode],
          builder: (context, spelling) => TextField(
            controller: c,
            focusNode: focus,
            minLines: lines,
            maxLines: null,
            textCapitalization: TextCapitalization.sentences,
            onChanged: (_) => _typed(),
            spellCheckConfiguration: spelling,
            style: noteStyle(context, _kind, 18),
            decoration: InputDecoration(
              hintText: hint,
              hintMaxLines: 3,
              filled: false,
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              contentPadding: EdgeInsets.zero,
            ),
          ),
        );

    return PopScope(
      canPop: _saved || !_changed,
      onPopInvokedWithResult: (did, _) {
        if (!did) _leave();
      },
      child: Scaffold(
        appBar: ClothBar(
          title: Text(widget.note == null ? 'Nova nota' : 'Editar nota'),
          actions: [
            if (widget.note != null) IconButton(tooltip: 'Apagar a nota', icon: const Icon(Icons.delete_outline), onPressed: _delete),
            TextButton(
              onPressed: _save,
              child: Text('Guardar', style: TextStyle(color: Theme.of(context).appBarTheme.foregroundColor, fontWeight: FontWeight.w700)),
            ),
            const SizedBox(width: 4),
          ],
        ),
        body: ListView(padding: EdgeInsets.fromLTRB(16, 14, 16, bottomGap(context, 28)), children: [
          SoftCard(
            padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
            onTap: widget.note != null
                ? null
                : () async {
                    final b = await pickBook(context, title: 'De qual livro?');
                    if (b != null) _change(b);
                  },
            child: Row(children: [
              if (book != null) CoverImage(book, width: 34, radius: 3) else Icon(Icons.menu_book, color: p.muted),
              const SizedBox(width: 12),
              Expanded(
                child: Text(book?.title ?? 'Escolher o livro',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: context.display(TextStyle(fontSize: 16.5, fontWeight: FontWeight.w600, color: p.text))),
              ),
              if (widget.note == null) Icon(Icons.expand_more, color: p.muted),
            ]),
          ),
          const SizedBox(height: 14),
          Wrap(spacing: 8, runSpacing: 4, children: [
            for (final e in kNoteKinds.entries)
              ChoiceChip(
                avatar: Icon(e.value.$1, size: 18, color: _kind == e.key ? null : p.muted),
                showCheckmark: false,
                label: Text(e.value.$2),
                selected: _kind == e.key,
                onSelected: (_) => setState(() => _kind = e.key),
              ),
          ]),
          const SizedBox(height: 10),
          SoftCard(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              field(
                  _body,
                  switch (_kind) {
                    'quote' => 'O trecho que você quer lembrar',
                    'question' => 'O que você quer se perguntar mais tarde?',
                    'memory' => 'O que este livro traz de volta: um lugar, alguém, um dia',
                    'summary' => 'O livro em poucas palavras, do seu jeito',
                    'review' => 'O que você achou do livro, e por quê',
                    _ => 'O que isso fez você pensar?',
                  },
                  lines: question ? 2 : 5,
                  focus: _bodyFocus),
              if (question) ...[
                Divider(height: 24, color: p.muted.withValues(alpha: .35)),
                field(_answer, 'A resposta, que só aparece quando você pedir', lines: 3),
              ],
              if (_kind == 'quote')
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Wrap(spacing: 4, children: [
                    TextButton.icon(
                      onPressed: () => _fromPhoto(ImageSource.camera),
                      icon: const Icon(Icons.photo_camera_outlined, size: 20),
                      label: const Text('Fotografar'),
                    ),
                    TextButton.icon(
                      onPressed: () => _fromPhoto(ImageSource.gallery),
                      icon: const Icon(Icons.photo_library_outlined, size: 20),
                      label: const Text('Usar uma foto'),
                    ),
                  ]),
                ),
            ]),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _page,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(5)],
            decoration: const InputDecoration(labelText: 'Página', hintText: 'Se quiser'),
          ),
        ]),
      ),
    );
  }
}
