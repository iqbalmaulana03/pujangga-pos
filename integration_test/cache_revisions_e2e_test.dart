import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:integration_test/integration_test.dart';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';
import 'package:pujangga_pos/app/app.dart';
import 'package:pujangga_pos/core/constants/app_constants.dart';
import 'package:pujangga_pos/core/database/app_database.dart';
import 'package:pujangga_pos/core/services/app_startup_service.dart';
import 'package:pujangga_pos/core/services/dataset_generation.dart';
import 'package:pujangga_pos/core/services/mutation_revision.dart';
import 'package:pujangga_pos/core/utils/app_date_formatting.dart';
import 'package:pujangga_pos/features/karyawan/presentation/controllers/employee_controller.dart';
import 'package:pujangga_pos/features/katalog/domain/entities/catalog_item_draft.dart';
import 'package:pujangga_pos/features/katalog/presentation/controllers/katalog_controller.dart';
import 'package:pujangga_pos/features/laporan/domain/entities/report_period.dart';
import 'package:pujangga_pos/features/laporan/presentation/controllers/laporan_controller.dart';
import 'package:pujangga_pos/features/pengaturan/data/services/app_backup_service.dart';
import 'package:pujangga_pos/features/pengaturan/domain/entities/app_backup_restore_candidate.dart';
import 'package:pujangga_pos/features/pengaturan/presentation/controllers/pengaturan_reset_controller.dart';
import 'package:pujangga_pos/features/pengaturan/presentation/controllers/pengaturan_restore_controller.dart';
import 'package:pujangga_pos/features/pengeluaran/data/repositories/expense_repository.dart';
import 'package:pujangga_pos/features/pengeluaran/presentation/controllers/tambah_pengeluaran_controller.dart';
import 'package:pujangga_pos/features/stok/domain/entities/stock_adjustment_request.dart';
import 'package:pujangga_pos/features/stok/presentation/controllers/stok_controller.dart';
import 'package:pujangga_pos/features/transaksi/presentation/controllers/transaksi_controller.dart';
import 'package:pujangga_pos/features/transaksi/presentation/pages/transaksi_berhasil_page.dart';

const _package = 'com.pujanggapos.pujangga_pos.issue77e2e';
const _revision = String.fromEnvironment('E2E_SOURCE_REVISION');

class _TestDatabase extends AppDatabase {
  _TestDatabase(this.file);

  final String file;

  @override
  Future<String> databasePath() async => file;
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('issue 77 refreshes active caches on Android', (tester) async {
    initializeAppDateFormatting();
    expect(Platform.isAndroid, isTrue);
    expect(_revision, matches(RegExp(r'^[a-f0-9]{40}$')));
    final cache = await getTemporaryDirectory();
    expect(cache.path, contains('/$_package/'));
    final root = await cache.createTemp('issue77-');
    final file = path.join(root.path, 'test.sqlite');
    final database = _TestDatabase(file);
    final db = await database.database();
    final effective = (await db.rawQuery('PRAGMA database_list'))
        .singleWhere((row) => row['name'] == 'main')['file'];
    expect(effective, file);
    debugPrint('ISSUE77_ISOLATION: $_package $_revision');
    final container = ProviderContainer(
      overrides: [appDatabaseProvider.overrideWithValue(database)],
    );
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      container.dispose();
      await database.reset();
      await root.delete(recursive: true);
    });

    final stamp = DateTime.now();
    await db.insert('business_profile', {
      'business_name': 'Usaha E2E',
      'business_type': 'retail',
      'created_at': stamp.toIso8601String(),
      'updated_at': stamp.toIso8601String(),
    });
    final daily = salesReportSnapshotByPeriodProvider(ReportPeriod.harian);
    final weekly = salesReportSnapshotByPeriodProvider(ReportPeriod.mingguan);
    final range = (
      DateTime(stamp.year, stamp.month, stamp.day),
      DateTime(stamp.year, stamp.month, stamp.day + 1),
    );
    final expenses = expenseEntriesProvider(range);
    container.listen(daily, (_, _) {});
    container.listen(weekly, (_, _) {});
    container.listen(expenses, (_, _) {});
    container.listen(activeEmployeesProvider, (_, _) {});
    container.listen(katalogControllerProvider, (_, _) {});
    container.listen(stokControllerProvider, (_, _) {});
    container.listen(transaksiControllerProvider, (_, _) {});
    expect((await container.read(daily.future)).topMarginItems, isEmpty);
    expect((await container.read(weekly.future)).topMarginItems, isEmpty);
    expect(await container.read(expenses.future), isEmpty);
    expect(await container.read(activeEmployeesProvider.future), isEmpty);
    await container.read(transaksiControllerProvider.future);

