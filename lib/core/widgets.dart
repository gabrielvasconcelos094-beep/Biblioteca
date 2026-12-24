import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../data/app_database.dart';
import '../data/book_repository.dart';
import '../data/cover_store.dart';
import '../domain/snapshot.dart';
import 'text.dart';
import 'cloth.dart';
import 'theme.dart';

/// Capa do livro (arquivo local) ou uma encadernação gerada com o título.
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
    Widget fallback() => BookCoverArt(
          title: book.title,
          author: _firstAuthor(book.authors),
          width: width,
          height: h,
        );
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: SizedBox(
        width: width,
        height: h,
        child: book.coverFile == null
            ? fallback()
            : Image.file(covers.resolve(book.coverFile!),
                // Decodifica no tamanho em que aparece: uma grade com centenas de
                // capas inteiras não caberia na memória.
                cacheWidth: (width * MediaQuery.devicePixelRatioOf(context)).ceil(),
                fit: BoxFit.cover,
                gaplessPlayback: true,
                errorBuilder: (_, _, _) => fallback()),
      ),
    );
  }

  static String? _firstAuthor(String json) {
    try {
      final l = BookRepository.decodeList(json);
      return l.isEmpty ? null : l.first;
    } on Object {
      return null;
    }
  }
}

/// Encadernação de biblioteca para livro sem capa: tecido com cor fixa por
/// título (o mesmo livro tem sempre a mesma cor), lombada sombreada, filetes e
/// título em dourado. Em tamanhos pequenos, só a inicial.
class BookCoverArt extends StatelessWidget {
  final String title;
  final String? author;
  final double width;
  final double height;
  const BookCoverArt({super.key, required this.title, this.author, required this.width, required this.height});

  /// Tecidos de encadernação (independem do tema do app).
  static const cloths = [
    Color(0xFF2F4B6E), // azul-marinho
    Color(0xFF6E2A35), // vinho
    Color(0xFF2F5D4A), // verde-garrafa
    Color(0xFF85581F), // ocre
    Color(0xFF4B3B63), // ameixa
    Color(0xFF2E5E66), // petróleo
    Color(0xFF5A4636), // couro
    Color(0xFF7A3E2B), // ferrugem
    Color(0xFF3E4A3A), // oliva
    Color(0xFF283746), // ardósia
  ];
  static const gilt = Color(0xFFE2C27A);

  static Color clothFor(String title) {
    var h = 0;
    for (final c in title.trim().toLowerCase().codeUnits) {
      h = (h * 31 + c) & 0x7fffffff;
    }
    return cloths[h % cloths.length];
  }

  @override
  Widget build(BuildContext context) {
    final cloth = clothFor(title);
    final small = width < 64;
    final spine = (width * .075).clamp(3.0, 12.0);
    final rule = (height * .09).clamp(5.0, 22.0);
    final serif = context.display(const TextStyle());
    final code = RegExp(r'^ISBN (\d{3})(\d{4})(\d{6})$').firstMatch(title.trim());
    final trimmed = code == null ? title.trim() : 'ISBN ${code[1]} ${code[2]} ${code[3]}';
    final initial = trimmed.isEmpty ? '?' : trimmed.characters.first.toUpperCase();
    // A palavra mais longa cabe inteira na linha: nada de "Frankenstei/n".
    final longest = trimmed.split(RegExp(r'\s+')).fold(1, (a, w) => w.length > a ? w.length : a);
    final titleSize = math.min(width / 7.2, (width * .8 - spine) / (longest * .6)).clamp(6.5, 22.0);
    final art = DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color.lerp(cloth, Colors.white, .10)!, cloth, Color.lerp(cloth, Colors.black, .18)!],
          stops: const [0, .55, 1],
        ),
      ),
      child: Stack(children: [
        // lombada: faixa mais escura + vinco claro
        Positioned(
          left: 0, top: 0, bottom: 0, width: spine,
          child: ColoredBox(color: Colors.black.withValues(alpha: .22)),
        ),
        Positioned(
          left: spine, top: 0, bottom: 0, width: 1,
          child: ColoredBox(color: Colors.white.withValues(alpha: .10)),
        ),
        // filetes dourados
        for (final top in [rule, height - rule - 1.5])
          Positioned(
            left: spine + width * .1, right: width * .1, top: top, height: small ? 1 : 1.5,
            child: ColoredBox(color: gilt.withValues(alpha: .85)),
          ),
        Positioned.fill(
          left: spine + width * .1,
          right: width * .1,
          top: rule + 4,
          bottom: rule + 4,
          child: small && code != null
              ? Center(child: Icon(Icons.barcode_reader, color: gilt, size: width * .46))
              : small
              ? Center(
                  child: Text(initial,
                      style: serif.copyWith(
                          color: gilt, fontSize: width * .5, fontWeight: FontWeight.w600, height: 1)),
                )
              : Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Flexible(
                    child: Text(
                      trimmed,
                      textAlign: TextAlign.center,
                      maxLines: 5,
                      overflow: TextOverflow.ellipsis,
                      style: serif.copyWith(
                          color: gilt,
                          fontSize: titleSize,
                          fontWeight: FontWeight.w600,
                          height: 1.15),
                    ),
                  ),
                  if (author != null && height > 110) ...[
                    SizedBox(height: height * .05),
                    Text(
                      author!,
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: serif.copyWith(
                          color: gilt.withValues(alpha: .8),
                          fontSize: (width / 12).clamp(7.0, 13.0),
                          fontStyle: FontStyle.italic),
                    ),
                  ],
                ]),
        ),
      ]),
    );
    // Letra impressa na capa não cresce com a do sistema. Na pequena, a inicial é só
    // enfeite: o título está ao lado, e o leitor de tela não a soletra.
    return SizedBox(
        width: width, height: height, child: ExcludeSemantics(excluding: small, child: MediaQuery.withNoTextScaling(child: art)));
  }
}

