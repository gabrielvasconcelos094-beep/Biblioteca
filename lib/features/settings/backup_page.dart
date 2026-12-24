import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/cloth.dart';
import '../../core/text.dart';
import '../../core/theme.dart';
import '../../core/when.dart';
import '../../core/widgets.dart';
import '../../data/library_store.dart';
import '../../services/auto_backup.dart';
import '../../services/backup.dart';
import '../../services/device.dart';
import '../../services/lock.dart';
import '../stats/charts.dart' show decimal;
import 'files.dart';

String _size(int bytes) => bytes < 1 << 20 ? '${(bytes / 1024).ceil()} kB' : '${decimal(bytes / (1 << 20))} MB';

/// Troca tudo o que há aqui pelo conteúdo de [content], com confirmação e uma
/// cópia de segurança antes. Verdadeiro se restaurou.
Future<bool> restoreBackup(BuildContext context, BackupContent content) async {
  final store = context.read<LibraryStore>();
  final auto = context.read<AutoBackup>();
  final here = store.snap.books.length, there = content.books;
  final from = content.exportedAt == null ? '' : ' de ${dayName(content.exportedAt!)}';
  final ok = here == 0 ||
      await confirmDialog(
        context,
        'Voltar à cópia$from?',
        'Ela tem ${plural(there, 'livro', 'livros')}; aqui há $here. Tudo o que está no app é trocado pelo que está nela. '
            'Antes, o app guarda uma cópia do que há agora, para você poder voltar atrás.',
        ok: 'Restaurar',
      );
  if (!ok || !context.mounted) return false;
  final messenger = ScaffoldMessenger.of(context);
  final nav = Navigator.of(context, rootNavigator: true);
  showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => const PopScope(
      canPop: false,
      child: AlertDialog(
        content: Row(children: [
          CircularProgressIndicator(),
          SizedBox(width: 20),
          Expanded(child: Text('Restaurando a biblioteca')),
        ]),
      ),
    ),
  );
  try {
    await auto.restore(content);
    messenger.showSnackBar(SnackBar(content: Text('Biblioteca restaurada: ${plural(there, 'livro', 'livros')}.')));
    return true;
  } on Object {
    messenger.showSnackBar(const SnackBar(content: Text('Não deu para restaurar esta cópia. Nada foi alterado.')));
    return false;
  } finally {
    nav.pop();
  }
}

class BackupPage extends StatefulWidget {
  final DateTime? now;
  const BackupPage({super.key, this.now});
  @override
  State<BackupPage> createState() => _BackupPageState();
}

class _BackupPageState extends State<BackupPage> {
  late final AutoBackup _auto = context.read<AutoBackup>();
  List<SavedBackup>? _saved;

  @override
  void initState() {
    super.initState();
    _auto.addListener(_load);
    _load();
  }

  @override
  void dispose() {
    _auto.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    final l = await _auto.list();
    if (mounted) setState(() => _saved = l);
  }

  Future<void> _now() async {
    try {
      final b = await _auto.save();
      if (mounted) toast(context, b == null ? 'Ainda não há livros para guardar.' : 'Cópia feita: ${plural(b.books, 'livro', 'livros')}, ${_size(b.bytes)}.');
    } on Object {
      if (mounted) toast(context, 'Não deu para fazer a cópia. Veja se há espaço livre no aparelho.');
    }
  }

  /// Até o Android 9 é preciso permitir; as próximas cópias já vão sozinhas.
  Future<void> _toDownloads() async {
    if (await LockGate.whileExternal(Device.askStorage)) {
      await _now();
    } else if (mounted) {
      toast(context, 'Sem acesso aos arquivos, a cópia continua só na pasta do app.');
    }
  }

  Future<void> _send([SavedBackup? which]) async {
    try {
      final b = which ?? await _auto.save();
      if (b == null) {
        if (mounted) toast(context, 'Ainda não há livros para guardar.');
        return;
      }
      if (await shareFile(b.file, subject: 'Cópia da Biblioteca')) await _auto.markSent();
    } on Object {
      if (mounted) toast(context, 'Não deu para enviar a cópia.');
    }
  }

  Future<void> _open(Future<Uint8List?> Function() read) async {
    try {
      final bytes = await read();
      if (bytes == null) return;
      final content = await BackupService.open(bytes);
      if (mounted) await restoreBackup(context, content);
    } on FormatException catch (e) {
      if (mounted) toast(context, e.message);
    } on Object {
      if (mounted) toast(context, 'Não deu para ler o arquivo.');
    }
  }

