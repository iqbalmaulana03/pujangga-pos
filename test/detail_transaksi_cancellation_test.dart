import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:pujangga_pos/app/router/app_router.dart';
import 'package:pujangga_pos/app/theme/app_theme.dart';
import 'package:pujangga_pos/core/services/app_startup_service.dart';
import 'package:pujangga_pos/core/utils/currency_formatter.dart';
import 'package:pujangga_pos/features/riwayat/domain/entities/riwayat_transaksi_summary.dart';
import 'package:pujangga_pos/features/riwayat/domain/repositories/riwayat_repository.dart';
import 'package:pujangga_pos/features/riwayat/presentation/controllers/riwayat_controller.dart';
import 'package:pujangga_pos/features/riwayat/presentation/pages/detail_transaksi_page.dart';
import 'package:pujangga_pos/features/transaksi/domain/entities/transaksi_cart_item.dart';
import 'package:pujangga_pos/features/transaksi/domain/entities/transaksi_item.dart';
import 'package:pujangga_pos/features/transaksi/domain/entities/transaksi_receipt.dart';
import 'package:pujangga_pos/features/transaksi/domain/entities/transaksi_submit_request.dart';
import 'package:pujangga_pos/features/transaksi/domain/repositories/transaction_repository.dart';
import 'package:pujangga_pos/features/transaksi/presentation/controllers/transaksi_controller.dart';

const _invoice = 'INV-20261210-0043';
final _cancel = find.widgetWithText(OutlinedButton, 'Batalkan Transaksi');
final _confirm = find.widgetWithText(FilledButton, 'Ya, Batalkan');
final _dialog = find.byType(Dialog);

