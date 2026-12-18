import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:integration_test/integration_test.dart';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';
import 'package:pujangga_pos/app/router/app_router.dart';
import 'package:pujangga_pos/app/theme/app_theme.dart';
import 'package:pujangga_pos/core/database/app_database.dart';
import 'package:pujangga_pos/core/services/app_startup_service.dart';
import 'package:pujangga_pos/core/utils/app_date_formatting.dart';
import 'package:pujangga_pos/features/transaksi/data/datasources/transaction_local_data_source.dart';
import 'package:pujangga_pos/features/transaksi/domain/entities/transaksi_cart_item.dart';
import 'package:pujangga_pos/features/transaksi/domain/entities/transaksi_item.dart';
import 'package:pujangga_pos/features/transaksi/domain/entities/transaksi_receipt.dart';
import 'package:pujangga_pos/features/transaksi/domain/entities/transaksi_submit_request.dart';
import 'package:pujangga_pos/features/transaksi/presentation/controllers/receipt_share_controller.dart';
import 'package:pujangga_pos/features/transaksi/presentation/pages/transaksi_berhasil_page.dart';

class _DisposableDatabase extends AppDatabase {
  _DisposableDatabase(this.filePath);
  final String filePath;
  @override
  Future<String> databasePath() async => filePath;
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets(
    'saved receipt opens native Android Sharesheet; cancel preserves database',
    (tester) async {
      initializeAppDateFormatting();
      final temporary = await getTemporaryDirectory();
      expect(
        temporary.path,
        contains('/com.pujanggapos.pujangga_pos.issue55e2e/'),
      );
      final directory = await Directory(
        path.join(
          temporary.path,
          'receipt-${DateTime.now().microsecondsSinceEpoch}',
        ),
      ).create();
      final database = _DisposableDatabase(
        path.join(directory.path, 'isolated.db'),
      );
      expect(
        path.isWithin(directory.path, await database.databasePath()),
        isTrue,
      );
      final db = await database.database();
      final now = DateTime.now().toIso8601String();
      await db.insert('business_profile', {
        'business_name': 'Toko Uji Struk 55',
        'business_type': 'retail',
        'created_at': now,
        'updated_at': now,
      });
      final id = await db.insert('items', {
        'name': 'Kopi Uji',
        'item_type': 'product',
        'sale_price': 10000,
        'harga_modal': 7777,
        'stock_qty': 10,
        'created_at': now,
        'updated_at': now,
      });
      final source = TransactionLocalDataSource(database: database);
      Future<TransaksiReceipt> save(String method) => source.saveTransaction(
        TransaksiSubmitRequest(
          items: [
            TransaksiCartItem(
              item: TransaksiItem(
                id: '$id',
                name: 'Kopi Uji',
                category: '',
                itemType: 'barang',
                sellingPrice: 10000,
                isActive: true,
              ),
              quantity: 2,
              itemDiscountAmount: 1000,
            ),
          ],
          orderDiscountAmount: 2000,
          taxAmount: 500,
          paymentMethod: method,
          cashPaidAmount: method == 'tunai' ? 20000 : null,
        ),
      );
      final receipt = await save('tunai');
      final qris = await save('qris');
      final tables = (await db.rawQuery(
        "SELECT name FROM sqlite_master WHERE type = 'table' AND name NOT LIKE 'sqlite_%' ORDER BY name",
      )).map((row) => row['name']! as String).toList();
      Future<List<Object>> snapshot() async => [
        for (final table in tables) await db.query(table),
      ];
      final before = await snapshot();
      final container = ProviderContainer(
        overrides: [appDatabaseProvider.overrideWithValue(database)],
      );
      addTearDown(() async {
        container.dispose();
        await database.reset();
        await directory.delete(recursive: true);
      });
      final router = GoRouter(
        initialLocation: AppRoutes.transactionSuccess,
        routes: [
          GoRoute(
            path: AppRoutes.transaction,
            builder: (_, _) => const Text('Cart'),
          ),
          GoRoute(
            path: AppRoutes.transactionSuccess,
            builder: (_, state) => TransaksiBerhasilPage(
              invoiceNumber:
                  state.uri.queryParameters['invoice'] ?? receipt.invoiceNumber,
            ),
          ),
        ],
      );
      addTearDown(router.dispose);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp.router(
            theme: AppTheme.light(),
            darkTheme: AppTheme.dark(),
            routerConfig: router,
          ),
        ),
      );
      await tester.pumpAndSettle();
      const switchTheme = bool.fromEnvironment('RECEIPT_THEME_SWITCH');
      Future<void> checkReceipt(TransaksiReceipt sale, Brightness mode) async {
        for (var i = 0; i < 60; i++) {
          if (Theme.of(tester.element(find.byType(Card))).brightness == mode) {
            break;
          }
          await tester.pump(const Duration(milliseconds: 500));
        }
        await tester.pumpAndSettle();
        final card = find.byType(Card);
        expect(Theme.of(tester.element(card)).brightness, mode);
        expect(
          tester.widget<Card>(card).color,
          mode == Brightness.dark
              ? AppTheme.dark().colorScheme.surface
              : Colors.white,
        );
        expect(find.text(sale.invoiceNumber), findsOneWidget);
        final cash = sale.paymentMethod == 'tunai';
        expect(find.text(cash ? 'Tunai' : 'QRIS'), findsOneWidget);
        expect(find.text('Rp500'), findsOneWidget);
        expect(find.text('Rp17.500'), findsOneWidget);
        for (final label in ['Jumlah Diterima', 'Kembalian', 'Rp2.500']) {
          expect(find.text(label), cash ? findsOneWidget : findsNothing);
        }
        if (switchTheme) {
          final marker = '${sale.paymentMethod}_${mode.name}';
          final pending = File(path.join(temporary.path, 'pending_$marker'));
          await pending.create();
          debugPrint('E2E_RECEIPT_$marker');
          for (var i = 0; i < 120 && await pending.exists(); i++) {
            await tester.pump(const Duration(milliseconds: 250));
          }
          expect(
            await pending.exists(),
            isFalse,
            reason: 'Host did not capture $marker',
          );
        }
      }

      final initial = tester.binding.platformDispatcher.platformBrightness;
      await checkReceipt(receipt, initial);
      final alternate = initial == Brightness.light
          ? Brightness.dark
          : Brightness.light;
      if (switchTheme) await checkReceipt(receipt, alternate);
      await tester.ensureVisible(find.text('Bagikan Struk'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Bagikan Struk'));
      await tester.pump();
      // The host runner verifies the native chooser, then dismisses it with Back.
      debugPrint('E2E_SHARE_OPEN');
      await tester.runAsync(() async {
        for (var attempt = 0; attempt < 60; attempt++) {
          await Future<void>.delayed(const Duration(seconds: 1));
          if (!container.read(receiptShareControllerProvider)) return;
        }
        fail('Native sharesheet was not dismissed by host runner');
      });
      await tester.pumpAndSettle();
      expect(container.read(receiptShareControllerProvider), isFalse);
      expect(await snapshot(), before);
      expect(find.text('Pembayaran Berhasil'), findsOneWidget);
      debugPrint('E2E_SHARE_CANCEL_PRESERVED_ALL_TABLES');
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(find.text('Cart'), findsOneWidget);
      router.go(
        Uri(
          path: AppRoutes.transactionSuccess,
          queryParameters: {'invoice': qris.invoiceNumber},
        ).toString(),
      );
      await tester.pumpAndSettle();
      await checkReceipt(qris, switchTheme ? alternate : initial);
      if (switchTheme) await checkReceipt(qris, initial);
      expect(await snapshot(), before);
    },
  );
}
