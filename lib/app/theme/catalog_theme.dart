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

  // Other flows still use the light catalog surfaces.
  static ThemeData listTheme(BuildContext context) {
    final theme = Theme.of(context);
    if (theme.brightness == Brightness.light) return of(context);
    return theme.copyWith(
      bottomSheetTheme: theme.bottomSheetTheme.copyWith(
        dragHandleColor: theme.colorScheme.outline,
        dragHandleSize: const Size(30, 4),
      ),
      textTheme: theme.textTheme.apply(
        fontFamily: 'Geist',
        bodyColor: theme.colorScheme.onSurface,
        displayColor: theme.colorScheme.onSurface,
      ),
    );
  }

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

extension CatalogListColors on BuildContext {
  ColorScheme? get _dark {
    final theme = Theme.of(this);
    return theme.brightness == Brightness.dark ? theme.colorScheme : null;
  }

  Color get catalogSurface => _dark?.surface ?? Colors.white;
  Color get catalogInk => _dark?.onSurface ?? CatalogTheme.ink;
  Color get catalogControl => _dark?.surfaceContainerHighest ?? Colors.white;
  Color get catalogDisabledControl =>
      _dark == null ? const Color(0xFFEFF2F3) : const Color(0xFF161F29);
  Color get catalogSecondary =>
      _dark?.onSurfaceVariant ?? CatalogTheme.secondary;
  Color get catalogAccent => _dark?.primary ?? CatalogTheme.accent;
  Color get catalogDivider => _dark?.outlineVariant ?? CatalogTheme.divider;
  Color get catalogOutline => _dark?.outline ?? CatalogTheme.searchBorder;
  Color get catalogChipBorder => _dark?.outline ?? CatalogTheme.chipBorder;
  Color get catalogSelectedBorder => _dark?.primary ?? const Color(0xFFA9C1FB);
  Color get catalogSelection =>
      _dark == null ? CatalogTheme.selection : const Color(0xFF263C63);
  Color get catalogSelectedText =>
      _dark == null ? CatalogTheme.accent : const Color(0xFFBED1FF);
  Color get catalogIcon =>
      _dark?.surfaceContainerHighest ?? CatalogTheme.iconBackground;
  Color get catalogDanger => _dark?.error ?? CatalogTheme.danger;
}
