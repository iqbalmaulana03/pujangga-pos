import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:pujangga_pos/app/app.dart';
import 'package:pujangga_pos/core/database/app_database.dart';
import 'package:pujangga_pos/core/services/app_startup_service.dart';
import 'package:pujangga_pos/core/utils/app_date_formatting.dart';
import 'package:pujangga_pos/features/katalog/presentation/pages/create_catalog_item_page.dart';
import 'package:pujangga_pos/features/stok/presentation/controllers/stok_controller.dart';
import 'package:pujangga_pos/features/stok/presentation/pages/stok_page.dart';
import 'package:pujangga_pos/features/stok/presentation/stock_style.dart';

const _package = 'com.pujanggapos.pujangga_pos.issue159e2e';

class _TestDatabase extends AppDatabase {
  _TestDatabase(this.file);

  final String file;

  @override
  Future<String> databasePath() async => file;
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Android stock list follows the live system theme', (
    tester,
  ) async {
    initializeAppDateFormatting();
    final cache = await getTemporaryDirectory();
    expect(
      p.split(cache.path),
      contains(_package),
      reason: 'Build with PUJANGGA_STOCK_THEME_E2E=1.',
    );
    expect(
      tester.view.physicalSize.width / tester.view.devicePixelRatio,
      closeTo(360, 0.01),
    );
    final directory = await cache.createTemp('issue159-db-');
    final database = _TestDatabase(p.join(directory.path, 'isolated.sqlite'));
    final container = ProviderContainer(
      retry: (_, _) => null,
      overrides: [appDatabaseProvider.overrideWithValue(database)],
    );
    addTearDown(() async {
      container.dispose();
      await database.reset();
      await directory.delete();
    });

    final db = await database.database();
    final main = (await db.rawQuery('PRAGMA database_list'))
        .singleWhere((row) => row['name'] == 'main');
    expect(main['file'], await database.databasePath());
    expect(p.isWithin(directory.path, main['file']! as String), isTrue);
    debugPrint('E2E159_ISOLATED: dedicated package, temporary SQLite, 360 dp');
    final now = DateTime.now().toIso8601String();
    final timestamps = {'created_at': now, 'updated_at': now};
    await db.insert('business_profile', {
      'business_name': 'Kedai Uji Stok',
      'business_type': 'retail',
      ...timestamps,
    });

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const PujanggaPosApp(),
      ),
    );
    await tester.pumpAndSettle();

    final stock = find.byType(StokPage);
    final search = find.descendant(of: stock, matching: find.byType(TextField));
    final empty = find.text('Belum ada barang di katalog');
    final noResults = find.text('Tidak ada barang yang cocok');
    final add = find.widgetWithText(FilledButton, 'Tambah Item');
    final body = find.text('Daftar Stok Barang');

    Future<void> tap(Finder finder) async {
      expect(finder, findsOneWidget);
      await tester.ensureVisible(finder);
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    Future<void> frame(String name, Brightness brightness) async {
      final deadline = DateTime.now().add(const Duration(seconds: 45));
      debugPrint('E2E159_THEME:${brightness.name}');
      while (DateTime.now().isBefore(deadline)) {
        await tester.pumpAndSettle();
        if (Theme.of(tester.element(stock)).brightness == brightness) break;
        await Future<void>.delayed(const Duration(milliseconds: 150));
      }
      expect(Theme.of(tester.element(stock)).brightness, brightness);

      // The host captures the Android surface using ADB, then removes the marker.
      final pending = File(p.join(cache.path, 'issue159_pending_$name'));
      await pending.create();
      addTearDown(() async {
        if (await pending.exists()) await pending.delete();
      });
      debugPrint('E2E159_FRAME:$name');
      final captureDeadline = DateTime.now().add(const Duration(seconds: 45));
      while (await pending.exists() &&
          DateTime.now().isBefore(captureDeadline)) {
        await Future<void>.delayed(const Duration(milliseconds: 150));
        await tester.pump();
      }
      expect(await pending.exists(), isFalse, reason: 'ADB capture $name');
    }

    await tap(find.widgetWithText(NavigationDestination, 'Stok'));
    expect(empty, findsOneWidget);
    expect(find.text('0'), findsNWidgets(3));
    expect(find.text('Perlu Perhatian'), findsNothing);
    await frame('01-empty-light', Brightness.light);
    await frame('02-empty-dark', Brightness.dark);
    await tap(add);
    expect(find.byType(CreateCatalogItemPage), findsOneWidget);
    await tap(find.byTooltip('Kembali'));

    final ingredients = await db.insert('categories', {
      'name': 'Bahan Baku',
      'item_type': 'product',
      ...timestamps,
    });
    final drinks = await db.insert('categories', {
      'name': 'Minuman',
      'item_type': 'product',
      ...timestamps,
    });
    for (final (name, sku, category, unit, quantity, price) in [
      ('Kopi Arabika', 'SKU-014', ingredients, 'pak', 3, 65000),
      ('Susu UHT', 'SKU-008', drinks, 'kotak', 0, 18000),
      ('Gula Aren', 'SKU-021', ingredients, 'pak', 12, 24000),
    ]) {
      await db.insert('items', {
        'name': name,
        'sku': sku,
        'category_id': category,
        'unit': unit,
        'stock_qty': quantity,
        'sale_price': price,
        'harga_modal': price / 2,
        'item_type': 'product',
        ...timestamps,
      });
    }
    container.invalidate(stokControllerProvider);
    await tester.pumpAndSettle();
    final scroll = find
        .descendant(of: stock, matching: find.byType(Scrollable))
        .first;
    for (final label in ['Stok Habis', 'Stok Menipis', 'Tersedia']) {
      final badge = find.widgetWithText(StockBadge, label);
      await tester.scrollUntilVisible(badge, 80, scrollable: scroll);
      expect(badge, findsOneWidget);
    }
    await tester.ensureVisible(search);
    await tester.pumpAndSettle();
    expect(find.text('3 barang'), findsOneWidget);
    expect(find.text('Perlu Perhatian'), findsOneWidget);
    await frame('03-stock-dark', Brightness.dark);
    await frame('04-stock-light', Brightness.light);

    for (final query in ['arabika', 'bahan baku', 'SKU-014']) {
      await tester.enterText(search, query);
      await tester.pumpAndSettle();
      expect(
        find.text(query == 'bahan baku' ? '2 barang' : '1 barang'),
        findsOneWidget,
      );
      expect(find.text('Susu UHT'), findsNothing);
    }
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    final category = find.widgetWithText(ChoiceChip, 'Bahan Baku');
    await tap(category);
    final stockElement = tester.element(stock);
    for (final (name, brightness) in [
      ('05-filter-dark', Brightness.dark),
      ('06-filter-light', Brightness.light),
    ]) {
      await frame(name, brightness);
      expect(tester.element(stock), same(stockElement));
      expect(tester.widget<TextField>(search).controller!.text, 'SKU-014');
      expect(tester.widget<ChoiceChip>(category).selected, isTrue);
      expect(find.text('1 barang'), findsOneWidget);
    }

    await tap(find.widgetWithText(ChoiceChip, 'Minuman'));
    expect(noResults, findsOneWidget);
    expect(add, findsNothing);
    await frame('07-no-results-dark', Brightness.dark);
    await frame('08-no-results-light', Brightness.light);
    expect(noResults, findsOneWidget);
    await tap(category);
    expect(tester.widget<TextField>(search).controller!.text, 'SKU-014');
    expect(find.text('1 barang'), findsOneWidget);
    final lowBadge = find.widgetWithText(StockBadge, 'Stok Menipis');
    await tester.scrollUntilVisible(lowBadge, 80, scrollable: scroll);
    expect(lowBadge, findsOneWidget);
    debugPrint(
      'E2E159_FILTER: name, category, SKU, live theme, and no results',
    );

    // Rename only in the disposable database to make the real stock query fail.
    await db.execute(
      'ALTER TABLE sales_transaction_items RENAME TO issue159_sales_items',
    );
    container.invalidate(stokControllerProvider);
    await tester.pumpAndSettle();
    final error = find.text('Gagal memuat data stok');
    expect(error, findsOneWidget);
    await frame('09-error-light', Brightness.light);
    await frame('10-error-dark', Brightness.dark);
    await db.execute(
      'ALTER TABLE issue159_sales_items RENAME TO sales_transaction_items',
    );
    await tap(find.widgetWithText(TextButton, 'Coba lagi'));
    expect(error, findsNothing);
    expect(body, findsOneWidget);
    await tester.scrollUntilVisible(lowBadge, 80, scrollable: scroll);
    expect(lowBadge, findsOneWidget);
    expect(
      (await db.query('items', orderBy: 'id')).map((row) => row['stock_qty']),
      orderedEquals([3, 0, 12]),
    );
    await frame('11-retry-dark', Brightness.dark);
    debugPrint(
      'E2E159_RETRY: real SQLite failure, retry, unchanged stock rows',
    );
    expect(tester.takeException(), isNull);
  });
}
