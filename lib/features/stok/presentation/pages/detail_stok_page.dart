import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router/app_router.dart';
import '../../../../app/theme/app_semantic_colors.dart';
import '../../../../app/theme/catalog_theme.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../core/utils/quantity_formatter.dart';
import '../../domain/entities/stock_item.dart';
import '../../domain/entities/stock_movement.dart';
import '../controllers/stok_controller.dart';
import '../stock_style.dart';
import '../widgets/stock_adjustment_sheet.dart';

extension _StockDetailStyle on BuildContext {
  bool get _isDark => Theme.of(this).brightness == Brightness.dark;

  AppSemanticColors get _statusColors =>
      Theme.of(this).extension<AppSemanticColors>() ??
      (_isDark ? AppSemanticColors.dark : AppSemanticColors.light);

  BoxDecoration get _panel => BoxDecoration(
    color: catalogSurface,
    border: Border.all(color: catalogDivider),
    borderRadius: StockStyle.radius,
  );

  TextStyle get _title => StockStyle.title.copyWith(color: catalogInk);
  TextStyle get _secondaryText =>
      StockStyle.secondaryText.copyWith(color: catalogSecondary);
}

class DetailStokPage extends ConsumerWidget {
  const DetailStokPage({required this.itemId, super.key});

  final String itemId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final itemAsync = ref.watch(stockItemDetailProvider(itemId));
    final movementAsync = ref.watch(stockMovementDetailProvider(itemId));
    final theme = Theme.of(context);

    void goBack() {
      if (context.canPop()) {
        context.pop();
      } else {
        context.go(AppRoutes.stock);
      }
    }

