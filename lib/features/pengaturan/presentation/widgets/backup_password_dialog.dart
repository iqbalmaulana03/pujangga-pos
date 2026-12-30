import 'package:flutter/material.dart';

import '../../../../app/theme/catalog_theme.dart';

class BackupProtection {
  const BackupProtection(this.password);

  // Null is only returned after explicitly selecting unencrypted export.
  final String? password;
}

class BackupPasswordDialog extends StatefulWidget {
  const BackupPasswordDialog({
    super.key,
    required this.creating,
    this.requireEncryption = false,
  });

  final bool creating;
  final bool requireEncryption;

  @override
  State<BackupPasswordDialog> createState() => _BackupPasswordDialogState();
}

class _BackupPasswordDialogState extends State<BackupPasswordDialog> {
  final _form = GlobalKey<FormState>();
  final _password = TextEditingController();
  final _confirmation = TextEditingController();
  bool _encrypted = true;

  @override
  void dispose() {
    _password.dispose();
    _confirmation.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final darkRecovery =
        widget.requireEncryption && theme.brightness == Brightness.dark;
    final colors = theme.colorScheme;
    final cancel = TextButton(
      onPressed: () => Navigator.pop(context),
      child: const Text('Batal'),
    );
    final submit = FilledButton(
      style: darkRecovery
          ? FilledButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 20),
            )
          : null,
      onPressed: () {
        if (_form.currentState!.validate()) {
          Navigator.pop(
            context,
            BackupProtection(_encrypted ? _password.text : null),
          );
        }
      },
      child: Text(
        widget.creating
            ? (_encrypted
                  ? 'Cadangkan Terenkripsi'
                  : 'Cadangkan Tanpa Enkripsi')
            : 'Buka Cadangan',
        textAlign: darkRecovery ? TextAlign.center : null,
      ),
    );
    final dialog = AlertDialog(
      insetPadding: darkRecovery ? const EdgeInsets.all(24) : null,
      constraints: darkRecovery
          ? const BoxConstraints.tightFor(width: 360)
          : null,
      actionsPadding: darkRecovery
          ? const EdgeInsets.fromLTRB(16, 0, 16, 24)
          : null,
      shape: darkRecovery
          ? RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(24),
              side: BorderSide(color: colors.outlineVariant),
            )
          : null,
      title: Text(widget.creating ? 'Lindungi Cadangan' : 'Buka Cadangan'),
      content: SingleChildScrollView(
        child: Form(
          key: _form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (widget.creating) ...[
                Text(
                  'Simpan kata sandi di tempat aman. Kata sandi diperlukan untuk memulihkan di perangkat lain dan tidak dapat direset.',
                  style: darkRecovery
                      ? TextStyle(color: colors.onSurfaceVariant)
                      : null,
                ),
                if (darkRecovery) const SizedBox(height: 16),
                if (!widget.requireEncryption)
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Enkripsi dengan kata sandi'),
                    value: _encrypted,
                    onChanged: (value) => setState(() => _encrypted = value),
                  ),
              ],
              if (_encrypted) ...[
                TextFormField(
                  controller: _password,
                  obscureText: true,
                  autocorrect: false,
                  enableSuggestions: false,
                  textInputAction: widget.creating
                      ? TextInputAction.next
                      : null,
                  decoration: const InputDecoration(labelText: 'Kata sandi'),
                  validator: (value) {
                    if (value == null || value.isEmpty) {
                      return 'Masukkan kata sandi.';
                    }
                    if (widget.creating && value.length < 12) {
                      return 'Minimal 12 karakter.';
                    }
                    return null;
                  },
                ),
                if (widget.creating) ...[
                  if (darkRecovery) const SizedBox(height: 12),
                  TextFormField(
                    controller: _confirmation,
                    obscureText: true,
                    autocorrect: false,
                    enableSuggestions: false,
                    decoration: const InputDecoration(
                      labelText: 'Ulangi kata sandi',
                    ),
                    validator: (value) => value != _password.text
                        ? 'Kata sandi tidak sama.'
                        : null,
                  ),
                ],
              ] else
                const Text(
                  'Tanpa enkripsi, siapa pun yang memperoleh file dapat membaca profil, transaksi, harga modal, dan gaji karyawan. Bagikan hanya kepada pihak tepercaya.',
                ),
            ],
          ),
        ),
      ),
      actions: darkRecovery
          ? [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  cancel,
                  const SizedBox(width: 8),
                  Flexible(child: submit),
                ],
              ),
            ]
          : [cancel, submit],
    );
    return Theme(
      data: darkRecovery ? CatalogTheme.listTheme(context) : theme,
      child: dialog,
    );
  }
}
