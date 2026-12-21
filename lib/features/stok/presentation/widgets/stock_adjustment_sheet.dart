import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/theme/app_semantic_colors.dart';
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
    final saved = await Navigator.of(context).push(
      _StockAdjustmentRoute(
        localizations: MaterialLocalizations.of(context),
        builder: (_) => StockAdjustmentSheet._(item: item),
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

class _StockAdjustmentRoute extends ModalBottomSheetRoute<bool> {
  _StockAdjustmentRoute({
    required MaterialLocalizations localizations,
    required super.builder,
  }) : super(
         isScrollControlled: true,
         useSafeArea: true,
         isDismissible: false,
         enableDrag: false,
         showDragHandle: false,
         requestFocus: false,
         constraints: const BoxConstraints(maxWidth: double.infinity),
         barrierLabel: localizations.scrimLabel,
       );

  // Read the live theme because showModalBottomSheet captures the scrim color.
  @override
  Color get barrierColor =>
      Theme.of(navigator!.context).bottomSheetTheme.modalBarrierColor ??
      Colors.black54;

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) {
    final theme = CatalogTheme.listTheme(context);
    final isDark = theme.brightness == Brightness.dark;
    return Theme(
      data: theme.copyWith(
        bottomSheetTheme: theme.bottomSheetTheme.copyWith(
          modalBackgroundColor: theme.colorScheme.surface,
          shape: RoundedRectangleBorder(
            borderRadius: const BorderRadius.vertical(top: Radius.circular(12)),
            side: isDark
                ? BorderSide(color: theme.colorScheme.outlineVariant)
                : BorderSide.none,
          ),
        ),
      ),
      child: super.buildPage(context, animation, secondaryAnimation),
    );
  }
}

class _StockAdjustmentSheetState extends ConsumerState<StockAdjustmentSheet> {
  static const _outline = OutlineInputBorder(
    borderRadius: BorderRadius.all(Radius.circular(8)),
    borderSide: BorderSide(color: CatalogTheme.searchBorder),
  );
  static const _lightInputDecoration = InputDecoration(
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
    final isDark = theme.brightness == Brightness.dark;
    final colors = theme.colorScheme;
    final isReduction = _adjustmentType == 'manual_reduce';
    final isSetBalance = _adjustmentType == 'set_balance';
    final isDarkReduction = isDark && isReduction;
    final isDarkSetBalance = isDark && isSetBalance;
    final useDarkValidationColors = isDarkReduction || isDarkSetBalance;
    final disabledSaveColors = useDarkValidationColors
        ? theme.extension<AppSemanticColors>()?.neutral
        : null;
    final titleStyle = StockStyle.title.copyWith(color: colors.onSurface);
    final secondaryStyle = StockStyle.secondaryText.copyWith(
      color: colors.onSurfaceVariant,
      fontSize: 13,
    );
    final outline = isDark ? colors.outline : CatalogTheme.searchBorder;
    final inputDecoration = isDark
        ? _lightInputDecoration.copyWith(
            filled: true,
            border: _inputBorder(outline),
            enabledBorder: _inputBorder(outline),
            focusedBorder: _inputBorder(colors.primary, width: 1.4),
            errorBorder: _inputBorder(colors.error),
            focusedErrorBorder: _inputBorder(colors.error, width: 1.4),
          )
        : _lightInputDecoration;
    final labelStyle = isDark
        ? TextStyle(
            color: colors.onSurfaceVariant,
            fontSize: 12,
            fontWeight: FontWeight.w500,
          )
        : null;
    const controlRadius = BorderRadius.all(Radius.circular(8));
    final summaryDecoration = BoxDecoration(
      color: isDark ? colors.surfaceContainerHighest : StockStyle.background,
      border: Border.all(color: outline),
      borderRadius: controlRadius,
    );
    final item = widget.item;
    final unit = stockUnitLabel(item.unitLabel);
    final unitStyle = theme.textTheme.bodyMedium?.copyWith(
      color: colors.onSurfaceVariant,
    );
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
                        color: outline,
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
                            style: titleStyle.copyWith(fontSize: 20),
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Tutup penyesuaian stok',
                        color: colors.onSurfaceVariant,
                        onPressed: _isSubmitting
                            ? null
                            : () => Navigator.of(context).pop(),
                        icon: const Icon(Icons.close),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(item.name, style: titleStyle),
                  const SizedBox(height: 4),
                  Text(
                    'Stok saat ini: ${stockQuantityWithUnit(item.currentStock, item.unitLabel)}',
                    style: secondaryStyle,
                  ),
                  const SizedBox(height: 16),
                  Divider(
                    height: 1,
                    color: isDark ? colors.outlineVariant : StockStyle.line,
                  ),
                  const SizedBox(height: 16),
                  Text('Jenis penyesuaian', style: labelStyle),
                  const SizedBox(height: 6),
                  DropdownButtonFormField<String>(
                    initialValue: _adjustmentType,
                    isExpanded: true,
                    decoration: inputDecoration,
                    dropdownColor: isDark ? colors.surface : null,
                    iconEnabledColor: isDark ? colors.onSurfaceVariant : null,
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
                  Text(quantityLabel, style: labelStyle),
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
                            style: isDarkSetBalance
                                ? theme.textTheme.bodyLarge?.copyWith(
                                    fontFeatures: StockStyle.numbers,
                                  )
                                : null,
                            keyboardType: TextInputType.numberWithOptions(
                              decimal: true,
                              signed: isSetBalance,
                            ),
                            decoration: inputDecoration.copyWith(
                              errorText: _quantityEdited ? input.error : null,
                              errorStyle: useDarkValidationColors
                                  ? TextStyle(color: colors.error)
                                  : null,
                              suffixIcon: isDarkSetBalance
                                  ? Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                        vertical: 12,
                                      ),
                                      decoration: BoxDecoration(
                                        border: BorderDirectional(
                                          start: BorderSide(
                                            color: colors.outlineVariant,
                                          ),
                                        ),
                                      ),
                                      child: Center(
                                        widthFactor: 1,
                                        heightFactor: 1,
                                        child: Text(
                                          unit,
                                          textAlign: TextAlign.center,
                                          style: unitStyle,
                                        ),
                                      ),
                                    )
                                  : null,
                              suffixIconConstraints: isDarkSetBalance
                                  ? const BoxConstraints(
                                      minWidth: 48,
                                      minHeight: 48,
                                      maxWidth: 100,
                                    )
                                  : null,
                            ),
                            onChanged: (_) => setState(() {
                              _quantityEdited = true;
                              _saveError = null;
                            }),
                          ),
                        ),
                      ),
                      if (!isDarkSetBalance)
                        Container(
                          constraints: const BoxConstraints(
                            minWidth: 56,
                            maxWidth: 100,
                          ),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 13,
                          ),
                          decoration: summaryDecoration,
                          child: Text(
                            unit,
                            textAlign: TextAlign.center,
                            style: unitStyle,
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
                      decoration: switch ((isDarkSetBalance, isDarkReduction)) {
                        (true, _) => BoxDecoration(
                          color: colors.surfaceContainerHighest,
                          borderRadius: controlRadius,
                        ),
                        (_, true) => summaryDecoration.copyWith(
                          border: Border.all(color: colors.outlineVariant),
                        ),
                        _ => summaryDecoration,
                      },
                      child: LayoutBuilder(
                        builder: (context, constraints) => Row(
                          spacing: 8,
                          children: [
                            Expanded(
                              child: Text(
                                'Stok setelah penyesuaian',
                                style: secondaryStyle,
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
                                style: titleStyle.copyWith(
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
                  Text('Catatan (opsional)', style: labelStyle),
                  const SizedBox(height: 6),
                  Semantics(
                    label: 'Catatan (opsional)',
                    child: TextField(
                      controller: _notesController,
                      enabled: !_isSubmitting,
                      minLines: 2,
                      maxLines: 4,
                      decoration: isReduction
                          ? inputDecoration.copyWith(
                              hintText: 'Tambahkan catatan penyesuaian...',
                            )
                          : inputDecoration,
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
                      disabledBackgroundColor: disabledSaveColors?.background,
                      disabledForegroundColor: disabledSaveColors?.foreground,
                      shape: const RoundedRectangleBorder(
                        borderRadius: controlRadius,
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

  OutlineInputBorder _inputBorder(Color color, {double width = 1}) =>
      _outline.copyWith(
        borderSide: BorderSide(color: color, width: width),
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
