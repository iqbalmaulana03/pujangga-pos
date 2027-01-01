import 'dart:async';

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:pujangga_pos/app/router/app_router.dart';
import 'package:pujangga_pos/app/theme/app_semantic_colors.dart';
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
import 'package:pujangga_pos/features/laporan/presentation/widgets/sales_trend_card.dart';
import 'package:pujangga_pos/features/pengeluaran/data/repositories/expense_repository.dart';
import 'package:pujangga_pos/features/pengeluaran/presentation/pages/pengeluaran_page.dart';
import 'package:pujangga_pos/shared/widgets/main_navigation_shell.dart';
import 'package:pujangga_pos/shared/widgets/pujangga_date_range_picker.dart';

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
      expect(find.text('Item yang paling banyak terjual'), findsOneWidget);
      expect(find.text('Item dengan margin terbesar'), findsOneWidget);
      final grossMargin = find.text('Margin Kotor');
      await tester.scrollUntilVisible(grossMargin, -120);
      await tester.pumpAndSettle();
      expect(grossMargin, findsOneWidget);

      await tester.scrollUntilVisible(find.text('Modal Usaha'), 120);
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

  testWidgets('Modal Usaha mengikuti tema sistem saat topik tetap terbuka', (
    tester,
  ) async {
    tester.binding.platformDispatcher.platformBrightnessTestValue =
        Brightness.light;
    addTearDown(
      tester.binding.platformDispatcher.clearPlatformBrightnessTestValue,
    );
    await _openReport(tester);
    await tester.tap(find.byTooltip('Pilih periode laporan'));
    await tester.pumpAndSettle();
    await _tap(tester, 'Mingguan');
    await _tap(tester, 'Modal Usaha');
    await tester.ensureVisible(find.byType(LineChart));
    await tester.pumpAndSettle();

    final section = find.text('Ringkasan Modal');
    final chart = find.byType(LineChart);
    final container = ProviderScope.containerOf(tester.element(chart));
    expect(find.text('ROI 24,0%'), findsOneWidget);
    expect(find.text('24,0%'), findsOneWidget);
    expect(find.text('+${CurrencyFormatter.format(240000)}'), findsOneWidget);
    expect(find.text('Awal'), findsOneWidget);
    expect(find.text('Skrg'), findsOneWidget);
    expect(tester.widget<LineChart>(chart).data.lineBarsData.single.spots, [
      const FlSpot(0, 1000000),
      const FlSpot(1, 1240000),
      const FlSpot(2, 1240000),
    ]);
    final lightAccent = tester
        .widget<LineChart>(chart)
        .data
        .lineBarsData
        .single
        .color;
    final originalPosition = tester.getTopLeft(section);

    tester.binding.platformDispatcher.platformBrightnessTestValue =
        Brightness.dark;
    await tester.pumpAndSettle();
    final dark = AppTheme.darkScheme;
    expect(container.read(selectedReportPeriodProvider), ReportPeriod.mingguan);
    expect(tester.getTopLeft(section), originalPosition);
    expect(tester.widget<Text>(section).style?.color, dark.onSurfaceVariant);
    expect(
      tester.widget<Text>(find.text('ROI 24,0%')).style?.color,
      dark.primary,
    );
    final chartData = tester.widget<LineChart>(chart).data;
    final line = chartData.lineBarsData.single;
    expect(line.color, dark.primary);
    final tooltip = chartData.lineTouchData.touchTooltipData;
    expect(
      tooltip.getTooltipColor(LineBarSpot(line, 0, line.spots.last)),
      dark.surfaceContainerHighest,
    );
    final tooltipItem = tooltip.getTooltipItems([
      LineBarSpot(line, 0, line.spots.last),
    ]).single!;
    expect(tooltipItem.text, CurrencyFormatter.format(1240000));
    expect(tooltipItem.textStyle.fontFamily, 'Geist');
    expect(tooltipItem.textStyle.fontSize, 12);

    tester.binding.platformDispatcher.platformBrightnessTestValue =
        Brightness.light;
    await tester.pumpAndSettle();
    expect(container.read(selectedReportPeriodProvider), ReportPeriod.mingguan);
    expect(tester.getTopLeft(section), originalPosition);
    expect(
      tester.widget<LineChart>(chart).data.lineBarsData.single.color,
      lightAccent,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('Modal Usaha menampilkan kerugian dan grafik di bawah nol', (
    tester,
  ) async {
    tester.binding.platformDispatcher.platformBrightnessTestValue =
        Brightness.dark;
    addTearDown(
      tester.binding.platformDispatcher.clearPlatformBrightnessTestValue,
    );
    await _openReport(
      tester,
      loadCapital: () async => const CapitalMetrics(
        initialCapital: 1000000,
        currentCash: -500000,
        currentStockValue: 0,
        historicalCapitals: [-200000, -300000],
      ),
    );
    await _tap(tester, 'Modal Usaha');
    expect(find.text('ROI -150,0%'), findsOneWidget);
    expect(find.text('-150,0%'), findsOneWidget);
    expect(
      tester.widget<Text>(find.text('-150,0%')).style?.color,
      AppTheme.darkScheme.error,
    );
    expect(find.text(CurrencyFormatter.format(-1500000)), findsOneWidget);
    expect(find.text(CurrencyFormatter.format(-500000)), findsOneWidget);
    final chart = tester.widget<LineChart>(find.byType(LineChart)).data;
    expect(chart.minY, lessThan(-500000));
    expect(chart.maxY, greaterThan(-200000));
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'Modal Usaha membedakan data kosong dan ROI tanpa modal tercatat',
    (tester) async {
      await _openReport(
        tester,
        loadCapital: () async => const CapitalMetrics(
          initialCapital: 0,
          currentCash: 0,
          currentStockValue: 0,
        ),
      );
      await _tap(tester, 'Modal Usaha');
      expect(find.text('Belum ada data modal'), findsOneWidget);
      expect(find.text('ROI 0,0%'), findsNothing);
      expect(find.byType(LineChart), findsNothing);

      await tester.pumpWidget(const SizedBox.shrink());
      await _openReport(
        tester,
        loadCapital: () async => const CapitalMetrics(
          initialCapital: 0,
          currentCash: 500000,
          currentStockValue: 0,
        ),
      );
      await _tap(tester, 'Modal Usaha');
      expect(find.text('Belum ada data modal'), findsNothing);
      expect(find.text('—'), findsOneWidget);
      expect(find.text('Skrg'), findsOneWidget);
      final chart = tester.widget<LineChart>(find.byType(LineChart)).data;
      expect(chart.lineBarsData.single.spots, [const FlSpot(0, 500000)]);
      expect(chart.minY, lessThan(500000));
      expect(chart.maxY, greaterThan(500000));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Modal Usaha tetap tampil saat saldo kas dan stok saling meniadakan',
    (tester) async {
      await _openReport(
        tester,
        loadCapital: () async => const CapitalMetrics(
          initialCapital: 0,
          currentCash: -500000,
          currentStockValue: 500000,
        ),
      );
      await _tap(tester, 'Modal Usaha');
      expect(find.text('Belum ada data modal'), findsNothing);
      expect(find.text('Nilai Modal Saat Ini (Kas + Stok)'), findsOneWidget);
      expect(find.text('—'), findsOneWidget);
      final chart = tester.widget<LineChart>(find.byType(LineChart)).data;
      expect(chart.lineBarsData.single.spots, [const FlSpot(0, 0)]);
      expect(tester.takeException(), isNull);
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

  testWidgets('panel karyawan tetap terbuka saat tema sistem berubah', (
    tester,
  ) async {
    final platform = tester.platformDispatcher;
    platform.platformBrightnessTestValue = Brightness.light;
    addTearDown(platform.clearPlatformBrightnessTestValue);
    const longName = 'Ari Nugraha Pratama dengan nama panjang';
    final router = await _openReport(
      tester,
      loadEmployees: (_) async => const [
        EmployeeReportSummary(
          employeeId: 1,
          employeeName: longName,
          revenue: 1200000,
          transactionCount: 12,
          compensation: 120000,
          expense: 120000,
        ),
        EmployeeReportSummary(
          employeeId: 2,
          employeeName: 'Rina',
          revenue: 300000,
          transactionCount: 5,
          compensation: 30000,
          expense: 30000,
        ),
        EmployeeReportSummary(
          employeeId: 3,
          employeeName: 'Budi',
          revenue: 0,
          transactionCount: 0,
          compensation: 50000,
          expense: 50000,
        ),
      ],
    );

    await tester.tap(find.byTooltip('Pilih periode laporan'));
    await tester.pumpAndSettle();
    await _tap(tester, 'Mingguan');
    final period = find.textContaining('Mingguan  ·');
    expect(period, findsOneWidget);
    expect(find.text(longName), findsNothing);
    await _tap(tester, 'Kinerja Karyawan');
    await tester.ensureVisible(find.text('Total'));
    await tester.pumpAndSettle();
    final providers = ProviderScope.containerOf(
      tester.element(find.byType(LaporanPage)),
    );

    final staff = find.text('3 staf');
    final header = find.widgetWithText(InkWell, 'Kinerja Karyawan');
    final ari = find.text(
      '12 transaksi · ${CurrencyFormatter.format(1200000)}\n'
      '${CurrencyFormatter.format(120000)} biaya',
    );
    final rina = find.text(
      '5 transaksi · ${CurrencyFormatter.format(300000)}\n'
      '${CurrencyFormatter.format(30000)} biaya',
    );
    final budi = find.text(
      '0 transaksi · ${CurrencyFormatter.format(0)}\n'
      '${CurrencyFormatter.format(50000)} biaya',
    );
    final total = find.text(
      '17 transaksi · ${CurrencyFormatter.format(1500000)}',
    );
    final labels = [
      find.text('Kinerja Karyawan'),
      staff,
      find.text(longName),
      ari,
      rina,
      budi,
      find.text('Total'),
      total,
    ];

    for (final brightness in [
      Brightness.light,
      Brightness.dark,
      Brightness.light,
    ]) {
      platform.platformBrightnessTestValue = brightness;
      await tester.pumpAndSettle();
      final style = LaporanStyle.of(tester.element(staff));
      expect(style.isDark, brightness == Brightness.dark);
      expect(
        providers.read(selectedReportPeriodProvider),
        ReportPeriod.mingguan,
      );
      expect(router.state.uri.path, AppRoutes.reports);
      expect(
        find.descendant(of: header, matching: find.byIcon(Icons.expand_less)),
        findsOneWidget,
      );
      for (final label in labels) {
        _expectTextContrast(tester, label, style.surface);
      }
      expect(tester.getRect(total).right, tester.getRect(ari).right);
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets(
    'panel dan pembatas karyawan tersembunyi tanpa data atau saat gagal',
    (tester) async {
      final platform = tester.platformDispatcher;
      platform.platformBrightnessTestValue = Brightness.dark;
      addTearDown(platform.clearPlatformBrightnessTestValue);
      final ranges = <(DateTime, DateTime)>[];
      final completers = List.generate(
        3,
        (_) => Completer<List<EmployeeReportSummary>>(),
      );
      await _openReport(
        tester,
        loadEmployees: (range) {
          ranges.add(range);
          return completers[ranges.length - 1].future;
        },
      );
      final dividerCount = tester
          .widgetList<Divider>(find.byType(Divider))
          .length;
      final panel = find.text('Kinerja Karyawan');
      expect(panel, findsNothing);
      completers[0].complete(const [
        EmployeeReportSummary(
          employeeId: 1,
          employeeName: 'Ari',
          revenue: 0,
          transactionCount: 0,
          compensation: 0,
          expense: 0,
        ),
      ]);
      await tester.pumpAndSettle();
      expect(panel, findsOneWidget);
      expect(find.byType(Divider), findsNWidgets(dividerCount + 1));

      await tester.tap(find.byTooltip('Pilih periode laporan'));
      await tester.pumpAndSettle();
      await _tap(tester, 'Mingguan');
      completers[1].complete([]);
      await tester.pumpAndSettle();
      expect(panel, findsNothing);
      expect(find.byType(Divider), findsNWidgets(dividerCount));

      await tester.tap(find.byTooltip('Pilih periode laporan'));
      await tester.pumpAndSettle();
      await _tap(tester, 'Bulanan');
      completers[2].completeError(StateError('Laporan karyawan gagal'));
      await tester.pumpAndSettle();
      expect(ranges.toSet(), hasLength(3));
      expect(panel, findsNothing);
      expect(find.byType(Divider), findsNWidgets(dividerCount));
      final error = find.text('Laporan karyawan gagal dimuat.');
      await tester.scrollUntilVisible(error, 100);
      expect(error.hitTestable(), findsOneWidget);
    },
  );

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

  testWidgets(
    'Item & Margin mempertahankan panel dan kontras saat tema berubah',
    (tester) async {
      final platform = tester.binding.platformDispatcher;
      addTearDown(platform.clearPlatformBrightnessTestValue);
      platform.platformBrightnessTestValue = Brightness.light;
      var loads = 0;
      await _openReport(
        tester,
        load: (period, range) async {
          loads++;
          return _snapshot(period, range, catalogComplete: false);
        },
      );
      await tester.tap(find.byTooltip('Pilih periode laporan'));
      await tester.pumpAndSettle();
      await _tap(tester, 'Mingguan');
      await _tap(tester, 'Item & Margin');
      final topSeller = find.text('Item yang paling banyak terjual');
      final secondSeller = find.text('Item dengan omzet terbesar');
      final saleHeading = find.text('Item Terlaris');
      final marginHeading = find.text('Produk Margin Tertinggi');
      await tester.ensureVisible(topSeller);
      await tester.pumpAndSettle();
      final scroll = tester.state<ScrollableState>(
        find.descendant(
          of: find.byType(LaporanPage),
          matching: find.byType(Scrollable),
        ),
      );
      final offset = scroll.position.pixels;
      final initialLoads = loads;

      for (final brightness in [
        Brightness.light,
        Brightness.dark,
        Brightness.light,
      ]) {
        platform.platformBrightnessTestValue = brightness;
        await tester.pumpAndSettle();
        final dark = brightness == Brightness.dark;
        final surface = dark ? const Color(0xFF19232E) : Colors.white;
        expect(scroll.position.pixels, closeTo(offset, .1));
        expect(saleHeading, findsOneWidget);
        expect(marginHeading, findsOneWidget);
        expect(
          tester.getTopLeft(topSeller).dy,
          lessThan(tester.getTopLeft(secondSeller).dy),
        );
        expect(
          tester.getSize(topSeller).height,
          greaterThan(tester.getSize(find.text('8,5 terjual')).height),
        );
        expect(
          tester.getTopLeft(find.text('Margin 70.0%')).dy,
          lessThan(tester.getTopLeft(find.text('Margin 62.5%')).dy),
        );
        expect(
          _expectCardTextContrast(tester, '8,5 terjual', surface),
          dark ? const Color(0xFFB4C2D1) : const Color(0xFF434654),
        );
        expect(
          _expectCardTextContrast(tester, 'Margin 70.0%', surface),
          dark ? const Color(0xFF9BB9FF) : const Color(0xFF003FB0),
        );
        _expectCardTextContrast(
          tester,
          'Item yang paling banyak terjual',
          surface,
        );
        for (final badge in find.text('1').evaluate()) {
          _expectDecoratedTextContrast(
            badge,
            dark ? const Color(0xFF263C63) : const Color(0xFFDBE1FF),
            dark ? const Color(0xFFBED1FF) : const Color(0xFF003FB0),
          );
        }
        final secondRanks = find.text('2');
        expect(find.text('1'), findsNWidgets(2));
        expect(secondRanks, findsNWidgets(2));
        for (final badge in secondRanks.evaluate()) {
          _expectDecoratedTextContrast(
            badge,
            dark ? const Color(0xFF202D3A) : const Color(0xFFF3F6F5),
            dark ? const Color(0xFFB4C2D1) : const Color(0xFF434654),
          );
        }
        final warning = dark
            ? AppSemanticColors.dark.warning
            : AppSemanticColors.light.warning;
        _expectDecoratedTextContrast(
          tester.element(find.text(_missingCatalogCost)),
          warning.background,
          warning.foreground,
        );
        expect(find.text('Rincian Pengeluaran'), findsNothing);
        expect(tester.takeException(), isNull);
      }
      expect(loads, initialLoads);
      scroll.position.jumpTo(0);
      await tester.pumpAndSettle();
      expect(find.text('Mingguan  ·  30 Nov–6 Des 2026'), findsOneWidget);
    },
  );

  testWidgets(
    'Item & Margin menampilkan keadaan kosong dan status modal katalog',
    (tester) async {
      final platform = tester.binding.platformDispatcher;
      addTearDown(platform.clearPlatformBrightnessTestValue);
      platform.platformBrightnessTestValue = Brightness.dark;
      await _openReport(
        tester,
        load: (period, range) async => _snapshot(
          period,
          range,
          count: 0,
          complete: false,
          catalogComplete: period == ReportPeriod.mingguan,
          hasItems: false,
          hasMarginItems: false,
        ),
      );
      const noSales = 'Belum ada item terjual pada periode ini.';
      const noMargin = 'Belum ada item dengan data margin.';
      await tester.scrollUntilVisible(find.text('Item & Margin'), 120);
      await _tap(tester, 'Item & Margin');
      for (final label in [noSales, noMargin]) {
        _expectCardTextContrast(tester, label, const Color(0xFF19232E));
      }
      final warning = AppSemanticColors.dark.warning;
      _expectDecoratedTextContrast(
        tester.element(find.text(_missingCatalogCost)),
        warning.background,
        warning.foreground,
      );
      final periodPicker = find.byTooltip('Pilih periode laporan');
      await tester.scrollUntilVisible(periodPicker, -120);
      await tester.pumpAndSettle();
      await tester.tap(periodPicker);
      await tester.pumpAndSettle();
      await _tap(tester, 'Mingguan');
      await tester.scrollUntilVisible(find.text(noMargin), 120);
      expect(find.text(noSales), findsOneWidget);
      expect(find.text(noMargin), findsOneWidget);
      expect(find.text(_missingCatalogCost), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('grafik penjualan dan pembayaran mengikuti tema sistem', (
    tester,
  ) async {
    final platform = tester.binding.platformDispatcher;
    addTearDown(platform.clearPlatformBrightnessTestValue);
    platform.platformBrightnessTestValue = Brightness.light;
    await _openReport(tester);
    await tester.tap(find.byTooltip('Pilih periode laporan'));
    await tester.pumpAndSettle();
    await _tap(tester, 'Mingguan');
    await _tap(tester, 'Tren & Pembayaran');

    final chart = find.byType(LineChart);
    final card = find.byType(SalesTrendCard);
    final paymentBars = find.byType(LinearProgressIndicator);
    for (final brightness in [Brightness.light, Brightness.dark]) {
      platform.platformBrightnessTestValue = brightness;
      await tester.pumpAndSettle();
      final style = LaporanStyle.of(tester.element(card));
      final data = tester.widget<LineChart>(chart).data;
      final comparison = find.widgetWithText(ChoiceChip, 'Perbandingan');
      expect(
        tester.getRect(comparison).right,
        closeTo(tester.getRect(chart).right - 2, .1),
      );
      final line = data.lineBarsData.single;
      expect(line.color, style.accent);
      expect(data.gridData.getDrawingHorizontalLine(0).color, style.divider);
      final tooltip = data.lineTouchData.touchTooltipData;
      final spot = LineBarSpot(line, 0, line.spots.first);
      final item = tooltip.getTooltipItems([spot]).single!;
      expect(item.text, CurrencyFormatter.format(42000));
      _expectContrast(item.textStyle.color!, tooltip.getTooltipColor(spot));
      _expectContrast(
        tester.widget<Text>(find.text('12.00')).style!.color!,
        style.surface,
      );

      await tester.ensureVisible(find.text('Tunai'));
      await tester.pumpAndSettle();
      expect(find.text('QRIS'), findsOneWidget);
      expect(find.text('Tunai'), findsOneWidget);
      expect(find.text(CurrencyFormatter.format(6864000)), findsOneWidget);
      expect(find.text('55%'), findsOneWidget);
      expect(find.text(CurrencyFormatter.format(5616000)), findsOneWidget);
      expect(find.text('45%'), findsOneWidget);
      expect(
        tester.getRect(find.text('55%')).right,
        closeTo(tester.getRect(paymentBars.at(0)).right, .1),
      );
      expect(
        tester.getRect(find.text('45%')).right,
        closeTo(tester.getRect(paymentBars.at(1)).right, .1),
      );
      expect(
        tester.widget<LinearProgressIndicator>(paymentBars.at(0)).color,
        style.accent,
      );
      expect(
        tester.widget<LinearProgressIndicator>(paymentBars.at(1)).color,
        style.outline,
      );
    }

    platform.platformBrightnessTestValue = Brightness.light;
    await tester.pumpAndSettle();
    await _tap(tester, 'Perbandingan');
    final plot = find
        .descendant(
          of: card,
          matching: find.byWidgetPredicate(
            (widget) => widget is CustomPaint && widget.painter != null,
          ),
        )
        .first;
    await tester.ensureVisible(plot);
    await tester.pumpAndSettle();
    await tester.tapAt(tester.getTopLeft(plot) + const Offset(55, 70));
    await tester.pumpAndSettle();
    final scroll = tester.state<ScrollableState>(find.byType(Scrollable).first);
    final offset = scroll.position.pixels;
    final lightPainter = tester.widget<CustomPaint>(plot).painter!;
    for (final brightness in [Brightness.dark, Brightness.light]) {
      platform.platformBrightnessTestValue = brightness;
      await tester.pumpAndSettle();
      final style = LaporanStyle.of(tester.element(card));
      final painter = tester.widget<CustomPaint>(plot).painter!;
      expect(
        painter.shouldRepaint(lightPainter),
        brightness == Brightness.dark,
      );
      expect(scroll.position.pixels, closeTo(offset, .1));
      expect(tester.widget<SalesTrendCard>(card).period, ReportPeriod.mingguan);
      expect(find.text('Perbandingan Transaksi'), findsOneWidget);
      expect(find.text('12.00 · 2 transaksi'), findsOneWidget);
      for (final label in [
        'Naik',
        'Turun',
        'Buka',
        'Tertinggi',
        'Terendah',
        'Tutup',
      ]) {
        _expectContrast(
          tester.widget<Text>(find.text(label)).style!.color!,
          style.surface,
        );
      }
      expect(find.text(CurrencyFormatter.format(46000)), findsOneWidget);
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('periode dengan transaksi bisa tidak memiliki pembayaran', (
    tester,
  ) async {
    final platform = tester.binding.platformDispatcher;
    addTearDown(platform.clearPlatformBrightnessTestValue);
    platform.platformBrightnessTestValue = Brightness.light;
    await _openReport(
      tester,
      load: (period, range) async =>
          _snapshot(period, range, payments: const {'Tunai': 0, 'QRIS': 0}),
    );
    await _tap(tester, 'Tren & Pembayaran');
    final empty = find.text('Belum ada pembayaran pada periode ini.');
    await tester.ensureVisible(empty);
    await tester.pumpAndSettle();
    for (final brightness in [Brightness.light, Brightness.dark]) {
      platform.platformBrightnessTestValue = brightness;
      await tester.pumpAndSettle();
      final style = LaporanStyle.of(tester.element(empty));
      _expectContrast(tester.widget<Text>(empty).style!.color!, style.surface);
      expect(find.byType(LinearProgressIndicator), findsNothing);
      expect(find.byType(LineChart), findsOneWidget);
    }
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

  testWidgets(
    'judul kalender menampilkan kedua tanggal lintas tahun di 360 dp',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(360, 640);
      addTearDown(tester.view.reset);
      final platform = tester.binding.platformDispatcher;
      addTearDown(platform.clearPlatformBrightnessTestValue);
      final start = DateTime(2026, 12, 25);
      final end = DateTime(2027, 1, 1);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          darkTheme: AppTheme.dark(),
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => showPujanggaDateRangePicker(
                  context: context,
                  firstDate: DateTime(2026),
                  lastDate: DateTime(2027, 2),
                  initialDateRange: DateTimeRange(start: start, end: end),
                ),
                child: const Text('Buka kalender'),
              ),
            ),
          ),
        ),
      );
      await _tap(tester, 'Buka kalender');
      final picker = find.byType(DateRangePickerDialog);
      final localizations = MaterialLocalizations.of(tester.element(picker));
      for (final mode in [Brightness.light, Brightness.dark]) {
        platform.platformBrightnessTestValue = mode;
        await tester.pumpAndSettle();
        for (final date in [start, end]) {
          final text = find.text(localizations.formatShortDate(date));
          final paragraph = tester.renderObject<RenderParagraph>(text);
          expect(paragraph.didExceedMaxLines, isFalse);
        }
        expect(tester.takeException(), isNull);
      }
      await _tap(tester, 'Simpan');
      expect(picker, findsNothing);
    },
  );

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

const _missingCatalogCost =
    'Sebagian item katalog belum memiliki harga modal atau biaya dasar.';

void _expectDecoratedTextContrast(
  Element element,
  Color background,
  Color foreground,
) {
  final decoration =
      element.findAncestorWidgetOfExactType<DecoratedBox>()!.decoration
          as BoxDecoration;
  expect(decoration.color, background);
  expect((element.widget as Text).style?.color, foreground);
  _expectContrast(foreground, background);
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
  Future<List<EmployeeReportSummary>> Function((DateTime, DateTime))?
  loadEmployees,
  bool settle = true,
  bool hasEmployees = true,
  Future<CapitalMetrics> Function()? loadCapital,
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
          (_) =>
              loadCapital?.call() ??
              Future.value(
                const CapitalMetrics(
                  initialCapital: 1000000,
                  currentCash: 840000,
                  currentStockValue: 400000,
                  historicalCapitals: [1000000, 1240000],
                ),
              ),
        ),
        employeeReportProvider.overrideWith(
          (_, range) async =>
              loadEmployees?.call(range) ??
              [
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
  bool? catalogComplete,
  bool hasItems = true,
  bool hasMarginItems = true,
  double expenses = 1500000,
  Map<String, double> payments = const {
    'Tunai': .45,
    'QRIS': .55,
    'Transfer': 0,
  },
}) => SalesReportSnapshot(
  period: period,
  start: range.start,
  endExclusive: range.endExclusive,
  revenue: count == 0 ? 0 : 12480000,
  transactionCount: count,
  topPaymentMethod: 'QRIS',
  itemSummaries: [
    if (hasItems) ...const [
      ItemSalesSummary(
        itemId: '1',
        itemName: 'Item dengan omzet terbesar',
        itemType: 'barang',
        quantitySold: 8.5,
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
  ],
  paymentMethodBreakdown: payments,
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
    SalesCandlePoint(
      bucketIndex: 1,
      label: '13.00',
      open: 47000,
      high: 48000,
      low: 44000,
      close: 45000,
      transactionCount: 1,
    ),
  ],
  margin: 4620000,
  totalExpenses: expenses,
  commissionExpenses: 200000,
  marginIsComplete: complete,
  catalogMarginIsComplete: catalogComplete ?? complete,
  topMarginItems: [
    if (hasMarginItems) ...const [
      MarginItemSummary(
        name: 'Item dengan margin terbesar',
        itemType: 'barang',
        marginPercent: 70,
        sellingPrice: 250000,
      ),
      MarginItemSummary(
        name: 'Paket Cuci dan Blow',
        itemType: 'jasa',
        marginPercent: 62.5,
        sellingPrice: 80000,
      ),
    ],
  ],
);
