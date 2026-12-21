import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pujangga_pos/app/router/app_router.dart';
import 'package:pujangga_pos/app/theme/app_theme.dart';
import 'package:pujangga_pos/core/errors/app_exception.dart';
import 'package:pujangga_pos/core/services/app_startup_service.dart';
import 'package:pujangga_pos/features/katalog/presentation/controllers/katalog_controller.dart';
import 'package:pujangga_pos/features/katalog/presentation/models/katalog_state.dart';
import 'package:pujangga_pos/features/katalog/presentation/pages/create_catalog_item_page.dart';
import 'package:pujangga_pos/features/pengaturan/domain/entities/app_settings.dart';
import 'package:pujangga_pos/features/pengaturan/presentation/controllers/pengaturan_settings_controller.dart';
import 'package:pujangga_pos/features/setup_usaha/domain/entities/business_profile.dart';
import 'package:pujangga_pos/features/stok/domain/entities/stock_adjustment_request.dart';
import 'package:pujangga_pos/features/stok/domain/entities/stock_item.dart';
import 'package:pujangga_pos/features/stok/domain/entities/stock_movement.dart';
import 'package:pujangga_pos/features/stok/domain/repositories/stock_repository.dart';
import 'package:pujangga_pos/features/stok/presentation/controllers/stok_controller.dart';
import 'package:pujangga_pos/features/stok/presentation/stock_style.dart';
import 'package:pujangga_pos/features/stok/presentation/widgets/stock_adjustment_sheet.dart';

