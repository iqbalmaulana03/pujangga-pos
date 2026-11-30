import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:pujangga_pos/app/app.dart';
import 'package:pujangga_pos/core/database/app_database.dart';
import 'package:pujangga_pos/core/services/app_startup_service.dart';
import 'package:pujangga_pos/core/utils/app_date_formatting.dart';
import 'package:pujangga_pos/features/transaksi/presentation/controllers/transaksi_controller.dart';
import 'package:pujangga_pos/features/transaksi/presentation/models/transaksi_state.dart';
import 'package:pujangga_pos/features/transaksi/presentation/pages/transaksi_berhasil_page.dart';
import 'package:pujangga_pos/shared/widgets/barcode_scanner_page.dart';

class _TestDatabase extends AppDatabase {
  _TestDatabase(this.file);
  final String file;
  @override
  Future<String> databasePath() async => file;
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  for (final currency in ['IDR', 'USD', 'SGD']) {
    testWidgets('$currency wholesale UI checkout and durable SQLite', (
      tester,
    ) async {
      initializeAppDateFormatting();
      final cache = await getTemporaryDirectory();
      expect(cache.path, contains('/com.pujanggapos.pujangga_pos.pr87e2e/'));
      final directory = await cache.createTemp('wholesale-$currency-');
      final database = _TestDatabase(p.join(directory.path, 'isolated.sqlite'));
      final container = ProviderContainer(
        overrides: [appDatabaseProvider.overrideWithValue(database)],
      );
      addTearDown(() async {
        container.dispose();
        await database.reset();
        await directory.delete(recursive: true);
      });
      expect(p.isWithin(directory.path, await database.databasePath()), isTrue);
      var db = await database.database();
      expect(
        (await db.rawQuery('PRAGMA database_list'))
            .singleWhere((row) => row['name'] == 'main')['file'],
        await database.databasePath(),
      );
      debugPrint('E2E87_ISOLATED: $currency temporary SQLite verified');
      final now = DateTime.now().toIso8601String();
      await db.insert('business_profile', {
        'business_name': 'Uji Grosir $currency',
        'business_type': 'retail',
        'created_at': now,
        'updated_at': now,
      });
      await db.update('app_settings', {
        'currency_code': currency,
        'currency_symbol': currency == 'IDR' ? 'Rp' : r'$',
        'default_tax_percent': 10,
      });
      final itemId = await db.insert('items', {
        'name': 'Barang Grosir Uji',
        'item_type': 'product',
        'unit': 'pcs',
        'barcode': '123456789',
        'sale_price': 100,
        'harga_modal': 1,
        'wholesale_price': 20,
        'wholesale_min_quantity': 2,
        'stock_qty': 100,
        'created_at': now,
        'updated_at': now,
      });
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const PujanggaPosApp(),
        ),
      );
      await tester.pumpAndSettle();
      tester.testTextInput.register();
      Future<void> tap(Finder finder) async {
        FocusManager.instance.primaryFocus?.unfocus();
        for (final messenger in tester.stateList<ScaffoldMessengerState>(
          find.byType(ScaffoldMessenger),
        )) {
          messenger.clearSnackBars();
          messenger.removeCurrentSnackBar();
        }
        await tester.pumpAndSettle();
        expect(finder, findsOneWidget);
        await tester.ensureVisible(finder);
        await tester.tap(finder);
        await tester.pumpAndSettle();
      }

      Future<void> label(String text) => tap(find.text(text).last);
      TransaksiState current() =>
          container.read(transaksiControllerProvider).requireValue;
      TransaksiController controller() =>
          container.read(transaksiControllerProvider.notifier);
      Future<void> openCart() => label('Keranjang');
      Future<void> closeCart() async {
        Navigator.of(tester.element(find.text('Keranjang Transaksi'))).pop();
        await tester.pumpAndSettle();
      }

      Future<void> discount(double value) async {
        await tap(find.byIcon(Icons.percent).last);
        await tester.enterText(
          find.widgetWithText(TextField, 'Diskon Item'),
          '$value',
        );
        await label('Terapkan Diskon');
      }

      Future<void> quantity(String value) async {
        await tap(
          find
              .byWidgetPredicate(
                (w) =>
                    w is Text &&
                    w.data == '1' &&
                    w.style?.decoration == TextDecoration.underline,
              )
              .last,
        );
        await tester.enterText(
          find.widgetWithText(TextField, 'Kuantitas'),
          value,
        );
        await label('Simpan');
      }

      await label('Transaksi');
      var sales = 0;
      for (final mode in [
        'card',
        'plus',
        'direct',
        'scanner',
        'manual-zero',
        'manual-seven',
      ]) {
        await label('Barang Grosir Uji');
        await openCart();
        await discount(80);
        final manual = mode == 'manual-zero'
            ? 0.0
            : mode == 'manual-seven'
            ? 7.0
            : null;
        // There is no manual-tax editor in this screen. Set only that mode via
        // the public controller; all cart edits and checkout below use the UI.
        if (manual != null) controller().updateTaxAmount(manual);
        if (mode == 'plus') {
          await tap(find.byIcon(Icons.add).last);
        } else if (mode == 'direct') {
          await quantity('2');
        } else {
          await closeCart();
          if (mode == 'scanner') {
            await tap(find.byTooltip('Pindai barcode untuk transaksi'));
            expect(find.byType(BarcodeScannerPage), findsOneWidget);
            // Synthetic detection exercises the real scanner route/lookup/add
            // path. Optical recognition is deliberately outside this test.
            tester.widget<MobileScanner>(find.byType(MobileScanner)).onDetect!(
              BarcodeCapture(barcodes: [Barcode(rawValue: '123456789')]),
            );
            await tester.pumpAndSettle();
            expect(find.byType(BarcodeScannerPage), findsNothing);
            // Route animation settlement does not await native camera release.
            // Wait for scan() to return and for its add/feedback to finish.
            for (
              var attempt = 0;
              attempt < 100 && current().cartItems.single.quantity != 2;
              attempt++
            ) {
              await tester.pump(const Duration(milliseconds: 100));
            }
            expect(current().cartItems.single.quantity, 2);
          } else {
            await label('Barang Grosir Uji');
          }
          await openCart();
        }
        final line = current().cartItems.single;
        expect(line.quantity, 2);
        expect(line.unitPrice, 20);
        expect(line.lineSubtotal, 40);
        expect(line.itemDiscountAmount, 40);
        expect(line.lineTotal, 0);
        expect(current().taxAmount, manual ?? 0);
        expect(
          current().taxMode,
          manual == null ? TaxMode.automatic : TaxMode.manual,
        );
        // Move below the threshold and return: the trimmed discount stays 40.
        await tap(find.byIcon(Icons.remove).last);
        expect(current().cartItems.single.unitPrice, 100);
        expect(current().cartItems.single.itemDiscountAmount, 40);
        expect(current().totalAmount, 60 + (manual ?? 6));
        await tap(find.byIcon(Icons.add).last);
        expect(current().totalAmount, manual ?? 0);
        await label('QRIS');
        expect(current().canSubmit, isTrue);
        await label('Proses Pembayaran');
        expect(find.byType(TransaksiBerhasilPage), findsOneWidget);
        final row = (await db.query(
          'sales_transactions',
          orderBy: 'id DESC',
          limit: 1,
        )).single;
        expect(row['subtotal_amount'], 40);
        expect(row['discount_amount'], 40);
        expect(row['tax_amount'], manual ?? 0);
        expect(row['total_amount'], manual ?? 0);
        final detail = (await db.query(
          'sales_transaction_items',
          where: 'transaction_id = ?',
          whereArgs: [row['id']],
        )).single;
        expect(detail['qty'], 2);
        expect(detail['price_snapshot'], 20);
        expect(detail['line_subtotal'], 40);
        expect(detail['line_discount_amount'], 40);
        expect(detail['line_total'], 0);
        sales++;
        expect(
          (await db.query(
            'items',
            where: 'id = ?',
            whereArgs: [itemId],
          )).single['stock_qty'],
          100 - 2 * sales,
        );
        debugPrint(
          'E2E87_PASS: $currency $mode UI checkout SQLite discount=40 tax=${manual ?? 0} stock=${100 - 2 * sales}',
        );
        await label('Transaksi Baru');
      }
      // Removing the final unit through the UI must not leave a sale or ledger entry.
      await label('Barang Grosir Uji');
      await openCart();
      await tap(find.byIcon(Icons.remove).last);
      expect(current().cartItems, isEmpty);
      expect(current().taxMode, TaxMode.automatic);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      container.dispose();
      await db.close();
      final reopened = _TestDatabase(await database.databasePath());
      addTearDown(reopened.reset);
      db = await reopened.database();
      expect(await db.query('sales_transactions'), hasLength(6));
      expect(await db.query('sales_transaction_items'), hasLength(6));
      final movements = await db.query(
        'stock_movements',
        where: 'movement_type = ?',
        whereArgs: ['sale'],
      );
      expect(movements, hasLength(6));
      expect(movements.every((r) => r['qty_change'] == -2), isTrue);
      expect(
        (await db.query(
          'items',
          where: 'id = ?',
          whereArgs: [itemId],
        )).single['stock_qty'],
        88,
      );
      expect(
        (await db.rawQuery('PRAGMA integrity_check')).single.values.single,
        'ok',
      );
      expect(await db.rawQuery('PRAGMA foreign_key_check'), isEmpty);
      expect(tester.takeException(), isNull);
      debugPrint(
        'E2E87_DURABLE: $currency 6 sales, 6 details, 6 stock movements, balance=88 integrity=ok',
      );
    });
  }
}
