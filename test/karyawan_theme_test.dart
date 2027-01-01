import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pujangga_pos/app/theme/app_theme.dart';
import 'package:pujangga_pos/core/database/app_database.dart';
import 'package:pujangga_pos/features/karyawan/data/repositories/employee_repository.dart';
import 'package:pujangga_pos/features/karyawan/domain/entities/employee.dart';
import 'package:pujangga_pos/features/karyawan/presentation/controllers/employee_controller.dart';
import 'package:pujangga_pos/features/karyawan/presentation/pages/karyawan_page.dart';

Employee _employee(int id) => Employee(
  id: id,
  name: switch (id) {
    0 => 'Andi Pratama',
    1 => 'Dewi Lestari Putri Saraswati',
    _ => 'Karyawan $id',
  },
  isActive: id != 1,
  compensationType: id == 1 ? 'monthly_salary' : 'commission',
  commissionPercent: id == 1 ? null : 5,
  monthlySalary: id == 1 ? 2500000 : null,
  effectiveFrom: DateTime(2026),
);

Future<void> _openList(
  WidgetTester tester,
  Future<List<Employee>> Function() load,
) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(360, 800);
  tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);

  return tester.pumpWidget(
    ProviderScope(
      overrides: [employeesProvider.overrideWith((ref) => load())],
      child: MaterialApp(
        theme: AppTheme.light(),
        darkTheme: AppTheme.dark(),
        themeMode: ThemeMode.system,
        home: const KaryawanPage(),
      ),
    ),
  );
}

void _expectContrast(Color foreground, Color background) {
  final a = foreground.computeLuminance();
  final b = background.computeLuminance();
  expect(
    (math.max(a, b) + 0.05) / (math.min(a, b) + 0.05),
    greaterThanOrEqualTo(4.5),
  );
}

class _EmployeeFixture extends EmployeeRepository {
  _EmployeeFixture({required this.empty}) : super(database: AppDatabase());

  final bool empty;
  final statusChanges = <int, bool>{};

  @override
  Future<List<Employee>> getEmployees({bool activeOnly = false}) async {
    if (empty) return [];
    final raka = Employee(
      id: 0,
      name: 'Raka Putra',
      isActive: true,
      compensationType: 'commission',
      commissionPercent: 8,
      effectiveFrom: DateTime(2026),
    );
    final ayu = Employee(
      id: 1,
      name: 'Ayu Pratiwi',
      isActive: statusChanges[1] ?? true,
      compensationType: 'monthly_salary',
      monthlySalary: 2600000,
      effectiveFrom: DateTime(2026),
    );
    final dini = Employee(
      id: 2,
      name: 'Dini Laras',
      isActive: statusChanges[2] ?? false,
      compensationType: 'commission',
      commissionPercent: 5,
      commissionScope: 'service',
      effectiveFrom: DateTime(2026),
    );
    return [
      if (ayu.isActive) ayu,
      if (dini.isActive) dini,
      raka,
      if (!activeOnly && !ayu.isActive) ayu,
      if (!activeOnly && !dini.isActive) dini,
    ];
  }

  @override
  Future<void> setActive(int id, bool isActive) async {
    statusChanges[id] = isActive;
  }
}

Future<void> _exportFrame(
  WidgetTester tester,
  GlobalKey boundary,
  String name,
) async {
  final output = Platform.environment['KARYAWAN_RENDER_DIR'];
  if (output == null) return;
  await tester.runAsync(() async {
    final box =
        boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await box.toImage(pixelRatio: 2);
    try {
      final png = (await image.toByteData(format: ui.ImageByteFormat.png))!;
      await File('$output/$name.png').writeAsBytes(png.buffer.asUint8List());
    } finally {
      image.dispose();
    }
  });
}

