import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../data/app_database.dart';
import '../data/book_repository.dart';
import '../data/cover_store.dart';
import '../data/library_store.dart';
import '../domain/snapshot.dart';
import 'prefs.dart';
import 'theme.dart';

/// Capa do livro (arquivo local) ou um marcador com o título.
class CoverImage extends StatelessWidget {
  final BookRow book;
  final double width;
  final double? height;
  final double radius;
  const CoverImage(this.book, {super.key, this.width = 56, this.height, this.radius = 8});

  @override
  Widget build(BuildContext context) {
    final h = height ?? width * 1.46;
    final covers = context.read<CoverStore>();
    final p = context.pal;
    Widget fallback() => Container(
          color: p.primaryLight,
          alignment: Alignment.center,
          padding: const EdgeInsets.all(4),
          child: width < 64
              ? Icon(Icons.menu_book, color: Colors.white70, size: (width * .5).clamp(12, 28))
              : Text(book.title,
              maxLines: 4,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.white, fontSize: (width / 6).clamp(8, 14))),
        );
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: SizedBox(
        width: width,
        height: h,
        child: book.coverFile == null
            ? fallback()
            : Image.file(covers.resolve(book.coverFile!),
                fit: BoxFit.cover, errorBuilder: (_, _, _) => fallback()),
      ),
    );
  }
}

class SectionTitle extends StatelessWidget {
  final String title;
  final Widget? trailing;
  final VoidCallback? onTap;
  const SectionTitle(this.title, {super.key, this.trailing, this.onTap});
  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(4, 8, 4, 8),
          child: Row(children: [
            Expanded(
                child: Text(title,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800))),
            if (trailing != null) trailing! else if (onTap != null) const Icon(Icons.chevron_right),
          ]),
        ),
      );
}

class EmptyState extends StatelessWidget {
  final IconData icon;
  final String text;
  final Widget? action;
  const EmptyState({super.key, required this.icon, required this.text, this.action});
  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, size: 56, color: context.pal.muted),
            const SizedBox(height: 12),
            Text(text, textAlign: TextAlign.center, style: TextStyle(color: context.pal.muted)),
            if (action != null) ...[const SizedBox(height: 16), action!],
          ]),
        ),
      );
}

/// Cabeçalho do app: faixa colorida com borda inferior curva.
class CurvedHeader extends StatelessWidget {
  final String title;
  final String? subtitle;
  final List<Widget> actions;
  final Widget? bottom;
  final VoidCallback? onTitleTap;
  final double extra;
  const CurvedHeader(
      {super.key, required this.title, this.subtitle, this.actions = const [], this.bottom, this.onTitleTap, this.extra = 0});
  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    const fg = Colors.white;
    return ClipPath(
      clipper: const HeaderShape(),
      child: Container(
        width: double.infinity,
        color: p.primary,
        padding: EdgeInsets.fromLTRB(22, MediaQuery.of(context).padding.top + 14, 10, 46 + extra),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(
              child: GestureDetector(
                onTap: onTitleTap,
                behavior: HitTestBehavior.opaque,
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(title, style: const TextStyle(color: fg, fontSize: 30, fontWeight: FontWeight.w700)),
                  if (subtitle != null)
                    Text(subtitle!, style: TextStyle(color: fg.withValues(alpha: .8), fontSize: 14)),
                ]),
              ),
            ),
            IconTheme(data: const IconThemeData(color: fg, size: 26), child: Row(children: actions)),
          ]),
          if (bottom != null) ...[const SizedBox(height: 12), bottom!],
        ]),
      ),
    );
  }
}

class StarRating extends StatelessWidget {
  final double? value;
  final ValueChanged<double?>? onChanged;
  final double size;
  const StarRating({super.key, required this.value, this.onChanged, this.size = 28});
  @override
  Widget build(BuildContext context) {
    final v = value ?? 0;
    return Row(mainAxisSize: MainAxisSize.min, children: [
      for (var i = 1; i <= 5; i++)
        GestureDetector(
          onTapDown: onChanged == null
              ? null
              : (d) {
                  // meia estrela: toque na metade esquerda
                  final half = d.localPosition.dx < size / 2;
                  final nv = half ? i - .5 : i.toDouble();
                  onChanged!(nv == value ? null : nv);
                },
          child: Icon(
            v >= i ? Icons.star : (v >= i - .5 ? Icons.star_half : Icons.star_border),
            size: size,
            color: BibliotecaColors.secondary,
          ),
        ),
    ]);
  }
}

class StatusChip extends StatelessWidget {
  final BookStatus status;
  const StatusChip(this.status, {super.key});
  @override
  Widget build(BuildContext context) {
    final c = switch (status) {
      BookStatus.reading => BibliotecaColors.primary,
      BookStatus.done => BibliotecaColors.ok,
      BookStatus.paused => const Color(0xFFB07D1A),
      BookStatus.gaveUp => BibliotecaColors.danger,
      BookStatus.wishlist => const Color(0xFF8B5FBF),
      BookStatus.notStarted => const Color(0xFF7A7A7A),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(color: c.withValues(alpha: .15), borderRadius: BorderRadius.circular(10)),
      child: Text(statusLabel(status), style: TextStyle(fontSize: 11, color: c, fontWeight: FontWeight.w700)),
    );
  }
}

