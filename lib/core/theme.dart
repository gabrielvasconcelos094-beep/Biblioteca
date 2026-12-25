import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show SystemUiOverlayStyle;

import 'cloth.dart' show Weave;

/// Cores fixas de significado (independem do tema).
abstract final class BibliotecaColors {
  // Paleta padrão "Clássico claro" (valores lidos do original).
  static const primary = Color(0xFF3B739F);
  static const primaryLight = Color(0xFF4E81A8);
  static const primaryDark = Color(0xFF2D587A);
  static const secondary = Color(0xFFF3C11D);
  static const background = Color(0xFFF8F0E5);
  static const card = Color(0xFFFCF9F5);
  static const onPrimary = Colors.white;
  static const ok = Color(0xFF3E8E5A);
  static const danger = Color(0xFFC0463B);
}

/// Contraste WCAG entre duas cores opacas, de 1 a 21.
double contrastOf(Color a, Color b) {
  final x = a.computeLuminance(), y = b.computeLuminance();
  return x > y ? (x + .05) / (y + .05) : (y + .05) / (x + .05);
}

/// [c] no mesmo matiz, escurecida ou clareada só até se ler bem sobre [on].
Color legible(Color c, Color on, [double min = 4.5]) {
  final h = HSLColor.fromColor(c);
  final step = on.computeLuminance() > .18 ? -.01 : .01;
  var out = c;
  for (var l = h.lightness + step; contrastOf(out, on) < min && l > 0 && l < 1; l += step) {
    out = h.withLightness(l).toColor();
  }
  return out;
}

/// Paleta completa de um tema; os widgets leem `context.pal`.
///
/// Regra das paletas (contraste WCAG, conferida em `test/theme_test.dart`):
/// texto branco sobre [primary] ≥ 4,5:1; [primary] sobre [card] ≥ 3:1 (barras e
/// traços); [text] ≥ 7:1 e [muted] ≥ 4,5:1 tanto no cartão quanto direto no
/// fundo. Cor do tema em texto e ícone é sempre [accent], nunca [primary]. Nos
/// temas escuros a cor principal é de tom médio (não pastel) para o texto branco
/// continuar legível sobre ela.
class AppPalette extends ThemeExtension<AppPalette> {
  final String id;
  final String name;

  /// Uma linha que diz de onde vem o tema (mostrada na galeria).
  final String note;
  final bool dark;
  final Color primary, primaryDark, primaryLight, secondary, background, card, text, muted;

  /// Cor dos cabeçalhos, quando não é a [primary].
  final Color? band;

  /// O desenho do tecido dos cabeçalhos.
  final Weave weave;
  const AppPalette({
    required this.id,
    required this.name,
    this.note = '',
    required this.dark,
    required this.primary,
    required this.primaryDark,
    required this.primaryLight,
    required this.secondary,
    required this.background,
    required this.card,
    required this.text,
    required this.muted,
    this.band,
    this.weave = Weave.none,
  });

  Color get header => band ?? primary;

  /// A tinta do tecido: escurece a cor de baixo; sobre um cabeçalho quase preto,
  /// onde o escuro sumiria, clareia um fio.
  Color clothInk(Color on) =>
      on.computeLuminance() < .03 ? Colors.white.withValues(alpha: .07) : Colors.black.withValues(alpha: .13);

  /// Texto e ícones sobre [primary] (cabeçalhos, botões, aba ativa).
  Color get onPrimary => Colors.white;

  static final _known = Expando<_Inks>();
  _Inks get _inks => _known[this] ??= _Inks(this);

  /// Fundo do chip escolhido.
  Color get chosen => Color.lerp(card, primary, dark ? .55 : .24)!;

  /// A cor do tema em barras, traços e preenchimentos sobre o papel.
  Color get mark => dark ? primaryLight : primary;

  /// A cor do tema em texto e ícones sobre o papel.
  Color get accent => _inks.accent;

  /// Texto de apoio sobre a cor do tema: o branco mais suave que ainda se lê.
  Color get soft => _inks.soft;

  /// Erros e o que não dá para desfazer.
  Color get danger => _inks.danger;

  /// Deu certo, concluído.
  Color get ok => _inks.ok;

  /// Pede atenção, sem ser erro.
  Color get warn => _inks.warn;

