import 'package:flutter/material.dart';

import '../../../../app/theme/catalog_theme.dart';
import 'backup_password_dialog.dart';

Future<BackupProtection?> showBackupProtectionSheet(BuildContext context) {
  return Navigator.of(context).push(
    _BackupProtectionRoute(localizations: MaterialLocalizations.of(context)),
  );
}

class _BackupProtectionRoute extends ModalBottomSheetRoute<BackupProtection> {
  _BackupProtectionRoute({required MaterialLocalizations localizations})
    : super(
        builder: (_) => const _BackupProtectionSheet(),
        isScrollControlled: true,
        useSafeArea: true,
        showDragHandle: true,
        barrierLabel: localizations.scrimLabel,
        barrierOnTapHint: localizations.scrimOnTapHint(
          localizations.bottomSheetLabel,
        ),
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(12)),
        ),
      );

  // The barrier and panel both follow theme changes on the open route.
  @override
  Color get barrierColor {
    final theme = Theme.of(navigator!.context);
    return theme.brightness == Brightness.dark
        ? theme.bottomSheetTheme.modalBarrierColor ?? Colors.black54
        : CatalogTheme.ink.withValues(alpha: .35);
  }

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) {
    final theme = CatalogTheme.listTheme(context);
    final colors = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    return Theme(
      data: theme.copyWith(
        bottomSheetTheme: theme.bottomSheetTheme.copyWith(
          modalBackgroundColor: colors.surface,
          dragHandleSize: isDark ? const Size(36, 4) : null,
        ),
        radioTheme: isDark
            ? theme.radioTheme.copyWith(
                fillColor: WidgetStateProperty.resolveWith(
                  (states) => states.contains(WidgetState.selected)
                      ? colors.primary
                      : colors.outline,
                ),
              )
            : null,
      ),
      child: super.buildPage(context, animation, secondaryAnimation),
    );
  }
}

enum _Protection { encrypted, plaintext }

class _BackupProtectionSheet extends StatefulWidget {
  const _BackupProtectionSheet();

  @override
  State<_BackupProtectionSheet> createState() => _BackupProtectionSheetState();
}

class _BackupProtectionSheetState extends State<_BackupProtectionSheet> {
  final _form = GlobalKey<FormState>();
  final _password = TextEditingController();
  final _confirmation = TextEditingController();
  var _protection = _Protection.encrypted;

  @override
  void dispose() {
    _password.dispose();
    _confirmation.dispose();
    super.dispose();
  }

  void _select(_Protection? protection) {
    if (protection == null || protection == _protection) return;
    if (protection == _Protection.plaintext) {
      FocusScope.of(context).unfocus();
      _password.clear();
      _confirmation.clear();
    }
    setState(() => _protection = protection);
  }

