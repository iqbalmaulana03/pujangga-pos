import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/theme/catalog_theme.dart';
import '../../../../core/errors/app_exception.dart';
import '../../../../core/utils/quantity_formatter.dart';
import '../../../../core/utils/scaled_arithmetic.dart';
import '../../../pengaturan/presentation/controllers/pengaturan_settings_controller.dart';
import '../../domain/entities/stock_adjustment_request.dart';
import '../../domain/entities/stock_item.dart';
import '../controllers/stok_controller.dart';
import '../stock_style.dart';

class StockAdjustmentSheet extends ConsumerStatefulWidget {
  const StockAdjustmentSheet._({required this.item});

  final StockItem item;

  static Future<void> show(BuildContext context, StockItem item) async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      isDismissible: false,
      enableDrag: false,
      showDragHandle: false,
      requestFocus: false,
      constraints: const BoxConstraints(maxWidth: double.infinity),
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(12)),
      ),
      builder: (context) => Theme(
        data: CatalogTheme.of(context),
        child: StockAdjustmentSheet._(item: item),
      ),
    );
    if (saved == true && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Penyesuaian stok berhasil disimpan.')),
      );
    }
  }

  @override
  ConsumerState<StockAdjustmentSheet> createState() =>
      _StockAdjustmentSheetState();
}

