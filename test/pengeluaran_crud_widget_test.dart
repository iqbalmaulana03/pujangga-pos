import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:pujangga_pos/app/router/app_router.dart';
import 'package:pujangga_pos/app/theme/app_theme.dart';
import 'package:pujangga_pos/core/utils/currency_formatter.dart';
import 'package:pujangga_pos/features/karyawan/domain/entities/employee.dart';
import 'package:pujangga_pos/features/karyawan/presentation/controllers/employee_controller.dart';
import 'package:pujangga_pos/features/pengeluaran/data/repositories/expense_repository.dart';
import 'package:pujangga_pos/features/pengeluaran/presentation/pages/pengeluaran_page.dart';
import 'package:pujangga_pos/features/pengeluaran/presentation/pages/rincian_pengeluaran_page.dart';
import 'package:pujangga_pos/features/pengeluaran/presentation/pages/tambah_pengeluaran_page.dart';

final _date = DateTime(2026, 8, 18);
const _notes = 'Listrik kios';

Map<String, Object?> _expense({
  required int id,
  required double amount,
  required String category,
  required DateTime date,
  required String? notes,
  String? source,
  String? period,
}) => {
  'id': id,
  'amount': amount,
  'category': category,
  'expense_date': date.toIso8601String(),
  'notes': notes,
  'source_type': source,
  'period_key': period,
};

class _Expenses extends Fake implements ExpenseRepository {
  final rows = [
    _expense(
      id: 1,
      amount: 125000,
      category: 'Operasional',
      date: _date,
      notes: _notes,
    ),
    _expense(
      id: 2,
      amount: 90000,
      category: 'Bahan Baku',
      date: DateTime(2026, 8, 12),
      notes: 'Belanja bahan',
    ),
    _expense(
      id: 3,
      amount: 2600000,
      category: 'Gaji Karyawan',
      date: DateTime(2026, 8),
      notes: 'Gaji Ayu Pratiwi - 2026-08',
      source: 'monthly_salary',
      period: '2026-08',
    ),
  ];
  bool updateFails = false;
  int deleteCalls = 0;

  @override
  Future<Map<String, Object?>?> getExpense(int id) async =>
      rows.where((row) => row['id'] == id).singleOrNull;

  @override
  Future<List<Map<String, Object?>>> getExpenses(
    DateTime start,
    DateTime end,
  ) async => rows.where((row) {
    final date = DateTime.parse(row['expense_date'] as String);
    return !date.isBefore(start) && date.isBefore(end);
  }).toList();

  @override
  Future<void> updateManualExpense({
    required int id,
    required double amount,
    required String category,
    required DateTime date,
    String? notes,
  }) async {
    if (updateFails) throw StateError('Gagal menyimpan');
    rows[rows.indexWhere((row) => row['id'] == id)] = _expense(
      id: id,
      amount: amount,
      category: category,
      date: date,
      notes: notes,
    );
  }

  @override
  Future<void> deleteManualExpense(int id) async {
    deleteCalls++;
    rows.removeWhere((row) => row['id'] == id);
  }
}

