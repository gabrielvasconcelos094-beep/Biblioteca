import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../data/app_database.dart';
import '../../services/import/open_file.dart' show decodeText;
import 'files.dart';

/// O caminho de ida e volta com qualquer IA: um pedido pronto, em partes, e a
/// resposta que volta por arquivo ou colada. O app não se conecta a nenhuma.
class AiExchange extends StatefulWidget {
  /// Os livros do pedido e quantos cabem em cada um.
  final List<BookRow> books;
  final int perRequest;

  /// Acima do primeiro passo; por exemplo, de que livros se trata.
  final Widget? choice;

  /// "os títulos e os autores de 12 livros sem país ou ano".
  final String about, fileName, subject;
  final String Function(List<BookRow>) request;

  /// Lê a resposta. Devolve o que deu errado, ou nulo.
  final Future<String?> Function(String text) onAnswer;
  const AiExchange({
    super.key,
    required this.books,
    required this.perRequest,
    this.choice,
    required this.about,
    required this.fileName,
    required this.subject,
    required this.request,
    required this.onAnswer,
  });
  @override
  State<AiExchange> createState() => _AiExchangeState();
}

class _AiExchangeState extends State<AiExchange> {
  int _part = 0;

  @override
  Widget build(BuildContext context) {
    final all = widget.books, size = widget.perRequest;
    final parts = (all.length / size).ceil();
    final part = math.max(0, math.min(_part, parts - 1));
    final books = all.skip(part * size).take(size).toList();
    return AiSteps(
      top: widget.choice,
      about: books.isEmpty ? 'Nenhum livro para pedir agora.' : 'Um texto com as instruções prontas e ${widget.about}. Anexe na conversa com a IA, ou cole.',
      fileName: widget.fileName,
      subject: widget.subject,
      text: books.isEmpty ? null : () => widget.request(books),
      onAnswer: widget.onAnswer,
      choice: parts < 2
          ? null
          : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('São ${all.length} livros, em pedidos de até $size', style: TextStyle(color: context.pal.muted, fontSize: 13)),
              const SizedBox(height: 6),
              Wrap(spacing: 8, runSpacing: 4, children: [
                for (var i = 0; i < parts; i++)
                  ChoiceChip(
                    label: Text('${i * size + 1} a ${math.min(all.length, (i + 1) * size)}'),
                    selected: i == part,
                    showCheckmark: false,
                    onSelected: (_) => setState(() => _part = i),
                  ),
              ]),
            ]),
    );
  }
}

/// Os dois passos: levar o pedido e trazer a resposta.
class AiSteps extends StatefulWidget {
  /// Acima do primeiro passo, e dentro dele.
  final Widget? top, choice;

  /// O que o pedido leva.
  final String about;
  final String fileName, subject;

  /// O pedido; nulo = ainda não há o que pedir.
  final String Function()? text;

  /// Lê a resposta. Devolve o que deu errado, ou nulo.
  final Future<String?> Function(String text) onAnswer;
  const AiSteps({
    super.key,
    this.top,
    this.choice,
    required this.about,
    required this.fileName,
    required this.subject,
    required this.text,
    required this.onAnswer,
  });
  @override
  State<AiSteps> createState() => _AiStepsState();
}

class _AiStepsState extends State<AiSteps> {
  String? _error;

  Future<void> _read(String text) async {
    final e = await widget.onAnswer(text);
    if (mounted) setState(() => _error = e);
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

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final request = widget.text;
    Widget step(int n, String title, List<Widget> children) => SoftCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('$n. $title', style: context.display(TextStyle(fontSize: 19, fontWeight: FontWeight.w600, color: p.text))),
            const SizedBox(height: 6),
            ...children,
          ]),
        );
    return ListView(padding: EdgeInsets.fromLTRB(16, 16, 16, bottomGap(context)), children: [
      Text(
          'Use a IA que você preferir. O Biblio prepara o pedido e lê a resposta, mas não se conecta a nenhuma: quem leva e traz é você. Nada é gravado sem a sua conferência.',
          style: TextStyle(color: p.text, height: 1.4)),
      const SizedBox(height: 16),
      ?widget.top,
      step(1, 'Leve o pedido', [
        Text(widget.about, style: TextStyle(color: p.muted, height: 1.4)),
        if (widget.choice case final c?) Padding(padding: const EdgeInsets.only(top: 12), child: c),
        const SizedBox(height: 14),
        FilledButton.icon(
          onPressed: request == null ? null : () async => shareFile(await fileToShare(widget.fileName, request()), subject: widget.subject),
          icon: const Icon(Icons.ios_share, size: 19),
          label: const Text('Compartilhar o arquivo'),
        ),
        const SizedBox(height: 4),
        TextButton(
          onPressed: request == null
              ? null
              : () async {
                  await Clipboard.setData(ClipboardData(text: request()));
                  if (context.mounted) toast(context, 'Pedido copiado. Cole na conversa com a IA.');
                },
          child: const Text('Copiar o texto'),
        ),
      ]),
      const SizedBox(height: 12),
      step(2, 'Traga a resposta', [
        Text('O arquivo que a IA devolver, ou o texto copiado da conversa.', style: TextStyle(color: p.muted, height: 1.4)),
        const SizedBox(height: 14),
        OutlinedButton.icon(onPressed: _file, icon: const Icon(Icons.file_open_outlined, size: 19), label: const Text('Escolher o arquivo')),
        const SizedBox(height: 8),
        OutlinedButton.icon(onPressed: _paste, icon: const Icon(Icons.content_paste, size: 19), label: const Text('Colar a resposta copiada')),
        if (_error != null) Padding(padding: const EdgeInsets.only(top: 12), child: Text(_error!, style: TextStyle(color: p.danger, height: 1.35))),
      ]),
    ]);
  }
}

/// Um trecho da conferência: título e o que fazer nele.
class CheckHead extends StatelessWidget {
  final String title, about;
  const CheckHead(this.title, this.about, {super.key});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 18, 4, 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: context.display(TextStyle(fontSize: 19, fontWeight: FontWeight.w600, color: context.pal.text))),
          const SizedBox(height: 2),
          Text(about, style: TextStyle(color: context.pal.muted, height: 1.35)),
        ]),
      );
}

/// "3 títulos não foram reconhecidos na sua biblioteca: A; B; C."
String unknownTitles(List<String> l) =>
    '${l.length == 1 ? 'Um título não foi reconhecido' : '${l.length} títulos não foram reconhecidos'} na sua biblioteca: ${l.take(5).join('; ')}${l.length > 5 ? '…' : '.'}';
