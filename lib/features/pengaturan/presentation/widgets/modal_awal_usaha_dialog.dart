import 'package:flutter/material.dart';

import '../../../../core/utils/currency_formatter.dart';
import '../../../../core/utils/scaled_arithmetic.dart';

class ModalAwalUsahaDialog extends StatefulWidget {
  const ModalAwalUsahaDialog({
    super.key,
    required this.initialAmount,
    required this.currencyCode,
    required this.currencySymbol,
    required this.onSave,
  });

  final double? initialAmount;
  final String currencyCode;
  final String currencySymbol;
  final Future<void> Function(double amount) onSave;

  @override
  State<ModalAwalUsahaDialog> createState() => _ModalAwalUsahaDialogState();
}

class _ModalAwalUsahaDialogState extends State<ModalAwalUsahaDialog> {
  static const _ink = Color(0xFF051E2C);
  static const _secondary = Color(0xFF516778);
  static const _outline = Color(0xFFC3C6D6);
  static const _blue = Color(0xFF2157D5);
  static const _labelStyle = TextStyle(
    fontFamily: 'Geist',
    fontSize: 14,
    fontWeight: FontWeight.w500,
  );
  late final TextEditingController _amount;
  final _focus = FocusNode();
  bool _edited = false;
  bool _saving = false;
  String? _fieldError;
  String? _saveError;

  int get _moneyDigits => ScaledArithmetic.moneyDigits(widget.currencyCode);

  @override
  void initState() {
    super.initState();
    final initial = widget.initialAmount;
    _amount = TextEditingController(
      text: initial == null ? '' : CurrencyFormatter.formatNoSymbol(initial),
    );
    _focus.addListener(_prepareAmountForEditing);
  }

  void _prepareAmountForEditing() {
    final initial = widget.initialAmount;
    if (_focus.hasFocus && !_edited && initial != null) {
      final text = CurrencyFormatter.formatForInput(initial);
      _amount.value = TextEditingValue(
        text: text,
        selection: TextSelection.collapsed(offset: text.length),
      );
    }
  }

  double _parseAmount() {
    final text = _amount.text.trim();
    if (text.isEmpty) {
      throw const FormatException('Modal awal wajib diisi.');
    }
    final initial = widget.initialAmount;
    if (!_edited &&
        initial != null &&
        initial.isFinite &&
        !initial.isNegative) {
      return initial;
    }

    final match = RegExp(r'^([0-9]+)(?:[.,]([0-9]+))?$').firstMatch(text);
    if (match == null) {
      throw const FormatException('Masukkan nominal nol atau lebih.');
    }
    final fraction = match.group(2) ?? '';
    if (fraction.length > _moneyDigits) {
      throw FormatException(
        _moneyDigits == 0
            ? 'Masukkan nominal tanpa desimal.'
            : 'Masukkan maksimal dua angka desimal.',
      );
    }
    final units = BigInt.parse(
      '${match.group(1)}${fraction.padRight(_moneyDigits, '0')}',
    );
    return ScaledArithmetic.valueOf(
      ScaledArithmetic.checked(units),
      _moneyDigits,
    );
  }

  Future<void> _save() async {
    if (_saving) return;
    final double amount;
    try {
      amount = _parseAmount();
    } on FormatException catch (error) {
      setState(() => _fieldError = error.message);
      return;
    }

    setState(() {
      _saving = true;
      _fieldError = null;
      _saveError = null;
    });
    try {
      await widget.onSave(amount);
    } catch (_) {
      if (mounted) {
        setState(() {
          _saving = false;
          _saveError = 'Modal awal belum tersimpan. Coba lagi.';
        });
      }
      return;
    }
    if (mounted) Navigator.of(context).pop(true);
  }

  @override
  void dispose() {
    _focus.dispose();
    _amount.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final ink = dark ? colors.onSurface : _ink;
    final secondary = dark ? colors.onSurfaceVariant : _secondary;
    final accent = dark ? colors.primary : _blue;
    final outlineBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(8),
      borderSide: BorderSide(color: dark ? colors.outline : _outline),
    );

    return PopScope(
      canPop: !_saving,
      child: Dialog(
        backgroundColor: dark ? colors.surface : Colors.white,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        constraints: const BoxConstraints(maxWidth: 358),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: dark ? colors.outlineVariant : _outline),
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Modal Awal Usaha',
                style: TextStyle(
                  fontFamily: 'Geist',
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  color: ink,
                ),
              ),
              const SizedBox(height: 20),
              Text(
                'Jumlah Modal',
                style: _labelStyle.copyWith(color: secondary),
              ),
              const SizedBox(height: 6),
              Semantics(
                label: 'Jumlah Modal dalam ${widget.currencyCode}',
                child: TextFormField(
                  controller: _amount,
                  focusNode: _focus,
                  enabled: !_saving,
                  keyboardType: TextInputType.numberWithOptions(
                    decimal: _moneyDigits > 0,
                  ),
                  textInputAction: TextInputAction.done,
                  onFieldSubmitted: (_) => _save(),
                  onChanged: (_) {
                    _edited = true;
                    if (_fieldError != null || _saveError != null) {
                      setState(() {
                        _fieldError = null;
                        _saveError = null;
                      });
                    }
                  },
                  style: TextStyle(
                    fontFamily: 'Geist',
                    fontSize: 16,
                    color: ink,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                  decoration: InputDecoration(
                    prefixIcon: Padding(
                      padding: const EdgeInsetsDirectional.only(
                        start: 14,
                        end: 8,
                      ),
                      child: Text(
                        widget.currencySymbol,
                        style: TextStyle(
                          fontFamily: 'Geist',
                          fontSize: 16,
                          color: secondary,
                        ),
                      ),
                    ),
                    prefixIconConstraints: const BoxConstraints(),
                    hintText: '0',
                    hintStyle: dark ? TextStyle(color: secondary) : null,
                    filled: dark ? true : null,
                    fillColor: dark ? colors.surfaceContainerHighest : null,
                    errorText: _fieldError,
                    errorMaxLines: 3,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14),
                    constraints: const BoxConstraints(minHeight: 48),
                    border: outlineBorder,
                    enabledBorder: outlineBorder,
                    focusedBorder: outlineBorder.copyWith(
                      borderSide: BorderSide(color: accent),
                    ),
                    errorBorder: outlineBorder.copyWith(
                      borderSide: BorderSide(color: colors.error),
                    ),
                    focusedErrorBorder: outlineBorder.copyWith(
                      borderSide: BorderSide(color: colors.error, width: 1.4),
                    ),
                  ),
                ),
              ),
              if (_saveError case final error?)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Semantics(
                    liveRegion: true,
                    child: Text(error, style: TextStyle(color: colors.error)),
                  ),
                ),
              const SizedBox(height: 24),
              Wrap(
                alignment: WrapAlignment.end,
                spacing: 8,
                runSpacing: 8,
                children: [
                  TextButton(
                    onPressed: _saving
                        ? null
                        : () => Navigator.of(context).pop(),
                    style: TextButton.styleFrom(
                      foregroundColor: secondary,
                      minimumSize: const Size(0, 48),
                      textStyle: _labelStyle,
                    ),
                    child: const Text('Batal'),
                  ),
                  FilledButton(
                    onPressed: _saving ? null : _save,
                    style: FilledButton.styleFrom(
                      backgroundColor: accent,
                      foregroundColor: dark ? colors.onPrimary : Colors.white,
                      minimumSize: const Size(0, 48),
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                      textStyle: _labelStyle,
                    ),
                    child: Text(_saving ? 'Menyimpan…' : 'Simpan'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
