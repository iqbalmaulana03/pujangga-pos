import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/services/app_startup_service.dart';
import '../../../../core/services/dataset_generation.dart';
import '../../../../core/services/mutation_revision.dart';
import '../../data/datasources/catalog_local_data_source.dart';
import '../../data/repositories/catalog_repository_impl.dart';
import '../../domain/entities/catalog_item.dart';
import '../../domain/entities/catalog_item_draft.dart';
import '../../domain/repositories/catalog_repository.dart';
import '../models/katalog_state.dart';

final catalogLocalDataSourceProvider = Provider<CatalogLocalDataSource>((ref) {
  return CatalogLocalDataSource(database: ref.watch(appDatabaseProvider));
});

final catalogRepositoryProvider = Provider<CatalogRepository>((ref) {
  return CatalogRepositoryImpl(
    localDataSource: ref.watch(catalogLocalDataSourceProvider),
  );
});

final katalogControllerProvider =
    AsyncNotifierProvider.autoDispose<KatalogController, KatalogState>(
      KatalogController.new,
    );

final catalogItemProvider = FutureProvider.autoDispose
    .family<CatalogItem?, String>((ref, itemId) {
      ref.watch(datasetGenerationProvider);
      ref.watch(mutationRevisionProvider.select((r) => (r.catalog, r.stock)));
      return ref.watch(catalogRepositoryProvider).getItemById(itemId);
    });

class KatalogController extends AsyncNotifier<KatalogState> {
  int? _datasetGeneration;
  CatalogTab? _tabAfterReload;
  final _updatingStatus = <String>{};

  @override
  Future<KatalogState> build() async {
    final buildRef = ref;
    final generation = buildRef.watch(datasetGenerationProvider);
    ref.watch(mutationRevisionProvider.select((r) => (r.catalog, r.stock)));
    final repository = buildRef.watch(catalogRepositoryProvider);
    final items = await repository.getItems();
    if (!buildRef.mounted) return KatalogState(allItems: items);

    final previous = _datasetGeneration == generation
        ? state.value ?? const KatalogState()
        : const KatalogState();
    _datasetGeneration = generation;
    if (_tabAfterReload case final tab?) {
      _tabAfterReload = null;
      return KatalogState(allItems: items, tab: tab);
    }
    return previous.copyWith(allItems: items);
  }

  void showCreatedItemIn(CatalogTab tab) {
    final current = state.value;
    if (current == null) {
      _tabAfterReload = tab;
      return;
    }
    state = AsyncData(KatalogState(allItems: current.allItems, tab: tab));
  }

  void updateSearch(String value) =>
      _updateView((current) => current.copyWith(searchQuery: value));

  void selectTab(CatalogTab tab) =>
      _updateView((current) => current.copyWith(tab: tab));

  void updateStatusFilter(CatalogStatusFilter filter) =>
      _updateView((current) => current.copyWith(statusFilter: filter));

  void toggleStockFilter(CatalogStockFilter filter) => _updateView(
    (current) => current.copyWith(
      stockFilter: current.stockFilter == filter
          ? CatalogStockFilter.all
          : filter,
    ),
  );

  void resetFilters() => _updateView(
    (current) => KatalogState(allItems: current.allItems, tab: current.tab),
  );

  Future<void> refresh() {
    ref.invalidateSelf();
    return future.then<void>((_) {}, onError: (Object _, StackTrace _) {});
  }

  Future<void> saveItem(CatalogItemDraft draft, {String? itemId}) {
    final repository = ref.read(catalogRepositoryProvider);
    return ref.read(mutationRevisionProvider.notifier).commit(
      {MutationDomain.catalog},
      () => itemId == null
          ? repository.createItem(draft)
          : repository.updateItem(itemId, draft),
    );
  }

  bool isUpdatingItemStatus(String itemId) => _updatingStatus.contains(itemId);

  Future<bool> updateItemStatus({
    required String itemId,
    required bool isActive,
  }) async {
    final catalog = state;
    if (catalog.isLoading ||
        catalog.hasError ||
        catalog.value?.allItems.any(
              (item) => item.id == itemId && item.isActive != isActive,
            ) !=
            true ||
        !_updatingStatus.add(itemId)) {
      return false;
    }
    final keepAlive = ref.keepAlive();
    try {
      final repository = ref.read(catalogRepositoryProvider);
      final revisions = ref.read(mutationRevisionProvider.notifier);
      await revisions.commit({
        MutationDomain.catalog,
      }, () => repository.updateItemStatus(itemId: itemId, isActive: isActive));
      return true;
    } finally {
      _updatingStatus.remove(itemId);
      keepAlive.close();
    }
  }

  void _updateView(KatalogState Function(KatalogState) update) {
    final current = state.value;
    if (current != null) state = AsyncData(update(current));
  }
}
