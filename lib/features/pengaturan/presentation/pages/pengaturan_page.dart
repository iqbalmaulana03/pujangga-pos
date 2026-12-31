import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';

import '../../../../core/utils/currency_formatter.dart';
import '../../../../core/errors/app_exception.dart';
import '../../../../app/router/app_router.dart';
import '../../../../app/theme/app_semantic_colors.dart';
import '../../../../app/theme/catalog_theme.dart';
import '../../../../core/services/app_startup_service.dart';
import '../../../../shared/widgets/business_logo.dart';
import '../../domain/entities/app_settings.dart';
import '../../domain/entities/app_backup_restore_candidate.dart';
import '../../domain/entities/sales_report_export_file.dart';
import '../../../setup_usaha/domain/entities/business_profile.dart';
import '../controllers/pengaturan_backup_controller.dart';
import '../controllers/app_recovery_provider.dart';
import '../controllers/app_version_provider.dart';
import '../controllers/pengaturan_profil_controller.dart';
import '../controllers/pengaturan_reset_controller.dart';
import '../controllers/pengaturan_restore_controller.dart';
import '../controllers/pengaturan_sales_report_export_controller.dart';
import '../controllers/pengaturan_settings_controller.dart';
import '../widgets/about_app_dialog.dart';
import '../widgets/backup_protection_sheet.dart';
import '../widgets/default_tax_dialog.dart';
import '../widgets/modal_awal_usaha_dialog.dart';
import '../widgets/restore_backup_dialogs.dart';
import 'edit_profil_usaha_page.dart';

// Colors from the Settings frame. Geist and the blue accent match Katalog.
const _background = Color(0xFFFAF9F5);
const _ink = Color(0xFF1B1C1A);
const _secondary = Color(0xFF434654);
const _outline = Color(0xFFC3C6D6);
const _divider = Color(0xFFD8DAE4);
const _resetInk = Color(0xFF93000A);

enum _ResetAction { exportBackup, reset }

class _ResetDialogRoute<T> extends DialogRoute<T> {
  _ResetDialogRoute({
    required super.context,
    required super.builder,
    required this.lightBarrierColor,
  });

  final Color lightBarrierColor;

  // Read the current theme when the open route rebuilds its barrier.
  @override
  Color get barrierColor =>
      Theme.of(navigator!.context).brightness == Brightness.dark
      ? const Color(0xBF0B0F14)
      : lightBarrierColor;
}

enum _CurrencyOption {
  rupiah('IDR', 'Rupiah (IDR)', 'Rp'),
  usDollar('USD', 'US Dollar (USD)', r'$'),
  singaporeDollar('SGD', 'Singapore Dollar (SGD)', r'S$');

  const _CurrencyOption(this.code, this.label, this.symbol);

  final String code;
  final String label;
  final String symbol;

  String get displayLabel => '$label - $symbol';
}

class _CurrencyDialog extends StatelessWidget {
  const _CurrencyDialog({required this.currentCode});

