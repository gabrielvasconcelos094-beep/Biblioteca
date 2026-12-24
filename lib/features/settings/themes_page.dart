import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/cloth.dart';
import '../../core/prefs.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../data/library_store.dart';

/// Galeria de temas: cada tema numa miniatura feita com os componentes reais
/// do app (cabeçalho, livro, progresso, botão, barra de abas), claros e escuros
/// separados, com o modo automático (de dia um, à noite outro).
class ThemesPage extends StatelessWidget {
  const ThemesPage({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<LibraryStore>();
    final auto = store.themeFollowSystem;
    final serif = store.serifTitles;
    final current = paletteById(store.themeId);
    final lightSel = auto && current.dark ? kPalettes.first.id : store.themeId;
    final darkSel = auto ? store.darkThemeId : store.themeId;
    final lights = kPalettes.where((p) => !p.dark).toList();
    final darks = kPalettes.where((p) => p.dark).toList();
    final p = context.pal;

    Widget grid(List<AppPalette> items, String selected, void Function(String) onPick) => LayoutBuilder(
          builder: (_, c) {
            final cols = c.maxWidth > 560 ? 4 : (c.maxWidth > 380 ? 3 : 2);
            return Wrap(
              spacing: 12,
              runSpacing: 16,
              children: [
                for (final pal in items)
                  SizedBox(
                    width: (c.maxWidth - 12 * (cols - 1)) / cols,
                    child: _ThemeCard(
                      palette: pal,
                      serif: serif,
                      selected: pal.id == selected,
                      onTap: () => onPick(pal.id),
                    ),
                  ),
              ],
            );
          },
        );

    return Scaffold(
      appBar: ClothBar(title: const Text('Temas')),
      body: ListView(padding: EdgeInsets.fromLTRB(16, 16, 16, bottomGap(context, 40)), children: [
        SoftCard(
          padding: EdgeInsets.zero,
          child: Column(children: [
            SwitchListTile(
              title: const Text('Seguir o modo do sistema'),
              subtitle: Text(auto
                  ? 'De dia ${paletteById(lightSel).name}, à noite ${paletteById(store.darkThemeId).name}'
                  : 'Um tema claro de dia e um escuro à noite'),
              value: auto,
              onChanged: (v) async {
                if (v && current.dark) {
                  // o escolhido vira o da noite; o dia volta ao padrão
                  await store.setDarkThemeId(current.id);
                  await store.setThemeId(kPalettes.first.id);
                }
                await store.setThemeFollowSystem(v);
              },
            ),
            Divider(height: 1, indent: 16, color: p.hairline),
            SwitchListTile(
              title: const Text('Títulos em Literata'),
              subtitle: const Text('Fonte serifada desenhada para leitura de livros'),
              value: serif,
              onChanged: store.setSerifTitles,
            ),
          ]),
        ),
        const SizedBox(height: 8),
        HighlightTitle(auto ? 'Claros, para o dia' : 'Claros'),
        grid(lights, lightSel, store.setThemeId),
        const SizedBox(height: 12),
        HighlightTitle(auto ? 'Escuros, para a noite' : 'Escuros'),
        grid(darks, darkSel, auto ? store.setDarkThemeId : store.setThemeId),
      ]),
    );
  }
}

class _ThemeCard extends StatelessWidget {
  final AppPalette palette;
  final bool serif;
  final bool selected;
  final VoidCallback onTap;
  const _ThemeCard({required this.palette, required this.serif, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final ring = p.mark;
    return Semantics(
      button: true,
      selected: selected,
      label: 'Tema ${palette.name}',
      excludeSemantics: true,
      onTap: onTap,
      child: GestureDetector(
        onTap: onTap,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: selected ? ring : p.hairline, width: selected ? 2.5 : 1),
            ),
            child: Stack(children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: AspectRatio(
                  aspectRatio: 160 / 250,
                  child: FittedBox(child: ThemePreview(palette: palette, serif: serif)),
                ),
              ),
              if (selected)
                Positioned(
                  right: 8,
                  bottom: 8,
                  child: Container(
                    width: 26,
                    height: 26,
                    decoration: BoxDecoration(
                      color: ring,
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 2),
                    ),
                    child: Icon(Icons.check, size: 15, color: p.dark ? p.background : Colors.white),
                  ),
                ),
            ]),
          ),
          const SizedBox(height: 8),
          Text(palette.name,
              style: context.display(TextStyle(fontWeight: FontWeight.w600, fontSize: 15, color: p.text))),
          Text(palette.note,
              maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: p.muted, height: 1.25)),
        ]),
      ),
    );
  }
}

