import 'package:flutter/material.dart';

import '../../../app/theme/app_theme.dart';

@immutable
class LaporanStyle {
  const LaporanStyle._({
    required this.background,
    required this.surface,
    required this.surfaceRaised,
    required this.ink,
    required this.secondary,
    required this.accent,
    required this.selection,
    required this.onSelection,
    required this.outline,
    required this.divider,
    required this.transaction,
    required this.onTransaction,
    required this.transactionValue,
    required this.transactionDivider,
    required this.historyBackground,
    required this.negative,
    required this.negativeBackground,
    required this.chartDecrease,
    required this.tooltipBackground,
    required this.tooltipText,
    required this.isDark,
  });

  static LaporanStyle of(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? _dark : _light;

  static const lightAccent = Color(0xFF003FB0);

  static const _light = LaporanStyle._(
    background: Color(0xFFF7F6F2),
    surface: Colors.white,
    surfaceRaised: Color(0xFFF3F6F5),
    ink: Color(0xFF061D2D),
    secondary: Color(0xFF434654),
    accent: lightAccent,
    selection: Color(0xFFDBE1FF),
    onSelection: Color(0xFF003FB0),
    outline: Color(0xFFC3C6D6),
    divider: Color(0xFFECEEED),
    transaction: Color(0xFF1D3243),
    onTransaction: Color(0xFFE6F2FF),
    transactionValue: Colors.white,
    transactionDivider: Colors.white24,
    historyBackground: Color(0x1AFFFFFF),
    negative: Color(0xFFBA1A1A),
    negativeBackground: Color(0xFFFFDAD6),
    chartDecrease: Color(0xFFB3261E),
    tooltipBackground: Color(0xFF061D2D),
    tooltipText: Colors.white,
    isDark: false,
  );

  static final _systemDark = AppTheme.darkScheme;
  static final _dark = LaporanStyle._(
    background: const Color(0xFF10161E),
    surface: _systemDark.surface,
    surfaceRaised: _systemDark.surfaceContainerHighest,
    ink: _systemDark.onSurface,
    secondary: _systemDark.onSurfaceVariant,
    accent: _systemDark.primary,
    selection: const Color(0xFF263C63),
    onSelection: const Color(0xFFBED1FF),
    outline: _systemDark.outline,
    divider: _systemDark.outlineVariant,
    transaction: _systemDark.surface,
    onTransaction: _systemDark.onSurfaceVariant,
    transactionValue: _systemDark.onSurface,
    transactionDivider: _systemDark.outlineVariant,
    historyBackground: _systemDark.surfaceContainerHighest,
    negative: _systemDark.error,
    negativeBackground: _systemDark.errorContainer,
    chartDecrease: _systemDark.error,
    tooltipBackground: _systemDark.surfaceContainerHighest,
    tooltipText: _systemDark.onSurface,
    isDark: true,
  );

  final Color background;
  final Color surface;
  final Color surfaceRaised;
  final Color ink;
  final Color secondary;
  final Color accent;
  final Color selection;
  final Color onSelection;
  final Color outline;
  final Color divider;
  final Color transaction;
  final Color onTransaction;
  final Color transactionValue;
  final Color transactionDivider;
  final Color historyBackground;
  final Color negative;
  final Color negativeBackground;
  final Color chartDecrease;
  final Color tooltipBackground;
  final Color tooltipText;
  final bool isDark;
}
