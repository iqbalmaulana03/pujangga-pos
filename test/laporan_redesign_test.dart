import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:pujangga_pos/app/router/app_router.dart';
import 'package:pujangga_pos/app/theme/app_theme.dart';
import 'package:pujangga_pos/core/services/app_startup_service.dart';
import 'package:pujangga_pos/core/utils/app_date_formatting.dart';
import 'package:pujangga_pos/core/utils/currency_formatter.dart';
import 'package:pujangga_pos/features/laporan/domain/entities/capital_metrics.dart';
import 'package:pujangga_pos/features/laporan/domain/entities/employee_report_summary.dart';
import 'package:pujangga_pos/features/laporan/domain/entities/item_sales_summary.dart';
import 'package:pujangga_pos/features/laporan/domain/entities/margin_item_summary.dart';
import 'package:pujangga_pos/features/laporan/domain/entities/report_period.dart';
import 'package:pujangga_pos/features/laporan/domain/entities/sales_report_snapshot.dart';
import 'package:pujangga_pos/features/laporan/presentation/controllers/laporan_controller.dart';
import 'package:pujangga_pos/features/laporan/presentation/laporan_style.dart';
import 'package:pujangga_pos/features/laporan/presentation/pages/laporan_page.dart';
import 'package:pujangga_pos/features/pengeluaran/data/repositories/expense_repository.dart';
import 'package:pujangga_pos/features/pengeluaran/presentation/pages/pengeluaran_page.dart';
import 'package:pujangga_pos/shared/widgets/main_navigation_shell.dart';

final _today = DateTime(2026, 12, 6);

