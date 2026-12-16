import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:pujangga_pos/app/router/app_router.dart';
import 'package:pujangga_pos/app/theme/app_theme.dart';
import 'package:pujangga_pos/app/theme/app_semantic_colors.dart';
import 'package:pujangga_pos/app/theme/catalog_theme.dart';
import 'package:pujangga_pos/features/katalog/domain/entities/catalog_item.dart';
import 'package:pujangga_pos/features/katalog/domain/entities/catalog_item_draft.dart';
import 'package:pujangga_pos/features/katalog/domain/repositories/catalog_repository.dart';
import 'package:pujangga_pos/features/katalog/presentation/controllers/katalog_controller.dart';
import 'package:pujangga_pos/features/katalog/presentation/pages/katalog_page.dart';

const _longName = 'Kopi Arabika Gayo Medium Roast 250 g';
const _items = [
  CatalogItem(
    id: '1',
    name: _longName,
    category: 'Minuman',
    itemType: 'barang',
    sellingPrice: 85000,
    isActive: true,
    stockQuantity: 24,
  ),
  CatalogItem(
    id: '2',
    name: 'Susu Oat',
    category: 'Minuman',
    itemType: 'barang',
    sellingPrice: 42000,
    isActive: true,
    stockQuantity: 5,
  ),
  CatalogItem(
    id: '3',
    name: 'Sirup Vanila',
    category: 'Minuman',
    itemType: 'barang',
    sellingPrice: 95000,
    isActive: false,
    stockQuantity: 0,
  ),
  CatalogItem(
    id: '4',
    name: 'Kalibrasi Mesin',
    category: 'Perawatan',
    itemType: 'jasa',
    sellingPrice: 150000,
    isActive: true,
  ),
];

class _CatalogRepository implements CatalogRepository {
  _CatalogRepository(List<CatalogItem> items) : items = [...items];

  final List<CatalogItem> items;
  final statusWrites = <(String, bool)>[];
  Completer<void>? pendingWrite;
  bool failWrite = false;
  bool failReadAfterWrite = false;

  @override
  Future<List<CatalogItem>> getItems() async {
    if (failReadAfterWrite && statusWrites.isNotEmpty) {
      throw StateError('Catalog read failed');
    }
    return [...items];
  }

  @override
  Future<void> updateItemStatus({
    required String itemId,
    required bool isActive,
  }) async {
    statusWrites.add((itemId, isActive));
    await pendingWrite?.future;
    if (failWrite) throw Exception('Status write failed');
    final index = items.indexWhere((item) => item.id == itemId);
    final item = items[index];
    items[index] = CatalogItem(
      id: item.id,
      name: item.name,
      category: item.category,
      itemType: item.itemType,
      sellingPrice: item.sellingPrice,
      isActive: isActive,
      stockQuantity: item.stockQuantity,
    );
  }

  @override
  Future<CatalogItem?> getItemById(String itemId) => throw UnimplementedError();

  @override
  Future<void> createItem(CatalogItemDraft draft) => throw UnimplementedError();

  @override
  Future<void> updateItem(String itemId, CatalogItemDraft draft) =>
      throw UnimplementedError();
}

Future<_CatalogRepository> _openCatalog(
  WidgetTester tester,
  List<CatalogItem> items,
) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(360, 800);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPhysicalSize);
  final router = GoRouter(
    initialLocation: AppRoutes.catalog,
    routes: [
      GoRoute(path: AppRoutes.catalog, builder: (_, _) => const KatalogPage()),
      GoRoute(
        path: AppRoutes.catalogCreate,
        builder: (_, _) => const Scaffold(body: Text('Form tambah')),
      ),
      GoRoute(
        path: '${AppRoutes.catalog}/edit/:id',
        builder: (_, state) =>
            Scaffold(body: Text('Form edit ${state.pathParameters['id']}')),
      ),
    ],
  );
  addTearDown(router.dispose);
  final repository = _CatalogRepository(items);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [catalogRepositoryProvider.overrideWithValue(repository)],
      child: MaterialApp.router(
        theme: AppTheme.light(),
        darkTheme: AppTheme.dark(),
        routerConfig: router,
      ),
    ),
  );
  await tester.pumpAndSettle();
  return repository;
}

Future<void> _chooseItemAction(
  WidgetTester tester,
  String item,
  String action,
) async {
  await tester.tap(find.byTooltip('Aksi $item'));
  await tester.pumpAndSettle();
  await tester.tap(find.text(action));
  await tester.pumpAndSettle();
}

