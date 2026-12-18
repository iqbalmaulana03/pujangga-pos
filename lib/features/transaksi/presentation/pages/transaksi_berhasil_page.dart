import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';

import '../../../../app/router/app_router.dart';
import '../../../../app/theme/app_semantic_colors.dart';
import '../../../../app/theme/catalog_theme.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../core/utils/quantity_formatter.dart';
import '../../domain/entities/transaksi_receipt.dart';
import '../../domain/services/receipt_text_formatter.dart';
import '../controllers/receipt_share_controller.dart';
import '../controllers/transaksi_controller.dart';

final _actionShape = RoundedRectangleBorder(
  borderRadius: BorderRadius.circular(9),
);

class TransaksiBerhasilPage extends ConsumerWidget {
  const TransaksiBerhasilPage({required this.invoiceNumber, super.key});

  final String invoiceNumber;

  void _startNewTransaction(BuildContext context, WidgetRef ref) {
    ref.invalidate(transaksiControllerProvider);
    context.go(AppRoutes.transaction);
  }

  Future<void> _shareReceipt(BuildContext context, WidgetRef ref) async {
    try {
      final result = await ref
          .read(receiptShareControllerProvider.notifier)
          .share(invoiceNumber);
      if (!context.mounted || result?.status != ShareResultStatus.unavailable) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Berbagi struk tidak tersedia.')),
      );
    } catch (_) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Gagal membagikan struk. Silakan coba lagi.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final receiptAsync = ref.watch(transaksiReceiptProvider(invoiceNumber));
    final isSharing = ref.watch(receiptShareControllerProvider);
    final receipt = receiptAsync.asData?.value;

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
          foregroundColor: context.catalogInk,
          surfaceTintColor: Colors.transparent,
          scrolledUnderElevation: 0,
          leading: BackButton(
            onPressed: () => context.go(AppRoutes.transaction),
          ),
          title: const Text('Detail Transaksi'),
        ),
        body: receiptAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (_, _) => Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('Gagal memuat bukti transaksi.'),
                TextButton(
                  onPressed: () =>
                      ref.invalidate(transaksiReceiptProvider(invoiceNumber)),
                  child: const Text('Muat Ulang'),
                ),
              ],
            ),
          ),
          data: (receipt) => receipt == null
              ? const Center(child: Text('Bukti transaksi tidak ditemukan.'))
              : _ReceiptBody(
                  receipt: receipt,
                  onShare: isSharing ? null : () => _shareReceipt(context, ref),
                ),
        ),
        bottomNavigationBar: receipt == null
            ? null
            : _ReceiptActions(
                primary: FilledButton(
                  onPressed: () => _startNewTransaction(context, ref),
                  style: FilledButton.styleFrom(shape: _actionShape),
                  child: const Text('Transaksi Baru'),
                ),
                secondary: OutlinedButton(
                  onPressed: () {
                    final router = GoRouter.of(context);
                    router.pop();
                    router.go(AppRoutes.home);
                  },
                  style: OutlinedButton.styleFrom(shape: _actionShape),
                  child: const Text('Selesai'),
                ),
              ),
      ),
    );
  }
}

class _ReceiptBody extends StatelessWidget {
  const _ReceiptBody({required this.receipt, required this.onShare});

