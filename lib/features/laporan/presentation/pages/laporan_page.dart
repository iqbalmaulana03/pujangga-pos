import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../../app/router/app_router.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../core/utils/quantity_formatter.dart';
import '../../../pengeluaran/data/repositories/expense_repository.dart';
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
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: today,
      initialDateRange: DateTimeRange(
        start:
            current?.start ?? DateTime(today.year, today.month, today.day - 7),
        end: current == null ? today : _lastDay(current.endExclusive),
      ),
      builder: (context, child) => Theme(
        data: Theme.of(context).copyWith(
          colorScheme: const ColorScheme.light(primary: LaporanStyle.accent),
        ),
        child: child!,
      ),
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

    return Theme(
      data: theme.copyWith(
        textTheme: theme.textTheme.apply(
          fontFamily: 'Geist',
          bodyColor: LaporanStyle.ink,
          displayColor: LaporanStyle.ink,
        ),
        colorScheme: theme.brightness == Brightness.dark
            ? theme.colorScheme
            : theme.colorScheme.copyWith(primary: LaporanStyle.accent),
      ),
      child: ColoredBox(
        color: LaporanStyle.background,
        child: SafeArea(
          top: false,
          bottom: false,
          child: RefreshIndicator(
            color: LaporanStyle.accent,
            onRefresh: () => _refresh(period),
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              children: [
                _periodPicker(period, range),
                const SizedBox(height: 12),
                ...report.when(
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
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _periodPicker(ReportPeriod period, ReportRange range) {
    return _ReportSurface(
      child: PopupMenuButton<ReportPeriod>(
        tooltip: 'Pilih periode laporan',
        initialValue: period,
        onSelected: _selectPeriod,
        itemBuilder: (context) => [
          for (final option in ReportPeriod.values)
            PopupMenuItem(value: option, child: Text(option.label)),
        ],
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            children: [
              const Icon(
                Icons.calendar_today_outlined,
                color: LaporanStyle.accent,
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
                        style: const TextStyle(color: LaporanStyle.secondary),
                      ),
                    ],
                  ),
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
              const Icon(Icons.expand_more, color: LaporanStyle.secondary),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _reportContent(SalesReportSnapshot snapshot) {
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
                  ? LaporanStyle.negative
                  : LaporanStyle.accent,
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
                  const SizedBox(height: 12),
                  const _SectionTitle('Metode Pembayaran'),
                  for (final payment in paymentOrder) ...[
                    _ValueRow(
                      label: payment.key,
                      value:
                          '${CurrencyFormatter.format(snapshot.revenue * payment.value)}  ·  ${_percent(payment.value)}',
                    ),
                    LinearProgressIndicator(
                      value: payment.value,
                      minHeight: 6,
                      borderRadius: BorderRadius.circular(3),
                      color: LaporanStyle.accent,
                      backgroundColor: LaporanStyle.selection,
                    ),
                    const SizedBox(height: 8),
                  ],
                  if (paymentOrder.isEmpty)
                    const Text('Belum ada pembayaran pada periode ini.'),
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
              negativeSummary: roi != null && roi < 0,
              body: () => const CapitalGrowthSection(),
            ),
            if (staff.isNotEmpty) ...[
              const _TopicDivider(),
              _topic(
                _ReportTopic.employees,
                'Kinerja Karyawan',
                summary: '${staff.length} staf',
                body: () => Column(
                  children: [
                    for (final employee in staff)
                      _ValueRow(
                        label: employee.employeeName,
                        value:
                            '${employee.transactionCount} transaksi · '
                            '${CurrencyFormatter.format(employee.revenue)}\n'
                            '${CurrencyFormatter.format(employee.expense)} biaya',
                      ),
                  ],
                ),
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

  Widget _transactionCard(SalesReportSnapshot snapshot) {
    return _ReportSurface(
      color: LaporanStyle.transaction,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Transaksi',
                  style: TextStyle(color: LaporanStyle.onTransaction),
                ),
                Icon(
                  Icons.receipt_long_outlined,
                  color: LaporanStyle.selection,
                  size: 18,
                ),
              ],
            ),
            const Divider(height: 20, color: Colors.white24),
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
                        color: Colors.white,
                      ),
                      const Text(
                        'Transaksi selesai',
                        style: TextStyle(
                          color: LaporanStyle.onTransaction,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Container(
                    decoration: const BoxDecoration(
                      border: Border(left: BorderSide(color: Colors.white24)),
                    ),
                    padding: const EdgeInsets.only(left: 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        const Text(
                          'Rata-rata Transaksi',
                          textAlign: TextAlign.end,
                          style: TextStyle(
                            color: LaporanStyle.onTransaction,
                            fontSize: 12,
                          ),
                        ),
                        _MetricValue(
                          CurrencyFormatter.format(
                            snapshot.averageTransactionValue,
                          ),
                          alignment: Alignment.centerRight,
                          size: 17,
                          color: Colors.white,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            const Divider(height: 20, color: Colors.white24),
            TextButton(
              style: TextButton.styleFrom(
                foregroundColor: Colors.white,
                backgroundColor: Colors.white.withValues(alpha: .10),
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
              child: const Row(
                children: [
                  Expanded(child: Text('Lihat Riwayat Transaksi')),
                  Icon(Icons.chevron_right, size: 20),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _metricCard(
    String label,
    String value, {
    Color color = LaporanStyle.ink,
  }) {
    return _ReportSurface(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: const TextStyle(
                color: LaporanStyle.secondary,
                fontSize: 12,
              ),
            ),
            const SizedBox(height: 4),
            _MetricValue(value, color: color),
          ],
        ),
      ),
    );
  }

  Widget _profitDetails(SalesReportSnapshot snapshot) {
    final expensesUri = Uri(
      path: AppRoutes.expenses,
      queryParameters: {
        'start': snapshot.start.toIso8601String(),
        'end': snapshot.endExclusive.toIso8601String(),
      },
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 0, 14, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _ValueRow(
            label: 'Margin kotor',
            value: snapshot.marginIsComplete
                ? CurrencyFormatter.format(snapshot.margin)
                : 'Belum lengkap',
          ),
          _ValueRow(
            label: 'Pengeluaran (termasuk komisi)',
            value: CurrencyFormatter.format(snapshot.totalExpenses),
            color: LaporanStyle.negative,
          ),
          if (!snapshot.marginIsComplete)
            const Text(
              'Margin belum lengkap. Lengkapi harga modal atau biaya dasar.',
            ),
          TextButton(
            onPressed: () => context.push(expensesUri.toString()),
            child: const Text('Lihat Rincian Pengeluaran'),
          ),
        ],
      ),
    );
  }

  Widget _topic(
    _ReportTopic topic,
    String title, {
    required String? summary,
    required Widget Function() body,
    bool negativeSummary = false,
  }) {
    final expanded = _openTopic == topic;
    final isCapital = topic == _ReportTopic.capital;
    final theme = Theme.of(context);
    final darkCapital = isCapital && theme.brightness == Brightness.dark;
    final colors = theme.colorScheme;
    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Disclosure(
          title: title,
          summary: summary,
          expanded: expanded,
          onTap: () => setState(() => _openTopic = expanded ? null : topic),
          titleColor: darkCapital ? colors.onSurface : null,
          iconColor: darkCapital ? colors.onSurfaceVariant : null,
          summaryColor: isCapital
              ? (negativeSummary
                    ? (darkCapital ? colors.error : LaporanStyle.negative)
                    : (darkCapital ? colors.primary : LaporanStyle.accent))
              : null,
        ),
        if (isCapital && expanded)
          Divider(
            height: 1,
            color: darkCapital ? colors.outlineVariant : LaporanStyle.outline,
          ),
        if (expanded)
          Padding(
            padding: EdgeInsets.fromLTRB(12, isCapital ? 8 : 0, 12, 12),
            child: body(),
          ),
      ],
    );
    return isCapital
        ? Material(
            color: darkCapital ? colors.surface : Colors.transparent,
            child: content,
          )
        : content;
  }

  Widget _itemDetails(
    SalesReportSnapshot snapshot,
    List<ItemSalesSummary> items,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _SectionTitle('Item Terlaris'),
        for (final (index, item) in items.indexed)
          _ValueRow(
            label: '${index + 1}. ${item.itemName}',
            value: '${QuantityFormatter.format(item.quantitySold)} terjual',
          ),
        if (items.isEmpty)
          const Text('Belum ada item terjual pada periode ini.'),
        const SizedBox(height: 12),
        const _SectionTitle('Item Margin Tertinggi'),
        for (final (index, item) in snapshot.topMarginItems.indexed)
          _ValueRow(
            label: '${index + 1}. ${item.name}',
            value: '${item.marginPercent.toStringAsFixed(1)}%',
          ),
        if (snapshot.topMarginItems.isEmpty)
          const Text('Belum ada item dengan data margin.'),
        if (!snapshot.catalogMarginIsComplete)
          const Text(
            'Sebagian item katalog belum memiliki harga modal atau biaya dasar.',
          ),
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
    return Material(
      color: color ?? Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: color == null
            ? const BorderSide(color: LaporanStyle.outline)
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
    this.titleColor,
    this.summaryColor,
    this.iconColor,
  });

  final String title;
  final String? summary;
  final bool expanded;
  final VoidCallback onTap;
  final Color? titleColor;
  final Color? summaryColor;
  final Color? iconColor;

  @override
  Widget build(BuildContext context) {
    final caption = summary;
    return Semantics(
      button: true,
      expanded: expanded,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 46),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    title,
                    style: TextStyle(
                      color: titleColor,
                      fontWeight: FontWeight.w600,
                    ),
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
                        color: summaryColor ?? LaporanStyle.secondary,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ],
                const SizedBox(width: 8),
                Icon(
                  expanded ? Icons.expand_less : Icons.expand_more,
                  size: 20,
                  color: iconColor ?? LaporanStyle.secondary,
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
  Widget build(BuildContext context) =>
      const Divider(height: 1, thickness: 1, color: LaporanStyle.outline);
}

class _MetricValue extends StatelessWidget {
  const _MetricValue(
    this.value, {
    this.color = LaporanStyle.ink,
    this.size = 20,
    this.alignment = Alignment.centerLeft,
  });

  final String value;
  final Color color;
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
          color: color,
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

class _ValueRow extends StatelessWidget {
  const _ValueRow({required this.label, required this.value, this.color});

  final String label;
  final String value;
  final Color? color;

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
              style: TextStyle(
                color: color,
                fontWeight: FontWeight.w600,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
