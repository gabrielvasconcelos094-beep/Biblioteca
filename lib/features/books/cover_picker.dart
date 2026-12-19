import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:isbn_core/isbn_core.dart';
import 'package:provider/provider.dart';

import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../data/app_database.dart';
import '../../data/book_repository.dart';
import '../../data/cover_store.dart';
import '../../data/library_store.dart';
import '../../services/lock.dart';
import '../add_book/add_book_flow.dart';

/// Resultado da escolha: uma capa nova, ou `cover == null` = tirar a capa.
class CoverPick {
  final CoverImageData? cover;
  const CoverPick(this.cover);
  bool get remove => cover == null;
}

typedef CoverUrlsLoader = Future<List<String>> Function();
typedef CoverGroupsLoader = Future<List<List<String>>> Function();

/// Folha "Capa do livro": capas desta edição (todas as fontes, já validadas),
/// capas de outras edições (pelo título) e as opções manuais — fotografar,
/// galeria, link — além de tirar a capa.
Future<CoverPick?> showCoverPicker(
  BuildContext context, {
  required String title,
  CoverUrlsLoader? edition,
  CoverGroupsLoader? others,
  bool hasCover = false,
}) =>
    showModalBottomSheet<CoverPick>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (_) => CoverPickerSheet(title: title, edition: edition, others: others, hasCover: hasCover),
    );

/// Troca a capa de um livro já cadastrado (detalhe e edição).
Future<void> changeBookCover(BuildContext context, BookRow book) async {
  final flow = context.read<AddBookFlow>();
  final store = context.read<LibraryStore>();
  final isbn = switch (book.isbn13 == null ? null : parseManual(book.isbn13!)) {
    IsbnAccepted(:final isbn) => isbn,
    _ => null,
  };
  final authors = BookRepository.decodeList(book.authors);
  final pick = await showCoverPicker(
    context,
    title: book.title,
    edition: isbn == null ? null : () => flow.editionCoverUrls(isbn),
    others: () => flow.otherEditionCovers(book.title, authors.isEmpty ? null : authors.first),
    hasCover: book.coverFile != null,
  );
  if (pick == null) return;
  await store.setCover(book.id, pick.cover);
  if (context.mounted) toast(context, pick.remove ? 'Capa removida' : 'Capa atualizada');
}

class CoverPickerSheet extends StatefulWidget {
  final String title;
  final CoverUrlsLoader? edition;
  final CoverGroupsLoader? others;
  final bool hasCover;
  const CoverPickerSheet({super.key, required this.title, this.edition, this.others, this.hasCover = false});
  @override
  State<CoverPickerSheet> createState() => _CoverPickerSheetState();
}