void main() {
  testWidgets('menampilkan ringkasan dan status stok pada 360 dp', (
    tester,
  ) async {
    await _pumpStock(
      tester,
      items: [
        _item('1', 'Kopi Arabika', 5, sku: 'SKU-014'),
        _item(
          '2',
          'Gula Aren dengan nama kemasan yang panjang',
          12,
          unit: 'bungkus kemasan besar',
        ),
        _item('3', 'Susu UHT', 0),
        _item('4', 'Teh Hitam', -1),
      ],
    );

    expect(find.text('Kedai Pujangga'), findsOneWidget);
    expect(find.byIcon(Icons.storefront_outlined), findsOneWidget);
    expect(find.byIcon(Icons.settings_outlined), findsOneWidget);
    final navigation = tester.widget<NavigationBar>(find.byType(NavigationBar));
    expect(navigation.selectedIndex, 3);
    expect(
      navigation.destinations.cast<NavigationDestination>().map(
        (item) => item.label,
      ),
      ['Beranda', 'Katalog', 'Transaksi', 'Stok', 'Laporan'],
    );
    expect(find.text('Pindai Barcode untuk Tambah Stok'), findsOneWidget);
    expect(find.text('1 item'), findsOneWidget);
    expect(find.text('4 barang'), findsOneWidget);
    final metricTop = tester.getTopLeft(find.text('4')).dy;
    expect(tester.getTopLeft(find.text('1')).dy, metricTop);
    expect(tester.getTopLeft(find.text('2')).dy, metricTop);
    expect(find.text('Sisa stok: 5 pak • Bahan Baku'), findsOneWidget);
    expect(find.text('Sisa stok: 0 pak • Bahan Baku'), findsNothing);
    expect(find.text('-1 pak'), findsOneWidget);
    final available = find.widgetWithText(StockBadge, 'Tersedia');
    await tester.scrollUntilVisible(
      available,
      100,
      scrollable: find.byType(Scrollable).first,
    );
    expect(
      tester.widget<StockBadge>(available).foreground,
      const Color(0xFF14613E),
    );
    expect(find.text('12 bungkus kemasan besar'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'menyaring nama, kategori dan SKU serta mempertahankan pesan tanpa hasil',
    (tester) async {
      await _pumpStock(
        tester,
        items: [
          _item('1', 'Kopi Arabika', 12, sku: 'SKU-014'),
          _item('2', 'Susu UHT', 18, category: 'Minuman'),
        ],
      );

      final search = find.byType(TextField);
      for (final query in ['arabika', 'bahan baku', 'SKU-014']) {
        await tester.enterText(search, query);
        await tester.pumpAndSettle();
        expect(find.text('Kopi Arabika'), findsOneWidget);
        expect(find.text('Susu UHT'), findsNothing);
      }

      final category = find.widgetWithText(ChoiceChip, 'Minuman');
      await tester.ensureVisible(category);
      await tester.tap(category);
      await tester.pumpAndSettle();
      expect(find.text('Tidak ada barang yang cocok'), findsOneWidget);
      expect(find.text('Tambah Item'), findsNothing);

      await tester.enterText(search, '');
      await tester.pumpAndSettle();
      expect(find.text('Susu UHT'), findsOneWidget);
      expect(find.text('Kopi Arabika'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('daftar kosong membuka form tambah item yang sudah ada', (
    tester,
  ) async {
    await _pumpStock(tester);

    expect(find.text('Belum ada barang di katalog'), findsOneWidget);
    expect(find.text('Perlu Perhatian'), findsNothing);
    expect(find.text('Tidak ada barang yang cocok'), findsNothing);
    await tester.tap(find.text('Tambah Item'));
    await tester.pumpAndSettle();
    expect(find.byType(CreateCatalogItemPage), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'detail menampilkan sumber pergerakan dan kembali ke hasil filter',
    (tester) async {
      final product = _item('1', 'Kopi Arabika', 3, sku: 'SKU-014');
      await _pumpStock(
        tester,
        items: [product, _item('2', 'Susu UHT', 12)],
        movements: [
          _movement(3, 'sale', 'transaction', 5, 3, referenceId: 1042),
          _movement(
            2,
            'manual_add',
            'adjustment',
            1,
            5,
            notes: 'Restok pemasok',
          ),
          _movement(1, 'stock_in', 'initial_stock', 0, 1),
        ],
      );

      await tester.enterText(find.byType(TextField), 'SKU-014');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Kopi Arabika').last);
      await tester.pumpAndSettle();

      expect(find.text('Detail Stok'), findsOneWidget);
      expect(find.byType(NavigationBar), findsNothing);
      expect(find.text('Aktif'), findsOneWidget);
      expect(find.text('Harga Jual'), findsOneWidget);
      expect(find.text('Histori Pergerakan'), findsOneWidget);
      expect(find.text('Penjualan'), findsOneWidget);
      expect(find.text('-2 pak'), findsOneWidget);
      expect(find.text('5 → 3 pak'), findsOneWidget);
      expect(find.text('Transaksi #1042'), findsOneWidget);
      expect(find.text('Tambah stok manual'), findsOneWidget);
      expect(find.text('+4 pak'), findsOneWidget);
      expect(find.text('Restok pemasok'), findsOneWidget);
      expect(find.text('Stok awal katalog'), findsOneWidget);
      expect(find.text('3 Mei 2026, 14:20'), findsOneWidget);

      await tester.tap(find.text('Sesuaikan Stok'));
      await tester.pumpAndSettle();
      expect(find.text('Jenis penyesuaian'), findsOneWidget);
      expect(find.text('Simpan Penyesuaian'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Simpan Penyesuaian'), findsNothing);
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();

      expect(find.byType(NavigationBar), findsOneWidget);
      expect(
        tester.widget<TextField>(find.byType(TextField)).controller!.text,
        'SKU-014',
      );
      expect(tester.testTextInput.isVisible, isFalse);
      expect(find.text('Susu UHT'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'panel tambah stok memvalidasi jumlah dan memperbarui pratinjau',
    (tester) async {
      final repository = _AdjustmentRepository(_item('1', 'Kopi Arabika', 3));
      await _openAdjustment(tester, repository);

      final sheet = find.byType(StockAdjustmentSheet);
      final quantity = find
          .descendant(of: sheet, matching: find.byType(TextField))
          .first;
      final save = find.widgetWithText(FilledButton, 'Simpan Penyesuaian');
      expect(tester.getSize(sheet).width, 360);
      expect(find.text('Stok saat ini: 3 pak'), findsOneWidget);
      expect(find.text('Tambah stok'), findsOneWidget);
      expect(find.text('pak'), findsOneWidget);
      expect(find.text('Catatan (opsional)'), findsOneWidget);
      expect(tester.widget<FilledButton>(save).onPressed, isNull);
      expect(find.text('Stok setelah penyesuaian'), findsNothing);
      expect(find.text('Masukkan angka yang valid.'), findsNothing);

      for (final (input, error) in [
        ('0', 'Jumlah harus lebih dari 0.'),
        ('-4', 'Masukkan angka yang valid.'),
        ('abc', 'Masukkan angka yang valid.'),
        ('1,0001', 'Masukkan angka yang valid.'),
        ('999999999999999', 'Angka melampaui batas presisi yang aman.'),
        ('', 'Masukkan angka yang valid.'),
      ]) {
        await tester.enterText(quantity, input);
        await tester.pump();
        expect(find.text(error), findsOneWidget);
        expect(tester.widget<FilledButton>(save).onPressed, isNull);
        expect(find.text('Stok setelah penyesuaian'), findsNothing);
      }

      for (final (input, preview) in [
        ('0,125', '3 → 3,125 pak'),
        ('0.125', '3 → 3,125 pak'),
        ('4', '3 → 7 pak'),
      ]) {
        await tester.enterText(quantity, input);
        await tester.pump();
        expect(find.text(preview), findsOneWidget);
        expect(tester.widget<FilledButton>(save).onPressed, isNotNull);
      }
      expect(tester.getTopRight(find.text('3 → 7 pak')).dx, greaterThan(310));

      await tester.tap(find.text('Tambah stok'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Kurangi stok').last);
      await tester.pumpAndSettle();
      expect(find.text('Kurangi stok'), findsOneWidget);
      expect(find.text('Stok setelah penyesuaian'), findsOneWidget);
      expect(tester.widget<FilledButton>(save).onPressed, isNull);

      await tester.tap(find.text('Kurangi stok'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Set stok akhir').last);
      await tester.pumpAndSettle();
      await tester.enterText(quantity, '0');
      await tester.pump();
      expect(find.text('Stok akhir'), findsOneWidget);
      expect(tester.widget<FilledButton>(save).onPressed, isNotNull);
      expect(repository.requests, isEmpty);
    },
  );

  for (final initialBrightness in Brightness.values) {
    testWidgets('panel tambah stok mengikuti tema dari $initialBrightness', (
      tester,
    ) async {
      final dispatcher = tester.binding.platformDispatcher;
      dispatcher.platformBrightnessTestValue = initialBrightness;
      addTearDown(dispatcher.clearPlatformBrightnessTestValue);

      final repository = _AdjustmentRepository(_item('1', 'Kopi Arabika', 3));
      await _openAdjustment(tester, repository);

      final sheet = find.byType(StockAdjustmentSheet);
      final sheetState = tester.state(sheet);
      final preview = find.text('3 → 7 pak');
      final save = await _fillAdjustment(tester);
      final noteEditable = find.descendant(
        of: _adjustmentFields.last,
        matching: find.byType(EditableText),
      );

      for (final brightness in [
        initialBrightness,
        initialBrightness == Brightness.dark
            ? Brightness.light
            : Brightness.dark,
        initialBrightness,
      ]) {
        dispatcher.platformBrightnessTestValue = brightness;
        await tester.pumpAndSettle();

        final dark = brightness == Brightness.dark;
        final theme = Theme.of(tester.element(sheet));
        final sheetMaterial = find.ancestor(
          of: sheet,
          matching: find.byType(Material),
        );
        expect(tester.state(sheet), same(sheetState));
        expect(theme.brightness, brightness);
        expect(
          tester.widget<Material>(sheetMaterial.first).color,
          dark ? const Color(0xFF19232E) : Colors.white,
        );
        expect(
          tester.widget<ModalBarrier>(find.byType(ModalBarrier).last).color,
          Colors.black.withValues(alpha: dark ? 0.65 : 0.54),
        );

        final quantity = tester.widget<TextField>(_adjustmentFields.first);
        final decoration = quantity.decoration!.applyDefaults(
          theme.inputDecorationTheme,
        );
        expect(decoration.filled, dark);
        expect(
          decoration.enabledBorder!.borderSide.color,
          dark ? const Color(0xFF6B8095) : const Color(0xFFC8D0D4),
        );
        if (dark) expect(decoration.fillColor, const Color(0xFF202D3A));
        expect(quantity.controller!.text, '4');
        final note = tester.widget<EditableText>(noteEditable);
        expect(note.controller.text, '  Restok pemasok  ');
        expect(note.focusNode.hasFocus, isTrue);
        expect(
          tester.widget<Text>(preview).style!.color,
          dark ? const Color(0xFFEDF3F9) : StockStyle.ink,
        );
        final buttonMaterial = tester.widget<Material>(
          find.descendant(of: save, matching: find.byType(Material)),
        );
        expect(
          buttonMaterial.color,
          dark ? const Color(0xFF9BB9FF) : StockStyle.primary,
        );
        expect(
          buttonMaterial.textStyle!.color,
          dark ? const Color(0xFF102343) : Colors.white,
        );
      }
      expect(repository.requests, isEmpty);
      await tester.tap(save);
      await tester.pumpAndSettle();

      expect(repository.requests, hasLength(1));
      expect(sheet, findsNothing);
      expect(find.text('7 pak'), findsOneWidget);
      expect(find.text('Tambah stok manual'), findsOneWidget);
      expect(preview, findsOneWidget);
      expect(find.text('Restok pemasok'), findsOneWidget);
    });
  }

  for (final initialBrightness in Brightness.values) {
    testWidgets('panel kurangi stok mengikuti tema dari $initialBrightness', (
      tester,
    ) async {
      final dispatcher = tester.binding.platformDispatcher;
      dispatcher.platformBrightnessTestValue = initialBrightness;
      addTearDown(dispatcher.clearPlatformBrightnessTestValue);

      final repository = _AdjustmentRepository(_item('1', 'Kopi Arabika', 3));
      await _openReduction(tester, repository);
      final sheet = find.byType(StockAdjustmentSheet);
      final sheetState = tester.state(sheet);
      final quantity = _adjustmentFields.first;
      final note = find.descendant(
        of: _adjustmentFields.last,
        matching: find.byType(EditableText),
      );
      final save = await _fillAdjustment(
        tester,
        quantity: '5',
        note: 'Kemasan rusak',
      );
      const error = 'Jumlah melebihi stok yang tersedia (3 pak).';

      for (final brightness in [
        initialBrightness,
        initialBrightness == Brightness.dark
            ? Brightness.light
            : Brightness.dark,
        initialBrightness,
      ]) {
        dispatcher.platformBrightnessTestValue = brightness;
        await tester.pumpAndSettle();

        expect(tester.state(sheet), same(sheetState));
        expect(Theme.of(tester.element(sheet)).brightness, brightness);
        expect(find.text('Kurangi stok'), findsOneWidget);
        expect(tester.widget<TextField>(quantity).controller!.text, '5');
        expect(
          tester.widget<EditableText>(note).controller.text,
          'Kemasan rusak',
        );
        expect(tester.widget<EditableText>(note).focusNode.hasFocus, isTrue);
        expect(find.text(error), findsOneWidget);
        expect(find.text('—'), findsOneWidget);
        expect(tester.widget<FilledButton>(save).onPressed, isNull);

        if (brightness == Brightness.dark) {
          final decoration = tester.widget<TextField>(quantity).decoration!;
          const errorColor = Color(0xFFFFB4C0);
          expect(decoration.errorStyle!.color, errorColor);
          expect(decoration.errorBorder!.borderSide.color, errorColor);
          expect(decoration.focusedErrorBorder!.borderSide.color, errorColor);
          final button = tester.widget<Material>(
            find.descendant(of: save, matching: find.byType(Material)),
          );
          expect(button.color, const Color(0xFF303B48));
          expect(button.textStyle!.color, const Color(0xFFCFD9E5));
        }
      }
      expect(repository.requests, isEmpty);
      expect(repository.movements, isEmpty);

      await tester.enterText(quantity, '1');
      await tester.pumpAndSettle();
      final preview = find.text('3 → 2 pak');
      expect(preview, findsOneWidget);
      expect(find.text(error), findsNothing);
      if (initialBrightness == Brightness.dark) {
        final summary = tester.widget<Container>(
          find.ancestor(of: preview, matching: find.byType(Container)).first,
        );
        expect(
          (summary.decoration! as BoxDecoration).border,
          Border.all(color: const Color(0xFF354454)),
        );
      }
      expect(tester.widget<FilledButton>(save).onPressed, isNotNull);
      await tester.ensureVisible(save);
      await tester.tap(save);
      await tester.pumpAndSettle();

      expect(repository.requests.single.adjustmentType, 'manual_reduce');
      expect(repository.movements.single.quantityChange, -1);
      expect(sheet, findsNothing);
      expect(find.text('2 pak'), findsOneWidget);
      expect(find.text('Kurangi stok manual'), findsOneWidget);
      expect(preview, findsOneWidget);
      expect(find.text('Kemasan rusak'), findsOneWidget);
    });
  }

  testWidgets('kurangi stok memvalidasi jumlah dan batas stok', (tester) async {
    final repository = _AdjustmentRepository(_item('1', 'Kopi Arabika', 3));
    await _openReduction(tester, repository);
    final quantity = _adjustmentFields.first;
    final save = find.widgetWithText(FilledButton, 'Simpan Penyesuaian');

    for (final input in ['', '0', '-1', '1,0001', '999999999999999', '5']) {
      await tester.enterText(quantity, input);
      await tester.pump();
      expect(find.text('—'), findsOneWidget);
      expect(tester.widget<FilledButton>(save).onPressed, isNull);
    }
    expect(
      find.text('Jumlah melebihi stok yang tersedia (3 pak).'),
      findsOneWidget,
    );
    expect(repository.requests, isEmpty);

    for (final (input, result) in [
      ('1', '3 → 2 pak'),
      ('3', '3 → 0 pak'),
      ('0,125', '3 → 2,875 pak'),
    ]) {
      await tester.enterText(quantity, input);
      await tester.pump();
      expect(find.text(result), findsOneWidget);
      expect(tester.widget<FilledButton>(save).onPressed, isNotNull);
      expect(
        find.text('Jumlah melebihi stok yang tersedia (3 pak).'),
        findsNothing,
      );
    }
  });

  testWidgets('kurangi stok menyimpan saldo minus dengan satu pengiriman', (
    tester,
  ) async {
    final dispatcher = tester.binding.platformDispatcher;
    dispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(dispatcher.clearPlatformBrightnessTestValue);
    final repository = _AdjustmentRepository(_item('1', 'Kopi Arabika', 3));
    final write = Completer<void>();
    repository.pendingWrite = write.future;
    await _openReduction(tester, repository, allowNegative: true);
    final save = await _fillAdjustment(
      tester,
      quantity: '5',
      note: '  Kemasan rusak  ',
    );

    expect(find.text('3 → -2 pak'), findsOneWidget);
    await tester.tap(save);
    await tester.tap(save);
    await tester.pump();
    expect(find.text('Menyimpan...'), findsOneWidget);
    final request = repository.requests.single;
    expect(request.adjustmentType, 'manual_reduce');
    expect(request.quantity, 5);
    expect(request.notes, 'Kemasan rusak');

    write.complete();
    await tester.pumpAndSettle();
    expect(find.byType(StockAdjustmentSheet), findsNothing);
    expect(repository.movements.single.quantityChange, -5);
    expect(find.text('Kurangi stok manual'), findsOneWidget);
    expect(find.text('3 → -2 pak'), findsOneWidget);
    expect(find.text('Kemasan rusak'), findsOneWidget);
  });

  testWidgets(
    'penolakan simpan kurangi stok mempertahankan jumlah dan catatan',
    (tester) async {
      final repository = _AdjustmentRepository(_item('1', 'Kopi Arabika', 3));
      final write = Completer<void>();
      repository.pendingWrite = write.future;
      await _openReduction(tester, repository);
      final save = await _fillAdjustment(
        tester,
        quantity: '1',
        note: 'Kemasan rusak',
      );

      await tester.tap(save);
      await tester.pump();
      write.completeError(
        const AppException(
          'validation_error',
          'Stok akhir tidak boleh negatif.',
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Stok akhir tidak boleh negatif.'), findsOneWidget);
      expect(
        tester.widget<TextField>(_adjustmentFields.first).controller!.text,
        '1',
      );
      expect(
        tester.widget<TextField>(_adjustmentFields.last).controller!.text,
        'Kemasan rusak',
      );
      expect(find.text('3 → 2 pak'), findsOneWidget);
      expect(repository.movements, isEmpty);
    },
  );

  testWidgets('satu pengiriman memperbarui Detail Stok dan histori', (
    tester,
  ) async {
    final repository = _AdjustmentRepository(_item('1', 'Kopi Arabika', 3));
    final write = Completer<void>();
    repository.pendingWrite = write.future;
    await _openAdjustment(tester, repository);
    final save = await _fillAdjustment(tester);

    await tester.tap(save);
    await tester.tap(save);
    await tester.pumpAndSettle();

    expect(repository.requests, hasLength(1));
    final request = repository.requests.single;
    expect(request.itemId, '1');
    expect(request.adjustmentType, 'manual_add');
    expect(request.quantity, 4);
    expect(request.notes, 'Restok pemasok');
    expect(find.text('Menyimpan...'), findsOneWidget);
    expect(
      tester
          .widget<IconButton>(find.widgetWithIcon(IconButton, Icons.close))
          .onPressed,
      isNull,
    );
    expect(
      tester
          .widgetList<TextField>(find.byType(TextField))
          .every((field) => !field.enabled!),
      isTrue,
    );
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(StockAdjustmentSheet), findsOneWidget);

    write.complete();
    await tester.pumpAndSettle();

    expect(find.byType(StockAdjustmentSheet), findsNothing);
    expect(find.text('7 pak'), findsOneWidget);
    expect(find.text('Tambah stok manual'), findsOneWidget);
    expect(find.text('3 → 7 pak'), findsOneWidget);
    expect(find.text('Restok pemasok'), findsOneWidget);
    expect(find.text('Penyesuaian stok berhasil disimpan.'), findsOneWidget);
  });

  testWidgets('kegagalan simpan mempertahankan isian untuk percobaan ulang', (
    tester,
  ) async {
    final repository = _AdjustmentRepository(_item('1', 'Kopi Arabika', 3));
    final write = Completer<void>();
    repository.pendingWrite = write.future;
    await _openAdjustment(tester, repository);
    final save = await _fillAdjustment(tester);

    await tester.tap(save);
    await tester.pump();
    write.completeError(
      const AppException('test_failure', 'Stok gagal disimpan.'),
    );
    await tester.pumpAndSettle();

    expect(find.byType(StockAdjustmentSheet), findsOneWidget);
    expect(find.text('Stok gagal disimpan.'), findsOneWidget);
    expect(find.text('4'), findsOneWidget);
    expect(find.text('  Restok pemasok  '), findsOneWidget);
    expect(find.text('3 → 7 pak'), findsOneWidget);
    expect(tester.widget<FilledButton>(save).onPressed, isNotNull);
    expect(repository.movements, isEmpty);

    repository.pendingWrite = null;
    await tester.ensureVisible(save);
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(find.byType(StockAdjustmentSheet), findsNothing);
    expect(repository.requests, hasLength(2));
    expect(repository.movements, hasLength(1));
  });

  for (final initialBrightness in Brightness.values) {
    testWidgets('panel Set stok akhir mengikuti tema dari $initialBrightness', (
      tester,
    ) async {
      final dispatcher = tester.binding.platformDispatcher;
      dispatcher.platformBrightnessTestValue = initialBrightness;
      addTearDown(dispatcher.clearPlatformBrightnessTestValue);

      final repository = _AdjustmentRepository(_item('1', 'Kopi Arabika', 3));
      await _openAdjustment(tester, repository);
      await _selectSetBalance(tester);
      final sheet = find.byType(StockAdjustmentSheet);
      final sheetState = tester.state(sheet);
      final fields = _adjustmentFields;
      final preview = find.text('3 → 0 pak');
      final save = await _fillAdjustment(
        tester,
        quantity: '0',
        note: 'Hasil stok opname',
      );

      for (final brightness in [
        initialBrightness,
        initialBrightness == Brightness.dark
            ? Brightness.light
            : Brightness.dark,
      ]) {
        dispatcher.platformBrightnessTestValue = brightness;
        await tester.pumpAndSettle();

        final theme = Theme.of(tester.element(sheet));
        final dark = brightness == Brightness.dark;
        final field = tester.widget<TextField>(fields.first);
        final decoration = field.decoration!.applyDefaults(
          theme.inputDecorationTheme,
        );
        expect(theme.brightness, brightness);
        expect(tester.state(sheet), same(sheetState));
        expect(find.text('Set stok akhir'), findsOneWidget);
        expect(field.controller!.text, '0');
        expect(
          tester.widget<TextField>(fields.last).controller!.text,
          'Hasil stok opname',
        );
        expect(decoration.filled, dark);
        if (dark) {
          expect(decoration.fillColor, const Color(0xFF202D3A));
          expect(
            decoration.focusedBorder!.borderSide.color,
            const Color(0xFF9BB9FF),
          );
          expect(
            find.descendant(of: fields.first, matching: find.text('pak')),
            findsOneWidget,
          );
        } else {
          expect(decoration.suffixIcon, isNull);
        }
        expect(find.text('pak'), findsOneWidget);
        expect(
          tester.widget<Text>(preview).style!.color,
          dark ? const Color(0xFFEDF3F9) : StockStyle.ink,
        );
        final button = tester.widget<Material>(
          find.descendant(of: save, matching: find.byType(Material)),
        );
        expect(
          button.color,
          dark ? const Color(0xFF9BB9FF) : StockStyle.primary,
        );
      }

      expect(repository.requests, isEmpty);
    });
  }

  testWidgets(
    'Set stok akhir menampilkan saldo tujuan dan menyimpan nol sekali',
    (tester) async {
      final dispatcher = tester.binding.platformDispatcher;
      dispatcher.platformBrightnessTestValue = Brightness.dark;
      addTearDown(dispatcher.clearPlatformBrightnessTestValue);
      final repository = _AdjustmentRepository(_item('1', 'Kopi Arabika', 3));
      final write = Completer<void>();
      addTearDown(() {
        if (!write.isCompleted) write.complete();
      });
      repository.pendingWrite = write.future;
      await _openAdjustment(tester, repository);
      final fields = find.descendant(
        of: find.byType(StockAdjustmentSheet),
        matching: find.byType(TextField),
      );
      await tester.enterText(fields.first, '4');
      await _selectSetBalance(tester);

      final save = find.widgetWithText(FilledButton, 'Simpan Penyesuaian');
      expect(find.text('Stok akhir'), findsOneWidget);
      expect(find.text('pak'), findsOneWidget);
      expect(find.text('Catatan (opsional)'), findsOneWidget);
      expect(find.text('Stok setelah penyesuaian'), findsOneWidget);
      expect(find.text('3 → —'), findsOneWidget);
      expect(tester.widget<FilledButton>(save).onPressed, isNull);

      await tester.enterText(fields.first, '1,2345');
      await tester.pumpAndSettle();
      expect(find.text('Masukkan angka yang valid.'), findsOneWidget);
      expect(find.text('3 → —'), findsOneWidget);
      expect(tester.widget<FilledButton>(save).onPressed, isNull);
      expect(repository.requests, isEmpty);
      final invalidField = tester.widget<TextField>(fields.first);
      expect(
        invalidField.decoration!.errorStyle!.color,
        const Color(0xFFFFB4C0),
      );

      await tester.enterText(fields.first, '4');
      await tester.pumpAndSettle();
      expect(find.text('3 → 4 pak'), findsOneWidget);
      await tester.enterText(fields.first, '1,25');
      await tester.pumpAndSettle();
      expect(find.text('3 → 1,25 pak'), findsOneWidget);
      await tester.enterText(fields.first, '0');
      await tester.enterText(fields.last, '  Hasil stok opname  ');
      await tester.pumpAndSettle();
      expect(find.text('3 → 0 pak'), findsOneWidget);

      await tester.ensureVisible(save);
      await tester.tap(save);
      await tester.tap(save);
      await tester.pumpAndSettle();
      dispatcher.platformBrightnessTestValue = Brightness.light;
      await tester.pumpAndSettle();
      expect(find.text('Menyimpan...'), findsOneWidget);
      expect(repository.requests, hasLength(1));
      final request = repository.requests.single;
      expect(request.itemId, '1');
      expect(request.adjustmentType, 'set_balance');
      expect(request.quantity, 0);
      expect(request.notes, 'Hasil stok opname');

      write.complete();
      await tester.pumpAndSettle();
      expect(find.byType(StockAdjustmentSheet), findsNothing);
      expect(find.text('0 pak'), findsOneWidget);
      expect(find.text('Set stok akhir'), findsOneWidget);
      expect(find.text('3 → 0 pak'), findsOneWidget);
      expect(find.text('-3 pak'), findsOneWidget);
      expect(find.text('Hasil stok opname'), findsOneWidget);
      expect(repository.movements, hasLength(1));
    },
  );

  testWidgets('penolakan stok akhir negatif mempertahankan isian', (
    tester,
  ) async {
    final repository = _AdjustmentRepository(_item('1', 'Kopi Arabika', 3));
    final write = Completer<void>();
    addTearDown(() {
      if (!write.isCompleted) write.complete();
    });
    repository.pendingWrite = write.future;
    await _openAdjustment(tester, repository);
    await _selectSetBalance(tester);
    final fields = find.descendant(
      of: find.byType(StockAdjustmentSheet),
      matching: find.byType(TextField),
    );
    await tester.enterText(fields.first, '-2');
    await tester.enterText(fields.last, '  ');
    await tester.pumpAndSettle();
    expect(find.text('3 → -2 pak'), findsOneWidget);

    final save = find.widgetWithText(FilledButton, 'Simpan Penyesuaian');
    await tester.ensureVisible(save);
    await tester.tap(save);
    await tester.pump();
    write.completeError(
      const AppException('validation_error', 'Stok akhir tidak boleh negatif.'),
    );
    await tester.pumpAndSettle();

    expect(repository.requests.single.quantity, -2);
    expect(repository.requests.single.notes, isNull);
    expect(repository.movements, isEmpty);
    expect(find.text('Stok akhir tidak boleh negatif.'), findsOneWidget);
    expect(tester.widget<TextField>(fields.first).controller!.text, '-2');
    expect(tester.widget<TextField>(fields.last).controller!.text, '  ');
    expect(find.text('3 → -2 pak'), findsOneWidget);
    expect(tester.widget<FilledButton>(save).onPressed, isNotNull);
  });
}

Future<void> _selectSetBalance(WidgetTester tester) async {
  await tester.tap(find.byType(DropdownButtonFormField<String>));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Set stok akhir').last);
  await tester.pumpAndSettle();
}

Future<void> _openAdjustment(
  WidgetTester tester,
  StockRepository repository, {
  bool allowNegative = false,
}) async {
  await _pumpStock(
    tester,
    repository: repository,
    allowNegative: allowNegative,
  );
  await tester.tap(find.text('Kopi Arabika').last);
  await tester.pumpAndSettle();
  await tester.tap(find.text('Sesuaikan Stok'));
  await tester.pumpAndSettle();
}

Future<void> _openReduction(
  WidgetTester tester,
  StockRepository repository, {
  bool allowNegative = false,
}) async {
  await _openAdjustment(tester, repository, allowNegative: allowNegative);
  await tester.tap(find.text('Tambah stok'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Kurangi stok').last);
  await tester.pumpAndSettle();
}

Finder get _adjustmentFields => find.descendant(
  of: find.byType(StockAdjustmentSheet),
  matching: find.byType(TextField),
);

Future<Finder> _fillAdjustment(
  WidgetTester tester, {
  String quantity = '4',
  String note = '  Restok pemasok  ',
}) async {
  await tester.enterText(_adjustmentFields.first, quantity);
  await tester.enterText(_adjustmentFields.last, note);
  await tester.pumpAndSettle();
  final save = find.widgetWithText(FilledButton, 'Simpan Penyesuaian');
  await tester.ensureVisible(save);
  return save;
}

Future<void> _pumpStock(
  WidgetTester tester, {
  List<StockItem> items = const [],
  List<StockMovement> movements = const [],
  StockRepository? repository,
  bool allowNegative = false,
}) async {
  await tester.binding.setSurfaceSize(const Size(360, 800));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  final router = buildAppRouter(hasBusinessProfile: true);
  router.go(AppRoutes.stock);
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      retry: (_, _) => null,
      overrides: [
        appDatabaseProvider.overrideWith(
          (_) => throw StateError('Widget test must never open SQLite'),
        ),
        businessProfileProvider.overrideWith(
          (_) async => const BusinessProfile(
            businessName: 'Kedai Pujangga',
            businessType: 'Kedai kopi',
          ),
        ),
        stockRepositoryProvider.overrideWithValue(
          repository ?? _StockRepository(items, movements),
        ),
        appSettingsProvider.overrideWith(
          (_) async => AppSettings(
            currencyCode: 'IDR',
            currencySymbol: 'Rp',
            defaultTaxPercent: 0,
            stockAllowNegative: allowNegative,
            autoPrintReceipt: true,
          ),
        ),
        katalogControllerProvider.overrideWith(_EmptyCatalog.new),
      ],
      child: MaterialApp.router(
        theme: AppTheme.light().copyWith(platform: TargetPlatform.android),
        darkTheme: AppTheme.dark().copyWith(platform: TargetPlatform.android),
        routerConfig: router,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

StockItem _item(
  String id,
  String name,
  double quantity, {
  String category = 'Bahan Baku',
  String? sku,
  String unit = 'pak',
}) => StockItem(
  id: id,
  name: name,
  category: category,
  currentStock: quantity,
  sellingPrice: 65000,
  costPrice: 40000,
  unitLabel: unit,
  sku: sku,
  isActive: true,
  createdAt: DateTime(2026, 5, 1),
);

StockMovement _movement(
  int id,
  String type,
  String source,
  double before,
  double after, {
  int? referenceId,
  String? notes,
}) => StockMovement(
  id: id,
  itemId: '1',
  itemName: 'Kopi Arabika',
  movementType: type,
  quantityChange: after - before,
  quantityBefore: before,
  quantityAfter: after,
  referenceType: source,
  referenceId: referenceId,
  notes: notes,
  createdAt: DateTime(2026, 5, id, 14, 20),
);

class _EmptyCatalog extends KatalogController {
  @override
  Future<KatalogState> build() async => const KatalogState();
}

class _StockRepository implements StockRepository {
  const _StockRepository(this.items, this.movements);

  final List<StockItem> items;
  final List<StockMovement> movements;

  @override
  Future<List<StockItem>> getStockItems() async => items;

  @override
  Future<StockItem?> getStockItemById(String itemId) async =>
      items.where((item) => item.id == itemId).firstOrNull;

  @override
  Future<List<StockMovement>> getStockMovements(String itemId) async =>
      movements.where((movement) => movement.itemId == itemId).toList();

  @override
  Future<void> adjustStock(StockAdjustmentRequest request) async {
    throw UnsupportedError('This test repository is read-only');
  }
}

class _AdjustmentRepository extends _StockRepository {
  _AdjustmentRepository(StockItem item) : super([item], []);

  Future<void>? pendingWrite;
  final requests = <StockAdjustmentRequest>[];

  @override
  Future<void> adjustStock(StockAdjustmentRequest request) async {
    requests.add(request);
    await pendingWrite;
    final item = items.single;
    final after = switch (request.adjustmentType) {
      'manual_add' => item.currentStock + request.quantity,
      'manual_reduce' => item.currentStock - request.quantity,
      'set_balance' => request.quantity,
      _ => throw ArgumentError.value(request.adjustmentType),
    };
    items[0] = _item(item.id, item.name, after);
    movements.add(
      _movement(
        1,
        request.adjustmentType,
        'adjustment',
        item.currentStock,
        after,
        notes: request.notes,
      ),
    );
  }
}