  /// Fundo de campos e trilhos (um degrau entre o fundo e o cartão).
  Color get sunken => Color.lerp(card, background, dark ? .55 : .45)!;

  /// Linha fina de separação.
  Color get hairline => text.withValues(alpha: dark ? .14 : .10);

  @override
  AppPalette copyWith() => this;

  /// Interpolação de verdade: a troca de tema é uma transição suave de cores,
  /// não um salto no meio da animação.
  @override
  AppPalette lerp(ThemeExtension<AppPalette>? other, double t) {
    if (other is! AppPalette) return this;
    Color l(Color a, Color b) => Color.lerp(a, b, t)!;
    return AppPalette(
      id: t < .5 ? id : other.id,
      name: t < .5 ? name : other.name,
      note: t < .5 ? note : other.note,
      dark: t < .5 ? dark : other.dark,
      primary: l(primary, other.primary),
      primaryDark: l(primaryDark, other.primaryDark),
      primaryLight: l(primaryLight, other.primaryLight),
      secondary: l(secondary, other.secondary),
      background: l(background, other.background),
      card: l(card, other.card),
      text: l(text, other.text),
      muted: l(muted, other.muted),
      band: l(header, other.header),
      weave: t < .5 ? weave : other.weave,
    );
  }
}

/// As cores de texto de uma paleta, calculadas uma vez: a superfície mais difícil
/// (o fundo nos claros, o cartão nos escuros) decide o tom.
class _Inks {
  final Color accent, soft, danger, ok, warn;
  factory _Inks(AppPalette p) {
    final paper = p.dark ? p.card : p.background;
    var soft = Colors.white;
    for (var a = .95; a >= .69; a -= .05) {
      final c = Color.lerp(p.primary, Colors.white, a)!;
      if (contrastOf(c, p.primary) < 4.5) break;
      soft = c;
    }
    return _Inks._(
      accent: legible(p.mark, paper),
      soft: soft,
      danger: legible(p.dark ? const Color(0xFFFF9E94) : BibliotecaColors.danger, paper),
      ok: legible(p.dark ? const Color(0xFF7FD1A6) : BibliotecaColors.ok, paper),
      warn: legible(p.dark ? const Color(0xFFE3B45C) : const Color(0xFFA06F12), paper),
    );
  }
  const _Inks._({required this.accent, required this.soft, required this.danger, required this.ok, required this.warn});
}