class _CoverPickerSheetState extends State<CoverPickerSheet> {
  List<CoverImageData>? _edition;
  List<CoverImageData>? _others;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    final covers = context.read<CoverStore>();
    if (widget.edition != null) {
      unawaited(() async {
        List<CoverImageData> r;
        try {
          r = await covers.fetchAll(await widget.edition!());
        } on Object {
          r = const [];
        }
        if (mounted) setState(() => _edition = r);
      }());
    }
    if (widget.others != null) {
      unawaited(() async {
        final found = <CoverImageData>[];
        try {
          final groups = await widget.others!();
          final all = await Future.wait([for (final g in groups) covers.fetchFirst(g)]);
          final seen = <String>{};
          for (final c in all) {
            if (c != null && seen.add(c.fingerprint)) found.add(c);
          }
        } on Object {/* sem rede */}
        if (mounted) setState(() => _others = found);
      }());
    }
  }

  Future<void> _fromDevice(ImageSource src) async {
    final camera = src == ImageSource.camera;
    XFile? f;
    try {
      f = await LockGate.whileExternal(
          () => ImagePicker().pickImage(source: src, maxWidth: 2400, maxHeight: 2400, imageQuality: 92));
    } on PlatformException catch (e) {
      if (mounted) {
        toast(
            context,
            e.code == 'camera_access_denied'
                ? 'Sem permissão para a câmera. Libere nas configurações do Android.'
                : 'Não foi possível abrir ${camera ? 'a câmera' : 'a galeria'}.');
      }
      return;
    }
    if (f == null || !mounted) return;
    setState(() => _busy = true);
    final bytes = await f.readAsBytes();
    if (!mounted) return;
    setState(() => _busy = false);
    final result = await Navigator.of(context).push<CoverImageData>(
      MaterialPageRoute(fullscreenDialog: true, builder: (_) => CoverCropPage(bytes: bytes)),
    );
    if (result != null && mounted) Navigator.pop(context, CoverPick(result));
  }

  Future<void> _fromLink() async {
    final url = await showDialog<String>(context: context, builder: (_) => const _LinkDialog());
    if (url == null || url.trim().isEmpty || !mounted) return;
    setState(() => _busy = true);
    final c = await context.read<CoverStore>().fetch(url.trim(), strictRatio: false);
    if (!mounted) return;
    setState(() => _busy = false);
    if (c == null) {
      toast(context, 'Esse link não abriu uma imagem. Use o endereço direto da imagem (.jpg, .png…).');
      return;
    }
    Navigator.pop(context, CoverPick(c));
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final editionPrints = {for (final c in _edition ?? const <CoverImageData>[]) c.fingerprint};
    final others = _others?.where((c) => !editionPrints.contains(c.fingerprint)).toList();
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
      child: SingleChildScrollView(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          Center(
            child: Container(
                width: 44, height: 4, decoration: BoxDecoration(color: context.pal.muted.withValues(alpha: .5), borderRadius: BorderRadius.circular(2))),
          ),
          const SizedBox(height: 14),
          Text('Capa do livro',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800, color: p.text)),
          const SizedBox(height: 2),
          Text(widget.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: p.muted)),
          if (_busy) const Padding(padding: EdgeInsets.only(top: 10), child: LinearProgressIndicator()),
          if (widget.edition != null)
            _CandidateRow(
              label: 'Desta edição',
              items: _edition,
              loading: 'Procurando no Google Books, Open Library e Amazon…',
              empty: 'Nenhuma fonte tem a capa desta edição.',
              onPick: (c) => Navigator.pop(context, CoverPick(c)),
            ),
          if (widget.others != null)
            _CandidateRow(
              label: 'Outras edições',
              items: others,
              loading: 'Procurando pelo título…',
              empty: 'Nada encontrado pelo título.',
              onPick: (c) => Navigator.pop(context, CoverPick(c)),
            ),
          const SizedBox(height: 18),
          Text('Ou use a sua', style: TextStyle(fontWeight: FontWeight.w700, color: p.text)),
          const SizedBox(height: 8),
          SoftCard(
            padding: EdgeInsets.zero,
            child: Column(children: [
              _Action(
                icon: Icons.photo_camera_outlined,
                title: 'Fotografar a capa',
                subtitle: 'Enquadre e recorte em seguida',
                onTap: _busy ? null : () => _fromDevice(ImageSource.camera),
              ),
              const Divider(height: 1, indent: 56),
              _Action(
                icon: Icons.photo_library_outlined,
                title: 'Escolher da galeria',
                subtitle: 'Foto, captura de tela ou imagem salva',
                onTap: _busy ? null : () => _fromDevice(ImageSource.gallery),
              ),
              const Divider(height: 1, indent: 56),
              _Action(
                icon: Icons.link,
                title: 'Colar link de imagem',
                subtitle: 'Endereço direto de uma imagem da internet',
                onTap: _busy ? null : _fromLink,
              ),
              if (widget.hasCover) ...[
                const Divider(height: 1, indent: 56),
                _Action(
                  icon: Icons.hide_image_outlined,
                  title: 'Tirar a capa',
                  danger: true,
                  onTap: _busy ? null : () => Navigator.pop(context, const CoverPick(null)),
                ),
              ],
            ]),
          ),
        ]),
      ),
    );
  }
}

class _Action extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback? onTap;
  final bool danger;
  const _Action({required this.icon, required this.title, this.subtitle, this.onTap, this.danger = false});
  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final color = danger ? const Color(0xFFB3261E) : p.primary;
    return ListTile(
      leading: Icon(icon, color: color),
      title: Text(title, style: TextStyle(fontWeight: FontWeight.w600, color: danger ? color : p.text)),
      subtitle: subtitle == null ? null : Text(subtitle!, style: TextStyle(color: p.muted, fontSize: 12.5)),
      onTap: onTap,
    );
  }
}

