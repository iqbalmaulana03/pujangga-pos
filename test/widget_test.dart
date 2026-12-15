import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pujangga_pos/app/app.dart';
import 'package:pujangga_pos/core/errors/app_exception.dart';
import 'package:pujangga_pos/core/services/app_startup_service.dart';
import 'package:pujangga_pos/features/pengaturan/domain/entities/app_settings.dart';
import 'package:pujangga_pos/features/pengaturan/presentation/controllers/pengaturan_settings_controller.dart';
import 'package:pujangga_pos/features/laporan/domain/entities/dashboard_summary.dart';
import 'package:pujangga_pos/features/laporan/presentation/controllers/laporan_controller.dart';
import 'package:pujangga_pos/features/setup_usaha/domain/entities/business_profile.dart';
import 'package:pujangga_pos/features/setup_usaha/domain/repositories/business_profile_repository.dart';
import 'package:pujangga_pos/features/pengaturan/domain/repositories/settings_repository.dart';
import 'package:pujangga_pos/features/riwayat/presentation/controllers/riwayat_controller.dart';
import 'package:pujangga_pos/features/riwayat/presentation/models/riwayat_state.dart';
import 'package:pujangga_pos/features/stok/presentation/controllers/stok_controller.dart';
import 'package:pujangga_pos/features/stok/presentation/models/stok_state.dart';

const _startLabel = 'Mulai Bisnis Saya';
const _nameError = 'Nama usaha wajib diisi.';
const _categoryError = 'Pilih kategori bisnis.';
const _saveError = 'Gagal menyimpan profil uji.';

class _SetupStore implements BusinessProfileRepository, SettingsRepository {
  final pending = Completer<void>();
  final submissions = <BusinessProfile>[];
  final currencies = <String>[];
  BusinessProfile? profile;
  AppSettings settings = const AppSettings(
    currencyCode: 'IDR',
    currencySymbol: 'Rp',
    defaultTaxPercent: 0,
    stockAllowNegative: false,
  );

  @override
  Future<bool> hasProfile() async => profile != null;

  @override
  Future<BusinessProfile?> getProfile() async => profile;

  @override
  Future<AppSettings> getSettings() async => settings;

  @override
  Future<void> saveSettings(AppSettings value) async {
    settings = value;
    currencies.add(value.currencyCode);
  }

  @override
  Future<void> saveProfile(BusinessProfile value) async {
    submissions.add(value);
    if (submissions.length == 1) {
      await pending.future;
      throw const AppException('test_save_failed', _saveError);
    }
    profile = value;
  }
}

class _EmptyHistory extends RiwayatController {
  @override
  Future<RiwayatState> build() async => const RiwayatState();
}

class _EmptyStock extends StokController {
  @override
  Future<StokState> build() async => const StokState();
}

final _noDatabase = appDatabaseProvider.overrideWith(
  (_) => throw StateError('No database in widget tests'),
);

