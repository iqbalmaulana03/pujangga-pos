import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:pujangga_pos/app/theme/app_theme.dart';
import 'package:pujangga_pos/core/services/app_startup_service.dart';
import 'package:pujangga_pos/core/utils/currency_formatter.dart';
import 'package:pujangga_pos/features/katalog/domain/entities/catalog_item.dart';
import 'package:pujangga_pos/features/katalog/domain/entities/catalog_item_draft.dart';
import 'package:pujangga_pos/features/katalog/domain/repositories/catalog_repository.dart';
import 'package:pujangga_pos/features/katalog/presentation/controllers/katalog_controller.dart';
import 'package:pujangga_pos/features/katalog/presentation/pages/item_form_page.dart';
import 'package:pujangga_pos/features/katalog/presentation/pages/katalog_page.dart';
import 'package:pujangga_pos/features/laporan/domain/entities/capital_metrics.dart';
import 'package:pujangga_pos/features/laporan/presentation/controllers/laporan_controller.dart';

// The repository only stores a draft in memory. Any attempt to open the actual
// application database fails through the provider override in every test.
class _CatalogRepository implements CatalogRepository {
  _CatalogRepository(this.item);
  final CatalogItem item;
  CatalogItemDraft? saved;
  Completer<void>? pending;
  int updateCalls = 0;

  @override
  Future<CatalogItem?> getItemById(String itemId) async => item;
  @override
  Future<List<CatalogItem>> getItems() async => [
    if (saved case final draft?)
      CatalogItem(
        id: item.id,
        name: draft.name,
        category: draft.category,
        itemType: draft.itemType,
        sellingPrice: draft.sellingPrice,
        isActive: draft.isActive,
        stockQuantity: draft.stockQuantity,
      )
    else
      item,
    CatalogItem(
      id: 'other',
      name: 'Item lain',
      category: 'Coffee Beans',
      itemType: item.itemType,
      sellingPrice: 45000,
      isActive: true,
    ),
  ];
  @override
  Future<void> updateItem(String itemId, CatalogItemDraft draft) async {
    expect(itemId, item.id);
    updateCalls++;
    await pending?.future;
    saved = draft;
  }

