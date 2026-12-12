import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';

import '../../../../core/utils/currency_formatter.dart';
import '../../../../core/errors/app_exception.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../app/router/app_router.dart';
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

  void _showModalAwalUsahaDialog(BusinessProfile? profile) {
    final controller = TextEditingController(
      text: profile?.modalAwalUsaha != null
          ? profile!.modalAwalUsaha!.toStringAsFixed(0)
          : '',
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
                    profile!.copyWith(modalAwalUsaha: parsed),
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

  void _showCurrencyDialog(AppSettings settings) {
    showDialog(
      context: context,
      builder: (context) {
        return SimpleDialog(
          title: const Text(
            'Pilih Mata Uang',
            style: TextStyle(fontFamily: 'Inter', fontWeight: FontWeight.bold),
          ),
          children: [
            SimpleDialogOption(
              onPressed: () {
                Navigator.pop(context);
                _handleSettingsSubmit(
                  AppSettings(
                    currencyCode: 'IDR',
                    currencySymbol: 'Rp',
                    defaultTaxPercent: settings.defaultTaxPercent,
                    stockAllowNegative: settings.stockAllowNegative,
                    autoPrintReceipt: settings.autoPrintReceipt,
                    receiptHeader: settings.receiptHeader,
                    receiptFooter: settings.receiptFooter,
                  ),
                );
              },
              child: const Text('Rupiah (IDR) - Rp'),
            ),
            SimpleDialogOption(
              onPressed: () {
                Navigator.pop(context);
                _handleSettingsSubmit(
                  AppSettings(
                    currencyCode: 'USD',
                    currencySymbol: '\$',
                    defaultTaxPercent: settings.defaultTaxPercent,
                    stockAllowNegative: settings.stockAllowNegative,
                    autoPrintReceipt: settings.autoPrintReceipt,
                    receiptHeader: settings.receiptHeader,
                    receiptFooter: settings.receiptFooter,
                  ),
                );
              },
              child: const Text('US Dollar (USD) - \$'),
            ),
            SimpleDialogOption(
              onPressed: () {
                Navigator.pop(context);
                _handleSettingsSubmit(
                  AppSettings(
                    currencyCode: 'SGD',
                    currencySymbol: 'S\$',
                    defaultTaxPercent: settings.defaultTaxPercent,
                    stockAllowNegative: settings.stockAllowNegative,
                    autoPrintReceipt: settings.autoPrintReceipt,
                    receiptHeader: settings.receiptHeader,
                    receiptFooter: settings.receiptFooter,
                  ),
                );
              },
              child: const Text('Singapore Dollar (SGD) - S\$'),
            ),
          ],
        );
      },
    );
  }

  void _showTaxDialog(AppSettings settings) {
    final taxCtrl = TextEditingController(
      text: settings.defaultTaxPercent.toStringAsFixed(0),
    );
    final formKey = GlobalKey<FormState>();

    showDialog(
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
              controller: taxCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Persentase Pajak'),
              validator: (v) {
                final val = double.tryParse(v ?? '');
                if (val == null || val < 0 || val > 100) {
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
                  final parsedTax = double.parse(taxCtrl.text);
                  Navigator.pop(context);
                  _handleSettingsSubmit(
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
    switch (code) {
      case 'IDR':
        return 'Rupiah (IDR)';
      case 'USD':
        return 'US Dollar (USD)';
      case 'SGD':
        return 'Singapore Dollar (SGD)';
      default:
        return code;
    }
  }

  @override
  Widget build(BuildContext context) {
    final profileAsync = ref.watch(businessProfileProvider);
    final settingsAsync = ref.watch(appSettingsProvider);
    final backupState = ref.watch(pengaturanBackupControllerProvider);
    final resetState = ref.watch(pengaturanResetControllerProvider);
    final restoreState = ref.watch(pengaturanRestoreControllerProvider);
    final exportState = ref.watch(
      pengaturanSalesReportExportControllerProvider,
    );
    final isBackingUp = backupState.isLoading;
    final isResetting = resetState.isLoading;
    final isRestoring = restoreState.isLoading;
    final recoverySnapshots = ref.watch(recoverySnapshotsProvider);
    final isExporting = exportState.isLoading;

    // Keep the single-user app on this screen until replacement completes:
    // otherwise a sale/profile edit could land after the recovery snapshot.
    final replacing = isRestoring || isResetting;
    final scaffold = Scaffold(
      backgroundColor: const Color(0xFFF8FAF8),
      appBar: AppBar(
        toolbarHeight: 56,
        backgroundColor: Colors.white,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Color(0xFF0D5C56)),
          onPressed: () => context.pop(),
        ),
        title: const Text(
          'Pengaturan',
          style: TextStyle(
            fontFamily: 'Inter',
            fontSize: 20,
            fontWeight: FontWeight.bold,
            color: Color(0xFF0D5C56),
          ),
        ),
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, thickness: 1, color: Color(0xFFBEC9C6)),
        ),
      ),
      body: profileAsync.when(
        data: (profile) => settingsAsync.when(
          data: (settings) {
            return ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
              children: [
                // Business Profile Card
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: const Color(0xFFBEC9C6).withValues(alpha: 0.3),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.02),
                        blurRadius: 4,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Stack(
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: 64,
                            height: 64,
                            decoration: BoxDecoration(
                              color: const Color(0xFFECEEED),
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: const Color(0xFFBEC9C6),
                                width: 1,
                              ),
                            ),
                            child: ClipOval(
                              child: BusinessLogo(path: profile?.logoPath),
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.only(right: 48),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    profile?.businessName ??
                                        'Nama Usaha Belum Diisi',
                                    style: const TextStyle(
                                      fontFamily: 'Inter',
                                      fontSize: 18,
                                      fontWeight: FontWeight.bold,
                                      color: Color(0xFF191C1C),
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Row(
                                    children: [
                                      const Icon(
                                        Icons.local_cafe,
                                        size: 14,
                                        color: Color(0xFF3F4947),
                                      ),
                                      const SizedBox(width: 4),
                                      Expanded(
                                        child: Text(
                                          profile?.businessType ??
                                              'Kategori Usaha',
                                          style: const TextStyle(
                                            fontFamily: 'Inter',
                                            fontSize: 13,
                                            color: Color(0xFF3F4947),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 12),
                                  if (profile?.ownerName != null) ...[
                                    _buildProfileDetailRow(
                                      Icons.person,
                                      profile!.ownerName!,
                                    ),
                                    const SizedBox(height: 4),
                                  ],
                                  if (profile?.contactNumber != null) ...[
                                    _buildProfileDetailRow(
                                      Icons.phone,
                                      profile!.contactNumber!,
                                    ),
                                    const SizedBox(height: 4),
                                  ],
                                  if (profile?.address != null) ...[
                                    _buildProfileDetailRow(
                                      Icons.location_on,
                                      profile!.address!,
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                      Positioned(
                        top: 0,
                        right: 0,
                        child: IconButton(
                          tooltip: 'Edit Profil',
                          icon: const Icon(
                            Icons.edit,
                            color: Color(0xFF0D5C56),
                          ),
                          onPressed: () => _openEditProfile(profile),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),

                // Business Administration Card
                _buildSectionHeader('ADMINISTRASI BISNIS'),
                Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: const Color(0xFFBEC9C6).withValues(alpha: 0.3),
                    ),
                  ),
                  child: Column(
                    children: [
                      _buildRowAction(
                        icon: Icons.groups,
                        title: 'Karyawan',
                        subtitle: 'Atur komisi transaksi dan gaji bulanan',
                        onTap: () => context.push(AppRoutes.employees),
                      ),
                      const Divider(
                        height: 1,
                        thickness: 1,
                        color: Color(0xFFF2F4F2),
                      ),
                      _buildRowAction(
                        icon: Icons.receipt_long_outlined,
                        title: 'Pengeluaran',
                        subtitle: 'Biaya operasional, komisi, dan gaji',
                        onTap: () => context.push(AppRoutes.expenses),
                      ),
                      const Divider(
                        height: 1,
                        thickness: 1,
                        color: Color(0xFFF2F4F2),
                      ),
                      _buildRowAction(
                        icon: Icons.account_balance_wallet,
                        title: 'Modal Awal Usaha',
                        value: profile?.modalAwalUsaha != null
                            ? CurrencyFormatter.format(profile!.modalAwalUsaha!)
                            : '${CurrencyFormatter.symbol} 0',
                        onTap: () => _showModalAwalUsahaDialog(profile),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),

                // Operational Preferences Card
                _buildSectionHeader('PREFERENSI OPERASIONAL'),
                Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: const Color(0xFFBEC9C6).withValues(alpha: 0.3),
                    ),
                  ),
                  child: Column(
                    children: [
                      _buildRowAction(
                        icon: Icons.payments,
                        title: 'Mata Uang',
                        value: _getCurrencyLabel(settings.currencyCode),
                        onTap: () => _showCurrencyDialog(settings),
                      ),
                      const Divider(
                        height: 1,
                        thickness: 1,
                        color: Color(0xFFF2F4F2),
                      ),
                      _buildRowAction(
                        icon: Icons.receipt,
                        title: 'Pajak Default',
                        value:
                            '${settings.defaultTaxPercent.toStringAsFixed(0)}%',
                        onTap: () => _showTaxDialog(settings),
                      ),
                      const Divider(
                        height: 1,
                        thickness: 1,
                        color: Color(0xFFF2F4F2),
                      ),
                      _buildSwitchRow(
                        icon: Icons.print,
                        title: 'Cetak Struk Otomatis',
                        value: settings.autoPrintReceipt,
                        onChanged: (val) {
                          _handleSettingsSubmit(
                            AppSettings(
                              currencyCode: settings.currencyCode,
                              currencySymbol: settings.currencySymbol,
                              defaultTaxPercent: settings.defaultTaxPercent,
                              stockAllowNegative: settings.stockAllowNegative,
                              autoPrintReceipt: val,
                              receiptHeader: settings.receiptHeader,
                              receiptFooter: settings.receiptFooter,
                            ),
                          );
                        },
                      ),
                      const Divider(
                        height: 1,
                        thickness: 1,
                        color: Color(0xFFF2F4F2),
                      ),
                      _buildSwitchRow(
                        icon: Icons.exposure_neg_1,
                        title: 'Izinkan Stok Minus',
                        value: settings.stockAllowNegative,
                        onChanged: (val) {
                          _handleSettingsSubmit(
                            AppSettings(
                              currencyCode: settings.currencyCode,
                              currencySymbol: settings.currencySymbol,
                              defaultTaxPercent: settings.defaultTaxPercent,
                              stockAllowNegative: val,
                              autoPrintReceipt: settings.autoPrintReceipt,
                              receiptHeader: settings.receiptHeader,
                              receiptFooter: settings.receiptFooter,
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),

                // Local Data Management Card
                _buildSectionHeader('MANAJEMEN DATA LOKAL'),
                Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: const Color(0xFFBEC9C6).withValues(alpha: 0.3),
                    ),
                  ),
                  child: Column(
                    children: [
                      _buildRowAction(
                        icon: Icons.cloud_upload,
                        iconColor: const Color(0xFF0D5C56),
                        title: 'Cadangkan Data',
                        trailing: isBackingUp
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : null,
                        onTap: isBackingUp || isRestoring || isResetting
                            ? null
                            : _handleCreateBackup,
                      ),
                      const Divider(
                        height: 1,
                        thickness: 1,
                        color: Color(0xFFF2F4F2),
                      ),
                      _buildRowAction(
                        icon: Icons.cloud_download,
                        iconColor: const Color(0xFF0D5C56),
                        title: 'Pulihkan Data',
                        trailing: isRestoring
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : null,
                        onTap: isBackingUp || isRestoring || isResetting
                            ? null
                            : _handlePickRestoreFile,
                      ),
                      _buildRowAction(
                        icon: Icons.history,
                        iconColor: const Color(0xFF0D5C56),
                        title: 'Cadangan Pemulihan',
                        subtitle: recoverySnapshots.when(
                          data: (files) => files.isEmpty
                              ? 'Belum ada cadangan sebelum restore'
                              : '${files.length} cadangan sebelum restore tersedia',
                          loading: () => 'Memeriksa cadangan lokal…',
                          error: (_, _) => 'Tidak dapat membaca cadangan lokal',
                        ),
                        onTap: isRestoring || isResetting || isBackingUp
                            ? null
                            : _showRecoverySnapshots,
                      ),
                      const Divider(
                        height: 1,
                        thickness: 1,
                        color: Color(0xFFF2F4F2),
                      ),
                      _buildRowAction(
                        icon: Icons.ios_share,
                        iconColor: const Color(0xFF0D5C56),
                        title: 'Ekspor Laporan Penjualan (CSV)',
                        trailing: isExporting
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : null,
                        onTap: isExporting ? null : _handleExportSalesReportCsv,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Container(
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFF3F1),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: const Color(0xFFF2B8B5).withValues(alpha: 0.7),
                    ),
                  ),
                  child: Column(
                    children: [
                      const Padding(
                        padding: EdgeInsets.fromLTRB(16, 14, 16, 0),
                        child: Row(
                          children: [
                            Icon(
                              Icons.warning_amber_rounded,
                              size: 16,
                              color: Color(0xFFBA1A1A),
                            ),
                            SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Tindakan destruktif. Cadangkan data terlebih dahulu jika masih dibutuhkan.',
                                style: TextStyle(
                                  fontFamily: 'Inter',
                                  fontSize: 12,
                                  height: 1.4,
                                  color: Color(0xFFBA1A1A),
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      _buildRowAction(
                        icon: Icons.delete_forever,
                        trailing: isResetting
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : null,
                        enabled: !isResetting && !isRestoring && !isBackingUp,
                        backgroundColor: const Color(0xFFFFF3F1),
                        iconColor: const Color(0xFFBA1A1A),
                        title: 'Reset Data Aplikasi',
                        titleColor: const Color(0xFFBA1A1A),
                        subtitle: 'Hapus seluruh data lokal dan kembalikan aplikasi ke kondisi awal.',
                        onTap: _showResetConfirmDialog,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),

                // About App Card
                _buildSectionHeader('TENTANG APLIKASI'),
                Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: const Color(0xFFBEC9C6).withValues(alpha: 0.3),
                    ),
                  ),
                  child: Column(
                    children: [
                      _buildRowAction(
                        icon: Icons.help,
                        title: 'Pusat Bantuan',
                        trailing: const Icon(
                          Icons.open_in_new,
                          size: 16,
                          color: Color(0xFF3F4947),
                        ),
                        onTap: () {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Membuka pusat bantuan...'),
                            ),
                          );
                        },
                      ),
                      const Divider(
                        height: 1,
                        thickness: 1,
                        color: Color(0xFFF2F4F2),
                      ),
                      _buildRowAction(
                        icon: Icons.info,
                        title: 'Tentang Pujangga-POS',
                        onTap: () {
                          showAboutDialog(
                            context: context,
                            applicationName: 'Pujangga-POS',
                            applicationVersion: AppConstants.appVersion,
                            applicationLegalese:
                                '© 2026 Advanced Agentic Coding Team.',
                          );
                        },
                      ),
                      const Divider(
                        height: 1,
                        thickness: 1,
                        color: Color(0xFFF2F4F2),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 14,
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Versi Aplikasi',
                              style: TextStyle(
                                fontFamily: 'Inter',
                                fontSize: 14,
                                color: Color(0xFF191C1C),
                              ),
                            ),
                            Text(
                              AppConstants.appVersion,
                              style: TextStyle(
                                fontFamily: 'Inter',
                                fontSize: 14,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF3F4947),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            );
          },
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
    );
    return PopScope(
      canPop: !replacing,
      child: AbsorbPointer(absorbing: replacing, child: scaffold),
    );
  }

  Widget _buildProfileDetailRow(IconData icon, String text) {
    return Row(
      children: [
        Icon(icon, size: 14, color: const Color(0xFF3F4947)),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontFamily: 'Inter',
              fontSize: 13,
              color: Color(0xFF3F4947),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 8),
      child: Text(
        title,
        style: const TextStyle(
          fontFamily: 'Inter',
          fontSize: 11,
          fontWeight: FontWeight.bold,
          color: Color(0xFF3F4947),
          letterSpacing: 0.8,
        ),
      ),
    );
  }

  Widget _buildRowAction({
    required IconData icon,
    required String title,
    String? subtitle,
    String? value,
    Color? iconColor,
    Color? titleColor,
    Color? backgroundColor,
    Widget? trailing,
    bool enabled = true,
    VoidCallback? onTap,
  }) {
    return InkWell(
      onTap: enabled ? onTap : null,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        decoration: BoxDecoration(
          color: backgroundColor,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            crossAxisAlignment: subtitle != null
                ? CrossAxisAlignment.start
                : CrossAxisAlignment.center,
            children: [
              Icon(icon, size: 20, color: iconColor ?? const Color(0xFF3F4947)),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 14,
                        color: titleColor ?? const Color(0xFF191C1C),
                      ),
                    ),
                    if (subtitle != null) ...[
                      const SizedBox(height: 4),
                      Text(
                        subtitle,
                        style: const TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 12,
                          height: 1.4,
                          color: Color(0xFF5B6663),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (value != null) ...[
                Text(
                  value,
                  style: const TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 13,
                    color: Color(0xFF3F4947),
                  ),
                ),
                const SizedBox(width: 4),
              ],
              trailing ??
                  const Icon(
                    Icons.chevron_right,
                    size: 18,
                    color: Color(0xFF3F4947),
                  ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSwitchRow({
    required IconData icon,
    required String title,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Row(
        children: [
          Icon(icon, size: 20, color: const Color(0xFF3F4947)),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              title,
              style: const TextStyle(
                fontFamily: 'Inter',
                fontSize: 14,
                color: Color(0xFF191C1C),
              ),
            ),
          ),
          Switch.adaptive(
            value: value,
            activeTrackColor: const Color(0xFF0D5C56),
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }

  Widget _buildErrorScreen(String errorMsg, VoidCallback onRetry) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.warning_amber_rounded,
              size: 48,
              color: Color(0xFFBA1A1A),
            ),
            const SizedBox(height: 16),
            const Text(
              'Gagal memuat pengaturan',
              style: TextStyle(
                fontFamily: 'Inter',
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Color(0xFF191C1C),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              errorMsg,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontFamily: 'Inter',
                color: Color(0xFF3F4947),
              ),
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: onRetry,
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF0D5C56),
              ),
              child: const Text('Muat Ulang'),
            ),
          ],
        ),
      ),
    );
  }
}
