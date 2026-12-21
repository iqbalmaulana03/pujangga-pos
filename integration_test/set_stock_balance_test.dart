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
import 'package:pujangga_pos/features/stok/presentation/widgets/stock_adjustment_sheet.dart';
import 'package:sqflite/sqflite.dart';

const _package = 'com.pujanggapos.pujangga_pos.issue101e2e';
const _product = 'Kopi Arabika Uji 101';
const _captureWithAdb = bool.fromEnvironment('PUJANGGA_SET_BALANCE_ADB');

class _TestDatabase extends AppDatabase {
  _TestDatabase(this.file);

  final String file;

  @override
  Future<String> databasePath() async => file;
}

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Android Set stok akhir saves the target and enforces policy', (
    tester,
  ) async {
    initializeAppDateFormatting();
    final cache = await getTemporaryDirectory();
    expect(cache.path, contains('/$_package/'));
    final fixture = await cache.createTemp('set-stock-balance-');
    final path = p.join(fixture.path, 'stock.sqlite');
    final source = _TestDatabase(path);
    final container = ProviderContainer(
      overrides: [appDatabaseProvider.overrideWithValue(source)],
    );
    addTearDown(() async {
      container.dispose();
      await source.reset();
      await fixture.delete(recursive: true);
    });
    final db = await source.database();
    final effective = (await db.rawQuery('PRAGMA database_list'))
        .singleWhere((row) => row['name'] == 'main');
    expect(effective['file'], path);
    expect(p.isWithin(fixture.path, effective['file']! as String), isTrue);
    if (_captureWithAdb) {
      debugPrint('E2E163_ISOLATED: dedicated package and temporary SQLite');
    }
    final now = DateTime.now().toIso8601String();
    await db.insert('business_profile', {
      'business_name': 'Toko Uji 101',
      'business_type': 'retail',
      'created_at': now,
      'updated_at': now,
    });
    final itemId = await db.insert('items', {
      'name': _product,
      'item_type': 'product',
      'sale_price': 1000,
      'stock_qty': 3,
      'unit': 'pak',
      'created_at': now,
      'updated_at': now,
    });
    final screenshots = await Directory(
      p.join(cache.path, 'issue101-screenshots'),
    ).create();

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const PujanggaPosApp(),
      ),
    );
    await tester.pumpAndSettle();
    tester.testTextInput.register();
    if (!_captureWithAdb) {
      await binding.convertFlutterSurfaceToImage();
    }

    Future<void> tap(Finder control) async {
      expect(control, findsOneWidget);
      await tester.ensureVisible(control);
      await tester.tap(control);
      await tester.pumpAndSettle();
    }

    Future<void> waitFor(Finder finder) async {
      final deadline = DateTime.now().add(const Duration(seconds: 30));
      while (finder.evaluate().isEmpty && DateTime.now().isBefore(deadline)) {
        await Future<void>.delayed(const Duration(milliseconds: 150));
        await tester.pumpAndSettle();
      }
      expect(finder, findsOneWidget);
    }

    final adjust = find.widgetWithText(FilledButton, 'Sesuaikan Stok');
    final save = find.widgetWithText(FilledButton, 'Simpan Penyesuaian');
    final sheet = find.byType(StockAdjustmentSheet);
    final fields = find.descendant(of: sheet, matching: find.byType(TextField));
    Future<void> capture(String name, {Brightness? brightness}) async {
      await tester.pumpAndSettle();
      if (!_captureWithAdb) {
        final bytes = await binding.takeScreenshot(name);
        await File(p.join(screenshots.path, '$name.png')).writeAsBytes(bytes);
        return;
      }

      if (brightness != null) {
        debugPrint('E2E163_THEME:${brightness.name}');
        final deadline = DateTime.now().add(const Duration(seconds: 45));
        while (DateTime.now().isBefore(deadline)) {
          await tester.pumpAndSettle();
          if (Theme.of(tester.element(sheet)).brightness == brightness) break;
          await Future<void>.delayed(const Duration(milliseconds: 150));
        }
        expect(Theme.of(tester.element(sheet)).brightness, brightness);
      }

      final pending = File(p.join(cache.path, 'issue163_pending_$name'));
      await pending.create();
      addTearDown(() async {
        if (await pending.exists()) await pending.delete();
      });
      debugPrint('E2E163_FRAME:$name');
      final deadline = DateTime.now().add(const Duration(seconds: 45));
      while (await pending.exists() && DateTime.now().isBefore(deadline)) {
        await Future<void>.delayed(const Duration(milliseconds: 150));
        await tester.pump();
      }
      expect(await pending.exists(), isFalse, reason: 'ADB capture $name');
    }

    final summary = find
        .ancestor(of: find.text('Stok Saat Ini'), matching: find.byType(Column))
        .first;
    Finder currentBalance(int quantity) =>
        find.descendant(of: summary, matching: find.text('$quantity pak'));

    Future<void> openItem() async {
      await tap(find.widgetWithText(NavigationDestination, 'Stok'));
      await tap(find.text(_product).last);
      expect(find.text('Detail Stok'), findsOneWidget);
    }

    Future<void> enterTarget(String target, {String? notes}) async {
      await tap(adjust);
      await tap(find.byType(DropdownButtonFormField<String>));
      await tap(find.text('Set stok akhir').last);
      expect(find.text('Stok akhir'), findsOneWidget);
      expect(find.text('pak'), findsOneWidget);
      expect(find.text('Catatan (opsional)'), findsOneWidget);
      expect(tester.widget<TextField>(fields.first).controller!.text, isEmpty);
      expect(tester.widget<FilledButton>(save).onPressed, isNull);
      expect(
        tester.widget<TextField>(fields.first).keyboardType.signed,
        isTrue,
      );
      await tester.enterText(fields.first, target);
      if (notes != null) await tester.enterText(fields.last, notes);
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
    }

    Future<void> expectPersisted(
      num balance,
      List<List<Object?>> expected,
    ) async {
      final readback = await openReadOnlyDatabase(path, singleInstance: false);
      try {
        expect((await readback.query('items')).single['stock_qty'], balance);
        final movements = await readback.query(
          'stock_movements',
          orderBy: 'id',
        );
        expect(movements.map((row) => row['item_id']), everyElement(itemId));
        expect(
          movements.map(
            (row) => [
              row['movement_type'],
              row['qty_before'],
              row['qty_after'],
              row['qty_change'],
              row['notes'],
            ],
          ),
          expected,
        );
      } finally {
        await readback.close();
      }
    }

    final expected = <List<Object?>>[];
    await openItem();
    for (final (before, target, note) in [
      (3, 7, null),
      (7, 2, null),
      (2, 0, 'Hasil stok opname'),
    ]) {
      await enterTarget('$target', notes: note == null ? null : '  $note  ');
      expect(find.text('$before → $target pak'), findsWidgets);
      if (target == 0) {
        await capture('01-pratinjau-nol', brightness: Brightness.light);
        if (_captureWithAdb) {
          final originalSheet = tester.state(sheet);
          await capture('02-pratinjau-gelap', brightness: Brightness.dark);
          expect(tester.state(sheet), same(originalSheet));
          expect(
            find.descendant(of: sheet, matching: find.text('Set stok akhir')),
            findsOneWidget,
          );
          expect(tester.widget<TextField>(fields.first).controller!.text, '0');
          expect(
            tester.widget<TextField>(fields.last).controller!.text.trim(),
            note,
          );
          expect(
            tester.widget<TextField>(fields.first).decoration!.suffixIcon,
            isNotNull,
          );
          expect(find.text('$before → 0 pak'), findsOneWidget);

          await tester.enterText(fields.first, '1,2345');
          FocusManager.instance.primaryFocus?.unfocus();
          await tester.pumpAndSettle();
          expect(find.text('Masukkan angka yang valid.'), findsOneWidget);
          expect(tester.widget<FilledButton>(save).onPressed, isNull);
          await expectPersisted(before, expected);
          await capture('03-validasi-gelap');
          await tester.enterText(fields.first, '0');
          FocusManager.instance.primaryFocus?.unfocus();
          await tester.pumpAndSettle();
          debugPrint(
            'E2E163_LIVE_THEME: same panel, unchanged balance and notes',
          );
        }
      }
      await tap(save);
      await waitFor(find.text('Penyesuaian stok berhasil disimpan.'));
      await waitFor(currentBalance(target));
      expect(sheet, findsNothing);
      expect(currentBalance(target), findsOneWidget);
      expect(find.text('$before → $target pak'), findsOneWidget);
      expected.add(['set_balance', before, target, target - before, note]);
      await expectPersisted(target, expected);
    }
    expect(find.text('Hasil stok opname'), findsOneWidget);
    expect(find.text('-2 pak'), findsOneWidget);
    await capture(_captureWithAdb ? '04-histori-nol-gelap' : '02-histori-nol');
    if (_captureWithAdb) {
      debugPrint('E2E163_PERSISTED: 2 to 0, delta -2, one entry with notes');
    }

    await enterTarget('-2');
    expect(find.text('0 → -2 pak'), findsOneWidget);
    await tap(save);
    await waitFor(find.text('Stok akhir tidak boleh negatif.'));
    expect(tester.widget<TextField>(fields.first).controller!.text, '-2');
    expect(currentBalance(0), findsOneWidget);
    await expectPersisted(0, expected);
    await capture(_captureWithAdb ? '05-minus-ditolak' : '03-minus-ditolak');
    await tap(find.byTooltip('Tutup penyesuaian stok'));

    await tap(find.byType(BackButton));
    await tap(find.byTooltip('Pengaturan'));
    final label = find.text('Izinkan Stok Minus');
    final row = find.ancestor(of: label, matching: find.byType(Row)).first;
    final toggle = find.descendant(of: row, matching: find.byType(Switch));
    expect(tester.widget<Switch>(toggle).value, isFalse);
    await tap(toggle);
    expect((await db.query('app_settings')).single['stock_allow_negative'], 1);
    await tap(find.widgetWithIcon(IconButton, Icons.arrow_back));
    await openItem();

    await enterTarget('-2', notes: 'Koreksi minus');
    expect(find.text('0 → -2 pak'), findsOneWidget);
    await tap(save);
    await waitFor(find.text('Penyesuaian stok berhasil disimpan.'));
    await waitFor(currentBalance(-2));
    expect(sheet, findsNothing);
    expect(currentBalance(-2), findsOneWidget);
    expect(find.text('0 → -2 pak'), findsOneWidget);
    expect(find.text('Koreksi minus'), findsOneWidget);
    expected.add(['set_balance', 0, -2, -2, 'Koreksi minus']);
    await expectPersisted(-2, expected);
    await capture(
      _captureWithAdb ? '06-minus-tersimpan' : '04-minus-tersimpan',
    );
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  });
}
