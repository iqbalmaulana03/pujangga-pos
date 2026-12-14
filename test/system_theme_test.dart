import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:pujangga_pos/app/app.dart';
import 'package:pujangga_pos/app/router/app_router.dart';
import 'package:pujangga_pos/app/theme/app_semantic_colors.dart';
import 'package:pujangga_pos/app/theme/app_theme.dart';
import 'package:pujangga_pos/app/theme/catalog_theme.dart';
import 'package:pujangga_pos/core/services/app_startup_service.dart';
import 'package:pujangga_pos/features/pengaturan/domain/entities/app_settings.dart';
import 'package:pujangga_pos/features/pengaturan/presentation/controllers/pengaturan_settings_controller.dart';
import 'package:pujangga_pos/shared/widgets/main_navigation_shell.dart';

void checkContrast(Color a, Color b, [double minimum = 4.5]) {
  final x = a.computeLuminance();
  final y = b.computeLuminance();
  expect(
    (max(x, y) + .05) / (min(x, y) + .05),
    greaterThanOrEqualTo(minimum),
    reason: '$a against $b',
  );
}

Widget isolatedApp(Future<AppStartupState> Function() start) => ProviderScope(
  overrides: [
    appDatabaseProvider.overrideWith(
      (_) => throw StateError('No database in theme tests'),
    ),
    appStartupProvider.overrideWith((_) => start()),
    appSettingsProvider.overrideWith(
      (_) async => const AppSettings(
        currencyCode: 'IDR',
        currencySymbol: 'Rp',
        defaultTaxPercent: 0,
        stockAllowNegative: false,
      ),
    ),
  ],
  child: const PujanggaPosApp(),
);

