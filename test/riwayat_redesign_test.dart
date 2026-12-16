import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:pujangga_pos/app/router/app_router.dart';
import 'package:pujangga_pos/app/theme/app_theme.dart';
import 'package:pujangga_pos/app/theme/catalog_theme.dart';
import 'package:pujangga_pos/core/utils/currency_formatter.dart';
import 'package:pujangga_pos/core/services/app_startup_service.dart';
import 'package:pujangga_pos/core/utils/app_date_formatting.dart';
import 'package:pujangga_pos/features/riwayat/domain/entities/riwayat_transaksi_summary.dart';
import 'package:pujangga_pos/features/riwayat/domain/repositories/riwayat_repository.dart';
import 'package:pujangga_pos/features/riwayat/presentation/controllers/riwayat_controller.dart';
import 'package:pujangga_pos/features/riwayat/presentation/pages/riwayat_page.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final today = DateTime(2026, 12, 11, 12);
  final afterMidnight = DateTime(2026, 12, 11, 0, 1).toUtc();
  final beforeMidnight = DateTime(2026, 12, 10, 23, 59).toUtc();
  final transactions = [
    _transaction('INV-kemarin', beforeMidnight, 'cash'),
    _transaction('INV-batal', afterMidnight, 'tunai', status: 'voided'),
    _transaction('INV-kartu', today, 'card'),
    _transaction('INV/QRIS', today, 'qris'),
    _transaction('INV-kartu-lama', today, 'kartu'),
    _transaction('INV-awal-7', DateTime(2026, 12, 5), 'cash'),
    _transaction('INV-awal-30', DateTime(2026, 11, 12), 'cash'),
    _transaction('INV-31', DateTime(2026, 11, 11, 23, 59), 'cash'),
  ];

  setUpAll(() async {
    initializeAppDateFormatting();
    await (FontLoader(
      'Geist',
    )..addFont(rootBundle.load('assets/fonts/Geist.ttf'))).load();
  });

  test(
    'mengurutkan jam dan tanggal lokal serta mempertahankan urutan saat seri',
    () async {
      final container = ProviderContainer(
        overrides: _overrides(today, transactions),
      );
      addTearDown(container.dispose);
      final subscription = container.listen(
        riwayatControllerProvider,
        (_, _) {},
      );
      addTearDown(subscription.close);

      final state = await container.read(riwayatControllerProvider.future);
      final invoices = state.transactionsByDay.values
          .map(
            (group) =>
                group.map((transaction) => transaction.invoiceNumber).toList(),
          )
          .toList();
      expect(invoices.take(2).toList(), [
        ['INV-kartu', 'INV/QRIS', 'INV-kartu-lama', 'INV-batal'],
        ['INV-kemarin'],
      ]);
      final controller = container.read(riwayatControllerProvider.notifier);
      controller.updateDateFilter('hari_ini');
      expect(subscription.read().requireValue.transactionsByDay.keys, [
        DateTime(2026, 12, 11),
      ]);
    },
  );

  test(
    'menggabungkan kata kunci, tanggal, dan metode pembayaran lama',
    () async {
      final container = ProviderContainer(
        overrides: _overrides(today, transactions),
      );
      addTearDown(container.dispose);
      final subscription = container.listen(
        riwayatControllerProvider,
        (_, _) {},
      );
      addTearDown(subscription.close);
      await container.read(riwayatControllerProvider.future);
      final controller = container.read(riwayatControllerProvider.notifier);

      List<String> invoices() => subscription
          .read()
          .requireValue
          .filteredTransactions
          .map((transaction) => transaction.invoiceNumber)
          .toList();

      controller.updateSearch('  COKELAT ');
      controller.updatePaymentFilter('tunai');
      controller.updateDateFilter('7_hari');
      expect(invoices(), ['INV-batal', 'INV-kemarin', 'INV-awal-7']);
      controller.updateDateFilter('30_hari');
      expect(invoices(), [
        'INV-batal',
        'INV-kemarin',
        'INV-awal-7',
        'INV-awal-30',
      ]);
      controller.updatePaymentFilter('kartu');
      controller.updateSearch('inv-kartu');
      expect(invoices(), ['INV-kartu', 'INV-kartu-lama']);
    },
  );

  testWidgets(
    'daftar 360 dp membuka faktur dan memulihkan filter saat kembali',
    (tester) async {
      await _pumpHistory(tester, today, transactions.take(5).toList());

      expect(find.text('Jumat, 11 Desember 2026'), findsOneWidget);
      expect(find.text('Kamis, 10 Desember 2026'), findsOneWidget);
      expect(find.text('Dibatalkan'), findsOneWidget);
      expect(find.byType(NavigationDestination), findsNWidgets(5));
      expect(
        tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
        2,
      );
      expect(tester.takeException(), isNull);

      await tester.tap(find.text('Hari Ini'));
      await tester.enterText(find.byType(TextField), 'inv/');
      await tester.pumpAndSettle();
      await tester.tap(find.text('INV/QRIS'));
      await tester.pumpAndSettle();
      expect(find.text('Detail INV/QRIS'), findsOneWidget);
      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      expect(find.text('inv/'), findsOneWidget);
      expect(find.text('INV/QRIS'), findsOneWidget);
      expect(
        tester
            .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'Hari Ini'))
            .selected,
        isTrue,
      );
      expect(find.text('Dibatalkan'), findsNothing);
    },
  );

  testWidgets('tema sistem berubah tanpa mereset posisi daftar', (
    tester,
  ) async {
    await _pumpHistory(tester, today, transactions);
    final list = find.byType(CustomScrollView);
    final scroll = find
        .descendant(of: list, matching: find.byType(Scrollable))
        .first;
    await tester.drag(list, const Offset(0, -180));
    await tester.pumpAndSettle();
    double offset() => tester.state<ScrollableState>(scroll).position.pixels;
    final before = offset();
    expect(before, greaterThan(0));
    await _changeTheme(tester, Brightness.dark);
    expect(offset(), closeTo(before, 0.1));
    await _changeTheme(tester, Brightness.light);
    expect(offset(), closeTo(before, 0.1));
  });

  testWidgets('tema sistem mempertahankan pencarian dan filter', (
    tester,
  ) async {
    await _pumpHistory(tester, today, transactions.take(5).toList());
    Color? textColor(String value) =>
        tester.widget<Text>(find.text(value)).style?.color;
    expect(textColor('Dibatalkan'), CatalogTheme.danger);
    await _changeTheme(tester, Brightness.dark);
    final colors = AppTheme.darkScheme;
    expect(
      tester.widget<Scaffold>(find.byType(Scaffold)).backgroundColor,
      AppTheme.dark().scaffoldBackgroundColor,
    );
    expect(
      tester.widget<TextField>(find.byType(TextField)).decoration?.fillColor,
      colors.surfaceContainerHighest,
    );
    expect(textColor('Jumat, 11 Desember 2026'), colors.onSurfaceVariant);
    expect(textColor('INV-batal'), colors.onSurface);
    expect(textColor('Dibatalkan'), colors.error);
    expect(
      tester.widget<Icon>(find.byIcon(Icons.error_outline)).color,
      colors.error,
    );
    expect(
      tester
          .widget<Text>(find.text(CurrencyFormatter.format(95000)).first)
          .style
          ?.color,
      colors.onSurface,
    );

    await tester.tap(find.text('Hari Ini'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Semua Pembayaran'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('QRIS').last);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'inv/');
    await tester.pumpAndSettle();
    await _changeTheme(tester, Brightness.light);
    expect(textColor('INV/QRIS'), CatalogTheme.ink);
    await _changeTheme(tester, Brightness.dark);
    expect(find.text('inv/'), findsOneWidget);
    expect(find.text('QRIS'), findsOneWidget);
    expect(
      tester
          .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'Hari Ini'))
          .selected,
      isTrue,
    );
    await tester.tap(find.text('INV/QRIS'));
    await tester.pumpAndSettle();
    expect(find.text('Detail INV/QRIS'), findsOneWidget);
  });

  for (final brightness in Brightness.values) {
    group(brightness.name, () {
      testWidgets('filter tanpa hasil tetap bisa diubah', (tester) async {
        await _pumpHistory(tester, today, [transactions[2]]);
        await _changeTheme(tester, brightness);

        await tester.tap(find.text('Semua Pembayaran'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Tunai').last);
        await tester.pumpAndSettle();

        expect(find.text('Tidak ada transaksi yang cocok'), findsOneWidget);
        expect(find.text('Mulai Penjualan Baru'), findsNothing);
        expect(find.byType(TextField), findsOneWidget);

        await tester.tap(find.text('Tunai'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Kartu').last);
        await tester.pumpAndSettle();
        expect(find.text('INV-kartu'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });

      testWidgets('riwayat kosong 360 dp mengarahkan CTA ke Transaksi', (
        tester,
      ) async {
        await _pumpHistory(tester, today, []);
        await _changeTheme(tester, brightness);
        expect(
          tester
              .widget<Icon>(
                find.descendant(
                  of: find.byType(SliverFillRemaining),
                  matching: find.byIcon(Icons.receipt_long_outlined),
                ),
              )
              .color,
          brightness == Brightness.dark
              ? const Color(0xFFBED1FF)
              : CatalogTheme.accent,
        );

        expect(find.text('Belum ada transaksi'), findsOneWidget);
        expect(find.text('Semua Pembayaran'), findsOneWidget);
        expect(find.byType(NavigationDestination), findsNWidgets(5));
        await tester.tap(find.text('Mulai Penjualan Baru'));
        await tester.pumpAndSettle();
        expect(find.text('Halaman Transaksi'), findsOneWidget);
        expect(find.text('Riwayat Transaksi'), findsNothing);
        expect(tester.takeException(), isNull);
      });
    });
  }

  testWidgets('navigasi bawah keluar dari Riwayat ke tujuan utama', (
    tester,
  ) async {
    await _pumpHistory(tester, today, []);
    await tester.tap(find.text('Katalog'));
    await tester.pumpAndSettle();
    expect(find.text('Halaman Katalog'), findsOneWidget);
    expect(find.text('Riwayat Transaksi'), findsNothing);
  });
}

List<Override> _overrides(
  DateTime today,
  List<RiwayatTransaksiSummary> transactions,
) => [
  appDatabaseProvider.overrideWith(
    (_) => throw StateError('Widget test does not use a database'),
  ),
  riwayatRepositoryProvider.overrideWithValue(_HistoryRepository(transactions)),
  riwayatControllerProvider.overrideWith(
    () => RiwayatController(now: () => today),
  ),
];

Future<void> _changeTheme(WidgetTester tester, Brightness brightness) async {
  final platform = tester.binding.platformDispatcher;
  addTearDown(platform.clearPlatformBrightnessTestValue);
  platform.platformBrightnessTestValue = brightness;
  await tester.pumpAndSettle();
}

Future<void> _pumpHistory(
  WidgetTester tester,
  DateTime today,
  List<RiwayatTransaksiSummary> transactions,
) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(360, 800);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPhysicalSize);

  final router = GoRouter(
    initialLocation: AppRoutes.history,
    routes: [
      GoRoute(
        path: AppRoutes.history,
        builder: (_, _) => const RiwayatPage(),
        routes: [
          GoRoute(
            path: ':id',
            builder: (_, state) => Scaffold(
              appBar: AppBar(
                title: Text('Detail ${state.pathParameters['id']}'),
              ),
            ),
          ),
        ],
      ),
      GoRoute(
        path: AppRoutes.transaction,
        builder: (_, _) => const Scaffold(body: Text('Halaman Transaksi')),
      ),
      GoRoute(
        path: AppRoutes.catalog,
        builder: (_, _) => const Scaffold(body: Text('Halaman Katalog')),
      ),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      overrides: _overrides(today, transactions),
      child: MaterialApp.router(
        theme: AppTheme.light(),
        darkTheme: AppTheme.dark(),
        themeMode: ThemeMode.system,
        routerConfig: router,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

RiwayatTransaksiSummary _transaction(
  String invoice,
  DateTime time,
  String payment, {
  String status = 'completed',
}) => RiwayatTransaksiSummary(
  invoiceNumber: invoice,
  createdAt: time,
  paymentMethod: payment,
  totalAmount: 95000,
  itemCount: 2,
  itemNames: const ['Kopi Susu Gula Aren', 'Roti Bakar Cokelat'],
  status: status,
);

class _HistoryRepository implements RiwayatRepository {
  _HistoryRepository(this.transactions);

  final List<RiwayatTransaksiSummary> transactions;

  @override
  Future<List<RiwayatTransaksiSummary>> getTransactions() async => transactions;

  @override
  Future<void> voidTransaction(String invoiceNumber) async {}
}
