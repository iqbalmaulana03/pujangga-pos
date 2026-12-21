import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:pujangga_pos/app/app.dart';
import 'package:pujangga_pos/app/theme/app_theme.dart';
import 'package:pujangga_pos/core/database/app_database.dart';
import 'package:pujangga_pos/core/services/app_startup_service.dart';
import 'package:pujangga_pos/core/utils/app_date_formatting.dart';

const _package = 'com.pujanggapos.pujangga_pos.issue164e2e';
const _barcode = '1234567890128';

class _TestDatabase extends AppDatabase {
  _TestDatabase(this.file);

  final String file;

  @override
  Future<String> databasePath() async => file;
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Android barcode stock follows theme and persists one addition', (
    tester,
  ) async {
    initializeAppDateFormatting();
    final cache = await getTemporaryDirectory();
    expect(p.split(cache.path), contains(_package));
    expect(
      tester.view.physicalSize.width / tester.view.devicePixelRatio,
      closeTo(360, 0.01),
    );
    final directory = await cache.createTemp('issue164-db-');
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
    expect(main['file'], database.file);
    expect(p.isWithin(directory.path, main['file']! as String), isTrue);
    debugPrint('E2E164_ISOLATED: dedicated package, temporary SQLite, 360 dp');

    final now = DateTime.now().toIso8601String();
    final timestamps = {'created_at': now, 'updated_at': now};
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
      'category_id': category,
      'name': 'Kopi Arabika Uji',
      'sku': 'SKU-164',
      'barcode': _barcode,
      'item_type': 'product',
      'unit': 'pak',
      'sale_price': 65000,
      'stock_qty': 3,
      ...timestamps,
    });

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const PujanggaPosApp(),
      ),
    );
    await tester.pumpAndSettle();

    final dialog = find.byType(AlertDialog);
    final field = find.descendant(of: dialog, matching: find.byType(TextField));
    final editor = find.descendant(
      of: field,
      matching: find.byType(EditableText),
    );
    final scanner = find.byType(MobileScanner);

    Future<void> tap(Finder finder) async {
      await tester.ensureVisible(finder);
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    Future<void> waitFor(bool Function() condition) async {
      final deadline = DateTime.now().add(const Duration(seconds: 35));
      while (!condition() && DateTime.now().isBefore(deadline)) {
        await Future<void>.delayed(const Duration(milliseconds: 150));
        await tester.pump(const Duration(milliseconds: 150));
      }
      expect(condition(), isTrue);
    }

    Future<void> openScanner() async {
      await tap(find.text('Pindai Barcode untuk Tambah Stok'));
      await waitFor(() {
        return scanner.evaluate().isNotEmpty &&
            tester.widget<MobileScanner>(scanner).controller!.value.isRunning;
      });
    }

    Future<void> scan(String barcode, Finder outcome) async {
      await openScanner();
      // Exercise the native scanner route and pass deterministic decoded data
      // into its callback. Optical decoding is outside this test's scope.
      tester.widget<MobileScanner>(scanner).onDetect!(
        BarcodeCapture(barcodes: [Barcode(rawValue: barcode)]),
      );
      await waitFor(() => outcome.evaluate().isNotEmpty);
      await tester.pumpAndSettle();
      expect(scanner, findsNothing);
    }

    Future<void> capture(String name, {Brightness? brightness}) async {
      if (brightness != null) {
        debugPrint('E2E164_THEME:${brightness.name}');
        final expectedSurface = brightness == Brightness.dark
            ? AppTheme.dark().colorScheme.surface
            : AppTheme.light().colorScheme.surface;
        await waitFor(() {
          return Theme.of(tester.element(dialog)).brightness == brightness &&
              tester.widget<AlertDialog>(dialog).backgroundColor ==
                  expectedSurface;
        });
      }
      await tester.pumpAndSettle();
      await tester.pump(const Duration(milliseconds: 300));
      final pending = File(p.join(cache.path, 'issue164_pending_$name'));
      await pending.create();
      addTearDown(() async {
        if (await pending.exists()) await pending.delete();
      });
      debugPrint('E2E164_FRAME:$name');
      final deadline = DateTime.now().add(const Duration(seconds: 35));
      while (await pending.exists() && DateTime.now().isBefore(deadline)) {
        await Future<void>.delayed(const Duration(milliseconds: 150));
        await tester.pump();
      }
      expect(await pending.exists(), isFalse);
    }

    await tap(find.widgetWithText(NavigationDestination, 'Stok'));
    await scan(_barcode, dialog);
    expect(
      find.text('Bahan Baku • SKU-164 • Stok saat ini: 3 pak'),
      findsOneWidget,
    );
    expect(tester.widget<TextField>(field).decoration!.suffixText, 'pak');
    await tester.enterText(field, '2,5');
    final focus = tester.widget<EditableText>(editor).focusNode;
    await capture('01-dialog-light', brightness: Brightness.light);
    await capture('02-dialog-dark', brightness: Brightness.dark);
    expect(tester.widget<EditableText>(editor).controller.text, '2,5');
    expect(tester.widget<EditableText>(editor).focusNode, same(focus));
    expect(focus.hasFocus, isTrue);
    await tap(find.widgetWithText(FilledButton, 'Tambah'));
    expect(dialog, findsNothing);
    await waitFor(() => find.text('5,5 pak').evaluate().isNotEmpty);
    await capture('03-stock-updated');

    final warning = find.text(
      'Barcode 9999999999999 belum terdaftar di katalog.',
    );
    await scan('9999999999999', warning);
    expect(dialog, findsNothing);
    await capture('04-unknown-barcode');

    await scan(_barcode, dialog);
    await tester.enterText(field, '9');
    await tap(find.widgetWithText(OutlinedButton, 'Batal'));
    expect(dialog, findsNothing);
    await openScanner();
    await tap(find.byType(BackButton));
    expect(scanner, findsNothing);
    expect(dialog, findsNothing);

    final storedItem = (await db.query(
      'items',
      where: 'id = ?',
      whereArgs: [item],
    )).single;
    final movement = (await db.query('stock_movements')).single;
    expect(storedItem['stock_qty'], 5.5);
    expect(movement['item_id'], item);
    expect(movement['movement_type'], 'manual_add');
    expect(movement['qty_before'], 3);
    expect(movement['qty_change'], 2.5);
    expect(movement['qty_after'], 5.5);
    expect(tester.takeException(), isNull);
    debugPrint(
      'E2E164_RESULT: 3 + 2.5 = 5.5; one SQLite movement; unknown and cancel did not write',
    );
  });
}
