import 'package:flutter/material.dart';

/// Palette and type scale scoped to the Pengeluaran Stitch frames.
class ExpenseTheme extends StatelessWidget {
  const ExpenseTheme({required this.builder, super.key});

  final WidgetBuilder builder;

  static const _background = Color(0xFFFAF9F5);
  static const _ink = Color(0xFF1B1C1A);
  static const _secondaryInk = Color(0xFF434654);
  static const _border = Color(0xFFC3C6D6);
  static const _blue = Color(0xFF2157D5);
  static const darkReadOnlyText = Color(0xFFCFD9E5);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final colors = dark
        ? theme.colorScheme.copyWith(
            primaryContainer: const Color(0xFF263C63),
            onPrimaryContainer: const Color(0xFFBED1FF),
            surfaceContainerHigh: const Color(0xFF303B48),
          )
        : theme.colorScheme.copyWith(
            primary: _blue,
            onPrimary: Colors.white,
            primaryContainer: const Color(0xFFDBE1FF),
            onPrimaryContainer: const Color(0xFF00174A),
            surface: Colors.white,
            surfaceContainerLowest: Colors.white,
            surfaceContainerLow: const Color(0xFFF5F4F0),
            surfaceContainerHighest: const Color(0xFFF5F4F0),
            onSurface: _ink,
            onSurfaceVariant: _secondaryInk,
            outline: _border,
            outlineVariant: _border,
            secondaryContainer: const Color(0xFFCEE5FA),
            onSecondaryContainer: const Color(0xFF334959),
            error: const Color(0xFFBA1A1A),
            onError: Colors.white,
          );
    final text = theme.textTheme.apply(
      fontFamily: 'Geist',
      bodyColor: colors.onSurface,
      displayColor: colors.onSurface,
    );
    final expenseTheme = theme.copyWith(
      colorScheme: colors,
      scaffoldBackgroundColor: dark
          ? theme.scaffoldBackgroundColor
          : _background,
      textTheme: text.copyWith(
        headlineMedium: text.headlineMedium?.copyWith(
          fontSize: 32,
          height: 38 / 32,
          letterSpacing: -.64,
          fontWeight: FontWeight.w700,
        ),
        titleLarge: text.titleLarge?.copyWith(
          fontSize: 20,
          height: 26 / 20,
          letterSpacing: -.2,
          fontWeight: FontWeight.w700,
        ),
        titleMedium: text.titleMedium?.copyWith(
          fontSize: 18,
          height: 24 / 18,
          letterSpacing: -.09,
          fontWeight: FontWeight.w600,
        ),
        bodyLarge: text.bodyLarge?.copyWith(fontSize: 16, height: 1.5),
        bodyMedium: text.bodyMedium?.copyWith(fontSize: 14, height: 20 / 14),
        bodySmall: text.bodySmall?.copyWith(fontSize: 13, height: 18 / 13),
        labelLarge: text.labelLarge?.copyWith(
          fontSize: 15,
          height: 20 / 15,
          fontWeight: FontWeight.w600,
        ),
        labelMedium: text.labelMedium?.copyWith(
          fontSize: 13,
          height: 16 / 13,
          fontWeight: FontWeight.w500,
        ),
      ),
      cardTheme: theme.cardTheme.copyWith(
        color: colors.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: colors.outline),
        ),
      ),
      appBarTheme: theme.appBarTheme.copyWith(
        titleTextStyle: TextStyle(
          fontFamily: 'Geist',
          color: colors.onSurface,
          fontSize: 20,
          height: 26 / 20,
          fontWeight: FontWeight.w700,
          letterSpacing: -.2,
        ),
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
      ),
      popupMenuTheme: theme.popupMenuTheme.copyWith(color: colors.surface),
    );
    return Theme(
      data: expenseTheme,
      child: Builder(builder: builder),
    );
  }
}
