import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path/path.dart' as path;
import 'package:pujangga_pos/app/router/app_router.dart';
import 'package:pujangga_pos/app/theme/app_semantic_colors.dart';
import 'package:pujangga_pos/app/theme/app_theme.dart';
import 'package:pujangga_pos/core/constants/app_constants.dart';
import 'package:pujangga_pos/core/errors/app_exception.dart';
import 'package:pujangga_pos/core/services/app_startup_service.dart';
import 'package:pujangga_pos/core/utils/app_date_formatting.dart';
import 'package:pujangga_pos/features/pengaturan/data/services/app_recovery_service.dart';
import 'package:pujangga_pos/features/pengaturan/data/services/app_restore_service.dart';
import 'package:pujangga_pos/features/pengaturan/data/services/backup_file_picker_service.dart';
import 'package:pujangga_pos/features/pengaturan/domain/entities/app_backup_restore_candidate.dart';
import 'package:pujangga_pos/features/pengaturan/domain/entities/app_settings.dart';
import 'package:pujangga_pos/features/pengaturan/domain/entities/sales_report_export_file.dart';
import 'package:pujangga_pos/features/pengaturan/domain/repositories/settings_repository.dart';
import 'package:pujangga_pos/features/pengaturan/presentation/controllers/app_recovery_provider.dart';
import 'package:pujangga_pos/features/pengaturan/presentation/controllers/app_version_provider.dart';
import 'package:pujangga_pos/features/pengaturan/presentation/controllers/pengaturan_restore_controller.dart';
import 'package:pujangga_pos/features/pengaturan/presentation/controllers/pengaturan_sales_report_export_controller.dart';
import 'package:pujangga_pos/features/pengaturan/presentation/controllers/pengaturan_settings_controller.dart';
import 'package:pujangga_pos/features/pengaturan/presentation/pages/pengaturan_page.dart';
import 'package:pujangga_pos/features/setup_usaha/domain/entities/business_profile.dart';
import 'package:pujangga_pos/features/setup_usaha/domain/repositories/business_profile_repository.dart';

const _testVersion = '8.2.1';
const _testBuildNumber = '17';

