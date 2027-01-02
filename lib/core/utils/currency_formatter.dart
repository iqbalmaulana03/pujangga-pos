import 'scaled_arithmetic.dart';

import 'package:intl/intl.dart';

class CurrencyFormatter {
  CurrencyFormatter._();

  static String _currencyCode = 'IDR';
  static String _currencySymbol = 'Rp';

  static int _digitsFor(String currencyCode) => currencyCode == 'IDR' ? 0 : 2;
  static int get _decimalDigits => _digitsFor(_currencyCode);
  static String get symbol => _currencySymbol;

  /// Parses a positive decimal in the active currency, with optional grouping.
  static double? parsePositiveInput(String value) {
    var input = value.trim();
    if (_decimalDigits == 0 &&
        RegExp(r'^\d{1,3}(?:\.\d{3})+$').hasMatch(input)) {
      input = input.replaceAll('.', '');
    } else if (_decimalDigits > 0 &&
        RegExp(r'^\d{1,3}(?:,\d{3})+(?:\.\d{1,2})?$').hasMatch(input)) {
      input = input.replaceAll(',', '');
    }
    final match = RegExp(r'^(\d+)(?:[.,](\d+))?$').firstMatch(input);
    if (match == null) return null;
    final fraction = match[2] ?? '';
    if (fraction.length > _decimalDigits) return null;
    final units = BigInt.parse(
      '${match[1]}${fraction.padRight(_decimalDigits, '0')}',
    );
    if (units <= BigInt.zero) return null;
    try {
      return ScaledArithmetic.valueOf(
        ScaledArithmetic.checked(units),
        _decimalDigits,
      );
    } on FormatException {
      return null;
    }
  }

  static String get _locale => switch (_currencyCode) {
    'USD' => 'en_US',
    'SGD' => 'en_SG',
    _ => 'id_ID',
  };

  static void configure({
    required String currencyCode,
    required String currencySymbol,
  }) {
    _currencyCode = currencyCode;
    _currencySymbol = currencySymbol;
  }

  static String format(num value) => NumberFormat.currency(
    locale: _locale,
    symbol: _currencySymbol,
    decimalDigits: _decimalDigits,
  ).format(value);

  static String formatNoSymbol(num value) => NumberFormat.currency(
    locale: _locale,
    symbol: '',
    decimalDigits: _decimalDigits,
  ).format(value).trim();

  /// Plain decimal text that can be parsed back by numeric form fields.
  static String formatForInput(num value) =>
      value.toStringAsFixed(_decimalDigits);

  /// Round calculated amounts to the currency's smallest supported unit.
  static double round(num value, {required String currencyCode}) {
    return ScaledArithmetic.roundCalculated(value, currencyCode);
  }
}
