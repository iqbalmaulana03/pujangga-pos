import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:pujangga_pos/app/router/app_router.dart';
import 'package:pujangga_pos/app/theme/app_semantic_colors.dart';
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
import 'package:pujangga_pos/features/stok/presentation/pages/detail_stok_page.dart';
import 'package:pujangga_pos/features/stok/presentation/stock_style.dart';
import 'package:pujangga_pos/features/stok/presentation/widgets/stock_adjustment_sheet.dart';

void main() {
  testWidgets('dialog barcode mengikuti tema dan menyimpan jumlah desimal', (
    tester,
  ) async {
    final platform = tester.binding.platformDispatcher;
    platform.platformBrightnessTestValue = Brightness.light;
    addTearDown(platform.clearPlatformBrightnessTestValue);
    final repository = _AdjustmentRepository(
      _item('1', 'Kopi Arabika', 3, sku: 'SKU-014', barcode: '12345'),
    );
    _mockStockScanner(tester);
    await _pumpStock(tester, repository: repository);
    await _openStockScanner(tester);
    await _scanStockBarcode(tester, '12345');

    final dialog = find.byType(AlertDialog);
    final field = find.descendant(of: dialog, matching: find.byType(TextField));
    final editor = find.descendant(
      of: field,
      matching: find.byType(EditableText),
    );
    final confirm = find.widgetWithText(FilledButton, 'Tambah');
    const stockLabel = 'Bahan Baku • SKU-014 • Stok saat ini: 3 pak';
    final name = find.descendant(
      of: dialog,
      matching: find.text('Kopi Arabika'),
    );
    final controller = tester.widget<EditableText>(editor).controller;
    final focus = tester.widget<EditableText>(editor).focusNode;
    expect(controller.text, isEmpty);
    for (final quantity in ['', '0', '1,2345']) {
      await tester.enterText(field, quantity);
      await tester.tap(confirm);
      await tester.pumpAndSettle();
      expect(dialog, findsOneWidget);
      expect(repository.requests, isEmpty);
    }

    await tester.enterText(field, '2,5');
    tester.view.viewInsets = FakeViewPadding(
      bottom: 420 * tester.view.devicePixelRatio,
    );
    addTearDown(tester.view.resetViewInsets);
    for (final theme in [AppTheme.light(), AppTheme.dark(), AppTheme.light()]) {
      platform.platformBrightnessTestValue = theme.brightness;
      await tester.pumpAndSettle();
      final colors = theme.colorScheme;
      expect(
        tester.widget<AlertDialog>(dialog).backgroundColor,
        colors.surface,
      );
      expect(find.text(stockLabel), findsOneWidget);
      expect(find.text('Jumlah Tambah'), findsOneWidget);
      final input = tester.widget<TextField>(field);
      expect(input.decoration!.suffixText, 'pak');
      _expectStockContrast(
        tester.widget<Text>(name).style!.color!,
        colors.surface,
      );
      _expectStockContrast(colors.onSurfaceVariant, colors.surface);
      _expectStockContrast(
        input.style!.color!,
        theme.inputDecorationTheme.fillColor!,
      );
      _expectStockContrast(colors.onPrimary, colors.primary);
      expect(tester.widget<EditableText>(editor).controller, same(controller));
      expect(tester.widget<EditableText>(editor).focusNode, same(focus));
      expect(focus.hasFocus, isTrue);
      expect(controller.text, '2,5');
      expect(tester.takeException(), isNull);
    }

    await tester.tap(confirm);
    await tester.pumpAndSettle();
    expect(dialog, findsNothing);
    final request = repository.requests.single;
    expect(request.itemId, '1');
    expect(request.adjustmentType, 'manual_add');
    expect(request.quantity, 2.5);
    expect(request.notes, 'Tambah stok melalui pemindaian barcode');
    expect(find.text('Stok Kopi Arabika bertambah 2,5.'), findsOneWidget);
  });

  testWidgets('barcode tidak dikenal dan pembatalan tidak menulis stok', (
    tester,
  ) async {
    final platform = tester.binding.platformDispatcher;
    platform.platformBrightnessTestValue = Brightness.dark;
    addTearDown(platform.clearPlatformBrightnessTestValue);
    final repository = _AdjustmentRepository(
      _item('1', 'Kopi Arabika', 3, barcode: '12345', unit: null),
    );
    _mockStockScanner(tester);
    await _pumpStock(tester, repository: repository);
    final dialog = find.byType(AlertDialog);

    await _openStockScanner(tester);
    await _scanStockBarcode(tester, '99999');
    expect(dialog, findsNothing);
    expect(
      find.text('Barcode 99999 belum terdaftar di katalog.'),
      findsOneWidget,
    );

    await _openStockScanner(tester);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(dialog, findsNothing);

    await _openStockScanner(tester);
    await _scanStockBarcode(tester, '12345');
    expect(find.text('Bahan Baku • Stok saat ini: 3'), findsOneWidget);
    final field = find.descendant(of: dialog, matching: find.byType(TextField));
    expect(tester.widget<TextField>(field).decoration!.suffixText, isNull);
    await tester.enterText(field, '2');
    await tester.tap(find.widgetWithText(OutlinedButton, 'Batal'));
    await tester.pumpAndSettle();
    expect(dialog, findsNothing);

    await _openStockScanner(tester);
    await _scanStockBarcode(tester, '12345');
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(dialog, findsNothing);
    expect(repository.requests, isEmpty);
  });

  testWidgets('tema sistem memperbarui daftar dan mempertahankan filter', (
    tester,
  ) async {
    final platform = tester.binding.platformDispatcher;
    addTearDown(platform.clearPlatformBrightnessTestValue);
    platform.platformBrightnessTestValue = Brightness.light;
    await _pumpStock(
      tester,
      items: [
        _item('1', 'Kopi Arabika', 3, sku: 'SKU-014'),
        _item('2', 'Susu UHT', 0, category: 'Minuman'),
        _item('3', 'Gula Aren', 12),
      ],
    );
    final search = find.byType(TextField);
    final stockTab = find.byType(NavigationBar);

    for (final theme in [AppTheme.light(), AppTheme.dark()]) {
      platform.platformBrightnessTestValue = theme.brightness;
      await tester.pumpAndSettle();
      final field = tester.widget<TextField>(search);
      final dark = theme.brightness == Brightness.dark;
      expect(
        field.decoration!.fillColor,
        dark ? theme.colorScheme.surfaceContainerHighest : Colors.white,
      );
      _expectStockContrast(
        field.decoration!.hintStyle!.color!,
        field.decoration!.fillColor!,
      );
      final colors = theme.extension<AppSemanticColors>()!;
      for (final (label, pair) in [
        ('Stok Menipis', colors.warning),
        ('Stok Habis', colors.danger),
        ('Tersedia', colors.success),
      ]) {
        final badge = find.widgetWithText(StockBadge, label);
        await tester.scrollUntilVisible(
          badge,
          100,
          scrollable: find.byType(Scrollable).first,
        );
        final widget = tester.widget<StockBadge>(badge);
        _expectStockContrast(widget.foreground, widget.background);
        if (dark) {
          expect(widget.foreground, pair.foreground);
          expect(widget.background, pair.background);
        }
      }
      await tester.ensureVisible(search);
    }

    platform.platformBrightnessTestValue = Brightness.light;
    await tester.pumpAndSettle();
    final category = find.widgetWithText(ChoiceChip, 'Bahan Baku');
    await tester.enterText(search, 'SKU-014');
    await tester.tap(category);
    await tester.pumpAndSettle();
    for (final theme in [AppTheme.dark(), AppTheme.light()]) {
      platform.platformBrightnessTestValue = theme.brightness;
      await tester.pumpAndSettle();
      final field = tester.widget<TextField>(search);
      final chip = tester.widget<ChoiceChip>(category);
      expect(field.controller!.text, 'SKU-014');
      expect(Theme.of(tester.element(search)).brightness, theme.brightness);
      expect(tester.widget<NavigationBar>(stockTab).selectedIndex, 3);
      expect(chip.selected, isTrue);
      _expectStockContrast(chip.labelStyle!.color!, chip.selectedColor!);
      expect(find.text('1 barang'), findsOneWidget);
      expect(find.text('Gula Aren'), findsNothing);
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('daftar kosong mengikuti tema dan tetap menawarkan tambah item', (
    tester,
  ) async {
    final platform = tester.binding.platformDispatcher;
    addTearDown(platform.clearPlatformBrightnessTestValue);
    platform.platformBrightnessTestValue = Brightness.dark;
    await _pumpStock(tester);

    for (final brightness in [Brightness.dark, Brightness.light]) {
      platform.platformBrightnessTestValue = brightness;
      await tester.pumpAndSettle();
      final title = find.text('Belum ada barang di katalog');
      final action = find.widgetWithText(FilledButton, 'Tambah Item');
      expect(title, findsOneWidget);
      expect(Theme.of(tester.element(title)).brightness, brightness);
      expect(find.text('0'), findsNWidgets(3));
      expect(find.text('Perlu Perhatian'), findsNothing);
      final style = tester.widget<FilledButton>(action).style!;
      _expectStockContrast(
        style.foregroundColor!.resolve({})!,
        style.backgroundColor!.resolve({})!,
      );
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('gagal memuat mengikuti tema dan dapat dicoba kembali', (
    tester,
  ) async {
    final platform = tester.binding.platformDispatcher;
    addTearDown(platform.clearPlatformBrightnessTestValue);
    platform.platformBrightnessTestValue = Brightness.dark;
    await _pumpStock(tester, repository: _RetryStockRepository());
    final title = find.text('Gagal memuat data stok');
    for (final theme in [AppTheme.dark(), AppTheme.light()]) {
      platform.platformBrightnessTestValue = theme.brightness;
      await tester.pumpAndSettle();
      final background = theme.brightness == Brightness.dark
          ? theme.scaffoldBackgroundColor
          : StockStyle.background;
      _expectStockContrast(
        tester.widget<Text>(title).style!.color!,
        background,
      );
      expect(find.text('Coba lagi'), findsOneWidget);
    }
    await tester.tap(find.text('Coba lagi'));
    await tester.pumpAndSettle();
    expect(title, findsNothing);
    expect(find.text('Kopi Arabika'), findsOneWidget);
  });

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
      final platform = tester.binding.platformDispatcher;
      addTearDown(platform.clearPlatformBrightnessTestValue);
      for (final theme in [AppTheme.light(), AppTheme.dark()]) {
        platform.platformBrightnessTestValue = theme.brightness;
        await tester.pumpAndSettle();
        final message = find.text('Tidak ada barang yang cocok');
        expect(message, findsOneWidget);
        expect(find.text('Tambah Item'), findsNothing);
        _expectStockContrast(
          tester.widget<Text>(message).style!.color!,
          theme.brightness == Brightness.dark
              ? theme.colorScheme.surface
              : Colors.white,
        );
      }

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
      final platform = tester.binding.platformDispatcher;
      addTearDown(platform.clearPlatformBrightnessTestValue);
      platform.platformBrightnessTestValue = Brightness.light;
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
          _movement(1, 'stock_in', 'initial_stock', 0, 0),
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

      final detail = find.byType(DetailStokPage);
      final detailElement = tester.element(detail);
      final adjust = find.widgetWithText(FilledButton, 'Sesuaikan Stok');
      for (final theme in [
        AppTheme.light(),
        AppTheme.dark(),
        AppTheme.light(),
      ]) {
        platform.platformBrightnessTestValue = theme.brightness;
        await tester.pumpAndSettle();
        expect(tester.element(detail), same(detailElement));
        expect(Theme.of(detailElement).brightness, theme.brightness);
        final dark = theme.brightness == Brightness.dark;
        final scheme = theme.colorScheme;
        final surface = dark ? scheme.surface : Colors.white;
        final panel = tester.widget<DecoratedSliver>(
          find.byType(DecoratedSliver),
        );
        expect((panel.decoration as BoxDecoration).color, surface);
        final appBar = tester.widget<AppBar>(find.byType(AppBar));
        expect(appBar.backgroundColor, surface);
        expect(appBar.centerTitle, isFalse);
        _expectStockContrast(appBar.titleTextStyle!.color!, surface);
        final colors = theme.extension<AppSemanticColors>()!;
        for (final (label, color) in [
          ('-2 pak', colors.danger.foreground),
          ('+4 pak', dark ? scheme.primary : StockStyle.primary),
          ('0 pak', dark ? scheme.onSurfaceVariant : StockStyle.secondary),
        ]) {
          expect(tester.widget<Text>(find.text(label)).style!.color, color);
          _expectStockContrast(color, surface);
        }
        for (final label in [
          'Kopi Arabika',
          '3 Mei 2026, 14:20',
          'Penjualan',
          '5 → 3 pak',
          'Transaksi #1042',
          'Restok pemasok',
        ]) {
          _expectStockContrast(
            tester.widget<Text>(find.text(label)).style!.color!,
            surface,
          );
        }
        final badge = tester.widget<StockBadge>(
          find.widgetWithText(StockBadge, 'Stok Menipis'),
        );
        _expectStockContrast(badge.foreground, badge.background);
        if (dark) expect(badge.background, colors.warning.background);
        final button = tester.widget<FilledButton>(adjust).style!;
        _expectStockContrast(
          button.foregroundColor!.resolve({})!,
          button.backgroundColor!.resolve({})!,
        );
        await tester.tap(adjust);
        await tester.pumpAndSettle();
        expect(find.text('Jenis penyesuaian'), findsOneWidget);
        expect(find.text('Simpan Penyesuaian'), findsOneWidget);
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        expect(find.text('Simpan Penyesuaian'), findsNothing);
      }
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

  testWidgets('histori gagal dan kosong tetap terbaca dan dapat dimuat ulang', (
    tester,
  ) async {
    final platform = tester.binding.platformDispatcher;
    addTearDown(platform.clearPlatformBrightnessTestValue);
    platform.platformBrightnessTestValue = Brightness.dark;
    await _pumpStock(tester, repository: _RetryMovementRepository());
    await tester.tap(find.text('Kopi Arabika').last);
    await tester.pumpAndSettle();

    final error = find.text('Gagal memuat histori stok');
    _expectStockContrast(
      tester.widget<Text>(error).style!.color!,
      AppTheme.dark().scaffoldBackgroundColor,
    );
    await tester.tap(find.text('Coba lagi'));
    await tester.pumpAndSettle();
    expect(error, findsNothing);

    for (final theme in [AppTheme.dark(), AppTheme.light()]) {
      platform.platformBrightnessTestValue = theme.brightness;
      await tester.pumpAndSettle();
      final empty = tester.widget<Text>(find.text('Belum ada histori stok'));
      _expectStockContrast(
        empty.style!.color!,
        theme.brightness == Brightness.dark
            ? theme.colorScheme.surface
            : Colors.white,
      );
    }
    expect(tester.takeException(), isNull);
  });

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
        themeMode: ThemeMode.system,
        routerConfig: router,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void _mockStockScanner(WidgetTester tester) {
  final messenger = tester.binding.defaultBinaryMessenger;
  for (final name in ['event', 'deviceOrientation', 'method']) {
    final channel = MethodChannel(
      'dev.steenbakker.mobile_scanner/scanner/$name',
    );
    messenger.setMockMethodCallHandler(channel, (call) async {
      return switch (call.method) {
        'state' => 1,
        'start' => {
          'textureId': 1,
          'cameraDirection': 1,
          'numberOfCameras': 2,
          'currentTorchState': 0,
          'size': {'width': 640.0, 'height': 480.0},
          'handlesCropAndRotation': true,
          'naturalDeviceOrientation': 'PORTRAIT_UP',
          'sensorOrientation': 90,
        },
        _ => null,
      };
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
  }
}

Future<void> _openStockScanner(WidgetTester tester) async {
  await tester.tap(find.text('Pindai Barcode untuk Tambah Stok'));
  await tester.pumpAndSettle();
  expect(find.byType(MobileScanner), findsOneWidget);
}

Future<void> _scanStockBarcode(WidgetTester tester, String value) async {
  tester.widget<MobileScanner>(find.byType(MobileScanner)).onDetect!(
    BarcodeCapture(barcodes: [Barcode(rawValue: value)]),
  );
  await tester.pumpAndSettle();
}

void _expectStockContrast(Color foreground, Color background) {
  final foregroundLuminance = foreground.computeLuminance();
  final backgroundLuminance = background.computeLuminance();
  final ratio = (foregroundLuminance + 0.05) / (backgroundLuminance + 0.05);
  expect(ratio < 1 ? 1 / ratio : ratio, greaterThanOrEqualTo(4.5));
}

StockItem _item(
  String id,
  String name,
  double quantity, {
  String category = 'Bahan Baku',
  String? sku,
  String? barcode,
  String? unit = 'pak',
}) => StockItem(
  id: id,
  name: name,
  category: category,
  currentStock: quantity,
  sellingPrice: 65000,
  costPrice: 40000,
  unitLabel: unit,
  sku: sku,
  barcode: barcode,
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

class _RetryStockRepository extends _StockRepository {
  _RetryStockRepository() : super([_item('1', 'Kopi Arabika', 12)], []);

  var _failed = false;

  @override
  Future<List<StockItem>> getStockItems() async {
    if (_failed) return items;
    _failed = true;
    throw StateError('Test stock load failed');
  }
}

class _RetryMovementRepository extends _StockRepository {
  _RetryMovementRepository() : super([_item('1', 'Kopi Arabika', 3)], []);

  var _failed = false;

  @override
  Future<List<StockMovement>> getStockMovements(String itemId) async {
    if (_failed) return super.getStockMovements(itemId);
    _failed = true;
    throw StateError('Test movement load failed');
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
