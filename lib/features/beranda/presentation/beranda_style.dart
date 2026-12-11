import 'package:flutter/material.dart';

abstract final class BerandaStyle {
  static const background = Color(0xFFF7F6F2);
  static const ink = Color(0xFF142B3A);
  static const muted = Color(0xFF506577);
  static const primary = Color(0xFF2157D5);
  static const tint = Color(0xFFE8EEFC);
  static const line = Color(0xFFDDDFDB);
  static const neutral = Color(0xFFEFF1F0);
  static const amberInk = Color(0xFF814400);
  static const amberTint = Color(0xFFFFF0D7);

  static ThemeData theme(ThemeData inherited) => inherited.copyWith(
    textTheme: inherited.textTheme.apply(
      fontFamily: 'Geist',
      bodyColor: ink,
      displayColor: ink,
    ),
    colorScheme: inherited.colorScheme.copyWith(
      primary: primary,
      onPrimary: Colors.white,
      surface: Colors.white,
      onSurface: ink,
    ),
    dividerTheme: const DividerThemeData(color: line),
  );
}
