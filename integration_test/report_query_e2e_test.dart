import 'dart:io';

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:go_router/go_router.dart';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';
import 'package:pujangga_pos/app/app.dart';
import 'package:pujangga_pos/core/database/app_database.dart';
import 'package:pujangga_pos/core/services/app_startup_service.dart';
import 'package:pujangga_pos/core/utils/app_date_formatting.dart';
import 'package:pujangga_pos/core/utils/currency_formatter.dart';
import 'package:pujangga_pos/features/laporan/domain/entities/report_period.dart';
import 'package:pujangga_pos/features/laporan/presentation/controllers/laporan_controller.dart';
import 'package:pujangga_pos/features/laporan/presentation/pages/laporan_page.dart';
import 'package:pujangga_pos/features/pengeluaran/data/repositories/expense_repository.dart';
import 'package:pujangga_pos/features/pengeluaran/presentation/pages/pengeluaran_page.dart';
import 'package:pujangga_pos/features/riwayat/presentation/pages/riwayat_page.dart';
import 'package:pujangga_pos/features/transaksi/presentation/pages/transaksi_page.dart';

class _ReportTestDatabase extends AppDatabase {
  _ReportTestDatabase(this.file);

  final String file;

  @override
  Future<String> databasePath() async => file;
}

const _darkE2e = bool.fromEnvironment('PUJANGGA_REPORT_DARK_E2E');
const _adbE2e = bool.fromEnvironment('PUJANGGA_REPORT_ADB_E2E');

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'Laporan ringkas menampilkan data SQLite dan navigasi pada Android 360 dp',
    (tester) async {
      initializeAppDateFormatting();
      CurrencyFormatter.configure(currencyCode: 'IDR', currencySymbol: 'Rp');
      final cache = await getTemporaryDirectory();
      expect(cache.path, contains('/com.pujanggapos.pujangga_pos.pr94e2e/'));
      final temporary = await cache.createTemp('report-query-');
      final screenshots = Directory(
        path.join(cache.path, 'issue165-screenshots'),
      );
      await screenshots.create();
      final database = _ReportTestDatabase(
        path.join(temporary.path, 'report.db'),
      );
      addTearDown(() async {
        await database.reset();
        await temporary.delete();
      });
      expect(path.isWithin(cache.path, await database.databasePath()), isTrue);
      final db = await database.database();
      expect(
        (await db.rawQuery('PRAGMA database_list')).single['file'],
        database.file,
      );
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final stamp = today.toIso8601String();

      final batch = db.batch();
      batch.insert('business_profile', {
        'business_name': 'Kedai Uji',
        'business_type': 'Kedai kopi',
        'modal_awal_usaha': 100000,
        'created_at': stamp,
        'updated_at': stamp,
      });
      for (final (id, name, price, cost) in [
        (1, 'Kopi Uji', 5000, 1500),
        (2, 'Paket Uji', 25000, 8000),
      ]) {
        batch.insert('items', {
          'id': id,
          'name': name,
          'item_type': 'product',
          'sale_price': price,
          'harga_modal': cost,
          'stock_qty': 20,
          'created_at': stamp,
          'updated_at': stamp,
        });
      }
      for (final (id, name) in [(1, 'Nama saat ini'), (2, 'Tanpa Penjualan')]) {
        batch.insert('employees', {
          'id': id,
          'name': name,
          'compensation_type': 'commission',
          'effective_from': stamp,
          'created_at': stamp,
          'updated_at': stamp,
        });
      }
      for (final (id, date, amount, status) in [
        (1, today, 10000, 'completed'),
        (2, today, 25000, 'completed'),
        (3, today, 50000, 'voided'),
      ]) {
        final timestamp = date.toIso8601String();
        batch.insert('sales_transactions', {
          'id': id,
          'invoice_no': 'QA102-$id',
          'transaction_date': timestamp,
          'subtotal_amount': amount,
          'total_amount': amount,
          'payment_method': id == 2 ? 'qris' : 'cash',
          'employee_id': 1,
          'employee_name_snapshot': 'Nama Historis',
          'status': status,
          'created_at': timestamp,
          'updated_at': timestamp,
        });
      }
      for (final (transaction, item, name, price, qty, cost) in [
        (1, 1, 'Kopi Uji', 5000, 2, 1500),
        (2, 2, 'Paket Uji', 25000, 1, 8000),
      ]) {
        batch.insert('sales_transaction_items', {
          'transaction_id': transaction,
          'item_id': item,
          'item_name_snapshot': name,
          'item_type_snapshot': 'product',
          'price_snapshot': price,
          'qty': qty,
          'line_subtotal': price * qty,
          'line_total': price * qty,
          'cost_price_snapshot': cost,
          'created_at': stamp,
        });
      }
      for (final (employee, amount) in [(1, 1000), (1, 2500), (2, 4000)]) {
        batch.insert('expenses', {
          'employee_id': employee,
          'amount': amount,
          'category': 'Operasional',
          'notes': 'Biaya QA $amount',
          if (amount == 1000) 'source_type': 'commission',
          'expense_date': stamp,
          'created_at': stamp,
          'updated_at': stamp,
        });
      }
      batch.insert('expenses', {
        'amount': 99999,
        'category': 'Operasional',
        'notes': 'Biaya di luar periode',
        'expense_date': DateTime(today.year - 1, 1).toIso8601String(),
        'created_at': stamp,
        'updated_at': stamp,
      });
      await batch.commit(noResult: true);

      final container = ProviderContainer(
        overrides: [appDatabaseProvider.overrideWithValue(database)],
      );
      addTearDown(() {
        container.dispose();
      });
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const PujanggaPosApp(),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(NavigationDestination, 'Laporan'));
      await tester.pumpAndSettle();
      final router = GoRouter.of(tester.element(find.byType(LaporanPage)));

      expect(tester.view.display.size, const Size(720, 1280));
      expect(tester.view.devicePixelRatio, 2);
      final size = MediaQuery.sizeOf(tester.element(find.byType(LaporanPage)));
      expect(size.width, 360);
      expect(size.height, lessThanOrEqualTo(640));
      await binding.convertFlutterSurfaceToImage();
      final initialReport = await container.read(
        salesReportSnapshotProvider.future,
      );
      await container.read(
        employeeReportProvider((
          initialReport.start,
          initialReport.endExclusive,
        )).future,
      );
      await container.read(capitalMetricsProvider.future);
      await tester.pumpAndSettle();
      final reportScroll = find
          .descendant(
            of: find.byType(LaporanPage),
            matching: find.byType(Scrollable),
          )
          .first;
      Future<void> frame(String name, Brightness brightness) async {
        final reportPage = find.byType(LaporanPage);
        await tester.pumpAndSettle();
        debugPrint(
          'E2E165_FRAME_BRIGHTNESS:${Theme.of(tester.element(reportPage)).brightness.name}',
        );
        if (!_adbE2e) {
          final png = await binding.takeScreenshot(name);
          await File(path.join(screenshots.path, '$name.png')).writeAsBytes(png);
          return;
        }
        debugPrint('E2E165_THEME:${brightness.name}');
        final pending = File(path.join(cache.path, 'issue165_pending_$name'));
        await pending.create();
        addTearDown(() async {
          if (await pending.exists()) await pending.delete();
        });
        debugPrint('E2E165_FRAME:$name');
        final captureDeadline = DateTime.now().add(const Duration(seconds: 45));
        while (await pending.exists() &&
            DateTime.now().isBefore(captureDeadline)) {
          await Future<void>.delayed(const Duration(milliseconds: 150));
          await tester.pump();
        }
        expect(await pending.exists(), isFalse, reason: 'ADB capture $name');
      }

      Future<void> tap(Finder target) async {
        expect(target, findsOneWidget);
        await tester.ensureVisible(target);
        await tester.pumpAndSettle();
        await tester.tap(target);
        await tester.pumpAndSettle();
      }

      Future<void> scrollToReportTop() async {
        tester.state<ScrollableState>(reportScroll).position.jumpTo(0);
        await tester.pumpAndSettle();
      }

      Future<void> selectPeriod(ReportPeriod period) async {
        await tap(find.byTooltip('Pilih periode laporan'));
        await tap(find.text(period.label));
      }

      Future<void> checkReport(ReportPeriod period, int buckets) async {
        await tester.pump();
        final report = await container.read(salesReportSnapshotProvider.future);
        await container.read(
          employeeReportProvider((report.start, report.endExclusive)).future,
        );
        await tester.pumpAndSettle();
        expect(report.period, period);
        expect(report.revenue, 35000);
        expect(report.averageTransactionValue, 17500);
        expect(report.margin, 24000);
        expect(report.commissionExpenses, 1000);
        expect(report.totalExpenses, 7500);
        expect(report.netProfit, 16500);
        final candle = report.salesCandles.single;
        expect(candle.open, 10000);
        expect(candle.high, 25000);
        expect(candle.low, 10000);
        expect(candle.close, 25000);
        expect(candle.transactionCount, 2);
        final chart = find.byType(LineChart);
        await tester.ensureVisible(chart);
        await tester.pumpAndSettle();
        final plotted = tester.widget<LineChart>(chart);
        final spots = plotted.data.lineBarsData.first.spots;
        expect(spots, hasLength(buckets));
        expect(spots[candle.bucketIndex].y, 35000);
        expect(spots.where((spot) => spot.y == 0), hasLength(buckets - 1));
      }

      final nav = find.byType(NavigationBar);
      final header = find.descendant(
        of: find.byType(AppBar),
        matching: find.text('Laporan'),
      );
      final navTop = tester.getTopLeft(nav).dy;
      final headerTop = tester.getTopLeft(header).dy;
      expect(tester.widget<NavigationBar>(nav).destinations, hasLength(5));
      expect(tester.widget<NavigationBar>(nav).selectedIndex, 4);
      expect(find.text('Transaksi selesai').hitTestable(), findsOneWidget);
      expect(find.text('Rata-rata Transaksi').hitTestable(), findsOneWidget);
      expect(
        find.text(CurrencyFormatter.format(35000)).hitTestable(),
        findsOneWidget,
      );
      expect(
        find.text(CurrencyFormatter.format(16500)).hitTestable(),
        findsOneWidget,
      );
      expect(find.text('Margin Kotor'), findsNothing);
      expect(find.byType(LineChart), findsNothing);
      expect(find.text('Item Terlaris'), findsNothing);
      expect(find.text('Kumulatif'), findsNothing);
      expect(find.text('Nama Historis'), findsNothing);
      final expectedBrightness = _darkE2e ? Brightness.dark : Brightness.light;
      final themeLabel = _darkE2e ? 'dark' : 'light';
      await frame('01-report-closed-$themeLabel', expectedBrightness);

      await tap(find.text('Tren & Pembayaran'));
      await checkReport(ReportPeriod.harian, 24);
      await Scrollable.ensureVisible(
        tester.element(find.text('Tren & Pembayaran')),
      );
      await tester.pumpAndSettle();
      expect(find.text('Tren Omzet').hitTestable(), findsOneWidget);
      await frame('02-report-open-$themeLabel', expectedBrightness);
      for (final (period, buckets) in [
        (ReportPeriod.mingguan, 7),
        (ReportPeriod.bulanan, DateTime(today.year, today.month + 1, 0).day),
        (ReportPeriod.tahunan, 12),
      ]) {
        await scrollToReportTop();
        await selectPeriod(period);
        await checkReport(period, buckets);
      }

      await scrollToReportTop();
      await selectPeriod(ReportPeriod.kustom);
      expect(find.byType(DateRangePickerDialog), findsOneWidget);
      router.pop();
      await tester.pumpAndSettle();
      expect(
        container.read(selectedReportPeriodProvider),
        ReportPeriod.tahunan,
      );
      await selectPeriod(ReportPeriod.kustom);
      await tap(find.text('Save'));
      await checkReport(ReportPeriod.kustom, 8);

      await tap(find.text('Perbandingan'));
      expect(find.text('Perbandingan Transaksi'), findsOneWidget);
      expect(find.text('Tertinggi'), findsOneWidget);
      expect(find.text('Terendah'), findsOneWidget);

      await tap(find.text('Item & Margin'));
      expect(find.text('Perbandingan Transaksi'), findsNothing);
      final highestQuantity = find.text('1. Kopi Uji').first;
      final secondQuantity = find.text('2. Paket Uji').first;
      final marginTitle = find.text('Item Margin Tertinggi');
      expect(
        tester.getTopLeft(highestQuantity).dy,
        lessThan(tester.getTopLeft(secondQuantity).dy),
      );
      expect(
        tester.getTopLeft(secondQuantity).dy,
        lessThan(tester.getTopLeft(marginTitle).dy),
      );
      await tap(find.text('Modal Usaha'));
      expect(find.text('Item Terlaris'), findsNothing);
      expect(find.text('Kumulatif'), findsOneWidget);
      expect(find.text('Pertumbuhan Kapital'), findsOneWidget);
      await tap(find.text('Kinerja Karyawan'));
      expect(find.text('Kumulatif'), findsNothing);
      expect(find.text('Nama Historis'), findsOneWidget);
      expect(find.text('Nama saat ini'), findsNothing);
      expect(find.text('Tanpa Penjualan'), findsOneWidget);
      expect(
        find.text('2 transaksi · Rp35.000\nRp3.500 biaya'),
        findsOneWidget,
      );
      await tester.ensureVisible(find.text('Tanpa Penjualan'));
      await tester.pumpAndSettle();
      expect(find.text('Tanpa Penjualan').hitTestable(), findsOneWidget);
      expect(tester.getTopLeft(nav).dy, navTop);
      expect(tester.getTopLeft(header).dy, headerTop);
      expect(tester.takeException(), isNull);

      await scrollToReportTop();
      await tap(find.text('Rincian laba'));
      expect(find.text('Margin Kotor'), findsOneWidget);
      expect(find.text(CurrencyFormatter.format(24000)), findsOneWidget);
      expect(find.text('Pengeluaran (termasuk komisi)'), findsOneWidget);
      expect(find.text(CurrencyFormatter.format(-7500)), findsOneWidget);
      expect(find.text('Nama Historis'), findsOneWidget);
      await tap(find.text('Rincian Pengeluaran'));
      expect(find.byType(PengeluaranPage), findsOneWidget);
      final expensePage = tester.widget<PengeluaranPage>(
        find.byType(PengeluaranPage),
      );
      await container.read(
        expenseEntriesProvider((expensePage.start!, expensePage.end!)).future,
      );
      await tester.pumpAndSettle();
      expect(find.text('Biaya di luar periode'), findsNothing);
      expect(find.text('Biaya QA 2500'), findsOneWidget);
      router.pop();
      await tester.pumpAndSettle();

      await scrollToReportTop();
      await tap(find.text('Lihat Riwayat Transaksi'));
      expect(find.byType(RiwayatPage), findsOneWidget);
      final invoice = find.text('QA102-2');
      for (
        var attempt = 0;
        attempt < 40 && invoice.evaluate().isEmpty;
        attempt++
      ) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(invoice, findsOneWidget);
      router.pop();
      await tester.pumpAndSettle();
      await tap(find.widgetWithText(NavigationDestination, 'Transaksi'));
      expect(find.byType(TransaksiPage), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
}
