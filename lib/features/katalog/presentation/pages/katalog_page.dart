import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router/app_router.dart';
import '../../../../app/theme/app_semantic_colors.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../../app/theme/catalog_theme.dart';
import '../../../../core/services/dataset_generation.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../core/utils/quantity_formatter.dart';
import '../../domain/entities/catalog_item.dart';
import '../controllers/katalog_controller.dart';
import '../models/katalog_state.dart';
import 'create_catalog_item_page.dart';

const _buttonShape = RoundedRectangleBorder(
  borderRadius: BorderRadius.all(Radius.circular(8)),
);

class KatalogPage extends ConsumerStatefulWidget {
  const KatalogPage({super.key});

  @override
  ConsumerState<KatalogPage> createState() => _KatalogPageState();
}

class _KatalogPageState extends ConsumerState<KatalogPage> {
  final _search = TextEditingController();
  final _searchFocus = FocusNode();
  final _scroll = ScrollController();

  KatalogController get _controller =>
      ref.read(katalogControllerProvider.notifier);

  @override
  void initState() {
    super.initState();
    ref.listenManual(katalogControllerProvider, (_, next) {
      final query = next.value?.searchQuery;
      if (query != null && query != _search.text) _search.text = query;
    }, fireImmediately: true);
  }

  @override
  void dispose() {
    _search.dispose();
    _searchFocus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final catalog = ref.watch(katalogControllerProvider);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: AppTheme.systemBars(Theme.of(context).brightness),
      child: Theme(
        data: CatalogTheme.listTheme(context),
        child: Scaffold(
          backgroundColor: Theme.of(context).brightness == Brightness.dark
              ? null
              : CatalogTheme.background,
          body: SafeArea(
            bottom: false,
            child: catalog.when(
              data: (state) =>
                  _buildCatalog(state, isReloading: catalog.isLoading),
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (_, _) => Center(
                child: _CatalogMessage(
                  icon: Icons.warning_amber_rounded,
                  title: 'Gagal memuat katalog',
                  action: FilledButton(
                    onPressed: _controller.refresh,
                    child: const Text('Muat Ulang'),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCatalog(KatalogState state, {required bool isReloading}) {
    final items = state.filteredItems;
    return RefreshIndicator(
      onRefresh: _controller.refresh,
      child: CustomScrollView(
        controller: _scroll,
        physics: const AlwaysScrollableScrollPhysics(),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
            sliver: SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 12,
                    runSpacing: 8,
                    children: [
                      ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 44),
                        child: const Center(
                          widthFactor: 1,
                          heightFactor: 1,
                          child: Text(
                            'Katalog',
                            style: TextStyle(
                              fontSize: 24,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                      if (state.hasItemsForTab) _addButton('Tambah Item'),
                    ],
                  ),
                  const SizedBox(height: 14),
                  _buildSearch(state.searchQuery),
                  const SizedBox(height: 8),
                  _CatalogTabs(
                    selected: state.tab,
                    onSelected: (tab) {
                      FocusScope.of(context).unfocus();
                      _controller.selectTab(tab);
                    },
                  ),
                  if (state.tab != CatalogTab.categories)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 7),
                      child: _buildFilters(state),
                    ),
                ],
              ),
            ),
          ),
          if (items.isEmpty)
            SliverFillRemaining(
              hasScrollBody: false,
              child: !state.hasItemsForTab
                  ? _CatalogMessage(
                      icon: state.tab == CatalogTab.services
                          ? Icons.build_outlined
                          : Icons.inventory_2_outlined,
                      title: 'Katalog masih kosong',
                      action: _addButton('Tambah Item Pertama'),
                    )
                  : _CatalogMessage(
                      icon: Icons.search,
                      iconColor: context.catalogSelectedText,
                      title: 'Tidak ada item yang cocok',
                      subtitle: 'Coba kata kunci lain atau reset filter.',
                      action: OutlinedButton(
                        onPressed: () {
                          FocusScope.of(context).unfocus();
                          _controller.resetFilters();
                        },
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(0, 44),
                          side: BorderSide(
                            color:
                                Theme.of(context).brightness == Brightness.dark
                                ? context.catalogOutline
                                : const Color(0xFF8DACF5),
                          ),
                          foregroundColor: context.catalogAccent,
                          backgroundColor: context.catalogControl,
                          shape: _buttonShape,
                        ),
                        child: const Text('Reset filter'),
                      ),
                    ),
            )
          else if (state.tab == CatalogTab.categories)
            _buildCategories(items)
          else
            _CatalogList(
              count: items.length,
              itemBuilder: (_, index) {
                final item = items[index];
                return _CatalogItemRow(
                  key: ValueKey(item.id),
                  item: item,
                  statusActionEnabled:
                      !isReloading &&
                      !_controller.isUpdatingItemStatus(item.id),
                  onSelected: (action) => _runItemAction(item, action),
                );
              },
            ),
        ],
      ),
    );
  }

  Widget _buildSearch(String query) {
    final border = OutlineInputBorder(
      borderRadius: const BorderRadius.all(Radius.circular(9)),
      borderSide: BorderSide(color: context.catalogOutline),
    );
    return TextField(
      controller: _search,
      focusNode: _searchFocus,
      onChanged: _controller.updateSearch,
      textInputAction: TextInputAction.search,
      cursorColor: context.catalogAccent,
      style: TextStyle(fontSize: 13, color: context.catalogInk),
      decoration: InputDecoration(
        isDense: true,
        constraints: const BoxConstraints(minHeight: 46),
        contentPadding: const EdgeInsets.symmetric(vertical: 14),
        hintText: 'Cari nama, kategori, atau kode item',
        hintStyle: TextStyle(fontSize: 13, color: context.catalogSecondary),
        filled: true,
        fillColor: context.catalogControl,
        prefixIconConstraints: const BoxConstraints.tightFor(width: 38),
        prefixIcon: const Icon(Icons.search, size: 19),
        suffixIcon: query.isEmpty
            ? null
            : IconButton(
                onPressed: () => _controller.updateSearch(''),
                tooltip: 'Hapus pencarian',
                icon: const Icon(Icons.close, size: 18),
              ),
        border: border,
        enabledBorder: border,
        focusedBorder: border.copyWith(
          borderSide: BorderSide(color: context.catalogAccent),
        ),
        prefixIconColor: context.catalogSecondary,
        suffixIconColor: context.catalogSecondary,
      ),
    );
  }

  Widget _buildFilters(KatalogState state) {
    final status = state.statusFilter;
    return Wrap(
      spacing: 6,
      children: [
        _CatalogFilter(
          label: status == CatalogStatusFilter.all
              ? 'Filter'
              : 'Status: ${status.label}',
          icon: Icons.filter_list,
          selected: status != CatalogStatusFilter.all,
          onPressed: () => _showStatuses(status),
        ),
        if (state.tab == CatalogTab.products) ...[
          _CatalogFilter(
            label: 'Tersedia',
            selected: state.stockFilter == CatalogStockFilter.available,
            onPressed: () =>
                _controller.toggleStockFilter(CatalogStockFilter.available),
          ),
          _CatalogFilter(
            label: 'Stok Menipis',
            selected: state.stockFilter == CatalogStockFilter.low,
            onPressed: () =>
                _controller.toggleStockFilter(CatalogStockFilter.low),
          ),
        ],
      ],
    );
  }

  Future<void> _showStatuses(CatalogStatusFilter selected) async {
    FocusScope.of(context).unfocus();
    final result = await Navigator.of(context).push(
      _StatusFilterRoute(
        localizations: MaterialLocalizations.of(context),
        builder: (context) => SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Filter Status Item',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 10),
                for (final status in CatalogStatusFilter.values)
                  Semantics(
                    checked: status == selected,
                    inMutuallyExclusiveGroup: true,
                    child: ListTile(
                      minTileHeight: 48,
                      selected: status == selected,
                      textColor: context.catalogInk,
                      selectedColor: context.catalogSelectedText,
                      selectedTileColor: context.catalogSelection,
                      shape: _buttonShape,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 10,
                      ),
                      title: Text(
                        status.label,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: status == selected
                              ? FontWeight.w700
                              : FontWeight.w500,
                        ),
                      ),
                      trailing: status == selected
                          ? const Icon(Icons.check, size: 20)
                          : null,
                      onTap: () => Navigator.of(context).pop(status),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
    if (mounted && result != null) _controller.updateStatusFilter(result);
  }

  Widget _addButton(String label) => FilledButton.icon(
    onPressed: _openCreateItem,
    icon: const Icon(Icons.add, size: 18),
    style: FilledButton.styleFrom(
      minimumSize: const Size(0, 44),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      shape: _buttonShape,
    ),
    label: Text(label, style: const TextStyle(fontWeight: FontWeight.w700)),
  );

  Future<void> _openCreateItem() async {
    _searchFocus.unfocus();
    final type = await context.push<CreatedCatalogItemType>(
      AppRoutes.catalogCreate,
    );
    if (!mounted || type == null) return;
    try {
      await ref.read(katalogControllerProvider.future);
    } catch (_) {
      // The catalog shows its retry action until the list loads again.
    }
    if (!mounted) return;
    _controller.showCreatedItemIn(
      type == CreatedCatalogItemType.product
          ? CatalogTab.products
          : CatalogTab.services,
    );
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  Future<void> _runItemAction(CatalogItem item, _ItemAction action) async {
    if (action == _ItemAction.edit) {
      context.push('${AppRoutes.catalog}/edit/${item.id}');
      return;
    }
    final generation = ref.read(datasetGenerationProvider);
    final activate = action == _ItemAction.activate;
    if (!activate) {
      FocusScope.of(context).unfocus();
      final confirmed = await showDialog<bool>(
        context: context,
        barrierColor: CatalogTheme.ink.withValues(alpha: 0.46),
        builder: (_) => _DeactivateItemDialog(itemName: item.name),
      );
      if (confirmed != true) return;
    }
    if (!mounted || ref.read(datasetGenerationProvider) != generation) return;

    final operation = _controller.updateItemStatus(
      itemId: item.id,
      isActive: activate,
    );
    setState(() {});
    try {
      if (await operation &&
          mounted &&
          ref.read(datasetGenerationProvider) == generation) {
        _showStatusResult(
          activate ? 'Item diaktifkan kembali.' : 'Item dinonaktifkan.',
        );
      }
    } on Exception {
      if (mounted && ref.read(datasetGenerationProvider) == generation) {
        _showStatusResult(
          activate
              ? 'Item gagal diaktifkan kembali. Coba lagi.'
              : 'Item gagal dinonaktifkan. Coba lagi.',
          failed: true,
        );
      }
    } finally {
      if (mounted) setState(() {});
    }
  }

  void _showStatusResult(String message, {bool failed = false}) {
    ScaffoldMessenger.of(context)
      ..removeCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          backgroundColor: failed ? CatalogTheme.danger : CatalogTheme.ink,
          shape: _buttonShape,
          content: Row(
            children: [
              Icon(
                failed ? Icons.warning_amber_rounded : Icons.check,
                size: 18,
                color: failed ? Colors.white : const Color(0xFFA7E8C3),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  message,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
  }

  Widget _buildCategories(List<CatalogItem> items) {
    final groups = <String, List<CatalogItem>>{};
    for (final item in items) {
      groups.putIfAbsent(item.category, () => []).add(item);
    }
    final names = groups.keys.toList()..sort();
    return _CatalogList(
      count: names.length,
      itemBuilder: (context, index) {
        final name = names[index];
        final group = groups[name] ?? const [];
        final products = group.where((item) => item.isBarang).length;
        final services = group.length - products;
        final count = [
          if (products > 0) '$products produk',
          if (services > 0) '$services layanan',
        ].join(' • ');
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
          child: Row(
            children: [
              const _CatalogIcon(Icons.folder_outlined),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  name,
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurface,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 136),
                child: Text(
                  count,
                  textAlign: TextAlign.end,
                  style: TextStyle(
                    fontSize: 12,
                    color: context.catalogSecondary,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

// showModalBottomSheet freezes the barrier color when the sheet opens.
class _StatusFilterRoute extends ModalBottomSheetRoute<CatalogStatusFilter> {
  _StatusFilterRoute({
    required MaterialLocalizations localizations,
    required super.builder,
  }) : super(
         isScrollControlled: true,
         useSafeArea: true,
         showDragHandle: true,
         barrierLabel: localizations.scrimLabel,
         barrierOnTapHint: localizations.scrimOnTapHint(
           localizations.bottomSheetLabel,
         ),
         shape: const RoundedRectangleBorder(
           borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
         ),
       );

  @override
  Color get barrierColor =>
      Theme.of(navigator!.context).brightness == Brightness.dark
      ? const Color.fromRGBO(6, 10, 15, 0.72)
      : CatalogTheme.ink.withValues(alpha: 0.40);

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) => Theme(
    data: CatalogTheme.listTheme(context),
    child: super.buildPage(context, animation, secondaryAnimation),
  );
}

class _CatalogTabs extends StatelessWidget {
  const _CatalogTabs({required this.selected, required this.onSelected});

  final CatalogTab selected;
  final ValueChanged<CatalogTab> onSelected;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      for (final tab in CatalogTab.values)
        Expanded(
          child: Semantics(
            button: true,
            selected: selected == tab,
            child: InkWell(
              onTap: () => onSelected(tab),
              child: Container(
                alignment: Alignment.center,
                padding: const EdgeInsets.symmetric(vertical: 12),
                decoration: BoxDecoration(
                  border: Border(
                    bottom: BorderSide(
                      width: 2,
                      color: selected == tab
                          ? context.catalogAccent
                          : context.catalogDivider,
                    ),
                  ),
                ),
                child: Text(
                  tab.label,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: selected == tab
                        ? context.catalogAccent
                        : context.catalogSecondary,
                  ),
                ),
              ),
            ),
          ),
        ),
    ],
  );
}

class _CatalogFilter extends StatelessWidget {
  const _CatalogFilter({
    required this.label,
    required this.selected,
    required this.onPressed,
    this.icon,
  });

  final String label;
  final bool selected;
  final VoidCallback onPressed;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final color = selected
        ? context.catalogSelectedText
        : context.catalogSecondary;
    return Semantics(
      selected: selected,
      child: OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          foregroundColor: color,
          backgroundColor: selected
              ? context.catalogSelection
              : context.catalogControl,
          minimumSize: const Size(0, 30),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          side: BorderSide(
            color: selected
                ? context.catalogSelectedBorder
                : context.catalogChipBorder,
          ),
          shape: _buttonShape,
          textStyle: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon case final icon?) ...[
              Icon(icon, size: 15),
              const SizedBox(width: 5),
            ],
            Flexible(child: Text(label)),
          ],
        ),
      ),
    );
  }
}

class _CatalogList extends StatelessWidget {
  const _CatalogList({required this.count, required this.itemBuilder});

  final int count;
  final IndexedWidgetBuilder itemBuilder;

  @override
  Widget build(BuildContext context) => SliverPadding(
    padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
    sliver: DecoratedSliver(
      decoration: BoxDecoration(
        color: context.catalogSurface,
        border: Border.all(color: context.catalogDivider),
        borderRadius: BorderRadius.circular(11),
      ),
      sliver: SliverList.separated(
        itemCount: count,
        itemBuilder: itemBuilder,
        separatorBuilder: (_, _) =>
            Divider(height: 1, thickness: 1, color: context.catalogDivider),
      ),
    ),
  );
}

enum _ItemAction { edit, deactivate, activate }

class _DeactivateItemDialog extends StatelessWidget {
  const _DeactivateItemDialog({required this.itemName});

  final String itemName;

  @override
  Widget build(BuildContext context) => Theme(
    data: CatalogTheme.of(context),
    child: AlertDialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      titlePadding: const EdgeInsets.fromLTRB(17, 17, 17, 8),
      contentPadding: const EdgeInsets.symmetric(horizontal: 17),
      actionsPadding: const EdgeInsets.fromLTRB(17, 16, 17, 17),
      scrollable: true,
      title: const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              color: Color(0xFFFDE9E8),
              borderRadius: BorderRadius.all(Radius.circular(9)),
            ),
            child: Padding(
              padding: EdgeInsets.all(9),
              child: Icon(
                Icons.remove_circle_outline,
                color: CatalogTheme.danger,
                size: 19,
              ),
            ),
          ),
          SizedBox(height: 10),
          Text(
            'Nonaktifkan item?',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
          ),
        ],
      ),
      content: Text.rich(
        TextSpan(
          children: [
            TextSpan(
              text: itemName,
              style: const TextStyle(
                color: CatalogTheme.ink,
                fontWeight: FontWeight.w700,
              ),
            ),
            const TextSpan(
              text: ' tidak akan tersedia untuk transaksi baru. Item bisa diaktifkan kembali dari Katalog.',
            ),
          ],
        ),
        style: const TextStyle(fontSize: 13, color: CatalogTheme.secondary),
      ),
      actions: [
        Row(
          children: [
            Expanded(
              flex: 5,
              child: OutlinedButton(
                onPressed: () => Navigator.pop(context, false),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 44),
                  shape: _buttonShape,
                  side: const BorderSide(color: CatalogTheme.chipBorder),
                  foregroundColor: CatalogTheme.ink,
                  padding: const EdgeInsets.symmetric(horizontal: 7),
                ),
                child: const Text('Batal', textAlign: TextAlign.center),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              flex: 7,
              child: FilledButton(
                onPressed: () => Navigator.pop(context, true),
                style: FilledButton.styleFrom(
                  minimumSize: const Size(0, 44),
                  shape: _buttonShape,
                  backgroundColor: CatalogTheme.danger,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 7),
                ),
                child: const Text('Nonaktifkan', textAlign: TextAlign.center),
              ),
            ),
          ],
        ),
      ],
    ),
  );
}

