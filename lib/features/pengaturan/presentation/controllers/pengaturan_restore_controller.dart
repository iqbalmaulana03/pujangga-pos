import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as path;

import '../../../../core/errors/app_exception.dart';
import '../../../../core/services/app_startup_service.dart';
import '../../../../core/services/business_logo_service.dart';
import '../../../../core/services/dataset_generation.dart';
import '../../data/services/app_restore_service.dart';
import '../../data/services/backup_file_picker_service.dart';
import '../../domain/entities/app_backup_restore_candidate.dart';
import 'app_recovery_provider.dart';
import 'pengaturan_backup_controller.dart';
import 'pengaturan_reset_controller.dart';

typedef OpenEncryptedBackup = Future<AppBackupRestoreCandidate?> Function(
  String fileName,
  Future<AppBackupRestoreCandidate> Function(String password) inspect,
);

final backupFilePickerServiceProvider = Provider<BackupFilePickerService>((
  ref,
) {
  return const BackupFilePickerService();
});

final appRestoreServiceProvider = Provider<AppRestoreService>((ref) {
  return AppRestoreService(
    database: ref.watch(appDatabaseProvider),
    logger: ref.watch(appLoggerProvider),
    logoService: ref.watch(businessLogoServiceProvider),
  );
});

final pengaturanRestoreControllerProvider =
    AsyncNotifierProvider<
      PengaturanRestoreController,
      AppBackupRestoreCandidate?
    >(PengaturanRestoreController.new);

class PengaturanRestoreController
    extends AsyncNotifier<AppBackupRestoreCandidate?> {
  @override
  Future<AppBackupRestoreCandidate?> build() async => null;

  Future<AppBackupRestoreCandidate?> pickBackupFile({
    required OpenEncryptedBackup openEncryptedBackup,
  }) => _inspectSelection(
    ref.read(backupFilePickerServiceProvider).pickBackupFile,
    openEncryptedBackup,
  );

  Future<AppBackupRestoreCandidate?> inspectRecoverySnapshot(
    String filePath, {
    required OpenEncryptedBackup openEncryptedBackup,
  }) => _inspectSelection(() async => filePath, openEncryptedBackup);

  Future<AppBackupRestoreCandidate?> _inspectSelection(
    Future<String?> Function() selectPath,
    OpenEncryptedBackup openEncryptedBackup,
  ) async {
    state = const AsyncLoading();

    try {
      final filePath = await selectPath();
      if (filePath == null) {
        state = const AsyncData(null);
        return null;
      }

      final service = ref.read(appRestoreServiceProvider);
      AppBackupRestoreCandidate? candidate;
      try {
        candidate = await service.inspectBackupFile(filePath);
      } on AppException catch (error) {
        if (error.code != 'backup_password_required') rethrow;
        candidate = await openEncryptedBackup(
          path.basename(filePath),
          (password) => service.inspectBackupFile(filePath, password: password),
        );
      }
      state = AsyncData(candidate);
      return candidate;
    } catch (error, stackTrace) {
      state = AsyncError(error, stackTrace);
      rethrow;
    }
  }

  Future<void> restoreBackup(
    AppBackupRestoreCandidate candidate, {
    required String recoveryPassword,
  }) async {
    state = const AsyncLoading();

    try {
      await ref
          .read(appRecoveryServiceProvider)
          .restoreWithSnapshot(candidate, password: recoveryPassword);

      ref.read(datasetGenerationProvider.notifier).advance();
      ref.invalidate(pengaturanBackupControllerProvider);
      ref.invalidate(pengaturanResetControllerProvider);

      state = AsyncData(candidate);
    } catch (error, stackTrace) {
      state = AsyncError(error, stackTrace);
      rethrow;
    } finally {
      ref.invalidate(recoverySnapshotsProvider);
    }
  }
}