  final String currentCode;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = _SettingsColors(theme);
    return Theme(
      data: colors.dark ? theme : CatalogTheme.of(context),
      child: Dialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
        constraints: const BoxConstraints(maxWidth: 358),
        backgroundColor: colors.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: colors.outline),
        ),
        clipBehavior: Clip.antiAlias,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
                child: Semantics(
                  header: true,
                  child: Text(
                    'Pilih Mata Uang',
                    style: TextStyle(
                      fontFamily: 'Geist',
                      fontSize: 18,
                      height: 24 / 18,
                      fontWeight: FontWeight.w600,
                      color: colors.ink,
                    ),
                  ),
                ),
              ),
              for (final option in _CurrencyOption.values) ...[
                if (option != _CurrencyOption.values.first)
                  Divider(
                    height: 1,
                    indent: 20,
                    endIndent: 20,
                    color: colors.dark ? colors.divider : colors.outline,
                  ),
                _optionRow(context, option, colors),
              ],
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                child: Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: TextButton(
                    style: TextButton.styleFrom(
                      foregroundColor: colors.accent,
                      minimumSize: const Size(48, 48),
                      textStyle: const TextStyle(
                        fontFamily: 'Geist',
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Batal'),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _optionRow(
    BuildContext context,
    _CurrencyOption option,
    _SettingsColors colors,
  ) {
    final selected = option.code == currentCode;
    final unselectedColor = colors.dark ? colors.outline : colors.secondary;
    return MergeSemantics(
      child: Semantics(
        checked: selected,
        inMutuallyExclusiveGroup: true,
        child: InkWell(
          onTap: () => Navigator.of(context).pop(option),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      option.displayLabel,
                      style: TextStyle(
                        fontFamily: 'Geist',
                        fontSize: 16,
                        height: 1.5,
                        fontWeight: selected
                            ? FontWeight.w500
                            : FontWeight.w400,
                        color: colors.ink,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Icon(
                    selected
                        ? Icons.radio_button_checked
                        : Icons.radio_button_off,
                    size: 20,
                    color: selected ? colors.accent : unselectedColor,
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

class PengaturanPage extends ConsumerStatefulWidget {
  const PengaturanPage({super.key});

  @override
  ConsumerState<PengaturanPage> createState() => _PengaturanPageState();
}

class _PengaturanPageState extends ConsumerState<PengaturanPage> {
  static const _supportEmail = 'maulanamasiqbal@gmail.com';
  static const _supportEmailChannel = MethodChannel(
    'pujangga_pos/support_email',
  );
  bool _openingSupport = false;
  bool _exportingCsv = false;

  Future<void> _openSupport() async {
    if (_openingSupport) return;
    _openingSupport = true;
    try {
      if (await _composeSupportEmail() || !mounted) return;

      final copy = await showDialog<bool>(
        context: context,
        barrierColor: const Color(0x99000000),
        builder: (context) => const _SupportEmailDialog(email: _supportEmail),
      );
      if (copy != true || !mounted) return;

      var message = 'Alamat email disalin.';
      try {
        await Clipboard.setData(const ClipboardData(text: _supportEmail));
      } on PlatformException {
        message = 'Alamat email gagal disalin. Coba lagi.';
      }
      if (mounted) {
        final messenger = ScaffoldMessenger.of(context);
        messenger.showSnackBar(SnackBar(content: Text(message)));
      }
    } finally {
      _openingSupport = false;
    }
  }

  Future<bool> _composeSupportEmail() async {
    try {
      final opened = await _supportEmailChannel.invokeMethod<bool>(
        'composeEmail',
        _supportEmail,
      );
      return opened == true;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  Future<void> _handleSettingsSubmit(AppSettings settings) async {
    try {
      await ref
          .read(pengaturanSettingsControllerProvider.notifier)
          .save(settings);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Preferensi operasional berhasil diperbarui.'),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              e is AppException
                  ? e.message
                  : 'Preferensi belum tersimpan. Coba lagi.',
            ),
          ),
        );
      }
    }
  }

  Future<void> _handleResetDatabase() async {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();

    try {
      await ref.read(pengaturanResetControllerProvider.notifier).resetAppData();

      if (!mounted) {
        return;
      }

      context.go(AppRoutes.setup);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Semua data aplikasi berhasil dihapus. Silakan siapkan usaha lagi untuk mulai memakai aplikasi.',
          ),
        ),
      );
    } catch (error) {
      if (!mounted) {
        return;
      }

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal mereset data aplikasi: ${error.toString()}'),
        ),
      );
    }
  }

  Future<bool> _handleCreateBackup() async {
    final protection = await showBackupProtectionSheet(context);
    if (!mounted || protection == null) return false;
    ScaffoldMessenger.of(context).hideCurrentSnackBar();

    try {
      final backup = await ref
          .read(pengaturanBackupControllerProvider.notifier)
          .createBackup(password: protection.password);

      if (!mounted) {
        return false;
      }

      final messenger = ScaffoldMessenger.of(context);
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            'Cadangan data berhasil dibuat: ${backup.fileName} (${backup.totalRecords} record). ${backup.warnings.join(' ')}',
          ),
        ),
      );

      try {
        await SharePlus.instance.share(
          ShareParams(
            subject: 'Cadangan Data Pujangga POS',
            text:
                'File backup lokal Pujangga POS dibuat pada ${backup.generatedAt.toLocal().toIso8601String()}.',
            files: [XFile(backup.filePath)],
          ),
        );
      } catch (error) {
        if (!mounted) {
          return false;
        }

        messenger.showSnackBar(
          SnackBar(
            content: Text(
              'Cadangan tersimpan di ${backup.filePath}, tetapi menu bagikan gagal dibuka: $error',
            ),
          ),
        );
        return false;
      }
      return true;
    } catch (error) {
      if (!mounted) {
        return false;
      }

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal mencadangkan data: ${error.toString()}')),
      );
      return false;
    }
  }

  Future<void> _exportBeforeReset() async {
    if (!await _handleCreateBackup() || !mounted) return;
    final saved = await Navigator.of(context, rootNavigator: true).push(
      _ResetDialogRoute<bool>(
        context: context,
        lightBarrierColor: Colors.black54,
        builder: (context) {
          final colors = _SettingsColors(Theme.of(context));
          return AlertDialog(
            scrollable: true,
            title: const Text('Cadangan sudah disimpan?'),
            content: const Text(
              'Pastikan file telah disimpan di luar penyimpanan aplikasi dan kata sandinya dicatat. Reset akan menghapus semua cadangan lokal aplikasi. Membuka menu bagikan saja belum menjamin file tersimpan.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Batal'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                style: colors.dark ? _resetButtonStyle(colors) : null,
                child: const Text('Sudah, Reset Semua Data'),
              ),
            ],
          );
        },
      ),
    );
    if (saved == true && mounted) await _handleResetDatabase();
  }

  Future<void> _showRestoreOptions() async {
    final source = await showRestoreSourceDialog(context);
    if (!mounted) return;
    switch (source) {
      case RestoreSource.file:
        await _handlePickRestoreFile();
      case RestoreSource.recovery:
        await _showRecoverySnapshots();
      case null:
        return;
    }
  }

  Future<void> _showRecoverySnapshots() async {
    try {
      final files = await ref.read(appRecoveryServiceProvider).snapshots();
      if (!mounted) return;
      final selected = await showRecoverySnapshotsDialog(context, files);
      if (!mounted || selected == null) return;
      final candidate = await ref
          .read(pengaturanRestoreControllerProvider.notifier)
          .inspectRecoverySnapshot(
            selected,
            openEncryptedBackup: _openEncryptedBackup,
          );
      if (mounted && candidate != null) await _confirmRestore(candidate);
    } catch (error) {
      _showRestoreError('Gagal membuka cadangan pemulihan', error);
    }
  }

  Future<void> _handleExportSalesReportCsv({
    SalesReportExportFile? savedExport,
  }) async {
    if (!mounted || _exportingCsv) return;
    setState(() => _exportingCsv = true);
    ScaffoldMessenger.of(context).hideCurrentSnackBar();

    try {
      final export =
          savedExport ??
          await ref
              .read(pengaturanSalesReportExportControllerProvider.notifier)
              .exportSalesReport();
      if (mounted) await _shareSalesReportCsv(export);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Gagal mengekspor laporan penjualan. Silakan coba lagi.',
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _exportingCsv = false);
    }
  }

  Future<void> _shareSalesReportCsv(SalesReportExportFile export) async {
    ShareResultStatus status;
    try {
      final result = await SharePlus.instance.share(
        ShareParams(
          subject: 'Laporan Penjualan CSV',
          text:
              'File CSV laporan penjualan Pujangga POS dibuat pada ${export.generatedAt.toLocal().toIso8601String()}.',
          files: [XFile(export.filePath, mimeType: 'text/csv')],
        ),
      );
      status = result.status;
    } catch (_) {
      status = ShareResultStatus.unavailable;
    }
    if (!mounted) return;

    final sharingFailed = status == ShareResultStatus.unavailable;
    final message = switch (status) {
      ShareResultStatus.success =>
        'CSV tersimpan: ${export.fileName} (${export.transactionCount} transaksi).',
      ShareResultStatus.dismissed => 'File CSV tersimpan.',
      ShareResultStatus.unavailable =>
        'File CSV tersimpan. Menu bagikan tidak dapat dibuka.',
    };
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        action: sharingFailed
            ? SnackBarAction(
                label: 'Coba lagi',
                onPressed: () =>
                    _handleExportSalesReportCsv(savedExport: export),
              )
            : null,
      ),
    );
  }

  Future<void> _handlePickRestoreFile() async {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();

    try {
      final candidate = await ref
          .read(pengaturanRestoreControllerProvider.notifier)
          .pickBackupFile(openEncryptedBackup: _openEncryptedBackup);
      if (mounted && candidate != null) await _confirmRestore(candidate);
    } catch (error) {
      _showRestoreError('Gagal membaca file backup', error);
    }
  }

  Future<AppBackupRestoreCandidate?> _openEncryptedBackup(
    String fileName,
    Future<AppBackupRestoreCandidate> Function(String password) inspect,
  ) async {
    if (!mounted) return null;
    return showEncryptedBackupSheet(
      context,
      fileName: fileName,
      inspect: inspect,
    );
  }

  void _showRestoreError(String title, Object error) {
    if (!mounted) return;
    final message = error is AppException
        ? error.message
        : 'Silakan coba lagi.';
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text('$title: $message')));
  }

  Future<void> _confirmRestore(AppBackupRestoreCandidate candidate) async {
    final confirmed = await showRestoreBackupConfirmation(context, candidate);
    if (!mounted || confirmed != true) return;

    final protection = await showRecoveryProtectionDialog(context);
    final password = protection?.password;
    if (!mounted || password == null) return;
    ScaffoldMessenger.of(context).hideCurrentSnackBar();

    try {
      await ref
          .read(pengaturanRestoreControllerProvider.notifier)
          .restoreBackup(candidate, recoveryPassword: password);

      if (!mounted) {
        return;
      }

      context.go(
        candidate.hasBusinessProfile ? AppRoutes.home : AppRoutes.setup,
      );
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Data dari ${candidate.fileName} berhasil dipulihkan ke aplikasi. ${candidate.warnings.join(' ')}',
          ),
        ),
      );
    } catch (error) {
      _showRestoreError('Gagal memulihkan data', error);
    }
  }

  Future<void> _openEditProfile(BusinessProfile? profile) async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => EditProfilUsahaPage(profile: profile)),
    );
    if (saved == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Profil usaha berhasil diperbarui.')),
      );
    }
  }

  Future<void> _showModalAwalUsahaDialog(
    BusinessProfile profile,
    AppSettings settings,
  ) async {
    final saved = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      barrierColor: Colors.transparent,
      useSafeArea: false,
      builder: (context) => Stack(
        fit: StackFit.expand,
        children: [
          IgnorePointer(
            child: ColoredBox(
              color: Theme.of(context).brightness == Brightness.dark
                  ? Colors.black.withValues(alpha: 0.65)
                  : const Color(0x59051E2C),
            ),
          ),
          SafeArea(
            child: ModalAwalUsahaDialog(
              initialAmount: profile.modalAwalUsaha,
              currencyCode: settings.currencyCode,
              currencySymbol: settings.currencySymbol,
              onSave: (amount) => ref
                  .read(pengaturanProfilControllerProvider.notifier)
                  .save(profile.copyWith(modalAwalUsaha: amount)),
            ),
          ),
        ],
      ),
    );
    if (saved == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Modal awal usaha berhasil diperbarui.')),
      );
    }
  }

  Future<void> _showCurrencyDialog(AppSettings settings) async {
    final selected = await showDialog<_CurrencyOption>(
      context: context,
      barrierColor: Colors.transparent,
      useSafeArea: false,
      builder: (context) {
        final theme = Theme.of(context);
        return Stack(
          fit: StackFit.expand,
          children: [
            // Paint from the live theme while the route handles dismissal.
            IgnorePointer(
              child: ColoredBox(
                color: theme.brightness == Brightness.dark
                    ? theme.colorScheme.scrim.withValues(alpha: 0.65)
                    : const Color(0x660D1D29),
              ),
            ),
            SafeArea(
              child: _CurrencyDialog(currentCode: settings.currencyCode),
            ),
          ],
        );
      },
    );
    if (!mounted ||
        selected == null ||
        selected.code == settings.currencyCode) {
      return;
    }

    await _handleSettingsSubmit(
      AppSettings(
        currencyCode: selected.code,
        currencySymbol: selected.symbol,
        defaultTaxPercent: settings.defaultTaxPercent,
        stockAllowNegative: settings.stockAllowNegative,
        autoPrintReceipt: settings.autoPrintReceipt,
        receiptHeader: settings.receiptHeader,
        receiptFooter: settings.receiptFooter,
      ),
    );
  }

  String _taxText(double percent) =>
      percent.toString().replaceFirst(RegExp(r'\.0$'), '');

  Future<void> _showAboutDialog() => showDialog<void>(
    context: context,
    barrierColor: Colors.transparent,
    useSafeArea: false,
    builder: (context) => Stack(
      fit: StackFit.expand,
      children: [
        // Paint from the live theme while the route handles dismissal.
        IgnorePointer(
          child: ColoredBox(
            color: Theme.of(context).brightness == Brightness.dark
                ? const Color(0xFF05080C).withValues(alpha: 0.7)
                : const Color(0x59051E2C),
          ),
        ),
        const SafeArea(child: AboutAppDialog()),
      ],
    ),
  );

  Future<void> _showTaxDialog(AppSettings settings) async {
    final parsedTax = await showDialog<double>(
      context: context,
      barrierColor: Colors.transparent,
      useSafeArea: false,
      builder: (context) => Stack(
        fit: StackFit.expand,
        children: [
          IgnorePointer(
            child: ColoredBox(
              color: Theme.of(context).brightness == Brightness.dark
                  ? const Color(0xB3070B10)
                  : const Color(0x59051E2C),
            ),
          ),
          SafeArea(
            child: DefaultTaxDialog(
              initialValue: _taxText(settings.defaultTaxPercent),
            ),
          ),
        ],
      ),
    );
    if (mounted && parsedTax != null) {
      await _handleSettingsSubmit(
        AppSettings(
          currencyCode: settings.currencyCode,
          currencySymbol: settings.currencySymbol,
          defaultTaxPercent: parsedTax,
          stockAllowNegative: settings.stockAllowNegative,
          autoPrintReceipt: settings.autoPrintReceipt,
          receiptHeader: settings.receiptHeader,
          receiptFooter: settings.receiptFooter,
        ),
      );
    }
  }

  Future<void> _saveSwitch(
    AppSettings settings, {
    bool? autoPrintReceipt,
    bool? stockAllowNegative,
  }) => _handleSettingsSubmit(
    AppSettings(
      currencyCode: settings.currencyCode,
      currencySymbol: settings.currencySymbol,
      defaultTaxPercent: settings.defaultTaxPercent,
      stockAllowNegative: stockAllowNegative ?? settings.stockAllowNegative,
      autoPrintReceipt: autoPrintReceipt ?? settings.autoPrintReceipt,
      receiptHeader: settings.receiptHeader,
      receiptFooter: settings.receiptFooter,
    ),
  );

  Future<void> _showResetConfirmDialog() async {
    if (ref.read(pengaturanResetControllerProvider).isLoading) return;

    final action = await Navigator.of(context, rootNavigator: true).push(
      _ResetDialogRoute<_ResetAction>(
        context: context,
        lightBarrierColor: const Color(0x591B1C1A),
        builder: (context) {
          final colors = _SettingsColors(Theme.of(context));
          return Theme(
            data: CatalogTheme.listTheme(context),
            child: AlertDialog(
              scrollable: true,
              insetPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 24,
              ),
              constraints: const BoxConstraints(maxWidth: 358),
              backgroundColor: colors.surface,
              surfaceTintColor: Colors.transparent,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: BorderSide(
                  color: colors.dark ? colors.divider : colors.outline,
                ),
              ),
              titlePadding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
              contentPadding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              actionsPadding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
              actionsOverflowDirection: VerticalDirection.down,
              actionsOverflowButtonSpacing: 8,
              title: Text(
                'Reset Data Aplikasi?',
                style: TextStyle(
                  fontFamily: 'Geist',
                  fontSize: colors.dark ? 19 : 18,
                  height: colors.dark ? 26 / 19 : 24 / 18,
                  fontWeight: colors.dark ? FontWeight.w700 : FontWeight.w600,
                  color: colors.ink,
                ),
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Profil usaha, pengaturan, katalog, transaksi, dan riwayat stok Pujangga-POS akan dihapus permanen dari perangkat ini.',
                    style: TextStyle(color: colors.secondary, height: 20 / 14),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Semua cadangan lokal aplikasi, termasuk cadangan pemulihan, juga akan dihapus. File yang sudah diekspor ke penyimpanan di luar aplikasi tetap ada.',
                    style: TextStyle(color: colors.secondary, height: 20 / 14),
                  ),
                  const SizedBox(height: 8),
                  TextButton(
                    onPressed: () =>
                        Navigator.pop(context, _ResetAction.exportBackup),
                    child: const Text('Cadangkan dan Ekspor Dulu'),
                  ),
                ],
              ),
              actions: [
                OutlinedButton(
                  onPressed: () => Navigator.pop(context),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: colors.ink,
                    side: BorderSide(color: colors.outline),
                    minimumSize: const Size(0, 48),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  child: const Text('Batal'),
                ),
                FilledButton(
                  onPressed: () => Navigator.pop(context, _ResetAction.reset),
                  style: _resetButtonStyle(colors),
                  child: const Text('Reset Semua Data'),
                ),
              ],
            ),
          );
        },
      ),
    );
    if (!mounted) return;

    switch (action) {
      case _ResetAction.exportBackup:
        await _exportBeforeReset();
      case _ResetAction.reset:
        await _handleResetDatabase();
      case null:
        return;
    }
  }

  ButtonStyle _resetButtonStyle(_SettingsColors colors) =>
      FilledButton.styleFrom(
        backgroundColor: colors.dark
            ? colors.dangerSurface
            : const Color(0xFF871E2C),
        foregroundColor: colors.dark ? colors.danger : Colors.white,
        minimumSize: const Size(0, 48),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      );

  String _getCurrencyLabel(String code) {
    for (final option in _CurrencyOption.values) {
      if (option.code == code) return option.label;
    }
    return code;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = _SettingsColors(theme);
    final profileState = ref.watch(businessProfileProvider);
    final settingsState = ref.watch(appSettingsProvider);
    final appVersion = ref.watch(appVersionLabelProvider);
    final saving = ref.watch(pengaturanSettingsControllerProvider).isLoading;
    final backingUp = ref.watch(pengaturanBackupControllerProvider).isLoading;
    final restoring = ref.watch(pengaturanRestoreControllerProvider).isLoading;
    final resetting = ref.watch(pengaturanResetControllerProvider).isLoading;
    // Keep the app on this screen while its dataset is being replaced.
    final replacing = restoring || resetting;

    return PopScope(
      canPop: !replacing,
      child: AbsorbPointer(
        absorbing: replacing,
        child: Theme(
          data: colors.dark
              ? theme.copyWith(
                  textTheme: theme.textTheme.apply(fontFamily: 'Geist'),
                )
              : CatalogTheme.of(context),
          child: Scaffold(
            backgroundColor: colors.background,
            appBar: AppBar(
              toolbarHeight: 63,
              backgroundColor: colors.background,
              foregroundColor: colors.ink,
              elevation: 0,
              scrolledUnderElevation: 0,
              leading: BackButton(
                onPressed: replacing ? null : () => context.pop(),
              ),
              title: const Text(
                'Pengaturan',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
              ),
              bottom: PreferredSize(
                preferredSize: const Size.fromHeight(1),
                child: Divider(height: 1, color: colors.outline),
              ),
            ),
            body: profileState.when(
              data: (profile) => settingsState.when(
                data: (settings) => SafeArea(
                  top: false,
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
                    children: [
                      _buildProfileCard(profile),
                      const SizedBox(height: 16),
                      _section('Administrasi Bisnis', [
                        _row(
                          Icons.badge_outlined,
                          'Karyawan',
                          description: 'Komisi transaksi dan gaji bulanan',
                          onTap: () => context.push(AppRoutes.employees),
                        ),
                        _row(
                          Icons.receipt_long_outlined,
                          'Pengeluaran',
                          description: 'Biaya operasional, komisi, dan gaji',
                          onTap: () => context.push(AppRoutes.expenses),
                        ),
                        _row(
                          Icons.account_balance_wallet_outlined,
                          'Modal Awal Usaha',
                          value: CurrencyFormatter.format(
                            profile?.modalAwalUsaha ?? 0,
                          ),
                          onTap: profile == null
                              ? null
                              : () => _showModalAwalUsahaDialog(
                                  profile,
                                  settings,
                                ),
                        ),
                      ]),
                      const SizedBox(height: 16),
                      _section('Preferensi Operasional', [
                        _row(
                          Icons.payments_outlined,
                          'Mata Uang',
                          value: _getCurrencyLabel(settings.currencyCode),
                          onTap: saving
                              ? null
                              : () => _showCurrencyDialog(settings),
                        ),
                        _row(
                          Icons.percent,
                          'Pajak Default',
                          value: '${_taxText(settings.defaultTaxPercent)}%',
                          onTap: saving ? null : () => _showTaxDialog(settings),
                        ),
                        _switchRow(
                          Icons.print_outlined,
                          'Cetak Struk Otomatis',
                          settings.autoPrintReceipt,
                          saving
                              ? null
                              : (value) => _saveSwitch(
                                  settings,
                                  autoPrintReceipt: value,
                                ),
                        ),
                        _switchRow(
                          Icons.inventory_2_outlined,
                          'Izinkan Stok Minus',
                          settings.stockAllowNegative,
                          saving
                              ? null
                              : (value) => _saveSwitch(
                                  settings,
                                  stockAllowNegative: value,
                                ),
                        ),
                      ], saving: saving),
                      const SizedBox(height: 16),
                      _section('Manajemen Data Lokal', [
                        _row(
                          Icons.sd_storage_outlined,
                          'Cadangkan Data',
                          busy: backingUp,
                          onTap: backingUp || replacing
                              ? null
                              : _handleCreateBackup,
                        ),
                        _row(
                          Icons.restore_page_outlined,
                          'Pulihkan Data',
                          busy: restoring,
                          onTap: backingUp || replacing
                              ? null
                              : _showRestoreOptions,
                        ),
                        _row(
                          Icons.description_outlined,
                          'Ekspor Laporan Penjualan (CSV)',
                          busy: _exportingCsv,
                          onTap: _exportingCsv
                              ? null
                              : _handleExportSalesReportCsv,
                        ),
                      ]),
                      const SizedBox(height: 16),
                      _buildResetCard(
                        busy: resetting,
                        onTap: replacing || backingUp
                            ? null
                            : _showResetConfirmDialog,
                      ),
                      const SizedBox(height: 16),
                      _section('Tentang Aplikasi', [
                        _row(
                          Icons.help_outline,
                          'Pusat Bantuan',
                          onTap: _openSupport,
                        ),
                        _row(
                          Icons.info_outline,
                          'Tentang Pujangga-POS',
                          onTap: _showAboutDialog,
                        ),
                        _row(
                          Icons.verified_outlined,
                          'Versi Aplikasi',
                          value: appVersion,
                          readOnly: true,
                        ),
                      ]),
                    ],
                  ),
                ),
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (error, _) => _buildErrorScreen(
                  error.toString(),
                  () => ref.invalidate(appSettingsProvider),
                ),
              ),
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (error, _) => _buildErrorScreen(
                error.toString(),
                () => ref.invalidate(businessProfileProvider),
              ),
            ),
          ),
        ),
      ),
    );
  }

  _SettingsColors get _colors => _SettingsColors(Theme.of(context));

  Widget _buildProfileCard(BusinessProfile? profile) {
    final colors = _colors;
    final logoPath = profile?.logoPath;
    return _card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            if (logoPath == null || logoPath.isEmpty)
              _icon(Icons.storefront_outlined, size: 40)
            else
              SizedBox.square(
                dimension: 40,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: BusinessLogo(
                    path: logoPath,
                    onError: (context, error, stackTrace) =>
                        _icon(Icons.storefront_outlined, size: 40),
                  ),
                ),
              ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    profile?.businessName ?? 'Nama Usaha Belum Diisi',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: colors.ink,
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (profile != null)
                    Text(
                      profile.businessType,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: colors.secondary, fontSize: 13),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Flexible(
              child: OutlinedButton(
                onPressed: () => _openEditProfile(profile),
                style: OutlinedButton.styleFrom(
                  foregroundColor: colors.ink,
                  side: BorderSide(color: colors.outline),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 8,
                  ),
                  minimumSize: const Size(0, 40),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                child: const Text('Edit Profil', textAlign: TextAlign.center),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildResetCard({required bool busy, required VoidCallback? onTap}) {
    final colors = _colors;
    return _card(
      color: colors.dangerSurface,
      borderColor: colors.dangerOutline,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _icon(Icons.delete_forever_outlined, destructive: true),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Reset Data Aplikasi',
                      style: TextStyle(
                        color: colors.danger,
                        fontWeight: FontWeight.w600,
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Hapus semua data Pujangga-POS dari perangkat ini secara permanen.',
                      style: TextStyle(
                        color: colors.dangerDescription,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
              if (busy) ...[
                const SizedBox(width: 12),
                const SizedBox.square(
                  dimension: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildErrorScreen(String message, VoidCallback onRetry) {
    final colors = _colors;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.warning_amber_rounded, size: 48, color: colors.danger),
            const SizedBox(height: 16),
            const Text(
              'Gagal memuat pengaturan',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            FilledButton(onPressed: onRetry, child: const Text('Muat Ulang')),
          ],
        ),
      ),
    );
  }

  Widget _section(String title, List<Widget> rows, {bool saving = false}) {
    final colors = _colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 8),
          child: Row(
            children: [
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text(
                    title,
                    style: TextStyle(
                      color: colors.secondary,
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ),
              if (saving)
                SizedBox.square(
                  dimension: 12,
                  child: CircularProgressIndicator(
                    color: colors.accent,
                    strokeWidth: 2,
                    semanticsLabel: 'Menyimpan preferensi',
                  ),
                ),
            ],
          ),
        ),
        _card(
          child: Column(
            children: [
              for (var index = 0; index < rows.length; index++) ...[
                if (index > 0)
                  Divider(
                    height: 1,
                    indent: 64,
                    endIndent: 16,
                    color: colors.divider,
                  ),
                rows[index],
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _card({required Widget child, Color? color, Color? borderColor}) {
    final colors = _colors;
    return Material(
      color: color ?? colors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: borderColor ?? colors.divider),
      ),
      clipBehavior: Clip.antiAlias,
      child: child,
    );
  }

  Widget _icon(IconData icon, {double size = 36, bool destructive = false}) {
    final colors = _colors;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: destructive ? colors.dangerIconSurface : colors.iconSurface,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Icon(
        icon,
        size: size == 40 ? 22 : 20,
        color: destructive ? colors.danger : colors.accent,
      ),
    );
  }

  Widget _row(
    IconData icon,
    String label, {
    String? description,
    String? value,
    VoidCallback? onTap,
    bool busy = false,
    bool readOnly = false,
    Widget? control,
  }) {
    final colors = _colors;
    return InkWell(
      onTap: onTap,
      excludeFromSemantics: control != null,
      child: LayoutBuilder(
        builder: (context, constraints) => Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            children: [
              _icon(icon),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: TextStyle(
                        color: colors.ink,
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    if (description != null)
                      Text(
                        description,
                        style: TextStyle(color: colors.secondary, fontSize: 13),
                      ),
                  ],
                ),
              ),
              if (value != null) ...[
                const SizedBox(width: 8),
                ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: constraints.maxWidth * .40,
                  ),
                  child: Text(
                    value,
                    textAlign: TextAlign.end,
                    style: TextStyle(
                      color: colors.secondary,
                      fontSize: 14,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ],
              if (control != null) ...[
                const SizedBox(width: 8),
                control,
              ] else if (!readOnly) ...[
                const SizedBox(width: 6),
                if (busy)
                  const SizedBox.square(
                    dimension: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                else
                  Icon(Icons.chevron_right, size: 20, color: colors.secondary),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _switchRow(
    IconData icon,
    String label,
    bool value,
    ValueChanged<bool>? onChanged,
  ) {
    final colors = _colors;
    final scheme = colors.theme.colorScheme;
    return MergeSemantics(
      child: _row(
        icon,
        label,
        onTap: onChanged == null ? null : () => onChanged(!value),
        control: Switch(
          value: value,
          onChanged: onChanged,
          activeTrackColor: colors.accent,
          activeThumbColor: colors.dark ? scheme.onPrimary : Colors.white,
          inactiveTrackColor: colors.dark
              ? scheme.surfaceContainerHighest
              : const Color(0xFFE3E2DF),
          inactiveThumbColor: colors.dark
              ? scheme.onSurfaceVariant
              : Colors.white,
          trackColor: WidgetStateProperty.resolveWith((states) {
            if (!states.contains(WidgetState.disabled)) return null;
            if (states.contains(WidgetState.selected)) {
              return colors.iconSurface;
            }
            return colors.dark
                ? scheme.surfaceContainerHighest
                : const Color(0xFFE3E2DF);
          }),
          thumbColor: WidgetStateProperty.resolveWith((states) {
            if (!states.contains(WidgetState.disabled)) return null;
            return states.contains(WidgetState.selected)
                ? colors.accent
                : colors.outline;
          }),
          trackOutlineColor: WidgetStatePropertyAll(
            colors.dark && !value ? scheme.outline : Colors.transparent,
          ),
          trackOutlineWidth: WidgetStatePropertyAll(
            colors.dark && !value ? 1 : 0,
          ),
          materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
        ),
      ),
    );
  }
}

class _SupportEmailDialog extends StatelessWidget {
  const _SupportEmailDialog({required this.email});

  final String email;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final colors = _SettingsColors(theme);
    final outline = colors.dark ? scheme.outlineVariant : colors.outline;
    const buttonText = TextStyle(fontWeight: FontWeight.w600);

    return AlertDialog(
      scrollable: true,
      insetPadding: const EdgeInsets.all(24),
      constraints: const BoxConstraints(maxWidth: 342),
      backgroundColor: colors.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: BorderSide(color: outline),
      ),
      titlePadding: const EdgeInsets.fromLTRB(24, 24, 24, 12),
      contentPadding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
      actionsPadding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
      actionsOverflowButtonSpacing: 8,
      title: Text(
        'Pusat Bantuan',
        style: theme.textTheme.titleLarge?.copyWith(
          color: colors.ink,
          fontSize: 18,
          fontWeight: FontWeight.w600,
        ),
      ),
      content: SizedBox(
        width: 294,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Tidak ada aplikasi email yang tersedia di perangkat ini. '
              'Silakan hubungi kami melalui alamat email berikut:',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: colors.secondary,
              ),
            ),
            const SizedBox(height: 12),
            DecoratedBox(
              decoration: BoxDecoration(
                color: colors.dark
                    ? scheme.surfaceContainerHighest
                    : _background,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: outline),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                child: SelectableText(
                  email,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: colors.accent,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          style: TextButton.styleFrom(
            foregroundColor: colors.accent,
            minimumSize: const Size(48, 48),
          ),
          child: const Text('Tutup'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(true),
          style: FilledButton.styleFrom(
            backgroundColor: colors.accent,
            foregroundColor: colors.dark ? scheme.onPrimary : Colors.white,
            minimumSize: const Size(48, 48),
            padding: const EdgeInsets.symmetric(horizontal: 20),
            textStyle: buttonText,
          ),
          child: const Text('Salin alamat email'),
        ),
      ],
    );
  }
}

class _SettingsColors {
  _SettingsColors(this.theme);

  final ThemeData theme;

  bool get dark => theme.brightness == Brightness.dark;
  ColorScheme get _scheme => theme.colorScheme;
  StatusColors get _danger =>
      (theme.extension<AppSemanticColors>() ?? AppSemanticColors.dark).danger;

  Color get background => dark ? theme.scaffoldBackgroundColor : _background;
  Color get surface => dark ? _scheme.surface : Colors.white;
  Color get ink => dark ? _scheme.onSurface : _ink;
  Color get secondary => dark ? _scheme.onSurfaceVariant : _secondary;
  Color get outline => dark ? _scheme.outline : _outline;
  Color get divider => dark ? _scheme.outlineVariant : _divider;
  Color get accent => dark ? _scheme.primary : CatalogTheme.accent;
  Color get iconSurface =>
      dark ? _scheme.secondaryContainer : const Color(0xFFDBE1FF);
  Color get danger => dark ? _danger.foreground : _resetInk;
  Color get dangerSurface =>
      dark ? _danger.background : const Color(0xFFFCE4DF);
  Color get dangerOutline =>
      dark ? _danger.foreground : const Color(0xFFEFB5B0);
  Color get dangerDescription =>
      dark ? _danger.foreground : const Color(0xFFA72B2B);
  Color get dangerIconSurface =>
      dark ? _scheme.surface : const Color(0xFFFFDAD6);
}
