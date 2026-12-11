import 'package:flutter/material.dart';

/// Paleta do tema padrão "Classic Light" lida do original (valores ARGB salvos
/// em `_main/user.theme`): primária #3B739F, secundária #F3C11D, fundo #F8F0E5,
/// cartão #FCF9F5. Só as cores são reproduzidas; nenhum recurso gráfico do
/// Bookmory é reutilizado.
abstract final class BibliotecaColors {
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

ThemeData buildTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: BibliotecaColors.primary,
    primary: BibliotecaColors.primary,
    onPrimary: BibliotecaColors.onPrimary,
    secondary: BibliotecaColors.secondary,
    onSecondary: Colors.black,
    surface: BibliotecaColors.card,
    brightness: Brightness.light,
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: BibliotecaColors.background,
    cardTheme: CardThemeData(
      color: BibliotecaColors.card,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: BibliotecaColors.primary,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: BibliotecaColors.card,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide.none,
      ),
    ),
  );
}