class _CatalogItemRow extends StatelessWidget {
  const _CatalogItemRow({
    super.key,
    required this.item,
    required this.statusActionEnabled,
    required this.onSelected,
  });

  final CatalogItem item;
  final bool statusActionEnabled;
  final ValueChanged<_ItemAction> onSelected;

  @override
  Widget build(BuildContext context) {
    final showStatus = !item.isActive || item.isBarang;
    final wholesale = item.wholesalePrice;
    final minimum = item.wholesaleMinQuantity;
    return Padding(
      padding: const EdgeInsets.fromLTRB(11, 12, 2, 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _CatalogIcon(
            item.isBarang ? Icons.inventory_2_outlined : Icons.build_outlined,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final price = CurrencyFormatter.format(item.sellingPrice);
                const priceStyle = TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  fontFeatures: [FontFeature.tabularFigures()],
                );
                final measurement = TextPainter(
                  text: TextSpan(
                    text: price,
                    style: DefaultTextStyle.of(context).style.merge(priceStyle),
                  ),
                  textDirection: Directionality.of(context),
                  textScaler: MediaQuery.textScalerOf(context),
                )..layout();
                final priceWidth = measurement.width.ceilToDouble();
                measurement.dispose();
                final details = Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.name,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      item.category,
                      style: TextStyle(
                        fontSize: 12,
                        color: context.catalogSecondary,
                      ),
                    ),
                    if (showStatus) ...[
                      const SizedBox(height: 6),
                      _CatalogStatus(item: item),
                    ],
                  ],
                );
                final amount = Text(
                  price,
                  style: priceStyle,
                  textAlign: TextAlign.end,
                );
                // Leave enough space for the stock label and let wholesale
                // details use the full row instead of splitting the amounts.
                final stack =
                    constraints.maxWidth - priceWidth < 110 ||
                    (wholesale != null && minimum != null);
                if (!stack) {
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: details),
                      const SizedBox(width: 6),
                      Padding(
                        padding: const EdgeInsets.only(top: 9),
                        child: amount,
                      ),
                    ],
                  );
                }
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    details,
                    const SizedBox(height: 6),
                    amount,
                    if (wholesale != null && minimum != null)
                      Text(
                        'Grosir: ${CurrencyFormatter.format(wholesale)} '
                        '(Min. ${QuantityFormatter.format(minimum)})',
                        textAlign: TextAlign.end,
                        style: TextStyle(
                          fontSize: 11,
                          color: context.catalogSecondary,
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
          PopupMenuButton<_ItemAction>(
            enabled: statusActionEnabled,
            color: context.catalogSurface,
            position: PopupMenuPosition.under,
            shape: _buttonShape,
            tooltip: 'Aksi ${item.name}',
            icon: Icon(
              Icons.more_vert,
              size: 19,
              color: context.catalogSecondary,
            ),
            onSelected: onSelected,
            itemBuilder: (_) => [
              const PopupMenuItem(
                value: _ItemAction.edit,
                child: ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.edit_outlined, size: 18),
                  title: Text('Edit item'),
                ),
              ),
              PopupMenuItem(
                value: item.isActive
                    ? _ItemAction.deactivate
                    : _ItemAction.activate,
                child: ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  textColor: item.isActive
                      ? context.catalogDanger
                      : context.catalogAccent,
                  iconColor: item.isActive
                      ? context.catalogDanger
                      : context.catalogAccent,
                  leading: Icon(
                    item.isActive ? Icons.remove_circle_outline : Icons.check,
                    size: 18,
                  ),
                  title: Text(
                    item.isActive ? 'Nonaktifkan item' : 'Aktifkan item',
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CatalogIcon extends StatelessWidget {
  const _CatalogIcon(this.icon);

  final IconData icon;

  @override
  Widget build(BuildContext context) => Container(
    width: 32,
    height: 32,
    decoration: BoxDecoration(
      color: context.catalogIcon,
      borderRadius: BorderRadius.circular(8),
    ),
    child: Icon(icon, size: 17, color: context.catalogSecondary),
  );
}

class _CatalogStatus extends StatelessWidget {
  const _CatalogStatus({required this.item});

  final CatalogItem item;

  @override
  Widget build(BuildContext context) {
    final quantity = QuantityFormatter.format(item.stockQuantity ?? 0);
    final theme = Theme.of(context);
    final colors = theme.brightness == Brightness.dark
        ? theme.extension<AppSemanticColors>() ?? AppSemanticColors.dark
        : const AppSemanticColors(
            success: (
              background: CatalogTheme.availableBackground,
              foreground: CatalogTheme.availableText,
            ),
            warning: (
              background: Color(0xFFFFF1D7),
              foreground: Color(0xFF844406),
            ),
            danger: (
              background: Color(0xFFFDE9E8),
              foreground: Color(0xFF962A36),
            ),
            neutral: (
              background: Color(0xFFEEF0F2),
              foreground: Color(0xFF415261),
            ),
          );
    final (label, status) = !item.isActive
        ? ('Nonaktif', colors.neutral)
        : switch (CatalogStockLevel.of(item)) {
            CatalogStockLevel.available => (
              '$quantity stok tersedia',
              colors.success,
            ),
            CatalogStockLevel.low => (
              'Stok menipis · $quantity',
              colors.warning,
            ),
            CatalogStockLevel.empty => ('Stok habis', colors.danger),
          };
    return DecoratedBox(
      decoration: BoxDecoration(
        color: status.background,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: status.foreground,
          ),
        ),
      ),
    );
  }
}

class _CatalogMessage extends StatelessWidget {
  const _CatalogMessage({
    required this.icon,
    this.iconColor,
    required this.title,
    required this.action,
    this.subtitle,
  });

  final IconData icon;
  final Color? iconColor;
  final String title;
  final Widget action;
  final String? subtitle;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: context.catalogSelection,
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(
              icon,
              size: 22,
              color: iconColor ?? context.catalogAccent,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
          ),
          if (subtitle case final subtitle?) ...[
            const SizedBox(height: 9),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: context.catalogSecondary),
            ),
          ],
          const SizedBox(height: 14),
          action,
        ],
      ),
    ),
  );
}