void main() {
  const emptyProduct = CatalogItem(
    id: '5',
    name: 'Gelas Kertas',
    category: 'Kemasan',
    itemType: 'barang',
    sellingPrice: 28000,
    isActive: true,
    stockQuantity: 0,
  );

  testWidgets('warna layanan mengikuti sistem tanpa indikator stok', (
    tester,
  ) async {
    final dispatcher = tester.platformDispatcher;
    addTearDown(dispatcher.clearPlatformBrightnessTestValue);
    await _openCatalog(tester, [
      ..._items,
      const CatalogItem(
        id: '6',
        name: 'Konsultasi Menu',
        category: 'Konsultasi',
        itemType: 'jasa',
        sellingPrice: 180000,
        isActive: false,
      ),
    ]);
    await tester.tap(find.text('Layanan'));
    await tester.pumpAndSettle();
    for (final brightness in [
      Brightness.light,
      Brightness.dark,
      Brightness.light,
    ]) {
      dispatcher.platformBrightnessTestValue = brightness;
      await tester.pumpAndSettle();
      final dark = brightness == Brightness.dark;
      final ink = dark ? AppTheme.darkScheme.onSurface : CatalogTheme.ink;
      final muted = dark
          ? AppTheme.darkScheme.onSurfaceVariant
          : CatalogTheme.secondary;
      for (final label in [
        'Kalibrasi Mesin',
        'Rp150.000',
        'Konsultasi Menu',
        'Rp180.000',
      ]) {
        expect(
          tester
              .renderObject<RenderParagraph>(find.text(label))
              .text
              .style!
              .color,
          ink,
        );
      }
      expect(tester.widget<Text>(find.text('Perawatan')).style!.color, muted);
      expect(
        tester.widget<Icon>(find.byIcon(Icons.build_outlined).first).color,
        muted,
      );
      final inactive = find.text('Nonaktif');
      expect(
        tester.widget<Text>(inactive).style!.color,
        dark
            ? AppSemanticColors.dark.neutral.foreground
            : const Color(0xFF415261),
      );
      final badge = tester.widget<DecoratedBox>(
        find.ancestor(of: inactive, matching: find.byType(DecoratedBox)).first,
      );
      expect(
        (badge.decoration as BoxDecoration).color,
        dark
            ? AppSemanticColors.dark.neutral.background
            : const Color(0xFFEEF0F2),
      );
      expect(
        find.textContaining(RegExp('stok|tersedia', caseSensitive: false)),
        findsNothing,
      );
    }
  });

  testWidgets('pencarian dan status layanan bertahan saat tema berubah', (
    tester,
  ) async {
    final dispatcher = tester.platformDispatcher;
    addTearDown(dispatcher.clearPlatformBrightnessTestValue);
    await _openCatalog(tester, _items);
    await tester.tap(find.text('Layanan'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Filter'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ListTile, 'Aktif'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'kalibrasi');
    await tester.pumpAndSettle();
    dispatcher.platformBrightnessTestValue = Brightness.dark;
    await tester.pumpAndSettle();
    expect(find.text('Status: Aktif'), findsOneWidget);
    expect(find.text('kalibrasi'), findsOneWidget);
    expect(find.text('Kalibrasi Mesin'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'kopi');
    await tester.pumpAndSettle();
    expect(find.text('Tidak ada item yang cocok'), findsOneWidget);
    await tester.tap(find.text('Reset filter'));
    await tester.pumpAndSettle();
    expect(find.text('Kalibrasi Mesin'), findsOneWidget);
    expect(find.text('Filter'), findsOneWidget);
  });

  testWidgets('layanan kosong dalam tema gelap tetap dapat menambah item', (
    tester,
  ) async {
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    await _openCatalog(tester, [emptyProduct]);
    await tester.tap(find.text('Layanan'));
    await tester.pumpAndSettle();
    expect(find.text('Katalog masih kosong'), findsOneWidget);
    expect(
      tester.widget<Icon>(find.byIcon(Icons.build_outlined)).color,
      AppTheme.darkScheme.primary,
    );
    expect(find.byIcon(Icons.inventory_2_outlined), findsNothing);
    await tester.tap(find.text('Tambah Item Pertama'));
    await tester.pumpAndSettle();
    expect(find.text('Form tambah'), findsOneWidget);
  });

  testWidgets('empat label stok mengikuti tema Android saat daftar terbuka', (
    tester,
  ) async {
    final dispatcher = tester.platformDispatcher;
    addTearDown(dispatcher.clearPlatformBrightnessTestValue);
    await _openCatalog(tester, [..._items, emptyProduct]);
    for (final brightness in [
      Brightness.light,
      Brightness.dark,
      Brightness.light,
    ]) {
      dispatcher.platformBrightnessTestValue = brightness;
      await tester.pumpAndSettle();
      final dark = brightness == Brightness.dark;
      final search = tester.widget<TextField>(find.byType(TextField));
      expect(
        search.decoration!.fillColor,
        dark ? AppTheme.darkScheme.surfaceContainerHighest : Colors.white,
      );
      final theme = Theme.of(tester.element(find.text(_longName)));
      expect(
        theme.colorScheme.onSurface,
        dark ? AppTheme.darkScheme.onSurface : CatalogTheme.ink,
      );
      for (final entry in {
        '24 stok tersedia': AppSemanticColors.dark.success,
        'Stok menipis · 5': AppSemanticColors.dark.warning,
        'Stok habis': AppSemanticColors.dark.danger,
        'Nonaktif': AppSemanticColors.dark.neutral,
      }.entries) {
        final label = find.text(entry.key);
        await tester.ensureVisible(find.text(entry.key, skipOffstage: false));
        await tester.pumpAndSettle();
        expect(label, findsOneWidget);
        if (dark) {
          final badge = tester.widget<DecoratedBox>(
            find.ancestor(of: label, matching: find.byType(DecoratedBox)).first,
          );
          expect(
            (badge.decoration as BoxDecoration).color,
            entry.value.background,
          );
          expect(
            tester.widget<Text>(label).style!.color,
            entry.value.foreground,
          );
        }
      }
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets(
    'harga eceran panjang dan posisi gulir bertahan saat tema berubah',
    (tester) async {
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      await _openCatalog(tester, [
        for (var i = 0; i < 20; i++)
          CatalogItem(
            id: 'item-$i',
            name: '$_longName $i',
            category: 'Minuman',
            itemType: 'barang',
            sellingPrice: 12345678900,
            isActive: true,
            stockQuantity: 24,
          ),
      ]);
      final price = find.text('Rp12.345.678.900').first;
      expect(
        tester.getRect(price).top,
        greaterThan(tester.getRect(find.text('24 stok tersedia').first).bottom),
      );
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -480));
      await tester.pumpAndSettle();
      final controller = tester
          .widget<CustomScrollView>(find.byType(CustomScrollView))
          .controller!;
      final offset = controller.offset;
      expect(offset, greaterThan(0));
      tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<CustomScrollView>(find.byType(CustomScrollView))
            .controller!
            .offset,
        offset,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('harga panjang dan grosir mendapat lebar penuh pada 360 dp', (
    tester,
  ) async {
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    await _openCatalog(tester, const [
      CatalogItem(
        id: '6',
        name: _longName,
        category: 'Minuman',
        itemType: 'barang',
        sellingPrice: 12345678900,
        wholesalePrice: 10000000000,
        wholesaleMinQuantity: 10,
        isActive: true,
        stockQuantity: 24,
      ),
    ]);
    final price = tester.getRect(find.text('Rp12.345.678.900'));
    expect(
      price.top,
      greaterThan(tester.getRect(find.text('24 stok tersedia')).bottom),
    );
    expect(
      price.right,
      lessThanOrEqualTo(tester.getRect(find.byTooltip('Aksi $_longName')).left),
    );
    expect(find.text('Grosir: Rp10.000.000.000 (Min. 10)'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('pencarian dan filter bertahan saat tema berubah tanpa hasil', (
    tester,
  ) async {
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    await _openCatalog(tester, _items);
    await tester.tap(find.text('Filter'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Aktif'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Stok Menipis'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'teh');
    ButtonStyle style(String label) => tester
        .widget<OutlinedButton>(find.widgetWithText(OutlinedButton, label))
        .style!;
    for (final brightness in [
      Brightness.light,
      Brightness.dark,
      Brightness.light,
    ]) {
      tester.platformDispatcher.platformBrightnessTestValue = brightness;
      await tester.pumpAndSettle();
      final dark = brightness == Brightness.dark;
      final field = tester.widget<TextField>(find.byType(TextField));
      final accent = dark ? AppTheme.darkScheme.primary : CatalogTheme.accent;
      final control = dark
          ? AppTheme.darkScheme.surfaceContainerHighest
          : Colors.white;
      expect(field.focusNode!.hasFocus, isTrue);
      expect(field.controller!.text, 'teh');
      expect(field.cursorColor, accent);
      expect(field.decoration!.focusedBorder!.borderSide.color, accent);
      expect(field.decoration!.fillColor, control);
      expect(find.byTooltip('Hapus pencarian'), findsOneWidget);
      for (final label in ['Status: Aktif', 'Stok Menipis']) {
        expect(
          style(label).backgroundColor!.resolve({}),
          dark ? const Color(0xFF263C63) : CatalogTheme.selection,
        );
        expect(
          style(label).foregroundColor!.resolve({}),
          dark ? const Color(0xFFBED1FF) : CatalogTheme.accent,
        );
      }
      expect(style('Tersedia').backgroundColor!.resolve({}), control);
      expect(find.text('Tidak ada item yang cocok'), findsOneWidget);
      final resultIcon = find.byWidgetPredicate(
        (widget) =>
            widget is Icon && widget.icon == Icons.search && widget.size == 22,
      );
      expect(
        tester.widget<Icon>(resultIcon).color,
        dark ? const Color(0xFFBED1FF) : CatalogTheme.accent,
      );
      final reset = style('Reset filter');
      expect(reset.backgroundColor!.resolve({}), control);
      expect(reset.foregroundColor!.resolve({}), accent);
      expect(
        reset.side!.resolve({})!.color,
        dark ? AppTheme.darkScheme.outline : const Color(0xFF8DACF5),
      );
      expect(tester.takeException(), isNull);
    }
    await tester.tap(find.text('Reset filter'));
    await tester.pumpAndSettle();
    expect(find.text(_longName), findsOneWidget);
    expect(find.text('Nonaktif'), findsOneWidget);
  });

  testWidgets('panel filter mengikuti perubahan tema tanpa ditutup', (
    tester,
  ) async {
    final dispatcher = tester.platformDispatcher;
    addTearDown(dispatcher.clearPlatformBrightnessTestValue);
    dispatcher.platformBrightnessTestValue = Brightness.light;
    await _openCatalog(tester, _items);
    await tester.tap(find.text('Filter'));
    await tester.pumpAndSettle();

    final title = find.text('Filter Status Item');
    final sheet = find
        .ancestor(of: title, matching: find.byType(Material))
        .first;
    for (final brightness in [Brightness.dark, Brightness.light]) {
      dispatcher.platformBrightnessTestValue = brightness;
      await tester.pumpAndSettle();
      final theme = Theme.of(tester.element(title));
      expect(theme.brightness, brightness);
      final dark = brightness == Brightness.dark;
      final barrier = tester.widget<ModalBarrier>(
        find.byType(ModalBarrier).last,
      );
      expect(
        barrier.color,
        dark
            ? const Color.fromRGBO(6, 10, 15, 0.72)
            : CatalogTheme.ink.withValues(alpha: 0.40),
      );
      expect(
        theme.bottomSheetTheme.dragHandleColor,
        dark ? AppTheme.darkScheme.outline : CatalogTheme.searchBorder,
      );
      final selected = tester.widget<ListTile>(
        find.widgetWithText(ListTile, 'Semua Status'),
      );
      expect(
        selected.selectedColor,
        dark ? const Color(0xFFBED1FF) : CatalogTheme.accent,
      );
      expect(
        selected.selectedTileColor,
        dark ? const Color(0xFF263C63) : CatalogTheme.selection,
      );
      expect(
        tester.widget<Material>(sheet).color,
        brightness == Brightness.dark
            ? AppTheme.darkScheme.surface
            : AppTheme.light().colorScheme.surfaceContainerLow,
      );
      expect(
        tester
            .widget<ListTile>(find.widgetWithText(ListTile, 'Semua Status'))
            .selected,
        isTrue,
      );
    }
    await tester.tap(find.text('Aktif'));
    await tester.pumpAndSettle();
    expect(title, findsNothing);
    expect(find.text('Status: Aktif'), findsOneWidget);
    expect(find.text('Sirup Vanila'), findsNothing);
    await tester.tap(find.text('Status: Aktif'));
    await tester.pumpAndSettle();
    dispatcher.platformBrightnessTestValue = Brightness.dark;
    await tester.pumpAndSettle();
    expect(
      tester.widget<ListTile>(find.widgetWithText(ListTile, 'Aktif')).selected,
      isTrue,
    );
    await tester.tapAt(const Offset(20, 80));
    await tester.pumpAndSettle();
    expect(title, findsNothing);
    expect(find.text('Status: Aktif'), findsOneWidget);
  });

  testWidgets('katalog kosong dalam mode gelap dapat menambah item', (
    tester,
  ) async {
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    await _openCatalog(tester, []);
    await tester.tap(find.text('Kategori'));
    await tester.pumpAndSettle();
    expect(find.text('Filter'), findsNothing);
    expect(find.text('Katalog masih kosong'), findsOneWidget);
    await tester.tap(find.text('Tambah Item Pertama'));
    await tester.pumpAndSettle();
    expect(find.text('Form tambah'), findsOneWidget);
  });

  testWidgets('baris produk dan menu muat di lebar 360 dp', (tester) async {
    await _openCatalog(tester, _items);
    expect(find.text('Kalibrasi Mesin'), findsNothing);
    expect(find.text('24 stok tersedia'), findsOneWidget);
    expect(find.text('Stok menipis · 5'), findsOneWidget);
    expect(find.text('Nonaktif'), findsOneWidget);
    final name = tester.getRect(find.text(_longName));
    final price = tester.getRect(find.text('Rp85.000'));
    final menu = find.byTooltip('Aksi $_longName');
    expect(name.height, greaterThan(24));
    expect(name.right, lessThanOrEqualTo(price.left));
    expect(price.right, lessThanOrEqualTo(tester.getRect(menu).left));
    await tester.tap(menu);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Edit item'));
    await tester.pumpAndSettle();
    expect(find.text('Form edit 1'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('nama, ikon dan hitungan kategori mengikuti tema sistem', (
    tester,
  ) async {
    final dispatcher = tester.platformDispatcher;
    addTearDown(dispatcher.clearPlatformBrightnessTestValue);
    const category = 'Bahan Minuman dan Perawatan Mesin Kopi Profesional';
    await _openCatalog(tester, [
      ..._items,
      for (var i = 0; i < 5; i++)
        CatalogItem(
          id: 'kopi-$i',
          name: 'Kopi $i',
          category: category,
          itemType: i < 3 ? 'barang' : 'jasa',
          sellingPrice: 20000,
          isActive: true,
        ),
    ]);
    await tester.tap(find.text('Kategori'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'profesional');
    final name = find.text(category);
    final count = find.text('3 produk • 2 layanan');
    for (final brightness in [
      Brightness.light,
      Brightness.dark,
      Brightness.light,
    ]) {
      dispatcher.platformBrightnessTestValue = brightness;
      await tester.pumpAndSettle();
      final dark = brightness == Brightness.dark;
      final secondary = dark
          ? AppTheme.darkScheme.onSurfaceVariant
          : CatalogTheme.secondary;
      expect(find.text('profesional'), findsOneWidget);
      expect(find.text('Minuman'), findsNothing);
      expect(
        tester.widget<Text>(name).style!.color,
        dark ? AppTheme.darkScheme.onSurface : CatalogTheme.ink,
      );
      expect(tester.widget<Text>(count).style!.color, secondary);
      expect(tester.widget<Text>(count).style!.fontSize, 12);
      expect(
        tester.widget<Icon>(find.byIcon(Icons.folder_outlined)).color,
        secondary,
      );
      expect(tester.getRect(name).right, lessThan(tester.getRect(count).left));
      expect(tester.takeException(), isNull);
    }
    dispatcher.platformBrightnessTestValue = Brightness.dark;
    await tester.enterText(find.byType(TextField), 'tidak ditemukan');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Reset filter'));
    await tester.pumpAndSettle();
    expect(find.text('3 produk'), findsOneWidget);
    expect(find.text('1 layanan'), findsOneWidget);
    expect(count, findsOneWidget);
    await tester.tap(find.text('Produk'));
    await tester.pumpAndSettle();
    expect(find.text(_longName), findsOneWidget);
  });

  testWidgets('posisi gulir kategori bertahan saat tema berubah', (
    tester,
  ) async {
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    await _openCatalog(tester, [
      for (var i = 0; i < 24; i++)
        CatalogItem(
          id: 'item-$i',
          name: 'Produk $i',
          category: 'Kelompok $i',
          itemType: 'barang',
          sellingPrice: 10000,
          isActive: true,
        ),
    ]);
    await tester.tap(find.text('Kategori'));
    await tester.pumpAndSettle();
    final list = find.byType(CustomScrollView);
    double offset() => tester.widget<CustomScrollView>(list).controller!.offset;
    await tester.drag(list, const Offset(0, -400));
    await tester.pumpAndSettle();
    final before = offset();
    expect(before, greaterThan(0));
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    await tester.pumpAndSettle();
    expect(offset(), before);
    expect(find.byIcon(Icons.folder_outlined), findsWidgets);
  });

  testWidgets('tab kategori mencari item dan menampilkan hitungan', (
    tester,
  ) async {
    await _openCatalog(tester, _items);
    await tester.tap(find.text('Layanan'));
    await tester.pumpAndSettle();
    expect(find.text('Kalibrasi Mesin'), findsOneWidget);
    expect(find.text('Rp150.000'), findsOneWidget);
    expect(find.textContaining('stok'), findsNothing);
    await tester.tap(find.text('Kategori'));
    await tester.pumpAndSettle();
    expect(find.text('3 produk'), findsOneWidget);
    expect(find.text('1 layanan'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'susu');
    await tester.pumpAndSettle();
    expect(find.text('1 produk'), findsOneWidget);
    expect(find.text('Perawatan'), findsNothing);
  });

  testWidgets('status, pencarian, dan stok direset pada tab saat ini', (
    tester,
  ) async {
    await _openCatalog(tester, _items);
    await tester.tap(find.text('Filter'));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<ListTile>(find.widgetWithText(ListTile, 'Semua Status'))
          .selected,
      isTrue,
    );
    await tester.tap(find.text('Aktif'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Stok Menipis'));
    await tester.pumpAndSettle();
    expect(find.text('Susu Oat'), findsOneWidget);
    expect(find.text(_longName), findsNothing);
    await tester.enterText(find.byType(TextField), 'teh melati');
    await tester.pumpAndSettle();
    expect(find.text('Tidak ada item yang cocok'), findsOneWidget);
    await tester.tap(find.text('Reset filter'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller?.text,
      '',
    );
    expect(find.text('Filter'), findsOneWidget);
    expect(find.text(_longName), findsOneWidget);
    expect(find.text('Sirup Vanila'), findsOneWidget);
  });

  for (final deactivate in [true, false]) {
    final action = deactivate ? 'Nonaktifkan item' : 'Aktifkan item';
    testWidgets('$action mengikuti tema selama menu dan umpan balik terbuka', (
      tester,
    ) async {
      final dispatcher = tester.platformDispatcher;
      addTearDown(dispatcher.clearPlatformBrightnessTestValue);
      final repository = await _openCatalog(tester, _items);
      final item = deactivate ? 'Susu Oat' : 'Sirup Vanila';
      await tester.enterText(find.byType(TextField), item.toLowerCase());
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Aksi $item'));
      await tester.pumpAndSettle();

      Future<void> changeTheme(Brightness brightness) async {
        dispatcher.platformBrightnessTestValue = brightness;
        await tester.pumpAndSettle();
        expect(find.text(item.toLowerCase()), findsOneWidget);
      }

      for (final brightness in [Brightness.light, Brightness.dark]) {
        await changeTheme(brightness);
        final dark = brightness == Brightness.dark;
        tester.view.physicalSize = Size(360, dark ? 790 : 800);
        await tester.pumpAndSettle();
        final expected = deactivate
            ? (dark ? AppTheme.darkScheme.error : CatalogTheme.danger)
            : (dark ? AppTheme.darkScheme.primary : CatalogTheme.accent);
        expect(tester.widget<Text>(find.text(action)).style!.color, expected);
        final icon = deactivate ? Icons.remove_circle_outline : Icons.check;
        expect(tester.widget<Icon>(find.byIcon(icon).last).color, expected);
        expect(find.text('Edit item'), findsOneWidget);
      }
      await tester.tap(find.text(action));
      await tester.pumpAndSettle();
      if (deactivate) {
        for (final brightness in [
          Brightness.dark,
          Brightness.light,
          Brightness.dark,
        ]) {
          await changeTheme(brightness);
          final dialog = tester.widget<AlertDialog>(find.byType(AlertDialog));
          expect(
            dialog.backgroundColor,
            brightness == Brightness.dark
                ? AppTheme.darkScheme.surface
                : Colors.white,
          );
          expect(repository.statusWrites, isEmpty);
        }
        await tester.tap(find.text('Batal'));
        await tester.pumpAndSettle();
        expect(repository.statusWrites, isEmpty);
        await _chooseItemAction(tester, item, action);
        await tester.tap(find.text('Nonaktifkan'));
        await tester.pumpAndSettle();
      }

      Future<void> checkNotice(String message, Color darkColor) async {
        for (final brightness in [
          Brightness.dark,
          Brightness.light,
          Brightness.dark,
        ]) {
          await changeTheme(brightness);
          expect(find.text(message), findsOneWidget);
          final icon = tester.widget<Icon>(
            find.descendant(
              of: find.byType(SnackBar),
              matching: find.byType(Icon),
            ),
          );
          expect(
            icon.color,
            brightness == Brightness.dark
                ? darkColor
                : repository.failWrite
                ? Colors.white
                : const Color(0xFFA7E8C3),
          );
        }
      }

      await checkNotice(
        deactivate ? 'Item dinonaktifkan.' : 'Item diaktifkan kembali.',
        AppSemanticColors.dark.success.foreground,
      );
      expect(repository.statusWrites, [(deactivate ? '2' : '3', !deactivate)]);
      repository.failWrite = true;
      final reverse = deactivate ? 'Aktifkan item' : 'Nonaktifkan item';
      await _chooseItemAction(tester, item, reverse);
      if (!deactivate) {
        await tester.tap(find.text('Nonaktifkan'));
        await tester.pumpAndSettle();
      }
      await checkNotice(
        deactivate
            ? 'Item gagal diaktifkan kembali. Coba lagi.'
            : 'Item gagal dinonaktifkan. Coba lagi.',
        AppSemanticColors.dark.danger.foreground,
      );
      expect(
        repository.items.singleWhere((entry) => entry.name == item).isActive,
        !deactivate,
      );
    });
  }

  testWidgets('perubahan status mempertahankan pilihan pada daftar', (
    tester,
  ) async {
    final repository = await _openCatalog(tester, _items);
    await tester.tap(find.text('Filter'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Aktif'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'susu');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Stok Menipis'));
    await tester.pumpAndSettle();
    await _chooseItemAction(tester, 'Susu Oat', 'Nonaktifkan item');
    expect(find.text('Nonaktifkan item?'), findsOneWidget);
    expect(
      find.textContaining('Susu Oat tidak akan tersedia', findRichText: true),
      findsOneWidget,
    );
    await tester.tap(find.text('Batal'));
    await tester.pumpAndSettle();
    expect(repository.statusWrites, isEmpty);
    expect(find.text('Susu Oat'), findsOneWidget);
    await _chooseItemAction(tester, 'Susu Oat', 'Nonaktifkan item');
    await tester.tapAt(const Offset(8, 8));
    await tester.pumpAndSettle();
    expect(repository.statusWrites, isEmpty);
    await _chooseItemAction(tester, 'Susu Oat', 'Nonaktifkan item');
    await tester.tap(find.text('Nonaktifkan'));
    await tester.pumpAndSettle();
    expect(repository.statusWrites, [('2', false)]);
    expect(find.text('Item dinonaktifkan.'), findsOneWidget);
    expect(find.text('Status: Aktif'), findsOneWidget);
    expect(find.text('susu'), findsOneWidget);
    expect(
      tester
          .widget<Semantics>(
            find
                .ancestor(
                  of: find.text('Stok Menipis'),
                  matching: find.byWidgetPredicate(
                    (widget) =>
                        widget is Semantics &&
                        widget.properties.selected != null,
                  ),
                )
                .first,
          )
          .properties
          .selected,
      isTrue,
    );
    expect(find.text('Tidak ada item yang cocok'), findsOneWidget);
  });

  testWidgets(
    'layanan dinonaktifkan dan keluar dari hasil Nonaktif setelah aktif kembali',
    (tester) async {
      final repository = await _openCatalog(tester, _items);
      await tester.tap(find.text('Layanan'));
      await tester.pumpAndSettle();
      await _chooseItemAction(tester, 'Kalibrasi Mesin', 'Nonaktifkan item');
      await tester.tap(find.text('Nonaktifkan'));
      await tester.pumpAndSettle();
      expect(find.text('Item dinonaktifkan.'), findsOneWidget);
      expect(find.text('Kalibrasi Mesin'), findsOneWidget);
      expect(find.text('Nonaktif'), findsOneWidget);

      await tester.tap(find.text('Filter'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ListTile, 'Nonaktif'));
      await tester.pumpAndSettle();
      await _chooseItemAction(tester, 'Kalibrasi Mesin', 'Aktifkan item');
      expect(repository.statusWrites, [('4', false), ('4', true)]);
      expect(find.text('Item diaktifkan kembali.'), findsOneWidget);
      expect(find.text('Status: Nonaktif'), findsOneWidget);
      expect(find.text('Tidak ada item yang cocok'), findsOneWidget);
    },
  );

  testWidgets(
    'kegagalan kedua aksi mempertahankan item dan memungkinkan ulang',
    (tester) async {
      final repository = await _openCatalog(tester, _items);
      repository.failWrite = true;
      await _chooseItemAction(tester, 'Susu Oat', 'Nonaktifkan item');
      await tester.tap(find.text('Nonaktifkan'));
      await tester.pumpAndSettle();
      expect(find.text('Item gagal dinonaktifkan. Coba lagi.'), findsOneWidget);
      expect(find.text('Stok menipis · 5'), findsOneWidget);

      await tester.tap(find.text('Filter'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ListTile, 'Nonaktif'));
      await tester.pumpAndSettle();
      await _chooseItemAction(tester, 'Sirup Vanila', 'Aktifkan item');
      expect(
        find.text('Item gagal diaktifkan kembali. Coba lagi.'),
        findsOneWidget,
      );
      expect(find.text('Nonaktif'), findsOneWidget);

      repository.failWrite = false;
      await _chooseItemAction(tester, 'Sirup Vanila', 'Aktifkan item');
      expect(repository.statusWrites, [('2', false), ('3', true), ('3', true)]);
      expect(find.text('Item diaktifkan kembali.'), findsOneWidget);
      expect(find.text('Tidak ada item yang cocok'), findsOneWidget);
    },
  );

  testWidgets('mutasi status item yang sama diblokir saat penulisan aktif', (
    tester,
  ) async {
    final repository = await _openCatalog(tester, _items);
    final write = Completer<void>();
    repository.pendingWrite = write;
    final context = tester.element(find.byType(KatalogPage));
    final controller = ProviderScope.containerOf(context)
        .read(katalogControllerProvider.notifier);
    await _chooseItemAction(tester, 'Sirup Vanila', 'Aktifkan item');
    expect(repository.statusWrites, [('3', true)]);
    final menu = find.byWidgetPredicate(
      (widget) => widget is IconButton && widget.tooltip == 'Aksi Sirup Vanila',
    );
    expect(tester.widget<IconButton>(menu).onPressed, isNull);
    expect(
      await controller.updateItemStatus(itemId: '3', isActive: true),
      isFalse,
    );
    expect(find.text('Nonaktif'), findsOneWidget);

    write.complete();
    await tester.pumpAndSettle();
    expect(repository.statusWrites, [('3', true)]);
    expect(tester.widget<IconButton>(menu).onPressed, isNotNull);
    expect(find.text('Item diaktifkan kembali.'), findsOneWidget);
  });

  testWidgets('gagal memuat setelah simpan tidak dianggap gagal menyimpan', (
    tester,
  ) async {
    final repository = await _openCatalog(tester, _items);
    repository.failReadAfterWrite = true;
    await _chooseItemAction(tester, 'Sirup Vanila', 'Aktifkan item');
    expect(find.text('Item diaktifkan kembali.'), findsOneWidget);
    expect(find.text('Gagal memuat katalog'), findsOneWidget);

    repository.failReadAfterWrite = false;
    await tester.tap(find.text('Muat Ulang'));
    await tester.pumpAndSettle();
    expect(repository.statusWrites, [('3', true)]);
    expect(find.text('Sirup Vanila'), findsOneWidget);
    expect(find.text('Nonaktif'), findsNothing);
  });

  testWidgets('CTA katalog kosong membuka rute tambah yang tersedia', (
    tester,
  ) async {
    await _openCatalog(tester, []);
    expect(find.text('Katalog masih kosong'), findsOneWidget);
    await tester.tap(find.text('Tambah Item Pertama'));
    await tester.pumpAndSettle();
    expect(find.text('Form tambah'), findsOneWidget);
  });
}
