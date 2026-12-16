import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:pujangga_pos/app/router/app_router.dart';
import 'package:pujangga_pos/app/theme/app_semantic_colors.dart';
import 'package:pujangga_pos/app/theme/app_theme.dart';
import 'package:pujangga_pos/app/theme/catalog_theme.dart';
import 'package:pujangga_pos/features/karyawan/domain/entities/employee.dart';
import 'package:pujangga_pos/core/services/app_startup_service.dart';
import 'package:pujangga_pos/core/utils/currency_formatter.dart';
import 'package:pujangga_pos/features/karyawan/presentation/controllers/employee_controller.dart';
import 'package:pujangga_pos/features/pengaturan/domain/entities/app_settings.dart';
import 'package:pujangga_pos/features/pengaturan/presentation/controllers/pengaturan_settings_controller.dart';
import 'package:pujangga_pos/features/transaksi/domain/entities/transaksi_item.dart';
import 'package:pujangga_pos/features/transaksi/domain/entities/transaksi_receipt.dart';
import 'package:pujangga_pos/features/transaksi/domain/entities/transaksi_submit_request.dart';
import 'package:pujangga_pos/features/transaksi/domain/repositories/transaction_repository.dart';
import 'package:pujangga_pos/features/transaksi/domain/services/transaction_calculator.dart';
import 'package:pujangga_pos/features/transaksi/presentation/controllers/transaksi_controller.dart';

const _catalog = [
  TransaksiItem(
    id: 'kopi',
    name: 'Kopi Susu Gula Aren',
    barcode: '123',
    category: 'Minuman',
    itemType: 'barang',
    sellingPrice: 25000,
    stockQuantity: 12,
    isActive: true,
  ),
  TransaksiItem(
    id: 'roti',
    name: 'Roti Bakar Cokelat',
    category: 'Makanan',
    itemType: 'barang',
    sellingPrice: 20000,
    stockQuantity: 8,
    isActive: true,
  ),
  TransaksiItem(
    id: 'es',
    name: 'Es Kopi Susu',
    category: 'Minuman',
    itemType: 'barang',
    sellingPrice: 23000,
    stockQuantity: 5,
    isActive: true,
  ),
  TransaksiItem(
    id: 'americano',
    name: 'Americano Dingin',
    category: 'Minuman',
    itemType: 'barang',
    sellingPrice: 35000,
    stockQuantity: 3,
    isActive: true,
  ),
  TransaksiItem(
    id: 'jasa',
    name: 'Bungkus Kado',
    category: 'Layanan',
    itemType: 'jasa',
    sellingPrice: 10000,
    isActive: true,
  ),
  TransaksiItem(
    id: 'matcha',
    name: 'Matcha Latte',
    category: 'Minuman',
    itemType: 'barang',
    sellingPrice: 34000,
    stockQuantity: 7,
    isActive: true,
  ),
];

class _MemoryRepository implements TransactionRepository {
  final requests = <TransaksiSubmitRequest>[];
  TransaksiReceipt? receipt;
  Completer<void>? saveGate;
  bool failCatalogAfterSave = false;

  @override
  Future<List<TransaksiItem>> getCatalogItems() async {
    if (failCatalogAfterSave && receipt != null) {
      throw StateError('Catalog unavailable after commit');
    }
    return _catalog;
  }

  @override
  Future<TransaksiReceipt?> getReceiptByInvoice(String invoiceNumber) async =>
      receipt?.invoiceNumber == invoiceNumber ? receipt : null;

  @override
  Future<TransaksiReceipt> saveTransaction(
    TransaksiSubmitRequest request,
  ) async {
    requests.add(request);
    await saveGate?.future;
    final totals = TransactionCalculation(
      items: request.items,
      currencyCode: request.currencyCode,
      orderDiscount: request.orderDiscountAmount,
      tax: request.taxAmount,
      paid: request.cashPaidAmount,
    );
    return receipt = TransaksiReceipt(
      invoiceNumber: 'INV-20261210-0043',
      createdAt: DateTime(2026, 12, 10, 15, 10),
      paymentMethod: request.paymentMethod,
      subtotalAmount: totals.amount(totals.subtotal),
      itemDiscountAmount: totals.amount(totals.itemDiscount),
      orderDiscountAmount: request.orderDiscountAmount,
      taxAmount: request.taxAmount,
      totalAmount: totals.amount(totals.total),
      cashPaidAmount: request.cashPaidAmount,
      changeAmount: totals.amount(totals.change),
      items: request.items,
    );
  }
}

