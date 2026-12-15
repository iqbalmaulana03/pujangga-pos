import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../../app/router/app_router.dart';
import '../../../../core/services/app_startup_service.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../core/utils/quantity_formatter.dart';
import '../../../laporan/domain/entities/dashboard_summary.dart';
import '../../../laporan/presentation/controllers/laporan_controller.dart';
import '../../../riwayat/presentation/controllers/riwayat_controller.dart';
import '../../../stok/presentation/controllers/stok_controller.dart';
import '../beranda_style.dart';

class BerandaPage extends ConsumerWidget {
  const BerandaPage({super.key});

  Future<void> _refresh(WidgetRef ref) async {
    ref.invalidate(businessProfileProvider);
    ref.invalidate(dashboardSummaryProvider);
    ref.invalidate(riwayatControllerProvider);
    ref.invalidate(stokControllerProvider);

    await Future.wait<void>([
      _waitForRefresh(ref.read(businessProfileProvider.future)),
      _waitForRefresh(ref.read(dashboardSummaryProvider.future)),
      _waitForRefresh(ref.read(riwayatControllerProvider.future)),
      _waitForRefresh(ref.read(stokControllerProvider.future)),
    ]);
  }

  Future<void> _waitForRefresh(Future<Object?> future) => future.then<void>(
    (_) {},
    onError: (Object _, StackTrace _) {
      // Each provider exposes its failure through AsyncValue.
    },
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dashboard = ref.watch(dashboardSummaryProvider);
    final history = ref.watch(riwayatControllerProvider);
    final stock = ref.watch(stokControllerProvider);

    return Theme(
      data: BerandaStyle.theme(Theme.of(context)),
      child: RefreshIndicator(
        onRefresh: () => _refresh(ref),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 18),
          children: [
            _Panel(
              child: dashboard.when(
                data: (summary) => _Summary(summary: summary),
                loading: _Loading.new,
                error: (_, _) => _LoadError(
                  message: 'Gagal memuat ringkasan',
                  onRetry: () => ref.invalidate(dashboardSummaryProvider),
                ),
              ),
            ),
            const SizedBox(height: 14),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
                textStyle: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  fontFamily: 'Geist',
                ),
              ),
              onPressed: () => context.go(AppRoutes.transaction),
              icon: const Icon(Icons.point_of_sale_outlined),
              label: const Text('Buat Transaksi'),
            ),
            const SizedBox(height: 8),
            const _QuickActions(),
            const SizedBox(height: 14),
            _Panel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      const Expanded(
                        child: _SectionTitle(
                          Icons.receipt_long_outlined,
                          'Transaksi Terakhir',
                        ),
                      ),
                      TextButton(
                        onPressed: () => context.push(AppRoutes.history),
                        child: const Text('Lihat Semua'),
                      ),
                    ],
                  ),
                  history.when(
                    loading: _Loading.new,
                    error: (_, _) => _LoadError(
                      message: 'Gagal memuat transaksi',
                      onRetry: () => ref.invalidate(riwayatControllerProvider),
                    ),
                    data: (state) {
                      final transactions = state.allTransactions.take(3);
                      if (transactions.isEmpty) {
                        return const _Message('Belum ada transaksi');
                      }
                      return Column(
                        children: [
                          for (final transaction in transactions)
                            _ListRow(
                              title: transaction.invoiceNumber,
                              subtitle: DateFormat('HH.mm')
                                  .format(transaction.createdAt.toLocal()),
                              value: CurrencyFormatter.format(
                                transaction.totalAmount,
                              ),
                              onTap: () => context.push(
                                '${AppRoutes.history}/${Uri.encodeComponent(transaction.invoiceNumber)}',
                              ),
                            ),
                        ],
                      );
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            _Panel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const _SectionTitle(
                    Icons.warning_amber_rounded,
                    'Stok Menipis',
                    warning: true,
                  ),
                  const SizedBox(height: 10),
                  stock.when(
                    loading: _Loading.new,
                    error: (_, _) => _LoadError(
                      message: 'Gagal memuat stok',
                      onRetry: () => ref.invalidate(stokControllerProvider),
                    ),
                    data: (state) {
                      final items = state.lowStockItems.take(3);
                      if (items.isEmpty) {
                        return const _Message('Tidak ada stok menipis');
                      }
                      return Column(
                        children: [
                          for (final item in items)
                            _ListRow(
                              title: item.name,
                              value:
                                  'Tersisa ${QuantityFormatter.format(item.currentStock)} ${item.unitLabel ?? 'pcs'}',
                              warning: true,
                              onTap: () => context.push(
                                '${AppRoutes.stock}/${Uri.encodeComponent(item.id)}',
                              ),
                            ),
                        ],
                      );
                    },
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Summary extends StatelessWidget {
  const _Summary({required this.summary});

  final DashboardSummary summary;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final complete = summary.marginTodayIsComplete;
    final commission = summary.commissionExpensesToday;
    void openExpenses() => context.push('${AppRoutes.expenses}?period=today');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Omzet hari ini',
          style: TextStyle(
            color: colors.onSurfaceVariant,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          CurrencyFormatter.format(summary.revenueToday),
          style: TextStyle(
            color: colors.primary,
            fontSize: 30,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 10),
        const Divider(height: 1),
        const SizedBox(height: 10),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: _Metric(
                'Transaksi hari ini',
                '${summary.transactionCountToday}',
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _Metric(
                'Margin kotor',
                complete
                    ? CurrencyFormatter.format(summary.marginToday)
                    : 'Belum lengkap',
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        if (commission > 0)
          _ListRow(
            title: 'Komisi karyawan',
            value: CurrencyFormatter.format(commission),
            onTap: openExpenses,
          ),
        _ListRow(
          title: commission > 0 ? 'Pengeluaran lainnya' : 'Pengeluaran',
          value: CurrencyFormatter.format(
            summary.totalExpensesToday - commission,
          ),
          onTap: openExpenses,
        ),
        DecoratedBox(
          decoration: BoxDecoration(
            color: colors.secondaryContainer,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 10),
            child: _ValueRow(
              label: Text(
                'Laba bersih',
                style: TextStyle(
                  color: colors.onSecondaryContainer,
                  fontWeight: FontWeight.w700,
                ),
              ),
              value: complete
                  ? CurrencyFormatter.format(summary.netProfitToday)
                  : 'Belum lengkap',
              valueColor: colors.onSecondaryContainer,
            ),
          ),
        ),
      ],
    );
  }
}

class _QuickActions extends StatelessWidget {
  const _QuickActions();

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    const actions = [
      (
        label: 'Tambah Item',
        icon: Icons.add_box_outlined,
        route: AppRoutes.catalogCreate,
      ),
      (
        label: 'Laporan',
        icon: Icons.bar_chart_outlined,
        route: AppRoutes.reports,
      ),
      (
        label: 'Pengeluaran',
        icon: Icons.credit_card_outlined,
        route: AppRoutes.expenses,
      ),
    ];
    return Row(
      children: [
        for (final (index, action) in actions.indexed) ...[
          if (index > 0) const SizedBox(width: 8),
          Expanded(
            child: OutlinedButton(
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(54),
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 7),
                backgroundColor: colors.surface,
                side: BorderSide(color: colors.outline),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
                textStyle: const TextStyle(
                  fontFamily: 'Geist',
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
              onPressed: action.route == AppRoutes.reports
                  ? () => context.go(action.route)
                  : () => context.push(action.route),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(action.icon, size: 18),
                  const SizedBox(height: 4),
                  Text(action.label, textAlign: TextAlign.center),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _Panel extends StatelessWidget {
  const _Panel({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Material(
      color: colors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: colors.outlineVariant),
      ),
      child: Padding(padding: const EdgeInsets.all(14), child: child),
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: colors.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: colors.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(label, style: TextStyle(color: colors.onSurfaceVariant)),
          const SizedBox(height: 3),
          Text(
            value,
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }
}

class _ListRow extends StatelessWidget {
  const _ListRow({
    required this.title,
    required this.value,
    required this.onTap,
    this.subtitle,
    this.warning = false,
  });

  final String title;
  final String value;
  final VoidCallback onTap;
  final String? subtitle;
  final bool warning;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final status = warning ? BerandaStyle.warning(theme) : null;
    final detail = subtitle;
    return Column(
      children: [
        const Divider(height: 1),
        InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: _ValueRow(
              label: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: detail == null
                        ? null
                        : const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  if (detail != null)
                    Text(
                      detail,
                      style: TextStyle(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                ],
              ),
              value: value,
              valueColor: status?.foreground,
              valueBackground: status?.background,
            ),
          ),
        ),
      ],
    );
  }
}

class _ValueRow extends StatelessWidget {
  const _ValueRow({
    required this.label,
    required this.value,
    this.valueColor,
    this.valueBackground,
  });

  final Widget label;
  final String value;
  final Color? valueColor;
  final Color? valueBackground;

  @override
  Widget build(BuildContext context) {
    final text = Text(
      value,
      textAlign: TextAlign.end,
      style: TextStyle(
        color: valueColor ?? Theme.of(context).colorScheme.onSurface,
        fontWeight: FontWeight.w700,
      ),
    );
    return Row(
      children: [
        Expanded(child: label),
        const SizedBox(width: 8),
        Expanded(
          child: Align(
            alignment: AlignmentDirectional.centerEnd,
            child: valueBackground == null
                ? text
                : DecoratedBox(
                    decoration: BoxDecoration(
                      color: valueBackground,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 3,
                      ),
                      child: text,
                    ),
                  ),
          ),
        ),
      ],
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.icon, this.title, {this.warning = false});

  final IconData icon;
  final String title;
  final bool warning;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = warning
        ? BerandaStyle.warning(theme).foreground
        : theme.colorScheme.onSurface;
    return Row(
      children: [
        Icon(icon, size: 20, color: color),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            title,
            style: TextStyle(
              color: color,
              fontSize: 16,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }
}

class _Message extends StatelessWidget {
  const _Message(this.message);

  final String message;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 12),
    child: Text(
      message,
      style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant),
    ),
  );
}

class _Loading extends StatelessWidget {
  const _Loading();

  @override
  Widget build(BuildContext context) => const Padding(
    padding: EdgeInsets.all(12),
    child: Center(child: CircularProgressIndicator()),
  );
}

class _LoadError extends StatelessWidget {
  const _LoadError({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          message,
          style: TextStyle(
            color: colors.brightness == Brightness.dark ? colors.error : null,
            fontWeight: FontWeight.w700,
          ),
        ),
        TextButton(onPressed: onRetry, child: const Text('Muat Ulang')),
      ],
    );
  }
}
