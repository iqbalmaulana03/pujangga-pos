import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../../app/router/app_router.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../shared/widgets/pujangga_date_range_picker.dart';
import '../../data/repositories/expense_repository.dart';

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
    final now = DateTime.now();
    _period = widget.today ? 0 : 1;
    _start = widget.today
        ? DateTime(now.year, now.month, now.day)
        : DateTime(now.year, now.month);
    _end = widget.today
        ? DateTime(now.year, now.month, now.day + 1)
        : DateTime(now.year, now.month + 1);
    if (widget.start != null &&
        widget.end != null &&
        widget.end!.isAfter(widget.start!)) {
      _start = widget.start!;
      _end = widget.end!;
      _period = 2;
    }
  }

  Future<void> _selectPeriod(int period) async {
    final now = DateTime.now();
    if (period == 2) {
      final picked = await showPujanggaDateRangePicker(
        context: context,
        firstDate: DateTime(2000),
        lastDate: DateTime(now.year, now.month, now.day),
      );
      if (picked == null || !mounted) return;
      setState(() {
        _period = period;
        _start = picked.start;
        _end = DateTime(picked.end.year, picked.end.month, picked.end.day + 1);
      });
      return;
    }
    setState(() {
      _period = period;
      _start = period == 0
          ? DateTime(now.year, now.month, now.day)
          : DateTime(now.year, now.month);
      _end = period == 0
          ? DateTime(now.year, now.month, now.day + 1)
          : DateTime(now.year, now.month + 1);
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final background = dark
        ? theme.scaffoldBackgroundColor
        : const Color(0xFFF8FAF8);
    final surface = dark ? colors.surface : Colors.white;
    final border = dark ? colors.outlineVariant : const Color(0xFFECEEED);
    final secondaryText = dark
        ? colors.onSurfaceVariant
        : const Color(0xFF3F4947);
    final expenseAmount = dark ? colors.error : const Color(0xFFBA1A1A);
    final action = dark ? colors.primary : const Color(0xFF0D5C56);
    final entriesProvider = expenseEntriesProvider((_start, _end));
    final entries = ref.watch(entriesProvider);
    final format = DateFormat('d MMM yyyy', 'id_ID');
    final firstDate = format.format(_start);
    final lastDate = format.format(_end.subtract(const Duration(days: 1)));
    const selectedBackground = Color(0xFF263C63);
    const selectedText = Color(0xFFBED1FF);
    const emptyMessage = 'Belum ada pengeluaran pada periode ini.';
    final amountFeatures = dark ? const [FontFeature.tabularFigures()] : null;
    final chips = [
      for (final (index, label) in [
        (0, 'Hari ini'),
        (1, 'Bulan ini'),
        (2, 'Pilih tanggal'),
      ])
        ChoiceChip(
          label: Text(label),
          selected: _period == index,
          onSelected: (_) => _selectPeriod(index),
          backgroundColor: dark ? colors.surfaceContainerHighest : null,
          selectedColor: dark ? selectedBackground : null,
          side: dark
              ? BorderSide(
                  color: _period == index ? selectedBackground : border,
                )
              : null,
          labelStyle: dark
              ? TextStyle(
                  color: _period == index ? selectedText : secondaryText,
                )
              : null,
          showCheckmark: dark ? false : null,
        ),
    ];
    return Scaffold(
      backgroundColor: background,
      appBar: AppBar(
        title: const Text('Pengeluaran'),
        backgroundColor: background,
        foregroundColor: dark ? colors.onSurface : action,
        surfaceTintColor: dark ? Colors.transparent : null,
        bottom: dark
            ? PreferredSize(
                preferredSize: const Size.fromHeight(1),
                child: Divider(height: 1, thickness: 1, color: border),
              )
            : null,
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push(AppRoutes.addExpense),
        backgroundColor: action,
        foregroundColor: dark ? colors.onPrimary : Colors.white,
        shape: dark
            ? RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))
            : null,
        icon: const Icon(Icons.add),
        label: const Text('Tambah Pengeluaran'),
      ),
      body: Column(
        crossAxisAlignment: dark
            ? CrossAxisAlignment.stretch
            : CrossAxisAlignment.center,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (dark)
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(spacing: 8, children: chips),
                  )
                else
                  Wrap(spacing: 8, children: chips),
                const SizedBox(height: 8),
                Text(
                  dark && firstDate == lastDate
                      ? firstDate
                      : '$firstDate – $lastDate',
                  style: TextStyle(fontSize: 12, color: secondaryText),
                ),
              ],
            ),
          ),
          Expanded(
            child: entries.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (_, _) => Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Data pengeluaran gagal dimuat.',
                        style: TextStyle(color: dark ? colors.onSurface : null),
                        textAlign: TextAlign.center,
                      ),
                      TextButton(
                        onPressed: () => ref.invalidate(entriesProvider),
                        child: const Text('Coba lagi'),
                      ),
                    ],
                  ),
                ),
              ),
              data: (rows) {
                final total = rows.fold<double>(
                  0,
                  (sum, row) => sum + (row['amount'] as num).toDouble(),
                );
                return RefreshIndicator(
                  onRefresh: () async {
                    ref.invalidate(entriesProvider);
                    await ref.read(entriesProvider.future);
                  },
                  child: CustomScrollView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    slivers: [
                      SliverPadding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        sliver: SliverToBoxAdapter(
                          child: Container(
                            padding: EdgeInsets.all(dark ? 16 : 20),
                            margin: const EdgeInsets.only(bottom: 24),
                            decoration: BoxDecoration(
                              color: surface,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: border),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Total Pengeluaran',
                                  style: TextStyle(color: secondaryText),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  CurrencyFormatter.format(total),
                                  style: TextStyle(
                                    fontSize: 28,
                                    fontWeight: FontWeight.bold,
                                    fontFeatures: amountFeatures,
                                    color: dark && rows.isEmpty
                                        ? colors.onSurface
                                        : expenseAmount,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  '${rows.length} pengeluaran pada periode ini',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: secondaryText,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      if (dark && rows.isEmpty)
                        SliverPadding(
                          padding: const EdgeInsets.fromLTRB(24, 0, 24, 88),
                          sliver: SliverFillRemaining(
                            hasScrollBody: false,
                            child: Center(
                              child: Text(
                                emptyMessage,
                                textAlign: TextAlign.center,
                                style: TextStyle(color: secondaryText),
                              ),
                            ),
                          ),
                        )
                      else
                        SliverPadding(
                          padding: const EdgeInsets.fromLTRB(16, 0, 16, 100),
                          sliver: SliverList.builder(
                            itemCount: rows.length + 1,
                            itemBuilder: (context, index) {
                              if (index == 0) {
                                return Padding(
                                  padding: const EdgeInsets.only(bottom: 12),
                                  child: Text(
                                    rows.isEmpty
                                        ? emptyMessage
                                        : 'Riwayat Pengeluaran',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w600,
                                      color: dark ? colors.onSurface : null,
                                    ),
                                  ),
                                );
                              }
                              final row = rows[index - 1];
                              final notes = row['notes'] as String?;
                              return Card(
                                color: surface,
                                elevation: 0,
                                margin: const EdgeInsets.only(bottom: 10),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  side: BorderSide(color: border),
                                ),
                                child: Padding(
                                  padding: const EdgeInsets.all(16),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        mainAxisAlignment: dark
                                            ? MainAxisAlignment.spaceBetween
                                            : MainAxisAlignment.start,
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Expanded(
                                            child: Text(
                                              row['category'] as String,
                                              style: TextStyle(
                                                fontWeight: FontWeight.w600,
                                                color: dark
                                                    ? colors.onSurface
                                                    : null,
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: 12),
                                          Flexible(
                                            child: Text(
                                              CurrencyFormatter.format(
                                                (row['amount'] as num)
                                                    .toDouble(),
                                              ),
                                              textAlign: TextAlign.end,
                                              style: TextStyle(
                                                fontWeight: FontWeight.bold,
                                                fontFeatures: amountFeatures,
                                                color: dark
                                                    ? colors.onSurface
                                                    : expenseAmount,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 8),
                                      Text(
                                        format.format(
                                          DateTime.parse(
                                            row['expense_date'] as String,
                                          ),
                                        ),
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: secondaryText,
                                        ),
                                      ),
                                      if (notes != null &&
                                          notes.isNotEmpty) ...[
                                        const SizedBox(height: 4),
                                        Text(
                                          notes,
                                          style: TextStyle(
                                            fontSize: 13,
                                            color: secondaryText,
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                    ],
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
