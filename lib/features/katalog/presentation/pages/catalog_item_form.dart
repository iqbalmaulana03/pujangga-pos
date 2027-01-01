import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/theme/app_semantic_colors.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../../app/theme/catalog_theme.dart';
import '../../../../core/errors/app_exception.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../core/utils/quantity_formatter.dart';
import '../../../../shared/widgets/barcode_scanner_page.dart';
import '../../../laporan/presentation/controllers/laporan_controller.dart';
import '../../domain/entities/catalog_item.dart';
import '../../domain/entities/catalog_item_draft.dart';
import '../controllers/katalog_controller.dart';

enum CreatedCatalogItemType {
  product('barang'),
  service('jasa');

  const CreatedCatalogItemType(this.value);

  final String value;
}

extension _FormColors on BuildContext {
  ColorScheme? get darkScheme {
    final scheme = Theme.of(this).colorScheme;
    return scheme.brightness == Brightness.dark ? scheme : null;
  }

  TextStyle get hintStyle => TextStyle(fontSize: 11, color: catalogSecondary);
}

const _labelStyle = TextStyle(fontSize: 13, fontWeight: FontWeight.w600);
const _sectionStyle = TextStyle(fontSize: 16, fontWeight: FontWeight.w700);
const _numberKeyboard = TextInputType.numberWithOptions(decimal: true);

class CatalogItemForm extends ConsumerStatefulWidget {
  const CatalogItemForm({super.key, this.item});

  final CatalogItem? item;

  @override
  ConsumerState<CatalogItemForm> createState() => _CatalogItemFormState();
}