  final TransaksiReceipt receipt;
  final VoidCallback? onShare;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final success =
        (theme.extension<AppSemanticColors>() ??
                (dark ? AppSemanticColors.dark : AppSemanticColors.light))
            .success;
    final actionStyle = OutlinedButton.styleFrom(
      shape: _actionShape,
      backgroundColor: dark ? context.catalogSurface : null,
      padding: dark ? const EdgeInsets.symmetric(horizontal: 8) : null,
    );
    final cashPaid = receipt.cashPaidAmount;
    final date = DateFormat(
      'd MMM yyyy · HH.mm',
      'id_ID',
    ).format(receipt.createdAt.toLocal());
    final paymentLabel = ReceiptTextFormatter.paymentLabel(
      receipt.paymentMethod,
    );

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
      children: [
        Center(
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: success.background,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Padding(
              padding: const EdgeInsets.all(10),
              child: Icon(
                dark ? Icons.check_circle_outline : Icons.check,
                color: success.foreground,
              ),
            ),
          ),
        ),
        const SizedBox(height: 5),
        Text(
          'Pembayaran Berhasil',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.titleLarge
              ?.copyWith(fontWeight: FontWeight.w700),
        ),
        Text(
          'Struk telah dibuat',
          textAlign: TextAlign.center,
          style: TextStyle(color: context.catalogSecondary, fontSize: 12),
        ),
        const SizedBox(height: 12),
        Card(
          color: context.catalogSurface,
          elevation: 0,
          margin: EdgeInsets.zero,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(color: context.catalogDivider),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _ReceiptLine('Nomor Faktur', receipt.invoiceNumber),
                _ReceiptLine('Tanggal & Waktu', date),
                _ReceiptLine('Metode Pembayaran', paymentLabel),
                Divider(color: context.catalogDivider),
                const Text(
                  'Detail Barang',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                ),
                for (final item in receipt.items) ...[
                  _ReceiptLine(
                    item.item.name,
                    CurrencyFormatter.format(item.lineTotal),
                    isItem: true,
                  ),
                  Text(
                    '${QuantityFormatter.format(item.quantity)} × ${CurrencyFormatter.format(item.unitPrice)}',
                    style: TextStyle(
                      color: context.catalogSecondary,
                      fontSize: 11,
                    ),
                  ),
                ],
                Divider(color: context.catalogDivider),
                _ReceiptLine(
                  'Subtotal',
                  CurrencyFormatter.format(receipt.subtotalAmount),
                ),
                if (receipt.itemDiscountAmount > 0)
                  _ReceiptLine(
                    'Diskon Item',
                    '−${CurrencyFormatter.format(receipt.itemDiscountAmount)}',
                  ),
                _ReceiptLine(
                  'Diskon Transaksi',
                  receipt.orderDiscountAmount > 0
                      ? '−${CurrencyFormatter.format(receipt.orderDiscountAmount)}'
                      : CurrencyFormatter.format(0),
                ),
                _ReceiptLine(
                  'Pajak',
                  CurrencyFormatter.format(receipt.taxAmount),
                ),
                if (dark) Divider(color: context.catalogDivider),
                _ReceiptLine(
                  'Jumlah Total',
                  CurrencyFormatter.format(receipt.totalAmount),
                  emphasis: true,
                ),
                if (receipt.paymentMethod == 'tunai' && cashPaid != null) ...[
                  _ReceiptLine(
                    'Jumlah Diterima',
                    CurrencyFormatter.format(cashPaid),
                  ),
                  _ReceiptLine(
                    'Kembalian',
                    CurrencyFormatter.format(receipt.changeAmount),
                    emphasis: true,
                    highlight: dark ? success : null,
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () => ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text(
                      'Cetak struk belum tersedia. Gunakan Bagikan Struk untuk mengirim bukti pembayaran.',
                    ),
                  ),
                ),
                style: actionStyle,
                icon: const Icon(Icons.print_outlined, size: 17),
                label: const Text('Cetak Struk'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: onShare,
                style: actionStyle,
                icon: const Icon(Icons.share_outlined, size: 17),
                label: const Text('Bagikan Struk'),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _ReceiptActions extends StatelessWidget {
  const _ReceiptActions({required this.primary, required this.secondary});

  final Widget primary;
  final Widget secondary;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: context.catalogSurface,
        border: Border(top: BorderSide(color: context.catalogDivider)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        child: Row(
          children: [
            Expanded(child: primary),
            const SizedBox(width: 8),
            Expanded(child: secondary),
          ],
        ),
      ),
    );
  }
}

class _ReceiptLine extends StatelessWidget {
  const _ReceiptLine(
    this.label,
    this.value, {
    this.emphasis = false,
    this.isItem = false,
    this.highlight,
  });

  final String label;
  final String value;
  final bool emphasis;
  final bool isItem;
  final StatusColors? highlight;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final total = dark && emphasis && highlight == null;
    final double fontSize = total ? 16 : (dark ? 13 : 12);
    final labelColor =
        highlight?.foreground ??
        (dark && !isItem && !total
            ? context.catalogSecondary
            : context.catalogInk);
    return Container(
      decoration: highlight == null
          ? null
          : BoxDecoration(
              color: highlight!.background,
              borderRadius: BorderRadius.circular(8),
            ),
      padding: EdgeInsets.symmetric(
        vertical: 3,
        horizontal: highlight == null ? 0 : 8,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                color: labelColor,
                fontSize: fontSize,
                fontWeight: dark && emphasis ? FontWeight.w700 : null,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: TextStyle(
                fontSize: !dark && emphasis ? 15 : fontSize,
                fontWeight: FontWeight.w700,
                color:
                    highlight?.foreground ??
                    (!dark && emphasis
                        ? context.catalogAccent
                        : context.catalogInk),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