void main() {
  setUpAll(initializeAppDateFormatting);

  testWidgets('Pengaturan mengikuti tema sistem tanpa menggeser daftar', (
    tester,
  ) async {
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    await _openSettings(
      tester,
      size: const Size(360, 640),
      withSystemTheme: true,
    );

    final scrollable = tester.state<ScrollableState>(find.byType(Scrollable));
    final position = scrollable.position;
    await tester.scrollUntilVisible(find.text('Versi Aplikasi'), 250);
    await tester.pumpAndSettle();

    final background = find.byType(Scaffold);
    final resetTitle = find.text('Reset Data Aplikasi');
    final dark = AppTheme.dark();
    expect(
      tester.widget<Scaffold>(background).backgroundColor,
      const Color(0xFFFAF9F5),
    );
    expect(resetTitle, findsOneWidget);

    final offset = position.pixels;
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    await tester.pumpAndSettle();

    expect(
      tester.widget<Scaffold>(background).backgroundColor,
      dark.scaffoldBackgroundColor,
    );
    expect(
      tester.state<ScrollableState>(find.byType(Scrollable)),
      same(scrollable),
    );
    expect(position.pixels, offset);
    expect(
      tester.widget<Text>(resetTitle).style?.color,
      AppSemanticColors.dark.danger.foreground,
    );
    expect(
      find.ancestor(
        of: resetTitle,
        matching: find.byWidgetPredicate(
          (widget) =>
              widget is Material &&
              widget.color == AppSemanticColors.dark.danger.background,
        ),
      ),
      findsOneWidget,
    );
    expect(
      tester.widget<Text>(find.text('Versi Aplikasi')).style?.color,
      dark.colorScheme.onSurface,
    );

    tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
    await tester.pumpAndSettle();

    expect(
      tester.widget<Scaffold>(background).backgroundColor,
      const Color(0xFFFAF9F5),
    );
    expect(position.pixels, offset);
    expect(tester.takeException(), isNull);
  });

  for (final succeeds in [true, false]) {
    testWidgets('Sakelar mempertahankan status saat tema berubah dan simpan '
        '${succeeds ? 'berhasil' : 'gagal'}', (tester) async {
      tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      final pending = Completer<void>();
      final repository = _SettingsRepository()..pending = pending;
      await _openSettings(
        tester,
        repository: repository,
        withSystemTheme: true,
      );

      final printSwitch = find.byType(Switch).first;
      final stockSwitch = find.byType(Switch).last;
      await tester.ensureVisible(stockSwitch);
      await tester.pumpAndSettle();
      expect(tester.widget<Switch>(printSwitch).value, isTrue);
      expect(tester.widget<Switch>(stockSwitch).value, isFalse);

      await tester.tap(succeeds ? stockSwitch : printSwitch);
      await tester.pump();
      expect(repository.writes, 1);
      expect(tester.widget<Switch>(printSwitch).onChanged, isNull);
      expect(tester.widget<Switch>(stockSwitch).onChanged, isNull);

      tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
      await tester.pump(const Duration(milliseconds: 250));
      await tester.pump(const Duration(milliseconds: 250));
      expect(tester.widget<Switch>(printSwitch).onChanged, isNull);
      expect(tester.widget<Switch>(stockSwitch).onChanged, isNull);
      expect(
        find.byWidgetPredicate(
          (widget) =>
              widget is CircularProgressIndicator &&
              widget.semanticsLabel == 'Menyimpan preferensi',
        ),
        findsOneWidget,
      );

      if (succeeds) {
        pending.complete();
      } else {
        pending.completeError(StateError('Simpan gagal'));
      }
      await tester.pumpAndSettle();

      final scheme = AppTheme.dark().colorScheme;
      final print = tester.widget<Switch>(printSwitch);
      final stock = tester.widget<Switch>(stockSwitch);
      expect(print.onChanged, isNotNull);
      expect(stock.onChanged, isNotNull);
      expect(print.value, isTrue);
      expect(repository.value.autoPrintReceipt, isTrue);
      expect(stock.value, succeeds);
      expect(repository.value.stockAllowNegative, succeeds);
      expect(print.activeTrackColor, scheme.primary);
      expect(stock.inactiveTrackColor, scheme.surfaceContainerHighest);
      expect(
        find.text(
          succeeds
              ? 'Preferensi operasional berhasil diperbarui.'
              : 'Preferensi belum tersimpan. Coba lagi.',
        ),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });
  }

  group('Pusat Bantuan', () {
    const channel = MethodChannel('pujangga_pos/support_email');
    const supportEmail = 'maulanamasiqbal@gmail.com';

    testWidgets('membuka satu draf saat Pusat Bantuan diketuk berulang', (
      tester,
    ) async {
      final launch = Completer<bool>();
      final requests = <MethodCall>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
        call,
      ) {
        requests.add(call);
        return launch.future;
      });

      await _openSettings(tester);
      final help = find.text('Pusat Bantuan');
      await _showRow(tester, help);
      await tester.tap(help);
      await tester.tap(help);
      await tester.pump();
      launch.complete(true);
      await tester.pumpAndSettle();

      expect(requests, hasLength(1));
      expect(requests.single.method, 'composeEmail');
      expect(requests.single.arguments, supportEmail);
      expect(find.byType(AlertDialog), findsNothing);
    });

    testWidgets('dialog salin alamat mengikuti perubahan tema sistem', (
      tester,
    ) async {
      tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(channel, (_) async => false);
      final copies = <Object?>[];
      messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') copies.add(call.arguments);
        return null;
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
      );

      await _openSettings(
        tester,
        size: const Size(360, 640),
        withSystemTheme: true,
      );
      final help = find.text('Pusat Bantuan');
      await _showRow(tester, help);
      await tester.tap(help);
      await tester.pumpAndSettle();

      final dialog = find.byType(AlertDialog);
      final title = find.descendant(
        of: dialog,
        matching: find.text('Pusat Bantuan'),
      );
      final address = find.widgetWithText(SelectableText, supportEmail);
      final copy = find.widgetWithText(FilledButton, 'Salin alamat email');
      final element = tester.element(dialog);
      final dark = AppTheme.dark().colorScheme;

      for (final brightness in [
        Brightness.light,
        Brightness.dark,
        Brightness.light,
      ]) {
        tester.platformDispatcher.platformBrightnessTestValue = brightness;
        await tester.pumpAndSettle();

        final isDark = brightness == Brightness.dark;
        final accent = isDark ? dark.primary : const Color(0xFF2157D5);
        expect(tester.element(dialog), same(element));
        expect(
          tester.widget<AlertDialog>(dialog).backgroundColor,
          isDark ? dark.surface : Colors.white,
        );
        expect(
          tester.widget<Text>(title).style?.color,
          isDark ? dark.onSurface : const Color(0xFF1B1C1A),
        );
        expect(tester.widget<SelectableText>(address).style?.color, accent);
        final buttonStyle = tester.widget<FilledButton>(copy).style;
        expect(buttonStyle?.backgroundColor?.resolve({}), accent);
        expect(
          buttonStyle?.foregroundColor?.resolve({}),
          isDark ? dark.onPrimary : Colors.white,
        );
      }

      tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
      await tester.pumpAndSettle();
      await tester.tap(find.text('Salin alamat email'));
      await tester.pumpAndSettle();
      expect(copies, [
        {'text': supportEmail},
      ]);
      expect(find.text('Alamat email disalin.'), findsOneWidget);
      expect(
        SnackBarTheme.of(tester.element(find.byType(SnackBar))).backgroundColor,
        dark.surfaceContainerHighest,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('dialog bantuan dapat ditutup saat peluncuran gagal', (
      tester,
    ) async {
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(
        channel,
        (_) async => throw PlatformException(code: 'launch_failed'),
      );
      var copies = 0;
      messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') copies++;
        return null;
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
      );

      await _openSettings(tester);
      final help = find.text('Pusat Bantuan');
      await _showRow(tester, help);
      await tester.tap(help);
      await tester.pumpAndSettle();
      expect(find.widgetWithText(SelectableText, supportEmail), findsOneWidget);

      await tester.tap(find.text('Tutup'));
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);
      expect(copies, 0);
    });

    testWidgets('menampilkan pesan saat alamat gagal disalin', (tester) async {
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(channel, (_) async => false);
      messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') {
          throw PlatformException(code: 'clipboard_failed');
        }
        return null;
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
      );

      await _openSettings(tester);
      final help = find.text('Pusat Bantuan');
      await _showRow(tester, help);
      await tester.tap(help);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Salin alamat email'));
      await tester.pumpAndSettle();

      expect(find.byType(AlertDialog), findsNothing);
      expect(
        find.text('Alamat email gagal disalin. Coba lagi.'),
        findsOneWidget,
      );
    });
  });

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
          find.text('v$_testVersion+$_testBuildNumber').hitTestable(),
          findsOneWidget,
        );
        expect(find.text('Pengaturan').hitTestable(), findsOneWidget);
        expect(tester.getTopLeft(back), backPosition);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('Ekspor CSV dan pesan mengikuti perubahan tema sistem', (
    tester,
  ) async {
    final pendingExport = Completer<SalesReportExportFile>();
    final pendingShare = Completer<String>();
    final export = _CsvExport(() => pendingExport.future);
    final calls = <MethodCall>[];
    _mockCsvShare((call) {
      calls.add(call);
      return pendingShare.future;
    });
    _startRestoreThemeTest(tester);
    await _openSettings(
      tester,
      size: const Size(360, 640),
      withSystemTheme: true,
      csvExport: export,
    );
    final row = find.text('Ekspor Laporan Penjualan (CSV)');
    await _showRow(tester, row);
    final scrollPosition = tester
        .state<ScrollableState>(find.byType(Scrollable))
        .position
        .pixels;
    await tester.tap(row);
    await tester.tap(row);
    await tester.pump();
    expect(export.calls, 1);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(
      tester.widget<Text>(row).style!.color,
      AppTheme.darkScheme.onSurface,
    );
    expect(
      tester.state<ScrollableState>(find.byType(Scrollable)).position.pixels,
      scrollPosition,
    );

    pendingExport.complete(_csvFile);
    await tester.pump();
    expect(calls.single.method, 'share');
    expect(calls.single.arguments['paths'], [_csvFile.filePath]);
    expect(calls.single.arguments['mimeTypes'], ['text/csv']);
    await tester.tap(row);
    expect(export.calls, 1);
    expect(calls, hasLength(1));

    pendingShare.complete('target');
    await tester.pumpAndSettle();
    final message = find.text(
      'CSV tersimpan: sales_report_test.csv (2 transaksi).',
    );
    final darkTheme = AppTheme.dark();
    expect(
      DefaultTextStyle.of(tester.element(message)).style.color,
      darkTheme.snackBarTheme.contentTextStyle!.color,
    );
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
    await tester.pumpAndSettle();
    expect(message, findsOneWidget);
    expect(
      Theme.of(tester.element(find.byType(SnackBar))).brightness,
      Brightness.light,
    );
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });

  for (final throwsOnShare in [false, true]) {
    testWidgets('CSV tersimpan dan dapat dibagikan ulang saat '
        '${throwsOnShare ? 'berbagi gagal' : 'berbagi tidak tersedia'}', (
      tester,
    ) async {
      final export = _CsvExport(() async => _csvFile);
      final paths = <Object?>[];
      _mockCsvShare((call) async {
        paths.add(call.arguments['paths']);
        if (paths.length > 1) return '';
        if (throwsOnShare) throw PlatformException(code: 'share_failed');
        return null;
      });
      _startRestoreThemeTest(tester);
      tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
      await _openSettings(
        tester,
        size: const Size(360, 640),
        withSystemTheme: true,
        csvExport: export,
      );
      final row = find.text('Ekspor Laporan Penjualan (CSV)');
      await _showRow(tester, row);
      await tester.tap(row);
      await tester.pumpAndSettle();
      expect(
        find.text('File CSV tersimpan. Menu bagikan tidak dapat dibuka.'),
        findsOneWidget,
      );
      await tester.tap(find.text('Coba lagi'));
      await tester.pumpAndSettle();
      expect(paths, [
        [_csvFile.filePath],
        [_csvFile.filePath],
      ]);
      expect(export.calls, 1);
      expect(find.text('File CSV tersimpan.'), findsOneWidget);
      expect(find.text('Coba lagi'), findsNothing);
    });
  }

  testWidgets('Gagal mengekspor CSV tidak membuka menu bagikan', (
    tester,
  ) async {
    final export = _CsvExport(() async => throw StateError('test error'));
    final calls = <MethodCall>[];
    _mockCsvShare((call) async {
      calls.add(call);
      return '';
    });
    await _openSettings(tester, withSystemTheme: true, csvExport: export);
    final row = find.text('Ekspor Laporan Penjualan (CSV)');
    await _showRow(tester, row);
    await tester.tap(row);
    await tester.pumpAndSettle();
    expect(calls, isEmpty);
    expect(export.calls, 1);
    expect(find.textContaining('test error'), findsNothing);
    expect(
      find.text('Gagal mengekspor laporan penjualan. Silakan coba lagi.'),
      findsOneWidget,
    );
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });

  testWidgets('Dialog Tentang terbaca pada 360 dp dan mengikuti tema sistem', (
    tester,
  ) async {
    final platform = tester.platformDispatcher;
    platform.platformBrightnessTestValue = Brightness.light;
    addTearDown(platform.clearPlatformBrightnessTestValue);
    await _openSettings(
      tester,
      size: const Size(360, 640),
      withSystemTheme: true,
    );
    final row = find.text('Tentang Pujangga-POS');
    await _showRow(tester, row);
    final rowPosition = tester.getTopLeft(row);

    final dialog = find.byType(Dialog);
    const version = 'v$_testVersion+$_testBuildNumber';
    final close = find.widgetWithText(TextButton, 'Tutup');
    Finder dialogText(String label) =>
        find.descendant(of: dialog, matching: find.text(label));

    void expectDialog(Brightness brightness) {
      final dark = brightness == Brightness.dark;
      final surface = tester.widget<Dialog>(dialog);
      expect(
        surface.backgroundColor,
        dark ? const Color(0xFF19232E) : Colors.white,
      );
      expect(
        (surface.shape! as RoundedRectangleBorder).side.color,
        dark ? const Color(0xFF354454) : const Color(0xFFC3C6D6),
      );
      final scrim = dark
          ? const Color(0xFF05080C).withValues(alpha: 0.7)
          : const Color(0x59051E2C);
      expect(
        find.byWidgetPredicate(
          (widget) => widget is ColoredBox && widget.color == scrim,
        ),
        findsOneWidget,
      );
      for (final label in [
        'Tentang Pujangga-POS',
        'Pujangga-POS',
        version,
        '© 2026 Advanced Agentic Coding Team.',
        'Tutup',
      ]) {
        expect(dialogText(label).hitTestable(), findsOneWidget);
      }
      expect(
        tester.widget<Text>(dialogText('Pujangga-POS')).style?.color,
        dark ? const Color(0xFFEDF3F9) : const Color(0xFF051E2C),
      );
      expect(
        DefaultTextStyle.of(tester.element(dialogText(version))).style.color,
        dark ? const Color(0xFFB4C2D1) : const Color(0xFF516778),
      );
      expect(
        tester.widget<TextButton>(close).style?.foregroundColor?.resolve({}),
        dark ? const Color(0xFF9BB9FF) : const Color(0xFF2157D5),
      );
      final dialogSurface = find.descendant(
        of: dialog,
        matching: find.byWidgetPredicate(
          (widget) => widget is Material && widget.type == MaterialType.card,
        ),
      );
      final bounds = tester.getRect(dialogSurface);
      expect(bounds.left, greaterThanOrEqualTo(16));
      expect(bounds.right, lessThanOrEqualTo(344));
      expect(tester.getSize(close).height, greaterThanOrEqualTo(48));
      expect(tester.takeException(), isNull);
    }

    for (final brightness in Brightness.values) {
      platform.platformBrightnessTestValue = brightness;
      await tester.pumpAndSettle();
      await tester.tap(row);
      await tester.pumpAndSettle();
      expectDialog(brightness);

      if (brightness == Brightness.light) {
        final route = ModalRoute.of(tester.element(dialog));
        for (final updated in [Brightness.dark, Brightness.light]) {
          platform.platformBrightnessTestValue = updated;
          await tester.pumpAndSettle();
          expectDialog(updated);
          expect(ModalRoute.of(tester.element(dialog)), same(route));
        }
      }

      await tester.tap(close);
      await tester.pumpAndSettle();
      expect(dialog, findsNothing);
      expect(row.hitTestable(), findsOneWidget);
      expect(tester.getTopLeft(row), rowPosition);
      expect(find.text('Pengaturan').hitTestable(), findsOneWidget);
    }

    await tester.tap(row);
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();
    expect(dialog, findsNothing);

    await tester.tap(row);
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(dialog, findsNothing);
    expect(tester.getTopLeft(row), rowPosition);
  });

  for (final (description, version, buildNumber, expected) in [
    ('nomor build kosong', '8.2.1', '', 'v8.2.1'),
    ('versi kosong', '', '17', 'Versi tidak tersedia'),
    ('pembacaan metadata gagal', null, '', 'Versi tidak tersedia'),
  ]) {
    testWidgets('Dialog dan baris versi saat $description', (tester) async {
      await _openSettings(
        tester,
        readPackageInfo: () async {
          if (version == null) throw StateError('Metadata tidak tersedia');
          return _packageInfo(version, buildNumber);
        },
      );
      await _showRow(tester, find.text('Versi Aplikasi'));
      expect(find.text(expected).hitTestable(), findsOneWidget);
      final row = find.text('Tentang Pujangga-POS');
      await _showRow(tester, row);
      await tester.tap(row);
      await tester.pumpAndSettle();
      expect(
        find.descendant(of: find.byType(Dialog), matching: find.text(expected)),
        findsOneWidget,
      );
    });
  }

  testWidgets('Pulihkan Data mempertahankan kedua sumber cadangan', (
    tester,
  ) async {
    final picker = _Picker();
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

  testWidgets('Dialog sumber dan daftar cadangan mengikuti perubahan tema', (
    tester,
  ) async {
    _startRestoreThemeTest(tester);
    final timestamp = DateTime(2026, 5, 12, 14, 30).microsecondsSinceEpoch;
    final file = File(
      'pujangga_pos_backup_20260512143000_${timestamp}_encrypted.json',
    );
    final recovery = _Recovery(snapshotFiles: [file]);
    await _openSettings(
      tester,
      size: const Size(360, 640),
      recovery: recovery,
      restore: _Restore(encrypted: true),
      withSystemTheme: true,
    );

    final restore = find.text('Pulihkan Data');
    await _showRow(tester, restore);
    await tester.tap(restore);
    await tester.pumpAndSettle();
    final recoveryOption = find.text('Cadangan Pemulihan');
    expect(find.text('Pilih File Cadangan'), findsOneWidget);
    void verifyDialogWidth() {
      final options = find.byType(SimpleDialog);
      final dialog = find
          .descendant(of: options, matching: find.byType(Material))
          .first;
      expect(tester.getSize(dialog).width, greaterThanOrEqualTo(280));
      if (tester.platformDispatcher.platformBrightness == Brightness.dark) {
        expect(
          tester.widget<SimpleDialog>(options).constraints,
          const BoxConstraints(minWidth: 280, maxWidth: 342),
        );
      }
    }

    await _expectLiveRestoreTheme(
      tester,
      recoveryOption,
      verify: verifyDialogWidth,
    );
    await tester.tap(recoveryOption);
    await tester.pumpAndSettle();

    final snapshot = find.text('12 Mei 2026, 14:30');
    await _expectLiveRestoreTheme(tester, snapshot, verify: verifyDialogWidth);
    await tester.tap(snapshot);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text(path.basename(file.path)), findsOneWidget);
    expect(recovery.restores, isEmpty);
  });

  testWidgets('Kata sandi salah bisa dicoba lagi dengan keyboard pada 360 dp', (
    tester,
  ) async {
    _startRestoreThemeTest(tester);
    final picker = _Picker(selected: 'cadangan-terenkripsi.json');
    final inspection = Completer<void>();
    final restore = _Restore(encrypted: true, inspection: inspection.future);
    final recovery = _Recovery();
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetViewInsets);
    await _openSettings(
      tester,
      size: const Size(360, 640),
      picker: picker,
      restore: restore,
      recovery: recovery,
      withSystemTheme: true,
    );
    await _pickRestoreFile(tester);
    expect(find.text('cadangan-terenkripsi.json'), findsOneWidget);
    final field = find.byType(TextField);
    expect(tester.widget<TextField>(field).obscureText, isTrue);
    await tester.tap(find.byTooltip('Tampilkan kata sandi'));
    await tester.pump();
    expect(tester.widget<TextField>(field).obscureText, isFalse);
    await tester.tap(find.byTooltip('Sembunyikan kata sandi'));
    await tester.pump();
    expect(tester.widget<TextField>(field).obscureText, isTrue);

    await tester.enterText(field, 'salah');
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    await tester.pump();
    final title = find.text('Buka Cadangan Terenkripsi');
    final editable = find.byType(EditableText);
    final state = tester.state<EditableTextState>(editable);
    await _expectLiveRestoreTheme(
      tester,
      title,
      sheet: true,
      verify: () {
        expect(tester.state<EditableTextState>(editable), same(state));
        expect(state.widget.focusNode.hasFocus, isTrue);
        expect(state.widget.controller.text, 'salah');
        expect(state.widget.obscureText, isTrue);
      },
    );
    final open = find.widgetWithText(FilledButton, 'Buka Cadangan');
    final cancel = find.widgetWithText(OutlinedButton, 'Batal');
    expect(open.hitTestable(), findsOneWidget);
    expect(cancel.hitTestable(), findsOneWidget);
    expect(tester.getBottomRight(open).dy, lessThanOrEqualTo(340));
    await tester.tap(open);
    await tester.pump();
    expect(find.text('Kata sandi tidak cocok. Coba lagi.'), findsOneWidget);
    await _expectLiveRestoreTheme(
      tester,
      title,
      sheet: true,
      verify: () {
        expect(find.text('Kata sandi tidak cocok. Coba lagi.'), findsOneWidget);
        final context = tester.element(field);
        if (Theme.of(context).brightness == Brightness.dark) {
          final decoration = tester.widget<TextField>(field).decoration!;
          expect(decoration.errorStyle?.color, AppTheme.darkScheme.error);
        }
      },
    );
    expect(tester.getTopLeft(title).dy, greaterThanOrEqualTo(0));
    expect(tester.getBottomRight(title).dy, lessThan(340));
    expect(open.hitTestable(), findsOneWidget);
    expect(cancel.hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.enterText(field, _filePassword);
    await tester.pump();
    expect(find.text('Kata sandi tidak cocok. Coba lagi.'), findsNothing);
    await tester.tap(open);
    await tester.pump();
    await _expectLiveRestoreTheme(
      tester,
      title,
      sheet: true,
      verify: () {
        expect(find.bySemanticsLabel('Membuka cadangan'), findsOneWidget);
        expect(tester.widget<OutlinedButton>(cancel).onPressed, isNull);
        expect(state.widget.controller.text, _filePassword);
      },
    );
    inspection.complete();
    tester.view.resetViewInsets();
    await tester.pumpAndSettle();
    expect(find.text('Pulihkan Data?'), findsOneWidget);
    expect(find.text('cadangan-terenkripsi.json'), findsOneWidget);
    expect(find.text('12 Mei 2026, 14:30 • 3 data'), findsOneWidget);
    expect(picker.calls, 1);
    expect(restore.attempts, [
      ('cadangan-terenkripsi.json', null),
      ('cadangan-terenkripsi.json', 'salah'),
      ('cadangan-terenkripsi.json', _filePassword),
    ]);
    expect(recovery.restores, isEmpty);
  });

  testWidgets('Batal membuka cadangan pemulihan tidak menulis data', (
    tester,
  ) async {
    final restore = _Restore(encrypted: true);
    final file = File('pujangga_backup_1760000000000000_encrypted.json');
    final recovery = _Recovery(snapshotFiles: [file]);
    await _openSettings(tester, restore: restore, recovery: recovery);
    await _selectRestoreSource(tester, 'Cadangan Pemulihan');
    await tester.pumpAndSettle();
    await tester.tap(find.byType(SimpleDialogOption));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text(path.basename(file.path)), findsOneWidget);
    await tester.tap(find.text('Batal'));
    await tester.pumpAndSettle();
    expect(find.text('Pulihkan Data?'), findsNothing);
    expect(restore.attempts, [(file.path, null)]);
    expect(recovery.restores, isEmpty);
  });

  testWidgets(
    'Kesalahan format setelah membuka file dilaporkan di Pengaturan',
    (tester) async {
      const message = 'Isi cadangan tidak valid.';
      final recovery = _Recovery();
      await _openSettings(
        tester,
        picker: _Picker(selected: 'cadangan-terenkripsi.json'),
        restore: _Restore(
          encrypted: true,
          validationError: const AppException('backup_invalid', message),
        ),
        recovery: recovery,
      );
      await _pickRestoreFile(tester);
      await tester.enterText(find.byType(TextField), _filePassword);
      await tester.tap(find.widgetWithText(FilledButton, 'Buka Cadangan'));
      await tester.pumpAndSettle();
      expect(find.text('Gagal membaca file backup: $message'), findsOneWidget);
      expect(find.text('Pulihkan Data?'), findsNothing);
      expect(recovery.restores, isEmpty);
    },
  );

  testWidgets('JSON lama langsung diulas dan bisa dibatalkan pada dua tahap', (
    tester,
  ) async {
    _startRestoreThemeTest(tester);
    final picker = _Picker(selected: 'cadangan-lama.json');
    final recovery = _Recovery();
    await _openSettings(
      tester,
      size: const Size(360, 640),
      picker: picker,
      restore: _Restore(),
      recovery: recovery,
      withSystemTheme: true,
    );
    await _pickRestoreFile(tester);
    expect(find.text('Buka Cadangan Terenkripsi'), findsNothing);
    expect(find.text('Pulihkan Data?'), findsOneWidget);
    expect(find.textContaining('akan ditimpa'), findsOneWidget);
    await _expectLiveRestoreTheme(tester, find.text('Pulihkan Data?'));
    await tester.tap(find.text('Batal'));
    await tester.pumpAndSettle();
    expect(recovery.restores, isEmpty);

    await _pickRestoreFile(tester);
    await _confirmOverwrite(tester);
    expect(find.text('Lindungi Cadangan'), findsOneWidget);
    final fields = find.byType(EditableText);
    await tester.enterText(fields.first, 'sandi cadangan valid');
    await tester.enterText(fields.last, 'tidak sama');
    await tester.tap(
      find.widgetWithText(FilledButton, 'Cadangkan Terenkripsi'),
    );
    await tester.pumpAndSettle();
    final confirmation = tester.state<EditableTextState>(fields.last);
    await _expectLiveRestoreTheme(
      tester,
      find.text('Lindungi Cadangan'),
      verify: () {
        expect(
          tester.state<EditableTextState>(fields.last),
          same(confirmation),
        );
        expect(confirmation.widget.focusNode.hasFocus, isTrue);
        expect(confirmation.widget.controller.text, 'tidak sama');
        expect(find.text('Kata sandi tidak sama.'), findsOneWidget);
        expect(find.byType(SwitchListTile), findsNothing);
        if (tester.platformDispatcher.platformBrightness == Brightness.dark) {
          final cancel = find.widgetWithText(TextButton, 'Batal');
          final submit = find.widgetWithText(
            FilledButton,
            'Cadangkan Terenkripsi',
          );
          expect(tester.getCenter(cancel).dy, tester.getCenter(submit).dy);
          expect(
            tester.getCenter(cancel).dx,
            lessThan(tester.getCenter(submit).dx),
          );
        }
      },
    );
    await tester.tap(find.text('Batal'));
    await tester.pumpAndSettle();
    expect(recovery.restores, isEmpty);
  });

  testWidgets(
    'Pemulihan memakai kata sandi cadangan yang baru setelah konfirmasi',
    (tester) async {
      final recovery = _Recovery();
      await _openSettings(
        tester,
        picker: _Picker(selected: 'cadangan-terenkripsi.json'),
        restore: _Restore(encrypted: true),
        recovery: recovery,
        withNavigation: true,
      );
      await _pickRestoreFile(tester);
      await tester.enterText(find.byType(TextField), _filePassword);
      await tester.tap(find.widgetWithText(FilledButton, 'Buka Cadangan'));
      await tester.pumpAndSettle();
      expect(recovery.restores, isEmpty);

      await _confirmOverwrite(tester);
      const recoveryPassword = 'kata sandi pemulihan';
      final fields = find.byType(TextFormField);
      await tester.enterText(fields.first, recoveryPassword);
      await tester.enterText(fields.last, recoveryPassword);
      await tester.tap(
        find.widgetWithText(FilledButton, 'Cadangkan Terenkripsi'),
      );
      await tester.pumpAndSettle();
      expect(recovery.restores, [
        ('cadangan-terenkripsi.json', recoveryPassword),
      ]);
      expect(find.text('Beranda pengujian'), findsOneWidget);
    },
  );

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

  testWidgets('Pajak Default mengikuti tema sistem saat dialog terbuka', (
    tester,
  ) async {
    final platform = tester.platformDispatcher;
    platform.platformBrightnessTestValue = Brightness.light;
    addTearDown(platform.clearPlatformBrightnessTestValue);
    final repository = _SettingsRepository();
    await _openSettings(tester, repository: repository, withSystemTheme: true);
    final tax = find.text('Pajak Default');
    await _showRow(tester, tax);
    await tester.tap(tax);
    await tester.pumpAndSettle();

    final dialog = find.byType(Dialog);
    final editor = find.byType(EditableText);
    final save = find.widgetWithText(FilledButton, 'Simpan');
    final cancel = find.widgetWithText(TextButton, 'Batal');
    final validation = find.text('Masukkan angka valid 0–100.');
    final colors = AppTheme.darkScheme;
    const lightScrim = Color(0x59051E2C);
    const darkScrim = Color(0xB3070B10);
    Finder scrim(Color color) => find.byWidgetPredicate(
      (widget) => widget is ColoredBox && widget.color == color,
    );
    InputDecoration decoration() =>
        tester.widget<TextField>(find.byType(TextField)).decoration!;

    expect(tester.widget<EditableText>(editor).controller.text, '7.5');
    expect(tester.widget<Dialog>(dialog).backgroundColor, Colors.white);
    expect(scrim(lightScrim), findsOneWidget);
    await tester.enterText(editor, '101');
    await tester.pumpAndSettle();

    for (final mode in [Brightness.dark, Brightness.light]) {
      final dark = mode == Brightness.dark;
      platform.platformBrightnessTestValue = mode;
      await tester.pumpAndSettle();

      final field = tester.widget<EditableText>(editor);
      final error = dark ? colors.error : const Color(0xFFBA1A1A);
      expect(field.controller.text, '101');
      expect(field.focusNode.hasFocus, isTrue);
      expect(
        field.style.color,
        dark ? colors.onSurface : const Color(0xFF051E2C),
      );
      expect(
        tester.widget<Dialog>(dialog).backgroundColor,
        dark ? colors.surface : Colors.white,
      );
      expect(
        decoration().fillColor,
        dark ? colors.surfaceContainerHighest : Colors.white,
      );
      expect(decoration().focusedErrorBorder!.borderSide.color, error);
      expect(decoration().errorStyle!.color, error);
      expect(scrim(dark ? darkScrim : lightScrim), findsOneWidget);
      expect(scrim(dark ? lightScrim : darkScrim), findsNothing);
      expect(validation, findsOneWidget);
      expect(tester.widget<FilledButton>(save).onPressed, isNull);
    }

    platform.platformBrightnessTestValue = Brightness.dark;
    await tester.pumpAndSettle();
    await tester.enterText(editor, '11,25');
    await tester.pumpAndSettle();
    expect(validation, findsNothing);
    expect(decoration().focusedBorder!.borderSide.color, colors.primary);
    expect(
      tester.widget<Text>(find.text('%')).style!.color,
      colors.onSurfaceVariant,
    );
    expect(decoration().helperStyle!.color, colors.onSurfaceVariant);
    expect(
      tester.widget<TextButton>(cancel).style!.foregroundColor!.resolve({}),
      colors.onSurfaceVariant,
    );
    final saveStyle = tester.widget<FilledButton>(save).style!;
    expect(saveStyle.backgroundColor!.resolve({}), colors.primary);
    expect(saveStyle.foregroundColor!.resolve({}), colors.onPrimary);
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(repository.value.defaultTaxPercent, 11.25);
    expect(repository.writes, 1);

    await tester.tap(tax);
    await tester.pumpAndSettle();
    expect(tester.widget<EditableText>(editor).controller.text, '11.25');
    await tester.enterText(editor, '12');
    await tester.tapAt(const Offset(8, 120));
    await tester.pumpAndSettle();
    expect(dialog, findsNothing);
    expect(repository.writes, 1);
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

  testWidgets('Modal menampilkan IDR, memvalidasi input, dan menyimpan nol', (
    tester,
  ) async {
    final repository = _BusinessProfileRepository(5000000);
    await _openSettings(
      tester,
      profiles: repository,
      size: const Size(360, 640),
    );
    await _openCapital(tester);
    final field = find.byType(TextFormField);
    expect(tester.widget<TextFormField>(field).controller!.text, '5.000.000');
    expect(find.text('Rp'), findsOneWidget);
    for (final invalid in [
      '',
      '-1',
      'NaN',
      'Infinity',
      '1.5',
      '9007199254740992',
    ]) {
      await tester.enterText(field, invalid);
      await tester.tap(find.text('Simpan'));
      await tester.pumpAndSettle();
      expect(
        tester.widget<TextField>(find.byType(TextField)).decoration!.errorText,
        isNotNull,
      );
    }
    expect(repository.writes, 0);
    await tester.enterText(field, '0');
    await tester.tap(find.text('Simpan'));
    await tester.pumpAndSettle();
    expect(repository.value.modalAwalUsaha, 0);
    expect(repository.writes, 1);
    expect(field, findsNothing);
    expect(find.textContaining(RegExp(r'^Rp\s*0$')), findsOneWidget);
  });

  testWidgets('Modal USD membatalkan edit dan mempertahankan presisi awal', (
    tester,
  ) async {
    final repository = _BusinessProfileRepository(1234.567);
    await _openSettings(
      tester,
      profiles: repository,
      repository: _SettingsRepository()
        ..value = const AppSettings(
          currencyCode: 'USD',
          currencySymbol: r'$',
          defaultTaxPercent: 0,
          stockAllowNegative: false,
        ),
    );
    await _openCapital(tester);
    final field = find.byType(TextFormField);
    expect(find.text(r'$'), findsOneWidget);
    expect(tester.widget<TextFormField>(field).controller!.text, '1,234.57');
    await tester.tap(field);
    await tester.pumpAndSettle();
    expect(tester.widget<TextFormField>(field).controller!.text, '1234.57');
    await tester.enterText(field, '54.32');
    await tester.tap(find.text('Batal'));
    await tester.pumpAndSettle();
    expect(repository.writes, 0);

    await _openCapital(tester);
    await tester.tap(find.text('Simpan'));
    await tester.pumpAndSettle();
    expect(repository.value.modalAwalUsaha, 1234.567);
    expect(repository.writes, 1);

    await _openCapital(tester);
    await tester.enterText(field, '54,32');
    await tester.tap(find.text('Simpan'));
    await tester.pumpAndSettle();
    expect(repository.value.modalAwalUsaha, 54.32);
    expect(find.text(r'$54.32'), findsOneWidget);
  });

  testWidgets('Dialog modal mengikuti tema sistem dan menyimpan nol', (
    tester,
  ) async {
    final platform = tester.platformDispatcher;
    platform.platformBrightnessTestValue = Brightness.light;
    addTearDown(platform.clearPlatformBrightnessTestValue);
    final repository = _BusinessProfileRepository(5000000);
    await _openSettings(tester, profiles: repository, withSystemTheme: true);
    await _openCapital(tester);

    final dialog = find.byType(Dialog);
    final editor = find.byType(EditableText);
    final prefix = find.text('Rp');
    final cancel = find.widgetWithText(TextButton, 'Batal');
    final save = find.widgetWithText(FilledButton, 'Simpan');
    final validation = find.text('Modal awal wajib diisi.');
    InputDecoration decoration() =>
        tester.widget<InputDecorator>(find.byType(InputDecorator)).decoration;
    Finder scrim(Color color) => find.byWidgetPredicate(
      (widget) => widget is ColoredBox && widget.color == color,
    );

    expect(tester.widget<Dialog>(dialog).backgroundColor, Colors.white);
    expect(scrim(const Color(0x59051E2C)), findsOneWidget);
    expect(tester.widget<EditableText>(editor).controller.text, '5.000.000');
    await tester.enterText(editor, '');
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(validation, findsOneWidget);
    expect(repository.writes, 0);

    platform.platformBrightnessTestValue = Brightness.dark;
    await tester.pumpAndSettle();
    final colors = AppTheme.darkScheme;
    expect(tester.widget<Dialog>(dialog).backgroundColor, colors.surface);
    expect(scrim(Colors.black.withValues(alpha: 0.65)), findsOneWidget);
    expect(scrim(const Color(0x59051E2C)), findsNothing);
    expect(tester.widget<EditableText>(editor).controller.text, isEmpty);
    expect(tester.widget<EditableText>(editor).style.color, colors.onSurface);
    expect(tester.widget<Text>(prefix).style!.color, colors.onSurfaceVariant);
    expect(decoration().fillColor, colors.surfaceContainerHighest);
    expect(decoration().hintStyle!.color, colors.onSurfaceVariant);
    expect(decoration().focusedErrorBorder!.borderSide.color, colors.error);
    expect(validation, findsOneWidget);
    expect(
      tester.widget<TextButton>(cancel).style!.foregroundColor!.resolve({}),
      colors.onSurfaceVariant,
    );
    final saveStyle = tester.widget<FilledButton>(save).style!;
    expect(saveStyle.backgroundColor!.resolve({}), colors.primary);
    expect(saveStyle.foregroundColor!.resolve({}), colors.onPrimary);

    await tester.enterText(editor, '0');
    await tester.pumpAndSettle();
    expect(validation, findsNothing);
    platform.platformBrightnessTestValue = Brightness.light;
    await tester.pumpAndSettle();
    expect(tester.widget<Dialog>(dialog).backgroundColor, Colors.white);
    expect(tester.widget<EditableText>(editor).focusNode.hasFocus, isTrue);
    expect(tester.widget<EditableText>(editor).controller.text, '0');
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(repository.value.modalAwalUsaha, 0);
    expect(repository.writes, 1);
    expect(dialog, findsNothing);

    platform.platformBrightnessTestValue = Brightness.dark;
    await tester.pumpAndSettle();
    await _openCapital(tester);
    expect(tester.widget<Dialog>(dialog).backgroundColor, colors.surface);
    expect(tester.widget<EditableText>(editor).controller.text, '0');
  });

  testWidgets('Modal menunggu penyimpanan dan bisa dicoba ulang', (
    tester,
  ) async {
    final pending = Completer<void>();
    final repository = _BusinessProfileRepository(100)..pending = pending;
    await _openSettings(tester, profiles: repository);
    await _openCapital(tester);
    final field = find.byType(TextFormField);
    await tester.enterText(field, '250');
    final save = find.text('Simpan');
    await tester.tap(save);
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(repository.writes, 1);
    expect(find.text('Menyimpan…'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(field, findsOneWidget);

    pending.completeError(StateError('test write failure'));
    await tester.pumpAndSettle();
    expect(find.text('Modal awal belum tersimpan. Coba lagi.'), findsOneWidget);
    expect(tester.widget<TextFormField>(field).controller!.text, '250');
    expect(repository.value.modalAwalUsaha, 100);
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(field, findsNothing);
    expect(repository.writes, 2);
    expect(repository.value.modalAwalUsaha, 250);
    expect(find.textContaining(RegExp(r'^Rp\s*250$')), findsOneWidget);
  });
}

Future<void> _openCapital(WidgetTester tester) async {
  final row = find.text('Modal Awal Usaha');
  await _showRow(tester, row);
  await tester.tap(row);
  await tester.pumpAndSettle();
}

Future<void> _showRow(WidgetTester tester, Finder row) async {
  await tester.scrollUntilVisible(row, 200);
  await tester.pumpAndSettle();
  await Scrollable.ensureVisible(tester.element(row), alignment: .5);
  await tester.pumpAndSettle();
}

Future<void> _selectRestoreSource(WidgetTester tester, String source) async {
  final restore = find.text('Pulihkan Data');
  await _showRow(tester, restore);
  await tester.tap(restore);
  await tester.pumpAndSettle();
  await tester.tap(find.text(source));
}

Future<void> _pickRestoreFile(WidgetTester tester) async {
  await _selectRestoreSource(tester, 'Pilih File Cadangan');
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}

Future<void> _confirmOverwrite(WidgetTester tester) async {
  await tester.tap(find.widgetWithText(FilledButton, 'Pulihkan Data'));
  await tester.pumpAndSettle();
}

void _startRestoreThemeTest(WidgetTester tester) {
  final platform = tester.platformDispatcher;
  platform.platformBrightnessTestValue = Brightness.light;
  addTearDown(platform.clearPlatformBrightnessTestValue);
}

Future<void> _expectLiveRestoreTheme(
  WidgetTester tester,
  Finder content, {
  bool sheet = false,
  VoidCallback? verify,
}) async {
  final route = ModalRoute.of(tester.element(content));
  final lightBarrier = route!.barrierColor;
  for (final brightness in [Brightness.dark, Brightness.light]) {
    tester.platformDispatcher.platformBrightnessTestValue = brightness;
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    final context = tester.element(content);
    expect(ModalRoute.of(context), same(route));
    expect(Theme.of(context).brightness, brightness);
    final dark = brightness == Brightness.dark;
    final darkTheme = AppTheme.dark();
    final barrier = tester
        .widget<AnimatedModalBarrier>(find.byType(AnimatedModalBarrier))
        .color
        .value;
    expect(
      barrier,
      !dark
          ? lightBarrier
          : sheet
          ? darkTheme.bottomSheetTheme.modalBarrierColor
          : darkTheme.dialogTheme.barrierColor,
    );
    if (dark) {
      final material = find.ancestor(
        of: content,
        matching: find.byType(Material),
      );
      // A SimpleDialogOption can add its own transparent Material.
      expect(
        tester.widgetList<Material>(material).map((widget) => widget.color),
        contains(AppTheme.darkScheme.surface),
      );
    }
    verify?.call();
  }
}

PackageInfo _packageInfo(String version, String buildNumber) => PackageInfo(
  appName: 'Pujangga-POS',
  packageName: 'com.pujanggapos.pujangga_pos.test',
  version: version,
  buildNumber: buildNumber,
);

Future<void> _openSettings(
  WidgetTester tester, {
  Size size = const Size(390, 844),
  _Picker? picker,
  _Restore? restore,
  _Recovery? recovery,
  _SettingsRepository? repository,
  _BusinessProfileRepository? profiles,
  _CsvExport? csvExport,
  bool withNavigation = false,
  bool withSystemTheme = false,
  Future<PackageInfo> Function()? readPackageInfo,
}) async {
  await tester.binding.setSurfaceSize(size);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  final GoRouter? router = withNavigation
      ? GoRouter(
          initialLocation: AppRoutes.settings,
          routes: [
            GoRoute(
              path: AppRoutes.settings,
              builder: (_, _) => const PengaturanPage(),
            ),
            GoRoute(
              path: AppRoutes.home,
              builder: (_, _) =>
                  const Scaffold(body: Text('Beranda pengujian')),
            ),
          ],
        )
      : null;
  if (router != null) addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        packageInfoProvider.overrideWith(
          (ref) async => readPackageInfo == null
              ? _packageInfo(_testVersion, _testBuildNumber)
              : readPackageInfo(),
        ),
        appDatabaseProvider.overrideWith(
          (ref) => throw StateError('No database in settings widget tests'),
        ),
        businessProfileRepositoryProvider.overrideWithValue(
          profiles ?? _BusinessProfileRepository(null),
        ),
        settingsRepositoryProvider.overrideWithValue(
          repository ?? _SettingsRepository(),
        ),
        if (csvExport != null)
          pengaturanSalesReportExportControllerProvider.overrideWith(
            () => csvExport,
          ),
        backupFilePickerServiceProvider.overrideWithValue(picker ?? _Picker()),
        if (restore != null)
          appRestoreServiceProvider.overrideWithValue(restore),
        appRecoveryServiceProvider.overrideWithValue(recovery ?? _Recovery()),
      ],
      child: router == null
          ? MaterialApp(
              theme: withSystemTheme ? AppTheme.light() : null,
              darkTheme: withSystemTheme ? AppTheme.dark() : null,
              home: const PengaturanPage(),
            )
          : MaterialApp.router(routerConfig: router),
    ),
  );
  await tester.pumpAndSettle();
}

