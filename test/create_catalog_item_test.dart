import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:pujangga_pos/app/router/app_router.dart';
import 'package:pujangga_pos/app/theme/app_theme.dart';
import 'package:pujangga_pos/core/services/app_startup_service.dart';
import 'package:pujangga_pos/features/katalog/domain/entities/catalog_item.dart';
import 'package:pujangga_pos/features/katalog/domain/entities/catalog_item_draft.dart';
import 'package:pujangga_pos/features/katalog/domain/repositories/catalog_repository.dart';
import 'package:pujangga_pos/features/katalog/presentation/controllers/katalog_controller.dart';
import 'package:pujangga_pos/features/katalog/presentation/pages/create_catalog_item_page.dart';
import 'package:pujangga_pos/features/katalog/presentation/pages/katalog_page.dart';
import 'package:pujangga_pos/features/laporan/domain/entities/capital_metrics.dart';
import 'package:pujangga_pos/features/laporan/presentation/controllers/laporan_controller.dart';

class _CatalogRepository implements CatalogRepository {
  final drafts = <CatalogItemDraft>[];
  Completer<void>? pendingWrite;

  @override
  Future<void> createItem(CatalogItemDraft draft) async {
    drafts.add(draft);
    await pendingWrite?.future;
  }

  @override
  Future<List<CatalogItem>> getItems() async => [
    for (final (index, draft) in drafts.indexed)
      CatalogItem(
        id: '$index',
        name: draft.name,
        category: draft.category,
        itemType: draft.itemType,
        sellingPrice: draft.sellingPrice,
        isActive: draft.isActive,
        stockQuantity: draft.stockQuantity,
        unitLabel: draft.unitLabel,
      ),
  ];

  @override
  Future<CatalogItem?> getItemById(String itemId) async => null;

  @override
  Future<void> updateItem(String itemId, CatalogItemDraft draft) =>
      throw UnimplementedError();

  @override
  Future<void> updateItemStatus({
    required String itemId,
    required bool isActive,
  }) => throw UnimplementedError();
}

