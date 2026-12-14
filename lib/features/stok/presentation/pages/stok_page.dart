import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router/app_router.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../core/utils/quantity_formatter.dart';
import '../../../../shared/widgets/barcode_scanner_page.dart';
import '../../domain/entities/stock_adjustment_request.dart';
import '../../domain/entities/stock_item.dart';
import '../controllers/stok_controller.dart';
import '../models/stok_state.dart';
import '../stock_style.dart';

class StokPage extends ConsumerStatefulWidget {
  const StokPage({super.key});

  @override
  ConsumerState<StokPage> createState() => _StokPageState();
}

class _StokPageState extends ConsumerState<StokPage> {
  final _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _scanAndAddStock() async {
    final barcode = await BarcodeScannerPage.scan(context);
    if (!mounted || barcode == null) return;

    final state = ref.read(stokControllerProvider).asData?.value;
    StockItem? item;
    for (final candidate in state?.allItems ?? const <StockItem>[]) {
      if (candidate.barcode == barcode) {
        item = candidate;
        break;
      }
    }

    if (item == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Barcode $barcode belum terdaftar di katalog.')),
      );
      return;
    }
    final selectedItem = item;

    final quantityController = TextEditingController();
    final navigator = Navigator.of(context, rootNavigator: true);
    final quantityRoute = DialogRoute<double>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Tambah Stok'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(selectedItem.name),
            const SizedBox(height: 12),
            TextField(
              controller: quantityController,
              autofocus: true,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: const InputDecoration(labelText: 'Jumlah barang'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () {
              final value = QuantityFormatter.parse(quantityController.text);
              if (value != null && value > 0) {
                Navigator.pop(dialogContext, value);
              }
            },
            child: const Text('Tambah'),
          ),
        ],
      ),
    );
    final quantity = await navigator.push<double>(quantityRoute);
    // The route result is available as soon as it starts popping. Keep the
    // TextField controller alive until the reverse transition has removed
    // the dialog subtree and its inherited-widget dependents.
    await quantityRoute.completed;
    quantityController.dispose();
    if (!mounted || quantity == null) return;

    try {
      await ref
          .read(stokControllerProvider.notifier)
          .submitAdjustment(
            StockAdjustmentRequest(
              itemId: selectedItem.id,
              adjustmentType: 'manual_add',
              quantity: quantity,
              notes: 'Tambah stok melalui pemindaian barcode',
            ),
          );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Stok ${selectedItem.name} bertambah ${QuantityFormatter.format(quantity)}.',
          ),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Gagal menambah stok: $error')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final stock = ref.watch(stokControllerProvider);
    final controller = ref.read(stokControllerProvider.notifier);
    ref.listen(stokControllerProvider, (_, next) {
      final query = next.asData?.value.searchQuery;
      if (query != null && query != _searchController.text) {
        _searchController.text = query;
      }
    });

    return DefaultTextStyle.merge(
      style: const TextStyle(fontFamily: 'Geist', color: StockStyle.ink),
      child: ColoredBox(
        color: StockStyle.background,
        child: stock.when(
          data: (state) {
            final attention = state.lowStockItems
                .where((item) => StockLevel.of(item) == StockLevel.low)
                .toList();
            final items = state.filteredItems;
            return RefreshIndicator(
              onRefresh: controller.refresh,
              child: CustomScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                slivers: [
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                    sliver: SliverToBoxAdapter(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _StockSummary(
                            state: state,
                            lowCount: attention.length,
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: _searchController,
                            onChanged: controller.updateSearch,
                            style: const TextStyle(
                              fontFamily: 'Geist',
                              fontSize: 14,
                            ),
                            decoration: InputDecoration(
                              hintText: 'Cari nama barang, kategori, atau SKU',
                              hintStyle: StockStyle.secondaryText,
                              prefixIcon: const Icon(Icons.search, size: 20),
                              filled: true,
                              fillColor: Colors.white,
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 12,
                              ),
                              border: OutlineInputBorder(
                                borderRadius: StockStyle.radius,
                                borderSide: const BorderSide(
                                  color: StockStyle.line,
                                ),
                              ),
                              enabledBorder: const OutlineInputBorder(
                                borderRadius: StockStyle.radius,
                                borderSide: BorderSide(color: StockStyle.line),
                              ),
                              focusedBorder: const OutlineInputBorder(
                                borderRadius: StockStyle.radius,
                                borderSide: BorderSide(
                                  color: StockStyle.primary,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                          OutlinedButton.icon(
                            onPressed: _scanAndAddStock,
                            icon: const Icon(Icons.qr_code_scanner, size: 20),
                            label: const Text(
                              'Pindai Barcode untuk Tambah Stok',
                              textAlign: TextAlign.center,
                            ),
                            style: OutlinedButton.styleFrom(
                              backgroundColor: Colors.white,
                              foregroundColor: StockStyle.primary,
                              minimumSize: const Size(0, 48),
                              shape: const RoundedRectangleBorder(
                                borderRadius: StockStyle.radius,
                              ),
                              side: const BorderSide(color: StockStyle.line),
                              textStyle: const TextStyle(
                                fontFamily: 'Geist',
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          _CategoryFilters(
                            state: state,
                            onSelected: controller.updateCategoryFilter,
                          ),
                          const SizedBox(height: 12),
                          if (attention.isNotEmpty) ...[
                            _SectionTitle(
                              title: 'Perlu Perhatian',
                              count: '${attention.length} item',
                              countColor: StockLevel.low.foreground,
                            ),
                            for (final item in attention.take(2)) ...[
                              const SizedBox(height: 8),
                              _AttentionTile(
                                item: item,
                                onTap: () => _openDetail(item),
                              ),
                            ],
                            const SizedBox(height: 16),
                          ],
                          _SectionTitle(
                            title: 'Daftar Stok Barang',
                            count: items.isEmpty
                                ? null
                                : '${items.length} barang',
                          ),
                          if (items.isEmpty) ...[
                            const SizedBox(height: 8),
                            _EmptyStock(
                              catalogEmpty: state.allItems.isEmpty,
                              onAddItem: () =>
                                  context.push(AppRoutes.catalogCreate),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  if (items.isNotEmpty)
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                      sliver: DecoratedSliver(
                        decoration: StockStyle.panel,
                        sliver: SliverList.builder(
                          itemCount: items.length,
                          itemBuilder: (context, index) => Column(
                            children: [
                              if (index > 0)
                                const Divider(
                                  height: 1,
                                  color: StockStyle.line,
                                ),
                              _StockRow(
                                item: items[index],
                                onTap: () => _openDetail(items[index]),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            );
          },
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (_, _) => Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.warning_amber_rounded),
                  const SizedBox(height: 12),
                  const Text('Gagal memuat data stok', style: StockStyle.title),
                  TextButton(
                    onPressed: controller.refresh,
                    child: const Text('Coba lagi'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _openDetail(StockItem item) {
    FocusScope.of(context).unfocus();
    context.push('${AppRoutes.stock}/${item.id}');
  }
}

class _StockSummary extends StatelessWidget {
  const _StockSummary({required this.state, required this.lowCount});

  final StokState state;
  final int lowCount;

  @override
  Widget build(BuildContext context) {
    final emptyCount = state.allItems
        .where((item) => StockLevel.of(item) == StockLevel.empty)
        .length;
    return Container(
      decoration: StockStyle.panel,
      padding: const EdgeInsets.all(12),
      child: Column(
        children: [
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 8,
              children: [
                Expanded(
                  child: _Metric(
                    label: 'Barang Dipantau',
                    value: '${state.totalItems}',
                  ),
                ),
                Expanded(
                  child: _Metric(
                    label: 'Stok Menipis',
                    value: '$lowCount',
                    color: StockLevel.low.foreground,
                  ),
                ),
                Expanded(
                  child: _Metric(
                    label: 'Stok Habis',
                    value: '$emptyCount',
                    color: StockLevel.empty.foreground,
                  ),
                ),
              ],
            ),
          ),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 8),
            child: Divider(height: 1, color: StockStyle.line),
          ),
          Row(
            spacing: 8,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _Valuation(
                  label: 'Nilai Aset Stok',
                  value: CurrencyFormatter.format(state.liveAssetValuation),
                ),
              ),
              Expanded(
                child: _Valuation(
                  label: 'Stok Mati',
                  value: CurrencyFormatter.format(state.deadStockValuation),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric({
    required this.label,
    required this.value,
    this.color = StockStyle.ink,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisAlignment: MainAxisAlignment.spaceBetween,
    spacing: 2,
    children: [
      Text(label, style: StockStyle.secondaryText.copyWith(fontSize: 11)),
      Text(
        value,
        style: StockStyle.title.copyWith(
          fontSize: 23,
          color: color,
          fontFeatures: StockStyle.numbers,
        ),
      ),
    ],
  );
}

class _Valuation extends StatelessWidget {
  const _Valuation({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 6,
    runSpacing: 2,
    children: [
      Text(label, style: StockStyle.secondaryText),
      Text(
        value,
        style: StockStyle.title.copyWith(
          fontSize: 12,
          fontFeatures: StockStyle.numbers,
        ),
      ),
    ],
  );
}

class _CategoryFilters extends StatelessWidget {
  const _CategoryFilters({required this.state, required this.onSelected});

  final StokState state;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    child: Row(
      spacing: 8,
      children: [
        for (final category in state.categories)
          ChoiceChip(
            label: Text(category == 'semua' ? 'Semua Kategori' : category),
            selected: category == state.categoryFilter,
            onSelected: (_) => onSelected(category),
            showCheckmark: false,
            labelStyle: TextStyle(
              fontFamily: 'Geist',
              color: category == state.categoryFilter
                  ? StockStyle.primary
                  : StockStyle.secondary,
              fontWeight: FontWeight.w600,
            ),
            backgroundColor: Colors.white,
            selectedColor: StockStyle.selection,
            side: BorderSide(
              color: category == state.categoryFilter
                  ? StockStyle.primary
                  : StockStyle.line,
            ),
            shape: const RoundedRectangleBorder(
              borderRadius: StockStyle.radius,
            ),
          ),
      ],
    ),
  );
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({
    required this.title,
    this.count,
    this.countColor = StockStyle.secondary,
  });

  final String title;
  final String? count;
  final Color countColor;

  @override
  Widget build(BuildContext context) => Row(
    spacing: 8,
    children: [
      Expanded(child: Text(title, style: StockStyle.title)),
      if (count case final label?)
        Text(
          label,
          style: StockStyle.secondaryText.copyWith(color: countColor),
        ),
    ],
  );
}

class _AttentionTile extends StatelessWidget {
  const _AttentionTile({required this.item, required this.onTap});

  final StockItem item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: StockStyle.radius,
      side: BorderSide(color: StockStyle.line),
    ),
    clipBehavior: Clip.antiAlias,
    child: ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 12),
      leading: Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(8),
          color: StockLevel.low.background,
        ),
        child: Icon(
          Icons.warning_amber,
          size: 20,
          color: StockLevel.low.foreground,
        ),
      ),
      title: Text(
        item.name,
        style: StockStyle.title,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: Text(
        'Sisa stok: ${stockQuantityWithUnit(item.currentStock, item.unitLabel)} • ${item.category}',
        style: StockStyle.secondaryText,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      ),
      trailing: const Icon(Icons.chevron_right, color: StockStyle.secondary),
      onTap: onTap,
    ),
  );
}

class _StockRow extends StatelessWidget {
  const _StockRow({required this.item, required this.onTap});

  final StockItem item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    type: MaterialType.transparency,
    child: InkWell(
      borderRadius: StockStyle.radius,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          spacing: 12,
          children: [
            Expanded(
              flex: 3,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 2,
                children: [
                  Text(
                    item.name,
                    style: StockStyle.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    stockItemMetadata(item),
                    style: StockStyle.secondaryText,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    CurrencyFormatter.format(item.sellingPrice),
                    style: StockStyle.secondaryText.copyWith(
                      fontFeatures: StockStyle.numbers,
                    ),
                  ),
                  if (!item.isActive)
                    const Text('Nonaktif', style: StockStyle.secondaryText),
                ],
              ),
            ),
            Expanded(
              flex: 2,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                spacing: 5,
                children: [
                  Text(
                    stockQuantityWithUnit(item.currentStock, item.unitLabel),
                    textAlign: TextAlign.end,
                    style: StockStyle.title.copyWith(
                      fontFeatures: StockStyle.numbers,
                    ),
                  ),
                  StockBadge.level(StockLevel.of(item)),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _EmptyStock extends StatelessWidget {
  const _EmptyStock({required this.catalogEmpty, required this.onAddItem});

  final bool catalogEmpty;
  final VoidCallback onAddItem;

  @override
  Widget build(BuildContext context) => Container(
    decoration: StockStyle.panel,
    padding: const EdgeInsets.all(24),
    child: Column(
      children: [
        Icon(
          catalogEmpty
              ? Icons.inventory_2_outlined
              : Icons.filter_alt_off_outlined,
          size: 32,
          color: StockStyle.primary,
        ),
        const SizedBox(height: 12),
        Text(
          catalogEmpty
              ? 'Belum ada barang di katalog'
              : 'Tidak ada barang yang cocok',
          textAlign: TextAlign.center,
          style: StockStyle.title,
        ),
        const SizedBox(height: 4),
        Text(
          catalogEmpty
              ? 'Tambahkan produk di Katalog untuk mulai memantau stok.'
              : 'Ubah kata kunci pencarian atau filter kategori untuk melihat item lain.',
          textAlign: TextAlign.center,
          style: StockStyle.secondaryText,
        ),
        if (catalogEmpty) ...[
          const SizedBox(height: 16),
          FilledButton(
            onPressed: onAddItem,
            style: FilledButton.styleFrom(
              backgroundColor: StockStyle.primary,
              foregroundColor: Colors.white,
              minimumSize: const Size(0, 48),
              shape: const RoundedRectangleBorder(
                borderRadius: StockStyle.radius,
              ),
            ),
            child: const Text('Tambah Item'),
          ),
        ],
      ],
    ),
  );
}
