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
      final pickerTheme = theme.datePickerTheme.copyWith(
        // Both dates can include a year, and Flutter only flexes the end date.
        rangePickerHeaderHeadlineStyle: MediaQuery.widthOf(context) < 400
            ? theme.textTheme.bodyMedium?.copyWith(
                fontFamily: 'Geist',
                fontWeight: FontWeight.w600,
              )
            : null,
      );
      if (theme.brightness == Brightness.light) {
        return Theme(
          data: theme.copyWith(
            colorScheme: theme.colorScheme.copyWith(primary: lightAccent),
            datePickerTheme: pickerTheme,
          ),
          child: child!,
        );
      }

      final colors = theme.colorScheme;
      const rangeBackground = Color(0xFF263C63);
      return Theme(
        data: theme.copyWith(
          textTheme: theme.textTheme.apply(fontFamily: 'Geist'),
          datePickerTheme: pickerTheme.copyWith(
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