    return Scaffold(
      backgroundColor: context._isDark
          ? theme.scaffoldBackgroundColor
          : StockStyle.background,
      appBar: AppBar(
        leading: BackButton(color: context.catalogInk, onPressed: goBack),
        centerTitle: false,
        title: const Text('Detail Stok'),
        titleTextStyle: context._title.copyWith(fontSize: 20),
        backgroundColor: context.catalogSurface,
        shape: context._isDark
            ? Border(bottom: BorderSide(color: context.catalogDivider))
            : null,
        elevation: 0,
        scrolledUnderElevation: 0,
      ),
      body: itemAsync.when(
        data: (item) {
          if (item == null) return _MissingItemState(onBack: goBack);

          return CustomScrollView(
            slivers: [
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
                sliver: SliverToBoxAdapter(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _ItemSummaryCard(
                        item: item,
                        onAdjust: () =>
                            StockAdjustmentSheet.show(context, item),
                      ),
                      const SizedBox(height: 24),
                      Text(
                        'Histori Pergerakan',
                        style: context._title.copyWith(fontSize: 17),
                      ),
                    ],
                  ),
                ),
              ),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                sliver: movementAsync.when(
                  data: (movements) => movements.isEmpty
                      ? const SliverToBoxAdapter(child: _EmptyHistory())
                      : DecoratedSliver(
                          decoration: context._panel,
                          sliver: SliverList.builder(
                            itemCount: movements.length,
                            itemBuilder: (context, index) => Column(
                              children: [
                                if (index > 0)
                                  Divider(
                                    height: 1,
                                    color: context.catalogDivider,
                                  ),
                                _MovementTile(
                                  movement: movements[index],
                                  unitLabel: item.unitLabel,
                                ),
                              ],
                            ),
                          ),
                        ),
                  loading: () => const SliverToBoxAdapter(
                    child: Center(child: CircularProgressIndicator()),
                  ),
                  error: (_, _) => SliverToBoxAdapter(
                    child: _ErrorState(
                      title: 'Gagal memuat histori stok',
                      onRetry: () =>
                          ref.invalidate(stockMovementDetailProvider(itemId)),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => _ErrorState(
          title: 'Gagal memuat detail stok',
          onRetry: () {
            ref.invalidate(stockItemDetailProvider(itemId));
            ref.invalidate(stockMovementDetailProvider(itemId));
          },
        ),
      ),
    );
  }
}

class _ItemSummaryCard extends StatelessWidget {
  const _ItemSummaryCard({required this.item, required this.onAdjust});

  final StockItem item;
  final VoidCallback onAdjust;

  @override
  Widget build(BuildContext context) {
    final level = StockLevel.of(item);
    final status = context._statusColors;
    final levelColors = switch (level) {
      StockLevel.available => status.success,
      StockLevel.low => status.warning,
      StockLevel.empty => status.danger,
    };
    final scheme = Theme.of(context).colorScheme;
    return Container(
      decoration: context._panel,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            spacing: 8,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 4,
                  children: [
                    Text(
                      item.name,
                      style: context._title.copyWith(fontSize: 21),
                    ),
                    Text(
                      stockItemMetadata(item),
                      style: context._secondaryText,
                    ),
                  ],
                ),
              ),
              StockBadge(
                label: item.isActive ? 'Aktif' : 'Nonaktif',
                background: item.isActive
                    ? context.catalogSelection
                    : context.catalogIcon,
                foreground: item.isActive
                    ? context.catalogSelectedText
                    : context.catalogSecondary,
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 14),
            child: Divider(height: 1, color: context.catalogDivider),
          ),
          Row(
            spacing: 12,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: 3,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 4,
                  children: [
                    Text('Stok Saat Ini', style: context._secondaryText),
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          stockQuantityWithUnit(
                            item.currentStock,
                            item.unitLabel,
                          ),
                          style: context._title.copyWith(
                            fontSize: 24,
                            fontFeatures: StockStyle.numbers,
                          ),
                        ),
                        context._isDark
                            ? StockBadge(
                                label: level.label,
                                background: levelColors.background,
                                foreground: levelColors.foreground,
                              )
                            : StockBadge.level(level),
                      ],
                    ),
                  ],
                ),
              ),
              Expanded(
                flex: 2,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  spacing: 4,
                  children: [
                    Text('Harga Jual', style: context._secondaryText),
                    Text(
                      CurrencyFormatter.format(item.sellingPrice),
                      textAlign: TextAlign.end,
                      style: context._title.copyWith(
                        fontSize: 17,
                        fontFeatures: StockStyle.numbers,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: onAdjust,
            icon: const Icon(Icons.tune_rounded, size: 20),
            label: const Text('Sesuaikan Stok'),
            style: FilledButton.styleFrom(
              backgroundColor: context.catalogAccent,
              foregroundColor: context._isDark
                  ? scheme.onPrimary
                  : Colors.white,
              minimumSize: const Size(0, 48),
              shape: const RoundedRectangleBorder(
                borderRadius: StockStyle.radius,
              ),
              textStyle: const TextStyle(
                fontFamily: 'Geist',
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyHistory extends StatelessWidget {
  const _EmptyHistory();

  @override
  Widget build(BuildContext context) => Container(
    decoration: context._panel,
    padding: const EdgeInsets.all(24),
    child: Column(
      children: [
        Icon(
          Icons.history_toggle_off_rounded,
          size: 32,
          color: context.catalogSecondary,
        ),
        const SizedBox(height: 12),
        Text('Belum ada histori stok', style: context._title),
        const SizedBox(height: 4),
        Text(
          'Pergerakan stok dari transaksi dan penyesuaian manual akan muncul di sini.',
          textAlign: TextAlign.center,
          style: context._secondaryText,
        ),
      ],
    ),
  );
}

class _MovementTile extends StatelessWidget {
  const _MovementTile({required this.movement, required this.unitLabel});

  final StockMovement movement;
  final String? unitLabel;

  @override
  Widget build(BuildContext context) {
    final (label, icon) = switch ((
      movement.movementType,
      movement.referenceType,
    )) {
      ('stock_in', 'initial_stock') => (
        'Stok awal katalog',
        Icons.inventory_2_outlined,
      ),
      ('stock_in', _) => (
        'Tambah stok dari katalog',
        Icons.inventory_2_outlined,
      ),
      ('stock_out', _) => (
        'Kurangi stok dari katalog',
        Icons.inventory_2_outlined,
      ),
      ('catalog_edit', _) => (
        'Perubahan stok dari katalog',
        Icons.inventory_2_outlined,
      ),
      ('sale', _) => ('Penjualan', Icons.shopping_bag_outlined),
      ('manual_add', _) => ('Tambah stok manual', Icons.add_box_outlined),
      ('manual_reduce', _) => (
        'Kurangi stok manual',
        Icons.indeterminate_check_box_outlined,
      ),
      ('set_balance', _) => ('Set stok akhir', Icons.inventory_outlined),
      _ => ('Pergerakan stok', Icons.history),
    };
    final change = movement.quantityChange;
    final direction = change > 0 ? '+' : '';
    final deltaColor = switch (change) {
      < 0 => context._statusColors.danger.foreground,
      > 0 => context.catalogAccent,
      _ => context.catalogSecondary,
    };
    final notes = movement.notes?.trim();
    final reference = movement.referenceId;
    final transition =
        '${QuantityFormatter.format(movement.quantityBefore)} → '
        '${stockQuantityWithUnit(movement.quantityAfter, unitLabel)}';

    return Padding(
      padding: const EdgeInsets.all(12),
      child: Row(
        spacing: 12,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: context.catalogIcon,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(
              icon,
              color: change > 0
                  ? context.catalogAccent
                  : context.catalogSecondary,
              size: 20,
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 4,
              children: [
                Row(
                  spacing: 8,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      flex: 3,
                      child: Text(label, style: context._title),
                    ),
                    Flexible(
                      flex: 2,
                      child: Align(
                        alignment: Alignment.topRight,
                        child: Text(
                          '$direction${stockQuantityWithUnit(change, unitLabel)}',
                          textAlign: TextAlign.end,
                          style: context._title.copyWith(
                            color: deltaColor,
                            fontFeatures: StockStyle.numbers,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                Row(
                  spacing: 8,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        _formatDateTime(movement.createdAt),
                        style: context._secondaryText,
                      ),
                    ),
                    Expanded(
                      child: Text(
                        transition,
                        textAlign: TextAlign.end,
                        style: context._secondaryText.copyWith(
                          fontFeatures: StockStyle.numbers,
                        ),
                      ),
                    ),
                  ],
                ),
                if (reference != null)
                  Text(
                    movement.referenceType == 'transaction' ||
                            movement.movementType == 'sale'
                        ? 'Transaksi #$reference'
                        : 'Referensi #$reference',
                    style: context._secondaryText,
                  ),
                if (notes != null && notes.isNotEmpty)
                  Text(notes, style: context._secondaryText),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MissingItemState extends StatelessWidget {
  const _MissingItemState({required this.onBack});

  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.inventory_2_outlined,
              color: context.catalogSecondary,
              size: 48,
            ),
            const SizedBox(height: 16),
            Text(
              'Item stok tidak ditemukan',
              style: context._title.copyWith(fontSize: 18),
            ),
            const SizedBox(height: 8),
            Text(
              'Barang ini mungkin sudah dihapus atau bukan item bertipe barang.',
              style: context._secondaryText.copyWith(fontSize: 14),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            FilledButton(onPressed: onBack, child: const Text('Kembali')),
          ],
        ),
      ),
    );
  }
}

class _ErrorState extends StatelessWidget {
  const _ErrorState({required this.title, required this.onRetry});

  final String title;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.warning_amber_rounded,
              color: context._statusColors.warning.foreground,
              size: 48,
            ),
            const SizedBox(height: 16),
            Text(title, style: context._title, textAlign: TextAlign.center),
            TextButton(
              style: TextButton.styleFrom(
                foregroundColor: context.catalogAccent,
              ),
              onPressed: onRetry,
              child: const Text('Coba lagi'),
            ),
          ],
        ),
      ),
    );
  }
}

String _formatDateTime(DateTime value) {
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'Mei',
    'Jun',
    'Jul',
    'Agu',
    'Sep',
    'Okt',
    'Nov',
    'Des',
  ];

  final hour = value.hour.toString().padLeft(2, '0');
  final minute = value.minute.toString().padLeft(2, '0');
  return '${value.day} ${months[value.month - 1]} ${value.year}, $hour:$minute';
}