/// Fileira horizontal de capas candidatas (com fonte e resolução).
class _CandidateRow extends StatelessWidget {
  final String label;
  final List<CoverImageData>? items;
  final String loading;
  final String empty;
  final ValueChanged<CoverImageData> onPick;
  const _CandidateRow(
      {required this.label, required this.items, required this.loading, required this.empty, required this.onPick});

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final list = items;
    return Padding(
      padding: const EdgeInsets.only(top: 18),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Text(label, style: TextStyle(fontWeight: FontWeight.w700, color: p.text)),
          if (list != null && list.isNotEmpty) ...[
            const SizedBox(width: 6),
            Text('${list.length}', style: TextStyle(color: p.muted)),
          ],
        ]),
        const SizedBox(height: 8),
        if (list == null)
          Row(children: [
            const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
            const SizedBox(width: 10),
            Expanded(child: Text(loading, style: TextStyle(color: p.muted, fontSize: 13))),
          ])
        else if (list.isEmpty)
          Text(empty, style: TextStyle(color: p.muted, fontSize: 13))
        else
          SizedBox(
            height: 176,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: list.length,
              separatorBuilder: (_, _) => const SizedBox(width: 12),
              itemBuilder: (_, i) => _Candidate(list[i], onTap: () => onPick(list[i])),
            ),
          ),
      ]),
    );
  }
}

class _Candidate extends StatelessWidget {
  final CoverImageData c;
  final VoidCallback onTap;
  const _Candidate(this.c, {required this.onTap});
  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final small = c.height < 260;
    return Semantics(
      button: true,
      label: 'Usar capa de ${c.sourceLabel}',
      child: GestureDetector(
        onTap: onTap,
        child: SizedBox(
          width: 96,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(8),
                boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 6, offset: Offset(0, 3))],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: Image.memory(c.bytes, width: 96, height: 136, fit: BoxFit.cover, gaplessPlayback: true),
              ),
            ),
            const SizedBox(height: 6),
            Text(c.sourceLabel,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: p.text)),
            Text(small ? '${c.width}×${c.height} · pequena' : '${c.width}×${c.height}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 10.5, color: small ? const Color(0xFFB26A00) : p.muted)),
          ]),
        ),
      ),
    );
  }
}

class _LinkDialog extends StatefulWidget {
  const _LinkDialog();
  @override
  State<_LinkDialog> createState() => _LinkDialogState();
}

class _LinkDialogState extends State<_LinkDialog> {
  final _c = TextEditingController();
  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Link da imagem'),
        content: TextField(
          controller: _c,
          autofocus: true,
          keyboardType: TextInputType.url,
          decoration: InputDecoration(
            hintText: 'https://…',
            helperText: 'Toque e segure a imagem no navegador › Copiar endereço',
            helperMaxLines: 2,
            suffixIcon: IconButton(
              tooltip: 'Colar',
              icon: const Icon(Icons.content_paste),
              onPressed: () async {
                final d = await Clipboard.getData(Clipboard.kTextPlain);
                if (d?.text != null) _c.text = d!.text!.trim();
              },
            ),
          ),
          onSubmitted: (v) => Navigator.pop(context, v),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(context, _c.text), child: const Text('Usar')),
        ],
      );
}

/// Recorte da foto no formato de capa (2:3): arrastar e pinçar para enquadrar.
/// "Imagem inteira" mantém a imagem como está (útil para capturas de tela).
class CoverCropPage extends StatefulWidget {
  final Uint8List bytes;
  const CoverCropPage({super.key, required this.bytes});
  @override
  State<CoverCropPage> createState() => _CoverCropPageState();
}

