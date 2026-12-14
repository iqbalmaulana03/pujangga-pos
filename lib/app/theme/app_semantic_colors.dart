import 'package:flutter/material.dart';

typedef StatusColors = ({Color background, Color foreground});

@immutable
class AppSemanticColors extends ThemeExtension<AppSemanticColors> {
  const AppSemanticColors({
    required this.success,
    required this.warning,
    required this.danger,
    required this.neutral,
  });

  static const light = AppSemanticColors(
    success: (background: Color(0xFFE7F5ED), foreground: Color(0xFF14613E)),
    warning: (background: Color(0xFFFFF0D7), foreground: Color(0xFF814400)),
    danger: (background: Color(0xFFFFDAD6), foreground: Color(0xFF962A36)),
    neutral: (background: Color(0xFFEFF1F0), foreground: Color(0xFF506577)),
  );

  static const dark = AppSemanticColors(
    success: (background: Color(0xFF18382D), foreground: Color(0xFFA2E8C2)),
    warning: (background: Color(0xFF423119), foreground: Color(0xFFFFD995)),
    danger: (background: Color(0xFF452530), foreground: Color(0xFFFFB4C0)),
    neutral: (background: Color(0xFF303B48), foreground: Color(0xFFCFD9E5)),
  );

  final StatusColors success;
  final StatusColors warning;
  final StatusColors danger;
  final StatusColors neutral;

  @override
  AppSemanticColors copyWith({
    StatusColors? success,
    StatusColors? warning,
    StatusColors? danger,
    StatusColors? neutral,
  }) => AppSemanticColors(
    success: success ?? this.success,
    warning: warning ?? this.warning,
    danger: danger ?? this.danger,
    neutral: neutral ?? this.neutral,
  );

  @override
  AppSemanticColors lerp(AppSemanticColors? other, double t) {
    if (other == null) return this;
    StatusColors blend(StatusColors a, StatusColors b) => (
      background: Color.lerp(a.background, b.background, t)!,
      foreground: Color.lerp(a.foreground, b.foreground, t)!,
    );
    return AppSemanticColors(
      success: blend(success, other.success),
      warning: blend(warning, other.warning),
      danger: blend(danger, other.danger),
      neutral: blend(neutral, other.neutral),
    );
  }
}
