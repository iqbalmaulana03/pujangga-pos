import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pujangga_pos/app/app.dart';
import 'package:pujangga_pos/core/services/app_startup_service.dart';
import 'package:pujangga_pos/features/laporan/domain/entities/dashboard_summary.dart';
import 'package:pujangga_pos/features/laporan/presentation/controllers/laporan_controller.dart';
import 'package:pujangga_pos/features/pengaturan/data/services/app_recovery_service.dart';
import 'package:pujangga_pos/features/pengaturan/data/services/app_backup_service.dart';
import 'package:pujangga_pos/features/pengaturan/presentation/controllers/app_recovery_provider.dart';
import 'package:pujangga_pos/features/pengaturan/domain/entities/app_backup_file.dart';
import 'package:pujangga_pos/features/pengaturan/domain/entities/app_settings.dart';
import 'package:pujangga_pos/features/pengaturan/presentation/controllers/pengaturan_backup_controller.dart';
import 'package:pujangga_pos/features/pengaturan/presentation/controllers/pengaturan_settings_controller.dart';
import 'package:pujangga_pos/features/setup_usaha/domain/entities/business_profile.dart';

void main() {
  testWidgets(
    'reset data aplikasi menampilkan peringatan dan kembali ke flow setup',
    (tester) async {
      var resetCalls = 0;
      final finishReset = Completer<void>();
      await _openSettings(
        tester,
        onReset: () {
          resetCalls++;
          return finishReset.future;
        },
      );
      await _openResetDialog(tester);

      expect(find.text('Reset Data Aplikasi?'), findsOneWidget);
      expect(
        find.textContaining('Pujangga-POS akan dihapus permanen'),
        findsOneWidget,
      );
      expect(
        find.textContaining(
          'Semua cadangan lokal aplikasi, termasuk cadangan pemulihan',
        ),
        findsOneWidget,
      );
      expect(
        find.textContaining(
          'File yang sudah diekspor ke penyimpanan di luar aplikasi tetap ada.',
        ),
        findsOneWidget,
      );
      expect(find.text('Cadangkan dan Ekspor Dulu'), findsOneWidget);
      await tester.tap(find.text('Batal'));
      await tester.pumpAndSettle();
      expect(find.text('Reset Data Aplikasi?'), findsNothing);

      await _openResetDialog(tester);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Reset Data Aplikasi?'), findsNothing);

      await _openResetDialog(tester);
      await tester.tapAt(const Offset(8, 8));
      await tester.pumpAndSettle();
      expect(find.text('Reset Data Aplikasi?'), findsNothing);
      expect(resetCalls, 0);

      await _openResetDialog(tester);
      await tester.tap(find.text('Reset Semua Data'));
      await tester.pump();
      expect(resetCalls, 1);
      expect(
        find.byWidgetPredicate(
          (widget) => widget is AbsorbPointer && widget.absorbing,
        ),
        findsWidgets,
      );
      expect(
        find.byWidgetPredicate(
          (widget) => widget is PopScope && !widget.canPop,
        ),
        findsWidgets,
      );
      finishReset.complete();
      await tester.pumpAndSettle();
      expect(resetCalls, 1);
      expect(
        find.textContaining('Semua data aplikasi berhasil dihapus'),
        findsOneWidget,
      );
    },
  );

  testWidgets('dialog reset mengikuti perubahan tema saat terbuka', (
    tester,
  ) async {
    final platform = tester.platformDispatcher;
    platform.platformBrightnessTestValue = Brightness.light;
    addTearDown(platform.clearPlatformBrightnessTestValue);
    var resetCalls = 0;
    await _openSettings(
      tester,
      onReset: () async {
        resetCalls++;
      },
    );
    await _openResetDialog(tester);
    final title = find.text('Reset Data Aplikasi?');
    final route = ModalRoute.of(tester.element(title));
    final backup = find.widgetWithText(TextButton, 'Cadangkan dan Ekspor Dulu');
    final cancel = find.widgetWithText(OutlinedButton, 'Batal');
    final reset = find.widgetWithText(FilledButton, 'Reset Semua Data');

    for (final brightness in [
      Brightness.light,
      Brightness.dark,
      Brightness.light,
    ]) {
      platform.platformBrightnessTestValue = brightness;
      await tester.pumpAndSettle();
      final dark = brightness == Brightness.dark;
      expect(ModalRoute.of(tester.element(title)), same(route));
      _expectDialogPalette(
        tester,
        surface: dark ? const Color(0xFF19232E) : Colors.white,
        scrim: dark ? const Color(0xBF0B0F14) : const Color(0x591B1C1A),
      );
      expect(
        tester.widget<Text>(title).style!.color,
        dark ? const Color(0xFFEDF3F9) : const Color(0xFF1B1C1A),
      );
      final warning = find.textContaining('Semua cadangan lokal aplikasi');
      expect(
        tester.widget<Text>(warning).style!.color,
        dark ? const Color(0xFFB4C2D1) : const Color(0xFF434654),
      );
      expect(
        Theme.of(tester.element(backup)).colorScheme.primary,
        dark ? const Color(0xFF9BB9FF) : const Color(0xFF2157D5),
      );
      expect(
        tester.widget<OutlinedButton>(cancel).style!.side!.resolve({})!.color,
        dark ? const Color(0xFF6B8095) : const Color(0xFFC3C6D6),
      );
      final resetStyle = tester.widget<FilledButton>(reset).style!;
      expect(
        resetStyle.backgroundColor!.resolve({}),
        dark ? const Color(0xFF452530) : const Color(0xFF871E2C),
      );
      expect(
        resetStyle.foregroundColor!.resolve({}),
        dark ? const Color(0xFFFFB4C0) : Colors.white,
      );
      expect(resetCalls, 0);
    }
  });

  testWidgets('aksi dialog tetap dapat dijangkau pada lebar 360 dp', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(360, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await _openSettings(tester, onReset: () async {});
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    await _openResetDialog(tester);
    final cancel = find.text('Batal');
    final reset = find.text('Reset Semua Data');
    final platform = tester.platformDispatcher;
    addTearDown(platform.clearPlatformBrightnessTestValue);
    for (final brightness in Brightness.values) {
      platform.platformBrightnessTestValue = brightness;
      await tester.pumpAndSettle();
      expect(cancel.hitTestable(), findsOneWidget);
      expect(reset.hitTestable(), findsOneWidget);
      expect(
        tester.getTopLeft(reset).dy,
        greaterThan(tester.getTopLeft(cancel).dy),
      );
      final backup = find.text('Cadangkan dan Ekspor Dulu');
      await tester.ensureVisible(backup);
      await tester.pumpAndSettle();
      expect(backup.hitTestable(), findsOneWidget);
    }
  });

  testWidgets('ekspor cadangan memerlukan konfirmasi terpisah sebelum reset', (
    tester,
  ) async {
    const shareChannel = MethodChannel('dev.fluttercommunity.plus/share');
    final messenger = tester.binding.defaultBinaryMessenger;
    addTearDown(() => messenger.setMockMethodCallHandler(shareChannel, null));
    var resetCalls = 0;
    var shareCalls = 0;
    var backupFails = true;
    var shareFails = true;
    messenger.setMockMethodCallHandler(shareChannel, (call) async {
      expect(call.method, 'share');
      expect(call.arguments['paths'], ['cadangan-uji.json']);
      shareCalls++;
      if (shareFails) throw PlatformException(code: 'share_failed');
      return 'test-save-target';
    });

    await _openSettings(
      tester,
      beforeBackup: () {
        if (backupFails) throw StateError('backup_failed');
      },
      onReset: () async {
        resetCalls++;
      },
    );

    Future<void> exportBackup() async {
      await _openResetDialog(tester);
      await tester.tap(find.text('Cadangkan dan Ekspor Dulu'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Tanpa kata sandi'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Buat Cadangan'));
      await tester.pumpAndSettle();
    }

    await exportBackup();
    expect(shareCalls, 0);
    expect(find.text('Cadangan sudah disimpan?'), findsNothing);
    expect(resetCalls, 0);

    backupFails = false;
    await exportBackup();
    expect(shareCalls, 1);
    expect(find.text('Cadangan sudah disimpan?'), findsNothing);
    expect(resetCalls, 0);

    shareFails = false;
    await exportBackup();
    expect(shareCalls, 2);
    final title = find.text('Cadangan sudah disimpan?');
    final route = ModalRoute.of(tester.element(title));
    final platform = tester.platformDispatcher;
    addTearDown(platform.clearPlatformBrightnessTestValue);
    for (final brightness in [
      Brightness.light,
      Brightness.dark,
      Brightness.light,
    ]) {
      platform.platformBrightnessTestValue = brightness;
      await tester.pumpAndSettle();
      final dark = brightness == Brightness.dark;
      expect(ModalRoute.of(tester.element(title)), same(route));
      final theme = Theme.of(tester.element(title));
      _expectDialogPalette(
        tester,
        surface:
            theme.dialogTheme.backgroundColor ??
            theme.colorScheme.surfaceContainerHigh,
        scrim: dark ? const Color(0xBF0B0F14) : Colors.black54,
      );
      expect(theme.brightness, brightness);
      expect(
        find.textContaining('file telah disimpan di luar'),
        findsOneWidget,
      );
      expect(resetCalls, 0);
    }
    await tester.tap(find.text('Batal'));
    await tester.pumpAndSettle();
    expect(resetCalls, 0);

    await exportBackup();
    expect(shareCalls, 3);
    expect(resetCalls, 0);
    await tester.tap(find.text('Sudah, Reset Semua Data'));
    await tester.pumpAndSettle();
    expect(resetCalls, 1);
  });
}

