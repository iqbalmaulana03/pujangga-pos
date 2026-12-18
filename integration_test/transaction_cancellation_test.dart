import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:pujangga_pos/app/app.dart';
import 'package:pujangga_pos/app/theme/app_theme.dart';
import 'package:pujangga_pos/core/database/app_database.dart';
import 'package:pujangga_pos/core/services/app_startup_service.dart';
import 'package:pujangga_pos/core/utils/app_date_formatting.dart';
import 'package:pujangga_pos/features/laporan/data/datasources/report_local_data_source.dart';
import 'package:pujangga_pos/features/laporan/domain/entities/report_period.dart';
import 'package:pujangga_pos/features/riwayat/presentation/pages/detail_transaksi_page.dart';
import 'package:pujangga_pos/features/transaksi/data/datasources/transaction_local_data_source.dart';
import 'package:pujangga_pos/features/transaksi/domain/entities/transaksi_cart_item.dart';
import 'package:pujangga_pos/features/transaksi/domain/entities/transaksi_item.dart';
import 'package:pujangga_pos/features/transaksi/domain/entities/transaksi_submit_request.dart';
import 'package:sqflite/sqflite.dart';

const _package = 'com.pujanggapos.pujangga_pos.issue97e2e';
const _switchTheme = bool.fromEnvironment('CANCELLATION_THEME_SWITCH');
const _productName = 'Kopi Susu Gula Aren';
const _serviceName = 'Seduh Manual';

class _TestDatabase extends AppDatabase {
  _TestDatabase(this.file);

  final String file;

