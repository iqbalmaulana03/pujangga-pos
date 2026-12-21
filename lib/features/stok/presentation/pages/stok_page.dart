import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router/app_router.dart';
import '../../../../app/theme/app_semantic_colors.dart';
import '../../../../app/theme/catalog_theme.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../core/utils/quantity_formatter.dart';
import '../../../../shared/widgets/barcode_scanner_page.dart';
import '../../domain/entities/stock_adjustment_request.dart';
import '../../domain/entities/stock_item.dart';
import '../controllers/stok_controller.dart';
import '../models/stok_state.dart';
import '../stock_style.dart';

extension _StockListTheme on BuildContext {
  ThemeData get _theme => Theme.of(this);
  bool get _isDark => _theme.brightness == Brightness.dark;
  Color get _background =>
      _isDark ? _theme.scaffoldBackgroundColor : StockStyle.background;
  Color get _controlBorder => _isDark ? catalogOutline : StockStyle.line;
  Color get _buttonForeground =>
      _isDark ? _theme.colorScheme.onPrimary : Colors.white;
  TextStyle get _title => StockStyle.title.copyWith(color: catalogInk);
  TextStyle get _secondaryText =>
      StockStyle.secondaryText.copyWith(color: catalogSecondary);
  BoxDecoration get _panel => BoxDecoration(
    color: catalogSurface,
    border: Border.all(color: catalogDivider),
    borderRadius: StockStyle.radius,
  );

  StatusColors _stockColors(StockLevel level) {
    if (!_isDark) {
      return (background: level.background, foreground: level.foreground);
    }
    final colors = _theme.extension<AppSemanticColors>()!;
    return switch (level) {
      StockLevel.available => colors.success,
      StockLevel.low => colors.warning,
      StockLevel.empty => colors.danger,
    };
  }
}

class StokPage extends ConsumerStatefulWidget {
  const StokPage({super.key});

  @override
  ConsumerState<StokPage> createState() => _StokPageState();
}

class _BarcodeStockDialog extends StatelessWidget {
  const _BarcodeStockDialog({
    required this.item,
    required this.quantityController,
  });

