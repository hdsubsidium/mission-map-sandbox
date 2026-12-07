import 'package:material_ui/material_ui.dart';

import '../models/zone.dart';

/// Paper-map palette: warm background, ink lines, muted zone colours.
abstract final class MapTheme {
  static const Color paper = Color(0xFFF4EFE4);
  static const Color paperShade = Color(0xFFE7DFCF);
  static const Color ink = Color(0xFF26302B);
  static const Color mutedInk = Color(0xFF6B756E);
  static const Color accent = Color(0xFF1F6F5C);
  static const Color grid = Color(0xFF8A9A8F);
  static const Color panel = Color(0xFFFBF8F1);

  static const Color advisory = Color(0xFFB07A18);
  static const Color restricted = Color(0xFFA63D40);
  static const Color protected = Color(0xFF2E7D5B);

  static Color zoneColor(ZoneKind kind) => switch (kind) {
    ZoneKind.advisory => advisory,
    ZoneKind.restricted => restricted,
    ZoneKind.protected => protected,
  };

  static ThemeData build() {
    final scheme = ColorScheme.fromSeed(
      seedColor: accent,
      brightness: Brightness.light,
    ).copyWith(surface: panel, onSurface: ink);

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: paperShade,
      fontFamily: 'Roboto',
      textTheme: const TextTheme(
        titleLarge: TextStyle(
          color: ink,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.2,
        ),
        titleMedium: TextStyle(color: ink, fontWeight: FontWeight.w600),
        bodyMedium: TextStyle(color: ink),
        bodySmall: TextStyle(color: mutedInk),
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: panel,
        foregroundColor: ink,
        elevation: 0,
        scrolledUnderElevation: 1,
        centerTitle: false,
      ),
      dividerTheme: const DividerThemeData(color: paperShade, thickness: 1),
      inputDecorationTheme: InputDecorationTheme(
        isDense: true,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: paperShade),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: paperShade),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: accent, width: 1.5),
        ),
      ),
      tooltipTheme: const TooltipThemeData(
        waitDuration: Duration(milliseconds: 400),
      ),
    );
  }
}