  @override
  Future<void> createItem(CatalogItemDraft draft) => throw UnimplementedError();
  @override
  Future<void> updateItemStatus({
    required String itemId,
    required bool isActive,
  }) => throw UnimplementedError();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final captureDirectory = Platform.environment['CATALOG_EDIT_SCREENSHOTS'];
  setUpAll(() async {
    if (captureDirectory == null) return;
    await (FontLoader(
      'Geist',
    )..addFont(rootBundle.load('assets/fonts/Geist.ttf'))).load();
    await (FontLoader(
      'MaterialIcons',
    )..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
    await Directory(captureDirectory).create(recursive: true);
  });

  for (final type in ['barang', 'jasa']) {
    final product = type == 'barang';
    final itemName = product ? 'Kopi Susu Botol' : 'Potong Rambut';
    late _CatalogRepository repository;
    late GlobalKey captureKey;
    Future<void> open(
      WidgetTester tester,
      Brightness mode, {
      double? serviceCost = 0,
    }) async {
      final platform = tester.binding.platformDispatcher;
      addTearDown(platform.clearPlatformBrightnessTestValue);
      platform.platformBrightnessTestValue = mode;
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(360, 800);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetViewInsets);
      CurrencyFormatter.configure(currencyCode: 'IDR', currencySymbol: 'Rp');
      repository = _CatalogRepository(
        CatalogItem(
          id: 'item-1',
          name: itemName,
          category: 'Coffee',
          itemType: type,
          sellingPrice: 15000,
          costPrice: product ? 6000 : serviceCost,
          stockQuantity: product ? 3 : null,
          sku: product ? 'KOP-BOTOL-01' : null,
          unitLabel: product ? 'Botol' : 'layanan',
          isActive: true,
          wholesalePrice: product ? 12500 : null,
          wholesaleMinQuantity: product ? 2 : null,
        ),
      );
      final router = GoRouter(
        initialLocation: '/catalog',
        routes: [
          GoRoute(path: '/catalog', builder: (_, _) => const KatalogPage()),
          GoRoute(
            path: '/catalog/edit/item-1',
            builder: (_, _) => const ItemFormPage(itemId: 'item-1'),
          ),
        ],
      );
      addTearDown(router.dispose);
      captureKey = GlobalKey();
      await tester.pumpWidget(
        RepaintBoundary(
          key: captureKey,
          child: ProviderScope(
            overrides: [
              catalogRepositoryProvider.overrideWithValue(repository),
              appDatabaseProvider.overrideWith(
                (ref) => throw StateError('No database in this test'),
              ),
              capitalMetricsProvider.overrideWith(
                (_) async => const CapitalMetrics(
                  initialCapital: 5000,
                  currentCash: 5000,
                  currentStockValue: 18000,
                ),
              ),
            ],
            child: MaterialApp.router(
              debugShowCheckedModeBanner: false,
              routerConfig: router,
              theme: AppTheme.light(),
              darkTheme: AppTheme.dark(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      if (!product) {
        await tester.tap(find.text('Layanan'));
        await tester.pumpAndSettle();
      }
      await tester.tap(find.byTooltip('Aksi $itemName'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Edit item'));
      await tester.pumpAndSettle();
    }

    final name = find.byKey(const ValueKey('Nama Item'));
    final category = find.byKey(const ValueKey('Kategori'));
    final save = find.text('Simpan Perubahan');
    testWidgets(
      '$type retains input, focus and scroll across system themes then saves',
      (tester) async {
        await open(tester, Brightness.light);
        expect(find.text(itemName), findsOneWidget);
        expect(find.text('15000'), findsOneWidget);
        if (product) {
          expect(find.text('6000'), findsOneWidget);
          expect(find.text('12500'), findsOneWidget);
        } else {
          expect(
            tester
                .widget<CheckboxListTile>(find.byType(CheckboxListTile))
                .value,
            isTrue,
          );
        }
        await tester.enterText(name, '$itemName Baru');
        await tester.pumpAndSettle();
        final editable = find.byType(EditableText).first;
        final field = tester.widget<EditableText>(editable);
        final selection = field.controller.selection;
        final scroll = tester
            .state<ScrollableState>(find.byType(Scrollable).first)
            .position;
        scroll.jumpTo(40);
        await tester.pumpAndSettle();
        final offset = scroll.pixels;
        for (final mode in [
          Brightness.dark,
          Brightness.light,
          Brightness.dark,
        ]) {
          tester.binding.platformDispatcher.platformBrightnessTestValue = mode;
          await tester.pumpAndSettle();
          final scheme = Theme.of(tester.element(name)).colorScheme;
          expect(scheme.brightness, mode);
          final input = tester.widget<TextField>(find.byType(TextField).first);
          expect(
            input.decoration!.focusedBorder!.borderSide.color,
            scheme.primary,
          );
          expect(input.controller!.text, '$itemName Baru');
          expect(input.controller!.selection, selection);
          expect(
            tester.widget<EditableText>(editable).focusNode.hasFocus,
            isTrue,
          );
          expect(scroll.pixels, offset);
          if (mode == Brightness.dark) {
            expect(input.decoration!.fillColor, scheme.surfaceContainerHighest);
            expect(
              tester.widget<Scaffold>(find.byType(Scaffold)).backgroundColor,
              AppTheme.dark().scaffoldBackgroundColor,
            );
            final label = tester.widget<Text>(save);
            expect(
              DefaultTextStyle.of(tester.element(save)).style
                  .merge(label.style)
                  .color,
              scheme.onPrimary,
            );
          }
        }
        await tester.tap(save);
        await tester.pumpAndSettle();
        expect(repository.saved!.name, '$itemName Baru');
        expect(repository.saved!.itemType, type);
        expect(repository.saved!.costPrice, repository.item.costPrice);
        expect(repository.saved!.preserveStock, product);
        expect(find.text('Katalog'), findsOneWidget);
        expect(find.text('$itemName Baru'), findsOneWidget);
      },
    );

    testWidgets('$type validates in dark mode and cancels without writing', (
      tester,
    ) async {
      await open(tester, Brightness.dark);
      await tester.enterText(name, '');
      await tester.tap(save);
      await tester.pumpAndSettle();
      final error = find.text('Nama item wajib diisi.');
      expect(error, findsOneWidget);
      final errorText = tester.widget<Text>(error);
      expect(
        DefaultTextStyle.of(tester.element(error)).style
            .merge(errorText.style)
            .color,
        AppTheme.darkScheme.error,
      );
      tester.binding.platformDispatcher.platformBrightnessTestValue =
          Brightness.light;
      await tester.pumpAndSettle();
      expect(error, findsOneWidget);
      await tester.tap(find.byTooltip('Kembali'));
      await tester.pumpAndSettle();
      expect(repository.saved, isNull);
      expect(find.text('Katalog'), findsOneWidget);
    });

    testWidgets('$type keeps draft on failed save during theme change', (
      tester,
    ) async {
      await open(tester, Brightness.light);
      repository.pending = Completer<void>();
      await tester.enterText(name, 'Draft');
      await tester.tap(save);
      await tester.tap(save);
      await tester.pumpAndSettle();
      tester.binding.platformDispatcher.platformBrightnessTestValue =
          Brightness.dark;
      await tester.pumpAndSettle();
      expect(find.text('Menyimpan…'), findsOneWidget);
      expect(repository.updateCalls, 1);
      repository.pending!.completeError(StateError('failed'));
      await tester.pumpAndSettle();
      expect(find.text('Item gagal disimpan. Coba lagi.'), findsOneWidget);
      expect(find.text('Draft'), findsOneWidget);
      expect(save, findsOneWidget);
      expect(repository.saved, isNull);
    });

    testWidgets('$type category suggestions and save work above the keyboard', (
      tester,
    ) async {
      await open(tester, Brightness.light);
      tester.view.viewInsets = const FakeViewPadding(bottom: 310);
      await tester.enterText(category, 'Coff');
      await tester.pumpAndSettle();
      final option = find.widgetWithText(ListTile, 'Coffee Beans');
      for (final mode in [Brightness.light, Brightness.dark]) {
        tester.binding.platformDispatcher.platformBrightnessTestValue = mode;
        await tester.pumpAndSettle();
        expect(option.hitTestable(), findsOneWidget);
        expect(Theme.of(tester.element(option)).brightness, mode);
        expect(save.hitTestable(), findsOneWidget);
        expect(tester.getBottomLeft(save).dy, lessThan(490));
        expect(tester.takeException(), isNull);
      }
      await tester.tap(option);
      await tester.pumpAndSettle();
      await tester.tap(save);
      await tester.pumpAndSettle();
      expect(repository.saved?.category, 'Coffee Beans');
      expect(find.text(itemName), findsOneWidget);
    });

    if (product) {
      testWidgets('edit charges only the increase in stock value', (
        tester,
      ) async {
        await open(tester, Brightness.dark);
        final stock = find.byKey(const ValueKey('Stok Awal'));
        await tester.ensureVisible(stock);
        await tester.tap(find.byTooltip('Tambah stok'));
        await tester.tap(save);
        await tester.pumpAndSettle();
        expect(find.textContaining('Stok gagal disimpan.'), findsOneWidget);
        expect(tester.widget<TextFormField>(stock).controller!.text, '4');
        expect(repository.updateCalls, 0);
        await tester.enterText(stock, '3.5');
        await tester.tap(save);
        await tester.pumpAndSettle();
        expect(repository.saved?.stockQuantity, 3.5);
        expect(repository.saved?.preserveStock, isFalse);
      });
    } else {
      testWidgets('edit keeps an unknown service cost null', (tester) async {
        await open(tester, Brightness.dark, serviceCost: null);
        expect(find.byKey(const ValueKey('Stok Awal')), findsNothing);
        expect(find.byTooltip('Pindai barcode'), findsNothing);
        expect(
          tester.widget<CheckboxListTile>(find.byType(CheckboxListTile)).value,
          isFalse,
        );
        expect(
          tester
              .widget<TextFormField>(
                find.byKey(const ValueKey('Biaya Langsung per Layanan')),
              )
              .controller!
              .text,
          isEmpty,
        );
        await tester.tap(save);
        await tester.pumpAndSettle();
        expect(repository.updateCalls, 1);
        expect(repository.saved?.costPrice, isNull);
      });
    }

    for (final mode in [Brightness.light, Brightness.dark]) {
      testWidgets('$type screenshot ${mode.name}', (tester) async {
        await open(tester, mode, serviceCost: 10000);
        expect(find.text(itemName), findsOneWidget);
        expect(save.hitTestable(), findsOneWidget);
        final boundary =
            captureKey.currentContext!.findRenderObject()!
                as RenderRepaintBoundary;
        await tester.runAsync(() async {
          final image = await boundary.toImage(pixelRatio: 2);
          try {
            final png = (await image.toByteData(
              format: ui.ImageByteFormat.png,
            ))!;
            await File('$captureDirectory/$type-${mode.name}.png')
                .writeAsBytes(png.buffer.asUint8List());
          } finally {
            image.dispose();
          }
        });
      }, skip: captureDirectory == null);
    }
  }
}