void main() {
  for (final theme in [AppTheme.light(), AppTheme.dark()]) {
    test('contrast and system bars in ${theme.brightness}', () {
      final colors = theme.colorScheme;
      final status = theme.extension<AppSemanticColors>()!;
      for (final pair in [
        status.success,
        status.warning,
        status.danger,
        status.neutral,
      ]) {
        checkContrast(pair.foreground, pair.background);
      }
      checkContrast(colors.onSurface, theme.scaffoldBackgroundColor);
      checkContrast(colors.onSurfaceVariant, colors.surface);
      checkContrast(colors.onPrimary, colors.primary);
      checkContrast(colors.primary, colors.surface);
      final icons = theme.brightness == Brightness.dark
          ? Brightness.light
          : Brightness.dark;
      final overlay = theme.appBarTheme.systemOverlayStyle!;
      expect(overlay.statusBarIconBrightness, icons);
      expect(overlay.systemNavigationBarIconBrightness, icons);
      if (theme.brightness == Brightness.dark) {
        checkContrast(colors.primary, colors.secondaryContainer);
        checkContrast(colors.outline, theme.inputDecorationTheme.fillColor!, 3);
        checkContrast(colors.error, theme.inputDecorationTheme.fillColor!);
        checkContrast(colors.onSurface, theme.dialogTheme.backgroundColor!);
        checkContrast(
          colors.onSurface,
          theme.bottomSheetTheme.modalBackgroundColor!,
        );
        checkContrast(
          theme.snackBarTheme.contentTextStyle!.color!,
          theme.snackBarTheme.backgroundColor!,
        );
        expect(
          theme.bottomSheetTheme.modalBarrierColor,
          theme.dialogTheme.barrierColor,
        );
        expect(theme.dialogTheme.barrierColor!.a, greaterThan(0));
      }
    });
  }

  testWidgets('loading and failure follow Android and retry works', (
    tester,
  ) async {
    final platform = tester.binding.platformDispatcher;
    addTearDown(platform.clearPlatformBrightnessTestValue);
    platform.platformBrightnessTestValue = Brightness.dark;
    final pending = Completer<AppStartupState>();
    var attempts = 0;
    await tester.pumpWidget(
      isolatedApp(() async {
        if (++attempts == 1) return pending.future;
        return const AppStartupState(hasBusinessProfile: false);
      }),
    );
    expect(
      Theme.of(tester.element(find.byType(CircularProgressIndicator)))
          .brightness,
      Brightness.dark,
    );
    pending.completeError(StateError('startup failed'));
    await tester.pumpAndSettle();
    final retry = find.text('Coba Lagi');
    expect(Theme.of(tester.element(retry)).brightness, Brightness.dark);
    platform.platformBrightnessTestValue = Brightness.light;
    await tester.pumpAndSettle();
    expect(Theme.of(tester.element(retry)).brightness, Brightness.light);
    await tester.tap(retry);
    await tester.pumpAndSettle();
    expect(find.byType(EditableText), findsOneWidget);
  });

  testWidgets(
    'Android changes preserve the open setup route, focus and draft',
    (tester) async {
      final platform = tester.binding.platformDispatcher;
      addTearDown(platform.clearPlatformBrightnessTestValue);
      platform.platformBrightnessTestValue = Brightness.light;
      await tester.pumpWidget(
        isolatedApp(
          () async => const AppStartupState(hasBusinessProfile: false),
        ),
      );
      await tester.pumpAndSettle();
      final field = find.byType(EditableText);
      final router = GoRouter.of(tester.element(field));
      await tester.enterText(field, 'Kedai Pujangga');
      for (final mode in [Brightness.dark, Brightness.light]) {
        platform.platformBrightnessTestValue = mode;
        await tester.pumpAndSettle();
        final context = tester.element(field);
        expect(Theme.of(context).brightness, mode);
        expect(GoRouter.of(context), same(router));
        expect(router.state.uri.path, AppRoutes.setup);
        final input = tester.widget<EditableText>(field);
        final theme = Theme.of(context);
        final colors = theme.colorScheme;
        final fill = theme.inputDecorationTheme.fillColor!;
        checkContrast(input.style.color!, fill);
        checkContrast(colors.onSurfaceVariant, fill);
        checkContrast(colors.error, fill);
        checkContrast(colors.onPrimary, colors.primary);
        checkContrast(colors.onSecondaryContainer, colors.secondaryContainer);
        checkContrast(colors.primary, colors.secondaryContainer, 3);
        expect(input.controller.text, 'Kedai Pujangga');
        expect(input.focusNode.hasFocus, isTrue);
      }
    },
  );

  testWidgets('both navigation variants retain the selected destination', (
    tester,
  ) async {
    final platform = tester.binding.platformDispatcher;
    addTearDown(platform.clearPlatformBrightnessTestValue);
    platform.platformBrightnessTestValue = Brightness.dark;
    const labels = ['Beranda', 'Katalog', 'Transaksi', 'Stok', 'Laporan'];
    final router = GoRouter(
      initialLocation: '/0',
      routes: [
        StatefulShellRoute.indexedStack(
          builder: (_, _, shell) => MainNavigationShell(navigationShell: shell),
          branches: [
            for (var i = 0; i < labels.length; i++)
              StatefulShellBranch(
                routes: [
                  GoRoute(path: '/$i', builder: (_, _) => Text('Branch $i')),
                ],
              ),
          ],
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWith(
            (_) => throw StateError('No database in navigation test'),
          ),
          businessProfileProvider.overrideWith((_) async => null),
        ],
        child: MaterialApp.router(
          theme: AppTheme.light(),
          darkTheme: AppTheme.dark(),
          routerConfig: router,
        ),
      ),
    );
    await tester.pumpAndSettle();
    for (var i = 0; i < labels.length; i++) {
      await tester.tap(find.text(labels[i]));
      await tester.pumpAndSettle();
      for (final mode in [Brightness.light, Brightness.dark]) {
        platform.platformBrightnessTestValue = mode;
        await tester.pumpAndSettle();
        final bar = find.byType(NavigationBar);
        final context = tester.element(bar);
        final nav = tester.widget<NavigationBar>(bar);
        expect(nav.selectedIndex, i);
        expect(nav.destinations, hasLength(5));
        expect(find.text('Branch $i'), findsOneWidget);
        final style = NavigationBarTheme.of(context);
        final background = nav.backgroundColor ?? style.backgroundColor!;
        expect(
          background,
          mode == Brightness.dark ? const Color(0xFF19232E) : Colors.white,
        );
        for (final state in [
          <WidgetState>{},
          {WidgetState.selected},
        ]) {
          checkContrast(
            style.labelTextStyle!.resolve(state)!.color!,
            background,
          );
          checkContrast(style.iconTheme!.resolve(state)!.color!, background, 3);
        }
      }
    }
  });

  testWidgets('history navigation stays dark inside catalog overrides', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark(),
        home: Builder(
          builder: (context) => Theme(
            data: CatalogTheme.of(context),
            child: Scaffold(
              bottomNavigationBar: CatalogNavigationBar(
                selectedIndex: 2,
                onDestinationSelected: (_) {},
              ),
            ),
          ),
        ),
      ),
    );
    final bar = NavigationBarTheme.of(
      tester.element(find.byType(NavigationBar)),
    );
    expect(bar.backgroundColor, const Color(0xFF19232E));
    expect(
      bar.iconTheme!.resolve({WidgetState.selected})!.color,
      const Color(0xFF9BB9FF),
    );
  });

  testWidgets(
    'catalog controls keep readable labels on light surfaces in dark mode',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.dark(),
          home: Builder(
            builder: (context) => Theme(
              data: CatalogTheme.of(context),
              child: Scaffold(
                body: Column(
                  children: [
                    for (final selected in [true, false])
                      ChoiceChip(
                        label: Text(selected ? 'Semua' : 'Barang'),
                        selected: selected,
                        selectedColor: CatalogTheme.selection,
                        onSelected: (_) {},
                      ),
                    const TextField(
                      decoration: InputDecoration(hintText: 'Cari barang'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      for (final label in ['Semua', 'Barang', 'Cari barang']) {
        final text = tester.widget<RichText>(
          find.descendant(
            of: find.text(label),
            matching: find.byType(RichText),
          ),
        );
        checkContrast(
          text.text.style!.color!,
          label == 'Semua' ? CatalogTheme.selection : Colors.white,
        );
      }
      checkContrast(Colors.white, CatalogTheme.accent);
    },
  );
}
