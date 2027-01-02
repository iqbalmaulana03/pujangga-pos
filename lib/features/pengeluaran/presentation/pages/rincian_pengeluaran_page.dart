import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../core/services/dataset_generation.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../data/repositories/expense_repository.dart';
import '../controllers/tambah_pengeluaran_controller.dart';
import '../widgets/expense_action_bar.dart';
import '../widgets/expense_theme.dart';
import 'tambah_pengeluaran_page.dart';

class RincianPengeluaranPage extends ConsumerStatefulWidget {
  const RincianPengeluaranPage({required this.id, super.key});

  final int? id;

  @override
  ConsumerState<RincianPengeluaranPage> createState() =>
      _RincianPengeluaranPageState();
}

class _RincianPengeluaranPageState
    extends ConsumerState<RincianPengeluaranPage> {
  bool _confirmingDelete = false;
  bool _editing = false;

  Future<void> _edit(Map<String, Object?> expense) async {
    if (_editing || _confirmingDelete) return;
    _editing = true;
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => TambahPengeluaranPage(expense: expense),
      ),
    );
    _editing = false;
  }

  Future<void> _delete(Map<String, Object?> expense) async {
    if (_editing ||
        _confirmingDelete ||
        ref.read(tambahPengeluaranControllerProvider).isLoading) {
      return;
    }
    _confirmingDelete = true;
    final generation = ref.read(datasetGenerationProvider);
    final amount = CurrencyFormatter.format(expense['amount'] as num);
    final category = expense['category'] as String;
    final date = _expenseDate(expense);
    final notes = expense['notes'] as String?;
    final localizations = MaterialLocalizations.of(context);
    final confirmed = await Navigator.of(context).push(
      _DeleteConfirmationRoute(
        barrierLabel: localizations.scrimLabel,
        barrierOnTapHint: localizations.scrimOnTapHint(
          localizations.bottomSheetLabel,
        ),
        builder: (_) => ExpenseTheme(
          builder: (_) => _DeleteConfirmation(
            category: category,
            amount: amount,
            date: date,
            notes: notes,
          ),
        ),
      ),
    );
    _confirmingDelete = false;
    if (!mounted || confirmed != true) return;
    if (ref.read(datasetGenerationProvider) != generation) {
      _showMessage('Data usaha telah berubah. Periksa kembali pengeluaran.');
      return;
    }
    await ref
        .read(tambahPengeluaranControllerProvider.notifier)
        .hapusPengeluaran(widget.id!);
    if (!mounted) return;
    if (ref.read(tambahPengeluaranControllerProvider).hasError) {
      _showMessage('Pengeluaran gagal dihapus. Silakan coba lagi.');
      return;
    }
    _showMessage('Pengeluaran berhasil dihapus');
    Navigator.of(context).pop();
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  String _expenseDate(Map<String, Object?> expense) => DateFormat(
    'd MMM yyyy',
    'id_ID',
  ).format(DateTime.parse(expense['expense_date'] as String));

  @override
  Widget build(BuildContext context) => ExpenseTheme(builder: _buildPage);

  Widget _buildPage(BuildContext context) {
    final provider = widget.id == null
        ? null
        : expenseDetailProvider(widget.id!);
    final record = provider == null
        ? const AsyncData<Map<String, Object?>?>(null)
        : ref.watch(provider);
    final expense = record.asData?.value;
    final manual = expense != null && isManualExpense(expense);
    final busy = ref.watch(tambahPengeluaranControllerProvider).isLoading;
    final canChange = manual && !busy && !record.isLoading;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return PopScope(
      canPop: !busy,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Rincian Pengeluaran'),
          backgroundColor: theme.brightness == Brightness.dark
              ? colors.surface
              : theme.scaffoldBackgroundColor,
          foregroundColor: colors.onSurface,
          actions: [
            if (manual)
              PopupMenuButton<String>(
                tooltip: 'Opsi pengeluaran',
                enabled: canChange,
                onSelected: (action) {
                  if (action == 'edit') {
                    _edit(expense);
                  } else {
                    _delete(expense);
                  }
                },
                itemBuilder: (_) => [
                  const PopupMenuItem(
                    value: 'edit',
                    child: ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Icons.edit_outlined),
                      title: Text('Edit Pengeluaran'),
                    ),
                  ),
                  PopupMenuItem(
                    value: 'delete',
                    child: ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Icons.delete_outline, color: colors.error),
                      title: Text(
                        'Hapus pengeluaran',
                        style: TextStyle(color: colors.error),
                      ),
                    ),
                  ),
                ],
              ),
          ],
        ),
        body: record.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (_, _) => Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('Rincian pengeluaran gagal dimuat.'),
                TextButton(
                  onPressed: () => ref.invalidate(provider!),
                  child: const Text('Coba lagi'),
                ),
              ],
            ),
          ),
          data: (row) => row == null
              ? const Center(child: Text('Pengeluaran tidak tersedia.'))
              : _ExpenseSummary(row: row, date: _expenseDate(row)),
        ),
        bottomNavigationBar: manual
            ? ExpenseActionBar(
                showDivider: false,
                onPressed: canChange ? () => _edit(expense) : null,
                label: 'Edit Pengeluaran',
              )
            : null,
      ),
    );
  }
}

class _ExpenseSummary extends StatelessWidget {
  const _ExpenseSummary({required this.row, required this.date});

