import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:pujangga_pos/app/router/app_router.dart';
import 'package:pujangga_pos/app/theme/app_theme.dart';
import 'package:pujangga_pos/app/theme/app_semantic_colors.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:pujangga_pos/core/services/app_startup_service.dart';
import 'package:pujangga_pos/core/utils/currency_formatter.dart';
import 'package:pujangga_pos/features/transaksi/domain/services/receipt_text_formatter.dart';
import 'package:pujangga_pos/features/transaksi/presentation/controllers/receipt_share_controller.dart';
import 'package:pujangga_pos/features/transaksi/presentation/controllers/transaksi_controller.dart';
import 'package:pujangga_pos/features/transaksi/presentation/pages/transaksi_berhasil_page.dart';
import 'package:share_plus/share_plus.dart';

import 'receipt_fixtures.dart';

void main() {
  setUpAll(() => initializeDateFormatting('id_ID'));
  late ReceiptRepository repository;
  late Completer<ShareResult> pending;
  final payloads = <ShareParams>[];

  Future<void> openReceipt(WidgetTester tester, String method) async {
    repository = ReceiptRepository()..stored = receipt(method: method);
    pending = Completer<ShareResult>();
    payloads.clear();
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
    final router = GoRouter(
      initialLocation: AppRoutes.transaction,
      routes: [
        GoRoute(path: AppRoutes.home, builder: (_, _) => const Text('Home')),
        GoRoute(
          path: AppRoutes.transaction,
          builder: (_, _) => const Text('Cart'),
          routes: [
            GoRoute(
              path: 'success',
              builder: (_, _) =>
                  const TransaksiBerhasilPage(invoiceNumber: 'INV-STORED-55'),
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
            (_) => throw StateError('No runtime DB'),
          ),
          transactionRepositoryProvider.overrideWithValue(repository),
          businessProfileProvider.overrideWith((_) async => profile),
          receiptShareLauncherProvider.overrideWithValue((params) {
            payloads.add(params);
            return pending.future;
          }),
        ],
        child: MaterialApp.router(
          theme: AppTheme.light(),
          darkTheme: AppTheme.dark(),
          routerConfig: router,
        ),
      ),
    );
    router.go(AppRoutes.transactionSuccess);
    await tester.pumpAndSettle();
  }

  for (final method in ['tunai', 'qris', 'transfer', 'ewallet', 'kartu']) {
    testWidgets('receipt follows system brightness for $method', (
      tester,
    ) async {
      await openReceipt(tester, method);
      for (final mode in [
        Brightness.light,
        Brightness.dark,
        Brightness.light,
      ]) {
        tester.platformDispatcher.platformBrightnessTestValue = mode;
        await tester.pumpAndSettle();
        final dark = mode == Brightness.dark;
        final theme = dark ? AppTheme.dark() : AppTheme.light();
        expect(
          tester.widget<Card>(find.byType(Card)).color,
          dark ? theme.colorScheme.surface : Colors.white,
        );
        expect(find.text('INV-STORED-55'), findsOneWidget);
        expect(
          find.text(ReceiptTextFormatter.paymentLabel(method)),
          findsOneWidget,
        );
        expect(find.text('Rp500'), findsOneWidget);
        expect(find.text(CurrencyFormatter.format(26500)), findsOneWidget);
        for (final label in ['Jumlah Diterima', 'Kembalian', 'Rp3.500']) {
          expect(
            find.text(label),
            method == 'tunai' ? findsOneWidget : findsNothing,
          );
        }
        if (dark) {
          expect(
            tester.widget<Text>(find.text('Rp26.500')).style?.color,
            theme.colorScheme.onSurface,
          );
          if (method == 'tunai') {
            expect(
              tester.widget<Text>(find.text('Rp3.500')).style?.color,
              AppSemanticColors.dark.success.foreground,
            );
          }
        }
        expect(tester.takeException(), isNull);
      }
      expect(repository.invoices, ['INV-STORED-55']);
      expect(repository.writes, 0);
    });
  }

  testWidgets('pending share survives theme change and can retry', (
    tester,
  ) async {
    await openReceipt(tester, 'tunai');
    final share = find.text('Bagikan Struk');
    await tester.ensureVisible(share);
    await tester.pumpAndSettle();
    expect(share.hitTestable(), findsOneWidget);
    await tester.tap(share);
    await tester.pumpAndSettle();
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<OutlinedButton>(
            find.ancestor(
              of: share,
              matching: find.bySubtype<OutlinedButton>(),
            ),
          )
          .onPressed,
      isNull,
    );
    expect(
      payloads.single.text,
      const ReceiptTextFormatter().format(receipt(), profile),
    );
    pending.complete(const ShareResult('', ShareResultStatus.unavailable));
    await tester.pumpAndSettle();
    expect(find.text('Berbagi struk tidak tersedia.'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    pending = Completer<ShareResult>();
    await tester.ensureVisible(share);
    await tester.pumpAndSettle();
    expect(share.hitTestable(), findsOneWidget);
    await tester.tap(share);
    await tester.pumpAndSettle();
    pending.complete(const ShareResult('', ShareResultStatus.success));
    await tester.pumpAndSettle();
    expect(payloads.last.text, payloads.first.text);
    expect(payloads, hasLength(2));
    expect(find.text('Pembayaran Berhasil'), findsOneWidget);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.text('Cart'), findsOneWidget);
    expect(repository.writes, 0);
  });

  for (final action in ['Transaksi Baru', 'Selesai']) {
    testWidgets('dark receipt navigation via $action', (tester) async {
      await openReceipt(tester, 'qris');
      tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
      await tester.pumpAndSettle();
      await tester.tap(find.text(action));
      await tester.pumpAndSettle();
      expect(find.text(action == 'Selesai' ? 'Home' : 'Cart'), findsOneWidget);
      expect(repository.writes, 0);
    });
  }
}