class _CoverCropPageState extends State<CoverCropPage> {
  final _tc = TransformationController();
  Size? _image;
  Size? _laidFor;
  late Size _frame;
  late Size _child;
  bool _saving = false;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    unawaited(() async {
      try {
        // Mesmo decodificador da exibição: dimensões já com a rotação aplicada.
        final codec = await ui.instantiateImageCodec(widget.bytes);
        final frame = await codec.getNextFrame();
        final s = Size(frame.image.width.toDouble(), frame.image.height.toDouble());
        frame.image.dispose();
        if (mounted) setState(() => _image = s);
      } on Object {
        if (mounted) setState(() => _failed = true);
      }
    }());
  }

  @override
  void dispose() {
    _tc.dispose();
    super.dispose();
  }

  void _layout(BoxConstraints c) {
    final img = _image!;
    final fw = math.min(c.maxWidth - 48, (c.maxHeight - 150) * 2 / 3).clamp(120.0, 520.0);
    final frame = Size(fw, fw * 1.5);
    if (_laidFor == frame) return;
    _laidFor = frame;
    _frame = frame;
    final s0 = math.max(frame.width / img.width, frame.height / img.height);
    _child = Size(img.width * s0, img.height * s0);
    _tc.value = Matrix4.translationValues(-(_child.width - frame.width) / 2, -(_child.height - frame.height) / 2, 0);
  }

  Future<void> _done({required bool crop}) async {
    setState(() => _saving = true);
    RectFraction? r;
    if (crop) {
      final inv = Matrix4.inverted(_tc.value);
      final tl = MatrixUtils.transformPoint(inv, Offset.zero);
      final br = MatrixUtils.transformPoint(inv, Offset(_frame.width, _frame.height));
      double f(double v) => v.clamp(0.0, 1.0);
      final l = f(tl.dx / _child.width), t = f(tl.dy / _child.height);
      r = RectFraction(l, t, f(br.dx / _child.width) - l, f(br.dy / _child.height) - t);
    }
    final out = await CoverStore.prepareLocal(widget.bytes, crop: r);
    if (!mounted) return;
    setState(() => _saving = false);
    if (out == null) {
      toast(context, 'Imagem pequena demais para capa.');
      return;
    }
    Navigator.pop(context, out);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: const Text('Ajustar capa'),
      ),
      body: _failed
          ? const Center(child: Text('Não foi possível abrir a imagem.', style: TextStyle(color: Colors.white70)))
          : _image == null
              ? const Center(child: CircularProgressIndicator())
              : LayoutBuilder(builder: (context, c) {
                  _layout(c);
                  return Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                    Stack(children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: SizedBox.fromSize(
                          size: _frame,
                          child: InteractiveViewer(
                            transformationController: _tc,
                            constrained: false,
                            minScale: 1,
                            maxScale: 8,
                            boundaryMargin: EdgeInsets.zero,
                            child: SizedBox.fromSize(
                              size: _child,
                              child: Image.memory(widget.bytes, fit: BoxFit.fill, gaplessPlayback: true),
                            ),
                          ),
                        ),
                      ),
                      IgnorePointer(
                        child: SizedBox.fromSize(
                            size: _frame, child: const CustomPaint(painter: _GridPainter())),
                      ),
                    ]),
                    const SizedBox(height: 14),
                    const Text('Arraste e use dois dedos para enquadrar',
                        style: TextStyle(color: Colors.white70)),
                    const SizedBox(height: 14),
                    Wrap(spacing: 12, runSpacing: 8, alignment: WrapAlignment.center, children: [
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.white, side: const BorderSide(color: Colors.white54)),
                        onPressed: _saving ? null : () => _done(crop: false),
                        icon: const Icon(Icons.fit_screen_outlined),
                        label: const Text('Imagem inteira'),
                      ),
                      FilledButton.icon(
                        onPressed: _saving ? null : () => _done(crop: true),
                        icon: _saving
                            ? const SizedBox(
                                width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                            : const Icon(Icons.check),
                        label: const Text('Usar recorte'),
                      ),
                    ]),
                  ]);
                }),
    );
  }
}

class _GridPainter extends CustomPainter {
  const _GridPainter();
  @override
  void paint(Canvas canvas, Size size) {
    final line = Paint()
      ..color = Colors.white.withValues(alpha: .35)
      ..strokeWidth = 1;
    for (var i = 1; i < 3; i++) {
      canvas.drawLine(Offset(size.width * i / 3, 0), Offset(size.width * i / 3, size.height), line);
      canvas.drawLine(Offset(0, size.height * i / 3), Offset(size.width, size.height * i / 3), line);
    }
    final border = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    canvas.drawRRect(RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(8)), border);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
