import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../../app/router/app_router.dart';
import '../../../../app/theme/app_semantic_colors.dart';
import '../../../../app/theme/catalog_theme.dart';
import '../../../../core/services/dataset_generation.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../core/utils/quantity_formatter.dart';
import '../../../../shared/widgets/main_navigation_shell.dart';
import '../../../transaksi/domain/entities/transaksi_receipt.dart';
import '../../../transaksi/presentation/controllers/transaksi_controller.dart';
import '../controllers/riwayat_controller.dart';

AppSemanticColors _statusColors(BuildContext context) {
  final theme = Theme.of(context);
  return theme.extension<AppSemanticColors>() ??
      (theme.brightness == Brightness.dark
          ? AppSemanticColors.dark
          : AppSemanticColors.light);
}

const _dangerBackground = Color(0xFFFDE9E8);
const _controlShape = RoundedRectangleBorder(
  borderRadius: BorderRadius.all(Radius.circular(8)),
);
const _controlSize = Size(0, 46);
const _destinations = [
  AppRoutes.home,
  AppRoutes.catalog,
  AppRoutes.transaction,
  AppRoutes.stock,
  AppRoutes.reports,
];

enum _Cancellation { idle, pending, failed, unreadable }

class DetailTransaksiPage extends ConsumerStatefulWidget {
  const DetailTransaksiPage({required this.transactionId, super.key});

  final String transactionId;

  @override
  ConsumerState<DetailTransaksiPage> createState() =>
      _DetailTransaksiPageState();
}

class _DetailTransaksiPageState extends ConsumerState<DetailTransaksiPage> {
  _Cancellation _cancellation = _Cancellation.idle;
  bool _dialogOpen = false;