class _StockAdjustmentSheetState extends ConsumerState<StockAdjustmentSheet> {
  static const _outline = OutlineInputBorder(
    borderRadius: BorderRadius.all(Radius.circular(8)),
    borderSide: BorderSide(color: CatalogTheme.searchBorder),
  );
  static const _inputDecoration = InputDecoration(
    filled: false,
    border: _outline,
    enabledBorder: _outline,
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.all(Radius.circular(8)),
      borderSide: BorderSide(color: StockStyle.primary, width: 1.4),
    ),
    contentPadding: EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    errorMaxLines: 3,
  );

  final _quantityController = TextEditingController();
  final _notesController = TextEditingController();
  String _adjustmentType = 'manual_add';
  bool _quantityEdited = false;
  bool _isSubmitting = false;
  String? _saveError;

  @override
  void dispose() {
    _quantityController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final item = widget.item;
    final unit = stockUnitLabel(item.unitLabel);
    final isSetBalance = _adjustmentType == 'set_balance';
    final isReduction = _adjustmentType == 'manual_reduce';
    final settings = isReduction ? ref.watch(appSettingsProvider) : null;
    final quantityLabel = isSetBalance ? 'Stok akhir' : 'Jumlah penyesuaian';
    final input = _readQuantity(
      allowNegativeStock: switch (settings) {
        AsyncData(:final value, isLoading: false) => value.stockAllowNegative,
        _ => null,
      },
    );
    final nextStock = input.nextStock;
    final quantity = input.quantity;

    return PopScope(
      canPop: !_isSubmitting,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.viewInsetsOf(context).bottom,
          ),
          child: SizedBox(
            width: double.infinity,
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 36,
                      height: 4,
                      decoration: BoxDecoration(
                        color: CatalogTheme.searchBorder,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: Semantics(
                          header: true,
                          child: Text(
                            'Sesuaikan Stok',
                            style: StockStyle.title.copyWith(fontSize: 20),
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Tutup penyesuaian stok',
                        color: StockStyle.secondary,
                        onPressed: _isSubmitting
                            ? null
                            : () => Navigator.of(context).pop(),
                        icon: const Icon(Icons.close),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(item.name, style: StockStyle.title),
                  const SizedBox(height: 4),
                  Text(
                    'Stok saat ini: ${stockQuantityWithUnit(item.currentStock, item.unitLabel)}',
                    style: StockStyle.secondaryText.copyWith(fontSize: 13),
                  ),
                  const SizedBox(height: 16),
                  const Divider(height: 1, color: StockStyle.line),
                  const SizedBox(height: 16),
                  const Text('Jenis penyesuaian'),
                  const SizedBox(height: 6),
                  DropdownButtonFormField<String>(
                    initialValue: _adjustmentType,
                    isExpanded: true,
                    decoration: _inputDecoration,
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
                    onChanged: _isSubmitting
                        ? null
                        : (value) => setState(() {
                            if (isSetBalance != (value == 'set_balance')) {
                              _quantityController.clear();
                              _quantityEdited = false;
                            }
                            _adjustmentType = value!;
                            _saveError = null;
                          }),
                  ),
                  const SizedBox(height: 16),
                  Text(quantityLabel),
                  const SizedBox(height: 6),
                  Row(
                    spacing: 8,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Semantics(
                          label: quantityLabel,
                          child: TextField(
                            controller: _quantityController,
                            enabled: !_isSubmitting,
                            keyboardType: TextInputType.numberWithOptions(
                              decimal: true,
                              signed: isSetBalance,
                            ),
                            decoration: _inputDecoration.copyWith(
                              errorText: _quantityEdited ? input.error : null,
                            ),
                            onChanged: (_) => setState(() {
                              _quantityEdited = true;
                              _saveError = null;
                            }),
                          ),
                        ),
                      ),
                      Container(
                        constraints: const BoxConstraints(
                          minWidth: 56,
                          maxWidth: 100,
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 13,
                        ),
                        decoration: _summaryDecoration,
                        child: Text(
                          unit,
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: StockStyle.secondary,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (isSetBalance || isReduction || nextStock != null) ...[
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      decoration: _summaryDecoration,
                      child: LayoutBuilder(
                        builder: (context, constraints) => Row(
                          spacing: 8,
                          children: [
                            Expanded(
                              child: Text(
                                'Stok setelah penyesuaian',
                                style: StockStyle.secondaryText.copyWith(
                                  fontSize: 13,
                                ),
                              ),
                            ),
                            ConstrainedBox(
                              constraints: BoxConstraints(
                                maxWidth: constraints.maxWidth * 0.45,
                              ),
                              child: Text(
                                nextStock == null && !isSetBalance
                                    ? '—'
                                    : '${QuantityFormatter.format(item.currentStock)} → '
                                          '${nextStock == null ? '—' : stockQuantityWithUnit(nextStock, item.unitLabel)}',
                                textAlign: TextAlign.end,
                                style: StockStyle.title.copyWith(
                                  fontFeatures: StockStyle.numbers,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  const Text('Catatan (opsional)'),
                  const SizedBox(height: 6),
                  Semantics(
                    label: 'Catatan (opsional)',
                    child: TextField(
                      controller: _notesController,
                      enabled: !_isSubmitting,
                      minLines: 2,
                      maxLines: 4,
                      decoration: isReduction
                          ? _inputDecoration.copyWith(
                              hintText: 'Tambahkan catatan penyesuaian...',
                            )
                          : _inputDecoration,
                    ),
                  ),
                  if (settings?.hasError == true)
                    TextButton(
                      onPressed: () => ref.invalidate(appSettingsProvider),
                      child: const Text(
                        'Gagal memuat pengaturan stok. Coba lagi',
                      ),
                    ),
                  if (_saveError case final error?) ...[
                    const SizedBox(height: 12),
                    Semantics(
                      liveRegion: true,
                      child: Text(
                        error,
                        style: TextStyle(color: theme.colorScheme.error),
                      ),
                    ),
                  ],
                  const SizedBox(height: 20),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(0, 48),
                      shape: const RoundedRectangleBorder(
                        borderRadius: BorderRadius.all(Radius.circular(8)),
                      ),
                    ),
                    onPressed: _isSubmitting || quantity == null
                        ? null
                        : () => _submit(quantity),
                    child: Text(
                      _isSubmitting ? 'Menyimpan...' : 'Simpan Penyesuaian',
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  static final _summaryDecoration = BoxDecoration(
    color: StockStyle.background,
    border: Border.all(color: CatalogTheme.searchBorder),
    borderRadius: BorderRadius.circular(8),
  );

  ({double? quantity, double? nextStock, String? error}) _readQuantity({
    required bool? allowNegativeStock,
  }) {
    final isSetBalance = _adjustmentType == 'set_balance';
    final quantity = QuantityFormatter.parse(
      _quantityController.text,
      allowNegative: isSetBalance,
    );
    if (quantity == null) {
      return (
        quantity: null,
        nextStock: null,
        error: 'Masukkan angka yang valid.',
      );
    }
    if (!isSetBalance && quantity <= 0) {
      return (
        quantity: null,
        nextStock: null,
        error: 'Jumlah harus lebih dari 0.',
      );
    }
    try {
      final normalized = ScaledArithmetic.inputQuantity(quantity);
      if (isSetBalance) {
        return (quantity: normalized, nextStock: normalized, error: null);
      }
      final item = widget.item;
      final isReduction = _adjustmentType == 'manual_reduce';
      if (isReduction) {
        if (allowNegativeStock == null) {
          return (quantity: null, nextStock: null, error: null);
        }
        if (!allowNegativeStock && normalized > item.currentStock) {
          final available = stockQuantityWithUnit(
            item.currentStock,
            item.unitLabel,
          );
          return (
            quantity: null,
            nextStock: null,
            error: 'Jumlah melebihi stok yang tersedia ($available).',
          );
        }
      }
      final delta = isReduction ? -normalized : normalized;
      final nextStock = ScaledArithmetic.addQuantity(item.currentStock, delta);
      return (quantity: normalized, nextStock: nextStock, error: null);
    } on FormatException catch (error) {
      return (quantity: null, nextStock: null, error: error.message);
    }
  }

  Future<void> _submit(double quantity) async {
    if (_isSubmitting) return;

    setState(() {
      _isSubmitting = true;
      _saveError = null;
    });
    FocusScope.of(context).unfocus();
    final notes = _notesController.text.trim();
    try {
      await ref
          .read(stokControllerProvider.notifier)
          .submitAdjustment(
            StockAdjustmentRequest(
              itemId: widget.item.id,
              adjustmentType: _adjustmentType,
              quantity: quantity,
              notes: notes.isEmpty ? null : notes,
            ),
          );
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _isSubmitting = false;
        _saveError = switch (error) {
          AppException(:final message) => message,
          FormatException(:final message) => message,
          _ => 'Penyesuaian stok gagal disimpan. Coba lagi.',
        };
      });
      return;
    }
    if (mounted) Navigator.of(context).pop(true);
  }
}