/// Miniatura de uma tela do app num tema (160×250 lógicos, escalada por fora).
class ThemePreview extends StatelessWidget {
  final AppPalette palette;
  final bool serif;
  const ThemePreview({super.key, required this.palette, this.serif = true});

  @override
  Widget build(BuildContext context) {
    final p = palette;
    // É um desenho: o leitor de tela não precisa dos livros de mentira.
    return ExcludeSemantics(
      child: MediaQuery.withNoTextScaling(child: Theme(
        data: buildTheme(p, serif),
        child: Builder(builder: (context) {
          Widget line(double w, Color c, [double h = 4]) =>
              Container(width: w, height: h, decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(2)));
          Widget book(String title, double progress) => Container(
                margin: const EdgeInsets.fromLTRB(10, 0, 10, 8),
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(color: p.card, borderRadius: BorderRadius.circular(10)),
                child: Row(children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(3),
                    child: BookCoverArt(title: title, width: 26, height: 38),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(title,
                          maxLines: 1,
                          overflow: TextOverflow.clip,
                          style: context.display(TextStyle(fontSize: 9.5, fontWeight: FontWeight.w600, color: p.text))),
                      const SizedBox(height: 3),
                      line(46, p.muted.withValues(alpha: .55), 3),
                      const SizedBox(height: 6),
                      Stack(children: [
                        line(80, p.muted.withValues(alpha: .2)),
                        line(80 * progress, p.primary),
                      ]),
                    ]),
                  ),
                ]),
              );
          return SizedBox(
            width: 160,
            height: 250,
            child: ColoredBox(
              color: p.background,
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                ClipPath(
                  clipper: const HeaderShape(),
                  child: Cloth(
                    child: Padding(padding: const EdgeInsets.fromLTRB(12, 14, 12, 26), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('Lendo agora',
                          maxLines: 1,
                          softWrap: false,
                          style: context.display(TextStyle(
                              fontSize: 15, fontWeight: FontWeight.w600, color: p.onPrimary, height: 1.1))),
                      const SizedBox(height: 4),
                      line(64, p.onPrimary.withValues(alpha: .6), 3),
                    ])),
                  ),
                ),
                const SizedBox(height: 4),
                book('Dom Casmurro', .62),
                book('Vidas Secas', .25),
                Padding(
                  padding: const EdgeInsets.fromLTRB(10, 2, 10, 0),
                  child: Row(children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(color: p.primary, borderRadius: BorderRadius.circular(12)),
                      child: Text('Ler agora',
                          maxLines: 1,
                          softWrap: false,
                          style: TextStyle(fontSize: 8, fontWeight: FontWeight.w700, color: p.onPrimary)),
                    ),
                    const Spacer(),
                    for (var i = 0; i < 4; i++)
                      Icon(i < 3 ? Icons.star : Icons.star_border, size: 10, color: p.secondary),
                  ]),
                ),
                const Spacer(),
                Container(
                  margin: const EdgeInsets.fromLTRB(10, 0, 10, 8),
                  height: 26,
                  decoration: BoxDecoration(
                    color: p.dark ? p.card : Color.lerp(p.card, p.background, .35),
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
                    Container(
                      width: 18,
                      height: 18,
                      decoration: BoxDecoration(color: p.primary, shape: BoxShape.circle),
                      child: Icon(Icons.auto_stories, size: 10, color: p.onPrimary),
                    ),
                    for (final ic in const [Icons.lightbulb_outline, Icons.emoji_events_outlined, Icons.person_outline])
                      Icon(ic, size: 11, color: p.muted),
                  ]),
                ),
              ]),
            ),
          );
        }),
      )),
    );
  }
}
