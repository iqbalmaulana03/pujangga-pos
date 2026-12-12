import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';

import '../../../../core/utils/currency_formatter.dart';
import '../../../../core/errors/app_exception.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../app/router/app_router.dart';
import '../../../../app/theme/catalog_theme.dart';
import '../../../../core/services/app_startup_service.dart';
import '../../../../shared/widgets/business_logo.dart';
import '../../domain/entities/app_settings.dart';
import '../../domain/entities/app_backup_restore_candidate.dart';
import '../../../setup_usaha/domain/entities/business_profile.dart';
import '../controllers/pengaturan_backup_controller.dart';
import '../controllers/app_recovery_provider.dart';
import '../controllers/pengaturan_profil_controller.dart';
import '../controllers/pengaturan_reset_controller.dart';
import '../controllers/pengaturan_restore_controller.dart';
import '../controllers/pengaturan_sales_report_export_controller.dart';
import '../controllers/pengaturan_settings_controller.dart';
import '../widgets/backup_password_dialog.dart';
import 'edit_profil_usaha_page.dart';

// Colors from the Settings frame. Geist and the blue accent match Katalog.
const _background = Color(0xFFFAF9F5);
const _ink = Color(0xFF1B1C1A);
const _secondary = Color(0xFF434654);
const _outline = Color(0xFFC3C6D6);
const _divider = Color(0xFFD8DAE4);
const _resetInk = Color(0xFF93000A);