  final StockItem item;
  final TextEditingController quantityController;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final unit = item.unitLabel?.trim() ?? '';
    final stock = QuantityFormatter.format(item.currentStock);
    final stockLabel = unit.isEmpty ? stock : '$stock $unit';
    final secondary = StockStyle.secondaryText.copyWith(
      color: colors.onSurfaceVariant,
    );
    const padding = EdgeInsets.all(20);
    const buttonShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.all(Radius.circular(8)),
    );

    return BackdropFilter(
      enabled: theme.brightness == Brightness.dark,
      filter: ImageFilter.blur(sigmaX: 1, sigmaY: 1),
      child: AlertDialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
        constraints: const BoxConstraints(maxWidth: 358),
        backgroundColor: colors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: colors.outlineVariant),
        ),
        scrollable: true,
        titlePadding: padding.copyWith(bottom: 8),
        contentPadding: padding.copyWith(top: 0, bottom: 0),
        actionsPadding: padding,
        title: Text(
          'Tambah Stok',
          style: StockStyle.title.copyWith(
            color: colors.onSurface,
            fontSize: 18,
          ),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              item.name,
              style: StockStyle.title.copyWith(color: colors.onSurface),
            ),
            const SizedBox(height: 4),
            Text(
              '${stockItemMetadata(item)} • Stok saat ini: $stockLabel',
              style: secondary,
            ),
            const SizedBox(height: 16),
            TextField(
              controller: quantityController,
              autofocus: true,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              style: StockStyle.title.copyWith(
                color: colors.onSurface,
                fontFeatures: StockStyle.numbers,
              ),
              decoration: InputDecoration(
                labelText: 'Jumlah Tambah',
                floatingLabelBehavior: FloatingLabelBehavior.always,
                labelStyle: secondary,
                floatingLabelStyle: secondary,
                suffixText: unit.isEmpty ? null : unit,
                suffixStyle: secondary,
              ),
            ),
          ],
        ),
        actions: [
          OutlinedButton(
            style: OutlinedButton.styleFrom(
              foregroundColor: colors.onSurface,
              side: BorderSide(color: colors.outline),
              shape: buttonShape,
              minimumSize: const Size(64, 42),
            ),
            onPressed: () => Navigator.pop(context),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              shape: buttonShape,
              minimumSize: const Size(64, 42),
            ),
            onPressed: () {
              final quantity = QuantityFormatter.parse(quantityController.text);
              if (quantity != null && quantity > 0) {
                Navigator.pop(context, quantity);
              }
            },
            child: const Text('Tambah'),
          ),
        ],
      ),
    );
  }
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
      builder: (_) => _BarcodeStockDialog(
        item: selectedItem,
        quantityController: quantityController,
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
      style: TextStyle(fontFamily: 'Geist', color: context.catalogInk),
      child: ColoredBox(
        color: context._background,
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
                            style: TextStyle(
                              fontFamily: 'Geist',
                              fontSize: 14,
                              color: context._isDark
                                  ? context.catalogInk
                                  : null,
                            ),
                            decoration: InputDecoration(
                              hintText: 'Cari nama barang, kategori, atau SKU',
                              hintStyle: context._secondaryText,
                              prefixIcon: Icon(
                                Icons.search,
                                size: 20,
                                color: context._isDark
                                    ? context.catalogSecondary
                                    : null,
                              ),
                              filled: true,
                              fillColor: context.catalogControl,
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 12,
                              ),
                              border: OutlineInputBorder(
                                borderRadius: StockStyle.radius,
                                borderSide: BorderSide(
                                  color: context._controlBorder,
                                ),
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: StockStyle.radius,
                                borderSide: BorderSide(
                                  color: context._controlBorder,
                                ),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: StockStyle.radius,
                                borderSide: BorderSide(
                                  color: context.catalogAccent,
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
                              backgroundColor: context.catalogControl,
                              foregroundColor: context.catalogAccent,
                              minimumSize: const Size(0, 48),
                              shape: const RoundedRectangleBorder(
                                borderRadius: StockStyle.radius,
                              ),
                              side: BorderSide(color: context._controlBorder),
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
                              countColor: context
                                  ._stockColors(StockLevel.low)
                                  .foreground,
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
                        decoration: context._panel,
                        sliver: SliverList.builder(
                          itemCount: items.length,
                          itemBuilder: (context, index) => Column(
                            children: [
                              if (index > 0)
                                Divider(
                                  height: 1,
                                  color: context.catalogDivider,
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
                  Icon(
                    Icons.warning_amber_rounded,
                    color: context._isDark ? context.catalogDanger : null,
                  ),
                  const SizedBox(height: 12),
                  Text('Gagal memuat data stok', style: context._title),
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
      decoration: context._panel,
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
                    color: context._isDark && lowCount == 0
                        ? null
                        : context._stockColors(StockLevel.low).foreground,
                  ),
                ),
                Expanded(
                  child: _Metric(
                    label: 'Stok Habis',
                    value: '$emptyCount',
                    color: context._isDark && emptyCount == 0
                        ? null
                        : context._stockColors(StockLevel.empty).foreground,
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Divider(height: 1, color: context.catalogDivider),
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
  const _Metric({required this.label, required this.value, this.color});

  final String label;
  final String value;
  final Color? color;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisAlignment: MainAxisAlignment.spaceBetween,
    spacing: 2,
    children: [
      Text(label, style: context._secondaryText.copyWith(fontSize: 11)),
      Text(
        value,
        style: context._title.copyWith(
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
      Text(label, style: context._secondaryText),
      Text(
        value,
        style: context._title.copyWith(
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
                  ? context.catalogSelectedText
                  : context.catalogSecondary,
              fontWeight: FontWeight.w600,
            ),
            backgroundColor: context.catalogControl,
            selectedColor: context.catalogSelection,
            side: BorderSide(
              color: category == state.categoryFilter
                  ? context.catalogAccent
                  : context._controlBorder,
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
  const _SectionTitle({required this.title, this.count, this.countColor});

  final String title;
  final String? count;
  final Color? countColor;

  @override
  Widget build(BuildContext context) => Row(
    spacing: 8,
    children: [
      Expanded(child: Text(title, style: context._title)),
      if (count case final label?)
        Text(label, style: context._secondaryText.copyWith(color: countColor)),
    ],
  );
}

class _AttentionTile extends StatelessWidget {
  const _AttentionTile({required this.item, required this.onTap});

  final StockItem item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final warning = context._stockColors(StockLevel.low);
    return Material(
      color: context.catalogSurface,
      shape: RoundedRectangleBorder(
        borderRadius: StockStyle.radius,
        side: BorderSide(color: context.catalogDivider),
      ),
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 12),
        leading: Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(8),
            color: warning.background,
          ),
          child: Icon(Icons.warning_amber, size: 20, color: warning.foreground),
        ),
        title: Text(
          item.name,
          style: context._title,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        subtitle: Text(
          'Sisa stok: ${stockQuantityWithUnit(item.currentStock, item.unitLabel)} • ${item.category}',
          style: context._secondaryText,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        trailing: Icon(Icons.chevron_right, color: context.catalogSecondary),
        onTap: onTap,
      ),
    );
  }
}

class _StockRow extends StatelessWidget {
  const _StockRow({required this.item, required this.onTap});

  final StockItem item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final level = StockLevel.of(item);
    final colors = context._stockColors(level);
    return Material(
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
                      style: context._title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      stockItemMetadata(item),
                      style: context._secondaryText,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      CurrencyFormatter.format(item.sellingPrice),
                      style: context._secondaryText.copyWith(
                        fontFeatures: StockStyle.numbers,
                      ),
                    ),
                    if (!item.isActive)
                      Text('Nonaktif', style: context._secondaryText),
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
                      style: context._title.copyWith(
                        fontFeatures: StockStyle.numbers,
                      ),
                    ),
                    StockBadge(
                      label: level.label,
                      background: colors.background,
                      foreground: colors.foreground,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EmptyStock extends StatelessWidget {
  const _EmptyStock({required this.catalogEmpty, required this.onAddItem});

  final bool catalogEmpty;
  final VoidCallback onAddItem;

  @override
  Widget build(BuildContext context) => Container(
    decoration: context._panel,
    padding: const EdgeInsets.all(24),
    child: Column(
      children: [
        Container(
          padding: context._isDark ? const EdgeInsets.all(12) : null,
          decoration: context._isDark
              ? BoxDecoration(
                  color: context.catalogIcon,
                  borderRadius: StockStyle.radius,
                )
              : null,
          child: Icon(
            catalogEmpty
                ? Icons.inventory_2_outlined
                : Icons.filter_alt_off_outlined,
            size: context._isDark ? 24 : 32,
            color: context._isDark
                ? context.catalogSecondary
                : context.catalogAccent,
          ),
        ),
        const SizedBox(height: 12),
        Text(
          catalogEmpty
              ? 'Belum ada barang di katalog'
              : 'Tidak ada barang yang cocok',
          textAlign: TextAlign.center,
          style: context._title,
        ),
        const SizedBox(height: 4),
        Text(
          catalogEmpty
              ? 'Tambahkan produk di Katalog untuk mulai memantau stok.'
              : 'Ubah kata kunci pencarian atau filter kategori untuk melihat item lain.',
          textAlign: TextAlign.center,
          style: context._secondaryText,
        ),
        if (catalogEmpty) ...[
          const SizedBox(height: 16),
          FilledButton(
            onPressed: onAddItem,
            style: FilledButton.styleFrom(
              backgroundColor: context.catalogAccent,
              foregroundColor: context._buttonForeground,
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
