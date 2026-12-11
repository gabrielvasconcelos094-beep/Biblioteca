import 'package:flutter/material.dart';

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

/// Paleta completa de um tema; os widgets leem `context.pal`.
class AppPalette extends ThemeExtension<AppPalette> {
  final String id;
  final String name;
  final bool dark;
  final Color primary, primaryDark, primaryLight, secondary, background, card, text, muted;
  const AppPalette({
    required this.id,
    required this.name,
    required this.dark,
    required this.primary,
    required this.primaryDark,
    required this.primaryLight,
    required this.secondary,
    required this.background,
    required this.card,
    required this.text,
    required this.muted,
  });
  Color get onPrimary => Colors.white;

  @override
  AppPalette copyWith() => this;
  @override
  AppPalette lerp(ThemeExtension<AppPalette>? other, double t) => t < .5 ? this : (other as AppPalette? ?? this);
}

const kPalettes = <AppPalette>[
  // Padrão: azul-petróleo sobre bege (cores amostradas das capturas de tela do usuário).
  AppPalette(
    id: 'teal', name: 'Verde-azulado', dark: false,
    primary: Color(0xFF008081), primaryDark: Color(0xFF006566), primaryLight: Color(0xFF33999A),
    secondary: Color(0xFFF3C11D), background: Color(0xFFD6C7B0), card: Color(0xFFF9F8F6),
    text: Color(0xFF3A3A3A), muted: Color(0xFF8A8A8A),
  ),
  AppPalette(
    id: 'classic', name: 'Clássico claro', dark: false,
    primary: Color(0xFF3B739F), primaryDark: Color(0xFF2D587A), primaryLight: Color(0xFF4E81A8),
    secondary: Color(0xFFF3C11D), background: Color(0xFFF8F0E5), card: Color(0xFFFCF9F5),
    text: Color(0xFF222222), muted: Color(0xFF6B6B6B),
  ),
  AppPalette(
    id: 'forest', name: 'Floresta', dark: false,
    primary: Color(0xFF3F7D58), primaryDark: Color(0xFF2B5A3E), primaryLight: Color(0xFF58936F),
    secondary: Color(0xFFE8B84A), background: Color(0xFFF1F4EA), card: Color(0xFFFAFCF6),
    text: Color(0xFF1F2A22), muted: Color(0xFF63706A),
  ),
  AppPalette(
    id: 'rose', name: 'Rosa antigo', dark: false,
    primary: Color(0xFFA24B65), primaryDark: Color(0xFF7C354C), primaryLight: Color(0xFFB8647D),
    secondary: Color(0xFFF0B74B), background: Color(0xFFF8EDEE), card: Color(0xFFFDF8F8),
    text: Color(0xFF2A1F22), muted: Color(0xFF75666A),
  ),
  AppPalette(
    id: 'night', name: 'Noturno', dark: true,
    primary: Color(0xFF6FA3CC), primaryDark: Color(0xFF4E81A8), primaryLight: Color(0xFF8DB8DA),
    secondary: Color(0xFFF3C11D), background: Color(0xFF14181D), card: Color(0xFF1E252C),
    text: Color(0xFFEDEDED), muted: Color(0xFF9AA3AB),
  ),
];

AppPalette paletteById(String? id) =>
    kPalettes.firstWhere((p) => p.id == id, orElse: () => kPalettes.first);

extension PaletteContext on BuildContext {
  AppPalette get pal => Theme.of(this).extension<AppPalette>()!;
}

ThemeData buildTheme([AppPalette? palette]) {
  final p = palette ?? kPalettes.first;
  final scheme = ColorScheme.fromSeed(
    seedColor: p.primary,
    brightness: p.dark ? Brightness.dark : Brightness.light,
  ).copyWith(
    primary: p.primary,
    onPrimary: p.dark ? Colors.black : Colors.white,
    secondary: p.secondary,
    onSecondary: Colors.black,
    surface: p.card,
    onSurface: p.text,
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    extensions: [p],
    scaffoldBackgroundColor: p.background,
    canvasColor: p.background,
    appBarTheme: AppBarTheme(
      backgroundColor: p.primary,
      foregroundColor: p.dark ? Colors.black : Colors.white,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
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
    ),
    dialogTheme: DialogThemeData(backgroundColor: p.card, surfaceTintColor: Colors.transparent),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: p.primary,
        foregroundColor: p.dark ? Colors.black : Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
      ),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? p.primary : p.muted),
      trackColor: WidgetStateProperty.resolveWith((s) =>
          s.contains(WidgetState.selected) ? p.primary.withValues(alpha: .35) : p.muted.withValues(alpha: .25)),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: p.card,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
    ),
    dividerTheme: DividerThemeData(color: p.muted.withValues(alpha: .2)),
  );
}
