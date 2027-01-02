import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../../app/router/app_router.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../shared/widgets/pujangga_date_range_picker.dart';
import '../../data/repositories/expense_repository.dart';
import '../widgets/expense_action_bar.dart';
import '../widgets/expense_theme.dart';

class PengeluaranPage extends ConsumerStatefulWidget {
  const PengeluaranPage({this.today = false, this.start, this.end, super.key});

  final bool today;
  final DateTime? start;
  final DateTime? end;

  @override
  ConsumerState<PengeluaranPage> createState() => _PengeluaranPageState();
}

class _PengeluaranPageState extends ConsumerState<PengeluaranPage> {
  late DateTime _start;
  late DateTime _end;
  late int _period;

  @override
  void initState() {
    super.initState();
    _setPreset(widget.today ? 0 : 1);
    final start = widget.start;
    final end = widget.end;
    if (start != null && end != null && end.isAfter(start)) {
      _start = start;
      _end = end;
      _period = 2;
    }
  }

  void _setPreset(int period) {
    final now = DateTime.now();
    _period = period;
    _start = period == 0
        ? DateTime(now.year, now.month, now.day)
        : DateTime(now.year, now.month);
    _end = period == 0
        ? DateTime(now.year, now.month, now.day + 1)
        : DateTime(now.year, now.month + 1);
  }