class _CatalogItemFormState extends ConsumerState<CatalogItemForm> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _category = TextEditingController();
  final _categoryFocus = FocusNode();
  final _price = TextEditingController();
  final _productCost = TextEditingController();
  final _serviceCost = TextEditingController();
  final _zeroCost = TextEditingController(text: '0');
  final _sku = TextEditingController();
  final _unit = TextEditingController();
  final _serviceLabel = TextEditingController();
  final _barcode = TextEditingController();
  final _stock = TextEditingController(text: '0');
  final _wholesalePrice = TextEditingController();
  final _wholesaleMin = TextEditingController();

  var _type = CreatedCatalogItemType.product;
  var _active = true;
  var _noServiceCost = false;
  var _wholesale = false;
  var _submitting = false;
  String? _cashError;
  double? _initialStock;

  bool get _isProduct => _type == CreatedCatalogItemType.product;
  bool get _isEditing => widget.item != null;
  TextEditingController get _cost =>
      _isProduct || _isEditing ? _productCost : _serviceCost;
  TextEditingController get _unitLabel =>
      _isProduct || _isEditing ? _unit : _serviceLabel;

  @override
  void initState() {
    super.initState();
    final item = widget.item;
    if (item == null) return;

    _type = item.isBarang
        ? CreatedCatalogItemType.product
        : CreatedCatalogItemType.service;
    _name.text = item.name;
    _category.text = item.category;
    _sku.text = item.sku ?? '';
    _barcode.text = item.barcode ?? '';
    _unit.text = item.unitLabel ?? '';
    _price.text = CurrencyFormatter.formatForInput(item.sellingPrice);
    _stock.text = QuantityFormatter.format(item.stockQuantity ?? 0);
    if (item.isBarang) {
      _initialStock = QuantityFormatter.parse(_stock.text, allowNegative: true);
    }
    if (item.costPrice case final cost?) {
      _productCost.text = CurrencyFormatter.formatForInput(cost);
    }
    _noServiceCost = item.isJasa && item.costPrice == 0;
    _active = item.isActive;
    if (item.wholesalePrice case final price?) {
      _wholesale = true;
      _wholesalePrice.text = CurrencyFormatter.formatForInput(price);
    }
    _wholesaleMin.text = item.wholesaleMinQuantity?.toString() ?? '';
  }

  @override
  void dispose() {
    _name.dispose();
    _category.dispose();
    _categoryFocus.dispose();
    _price.dispose();
    _productCost.dispose();
    _serviceCost.dispose();
    _zeroCost.dispose();
    _sku.dispose();
    _unit.dispose();
    _serviceLabel.dispose();
    _barcode.dispose();
    _stock.dispose();
    _wholesalePrice.dispose();
    _wholesaleMin.dispose();
    super.dispose();
  }

  Future<void> _scanBarcode() async {
    final barcode = await BarcodeScannerPage.scan(context);
    if (!mounted || barcode == null) return;
    _barcode.text = barcode;
  }

  void _clearCashError(String _) {
    if (_cashError != null) setState(() => _cashError = null);
  }

  Future<void> _submit() async {
    if (_submitting) return;

    final invalid = _form.currentState!.validateGranularly();
    if (invalid.isNotEmpty) {
      final field = invalid.first;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && field.mounted) {
          Scrollable.ensureVisible(
            field.context,
            duration: const Duration(milliseconds: 180),
            alignment: 0.15,
          );
        }
      });
      return;
    }

    FocusScope.of(context).unfocus();
    final type = _type;
    final stock = _isProduct ? _parseStock(_stock.text) : null;
    final cost = !_isProduct && _noServiceCost
        ? 0.0
        : double.tryParse(_cost.text.trim());
    final itemId = widget.item?.id;
    final draft = CatalogItemDraft(
      name: _name.text.trim(),
      category: _category.text.trim(),
      itemType: type.value,
      sellingPrice: double.parse(_price.text.trim()),
      isActive: _active,
      sku: _sku.text.trim(),
      unitLabel: _unitLabel.text.trim(),
      barcode: _isProduct ? _barcode.text.trim() : null,
      stockQuantity: stock,
      preserveStock: stock != null && stock == _initialStock,
      costPrice: cost,
      wholesalePrice: _wholesale
          ? double.parse(_wholesalePrice.text.trim())
          : null,
      wholesaleMinQuantity: _wholesale
          ? int.parse(_wholesaleMin.text.trim())
          : null,
    );

    setState(() {
      _submitting = true;
      _cashError = null;
    });

    try {
      final addedStockValue = itemId == null
          ? (stock ?? 0) * (cost ?? 0)
          : await _stockValueIncrease(itemId, draft);
      if (!mounted) return;
      if (!addedStockValue.isFinite) {
        throw AppException(
          'validation_error',
          _isEditing
              ? 'Nilai stok terlalu besar.'
              : 'Nilai stok awal terlalu besar.',
        );
      }
      if (addedStockValue > 0) {
        final metrics = await ref.read(capitalMetricsProvider.future);
        if (!mounted) return;
        if (addedStockValue > metrics.currentCash) {
          final cash = CurrencyFormatter.format(metrics.currentCash);
          final total = CurrencyFormatter.format(addedStockValue);
          setState(() {
            _cashError = _isEditing
                ? 'Stok gagal disimpan. Penambahan nilai stok $total '
                      'melebihi sisa kas $cash.'
                : 'Sisa kas $cash. Stok awal ${QuantityFormatter.format(stock!)} '
                      '× ${CurrencyFormatter.format(cost!)} = $total. '
                      'Kurangi stok awal untuk menyimpan.';
          });
          return;
        }
      }

      await ref
          .read(katalogControllerProvider.notifier)
          .saveItem(draft, itemId: itemId);
      if (!mounted) return;

      final messenger = ScaffoldMessenger.of(context);
      final dark = context.darkScheme;
      final success = Theme.of(context).extension<AppSemanticColors>()?.success;
      if (_isEditing) {
        context.pop();
      } else {
        context.pop(type);
      }
      messenger.showSnackBar(
        SnackBar(
          backgroundColor: dark?.surface ?? CatalogTheme.ink,
          shape: dark == null
              ? null
              : RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                  side: BorderSide(color: dark.outlineVariant),
                ),
          behavior: SnackBarBehavior.floating,
          content: Row(
            children: [
              Icon(
                Icons.check_circle_outline,
                color: dark == null
                    ? const Color(0xFFA7E8C3)
                    : success?.foreground ??
                          AppSemanticColors.dark.success.foreground,
                size: 18,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  _isEditing
                      ? 'Item berhasil diperbarui.'
                      : 'Item baru berhasil disimpan.',
                  style: TextStyle(
                    fontFamily: 'Geist',
                    color: dark?.onSurface ?? Colors.white,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor:
              context.darkScheme?.errorContainer ?? CatalogTheme.danger,
          content: Text(
            error is AppException
                ? error.message
                : 'Item gagal disimpan. Coba lagi.',
            style: TextStyle(
              color: context.darkScheme?.onErrorContainer ?? Colors.white,
            ),
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<double> _stockValueIncrease(
    String itemId,
    CatalogItemDraft draft,
  ) async {
    final cost = draft.costPrice ?? 0;
    final stock = draft.stockQuantity ?? 0;
    if (!draft.isBarang || cost <= 0 || (!draft.preserveStock && stock <= 0)) {
      return 0;
    }

    final current = await ref
        .read(catalogRepositoryProvider)
        .getItemById(itemId);
    final currentStock = current?.stockQuantity ?? 0;
    final nextStock = draft.preserveStock ? currentStock : stock;
    final currentValue = currentStock > 0
        ? currentStock * (current?.costPrice ?? 0)
        : 0.0;
    final nextValue = nextStock > 0 ? nextStock * cost : 0.0;
    return nextValue - currentValue;
  }

  double? _parseStock(String? value) =>
      QuantityFormatter.parse(value, allowNegative: _isEditing);

  void _adjustStock(int amount) {
    final stock = _parseStock(_stock.text) ?? 0;
    _stock.text = QuantityFormatter.format(
      (stock + amount).clamp(-999999, 999999),
    );
    _clearCashError(_stock.text);
  }

  @override
  Widget build(BuildContext context) {
    final theme = CatalogTheme.listTheme(context);
    final canvas = context.darkScheme == null
        ? CatalogTheme.background
        : theme.scaffoldBackgroundColor;
    final catalog = ref.watch(katalogControllerProvider).value;
    final categories = <String>{
      if (catalog != null)
        for (final item in catalog.allItems)
          if (item.itemType == _type.value && item.category.trim().isNotEmpty)
            item.category,
    }.toList()..sort();
    final disabledCost = !_isProduct && _noServiceCost;

    return Theme(
      data: theme.copyWith(
        colorScheme: theme.colorScheme.copyWith(error: context.catalogDanger),
      ),
      child: PopScope(
        canPop: !_submitting,
        child: Scaffold(
          backgroundColor: canvas,
          appBar: AppBar(
            backgroundColor: canvas,
            foregroundColor: theme.colorScheme.onSurface,
            elevation: 0,
            scrolledUnderElevation: 0,
            titleSpacing: 0,
            systemOverlayStyle: AppTheme.systemBars(theme.brightness),
            leading: IconButton(
              tooltip: 'Kembali',
              icon: const BackButtonIcon(),
              onPressed: _submitting ? null : () => context.pop(),
            ),
            title: Text(
              _isEditing ? 'Edit Item' : 'Tambah Item',
              style: const TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.6,
              ),
            ),
            bottom: PreferredSize(
              preferredSize: const Size.fromHeight(1),
              child: Divider(height: 1, color: context.catalogDivider),
            ),
          ),
          body: Column(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 600),
                      child: IgnorePointer(
                        ignoring: _submitting,
                        child: Form(
                          key: _form,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            spacing: 12,
                            children: [
                              _Section(
                                title: 'Informasi Umum',
                                icon: Icons.info_outline,
                                children: [
                                  _Field(
                                    controller: _name,
                                    label: 'Nama Item',
                                    placeholder: _isProduct
                                        ? 'Contoh: Kopi Susu Aren'
                                        : 'Contoh: Kalibrasi Mesin Espresso',
                                    validator: (value) =>
                                        _required(value, 'Nama item'),
                                  ),
                                  _categoryField(categories),
                                  _typeSelector(),
                                ],
                              ),
                              _Section(
                                title: 'Harga & Biaya',
                                icon: Icons.payments_outlined,
                                children: [
                                  _Field(
                                    controller: _price,
                                    label: 'Harga Jual',
                                    placeholder: '0',
                                    currency: true,
                                    validator: (value) =>
                                        _positive(value, 'Harga jual'),
                                  ),
                                  _Field(
                                    key: ValueKey(_type),
                                    controller: disabledCost
                                        ? _zeroCost
                                        : _cost,
                                    label: _isProduct
                                        ? 'Harga Modal'
                                        : 'Biaya Langsung per Layanan',
                                    optional: _isProduct,
                                    placeholder: '0',
                                    currency: true,
                                    enabled: !disabledCost,
                                    helper:
                                        'Biaya kosong berarti belum diketahui.',
                                    validator: disabledCost
                                        ? null
                                        : _validateCost,
                                    onChanged: _clearCashError,
                                  ),
                                  if (!_isProduct) _zeroCostOption(),
                                  _FieldPair(
                                    first: _Field(
                                      controller: _sku,
                                      label: 'SKU',
                                      optional: true,
                                      placeholder: 'ABC-123',
                                    ),
                                    second: _Field(
                                      controller: _unitLabel,
                                      label: _isProduct
                                          ? 'Satuan'
                                          : 'Label Jasa',
                                      optional: true,
                                      placeholder: _isProduct
                                          ? 'pcs'
                                          : 'layanan',
                                    ),
                                  ),
                                  if (_isProduct)
                                    _Field(
                                      controller: _barcode,
                                      label: 'Barcode',
                                      optional: true,
                                      placeholder: 'Pindai atau masukkan kode',
                                      action: IconButton(
                                        onPressed: _scanBarcode,
                                        tooltip: 'Pindai barcode',
                                        icon: Icon(
                                          Icons.qr_code_scanner,
                                          size: 20,
                                          color: context.catalogAccent,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                              _Section(
                                children: [
                                  _ToggleRow(
                                    label: 'Harga Grosir',
                                    value: _wholesale,
                                    onChanged: (value) =>
                                        setState(() => _wholesale = value),
                                  ),
                                  if (_wholesale)
                                    _FieldPair(
                                      first: _Field(
                                        controller: _wholesalePrice,
                                        label: 'Harga Grosir',
                                        placeholder: '0',
                                        currency: true,
                                        validator: (value) =>
                                            _positive(value, 'Harga grosir'),
                                      ),
                                      second: _Field(
                                        controller: _wholesaleMin,
                                        label: 'Min. Pembelian',
                                        placeholder: '2',
                                        keyboard: TextInputType.number,
                                        validator: (value) {
                                          final min = int.tryParse(
                                            (value ?? '').trim(),
                                          );
                                          return min == null || min <= 1
                                              ? 'Masukkan minimal 2.'
                                              : null;
                                        },
                                      ),
                                    ),
                                ],
                              ),
                              if (_isProduct)
                                _Section(
                                  title: 'Manajemen Stok',
                                  icon: Icons.inventory_2_outlined,
                                  children: [
                                    _Field(
                                      controller: _stock,
                                      label: 'Stok Awal',
                                      keyboard: TextInputType.numberWithOptions(
                                        decimal: true,
                                        signed: _isEditing,
                                      ),
                                      helper: _isEditing
                                          ? 'Perubahan stok dicatat dalam log inventaris.'
                                          : 'Stok awal dicatat dalam log inventaris.',
                                      action: _isEditing
                                          ? _stockControls()
                                          : null,
                                      validator: (value) =>
                                          _parseStock(value) == null
                                          ? (_isEditing
                                                ? 'Masukkan angka yang valid.'
                                                : 'Masukkan stok nol atau lebih.')
                                          : null,
                                      onChanged: _clearCashError,
                                    ),
                                  ],
                                ),
                              _Section(
                                children: [
                                  _ToggleRow(
                                    label: 'Status Aktif',
                                    helper: 'Tampilkan item untuk transaksi.',
                                    value: _active,
                                    onChanged: (value) =>
                                        setState(() => _active = value),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              _actions(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _stockControls() {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          tooltip: 'Kurangi stok',
          onPressed: () => _adjustStock(-1),
          icon: const Icon(Icons.remove),
        ),
        IconButton(
          tooltip: 'Tambah stok',
          onPressed: () => _adjustStock(1),
          icon: const Icon(Icons.add),
        ),
      ],
    );
  }

  Widget _categoryField(List<String> categories) {
    return LayoutBuilder(
      builder: (context, constraints) => RawAutocomplete<String>(
        textEditingController: _category,
        focusNode: _categoryFocus,
        optionsBuilder: (value) {
          final query = value.text.trim().toLowerCase();
          return categories.where(
            (category) => category.toLowerCase().contains(query),
          );
        },
        fieldViewBuilder: (_, controller, focusNode, onSubmitted) => _Field(
          controller: controller,
          focusNode: focusNode,
          label: 'Kategori',
          placeholder: 'Pilih atau ketik kategori',
          validator: (value) => _required(value, 'Kategori'),
          onSubmitted: (_) => onSubmitted(),
        ),
        optionsViewBuilder: (context, onSelected, options) => Align(
          alignment: Alignment.topLeft,
          child: Material(
            color: context.catalogSurface,
            borderRadius: BorderRadius.circular(8),
            elevation: 3,
            child: SizedBox(
              width: constraints.maxWidth,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 160),
                child: ListView.builder(
                  padding: EdgeInsets.zero,
                  shrinkWrap: true,
                  itemCount: options.length,
                  itemBuilder: (context, index) {
                    final category = options.elementAt(index);
                    return ListTile(
                      textColor: Theme.of(context).colorScheme.onSurface,
                      title: Text(category),
                      onTap: () => onSelected(category),
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _typeSelector() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 4,
      children: [
        const Text('Tipe Item', style: _labelStyle),
        DecoratedBox(
          decoration: BoxDecoration(
            color:
                context.darkScheme?.surfaceContainerHighest ??
                const Color(0xFFF0F2F1),
            borderRadius: BorderRadius.circular(9),
          ),
          child: Padding(
            padding: const EdgeInsets.all(3),
            child: Row(
              spacing: 4,
              children: [
                _typeButton(
                  CreatedCatalogItemType.product,
                  'Produk',
                  Icons.inventory_2_outlined,
                ),
                _typeButton(
                  CreatedCatalogItemType.service,
                  'Layanan',
                  Icons.build_outlined,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _typeButton(CreatedCatalogItemType type, String label, IconData icon) {
    final selected = _type == type;
    return Expanded(
      child: Semantics(
        selected: selected,
        child: OutlinedButton.icon(
          onPressed: () {
            if (selected) return;
            setState(() {
              _type = type;
              _cashError = null;
            });
          },
          icon: Icon(icon, size: 16),
          label: Text(label),
          style: OutlinedButton.styleFrom(
            foregroundColor: selected
                ? context.catalogSelectedText
                : context.catalogSecondary,
            backgroundColor: selected
                ? context.catalogSelection
                : Colors.transparent,
            minimumSize: const Size(0, 44),
            padding: const EdgeInsets.symmetric(horizontal: 4),
            side: BorderSide(
              color: selected
                  ? (context.darkScheme?.outline ?? const Color(0xFFB8CAF4))
                  : Colors.transparent,
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(7),
            ),
          ),
        ),
      ),
    );
  }

  Widget _zeroCostOption() {
    return Material(
      color: context.catalogSelection,
      borderRadius: BorderRadius.circular(8),
      child: CheckboxListTile(
        value: _noServiceCost,
        activeColor: context.catalogAccent,
        checkColor: context.darkScheme?.onPrimary ?? Colors.white,
        onChanged: (value) => setState(() => _noServiceCost = value ?? false),
        controlAffinity: ListTileControlAffinity.leading,
        visualDensity: VisualDensity.compact,
        contentPadding: const EdgeInsets.symmetric(horizontal: 4),
        title: Text(
          'Tanpa biaya dasar — ${CurrencyFormatter.format(0)}',
          style: TextStyle(
            color: context.darkScheme == null
                ? const Color(0xFF26497D)
                : context.catalogSelectedText,
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }

  Widget _actions() {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: context.catalogSurface,
        border: Border(top: BorderSide(color: context.catalogDivider)),
      ),
      child: SafeArea(
        top: false,
        minimum: const EdgeInsets.fromLTRB(16, 11, 16, 11),
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              spacing: 9,
              children: [
                if (_cashError case final message?)
                  Semantics(
                    liveRegion: true,
                    child: Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color:
                            context.darkScheme?.errorContainer ??
                            const Color(0xFFFDE9E8),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: context.darkScheme == null
                              ? const Color(0xFFEAC3C5)
                              : const Color(0xFF6E3A49),
                        ),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: 9,
                        children: [
                          Icon(
                            Icons.error_outline,
                            color: context.catalogDanger,
                            size: 19,
                          ),
                          Expanded(
                            child: Text.rich(
                              TextSpan(
                                style: TextStyle(
                                  color: context.catalogDanger,
                                  fontSize: 12,
                                ),
                                children: [
                                  const TextSpan(
                                    text: 'Kas tidak cukup\n',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 13,
                                    ),
                                  ),
                                  TextSpan(text: message),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                FilledButton.icon(
                  onPressed: _submitting ? null : _submit,
                  icon: const Icon(Icons.check, size: 18),
                  label: Text(
                    _submitting
                        ? 'Menyimpan…'
                        : _isEditing
                        ? 'Simpan Perubahan'
                        : 'Simpan Item',
                  ),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(0, 46),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String? _required(String? value, String label) =>
      (value ?? '').trim().isEmpty ? '$label wajib diisi.' : null;

  String? _positive(String? value, String label) {
    final amount = double.tryParse((value ?? '').trim());
    return amount == null || !amount.isFinite || amount <= 0
        ? '$label harus lebih dari 0.'
        : null;
  }

  String? _validateCost(String? value) {
    final text = (value ?? '').trim();
    if (text.isEmpty) return null;
    final amount = double.tryParse(text);
    return amount == null || !amount.isFinite || amount < 0
        ? 'Biaya harus berupa angka nol atau positif.'
        : null;
  }
}

class _Section extends StatelessWidget {
  const _Section({this.title, this.icon, required this.children});

  final String? title;
  final IconData? icon;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: context.catalogSurface,
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: context.catalogDivider),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 11,
        children: [
          if (title case final label?)
            Row(
              spacing: 8,
              children: [
                Icon(icon, size: 18, color: context.catalogAccent),
                Flexible(
                  child: Semantics(
                    header: true,
                    child: Text(label, style: _sectionStyle),
                  ),
                ),
              ],
            ),
          ...children,
        ],
      ),
    );
  }
}

class _FieldPair extends StatelessWidget {
  const _FieldPair({required this.first, required this.second});

  final Widget first;
  final Widget second;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 10,
      children: [
        Expanded(child: first),
        Expanded(child: second),
      ],
    );
  }
}

class _Field extends StatelessWidget {
  const _Field({
    super.key,
    required this.controller,
    required this.label,
    this.placeholder,
    this.optional = false,
    this.currency = false,
    this.enabled = true,
    this.helper,
    this.keyboard,
    this.action,
    this.focusNode,
    this.validator,
    this.onChanged,
    this.onSubmitted,
  });

  final TextEditingController controller;
  final String label;
  final String? placeholder;
  final bool optional;
  final bool currency;
  final bool enabled;
  final String? helper;
  final TextInputType? keyboard;
  final Widget? action;
  final FocusNode? focusNode;
  final FormFieldValidator<String>? validator;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;

  @override
  Widget build(BuildContext context) {
    OutlineInputBorder border(Color color, [double width = 1]) =>
        OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide(color: color, width: width),
        );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 4,
      children: [
        ExcludeSemantics(
          child: Text.rich(
            TextSpan(
              style: _labelStyle,
              children: [
                TextSpan(text: label),
                if (optional)
                  TextSpan(text: ' (opsional)', style: context.hintStyle),
              ],
            ),
          ),
        ),
        Semantics(
          label: optional ? '$label (opsional)' : label,
          child: TextFormField(
            key: ValueKey(label),
            controller: controller,
            focusNode: focusNode,
            enabled: enabled,
            keyboardType: currency ? _numberKeyboard : keyboard,
            textInputAction: TextInputAction.next,
            autovalidateMode: AutovalidateMode.onUserInteraction,
            validator: validator,
            onChanged: onChanged,
            onFieldSubmitted: onSubmitted,
            style: TextStyle(
              color: enabled ? null : context.catalogSecondary,
              fontSize: 14,
              fontFeatures: (currency || keyboard != null)
                  ? const [FontFeature.tabularFigures()]
                  : null,
            ),
            decoration: InputDecoration(
              isDense: true,
              filled: true,
              fillColor: enabled
                  ? context.catalogControl
                  : context.catalogDisabledControl,
              constraints: const BoxConstraints(minHeight: 44),
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 10,
                vertical: 12,
              ),
              hintText: placeholder,
              hintStyle: TextStyle(
                color:
                    context.darkScheme?.onSurfaceVariant ??
                    const Color(0xFF586C7D),
              ),
              prefixIcon: currency
                  ? Padding(
                      padding: const EdgeInsetsDirectional.only(
                        start: 10,
                        end: 6,
                      ),
                      child: Text(
                        CurrencyFormatter.symbol,
                        style: TextStyle(
                          color: context.catalogSecondary,
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    )
                  : null,
              prefixIconConstraints: const BoxConstraints(
                minWidth: 0,
                minHeight: 0,
              ),
              suffixIcon: action,
              suffixIconConstraints: const BoxConstraints(
                minWidth: 44,
                minHeight: 44,
              ),
              enabledBorder: border(context.catalogChipBorder),
              disabledBorder: border(
                context.darkScheme?.outlineVariant ?? context.catalogChipBorder,
              ),
              focusedBorder: border(context.catalogAccent, 2),
              errorBorder: border(context.catalogDanger),
              focusedErrorBorder: border(context.catalogDanger, 2),
              errorStyle: TextStyle(fontSize: 11, color: context.catalogDanger),
              errorMaxLines: 3,
            ),
          ),
        ),
        if (helper case final text?) Text(text, style: context.hintStyle),
      ],
    );
  }
}

class _ToggleRow extends StatelessWidget {
  const _ToggleRow({
    required this.label,
    required this.value,
    required this.onChanged,
    this.helper,
  });

  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;
  final String? helper;

  @override
  Widget build(BuildContext context) {
    return MergeSemantics(
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        spacing: 12,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 3,
              children: [
                Text(label, style: _sectionStyle),
                if (helper case final text?)
                  Text(text, style: context.hintStyle),
              ],
            ),
          ),
          Switch(
            value: value,
            onChanged: onChanged,
            activeThumbColor: context.darkScheme?.onPrimary ?? Colors.white,
            activeTrackColor: context.catalogAccent,
            inactiveThumbColor: context.darkScheme?.onSurface ?? Colors.white,
            inactiveTrackColor:
                context.darkScheme?.surfaceContainerHighest ??
                const Color(0xFFD9DFE3),
          ),
        ],
      ),
    );
  }
}
