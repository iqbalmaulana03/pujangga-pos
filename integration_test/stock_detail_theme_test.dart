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
import 'package:pujangga_pos/features/stok/presentation/pages/detail_stok_page.dart';
import 'package:pujangga_pos/features/stok/presentation/pages/stok_page.dart';
import 'package:pujangga_pos/features/stok/presentation/widgets/stock_adjustment_sheet.dart';

const _package = 'com.pujanggapos.pujangga_pos.issue160e2e';

class _TestDatabase extends AppDatabase {
  _TestDatabase(this.file);

  final String file;

  @override
  Future<String> databasePath() async => file;
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'Android changes theme in open stock detail and saves adjustment',
    (tester) async {
      initializeAppDateFormatting();
      final cache = await getTemporaryDirectory();
      expect(p.split(cache.path), contains(_package));
      final directory = await cache.createTemp('issue160-db-');
      final database = _TestDatabase(p.join(directory.path, 'isolated.sqlite'));
      final container = ProviderContainer(
        retry: (_, _) => null,
        overrides: [appDatabaseProvider.overrideWithValue(database)],
      );
      addTearDown(() async {
        container.dispose();
        await database.reset();
        await directory.delete(recursive: true);
      });
      final db = await database.database();
      final main = (await db.rawQuery('PRAGMA database_list'))
          .singleWhere((row) => row['name'] == 'main');
      expect(main['file'], await database.databasePath());
      expect(p.isWithin(directory.path, main['file']! as String), isTrue);
      expect(
        tester.view.physicalSize.width / tester.view.devicePixelRatio,
        360,
      );
      debugPrint(
        'E2E160_ISOLATED: dedicated package, temporary SQLite, 360 dp',
      );

      final timestamps = {
        'created_at': '2026-05-14T14:20:00',
        'updated_at': '2026-05-14T14:20:00',
      };
      await db.insert('business_profile', {
        'business_name': 'Kedai Uji Stok',
        'business_type': 'retail',
        ...timestamps,
      });
      final category = await db.insert('categories', {
        'name': 'Bahan Baku',
        'item_type': 'product',
        ...timestamps,
      });
      final item = await db.insert('items', {
        'name': 'Kopi Arabika',
        'sku': 'SKU-014',
        'category_id': category,
        'unit': 'pak',
        'stock_qty': 3,
        'sale_price': 65000,
        'harga_modal': 40000,
        'item_type': 'product',
        ...timestamps,
      });
      await db.insert('stock_movements', {
        'item_id': item,
        'movement_type': 'manual_add',
        'qty_change': 4,
        'qty_before': 1,
        'qty_after': 5,
        'reference_type': 'adjustment',
        'notes': 'Restok pemasok',
        'created_at': '2026-05-12T09:15:00',
      });
      await db.insert('stock_movements', {
        'item_id': item,
        'movement_type': 'sale',
        'qty_change': -2,
        'qty_before': 5,
        'qty_after': 3,
        'reference_type': 'transaction',
        'reference_id': 1042,
        'created_at': timestamps['created_at'],
      });

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const PujanggaPosApp(),
        ),
      );
      await tester.pumpAndSettle();
      final detail = find.byType(DetailStokPage);
      final adjust = find.widgetWithText(FilledButton, 'Sesuaikan Stok');

      Future<void> tap(Finder finder) async {
        expect(finder, findsOneWidget);
        await tester.ensureVisible(finder);
        await tester.tap(finder);
        await tester.pumpAndSettle();
      }

      Future<void> frame(String name, Brightness brightness) async {
        debugPrint('E2E160_THEME:${brightness.name}');
        final deadline = DateTime.now().add(const Duration(seconds: 45));
        while (DateTime.now().isBefore(deadline)) {
          await tester.pumpAndSettle();
          if (Theme.of(tester.element(detail)).brightness == brightness) break;
          await Future<void>.delayed(const Duration(milliseconds: 150));
        }
        expect(Theme.of(tester.element(detail)).brightness, brightness);
        final pending = File(p.join(cache.path, 'issue160_pending_$name'));
        await pending.create();
        addTearDown(() async {
          if (await pending.exists()) await pending.delete();
        });
        debugPrint('E2E160_FRAME:$name');
        final captureDeadline = DateTime.now().add(const Duration(seconds: 45));
        while (await pending.exists() &&
            DateTime.now().isBefore(captureDeadline)) {
          await Future<void>.delayed(const Duration(milliseconds: 150));
          await tester.pump();
        }
        expect(await pending.exists(), isFalse, reason: 'ADB capture $name');
      }

      await tap(find.widgetWithText(NavigationDestination, 'Stok'));
      final itemName = find.text('Kopi Arabika').last;
      await tap(itemName);
      final detailElement = tester.element(detail);
      for (final (name, brightness) in [
        ('01-detail-light', Brightness.light),
        ('02-detail-dark', Brightness.dark),
        ('03-detail-light-restored', Brightness.light),
      ]) {
        await frame(name, brightness);
        expect(tester.element(detail), same(detailElement));
        expect(adjust, findsOneWidget);
        for (final label in [
          'Kopi Arabika',
          'Bahan Baku • SKU-014',
          '3 pak',
          'Stok Menipis',
          'Harga Jual',
          'Histori Pergerakan',
          'Penjualan',
          '-2 pak',
          '14 Mei 2026, 14:20',
          '5 → 3 pak',
          'Transaksi #1042',
          'Tambah stok manual',
          '+4 pak',
          '12 Mei 2026, 09:15',
          '1 → 5 pak',
          'Restok pemasok',
        ]) {
          expect(find.text(label), findsOneWidget);
        }
        final negative = tester.widget<Text>(find.text('-2 pak')).style!.color;
        final positive = tester.widget<Text>(find.text('+4 pak')).style!.color;
        expect(negative, isNotNull);
        expect(positive, isNotNull);
        expect(negative, isNot(positive));
      }
      debugPrint(
        'E2E160_LIVE_THEME: same route, signed movements and metadata',
      );

      await tap(adjust);
      final sheet = find.byType(StockAdjustmentSheet);
      final fields = find.descendant(
        of: sheet,
        matching: find.byType(TextField),
      );
      await tester.enterText(fields.first, '2');
      await tester.enterText(fields.last, 'Penyesuaian uji ADB');
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
      await tap(find.widgetWithText(FilledButton, 'Simpan Penyesuaian'));
      expect(sheet, findsNothing);
      expect(find.text('Penyesuaian uji ADB'), findsOneWidget);
      expect(find.text('+2 pak'), findsOneWidget);
      expect(find.text('5 pak'), findsOneWidget);

      final balance = await db.query(
        'items',
        where: 'id = ?',
        whereArgs: [item],
      );
      expect(balance.single['stock_qty'], 5);
      final persisted = await db.query(
        'stock_movements',
        where: 'item_id = ? AND notes = ?',
        whereArgs: [item, 'Penyesuaian uji ADB'],
      );
      expect(persisted.single['movement_type'], 'manual_add');
      expect(persisted.single['qty_before'], 3);
      expect(persisted.single['qty_after'], 5);
      expect(persisted.single['qty_change'], 2);
      await frame('04-adjustment-dark', Brightness.dark);
      debugPrint('E2E160_PERSISTED: adjustment +2, balance 3 to 5, one row');

      await tap(find.byType(BackButton));
      expect(find.byType(StokPage), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
