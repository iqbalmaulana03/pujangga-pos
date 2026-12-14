import 'package:flutter/material.dart';

class CatalogTheme {
  CatalogTheme._();

  static const background = Color(0xFFF7F6F2);
  static const ink = Color(0xFF142B3A);
  static const secondary = Color(0xFF526779);
  static const accent = Color(0xFF2157D5);
  static const danger = Color(0xFF962A36);
  static const selection = Color(0xFFEAF0FE);
  static const divider = Color(0xFFE1E3DF);
  static const searchBorder = Color(0xFFC8D0D4);
  static const chipBorder = Color(0xFFCBD3D7);
  static const iconBackground = Color(0xFFEEF0F2);
  static const availableBackground = Color(0xFFE7F5ED);
  static const availableText = Color(0xFF14613E);

  static ThemeData of(BuildContext context) {
    final theme = Theme.of(context);
    return theme.copyWith(
      colorScheme: theme.colorScheme.copyWith(
        primary: accent,
        onPrimary: Colors.white,
        surface: Colors.white,
        onSurface: ink,
        onSurfaceVariant: secondary,
      ),
      // These controls still use the light catalog surfaces in both modes.
      chipTheme: theme.chipTheme.copyWith(
        backgroundColor: Colors.white,
        labelStyle: const TextStyle(color: secondary),
        secondaryLabelStyle: const TextStyle(color: accent),
      ),
      inputDecorationTheme: theme.inputDecorationTheme.copyWith(
        hintStyle: const TextStyle(color: secondary),
        fillColor: Colors.white,
      ),
      textTheme: theme.textTheme.apply(
        fontFamily: 'Geist',
        bodyColor: ink,
        displayColor: ink,
      ),
      textSelectionTheme: const TextSelectionThemeData(
        cursorColor: accent,
        selectionColor: selection,
        selectionHandleColor: accent,
      ),
      bottomSheetTheme: theme.bottomSheetTheme.copyWith(
        dragHandleColor: searchBorder,
        dragHandleSize: const Size(30, 4),
      ),
    );
  }
}
