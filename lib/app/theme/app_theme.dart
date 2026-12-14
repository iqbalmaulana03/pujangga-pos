import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app_semantic_colors.dart';

class AppTheme {
  static SystemUiOverlayStyle systemBars(Brightness brightness) {
    final icons = brightness == Brightness.dark
        ? Brightness.light
        : Brightness.dark;
    return SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarBrightness: brightness,
      statusBarIconBrightness: icons,
      systemNavigationBarColor: Colors.transparent,
      systemNavigationBarIconBrightness: icons,
    );
  }

  static final ColorScheme darkScheme = _darkScheme();

  static ColorScheme _darkScheme() {
    const primary = Color(0xFF9BB9FF);
    const surface = Color(0xFF19232E);
    const input = Color(0xFF202D3A);
    const secondaryText = Color(0xFFB4C2D1);
    const status = AppSemanticColors.dark;
    return ColorScheme.fromSeed(
      seedColor: primary,
      brightness: Brightness.dark,
      primary: primary,
      onPrimary: const Color(0xFF102343),
      surface: surface,
      surfaceContainer: surface,
      surfaceContainerHighest: input,
      onSurface: const Color(0xFFEDF3F9),
      onSurfaceVariant: secondaryText,
      secondaryContainer: const Color(0xFF334971),
      onSecondaryContainer: primary,
      outline: const Color(0xFF6B8095),
      outlineVariant: const Color(0xFF354454),
      error: status.danger.foreground,
      errorContainer: status.danger.background,
      onErrorContainer: status.danger.foreground,
      scrim: Colors.black,
    );
  }

  static ThemeData dark() {
    return _theme(
      darkScheme,
      AppSemanticColors.dark,
      const Color(0xFF10161E),
      darkScheme.surfaceContainerHighest,
    );
  }

  static ThemeData light() {
    const seed = Color(0xFF0D5C56);

    final colorScheme = ColorScheme.fromSeed(
      seedColor: seed,
      brightness: Brightness.light,
      primary: const Color(0xFF0D5C56),
      secondary: const Color(0xFF5F5E5B),
      surface: const Color(0xFFF8FAF8),
    );

    return _theme(
      colorScheme,
      AppSemanticColors.light,
      const Color(0xFFF7F5F0),
      const Color(0xFFF2F4F2),
    );
  }

  static ThemeData _theme(
    ColorScheme colorScheme,
    AppSemanticColors status,
    Color background,
    Color input,
  ) {
    final dark = colorScheme.brightness == Brightness.dark;
    final barrier = colorScheme.scrim.withValues(alpha: dark ? 0.65 : 0.54);
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide(
        color: dark ? colorScheme.outline : colorScheme.outlineVariant,
      ),
    );
    return ThemeData(
      extensions: [status],
      dialogTheme: DialogThemeData(
        backgroundColor: dark ? colorScheme.surface : null,
        barrierColor: barrier,
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: dark ? colorScheme.surface : null,
        modalBackgroundColor: dark ? colorScheme.surface : null,
        modalBarrierColor: barrier,
      ),
      dividerTheme: DividerThemeData(
        color: dark ? colorScheme.outlineVariant : null,
      ),
      snackBarTheme: dark
          ? SnackBarThemeData(
              backgroundColor: colorScheme.surfaceContainerHighest,
              contentTextStyle: TextStyle(color: colorScheme.onSurface),
              actionTextColor: colorScheme.primary,
              closeIconColor: colorScheme.onSurface,
            )
          : null,
      filledButtonTheme: dark
          ? FilledButtonThemeData(
              style: FilledButton.styleFrom(
                backgroundColor: colorScheme.primary,
                foregroundColor: colorScheme.onPrimary,
                disabledBackgroundColor: input,
                disabledForegroundColor: colorScheme.outline,
              ),
            )
          : null,
      colorScheme: colorScheme,
      useMaterial3: true,
      scaffoldBackgroundColor: background,
      appBarTheme: AppBarTheme(
        systemOverlayStyle: systemBars(colorScheme.brightness),
        backgroundColor: colorScheme.surface,
        foregroundColor: colorScheme.onSurface,
        elevation: 0,
      ),
      cardTheme: CardThemeData(
        color: dark ? colorScheme.surface : Colors.white,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: colorScheme.outlineVariant),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: input,
        hintStyle: dark ? TextStyle(color: colorScheme.onSurfaceVariant) : null,
        border: border,
        enabledBorder: border,
        focusedBorder: border.copyWith(
          borderSide: BorderSide(color: colorScheme.primary, width: 1.4),
        ),
        errorBorder: border.copyWith(
          borderSide: BorderSide(color: colorScheme.error),
        ),
        focusedErrorBorder: border.copyWith(
          borderSide: BorderSide(color: colorScheme.error, width: 1.4),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => TextStyle(
            fontSize: 12,
            fontWeight: states.contains(WidgetState.selected)
                ? FontWeight.w700
                : FontWeight.w500,
          ),
        ),
      ),
    );
  }
}
