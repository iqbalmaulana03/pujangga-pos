import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pujangga_pos/app/theme/app_theme.dart';
import 'package:pujangga_pos/app/theme/catalog_theme.dart';
import 'package:pujangga_pos/features/pengaturan/presentation/widgets/backup_password_dialog.dart';
import 'package:pujangga_pos/features/pengaturan/presentation/widgets/backup_protection_sheet.dart';

Future<void> _openSheet(
  WidgetTester tester,
  List<BackupProtection?> results,
) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: ThemeMode.system,
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () async =>
                results.add(await showBackupProtectionSheet(context)),
            child: const Text('Buka pemilih'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('Buka pemilih'));
  await tester.pumpAndSettle();
}

void main() {
  final create = find.widgetWithText(FilledButton, 'Buat Cadangan');
  final cancel = find.widgetWithText(OutlinedButton, 'Batal');
  final fields = find.byType(TextField);
  const password = 'kata sandi sintetis';

  testWidgets('open sheet follows system theme and preserves form state', (
    tester,
  ) async {
    final platform = tester.binding.platformDispatcher;
    platform.platformBrightnessTestValue = Brightness.light;
    addTearDown(platform.clearPlatformBrightnessTestValue);
    final results = <BackupProtection?>[];
    await _openSheet(tester, results);

    final title = find.text('Cadangkan Data');
    final route = ModalRoute.of(tester.element(title));
    final lightBarrier = CatalogTheme.ink.withValues(alpha: .35);
    final darkBarrier = AppTheme.dark().bottomSheetTheme.modalBarrierColor;
    Color? surface() => tester
        .widget<Material>(
          find.ancestor(of: title, matching: find.byType(Material)).first,
        )
        .color;
    Color? barrier() => tester
        .widget<AnimatedModalBarrier>(find.byType(AnimatedModalBarrier))
        .color
        .value;

    expect(surface(), Colors.white);
    expect(barrier(), lightBarrier);
    await tester.tap(find.byTooltip('Tampilkan kata sandi'));
    await tester.enterText(fields.first, password);
    await tester.enterText(fields.last, '$password!');
    await tester.tap(create);
    await tester.pumpAndSettle();
    final error = find.text('Kata sandi tidak sama.');
    expect(error, findsOneWidget);

    for (final brightness in [Brightness.dark, Brightness.light]) {
      platform.platformBrightnessTestValue = brightness;
      await tester.pumpAndSettle();
      final context = tester.element(title);
      final theme = Theme.of(context);
      final colors = theme.colorScheme;
      final dark = brightness == Brightness.dark;
      expect(theme.brightness, brightness);
      expect(ModalRoute.of(context), same(route));
      expect(surface(), dark ? colors.surface : Colors.white);
      expect(barrier(), dark ? darkBarrier : lightBarrier);
      expect(error, findsOneWidget);
      final inputs = find.byType(EditableText);
      final first = tester.widget<EditableText>(inputs.first);
      final last = tester.widget<EditableText>(inputs.last);
      expect(first.controller.text, password);
      expect(first.obscureText, isFalse);
      expect(last.controller.text, '$password!');
      expect(last.obscureText, isTrue);
      expect(last.focusNode.hasFocus, isTrue);
      if (dark) {
        final radio = theme.radioTheme.fillColor!;
        expect(radio.resolve({WidgetState.selected}), colors.primary);
        expect(radio.resolve({}), colors.outline);
        final decoration = tester.widget<TextField>(fields.last).decoration!;
        expect(decoration.fillColor, colors.surfaceContainerHighest);
        expect(decoration.suffixIconColor, colors.onSurfaceVariant);
        expect(decoration.enabledBorder!.borderSide.color, colors.outline);
        expect(decoration.focusedBorder!.borderSide.color, colors.primary);
        expect(decoration.focusedErrorBorder!.borderSide.color, colors.error);
        expect(first.style.color, colors.onSurface);
        final primaryStyle = theme.filledButtonTheme.style!;
        expect(primaryStyle.backgroundColor!.resolve({}), colors.primary);
        expect(primaryStyle.foregroundColor!.resolve({}), colors.onPrimary);
        final secondaryStyle = tester.widget<OutlinedButton>(cancel).style!;
        expect(
          secondaryStyle.backgroundColor!.resolve({}),
          colors.surfaceContainerHighest,
        );
        expect(secondaryStyle.foregroundColor!.resolve({}), colors.onSurface);
      }
    }

    await tester.tap(find.text('Tanpa kata sandi'));
    await tester.pumpAndSettle();
    platform.platformBrightnessTestValue = Brightness.dark;
    await tester.pumpAndSettle();
    final warning = find.textContaining('dapat membaca isinya');
    expect(warning, findsOneWidget);
    expect(
      tester.widget<Text>(warning).style?.color,
      AppTheme.darkScheme.onSurfaceVariant,
    );
    expect(fields, findsNothing);
    expect(ModalRoute.of(tester.element(title)), same(route));
    expect(results, isEmpty);

    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    expect(results, [null]);
  });

  testWidgets('defaults to encryption and validates both passwords', (
    tester,
  ) async {
    final results = <BackupProtection?>[];
    await _openSheet(tester, results);

    expect(fields, findsNWidgets(2));
    expect(find.textContaining('diperlukan saat memulihkan'), findsOneWidget);
    expect(tester.widget<TextField>(fields.first).obscureText, isTrue);
    expect(tester.widget<TextField>(fields.last).obscureText, isTrue);
    await tester.tap(find.byTooltip('Tampilkan kata sandi'));
    await tester.pump();
    expect(tester.widget<TextField>(fields.first).obscureText, isFalse);
    expect(tester.widget<TextField>(fields.last).obscureText, isTrue);
    await tester.tap(find.byTooltip('Sembunyikan kata sandi'));
    await tester.tap(find.byTooltip('Tampilkan konfirmasi kata sandi'));
    await tester.pump();
    expect(tester.widget<TextField>(fields.first).obscureText, isTrue);
    expect(tester.widget<TextField>(fields.last).obscureText, isFalse);

    await tester.tap(create);
    await tester.pumpAndSettle();
    expect(find.text('Masukkan kata sandi.'), findsOneWidget);
    await tester.enterText(fields.first, 'pendek');
    await tester.tap(create);
    await tester.pumpAndSettle();
    expect(find.text('Minimal 12 karakter.'), findsOneWidget);

    await tester.enterText(fields.first, password);
    await tester.enterText(fields.last, '$password ');
    await tester.tap(create);
    await tester.pumpAndSettle();
    expect(find.text('Kata sandi tidak sama.'), findsOneWidget);
    expect(results, isEmpty);

    await tester.enterText(fields.last, password);
    await tester.tap(create);
    await tester.pumpAndSettle();
    expect(results.single?.password, password);
  });

  testWidgets('changes protection without submitting or retaining passwords', (
    tester,
  ) async {
    final results = <BackupProtection?>[];
    await _openSheet(tester, results);
    await tester.enterText(fields.first, password);
    await tester.enterText(fields.last, password);
    await tester.tap(find.byTooltip('Tampilkan kata sandi'));
    await tester.pump();

    await tester.tap(find.text('Tanpa kata sandi'));
    await tester.pumpAndSettle();
    expect(fields, findsNothing);
    expect(find.textContaining('dapat membaca isinya'), findsOneWidget);
    expect(results, isEmpty);

    await tester.tap(find.text('Enkripsi dengan kata sandi'));
    await tester.pumpAndSettle();
    for (final field in tester.widgetList<TextField>(fields)) {
      expect(field.controller!.text, isEmpty);
      expect(field.obscureText, isTrue);
    }
    await tester.tap(find.text('Tanpa kata sandi'));
    await tester.pumpAndSettle();
    await tester.tap(create);
    await tester.pumpAndSettle();
    expect(results.single, isNotNull);
    expect(results.single!.password, isNull);
  });

  testWidgets('cancel and back dismiss without selecting protection', (
    tester,
  ) async {
    final results = <BackupProtection?>[];
    await _openSheet(tester, results);
    await tester.tap(find.text('Tanpa kata sandi'));
    await tester.pumpAndSettle();
    await tester.tap(cancel);
    await tester.pumpAndSettle();
    expect(results, [null]);

    await tester.tap(find.text('Buka pemilih'));
    await tester.pumpAndSettle();
    expect(fields, findsNWidgets(2));
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(results, [null, null]);
  });

  testWidgets('keeps both actions above the keyboard at 360 dp', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 640);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetViewInsets);
    final results = <BackupProtection?>[];
    await _openSheet(tester, results);
    await tester.enterText(fields.last, password);
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    await tester.pumpAndSettle();

    for (final action in [cancel, create]) {
      expect(action.hitTestable(), findsOneWidget);
      expect(tester.getRect(action).bottom, lessThanOrEqualTo(340));
    }
    expect(tester.takeException(), isNull);
    await tester.tap(cancel);
    await tester.pumpAndSettle();
    expect(results, [null]);
  });
}
