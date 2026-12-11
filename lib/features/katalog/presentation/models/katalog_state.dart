import '../../domain/entities/catalog_item.dart';

enum CatalogTab {
  products('Produk'),
  services('Layanan'),
  categories('Kategori');

  const CatalogTab(this.label);

  final String label;

  bool includes(CatalogItem item) => switch (this) {
    products => item.isBarang,
    services => item.isJasa,
    categories => true,
  };
}

enum CatalogStatusFilter {
  all('Semua Status'),
  active('Aktif'),
  inactive('Nonaktif');

  const CatalogStatusFilter(this.label);

  final String label;

  bool includes(CatalogItem item) => switch (this) {
    all => true,
    active => item.isActive,
    inactive => !item.isActive,
  };
}

enum CatalogStockFilter {
  all,
  available,
  low;

  bool includes(CatalogItem item) => switch (this) {
    all => true,
    available => item.isActive && (item.stockQuantity ?? 0) > 0,
    low => item.isActive && CatalogStockLevel.of(item) == CatalogStockLevel.low,
  };
}

enum CatalogStockLevel {
  available,
  low,
  empty;

  static CatalogStockLevel of(CatalogItem item) =>
      switch (item.stockQuantity ?? 0) {
        <= 0 => empty,
        <= 5 => low,
        _ => available,
      };
}

class KatalogState {
  const KatalogState({
    this.allItems = const [],
    this.searchQuery = '',
    this.tab = CatalogTab.products,
    this.statusFilter = CatalogStatusFilter.all,
    this.stockFilter = CatalogStockFilter.all,
  });

  final List<CatalogItem> allItems;
  final String searchQuery;
  final CatalogTab tab;
  final CatalogStatusFilter statusFilter;
  final CatalogStockFilter stockFilter;

  bool get hasItemsForTab => allItems.any(tab.includes);

  List<CatalogItem> get filteredItems {
    final query = searchQuery.trim().toLowerCase();
    return allItems.where((item) {
      if (!tab.includes(item)) return false;
      if (tab != CatalogTab.categories && !statusFilter.includes(item)) {
        return false;
      }
      if (tab == CatalogTab.products && !stockFilter.includes(item)) {
        return false;
      }
      return query.isEmpty ||
          item.name.toLowerCase().contains(query) ||
          item.category.toLowerCase().contains(query) ||
          (item.sku?.toLowerCase().contains(query) ?? false) ||
          (item.barcode?.toLowerCase().contains(query) ?? false);
    }).toList();
  }

  int get activeCount => allItems.where((item) => item.isActive).length;
  int get barangCount => allItems.where((item) => item.isBarang).length;
  int get jasaCount => allItems.where((item) => item.isJasa).length;

  KatalogState copyWith({
    List<CatalogItem>? allItems,
    String? searchQuery,
    CatalogTab? tab,
    CatalogStatusFilter? statusFilter,
    CatalogStockFilter? stockFilter,
  }) {
    return KatalogState(
      allItems: allItems ?? this.allItems,
      searchQuery: searchQuery ?? this.searchQuery,
      tab: tab ?? this.tab,
      statusFilter: statusFilter ?? this.statusFilter,
      stockFilter: stockFilter ?? this.stockFilter,
    );
  }
}
