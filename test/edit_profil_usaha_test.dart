import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pujangga_pos/app/theme/app_theme.dart';
import 'package:pujangga_pos/core/services/app_startup_service.dart';
import 'package:pujangga_pos/features/pengaturan/domain/entities/app_settings.dart';
import 'package:pujangga_pos/features/pengaturan/presentation/controllers/app_recovery_provider.dart';
import 'package:pujangga_pos/features/pengaturan/presentation/controllers/pengaturan_settings_controller.dart';
import 'package:pujangga_pos/features/pengaturan/presentation/pages/edit_profil_usaha_page.dart';
import 'package:pujangga_pos/features/pengaturan/presentation/pages/pengaturan_page.dart';
import 'package:pujangga_pos/features/setup_usaha/domain/entities/business_profile.dart';
import 'package:pujangga_pos/features/setup_usaha/domain/repositories/business_profile_repository.dart';

const _initialProfile = BusinessProfile(
  businessName: 'Kedai Awal',
  businessType: 'Kedai kopi',
  ownerName: 'Pemilik Awal',
  contactNumber: '081234567890',
  address: 'Jalan Mawar',
  modalAwalUsaha: 125000.50,
);

class _ProfileRepository implements BusinessProfileRepository {
  BusinessProfile profile = _initialProfile;
  int saves = 0;
  bool fail = false;

  @override
  Future<BusinessProfile> getProfile() async => profile;

  @override
  Future<bool> hasProfile() async => true;

  @override
  Future<void> saveProfile(BusinessProfile value) async {
    saves++;
    if (fail) throw StateError('Synthetic save failure');
    profile = value;
  }
}

Finder _field(int index) => find.byType(TextFormField).at(index);

