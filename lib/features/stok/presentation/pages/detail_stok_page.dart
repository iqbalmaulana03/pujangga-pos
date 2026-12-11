import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router/app_router.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../core/utils/quantity_formatter.dart';
import '../../domain/entities/stock_adjustment_request.dart';
import '../../domain/entities/stock_item.dart';
import '../../domain/entities/stock_movement.dart';
import '../controllers/stok_controller.dart';
import '../stock_style.dart';

class DetailStokPage extends ConsumerWidget {
  const DetailStokPage({required this.itemId, super.key});

  final String itemId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final itemAsync = ref.watch(stockItemDetailProvider(itemId));
    final movementAsync = ref.watch(stockMovementDetailProvider(itemId));
    void goBack() {
      if (context.canPop()) {
        context.pop();
      } else {
        context.go(AppRoutes.stock);
      }
    }

    return Scaffold(
      backgroundColor: StockStyle.background,
      appBar: AppBar(
        leading: BackButton(color: StockStyle.ink, onPressed: goBack),
        centerTitle: true,
        title: const Text('Detail Stok'),
        titleTextStyle: StockStyle.title.copyWith(fontSize: 18),
        backgroundColor: Colors.white,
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
                        onAdjust: () => showModalBottomSheet<void>(
                          context: context,
                          isScrollControlled: true,
                          builder: (_) => _AdjustmentSheet(item: item),
                        ),
                      ),
                      const SizedBox(height: 24),
                      Text(
                        'Histori Pergerakan',
                        style: StockStyle.title.copyWith(fontSize: 17),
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
                          decoration: StockStyle.panel,
                          sliver: SliverList.builder(
                            itemCount: movements.length,
                            itemBuilder: (context, index) => Column(
                              children: [
                                if (index > 0)
                                  const Divider(
                                    height: 1,
                                    color: StockStyle.line,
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
    return Container(
      decoration: StockStyle.panel,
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
                      style: StockStyle.title.copyWith(fontSize: 21),
                    ),
                    Text(
                      stockItemMetadata(item),
                      style: StockStyle.secondaryText,
                    ),
                  ],
                ),
              ),
              StockBadge(
                label: item.isActive ? 'Aktif' : 'Nonaktif',
                background: item.isActive
                    ? StockStyle.selection
                    : const Color(0xFFEEF0F2),
                foreground: item.isActive
                    ? StockStyle.primary
                    : StockStyle.secondary,
              ),
            ],
          ),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 14),
            child: Divider(height: 1, color: StockStyle.line),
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
                    const Text(
                      'Stok Saat Ini',
                      style: StockStyle.secondaryText,
                    ),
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
                          style: StockStyle.title.copyWith(
                            fontSize: 24,
                            fontFeatures: StockStyle.numbers,
                          ),
                        ),
                        StockBadge.level(level),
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
                    const Text('Harga Jual', style: StockStyle.secondaryText),
                    Text(
                      CurrencyFormatter.format(item.sellingPrice),
                      textAlign: TextAlign.end,
                      style: StockStyle.title.copyWith(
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
              backgroundColor: StockStyle.primary,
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
    decoration: StockStyle.panel,
    padding: const EdgeInsets.all(24),
    child: const Column(
      children: [
        Icon(
          Icons.history_toggle_off_rounded,
          size: 32,
          color: StockStyle.secondary,
        ),
        SizedBox(height: 12),
        Text('Belum ada histori stok', style: StockStyle.title),
        SizedBox(height: 4),
        Text(
          'Pergerakan stok dari transaksi dan penyesuaian manual akan muncul di sini.',
          textAlign: TextAlign.center,
          style: StockStyle.secondaryText,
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
    final deltaColor = change < 0
        ? StockLevel.empty.foreground
        : StockStyle.primary;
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
              color: const Color(0xFFEEF0F2),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, color: StockStyle.secondary, size: 20),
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
                      child: Text(label, style: StockStyle.title),
                    ),
                    Flexible(
                      flex: 2,
                      child: Align(
                        alignment: Alignment.topRight,
                        child: Text(
                          '$direction${stockQuantityWithUnit(change, unitLabel)}',
                          textAlign: TextAlign.end,
                          style: StockStyle.title.copyWith(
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
                        style: StockStyle.secondaryText,
                      ),
                    ),
                    Expanded(
                      child: Text(
                        transition,
                        textAlign: TextAlign.end,
                        style: StockStyle.secondaryText.copyWith(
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
                    style: StockStyle.secondaryText,
                  ),
                if (notes != null && notes.isNotEmpty)
                  Text(notes, style: StockStyle.secondaryText),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _AdjustmentSheet extends ConsumerStatefulWidget {
  const _AdjustmentSheet({required this.item});

  final StockItem item;

  @override
  ConsumerState<_AdjustmentSheet> createState() => _AdjustmentSheetState();
}

class _AdjustmentSheetState extends ConsumerState<_AdjustmentSheet> {
  final _formKey = GlobalKey<FormState>();
  final _quantityController = TextEditingController();
  final _notesController = TextEditingController();
  String _adjustmentType = 'manual_add';
  bool _isSubmitting = false;

  @override
  void dispose() {
    _quantityController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 20, 20, bottomInset + 20),
      child: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Sesuaikan Stok',
                style: Theme.of(context).textTheme.titleLarge
                    ?.copyWith(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 8),
              Text(
                widget.item.name,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              const SizedBox(height: 20),
              DropdownButtonFormField<String>(
                initialValue: _adjustmentType,
                decoration: const InputDecoration(
                  labelText: 'Jenis penyesuaian',
                ),
                items: const [
                  DropdownMenuItem(
                    value: 'manual_add',
                    child: Text('Tambah stok'),
                  ),
                  DropdownMenuItem(
                    value: 'manual_reduce',
                    child: Text('Kurangi stok'),
                  ),
                  DropdownMenuItem(
                    value: 'set_balance',
                    child: Text('Set stok akhir'),
                  ),
                ],
                onChanged: (value) {
                  if (value == null) {
                    return;
                  }
                  setState(() => _adjustmentType = value);
                },
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _quantityController,
                keyboardType: TextInputType.numberWithOptions(
                  decimal: true,
                  signed: _adjustmentType == 'set_balance',
                ),
                decoration: InputDecoration(
                  labelText: _adjustmentType == 'set_balance'
                      ? 'Stok akhir'
                      : 'Jumlah penyesuaian',
                ),
                validator: (value) {
                  final quantity = QuantityFormatter.parse(
                    value,
                    allowNegative: _adjustmentType == 'set_balance',
                  );
                  if (quantity == null) {
                    return 'Masukkan angka yang valid.';
                  }
                  if (_adjustmentType != 'set_balance' && quantity == 0) {
                    return 'Jumlah harus lebih dari 0.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _notesController,
                minLines: 2,
                maxLines: 4,
                decoration: const InputDecoration(
                  labelText: 'Catatan',
                  hintText: 'Contoh: stok opname, barang rusak, restock pagi',
                ),
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: _isSubmitting ? null : _submit,
                  child: Text(
                    _isSubmitting ? 'Menyimpan...' : 'Simpan Penyesuaian',
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    setState(() => _isSubmitting = true);
    try {
      await ref
          .read(stokControllerProvider.notifier)
          .submitAdjustment(
            StockAdjustmentRequest(
              itemId: widget.item.id,
              adjustmentType: _adjustmentType,
              quantity: QuantityFormatter.parse(
                _quantityController.text,
                allowNegative: _adjustmentType == 'set_balance',
              )!,
              notes: _notesController.text.trim().isEmpty
                  ? null
                  : _notesController.text.trim(),
            ),
          );

      if (!mounted) {
        return;
      }

      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Penyesuaian stok berhasil disimpan.')),
      );
    } catch (error) {
      if (!mounted) {
        return;
      }

      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(error.toString())));
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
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
            const Icon(Icons.inventory_2_outlined, size: 48),
            const SizedBox(height: 16),
            const Text(
              'Item stok tidak ditemukan',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            const Text(
              'Barang ini mungkin sudah dihapus atau bukan item bertipe barang.',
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
            const Icon(Icons.warning_amber_rounded, size: 48),
            const SizedBox(height: 16),
            Text(title, style: StockStyle.title, textAlign: TextAlign.center),
            TextButton(onPressed: onRetry, child: const Text('Coba lagi')),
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
