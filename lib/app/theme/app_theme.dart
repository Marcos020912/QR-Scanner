import 'package:flutter/material.dart';

ThemeData buildVentasExpressTheme() {
  const primary = Color(0xFF175A3A);

  return ThemeData(
    useMaterial3: true,
    colorScheme: ColorScheme.fromSeed(seedColor: primary),
    appBarTheme: const AppBarTheme(centerTitle: false),
  );
}

ThemeData buildVentasExpressDarkTheme() {
  const primary = Color(0xFF2D7D56);
  const background = Color(0xFF0E1320);
  const surface = Color(0xFF151C2D);

  final scheme = ColorScheme.fromSeed(
    seedColor: primary,
    brightness: Brightness.dark,
    surface: surface,
  );

  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme.copyWith(
      surface: surface,
      surfaceContainerHighest: const Color(0xFF1E2940),
    ),
    scaffoldBackgroundColor: background,
    appBarTheme: const AppBarTheme(
      centerTitle: false,
      backgroundColor: Color(0xFF10192A),
    ),
    cardTheme: const CardThemeData(color: Color(0xFF18243A)),
    drawerTheme: const DrawerThemeData(backgroundColor: Color(0xFF121A2B)),
  );
}
