import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:pujangga_pos/app/router/app_router.dart';
import 'package:pujangga_pos/app/theme/app_theme.dart';
import 'package:pujangga_pos/core/services/app_startup_service.dart';
import 'package:pujangga_pos/core/utils/currency_formatter.dart';
import 'package:pujangga_pos/features/beranda/presentation/pages/beranda_page.dart';
import 'package:pujangga_pos/features/laporan/domain/entities/dashboard_summary.dart';
import 'package:pujangga_pos/features/laporan/presentation/controllers/laporan_controller.dart';
import 'package:pujangga_pos/features/riwayat/domain/entities/riwayat_transaksi_summary.dart';
import 'package:pujangga_pos/features/riwayat/presentation/controllers/riwayat_controller.dart';
import 'package:pujangga_pos/features/riwayat/presentation/models/riwayat_state.dart';
import 'package:pujangga_pos/features/setup_usaha/domain/entities/business_profile.dart';
import 'package:pujangga_pos/features/stok/domain/entities/stock_item.dart';
import 'package:pujangga_pos/features/stok/presentation/controllers/stok_controller.dart';
import 'package:pujangga_pos/features/stok/presentation/models/stok_state.dart';

void main() {
  setUpAll(() async {
    await (FontLoader(
      'Geist',
    )..addFont(rootBundle.load('assets/fonts/Geist.ttf'))).load();
  });

  for (final width in [360.0, 390.0]) {
    testWidgets('CTA dan navigasi terlihat pada lebar ${width.toInt()} dp', (
      tester,
    ) async {
      await _pumpHome(
        tester,
        width: width,
        load: () => _summary(commission: 100000),
      );
      final bar = find.byType(NavigationBar);
      final cta = find.widgetWithText(FilledButton, 'Buat Transaksi');

      expect(find.text('Kedai Pujangga'), findsOneWidget);
      expect(
        find.text(CurrencyFormatter.format(1234567890123)),
        findsOneWidget,
      );
      expect(find.text('Komisi karyawan'), findsOneWidget);
      expect(find.text('Pengeluaran lainnya'), findsOneWidget);
      expect(find.text(CurrencyFormatter.format(800000)), findsOneWidget);
      for (final amount in [100000, 250000, 800000]) {
        final value = find.text(CurrencyFormatter.format(amount));
        expect(tester.getTopRight(value).dx, greaterThan(width * 0.88));
      }
      expect(cta.hitTestable(), findsOneWidget);
      expect(
        tester.getBottomRight(cta).dy,
        lessThan(tester.getTopLeft(bar).dy),
      );
      for (final label in [
        'Beranda',
        'Katalog',
        'Transaksi',
        'Stok',
        'Laporan',
      ]) {
        expect(
          find.descendant(of: bar, matching: find.text(label)).hitTestable(),
          findsOneWidget,
        );
      }
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('riwayat kosong dan modal belum lengkap tetap menyediakan aksi', (
    tester,
  ) async {
    await _pumpHome(
      tester,
      load: () => _summary(complete: false),
      withRows: false,
    );
    final page = find.byType(BerandaPage);

    expect(find.text('Belum lengkap'), findsNWidgets(2));
    expect(find.text('Komisi karyawan'), findsNothing);
    expect(find.text('Buat Transaksi').hitTestable(), findsOneWidget);
    expect(find.text('Tambah Item').hitTestable(), findsOneWidget);
    final empty = find.descendant(
      of: page,
      matching: find.text('Belum ada transaksi'),
    );
    await tester.scrollUntilVisible(
      empty,
      160,
      scrollable: find.descendant(of: page, matching: find.byType(Scrollable)),
    );
    expect(empty, findsOneWidget);
  });

  testWidgets('muat ulang dan tarik untuk menyegarkan memulihkan ringkasan', (
    tester,
  ) async {
    var calls = 0;
    await _pumpHome(
      tester,
      load: () {
        if (++calls == 1) throw StateError('Galat sintetis');
        return _summary();
      },
    );

    expect(find.text('Gagal memuat ringkasan'), findsOneWidget);
    expect(find.textContaining('Galat sintetis'), findsNothing);
    await tester.tap(find.text('Muat Ulang'));
    await tester.pumpAndSettle();
    expect(find.text('Omzet hari ini'), findsOneWidget);

    await tester.drag(find.byType(ListView).first, const Offset(0, 350));
    await tester.pumpAndSettle();
    expect(calls, 3);
    expect(find.text('Omzet hari ini'), findsOneWidget);
  });

  testWidgets('aksi Beranda memakai rute aplikasi', (tester) async {
    await _pumpHome(tester, load: _summary);
    final page = find.byType(BerandaPage);
    final router = GoRouter.of(tester.element(page));

    for (final (label, route) in [
      ('Buat Transaksi', AppRoutes.transaction),
      ('Tambah Item', AppRoutes.catalogCreate),
      ('Laporan', AppRoutes.reports),
      ('Pengeluaran', AppRoutes.expenses),
      ('Lihat Semua', AppRoutes.history),
      ('TRX-0042', '${AppRoutes.history}/TRX-0042'),
      ('Tersisa 2 bungkus', '${AppRoutes.stock}/kopi'),
      ('Pengaturan', AppRoutes.settings),
    ]) {
      final action = switch (label) {
        'Pengaturan' => find.byTooltip(label),
        'Pengeluaran' => find.widgetWithText(OutlinedButton, label),
        _ => find.descendant(of: page, matching: find.text(label)),
      };
      if (label != 'Pengaturan') {
        await tester.scrollUntilVisible(
          action,
          120,
          scrollable: find.descendant(
            of: page,
            matching: find.byType(Scrollable),
          ),
        );
      }
      await tester.tap(action);
      // Check the destination at navigation time, before its real providers
      // load content. The database override below guards all later reads.
      expect(router.routeInformationProvider.value.uri.path, route);
      if (route == AppRoutes.transaction || route == AppRoutes.reports) {
        await tester.idle();
        expect(router.routerDelegate.currentConfiguration.uri.path, route);
      }
      router.go(AppRoutes.home);
      await tester.pumpAndSettle();
    }
  });
}

Future<void> _pumpHome(
  WidgetTester tester, {
  double width = 360,
  required DashboardSummary Function() load,
  bool withRows = true,
}) async {
  await tester.binding.setSurfaceSize(Size(width, 800));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  final router = buildAppRouter(hasBusinessProfile: true);
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      retry: (_, _) => null,
      overrides: [
        appDatabaseProvider.overrideWith(
          (_) => throw StateError('Widget test does not use a database'),
        ),
        businessProfileProvider.overrideWith(
          (_) async => const BusinessProfile(
            businessName: 'Kedai Pujangga',
            businessType: 'Kedai kopi',
          ),
        ),
        dashboardSummaryProvider.overrideWith((_) async => load()),
        riwayatControllerProvider.overrideWith(() => _History(withRows)),
        stokControllerProvider.overrideWith(() => _Stock(withRows)),
      ],
      child: MaterialApp.router(theme: AppTheme.light(), routerConfig: router),
    ),
  );
  await tester.pumpAndSettle();
}

DashboardSummary _summary({bool complete = true, double commission = 0}) =>
    DashboardSummary(
      revenueToday: 1234567890123,
      transactionCountToday: 42,
      topItemName: null,
      topItemQuantity: 0,
      topPaymentMethod: null,
      marginToday: 1150000,
      marginTodayIsComplete: complete,
      commissionExpensesToday: commission,
      totalExpensesToday: 350000,
    );

class _History extends RiwayatController {
  _History(this.withRows);

  final bool withRows;

  @override
  Future<RiwayatState> build() async => RiwayatState(
    allTransactions: [
      if (withRows)
        RiwayatTransaksiSummary(
          invoiceNumber: 'TRX-0042',
          createdAt: DateTime(2026, 12, 11, 10, 45),
          totalAmount: 125000,
          paymentMethod: 'Tunai',
          itemCount: 1,
          itemNames: const ['Biji Kopi'],
        ),
    ],
  );
}

class _Stock extends StokController {
  _Stock(this.withRows);

  final bool withRows;

  @override
  Future<StokState> build() async => StokState(
    allItems: [
      if (withRows)
        StockItem(
          id: 'kopi',
          name: 'Biji Kopi',
          category: 'Bahan',
          sellingPrice: 125000,
          currentStock: 2,
          isActive: true,
          createdAt: DateTime(2026, 12, 11),
          unitLabel: 'bungkus',
        ),
    ],
  );
}
