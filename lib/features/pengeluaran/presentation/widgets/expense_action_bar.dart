import 'package:flutter/material.dart';

class ExpenseActionBar extends StatelessWidget {
  const ExpenseActionBar({
    required this.onPressed,
    required this.label,
    this.busy = false,
    this.showDivider = true,
    this.surfaceInLight = false,
    super.key,
  });

  final VoidCallback? onPressed;
  final String label;
  final bool busy;
  final bool showDivider;
  final bool surfaceInLight;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: dark || surfaceInLight
              ? colors.surface
              : theme.scaffoldBackgroundColor,
          border: dark || showDivider
              ? Border(top: BorderSide(color: colors.outlineVariant))
              : null,
        ),
        child: SafeArea(
          top: false,
          minimum: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: onPressed,
              style: FilledButton.styleFrom(
                minimumSize: const Size(0, 48),
                textStyle:
                    (dark
                            ? theme.textTheme.titleMedium
                            : theme.textTheme.labelLarge)
                        ?.copyWith(fontWeight: FontWeight.w700),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: busy
                  ? SizedBox.square(
                      dimension: 24,
                      child: CircularProgressIndicator(
                        color: colors.primary,
                        strokeWidth: 2,
                        semanticsLabel: 'Menyimpan pengeluaran',
                      ),
                    )
                  : Text(label),
            ),
          ),
        ),
      ),
    );
  }
}