    await container
        .read(katalogControllerProvider.notifier)
        .saveItem(
          const CatalogItemDraft(
            name: 'Kopi E2E',
            category: 'Minuman',
            itemType: 'barang',
            sellingPrice: 10000,
            isActive: true,
            stockQuantity: 5,
            costPrice: 4000,
          ),
        );
    expect(
      (await container.read(daily.future)).topMarginItems.single.name,
      'Kopi E2E',
    );
    expect(
      (await container.read(weekly.future)).topMarginItems.single.name,
      'Kopi E2E',
    );
    final item = (await container.read(katalogControllerProvider.future))
        .allItems
        .single;
    final stock = stockItemDetailProvider(item.id);
    final catalogItem = catalogItemProvider(item.id);
    container.listen(stock, (_, _) {});
    container.listen(catalogItem, (_, _) {});
    expect((await container.read(stock.future))!.currentStock, 5);
    expect((await container.read(catalogItem.future))!.name, 'Kopi E2E');

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const PujanggaPosApp(),
      ),
    );
    Future<void> tap(Finder target) async {
      await tester.pumpAndSettle();
      await tester.ensureVisible(target);
      await tester.tap(target);
      await tester.pumpAndSettle();
    }

    await tap(find.text('Transaksi').last);
    await tap(find.text('Kopi E2E').first);
    final checkout = container.read(transaksiControllerProvider.notifier);
    checkout.updatePaymentMethod('qris');

    await container
        .read(tambahPengeluaranControllerProvider.notifier)
        .simpanPengeluaran(
          nominal: 1500,
          kategori: 'Operasional',
          tanggal: stamp,
        );
    expect((await container.read(expenses.future)).single['amount'], 1500);
    await container
        .read(employeeControllerProvider.notifier)
        .save(
          name: 'Kasir E2E',
          isActive: true,
          compensationType: 'commission',
          commissionPercent: 10,
          effectiveFrom: range.$1,
        );
    expect(
      (await container.read(activeEmployeesProvider.future)).single.name,
      'Kasir E2E',
    );
    await container
        .read(stokControllerProvider.notifier)
        .submitAdjustment(
          StockAdjustmentRequest(
            itemId: item.id,
            adjustmentType: 'manual_add',
            quantity: 2,
          ),
        );
    expect((await container.read(stock.future))!.currentStock, 7);
    expect((await container.read(catalogItem.future))!.stockQuantity, 7);
    final draft = container.read(transaksiControllerProvider).requireValue;
    expect(draft.cartItems.single.item.id, item.id);
    expect(draft.paymentMethod, 'qris');

    final pay = find.widgetWithText(FilledButton, 'Proses Pembayaran');
    await tester.pumpAndSettle();
    if (pay.evaluate().isEmpty) await tap(find.text('Keranjang'));
    await tap(pay);
    expect(find.byType(TransaksiBerhasilPage), findsOneWidget);
    expect((await container.read(daily.future)).transactionCount, 1);
    expect((await container.read(weekly.future)).transactionCount, 1);
    expect((await container.read(stock.future))!.currentStock, 6);

    final invoice =
        (await db.query('sales_transactions')).single['invoice_no']! as String;
    final receipt = transaksiReceiptProvider(invoice);
    container.listen(receipt, (_, _) {});
    expect((await container.read(receipt.future))!.status, 'completed');
    GoRouter.of(tester.element(find.byType(TransaksiBerhasilPage)))
        .go('/history/$invoice');
    await tester.pumpAndSettle();
    await tap(find.text('Batalkan Transaksi (Void)'));
    await tap(find.text('Ya, Batalkan'));
    expect((await container.read(receipt.future))!.status, 'voided');
    expect((await container.read(daily.future)).transactionCount, 0);
    expect((await container.read(stock.future))!.currentStock, 7);
    debugPrint('ISSUE77_PASS: checkout, void, finance, catalog, stock');

    final tables = {
      for (final name in AppBackupService.backupTables)
        name: [
          for (final row in await db.query(name)) {...row},
        ],
    };
    tables['items']!.single['name'] = 'Kopi Dipulihkan';
    final candidate = AppBackupRestoreCandidate(
      filePath: 'issue77-synthetic.json',
      fileName: 'issue77-synthetic.json',
      generatedAt: stamp,
      schemaVersion: AppConstants.databaseVersion,
      recordCounts: {
        for (final entry in tables.entries) entry.key: entry.value.length,
      },
      tables: tables,
    );
    checkout.addItem(
      container
          .read(transaksiControllerProvider)
          .requireValue
          .catalogItems
          .single,
    );
    final revisions = container.read(mutationRevisionProvider);
    final generation = container.read(datasetGenerationProvider);
    await container
        .read(pengaturanRestoreControllerProvider.notifier)
        .restoreBackup(
          candidate,
          recoveryPassword: 'synthetic issue77 password',
        );
    expect(
      container.read(pengaturanRestoreControllerProvider).hasError,
      isFalse,
    );
    expect(container.read(datasetGenerationProvider), generation + 1);
    expect(container.read(mutationRevisionProvider), revisions);
    final restored = await container.read(transaksiControllerProvider.future);
    expect(restored.catalogItems.single.name, 'Kopi Dipulihkan');
    expect(restored.cartItems, isEmpty);
    expect((await container.read(catalogItem.future))!.name, 'Kopi Dipulihkan');

    await container
        .read(pengaturanResetControllerProvider.notifier)
        .resetAppData();
    expect(container.read(datasetGenerationProvider), generation + 2);
    expect(await container.read(catalogItem.future), isNull);
    expect(
      (await container.read(transaksiControllerProvider.future)).cartItems,
      isEmpty,
    );
    expect(await container.read(activeEmployeesProvider.future), isEmpty);
    expect(tester.takeException(), isNull);
    debugPrint('ISSUE77_PASS: restore and reset');
  }, timeout: const Timeout(Duration(minutes: 5)));
}