void main() {
  testWidgets('daftar dan aksi tetap terbaca di kedua tema', (tester) async {
    await _openList(tester, () async => [_employee(0), _employee(1)]);

    for (final brightness in Brightness.values) {
      tester.platformDispatcher.platformBrightnessTestValue = brightness;
      await tester.pumpAndSettle();

      final name = find.text('Andi Pratama');
      final theme = Theme.of(tester.element(name));
      final colors = theme.colorScheme;
      final dark = brightness == Brightness.dark;
      final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
      final background = dark
          ? theme.scaffoldBackgroundColor
          : const Color(0xFFFAF9F5);
      final row = tester
          .element(name)
          .findAncestorWidgetOfExactType<Material>()!;
      final rowBackground = row.color!;
      final rowShape = row.shape! as RoundedRectangleBorder;
      final add = find.widgetWithText(FilledButton, 'Tambah Karyawan');
      final style = tester.widget<FilledButton>(add).style!;

      expect(theme.brightness, brightness);
      expect(scaffold.backgroundColor, background);
      expect(find.text('AP'), findsOneWidget);
      expect(
        tester.widget<CircleAvatar>(find.byType(CircleAvatar).first).radius,
        20,
      );
      expect(rowShape.borderRadius, BorderRadius.circular(12));
      expect(rowBackground, dark ? colors.surface : Colors.white);
      expect(find.text('Dewi Lestari Putri Saraswati'), findsOneWidget);
      expect(find.text('Gaji bulanan Rp2.500.000'), findsOneWidget);
      expect(find.text('Tambah Karyawan').hitTestable(), findsOneWidget);
      final actionBackground = style.backgroundColor!.resolve({})!;
      final actionForeground = style.foregroundColor!.resolve({})!;
      expect(actionBackground, dark ? colors.primary : const Color(0xFF2157D5));
      expect(actionForeground, dark ? colors.onPrimary : Colors.white);
      _expectContrast(actionForeground, actionBackground);
      final nameStyle = tester.widget<Text>(name).style!;
      expect(nameStyle.fontFamily, 'Geist');
      _expectContrast(nameStyle.color!, rowBackground);
      final commission = find.text('Komisi 5% · Barang dan jasa');
      _expectContrast(
        tester.widget<Text>(commission).style!.color!,
        rowBackground,
      );

      for (final (label, color) in [
        ('Aktif', dark ? colors.primary : const Color(0xFF003FB0)),
        ('Nonaktif', dark ? colors.onSurfaceVariant : const Color(0xFF4B6172)),
      ]) {
        final status = find.text(label);
        final foreground = tester.widget<Text>(status).style!.color!;
        expect(foreground, color);
        _expectContrast(foreground, rowBackground);
      }
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('pemuatan, keadaan kosong, dan pesan gagal mengikuti tema', (
    tester,
  ) async {
    for (final fails in [false, true]) {
      final result = Completer<List<Employee>>();
      await _openList(tester, () => result.future);
      final loading = find.byType(CircularProgressIndicator);
      for (final brightness in Brightness.values) {
        tester.platformDispatcher.platformBrightnessTestValue = brightness;
        await tester.pump();
        await tester.pump(kThemeAnimationDuration);
        expect(Theme.of(tester.element(loading)).brightness, brightness);
      }
      if (fails) {
        result.completeError(StateError('detail internal'));
      } else {
        result.complete([]);
      }

      final message = find.text(
        fails ? 'Gagal memuat data karyawan.' : 'Belum ada karyawan',
      );
      for (final brightness in Brightness.values) {
        tester.platformDispatcher.platformBrightnessTestValue = brightness;
        await tester.pumpAndSettle();
        final background = tester
            .widget<Scaffold>(find.byType(Scaffold))
            .backgroundColor!;
        final text = tester.widget<Text>(message);
        expect(Theme.of(tester.element(message)).brightness, brightness);
        _expectContrast(text.style!.color!, background);
        expect(find.textContaining('detail internal'), findsNothing);
        expect(find.text('Tambah Karyawan').hitTestable(), findsOneWidget);
      }
      await tester.pumpWidget(const SizedBox.shrink());
    }
  });

  testWidgets('gagal memuat tampil langsung dan pengguna bisa mencoba lagi', (
    tester,
  ) async {
    var loads = 0;
    await _openList(tester, () async {
      if (++loads == 1) throw StateError('pembacaan gagal');
      return [_employee(0)];
    });

    await tester.pump();
    expect(find.text('Gagal memuat data karyawan.'), findsOneWidget);
    expect(loads, 1);
    await tester.tap(find.text('Coba lagi'));
    await tester.pumpAndSettle();
    expect(find.text('Andi Pratama'), findsOneWidget);
    expect(loads, 2);
  });

  testWidgets('perubahan tema sistem mempertahankan posisi daftar dan data', (
    tester,
  ) async {
    var loads = 0;
    await _openList(tester, () async {
      loads++;
      return List.generate(20, _employee);
    });
    await tester.pumpAndSettle();
    final scrollable = find.byType(Scrollable);
    await tester.drag(scrollable, const Offset(0, -375));
    await tester.pumpAndSettle();
    final position = tester.state<ScrollableState>(scrollable).position;
    final offset = position.pixels;
    expect(offset, greaterThan(0));

    for (final brightness in [Brightness.dark, Brightness.light]) {
      tester.platformDispatcher.platformBrightnessTestValue = brightness;
      await tester.pumpAndSettle();
      expect(Theme.of(tester.element(scrollable)).brightness, brightness);
      expect(tester.state<ScrollableState>(scrollable).position.pixels, offset);
      expect(loads, 1);
    }
  });

  testWidgets('Tambah dan rincian membuka form yang sesuai', (tester) async {
    await _openList(tester, () async => [_employee(0), _employee(1)]);
    final name = find.byType(TextFormField).first;

    for (final brightness in Brightness.values) {
      tester.platformDispatcher.platformBrightnessTestValue = brightness;
      await tester.pumpAndSettle();
      await tester.tap(find.text('Tambah Karyawan'));
      await tester.pumpAndSettle();
      expect(find.text('Tambah Karyawan'), findsOneWidget);
      expect(tester.widget<TextFormField>(name).controller!.text, isEmpty);
      expect(Theme.of(tester.element(name)).brightness, brightness);
      await tester.enterText(name, 'Draf karyawan');
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.byType(TextFormField), findsNothing);
      expect(tester.takeException(), isNull);

      await tester.tap(find.text('Dewi Lestari Putri Saraswati'));
      await tester.pumpAndSettle();
      expect(find.text('Rincian Karyawan'), findsOneWidget);
      await tester.tap(find.text('Edit Karyawan'));
      await tester.pumpAndSettle();
      expect(find.text('Edit Karyawan'), findsOneWidget);
      expect(
        tester.widget<TextFormField>(name).controller!.text,
        _employee(1).name,
      );
      await tester.enterText(name, 'Perubahan belum disimpan');
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byType(TextFormField), findsNothing);
      expect(find.text('Rincian Karyawan'), findsOneWidget);
      expect(find.text(_employee(1).name), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }
  });

  for (final (brightness, suffix) in [
    (Brightness.light, 'light'),
    (Brightness.dark, 'dark'),
  ]) {
    testWidgets('rincian dan konfirmasi perubahan status dalam tema $suffix', (
      tester,
    ) async {
      if (Platform.environment['KARYAWAN_RENDER_DIR'] != null) {
        await tester.runAsync(() async {
          final sdk = Platform.environment['FLUTTER_ROOT']!;
          final font = FontLoader('Roboto');
          for (final weight in ['regular', 'medium', 'bold']) {
            final bytes = await File(
              '$sdk/bin/cache/artifacts/material_fonts/roboto-$weight.ttf',
            ).readAsBytes();
            font.addFont(Future.value(ByteData.sublistView(bytes)));
          }
          await font.load();
          await (FontLoader(
            'Geist',
          )..addFont(rootBundle.load('assets/fonts/Geist.ttf'))).load();
          await (FontLoader('MaterialIcons')
                ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf')))
              .load();
        });
      }
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(360, 800);
      tester.platformDispatcher.platformBrightnessTestValue = brightness;
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);

      final boundary = GlobalKey();
      Future<void> open(_EmployeeFixture repository) async {
        await tester.pumpWidget(
          RepaintBoundary(
            key: boundary,
            child: ProviderScope(
              key: ObjectKey(repository),
              overrides: [
                employeeRepositoryProvider.overrideWithValue(repository),
              ],
              child: MaterialApp(
                debugShowCheckedModeBanner: false,
                theme: AppTheme.light(),
                darkTheme: AppTheme.dark(),
                themeMode: ThemeMode.system,
                initialRoute: '/karyawan',
                home: const Scaffold(),
                routes: {'/karyawan': (_) => const KaryawanPage()},
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
      }

      Future<void> tap(String label) async {
        await tester.tap(find.text(label));
        await tester.pumpAndSettle();
      }

      await open(_EmployeeFixture(empty: true));
      await _exportFrame(tester, boundary, 'empty-$suffix');
      final repository = _EmployeeFixture(empty: false);
      await open(repository);
      await _exportFrame(tester, boundary, 'list-$suffix');

      await tap('Tambah Karyawan');
      await tester.enterText(find.byType(TextFormField).last, '5');
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
      final commissionButton = tester.widget<TextButton>(
        find.widgetWithText(TextButton, 'Komisi transaksi'),
      );
      expect(
        commissionButton.style!.backgroundColor!.resolve({}),
        brightness == Brightness.dark
            ? const Color(0xFF263C63)
            : const Color(0xFF2157D5),
      );
      if (brightness == Brightness.dark) {
        expect(
          commissionButton.style!.foregroundColor!.resolve({}),
          const Color(0xFFBED1FF),
        );
      }
      await _exportFrame(tester, boundary, 'add-commission-$suffix');
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tap('Ayu Pratiwi');
      expect(find.text('Rp2.600.000'), findsOneWidget);
      await _exportFrame(tester, boundary, 'detail-$suffix');
      await tap('Edit Karyawan');
      expect(find.text('2.600.000'), findsOneWidget);
      await _exportFrame(tester, boundary, 'edit-salary-$suffix');
      await tester.pageBack();
      await tester.pumpAndSettle();
      Future<void> statusAction(String label) async {
        await tester.tap(find.byTooltip('Aksi karyawan'));
        await tester.pumpAndSettle();
        await tap(label);
      }

      await statusAction('Nonaktifkan karyawan');
      await _exportFrame(tester, boundary, 'deactivate-$suffix');
      tester.platformDispatcher.platformBrightnessTestValue =
          brightness == Brightness.light ? Brightness.dark : Brightness.light;
      await tester.pumpAndSettle();
      final dialog = find.byType(BottomSheet);
      expect(find.textContaining('Ayu Pratiwi tidak akan'), findsOneWidget);
      expect(Theme.of(tester.element(dialog)).brightness, isNot(brightness));
      await tap('Batal');
      expect(repository.statusChanges, isEmpty);
      tester.platformDispatcher.platformBrightnessTestValue = brightness;
      await tester.pumpAndSettle();
      await statusAction('Nonaktifkan karyawan');
      await tap('Nonaktifkan');
      expect(repository.statusChanges, {1: false});
      expect(find.text('Nonaktif'), findsOneWidget);
      expect(find.text('Karyawan dinonaktifkan.'), findsOneWidget);
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tap('Dini Laras');

      await statusAction('Aktifkan kembali');
      await _exportFrame(tester, boundary, 'reactivate-$suffix');
      final confirm = find.descendant(
        of: dialog,
        matching: find.text('Aktifkan kembali'),
      );
      await tester.tap(confirm);
      await tester.pumpAndSettle();
      expect(repository.statusChanges, {1: false, 2: true});
      expect(find.text('Aktif'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