void main() {
  final captureDirectory =
      Platform.environment['PUJANGGA_TRANSACTION_CAPTURES'];

  setUpAll(() async {
    await initializeDateFormatting('id_ID');
    if (captureDirectory != null) {
      await (FontLoader(
        'Geist',
      )..addFont(rootBundle.load('assets/fonts/Geist.ttf'))).load();
      await (FontLoader(
        'MaterialIcons',
      )..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
      await Directory(captureDirectory).create(recursive: true);
    }
  });

  late _MemoryRepository repository;
  late ProviderContainer container;
  late GlobalKey captureKey;

  Future<void> openCheckout(
    WidgetTester tester, {
    double width = 360,
    List<Employee> employees = const [],
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = Size(width, 800);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    CurrencyFormatter.configure(currencyCode: 'IDR', currencySymbol: 'Rp');
    repository = _MemoryRepository();
    container = ProviderContainer(
      overrides: [
        transactionRepositoryProvider.overrideWithValue(repository),
        businessProfileProvider.overrideWith((ref) async => null),
        activeEmployeesProvider.overrideWith((ref) async => employees),
        appSettingsProvider.overrideWith(
          (ref) async => const AppSettings(
            currencyCode: 'IDR',
            currencySymbol: 'Rp',
            defaultTaxPercent: 10,
            stockAllowNegative: false,
          ),
        ),
        appDatabaseProvider.overrideWith(
          (ref) => throw StateError('Database access is disabled in this test'),
        ),
      ],
    );
    addTearDown(container.dispose);
    final router = buildAppRouter(hasBusinessProfile: true)
      ..go(AppRoutes.transaction);
    addTearDown(router.dispose);
    captureKey = GlobalKey();
    await tester.pumpWidget(
      RepaintBoundary(
        key: captureKey,
        child: UncontrolledProviderScope(
          container: container,
          child: MaterialApp.router(
            debugShowCheckedModeBanner: false,
            routerConfig: router,
            theme: AppTheme.light(),
            darkTheme: AppTheme.dark(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> capture(WidgetTester tester, String name) async {
    if (captureDirectory == null) return;
    final boundary =
        captureKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: 2);
      try {
        final data = (await image.toByteData(format: ui.ImageByteFormat.png))!;
        await File('$captureDirectory/$name.png')
            .writeAsBytes(data.buffer.asUint8List());
      } finally {
        image.dispose();
      }
    });
  }

  Future<void> tapText(WidgetTester tester, String text) async {
    final target = find.text(text);
    await tester.ensureVisible(target);
    await tester.tap(target);
    await tester.pumpAndSettle();
  }

  Future<void> addCoffee(WidgetTester tester) async {
    await tester.tap(find.byTooltip('Tambah Kopi Susu Gula Aren'));
    await tester.pumpAndSettle();
  }

  final payButton = find.widgetWithText(FilledButton, 'Proses Pembayaran');
  final cashInput = find.widgetWithText(TextField, '0');

  void expectAmount(String label, String amount) {
    expect(find.text(label), findsOneWidget);
    final row = find
        .ancestor(of: find.text(label), matching: find.byType(Row))
        .first;
    expect(
      find.descendant(of: row, matching: find.text(amount)),
      findsOneWidget,
    );
  }

  for (final width in [360.0, 720.0]) {
    testWidgets(
      'cash checkout keeps input across Android theme changes at $width dp',
      (tester) async {
        final platform = tester.binding.platformDispatcher;
        addTearDown(platform.clearPlatformBrightnessTestValue);
        platform.platformBrightnessTestValue = Brightness.light;
        await openCheckout(
          tester,
          width: width,
          employees: [
            Employee(
              id: 7,
              name: 'Kasir Uji',
              isActive: true,
              compensationType: 'salary',
              effectiveFrom: DateTime(2026),
            ),
          ],
        );
        await addCoffee(tester);
        if (width < 720) await tapText(tester, 'Keranjang');
        await tapText(tester, 'Tanpa karyawan');
        await tapText(tester, 'Kasir Uji');
        await tester.ensureVisible(cashInput);
        await tester.enterText(cashInput, '20000');
        await tester.pumpAndSettle();
        expect(
          tester.widget<TextField>(cashInput).style!.color,
          CatalogTheme.ink,
        );
        final focus = tester.widget<TextField>(cashInput).focusNode!;
        expect(focus.hasFocus, isTrue);
        final scroll = Scrollable.of(tester.element(cashInput)).position;
        final offset = scroll.pixels;
        platform.platformBrightnessTestValue = Brightness.dark;
        await tester.pumpAndSettle();
        final field = tester.widget<TextField>(cashInput);
        expect(field.controller!.text, '20000');
        expect(field.style!.color, AppTheme.darkScheme.onSurface);
        expect(field.focusNode, same(focus));
        expect(focus.hasFocus, isTrue);
        expect(scroll.pixels, offset);
        final inputBox =
            tester
                    .widget<Container>(
                      find
                          .ancestor(
                            of: cashInput,
                            matching: find.byType(Container),
                          )
                          .first,
                    )
                    .decoration!
                as BoxDecoration;
        expect(
          (inputBox.border! as Border).top.color,
          AppTheme.darkScheme.primary,
        );
        final exactCash = tester.widget<OutlinedButton>(
          find.widgetWithText(OutlinedButton, 'Uang Pas'),
        );
        expect(
          exactCash.style!.backgroundColor!.resolve({}),
          AppTheme.darkScheme.surfaceContainerHighest,
        );
        expect(find.text('Kasir Uji'), findsOneWidget);
        expectAmount('Pajak (10%)', 'Rp2.500');
        expectAmount('Total', 'Rp27.500');
        expect(
          tester.widget<Text>(find.text('Tunai')).style!.color,
          tester.element(cashInput).catalogSelectedText,
        );
        expect(
          tester
              .widget<Text>(
                find.text(
                  'Nominal pembayaran harus valid dan mencukupi total.',
                ),
              )
              .style!
              .color,
          AppTheme.darkScheme.error,
        );
        expect(tester.widget<FilledButton>(payButton).onPressed, isNull);
        expect(repository.requests, isEmpty);
        await tapText(tester, 'Uang Pas');
        expect(field.controller!.text, '27500');
        expectAmount('Kembalian', 'Rp0');
        expect(tester.widget<FilledButton>(payButton).onPressed, isNotNull);
        await tester.enterText(cashInput, '50000');
        await tester.pumpAndSettle();
        expectAmount('Kembalian', 'Rp22.500');
        expect(
          tester.widget<Text>(find.text('Rp22.500')).style!.color,
          AppSemanticColors.dark.success.foreground,
        );
        platform.platformBrightnessTestValue = Brightness.light;
        await tester.pumpAndSettle();
        expect(
          tester.widget<TextField>(cashInput).style!.color,
          CatalogTheme.ink,
        );
        expectAmount('Kembalian', 'Rp22.500');
        platform.platformBrightnessTestValue = Brightness.dark;
        await tester.pumpAndSettle();
        await tapText(tester, 'Proses Pembayaran');
        expect(repository.requests.single.employeeId, 7);
        expect(repository.requests.single.cashPaidAmount, 50000);
        expect(find.text('Pembayaran Berhasil'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    '360 dp supports search, type filters, and a mixed cash receipt',
    (tester) async {
      await openCheckout(tester);
      expect(find.text('12 stok tersedia'), findsOneWidget);
      expect(find.byTooltip('Pindai barcode untuk transaksi'), findsOneWidget);
      expect(find.byTooltip('Riwayat Transaksi'), findsOneWidget);
      expect(find.byType(NavigationDestination), findsNWidgets(5));

      await tester.tap(find.widgetWithText(ChoiceChip, 'Jasa'));
      await tester.pumpAndSettle();
      expect(find.text('Kopi Susu Gula Aren'), findsNothing);
      expect(find.text('Bungkus Kado'), findsOneWidget);
      await tapText(tester, 'Semua');
      final search = find.byType(TextField);
      await tester.enterText(search, '123');
      await tester.pumpAndSettle();
      expect(find.text('Roti Bakar Cokelat'), findsNothing);
      await tester.enterText(search, '');
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();

      await addCoffee(tester);
      await addCoffee(tester);
      final addService = find.byTooltip('Tambah Bungkus Kado');
      await tester.ensureVisible(addService);
      await tester.pumpAndSettle();
      expect(addService.hitTestable(), findsOneWidget);
      await tester.tap(addService);
      await tester.pumpAndSettle();
      expect(find.text('3 item'), findsOneWidget);
      await tester.drag(find.byType(GridView), const Offset(0, 200));
      await tester.pumpAndSettle();
      await capture(tester, '01-pilih-item');
      await tapText(tester, 'Keranjang');

      await tester.tap(find.text('Diskon Item').first);
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextField, 'Diskon Item'),
        '3000',
      );
      await tapText(tester, 'Terapkan Diskon');
      await tapText(tester, 'Tambah Diskon');
      await tester.enterText(
        find.widgetWithText(TextField, 'Diskon Total'),
        '7000',
      );
      await tapText(tester, 'Terapkan Diskon');
      expectAmount('Subtotal', 'Rp60.000');
      expectAmount('Total', 'Rp55.000');
      expectAmount('Pajak (10%)', 'Rp5.000');

      await tester.ensureVisible(cashInput);
      await tester.enterText(cashInput, '50000');
      await tester.pumpAndSettle();
      expectAmount('Kembalian', 'Rp0');
      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      addTearDown(tester.view.resetViewInsets);
      await tester.pumpAndSettle();
      expect(tester.widget<FilledButton>(payButton).onPressed, isNull);
      expect(tester.getRect(payButton).bottom, lessThanOrEqualTo(500));
      expect(tester.takeException(), isNull);

      await tester.enterText(cashInput, '100000');
      FocusManager.instance.primaryFocus?.unfocus();
      tester.view.resetViewInsets();
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Kembalian'));
      await tester.pumpAndSettle();
      expectAmount('Kembalian', 'Rp45.000');
      await capture(tester, '02-keranjang-tunai');
      await tapText(tester, 'Proses Pembayaran');

      expect(repository.requests, hasLength(1));
      expect(repository.requests.single.items, hasLength(2));
      expect(find.text('INV-20261210-0043'), findsOneWidget);
      expectAmount('Jumlah Total', 'Rp55.000');
      expectAmount('Pajak', 'Rp5.000');
      expectAmount('Kembalian', 'Rp45.000');
      expect(
        tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
        2,
      );
      await capture(tester, '03-bukti-tunai');
      await tapText(tester, 'Transaksi Baru');
      expect(find.text('Keranjang'), findsNothing);
      expect(find.text('Detail Transaksi'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  const methods = {
    'qris': 'QRIS',
    'transfer': 'Transfer',
    'ewallet': 'E-Wallet',
    'kartu': 'Kartu',
  };
  for (final width in [360.0, 720.0]) {
    testWidgets(
      'non-cash methods preserve the cart across theme changes at $width dp',
      (tester) async {
        final platform = tester.binding.platformDispatcher;
        addTearDown(platform.clearPlatformBrightnessTestValue);
        platform.platformBrightnessTestValue = Brightness.light;
        await openCheckout(
          tester,
          width: width,
          employees: [
            Employee(
              id: 7,
              name: 'Kasir Uji',
              isActive: true,
              compensationType: 'salary',
              effectiveFrom: DateTime(2026),
            ),
          ],
        );
        await addCoffee(tester);
        await addCoffee(tester);
        if (width < 720) await tapText(tester, 'Keranjang');
        await tapText(tester, 'Tanpa karyawan');
        await tapText(tester, 'Kasir Uji');
        container
            .read(transaksiControllerProvider.notifier)
            .updateOrderDiscount(5000);
        await tester.pumpAndSettle();
        await tester.ensureVisible(cashInput);
        await tester.enterText(cashInput, '60000');
        await tester.pumpAndSettle();
        final initial = container
            .read(transaksiControllerProvider)
            .requireValue;
        expect(initial.changeAmount, greaterThan(0));
        for (final method in methods.entries) {
          await tapText(tester, method.value);
          for (final brightness in [Brightness.dark, Brightness.light]) {
            platform.platformBrightnessTestValue = brightness;
            await tester.pumpAndSettle();
            final state = container
                .read(transaksiControllerProvider)
                .requireValue;
            expect(state.paymentMethod, method.key);
            expect(state.cashPaidAmount, isNull);
            expect(state.cartItems, initial.cartItems);
            expect(state.cartItems.single.quantity, 2);
            expect(state.employeeId, 7);
            expect(state.orderDiscountAmount, 5000);
            expect(state.taxAmount, initial.taxAmount);
            expect(state.totalAmount, initial.totalAmount);
            expect(cashInput, findsNothing);
            for (final label in ['Jumlah Diterima', 'Uang Pas', 'Kembalian']) {
              expect(find.text(label), findsNothing);
            }
            final selected = find.text(method.value);
            final context = tester.element(selected);
            expect(Theme.of(context).brightness, brightness);
            expect(
              tester.widget<Text>(selected).style!.color,
              brightness == Brightness.dark
                  ? context.catalogSelectedText
                  : Colors.white,
            );
            expect(
              tester.widget<Text>(find.text('Tunai')).style!.color,
              context.catalogSecondary,
            );
            expect(tester.widget<FilledButton>(payButton).onPressed, isNotNull);
            expect(Theme.of(tester.element(payButton)).brightness, brightness);
          }
        }
        await tapText(tester, 'Tunai');
        expect(tester.widget<TextField>(cashInput).controller!.text, isEmpty);
        expect(tester.widget<FilledButton>(payButton).onPressed, isNull);
      },
    );
  }

  for (final method in methods.entries) {
    testWidgets('dark checkout records ${method.value} once without cash', (
      tester,
    ) async {
      final platform = tester.binding.platformDispatcher;
      addTearDown(platform.clearPlatformBrightnessTestValue);
      platform.platformBrightnessTestValue = Brightness.dark;
      await openCheckout(tester);
      await addCoffee(tester);
      await tapText(tester, 'Keranjang');
      await tapText(tester, method.value);
      repository.saveGate = Completer<void>();
      await tester.tap(payButton);
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<FilledButton>(
              find.widgetWithText(FilledButton, 'Memproses...'),
            )
            .onPressed,
        isNull,
      );
      await tapText(tester, 'Tunai');
      expect(
        container.read(transaksiControllerProvider).requireValue.paymentMethod,
        method.key,
      );
      repository.saveGate!.complete();
      await tester.pumpAndSettle();
      expect(repository.requests.single.paymentMethod, method.key);
      expect(repository.requests.single.cashPaidAmount, isNull);
      expect(find.text('Pembayaran Berhasil'), findsOneWidget);
    });
  }

  testWidgets(
    '360 dp QRIS saves once and shows a receipt despite failed catalog refresh',
    (tester) async {
      await openCheckout(tester);
      await addCoffee(tester);
      await tapText(tester, 'Keranjang');
      await tapText(tester, 'QRIS');
      expect(find.text('Jumlah Diterima'), findsNothing);
      expect(find.text('Kembalian'), findsNothing);
      expectAmount('Total', 'Rp27.500');
      await capture(tester, '04-keranjang-qris');

      repository.saveGate = Completer<void>();
      repository.failCatalogAfterSave = true;
      await tester.tap(payButton);
      await tester.tap(payButton);
      await tester.pumpAndSettle();
      expect(find.text('Detail Transaksi'), findsNothing);
      expect(find.text('Memproses...'), findsOneWidget);
      expect(repository.requests, hasLength(1));
      expect(find.text('Transaksi sedang disimpan.'), findsNothing);

      repository.saveGate!.complete();
      await tester.pumpAndSettle();
      expect(repository.requests.single.cashPaidAmount, isNull);
      expect(find.text('Pembayaran Berhasil'), findsOneWidget);
      expect(find.text('QRIS'), findsOneWidget);
      expect(find.text('Kembalian'), findsNothing);
      expectAmount('Jumlah Total', 'Rp27.500');
      await capture(tester, '05-bukti-qris');
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('Gagal memuat katalog.'), findsOneWidget);
      expect(find.text('Keranjang'), findsNothing);
      expect(repository.requests, hasLength(1));
    },
  );

  testWidgets(
    '720 dp keeps both panes available and a failed service save can be retried',
    (tester) async {
      await openCheckout(tester, width: 720);
      final grid = tester.widget<GridView>(find.byType(GridView));
      final columns =
          grid.gridDelegate as SliverGridDelegateWithFixedCrossAxisCount;
      expect(columns.crossAxisCount, 2);
      await tester.tap(find.widgetWithText(ChoiceChip, 'Jasa'));
      await tester.pumpAndSettle();
      await tapText(tester, 'Bungkus Kado');
      expect(find.text('Keranjang Transaksi'), findsOneWidget);
      expect(find.byType(VerticalDivider), findsOneWidget);
      await tapText(tester, 'QRIS');

      repository.saveGate = Completer<void>();
      await tester.tap(payButton);
      await tester.pumpAndSettle();
      repository.saveGate!.completeError(StateError('Save failed'));
      await tester.pumpAndSettle();
      expect(find.text('Transaksi gagal disimpan. Coba lagi.'), findsOneWidget);
      expect(find.text('Detail Transaksi'), findsNothing);
      expect(
        container
            .read(transaksiControllerProvider)
            .requireValue
            .cartItems
            .single
            .item
            .id,
        'jasa',
      );

      repository.saveGate = null;
      await tapText(tester, 'Proses Pembayaran');
      expect(repository.requests, hasLength(2));
      expect(
        repository.requests.first.checkoutId,
        repository.requests.last.checkoutId,
      );
      expect(find.text('Pembayaran Berhasil'), findsOneWidget);
      expectAmount('Jumlah Total', 'Rp11.000');
      expect(tester.takeException(), isNull);
      await tapText(tester, 'Selesai');
      expect(
        tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
        0,
      );
      await tapText(tester, 'Transaksi');
      expect(find.text('Detail Transaksi'), findsNothing);
      expect(find.text('Transaksi Baru'), findsOneWidget);
      expect(find.text('Keranjang Transaksi'), findsOneWidget);
    },
  );
}
