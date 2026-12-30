import 'package:flutter/material.dart';

class DefaultTaxDialog extends StatefulWidget {
  const DefaultTaxDialog({super.key, required this.initialValue});

  final String initialValue;

  @override
  State<DefaultTaxDialog> createState() => _DefaultTaxDialogState();
}

class _DefaultTaxDialogState extends State<DefaultTaxDialog> {
  static const _ink = Color(0xFF051E2C);
  static const _secondary = Color(0xFF516778);
  static const _outline = Color(0xFFC3C6D6);
  static const _accent = Color(0xFF2157D5);
  static const _error = Color(0xFFBA1A1A);
  static const _fieldLabel = 'Persentase Pajak';

  final _formKey = GlobalKey<FormState>();
  bool _canSave = true;

  double? _parseTax(String? input) {
    final tax = double.tryParse((input ?? '').trim().replaceAll(',', '.'));
    return tax != null && tax.isFinite && tax >= 0 && tax <= 100 ? tax : null;
  }

  void _save() {
    final form = _formKey.currentState!;
    if (form.validate()) form.save();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final surface = dark ? colors.surface : Colors.white;
    final ink = dark ? colors.onSurface : _ink;
    final secondary = dark ? colors.onSurfaceVariant : _secondary;
    final accent = dark ? colors.primary : _accent;
    final error = dark ? colors.error : _error;

    const fieldShape = OutlineInputBorder(
      borderRadius: BorderRadius.all(Radius.circular(8)),
    );
    const actionShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.all(Radius.circular(8)),
    );

    return Dialog(
      backgroundColor: surface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      constraints: const BoxConstraints(maxWidth: 400),
      shape: RoundedRectangleBorder(
        borderRadius: const BorderRadius.all(Radius.circular(12)),
        side: BorderSide(color: dark ? colors.outlineVariant : _outline),
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: DefaultTextStyle(
          style: TextStyle(fontFamily: 'Geist', color: ink),
          child: Form(
            key: _formKey,
            autovalidateMode: AutovalidateMode.onUserInteraction,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Semantics(
                  header: true,
                  child: const Text(
                    'Atur Pajak Default',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
                  ),
                ),
                const SizedBox(height: 16),
                const ExcludeSemantics(
                  child: Text(
                    _fieldLabel,
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
                  ),
                ),
                const SizedBox(height: 6),
                Semantics(
                  label: _fieldLabel,
                  child: TextFormField(
                    initialValue: widget.initialValue,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    style: TextStyle(
                      fontFamily: 'Geist',
                      fontSize: 16,
                      color: ink,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                    decoration: InputDecoration(
                      isDense: true,
                      filled: true,
                      fillColor: dark
                          ? colors.surfaceContainerHighest
                          : surface,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 14,
                      ),
                      suffixIcon: Center(
                        widthFactor: 1,
                        heightFactor: 1,
                        child: Text(
                          '%',
                          style: TextStyle(fontSize: 16, color: secondary),
                        ),
                      ),
                      helperText: 'Masukkan angka 0–100.',
                      helperStyle: TextStyle(
                        fontFamily: 'Geist',
                        fontSize: 13,
                        color: secondary,
                      ),
                      errorStyle: TextStyle(
                        fontFamily: 'Geist',
                        fontSize: 13,
                        color: error,
                      ),
                      enabledBorder: fieldShape.copyWith(
                        borderSide: BorderSide(
                          color: dark ? colors.outline : _outline,
                        ),
                      ),
                      focusedBorder: fieldShape.copyWith(
                        borderSide: BorderSide(color: accent),
                      ),
                      errorBorder: fieldShape.copyWith(
                        borderSide: BorderSide(color: error),
                      ),
                      focusedErrorBorder: fieldShape.copyWith(
                        borderSide: BorderSide(color: error),
                      ),
                    ),
                    validator: (value) => _parseTax(value) == null
                        ? 'Masukkan angka valid 0–100.'
                        : null,
                    onChanged: (value) {
                      final canSave = _parseTax(value) != null;
                      if (canSave != _canSave) {
                        setState(() => _canSave = canSave);
                      }
                    },
                    onFieldSubmitted: (_) => _save(),
                    onSaved: (value) =>
                        Navigator.pop(context, _parseTax(value)),
                  ),
                ),
                const SizedBox(height: 24),
                Wrap(
                  alignment: WrapAlignment.end,
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    TextButton(
                      onPressed: () => Navigator.pop(context),
                      style: TextButton.styleFrom(
                        foregroundColor: secondary,
                        minimumSize: const Size(0, 48),
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        shape: actionShape,
                        textStyle: const TextStyle(fontFamily: 'Geist'),
                      ),
                      child: const Text('Batal'),
                    ),
                    FilledButton(
                      onPressed: _canSave ? _save : null,
                      style: FilledButton.styleFrom(
                        backgroundColor: accent,
                        foregroundColor: dark ? colors.onPrimary : Colors.white,
                        minimumSize: const Size(0, 48),
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        shape: actionShape,
                        textStyle: const TextStyle(fontFamily: 'Geist'),
                      ),
                      child: const Text('Simpan'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
