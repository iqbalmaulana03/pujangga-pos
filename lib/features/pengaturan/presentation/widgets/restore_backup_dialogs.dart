import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../app/theme/catalog_theme.dart';
import '../../../../core/errors/app_exception.dart';
import '../../domain/entities/app_backup_restore_candidate.dart';
import 'backup_password_dialog.dart';

const _scrim = Color(0xFF051E2C);
const _outline = Color(0xFFC3C6D6);
const _fileBackground = Color(0xFFF5F4F0);
const _iconBackground = Color(0xFFDBE1FF);
const _error = Color(0xFFBA1A1A);
const _actionSize = Size(0, 48);
const _selectionBackground = Color(0xFF263C63);
const _selectionText = Color(0xFFBED1FF);

enum RestoreSource { file, recovery }

Future<RestoreSource?> showRestoreSourceDialog(BuildContext context) {
  return _showRestoreDialog<RestoreSource>(
    context,
    builder: (context) => _RestoreOptionsDialog(
      title: 'Pulihkan Data',
      radius: 24,
      children: [
        SimpleDialogOption(
          onPressed: () => Navigator.pop(context, RestoreSource.file),
          child: const Text('Pilih File Cadangan'),
        ),
        SimpleDialogOption(
          onPressed: () => Navigator.pop(context, RestoreSource.recovery),
          child: const Text('Cadangan Pemulihan'),
        ),
      ],
    ),
  );
}

Future<String?> showRecoverySnapshotsDialog(
  BuildContext context,
  List<File> files,
) {
  final format = DateFormat('d MMMM y, HH:mm', 'id');
  return _showRestoreDialog<String>(
    context,
    builder: (context) {
      final dark = Theme.of(context).brightness == Brightness.dark;
      return _RestoreOptionsDialog(
        title: 'Cadangan Pemulihan',
        radius: 16,
        children: [
          if (files.isEmpty)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Text('Belum ada cadangan sebelum restore.'),
            ),
          for (final (index, file) in files.indexed) ...[
            if (dark && index > 0) const Divider(height: 1),
            SimpleDialogOption(
              onPressed: () => Navigator.pop(context, file.path),
              child: Text(_snapshotLabel(file, format)),
            ),
          ],
        ],
      );
    },
  );
}

String _snapshotLabel(File file, DateFormat format) {
  final name = file.uri.pathSegments.last;
  final parts = name.split('_');
  final timestamp = parts.length < 2
      ? null
      : int.tryParse(parts[parts.length - 2]);
  if (timestamp == null || timestamp.abs() > 8640000000000000000) {
    return name;
  }
  return format.format(DateTime.fromMicrosecondsSinceEpoch(timestamp));
}

class _RestoreOptionsDialog extends StatelessWidget {
  const _RestoreOptionsDialog({
    required this.title,
    required this.radius,
    required this.children,
  });

  final String title;
  final double radius;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    return SimpleDialog(
      title: Text(title),
      constraints: dark
          ? const BoxConstraints(minWidth: 280, maxWidth: 342)
          : null,
      shape: dark
          ? RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(radius),
              side: BorderSide(color: colors.outlineVariant),
            )
          : null,
      children: children,
    );
  }
}

Future<BackupProtection?> showRecoveryProtectionDialog(BuildContext context) {
  return _showRestoreDialog<BackupProtection>(
    context,
    builder: (_) =>
        const BackupPasswordDialog(creating: true, requireEncryption: true),
  );
}

Future<T?> _showRestoreDialog<T>(
  BuildContext context, {
  required WidgetBuilder builder,
  Color? lightBarrier,
}) {
  final navigator = Navigator.of(context, rootNavigator: true);
  return navigator.push(
    _RestoreDialogRoute<T>(
      context: context,
      builder: builder,
      lightBarrier: lightBarrier,
    ),
  );
}

class _RestoreDialogRoute<T> extends DialogRoute<T> {
  _RestoreDialogRoute({
    required super.context,
    required super.builder,
    required this.lightBarrier,
  });

  final Color? lightBarrier;

  // Resolve the scrim from the live navigator theme while the route is open.
  @override
  Color get barrierColor {
    final theme = Theme.of(navigator!.context);
    if (theme.brightness == Brightness.light && lightBarrier != null) {
      return lightBarrier!;
    }
    return theme.dialogTheme.barrierColor ?? Colors.black54;
  }
}