const kPalettes = <AppPalette>[
  // ── claros ──
  // Padrão: as cores do logotipo (marca/biblio-icone.svg), roxo e creme.
  AppPalette(
    id: 'biblio', name: 'Biblio', note: 'O padrão: o roxo e o creme do logotipo', dark: false,
    primary: Color(0xFF6E2F60), primaryDark: Color(0xFF451A38), primaryLight: Color(0xFF93527F),
    secondary: Color(0xFFE9B44C), background: Color(0xFFF1E6D2), card: Color(0xFFFDFAF3),
    text: Color(0xFF2B1A26), muted: Color(0xFF69565F), band: Color(0xFF451A38), weave: Weave.beth,
  ),
  AppPalette(
    id: 'teal', name: 'Verde-azulado', note: 'Leques em petróleo sobre papel cru', dark: false,
    primary: Color(0xFF008081), primaryDark: Color(0xFF006566), primaryLight: Color(0xFF33999A),
    secondary: Color(0xFFF3C11D), background: Color(0xFFE5DAC7), card: Color(0xFFF9F8F6),
    text: Color(0xFF2F2F2F), muted: Color(0xFF56534E), weave: Weave.fans,
  ),
  AppPalette(
    id: 'classic', name: 'Azul clássico', note: 'A capa salpicada do caderno escolar', dark: false,
    primary: Color(0xFF3B739F), primaryDark: Color(0xFF2D587A), primaryLight: Color(0xFF4E81A8),
    secondary: Color(0xFFF3C11D), background: Color(0xFFF8F0E5), card: Color(0xFFFCF9F5),
    text: Color(0xFF222222), muted: Color(0xFF6B6B6B), weave: Weave.blotches,
  ),
  AppPalette(
    id: 'sepia', name: 'Sépia', note: 'Couro gravado a seco e papel envelhecido', dark: false,
    primary: Color(0xFF7B4B2A), primaryDark: Color(0xFF5C361D), primaryLight: Color(0xFF95653F),
    secondary: Color(0xFFD9A441), background: Color(0xFFEADFCB), card: Color(0xFFFBF7EE),
    text: Color(0xFF2E241C), muted: Color(0xFF6D6054), weave: Weave.tooling,
  ),
  AppPalette(
    id: 'forest', name: 'Floresta', note: 'Ramos numa encadernação verde-musgo', dark: false,
    primary: Color(0xFF3F7D58), primaryDark: Color(0xFF2B5A3E), primaryLight: Color(0xFF58936F),
    secondary: Color(0xFFE8B84A), background: Color(0xFFF1F4EA), card: Color(0xFFFAFCF6),
    text: Color(0xFF1F2A22), muted: Color(0xFF5F6C66), weave: Weave.leaves,
  ),
  AppPalette(
    id: 'ocean', name: 'Oceano', note: 'As ondas de um atlas antigo', dark: false,
    primary: Color(0xFF1F5F8B), primaryDark: Color(0xFF154666), primaryLight: Color(0xFF3B7AA6),
    secondary: Color(0xFFF2B134), background: Color(0xFFDCE7EF), card: Color(0xFFF7FAFC),
    text: Color(0xFF1B2731), muted: Color(0xFF576778), weave: Weave.waves,
  ),
  AppPalette(
    id: 'bordeaux', name: 'Bordô', note: 'Guarda de papel marmorizado, em vinho', dark: false,
    primary: Color(0xFF8A2C3B), primaryDark: Color(0xFF67202C), primaryLight: Color(0xFFA2475A),
    secondary: Color(0xFFE5B647), background: Color(0xFFEFE4E0), card: Color(0xFFFCF8F7),
    text: Color(0xFF2B1D1F), muted: Color(0xFF735E61), weave: Weave.marble,
  ),
  AppPalette(
    id: 'rose', name: 'Rosa antigo', note: 'Papel de carta e flor seca', dark: false,
    primary: Color(0xFFA24B65), primaryDark: Color(0xFF7C354C), primaryLight: Color(0xFFB8647D),
    secondary: Color(0xFFF0B74B), background: Color(0xFFF8EDEE), card: Color(0xFFFDF8F8),
    text: Color(0xFF2A1F22), muted: Color(0xFF715F64), weave: Weave.flowers,
  ),
  AppPalette(
    id: 'lavender', name: 'Lavanda', note: 'Poesia e fitas de cetim', dark: false,
    primary: Color(0xFF6A5A9C), primaryDark: Color(0xFF4F4278), primaryLight: Color(0xFF8475B3),
    secondary: Color(0xFFF0B95A), background: Color(0xFFE9E4F2), card: Color(0xFFFBFAFD),
    text: Color(0xFF262233), muted: Color(0xFF67617C), weave: Weave.ribbons,
  ),
  AppPalette(
    id: 'sunflower', name: 'Girassol', note: 'Um campo aberto na edição de bolso', dark: false,
    primary: Color(0xFF93600D), primaryDark: Color(0xFF6F4808), primaryLight: Color(0xFFAD7A26),
    secondary: Color(0xFF3F7D74), background: Color(0xFFF3E7C9), card: Color(0xFFFFFBF0),
    text: Color(0xFF2F2615), muted: Color(0xFF6F6145), weave: Weave.suns,
  ),
  AppPalette(
    id: 'graphite', name: 'Grafite', note: 'Lápis, régua e caderno quadriculado', dark: false,
    primary: Color(0xFF46525E), primaryDark: Color(0xFF333C45), primaryLight: Color(0xFF5E6B78),
    secondary: Color(0xFFE3A33B), background: Color(0xFFE4E6E9), card: Color(0xFFFAFAFB),
    text: Color(0xFF1E2226), muted: Color(0xFF5F676F), weave: Weave.grid,
  ),
  AppPalette(
    id: 'azulejo', name: 'Azulejo', note: 'Cobalto sobre branco, de fachada antiga', dark: false,
    primary: Color(0xFF2B55A8), primaryDark: Color(0xFF1C3C7E), primaryLight: Color(0xFF5077C2),
    secondary: Color(0xFFF5C445), background: Color(0xFFE9EEF6), card: Color(0xFFFFFFFF),
    text: Color(0xFF172136), muted: Color(0xFF566179), weave: Weave.tiles,
  ),
  AppPalette(
    id: 'cordel', name: 'Cordel', note: 'Xilogravura de feira em papel colorido', dark: false,
    primary: Color(0xFFB03A2A), primaryDark: Color(0xFF842718), primaryLight: Color(0xFFC75F4D),
    secondary: Color(0xFFF2BE3E), background: Color(0xFFF6E6C6), card: Color(0xFFFFF9EC),
    text: Color(0xFF241812), muted: Color(0xFF6C5A48), weave: Weave.woodcut,
  ),
  // ── escuros ──
  AppPalette(
    id: 'biblio_dark', name: 'Biblio à noite', note: 'O mesmo roxo, com a luz apagada', dark: true,
    primary: Color(0xFF8C4A7D), primaryDark: Color(0xFF6A3360), primaryLight: Color(0xFFD9A0CC),
    secondary: Color(0xFFE9B44C), background: Color(0xFF180F16), card: Color(0xFF261A23),
    text: Color(0xFFF1E6D2), muted: Color(0xFFB3A0AA), band: Color(0xFF451A38), weave: Weave.beth,
  ),
  AppPalette(
    id: 'night', name: 'Noturno', note: 'As fases da lua, depois das dez', dark: true,
    primary: Color(0xFF3D79A8), primaryDark: Color(0xFF2E5F86), primaryLight: Color(0xFF7FAED3),
    secondary: Color(0xFFF3C11D), background: Color(0xFF14181D), card: Color(0xFF1E252C),
    text: Color(0xFFEDEDED), muted: Color(0xFF9AA3AB), band: Color(0xFF24496A), weave: Weave.moons,
  ),
  AppPalette(
    id: 'lamp', name: 'Abajur', note: 'Luz âmbar sobre a página', dark: true,
    primary: Color(0xFFA66729), primaryDark: Color(0xFF85511E), primaryLight: Color(0xFFE0A458),
    secondary: Color(0xFF8FB8A8), background: Color(0xFF1B1712), card: Color(0xFF27211A),
    text: Color(0xFFF1E8DC), muted: Color(0xFFA89C8C), band: Color(0xFF6B4119), weave: Weave.lamps,
  ),
  AppPalette(
    id: 'emerald', name: 'Esmeralda', note: 'Salão art déco com luminária verde', dark: true,
    primary: Color(0xFF2E8466), primaryDark: Color(0xFF22664E), primaryLight: Color(0xFF6CC4A1),
    secondary: Color(0xFFE8C46A), background: Color(0xFF0E1C18), card: Color(0xFF172B25),
    text: Color(0xFFE6F0EC), muted: Color(0xFF93A9A1), band: Color(0xFF1C5543), weave: Weave.deco,
  ),
  AppPalette(
    id: 'plum', name: 'Ameixa', note: 'Poltrona de veludo em capitonê', dark: true,
    primary: Color(0xFF7E5AA8), primaryDark: Color(0xFF634587), primaryLight: Color(0xFFC4A4E8),
    secondary: Color(0xFFF0C36A), background: Color(0xFF18131D), card: Color(0xFF241C2B),
    text: Color(0xFFEEE8F3), muted: Color(0xFFA69CB0), band: Color(0xFF51397A), weave: Weave.tufted,
  ),
  AppPalette(
    id: 'stars', name: 'Constelações', note: 'Mapa do céu em azul de meia-noite', dark: true,
    primary: Color(0xFF4A62B8), primaryDark: Color(0xFF334689), primaryLight: Color(0xFF9DB0F2),
    secondary: Color(0xFFF2D27A), background: Color(0xFF0E1226), card: Color(0xFF191F3A),
    text: Color(0xFFE9ECF8), muted: Color(0xFFA0A8C6), band: Color(0xFF1C2654), weave: Weave.constellations,
  ),
  AppPalette(
    id: 'vitral', name: 'Vitral', note: 'Vinho e ouro, chumbo entre os vidros', dark: true,
    primary: Color(0xFFA83A56), primaryDark: Color(0xFF7D2740), primaryLight: Color(0xFFEE93A8),
    secondary: Color(0xFFE9BE55), background: Color(0xFF1A0F14), card: Color(0xFF291A20),
    text: Color(0xFFF5E9EC), muted: Color(0xFFB59EA5), band: Color(0xFF74253F), weave: Weave.glass,
  ),
  AppPalette(
    id: 'amoled', name: 'Preto total', note: 'Economiza bateria em telas OLED', dark: true,
    primary: Color(0xFF3C78B4), primaryDark: Color(0xFF2D5D8C), primaryLight: Color(0xFF7FB2E5),
    secondary: Color(0xFFF3C11D), background: Color(0xFF000000), card: Color(0xFF121316),
    text: Color(0xFFF2F2F2), muted: Color(0xFF9A9A9A),
    band: Color(0xFF0F1D2A), weave: Weave.grid, // um cabeçalho azul aceso desmentiria o nome
  ),
];

