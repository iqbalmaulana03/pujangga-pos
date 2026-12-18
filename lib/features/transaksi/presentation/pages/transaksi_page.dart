import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router/app_router.dart';
import '../../../../core/errors/app_exception.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../core/utils/quantity_formatter.dart';
import '../../../../core/utils/scaled_arithmetic.dart';
import '../../../../app/theme/app_semantic_colors.dart';
import '../../../../app/theme/catalog_theme.dart';
import '../../../pengaturan/presentation/controllers/pengaturan_settings_controller.dart';
import '../../../karyawan/presentation/controllers/employee_controller.dart';
import '../../domain/entities/transaksi_cart_item.dart';
import '../../domain/entities/transaksi_item.dart';
import '../../domain/entities/transaksi_receipt.dart';
import '../../../../shared/widgets/barcode_scanner_page.dart';
import '../controllers/transaksi_controller.dart';
import '../models/transaksi_state.dart';

const _invalidDiscount = 'Nominal diskon harus berupa angka yang valid.';

double? _parseDiscount(String text) {
  final value = double.tryParse(text.trim());
  return value != null && value.isFinite && value >= 0 ? value : null;
}

class _ItemDiscountSheet extends StatefulWidget {
  const _ItemDiscountSheet({required this.cartItem, required this.maximum});

  final TransaksiCartItem cartItem;
  final String maximum;

  @override
  State<_ItemDiscountSheet> createState() => _ItemDiscountSheetState();
}