void main() {
  testWidgets(
    'card opens saved profile, cancel discards, and save refreshes it',
    (tester) async {
      final repository = _ProfileRepository();
      tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            businessProfileRepositoryProvider.overrideWithValue(repository),
            recoverySnapshotsProvider.overrideWith((ref) async => []),
            appSettingsProvider.overrideWith(
              (ref) async => const AppSettings(
                currencyCode: 'IDR',
                currencySymbol: 'Rp',
                defaultTaxPercent: 0,
                stockAllowNegative: false,
              ),
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.light(),
            darkTheme: AppTheme.dark(),
            home: const PengaturanPage(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      Future<void> openEditor() async {
        await tester.tap(find.widgetWithText(OutlinedButton, 'Edit Profil'));
        await tester.pumpAndSettle();
        expect(find.byType(EditProfilUsahaPage), findsOneWidget);
      }

      await openEditor();
      expect(find.text(_initialProfile.businessName), findsOneWidget);
      expect(find.text(_initialProfile.businessType), findsOneWidget);
      expect(find.text(_initialProfile.ownerName!), findsOneWidget);
      expect(find.text(_initialProfile.contactNumber!), findsOneWidget);
      expect(find.text(_initialProfile.address!), findsOneWidget);
      await tester.enterText(_field(0), 'Draf Batal');
      await tester.tap(find.text('Batal'));
      await tester.pumpAndSettle();
      expect(repository.saves, 0);
      expect(find.text(_initialProfile.businessName), findsOneWidget);

      await openEditor();
      await tester.enterText(_field(0), 'Draf Kembali');
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(repository.saves, 0);
      expect(find.text(_initialProfile.businessName), findsOneWidget);

      await openEditor();
      await tester.enterText(_field(0), '  ');
      await tester.enterText(_field(1), '');
      await tester.tap(find.text('Simpan'));
      await tester.pumpAndSettle();
      expect(find.text('Nama Usaha wajib diisi'), findsOneWidget);
      expect(find.text('Jenis Usaha wajib diisi'), findsOneWidget);
      expect(repository.saves, 0);

      await tester.enterText(_field(0), '  Kedai Baru  ');
      await tester.enterText(_field(1), '  Kafe  ');
      await tester.enterText(_field(2), '  ');
      await tester.ensureVisible(_field(3));
      await tester.enterText(_field(3), '  ');
      await tester.ensureVisible(_field(4));
      await tester.enterText(_field(4), '');
      repository.fail = true;
      await tester.tap(find.text('Simpan'));
      await tester.pumpAndSettle();
      expect(find.text('Profil usaha gagal diperbarui.'), findsOneWidget);
      expect(
        tester.widget<TextFormField>(_field(0)).controller!.text,
        '  Kedai Baru  ',
      );
      expect(repository.profile, _initialProfile);

      repository.fail = false;
      tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
      await tester.pumpAndSettle();
      expect(find.text('Profil usaha gagal diperbarui.'), findsOneWidget);
      await tester.tap(find.text('Simpan'));
      await tester.pumpAndSettle();
      expect(find.byType(EditProfilUsahaPage), findsNothing);
      expect(find.text('Kedai Baru'), findsOneWidget);
      expect(find.text('Kafe'), findsOneWidget);
      expect(find.text('Pemilik Awal'), findsNothing);
      expect(repository.profile.ownerName, isNull);
      expect(repository.profile.contactNumber, isNull);
      expect(repository.profile.address, isNull);
      expect(repository.profile.modalAwalUsaha, _initialProfile.modalAwalUsaha);
    },
  );

  for (final size in [const Size(360, 640), const Size(390, 844)]) {
    testWidgets(
      'theme changes preserve the form and keyboard layout at ${size.width.toInt()} dp',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = size;
        tester.platformDispatcher.platformBrightnessTestValue =
            Brightness.light;
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetViewInsets);
        addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);

        await tester.pumpWidget(
          ProviderScope(
            child: MaterialApp(
              theme: AppTheme.light(),
              darkTheme: AppTheme.dark(),
              home: const EditProfilUsahaPage(profile: _initialProfile),
            ),
          ),
        );
        await tester.showKeyboard(_field(0));
        tester.view.viewInsets = const FakeViewPadding(bottom: 300);
        await tester.pumpAndSettle();

        await tester.drag(
          find.byType(SingleChildScrollView).first,
          const Offset(0, -700),
        );
        await tester.pumpAndSettle();
        final address = _field(4);
        await tester.enterText(address, 'Alamat draf');
        await tester.pumpAndSettle();
        final editable = find.descendant(
          of: address,
          matching: find.byType(EditableText),
        );
        final scrollPosition = tester
            .state<ScrollableState>(
              find
                  .descendant(
                    of: find.byType(SingleChildScrollView).first,
                    matching: find.byType(Scrollable),
                  )
                  .first,
            )
            .position;
        final offset = scrollPosition.pixels;
        expect(offset, greaterThan(0));

        void checkLayoutAndDraft() {
          final input = tester.widget<EditableText>(editable);
          expect(input.focusNode.hasFocus, isTrue);
          expect(input.controller.text, 'Alamat draf');
          expect(scrollPosition.pixels, offset);
          expect(address.hitTestable(), findsOneWidget);
          expect(find.text('Batal').hitTestable(), findsOneWidget);
          expect(find.text('Simpan').hitTestable(), findsOneWidget);
          expect(
            tester.getBottomRight(find.text('Simpan')).dy,
            lessThan(size.height - 300),
          );
        }

        tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
        await tester.pumpAndSettle();
        checkLayoutAndDraft();
        final dark = AppTheme.dark();
        final colors = dark.colorScheme;
        final theme = Theme.of(tester.element(address));
        final decoration = theme.inputDecorationTheme;
        expect(theme.brightness, Brightness.dark);
        expect(theme.textTheme.bodyMedium!.color, colors.onSurface);
        expect(
          tester.widget<EditableText>(editable).style.color,
          colors.onSurface,
        );
        expect(decoration.fillColor, colors.surfaceContainerHighest);
        expect(decoration.hintStyle!.color, colors.onSurfaceVariant);
        expect(decoration.focusedBorder!.borderSide.color, colors.primary);
        expect(decoration.focusedErrorBorder!.borderSide.color, colors.error);
        expect(decoration.errorStyle!.color, colors.error);
        expect(
          tester.widget<Scaffold>(find.byType(Scaffold)).backgroundColor,
          dark.scaffoldBackgroundColor,
        );
        expect(
          tester.widget<Icon>(find.byIcon(Icons.storefront_outlined)).color,
          const Color(0xFFBED1FF),
        );

        tester.platformDispatcher.platformBrightnessTestValue =
            Brightness.light;
        await tester.pumpAndSettle();
        checkLayoutAndDraft();
        expect(Theme.of(tester.element(address)).brightness, Brightness.light);

        tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
        await tester.pumpAndSettle();
        await tester.ensureVisible(_field(0));
        await tester.enterText(_field(0), '');
        await tester.tap(find.text('Simpan'));
        await tester.pumpAndSettle();
        expect(
          find.text('Nama Usaha wajib diisi').hitTestable(),
          findsOneWidget,
        );
        expect(find.text('Simpan').hitTestable(), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  }
}