class _EncryptedBackupRoute
    extends ModalBottomSheetRoute<AsyncValue<AppBackupRestoreCandidate>> {
  _EncryptedBackupRoute({
    required MaterialLocalizations localizations,
    required super.builder,
  }) : super(
         isScrollControlled: true,
         useSafeArea: true,
         isDismissible: false,
         enableDrag: false,
         showDragHandle: false,
         barrierLabel: localizations.scrimLabel,
         shape: const RoundedRectangleBorder(
           borderRadius: BorderRadius.vertical(top: Radius.circular(12)),
         ),
       );

  @override
  Color get barrierColor {
    final theme = Theme.of(navigator!.context);
    return theme.brightness == Brightness.dark
        ? theme.bottomSheetTheme.modalBarrierColor ?? Colors.black54
        : _scrim.withValues(alpha: .35);
  }

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) {
    final theme = CatalogTheme.listTheme(context);
    return Theme(
      data: theme.copyWith(
        bottomSheetTheme: theme.bottomSheetTheme.copyWith(
          modalBackgroundColor: theme.colorScheme.surface,
        ),
      ),
      child: super.buildPage(context, animation, secondaryAnimation),
    );
  }
}

Future<AppBackupRestoreCandidate?> showEncryptedBackupSheet(
  BuildContext context, {
  required String fileName,
  required Future<AppBackupRestoreCandidate> Function(String password) inspect,
}) async {
  final result = await Navigator.of(context).push(
    _EncryptedBackupRoute(
      localizations: MaterialLocalizations.of(context),
      builder: (_) =>
          _EncryptedBackupSheet(fileName: fileName, inspect: inspect),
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
  return _showRestoreDialog<bool>(
    context,
    lightBarrier: _scrim.withValues(alpha: .4),
    builder: (context) {
      final theme = CatalogTheme.listTheme(context);
      final colors = theme.colorScheme;
      final dark = theme.brightness == Brightness.dark;
      final outline = dark ? colors.outlineVariant : _outline;
      return Theme(
        data: theme,
        child: AlertDialog(
          scrollable: true,
          insetPadding: const EdgeInsets.all(16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(color: outline),
          ),
          backgroundColor: colors.surface,
          titlePadding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
          contentPadding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          actionsPadding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          title: Text(
            'Pulihkan Data?',
            textAlign: dark ? TextAlign.center : null,
          ),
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
                foregroundColor: dark ? colors.onSurface : _scrim,
                backgroundColor: dark ? colors.surfaceContainerHighest : null,
                side: BorderSide(color: outline),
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
      );
    },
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
    final theme = Theme.of(context);
    final textTheme = theme.textTheme;
    final colors = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final outline = dark ? colors.outline : _outline;
    final error = dark ? colors.error : _error;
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
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: SizedBox(
                      width: 36,
                      height: 4,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: outline,
                          borderRadius: const BorderRadius.all(
                            Radius.circular(2),
                          ),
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
                              errorStyle: TextStyle(color: error),
                              fillColor: dark
                                  ? colors.surfaceContainerHighest
                                  : null,
                              border: const OutlineInputBorder(),
                              enabledBorder: OutlineInputBorder(
                                borderSide: BorderSide(color: outline),
                              ),
                              errorBorder: OutlineInputBorder(
                                borderSide: BorderSide(color: error),
                              ),
                              suffixIconColor: dark
                                  ? colors.onSurfaceVariant
                                  : null,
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
                              style: textTheme.bodySmall?.copyWith(
                                color: dark ? colors.onSurfaceVariant : null,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  Divider(
                    height: 1,
                    color: dark ? colors.outlineVariant : _outline,
                  ),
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
                              foregroundColor: dark ? colors.onSurface : _scrim,
                              backgroundColor: dark
                                  ? colors.surfaceContainerHighest
                                  : null,
                              side: BorderSide(
                                color: dark ? colors.outlineVariant : _outline,
                              ),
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
    final theme = Theme.of(context);
    final textTheme = theme.textTheme;
    final colors = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: dark ? colors.surfaceContainerHighest : _fileBackground,
        border: Border.all(color: dark ? colors.outlineVariant : _outline),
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
                color: dark ? _selectionBackground : _iconBackground,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(
                icon,
                color: dark ? _selectionText : CatalogTheme.accent,
              ),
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
                  Text(
                    details,
                    style: textTheme.bodySmall?.copyWith(
                      color: dark ? colors.onSurfaceVariant : null,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