void _expectDialogPalette(
  WidgetTester tester, {
  required Color surface,
  required Color scrim,
}) {
  final dialog = find.descendant(
    of: find.byType(AlertDialog),
    matching: find.byType(Material),
  );
  expect(tester.widget<Material>(dialog.first).color, surface);
  final barrier = find.byType(AnimatedModalBarrier);
  expect(tester.widget<AnimatedModalBarrier>(barrier).color.value, scrim);
}

Future<void> _openSettings(
  WidgetTester tester, {
  required Future<void> Function() onReset,
  VoidCallback? beforeBackup,
}) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        appDatabaseProvider.overrideWith(
          (ref) => throw StateError('No database in reset widget test'),
        ),
        appRecoveryServiceProvider.overrideWith(
          (ref) => _FakeRecoveryService(onReset),
        ),
        appBackupServiceProvider.overrideWith(
          (ref) => _FakeBackupService(beforeBackup),
        ),
        appStartupProvider.overrideWith((ref) async {
          return const AppStartupState(hasBusinessProfile: true);
        }),
        businessProfileProvider.overrideWith((ref) async {
          return const BusinessProfile(
            businessName: 'Kedai Pujangga',
            businessType: 'Kedai Kopi',
          );
        }),
        dashboardSummaryProvider.overrideWith((ref) async {
          return const DashboardSummary(
            revenueToday: 100000,
            transactionCountToday: 4,
            topItemName: 'Es Kopi Susu',
            topItemQuantity: 2,
            topPaymentMethod: 'Tunai',
            marginToday: 0,
            marginTodayIsComplete: true,
          );
        }),
        appSettingsProvider.overrideWith((ref) async {
          return const AppSettings(
            currencyCode: 'IDR',
            currencySymbol: 'Rp',
            defaultTaxPercent: 0,
            stockAllowNegative: false,
          );
        }),
      ],
      child: const PujanggaPosApp(),
    ),
  );

  await tester.pumpAndSettle();
  await tester.tap(find.byTooltip('Pengaturan'));
  await tester.pumpAndSettle();

  final scrollable = find.byType(Scrollable).first;
  await tester.dragUntilVisible(
    find.text('Reset Data Aplikasi'),
    scrollable,
    const Offset(0, -400),
  );

  expect(find.text('Reset Data Aplikasi'), findsOneWidget);
  await tester.ensureVisible(find.text('Reset Data Aplikasi'));
  await tester.pumpAndSettle();
  expect(
    find.text(
      'Hapus semua data Pujangga-POS dari perangkat ini secara permanen.',
    ),
    findsOneWidget,
  );
}

Future<void> _openResetDialog(WidgetTester tester) async {
  await tester.tap(find.text('Reset Data Aplikasi'));
  await tester.pumpAndSettle();
}

class _FakeRecoveryService extends Fake implements AppRecoveryService {
  _FakeRecoveryService(this.onReset);

  final Future<void> Function() onReset;

  @override
  Future<void> resetAndDeleteLocalBackups() => onReset();
}

class _FakeBackupService extends Fake implements AppBackupService {
  _FakeBackupService(this.beforeBackup);

  final VoidCallback? beforeBackup;

  @override
  Future<AppBackupFile> createBackup({required String? password}) async {
    beforeBackup?.call();
    return AppBackupFile(
      filePath: 'cadangan-uji.json',
      fileName: 'cadangan-uji.json',
      generatedAt: DateTime(2026),
      recordCounts: const {},
    );
  }
}