class _ItemDiscountSheetState extends State<_ItemDiscountSheet> {
  late final _controller = TextEditingController(
    text: widget.cartItem.itemDiscountAmount.toStringAsFixed(0),
  );
  bool _invalid = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _apply() {
    final value = _parseDiscount(_controller.text);
    if (value == null) {
      setState(() => _invalid = true);
      return;
    }
    Navigator.of(context).pop(value);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Diskon ${widget.cartItem.item.name}',
                style: TextStyle(
                  fontFamily: 'Geist',
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: colors.primary,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Maksimal ${widget.maximum} untuk item ini.',
                style: TextStyle(
                  fontFamily: 'Geist',
                  fontSize: 14,
                  color: colors.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 20),
              TextField(
                controller: _controller,
                style: TextStyle(color: colors.onSurface),
                cursorColor: colors.primary,
                onChanged: (_) {
                  if (_invalid) setState(() => _invalid = false);
                },
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: 'Diskon Item',
                  prefixText: '${CurrencyFormatter.symbol} ',
                  prefixStyle: TextStyle(color: colors.onSurfaceVariant),
                  fillColor: theme.brightness == Brightness.light
                      ? CatalogTheme.background
                      : colors.surfaceContainerHighest,
                  errorText: _invalid ? _invalidDiscount : null,
                  errorMaxLines: 3,
                ),
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: FilledButton(
                  onPressed: _apply,
                  style: FilledButton.styleFrom(
                    backgroundColor: colors.primary,
                    foregroundColor: colors.onPrimary,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: const Text(
                    'Terapkan Diskon',
                    style: TextStyle(
                      fontFamily: 'Geist',
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class TransaksiPage extends ConsumerStatefulWidget {
  const TransaksiPage({super.key});

  @override
  ConsumerState<TransaksiPage> createState() => _TransaksiPageState();
}

class _TransaksiPageState extends ConsumerState<TransaksiPage> {
  final _searchController = TextEditingController();
  final _cashFocus = FocusNode();
  final _cashController = TextEditingController();
  final _submitError = ValueNotifier<String?>(null);

  @override
  void dispose() {
    _searchController.dispose();
    _cashFocus.dispose();
    _cashController.dispose();
    _submitError.dispose();
    super.dispose();
  }

  String _formatAmount(num value) =>
      value.isFinite ? CurrencyFormatter.format(value) : 'Nominal tidak valid';

  Future<void> _scanAndAddItem() async {
    final barcode = await BarcodeScannerPage.scan(context);
    if (!mounted || barcode == null) return;

    final state = ref.read(transaksiControllerProvider).asData?.value;
    TransaksiItem? item;
    for (final candidate in state?.catalogItems ?? const <TransaksiItem>[]) {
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

    ref.read(transaksiControllerProvider.notifier).addItem(item);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('${item.name} ditambahkan ke keranjang.')),
    );
  }

  Future<void> _submitTransaction({BuildContext? bottomSheetContext}) async {
    final controller = ref.read(transaksiControllerProvider.notifier);
    final cartRoute = bottomSheetContext == null
        ? null
        : ModalRoute.of(bottomSheetContext);

    final TransaksiReceipt receipt;
    _submitError.value = null;
    try {
      receipt = await controller.submit();
    } catch (error) {
      if (!mounted) {
        return;
      }

      if (error is AppException && error.code == 'submit_in_progress') return;

      _submitError.value = error is AppException
          ? error.message
          : 'Transaksi gagal disimpan. Coba lagi.';
      return;
    }
    if (!mounted) return;

    _cashController.clear();
    _searchController.clear();

    if (cartRoute != null) {
      // Clearing a committed cart may already have popped this sheet while
      // catalog refresh was pending. Never pop the route underneath it.
      if (cartRoute.isCurrent) cartRoute.navigator?.pop();
      await cartRoute.completed;
      if (!mounted) return;
    }

    await context.push<void>(
      '${AppRoutes.transactionSuccess}/${receipt.invoiceNumber}',
    );
    if (!mounted) return;
    // Also covers system back and swipe-back from the receipt route.
    await ref.read(transaksiControllerProvider.notifier).refreshCatalog();
  }

  Future<void> _editItemDiscount(TransaksiCartItem cartItem) async {
    final result = await showModalBottomSheet<double>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) => Theme(
        data: CatalogTheme.listTheme(context),
        child: _ItemDiscountSheet(
          cartItem: cartItem,
          maximum: _formatAmount(cartItem.lineSubtotal),
        ),
      ),
    );

    if (mounted && result != null) {
      ref
          .read(transaksiControllerProvider.notifier)
          .updateItemDiscount(cartItem.item.id, result);
    }
  }

  Future<void> _editQuantity(
    BuildContext context,
    TransaksiCartItem cartItem,
  ) async {
    final result = await showModalBottomSheet<double>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _QuantitySheet(cartItem: cartItem),
    );

    if (!mounted || result == null) return;
    ref
        .read(transaksiControllerProvider.notifier)
        .setQuantity(cartItem.item.id, result);
  }

  Future<void> _editOrderDiscount(TransaksiState order) async {
    final result = await showModalBottomSheet<double>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (context) => Theme(
        data: CatalogTheme.listTheme(context),
        child: _OrderDiscountSheet(order: order),
      ),
    );
    if (mounted && result != null) {
      ref
          .read(transaksiControllerProvider.notifier)
          .updateOrderDiscount(result);
    }
  }

  void _showCartBottomSheet() {
    _submitError.value = null;
    FocusManager.instance.primaryFocus?.unfocus();
    showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) {
        return Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.viewInsetsOf(context).bottom,
          ),
          child: DraggableScrollableSheet(
            initialChildSize: 0.90,
            minChildSize: 0.5,
            maxChildSize: 0.95,
            expand: false,
            builder: (context, scrollController) {
              return Consumer(
                builder: (context, ref, _) {
                  final liveState = ref
                      .watch(transaksiControllerProvider)
                      .value;
                  if (liveState == null || liveState.cartItems.isEmpty) {
                    WidgetsBinding.instance.addPostFrameCallback((_) {
                      if (context.mounted &&
                          ModalRoute.of(context)?.isCurrent == true) {
                        Navigator.pop(context);
                      }
                    });
                    return const SizedBox.shrink();
                  }
                  return Theme(
                    data: CatalogTheme.listTheme(context),
                    child: ClipRRect(
                      borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(18),
                      ),
                      child: _buildCartPane(
                        liveState,
                        scrollController: scrollController,
                        isBottomSheet: true,
                        bottomSheetContext: context,
                      ),
                    ),
                  );
                },
              );
            },
          ),
        );
      },
    );
  }

  void _setCashPaid(double amount) {
    final current = ref.read(transaksiControllerProvider).asData?.value;
    if (!amount.isFinite ||
        amount < 0 ||
        current == null ||
        !current.totalAmount.isFinite ||
        current.totalAmount < 0) {
      return;
    }
    setState(() {
      _cashController.text = amount.toStringAsFixed(
        current.currencyCode == 'IDR' ? 0 : 2,
      );
    });
    ref.read(transaksiControllerProvider.notifier).updateCashPaid(amount);
  }

  bool get _isDark => Theme.of(context).brightness == Brightness.dark;
  Color get _background => _isDark
      ? Theme.of(context).scaffoldBackgroundColor
      : CatalogTheme.background;

  @override
  Widget build(BuildContext context) {
    final transaksiAsync = ref.watch(transaksiControllerProvider);

    return Theme(
      data: CatalogTheme.listTheme(context),
      child: Scaffold(
        backgroundColor: _background,
        appBar: AppBar(
          backgroundColor: _background,
          foregroundColor: context.catalogInk,
          surfaceTintColor: Colors.transparent,
          scrolledUnderElevation: 0,
          automaticallyImplyLeading: false,
          title: Text(
            'Transaksi Baru',
            style: _isDark
                ? TextStyle(
                    color: context.catalogInk,
                    fontSize: 24,
                    fontWeight: FontWeight.w700,
                  )
                : null,
          ),
          actions: [
            IconButton(
              tooltip: 'Riwayat Transaksi',
              onPressed: () => context.push(AppRoutes.history),
              icon: const Icon(Icons.receipt_long_outlined),
            ),
          ],
        ),
        body: transaksiAsync.when(
          data: (state) {
            return LayoutBuilder(
              builder: (context, constraints) {
                final isWide = constraints.maxWidth >= 720;
                if (isWide) {
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        flex: 6,
                        child: _buildCatalogPane(
                          state,
                          columnCount: constraints.maxWidth >= 840 ? 3 : 2,
                        ),
                      ),
                      VerticalDivider(
                        width: 1,
                        thickness: 1,
                        color: context.catalogDivider,
                      ),
                      Expanded(
                        flex: 4,
                        child: _buildCartPane(state, isBottomSheet: false),
                      ),
                    ],
                  );
                } else {
                  return Scaffold(
                    backgroundColor: _background,
                    body: _buildCatalogPane(state, columnCount: 2),
                    bottomNavigationBar: state.cartItems.isNotEmpty
                        ? _buildMobileStickyBottomBar(state)
                        : null,
                  );
                }
              },
            );
          },
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, stackTrace) => Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.warning_amber_rounded,
                    size: 48,
                    color: context.catalogDanger,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Gagal memuat modul transaksi',
                    style: TextStyle(
                      fontFamily: 'Geist',
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: context.catalogInk,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    error.toString(),
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: 'Geist',
                      color: context.catalogSecondary,
                    ),
                  ),
                  const SizedBox(height: 20),
                  FilledButton(
                    onPressed: () =>
                        ref.invalidate(transaksiControllerProvider),
                    style: FilledButton.styleFrom(
                      backgroundColor: context.catalogAccent,
                    ),
                    child: const Text('Muat Ulang'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCatalogPane(TransaksiState state, {required int columnCount}) {
    final quantities = {
      for (final line in state.cartItems) line.item.id: line.quantity,
    };
    return Container(
      color: _background,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Search & Filter header
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: _isDark ? _background : context.catalogSurface,
              border: Border(
                bottom: BorderSide(color: context.catalogDivider, width: 1),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _searchController,
                        onChanged: ref
                            .read(transaksiControllerProvider.notifier)
                            .updateSearch,
                        decoration: InputDecoration(
                          hintText: 'Cari barang atau jasa…',
                          prefixIcon: Icon(
                            Icons.search,
                            color: context.catalogSecondary,
                          ),
                          filled: true,
                          fillColor: context.catalogControl,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 12,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: BorderSide(
                              color: context.catalogOutline,
                            ),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: BorderSide(
                              color: context.catalogAccent,
                              width: 1.5,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton.filled(
                      tooltip: 'Pindai barcode untuk transaksi',
                      onPressed: _scanAndAddItem,
                      icon: const Icon(Icons.qr_code_scanner),
                      style: IconButton.styleFrom(
                        backgroundColor: _isDark
                            ? context.catalogControl
                            : context.catalogAccent,
                        side: _isDark
                            ? BorderSide(color: context.catalogOutline)
                            : null,
                        foregroundColor: _isDark
                            ? context.catalogAccent
                            : Colors.white,
                        minimumSize: const Size(48, 48),
                        shape: _isDark
                            ? RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              )
                            : null,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  children: [
                    _buildFilterChip('semua', 'Semua', state.typeFilter),
                    _buildFilterChip('barang', 'Barang', state.typeFilter),
                    _buildFilterChip('jasa', 'Jasa', state.typeFilter),
                  ],
                ),
              ],
            ),
          ),
          // Active Catalog Grid
          Expanded(
            child: state.isRefreshingCatalog
                ? const Center(child: CircularProgressIndicator())
                : state.catalogRefreshFailed
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.warning_amber_rounded,
                            size: 48,
                            color: context.catalogDanger,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'Gagal memuat katalog.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontFamily: 'Geist',
                              fontSize: 14,
                              color: context.catalogSecondary,
                            ),
                          ),
                          const SizedBox(height: 16),
                          FilledButton(
                            onPressed: () => ref
                                .read(transaksiControllerProvider.notifier)
                                .refreshCatalog(),
                            style: FilledButton.styleFrom(
                              backgroundColor: context.catalogAccent,
                            ),
                            child: const Text('Muat Ulang'),
                          ),
                        ],
                      ),
                    ),
                  )
                : state.filteredItems.isEmpty
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.inventory_2_outlined,
                          size: 48,
                          color: context.catalogOutline,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'Katalog kosong atau tidak ditemukan.',
                          style: TextStyle(
                            fontFamily: 'Geist',
                            fontSize: 14,
                            color: context.catalogSecondary,
                          ),
                        ),
                      ],
                    ),
                  )
                : GridView.builder(
                    padding: const EdgeInsets.all(16),
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: columnCount,
                      crossAxisSpacing: 10,
                      mainAxisSpacing: 10,
                      mainAxisExtent:
                          (_isDark ? 162.0 : 150.0) *
                          MediaQuery.textScalerOf(context)
                              .scale(1)
                              .clamp(1.0, 2.0),
                    ),
                    itemCount: state.filteredItems.length,
                    itemBuilder: (context, index) {
                      final item = state.filteredItems[index];
                      return _buildCatalogItemCard(item, quantities[item.id]);
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterChip(String value, String label, String currentFilter) {
    final selected = currentFilter == value;
    return ChoiceChip(
      backgroundColor: _isDark ? context.catalogControl : null,
      side: _isDark ? BorderSide(color: context.catalogOutline) : null,
      labelStyle: _isDark
          ? TextStyle(
              color: selected
                  ? context.catalogSelectedText
                  : context.catalogSecondary,
              fontWeight: FontWeight.w600,
            )
          : null,
      label: Text(label),
      selected: selected,
      showCheckmark: false,
      selectedColor: context.catalogSelection,
      onSelected: (_) =>
          ref.read(transaksiControllerProvider.notifier).updateFilter(value),
    );
  }

  Widget _buildCatalogItemCard(TransaksiItem item, double? quantity) {
    final isService = item.itemType == 'jasa';
    final stock = isService ? null : item.stockQuantity;
    final lowStock = stock != null && stock <= 5;
    final colors =
        Theme.of(context).extension<AppSemanticColors>() ??
        AppSemanticColors.dark;
    final (stockLabel, status) = switch (stock) {
      null => (isService ? 'Jasa' : 'Stok tidak dilacak', colors.neutral),
      <= 0 => ('Stok habis', colors.danger),
      _ when lowStock => (
        'Stok menipis · ${QuantityFormatter.format(stock)}',
        colors.warning,
      ),
      _ => ('${QuantityFormatter.format(stock)} stok tersedia', colors.success),
    };

    void addItem() =>
        ref.read(transaksiControllerProvider.notifier).addItem(item);

    return Material(
      color: context.catalogSurface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(11),
        side: BorderSide(color: context.catalogDivider),
      ),
      child: InkWell(
        excludeFromSemantics: true,
        borderRadius: BorderRadius.circular(11),
        onTap: addItem,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 9, 5, 3),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              DecoratedBox(
                decoration: BoxDecoration(
                  color: context.catalogIcon,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(7),
                  child: Icon(
                    isService
                        ? Icons.design_services_outlined
                        : Icons.inventory_2_outlined,
                    size: 18,
                    color: context.catalogSecondary,
                  ),
                ),
              ),
              const SizedBox(height: 4),
              Expanded(
                child: Text(
                  item.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (_isDark)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 5,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: status.background,
                    borderRadius: BorderRadius.circular(5),
                  ),
                  child: Text(
                    stockLabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: status.foreground,
                    ),
                  ),
                )
              else
                Text(
                  stockLabel,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    color: lowStock
                        ? context.catalogDanger
                        : context.catalogSecondary,
                  ),
                ),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      _formatAmount(item.sellingPrice),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  if (quantity != null)
                    Text(
                      QuantityFormatter.format(quantity),
                      style: TextStyle(
                        fontSize: 11,
                        color: _isDark ? context.catalogSelectedText : null,
                      ),
                    ),
                  IconButton(
                    tooltip: 'Tambah ${item.name}',
                    onPressed: addItem,
                    icon: _isDark
                        ? DecoratedBox(
                            decoration: BoxDecoration(
                              color: context.catalogSelection,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const Padding(
                              padding: EdgeInsets.all(4),
                              child: Icon(Icons.add, size: 20),
                            ),
                          )
                        : const Icon(Icons.add_circle_outline),
                    color: _isDark
                        ? context.catalogSelectedText
                        : context.catalogAccent,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCartPane(
    TransaksiState state, {
    ScrollController? scrollController,
    required bool isBottomSheet,
    BuildContext? bottomSheetContext,
  }) {
    return Container(
      color: context.catalogSurface,
      child: Column(
        children: [
          if (isBottomSheet)
            Container(
              margin: const EdgeInsets.only(top: 8),
              width: 30,
              height: 4,
              decoration: BoxDecoration(
                color: context.catalogOutline,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Keranjang Transaksi',
                        style: TextStyle(
                          fontFamily: 'Geist',
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: context.catalogInk,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Pelanggan Walk-in',
                        style: TextStyle(
                          fontFamily: 'Geist',
                          fontSize: 12,
                          color: context.catalogSecondary.withValues(
                            alpha: 0.8,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: state.isSubmitting || state.cartItems.isEmpty
                      ? null
                      : () {
                          _cashController.clear();
                          _submitError.value = null;
                          ref
                              .read(transaksiControllerProvider.notifier)
                              .clearCart();
                        },
                  tooltip: 'Hapus Semua',
                  icon: Icon(
                    Icons.delete_outline,
                    color: context.catalogDanger,
                  ),
                ),
                if (bottomSheetContext != null)
                  IconButton(
                    tooltip: 'Tutup keranjang',
                    onPressed: () => Navigator.of(bottomSheetContext).pop(),
                    icon: const Icon(Icons.close),
                  ),
              ],
            ),
          ),
          Divider(height: 1, color: context.catalogDivider),
          Expanded(
            child: CustomScrollView(
              controller: scrollController,
              slivers: [
                // Items List
                SliverPadding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  sliver: SliverList.builder(
                    itemCount: state.cartItems.length,
                    itemBuilder: (context, index) {
                      final cartItem = state.cartItems[index];
                      return Column(
                        children: [
                          _buildCartItemRow(cartItem),
                          Divider(height: 1, thickness: 1, color: _background),
                        ],
                      );
                    },
                  ),
                ),
                SliverToBoxAdapter(child: _buildCartCheckoutSummary(state)),
              ],
            ),
          ),
          DecoratedBox(
            decoration: BoxDecoration(
              color: context.catalogSurface,
              border: Border(top: BorderSide(color: context.catalogDivider)),
            ),
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 7, 16, 8),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    ValueListenableBuilder(
                      valueListenable: _submitError,
                      builder: (context, message, _) => message == null
                          ? const SizedBox.shrink()
                          : Padding(
                              padding: const EdgeInsets.only(bottom: 4),
                              child: Semantics(
                                liveRegion: true,
                                child: Text(
                                  message,
                                  style: TextStyle(
                                    color: context.catalogDanger,
                                  ),
                                ),
                              ),
                            ),
                    ),
                    FilledButton(
                      onPressed: state.isSubmitting || !state.canSubmit
                          ? null
                          : () => _submitTransaction(
                              bottomSheetContext: bottomSheetContext,
                            ),
                      style: FilledButton.styleFrom(
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(9),
                        ),
                      ),
                      child: Text(
                        state.isSubmitting
                            ? 'Memproses...'
                            : 'Proses Pembayaran',
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCartItemRow(TransaksiCartItem cartItem) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  cartItem.item.name,
                  style: TextStyle(
                    fontFamily: 'Geist',
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: context.catalogInk,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${cartItem.item.category} • ${cartItem.item.isBarang ? "Barang" : "Jasa"}',
                  style: TextStyle(
                    fontFamily: 'Geist',
                    fontSize: 12,
                    color: context.catalogSecondary,
                  ),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    GestureDetector(
                      onTap: () => _editItemDiscount(cartItem),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: cartItem.itemDiscountAmount > 0
                              ? (_isDark
                                    ? Theme.of(context)
                                          .colorScheme
                                          .errorContainer
                                    : AppSemanticColors.light.danger.background)
                              : context.catalogSelection,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.percent,
                              size: 12,
                              color: cartItem.itemDiscountAmount > 0
                                  ? context.catalogDanger
                                  : context.catalogAccent,
                            ),
                            const SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                cartItem.itemDiscountAmount > 0
                                    ? '-${_formatAmount(cartItem.itemDiscountAmount)}'
                                    : 'Diskon Item',
                                style: TextStyle(
                                  fontFamily: 'Geist',
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                  color: cartItem.itemDiscountAmount > 0
                                      ? context.catalogDanger
                                      : context.catalogAccent,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    Text(
                      _formatAmount(cartItem.lineTotal),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.right,
                      style: TextStyle(
                        fontFamily: 'Geist',
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                        color: context.catalogAccent,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          // Qty counter buttons
          Container(
            decoration: BoxDecoration(
              color: _background,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: context.catalogOutline),
            ),
            child: Row(
              children: [
                GestureDetector(
                  onTap: () {
                    ref
                        .read(transaksiControllerProvider.notifier)
                        .decreaseQuantity(cartItem.item.id);
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    child: Icon(
                      Icons.remove,
                      size: 16,
                      color: context.catalogSecondary,
                    ),
                  ),
                ),
                GestureDetector(
                  key: ValueKey('cart-quantity-${cartItem.item.id}'),
                  onTap: () => _editQuantity(context, cartItem),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 4,
                      vertical: 2,
                    ),
                    child: Text(
                      QuantityFormatter.format(cartItem.quantity),
                      style: TextStyle(
                        fontFamily: 'Geist',
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: context.catalogAccent,
                        decoration: TextDecoration.underline,
                      ),
                    ),
                  ),
                ),
                GestureDetector(
                  onTap: () {
                    ref
                        .read(transaksiControllerProvider.notifier)
                        .increaseQuantity(cartItem.item.id);
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    child: Icon(
                      Icons.add,
                      size: 16,
                      color: context.catalogSecondary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  static final _quickCashStyle = OutlinedButton.styleFrom(
    padding: const EdgeInsets.symmetric(horizontal: 9),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
    textStyle: const TextStyle(
      fontFamily: 'Geist',
      fontSize: 12,
      fontWeight: FontWeight.w600,
    ),
  );

  Widget _buildCartCheckoutSummary(TransaksiState state) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final success =
        (theme.extension<AppSemanticColors>() ?? AppSemanticColors.dark)
            .success;
    final quickCashStyle = dark
        ? _quickCashStyle.copyWith(
            backgroundColor: WidgetStatePropertyAll(context.catalogControl),
            foregroundColor: WidgetStateProperty.resolveWith(
              (states) => states.contains(WidgetState.disabled)
                  ? null
                  : context.catalogSelectedText,
            ),
            side: WidgetStatePropertyAll(
              BorderSide(color: context.catalogOutline),
            ),
          )
        : _quickCashStyle;
    final isCash = state.paymentMethod == 'tunai';
    final taxPercent =
        ref.watch(appSettingsProvider).asData?.value.defaultTaxPercent ?? 0;
    final taxLabel = state.taxMode == TaxMode.manual
        ? 'Pajak'
        : 'Pajak (${QuantityFormatter.format(taxPercent.toDouble())}%)';
    final validTotal = state.totalAmount.isFinite && state.totalAmount >= 0;
    final exact = validTotal ? state.totalAmount : 0.0;
    final cashOptions = <double>[];
    if (validTotal && state.currencyCode == 'IDR') {
      final next = ((exact / 50000).floor() + 1) * 50000.0;
      cashOptions.addAll([next, next + 50000]);
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Calculations rows
          _buildCalculationRow('Subtotal', _formatAmount(state.subtotalAmount)),
          if (state.itemDiscountAmount > 0)
            _buildCalculationRow(
              'Diskon Item',
              '-${_formatAmount(state.itemDiscountAmount)}',
              textColor: context.catalogDanger,
            ),
          _buildCalculationRow(
            'Diskon Transaksi',
            state.orderDiscountAmount > 0
                ? '-${_formatAmount(state.orderDiscountAmount)}'
                : 'Tambah Diskon',
            textColor: state.orderDiscountAmount > 0
                ? context.catalogDanger
                : context.catalogAccent,
            isAction: true,
            onTap: () => _editOrderDiscount(state),
          ),
          _buildCalculationRow(taxLabel, _formatAmount(state.taxAmount)),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Total',
                style: TextStyle(
                  fontFamily: 'Geist',
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: context.catalogInk,
                ),
              ),
              Flexible(
                child: Text(
                  _formatAmount(state.totalAmount),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.right,
                  style: TextStyle(
                    fontFamily: 'Geist',
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                    color: context.catalogAccent,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Consumer(
            builder: (context, employeeRef, _) => employeeRef
                .watch(activeEmployeesProvider)
                .when(
                  loading: () => const SizedBox.shrink(),
                  error: (_, _) => Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Text(
                      'Karyawan gagal dimuat.',
                      style: TextStyle(color: context.catalogDanger),
                    ),
                  ),
                  data: (employees) {
                    final selectedId =
                        employees.any(
                          (employee) => employee.id == state.employeeId,
                        )
                        ? state.employeeId
                        : null;
                    if (selectedId != state.employeeId) {
                      final staleId = state.employeeId;
                      WidgetsBinding.instance.addPostFrameCallback((_) {
                        if (!context.mounted) return;
                        // Do not clear a newer selection made in the meantime.
                        if (employeeRef
                                .read(transaksiControllerProvider)
                                .asData
                                ?.value
                                .employeeId ==
                            staleId) {
                          employeeRef
                              .read(transaksiControllerProvider.notifier)
                              .updateEmployee(null);
                        }
                      });
                    }
                    return DropdownButtonFormField<int?>(
                      key: ValueKey(selectedId),
                      isExpanded: true,
                      initialValue: selectedId,
                      decoration: const InputDecoration(
                        labelText: 'Karyawan (opsional)',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                      items: [
                        const DropdownMenuItem<int?>(
                          value: null,
                          child: Text('Tanpa karyawan'),
                        ),
                        ...employees.map(
                          (employee) => DropdownMenuItem<int?>(
                            value: employee.id,
                            child: Text(
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              employee.isCommission
                                  ? '${employee.name} · ${employee.commissionScopeLabel}'
                                  : employee.name,
                            ),
                          ),
                        ),
                      ],
                      onChanged: (value) => employeeRef
                          .read(transaksiControllerProvider.notifier)
                          .updateEmployee(value),
                    );
                  },
                ),
          ),
          const SizedBox(height: 8),
          // Payment Method Selector Label
          Text(
            'Metode Pembayaran',
            style: TextStyle(
              fontFamily: 'Geist',
              fontSize: 10,
              fontWeight: FontWeight.bold,
              color: context.catalogSecondary,
              letterSpacing: 0.5,
            ),
          ),
          const SizedBox(height: 6),
          // Payment Methods Chips Row
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final entry in const {
                  'tunai': 'Tunai',
                  'transfer': 'Transfer',
                  'qris': 'QRIS',
                  'ewallet': 'E-Wallet',
                  'kartu': 'Kartu',
                }.entries) ...[
                  GestureDetector(
                    onTap: () {
                      ref
                          .read(transaksiControllerProvider.notifier)
                          .updatePaymentMethod(entry.key);
                      if (entry.key != 'tunai') {
                        _cashController.clear();
                      }
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: state.paymentMethod == entry.key
                            ? (dark
                                  ? context.catalogSelection
                                  : context.catalogAccent)
                            : (dark
                                  ? context.catalogControl
                                  : context.catalogSelection),
                        border: dark
                            ? Border.all(
                                color: state.paymentMethod == entry.key
                                    ? context.catalogAccent
                                    : context.catalogOutline,
                              )
                            : null,
                        borderRadius: BorderRadius.circular(dark ? 7 : 12),
                      ),
                      child: Text(
                        entry.value,
                        style: TextStyle(
                          fontFamily: 'Geist',
                          fontSize: 11,
                          fontWeight: state.paymentMethod == entry.key
                              ? FontWeight.bold
                              : FontWeight.normal,
                          color: state.paymentMethod == entry.key
                              ? (dark
                                    ? context.catalogSelectedText
                                    : Colors.white)
                              : context.catalogSecondary,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                ],
              ],
            ),
          ),
          if (isCash) ...[
            const SizedBox(height: 16),
            Text(
              'Jumlah Diterima',
              style: TextStyle(
                fontFamily: 'Geist',
                color: context.catalogInk,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            ListenableBuilder(
              listenable: _cashFocus,
              builder: (context, child) => Container(
                height: 48,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                  color: dark
                      ? context.catalogControl
                      : CatalogTheme.background,
                  border: _cashFocus.hasFocus || dark
                      ? Border.all(
                          color: _cashFocus.hasFocus
                              ? context.catalogAccent
                              : context.catalogOutline,
                        )
                      : null,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: child,
              ),
              child: Row(
                children: [
                  Text(
                    CurrencyFormatter.symbol,
                    style: TextStyle(
                      fontFamily: 'Geist',
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: context.catalogAccent,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      focusNode: _cashFocus,
                      controller: _cashController,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      textAlign: TextAlign.right,
                      style: TextStyle(
                        fontFamily: 'Geist',
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: context.catalogInk,
                      ),
                      decoration: const InputDecoration(
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        filled: false,
                        isDense: true,
                        contentPadding: EdgeInsets.zero,
                        hintText: '0',
                      ),
                      onChanged: (value) {
                        final parsed = double.tryParse(
                          value.trim().replaceAll(',', '.'),
                        );
                        ref
                            .read(transaksiControllerProvider.notifier)
                            .updateCashPaid(parsed);
                      },
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            if (_cashController.text.isNotEmpty &&
                state.validationError != null)
              Text(
                state.validationError!,
                style: TextStyle(color: context.catalogDanger),
              ),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: [
                OutlinedButton(
                  onPressed: validTotal ? () => _setCashPaid(exact) : null,
                  style: quickCashStyle,
                  child: const Text('Uang Pas'),
                ),
                for (final amount in cashOptions)
                  OutlinedButton(
                    onPressed: () => _setCashPaid(amount),
                    style: quickCashStyle,
                    child: Text(_formatAmount(amount)),
                  ),
              ],
            ),
            Container(
              padding: dark
                  ? const EdgeInsets.symmetric(horizontal: 8, vertical: 1)
                  : null,
              decoration: dark
                  ? BoxDecoration(
                      color: success.background,
                      borderRadius: BorderRadius.circular(7),
                    )
                  : null,
              child: _buildCalculationRow(
                'Kembalian',
                _formatAmount(state.changeAmount.clamp(0, double.infinity)),
                labelColor: dark ? success.foreground : null,
                textColor: dark ? success.foreground : context.catalogAccent,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildCalculationRow(
    String label,
    String value, {
    Color? textColor,
    Color? labelColor,
    bool isAction = false,
    VoidCallback? onTap,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(
              fontFamily: 'Geist',
              fontSize: 12,
              color: labelColor ?? context.catalogSecondary,
            ),
          ),
          Flexible(
            child: GestureDetector(
              onTap: isAction ? onTap : null,
              child: Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.right,
                style: TextStyle(
                  fontFamily: 'Geist',
                  fontSize: 12,
                  fontWeight: isAction ? FontWeight.bold : FontWeight.normal,
                  color: textColor ?? context.catalogInk,
                  decoration: isAction ? TextDecoration.underline : null,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMobileStickyBottomBar(TransaksiState state) {
    final quantity = state.cartItems.fold<double>(
      0,
      (sum, line) => sum + line.quantity,
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        color: context.catalogSurface,
        border: Border(top: BorderSide(color: context.catalogDivider)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '${QuantityFormatter.format(quantity)} item',
                    style: _isDark
                        ? TextStyle(color: context.catalogSecondary)
                        : null,
                  ),
                  Text(
                    _formatAmount(state.totalAmount),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
            FilledButton.icon(
              onPressed: _showCartBottomSheet,
              icon: Icon(
                _isDark
                    ? Icons.shopping_cart_outlined
                    : Icons.shopping_bag_outlined,
              ),
              style: _isDark
                  ? FilledButton.styleFrom(
                      minimumSize: const Size(0, 48),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                      textStyle: Theme.of(context).textTheme.labelLarge
                          ?.copyWith(
                            fontFamily: 'Geist',
                            fontWeight: FontWeight.w700,
                            fontSize: 16,
                          ),
                    )
                  : null,
              label: const Text('Keranjang'),
            ),
          ],
        ),
      ),
    );
  }
}

class _QuantitySheet extends StatefulWidget {
  const _QuantitySheet({required this.cartItem});

  final TransaksiCartItem cartItem;

  @override
  State<_QuantitySheet> createState() => _QuantitySheetState();
}

class _QuantitySheetState extends State<_QuantitySheet> {
  late final _controller = TextEditingController(
    text: QuantityFormatter.format(widget.cartItem.quantity),
  );
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _save() {
    final quantity = QuantityFormatter.parse(_controller.text);
    if (quantity == null) {
      setState(() {
        _error =
            'Masukkan angka mulai dari 0 dengan maksimal tiga angka desimal.';
      });
      return;
    }
    try {
      Navigator.of(context).pop(ScaledArithmetic.inputQuantity(quantity));
    } on FormatException {
      setState(() => _error = 'Kuantitas melampaui batas yang dapat disimpan.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(12),
    );
    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Ubah Kuantitas ${widget.cartItem.item.name}',
                style: theme.textTheme.titleLarge?.copyWith(
                  color: colors.onSurface,
                  fontSize: 20,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Masukkan jumlah barang atau layanan secara manual.',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 20),
              TextField(
                controller: _controller,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                style: TextStyle(
                  color: colors.onSurface,
                  fontWeight: FontWeight.w600,
                ),
                decoration: InputDecoration(
                  labelText: 'Kuantitas',
                  helperText: 'Isi 0 untuk menghapus item.',
                  errorText: _error,
                  errorMaxLines: 3,
                ),
                onChanged: (_) {
                  if (_error != null) setState(() => _error = null);
                },
                onSubmitted: (_) => _save(),
              ),
              const SizedBox(height: 24),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: colors.onSurface,
                        minimumSize: const Size(0, 48),
                        shape: shape,
                      ),
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text('Batal'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(0, 48),
                        shape: shape,
                      ),
                      onPressed: _save,
                      child: const Text('Simpan'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _OrderDiscountSheet extends StatefulWidget {
  const _OrderDiscountSheet({required this.order});

  final TransaksiState order;

  @override
  State<_OrderDiscountSheet> createState() => _OrderDiscountSheetState();
}

class _OrderDiscountSheetState extends State<_OrderDiscountSheet> {
  bool get _rupiah => widget.order.currencyCode == 'IDR';
  late final _input = TextEditingController(
    text: _rupiah
        ? CurrencyFormatter.formatNoSymbol(widget.order.orderDiscountAmount)
        : CurrencyFormatter.formatForInput(widget.order.orderDiscountAmount),
  );
  String? _error;

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  TextEditingValue _groupRupiah(TextEditingValue old, TextEditingValue next) {
    // Only regroup existing separators during a single digit edit. A pasted
    // decimal such as 1.5 must never be silently converted to 15 rupiah.
    if (next.text.contains('.')) {
      final editingGrouped =
          RegExp(r'^\d{1,3}(\.\d{3})+$').hasMatch(old.text) &&
          (next.text.length - old.text.length).abs() == 1 &&
          '.'.allMatches(next.text).length == '.'.allMatches(old.text).length;
      if (!editingGrouped) return next;
    }
    final digits = next.text.replaceAll('.', '');
    if (!RegExp(r'^\d{1,16}$').hasMatch(digits)) return next;
    final grouped = CurrencyFormatter.formatNoSymbol(int.parse(digits));
    final after = next.selection.isValid
        ? next.text.substring(next.selection.end).replaceAll('.', '').length
        : 0;
    var offset = grouped.length;
    for (var count = 0; offset > 0 && count < after;) {
      if (grouped[--offset] != '.') count++;
    }
    return TextEditingValue(
      text: grouped,
      selection: TextSelection.collapsed(offset: offset),
    );
  }

  void _save() {
    final raw = _input.text.trim();
    final valid = _rupiah
        ? RegExp(r'^\d{1,3}(\.\d{3})*$').hasMatch(raw)
        : RegExp(r'^\d+([.,]\d{1,2})?$').hasMatch(raw);
    final value = valid
        ? _parseDiscount(
            _rupiah ? raw.replaceAll('.', '') : raw.replaceAll(',', '.'),
          )
        : null;
    if (value != null) {
      try {
        final calculation = widget.order
            .copyWith(orderDiscountAmount: value)
            .calculation;
        if (calculation.net < 0) {
          setState(
            () => _error = 'Diskon melebihi subtotal setelah diskon item.',
          );
          return;
        }
        Navigator.pop(context, value);
        return;
      } on FormatException {
        // The amount exceeds the supported monetary precision.
      }
    }
    setState(() => _error = _invalidDiscount);
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final radius = BorderRadius.circular(12);
    OutlineInputBorder border(Color color) => OutlineInputBorder(
      borderRadius: radius,
      borderSide: BorderSide(color: color),
    );
    return Material(
      color: colors.surface,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            16,
            12,
            16,
            24 + MediaQuery.viewInsetsOf(context).bottom,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: colors.outline.withValues(alpha: .6),
                    borderRadius: radius,
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Diskon Transaksi (Order)',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w600,
                  color: colors.onSurface,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Masukkan jumlah potongan harga untuk seluruh pesanan ini.',
                style: TextStyle(color: colors.onSurfaceVariant),
              ),
              const SizedBox(height: 20),
              Semantics(
                label: 'Diskon Total',
                child: TextField(
                  controller: _input,
                  keyboardType: TextInputType.numberWithOptions(
                    decimal: !_rupiah,
                  ),
                  inputFormatters: [
                    if (_rupiah) TextInputFormatter.withFunction(_groupRupiah),
                  ],
                  onChanged: (_) {
                    if (_error != null) setState(() => _error = null);
                  },
                  onSubmitted: (_) => _save(),
                  style: TextStyle(
                    color: colors.onSurface,
                    fontWeight: FontWeight.w600,
                  ),
                  decoration: InputDecoration(
                    prefixIcon: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      child: Text(
                        CurrencyFormatter.symbol,
                        style: TextStyle(color: colors.onSurfaceVariant),
                      ),
                    ),
                    prefixIconConstraints: const BoxConstraints(),
                    filled: true,
                    fillColor: colors.brightness == Brightness.dark
                        ? colors.surfaceContainerHighest
                        : CatalogTheme.background,
                    enabledBorder: border(colors.outline),
                    focusedBorder: border(colors.primary),
                    errorBorder: border(colors.error),
                    focusedErrorBorder: border(colors.error),
                    errorText: _error,
                    errorMaxLines: 3,
                    errorStyle: TextStyle(color: colors.error),
                  ),
                ),
              ),
              const SizedBox(height: 24),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: colors.onSurface,
                        side: BorderSide(color: colors.outline),
                        minimumSize: const Size(0, 48),
                        shape: RoundedRectangleBorder(borderRadius: radius),
                      ),
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Batal'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: colors.primary,
                        foregroundColor: colors.onPrimary,
                        minimumSize: const Size(0, 48),
                        shape: RoundedRectangleBorder(borderRadius: radius),
                      ),
                      onPressed: _save,
                      child: const Text('Simpan'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
