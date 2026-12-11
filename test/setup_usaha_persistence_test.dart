import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:pujangga_pos/core/database/app_database.dart';
import 'package:pujangga_pos/core/services/app_startup_service.dart';
import 'package:pujangga_pos/features/pengaturan/presentation/controllers/pengaturan_settings_controller.dart';
import 'package:pujangga_pos/features/setup_usaha/domain/entities/business_profile.dart';
import 'package:pujangga_pos/features/setup_usaha/presentation/controllers/setup_usaha_controller.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _TemporaryDatabase extends AppDatabase {
  _TemporaryDatabase(this.file);

  final String file;

  @override
  Future<String> databasePath() async => file;
}

ProviderContainer _startApp(AppDatabase database) => ProviderContainer(
  overrides: [
    appDatabaseProvider.overrideWithValue(database),
    appStartupServiceProvider.overrideWith(
      (ref) => AppStartupService(
        database: database,
        businessProfileRepository: ref.watch(businessProfileRepositoryProvider),
        logger: ref.watch(appLoggerProvider),
      ),
    ),
  ],
);

void main() {
  const profile = BusinessProfile(
    businessName: 'Kedai Kopi Senja',
    businessType: 'Kedai Kopi',
  );

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  for (final table in ['app_settings', 'business_profile']) {
    test('setup dapat dicoba ulang setelah penyimpanan $table gagal', () async {
      final temporary = await Directory.systemTemp.createTemp(
        'pujangga_setup_113_',
      );
      addTearDown(() => temporary.delete(recursive: true));
      final file = p.join(temporary.path, 'setup.sqlite');
      final database = _TemporaryDatabase(file);
      expect(await database.databasePath(), file);
      final sqlite = await database.database();
      addTearDown(() async {
        if (sqlite.isOpen) await sqlite.close();
      });
      expect(sqlite.path, file);
      final app = _startApp(database);
      addTearDown(app.dispose);
      expect(
        (await app.read(appStartupProvider.future)).hasBusinessProfile,
        isFalse,
      );

      // The schema seeds app settings. The first profile is a new row.
      final operation = table == 'app_settings' ? 'UPDATE' : 'INSERT';
      await sqlite.execute('''
        CREATE TRIGGER fail_setup BEFORE $operation ON $table
        BEGIN SELECT RAISE(ABORT, 'setup test failure'); END
      ''');
      await app.read(setupUsahaControllerProvider.future);
      final setup = app.read(setupUsahaControllerProvider.notifier);
      await expectLater(
        setup.submit(businessProfile: profile, currencyCode: 'USD'),
        throwsA(isA<DatabaseException>()),
      );
      expect(app.read(setupUsahaControllerProvider).hasError, isTrue);
      expect(
        await app.read(businessProfileRepositoryProvider).hasProfile(),
        isFalse,
      );
      if (table == 'app_settings') {
        final settings = await app.read(settingsRepositoryProvider).getSettings();
        expect(settings?.currencyCode, 'IDR');
      }

      await sqlite.execute('DROP TRIGGER fail_setup');
      await setup.submit(businessProfile: profile, currencyCode: 'SGD');
      expect(
        (await app.read(appStartupProvider.future)).hasBusinessProfile,
        isTrue,
      );
      await sqlite.close();

      final reopenedDatabase = _TemporaryDatabase(file);
      final restarted = _startApp(reopenedDatabase);
      addTearDown(restarted.dispose);
      final reopenedSqlite = await reopenedDatabase.database();
      addTearDown(reopenedSqlite.close);
      expect(reopenedSqlite.path, file);
      expect(
        (await restarted.read(appStartupProvider.future)).hasBusinessProfile,
        isTrue,
      );
      final saved = await restarted.read(businessProfileProvider.future);
      expect(saved?.businessName, profile.businessName);
      expect(saved?.businessType, profile.businessType);
      final settings = await restarted
          .read(settingsRepositoryProvider)
          .getSettings();
      expect(settings?.currencyCode, 'SGD');
      expect(settings?.currencySymbol, r'S$');
    });
  }
}