Future<GlobalKey> _openApp(WidgetTester tester, _Expenses repository) async {
  final export = Platform.environment['PENGELUARAN_RENDER_DIR'] != null;
  if (export) {
    await tester.runAsync(() async {
      final sdk = Platform.environment['FLUTTER_ROOT']!;
      final roboto = FontLoader('Roboto');
      for (final weight in ['regular', 'medium', 'bold']) {
        final bytes = await File(
          '$sdk/bin/cache/artifacts/material_fonts/roboto-$weight.ttf',
        ).readAsBytes();
        roboto.addFont(Future.value(ByteData.sublistView(bytes)));
      }
      await roboto.load();
      await (FontLoader(
        'Geist',
      )..addFont(rootBundle.load('assets/fonts/Geist.ttf'))).load();
      await (FontLoader(
        'MaterialIcons',
      )..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
    });
  }
  tester.view.physicalSize = const Size(360, 800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
  final router = GoRouter(
    initialLocation: '/',
    routes: [
      GoRoute(path: '/', builder: (_, _) => const Scaffold()),
      GoRoute(
        path: AppRoutes.expenses,
        builder: (_, _) =>
            PengeluaranPage(start: DateTime(2026, 8), end: DateTime(2026, 9)),
      ),
      GoRoute(
        path: '${AppRoutes.expenses}/:id',
        builder: (_, state) =>
            RincianPengeluaranPage(id: int.parse(state.pathParameters['id']!)),
      ),
      GoRoute(
        path: AppRoutes.addExpense,
        builder: (_, _) => const TambahPengeluaranPage(),
      ),
    ],
  );
  addTearDown(router.dispose);
  final boundary = GlobalKey();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        expenseRepositoryProvider.overrideWithValue(repository),
        activeEmployeesProvider.overrideWith(
          (_) async => [
            Employee(
              id: 1,
              name: 'Ayu Pratiwi',
              compensationType: 'monthly_salary',
              isActive: true,
              effectiveFrom: DateTime(2020),
            ),
          ],
        ),
        employeeSalaryForMonthProvider.overrideWith((_, _) async => 2600000),
      ],
      child: RepaintBoundary(
        key: boundary,
        child: MaterialApp.router(
          routerConfig: router,
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light(),
          darkTheme: AppTheme.dark(),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  router.push(AppRoutes.expenses);
  await tester.pumpAndSettle();
  return boundary;
}

Future<void> _capture(
  WidgetTester tester,
  GlobalKey boundary,
  String name,
) async {
  final path = Platform.environment['PENGELUARAN_RENDER_DIR'];
  if (path == null) return;
  await tester.runAsync(() async {
    final directory = await Directory(path).create(recursive: true);
    final box =
        boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await box.toImage(pixelRatio: 2);
    try {
      final png = (await image.toByteData(format: ui.ImageByteFormat.png))!;
      await File('${directory.path}/$name.png')
          .writeAsBytes(png.buffer.asUint8List());
    } finally {
      image.dispose();
    }
  });
}

Future<void> _tap(WidgetTester tester, Finder target) async {
  await tester.ensureVisible(target);
  await tester.tap(target);
  await tester.pumpAndSettle();
}

Future<void> _back(WidgetTester tester) async {
  final navigator = tester.state<NavigatorState>(find.byType(Navigator));
  navigator.pop();
  await tester.pumpAndSettle();
}

Future<void> _openDelete(WidgetTester tester) async {
  await _tap(tester, find.byTooltip('Opsi pengeluaran'));
  await _tap(tester, find.text('Hapus pengeluaran'));
}

void main() {
  setUpAll(() => initializeDateFormatting('id_ID'));
  setUp(
    () =>
        CurrencyFormatter.configure(currencyCode: 'IDR', currencySymbol: 'Rp'),
  );

  test('nominal manual mengikuti unit terkecil mata uang aktif', () {
    expect(CurrencyFormatter.parsePositiveInput('125000'), 125000);
    expect(CurrencyFormatter.parsePositiveInput('125.000'), 125000);
    for (final value in [
      '0',
      '-20',
      '20,01',
      '1e3',
      'NaN',
      '9007199254740992',
    ]) {
      expect(
        CurrencyFormatter.parsePositiveInput(value),
        isNull,
        reason: value,
      );
    }
    for (final currency in ['USD', 'SGD']) {
      CurrencyFormatter.configure(currencyCode: currency, currencySymbol: r'$');
      expect(CurrencyFormatter.parsePositiveInput('12.50'), 12.5);
      expect(CurrencyFormatter.parsePositiveInput('12,50'), 12.5);
      expect(CurrencyFormatter.parsePositiveInput('1,234.50'), 1234.5);
      expect(CurrencyFormatter.parsePositiveInput('12.501'), isNull);
    }
  });

  testWidgets(
    'edit preserves inputs on failure and delete preserves selected range',
    (tester) async {
      final repository = _Expenses()..updateFails = true;
      await _openApp(tester, repository);
      expect(find.text(CurrencyFormatter.format(2815000)), findsOneWidget);
      await _tap(tester, find.text(_notes));
      await _tap(tester, find.text('Edit Pengeluaran'));
      final amount = find.byType(TextFormField).first;
      final note = find.byType(TextFormField).last;
      expect(tester.widget<TextFormField>(amount).controller!.text, '125.000');
      expect(tester.widget<TextFormField>(note).controller!.text, _notes);
      await tester.enterText(amount, '150000');
      await tester.enterText(note, 'Listrik dan air');
      await _tap(tester, find.text('Simpan Perubahan'));
      expect(find.text('Gagal menyimpan'), findsOneWidget);
      expect(tester.widget<TextFormField>(amount).controller!.text, '150.000');
      expect(
        tester.widget<TextFormField>(note).controller!.text,
        'Listrik dan air',
      );
      repository.updateFails = false;
      await _tap(tester, find.text('Simpan Perubahan'));
      expect(find.text('Rincian Pengeluaran'), findsOneWidget);
      expect(find.text(CurrencyFormatter.format(150000)), findsOneWidget);
      await _back(tester);
      expect(find.text(CurrencyFormatter.format(2840000)), findsOneWidget);
      await _tap(tester, find.text('Listrik dan air'));
      await _openDelete(tester);
      expect(
        find.descendant(
          of: find.byType(BottomSheet),
          matching: find.text('Listrik dan air'),
        ),
        findsOneWidget,
      );
      await _tap(tester, find.text('Batal'));
      expect(repository.deleteCalls, 0);
      await _openDelete(tester);
      await _tap(
        tester,
        find.widgetWithText(FilledButton, 'Hapus pengeluaran'),
      );
      expect(repository.deleteCalls, 1);
      expect(find.text(CurrencyFormatter.format(2690000)), findsOneWidget);
      expect(
        tester
            .widget<ChoiceChip>(
              find.widgetWithText(ChoiceChip, 'Pilih tanggal'),
            )
            .selected,
        isTrue,
      );
    },
  );

  testWidgets('renders eight expense states at 360 dp in both themes', (
    tester,
  ) async {
    final repository = _Expenses();
    final boundary = await _openApp(tester, repository);
    Future<void> bothThemes(String state) async {
      for (final brightness in Brightness.values) {
        tester.platformDispatcher.platformBrightnessTestValue = brightness;
        await tester.pumpAndSettle();
        expect(
          tester.takeException(),
          isNull,
          reason: '$state ${brightness.name}',
        );
        final title = state == 'konfirmasi-hapus'
            ? find.text('Hapus pengeluaran?')
            : find.byType(AppBar);
        final theme = Theme.of(tester.element(title));
        expect(theme.textTheme.bodyMedium?.fontFamily, 'Geist');
        if (brightness == Brightness.light) {
          expect(theme.scaffoldBackgroundColor, const Color(0xFFFAF9F5));
          expect(theme.colorScheme.primary, const Color(0xFF2157D5));
        } else {
          expect(theme.scaffoldBackgroundColor, const Color(0xFF10161E));
          expect(theme.colorScheme.primary, const Color(0xFF9BB9FF));
          expect(theme.colorScheme.outline, const Color(0xFF6B8095));
          expect(theme.textTheme.headlineMedium?.fontSize, 32);
          if (state == 'daftar' || state == 'periode-kosong') {
            final selected = tester
                .widgetList<ChoiceChip>(find.byType(ChoiceChip))
                .singleWhere((chip) => chip.selected);
            expect(selected.selectedColor, const Color(0xFF263C63));
            expect(selected.labelStyle?.color, const Color(0xFFBED1FF));
          }
          if (state == 'tambah-gaji') {
            final field = tester
                .widgetList<InputDecorator>(find.byType(InputDecorator))
                .singleWhere(
                  (decorator) => switch (decorator.decoration.suffixIcon) {
                    Icon(icon: Icons.lock_outline) => true,
                    _ => false,
                  },
                );
            expect(field.decoration.fillColor, const Color(0xFF303B48));
          }
        }
        if (state == 'konfirmasi-hapus') {
          final barrier = tester.widget<AnimatedModalBarrier>(
            find.byType(AnimatedModalBarrier),
          );
          expect(
            barrier.color.value,
            brightness == Brightness.dark
                ? const Color(0x99000000)
                : const Color(0x661B1C1A),
          );
        }
        await _capture(tester, boundary, '$state-${brightness.name}');
      }
    }

    await bothThemes('daftar');
    await _tap(tester, find.text('Hari ini'));
    expect(
      find.text('Belum ada pengeluaran pada periode ini.'),
      findsOneWidget,
    );
    await bothThemes('periode-kosong');
    await _tap(tester, find.text('Tambah Pengeluaran'));
    await _tap(tester, find.byIcon(Icons.calendar_today_outlined));
    final calendar = find.byType(CalendarDatePicker);
    final localizations = MaterialLocalizations.of(tester.element(calendar));
    tester.widget<CalendarDatePicker>(calendar).onDateChanged(_date);
    await tester.pumpAndSettle();
    await _tap(tester, find.text(localizations.okButtonLabel));
    await tester.enterText(find.byType(TextFormField).first, '125000');
    await tester.enterText(find.byType(TextFormField).last, _notes);
    FocusManager.instance.primaryFocus?.unfocus();
    await bothThemes('tambah-manual');
    expect(
      tester
          .widget<TextFormField>(find.byType(TextFormField).first)
          .controller!
          .text,
      '125.000',
    );
    await tester.enterText(find.byType(TextFormField).last, '');
    await _tap(tester, find.byType(DropdownButtonFormField<String>));
    await _tap(tester, find.text('Gaji Karyawan').last);
    await _tap(tester, find.byType(DropdownButtonFormField<int>));
    await _tap(tester, find.text('Ayu Pratiwi').last);
    await bothThemes('tambah-gaji');
    await _back(tester);

    final router = GoRouter.of(tester.element(find.byType(PengeluaranPage)));
    router.push('${AppRoutes.expenses}/3');
    await tester.pumpAndSettle();
    expect(find.text('Hanya baca'), findsOneWidget);
    expect(find.text('Edit Pengeluaran'), findsNothing);
    expect(find.byTooltip('Opsi pengeluaran'), findsNothing);
    await bothThemes('rincian-gaji');
    await _back(tester);
    router.push('${AppRoutes.expenses}/1');
    await tester.pumpAndSettle();
    await bothThemes('rincian-manual');
    await _tap(tester, find.text('Edit Pengeluaran'));
    await tester.enterText(find.byType(TextFormField).first, '0');
    FocusManager.instance.primaryFocus?.unfocus();
    await bothThemes('edit-validasi');
    expect(find.text('Nominal harus lebih besar dari nol'), findsOneWidget);
    expect(
      tester
          .widget<TextFormField>(find.byType(TextFormField).last)
          .controller!
          .text,
      _notes,
    );
    await _back(tester);
    await _openDelete(tester);
    await bothThemes('konfirmasi-hapus');
    await _tap(tester, find.text('Batal'));
    expect(repository.deleteCalls, 0);
  });
}
