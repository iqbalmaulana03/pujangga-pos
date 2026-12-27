import 'package:flutter/material.dart';

Future<DateTimeRange?> showPujanggaDateRangePicker({
  required BuildContext context,
  required DateTime firstDate,
  required DateTime lastDate,
  DateTimeRange? initialDateRange,
  Color? lightAccent,
}) {
  // Use the page context with the root navigator so a page's captured theme
  // cannot mask a system theme change while the dialog is open.
  return showDateRangePicker(
    context: context,
    useRootNavigator: true,
    firstDate: firstDate,
    lastDate: lastDate,
    initialDateRange: initialDateRange,
    helpText: 'Pilih Rentang Tanggal',
    saveText: 'Simpan',
    confirmText: 'Simpan',
    cancelText: 'Batal',
    builder: (context, child) {
      final theme = Theme.of(context);
      if (theme.brightness == Brightness.light) {
        return Theme(
          data: theme.copyWith(
            colorScheme: theme.colorScheme.copyWith(primary: lightAccent),
          ),
          child: child!,
        );
      }

      final colors = theme.colorScheme;
      const rangeBackground = Color(0xFF263C63);
      return Theme(
        data: theme.copyWith(
          textTheme: theme.textTheme.apply(fontFamily: 'Geist'),
          datePickerTheme: theme.datePickerTheme.copyWith(
            backgroundColor: colors.surface,
            rangePickerBackgroundColor: theme.scaffoldBackgroundColor,
            rangePickerHeaderBackgroundColor: colors.surface,
            rangePickerHeaderForegroundColor: colors.onSurface,
            rangeSelectionBackgroundColor: rangeBackground,
            dayForegroundColor: WidgetStateProperty.resolveWith((states) {
              if (states.contains(WidgetState.selected)) {
                return colors.onPrimary;
              }
              if (states.contains(WidgetState.disabled)) {
                return colors.onSurface.withValues(alpha: 0.38);
              }
              return colors.onSurface;
            }),
            dayBackgroundColor: WidgetStateProperty.resolveWith(
              (states) =>
                  states.contains(WidgetState.selected) ? colors.primary : null,
            ),
          ),
          textButtonTheme: TextButtonThemeData(
            style: TextButton.styleFrom(
              textStyle: theme.textTheme.labelLarge?.copyWith(
                fontFamily: 'Geist',
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
        child: child!,
      );
    },
  );
}
