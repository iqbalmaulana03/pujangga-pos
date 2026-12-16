import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../../app/router/app_router.dart';
import '../../../../app/theme/catalog_theme.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../shared/widgets/main_navigation_shell.dart';
import '../../domain/entities/riwayat_transaksi_summary.dart';
import '../controllers/riwayat_controller.dart';
import '../models/riwayat_state.dart';

class RiwayatPage extends ConsumerStatefulWidget {
  const RiwayatPage({super.key});

  @override
  ConsumerState<RiwayatPage> createState() => _RiwayatPageState();
}

class _RiwayatPageState extends ConsumerState<RiwayatPage> {
  static const _destinations = [
    AppRoutes.home,
    AppRoutes.catalog,
    AppRoutes.transaction,
    AppRoutes.stock,
    AppRoutes.reports,
  ];

  late final TextEditingController _searchController;

  @override
  void initState() {
    super.initState();
    final state = ref.read(riwayatControllerProvider).value;
    _searchController = TextEditingController(text: state?.searchQuery);
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final history = ref.watch(riwayatControllerProvider);
    final controller = ref.read(riwayatControllerProvider.notifier);
    ref.listen(riwayatControllerProvider, (_, next) {
      final query = next.value?.searchQuery;
      if (query != null && query != _searchController.text) {
        _searchController.text = query;
      }
    });

    final theme = CatalogTheme.listTheme(context);
    final background = theme.brightness == Brightness.dark
        ? theme.scaffoldBackgroundColor
        : CatalogTheme.background;
    return Theme(
      data: theme,
      child: Scaffold(
        backgroundColor: background,
        appBar: AppBar(
          backgroundColor: background,
          scrolledUnderElevation: 0,
          toolbarHeight: 54,
          titleSpacing: 0,
          leading: BackButton(
            color: context.catalogInk,
            onPressed: () {
              if (context.canPop()) {
                context.pop();
              } else {
                context.go(AppRoutes.transaction);
              }
            },
          ),
          title: Text(
            'Riwayat Transaksi',
            style: TextStyle(
              fontFamily: 'Geist',
              color: context.catalogInk,
              fontSize: 25,
              fontWeight: FontWeight.w700,
              letterSpacing: -1.1,
            ),
          ),
        ),
        bottomNavigationBar: CatalogNavigationBar(
          selectedIndex: 2,
          onDestinationSelected: (index) => context.go(_destinations[index]),
        ),
        body: SafeArea(
          top: false,
          bottom: false,
          child: history.when(
            data: (state) => RefreshIndicator(
              onRefresh: controller.refresh,
              child: CustomScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                slivers: [
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                    sliver: SliverToBoxAdapter(
                      child: _HistoryFilters(
                        searchController: _searchController,
                        state: state,
                        onSearch: controller.updateSearch,
                        onDate: controller.updateDateFilter,
                        onPayment: controller.updatePaymentFilter,
                      ),
                    ),
                  ),
                  if (state.filteredTransactions.isEmpty)
                    SliverFillRemaining(
                      hasScrollBody: false,
                      child: _HistoryEmpty(
                        hasTransactions: state.allTransactions.isNotEmpty,
                        onStartSale: () => context.go(AppRoutes.transaction),
                      ),
                    )
                  else
                    ..._buildGroups(state),
                ],
              ),
            ),
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (_, _) => Center(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('Gagal memuat riwayat transaksi'),
                    TextButton(
                      onPressed: controller.refresh,
                      child: const Text('Coba Lagi'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Iterable<Widget> _buildGroups(RiwayatState state) {
    final dateFormat = DateFormat('EEEE, d MMMM y', 'id');
    final timeFormat = DateFormat('HH.mm', 'id');
    return state.transactionsByDay.entries.map(
      (group) => SliverPadding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
        sliver: SliverMainAxisGroup(
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.only(bottom: 7),
                child: Semantics(
                  header: true,
                  child: Text(
                    dateFormat.format(group.key),
                    style: TextStyle(
                      color: context.catalogSecondary,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ),
            DecoratedSliver(
              decoration: BoxDecoration(
                color: context.catalogSurface,
                border: Border.all(color: context.catalogDivider),
                borderRadius: BorderRadius.circular(11),
              ),
              sliver: SliverPadding(
                padding: const EdgeInsets.all(1),
                sliver: SliverList.separated(
                  itemCount: group.value.length,
                  separatorBuilder: (_, _) =>
                      Divider(height: 1, color: context.catalogDivider),
                  itemBuilder: (context, index) {
                    final transaction = group.value[index];
                    return _TransactionRow(
                      transaction: transaction,
                      time: timeFormat.format(transaction.createdAt.toLocal()),
                      onTap: () {
                        FocusScope.of(context).unfocus();
                        context.push(
                          '${AppRoutes.history}/${Uri.encodeComponent(transaction.invoiceNumber)}',
                        );
                      },
                    );
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HistoryFilters extends StatelessWidget {
  const _HistoryFilters({
    required this.searchController,
    required this.state,
    required this.onSearch,
    required this.onDate,
    required this.onPayment,
  });

  static const _dates = {
    'semua': 'Semua Tanggal',
    'hari_ini': 'Hari Ini',
    '7_hari': '7 Hari',
    '30_hari': '30 Hari',
  };

  final TextEditingController searchController;
  final RiwayatState state;
  final ValueChanged<String> onSearch;
  final ValueChanged<String> onDate;
  final ValueChanged<String> onPayment;

  @override
  Widget build(BuildContext context) {
    final selectedPayment = normalizeHistoryPayment(state.paymentFilter);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextField(
          controller: searchController,
          onChanged: onSearch,
          textInputAction: TextInputAction.search,
          style: const TextStyle(fontSize: 13),
          decoration: InputDecoration(
            hintText: 'Cari faktur atau barang…',
            hintStyle: TextStyle(color: context.catalogSecondary),
            prefixIcon: const Icon(Icons.search, size: 19),
            prefixIconColor: context.catalogSecondary,
            suffixIcon: state.searchQuery.isEmpty
                ? null
                : IconButton(
                    tooltip: 'Hapus pencarian',
                    icon: const Icon(Icons.close, size: 18),
                    onPressed: () {
                      searchController.clear();
                      onSearch('');
                    },
                  ),
            filled: true,
            fillColor: context.catalogControl,
            contentPadding: const EdgeInsets.symmetric(vertical: 12),
            constraints: const BoxConstraints(minHeight: 46),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(9),
              borderSide: BorderSide(color: context.catalogOutline),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(9),
              borderSide: BorderSide(color: context.catalogAccent, width: 2),
            ),
          ),
        ),
        const SizedBox(height: 4),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final date in _dates.entries)
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ChoiceChip(
                    label: Text(date.value),
                    labelStyle: _filterTextStyle(
                      context,
                      state.dateFilter == date.key,
                    ),
                    selected: state.dateFilter == date.key,
                    onSelected: (_) => onDate(date.key),
                    showCheckmark: false,
                    padding: EdgeInsets.zero,
                    labelPadding: const EdgeInsets.symmetric(horizontal: 8),
                    visualDensity: const VisualDensity(vertical: -2),
                    backgroundColor: context.catalogControl,
                    selectedColor: context.catalogSelection,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(7),
                    ),
                    side: BorderSide(
                      color:
                          state.dateFilter == date.key &&
                              Theme.of(context).brightness == Brightness.light
                          ? const Color(0xFFAEC4F3)
                          : context.catalogChipBorder,
                    ),
                  ),
                ),
            ],
          ),
        ),
        PopupMenuButton<String>(
          tooltip: 'Metode pembayaran',
          initialValue: selectedPayment,
          onSelected: onPayment,
          itemBuilder: (_) => [
            for (final payment in state.paymentOptions)
              PopupMenuItem(
                value: payment,
                child: Text(_paymentLabel(payment)),
              ),
          ],
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Align(
              alignment: Alignment.centerLeft,
              widthFactor: 1,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: selectedPayment == 'semua'
                      ? context.catalogControl
                      : context.catalogSelection,
                  border: Border.all(color: context.catalogChipBorder),
                  borderRadius: BorderRadius.circular(7),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 7,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.filter_list,
                        size: 15,
                        color: context.catalogSecondary,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        _paymentLabel(selectedPayment),
                        style: _filterTextStyle(
                          context,
                          selectedPayment != 'semua',
                        ),
                      ),
                      const SizedBox(width: 6),
                      Icon(
                        Icons.keyboard_arrow_down,
                        size: 15,
                        color: context.catalogSecondary,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  TextStyle _filterTextStyle(BuildContext context, bool selected) => TextStyle(
    color: selected ? context.catalogSelectedText : context.catalogSecondary,
    fontSize: 11,
    fontWeight: FontWeight.w600,
  );
}

class _TransactionRow extends StatelessWidget {
  const _TransactionRow({
    required this.transaction,
    required this.time,
    required this.onTap,
  });

  static const _numberStyle = TextStyle(
    fontSize: 13,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.3,
    fontFeatures: [FontFeature.tabularFigures()],
  );

  final RiwayatTransaksiSummary transaction;
  final String time;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final numberStyle = _numberStyle.copyWith(color: context.catalogInk);
    final names = transaction.itemNames;
    final summary = switch (names.length) {
      0 => transaction.itemSummary,
      1 => names.first,
      _ => '${names.first} (+${names.length - 1})',
    };

    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 66),
          padding: const EdgeInsets.all(10),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: Theme.of(context).brightness == Brightness.dark
                      ? context.catalogIcon
                      : const Color(0xFFF0F2F1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(
                  Icons.receipt_long_outlined,
                  size: 18,
                  color: context.catalogSecondary,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(transaction.invoiceNumber, style: numberStyle),
                    const SizedBox(height: 2),
                    Text(
                      summary,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: context.catalogSecondary,
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '$time · ${_paymentLabel(transaction.paymentMethod)} · ${transaction.itemCount} barang',
                      style: TextStyle(
                        color: context.catalogSecondary,
                        fontSize: 11,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 120),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      CurrencyFormatter.format(transaction.totalAmount),
                      style: numberStyle,
                      textAlign: TextAlign.end,
                    ),
                    if (transaction.status == 'voided') ...[
                      const SizedBox(height: 4),
                      const _VoidedBadge(),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 6),
              Padding(
                padding: const EdgeInsets.only(top: 14),
                child: Icon(
                  Icons.chevron_right,
                  size: 15,
                  color: context.catalogSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _VoidedBadge extends StatelessWidget {
  const _VoidedBadge();

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: Theme.of(context).brightness == Brightness.dark
          ? Theme.of(context).colorScheme.errorContainer
          : const Color(0xFFFDE9E8),
      borderRadius: BorderRadius.circular(5),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
      child: Wrap(
        alignment: WrapAlignment.end,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 3,
        children: [
          Icon(Icons.error_outline, size: 12, color: context.catalogDanger),
          Text(
            'Dibatalkan',
            style: TextStyle(
              color: context.catalogDanger,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    ),
  );
}

class _HistoryEmpty extends StatelessWidget {
  const _HistoryEmpty({
    required this.hasTransactions,
    required this.onStartSale,
  });

  final bool hasTransactions;
  final VoidCallback onStartSale;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 36),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: context.catalogSelection,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              hasTransactions ? Icons.search_off : Icons.receipt_long_outlined,
              color: context.catalogSelectedText,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            hasTransactions
                ? 'Tidak ada transaksi yang cocok'
                : 'Belum ada transaksi',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 240),
            child: Text(
              hasTransactions
                  ? 'Ubah kata kunci atau filter untuk melihat transaksi lain.'
                  : 'Transaksi yang sudah selesai akan muncul di sini.',
              textAlign: TextAlign.center,
              style: TextStyle(color: context.catalogSecondary, fontSize: 13),
            ),
          ),
          if (!hasTransactions) ...[
            const SizedBox(height: 14),
            FilledButton.icon(
              onPressed: onStartSale,
              style: FilledButton.styleFrom(
                minimumSize: const Size(0, 48),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              icon: const Icon(Icons.add, size: 17),
              label: const Text('Mulai Penjualan Baru'),
            ),
          ],
        ],
      ),
    ),
  );
}

String _paymentLabel(String payment) =>
    switch (normalizeHistoryPayment(payment)) {
      'semua' => 'Semua Pembayaran',
      'tunai' => 'Tunai',
      'qris' => 'QRIS',
      'transfer' => 'Transfer',
      'ewallet' => 'E-wallet',
      'kartu' => 'Kartu',
      _ => payment,
    };
