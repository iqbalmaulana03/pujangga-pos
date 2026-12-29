import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pujangga_pos/app/theme/app_semantic_colors.dart';
import 'package:pujangga_pos/app/theme/app_theme.dart';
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
  tester.view.physicalSize = const Size(320, 640);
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

void main() {
  testWidgets('daftar dan aksi tetap terbaca di kedua tema', (tester) async {
    await _openList(tester, () async => [_employee(0), _employee(1)]);

    for (final brightness in Brightness.values) {
      tester.platformDispatcher.platformBrightnessTestValue = brightness;
      await tester.pumpAndSettle();

      final name = find.text('Andi Pratama');
      final theme = Theme.of(tester.element(name));
      final colors = theme.colorScheme;
      final status = theme.extension<AppSemanticColors>()!;
      final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
      final background = brightness == Brightness.dark
          ? theme.scaffoldBackgroundColor
          : colors.surface;
      final card = tester.widget<Card>(find.byType(Card).first);
      final cardBackground = card.color ?? theme.cardTheme.color!;
      final fab = tester.widget<FloatingActionButton>(
        find.byType(FloatingActionButton),
      );

      expect(theme.brightness, brightness);
      expect(scaffold.backgroundColor, background);
      expect(find.text('AP'), findsOneWidget);
      expect(find.text('Dewi Lestari Putri Saraswati'), findsOneWidget);
      expect(find.text('Gaji bulanan Rp2.500.000'), findsOneWidget);
      expect(find.text('Tambah').hitTestable(), findsOneWidget);
      expect(fab.backgroundColor, colors.primary);
      expect(fab.foregroundColor, colors.onPrimary);
      _expectContrast(fab.foregroundColor!, fab.backgroundColor!);
      _expectContrast(tester.widget<Text>(name).style!.color!, cardBackground);
      final commission = find.text('Komisi 5.0% · Barang dan jasa');
      _expectContrast(
        tester.widget<Text>(commission).style!.color!,
        cardBackground,
      );

      for (final (label, palette) in [
        ('Aktif', status.success),
        ('Nonaktif', status.neutral),
      ]) {
        final badge = find.text(label);
        final box = tester
            .element(badge)
            .findAncestorWidgetOfExactType<DecoratedBox>()!;
        final badgeBackground = (box.decoration as BoxDecoration).color!;
        expect(badgeBackground, palette.background);
        final foreground = tester.widget<Text>(badge).style!.color!;
        expect(foreground, palette.foreground);
        _expectContrast(foreground, badgeBackground);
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
        fails ? 'Gagal memuat data karyawan.' : 'Belum ada data karyawan.',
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
        expect(find.text('Tambah').hitTestable(), findsOneWidget);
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

  testWidgets('Tambah dan ketukan baris membuka form yang sesuai', (
    tester,
  ) async {
    await _openList(tester, () async => [_employee(0), _employee(1)]);
    final dialog = find.byType(AlertDialog);
    final name = find
        .descendant(of: dialog, matching: find.byType(TextFormField))
        .first;

    for (final brightness in Brightness.values) {
      tester.platformDispatcher.platformBrightnessTestValue = brightness;
      await tester.pumpAndSettle();
      await tester.tap(find.text('Tambah'));
      await tester.pumpAndSettle();
      expect(find.text('Tambah Karyawan'), findsOneWidget);
      expect(tester.widget<TextFormField>(name).controller!.text, isEmpty);
      expect(Theme.of(tester.element(dialog)).brightness, brightness);
      await tester.enterText(name, 'Draf karyawan');
      await tester.tap(find.text('Batal'));
      await tester.pumpAndSettle();
      expect(dialog, findsNothing);
      expect(tester.takeException(), isNull);

      await tester.tap(find.text('Dewi Lestari Putri Saraswati'));
      await tester.pumpAndSettle();
      expect(find.text('Edit Karyawan'), findsOneWidget);
      expect(
        tester.widget<TextFormField>(name).controller!.text,
        _employee(1).name,
      );
      await tester.enterText(name, 'Perubahan belum disimpan');
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(dialog, findsNothing);
      expect(find.text(_employee(1).name), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
  });
}
