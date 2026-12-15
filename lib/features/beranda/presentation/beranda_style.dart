import 'package:flutter/material.dart';

import '../../../app/theme/app_semantic_colors.dart';

abstract final class BerandaStyle {
  static const background = Color(0xFFF7F6F2);
  static const ink = Color(0xFF142B3A);
  static const muted = Color(0xFF506577);
  static const primary = Color(0xFF2157D5);
  static const tint = Color(0xFFE8EEFC);
  static const line = Color(0xFFDDDFDB);
  static const neutral = Color(0xFFEFF1F0);

  static ThemeData theme(ThemeData inherited) {
    final colors = inherited.brightness == Brightness.dark
        ? inherited.colorScheme
        : inherited.colorScheme.copyWith(
            primary: primary,
            onPrimary: Colors.white,
            surface: Colors.white,
            onSurface: ink,
            onSurfaceVariant: muted,
            surfaceContainerHighest: neutral,
            secondaryContainer: tint,
            onSecondaryContainer: primary,
            outline: const Color(0xFF89A9F9),
            outlineVariant: line,
          );
    return inherited.copyWith(
      colorScheme: colors,
      textTheme: inherited.textTheme.apply(
        fontFamily: 'Geist',
        bodyColor: colors.onSurface,
        displayColor: colors.onSurface,
      ),
      dividerTheme: DividerThemeData(color: colors.outlineVariant),
    );
  }

  static StatusColors warning(ThemeData theme) =>
      (theme.extension<AppSemanticColors>() ??
              (theme.brightness == Brightness.dark
                  ? AppSemanticColors.dark
                  : AppSemanticColors.light))
          .warning;
}
