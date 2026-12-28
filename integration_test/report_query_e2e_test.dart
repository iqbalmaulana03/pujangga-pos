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
import 'package:pujangga_pos/features/laporan/presentation/widgets/sales_trend_card.dart';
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
const _trendsE2e = bool.fromEnvironment('PUJANGGA_REPORT_TRENDS_E2E');
const _itemsE2e = bool.fromEnvironment('PUJANGGA_REPORT_ITEMS_E2E');
const _capitalE2e = bool.fromEnvironment('PUJANGGA_REPORT_CAPITAL_E2E');
const _employeesE2e = bool.fromEnvironment('PUJANGGA_REPORT_EMPLOYEES_E2E');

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
      final yesterday = DateTime(now.year, now.month, now.day - 1);
      final stamp = today.toIso8601String();

      final batch = db.batch();
      batch.insert('business_profile', {
        'business_name': 'Kedai Uji',
        'business_type': 'Kedai kopi',
        'modal_awal_usaha': 100000,
        'created_at': stamp,
        'updated_at': stamp,
      });
      if (_capitalE2e) {
        for (final (daysAgo, amount) in [(3, 80000), (2, 90000), (1, 100000)]) {
          batch.insert('capital_history', {
            'amount': amount,
            'created_at': today
                .subtract(Duration(days: daysAgo))
                .toIso8601String(),
          });
        }
      }
      for (final (id, name, price, cost) in [
        (1, 'Kopi Uji', 5000, 1500),
        (2, 'Paket Uji', 25000, 8000),
      ]) {
        final service = _itemsE2e && id == 2;
        batch.insert('items', {
          'id': id,
          'name': name,
          'item_type': service ? 'service' : 'product',
          'sale_price': price,
          if (service) 'biaya_dasar': cost else 'harga_modal': cost,
          'stock_qty': 20,
          'created_at': stamp,
          'updated_at': stamp,
        });
      }
      if (_itemsE2e) {
        batch.insert('items', {
          'id': 3,
          'name': 'Barang Uji Tanpa Modal',
          'item_type': 'product',
          'sale_price': 15000,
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
        (
          1,
          _trendsE2e ? today.add(const Duration(hours: 9)) : today,
          _itemsE2e ? 12500 : 10000,
          'completed',
        ),
        (
          2,
          _trendsE2e ? today.add(const Duration(hours: 12)) : today,
          25000,
          'completed',
        ),
        (3, today, 50000, 'voided'),
        if (_trendsE2e) (4, yesterday, 0, 'completed'),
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
        (1, 1, 'Kopi Uji', 5000, _itemsE2e ? 2.5 : 2.0, 1500),
        (2, 2, 'Paket Uji', 25000, 1, 8000),
      ]) {
        batch.insert('sales_transaction_items', {
          'transaction_id': transaction,
          'item_id': item,
          'item_name_snapshot': name,
          'item_type_snapshot': _itemsE2e && item == 2 ? 'service' : 'product',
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
      if (!_capitalE2e) {
        batch.insert('expenses', {
          'amount': 99999,
          'category': 'Operasional',
          'notes': 'Biaya di luar periode',
          'expense_date': DateTime(today.year - 1, 1).toIso8601String(),
          'created_at': stamp,
          'updated_at': stamp,
        });
      }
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
      if (!_adbE2e) await binding.convertFlutterSurfaceToImage();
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
        if (_trendsE2e || _itemsE2e || _capitalE2e || _employeesE2e) {
          expect(Theme.of(tester.element(reportPage)).brightness, brightness);
        }
        debugPrint(
          'E2E165_FRAME_BRIGHTNESS:${Theme.of(tester.element(reportPage)).brightness.name}',
        );
        if (!_adbE2e) {
          final png = await binding.takeScreenshot(name);
          await File(path.join(screenshots.path, '$name.png'))
              .writeAsBytes(png);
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

      Future<void> switchTheme(Brightness brightness) async {
        debugPrint('E2E_REPORT_SET_NIGHT:${brightness.name}');
        final page = find.byType(LaporanPage);
        final deadline = DateTime.now().add(const Duration(seconds: 30));
        while (DateTime.now().isBefore(deadline)) {
          await Future<void>.delayed(const Duration(milliseconds: 150));
          await tester.pumpAndSettle();
          if (Theme.of(tester.element(page)).brightness == brightness) return;
        }
        fail('ADB did not set Android to ${brightness.name}');
      }

      if (_employeesE2e) {
        expect(_adbE2e, isTrue);
        await selectPeriod(ReportPeriod.mingguan);
        final report = await container.read(salesReportSnapshotProvider.future);
        final employees = employeeReportProvider((
          report.start,
          report.endExclusive,
        ));
        await container.read(employees.future);
        await tester.pumpAndSettle();

        final topic = find.text('Kinerja Karyawan');
        await tester.scrollUntilVisible(topic, 120, scrollable: reportScroll);
        await tester.pumpAndSettle();
        expect(find.text('2 staf'), findsOneWidget);
        expect(find.text('Nama Historis'), findsNothing);
        await tap(topic);
        await Scrollable.ensureVisible(tester.element(topic), alignment: 0);
        await tester.pumpAndSettle();

        final page = tester.state(find.byType(LaporanPage));
        final scroll = tester.state<ScrollableState>(reportScroll).position;
        final offset = scroll.pixels;
        final reportRoute = router.state.uri;
        final total = find.text('Total');
        for (final (brightness, name) in [
          (Brightness.light, 'employees-light'),
          (Brightness.dark, 'employees-dark'),
          (Brightness.light, 'employees-light-restored'),
        ]) {
          await switchTheme(brightness);
          expect(tester.state(find.byType(LaporanPage)), same(page));
          expect(router.state.uri, reportRoute);
          expect(scroll.pixels, closeTo(offset, .1));
          expect(
            container.read(selectedReportPeriodProvider),
            ReportPeriod.mingguan,
          );
          for (final label in [
            'Kinerja Karyawan',
            '2 staf',
            'Nama Historis',
            'Tanpa Penjualan',
            '2 transaksi · Rp35.000\nRp3.500 biaya',
            '0 transaksi · Rp0\nRp4.000 biaya',
            'Total',
            '2 transaksi · Rp35.000',
          ]) {
            expect(
              find.text(label).hitTestable(),
              findsOneWidget,
              reason: label,
            );
          }
          expect(find.text('Nama saat ini'), findsNothing);
          expect(
            tester.getBottomRight(total).dy,
            lessThan(tester.getTopLeft(find.byType(NavigationBar)).dy),
          );
          await frame(name, brightness);
        }

        await db.transaction((txn) async {
          await txn.update('sales_transactions', {'employee_id': null});
          await txn.update('expenses', {'employee_id': null});
          await txn.delete('employees');
        });
        container.invalidate(employees);
        expect(await container.read(employees.future), isEmpty);
        expect(report.hasTransactions, isTrue);
        await tester.pumpAndSettle();
        for (final brightness in [Brightness.light, Brightness.dark]) {
          await switchTheme(brightness);
          expect(find.text('Modal Usaha').hitTestable(), findsOneWidget);
          expect(topic, findsNothing);
          expect(find.text('2 staf'), findsNothing);
          expect(total, findsNothing);
          await frame('employees-empty-${brightness.name}', brightness);
        }
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
        return;
      }

      if (_capitalE2e) {
        expect(_adbE2e, isTrue);
        await selectPeriod(ReportPeriod.mingguan);
        await container.read(salesReportSnapshotProvider.future);
        await tester.pumpAndSettle();
        final topic = find.text('Modal Usaha');
        await tester.scrollUntilVisible(topic, 120, scrollable: reportScroll);
        await tap(topic);

        final chart = find.byType(LineChart);
        final scroll = tester.state<ScrollableState>(reportScroll).position;
        final page = tester.state(find.byType(LaporanPage));
        final navigation = find.byType(NavigationBar);

        Future<void> checkValues({
          required String roi,
          required String growth,
          required String current,
          required double last,
        }) async {
          await Scrollable.ensureVisible(tester.element(topic), alignment: 0);
          await tester.pumpAndSettle();
          for (final label in [
            'ROI $roi',
            'Kumulatif',
            'Pengembalian Modal (ROI)',
            roi,
            'Pertumbuhan Kapital',
            growth,
            'Modal Tercatat',
            'Rp100.000',
            'Nilai Modal Saat Ini (Kas + Stok)',
            current,
            'Riwayat Pertumbuhan Kapital',
            'Awal',
            'Skrg',
          ]) {
            expect(
              find.text(label).hitTestable(),
              findsOneWidget,
              reason: label,
            );
          }
          final bounds = tester.getRect(chart);
          expect(bounds.bottom, lessThan(tester.getTopLeft(navigation).dy));
          expect(bounds.left, greaterThanOrEqualTo(0));
          expect(bounds.right, lessThanOrEqualTo(360));
          final data = tester.widget<LineChart>(chart).data;
          final line = data.lineBarsData.single;
          expect(line.spots.map((spot) => spot.y), [
            80000,
            90000,
            100000,
            last,
          ]);
          expect(data.minY, lessThan(last));
          expect(data.maxY, greaterThan(last));
          final tooltip = data.lineTouchData.touchTooltipData.getTooltipItems([
            LineBarSpot(line, 0, line.spots.last),
          ]).single!;
          expect(tooltip.text, current);
          expect(tooltip.textStyle.fontFamily, 'Geist');
          expect(tooltip.textStyle.fontSize, 12);
        }

        await checkValues(
          roi: '16,5%',
          growth: '+Rp16.500',
          current: 'Rp116.500',
          last: 116500,
        );
        final offset = scroll.pixels;
        for (final (brightness, name) in [
          (Brightness.light, 'capital-positive-light'),
          (Brightness.dark, 'capital-positive-dark'),
          (Brightness.light, 'capital-positive-light-restored'),
        ]) {
          await switchTheme(brightness);
          expect(tester.state(find.byType(LaporanPage)), same(page));
          expect(scroll.pixels, closeTo(offset, .1));
          expect(
            container.read(selectedReportPeriodProvider),
            ReportPeriod.mingguan,
          );
          await checkValues(
            roi: '16,5%',
            growth: '+Rp16.500',
            current: 'Rp116.500',
            last: 116500,
          );
          await frame(name, brightness);
        }

        await db.insert('expenses', {
          'amount': 130000,
          'category': 'Operasional',
          'notes': 'Biaya uji modal',
          'expense_date': stamp,
          'created_at': stamp,
          'updated_at': stamp,
        });
        container.invalidate(capitalMetricsProvider);
        await container.read(capitalMetricsProvider.future);
        await tester.pumpAndSettle();
        for (final brightness in [Brightness.light, Brightness.dark]) {
          await switchTheme(brightness);
          await checkValues(
            roi: '-113,5%',
            growth: CurrencyFormatter.format(-113500),
            current: CurrencyFormatter.format(-13500),
            last: -13500,
          );
          await frame('capital-negative-${brightness.name}', brightness);
        }

        await db.transaction((txn) async {
          for (final table in [
            'sales_transaction_items',
            'sales_transactions',
            'expenses',
            'capital_history',
            'items',
          ]) {
            await txn.delete(table);
          }
          await txn.update('business_profile', {'modal_awal_usaha': 0});
        });
        container.invalidate(salesReportSnapshotByPeriodProvider);
        container.invalidate(employeeReportProvider);
        container.invalidate(capitalMetricsProvider);
        final emptyReport = await container.read(
          salesReportSnapshotProvider.future,
        );
        expect(emptyReport.hasTransactions, isFalse);
        await container.read(capitalMetricsProvider.future);
        await tester.pumpAndSettle();
        for (final brightness in [Brightness.dark, Brightness.light]) {
          await switchTheme(brightness);
          final empty = find.text('Belum ada data modal');
          await tester.ensureVisible(empty);
          await tester.pumpAndSettle();
          expect(empty.hitTestable(), findsOneWidget);
          expect(find.text('ROI 0,0%'), findsNothing);
          expect(chart, findsNothing);
          await frame('capital-empty-${brightness.name}', brightness);
        }
        expect(tester.takeException(), isNull);
        return;
      }

      if (_itemsE2e) {
        expect(_adbE2e, isTrue);
        await selectPeriod(ReportPeriod.mingguan);
        await container.read(salesReportSnapshotProvider.future);
        await tester.pumpAndSettle();
        final topic = find.text('Item & Margin');
        await tester.scrollUntilVisible(topic, 120, scrollable: reportScroll);
        await tap(topic);

        const warning =
            'Sebagian item katalog belum memiliki harga modal atau biaya dasar.';
        final warningText = find.text(warning);
        await Scrollable.ensureVisible(
          tester.element(warningText),
          alignment: 1,
        );
        await tester.pumpAndSettle();
        final scroll = tester.state<ScrollableState>(reportScroll).position;
        final offset = scroll.pixels;
        final page = tester.state(find.byType(LaporanPage));
        final report = await container.read(salesReportSnapshotProvider.future);
        expect(report.period, ReportPeriod.mingguan);
        expect(report.catalogMarginIsComplete, isFalse);
        expect(report.marginIsComplete, isTrue);
        expect(report.topMarginItems.map((item) => item.itemType), [
          'barang',
          'jasa',
        ]);

        for (final (brightness, name) in [
          (Brightness.light, 'items-light'),
          (Brightness.dark, 'items-dark'),
          (Brightness.light, 'items-light-restored'),
        ]) {
          await switchTheme(brightness);
          expect(tester.state(find.byType(LaporanPage)), same(page));
          expect(scroll.pixels, closeTo(offset, .1));
          expect(
            container.read(selectedReportPeriodProvider),
            ReportPeriod.mingguan,
          );
          for (final label in [
            'Item Terlaris',
            'Produk Margin Tertinggi',
            '1 terjual',
            'Margin 70.0%',
            'Margin 68.0%',
            warning,
          ]) {
            expect(find.text(label).hitTestable(), findsOneWidget);
          }
          expect(find.text('1').hitTestable(), findsNWidgets(2));
          expect(find.text('2').hitTestable(), findsNWidgets(2));
          expect(find.text('Kopi Uji').hitTestable(), findsNWidgets(2));
          expect(find.text('Paket Uji').hitTestable(), findsNWidgets(2));
          expect(find.text('2,5 terjual').hitTestable(), findsWidgets);
          expect(find.text('Barang Uji Tanpa Modal'), findsNothing);
          expect(
            tester.getTopLeft(find.text('Kopi Uji').first).dy,
            lessThan(tester.getTopLeft(find.text('Paket Uji').first).dy),
          );
          await frame(name, brightness);
        }

        // Use the same isolated SQLite database for the empty report state.
        await db.transaction((txn) async {
          await txn.delete('sales_transaction_items');
          await txn.delete('sales_transactions');
          await txn.update('items', {'is_active': 0}, where: 'id IN (1, 2)');
        });
        await scrollToReportTop();
        await tester.fling(reportScroll, const Offset(0, 360), 800);
        await tester.pumpAndSettle();
        final emptyReport = await container.read(
          salesReportSnapshotProvider.future,
        );
        expect(emptyReport.itemSummaries, isEmpty);
        expect(emptyReport.topMarginItems, isEmpty);
        expect(emptyReport.catalogMarginIsComplete, isFalse);
        await tester.pumpAndSettle();
        const emptySales = 'Belum ada item terjual pada periode ini.';
        const emptyMargin = 'Belum ada item dengan data margin.';
        await tester.scrollUntilVisible(
          warningText,
          120,
          scrollable: reportScroll,
        );
        await Scrollable.ensureVisible(
          tester.element(warningText),
          alignment: 1,
        );
        await tester.pumpAndSettle();
        for (final brightness in [Brightness.light, Brightness.dark]) {
          await switchTheme(brightness);
          for (final label in [emptySales, emptyMargin, warning]) {
            expect(find.text(label).hitTestable(), findsOneWidget);
          }
          expect(find.text('1').hitTestable(), findsNothing);
          await frame('items-empty-${brightness.name}', brightness);
        }
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
        return;
      }

      if (_trendsE2e) {
        expect(_adbE2e, isTrue);
        await tap(find.text('Tren & Pembayaran'));
        final card = find.byType(SalesTrendCard);
        final chart = find.byType(LineChart);
        final payments = find.byType(LinearProgressIndicator);

        Future<void> checkTrendAndPayments(Brightness brightness) async {
          await Scrollable.ensureVisible(
            tester.element(payments.last),
            alignment: 1,
          );
          await tester.pumpAndSettle();
          final chartData = tester.widget<LineChart>(chart).data;
          final spots = chartData.lineBarsData.single.spots;
          expect(spots[9].y, 10000);
          expect(spots[12].y, 25000);
          expect(tester.widget<Text>(find.text('10')).style!.color, isNotNull);
          for (final label in [
            'QRIS',
            'Tunai',
            'Rp25.000',
            'Rp10.000',
            '71%',
            '29%',
          ]) {
            expect(find.text(label).hitTestable(), findsOneWidget);
          }
          for (final (index, percentage) in ['71%', '29%'].indexed) {
            expect(
              tester.getRect(find.text(percentage)).right,
              closeTo(tester.getRect(payments.at(index)).right, .1),
            );
          }
          await frame('trend-${brightness.name}', brightness);
        }

        await checkTrendAndPayments(Brightness.light);
        await switchTheme(Brightness.dark);
        await checkTrendAndPayments(Brightness.dark);
        await tap(find.text('Perbandingan'));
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
        final area = tester.getRect(plot);
        final firstCandleX = 52 + (area.width - 60) * 9 / 23;
        await tester.tapAt(area.topLeft + Offset(firstCandleX, 70));
        await tester.pumpAndSettle();
        final firstCandleValues = find.descendant(
          of: card,
          matching: find.text('Rp10.000'),
        );
        await Scrollable.ensureVisible(
          tester.element(firstCandleValues.last),
          alignment: 1,
        );
        await tester.pumpAndSettle();
        final scroll = tester.state<ScrollableState>(reportScroll);
        final offset = scroll.position.pixels;
        for (final brightness in [Brightness.dark, Brightness.light]) {
          if (brightness == Brightness.light) await switchTheme(brightness);
          expect(tester.state<ScrollableState>(reportScroll), same(scroll));
          expect(scroll.position.pixels, closeTo(offset, .1));
          expect(
            container.read(selectedReportPeriodProvider),
            ReportPeriod.harian,
          );
          expect(
            find.text('Perbandingan Transaksi').hitTestable(),
            findsOneWidget,
          );
          expect(find.text('09:00 · 1 transaksi'), findsOneWidget);
          for (final label in [
            'Naik',
            'Turun',
            'Buka',
            'Tertinggi',
            'Terendah',
            'Tutup',
          ]) {
            expect(find.text(label).hitTestable(), findsOneWidget);
          }
          expect(firstCandleValues.hitTestable(), findsNWidgets(4));
          await frame('comparison-${brightness.name}', brightness);
        }

        await scrollToReportTop();
        await selectPeriod(ReportPeriod.kustom);
        final picker = find.byType(DateRangePickerDialog);
        final labels = MaterialLocalizations.of(tester.element(picker));
        await tap(find.byTooltip(labels.inputDateModeButtonLabel));
        final inputs = find.descendant(
          of: picker,
          matching: find.byType(TextField),
        );
        expect(inputs, findsNWidgets(2));
        for (var index = 0; index < 2; index++) {
          await tester.enterText(
            inputs.at(index),
            labels.formatCompactDate(yesterday),
          );
        }
        await tap(find.text('Simpan'));
        await tester.pumpAndSettle();
        final report = await container.read(salesReportSnapshotProvider.future);
        expect(report.start, yesterday);
        expect(report.transactionCount, 1);
        expect(report.paymentMethodBreakdown.values, everyElement(0));
        final empty = find.text('Belum ada pembayaran pada periode ini.');
        if (empty.evaluate().isEmpty) await tap(find.text('Tren & Pembayaran'));
        await Scrollable.ensureVisible(tester.element(empty), alignment: 1);
        await tester.pumpAndSettle();
        expect(empty.hitTestable(), findsOneWidget);
        expect(payments, findsNothing);
        final zeroChart = find.byType(LineChart);
        expect(
          find.descendant(of: zeroChart, matching: find.text('0')),
          findsOneWidget,
        );
        expect(
          find.descendant(of: zeroChart, matching: find.text('1')),
          findsNothing,
        );
        await frame('no-payments-light', Brightness.light);
        await switchTheme(Brightness.dark);
        expect(empty.hitTestable(), findsOneWidget);
        await frame('no-payments-dark', Brightness.dark);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
        return;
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
      final highestQuantity = find.text('Kopi Uji').first;
      final secondQuantity = find.text('Paket Uji').first;
      final marginTitle = find.text('Produk Margin Tertinggi');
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