  Future<void> _selectPeriod(int period) async {
    if (period != 2) {
      setState(() => _setPreset(period));
      return;
    }
    final picked = await showPujanggaDateRangePicker(
      context: context,
      firstDate: DateTime(2000),
      lastDate: DateUtils.dateOnly(DateTime.now()),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _period = period;
      _start = picked.start;
      _end = DateUtils.addDaysToDate(picked.end, 1);
    });
  }

  @override
  Widget build(BuildContext context) => ExpenseTheme(builder: _buildPage);

  Widget _buildPage(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final provider = expenseEntriesProvider((_start, _end));
    final entries = ref.watch(provider);
    final format = DateFormat('d MMM yyyy', 'id_ID');
    final lastDay = DateUtils.addDaysToDate(_end, -1);
    final firstDate = format.format(_start);
    final lastDate = format.format(lastDay);
    final dateLabel = DateUtils.isSameDay(_start, lastDay)
        ? firstDate
        : DateUtils.isSameMonth(_start, lastDay)
        ? '${_start.day}–$lastDate'
        : '$firstDate – $lastDate';

    return Scaffold(
      appBar: AppBar(
        title: const Text('Pengeluaran'),
        backgroundColor: dark ? colors.surface : theme.scaffoldBackgroundColor,
        foregroundColor: colors.onSurface,
      ),
      bottomNavigationBar: ExpenseActionBar(
        onPressed: () => context.push(AppRoutes.addExpense),
        label: 'Tambah Pengeluaran',
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(16, dark ? 8 : 4, 16, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 8,
              children: [
                LayoutBuilder(
                  builder: (context, constraints) {
                    final scaledText = MediaQuery.textScalerOf(context)
                        .scale(14);
                    final chipWidth = (constraints.maxWidth - 16) / 3;
                    return Wrap(
                      spacing: 8,
                      children: [
                        for (final (index, label) in [
                          (0, 'Hari ini'),
                          (1, 'Bulan ini'),
                          (2, 'Pilih tanggal'),
                        ])
                          SizedBox(
                            width: scaledText <= 16 && chipWidth >= 100
                                ? chipWidth
                                : null,
                            child: ChoiceChip(
                              label: SizedBox(
                                width: scaledText <= 16 && chipWidth >= 100
                                    ? double.infinity
                                    : null,
                                child: Text(label, textAlign: TextAlign.center),
                              ),
                              selected: _period == index,
                              onSelected: (_) => _selectPeriod(index),
                              showCheckmark: false,
                              padding: const EdgeInsets.symmetric(
                                vertical: 8,
                                horizontal: 4,
                              ),
                              backgroundColor: colors.surface,
                              selectedColor: dark
                                  ? colors.primaryContainer
                                  : colors.primary,
                              labelStyle: theme.textTheme.labelMedium?.copyWith(
                                color: _period == index
                                    ? (dark
                                          ? colors.onPrimaryContainer
                                          : colors.onPrimary)
                                    : colors.onSurfaceVariant,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                              side: _period == index
                                  ? BorderSide.none
                                  : BorderSide(color: colors.outline),
                            ),
                          ),
                      ],
                    );
                  },
                ),
                Text(
                  dateLabel,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: entries.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (_, _) => Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Data pengeluaran gagal dimuat.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: colors.onSurface),
                    ),
                    TextButton(
                      onPressed: () => ref.invalidate(provider),
                      child: const Text('Coba lagi'),
                    ),
                  ],
                ),
              ),
              data: (rows) {
                final total = rows.fold<num>(
                  0,
                  (sum, row) => sum + (row['amount'] as num),
                );
                return RefreshIndicator(
                  onRefresh: () async {
                    ref.invalidate(provider);
                    await ref.read(provider.future);
                  },
                  child: ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                    physics: const AlwaysScrollableScrollPhysics(),
                    itemCount: rows.length + 2,
                    itemBuilder: (context, index) {
                      if (index == 0) {
                        return Card.outlined(
                          color: colors.surface,
                          margin: const EdgeInsets.only(bottom: 20),
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              spacing: 4,
                              children: [
                                Text(
                                  'Total Pengeluaran',
                                  style: theme.textTheme.labelMedium?.copyWith(
                                    color: colors.onSurfaceVariant,
                                  ),
                                ),
                                Text(
                                  CurrencyFormatter.format(total),
                                  style: theme.textTheme.headlineMedium
                                      ?.copyWith(
                                        color: colors.onSurface,
                                        fontWeight: FontWeight.w700,
                                        fontFeatures: const [
                                          FontFeature.tabularFigures(),
                                        ],
                                      ),
                                ),
                                Text(
                                  '${rows.length} pengeluaran tercatat',
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: colors.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      }
                      if (index == 1) {
                        return rows.isEmpty
                            ? Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 44,
                                ),
                                child: Column(
                                  spacing: 12,
                                  children: [
                                    Icon(
                                      Icons.receipt_long_outlined,
                                      size: 40,
                                      color: colors.onSurfaceVariant,
                                    ),
                                    Text(
                                      'Belum ada pengeluaran pada periode ini.',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        color: colors.onSurfaceVariant,
                                      ),
                                    ),
                                  ],
                                ),
                              )
                            : Padding(
                                padding: const EdgeInsets.only(bottom: 12),
                                child: Text(
                                  'Riwayat Pengeluaran',
                                  style: theme.textTheme.titleMedium,
                                ),
                              );
                      }
                      return _ExpenseRow(
                        row: rows[index - 2],
                        dateFormat: format,
                      );
                    },
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _ExpenseRow extends StatelessWidget {
  const _ExpenseRow({required this.row, required this.dateFormat});

  final Map<String, Object?> row;
  final DateFormat dateFormat;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final secondary = theme.textTheme.bodySmall?.copyWith(
      color: colors.onSurfaceVariant,
    );
    final salary = row['source_type'] == 'monthly_salary';
    final snapshot = expenseSalarySnapshot(row);
    final details =
        salary && snapshot.employee != null && snapshot.month != null
        ? '${snapshot.employee} · ${DateFormat('MMMM yyyy', 'id_ID').format(snapshot.month!)}'
        : row['notes'] as String?;
    final id = row['id'] as int?;
    return Card.outlined(
      color: colors.surface,
      clipBehavior: Clip.antiAlias,
      margin: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        onTap: id == null
            ? null
            : () => context.push('${AppRoutes.expenses}/$id'),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: LayoutBuilder(
            builder: (context, constraints) => Row(
              spacing: 6,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 2,
                    children: [
                      Text(
                        row['category'] as String,
                        style: theme.textTheme.labelLarge,
                      ),
                      if (salary)
                        DecoratedBox(
                          decoration: BoxDecoration(
                            color: colors.secondaryContainer,
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            child: Text(
                              'Gaji tercatat',
                              style: TextStyle(
                                color: colors.onSecondaryContainer,
                                fontSize: 11,
                              ),
                            ),
                          ),
                        ),
                      if (details != null && details.isNotEmpty)
                        Text(
                          details,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      Text(
                        dateFormat.format(
                          DateTime.parse(row['expense_date'] as String),
                        ),
                        style: secondary,
                      ),
                    ],
                  ),
                ),
                ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: constraints.maxWidth * .44,
                  ),
                  child: Text(
                    CurrencyFormatter.format(row['amount'] as num),
                    textAlign: TextAlign.end,
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: colors.onSurface,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
                Icon(
                  Icons.chevron_right,
                  size: 20,
                  color: colors.onSurfaceVariant,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
