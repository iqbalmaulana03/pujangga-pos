import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pujangga_pos/core/constants/app_constants.dart';
import 'package:pujangga_pos/core/services/app_startup_service.dart';
import 'package:pujangga_pos/features/pengaturan/data/services/app_recovery_service.dart';
import 'package:pujangga_pos/features/pengaturan/data/services/backup_file_picker_service.dart';
import 'package:pujangga_pos/features/pengaturan/domain/entities/app_settings.dart';
import 'package:pujangga_pos/features/pengaturan/domain/repositories/settings_repository.dart';
import 'package:pujangga_pos/features/pengaturan/presentation/controllers/app_recovery_provider.dart';
import 'package:pujangga_pos/features/pengaturan/presentation/controllers/pengaturan_restore_controller.dart';
import 'package:pujangga_pos/features/pengaturan/presentation/controllers/pengaturan_settings_controller.dart';
import 'package:pujangga_pos/features/pengaturan/presentation/pages/pengaturan_page.dart';
import 'package:pujangga_pos/features/setup_usaha/domain/entities/business_profile.dart';

void main() {
  for (final size in [const Size(360, 640), const Size(390, 844)]) {
    testWidgets(
      'Pengaturan dapat digulir pada ${size.width} × ${size.height} dp',
      (tester) async {
        await _openSettings(tester, size: size);

        expect(find.text('Kedai Pujangga'), findsOneWidget);
        expect(find.text('Pengaturan'), findsOneWidget);
        final back = find.byType(BackButton);
        final backPosition = tester.getTopLeft(back);
        final scrollable = find.byType(Scrollable);
        expect(
          tester.widget<Scrollable>(scrollable).axisDirection,
          AxisDirection.down,
        );
        expect(find.byType(BottomNavigationBar), findsNothing);
        expect(find.byType(NavigationBar), findsNothing);

        await _showRow(tester, find.text('Ekspor Laporan Penjualan (CSV)'));
        expect(
          find.text('Ekspor Laporan Penjualan (CSV)').hitTestable(),
          findsOneWidget,
        );
        await _showRow(tester, find.text('Versi Aplikasi'));

        expect(
          find.text(AppConstants.appVersion).hitTestable(),
          findsOneWidget,
        );
        expect(find.text('Pengaturan').hitTestable(), findsOneWidget);
        expect(tester.getTopLeft(back), backPosition);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('Pulihkan Data mempertahankan kedua sumber cadangan', (
    tester,
  ) async {
    final picker = _CanceledPicker();
    final recovery = _Recovery();
    await _openSettings(tester, picker: picker, recovery: recovery);
    expect(find.text('Cadangan Pemulihan'), findsNothing);

    final restore = find.text('Pulihkan Data');
    await _showRow(tester, restore);
    await tester.tap(restore);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pilih File Cadangan'));
    await tester.pumpAndSettle();
    expect(picker.calls, 1);
    expect(recovery.calls, 0);

    await tester.tap(restore);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cadangan Pemulihan'));
    await tester.pumpAndSettle();
    expect(find.text('Belum ada cadangan sebelum restore.'), findsOneWidget);
    expect(picker.calls, 1);
    expect(recovery.calls, 1);
  });

  testWidgets('Pajak Default menampilkan dan menyimpan persentase pecahan', (
    tester,
  ) async {
    final repository = _SettingsRepository();
    await _openSettings(tester, repository: repository);
    final tax = find.text('Pajak Default');
    await _showRow(tester, tax);
    expect(find.text('7.5%'), findsOneWidget);

    await tester.tap(tax);
    await tester.pumpAndSettle();
    expect(find.text('7.5'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField), '11,25');
    await tester.tap(find.text('Simpan'));
    await tester.pumpAndSettle();
    expect(repository.value.defaultTaxPercent, 11.25);
    expect(repository.value.autoPrintReceipt, isTrue);
    expect(find.text('11.25%'), findsOneWidget);

    await tester.tap(tax);
    await tester.pumpAndSettle();
    expect(find.text('11.25'), findsOneWidget);
  });

  testWidgets(
    'Pajak Default menolak input tidak valid dan Batal tidak menulis',
    (tester) async {
      final repository = _SettingsRepository();
      await _openSettings(tester, repository: repository);
      final tax = find.text('Pajak Default');
      await _showRow(tester, tax);
      await tester.tap(tax);
      await tester.pumpAndSettle();

      final field = find.byType(TextFormField);
      final input = tester.widget<TextField>(find.byType(TextField));
      final save = find.widgetWithText(FilledButton, 'Simpan');
      expect(
        input.keyboardType,
        const TextInputType.numberWithOptions(decimal: true),
      );
      expect(find.text('%'), findsOneWidget);
      expect(find.text('Masukkan angka 0–100.'), findsOneWidget);

      for (final invalid in ['', '-1', '100,01', 'abc', 'NaN', 'Infinity']) {
        await tester.enterText(field, invalid);
        await tester.pumpAndSettle();
        expect(find.text('Masukkan angka valid 0–100.'), findsOneWidget);
        expect(tester.widget<FilledButton>(save).onPressed, isNull);
      }

      await tester.enterText(field, '11.25');
      await tester.pumpAndSettle();
      expect(find.text('Masukkan angka valid 0–100.'), findsNothing);
      expect(tester.widget<FilledButton>(save).onPressed, isNotNull);
      await tester.tap(find.text('Batal'));
      await tester.pumpAndSettle();
      expect(repository.writes, 0);
      expect(find.text('7.5%'), findsOneWidget);
    },
  );

  for (final (size, rate) in [
    (const Size(360, 640), 0),
    (const Size(390, 844), 100),
  ]) {
    testWidgets('Pajak Default menyimpan $rate% dengan keyboard pada $size', (
      tester,
    ) async {
      final repository = _SettingsRepository();
      await _openSettings(tester, size: size, repository: repository);
      addTearDown(tester.view.resetViewInsets);
      final tax = find.text('Pajak Default');
      await _showRow(tester, tax);
      await tester.tap(tax);
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextFormField), '$rate');
      final keyboardHeight = 300 * tester.view.devicePixelRatio;
      tester.view.viewInsets = FakeViewPadding(bottom: keyboardHeight);
      await tester.pumpAndSettle();
      final save = find.widgetWithText(FilledButton, 'Simpan');
      await tester.ensureVisible(save);
      await tester.pumpAndSettle();

      expect(
        find.widgetWithText(TextButton, 'Batal').hitTestable(),
        findsOneWidget,
      );
      expect(save.hitTestable(), findsOneWidget);
      expect(
        tester.getBottomRight(save).dy,
        lessThanOrEqualTo(size.height - 300),
      );
      expect(tester.takeException(), isNull);
      await tester.tap(save);
      tester.view.resetViewInsets();
      await tester.pumpAndSettle();
      expect(repository.writes, 1);
      expect(repository.value.defaultTaxPercent, rate);
      expect(find.text('$rate%'), findsOneWidget);
    });
  }
}

Future<void> _showRow(WidgetTester tester, Finder row) async {
  await tester.scrollUntilVisible(row, 200);
  await tester.pumpAndSettle();
  await Scrollable.ensureVisible(tester.element(row), alignment: .5);
  await tester.pumpAndSettle();
}

Future<void> _openSettings(
  WidgetTester tester, {
  Size size = const Size(390, 844),
  _CanceledPicker? picker,
  _Recovery? recovery,
  _SettingsRepository? repository,
}) async {
  await tester.binding.setSurfaceSize(size);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        appDatabaseProvider.overrideWith(
          (ref) => throw StateError('No database in settings widget tests'),
        ),
        businessProfileProvider.overrideWith(
          (ref) async => const BusinessProfile(
            businessName: 'Kedai Pujangga',
            businessType: 'Kedai Kopi',
          ),
        ),
        settingsRepositoryProvider.overrideWithValue(
          repository ?? _SettingsRepository(),
        ),
        backupFilePickerServiceProvider.overrideWithValue(
          picker ?? _CanceledPicker(),
        ),
        appRecoveryServiceProvider.overrideWithValue(recovery ?? _Recovery()),
      ],
      child: const MaterialApp(home: PengaturanPage()),
    ),
  );
  await tester.pumpAndSettle();
}

class _SettingsRepository implements SettingsRepository {
  int writes = 0;

  AppSettings value = const AppSettings(
    currencyCode: 'IDR',
    currencySymbol: 'Rp',
    defaultTaxPercent: 7.5,
    stockAllowNegative: false,
  );

  @override
  Future<AppSettings> getSettings() async => value;

  @override
  Future<void> saveSettings(AppSettings settings) async {
    writes++;
    value = settings;
  }
}

class _CanceledPicker extends BackupFilePickerService {
  int calls = 0;

  @override
  Future<String?> pickBackupFile() async {
    calls++;
    return null;
  }
}

class _Recovery extends Fake implements AppRecoveryService {
  int calls = 0;

  @override
  Future<List<File>> snapshots() async {
    calls++;
    return [];
  }
}