  void _submit() {
    if (_protection == _Protection.plaintext) {
      Navigator.pop(context, const BackupProtection(null));
    } else if (_form.currentState!.validate()) {
      Navigator.pop(context, BackupProtection(_password.text));
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final supportingStyle = isDark
        ? theme.textTheme.bodySmall?.copyWith(color: colors.onSurfaceVariant)
        : theme.textTheme.bodySmall;
    final actionShape = isDark
        ? RoundedRectangleBorder(borderRadius: BorderRadius.circular(8))
        : null;
    final keyboardHeight = MediaQuery.viewInsetsOf(context).bottom;
    const actionSize = Size(0, 48);
    return Padding(
      padding: EdgeInsets.only(bottom: keyboardHeight),
      child: SafeArea(
        top: false,
        child: LayoutBuilder(
          builder: (context, constraints) => ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: keyboardHeight > 0
                  ? constraints.maxHeight
                  : constraints.maxHeight * .9,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          'Cadangkan Data',
                          style: theme.textTheme.titleLarge,
                        ),
                        const SizedBox(height: 8),
                        RadioGroup<_Protection>(
                          groupValue: _protection,
                          onChanged: _select,
                          child: Column(
                            children: [
                              RadioListTile<_Protection>(
                                value: _Protection.encrypted,
                                title: const Text('Enkripsi dengan kata sandi'),
                                subtitle: Text(
                                  'Kata sandi diperlukan saat memulihkan.',
                                  style: isDark ? supportingStyle : null,
                                ),
                                contentPadding: EdgeInsets.zero,
                              ),
                              const RadioListTile<_Protection>(
                                value: _Protection.plaintext,
                                title: Text('Tanpa kata sandi'),
                                contentPadding: EdgeInsets.zero,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 8),
                        if (_protection == _Protection.encrypted) ...[
                          Form(
                            key: _form,
                            child: Column(
                              children: [
                                _PasswordField(
                                  controller: _password,
                                  label: 'Kata Sandi',
                                  fieldDescription: 'kata sandi',
                                  textInputAction: TextInputAction.next,
                                  validator: (value) {
                                    if (value == null || value.isEmpty) {
                                      return 'Masukkan kata sandi.';
                                    }
                                    if (value.length < 12) {
                                      return 'Minimal 12 karakter.';
                                    }
                                    return null;
                                  },
                                ),
                                const SizedBox(height: 12),
                                _PasswordField(
                                  controller: _confirmation,
                                  label: 'Ulangi Kata Sandi',
                                  fieldDescription: 'konfirmasi kata sandi',
                                  textInputAction: TextInputAction.done,
                                  validator: (value) => value != _password.text
                                      ? 'Kata sandi tidak sama.'
                                      : null,
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'Simpan kata sandi ini. Kata sandi tidak dapat direset.',
                            style: supportingStyle,
                          ),
                        ] else
                          Text(
                            'Siapa pun yang memiliki file ini dapat membaca isinya.',
                            style: supportingStyle,
                          ),
                      ],
                    ),
                  ),
                ),
                const Divider(height: 1),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                  child: Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => Navigator.pop(context),
                          style: OutlinedButton.styleFrom(
                            minimumSize: actionSize,
                            backgroundColor: isDark
                                ? colors.surfaceContainerHighest
                                : null,
                            foregroundColor: isDark ? colors.onSurface : null,
                            side: isDark
                                ? BorderSide(color: colors.outline)
                                : null,
                            shape: actionShape,
                          ),
                          child: const Text('Batal'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: FilledButton(
                          onPressed: _submit,
                          style: FilledButton.styleFrom(
                            minimumSize: actionSize,
                            shape: actionShape,
                          ),
                          child: const Text('Buat Cadangan'),
                        ),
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

class _PasswordField extends StatefulWidget {
  const _PasswordField({
    required this.controller,
    required this.label,
    required this.fieldDescription,
    required this.textInputAction,
    required this.validator,
  });

  final TextEditingController controller;
  final String label;
  final String fieldDescription;
  final TextInputAction textInputAction;
  final FormFieldValidator<String> validator;

  @override
  State<_PasswordField> createState() => _PasswordFieldState();
}

class _PasswordFieldState extends State<_PasswordField> {
  bool _obscure = true;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    const border = OutlineInputBorder(
      borderRadius: BorderRadius.all(Radius.circular(8)),
    );
    return TextFormField(
      controller: widget.controller,
      obscureText: _obscure,
      autocorrect: false,
      enableSuggestions: false,
      textInputAction: widget.textInputAction,
      validator: widget.validator,
      decoration: InputDecoration(
        labelText: widget.label,
        border: border,
        enabledBorder: isDark
            ? border.copyWith(borderSide: BorderSide(color: colors.outline))
            : null,
        focusedBorder: isDark
            ? border.copyWith(
                borderSide: BorderSide(color: colors.primary, width: 1.4),
              )
            : null,
        errorBorder: isDark
            ? border.copyWith(borderSide: BorderSide(color: colors.error))
            : null,
        focusedErrorBorder: isDark
            ? border.copyWith(
                borderSide: BorderSide(color: colors.error, width: 1.4),
              )
            : null,
        suffixIconColor: isDark ? colors.onSurfaceVariant : null,
        suffixIcon: IconButton(
          tooltip: _obscure
              ? 'Tampilkan ${widget.fieldDescription}'
              : 'Sembunyikan ${widget.fieldDescription}',
          onPressed: () => setState(() => _obscure = !_obscure),
          icon: Icon(
            _obscure
                ? Icons.visibility_off_outlined
                : Icons.visibility_outlined,
          ),
        ),
      ),
    );
  }
}
