import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:pujangga_pos/app/theme/app_theme.dart';
import 'package:pujangga_pos/core/services/app_startup_service.dart';
import 'package:pujangga_pos/core/utils/app_date_formatting.dart';
import 'package:pujangga_pos/features/riwayat/presentation/pages/riwayat_page.dart';
import 'package:pujangga_pos/app/router/app_router.dart';
import 'package:pujangga_pos/core/utils/currency_formatter.dart';
import 'package:pujangga_pos/features/riwayat/domain/entities/riwayat_transaksi_summary.dart';
import 'package:pujangga_pos/features/riwayat/domain/repositories/riwayat_repository.dart';
import 'package:pujangga_pos/features/riwayat/presentation/controllers/riwayat_controller.dart';
import 'package:pujangga_pos/features/riwayat/presentation/pages/detail_transaksi_page.dart';
import 'package:pujangga_pos/features/transaksi/domain/entities/transaksi_cart_item.dart';
import 'package:pujangga_pos/features/transaksi/domain/entities/transaksi_item.dart';
import 'package:pujangga_pos/features/transaksi/domain/entities/transaksi_receipt.dart';
import 'package:pujangga_pos/features/transaksi/domain/repositories/transaction_repository.dart';
import 'package:pujangga_pos/features/transaksi/presentation/controllers/transaksi_controller.dart';

const _invoice = 'INV-20261210-0043';

void main() {
  setUpAll(initializeAppDateFormatting);
  for (final status in ['completed', 'voided']) {
    testWidgets(
      'Riwayat preserves $status detail through system theme changes',
      (tester) async {
        final platform = tester.platformDispatcher;
        platform.platformBrightnessTestValue = Brightness.light;
        addTearDown(platform.clearPlatformBrightnessTestValue);
        await tester.binding.setSurfaceSize(const Size(360, 800));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final repository = _Receipts(status);
        final router = GoRouter(
          initialLocation: AppRoutes.history,
          routes: [
            GoRoute(
              path: AppRoutes.history,
              builder: (_, _) => const RiwayatPage(),
              routes: [
                GoRoute(
                  path: ':invoice',
                  builder: (_, state) => DetailTransaksiPage(
                    transactionId: state.pathParameters['invoice']!,
                  ),
                ),
              ],
            ),
          ],
        );
        addTearDown(router.dispose);
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              appDatabaseProvider.overrideWith(
                (_) => throw StateError('No database in widget tests'),
              ),
              riwayatRepositoryProvider.overrideWithValue(repository),
              transactionRepositoryProvider.overrideWithValue(repository),
              riwayatControllerProvider.overrideWith(
                () => RiwayatController(now: () => repository.date),
              ),
            ],
            child: MaterialApp.router(
              theme: AppTheme.light(),
              darkTheme: AppTheme.dark(),
              routerConfig: router,
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text(_invoice));
        await tester.pumpAndSettle();
        final detail = find.byType(DetailTransaksiPage);
        final original = tester.state(detail);
        final voided = status == 'voided';
        for (final brightness in [
          Brightness.light,
          Brightness.dark,
          Brightness.light,
        ]) {
          platform.platformBrightnessTestValue = brightness;
          await tester.pumpAndSettle();
          expect(tester.state(detail), same(original));
          expect(find.text(_invoice), findsOneWidget);
          final dark = brightness == Brightness.dark;
          final scaffold = tester.widget<Scaffold>(
            find.descendant(of: detail, matching: find.byType(Scaffold)),
          );
          final background = scaffold.backgroundColor!;
          expect(
            background.computeLuminance(),
            dark ? lessThan(.1) : greaterThan(.8),
          );
          Color surfaceOf(String label) {
            final decoration =
                tester
                        .widget<DecoratedBox>(
                          find
                              .ancestor(
                                of: find.text(label),
                                matching: find.byType(DecoratedBox),
                              )
                              .first,
                        )
                        .decoration
                    as BoxDecoration;
            return decoration.color!;
          }

          final card = surfaceOf('Detail Barang');
          expect(card, dark ? AppTheme.darkScheme.surface : Colors.white);
          final actions = surfaceOf('Selesai');
          expect(actions, card);
          void checkText(String label, Color surface) {
            final text = tester.widget<RichText>(
              find.descendant(
                of: find.text(label),
                matching: find.byType(RichText),
              ),
            );
            final ink = text.text.style!.color!;
            final values = [ink.computeLuminance(), surface.computeLuminance()]
              ..sort();
            expect(
              (values.last + .05) / (values.first + .05),
              greaterThanOrEqualTo(4.5),
              reason: label,
            );
          }

          checkText(
            voided ? 'Transaksi Dibatalkan' : 'Pembayaran Berhasil',
            background,
          );
          for (final label in [
            'Kopi Susu Gula Aren',
            '2 × ${CurrencyFormatter.format(35000)}',
            CurrencyFormatter.format(65000),
            voided ? 'Total Awal' : 'Jumlah Total',
          ]) {
            checkText(label, card);
          }
          checkText('Kembalian', voided ? card : surfaceOf('Kembalian'));
          for (final label in ['Cetak Struk', 'Bagikan Struk']) {
            checkText(label, background);
          }
          for (final label in ['Selesai', if (!voided) 'Batalkan Transaksi']) {
            checkText(label, actions);
          }
          expect(
            find.text('Batalkan Transaksi'),
            voided ? findsNothing : findsOneWidget,
          );
          final primary = tester.widget<FilledButton>(
            find.widgetWithText(FilledButton, 'Transaksi Baru'),
          );
          checkText(
            'Transaksi Baru',
            primary.style!.backgroundColor!.resolve({})!,
          );
          expect(tester.takeException(), isNull);
        }
        await tester.tap(find.text('Selesai'));
        await tester.pumpAndSettle();
        expect(find.byType(RiwayatPage), findsOneWidget);
        expect(find.text(_invoice), findsOneWidget);
      },
    );
  }
}

class _Receipts extends Fake
    implements RiwayatRepository, TransactionRepository {
  _Receipts(this.status);
  final String status;
  final date = DateTime(2026, 12, 10, 15, 10);

  @override
  Future<List<RiwayatTransaksiSummary>> getTransactions() async => [
    RiwayatTransaksiSummary(
      invoiceNumber: _invoice,
      createdAt: date,
      paymentMethod: 'cash',
      totalAmount: 65000,
      itemCount: 2,
      itemNames: const ['Kopi Susu Gula Aren'],
      status: status,
    ),
  ];

  @override
  Future<TransaksiReceipt> getReceiptByInvoice(String invoiceNumber) async {
    expect(invoiceNumber, _invoice);
    return TransaksiReceipt(
      invoiceNumber: _invoice,
      status: status,
      createdAt: date,
      paymentMethod: 'cash',
      subtotalAmount: 70000,
      itemDiscountAmount: 0,
      orderDiscountAmount: 5000,
      taxAmount: 0,
      totalAmount: 65000,
      cashPaidAmount: 100000,
      changeAmount: 35000,
      items: const [
        TransaksiCartItem(
          item: TransaksiItem(
            id: '1',
            name: 'Kopi Susu Gula Aren',
            category: '',
            itemType: 'barang',
            sellingPrice: 35000,
            isActive: true,
          ),
          quantity: 2,
          itemDiscountAmount: 0,
        ),
      ],
    );
  }
}
