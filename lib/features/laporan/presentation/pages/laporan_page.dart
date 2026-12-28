import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../../app/router/app_router.dart';
import '../../../../app/theme/app_semantic_colors.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../core/utils/quantity_formatter.dart';
import '../../../../shared/widgets/pujangga_date_range_picker.dart';
import '../../../pengeluaran/data/repositories/expense_repository.dart';
import '../../domain/entities/employee_report_summary.dart';
import '../../domain/entities/item_sales_summary.dart';
import '../../domain/entities/report_period.dart';
import '../../domain/entities/sales_report_snapshot.dart';
import '../controllers/laporan_controller.dart';
import '../laporan_style.dart';
import '../widgets/capital_growth_section.dart';
import '../widgets/sales_trend_card.dart';

enum _ReportTopic { trends, items, capital, employees }

class LaporanPage extends ConsumerStatefulWidget {
  const LaporanPage({super.key});

  @override
  ConsumerState<LaporanPage> createState() => _LaporanPageState();
}

class _LaporanPageState extends ConsumerState<LaporanPage> {
  _ReportTopic? _openTopic;
  bool _profitOpen = false;

  LaporanStyle get _style => LaporanStyle.of(context);

  Future<void> _refresh(ReportPeriod period) async {
    ref.invalidate(salesReportSnapshotByPeriodProvider(period));
    ref.invalidate(salesReportSnapshotProvider);
    ref.invalidate(capitalMetricsProvider);
    ref.invalidate(employeeReportProvider);
    ref.invalidate(expenseEntriesProvider);
    try {
      await ref.read(salesReportSnapshotProvider.future);
    } catch (_) {
      // The report provider supplies the error and retry state.
    }
  }

