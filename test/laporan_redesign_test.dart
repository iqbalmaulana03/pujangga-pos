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
      expect(find.text('Margin kotor'), findsNothing);
      expect(find.text('Perbandingan'), findsNothing);

      await _tap(tester, 'Rincian laba');
      await _tap(tester, 'Tren & Pembayaran');
      expect(find.text('Margin kotor'), findsOneWidget);
      await _tap(tester, 'Perbandingan');
      expect(find.text('Perbandingan Transaksi'), findsOneWidget);
      expect(find.text('Metode Pembayaran'), findsOneWidget);

      await _tap(tester, 'Item & Margin');
      expect(find.text('Tren Omzet'), findsNothing);
      expect(find.text('Perbandingan Transaksi'), findsNothing);
      expect(find.text('Margin kotor'), findsOneWidget);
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
      expect(find.text(CurrencyFormatter.format(1500000)), findsOneWidget);
      await _tap(tester, 'Lihat Rincian Pengeluaran');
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
    final activePicker = tester.widget<DateRangePickerDialog>(picker);
    final today = activePicker.currentDate;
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
  totalExpenses: 1500000,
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
