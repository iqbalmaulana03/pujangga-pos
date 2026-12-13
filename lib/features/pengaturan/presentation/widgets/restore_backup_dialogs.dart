import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../app/theme/catalog_theme.dart';
import '../../../../core/errors/app_exception.dart';
import '../../domain/entities/app_backup_restore_candidate.dart';

const _scrim = Color(0xFF051E2C);
const _outline = Color(0xFFC3C6D6);
const _fileBackground = Color(0xFFF5F4F0);
const _iconBackground = Color(0xFFDBE1FF);
const _error = Color(0xFFBA1A1A);
const _actionSize = Size(0, 48);

Future<AppBackupRestoreCandidate?> showEncryptedBackupSheet(
  BuildContext context, {
  required String fileName,
  required Future<AppBackupRestoreCandidate> Function(String password) inspect,
}) async {
  final result =
      await showModalBottomSheet<AsyncValue<AppBackupRestoreCandidate>>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        isDismissible: false,
        enableDrag: false,
        showDragHandle: false,
        backgroundColor: Colors.white,
        barrierColor: _scrim.withValues(alpha: .35),
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(12)),
        ),
        builder: (context) => Theme(
          data: CatalogTheme.of(context),
          child: _EncryptedBackupSheet(fileName: fileName, inspect: inspect),
        ),
      );
  if (result case AsyncError(:final error, :final stackTrace)) {
    Error.throwWithStackTrace(error, stackTrace);
  }
  return result?.value;
}

Future<bool?> showRestoreBackupConfirmation(
  BuildContext context,
  AppBackupRestoreCandidate candidate,
) {
  final timestamp = DateFormat(
    'd MMMM y, HH:mm',
    'id',
  ).format(candidate.generatedAt.toLocal());
  return showDialog<bool>(
    context: context,
    barrierColor: _scrim.withValues(alpha: .4),
    builder: (context) => Theme(
      data: CatalogTheme.of(context),
      child: AlertDialog(
        scrollable: true,
        insetPadding: const EdgeInsets.all(16),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: const BorderSide(color: _outline),
        ),
        backgroundColor: Colors.white,
        titlePadding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
        contentPadding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        actionsPadding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        title: const Text('Pulihkan Data?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _BackupFileCard(
              icon: Icons.description_outlined,
              name: candidate.fileName,
              details: '$timestamp • ${candidate.totalRecords} data',
            ),
            const SizedBox(height: 16),
            const Text(
              'Data Pujangga-POS saat ini akan ditimpa oleh cadangan ini.',
            ),
            const SizedBox(height: 8),
            const Text(
              'Sebelum data diganti, buat kata sandi untuk cadangan pemulihan '
              'otomatis. Simpan kata sandi agar cadangan itu dapat dibuka '
              'kembali melalui Manajemen Data Lokal.',
            ),
          ],
        ),
        actions: [
          OutlinedButton(
            onPressed: () => Navigator.pop(context, false),
            style: OutlinedButton.styleFrom(
              minimumSize: _actionSize,
              foregroundColor: _scrim,
              side: const BorderSide(color: _outline),
            ),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            style: FilledButton.styleFrom(minimumSize: _actionSize),
            child: const Text('Pulihkan Data'),
          ),
        ],
      ),
    ),
  );
}

class _EncryptedBackupSheet extends StatefulWidget {
  const _EncryptedBackupSheet({required this.fileName, required this.inspect});

  final String fileName;
  final Future<AppBackupRestoreCandidate> Function(String password) inspect;

  @override
  State<_EncryptedBackupSheet> createState() => _EncryptedBackupSheetState();
}