  Future<void> _selectPeriod(ReportPeriod period) async {
    if (period != ReportPeriod.kustom) {
      ref.read(selectedReportPeriodProvider.notifier).select(period);
      ref.read(customReportRangeProvider.notifier).setRange(null);
      return;
    }

    final today = DateUtils.dateOnly(DateTime.now());
    final current = ref.read(customReportRangeProvider);
    final picked = await showPujanggaDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: today,
      initialDateRange: DateTimeRange(
        start:
            current?.start ?? DateTime(today.year, today.month, today.day - 7),
        end: current == null ? today : _lastDay(current.endExclusive),
      ),
      lightAccent: LaporanStyle.lightAccent,
    );
    if (!mounted || picked == null) return;
    final end = picked.end;
    ref
        .read(customReportRangeProvider.notifier)
        .setRange(
          ReportRange(
            start: picked.start,
            endExclusive: DateTime(end.year, end.month, end.day + 1),
          ),
        );
    ref.read(selectedReportPeriodProvider.notifier).select(period);
  }

  @override
  Widget build(BuildContext context) {
    final period = ref.watch(selectedReportPeriodProvider);
    final customRange = ref.watch(customReportRangeProvider);
    final report = ref.watch(salesReportSnapshotProvider);
    final snapshot = report.value;
    final range =
        snapshot != null && snapshot.period == period && !report.isReloading
        ? ReportRange(
            start: snapshot.start,
            endExclusive: snapshot.endExclusive,
          )
        : (period == ReportPeriod.kustom ? customRange : null) ??
              period.resolveRange();
    final theme = Theme.of(context);
    final style = _style;

    final reportTheme = theme.copyWith(
      textTheme: theme.textTheme.apply(
        fontFamily: 'Geist',
        bodyColor: style.ink,
        displayColor: style.ink,
      ),
      colorScheme: theme.colorScheme.copyWith(primary: style.accent),
    );

    return ColoredBox(
      color: style.background,
      child: SafeArea(
        top: false,
        bottom: false,
        child: RefreshIndicator(
          color: style.accent,
          onRefresh: () => _refresh(period),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            children: [
              // Popup routes capture local themes; use the live app theme here.
              _periodPicker(period, range),
              const SizedBox(height: 12),
              for (final child in report.when(
                data: _reportContent,
                loading: () => <Widget>[
                  const Padding(
                    padding: EdgeInsets.all(32),
                    child: Center(child: CircularProgressIndicator()),
                  ),
                ],
                error: (_, _) => <Widget>[
                  _ReportSurface(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        children: [
                          const Text('Gagal memuat laporan'),
                          const SizedBox(height: 8),
                          FilledButton(
                            onPressed: () => _refresh(period),
                            child: const Text('Muat Ulang'),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ))
                Theme(data: reportTheme, child: child),
            ],
          ),
        ),
      ),
    );
  }

  Widget _periodPicker(ReportPeriod period, ReportRange range) {
    final style = _style;
    return _ReportSurface(
      child: PopupMenuButton<ReportPeriod>(
        tooltip: 'Pilih periode laporan',
        initialValue: period,
        onSelected: _selectPeriod,
        itemBuilder: (context) => [
          for (final option in ReportPeriod.values)
            PopupMenuItem(
              value: option,
              child: Text(
                option.label,
                style: const TextStyle(fontFamily: 'Geist'),
              ),
            ),
        ],
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            children: [
              Icon(
                Icons.calendar_today_outlined,
                color: style.accent,
                size: 18,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text.rich(
                  TextSpan(
                    text: period.label,
                    children: [
                      TextSpan(
                        text: '  ·  ${_formatRange(range, period)}',
                        style: TextStyle(color: style.secondary),
                      ),
                    ],
                  ),
                  style: TextStyle(
                    fontFamily: 'Geist',
                    fontWeight: FontWeight.w600,
                    color: style.ink,
                  ),
                ),
              ),
              Icon(Icons.expand_more, color: style.secondary),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _reportContent(SalesReportSnapshot snapshot) {
    final style = _style;
    final items = [...snapshot.itemSummaries]
      ..sort((first, second) {
        final byQuantity = second.quantitySold.compareTo(first.quantitySold);
        return byQuantity == 0
            ? first.itemName.compareTo(second.itemName)
            : byQuantity;
      });
    final employees = ref.watch(
      employeeReportProvider((snapshot.start, snapshot.endExclusive)),
    );
    final staff = employees.value ?? [];
    final capital = ref.watch(capitalMetricsProvider).value;
    final paymentOrder =
        snapshot.paymentMethodBreakdown.entries
            .where((payment) => payment.value > 0)
            .toList()
          ..sort((first, second) => second.value.compareTo(first.value));
    final leadingPayment = paymentOrder.firstOrNull;
    final roi = capital != null && capital.initialCapital > 0
        ? capital.roiPercentage
        : null;

    return [
      _transactionCard(snapshot),
      const SizedBox(height: 12),
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: _metricCard(
              'Total Pendapatan',
              CurrencyFormatter.format(snapshot.revenue),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: _metricCard(
              'Keuntungan Bersih',
              snapshot.marginIsComplete
                  ? CurrencyFormatter.format(snapshot.netProfit)
                  : 'Belum lengkap',
              color: !snapshot.marginIsComplete || snapshot.netProfit < 0
                  ? style.negative
                  : style.accent,
            ),
          ),
        ],
      ),
      const SizedBox(height: 12),
      _ReportSurface(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _Disclosure(
              title: 'Rincian laba',
              expanded: _profitOpen,
              compact: true,
              onTap: () => setState(() => _profitOpen = !_profitOpen),
            ),
            if (_profitOpen) _profitDetails(snapshot),
          ],
        ),
      ),
      const SizedBox(height: 12),
      if (!snapshot.hasTransactions) ...[
        _ReportSurface(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                const Text('Belum ada data laporan'),
                const SizedBox(height: 8),
                FilledButton(
                  onPressed: () => context.push(AppRoutes.transaction),
                  child: const Text('Buat Transaksi'),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
      ],
      _ReportSurface(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _topic(
              _ReportTopic.trends,
              'Tren & Pembayaran',
              summary: leadingPayment == null
                  ? null
                  : '${leadingPayment.key} ${_percent(leadingPayment.value)}',
              body: () => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SalesTrendCard(
                    trend: snapshot.salesTrend,
                    candles: snapshot.salesCandles,
                    period: snapshot.period,
                  ),
                  Divider(height: 24, color: style.divider),
                  const _SectionTitle('Metode Pembayaran'),
                  const SizedBox(height: 8),
                  for (final payment in paymentOrder)
                    _PaymentMethodRow(
                      method: payment.key,
                      amount: CurrencyFormatter.format(
                        snapshot.revenue * payment.value,
                      ),
                      percentage: _percent(payment.value),
                      share: payment.value,
                      leading: payment.key == leadingPayment?.key,
                    ),
                  if (paymentOrder.isEmpty)
                    Text(
                      'Belum ada pembayaran pada periode ini.',
                      style: TextStyle(color: style.secondary),
                    ),
                ],
              ),
            ),
            const _TopicDivider(),
            _topic(
              _ReportTopic.items,
              'Item & Margin',
              summary: items.isEmpty
                  ? null
                  : '${QuantityFormatter.format(items.first.quantitySold)} terjual',
              body: () => _itemDetails(snapshot, items),
            ),
            const _TopicDivider(),
            _topic(
              _ReportTopic.capital,
              'Modal Usaha',
              summary: roi == null
                  ? null
                  : 'ROI ${roi.toStringAsFixed(1).replaceAll('.', ',')}%',
              summaryColor: roi != null && roi < 0
                  ? style.negative
                  : style.accent,
              body: () => const CapitalGrowthSection(),
            ),
            if (staff.isNotEmpty) ...[
              const _TopicDivider(),
              _topic(
                _ReportTopic.employees,
                'Kinerja Karyawan',
                summary: '${staff.length} staf',
                body: () => _employeeDetails(staff),
              ),
            ],
          ],
        ),
      ),
      if (employees.hasError) ...[
        const SizedBox(height: 8),
        const Text('Laporan karyawan gagal dimuat.'),
      ],
    ];
  }

  Widget _employeeDetails(List<EmployeeReportSummary> staff) {
    final style = _style;
    final divider = Divider(height: 1, thickness: 1, color: style.divider);
    final totalTransactions = staff.fold<int>(
      0,
      (total, employee) => total + employee.transactionCount,
    );
    final totalRevenue = staff.fold<double>(
      0,
      (total, employee) => total + employee.revenue,
    );

    Widget row(
      String label,
      int transactions,
      double revenue, {
      double? expense,
    }) {
      final isTotal = expense == null;
      final weight = isTotal ? FontWeight.w600 : FontWeight.w400;
      final activity =
          '${QuantityFormatter.format(transactions)} transaksi · '
          '${CurrencyFormatter.format(revenue)}';
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Text(
                label,
                style: TextStyle(color: style.ink, fontWeight: weight),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              flex: 2,
              child: Text(
                expense == null
                    ? activity
                    : '$activity\n${CurrencyFormatter.format(expense)} biaya',
                textAlign: TextAlign.end,
                style: TextStyle(
                  color: isTotal ? style.ink : style.secondary,
                  fontSize: 12,
                  fontWeight: weight,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Column(
      children: [
        divider,
        for (final employee in staff) ...[
          row(
            employee.employeeName,
            employee.transactionCount,
            employee.revenue,
            expense: employee.expense,
          ),
          divider,
        ],
        row('Total', totalTransactions, totalRevenue),
      ],
    );
  }

  Widget _transactionCard(SalesReportSnapshot snapshot) {
    final style = _style;
    return _ReportSurface(
      color: style.transaction,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('Transaksi', style: TextStyle(color: style.onTransaction)),
                Icon(
                  Icons.receipt_long_outlined,
                  color: style.isDark ? style.accent : style.selection,
                  size: 18,
                ),
              ],
            ),
            Divider(height: 20, color: style.transactionDivider),
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _MetricValue(
                        '${snapshot.transactionCount}',
                        size: 32,
                        color: style.transactionValue,
                      ),
                      Text(
                        'Transaksi selesai',
                        style: TextStyle(
                          color: style.onTransaction,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Container(
                    decoration: BoxDecoration(
                      border: Border(
                        left: BorderSide(color: style.transactionDivider),
                      ),
                    ),
                    padding: const EdgeInsets.only(left: 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          'Rata-rata Transaksi',
                          textAlign: TextAlign.end,
                          style: TextStyle(
                            color: style.onTransaction,
                            fontSize: 12,
                          ),
                        ),
                        _MetricValue(
                          CurrencyFormatter.format(
                            snapshot.averageTransactionValue,
                          ),
                          alignment: Alignment.centerRight,
                          size: 17,
                          color: style.transactionValue,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            Divider(height: 20, color: style.transactionDivider),
            TextButton(
              style: TextButton.styleFrom(
                foregroundColor: style.transactionValue,
                backgroundColor: style.historyBackground,
                alignment: Alignment.centerLeft,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              onPressed: () => context.push(AppRoutes.history),
              child: Row(
                children: [
                  const Expanded(child: Text('Lihat Riwayat Transaksi')),
                  Icon(
                    Icons.chevron_right,
                    size: 20,
                    color: style.isDark ? style.onTransaction : null,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _metricCard(String label, String value, {Color? color}) {
    return _ReportSurface(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: TextStyle(color: _style.secondary, fontSize: 12),
            ),
            const SizedBox(height: 4),
            _MetricValue(value, color: color),
          ],
        ),
      ),
    );
  }

  Widget _profitDetails(SalesReportSnapshot snapshot) {
    final style = _style;
    final expensesUri = Uri(
      path: AppRoutes.expenses,
      queryParameters: {
        'start': snapshot.start.toIso8601String(),
        'end': snapshot.endExclusive.toIso8601String(),
      },
    );
    final topDivider = style.isDark ? style.divider : style.outline;
    final innerDivider = style.isDark
        ? style.divider
        : style.outline.withValues(alpha: 0.6);
    final expenses = snapshot.totalExpenses;
    final expenseValue = expenses > 0
        ? CurrencyFormatter.format(-expenses)
        : CurrencyFormatter.format(0);
    final labelStyle = TextStyle(
      fontSize: 12,
      height: 16 / 12,
      letterSpacing: 0.12,
      color: style.secondary,
    );
    final valueStyle = TextStyle(
      fontSize: 12,
      height: 16 / 12,
      letterSpacing: 0.24,
      fontWeight: FontWeight.w500,
      color: style.ink,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Divider(height: 1, thickness: 1, color: topDivider),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _ProfitDetailRow(
                label: 'Margin Kotor',
                value: snapshot.marginIsComplete
                    ? CurrencyFormatter.format(snapshot.margin)
                    : 'Belum lengkap',
                labelStyle: labelStyle,
                valueStyle: valueStyle,
              ),
              const SizedBox(height: 8),
              _ProfitDetailRow(
                label: 'Pengeluaran (termasuk komisi)',
                value: expenseValue,
                labelStyle: labelStyle,
                valueStyle: valueStyle.copyWith(color: style.negative),
              ),
              if (!snapshot.marginIsComplete) ...[
                const SizedBox(height: 8),
                Text(
                  'Margin belum lengkap. Lengkapi harga modal atau biaya dasar.',
                  style: labelStyle,
                ),
              ],
              Container(
                padding: const EdgeInsets.only(top: 6),
                decoration: BoxDecoration(
                  border: Border(top: BorderSide(color: innerDivider)),
                ),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Semantics(
                    button: true,
                    child: InkWell(
                      onTap: () => context.push(expensesUri.toString()),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 48),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                'Rincian Pengeluaran',
                                style: valueStyle.copyWith(color: style.accent),
                              ),
                              const SizedBox(width: 4),
                              Icon(
                                Icons.chevron_right,
                                size: 15,
                                color: style.accent,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _topic(
    _ReportTopic topic,
    String title, {
    required String? summary,
    required Widget Function() body,
    Color? summaryColor,
  }) {
    final expanded = _openTopic == topic;
    final isCapital = topic == _ReportTopic.capital;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Disclosure(
          title: title,
          summary: summary,
          summaryColor: summaryColor,
          expanded: expanded,
          onTap: () => setState(() => _openTopic = expanded ? null : topic),
        ),
        if (isCapital && expanded) const _TopicDivider(),
        if (expanded)
          Padding(
            padding: EdgeInsets.fromLTRB(12, isCapital ? 8 : 0, 12, 12),
            child: body(),
          ),
      ],
    );
  }

  Widget _itemDetails(
    SalesReportSnapshot snapshot,
    List<ItemSalesSummary> items,
  ) {
    final style = _style;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _TopicDivider(),
        const SizedBox(height: 8),
        const _SectionTitle('Item Terlaris'),
        for (final (index, item) in items.indexed)
          _RankedItemRow(
            rank: index + 1,
            name: item.itemName,
            value: '${QuantityFormatter.format(item.quantitySold)} terjual',
            valueColor: style.secondary,
          ),
        if (items.isEmpty)
          Text(
            'Belum ada item terjual pada periode ini.',
            style: TextStyle(color: style.secondary),
          ),
        const SizedBox(height: 12),
        const _TopicDivider(),
        const SizedBox(height: 12),
        const _SectionTitle('Produk Margin Tertinggi'),
        for (final (index, item) in snapshot.topMarginItems.indexed)
          _RankedItemRow(
            rank: index + 1,
            name: item.name,
            value: 'Margin ${item.marginPercent.toStringAsFixed(1)}%',
            valueColor: style.accent,
          ),
        if (snapshot.topMarginItems.isEmpty)
          Text(
            'Belum ada item dengan data margin.',
            style: TextStyle(color: style.secondary),
          ),
        if (!snapshot.catalogMarginIsComplete) ...[
          const SizedBox(height: 8),
          const _MissingCatalogCostNotice(),
        ],
      ],
    );
  }
}

String _percent(double fraction) => '${(fraction * 100).toStringAsFixed(0)}%';

DateTime _lastDay(DateTime endExclusive) =>
    DateTime(endExclusive.year, endExclusive.month, endExclusive.day - 1);

String _formatRange(ReportRange range, ReportPeriod period) {
  final start = range.start;
  final end = _lastDay(range.endExclusive);
  return switch (period) {
    ReportPeriod.harian => DateFormat('d MMM y', 'id').format(start),
    ReportPeriod.bulanan => DateFormat('MMMM y', 'id').format(start),
    ReportPeriod.tahunan => '${start.year}',
    ReportPeriod.mingguan || ReportPeriod.kustom =>
      start == end
          ? DateFormat('d MMM y', 'id').format(start)
          : '${DateFormat(start.year == end.year ? 'd MMM' : 'd MMM y', 'id').format(start)}'
                '–${DateFormat('d MMM y', 'id').format(end)}',
  };
}

class _ReportSurface extends StatelessWidget {
  const _ReportSurface({required this.child, this.color});

  final Widget child;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final style = LaporanStyle.of(context);
    return Material(
      color: color ?? style.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: color == null
            ? BorderSide(color: style.outline)
            : style.isDark
            ? BorderSide(color: style.outline)
            : BorderSide.none,
      ),
      clipBehavior: Clip.antiAlias,
      child: child,
    );
  }
}

class _Disclosure extends StatelessWidget {
  const _Disclosure({
    required this.title,
    required this.expanded,
    required this.onTap,
    this.summary,
    this.summaryColor,
    this.compact = false,
  });

  final String title;
  final String? summary;
  final Color? summaryColor;
  final bool expanded;
  final bool compact;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final caption = summary;
    final style = LaporanStyle.of(context);
    return Semantics(
      button: true,
      expanded: expanded,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: compact ? 44 : 46),
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: 14,
              vertical: compact ? 10 : 8,
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    title,
                    style: compact
                        ? TextStyle(
                            fontSize: 12,
                            height: 16 / 12,
                            letterSpacing: 0.24,
                            fontWeight: FontWeight.w500,
                            color: style.secondary,
                          )
                        : const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
                if (caption != null) ...[
                  const SizedBox(width: 8),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 96),
                    child: Text(
                      caption,
                      textAlign: TextAlign.end,
                      style: TextStyle(
                        color: summaryColor ?? style.secondary,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ],
                const SizedBox(width: 8),
                Icon(
                  expanded ? Icons.expand_less : Icons.expand_more,
                  size: compact ? 18 : 20,
                  color: style.secondary,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _TopicDivider extends StatelessWidget {
  const _TopicDivider();

  @override
  Widget build(BuildContext context) {
    final style = LaporanStyle.of(context);
    return Divider(
      height: 1,
      thickness: 1,
      color: style.isDark ? style.divider : style.outline,
    );
  }
}

class _MetricValue extends StatelessWidget {
  const _MetricValue(
    this.value, {
    this.color,
    this.size = 20,
    this.alignment = Alignment.centerLeft,
  });

  final String value;
  final Color? color;
  final double size;
  final Alignment alignment;

  @override
  Widget build(BuildContext context) {
    return FittedBox(
      alignment: alignment,
      fit: BoxFit.scaleDown,
      child: Text(
        value,
        maxLines: 1,
        style: TextStyle(
          fontSize: size,
          color: color ?? LaporanStyle.of(context).ink,
          fontWeight: FontWeight.w600,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.label);

  final String label;

  @override
  Widget build(BuildContext context) =>
      Text(label, style: const TextStyle(fontWeight: FontWeight.w600));
}

class _PaymentMethodRow extends StatelessWidget {
  const _PaymentMethodRow({
    required this.method,
    required this.amount,
    required this.percentage,
    required this.share,
    required this.leading,
  });

  final String method;
  final String amount;
  final String percentage;
  final double share;
  final bool leading;

  @override
  Widget build(BuildContext context) {
    final style = LaporanStyle.of(context);
    final icon = switch (method) {
      'QRIS' => Icons.qr_code_2,
      'Tunai' => Icons.payments_outlined,
      'Transfer' => Icons.account_balance_outlined,
      _ => Icons.account_balance_wallet_outlined,
    };
    const figures = [FontFeature.tabularFigures()];

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        children: [
          Row(
            children: [
              Icon(
                icon,
                size: 18,
                color: leading ? style.accent : style.secondary,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(method, style: TextStyle(color: style.ink)),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  amount,
                  textAlign: TextAlign.end,
                  style: TextStyle(
                    color: style.secondary,
                    fontFeatures: figures,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                percentage,
                style: TextStyle(
                  color: style.ink,
                  fontWeight: FontWeight.w600,
                  fontFeatures: figures,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          ExcludeSemantics(
            child: LinearProgressIndicator(
              value: share,
              minHeight: 6,
              borderRadius: BorderRadius.circular(3),
              color: leading ? style.accent : style.outline,
              backgroundColor: style.surfaceRaised,
            ),
          ),
        ],
      ),
    );
  }
}

class _ProfitDetailRow extends StatelessWidget {
  const _ProfitDetailRow({
    required this.label,
    required this.value,
    required this.labelStyle,
    required this.valueStyle,
  });

  final String label;
  final String value;
  final TextStyle labelStyle;
  final TextStyle valueStyle;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(child: Text(label, style: labelStyle)),
        const SizedBox(width: 8),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 160),
          child: FittedBox(
            alignment: Alignment.centerRight,
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              maxLines: 1,
              textAlign: TextAlign.end,
              style: valueStyle,
            ),
          ),
        ),
      ],
    );
  }
}

class _RankedItemRow extends StatelessWidget {
  const _RankedItemRow({
    required this.rank,
    required this.name,
    required this.value,
    required this.valueColor,
  });

  final int rank;
  final String name;
  final String value;
  final Color valueColor;

  @override
  Widget build(BuildContext context) {
    final style = LaporanStyle.of(context);
    final isFirst = rank == 1;
    return Column(
      children: [
        if (!isFirst) const _TopicDivider(),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              DecoratedBox(
                decoration: BoxDecoration(
                  color: isFirst ? style.selection : style.surfaceRaised,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    minWidth: 20,
                    minHeight: 20,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Center(
                      widthFactor: 1,
                      heightFactor: 1,
                      child: Text(
                        '$rank',
                        style: TextStyle(
                          color: isFirst ? style.onSelection : style.secondary,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(flex: 5, child: Text(name)),
              const SizedBox(width: 8),
              Expanded(
                flex: 3,
                child: Text(
                  value,
                  textAlign: TextAlign.end,
                  style: TextStyle(
                    color: valueColor,
                    fontWeight: FontWeight.w600,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _MissingCatalogCostNotice extends StatelessWidget {
  const _MissingCatalogCostNotice();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors =
        theme.extension<AppSemanticColors>() ??
        (theme.brightness == Brightness.dark
            ? AppSemanticColors.dark
            : AppSemanticColors.light);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.warning.background,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Text(
          'Sebagian item katalog belum memiliki harga modal atau biaya dasar.',
          style: TextStyle(color: colors.warning.foreground),
        ),
      ),
    );
  }
}

class _ValueRow extends StatelessWidget {
  const _ValueRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: Text(label)),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: const TextStyle(
                fontWeight: FontWeight.w600,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
