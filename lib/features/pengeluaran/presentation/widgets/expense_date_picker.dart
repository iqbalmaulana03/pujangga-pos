import 'package:flutter/material.dart';

Future<DateTime?> showExpenseDatePicker({
  required BuildContext context,
  required DateTime initialDate,
}) {
  final today = DateUtils.dateOnly(DateTime.now());
  return showDialog<DateTime>(
    context: context,
    builder: (_) => _ExpenseDatePicker(
      initialDate: DateUtils.dateOnly(initialDate),
      today: today,
    ),
  );
}

class _ExpenseDatePicker extends StatefulWidget {
  const _ExpenseDatePicker({required this.initialDate, required this.today});

  final DateTime initialDate;
  final DateTime today;

  @override
  State<_ExpenseDatePicker> createState() => _ExpenseDatePickerState();
}

class _ExpenseDatePickerState extends State<_ExpenseDatePicker> {
  static final _firstDate = DateTime(2000);
  final _formKey = GlobalKey<FormState>();
  // The Material input date picker resets its controller on theme changes.
  final _input = TextEditingController();
  late DateTime _selected = widget.initialDate;
  bool _manual = false;
  bool _showInputErrors = false;

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  bool _inRange(DateTime date) =>
      !date.isBefore(_firstDate) && !date.isAfter(widget.today);

  void _toggleMode(MaterialLocalizations labels) {
    setState(() {
      if (_manual) {
        final date = labels.parseCompactDate(_input.text);
        if (date != null && _inRange(date)) _selected = date;
      } else {
        final text = labels.formatCompactDate(_selected);
        _input.value = TextEditingValue(
          text: text,
          selection: TextSelection(baseOffset: 0, extentOffset: text.length),
        );
        _showInputErrors = false;
      }
      _manual = !_manual;
    });
  }

  void _confirm(MaterialLocalizations labels) {
    if (_manual) {
      if (!_formKey.currentState!.validate()) {
        setState(() => _showInputErrors = true);
        return;
      }
      Navigator.of(context).pop(labels.parseCompactDate(_input.text)!);
      return;
    }
    Navigator.of(context).pop(_selected);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final labels = MaterialLocalizations.of(context);
    final defaults = DatePickerTheme.defaults(context);
    final textTheme = dark
        ? theme.textTheme.apply(fontFamily: 'Geist')
        : theme.textTheme;
    final dayForeground = WidgetStateProperty.resolveWith<Color>((states) {
      if (states.contains(WidgetState.disabled)) return colors.outline;
      if (states.contains(WidgetState.selected)) return colors.onPrimary;
      return colors.onSurface;
    });
    final dayBackground = WidgetStateProperty.resolveWith<Color?>((states) {
      return states.contains(WidgetState.selected) ? colors.primary : null;
    });
    final pickerTheme = dark
        ? theme.datePickerTheme.copyWith(
            weekdayStyle: textTheme.bodySmall?.copyWith(
              color: colors.onSurfaceVariant,
            ),
            dayForegroundColor: dayForeground,
            dayBackgroundColor: dayBackground,
            todayForegroundColor: dayForeground,
            todayBackgroundColor: dayBackground,
            todayBorder: BorderSide(color: colors.primary),
          )
        : theme.datePickerTheme;

    return Theme(
      data: theme.copyWith(textTheme: textTheme),
      child: Dialog(
        backgroundColor: dark ? colors.surface : defaults.backgroundColor,
        surfaceTintColor: defaults.surfaceTintColor,
        elevation: defaults.elevation,
        shape: dark
            ? RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(28),
                side: BorderSide(color: colors.outlineVariant),
              )
            : defaults.shape,
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
        clipBehavior: Clip.antiAlias,
        child: SizedBox(
          width: dark || _manual ? 328 : 360,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(24, 16, 16, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        labels.datePickerHelpText,
                        style: textTheme.labelSmall?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                      Row(
                        children: [
                          Expanded(
                            child: Semantics(
                              header: true,
                              liveRegion: true,
                              child: Text(
                                labels.formatMediumDate(_selected),
                                style: textTheme.headlineMedium,
                              ),
                            ),
                          ),
                          IconButton(
                            tooltip: _manual
                                ? labels.calendarModeButtonLabel
                                : labels.inputDateModeButtonLabel,
                            icon: Icon(
                              _manual
                                  ? Icons.calendar_today
                                  : Icons.edit_outlined,
                            ),
                            onPressed: () => _toggleMode(labels),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                Divider(height: 1, color: dark ? colors.outlineVariant : null),
                if (_manual)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(24, 24, 24, 12),
                    child: Form(
                      key: _formKey,
                      autovalidateMode: _showInputErrors
                          ? AutovalidateMode.always
                          : AutovalidateMode.disabled,
                      child: TextFormField(
                        controller: _input,
                        autofocus: true,
                        keyboardType: TextInputType.datetime,
                        decoration: InputDecoration(
                          labelText: labels.dateInputLabel,
                          hintText: labels.dateHelpText,
                        ),
                        validator: (value) {
                          final date = labels.parseCompactDate(value);
                          if (date == null) {
                            return labels.invalidDateFormatLabel;
                          }
                          return _inRange(date)
                              ? null
                              : labels.dateOutOfRangeLabel;
                        },
                      ),
                    ),
                  )
                else
                  DatePickerTheme(
                    data: pickerTheme,
                    child: CalendarDatePicker(
                      initialDate: _selected,
                      firstDate: _firstDate,
                      lastDate: widget.today,
                      currentDate: widget.today,
                      onDateChanged: (date) => setState(() => _selected = date),
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
                  child: OverflowBar(
                    alignment: MainAxisAlignment.end,
                    spacing: 8,
                    children: [
                      TextButton(
                        onPressed: () => Navigator.of(context).pop(),
                        child: Text(labels.cancelButtonLabel),
                      ),
                      TextButton(
                        onPressed: () => _confirm(labels),
                        child: Text(labels.okButtonLabel),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