enum _RestoreSource { file, recovery }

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
    return Theme(
      data: CatalogTheme.of(context),
      child: Dialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
        constraints: const BoxConstraints(maxWidth: 358),
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: const BorderSide(color: _outline),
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
                  child: const Text(
                    'Pilih Mata Uang',
                    style: TextStyle(
                      fontFamily: 'Geist',
                      fontSize: 18,
                      height: 24 / 18,
                      fontWeight: FontWeight.w600,
                      color: _ink,
                    ),
                  ),
                ),
              ),
              for (final option in _CurrencyOption.values) ...[
                if (option != _CurrencyOption.values.first)
                  const Divider(
                    height: 1,
                    indent: 20,
                    endIndent: 20,
                    color: _outline,
                  ),
                _optionRow(context, option),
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
                      foregroundColor: CatalogTheme.accent,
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

  Widget _optionRow(BuildContext context, _CurrencyOption option) {
    final selected = option.code == currentCode;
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
                        color: _ink,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Icon(
                    selected
                        ? Icons.radio_button_checked
                        : Icons.radio_button_off,
                    size: 20,
                    color: selected ? CatalogTheme.accent : _secondary,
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
  Future<bool> _handleProfileSubmit(BusinessProfile profile) async {
    try {
      await ref.read(pengaturanProfilControllerProvider.notifier).save(profile);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Profil usaha berhasil diperbarui.')),
        );
      }
      return true;
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              e is AppException
                  ? e.message
                  : 'Profil belum tersimpan. Coba lagi.',
            ),
          ),
        );
      }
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
    final protection = await showDialog<BackupProtection>(
      context: context,
      builder: (_) => const BackupPasswordDialog(creating: true),
    );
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
    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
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
            child: const Text('Sudah, Reset Semua Data'),
          ),
        ],
      ),
    );
    if (saved == true && mounted) await _handleResetDatabase();
  }

  Future<void> _showRestoreOptions() async {
    final source = await showDialog<_RestoreSource>(
      context: context,
      builder: (dialogContext) => SimpleDialog(
        title: const Text('Pulihkan Data'),
        children: [
          SimpleDialogOption(
            onPressed: () => Navigator.pop(dialogContext, _RestoreSource.file),
            child: const Text('Pilih File Cadangan'),
          ),
          SimpleDialogOption(
            onPressed: () =>
                Navigator.pop(dialogContext, _RestoreSource.recovery),
            child: const Text('Cadangan Pemulihan'),
          ),
        ],
      ),
    );
    if (!mounted) return;
    switch (source) {
      case _RestoreSource.file:
        await _handlePickRestoreFile();
      case _RestoreSource.recovery:
        await _showRecoverySnapshots();
      case null:
        return;
    }
  }

  Future<void> _showRecoverySnapshots() async {
    try {
      final files = await ref.read(appRecoveryServiceProvider).snapshots();
      if (!mounted) return;
      final selected = await showDialog<String>(
        context: context,
        builder: (context) => SimpleDialog(
          title: const Text('Cadangan Pemulihan'),
          children: files.isEmpty
              ? [
                  const Padding(
                    padding: EdgeInsets.all(24),
                    child: Text('Belum ada cadangan sebelum restore.'),
                  ),
                ]
              : [
                  for (final file in files)
                    SimpleDialogOption(
                      onPressed: () => Navigator.pop(context, file.path),
                      child: Text(
                        'Sebelum restore: ${DateTime.fromMicrosecondsSinceEpoch(int.parse(file.uri.pathSegments.last.split('_').reversed.elementAt(1))).toLocal()}',
                      ),
                    ),
                ],
        ),
      );
      if (!mounted || selected == null) return;
      final protection = await showDialog<BackupProtection>(
        context: context,
        builder: (_) => const BackupPasswordDialog(creating: false),
      );
      if (!mounted || protection?.password == null) return;
      final candidate = await ref
          .read(appRestoreServiceProvider)
          .inspectBackupFile(selected, password: protection!.password);
      if (mounted) _showRestoreConfirmDialog(candidate);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal membuka cadangan pemulihan: $error')),
        );
      }
    }
  }

  Future<void> _handleExportSalesReportCsv() async {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();

    try {
      final export = await ref
          .read(pengaturanSalesReportExportControllerProvider.notifier)
          .exportSalesReport();

      if (!mounted) {
        return;
      }

      final messenger = ScaffoldMessenger.of(context);
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            'Laporan penjualan berhasil diekspor: ${export.fileName} (${export.transactionCount} transaksi).',
          ),
        ),
      );

      try {
        await SharePlus.instance.share(
          ShareParams(
            subject: 'Laporan Penjualan CSV',
            text:
                'File CSV laporan penjualan Pujangga POS dibuat pada ${export.generatedAt.toLocal().toIso8601String()}.',
            files: [XFile(export.filePath)],
          ),
        );
      } catch (error) {
        if (!mounted) {
          return;
        }

        messenger.showSnackBar(
          SnackBar(
            content: Text(
              'File CSV tersimpan di ${export.filePath}, tetapi menu bagikan gagal dibuka: $error',
            ),
          ),
        );
      }
    } catch (error) {
      if (!mounted) {
        return;
      }

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Gagal mengekspor laporan penjualan: ${error.toString()}',
          ),
        ),
      );
    }
  }

  Future<void> _handlePickRestoreFile() async {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();

    try {
      final candidate = await ref
          .read(pengaturanRestoreControllerProvider.notifier)
          .pickBackupFile(
            requestPassword: () async {
              if (!mounted) return null;
              final protection = await showDialog<BackupProtection>(
                context: context,
                builder: (_) => const BackupPasswordDialog(creating: false),
              );
              return protection?.password;
            },
          );

      if (!mounted || candidate == null) {
        return;
      }

      _showRestoreConfirmDialog(candidate);
    } catch (error) {
      if (!mounted) {
        return;
      }

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal membaca file backup: ${error.toString()}'),
        ),
      );
    }
  }

  Future<void> _handleRestoreBackup(AppBackupRestoreCandidate candidate) async {
    final protection = await showDialog<BackupProtection>(
      context: context,
      builder: (_) =>
          const BackupPasswordDialog(creating: true, requireEncryption: true),
    );
    if (!mounted || protection?.password == null) return;
    ScaffoldMessenger.of(context).hideCurrentSnackBar();

    try {
      await ref
          .read(pengaturanRestoreControllerProvider.notifier)
          .restoreBackup(candidate, recoveryPassword: protection!.password!);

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
      if (!mounted) {
        return;
      }

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal memulihkan data: ${error.toString()}')),
      );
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

  void _showModalAwalUsahaDialog(BusinessProfile profile) {
    final controller = TextEditingController(
      text: profile.modalAwalUsaha?.toStringAsFixed(0) ?? '',
    );
    final formKey = GlobalKey<FormState>();

    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          title: const Text(
            'Modal Awal Usaha',
            style: TextStyle(
              fontFamily: 'Inter',
              fontWeight: FontWeight.bold,
              color: Color(0xFF0D5C56),
            ),
          ),
          content: Form(
            key: formKey,
            child: TextFormField(
              controller: controller,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: 'Jumlah Modal (${CurrencyFormatter.symbol})',
                hintText: 'e.g. 5000000',
              ),
              validator: (v) {
                if (v == null || v.trim().isEmpty) {
                  return 'Modal awal wajib diisi';
                }
                final parsed = double.tryParse(v.trim());
                if (parsed == null || parsed < 0) {
                  return 'Modal awal harus berupa angka >= 0';
                }
                return null;
              },
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text(
                'Batal',
                style: TextStyle(color: Color(0xFF3F4947)),
              ),
            ),
            FilledButton(
              onPressed: () {
                if (formKey.currentState!.validate()) {
                  final parsed = double.parse(controller.text.trim());
                  _handleProfileSubmit(
                    profile.copyWith(modalAwalUsaha: parsed),
                  );
                  Navigator.pop(context);
                }
              },
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF0D5C56),
              ),
              child: const Text('Simpan'),
            ),
          ],
        );
      },
    );
  }

  Future<void> _showCurrencyDialog(AppSettings settings) async {
    final selected = await showDialog<_CurrencyOption>(
      context: context,
      barrierColor: const Color(0x660D1D29),
      builder: (context) => _CurrencyDialog(currentCode: settings.currencyCode),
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

  double? _parseTax(String? input) =>
      double.tryParse((input ?? '').trim().replaceAll(',', '.'));

  Future<void> _showTaxDialog(AppSettings settings) async {
    final formKey = GlobalKey<FormState>();

    final parsedTax = await showDialog<double>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text(
            'Atur Pajak Default (%)',
            style: TextStyle(fontFamily: 'Inter', fontWeight: FontWeight.bold),
          ),
          content: Form(
            key: formKey,
            child: TextFormField(
              initialValue: _taxText(settings.defaultTaxPercent),
              onSaved: (value) => Navigator.pop(context, _parseTax(value)),
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: const InputDecoration(labelText: 'Persentase Pajak'),
              validator: (v) {
                final val = _parseTax(v);
                if (val == null || !val.isFinite || val < 0 || val > 100) {
                  return 'Masukkan angka valid 0 - 100';
                }
                return null;
              },
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text(
                'Batal',
                style: TextStyle(color: Color(0xFF3F4947)),
              ),
            ),
            FilledButton(
              onPressed: () {
                if (formKey.currentState!.validate()) {
                  formKey.currentState!.save();
                }
              },
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF0D5C56),
              ),
              child: const Text('Simpan'),
            ),
          ],
        );
      },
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

  void _showResetConfirmDialog() {
    final isResetting = ref.read(pengaturanResetControllerProvider).isLoading;

    showDialog(
      context: context,
      barrierDismissible: !isResetting,
      builder: (context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: const Text(
            'Reset Data Aplikasi?',
            style: TextStyle(
              fontFamily: 'Inter',
              fontWeight: FontWeight.bold,
              color: Color(0xFFBA1A1A),
            ),
          ),
          content: const Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Semua data inti akan dihapus permanen dari perangkat ini, termasuk profil usaha, pengaturan, katalog, transaksi, dan histori stok.',
              ),
              SizedBox(height: 12),
              Text(
                'Tindakan ini tidak bisa dibatalkan. Sebaiknya cadangkan data terlebih dahulu jika masih dibutuhkan. Semua cadangan lokal aplikasi, termasuk cadangan pemulihan, juga dihapus. File yang sudah diekspor ke luar aplikasi tetap ada.',
                style: TextStyle(
                  color: Color(0xFFBA1A1A),
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: isResetting
                  ? null
                  : () {
                      Navigator.pop(context);
                      _exportBeforeReset();
                    },
              child: const Text('Cadangkan dan Ekspor Dulu'),
            ),
            TextButton(
              onPressed: isResetting ? null : () => Navigator.pop(context),
              child: const Text(
                'Batal',
                style: TextStyle(color: Color(0xFF3F4947)),
              ),
            ),
            FilledButton(
              onPressed: isResetting
                  ? null
                  : () {
                      Navigator.pop(context);
                      _handleResetDatabase();
                    },
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFFBA1A1A),
              ),
              child: isResetting
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Text('Reset Semua Data'),
            ),
          ],
        );
      },
    );
  }

  void _showRestoreConfirmDialog(AppBackupRestoreCandidate candidate) {
    showDialog(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: const Text(
            'Pulihkan Data?',
            style: TextStyle(
              fontFamily: 'Inter',
              fontWeight: FontWeight.bold,
              color: Color(0xFF0D5C56),
            ),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Backup terpilih: ${candidate.fileName}',
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 8),
              Text('Dibuat pada ${candidate.generatedAt.toIso8601String()}'),
              const SizedBox(height: 8),
              Text('Total data: ${candidate.totalRecords} record'),
              const SizedBox(height: 12),
              const Text(
                'Data aktif aplikasi akan ditimpa seluruhnya oleh isi backup ini. Sebelum penggantian, buat kata sandi untuk cadangan pemulihan otomatis. Cadangan tersedia di Manajemen Data Lokal. Simpan kata sandinya agar dapat dipulihkan.',
                style: TextStyle(
                  color: Color(0xFFBA1A1A),
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text(
                'Batal',
                style: TextStyle(color: Color(0xFF3F4947)),
              ),
            ),
            FilledButton(
              onPressed: () {
                Navigator.pop(dialogContext);
                _handleRestoreBackup(candidate);
              },
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF0D5C56),
              ),
              child: const Text('Pulihkan Data'),
            ),
          ],
        );
      },
    );
  }

  String _getCurrencyLabel(String code) {
    for (final option in _CurrencyOption.values) {
      if (option.code == code) return option.label;
    }
    return code;
  }

  @override
  Widget build(BuildContext context) {
    final profileState = ref.watch(businessProfileProvider);
    final settingsState = ref.watch(appSettingsProvider);
    final saving = ref.watch(pengaturanSettingsControllerProvider).isLoading;
    final backingUp = ref.watch(pengaturanBackupControllerProvider).isLoading;
    final restoring = ref.watch(pengaturanRestoreControllerProvider).isLoading;
    final resetting = ref.watch(pengaturanResetControllerProvider).isLoading;
    final exporting = ref
        .watch(pengaturanSalesReportExportControllerProvider)
        .isLoading;
    // Keep the app on this screen while its dataset is being replaced.
    final replacing = restoring || resetting;

    return PopScope(
      canPop: !replacing,
      child: AbsorbPointer(
        absorbing: replacing,
        child: Theme(
          data: CatalogTheme.of(context),
          child: Scaffold(
            backgroundColor: _background,
            appBar: AppBar(
              toolbarHeight: 63,
              backgroundColor: _background,
              foregroundColor: _ink,
              elevation: 0,
              scrolledUnderElevation: 0,
              leading: BackButton(
                onPressed: replacing ? null : () => context.pop(),
              ),
              title: const Text(
                'Pengaturan',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
              ),
              bottom: const PreferredSize(
                preferredSize: Size.fromHeight(1),
                child: Divider(height: 1, color: _outline),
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
                              : () => _showModalAwalUsahaDialog(profile),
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
                      ]),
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
                          busy: exporting,
                          onTap: exporting ? null : _handleExportSalesReportCsv,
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
                          onTap: () => ScaffoldMessenger.of(context)
                              .showSnackBar(
                                const SnackBar(
                                  content: Text('Membuka pusat bantuan...'),
                                ),
                              ),
                        ),
                        _row(
                          Icons.info_outline,
                          'Tentang Pujangga-POS',
                          onTap: () => showAboutDialog(
                            context: context,
                            applicationName: 'Pujangga-POS',
                            applicationVersion: AppConstants.appVersion,
                            applicationLegalese:
                                '© 2026 Advanced Agentic Coding Team.',
                          ),
                        ),
                        _row(
                          Icons.verified_outlined,
                          'Versi Aplikasi',
                          value: AppConstants.appVersion,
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

  Widget _buildProfileCard(BusinessProfile? profile) {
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
                    style: const TextStyle(
                      color: _ink,
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (profile != null)
                    Text(
                      profile.businessType,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: _secondary, fontSize: 13),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Flexible(
              child: OutlinedButton(
                onPressed: () => _openEditProfile(profile),
                style: OutlinedButton.styleFrom(
                  foregroundColor: _ink,
                  side: const BorderSide(color: _outline),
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
    return _card(
      color: const Color(0xFFFCE4DF),
      borderColor: const Color(0xFFEFB5B0),
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _icon(Icons.delete_forever_outlined, destructive: true),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Reset Data Aplikasi',
                      style: TextStyle(
                        color: _resetInk,
                        fontWeight: FontWeight.w600,
                        fontSize: 14,
                      ),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'Hapus semua data Pujangga-POS dari perangkat ini secara permanen.',
                      style: TextStyle(color: Color(0xFFA72B2B), fontSize: 13),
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
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.warning_amber_rounded, size: 48, color: _resetInk),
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

  Widget _section(String title, List<Widget> rows) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 8),
          child: Semantics(
            header: true,
            child: Text(
              title,
              style: const TextStyle(
                color: _secondary,
                fontSize: 12,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ),
        _card(
          child: Column(
            children: [
              for (var index = 0; index < rows.length; index++) ...[
                if (index > 0)
                  const Divider(
                    height: 1,
                    indent: 64,
                    endIndent: 16,
                    color: _divider,
                  ),
                rows[index],
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _card({
    required Widget child,
    Color color = Colors.white,
    Color borderColor = _divider,
  }) {
    return Material(
      color: color,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: borderColor),
      ),
      clipBehavior: Clip.antiAlias,
      child: child,
    );
  }

  Widget _icon(IconData icon, {double size = 36, bool destructive = false}) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: destructive ? const Color(0xFFFFDAD6) : const Color(0xFFDBE1FF),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Icon(
        icon,
        size: size == 40 ? 22 : 20,
        color: destructive ? _resetInk : CatalogTheme.accent,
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
                      style: const TextStyle(
                        color: _ink,
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    if (description != null)
                      Text(
                        description,
                        style: const TextStyle(color: _secondary, fontSize: 13),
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
                    style: const TextStyle(
                      color: _secondary,
                      fontSize: 14,
                      fontFeatures: [FontFeature.tabularFigures()],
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
                  const Icon(Icons.chevron_right, size: 20, color: _secondary),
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
    return MergeSemantics(
      child: _row(
        icon,
        label,
        onTap: onChanged == null ? null : () => onChanged(!value),
        control: Switch(
          value: value,
          onChanged: onChanged,
          activeTrackColor: CatalogTheme.accent,
          activeThumbColor: Colors.white,
          inactiveTrackColor: const Color(0xFFE3E2DF),
          inactiveThumbColor: Colors.white,
          trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
          trackOutlineWidth: const WidgetStatePropertyAll(0),
          materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
        ),
      ),
    );
  }
}