/// Um nome e quantos livros há nele, para os chips. O número vem em tom mais
/// leve, para "Sala 23" não parecer uma sala de número 23, e é dito por extenso
/// a quem usa o leitor de tela.
class CountLabel extends StatelessWidget {
  final String name;
  final int count;
  final String one, many;
  const CountLabel(this.name, this.count, {super.key, this.one = 'livro', this.many = 'livros'});

  /// Quanto da cor do texto fica no número.
  static const ink = .78;

  @override
  Widget build(BuildContext context) => Text.rich(
        TextSpan(text: name, children: [
          TextSpan(
              text: '  ${thousands(count)}', style: TextStyle(color: context.pal.text.withValues(alpha: ink), fontWeight: FontWeight.w400)),
        ]),
        semanticsLabel: '$name, ${plural(count, one, many)}',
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
      child: Cloth(
        child: Padding(padding: EdgeInsets.fromLTRB(22, MediaQuery.of(context).padding.top + 14, 10, 46 + extra), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(
              child: GestureDetector(
                onTap: onTitleTap,
                behavior: HitTestBehavior.opaque,
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(title, style: context.display(const TextStyle(color: fg, fontSize: 29, fontWeight: FontWeight.w600, height: 1.15))),
                  if (subtitle != null)
                    Text(subtitle!, style: TextStyle(color: p.soft, fontSize: 14)),
                ]),
              ),
            ),
            IconTheme(data: const IconThemeData(color: fg, size: 26), child: Row(children: actions)),
          ]),
          if (bottom != null) ...[const SizedBox(height: 12), bottom!],
        ])),
      ),
    );
  }
}

/// A nota de meia em meia estrela. Toque numa estrela (metade esquerda = meia) ou
/// arraste o dedo sobre elas; tocar de novo na mesma nota tira a nota. No leitor
/// de tela é um controle de ajustar.
class StarRating extends StatefulWidget {
  final double? value;
  final ValueChanged<double?>? onChanged;
  final double size;
  const StarRating({super.key, required this.value, this.onChanged, this.size = 28});
  @override
  State<StarRating> createState() => _StarRatingState();
}

class _StarRatingState extends State<StarRating> {
  /// A nota sob o dedo, enquanto ele arrasta (0 = sem nota).
  double? _drag;

  /// A nota no ponto [dx]; antes da primeira estrela, nenhuma.
  double _at(double dx) => dx <= 0 ? 0 : ((dx / widget.size * 2).floor() + 1).clamp(1, 10) / 2;

  static String _say(double v) => v == 0 ? 'sem nota' : '${v == v.roundToDouble() ? '${v.round()}' : '$v'.replaceAll('.', ',')} de 5';

  @override
  Widget build(BuildContext context) {
    final set = widget.onChanged;
    final v = _drag ?? widget.value ?? 0;
    void put(double x) => set!(x == 0 ? null : x);
    final stars = Row(mainAxisSize: MainAxisSize.min, children: [
      for (var i = 1; i <= 5; i++)
        Icon(
          v >= i ? Icons.star : (v >= i - .5 ? Icons.star_half : Icons.star_border),
          size: widget.size,
          color: BibliotecaColors.secondary,
        ),
    ]);
    return Semantics(
      container: true,
      label: 'Nota',
      value: _say(v),
      increasedValue: set == null || v >= 5 ? null : _say(v + .5),
      decreasedValue: set == null || v <= 0 ? null : _say(v - .5),
      onIncrease: set == null || v >= 5 ? null : () => put(v + .5),
      onDecrease: set == null || v <= 0 ? null : () => put(v - .5),
      excludeSemantics: true,
      child: set == null
          ? stars
          : GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapUp: (d) {
                final x = _at(d.localPosition.dx);
                put(x == widget.value ? 0 : x);
              },
              onHorizontalDragUpdate: (d) {
                final x = _at(d.localPosition.dx);
                if (x == _drag) return;
                unawaited(HapticFeedback.selectionClick());
                setState(() => _drag = x);
              },
              onHorizontalDragEnd: (_) {
                if (_drag case final x?) put(x);
                setState(() => _drag = null);
              },
              onHorizontalDragCancel: () => setState(() => _drag = null),
              child: stars,
            ),
    );
  }
}

