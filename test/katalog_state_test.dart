import 'package:flutter_test/flutter_test.dart';
import 'package:pujangga_pos/features/katalog/domain/entities/catalog_item.dart';
import 'package:pujangga_pos/features/katalog/presentation/models/katalog_state.dart';

void main() {
  const activeBarang = CatalogItem(
    id: 'barang-1',
    name: 'Kopi Literan',
    category: 'Minuman',
    itemType: 'barang',
    sellingPrice: 78000,
    isActive: true,
    sku: 'KOPI-01',
    barcode: '89900001',
    stockQuantity: 10,
    unitLabel: 'Botol',
  );

  const inactiveBarang = CatalogItem(
    id: 'barang-2',
    name: 'Pomade',
    category: 'Produk Tambahan',
    itemType: 'barang',
    sellingPrice: 65000,
    isActive: false,
    stockQuantity: 4,
    unitLabel: 'Pcs',
  );

  const jasa = CatalogItem(
    id: 'jasa-1',
    name: 'Haircut Reguler',
    category: 'Layanan',
    itemType: 'jasa',
    sellingPrice: 35000,
    isActive: true,
    unitLabel: 'Layanan',
  );

  test('menghitung ringkasan item katalog', () {
    const state = KatalogState(allItems: [activeBarang, inactiveBarang, jasa]);

    expect(state.activeCount, 2);
    expect(state.barangCount, 2);
    expect(state.jasaCount, 1);
  });

  test('tab awal hanya memuat produk dan pencarian mencakup kode item', () {
    const state = KatalogState(allItems: [activeBarang, inactiveBarang, jasa]);

    expect(state.filteredItems, [activeBarang, inactiveBarang]);
    for (final query in ['literan', ' MINUMAN ', 'kOPI-01', '89900001']) {
      expect(state.copyWith(searchQuery: query).filteredItems, [activeBarang]);
    }
    expect(state.copyWith(tab: CatalogTab.services).filteredItems, [jasa]);
  });

  test('pencarian, status, dan batas stok diterapkan bersama pada Produk', () {
    final items = [
      for (final stock in [-1.0, 0.0, 0.5, 5.0, 6.0])
        CatalogItem(
          id: '$stock',
          name: 'Kopi',
          category: 'Minuman',
          itemType: 'barang',
          sellingPrice: 1000,
          isActive: true,
          stockQuantity: stock,
        ),
      inactiveBarang,
    ];
    final state = KatalogState(
      allItems: items,
      searchQuery: 'kopi',
      statusFilter: CatalogStatusFilter.active,
    );
    expect(CatalogStockLevel.of(items.first), CatalogStockLevel.empty);
    expect(CatalogStockLevel.of(items[1]), CatalogStockLevel.empty);
    expect(CatalogStockLevel.of(items[3]), CatalogStockLevel.low);
    expect(CatalogStockLevel.of(items[4]), CatalogStockLevel.available);
    expect(
      state
          .copyWith(stockFilter: CatalogStockFilter.low)
          .filteredItems
          .map((item) => item.stockQuantity),
      [0.5, 5.0],
    );
    expect(
      state
          .copyWith(stockFilter: CatalogStockFilter.available)
          .filteredItems
          .map((item) => item.stockQuantity),
      [0.5, 5.0, 6.0],
    );
    expect(
      state.copyWith(statusFilter: CatalogStatusFilter.inactive).filteredItems,
      isEmpty,
    );
  });
}