  Future<void> _delete(SavedBackup b) async {
    final ok = await confirmDialog(context, 'Apagar esta cópia?', 'A cópia de ${momentName(b.at, now: widget.now)} sai da pasta do app.', ok: 'Apagar');
    if (ok) await _auto.delete(b);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    context.watch<LibraryStore>();
    final auto = context.watch<AutoBackup>();
    final last = auto.last, sent = auto.lastSent, saved = _saved ?? const <SavedBackup>[];
    final muted = TextStyle(color: p.muted, fontSize: 14, height: 1.4);
    Widget title(String t) => Text(t, style: context.display(TextStyle(fontSize: 21, height: 1.2, fontWeight: FontWeight.w600, color: p.text)));

    return Scaffold(
      appBar: ClothBar(title: const Text('Cópia de segurança')),
      body: ListView(padding: EdgeInsets.fromLTRB(16, 14, 16, bottomGap(context, 32)), children: [
        SoftCard(
          padding: const EdgeInsets.fromLTRB(18, 18, 18, 8),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            title(last == null ? 'Ainda não há nenhuma cópia' : 'Última cópia: ${momentName(last, now: widget.now)}'),
            const SizedBox(height: 6),
            Text(
              last == null
                  ? 'A cópia leva os livros com as capas, as leituras, as notas e as estantes.'
                  : auto.inDownloads
                      ? 'Está na pasta Downloads/Biblioteca, que continua no aparelho mesmo sem o app.'
                      : 'Está na pasta do app, que é apagada se ele for desinstalado.',
              style: muted,
            ),
            if (last != null && !auto.inDownloads)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  style: TextButton.styleFrom(padding: EdgeInsets.zero),
                  onPressed: auto.running ? null : _toDownloads,
                  child: const Text('Guardar também em Downloads'),
                ),
              ),
            const SizedBox(height: 14),
            FilledButton.icon(
              onPressed: auto.running ? null : _now,
              icon: auto.running
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.save_alt),
              label: Text(auto.running ? 'Fazendo a cópia' : 'Fazer uma cópia agora'),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Fazer sozinho'),
              subtitle: const Text('Uma cópia por dia em que algo mudou. Ficam as três últimas.'),
              value: auto.enabled,
              onChanged: auto.setEnabled,
            ),
          ]),
        ),
        const SizedBox(height: 14),
        SoftCard(
          padding: const EdgeInsets.fromLTRB(18, 18, 18, 18),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            title('Guarde uma fora do aparelho'),
            const SizedBox(height: 6),
            Text(
              'Se o celular se perder, as cópias que estão nele vão junto. Mande uma para o Drive ou para o seu e-mail. '
              '${sent == null ? 'Nenhuma foi enviada ainda.' : 'A última foi enviada ${dayName(sent, now: widget.now).startsWith(RegExp(r'\d')) ? 'em ' : ''}${dayName(sent, now: widget.now)}.'}',
              style: muted,
            ),
            const SizedBox(height: 14),
            OutlinedButton.icon(onPressed: auto.running ? null : _send, icon: const Icon(Icons.ios_share), label: const Text('Enviar uma cópia')),
          ]),
        ),
        const SizedBox(height: 22),
        Padding(padding: const EdgeInsets.fromLTRB(4, 0, 4, 8), child: title('Voltar a uma cópia')),
        if (saved.isNotEmpty)
          SoftCard(
            padding: EdgeInsets.zero,
            child: Column(children: [
              for (final b in saved)
                ListTile(
                  title: Text(toSentence(momentName(b.at, now: widget.now))),
                  subtitle: Text(
                      '${b.beforeRestore ? 'O que havia antes da última restauração: ' : ''}${plural(b.books, 'livro', 'livros')}, ${_size(b.bytes)}'),
                  onTap: () => _open(b.file.readAsBytes),
                  trailing: PopupMenuButton<String>(
                    tooltip: 'Opções da cópia',
                    onSelected: (v) => switch (v) { 'restore' => _open(b.file.readAsBytes), 'send' => _send(b), _ => _delete(b) },
                    itemBuilder: (_) => const [
                      PopupMenuItem(value: 'restore', child: Text('Restaurar')),
                      PopupMenuItem(value: 'send', child: Text('Enviar')),
                      PopupMenuItem(value: 'delete', child: Text('Apagar')),
                    ],
                  ),
                ),
            ]),
          ),
        const SizedBox(height: 10),
        OutlinedButton.icon(
          onPressed: auto.running ? null : () => _open(pickFileBytes),
          icon: const Icon(Icons.folder_open),
          label: const Text('Escolher um arquivo'),
        ),
        const SizedBox(height: 14),
        Text('A senha de bloqueio nunca vai na cópia.', textAlign: TextAlign.center, style: muted),
      ]),
    );
  }
}