AppPalette paletteById(String? id) =>
    kPalettes.firstWhere((p) => p.id == id, orElse: () => kPalettes.first);

/// Família dos títulos (livros, telas, números grandes). `null` = a do sistema.
class AppTypeface extends ThemeExtension<AppTypeface> {
  final String? display;
  const AppTypeface(this.display);
  @override
  AppTypeface copyWith({String? display}) => AppTypeface(display ?? this.display);
  @override
  AppTypeface lerp(ThemeExtension<AppTypeface>? other, double t) =>
      t < .5 ? this : (other as AppTypeface? ?? this);
}

const kSerifFamily = 'Literata';

extension PaletteContext on BuildContext {
  AppPalette get pal => Theme.of(this).extension<AppPalette>()!;

  /// Aplica a família de títulos (Literata, se ligada) a um estilo.
  TextStyle display(TextStyle base) {
    final f = Theme.of(this).extension<AppTypeface>()?.display;
    return f == null ? base : base.copyWith(fontFamily: f);
  }
}

/// Relógio de 24 horas em todo o app. Em português o seletor de hora desenha 24
/// horas, mas, com o celular em 12 h, recusava digitar "14".
Widget withClock24(BuildContext context, Widget child) =>
    MediaQuery(data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true), child: child);

ThemeData buildTheme([AppPalette? palette, bool serifTitles = true]) {
  final p = palette ?? kPalettes.first;
  final display = serifTitles ? kSerifFamily : null;
  final scheme = ColorScheme.fromSeed(
    seedColor: p.primary,
    brightness: p.dark ? Brightness.dark : Brightness.light,
  ).copyWith(
    primary: p.primary,
    onPrimary: p.onPrimary,
    secondary: p.secondary,
    onSecondary: Colors.black,
    // seleção (segmentos, chips, indicadores): um tom da cor do tema, não a
    // cor "sorteada" pelo fromSeed (que dava salmão na Sépia, por exemplo)
    secondaryContainer: Color.lerp(p.card, p.primary, p.dark ? .38 : .2),
    onSecondaryContainer: p.text,
    primaryContainer: Color.lerp(p.card, p.primary, p.dark ? .38 : .2),
    onPrimaryContainer: p.text,
    surface: p.card,
    // calendário, relógio e afins: o papel do tema, não o cinza sorteado
    surfaceContainerLowest: p.card,
    surfaceContainerLow: p.card,
    surfaceContainer: p.card,
    surfaceContainerHigh: p.card,
    surfaceContainerHighest: p.sunken,
    onSurface: p.text,
    onSurfaceVariant: p.muted,
    outline: p.muted,
    outlineVariant: p.hairline,
    error: p.danger,
    onError: p.dark ? const Color(0xFF1E1A16) : Colors.white,
  );
  final base = ThemeData(useMaterial3: true, brightness: p.dark ? Brightness.dark : Brightness.light);
  TextStyle? d(TextStyle? s) => display == null ? s : s?.copyWith(fontFamily: display);
  final t = base.textTheme.apply(bodyColor: p.text, displayColor: p.text);
  final textTheme = t.copyWith(
    displayLarge: d(t.displayLarge),
    displayMedium: d(t.displayMedium),
    displaySmall: d(t.displaySmall),
    headlineLarge: d(t.headlineLarge),
    headlineMedium: d(t.headlineMedium),
    headlineSmall: d(t.headlineSmall),
    titleLarge: d(t.titleLarge),
  );
  return ThemeData(
    useMaterial3: true,
    brightness: p.dark ? Brightness.dark : Brightness.light,
    colorScheme: scheme,
    textTheme: textTheme,
    extensions: [p, AppTypeface(display)],
    scaffoldBackgroundColor: p.background,
    canvasColor: p.background,
    iconTheme: IconThemeData(color: p.text),
    appBarTheme: AppBarTheme(
      backgroundColor: p.header,
      foregroundColor: p.onPrimary,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: TextStyle(
          fontFamily: display, fontSize: 21, fontWeight: FontWeight.w600, color: p.onPrimary),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(bottom: Radius.circular(26))),
    ),
    cardTheme: CardThemeData(
      color: p.card,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: p.background,
      surfaceTintColor: Colors.transparent,
      dragHandleColor: p.muted,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
    ),
    // como as folhas: os campos (na cor do cartão) aparecem sobre ela
    dialogTheme: DialogThemeData(backgroundColor: p.background, surfaceTintColor: Colors.transparent),
    popupMenuTheme: PopupMenuThemeData(color: p.card, surfaceTintColor: Colors.transparent),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: p.dark ? p.text : const Color(0xFF2B2B2B),
      contentTextStyle: textTheme.bodyMedium!.copyWith(color: p.dark ? p.background : Colors.white),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: p.primary,
        foregroundColor: p.onPrimary,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: p.accent,
        side: BorderSide(color: p.accent.withValues(alpha: .6)),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(foregroundColor: p.accent),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? p.primary : p.muted),
      trackColor: WidgetStateProperty.resolveWith((s) =>
          s.contains(WidgetState.selected) ? p.primary.withValues(alpha: .35) : p.muted.withValues(alpha: .25)),
    ),
    radioTheme: RadioThemeData(
      fillColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? p.accent : p.muted),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(color: p.mark),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: p.card,
      labelStyle: TextStyle(color: p.muted),
      floatingLabelStyle: TextStyle(color: p.accent),
      // Preenchido com o rótulo por dentro (com contorno, ele ficaria em cima da borda).
      border: UnderlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: p.secondary,
      foregroundColor: ThemeData.estimateBrightnessForColor(p.secondary) == Brightness.light ? const Color(0xFF1E1E1E) : Colors.white,
      elevation: 4,
      highlightElevation: 6,
      shape: const StadiumBorder(),
      extendedTextStyle: textTheme.labelLarge!.copyWith(fontSize: 15, fontWeight: FontWeight.w600),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: ButtonStyle(
        side: WidgetStatePropertyAll(BorderSide(color: p.hairline)),
        backgroundColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? p.primary : p.card),
        foregroundColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? p.onPrimary : p.text),
        textStyle: WidgetStatePropertyAll(textTheme.labelLarge!.copyWith(fontSize: 13.5, fontWeight: FontWeight.w600)),
      ),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: p.card,
      selectedColor: p.chosen,
      side: BorderSide(color: p.hairline),
      shape: const StadiumBorder(),
      labelStyle: textTheme.labelLarge!.copyWith(color: p.text, fontSize: 13.5, fontWeight: FontWeight.w500),
      iconTheme: IconThemeData(color: p.accent, size: 18),
      deleteIconColor: p.text,
    ),
    // O trecho por percorrer precisa aparecer também sobre o cartão claro.
    sliderTheme: SliderThemeData(inactiveTrackColor: p.muted.withValues(alpha: .28)),
    badgeTheme: BadgeThemeData(backgroundColor: p.primary, textColor: Colors.white),
    listTileTheme: ListTileThemeData(iconColor: p.accent, textColor: p.text, selectedColor: p.accent),
    dividerTheme: DividerThemeData(color: p.hairline),
  );
}

/// As barras do Android sobre as telas do app: em cima, relógio e bateria claros,
/// porque todo cabeçalho é escuro; embaixo, [bottom] (ou o fundo do tema).
SystemUiOverlayStyle barsOver(BuildContext context, {Color? bottom}) {
  final p = context.pal;
  final color = bottom ?? p.background;
  return SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.light,
    statusBarBrightness: Brightness.dark,
    systemNavigationBarColor: color,
    systemNavigationBarIconBrightness: p.dark ? Brightness.light : Brightness.dark,
    systemNavigationBarContrastEnforced: false,
  );
}