final _csvFile = SalesReportExportFile(
  filePath:
      '${Directory.systemTemp.path}${Platform.pathSeparator}sales_report_test.csv',
  fileName: 'sales_report_test.csv',
  generatedAt: DateTime(2026, 7, 12),
  transactionCount: 2,
);

void _mockCsvShare(Future<String?> Function(MethodCall) handler) {
  const channel = MethodChannel('dev.fluttercommunity.plus/share');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(channel, handler);
  addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
}

class _CsvExport extends PengaturanSalesReportExportController {
  _CsvExport(this.export);

  final Future<SalesReportExportFile> Function() export;
  int calls = 0;

  @override
  Future<SalesReportExportFile> exportSalesReport() {
    calls++;
    return export();
  }
}

class _BusinessProfileRepository implements BusinessProfileRepository {
  _BusinessProfileRepository(double? amount)
    : value = BusinessProfile(
        businessName: 'Kedai Pujangga',
        businessType: 'Kedai Kopi',
        modalAwalUsaha: amount,
      );

  BusinessProfile value;
  Completer<void>? pending;
  int writes = 0;

  @override
  Future<bool> hasProfile() async => true;

  @override
  Future<BusinessProfile?> getProfile() async => value;

  @override
  Future<void> saveProfile(BusinessProfile profile) async {
    writes++;
    final write = pending;
    pending = null;
    if (write != null) await write.future;
    value = profile;
  }
}