  final Map<String, Object?> row;
  final String date;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final manual = isManualExpense(row);
    final dark = theme.brightness == Brightness.dark;
    final badgeText = dark
        ? ExpenseTheme.darkReadOnlyText
        : colors.onSurfaceVariant;
    final salary = row['source_type'] == 'monthly_salary';
    final commission = row['source_type'] == 'commission';
    final snapshot = expenseSalarySnapshot(row);
    final employee = snapshot.employee;
    final month = snapshot.month;
    final note = snapshot.note;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
      children: [
        Card.outlined(
          color: colors.surface,
          margin: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 12,
              children: [
                SizedBox(
                  width: double.infinity,
                  child: Wrap(
                    spacing: 12,
                    runSpacing: 8,
                    alignment: WrapAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Kategori',
                            style: TextStyle(color: colors.onSurfaceVariant),
                          ),
                          Text(
                            row['category'] as String,
                            style: theme.textTheme.titleMedium,
                          ),
                        ],
                      ),
                      DecoratedBox(
                        decoration: BoxDecoration(
                          color: dark
                              ? colors.surfaceContainerHigh
                              : colors.surfaceContainerHighest,
                          border: Border.all(color: colors.outline),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            spacing: 4,
                            children: [
                              if (!manual)
                                Icon(
                                  Icons.lock_outline,
                                  size: 14,
                                  color: badgeText,
                                ),
                              Text(
                                manual ? 'Dicatat manual' : 'Hanya baca',
                                style: theme.textTheme.labelMedium?.copyWith(
                                  color: badgeText,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Text(
                  CurrencyFormatter.format(row['amount'] as num),
                  style: theme.textTheme.headlineMedium?.copyWith(
                    color: colors.onSurface,
                    fontWeight: FontWeight.bold,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                Divider(height: 13, color: colors.outlineVariant),
                if (employee != null)
                  _DetailField(label: 'Karyawan', value: employee),
                if (month != null)
                  _DetailField(
                    label: 'Periode',
                    value: DateFormat('MMMM yyyy', 'id_ID').format(month),
                  ),
                if (!salary || month == null)
                  _DetailField(label: 'Tanggal', value: date),
                if (note != null && note.isNotEmpty)
                  _DetailField(label: 'Catatan', value: note),
                if (!manual)
                  _DetailField(
                    label: 'Sumber',
                    value: salary
                        ? 'Terhubung ke catatan kompensasi karyawan'
                        : commission
                        ? 'Terhubung ke transaksi penjualan'
                        : 'Catatan pengeluaran tertaut',
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _DetailField extends StatelessWidget {
  const _DetailField({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: 12,
    children: [
      Expanded(
        flex: 3,
        child: Text(
          label,
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
      ),
      Expanded(
        flex: 5,
        child: Text(
          value,
          textAlign: TextAlign.end,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
      ),
    ],
  );
}

class _DeleteConfirmationRoute extends ModalBottomSheetRoute<bool> {
  _DeleteConfirmationRoute({
    required super.builder,
    required super.barrierLabel,
    required super.barrierOnTapHint,
  }) : super(
         isScrollControlled: true,
         showDragHandle: false,
         backgroundColor: Colors.transparent,
         useSafeArea: true,
       );

  // Resolve the scrim from the live theme while the confirmation stays open.
  @override
  Widget buildModalBarrier() => Builder(
    builder: (context) {
      final scrim = Theme.of(context).brightness == Brightness.dark
          ? const Color(0x99000000)
          : const Color(0x661B1C1A);
      return AnimatedModalBarrier(
        color: animation!.drive(
          ColorTween(
            begin: scrim.withValues(alpha: 0),
            end: scrim,
          ).chain(CurveTween(curve: barrierCurve)),
        ),
        dismissible: barrierDismissible,
        semanticsLabel: barrierLabel,
        barrierSemanticsDismissible: semanticsDismissible,
        semanticsOnTapHint: barrierOnTapHint,
      );
    },
  );
}

class _DeleteConfirmation extends StatelessWidget {
  const _DeleteConfirmation({
    required this.category,
    required this.amount,
    required this.date,
    this.notes,
  });

  final String category;
  final String amount;
  final String date;
  final String? notes;

  void _close(BuildContext context, bool confirmed) {
    if (ModalRoute.of(context)?.isCurrent == true) {
      Navigator.of(context).pop(confirmed);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final light = theme.brightness == Brightness.light;
    final buttonShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(12),
    );
    return Material(
      color: colors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(12)),
        side: BorderSide(color: colors.outline),
      ),
      clipBehavior: Clip.antiAlias,
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 16,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: colors.outline,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              Text(
                'Hapus pengeluaran?',
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              Card.outlined(
                color: light
                    ? theme.scaffoldBackgroundColor
                    : colors.surfaceContainerHighest,
                margin: EdgeInsets.zero,
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    spacing: 6,
                    children: [
                      _DetailField(label: category, value: amount),
                      _DetailField(
                        label: notes?.isNotEmpty == true ? notes! : 'Tanggal',
                        value: date,
                      ),
                    ],
                  ),
                ),
              ),
              Text(
                'Pengeluaran ini akan dihapus dan total pada laporan akan diperbarui.',
                style: TextStyle(color: colors.onSurfaceVariant),
              ),
              Row(
                spacing: 8,
                children: [
                  Expanded(
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 48),
                        foregroundColor: colors.onSurface,
                        side: BorderSide(color: colors.outline),
                        shape: buttonShape,
                      ),
                      onPressed: () => _close(context, false),
                      child: const Text('Batal'),
                    ),
                  ),
                  Expanded(
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: colors.error,
                        foregroundColor: colors.onError,
                        minimumSize: const Size(0, 48),
                        shape: buttonShape,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 12,
                        ),
                      ),
                      onPressed: () => _close(context, true),
                      child: const Text(
                        'Hapus pengeluaran',
                        textAlign: TextAlign.center,
                      ),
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