class _EncryptedBackupSheetState extends State<_EncryptedBackupSheet> {
  final _password = TextEditingController();
  bool _obscure = true;
  bool _opening = false;
  String? _passwordError;

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  Future<void> _open() async {
    if (_opening) return;
    final password = _password.text;
    if (password.isEmpty) {
      setState(() => _passwordError = 'Masukkan kata sandi.');
      return;
    }
    setState(() {
      _opening = true;
      _passwordError = null;
    });
    try {
      final candidate = await widget.inspect(password);
      if (mounted) Navigator.pop(context, AsyncData(candidate));
    } catch (error, stackTrace) {
      if (!mounted) return;
      if (error is AppException &&
          error.code == 'backup_authentication_failed') {
        setState(() {
          _opening = false;
          _obscure = true;
          _passwordError = 'Kata sandi tidak cocok. Coba lagi.';
        });
        return;
      }
      Navigator.pop(
        context,
        AsyncError<AppBackupRestoreCandidate>(error, stackTrace),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final keyboardHeight = MediaQuery.viewInsetsOf(context).bottom;
    return PopScope(
      canPop: !_opening,
      child: Padding(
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
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 12),
                    child: SizedBox(
                      width: 36,
                      height: 4,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: _outline,
                          borderRadius: BorderRadius.all(Radius.circular(2)),
                        ),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        'Buka Cadangan Terenkripsi',
                        style: textTheme.titleLarge,
                      ),
                    ),
                  ),
                  Flexible(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _BackupFileCard(
                            icon: Icons.lock_outline,
                            name: widget.fileName,
                            details: 'Berkas cadangan lokal',
                          ),
                          const SizedBox(height: 16),
                          TextField(
                            controller: _password,
                            obscureText: _obscure,
                            inputFormatters: [
                              if (_opening)
                                TextInputFormatter.withFunction(
                                  (previous, _) => previous,
                                ),
                            ],
                            autocorrect: false,
                            enableSuggestions: false,
                            textInputAction: TextInputAction.done,
                            onSubmitted: (_) => _open(),
                            onChanged: (_) {
                              if (_passwordError != null) {
                                setState(() => _passwordError = null);
                              }
                            },
                            decoration: InputDecoration(
                              labelText: 'Kata Sandi',
                              hintText: 'Masukkan kata sandi',
                              errorText: _passwordError,
                              errorStyle: const TextStyle(color: _error),
                              border: const OutlineInputBorder(),
                              enabledBorder: const OutlineInputBorder(
                                borderSide: BorderSide(color: _outline),
                              ),
                              errorBorder: const OutlineInputBorder(
                                borderSide: BorderSide(color: _error),
                              ),
                              suffixIcon: IconButton(
                                tooltip: _obscure
                                    ? 'Tampilkan kata sandi'
                                    : 'Sembunyikan kata sandi',
                                onPressed: _opening
                                    ? null
                                    : () =>
                                          setState(() => _obscure = !_obscure),
                                icon: Icon(
                                  _obscure
                                      ? Icons.visibility_off_outlined
                                      : Icons.visibility_outlined,
                                ),
                              ),
                            ),
                          ),
                          if (_passwordError == null) ...[
                            const SizedBox(height: 6),
                            Text(
                              'Masukkan kata sandi yang digunakan saat membuat cadangan.',
                              style: textTheme.bodySmall,
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  const Divider(height: 1, color: _outline),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                    child: Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: _opening
                                ? null
                                : () => Navigator.pop(context),
                            style: OutlinedButton.styleFrom(
                              minimumSize: _actionSize,
                              foregroundColor: _scrim,
                              side: const BorderSide(color: _outline),
                            ),
                            child: const Text('Batal'),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: FilledButton(
                            onPressed: _opening ? null : _open,
                            style: FilledButton.styleFrom(
                              minimumSize: _actionSize,
                            ),
                            child: _opening
                                ? const SizedBox.square(
                                    dimension: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      semanticsLabel: 'Membuka cadangan',
                                    ),
                                  )
                                : const Text('Buka Cadangan'),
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
      ),
    );
  }
}

class _BackupFileCard extends StatelessWidget {
  const _BackupFileCard({
    required this.icon,
    required this.name,
    required this.details,
  });

  final IconData icon;
  final String name;
  final String details;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: _fileBackground,
        border: Border.all(color: _outline),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: _iconBackground,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(icon, color: CatalogTheme.accent),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    style: textTheme.titleSmall,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(details, style: textTheme.bodySmall),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
