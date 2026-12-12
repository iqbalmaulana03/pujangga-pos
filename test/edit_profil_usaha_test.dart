import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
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
          child: const MaterialApp(home: PengaturanPage()),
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
      'form and actions fit at ${size.width.toInt()} dp with keyboard',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = size;
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetViewInsets);

        await tester.pumpWidget(
          const ProviderScope(
            child: MaterialApp(
              home: EditProfilUsahaPage(profile: _initialProfile),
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
        expect(_field(4).hitTestable(), findsOneWidget);
        expect(
          find.widgetWithText(OutlinedButton, 'Batal').hitTestable(),
          findsOneWidget,
        );
        expect(
          find.widgetWithText(FilledButton, 'Simpan').hitTestable(),
          findsOneWidget,
        );
        expect(
          tester.getBottomRight(find.text('Simpan')).dy,
          lessThan(size.height - 300),
        );
        expect(tester.takeException(), isNull);
      },
    );
  }
}