class _SettingsRepository implements SettingsRepository {
  Completer<void>? pending;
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
    final write = pending;
    pending = null;
    if (write != null) await write.future;
    value = settings;
  }
}

class _Picker extends BackupFilePickerService {
  _Picker({this.selected});

  final String? selected;
  int calls = 0;

  @override
  Future<String?> pickBackupFile() async {
    calls++;
    return selected;
  }
}

const _filePassword = 'kata sandi file';

class _Restore extends Fake implements AppRestoreService {
  _Restore({this.encrypted = false, this.validationError, this.inspection});

  final bool encrypted;
  final AppException? validationError;
  final Future<void>? inspection;
  final attempts = <(String, String?)>[];

  @override
  Future<AppBackupRestoreCandidate> inspectBackupFile(
    String filePath, {
    String? password,
  }) async {
    attempts.add((filePath, password));
    if (encrypted && password == null) {
      throw const AppException(
        'backup_password_required',
        'Masukkan kata sandi.',
      );
    }
    if (encrypted && password != _filePassword) {
      throw const AppException(
        'backup_authentication_failed',
        'Kata sandi salah.',
      );
    }
    if (validationError case final error?) throw error;
    if (inspection case final pending?) await pending;
    return AppBackupRestoreCandidate(
      filePath: filePath,
      fileName: path.basename(filePath),
      generatedAt: DateTime(2026, 5, 12, 14, 30),
      schemaVersion: AppConstants.databaseVersion,
      recordCounts: const {'business_profile': 1, 'items': 2},
      tables: const {},
    );
  }
}

class _Recovery extends Fake implements AppRecoveryService {
  _Recovery({this.snapshotFiles = const []});

  final List<File> snapshotFiles;
  final restores = <(String, String)>[];
  int calls = 0;

  @override
  Future<List<File>> snapshots() async {
    calls++;
    return snapshotFiles;
  }

  @override
  Future<void> restoreWithSnapshot(
    AppBackupRestoreCandidate candidate, {
    required String password,
  }) async {
    restores.add((candidate.filePath, password));
  }
}