void main() {
  setUpAll(() async {
    initializeAppDateFormatting();
    await (FontLoader(
      'Geist',
    )..addFont(rootBundle.load('assets/fonts/Geist.ttf'))).load();
  });

  testWidgets(
    'ringkasan 360 × 640 dan topik tunggal dengan rincian laba mandiri',
    (tester) async {
      await _openReport(tester);
      final bar = find.byType(NavigationBar);
      final appBar = find.byType(AppBar);
      final title = find.descendant(of: appBar, matching: find.text('Laporan'));
      final headerPosition = tester.getTopLeft(title);
      final barPosition = tester.getTopLeft(bar);

      expect(tester.widget<NavigationBar>(bar).selectedIndex, 4);
      expect(tester.widget<NavigationBar>(bar).destinations, hasLength(5));
      for (final label in [
        'Harian  ·  6 Des 2026',
        'Transaksi selesai',
        'Rata-rata Transaksi',
        'Lihat Riwayat Transaksi',
        'Total Pendapatan',
        'Keuntungan Bersih',
        'Rincian laba',
      ]) {
        expect(find.text(label).hitTestable(), findsOneWidget, reason: label);
      }
      final trendsHeader = find.widgetWithText(InkWell, 'Tren & Pembayaran');
      final trendsIcon = find.descendant(
        of: trendsHeader,
        matching: find.byIcon(Icons.expand_more),
      );
      expect(
        tester.getRect(trendsHeader).right - tester.getRect(trendsIcon).right,
        lessThan(20),
      );
      await tester.ensureVisible(find.text('Kinerja Karyawan'));
      await tester.pumpAndSettle();
      expect(find.text('Kinerja Karyawan').hitTestable(), findsOneWidget);
      expect(tester.getTopLeft(title), headerPosition);
      expect(tester.getTopLeft(bar), barPosition);
      expect(find.text('128'), findsOneWidget);
      expect(find.text(CurrencyFormatter.format(97500)), findsOneWidget);
      expect(find.text(CurrencyFormatter.format(3120000)), findsOneWidget);
      expect(find.text('Margin Kotor'), findsNothing);
      expect(find.text('Perbandingan'), findsNothing);

      await _tap(tester, 'Rincian laba');
      await _tap(tester, 'Tren & Pembayaran');
      expect(find.text('Margin Kotor'), findsOneWidget);
      await _tap(tester, 'Perbandingan');
      expect(find.text('Perbandingan Transaksi'), findsOneWidget);
      expect(find.text('Metode Pembayaran'), findsOneWidget);

      await _tap(tester, 'Item & Margin');
      expect(find.text('Tren Omzet'), findsNothing);
      expect(find.text('Perbandingan Transaksi'), findsNothing);
      expect(find.text('Margin Kotor'), findsOneWidget);
      expect(find.text('1. Item yang paling banyak terjual'), findsOneWidget);
      expect(find.text('1. Item dengan margin terbesar'), findsOneWidget);

      await _tap(tester, 'Modal Usaha');
      expect(find.text('Item Terlaris'), findsNothing);
      expect(find.text('Kumulatif'), findsOneWidget);
      await _tap(tester, 'Kinerja Karyawan');
      expect(find.text('Kumulatif'), findsNothing);
      await tester.ensureVisible(find.text('Ari'));
      await tester.pumpAndSettle();
      expect(find.text('Ari').hitTestable(), findsOneWidget);
      expect(tester.getTopLeft(title), headerPosition);
      expect(tester.getTopLeft(bar), barPosition);
      expect(tester.getRect(find.text('Ari')).bottom, lessThan(barPosition.dy));
      expect(tester.takeException(), isNull);

      await _tap(tester, 'Kinerja Karyawan');
      expect(find.text('Ari'), findsNothing);
    },
  );

  testWidgets(
    'pilih periode, batalkan Kustom, lalu buka riwayat dan pengeluaran',
    (tester) async {
      final router = await _openReport(tester);
      await tester.tap(find.byTooltip('Pilih periode laporan'));
      await tester.pumpAndSettle();
      for (final period in ReportPeriod.values) {
        expect(find.text(period.label), findsOneWidget);
      }
      await _tap(tester, 'Mingguan');
      expect(find.text('Mingguan  ·  30 Nov–6 Des 2026'), findsOneWidget);
      await tester.tap(find.byTooltip('Pilih periode laporan'));
      await tester.pumpAndSettle();
      await _tap(tester, 'Kustom');
      expect(find.byType(DateRangePickerDialog), findsOneWidget);
      await tester.tap(find.byType(CloseButton));
      await tester.pumpAndSettle();
      expect(find.text('Mingguan  ·  30 Nov–6 Des 2026'), findsOneWidget);

      await tester.tap(find.byTooltip('Pilih periode laporan'));
      await tester.pumpAndSettle();
      await _tap(tester, 'Kustom');
      final platform = tester.platformDispatcher;
      addTearDown(platform.clearPlatformBrightnessTestValue);
      final picker = find.byType(DateRangePickerDialog);
      final pickerState = tester.state(picker);
      expect(Theme.of(tester.element(picker)).brightness, Brightness.light);
      await tester.tap(find.byIcon(Icons.edit_outlined));
      await tester.pumpAndSettle();
      final fields = find.byType(TextField);
      final localizations = MaterialLocalizations.of(tester.element(picker));
      final startText = localizations.formatCompactDate(DateTime(2026, 12, 1));
      final endText = localizations.formatCompactDate(DateTime(2026, 12, 5));
      await tester.enterText(fields.first, startText);
      await tester.enterText(fields.last, endText);

      platform.platformBrightnessTestValue = Brightness.dark;
      await tester.pumpAndSettle();
      expect(tester.state(picker), same(pickerState));
      expect(Theme.of(tester.element(picker)).brightness, Brightness.dark);
      expect(
        tester.widget<TextField>(fields.first).controller!.text,
        startText,
      );
      expect(tester.widget<TextField>(fields.last).controller!.text, endText);
      await _tap(tester, 'Simpan');
      expect(find.text('Kustom  ·  1 Des–5 Des 2026'), findsOneWidget);

      await _tap(tester, 'Lihat Riwayat Transaksi');
      expect(router.state.uri.path, AppRoutes.history);
      router.pop();
      await tester.pumpAndSettle();
      await _tap(tester, 'Rincian laba');
      expect(find.text('Pengeluaran (termasuk komisi)'), findsOneWidget);
      expect(find.text(CurrencyFormatter.format(-1500000)), findsOneWidget);
      await _tap(tester, 'Rincian Pengeluaran');
      expect(router.state.uri.path, AppRoutes.expenses);
      expect(router.state.uri.queryParameters, {
        'start': DateTime(2026, 12, 1).toIso8601String(),
        'end': DateTime(2026, 12, 6).toIso8601String(),
      });
      router.pop();
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byType(NavigationBar),
          matching: find.text('Transaksi'),
        ),
      );
      await tester.pumpAndSettle();
      expect(router.state.uri.path, AppRoutes.transaction);
    },
  );

  testWidgets('kalender Pengeluaran mengikuti tema dan menyimpan satu hari', (
    tester,
  ) async {
    final platform = tester.platformDispatcher;
    platform.platformBrightnessTestValue = Brightness.dark;
    addTearDown(platform.clearPlatformBrightnessTestValue);
    final ranges = <(DateTime, DateTime)>[];
    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        overrides: [
          appDatabaseProvider.overrideWith(
            (_) => throw StateError('Widget test tidak menggunakan SQLite'),
          ),
          expenseEntriesProvider.overrideWith((_, range) async {
            ranges.add(range);
            return [];
          }),
        ],
        child: MaterialApp(
          theme: AppTheme.light(),
          darkTheme: AppTheme.dark(),
          home: const PengeluaranPage(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final originalRange = ranges.single;

    await _tap(tester, 'Pilih tanggal');
    final picker = find.byType(DateRangePickerDialog);
    final today = DateUtils.dateOnly(DateTime.now());
    final localizations = MaterialLocalizations.of(tester.element(picker));
    Finder day(DateTime date) => find.byWidgetPredicate(
      (widget) =>
          widget is Semantics &&
          (widget.properties.label?.contains(
                localizations.formatFullDate(date),
              ) ??
              false),
    );
    final save = find.widgetWithText(TextButton, 'Simpan');
    final darkTheme = Theme.of(tester.element(picker));
    expect(darkTheme.brightness, Brightness.dark);
    expect(find.text(localizations.formatMonthYear(today)), findsOneWidget);
    expect(
      darkTheme.datePickerTheme.rangeSelectionBackgroundColor,
      const Color(0xFF263C63),
    );
    expect(tester.widget<TextButton>(save).onPressed, isNull);
    final tomorrow = DateTime(today.year, today.month, today.day + 1);
    if (tomorrow.month == today.month) {
      expect(
        find.ancestor(of: day(tomorrow), matching: find.byType(InkResponse)),
        findsNothing,
      );
      final tomorrowLabel = find.descendant(
        of: day(tomorrow),
        matching: find.byType(Text),
      );
      final disabledColor = tester.widget<Text>(tomorrowLabel).style!.color!;
      expect(disabledColor.a, closeTo(0.38, 0.01));
      expect(
        disabledColor.withValues(alpha: 1),
        darkTheme.colorScheme.onSurface,
      );
    }
    final todayCell = day(today);
    final todayLabel = find.descendant(
      of: todayCell,
      matching: find.byType(Text),
    );
    expect(
      tester.widget<Text>(todayLabel).style!.color,
      darkTheme.colorScheme.primary,
    );
    await tester.ensureVisible(todayCell);
    await tester.pumpAndSettle();
    await tester.tap(todayCell);
    await tester.pumpAndSettle();
    expect(
      tester.widget<Text>(todayLabel).style!.color,
      darkTheme.colorScheme.onPrimary,
    );
    expect(tester.widget<TextButton>(save).onPressed, isNull);

    platform.platformBrightnessTestValue = Brightness.light;
    await tester.pumpAndSettle();
    expect(Theme.of(tester.element(picker)).brightness, Brightness.light);
    await tester.tap(todayCell);
    await tester.pumpAndSettle();
    await _tap(tester, 'Simpan');
    expect(ranges.last, (today, tomorrow));

    await _tap(tester, 'Pilih tanggal');
    await tester.tap(find.byType(CloseButton));
    await tester.pumpAndSettle();
    expect(ranges, [originalRange, (today, tomorrow)]);
  });

  testWidgets('status margin belum lengkap dan keadaan tanpa transaksi', (
    tester,
  ) async {
    final router = await _openReport(
      tester,
      load: (period, range) async =>
          _snapshot(period, range, count: 0, complete: false),
      hasEmployees: false,
    );
    expect(find.text('Belum lengkap'), findsOneWidget);
    expect(find.text('Belum ada data laporan'), findsOneWidget);
    expect(find.text('Kinerja Karyawan'), findsNothing);
    await _tap(tester, 'Rincian laba');
    expect(find.textContaining('Margin belum lengkap'), findsOneWidget);
    await _tap(tester, 'Buat Transaksi');
    expect(router.state.uri.path, AppRoutes.transaction);
  });

  testWidgets(
    'tetap menampilkan pemilih periode saat memuat dan dapat mencoba lagi',
    (tester) async {
      final failed = Completer<SalesReportSnapshot>();
      var calls = 0;
      await _openReport(
        tester,
        settle: false,
        load: (period, range) async {
          if (calls++ == 0) return failed.future;
          return _snapshot(period, range);
        },
      );
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.byTooltip('Pilih periode laporan'), findsOneWidget);
      failed.completeError(StateError('Data sintetis gagal dimuat'));
      await tester.pumpAndSettle();
      expect(find.text('Gagal memuat laporan'), findsOneWidget);
      await _tap(tester, 'Muat Ulang');
      expect(find.text('Transaksi selesai'), findsOneWidget);
    },
  );

  testWidgets('tema sistem menjaga keterbacaan dan posisi ringkasan', (
    tester,
  ) async {
    final platform = tester.binding.platformDispatcher;
    addTearDown(platform.clearPlatformBrightnessTestValue);
    platform.platformBrightnessTestValue = Brightness.light;
    var loads = 0;
    final router = await _openReport(
      tester,
      load: (period, range) async {
        loads++;
        return _snapshot(period, range);
      },
    );
    await tester.tap(find.byTooltip('Pilih periode laporan'));
    await tester.pumpAndSettle();
    await _tap(tester, 'Mingguan');
    final period = find.text('Mingguan  ·  30 Nov–6 Des 2026');
    final initialLoads = loads;

    for (final brightness in [Brightness.light, Brightness.dark]) {
      platform.platformBrightnessTestValue = brightness;
      await tester.pumpAndSettle();
      final dark = brightness == Brightness.dark;
      final transaction = dark
          ? const Color(0xFF19232E)
          : const Color(0xFF1D3243);
      final surface = dark ? const Color(0xFF19232E) : Colors.white;
      expect(period, findsOneWidget);
      for (final label in [
        '128',
        'Transaksi selesai',
        'Rata-rata Transaksi',
        CurrencyFormatter.format(97500),
      ]) {
        _expectCardTextContrast(tester, label, transaction);
      }
      for (final label in [
        'Total Pendapatan',
        CurrencyFormatter.format(12480000),
        'Keuntungan Bersih',
        CurrencyFormatter.format(3120000),
      ]) {
        _expectCardTextContrast(tester, label, surface);
      }
      final date = tester.widget<Text>(period).textSpan! as TextSpan;
      _expectContrast(date.children!.single.style!.color!, surface);
      final history = tester.widget<TextButton>(
        find.widgetWithText(TextButton, 'Lihat Riwayat Transaksi'),
      );
      final historyFill = history.style!.backgroundColor!.resolve({})!;
      if (dark) expect(historyFill, const Color(0xFF202D3A));
      _expectContrast(
        history.style!.foregroundColor!.resolve({})!,
        Color.alphaBlend(historyFill, transaction),
      );
    }

    await _tap(tester, 'Rincian laba');
    await _tap(tester, 'Tren & Pembayaran');
    await _tap(tester, 'Perbandingan');
    final scroll = tester.state<ScrollableState>(find.byType(Scrollable).first);
    final offset = scroll.position.pixels;
    platform.platformBrightnessTestValue = Brightness.light;
    await tester.pumpAndSettle();
    expect(scroll.position.pixels, closeTo(offset, .1));
    expect(find.text('Perbandingan Transaksi'), findsOneWidget);
    scroll.position.jumpTo(0);
    await tester.pumpAndSettle();
    expect(find.text('Margin Kotor'), findsOneWidget);
    expect(period, findsOneWidget);
    expect(loads, initialLoads);
    await _tap(tester, 'Lihat Riwayat Transaksi');
    expect(router.state.uri.path, AppRoutes.history);
    expect(tester.takeException(), isNull);
  });

  testWidgets('menu periode dan dialog Kustom mengikuti pergantian tema', (
    tester,
  ) async {
    final platform = tester.binding.platformDispatcher;
    addTearDown(platform.clearPlatformBrightnessTestValue);
    platform.platformBrightnessTestValue = Brightness.dark;
    final router = await _openReport(tester);
    await tester.tap(find.byTooltip('Pilih periode laporan'));
    await tester.pumpAndSettle();
    final customOption = find.text('Kustom');
    expect(Theme.of(tester.element(customOption)).brightness, Brightness.dark);
    platform.platformBrightnessTestValue = Brightness.light;
    await tester.pumpAndSettle();
    expect(Theme.of(tester.element(customOption)).brightness, Brightness.light);
    platform.platformBrightnessTestValue = Brightness.dark;
    await tester.pumpAndSettle();
    await _tap(tester, 'Kustom');
    final picker = find.byType(DateRangePickerDialog);
    final openDialog = tester.state(picker);
    for (final brightness in [
      Brightness.dark,
      Brightness.light,
      Brightness.dark,
    ]) {
      platform.platformBrightnessTestValue = brightness;
      await tester.pumpAndSettle();
      expect(tester.state(picker), same(openDialog));
      final colors = Theme.of(tester.element(picker)).colorScheme;
      expect(colors.brightness, brightness);
      expect(
        colors.primary,
        brightness == Brightness.dark
            ? AppTheme.darkScheme.primary
            : LaporanStyle.lightAccent,
      );
      _expectContrast(colors.onSurface, colors.surface);
      _expectContrast(colors.onPrimary, colors.primary);
    }
    router.pop(DateTimeRange(start: DateTime(2026, 12, 1), end: _today));
    await tester.pumpAndSettle();
    expect(find.text('Kustom  ·  1 Des–6 Des 2026'), findsOneWidget);
  });

  testWidgets('mode gelap membedakan gagal, kosong, dan laba negatif', (
    tester,
  ) async {
    final platform = tester.binding.platformDispatcher;
    addTearDown(platform.clearPlatformBrightnessTestValue);
    platform.platformBrightnessTestValue = Brightness.dark;
    final failed = Completer<SalesReportSnapshot>();
    var calls = 0;
    await _openReport(
      tester,
      settle: false,
      load: (period, range) async {
        if (calls++ == 0) return failed.future;
        return period == ReportPeriod.harian
            ? _snapshot(period, range, count: 0, complete: false)
            : _snapshot(period, range, expenses: 5000000);
      },
    );
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.byTooltip('Pilih periode laporan'), findsOneWidget);
    failed.completeError(StateError('Data sintetis gagal dimuat'));
    await tester.pumpAndSettle();

    const surface = Color(0xFF19232E);
    const negative = Color(0xFFFFB4C0);
    _expectCardTextContrast(tester, 'Gagal memuat laporan', surface);
    await _tap(tester, 'Muat Ulang');
    _expectCardTextContrast(tester, 'Belum ada data laporan', surface);
    expect(find.text('Buat Transaksi'), findsOneWidget);
    expect(_expectCardTextContrast(tester, 'Belum lengkap', surface), negative);

    await tester.tap(find.byTooltip('Pilih periode laporan'));
    await tester.pumpAndSettle();
    await _tap(tester, 'Mingguan');
    final loss = CurrencyFormatter.format(-380000);
    expect(_expectCardTextContrast(tester, loss, surface), negative);
  });

  testWidgets('rincian laba terbaca saat panel tertutup dan terbuka', (
    tester,
  ) async {
    final platform = tester.binding.platformDispatcher;
    addTearDown(platform.clearPlatformBrightnessTestValue);
    platform.platformBrightnessTestValue = Brightness.light;
    var loads = 0;
    final router = await _openReport(
      tester,
      load: (period, range) async {
        loads++;
        return _snapshot(period, range);
      },
    );
    final initialLoads = loads;
    const darkSurface = Color(0xFF19232E);
    const darkInk = Color(0xFFEDF3F9);
    const darkSecondary = Color(0xFFB4C2D1);
    const darkNegative = Color(0xFFFFB4C0);
    const darkAccent = Color(0xFF9BB9FF);

    for (final brightness in [Brightness.light, Brightness.dark]) {
      platform.platformBrightnessTestValue = brightness;
      await tester.pumpAndSettle();
      final dark = brightness == Brightness.dark;
      final surface = dark ? darkSurface : Colors.white;
      final title = _expectCardTextContrast(tester, 'Rincian laba', surface);
      expect(title, dark ? darkSecondary : const Color(0xFF434654));
      final header = find.widgetWithText(InkWell, 'Rincian laba');
      final icon = tester.widget<Icon>(
        find.descendant(of: header, matching: find.byIcon(Icons.expand_more)),
      );
      expect(icon.color, dark ? darkSecondary : const Color(0xFF434654));
      _expectContrast(icon.color!, surface);
    }

    platform.platformBrightnessTestValue = Brightness.light;
    await tester.pumpAndSettle();
    await _tap(tester, 'Rincian laba');
    expect(find.text('Margin Kotor'), findsOneWidget);
    expect(loads, initialLoads);

    for (final brightness in [
      Brightness.dark,
      Brightness.light,
      Brightness.dark,
    ]) {
      platform.platformBrightnessTestValue = brightness;
      await tester.pumpAndSettle();
      final dark = brightness == Brightness.dark;
      final surface = dark ? darkSurface : Colors.white;
      expect(
        _expectCardTextContrast(tester, 'Margin Kotor', surface),
        dark ? darkSecondary : const Color(0xFF434654),
      );
      expect(
        _expectCardTextContrast(
          tester,
          CurrencyFormatter.format(4620000),
          surface,
        ),
        dark ? darkInk : const Color(0xFF061D2D),
      );
      expect(
        _expectCardTextContrast(
          tester,
          'Pengeluaran (termasuk komisi)',
          surface,
        ),
        dark ? darkSecondary : const Color(0xFF434654),
      );
      expect(
        _expectCardTextContrast(
          tester,
          CurrencyFormatter.format(-1500000),
          surface,
        ),
        dark ? darkNegative : const Color(0xFFBA1A1A),
      );
      expect(
        _expectCardTextContrast(tester, 'Rincian Pengeluaran', surface),
        dark ? darkAccent : const Color(0xFF003FB0),
      );
      expect(find.text('Margin Kotor'), findsOneWidget);
      expect(loads, initialLoads);
    }

    await _tap(tester, 'Rincian Pengeluaran');
    expect(router.state.uri.path, AppRoutes.expenses);
    expect(router.state.uri.queryParameters, {
      'start': DateTime(2026, 12, 6).toIso8601String(),
      'end': DateTime(2026, 12, 7).toIso8601String(),
    });
    expect(tester.takeException(), isNull);
  });

  testWidgets('rincian laba menampilkan pengeluaran negatif dan tautan', (
    tester,
  ) async {
    final platform = tester.binding.platformDispatcher;
    addTearDown(platform.clearPlatformBrightnessTestValue);
    platform.platformBrightnessTestValue = Brightness.dark;
    await _openReport(
      tester,
      load: (period, range) async =>
          _snapshot(period, range, expenses: 1500000),
    );
    await _tap(tester, 'Rincian laba');
    expect(find.text('Margin Kotor'), findsOneWidget);
    expect(find.text(CurrencyFormatter.format(4620000)), findsOneWidget);
    expect(find.text('Pengeluaran (termasuk komisi)'), findsOneWidget);
    expect(find.text(CurrencyFormatter.format(-1500000)), findsOneWidget);
    for (final amount in [4620000, -1500000]) {
      final value = find.text(CurrencyFormatter.format(amount));
      final row = find.ancestor(of: value, matching: find.byType(Row)).first;
      expect(tester.getRect(value).right, tester.getRect(row).right);
    }
    final link = find.widgetWithText(InkWell, 'Rincian Pengeluaran');
    expect(link, findsOneWidget);
    final chevron = find.descendant(
      of: link,
      matching: find.byIcon(Icons.chevron_right),
    );
    expect(chevron, findsOneWidget);
    expect(tester.widget<Icon>(chevron).color, const Color(0xFF9BB9FF));

    await _tap(tester, 'Rincian Pengeluaran');
    expect(find.text('Margin Kotor'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'tautan rincian pengeluaran punya area sentuh 48dp dan nominal tidak melimpah',
    (tester) async {
      final platform = tester.binding.platformDispatcher;
      addTearDown(platform.clearTextScaleFactorTestValue);
      platform.textScaleFactorTestValue = 2;
      await _openReport(
        tester,
        load: (period, range) async =>
            _snapshot(period, range, expenses: 9876543210),
      );
      await tester.scrollUntilVisible(
        find.text('Rincian laba'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await _tap(tester, 'Rincian laba');
      final link = find.widgetWithText(InkWell, 'Rincian Pengeluaran');
      expect(link, findsOneWidget);
      expect(tester.getSize(link).height, greaterThanOrEqualTo(48));
      final value = find.text(CurrencyFormatter.format(-9876543210));
      expect(value, findsOneWidget);
      final card = tester.getRect(find.byType(LaporanPage));
      final valueRect = tester.getRect(value);
      final valueRow = tester.getRect(
        find.ancestor(of: value, matching: find.byType(Row)).first,
      );
      expect(valueRect.left, greaterThanOrEqualTo(card.left));
      expect(valueRect.right, lessThanOrEqualTo(card.right));
      expect(valueRect.right, valueRow.right);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('status rincian laba belum lengkap terbaca di kedua tema', (
    tester,
  ) async {
    final platform = tester.binding.platformDispatcher;
    addTearDown(platform.clearPlatformBrightnessTestValue);
    platform.platformBrightnessTestValue = Brightness.dark;
    await _openReport(
      tester,
      load: (period, range) async =>
          _snapshot(period, range, count: 0, complete: false),
    );
    await _tap(tester, 'Rincian laba');
    const darkSurface = Color(0xFF19232E);
    const message =
        'Margin belum lengkap. Lengkapi harga modal atau biaya dasar.';
    expect(
      _expectTextContrast(tester, find.text(message), darkSurface),
      const Color(0xFFB4C2D1),
    );
    expect(
      _expectCardTextContrast(tester, 'Margin Kotor', darkSurface),
      const Color(0xFFB4C2D1),
    );
    expect(
      _expectTextContrast(tester, find.text('Belum lengkap').last, darkSurface),
      const Color(0xFFEDF3F9),
    );
    expect(
      _expectCardTextContrast(
        tester,
        CurrencyFormatter.format(-1500000),
        darkSurface,
      ),
      const Color(0xFFFFB4C0),
    );
    final link = _expectCardTextContrast(
      tester,
      'Rincian Pengeluaran',
      darkSurface,
    );
    expect(link, const Color(0xFF9BB9FF));

    platform.platformBrightnessTestValue = Brightness.light;
    await tester.pumpAndSettle();
    expect(
      _expectTextContrast(tester, find.text(message), Colors.white),
      const Color(0xFF434654),
    );
    expect(find.text(message), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

Color _expectCardTextContrast(
  WidgetTester tester,
  String label,
  Color background,
) => _expectTextContrast(tester, find.text(label), background);

Color _expectTextContrast(
  WidgetTester tester,
  Finder target,
  Color background,
) {
  expect(target, findsOneWidget);
  final element = tester.element(target);
  final foreground =
      tester.widget<Text>(target).style?.color ??
      DefaultTextStyle.of(element).style.color!;
  Color? materialColor;
  element.visitAncestorElements((ancestor) {
    final widget = ancestor.widget;
    if (widget is Material && widget.color != null && widget.color!.a > 0) {
      materialColor = widget.color;
      return false;
    }
    return true;
  });
  expect(materialColor, background);
  _expectContrast(foreground, background);
  return foreground;
}

void _expectContrast(Color foreground, Color background) {
  final a = foreground.computeLuminance();
  final b = background.computeLuminance();
  final ratio = a > b ? (a + .05) / (b + .05) : (b + .05) / (a + .05);
  expect(ratio, greaterThanOrEqualTo(4.5));
}

Future<void> _tap(WidgetTester tester, String label) async {
  final target = find.text(label);
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pumpAndSettle();
}

Future<GoRouter> _openReport(
  WidgetTester tester, {
  Future<SalesReportSnapshot> Function(ReportPeriod, ReportRange)? load,
  bool settle = true,
  bool hasEmployees = true,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(360, 640);
  tester.view.padding = const FakeViewPadding(top: 24, bottom: 24);
  tester.view.viewPadding = tester.view.padding;
  addTearDown(tester.view.reset);
  final router = GoRouter(
    initialLocation: AppRoutes.reports,
    routes: [
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) =>
            MainNavigationShell(navigationShell: navigationShell),
        branches: [
          for (final path in [
            AppRoutes.home,
            AppRoutes.catalog,
            AppRoutes.transaction,
            AppRoutes.stock,
          ])
            StatefulShellBranch(
              routes: [
                GoRoute(path: path, builder: (_, _) => const SizedBox()),
              ],
            ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.reports,
                builder: (_, _) => const LaporanPage(),
              ),
            ],
          ),
        ],
      ),
      for (final path in [AppRoutes.history, AppRoutes.expenses])
        GoRoute(path: path, builder: (_, _) => const SizedBox()),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      retry: (_, _) => null,
      overrides: [
        appDatabaseProvider.overrideWith(
          (_) => throw StateError('Widget test tidak menggunakan SQLite'),
        ),
        businessProfileProvider.overrideWith((_) async => null),
        salesReportSnapshotByPeriodProvider.overrideWith((ref, period) {
          final customRange = ref.watch(customReportRangeProvider);
          final range = customRange ?? period.resolveRange(_today);
          return load?.call(period, range) ?? _snapshot(period, range);
        }),
        capitalMetricsProvider.overrideWith(
          (_) async => const CapitalMetrics(
            initialCapital: 1000000,
            currentCash: 840000,
            currentStockValue: 400000,
            historicalCapitals: [1000000, 1240000],
          ),
        ),
        employeeReportProvider.overrideWith(
          (_, _) async => [
            if (hasEmployees)
              const EmployeeReportSummary(
                employeeId: 1,
                employeeName: 'Ari',
                revenue: 1200000,
                transactionCount: 12,
                compensation: 120000,
                expense: 120000,
              ),
          ],
        ),
      ],
      child: MaterialApp.router(
        theme: AppTheme.light(),
        darkTheme: AppTheme.dark(),
        themeMode: ThemeMode.system,
        routerConfig: router,
      ),
    ),
  );
  if (settle) await tester.pumpAndSettle();
  return router;
}

SalesReportSnapshot _snapshot(
  ReportPeriod period,
  ReportRange range, {
  int count = 128,
  bool complete = true,
  double expenses = 1500000,
}) => SalesReportSnapshot(
  period: period,
  start: range.start,
  endExclusive: range.endExclusive,
  revenue: count == 0 ? 0 : 12480000,
  transactionCount: count,
  topPaymentMethod: 'QRIS',
  itemSummaries: const [
    ItemSalesSummary(
      itemId: '1',
      itemName: 'Item dengan omzet terbesar',
      itemType: 'barang',
      quantitySold: 8,
      totalSales: 2000000,
    ),
    ItemSalesSummary(
      itemId: '2',
      itemName: 'Item yang paling banyak terjual',
      itemType: 'jasa',
      quantitySold: 64,
      totalSales: 1500000,
    ),
  ],
  paymentMethodBreakdown: const {'Tunai': .45, 'QRIS': .55},
  salesTrend: const [
    SalesTrendPoint(label: '12.00', value: 42000),
    SalesTrendPoint(label: '13.00', value: 45000),
  ],
  salesCandles: const [
    SalesCandlePoint(
      bucketIndex: 0,
      label: '12.00',
      open: 42000,
      high: 46000,
      low: 41000,
      close: 45000,
      transactionCount: 2,
    ),
  ],
  margin: 4620000,
  totalExpenses: expenses,
  commissionExpenses: 200000,
  marginIsComplete: complete,
  catalogMarginIsComplete: complete,
  topMarginItems: const [
    MarginItemSummary(
      name: 'Item dengan margin terbesar',
      itemType: 'barang',
      marginPercent: 70,
      sellingPrice: 250000,
    ),
  ],
);
