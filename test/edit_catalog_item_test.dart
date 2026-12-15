import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:pujangga_pos/app/theme/app_theme.dart';
import 'package:pujangga_pos/core/services/app_startup_service.dart';
import 'package:pujangga_pos/features/katalog/domain/entities/catalog_item.dart';
import 'package:pujangga_pos/features/katalog/domain/entities/catalog_item_draft.dart';
import 'package:pujangga_pos/features/katalog/domain/repositories/catalog_repository.dart';
import 'package:pujangga_pos/features/katalog/presentation/controllers/katalog_controller.dart';
import 'package:pujangga_pos/features/katalog/presentation/pages/item_form_page.dart';

// The repository only stores a draft in memory. Any attempt to open the actual
// application database fails through the provider override in every test.
class _CatalogRepository implements CatalogRepository {
  _CatalogRepository(this.item);
  final CatalogItem item;
  CatalogItemDraft? saved;
  Completer<void>? pending;

  @override
  Future<CatalogItem?> getItemById(String itemId) async => item;
  @override
  Future<List<CatalogItem>> getItems() async => [item];
  @override
  Future<void> updateItem(String itemId, CatalogItemDraft draft) async {
    expect(itemId, item.id);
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
  for (final type in ['barang', 'jasa']) {
    final product = type == 'barang';
    late _CatalogRepository repository;
    Future<void> open(WidgetTester tester, Brightness mode) async {
      final platform = tester.binding.platformDispatcher;
      addTearDown(platform.clearPlatformBrightnessTestValue);
      platform.platformBrightnessTestValue = mode;
      repository = _CatalogRepository(
        CatalogItem(
          id: 'item-1',
          name: 'Kopi',
          category: 'Coffee',
          itemType: type,
          sellingPrice: 15000,
          costPrice: product ? 6000 : 0,
          stockQuantity: product ? 3 : null,
          isActive: true,
          wholesalePrice: product ? 12500 : null,
          wholesaleMinQuantity: product ? 2 : null,
        ),
      );
      final router = GoRouter(
        routes: [
          GoRoute(
            path: '/',
            builder: (_, _) => const Scaffold(body: Text('Katalog')),
          ),
          GoRoute(
            path: '/edit',
            builder: (_, _) => const ItemFormPage(itemId: 'item-1'),
          ),
        ],
      );
      addTearDown(router.dispose);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            catalogRepositoryProvider.overrideWithValue(repository),
            appDatabaseProvider.overrideWith(
              (ref) => throw StateError('No database in this test'),
            ),
          ],
          child: MaterialApp.router(
            routerConfig: router,
            theme: AppTheme.light(),
            darkTheme: AppTheme.dark(),
          ),
        ),
      );
      router.push('/edit');
      await tester.pumpAndSettle();
    }

    final name = find.byType(TextFormField).first;
    final save = find.text('Simpan Perubahan');
    testWidgets(
      '$type retains input, focus and scroll across system themes then saves',
      (tester) async {
        await open(tester, Brightness.light);
        expect(find.text('Kopi'), findsOneWidget);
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
        await tester.enterText(name, 'Kopi Baru');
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
          expect(input.controller!.text, 'Kopi Baru');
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
        expect(repository.saved!.name, 'Kopi Baru');
        expect(repository.saved!.itemType, type);
        expect(repository.saved!.costPrice, repository.item.costPrice);
        expect(repository.saved!.preserveStock, product);
        expect(find.text('Katalog'), findsOneWidget);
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
      await tester.tap(find.byIcon(Icons.arrow_back));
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
      await tester.pumpAndSettle();
      tester.binding.platformDispatcher.platformBrightnessTestValue =
          Brightness.dark;
      await tester.pumpAndSettle();
      expect(find.text('Menyimpan...'), findsOneWidget);
      repository.pending!.completeError(StateError('failed'));
      await tester.pumpAndSettle();
      expect(find.text('Item gagal disimpan. Coba lagi.'), findsOneWidget);
      expect(find.text('Draft'), findsOneWidget);
      expect(save, findsOneWidget);
      expect(repository.saved, isNull);
    });
  }
}