/// Linha de livro reutilizada em listas.
class BookTile extends StatelessWidget {
  final BookRow book;
  final VoidCallback onTap;
  final Widget? trailing;
  const BookTile({super.key, required this.book, required this.onTap, this.trailing});
  @override
  Widget build(BuildContext context) {
    final store = context.watch<LibraryStore>();
    final s = store.snap;
    final authors = BookRepository.decodeList(book.authors);
    final code = s.locationCode(book.id);
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            CoverImage(book),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(book.title, maxLines: 2, overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                if (authors.isNotEmpty)
                  Text(authors.map((a) => Fmt.author(a, store.authorLastFirst)).join(', '),
                      maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: context.pal.muted)),
                const SizedBox(height: 6),
                if (s.statusOf(book) == BookStatus.reading && (book.pageCount ?? 0) > 0) ...[
                  Builder(builder: (_) {
                    final cur = s.currentPage(book);
                    final v = (cur / book.pageCount!).clamp(0.0, 1.0);
                    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(value: v, minHeight: 6, backgroundColor: context.pal.muted.withValues(alpha: .2), color: context.pal.primary),
                      ),
                      const SizedBox(height: 3),
                      Text('p. $cur de ${book.pageCount} • ${(v * 100).round()}%', style: TextStyle(fontSize: 12, color: context.pal.muted)),
                      const SizedBox(height: 6),
                    ]);
                  }),
                ],
                if ((book.rating ?? 0) > 0 && s.statusOf(book) == BookStatus.done) ...[
                  Row(children: [
                    for (var i = 1; i <= 5; i++)
                      Icon(book.rating! >= i ? Icons.star : (book.rating! >= i - .5 ? Icons.star_half : Icons.star_border),
                          size: 16, color: BibliotecaColors.secondary),
                  ]),
                  const SizedBox(height: 4),
                ],
                Wrap(spacing: 6, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
                  StatusChip(s.statusOf(book)),
                  if (code != null) _Tag(code, Icons.place_outlined),
                  if (book.metadataStatus == 'pending') const _Tag('dados pendentes', Icons.cloud_off),
                ]),
              ]),
            ),
            if (trailing != null) trailing!,
          ]),
        ),
      ),
    );
  }
}

class _Tag extends StatelessWidget {
  final String text;
  final IconData icon;
  const _Tag(this.text, this.icon);
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
        decoration: BoxDecoration(
            color: context.pal.background, borderRadius: BorderRadius.circular(10)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 12, color: context.pal.muted),
          const SizedBox(width: 3),
          Text(text, style: TextStyle(fontSize: 11, color: context.pal.muted)),
        ]),
      );
}

Future<bool> confirmDialog(BuildContext context, String title, String body, {String ok = 'Confirmar'}) async {
  final r = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Text(body),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(ok)),
      ],
    ),
  );
  return r ?? false;
}

void toast(BuildContext context, String msg) =>
    ScaffoldMessenger.of(context)..hideCurrentSnackBar()..showSnackBar(SnackBar(content: Text(msg)));

/// Anel de progresso (metas).
class RingProgress extends StatelessWidget {
  final double value; // 0..1
  final double size;
  final Widget? child;
  final Color? color;
  const RingProgress({super.key, required this.value, this.size = 84, this.child, this.color});
  @override
  Widget build(BuildContext context) => SizedBox(
        width: size,
        height: size,
        child: Stack(alignment: Alignment.center, children: [
          SizedBox.expand(
            child: CircularProgressIndicator(
              value: value.clamp(0.0, 1.0),
              strokeWidth: size / 9,
              strokeCap: StrokeCap.round,
              backgroundColor: context.pal.muted.withValues(alpha: .18),
              color: color ?? context.pal.primary,
            ),
          ),
          if (child != null) child!,
        ]),
      );
}

/// Título de seção com "marca-texto" (faixa translúcida atrás da metade de baixo).
class HighlightTitle extends StatelessWidget {
  final String text;
  final VoidCallback? onMore;
  const HighlightTitle(this.text, {super.key, this.onMore});
  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 10, 2, 8),
      child: Row(children: [
        Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              stops: const [0, .55, .55, 1],
              colors: [Colors.transparent, Colors.transparent, p.primary.withValues(alpha: .28), p.primary.withValues(alpha: .28)],
            ),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 3),
          child: Text(text, style: TextStyle(fontSize: 20, fontWeight: FontWeight.w400, color: p.text)),
        ),
        const Spacer(),
        if (onMore != null)
          GestureDetector(
            onTap: onMore,
            child: Text('Mais', style: TextStyle(color: p.primary, fontWeight: FontWeight.w600)),
          ),
      ]),
    );
  }
}

/// Cartão branco do app original: cantos grandes e sombra suave.
class SoftCard extends StatelessWidget {
  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsets padding;
  final double radius;
  final Color? color;
  const SoftCard({super.key, required this.child, this.onTap, this.padding = const EdgeInsets.all(16), this.radius = 18, this.color});
  @override
  Widget build(BuildContext context) => Material(
        color: color ?? context.pal.card,
        elevation: 1.5,
        shadowColor: Colors.black26,
        borderRadius: BorderRadius.circular(radius),
        child: InkWell(
          borderRadius: BorderRadius.circular(radius),
          onTap: onTap,
          child: Padding(padding: padding, child: child),
        ),
      );
}

/// Fundo curvo do cabeçalho: a borda inferior sobe para a direita.
class HeaderShape extends CustomClipper<Path> {
  final double drop;
  const HeaderShape({this.drop = 34});
  @override
  Path getClip(Size s) => Path()
    ..lineTo(0, s.height)
    ..quadraticBezierTo(s.width * .55, s.height + drop * .1, s.width, s.height - drop)
    ..lineTo(s.width, 0)
    ..close();
  @override
  bool shouldReclip(HeaderShape o) => o.drop != drop;
}