  @override
  void didUpdateWidget(covariant DetailTransaksiPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.transactionId != widget.transactionId) {
      _cancellation = _Cancellation.idle;
    }
  }

  void _returnToHistory() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(AppRoutes.history);
    }
  }

  Future<void> _confirmCancellation(TransaksiReceipt receipt) async {
    if (_dialogOpen || _cancellation == _Cancellation.pending) return;
    _dialogOpen = true;
    final generation = ref.read(datasetGenerationProvider);
    final transactionId = widget.transactionId;
    final receiptProvider = detailTransaksiReceiptProvider(transactionId);
    final confirmed = await showDialog<bool>(
      // Capture the app theme above the page's local Theme so the open
      // dialog follows system brightness changes.
      context: context,
      builder: (context) => Theme(
        data: CatalogTheme.listTheme(context),
        child: _CancellationDialog(receipt: receipt),
      ),
    );
    _dialogOpen = false;
    if (!mounted ||
        confirmed != true ||
        transactionId != widget.transactionId ||
        generation != ref.read(datasetGenerationProvider) ||
        ref.read(receiptProvider).asData?.value?.status != 'completed') {
      return;
    }

    setState(() => _cancellation = _Cancellation.pending);
    try {
      await ref
          .read(riwayatControllerProvider.notifier)
          .voidTransaction(receipt.invoiceNumber);
    } catch (_) {
      // The receipt read below distinguishes a failed write from a saved void.
    }
    if (mounted &&
        transactionId == widget.transactionId &&
        generation == ref.read(datasetGenerationProvider)) {
      await _readCancellationStatus();
    }
  }

  Future<void> _readCancellationStatus() async {
    setState(() => _cancellation = _Cancellation.pending);
    final generation = ref.read(datasetGenerationProvider);
    final transactionId = widget.transactionId;
    final provider = detailTransaksiReceiptProvider(transactionId);
    var result = _Cancellation.unreadable;
    try {
      final receipt = await ref.refresh(provider.future);
      result = receipt?.status == 'completed'
          ? _Cancellation.failed
          : _Cancellation.idle;
    } catch (_) {
      // Keep writes disabled until a new read confirms the persisted status.
    }
    if (!mounted ||
        transactionId != widget.transactionId ||
        generation != ref.read(datasetGenerationProvider)) {
      return;
    }
    setState(() => _cancellation = result);
  }

  @override
  Widget build(BuildContext context) {
    final receiptProvider = detailTransaksiReceiptProvider(
      widget.transactionId,
    );
    final receiptAsync = ref.watch(receiptProvider);
    ref.listen(datasetGenerationProvider, (_, _) {
      setState(() => _cancellation = _Cancellation.idle);
    });
    final needsStatus =
        _cancellation == _Cancellation.pending ||
        _cancellation == _Cancellation.unreadable;

    final theme = CatalogTheme.listTheme(context);
    final background = theme.brightness == Brightness.dark
        ? theme.scaffoldBackgroundColor
        : CatalogTheme.background;
    return Theme(
      data: theme,
      child: Builder(
        builder: (context) => Scaffold(
          backgroundColor: background,
          appBar: AppBar(
            backgroundColor: background,
            scrolledUnderElevation: 0,
            titleSpacing: 0,
            leading: BackButton(
              color: context.catalogSecondary,
              onPressed: _returnToHistory,
            ),
            title: const Text(
              'Detail Transaksi',
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
            ),
          ),
          bottomNavigationBar: CatalogNavigationBar(
            selectedIndex: 2,
            onDestinationSelected: (index) => context.go(_destinations[index]),
          ),
          body: SafeArea(
            top: false,
            bottom: false,
            child: receiptAsync.when(
              skipLoadingOnReload: needsStatus,
              skipError: needsStatus,
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (_, _) => Center(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        needsStatus
                            ? 'Status transaksi belum dapat dipastikan.'
                            : 'Gagal memuat detail transaksi.',
                        textAlign: TextAlign.center,
                      ),
                      TextButton(
                        onPressed: needsStatus
                            ? _readCancellationStatus
                            : () => ref.invalidate(receiptProvider),
                        child: Text(
                          needsStatus ? 'Muat ulang status' : 'Muat ulang',
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              data: (receipt) => receipt == null
                  ? const Center(
                      child: Text('Detail transaksi tidak ditemukan.'),
                    )
                  : _buildDetail(context, receipt, receiptAsync.isLoading),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDetail(
    BuildContext context,
    TransaksiReceipt receipt,
    bool isReloading,
  ) {
    final isVoided = receipt.status == 'voided';
    final isCompleted = receipt.status == 'completed';
    return LayoutBuilder(
      builder: (context, constraints) => Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 500),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _ReceiptStatus(receipt: receipt),
                      const SizedBox(height: 16),
                      _ReceiptCard(receipt: receipt),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              style: _outlineStyle(context),
                              onPressed: () =>
                                  _showMessage(context, 'Mencetak struk...'),
                              icon: const Icon(Icons.print_outlined, size: 18),
                              label: const Text(
                                'Cetak Struk',
                                textAlign: TextAlign.center,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: OutlinedButton.icon(
                              style: _outlineStyle(context),
                              onPressed: () =>
                                  _showMessage(context, 'Membagikan struk...'),
                              icon: const Icon(
                                Icons.ios_share_outlined,
                                size: 18,
                              ),
                              label: const Text(
                                'Bagikan Struk',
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
            ),
          ),
          Container(
            width: double.infinity,
            decoration: BoxDecoration(
              color: context.catalogSurface,
              border: Border(top: BorderSide(color: context.catalogDivider)),
            ),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: constraints.maxHeight * .58,
              ),
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 500),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (_cancellation == _Cancellation.pending) ...[
                          const LinearProgressIndicator(
                            semanticsLabel: 'Memeriksa pembatalan transaksi',
                          ),
                          const SizedBox(height: 8),
                        ],
                        if (!isVoided &&
                            _cancellation == _Cancellation.unreadable) ...[
                          const Text(
                            'Status transaksi belum dapat dipastikan.',
                          ),
                          OutlinedButton(
                            style: _outlineStyle(context),
                            onPressed: _readCancellationStatus,
                            child: const Text('Muat ulang status'),
                          ),
                          const SizedBox(height: 8),
                        ] else if (isCompleted) ...[
                          if (_cancellation == _Cancellation.failed) ...[
                            const _CancellationError(),
                            const SizedBox(height: 8),
                          ],
                          OutlinedButton(
                            style: _outlineStyle(
                              context,
                              color: context.catalogDanger,
                              border: context.catalogDanger,
                            ),
                            onPressed:
                                isReloading ||
                                    _cancellation == _Cancellation.pending
                                ? null
                                : () => _confirmCancellation(receipt),
                            child: const Text('Batalkan Transaksi'),
                          ),
                          const SizedBox(height: 8),
                        ],
                        Row(
                          children: [
                            Expanded(
                              child: FilledButton(
                                style: _filledStyle(
                                  context.catalogAccent,
                                  foreground: Theme.of(context)
                                      .colorScheme
                                      .onPrimary,
                                ),
                                onPressed: () =>
                                    context.go(AppRoutes.transaction),
                                child: const Text(
                                  'Transaksi Baru',
                                  textAlign: TextAlign.center,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: OutlinedButton(
                                style: _outlineStyle(context),
                                onPressed: _returnToHistory,
                                child: const Text('Selesai'),
                              ),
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
        ],
      ),
    );
  }

  void _showMessage(BuildContext context, String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }
}

class _ReceiptStatus extends StatelessWidget {
  const _ReceiptStatus({required this.receipt});

  final TransaksiReceipt receipt;

  @override
  Widget build(BuildContext context) {
    final isVoided = receipt.status == 'voided';
    final isCompleted = receipt.status == 'completed';
    final hasProducts = receipt.items.any((line) => line.item.isBarang);
    final colors = _statusColors(context);
    final status = isVoided ? colors.danger : colors.success;
    final title = switch (receipt.status) {
      'voided' => 'Transaksi Dibatalkan',
      'completed' => 'Pembayaran Berhasil',
      _ => 'Status Transaksi',
    };
    final description = switch (receipt.status) {
      'voided' when hasProducts =>
        'Stok barang dikembalikan. Transaksi tetap tercatat di riwayat.',
      'voided' => 'Transaksi tetap tercatat di riwayat.',
      'completed' => 'Transaksi telah selesai',
      _ => receipt.status,
    };
    return Column(
      children: [
        if (isVoided || isCompleted)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: _statusIcon(
              isVoided ? Icons.cancel_outlined : Icons.check_circle_outline,
              status.foreground,
              isVoided && Theme.of(context).brightness == Brightness.light
                  ? _dangerBackground
                  : status.background,
            ),
          ),
        Text(
          title,
          textAlign: TextAlign.center,
          style: TextStyle(
            color: isVoided ? status.foreground : context.catalogInk,
            fontSize: 18,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          description,
          textAlign: TextAlign.center,
          style: TextStyle(color: context.catalogSecondary, fontSize: 13),
        ),
      ],
    );
  }
}

class _ReceiptCard extends StatelessWidget {
  const _ReceiptCard({required this.receipt});

  final TransaksiReceipt receipt;

  @override
  Widget build(BuildContext context) {
    final isVoided = receipt.status == 'voided';
    final cashPaid = switch (receipt.paymentMethod) {
      'cash' || 'tunai' => receipt.cashPaidAmount,
      _ => null,
    };
    final subtotalAfterItemDiscount =
        receipt.subtotalAmount - receipt.itemDiscountAmount;
    final taxPercent = subtotalAfterItemDiscount > 0
        ? (receipt.taxAmount / subtotalAfterItemDiscount * 100).round()
        : 0;
    final formattedDate = DateFormat(
      'dd MMM yyyy · HH.mm',
      'id_ID',
    ).format(receipt.createdAt);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: context.catalogSurface,
        border: Border.all(color: context.catalogDivider),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _section([
            _row(context, 'Nomor Faktur', receipt.invoiceNumber),
            _row(context, 'Tanggal & Waktu', formattedDate),
            _row(
              context,
              'Metode Pembayaran',
              _paymentLabel(receipt.paymentMethod),
            ),
            if (receipt.employeeName case final employee?) ...[
              _row(context, 'Karyawan', employee),
              if (receipt.compensationType == 'commission') ...[
                _row(
                  context,
                  'Bagi hasil (${receipt.commissionPercent ?? 0}%)',
                  _money(receipt.commissionAmount),
                ),
                _row(context, 'Cakupan komisi', receipt.commissionScopeLabel),
                Text(
                  isVoided
                      ? 'Pengeluaran komisi dibatalkan.'
                      : 'Dicatat sebagai pengeluaran komisi karyawan.',
                  style: TextStyle(color: context.catalogSecondary),
                ),
              ],
            ],
          ]),
          Divider(height: 1, color: context.catalogDivider),
          _section([
            const Text(
              'Detail Barang',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
            for (final line in receipt.items)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: _row(
                  context,
                  line.item.name,
                  _money(line.lineTotal),
                  details:
                      '${QuantityFormatter.format(line.quantity)} × ${_money(line.unitPrice)}',
                ),
              ),
          ]),
          Divider(height: 1, color: context.catalogDivider),
          _section([
            _row(context, 'Subtotal', _money(receipt.subtotalAmount)),
            if (receipt.itemDiscountAmount > 0)
              _row(
                context,
                'Diskon Item',
                '−${_money(receipt.itemDiscountAmount)}',
              ),
            if (receipt.orderDiscountAmount > 0)
              _row(
                context,
                'Diskon Transaksi',
                '−${_money(receipt.orderDiscountAmount)}',
              ),
            _row(context, 'Pajak ($taxPercent%)', _money(receipt.taxAmount)),
            Divider(height: 12, color: context.catalogDivider),
            _row(
              context,
              isVoided ? 'Total Awal' : 'Jumlah Total',
              _money(receipt.totalAmount),
              emphasis: true,
            ),
            if (cashPaid != null) ...[
              _row(context, 'Jumlah Diterima', _money(cashPaid)),
              Container(
                padding: isVoided
                    ? EdgeInsets.zero
                    : const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: isVoided
                      ? Colors.transparent
                      : _statusColors(context).success.background,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: _row(
                  context,
                  'Kembalian',
                  _money(receipt.changeAmount),
                  positive: !isVoided,
                ),
              ),
            ],
          ]),
        ],
      ),
    );
  }

  Widget _section(List<Widget> children) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 5,
      children: children,
    ),
  );

  Widget _row(
    BuildContext context,
    String label,
    String value, {
    String? details,
    bool emphasis = false,
    bool positive = false,
  }) {
    final standout = emphasis || positive;
    final color = positive
        ? _statusColors(context).success.foreground
        : context.catalogInk;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: TextStyle(
                  color: standout || details != null
                      ? color
                      : context.catalogSecondary,
                  fontWeight: standout ? FontWeight.w700 : FontWeight.w400,
                  fontSize: emphasis ? 16 : 13,
                ),
              ),
              if (details != null)
                Text(
                  details,
                  style: TextStyle(
                    color: context.catalogSecondary,
                    fontSize: 12,
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: TextStyle(
              color: color,
              fontSize: emphasis ? 16 : 13,
              fontWeight: FontWeight.w700,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ],
    );
  }
}

class _CancellationDialog extends StatefulWidget {
  const _CancellationDialog({required this.receipt});

  final TransaksiReceipt receipt;

  @override
  State<_CancellationDialog> createState() => _CancellationDialogState();
}

class _CancellationDialogState extends State<_CancellationDialog> {
  bool _resolved = false;

  void _close(bool confirm) {
    if (_resolved) return;
    _resolved = true;
    Navigator.of(context).pop(confirm);
  }

  @override
  Widget build(BuildContext context) {
    final receipt = widget.receipt;
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final danger = _statusColors(context).danger;
    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
      constraints: const BoxConstraints(maxWidth: 380),
      backgroundColor: context.catalogSurface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: context.catalogDivider),
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 12,
          mainAxisSize: MainAxisSize.min,
          children: [
            _statusIcon(
              Icons.error_outline,
              danger.foreground,
              dark ? danger.background : _dangerBackground,
            ),
            const Text(
              'Batalkan transaksi?',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: dark
                    ? theme.scaffoldBackgroundColor
                    : CatalogTheme.background,
                border: Border.all(color: context.catalogDivider),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    flex: 3,
                    child: _dialogValue(
                      'Nomor Faktur',
                      receipt.invoiceNumber,
                      TextAlign.start,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    flex: 2,
                    child: Align(
                      alignment: Alignment.topRight,
                      child: _dialogValue(
                        'Total',
                        _money(receipt.totalAmount),
                        TextAlign.end,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Text(
              'Transaksi ini dikeluarkan dari laporan penjualan dan stok barang pada faktur dikembalikan.',
              style: TextStyle(color: context.catalogSecondary),
            ),
            const Text(
              'Pembatalan ini permanen.',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    style: _outlineStyle(
                      context,
                      color: context.catalogInk,
                      border: context.catalogOutline,
                    ),
                    onPressed: () => _close(false),
                    child: const Text('Tutup'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: FilledButton(
                    style: _filledStyle(
                      danger.foreground,
                      foreground: dark ? danger.background : Colors.white,
                    ),
                    onPressed: () => _close(true),
                    child: const Text(
                      'Ya, Batalkan',
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _dialogValue(String label, String value, TextAlign align) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(
        label,
        textAlign: align,
        style: TextStyle(color: context.catalogSecondary, fontSize: 12),
      ),
      Text(
        value,
        textAlign: align,
        style: const TextStyle(
          fontWeight: FontWeight.w700,
          fontFeatures: [FontFeature.tabularFigures()],
        ),
      ),
    ],
  );
}

class _CancellationError extends StatelessWidget {
  const _CancellationError();

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final danger = _statusColors(context).danger;
    final foreground = dark ? danger.foreground : Colors.white;
    return Semantics(
      liveRegion: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: dark ? danger.background : danger.foreground,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.error_outline, color: foreground, size: 18),
              const SizedBox(width: 8),
              Expanded(
                child: DefaultTextStyle(
                  style: TextStyle(
                    color: foreground,
                    fontFamily: 'Geist',
                    fontSize: 12,
                  ),
                  child: const Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Pembatalan gagal',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                      Text('Coba batalkan transaksi lagi.'),
                    ],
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

Widget _statusIcon(IconData icon, Color color, Color background) => Container(
  width: 44,
  height: 44,
  decoration: BoxDecoration(
    color: background,
    borderRadius: BorderRadius.circular(10),
  ),
  child: Icon(icon, color: color, size: 24),
);

ButtonStyle _outlineStyle(
  BuildContext context, {
  Color? color,
  Color? border,
}) => OutlinedButton.styleFrom(
  backgroundColor: Theme.of(context).brightness == Brightness.dark
      ? context.catalogControl
      : null,
  foregroundColor: color ?? context.catalogAccent,
  side: BorderSide(
    color:
        border ??
        (Theme.of(context).brightness == Brightness.dark
            ? context.catalogAccent
            : const Color(0xFF8FAEF6)),
  ),
  shape: _controlShape,
  minimumSize: _controlSize,
  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
  textStyle: const TextStyle(fontWeight: FontWeight.w700),
);

ButtonStyle _filledStyle(Color color, {Color foreground = Colors.white}) =>
    FilledButton.styleFrom(
      backgroundColor: color,
      foregroundColor: foreground,
      shape: _controlShape,
      minimumSize: _controlSize,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      textStyle: const TextStyle(fontWeight: FontWeight.w700),
    );

String _money(double amount) => CurrencyFormatter.format(amount);

String _paymentLabel(String value) => switch (value) {
  'cash' || 'tunai' => 'Tunai',
  'transfer' => 'Transfer Bank',
  'qris' => 'QRIS',
  'ewallet' => 'E-Wallet',
  'card' || 'kartu' => 'Kartu Debit/Kredit',
  _ => value.toUpperCase(),
};