  @override
  Future<String> databasePath() async => file;
}

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('cancellation from history persists exactly once on Android', (
    tester,
  ) async {
    initializeAppDateFormatting();
    final cache = await getTemporaryDirectory();
    expect(p.split(cache.path), contains(_package));
    expect(
      tester.view.physicalSize.width / tester.view.devicePixelRatio,
      closeTo(360, 0.01),
      reason: 'Set the ADB display to 720 px at 320 dpi before running.',
    );

    final directory = await cache.createTemp('issue97-db-');
    final database = _TestDatabase(p.join(directory.path, 'isolated.sqlite'));
    final container = ProviderContainer(
      overrides: [appDatabaseProvider.overrideWithValue(database)],
    );
    final screenshots = Directory(p.join(cache.path, 'issue97-screenshots'));
    await screenshots.create();

    addTearDown(() async {
      container.dispose();
      await database.reset();
      await directory.delete(recursive: true);
      if (_switchTheme) await screenshots.delete(recursive: true);
    });

    final db = await database.database();
    expect(p.isWithin(directory.path, await database.databasePath()), isTrue);
    expect(
      (await db.rawQuery('PRAGMA database_list'))
          .singleWhere((row) => row['name'] == 'main')['file'],
      await database.databasePath(),
    );
    debugPrint(
      'E2E97_ISOLATED: verified package and temporary SQLite at 360 dp',
    );

    final now = DateTime.now().toIso8601String();
    await db.insert('business_profile', {
      'business_name': 'Kedai Uji',
      'business_type': 'retail',
      'created_at': now,
      'updated_at': now,
    });

    Future<TransaksiCartItem> addLine({
      required String name,
      required bool product,
      required double price,
      required double quantity,
    }) async {
      final id = await db.insert('items', {
        'name': name,
        'item_type': product ? 'product' : 'service',
        'sale_price': price,
        'stock_qty': product ? 10 : 0,
        'created_at': now,
        'updated_at': now,
      });
      return TransaksiCartItem(
        item: TransaksiItem(
          id: '$id',
          name: name,
          category: '',
          itemType: product ? 'barang' : 'jasa',
          sellingPrice: price,
          isActive: true,
        ),
        quantity: quantity,
        itemDiscountAmount: 0,
      );
    }

    final product = await addLine(
      name: _productName,
      product: true,
      price: 25000,
      quantity: 2,
    );
    final service = await addLine(
      name: _serviceName,
      product: false,
      price: 20000,
      quantity: 1,
    );
    final sales = TransactionLocalDataSource(database: database);
    final receipt = await sales.saveTransaction(
      TransaksiSubmitRequest(
        items: [product, service],
        orderDiscountAmount: 5000,
        taxAmount: 0,
        paymentMethod: 'tunai',
        cashPaidAmount: 100000,
      ),
    );
    final reports = ReportLocalDataSource(database: database);
    final invoice = receipt.invoiceNumber;

    Future<void> expectPersisted(bool cancelled) async {
      final persisted = await sales.getReceiptByInvoice(invoice);
      expect(persisted?.status, cancelled ? 'voided' : 'completed');
      expect(persisted?.totalAmount, 65000);
      expect(
        persisted?.items.map(
          (line) => (line.item.name, line.quantity, line.lineTotal),
        ),
        orderedEquals([(_productName, 2, 50000), (_serviceName, 1, 20000)]),
      );
      final stocks = await db.query('items', orderBy: 'id');
      expect(stocks.map((row) => row['stock_qty']), [cancelled ? 10 : 8, 0]);
      final restorations = await db.query(
        'stock_movements',
        where: 'movement_type = ?',
        whereArgs: ['void'],
      );
      expect(restorations, hasLength(cancelled ? 1 : 0));
      if (cancelled) {
        expect(restorations.single['item_id'], int.parse(product.item.id));
        expect(restorations.single['qty_change'], 2);
      }
      final report = await reports.getSalesReportSnapshot(
        period: ReportPeriod.harian,
        reference: receipt.createdAt,
      );
      expect(report.revenue, cancelled ? 0 : 65000);
    }

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const PujanggaPosApp(),
      ),
    );
    await tester.pumpAndSettle();
    if (!_switchTheme) await binding.convertFlutterSurfaceToImage();

    Future<void> capture(String frame) async {
      await tester.pumpAndSettle();
      if (_switchTheme) {
        final pending = File(p.join(screenshots.path, 'pending_$frame'));
        await pending.create();
        debugPrint('E2E158_FRAME:$frame');
        final deadline = DateTime.now().add(const Duration(seconds: 45));
        while (await pending.exists() && DateTime.now().isBefore(deadline)) {
          await Future<void>.delayed(const Duration(milliseconds: 150));
          await tester.pump();
        }
        expect(await pending.exists(), isFalse, reason: 'ADB capture $frame');
        return;
      }
      final bytes = await binding.takeScreenshot(frame);
      await File(p.join(screenshots.path, '$frame.png')).writeAsBytes(bytes);
    }

    Future<void> expectTheme(Finder finder, Brightness brightness) async {
      final deadline = DateTime.now().add(const Duration(seconds: 20));
      while (DateTime.now().isBefore(deadline)) {
        await tester.pumpAndSettle();
        if (Theme.of(tester.element(finder)).brightness == brightness) return;
        await Future<void>.delayed(const Duration(milliseconds: 150));
      }
      expect(Theme.of(tester.element(finder)).brightness, brightness);
    }

    Future<void> tap(Finder finder) async {
      expect(finder, findsOneWidget);
      await tester.ensureVisible(finder);
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    await expectPersisted(false);
    await tap(find.widgetWithText(NavigationDestination, 'Transaksi'));
    await tap(find.byTooltip('Riwayat Transaksi'));
    final historyInvoice = find.text(invoice);
    await tap(historyInvoice);
    expect(find.byType(DetailTransaksiPage), findsOneWidget);
    expect(find.text('Pembayaran Berhasil'), findsOneWidget);
    expect(find.text('Rp65.000'), findsOneWidget);
    await capture('01-detail');

    final cancel = find.widgetWithText(OutlinedButton, 'Batalkan Transaksi');
    final confirm = find.widgetWithText(FilledButton, 'Ya, Batalkan');
    await tap(cancel);
    final dialog = find.byType(Dialog);
    expect(
      find.descendant(of: dialog, matching: find.text(invoice)),
      findsOneWidget,
    );
    expect(
      find.descendant(of: dialog, matching: find.text('Rp65.000')),
      findsOneWidget,
    );
    expect(find.textContaining('laporan penjualan'), findsOneWidget);
    expect(find.text('Pembatalan ini permanen.'), findsOneWidget);
    if (_switchTheme) {
      await expectTheme(dialog, Brightness.light);
      expect(tester.widget<Dialog>(dialog).backgroundColor, Colors.white);
    }
    await capture('02-konfirmasi');
    if (_switchTheme) {
      await expectTheme(dialog, Brightness.dark);
      expect(
        tester.widget<Dialog>(dialog).backgroundColor,
        AppTheme.darkScheme.surface,
      );
      expect(
        find.descendant(of: dialog, matching: find.text(invoice)),
        findsOneWidget,
      );
      expect(confirm, findsOneWidget);
      await capture('02b-konfirmasi-gelap');
    }
    await tap(find.widgetWithText(OutlinedButton, 'Tutup'));
    expect(dialog, findsNothing);
    await expectPersisted(false);
    debugPrint('E2E97_CLOSE: closing the dialog performed no writes');

    await db.execute("""
      CREATE TRIGGER qa_reject_void
      BEFORE UPDATE OF status ON sales_transactions
      WHEN NEW.status = 'voided'
      BEGIN
        SELECT RAISE(ABORT, 'synthetic cancellation failure');
      END
    """);
    await tap(cancel);
    await tap(confirm);
    expect(find.text('Pembatalan gagal'), findsOneWidget);
    expect(find.text('Pembayaran Berhasil'), findsOneWidget);
    expect(
      tester.getBottomLeft(find.text('Pembatalan gagal')).dy,
      lessThan(tester.getTopLeft(cancel).dy),
    );
    await expectPersisted(false);
    await capture('03-gagal');
    if (_switchTheme) {
      final failure = find.text('Pembatalan gagal');
      await expectTheme(failure, Brightness.light);
      await capture('03b-gagal-terang');
      await expectTheme(failure, Brightness.dark);
    }
    debugPrint(
      'E2E97_FAILURE: SQLite rollback preserved invoice, stock and sales',
    );
    await db.execute('DROP TRIGGER qa_reject_void');

    await tap(cancel);
    final confirmPosition = tester.getCenter(confirm);
    await tester.tapAt(confirmPosition);
    await tester.tapAt(confirmPosition);
    await tester.pumpAndSettle();
    expect(find.text('Transaksi Dibatalkan'), findsOneWidget);
    expect(find.text('Total Awal'), findsOneWidget);
    expect(find.text(_productName), findsOneWidget);
    expect(find.text(_serviceName), findsOneWidget);
    expect(cancel, findsNothing);
    await expectPersisted(true);
    await capture('04-berhasil');
    if (_switchTheme) {
      final success = find.text('Transaksi Dibatalkan');
      await expectTheme(success, Brightness.light);
      await capture('04b-berhasil-terang');
      await expectTheme(success, Brightness.dark);
    }

    await tap(find.widgetWithText(OutlinedButton, 'Selesai'));
    expect(historyInvoice, findsOneWidget);
    expect(find.text('Dibatalkan'), findsOneWidget);
    await capture('05-riwayat');
    await tap(historyInvoice);
    expect(find.text('Transaksi Dibatalkan'), findsOneWidget);
    expect(cancel, findsNothing);

    final readback = await openReadOnlyDatabase(
      await database.databasePath(),
      singleInstance: false,
    );
    try {
      expect(
        (await readback.query(
          'sales_transactions',
          columns: ['status'],
        )).single['status'],
        'voided',
      );
      expect((await readback.query('sales_transaction_items')).length, 2);
    } finally {
      await readback.close();
    }
    debugPrint(
      'E2E97_SUCCESS: retry persisted, stock restored once, history retained, daily sales excluded',
    );
  });
}