void main() {
  setUpAll(() => initializeDateFormatting('id_ID'));

  Future<void> openDetail(
    WidgetTester tester,
    _CancellationRepository repository,
  ) async {
    await tester.binding.setSurfaceSize(const Size(360, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final router = GoRouter(
      initialLocation: '/history/$_invoice',
      routes: [
        GoRoute(
          path: AppRoutes.history,
          builder: (_, _) => const Scaffold(body: Text('Riwayat tujuan')),
          routes: [
            GoRoute(
              path: ':invoice',
              builder: (_, state) => DetailTransaksiPage(
                transactionId: state.pathParameters['invoice']!,
              ),
            ),
          ],
        ),
        GoRoute(
          path: AppRoutes.transaction,
          builder: (_, _) => const Scaffold(body: Text('Checkout tujuan')),
        ),
      ],
    );
    final container = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWith(
          (_) => throw StateError('No database in widget tests'),
        ),
        riwayatRepositoryProvider.overrideWithValue(repository),
        transactionRepositoryProvider.overrideWithValue(repository),
      ],
    );
    addTearDown(router.dispose);
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(
          routerConfig: router,
          theme: AppTheme.light(),
          darkTheme: AppTheme.dark(),
          themeMode: ThemeMode.system,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> confirmCancellation(WidgetTester tester) async {
    await tester.ensureVisible(_cancel);
    await tester.tap(_cancel);
    await tester.pumpAndSettle();
    await tester.tap(_confirm);
    await tester.pump();
  }

  testWidgets(
    'confirmation shows the saved invoice and Tutup writes nothing at 360 dp',
    (tester) async {
      final repository = _CancellationRepository();
      await openDetail(tester, repository);
      final navigation = tester.widget<NavigationBar>(
        find.byType(NavigationBar),
      );
      expect(navigation.selectedIndex, 2);
      expect(navigation.destinations, hasLength(5));
      await tester.tap(_cancel);
      await tester.pumpAndSettle();
      expect(
        find.descendant(of: _dialog, matching: find.text(_invoice)),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: _dialog,
          matching: find.text(CurrencyFormatter.format(65000)),
        ),
        findsOneWidget,
      );
      expect(find.textContaining('laporan penjualan'), findsOneWidget);
      expect(find.text('Pembatalan ini permanen.'), findsOneWidget);
      await tester.tap(find.text('Tutup'));
      await tester.pumpAndSettle();
      expect(_dialog, findsNothing);
      expect(repository.writes, 0);
      expect(find.text('Pembayaran Berhasil'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'duplicate confirms wait for one write and display only the saved result',
    (tester) async {
      final pending = Completer<void>();
      final repository = _CancellationRepository();
      repository.onWrite = () async {
        await pending.future;
        repository.savedStatus = 'voided';
      };
      await openDetail(tester, repository);
      await tester.tap(_cancel);
      await tester.pumpAndSettle();
      final confirm = tester.widget<FilledButton>(_confirm).onPressed!;
      confirm();
      confirm();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      expect(repository.writes, 1);
      expect(tester.widget<OutlinedButton>(_cancel).onPressed, isNull);
      expect(find.text('Transaksi Dibatalkan'), findsNothing);

      pending.complete();
      await tester.pumpAndSettle();
      expect(find.text('Transaksi Dibatalkan'), findsOneWidget);
      expect(find.text('Total Awal'), findsOneWidget);
      expect(find.text(_invoice), findsOneWidget);
      expect(find.text('Kopi Susu Gula Aren'), findsOneWidget);
      expect(_cancel, findsNothing);
      expect(repository.writes, 1);
      expect(tester.takeException(), isNull);

      await tester.tap(find.widgetWithText(OutlinedButton, 'Selesai'));
      await tester.pumpAndSettle();
      expect(find.text('Riwayat tujuan'), findsOneWidget);
    },
  );

  testWidgets(
    'a confirmed failure keeps the invoice and reopens the same dialog for retry',
    (tester) async {
      final repository = _CancellationRepository();
      repository.onWrite = () async => throw StateError('synthetic failure');
      await openDetail(tester, repository);
      await confirmCancellation(tester);
      await tester.pumpAndSettle();
      expect(find.text('Pembatalan gagal'), findsOneWidget);
      expect(find.text('Coba batalkan transaksi lagi.'), findsOneWidget);
      expect(find.text('Pembayaran Berhasil'), findsOneWidget);
      expect(find.textContaining('synthetic failure'), findsNothing);
      expect(
        tester.getBottomLeft(find.text('Pembatalan gagal')).dy,
        lessThan(tester.getTopLeft(_cancel).dy),
      );
      expect(tester.takeException(), isNull);

      repository.onWrite = () async => repository.savedStatus = 'voided';
      await confirmCancellation(tester);
      await tester.pumpAndSettle();
      expect(find.text('Transaksi Dibatalkan'), findsOneWidget);
      expect(find.text('Pembatalan gagal'), findsNothing);
      expect(repository.writes, 2);
    },
  );

  testWidgets(
    'an unknown outcome allows reads only and resolves from stored status',
    (tester) async {
      final repository = _CancellationRepository();
      repository.onWrite = () async {
        repository.savedStatus = 'voided';
        repository.readFails = true;
        throw StateError('synthetic error after write');
      };
      await openDetail(tester, repository);
      await confirmCancellation(tester);
      await tester.pumpAndSettle();
      expect(
        find.text('Status transaksi belum dapat dipastikan.'),
        findsOneWidget,
      );
      expect(find.text('Pembatalan gagal'), findsNothing);
      expect(find.text('Transaksi Dibatalkan'), findsNothing);
      expect(_cancel, findsNothing);

      repository.readFails = false;
      await tester.tap(find.text('Muat ulang status'));
      await tester.pumpAndSettle();
      expect(repository.writes, 1);
      expect(find.text('Transaksi Dibatalkan'), findsOneWidget);
      expect(_cancel, findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'open cancellation follows system theme through failure and retry',
    (tester) async {
      final platform = tester.binding.platformDispatcher;
      addTearDown(platform.clearPlatformBrightnessTestValue);
      final repository = _CancellationRepository();
      platform.platformBrightnessTestValue = Brightness.light;
      await openDetail(tester, repository);
      await tester.tap(_cancel);
      await tester.pumpAndSettle();

      Future<void> switchTheme(Brightness brightness) async {
        platform.platformBrightnessTestValue = brightness;
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }

      void checkContrast(Finder label, Color background) {
        final text = tester.widget<RichText>(
          find.descendant(of: label, matching: find.byType(RichText)),
        );
        final ink = text.text.style!.color!;
        final values = [ink.computeLuminance(), background.computeLuminance()]
          ..sort();
        expect(
          (values.last + 0.05) / (values.first + 0.05),
          greaterThanOrEqualTo(4.5),
          reason: label.toString(),
        );
      }

      for (final brightness in [
        Brightness.light,
        Brightness.dark,
        Brightness.light,
      ]) {
        await switchTheme(brightness);
        final surface = tester.widget<Dialog>(_dialog).backgroundColor!;
        final dark = brightness == Brightness.dark;
        expect(surface, dark ? AppTheme.darkScheme.surface : Colors.white);
        final panel = tester.widget<Container>(
          find
              .ancestor(
                of: find.text('Nomor Faktur').last,
                matching: find.byType(Container),
              )
              .first,
        );
        final background = (panel.decoration! as BoxDecoration).color!;
        for (final value in [
          _invoice,
          CurrencyFormatter.format(65000),
          'Nomor Faktur',
          'Total',
        ]) {
          checkContrast(
            find.descendant(of: _dialog, matching: find.text(value)),
            background,
          );
        }
        checkContrast(find.textContaining('laporan penjualan'), surface);
        checkContrast(find.text('Pembatalan ini permanen.'), surface);
        final style = tester.widget<FilledButton>(_confirm).style!;
        checkContrast(
          find.text('Ya, Batalkan'),
          style.backgroundColor!.resolve({})!,
        );
        expect(repository.writes, 0);
      }
      await switchTheme(Brightness.dark);
      await tester.tap(find.text('Tutup'));
      await tester.pumpAndSettle();
      expect(repository.writes, 0);
      repository.onWrite = () async => throw StateError('synthetic failure');
      await confirmCancellation(tester);
      await tester.pumpAndSettle();
      for (final brightness in [
        Brightness.dark,
        Brightness.light,
        Brightness.dark,
      ]) {
        await switchTheme(brightness);
        final failure = find.text('Pembatalan gagal');
        final banner = tester.widget<DecoratedBox>(
          find.ancestor(of: failure, matching: find.byType(DecoratedBox)).first,
        );
        final background = (banner.decoration as BoxDecoration).color!;
        if (brightness == Brightness.dark) {
          expect(background, AppTheme.darkScheme.errorContainer);
        }
        checkContrast(failure, background);
        checkContrast(find.text('Coba batalkan transaksi lagi.'), background);
        expect(repository.writes, 1);
      }
      repository.onWrite = () async => repository.savedStatus = 'voided';
      await confirmCancellation(tester);
      await tester.pumpAndSettle();
      for (final brightness in [Brightness.dark, Brightness.light]) {
        await switchTheme(brightness);
        expect(find.text('Transaksi Dibatalkan'), findsOneWidget);
        expect(find.text('Total Awal'), findsOneWidget);
        expect(_cancel, findsNothing);
        expect(repository.writes, 2);
      }
    },
  );

  testWidgets('a returned write still needs a persisted void', (tester) async {
    final repository = _CancellationRepository();
    await openDetail(tester, repository);
    await confirmCancellation(tester);
    await tester.pumpAndSettle();

    expect(repository.writes, 1);
    expect(find.text('Pembatalan gagal'), findsOneWidget);
    expect(find.text('Transaksi Dibatalkan'), findsNothing);
  });
}

class _CancellationRepository
    implements RiwayatRepository, TransactionRepository {
  String savedStatus = 'completed';
  int writes = 0;
  bool readFails = false;
  Future<void> Function()? onWrite;

  @override
  Future<TransaksiReceipt> getReceiptByInvoice(String invoiceNumber) async {
    expect(invoiceNumber, _invoice);
    if (readFails) throw StateError('synthetic read failure');
    return TransaksiReceipt(
      invoiceNumber: _invoice,
      status: savedStatus,
      createdAt: DateTime(2026, 12, 10, 15, 10),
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

  @override
  Future<List<RiwayatTransaksiSummary>> getTransactions() async => [];

  @override
  Future<List<TransaksiItem>> getCatalogItems() async => [];

  @override
  Future<TransaksiReceipt> saveTransaction(TransaksiSubmitRequest request) =>
      throw UnimplementedError();

  @override
  Future<void> voidTransaction(String invoiceNumber) async {
    expect(invoiceNumber, _invoice);
    writes++;
    await onWrite?.call();
  }
}
