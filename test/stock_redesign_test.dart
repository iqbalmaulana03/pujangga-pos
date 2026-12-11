import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pujangga_pos/app/router/app_router.dart';
import 'package:pujangga_pos/app/theme/app_theme.dart';
import 'package:pujangga_pos/core/services/app_startup_service.dart';
import 'package:pujangga_pos/features/katalog/presentation/controllers/katalog_controller.dart';
import 'package:pujangga_pos/features/katalog/presentation/models/katalog_state.dart';
import 'package:pujangga_pos/features/katalog/presentation/pages/create_catalog_item_page.dart';
import 'package:pujangga_pos/features/setup_usaha/domain/entities/business_profile.dart';
import 'package:pujangga_pos/features/stok/domain/entities/stock_adjustment_request.dart';
import 'package:pujangga_pos/features/stok/domain/entities/stock_item.dart';
import 'package:pujangga_pos/features/stok/domain/entities/stock_movement.dart';
import 'package:pujangga_pos/features/stok/domain/repositories/stock_repository.dart';
import 'package:pujangga_pos/features/stok/presentation/controllers/stok_controller.dart';
import 'package:pujangga_pos/features/stok/presentation/stock_style.dart';

void main() {
  testWidgets('menampilkan ringkasan dan status stok pada 360 dp', (
    tester,
  ) async {
    await _pumpStock(
      tester,
      items: [
        _item('1', 'Kopi Arabika', 5, sku: 'SKU-014'),
        _item(
          '2',
          'Gula Aren dengan nama kemasan yang panjang',
          12,
          unit: 'bungkus kemasan besar',
        ),
        _item('3', 'Susu UHT', 0),
        _item('4', 'Teh Hitam', -1),
      ],
    );

    expect(find.text('Kedai Pujangga'), findsOneWidget);
    expect(find.byIcon(Icons.storefront_outlined), findsOneWidget);
    expect(find.byIcon(Icons.settings_outlined), findsOneWidget);
    final navigation = tester.widget<NavigationBar>(find.byType(NavigationBar));
    expect(navigation.selectedIndex, 3);
    expect(
      navigation.destinations.cast<NavigationDestination>().map(
        (item) => item.label,
      ),
      ['Beranda', 'Katalog', 'Transaksi', 'Stok', 'Laporan'],
    );
    expect(find.text('Pindai Barcode untuk Tambah Stok'), findsOneWidget);
    expect(find.text('1 item'), findsOneWidget);
    expect(find.text('4 barang'), findsOneWidget);
    final metricTop = tester.getTopLeft(find.text('4')).dy;
    expect(tester.getTopLeft(find.text('1')).dy, metricTop);
    expect(tester.getTopLeft(find.text('2')).dy, metricTop);
    expect(find.text('Sisa stok: 5 pak • Bahan Baku'), findsOneWidget);
    expect(find.text('Sisa stok: 0 pak • Bahan Baku'), findsNothing);
    expect(find.text('-1 pak'), findsOneWidget);
    final available = find.widgetWithText(StockBadge, 'Tersedia');
    await tester.scrollUntilVisible(
      available,
      100,
      scrollable: find.byType(Scrollable).first,
    );
    expect(
      tester.widget<StockBadge>(available).foreground,
      const Color(0xFF14613E),
    );
    expect(find.text('12 bungkus kemasan besar'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'menyaring nama, kategori dan SKU serta mempertahankan pesan tanpa hasil',
    (tester) async {
      await _pumpStock(
        tester,
        items: [
          _item('1', 'Kopi Arabika', 12, sku: 'SKU-014'),
          _item('2', 'Susu UHT', 18, category: 'Minuman'),
        ],
      );

      final search = find.byType(TextField);
      for (final query in ['arabika', 'bahan baku', 'SKU-014']) {
        await tester.enterText(search, query);
        await tester.pumpAndSettle();
        expect(find.text('Kopi Arabika'), findsOneWidget);
        expect(find.text('Susu UHT'), findsNothing);
      }

      final category = find.widgetWithText(ChoiceChip, 'Minuman');
      await tester.ensureVisible(category);
      await tester.tap(category);
      await tester.pumpAndSettle();
      expect(find.text('Tidak ada barang yang cocok'), findsOneWidget);
      expect(find.text('Tambah Item'), findsNothing);

      await tester.enterText(search, '');
      await tester.pumpAndSettle();
      expect(find.text('Susu UHT'), findsOneWidget);
      expect(find.text('Kopi Arabika'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('daftar kosong membuka form tambah item yang sudah ada', (
    tester,
  ) async {
    await _pumpStock(tester);

    expect(find.text('Belum ada barang di katalog'), findsOneWidget);
    expect(find.text('Perlu Perhatian'), findsNothing);
    expect(find.text('Tidak ada barang yang cocok'), findsNothing);
    await tester.tap(find.text('Tambah Item'));
    await tester.pumpAndSettle();
    expect(find.byType(CreateCatalogItemPage), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'detail menampilkan sumber pergerakan dan kembali ke hasil filter',
    (tester) async {
      final product = _item('1', 'Kopi Arabika', 3, sku: 'SKU-014');
      await _pumpStock(
        tester,
        items: [product, _item('2', 'Susu UHT', 12)],
        movements: [
          _movement(3, 'sale', 'transaction', 5, 3, referenceId: 1042),
          _movement(
            2,
            'manual_add',
            'adjustment',
            1,
            5,
            notes: 'Restok pemasok',
          ),
          _movement(1, 'stock_in', 'initial_stock', 0, 1),
        ],
      );

      await tester.enterText(find.byType(TextField), 'SKU-014');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Kopi Arabika').last);
      await tester.pumpAndSettle();

      expect(find.text('Detail Stok'), findsOneWidget);
      expect(find.byType(NavigationBar), findsNothing);
      expect(find.text('Aktif'), findsOneWidget);
      expect(find.text('Harga Jual'), findsOneWidget);
      expect(find.text('Histori Pergerakan'), findsOneWidget);
      expect(find.text('Penjualan'), findsOneWidget);
      expect(find.text('-2 pak'), findsOneWidget);
      expect(find.text('5 → 3 pak'), findsOneWidget);
      expect(find.text('Transaksi #1042'), findsOneWidget);
      expect(find.text('Tambah stok manual'), findsOneWidget);
      expect(find.text('+4 pak'), findsOneWidget);
      expect(find.text('Restok pemasok'), findsOneWidget);
      expect(find.text('Stok awal katalog'), findsOneWidget);
      expect(find.text('3 Mei 2026, 14:20'), findsOneWidget);

      await tester.tap(find.text('Sesuaikan Stok'));
      await tester.pumpAndSettle();
      expect(find.text('Jenis penyesuaian'), findsOneWidget);
      expect(find.text('Simpan Penyesuaian'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Simpan Penyesuaian'), findsNothing);
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();

      expect(find.byType(NavigationBar), findsOneWidget);
      expect(
        tester.widget<TextField>(find.byType(TextField)).controller!.text,
        'SKU-014',
      );
      expect(tester.testTextInput.isVisible, isFalse);
      expect(find.text('Susu UHT'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
}

Future<void> _pumpStock(
  WidgetTester tester, {
  List<StockItem> items = const [],
  List<StockMovement> movements = const [],
}) async {
  await tester.binding.setSurfaceSize(const Size(360, 800));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  final router = buildAppRouter(hasBusinessProfile: true);
  router.go(AppRoutes.stock);
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      retry: (_, _) => null,
      overrides: [
        appDatabaseProvider.overrideWith(
          (_) => throw StateError('Widget test must never open SQLite'),
        ),
        businessProfileProvider.overrideWith(
          (_) async => const BusinessProfile(
            businessName: 'Kedai Pujangga',
            businessType: 'Kedai kopi',
          ),
        ),
        stockRepositoryProvider.overrideWithValue(
          _StockRepository(items, movements),
        ),
        katalogControllerProvider.overrideWith(_EmptyCatalog.new),
      ],
      child: MaterialApp.router(
        theme: AppTheme.light().copyWith(platform: TargetPlatform.android),
        routerConfig: router,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

StockItem _item(
  String id,
  String name,
  double quantity, {
  String category = 'Bahan Baku',
  String? sku,
  String unit = 'pak',
}) => StockItem(
  id: id,
  name: name,
  category: category,
  currentStock: quantity,
  sellingPrice: 65000,
  costPrice: 40000,
  unitLabel: unit,
  sku: sku,
  isActive: true,
  createdAt: DateTime(2026, 5, 1),
);

StockMovement _movement(
  int id,
  String type,
  String source,
  double before,
  double after, {
  int? referenceId,
  String? notes,
}) => StockMovement(
  id: id,
  itemId: '1',
  itemName: 'Kopi Arabika',
  movementType: type,
  quantityChange: after - before,
  quantityBefore: before,
  quantityAfter: after,
  referenceType: source,
  referenceId: referenceId,
  notes: notes,
  createdAt: DateTime(2026, 5, id, 14, 20),
);

class _EmptyCatalog extends KatalogController {
  @override
  Future<KatalogState> build() async => const KatalogState();
}

class _StockRepository implements StockRepository {
  const _StockRepository(this.items, this.movements);

  final List<StockItem> items;
  final List<StockMovement> movements;

  @override
  Future<List<StockItem>> getStockItems() async => items;

  @override
  Future<StockItem?> getStockItemById(String itemId) async =>
      items.where((item) => item.id == itemId).firstOrNull;

  @override
  Future<List<StockMovement>> getStockMovements(String itemId) async =>
      movements.where((movement) => movement.itemId == itemId).toList();

  @override
  Future<void> adjustStock(StockAdjustmentRequest request) async {
    throw UnsupportedError('This test repository is read-only');
  }
}
