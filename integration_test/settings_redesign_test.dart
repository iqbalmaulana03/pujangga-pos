import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';
import 'package:pujangga_pos/app/app.dart';
import 'package:pujangga_pos/core/database/app_database.dart';
import 'package:pujangga_pos/core/services/app_startup_service.dart';
import 'package:pujangga_pos/core/utils/app_date_formatting.dart';
import 'package:pujangga_pos/features/pengaturan/presentation/pages/pengaturan_page.dart';
import 'package:pujangga_pos/features/transaksi/presentation/pages/transaksi_berhasil_page.dart';
import 'package:sqflite/sqflite.dart';

const _package = 'com.pujanggapos.pujangga_pos.issue103e2e';
const _product = 'Kopi Uji 103';

class _DisposableDatabase extends AppDatabase {
  _DisposableDatabase(this.file);

  final String file;

  @override
  Future<String> databasePath() async => file;
}

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Pengaturan perangkat dan pajak checkout tersimpan di SQLite', (
    tester,
  ) async {
    initializeAppDateFormatting();
    final cache = await getTemporaryDirectory();
    expect(cache.path, contains('/$_package/'));
    final fixture = await cache.createTemp('settings-');
    final file = path.join(fixture.path, 'active.sqlite');
    final database = _DisposableDatabase(file);
    final container = ProviderContainer(
      overrides: [appDatabaseProvider.overrideWithValue(database)],
    );
    addTearDown(() async {
      container.dispose();
      await database.reset();
      await fixture.delete(recursive: true);
    });
    final db = await database.database();
    expect(
      (await db.rawQuery('PRAGMA database_list'))
          .singleWhere((row) => row['name'] == 'main')['file'],
      file,
    );
    debugPrint('E2E_ISOLATION: $file');
    final now = DateTime.now().toIso8601String();
    await db.insert('business_profile', {
      'business_name': 'Kedai Uji 103',
      'business_type': 'Kedai Kopi',
      'created_at': now,
      'updated_at': now,
    });
    await db.insert('items', {
      'name': _product,
      'item_type': 'product',
      'sale_price': 10000,
      'stock_qty': 5,
      'unit': 'pcs',
      'created_at': now,
      'updated_at': now,
    });

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const PujanggaPosApp(),
      ),
    );
    await tester.pumpAndSettle();
    final expectedSizes = const [Size(360, 640), Size(390, 844)];
    Size viewport() => tester.view.physicalSize / tester.view.devicePixelRatio;
    final viewportDeadline = DateTime.now().add(const Duration(seconds: 15));
    while (!expectedSizes.contains(viewport()) &&
        DateTime.now().isBefore(viewportDeadline)) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    final size = viewport();
    expect(size, isIn(expectedSizes));
    final sizeLabel = '${size.width.toInt()}x${size.height.toInt()}';
    tester.testTextInput.register();
    await binding.convertFlutterSurfaceToImage();
    final evidence = await Directory(path.join(cache.path, 'issue103-evidence'))
        .create();

    Future<void> screenshot(String name) async {
      await tester.pumpAndSettle();
      final label = '$sizeLabel-$name';
      await File(path.join(evidence.path, '$label.png'))
          .writeAsBytes(await binding.takeScreenshot(label));
    }

    Future<void> tap(Finder target) async {
      expect(target, findsOneWidget);
      await tester.ensureVisible(target);
      await tester.pumpAndSettle();
      await tester.tap(target);
      await tester.pumpAndSettle();
    }

    final settings = find.byType(PengaturanPage);
    final appBar = find.descendant(of: settings, matching: find.byType(AppBar));
    final scrollable = find.descendant(
      of: settings,
      matching: find.byType(Scrollable),
    );
    Future<void> showSetting(String label, double delta) async {
      await tester.scrollUntilVisible(
        find.text(label),
        delta,
        scrollable: scrollable,
      );
      await tester.pumpAndSettle();
      await Scrollable.ensureVisible(
        tester.element(find.text(label)),
        alignment: .5,
      );
      await tester.pumpAndSettle();
    }

    await tap(find.byTooltip('Pengaturan'));
    expect(find.text('Kedai Uji 103'), findsOneWidget);
    expect(find.byType(NavigationDestination), findsNothing);
    final appBarPosition = tester.getTopLeft(appBar);
    await screenshot('atas');
    await showSetting('Ekspor Laporan Penjualan (CSV)', 180);
    expect(
      find.text('Ekspor Laporan Penjualan (CSV)').hitTestable(),
      findsOneWidget,
    );
    await showSetting('Versi Aplikasi', 180);
    final info = await tester.runAsync(PackageInfo.fromPlatform);
    final installedVersion = 'v${info!.version}+${info.buildNumber}';
    expect(find.text(installedVersion).hitTestable(), findsOneWidget);
    expect(tester.getTopLeft(appBar), appBarPosition);
    expect(find.byType(BackButton).hitTestable(), findsOneWidget);
    await screenshot('bawah');

    const aboutTitle = 'Tentang Pujangga-POS';
    await showSetting(aboutTitle, -140);
    final aboutRow = find.text(aboutTitle);
    final aboutRowPosition = tester.getTopLeft(aboutRow);
    await tester.tap(aboutRow);
    await tester.pumpAndSettle();
    final aboutDialog = find.byType(Dialog);
    for (final label in [
      aboutTitle,
      'Pujangga-POS',
      installedVersion,
      '© 2026 Advanced Agentic Coding Team.',
      'Tutup',
    ]) {
      expect(
        find
            .descendant(of: aboutDialog, matching: find.text(label))
            .hitTestable(),
        findsOneWidget,
      );
    }
    expect(tester.takeException(), isNull);
    await screenshot('tentang');

    await tap(find.text('Tutup'));
    expect(aboutDialog, findsNothing);
    expect(aboutRow.hitTestable(), findsOneWidget);
    expect(tester.getTopLeft(aboutRow), aboutRowPosition);
    await screenshot('setelah-tutup');
    debugPrint(
      'ABOUT_E2E_PASS: $sizeLabel, $installedVersion, scroll preserved',
    );

    await showSetting('Reset Data Aplikasi', -140);
    await tap(find.text('Reset Data Aplikasi'));
    expect(find.text('Reset Data Aplikasi?'), findsOneWidget);
    await tap(find.text('Batal'));
    expect(await db.query('business_profile'), hasLength(1));
    expect(await db.query('items'), hasLength(1));

    await showSetting('Pulihkan Data', -140);
    await tap(find.text('Pulihkan Data'));
    expect(find.text('Pilih File Cadangan'), findsOneWidget);
    await tap(find.text('Cadangan Pemulihan'));
    expect(find.text('Belum ada cadangan sebelum restore.'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    await showSetting('Pajak Default', -150);
    await tap(find.text('Pajak Default'));
    await tester.enterText(find.byType(TextFormField), '11,25');
    await tap(find.text('Simpan'));
    expect(find.text('11.25%'), findsOneWidget);

    await tap(find.byType(BackButton));
    await tap(find.widgetWithText(NavigationDestination, 'Transaksi'));
    await tap(find.text(_product));
    // The add-to-cart Snackbar can overlap the Keranjang button.
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    await tap(find.text('Keranjang'));
    await tap(find.text('QRIS'));
    expect(find.text('Pajak (11,25%)'), findsOneWidget);
    final pay = find.widgetWithText(FilledButton, 'Proses Pembayaran');
    expect(tester.widget<FilledButton>(pay).onPressed, isNotNull);
    await tap(pay);
    final receipt = find.byType(TransaksiBerhasilPage);
    final deadline = DateTime.now().add(const Duration(seconds: 40));
    while (receipt.evaluate().isEmpty && DateTime.now().isBefore(deadline)) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    expect(receipt, findsOneWidget);

    final readback = await openReadOnlyDatabase(file, singleInstance: false);
    try {
      expect(
        (await readback.query('app_settings')).single['default_tax_percent'],
        11.25,
      );
      final sale = (await readback.query('sales_transactions')).single;
      expect(sale['tax_amount'], 1125);
      expect(sale['total_amount'], 11125);
      expect(await readback.rawQuery('PRAGMA foreign_key_check'), isEmpty);
    } finally {
      await readback.close();
    }
    debugPrint('E2E_PASS: $sizeLabel, reset canceled, tax=1125 total=11125');
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