Future<void> _openSetup(WidgetTester tester, {_SetupStore? store}) async {
  final data = store ?? _SetupStore();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        _noDatabase,
        settingsRepositoryProvider.overrideWithValue(data),
        businessProfileRepositoryProvider.overrideWithValue(data),
        appStartupProvider.overrideWith(
          (_) async =>
              AppStartupState(hasBusinessProfile: await data.hasProfile()),
        ),
        riwayatControllerProvider.overrideWith(_EmptyHistory.new),
        stokControllerProvider.overrideWith(_EmptyStock.new),
        dashboardSummaryProvider.overrideWith(
          (_) async => const DashboardSummary(
            revenueToday: 0,
            transactionCountToday: 0,
            topItemName: null,
            topItemQuantity: 0,
            topPaymentMethod: null,
            marginToday: 0,
            marginTodayIsComplete: true,
          ),
        ),
      ],
      child: const PujanggaPosApp(),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    final geist = FontLoader('Geist')
      ..addFont(rootBundle.load('assets/fonts/Geist.ttf'));
    await geist.load();
  });

  for (final height in [640.0, 800.0]) {
    testWidgets(
      'setup terlihat penuh tanpa gulir pada 360 × ${height.toInt()} dp',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = Size(360, height + 48);
        tester.view.padding = const FakeViewPadding(top: 24, bottom: 24);
        addTearDown(tester.view.reset);
        await _openSetup(tester);

        final screen = Rect.fromLTRB(0, 24, 360, height + 24);
        final sections = [
          'Pujangga-POS',
          'Siapkan bisnis Anda',
          'Nama usaha',
          'Kategori bisnis',
          'Mata uang',
          'IDR — Rupiah (Rp)',
          _startLabel,
          'Data usaha tersimpan di perangkat ini.',
        ];
        double lastTop = 0;
        for (final text in sections) {
          final bounds = tester.getRect(find.text(text));
          expect(bounds.left, greaterThanOrEqualTo(screen.left));
          expect(bounds.right, lessThanOrEqualTo(screen.right));
          expect(bounds.top, greaterThanOrEqualTo(screen.top));
          expect(bounds.bottom, lessThanOrEqualTo(screen.bottom), reason: text);
          expect(bounds.top, greaterThan(lastTop), reason: text);
          lastTop = bounds.top;
        }

        final fish = tester.getRect(find.text('Toko Ikan'));
        final cafe = tester.getRect(find.text('Kedai Kopi'));
        final hardware = tester.getRect(find.text('Toko Bangunan'));
        final groceries = tester.getRect(find.text('Toko Kelontong'));
        final barber = tester.getRect(
          find.widgetWithText(OutlinedButton, 'Pangkas Rambut'),
        );
        expect(fish.top, cafe.top);
        expect(hardware.top, groceries.top);
        expect(fish.top, lessThan(hardware.top));
        expect(hardware.top, lessThan(barber.top));
        expect(barber.width, 328);
        expect(barber.height, greaterThanOrEqualTo(48));

        final scroll = tester.state<ScrollableState>(
          find.byType(Scrollable).first,
        );
        expect(scroll.position.maxScrollExtent, 0);
        final name = find.byType(TextFormField);
        await tester.showKeyboard(name);
        tester.view.viewInsets = const FakeViewPadding(bottom: 316);
        tester.view.padding = const FakeViewPadding(top: 24);
        await tester.enterText(name, 'Kedai Kopi Senja');
        await tester.pumpAndSettle();
        expect(find.text('Kedai Kopi Senja'), findsOneWidget);
        expect(tester.getRect(name).bottom, lessThan(height + 48 - 316));
        expect(scroll.position.maxScrollExtent, greaterThan(0));

        FocusManager.instance.primaryFocus?.unfocus();
        tester.view.resetViewInsets();
        tester.view.padding = const FakeViewPadding(top: 24, bottom: 24);
        await tester.pumpAndSettle();
        expect(scroll.position.pixels, 0);
        expect(scroll.position.maxScrollExtent, 0);
        expect(find.text(_startLabel).hitTestable(), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('setup menjaga isian dan membuka Beranda setelah coba lagi', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 800);
    addTearDown(tester.view.reset);
    final store = _SetupStore();
    final platform = tester.binding.platformDispatcher;
    addTearDown(platform.clearPlatformBrightnessTestValue);
    platform.platformBrightnessTestValue = Brightness.dark;
    await _openSetup(tester, store: store);
    final name = find.byType(TextFormField);
    final start = find.text(_startLabel);
    await tester.enterText(name, '   ');
    await tester.tap(start);
    await tester.pumpAndSettle();
    expect(find.text(_nameError), findsOneWidget);
    expect(find.text(_categoryError), findsOneWidget);
    expect(store.submissions, isEmpty);

    await tester.enterText(name, ' Kedai Kopi Senja ');
    await tester.pumpAndSettle();
    expect(find.text(_nameError), findsNothing);
    expect(find.text(_categoryError), findsOneWidget);
    await tester.tap(find.text('Kedai Kopi'));
    await tester.pumpAndSettle();
    expect(find.text(_categoryError), findsNothing);
    await tester.tap(find.text('IDR — Rupiah (Rp)'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(r'SGD — Singapore Dollar (S$)').last);
    await tester.pumpAndSettle();

    for (final mode in [Brightness.light, Brightness.dark]) {
      platform.platformBrightnessTestValue = mode;
      await tester.pumpAndSettle();
      final theme = Theme.of(tester.element(name));
      final dark = mode == Brightness.dark;
      expect(theme.brightness, mode);
      expect(
        theme.inputDecorationTheme.fillColor,
        dark ? const Color(0xFF202D3A) : Colors.white,
      );
      expect(
        tester.widget<EditableText>(find.byType(EditableText)).style.color,
        dark ? const Color(0xFFEDF3F9) : const Color(0xFF1B1C1A),
      );
      final tile = tester.widget<OutlinedButton>(
        find.widgetWithText(OutlinedButton, 'Kedai Kopi'),
      );
      expect(
        tile.style!.backgroundColor!.resolve({}),
        dark ? const Color(0xFF263C63) : const Color(0xFFDBE1FF),
      );
      expect(
        tester.widget<Text>(find.text('Kedai Kopi')).style!.color,
        dark ? const Color(0xFFBED1FF) : const Color(0xFF2157D5),
      );
      expect(find.text(r'SGD — Singapore Dollar (S$)'), findsOneWidget);
      expect(
        tester.widget<TextFormField>(name).controller!.text,
        ' Kedai Kopi Senja ',
      );
    }
    await tester.tap(start);
    await tester.tap(start);
    await tester.pump();
    expect(store.submissions, hasLength(1));
    expect(find.text('Menyimpan…'), findsOneWidget);
    for (final mode in [Brightness.light, Brightness.dark]) {
      platform.platformBrightnessTestValue = mode;
      // The button animates its own Material after the app theme changes.
      // pumpAndSettle cannot finish while the spinner is active.
      await tester.pump();
      await tester.pump(kThemeAnimationDuration);
      await tester.pump(kThemeAnimationDuration);
      final saving = find.text('Menyimpan…');
      expect(saving, findsOneWidget);
      final theme = Theme.of(tester.element(saving));
      expect(theme.brightness, mode);
      expect(
        tester
            .widget<CircularProgressIndicator>(
              find.byType(CircularProgressIndicator),
            )
            .color,
        theme.colorScheme.onSecondaryContainer,
      );
      expect(tester.widget<TextFormField>(name).enabled, isFalse);
      final currency = tester.widget<Text>(
        find.text(r'SGD — Singapore Dollar (S$)'),
      );
      expect(currency.style!.color, theme.colorScheme.onSurface);
    }
    expect(store.submissions, hasLength(1));
    store.pending.complete();
    await tester.pumpAndSettle();

    expect(find.text(_saveError), findsOneWidget);
    expect(
      tester.widget<TextFormField>(name).controller!.text,
      ' Kedai Kopi Senja ',
    );
    expect(find.text(r'SGD — Singapore Dollar (S$)'), findsOneWidget);
    await tester.tap(start);
    await tester.pumpAndSettle();
    expect(store.submissions.map((profile) => profile.businessName), [
      'Kedai Kopi Senja',
      'Kedai Kopi Senja',
    ]);
    expect(store.submissions.map((profile) => profile.businessType), [
      'Kedai Kopi',
      'Kedai Kopi',
    ]);
    expect(store.currencies, ['SGD', 'SGD']);
    expect(find.text('Omzet hari ini'), findsOneWidget);
    expect(start, findsNothing);
  });

  testWidgets('menampilkan beranda saat profil bisnis sudah ada', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          _noDatabase,
          appStartupProvider.overrideWith((ref) async {
            return const AppStartupState(hasBusinessProfile: true);
          }),
          businessProfileProvider.overrideWith((ref) async {
            return const BusinessProfile(
              businessName: 'Kedai Pujangga',
              businessType: 'Kedai Kopi',
            );
          }),
          dashboardSummaryProvider.overrideWith((ref) async {
            return const DashboardSummary(
              revenueToday: 275000,
              transactionCountToday: 12,
              topItemName: 'Es Kopi Susu',
              topItemQuantity: 6,
              topPaymentMethod: 'QRIS',
              marginToday: 0.0,
              marginTodayIsComplete: true,
            );
          }),
          appSettingsProvider.overrideWith((ref) async {
            return const AppSettings(
              currencyCode: 'IDR',
              currencySymbol: 'Rp',
              defaultTaxPercent: 11,
              stockAllowNegative: false,
              receiptHeader: 'Terima kasih',
              receiptFooter: 'Simpan struk ini',
            );
          }),
        ],
        child: const PujanggaPosApp(),
      ),
    );

    await tester.pumpAndSettle();

    expect(find.text('Omzet hari ini'), findsOneWidget);
    expect(find.text('Buat Transaksi'), findsWidgets);
  });

  testWidgets('menampilkan pengaturan dengan data profil yang bisa diedit', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWith(
            (ref) => throw StateError('No database in settings profile test'),
          ),
          appStartupProvider.overrideWith((ref) async {
            return const AppStartupState(hasBusinessProfile: true);
          }),
          businessProfileProvider.overrideWith((ref) async {
            return const BusinessProfile(
              businessName: 'Kedai Pujangga',
              businessType: 'Kedai Kopi',
              ownerName: 'Iqbal',
              contactNumber: '08123456789',
              address: 'Jl. Melati No. 8',
            );
          }),
          dashboardSummaryProvider.overrideWith((ref) async {
            return const DashboardSummary(
              revenueToday: 275000,
              transactionCountToday: 12,
              topItemName: 'Es Kopi Susu',
              topItemQuantity: 6,
              topPaymentMethod: 'QRIS',
              marginToday: 0.0,
              marginTodayIsComplete: true,
            );
          }),
          appSettingsProvider.overrideWith((ref) async {
            return const AppSettings(
              currencyCode: 'IDR',
              currencySymbol: 'Rp',
              defaultTaxPercent: 11,
              stockAllowNegative: false,
              receiptHeader: 'Terima kasih',
              receiptFooter: 'Simpan struk ini',
            );
          }),
        ],
        child: const PujanggaPosApp(),
      ),
    );

    await tester.pumpAndSettle();
    expect(find.text('Omzet hari ini'), findsOneWidget);

    await tester.tap(find.byTooltip('Pengaturan'));
    await tester.pumpAndSettle();

    expect(find.text('Pengaturan'), findsOneWidget);
    expect(find.text('Kedai Pujangga'), findsOneWidget);
    expect(find.text('Kedai Kopi'), findsOneWidget);
    await tester.tap(find.text('Edit Profil'));
    await tester.pumpAndSettle();
    expect(find.text('Iqbal'), findsOneWidget);
    await tester.tap(find.text('Batal'));
    await tester.pumpAndSettle();
    final scrollable = find.byType(Scrollable).first;
    await tester.dragUntilVisible(
      find.text('Preferensi Operasional'),
      scrollable,
      const Offset(0, -300),
    );
    expect(find.text('Preferensi Operasional'), findsOneWidget);
    expect(find.text('Rupiah (IDR)'), findsOneWidget);
  });
}
