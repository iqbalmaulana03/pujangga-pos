import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';
import 'package:pujangga_pos/app/router/app_router.dart';
import 'package:pujangga_pos/app/theme/app_theme.dart';
import 'package:pujangga_pos/core/database/app_database.dart';
import 'package:pujangga_pos/core/services/app_startup_service.dart';
import 'package:pujangga_pos/core/utils/app_date_formatting.dart';
import 'package:pujangga_pos/core/utils/currency_formatter.dart';
import 'package:pujangga_pos/features/laporan/domain/entities/report_period.dart';
import 'package:pujangga_pos/features/laporan/presentation/controllers/laporan_controller.dart';
import 'package:pujangga_pos/features/laporan/presentation/pages/laporan_page.dart';

class _ReportTestDatabase extends AppDatabase {
  _ReportTestDatabase(this.file);

  final String file;

  @override
  Future<String> databasePath() async => file;
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'reports display employee totals and both sales charts on Android',
    (tester) async {
      initializeAppDateFormatting();
      CurrencyFormatter.configure(currencyCode: 'IDR', currencySymbol: 'Rp');
      final cache = await getTemporaryDirectory();
      expect(cache.path, contains('/com.pujanggapos.pujangga_pos.pr94e2e/'));
      final temporary = await cache.createTemp('report-query-');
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
          'invoice_no': 'PR94-$id',
          'transaction_date': timestamp,
          'subtotal_amount': amount,
          'total_amount': amount,
          'payment_method': 'cash',
          'employee_id': 1,
          'employee_name_snapshot': 'Nama Historis',
          'status': status,
          'created_at': timestamp,
          'updated_at': timestamp,
        });
      }
      for (final (employee, amount) in [(1, 1000), (1, 2500), (2, 4000)]) {
        batch.insert('expenses', {
          'employee_id': employee,
          'amount': amount,
          'category': 'Operasional',
          'expense_date': stamp,
          'created_at': stamp,
          'updated_at': stamp,
        });
      }
      await batch.commit(noResult: true);

      final container = ProviderContainer(
        overrides: [appDatabaseProvider.overrideWithValue(database)],
      );
      final router = buildAppRouter(hasBusinessProfile: true)
        ..go(AppRoutes.reports);
      addTearDown(() {
        router.dispose();
        container.dispose();
      });
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp.router(
            theme: AppTheme.light(),
            routerConfig: router,
          ),
        ),
      );

      final reportScroll = find
          .descendant(
            of: find.byType(LaporanPage),
            matching: find.byType(Scrollable),
          )
          .first;
      Future<void> scrollTo(Finder target, double delta) async {
        await tester.scrollUntilVisible(
          target,
          delta,
          scrollable: reportScroll,
        );
        await tester.pumpAndSettle();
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
        final candle = report.salesCandles.single;
        expect(candle.open, 10000);
        expect(candle.high, 25000);
        expect(candle.low, 10000);
        expect(candle.close, 25000);
        expect(candle.transactionCount, 2);
        expect(find.text('Nama Historis'), findsOneWidget);
        expect(find.text('Nama saat ini'), findsNothing);
        expect(find.text('Tanpa Penjualan'), findsOneWidget);
        expect(
          find.text('2 transaksi - ${CurrencyFormatter.format(3500)} biaya'),
          findsOneWidget,
        );
        expect(
          find.text('0 transaksi - ${CurrencyFormatter.format(4000)} biaya'),
          findsOneWidget,
        );
        final chart = find.byType(LineChart);
        await scrollTo(chart, 300);
        final plotted = tester.widget<LineChart>(chart);
        final spots = plotted.data.lineBarsData.first.spots;
        expect(spots, hasLength(buckets));
        expect(spots[candle.bucketIndex].y, 35000);
        expect(spots.where((spot) => spot.y == 0), hasLength(buckets - 1));
      }

      expect(find.byType(LaporanPage), findsOneWidget);
      await checkReport(ReportPeriod.harian, 24);
      for (final (period, buckets) in [
        (ReportPeriod.mingguan, 7),
        (ReportPeriod.bulanan, DateTime(today.year, today.month + 1, 0).day),
        (ReportPeriod.tahunan, 12),
      ]) {
        final selector = find.text(period.label);
        await scrollTo(selector, -300);
        await tester.tap(selector);
        await checkReport(period, buckets);
      }

      final calendar = find.byIcon(Icons.calendar_month_outlined);
      await scrollTo(calendar, -300);
      await tester.tap(calendar);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save'));
      await checkReport(ReportPeriod.kustom, 8);

      final comparison = find.text('Perbandingan');
      await tester.ensureVisible(comparison);
      await tester.pumpAndSettle();
      await tester.tap(comparison);
      await tester.pumpAndSettle();
      expect(find.text('Perbandingan Transaksi'), findsOneWidget);
      expect(find.text('Tertinggi'), findsOneWidget);
      expect(find.text('Terendah'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
}