class StatusChip extends StatelessWidget {
  final BookStatus status;
  const StatusChip(this.status, {super.key});
  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final base = switch (status) {
      BookStatus.reading => p.primary,
      BookStatus.done => BibliotecaColors.ok,
      BookStatus.paused => const Color(0xFFA06F12),
      BookStatus.gaveUp => BibliotecaColors.danger,
      BookStatus.wishlist => const Color(0xFF7E55B5),
      BookStatus.notStarted => p.muted,
    };
    // O mesmo matiz, no tom que se lê sobre o próprio fundo tingido.
    final back = Color.lerp(p.dark ? p.card : p.background, base, .15)!;
    final c = legible(base, back);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(color: base.withValues(alpha: .15), borderRadius: BorderRadius.circular(10)),
      child: Text(statusLabel(status), style: TextStyle(fontSize: 11, color: c, fontWeight: FontWeight.w700)),
    );
  }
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

/// Texto todo selecionado: digitar troca o valor em vez de emendar nele.
TextEditingValue allSelected(String t) => TextEditingValue(text: t, selection: TextSelection(baseOffset: 0, extentOffset: t.length));

/// Pede um número (metas e preferências).
Future<int?> askNumber(BuildContext context, String title, {int? initial, int? max, String? suffix}) {
  final c = TextEditingController.fromValue(allSelected(initial?.toString() ?? ''));
  return showDialog<int>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: TextField(
        controller: c,
        autofocus: true,
        keyboardType: TextInputType.number,
        decoration: InputDecoration(suffixText: suffix, helperText: max == null ? null : 'Máximo: $max'),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
        FilledButton(
          onPressed: () {
            final v = int.tryParse(c.text.trim());
            if (v == null || v < 0 || (max != null && v > max)) return;
            Navigator.pop(ctx, v);
          },
          child: const Text('Salvar'),
        ),
      ],
    ),
  );
}

/// Pede um texto curto (nome de coleção, tag…). Vazio não vale.
Future<String?> askText(BuildContext context, String title, {String initial = '', String? label, String ok = 'Salvar', bool optional = false, bool words = false}) {
  final c = TextEditingController(text: initial);
  return showDialog<String>(
    context: context,
    builder: (ctx) {
      void done() {
        final v = c.text.trim();
        if (v.isNotEmpty || optional) Navigator.pop(ctx, v);
      }

      return AlertDialog(
        title: Text(title),
        content: TextField(
          controller: c,
          autofocus: true,
          textCapitalization: words ? TextCapitalization.words : TextCapitalization.sentences,
          onSubmitted: (_) => done(),
          decoration: InputDecoration(labelText: label),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
          FilledButton(onPressed: done, child: Text(ok)),
        ],
      );
    },
  );
}

void toast(BuildContext context, String msg) =>
    ScaffoldMessenger.of(context)..hideCurrentSnackBar()..showSnackBar(SnackBar(content: Text(msg)));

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
          child: Text(text, style: context.display(TextStyle(fontSize: 19, fontWeight: FontWeight.w600, color: p.text))),
        ),
        const Spacer(),
        if (onMore != null)
          GestureDetector(
            onTap: onMore,
            child: Text('Mais', style: TextStyle(color: p.accent, fontWeight: FontWeight.w600)),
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

/// A capa que voa daqui para a página do livro (e de volta). Sem [tag], fica
/// parada; [tag] tem de ser única na tela.
class CoverFlight extends StatelessWidget {
  final Object? tag;
  final Widget child;
  const CoverFlight({super.key, required this.tag, required this.child});
  @override
  Widget build(BuildContext context) => tag == null
      ? child
      : Hero(
          tag: tag!,
          // a capa inteira cresce, letras inclusive, em vez de se recompor no ar
          flightShuttleBuilder: (_, _, direction, from, to) {
            final hero = (direction == HeroFlightDirection.push ? to : from).widget as Hero;
            return FittedBox(fit: BoxFit.fill, child: hero.child);
          },
          child: child,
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

/// Folha que sobe do rodapé. O conteúdo termina antes da barra de navegação do
/// celular (os três botões, ou o traço dos gestos): nada fica embaixo dela.
Future<T?> showSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool showDragHandle = false,
  bool isDismissible = true,
  bool enableDrag = true,
  RouteSettings? routeSettings,
}) =>
    showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: showDragHandle,
      isDismissible: isDismissible,
      enableDrag: enableDrag,
      routeSettings: routeSettings,
      builder: (ctx) => SafeArea(top: false, child: Builder(builder: builder)),
    );

/// Espaço no fim de uma lista: [extra] mais a barra de navegação do celular.
double bottomGap(BuildContext context, [double extra = 32]) => MediaQuery.paddingOf(context).bottom + extra;