Future<void> _mount(WidgetTester tester, _CatalogRepository repository) async {
  tester.view.physicalSize = const Size(360, 800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  final router = GoRouter(
    routes: [
      GoRoute(path: '/', builder: (_, _) => const KatalogPage()),
      GoRoute(
        path: AppRoutes.catalogCreate,
        pageBuilder: (_, state) => MaterialPage<CreatedCatalogItemType>(
          key: state.pageKey,
          child: const CreateCatalogItemPage(),
        ),
      ),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        appDatabaseProvider.overrideWith(
          (_) => throw StateError('Database disabled in form tests'),
        ),
        catalogRepositoryProvider.overrideWithValue(repository),
        businessProfileProvider.overrideWith((_) async => null),
        capitalMetricsProvider.overrideWith(
          (_) async => const CapitalMetrics(
            initialCapital: 800000,
            currentCash: 800000,
            currentStockValue: 0,
          ),
        ),
      ],
      child: MaterialApp.router(
        routerConfig: router,
        theme: AppTheme.light(),
        darkTheme: AppTheme.dark(),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _openForm(WidgetTester tester) async {
  await tester.tap(find.textContaining(RegExp(r'^Tambah Item(?: Pertama)?$')));
  await tester.pumpAndSettle();
}

Finder _field(String label) => find.byKey(ValueKey(label));

Future<void> _enter(WidgetTester tester, Finder field, String text) async {
  await tester.ensureVisible(field);
  await tester.enterText(field, text);
  await tester.pumpAndSettle();
}

Future<void> _enterRequired(WidgetTester tester, String name) async {
  await _enter(tester, _field('Nama Item'), name);
  await _enter(tester, _field('Kategori'), 'Kategori Uji');
  await _enter(tester, _field('Harga Jual'), '65000');
}

Future<void> _setBrightness(WidgetTester tester, Brightness brightness) async {
  addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
  tester.platformDispatcher.platformBrightnessTestValue = brightness;
  await tester.pumpAndSettle();
}

TextField _input(WidgetTester tester, String label) => tester.widget<TextField>(
  find.descendant(of: _field(label), matching: find.byType(TextField)),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    for (final family in ['Geist', 'Inter']) {
      final loader = FontLoader(family)
        ..addFont(rootBundle.load('assets/fonts/Geist.ttf'));
      await loader.load();
    }
  });

  testWidgets('Tema berubah saat keyboard terbuka pada lebar 360 dp', (
    tester,
  ) async {
    await _mount(tester, _CatalogRepository());
    await _openForm(tester);
    await _enterRequired(tester, 'Produk Uji');
    await _enter(tester, _field('Harga Modal'), '50000');
    await _enter(tester, _field('Stok Awal'), '8');
    addTearDown(tester.view.resetViewInsets);
    tester.view.viewInsets = const FakeViewPadding(bottom: 320);
    await tester.pumpAndSettle();
    await tester.ensureVisible(_field('Stok Awal'));
    await tester.pumpAndSettle();
    final position = tester.getTopLeft(_field('Stok Awal'));
    final scheme = AppTheme.darkScheme;
    for (final brightness in [Brightness.dark, Brightness.light]) {
      await _setBrightness(tester, brightness);
      final dark = brightness == Brightness.dark;
      final stock = _input(tester, 'Stok Awal');
      final editable = tester.widget<EditableText>(
        find.descendant(
          of: _field('Stok Awal'),
          matching: find.byType(EditableText),
        ),
      );
      expect(editable.focusNode.hasFocus, isTrue);
      expect(stock.controller!.text, '8');
      expect(_input(tester, 'Harga Modal').controller!.text, '50000');
      expect(tester.getTopLeft(_field('Stok Awal')), position);
      expect(
        stock.decoration!.fillColor,
        dark ? scheme.surfaceContainerHighest : Colors.white,
      );
      expect(
        tester
            .widget<AppBar>(find.byType(AppBar))
            .systemOverlayStyle!
            .statusBarIconBrightness,
        dark ? Brightness.light : Brightness.dark,
      );
      expect(find.text('Simpan Item').hitTestable(), findsOneWidget);
      expect(
        tester
            .getBottomLeft(find.widgetWithText(FilledButton, 'Simpan Item'))
            .dy,
        lessThanOrEqualTo(480),
      );
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('Validasi dan pilihan kategori mengikuti tema Android', (
    tester,
  ) async {
    final repository = _CatalogRepository();
    repository.drafts.add(
      const CatalogItemDraft(
        name: 'Kopi',
        category: 'Minuman',
        itemType: 'barang',
        sellingPrice: 10000,
        isActive: true,
      ),
    );
    await _mount(tester, repository);
    await _openForm(tester);
    await tester.tap(find.text('Simpan Item'));
    await tester.pumpAndSettle();
    await _setBrightness(tester, Brightness.dark);
    expect(find.text('Nama item wajib diisi.'), findsOneWidget);
    expect(
      _input(tester, 'Nama Item').decoration!.errorStyle!.color,
      AppTheme.darkScheme.error,
    );
    await _enter(tester, _field('Kategori'), 'Min');
    final option = find.widgetWithText(ListTile, 'Minuman');
    expect(
      tester.widget<ListTile>(option).textColor,
      AppTheme.darkScheme.onSurface,
    );
    await _setBrightness(tester, Brightness.light);
    expect(
      tester.widget<ListTile>(option).textColor,
      isNot(AppTheme.darkScheme.onSurface),
    );
    await tester.tap(option);
    await tester.pumpAndSettle();
    expect(_input(tester, 'Kategori').controller!.text, 'Minuman');
  });

  testWidgets('Gagal simpan di mode gelap mempertahankan isian', (
    tester,
  ) async {
    await _setBrightness(tester, Brightness.dark);
    final repository = _CatalogRepository();
    await _mount(tester, repository);
    await _openForm(tester);
    await _enterRequired(tester, 'Kopi');
    final pending = repository.pendingWrite = Completer<void>();
    await tester.tap(find.text('Simpan Item'));
    await tester.pumpAndSettle();
    pending.completeError(StateError('Write failed'));
    await tester.pumpAndSettle();
    expect(find.text('Item gagal disimpan. Coba lagi.'), findsOneWidget);
    expect(
      tester.widget<SnackBar>(find.byType(SnackBar)).backgroundColor,
      AppTheme.darkScheme.errorContainer,
    );
    expect(_input(tester, 'Nama Item').controller!.text, 'Kopi');
    expect(find.text('Simpan Item'), findsOneWidget);
  });

  testWidgets('Produk dimulai aktif dengan stok nol dan validasi inline', (
    tester,
  ) async {
    final repository = _CatalogRepository();
    await _mount(tester, repository);
    await _openForm(tester);

    final stock = _field('Stok Awal');
    expect(tester.widget<TextFormField>(stock).controller!.text, '0');
    expect(find.byTooltip('Pindai barcode'), findsOneWidget);
    expect(tester.widgetList<Switch>(find.byType(Switch)).last.value, isTrue);

    await tester.tap(find.text('Simpan Item'));
    await tester.pumpAndSettle();
    expect(find.text('Nama item wajib diisi.'), findsOneWidget);
    expect(find.text('Kategori wajib diisi.'), findsOneWidget);
    expect(find.text('Harga jual harus lebih dari 0.'), findsOneWidget);
    expect(tester.getTopLeft(_field('Nama Item')).dy, lessThan(360));

    await _enterRequired(tester, 'Produk Uji');
    await _enter(tester, _field('Harga Jual'), 'NaN');
    await tester.tap(find.text('Simpan Item'));
    await tester.pumpAndSettle();
    expect(find.text('Harga jual harus lebih dari 0.'), findsOneWidget);
    expect(repository.drafts, isEmpty);

    final wholesaleSwitch = find.byType(Switch).first;
    await tester.ensureVisible(wholesaleSwitch);
    await tester.tap(wholesaleSwitch);
    await tester.pumpAndSettle();
    expect(_field('Harga Grosir'), findsOneWidget);
    expect(_field('Min. Pembelian'), findsOneWidget);
  });

  const serviceCost = 'Biaya Langsung per Layanan';

  Future<_CatalogRepository> openService(WidgetTester tester) async {
    final repository = _CatalogRepository();
    await _mount(tester, repository);
    await _openForm(tester);
    await tester.tap(find.text('Layanan'));
    await tester.pumpAndSettle();
    await _enterRequired(tester, 'Kalibrasi');
    await _enter(tester, _field('Label Jasa'), 'mesin');
    return repository;
  }

  testWidgets('Validasi biaya layanan mengikuti tema', (tester) async {
    final repository = await openService(tester);
    await _enter(tester, _field(serviceCost), '-1');
    await tester.tap(find.text('Simpan Item'));
    await tester.pumpAndSettle();
    expect(repository.drafts, isEmpty);
    await _setBrightness(tester, Brightness.dark);
    final scheme = AppTheme.darkScheme;
    expect(
      find.text('Biaya harus berupa angka nol atau positif.'),
      findsOneWidget,
    );
    expect(
      _input(tester, serviceCost).decoration!.errorStyle!.color,
      scheme.error,
    );
  });

  testWidgets('Layanan mempertahankan biaya dan fokus saat tema berubah', (
    tester,
  ) async {
    await openService(tester);
    final scheme = AppTheme.darkScheme;
    await _enter(tester, _field(serviceCost), '25000');
    addTearDown(tester.view.resetViewInsets);
    tester.view.viewInsets = const FakeViewPadding(bottom: 320);
    await tester.pumpAndSettle();
    await tester.ensureVisible(_field(serviceCost));
    await tester.pumpAndSettle();
    final position = tester.getTopLeft(_field(serviceCost));
    for (final brightness in [Brightness.light, Brightness.dark]) {
      await _setBrightness(tester, brightness);
      final input = _input(tester, serviceCost);
      expect(input.controller!.text, '25000');
      expect(
        input.decoration!.fillColor,
        brightness == Brightness.dark
            ? scheme.surfaceContainerHighest
            : Colors.white,
      );
      final editable = tester.widget<EditableText>(
        find.descendant(
          of: _field(serviceCost),
          matching: find.byType(EditableText),
        ),
      );
      expect(editable.focusNode.hasFocus, isTrue);
      expect(tester.getTopLeft(_field(serviceCost)), position);
      expect(find.text('Simpan Item').hitTestable(), findsOneWidget);
    }
  });

  testWidgets('Opsi Rp0 mengikuti tema dan memulihkan biaya layanan', (
    tester,
  ) async {
    await _setBrightness(tester, Brightness.dark);
    final repository = await openService(tester);
    final scheme = AppTheme.darkScheme;
    await _enter(tester, _field(serviceCost), '25000');
    final option = find.byType(CheckboxListTile);
    await tester.ensureVisible(option);
    await tester.tap(option);
    await tester.pumpAndSettle();
    final disabled = _input(tester, serviceCost);
    expect(disabled.enabled, isFalse);
    expect(disabled.controller!.text, '0');
    expect(disabled.style!.color, scheme.onSurfaceVariant);
    expect(disabled.decoration!.fillColor, const Color(0xFF161F29));
    expect(
      disabled.decoration!.disabledBorder!.borderSide.color,
      scheme.outlineVariant,
    );
    expect(tester.widget<CheckboxListTile>(option).activeColor, scheme.primary);
    expect(
      tester.widget<CheckboxListTile>(option).checkColor,
      scheme.onPrimary,
    );
    await _setBrightness(tester, Brightness.light);
    expect(tester.widget<CheckboxListTile>(option).value, isTrue);
    expect(
      _input(tester, serviceCost).decoration!.fillColor,
      const Color(0xFFEFF2F3),
    );
    await tester.tap(option);
    await tester.pumpAndSettle();
    expect(_input(tester, serviceCost).controller!.text, '25000');
    await tester.tap(find.text('Simpan Item'));
    await tester.pumpAndSettle();
    expect(repository.drafts.single.costPrice, 25000);
    expect(repository.drafts.single.unitLabel, 'mesin');
    expect(find.text('Item baru berhasil disimpan.'), findsOneWidget);
  });

  testWidgets(
    'Gagal simpan layanan setelah tema berubah mempertahankan isian',
    (tester) async {
      final repository = await openService(tester);
      final scheme = AppTheme.darkScheme;
      await _enter(tester, _field(serviceCost), '25000');
      final pending = repository.pendingWrite = Completer<void>();
      await tester.tap(find.text('Simpan Item'));
      await tester.pumpAndSettle();
      expect(find.text('Menyimpan…'), findsOneWidget);
      await _setBrightness(tester, Brightness.dark);
      pending.completeError(StateError('Write failed'));
      await tester.pumpAndSettle();
      expect(find.text('Item gagal disimpan. Coba lagi.'), findsOneWidget);
      expect(
        tester.widget<SnackBar>(find.byType(SnackBar)).backgroundColor,
        scheme.errorContainer,
      );
      expect(_input(tester, 'Label Jasa').controller!.text, 'mesin');
      expect(_input(tester, serviceCost).controller!.text, '25000');
    },
  );

  for (final zeroCost in [false, true]) {
    testWidgets(
      'Layanan menyimpan ${zeroCost ? 'nol' : 'null'} dan tampil di tab Layanan',
      (tester) async {
        if (zeroCost) await _setBrightness(tester, Brightness.dark);
        final repository = _CatalogRepository();
        await _mount(tester, repository);
        await _enter(tester, find.byType(TextField), 'Pencarian lama');
        await _openForm(tester);
        await tester.tap(find.text('Layanan'));
        await tester.pumpAndSettle();

        expect(_field('Stok Awal'), findsNothing);
        expect(find.byTooltip('Pindai barcode'), findsNothing);
        expect(_field('Label Jasa'), findsOneWidget);

        await _enterRequired(tester, 'Layanan Uji');
        final cost = find.descendant(
          of: _field('Biaya Langsung per Layanan'),
          matching: find.byType(TextField),
        );
        if (zeroCost) {
          final option = find.text('Tanpa biaya dasar — Rp0');
          await tester.ensureVisible(option);
          await tester.tap(option);
          await tester.pumpAndSettle();
        }
        expect(tester.widget<TextField>(cost).enabled, !zeroCost);

        final wholesaleSwitch = find.byType(Switch).first;
        await tester.ensureVisible(wholesaleSwitch);
        await tester.tap(wholesaleSwitch);
        await tester.pumpAndSettle();
        await _enter(tester, _field('Harga Grosir'), '55000');
        await _enter(tester, _field('Min. Pembelian'), '2');
        await tester.tap(find.text('Simpan Item'));
        await tester.pumpAndSettle();

        final draft = repository.drafts.single;
        expect(draft.costPrice, zeroCost ? 0 : null);
        expect(draft.stockQuantity, isNull);
        expect(draft.barcode, isNull);
        expect(draft.wholesalePrice, 55000);
        expect(draft.wholesaleMinQuantity, 2);
        expect(find.text('Layanan Uji'), findsOneWidget);
        if (zeroCost) {
          expect(
            tester.widget<SnackBar>(find.byType(SnackBar)).backgroundColor,
            AppTheme.darkScheme.surface,
          );
        }
        expect(find.text('Item baru berhasil disimpan.'), findsOneWidget);
        expect(
          tester
              .widget<EditableText>(find.byType(EditableText))
              .focusNode
              .hasFocus,
          isFalse,
        );
        expect(
          tester.widget<TextField>(find.byType(TextField)).controller!.text,
          isEmpty,
        );
      },
    );
  }

  testWidgets(
    'Kas kurang mempertahankan draft dan retry hanya menulis sekali',
    (tester) async {
      final repository = _CatalogRepository();
      await _mount(tester, repository);
      await _openForm(tester);
      await _enterRequired(tester, 'Produk Uji');
      await _enter(tester, _field('Harga Modal'), '50000');
      await _enter(tester, _field('Stok Awal'), '24');
      await tester.tap(find.text('Simpan Item'));
      await tester.pumpAndSettle();

      await _setBrightness(tester, Brightness.dark);
      expect(
        tester.widget<Icon>(find.byIcon(Icons.error_outline)).color,
        AppTheme.darkScheme.error,
      );
      expect(find.textContaining('Sisa kas Rp800.000'), findsOneWidget);
      expect(find.textContaining('Rp1.200.000'), findsOneWidget);
      expect(repository.drafts, isEmpty);
      expect(
        tester.widget<TextFormField>(_field('Nama Item')).controller!.text,
        'Produk Uji',
      );
      expect(
        tester.widget<TextFormField>(_field('Stok Awal')).controller!.text,
        '24',
      );

      await _enter(tester, _field('Stok Awal'), '16');
      final pending = repository.pendingWrite = Completer<void>();
      final submit = find.widgetWithText(FilledButton, 'Simpan Item');
      final onPressed = tester.widget<FilledButton>(submit).onPressed!;
      onPressed();
      onPressed();
      await tester.pumpAndSettle();

      final saving = find.widgetWithText(FilledButton, 'Menyimpan…');
      expect(tester.widget<FilledButton>(saving).onPressed, isNull);
      expect(repository.drafts.single.stockQuantity, 16);
      pending.complete();
      await tester.pumpAndSettle();
      expect(find.text('Produk Uji'), findsOneWidget);
      expect(find.text('Item baru berhasil disimpan.'), findsOneWidget);
      expect(
        tester.widget<SnackBar>(find.byType(SnackBar)).backgroundColor,
        AppTheme.darkScheme.surface,
      );
    },
  );
}
