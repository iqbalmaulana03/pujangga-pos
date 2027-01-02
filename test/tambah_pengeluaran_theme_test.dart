import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';
import 'package:pujangga_pos/app/theme/app_theme.dart';
import 'package:pujangga_pos/features/karyawan/domain/entities/employee.dart';
import 'package:pujangga_pos/features/karyawan/presentation/controllers/employee_controller.dart';
import 'package:pujangga_pos/features/pengeluaran/data/repositories/expense_repository.dart';
import 'package:pujangga_pos/features/pengeluaran/presentation/pages/tambah_pengeluaran_page.dart';

class _ExpenseRepository extends Fake implements ExpenseRepository {
  final submissions =
      <
        ({
          double amount,
          String category,
          DateTime date,
          String? notes,
          int? employeeId,
        })
      >[];
  Completer<void> response = Completer<void>();

  @override
  Future<void> addExpense({
    required double amount,
    required String category,
    required DateTime date,
    String? notes,
    int? employeeId,
  }) {
    submissions.add((
      amount: amount,
      category: category,
      date: date,
      notes: notes,
      employeeId: employeeId,
    ));
    return response.future;
  }
}

const _saveLabel = 'Simpan Pengeluaran';
final _amount = find.byType(TextFormField).first;
final _notes = find.byType(TextFormField).last;
final _employeePicker = find.byType(DropdownButtonFormField<int>);

final _employees = [
  for (final (id, name) in [(1, 'Andi'), (2, 'Budi')])
    Employee(
      id: id,
      name: name,
      isActive: true,
      compensationType: 'monthly_salary',
      effectiveFrom: DateTime(2020),
    ),
];

Future<void> _openForm(
  WidgetTester tester,
  _ExpenseRepository repository, {
  Future<List<Employee>> Function()? loadEmployees,
  Future<double?> Function((int, DateTime))? loadSalary,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(390, 760);
  tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetViewInsets);
  addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);

  final router = GoRouter(
    routes: [
      GoRoute(
        path: '/',
        builder: (context, state) => Scaffold(
          body: TextButton(
            onPressed: () => context.push('/add'),
            child: const Text('Buka form'),
          ),
        ),
      ),
      GoRoute(
        path: '/add',
        builder: (context, state) => const TambahPengeluaranPage(),
      ),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      retry: (_, _) => null,
      overrides: [
        expenseRepositoryProvider.overrideWithValue(repository),
        if (loadEmployees != null)
          activeEmployeesProvider.overrideWith((ref) => loadEmployees()),
        if (loadSalary != null)
          employeeSalaryForMonthProvider.overrideWith(
            (ref, selection) => loadSalary(selection),
          ),
      ],
      child: MaterialApp.router(
        routerConfig: router,
        theme: AppTheme.light(),
        darkTheme: AppTheme.dark(),
        themeMode: ThemeMode.system,
      ),
    ),
  );
  await tester.tap(find.text('Buka form'));
  await tester.pumpAndSettle();
}

Future<void> _chooseCategory(
  WidgetTester tester,
  String current,
  String next,
) async {
  await tester.tap(find.text(current));
  await tester.pumpAndSettle();
  await tester.tap(find.text(next).last);
  await tester.pumpAndSettle();
}

Future<void> _chooseEmployee(
  WidgetTester tester,
  String name, {
  bool waitForSalary = true,
}) async {
  await tester.tap(_employeePicker);
  await tester.pumpAndSettle();
  await tester.tap(find.text(name).last);
  if (waitForSalary) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
  }
}

void main() {
  setUpAll(() => initializeDateFormatting('id_ID'));
  testWidgets('tema sistem mempertahankan gaji dan data yang dikirim', (
    tester,
  ) async {
    final repository = _ExpenseRepository();
    await _openForm(
      tester,
      repository,
      loadEmployees: () async => _employees,
      loadSalary: (_) async => 3500000,
    );
    await _chooseCategory(tester, 'Operasional', 'Gaji Karyawan');
    await _chooseEmployee(tester, 'Andi');
    await tester.ensureVisible(_notes);
    await tester.enterText(_notes, 'Gaji bulan ini');
    tester.testTextInput.hide();
    final amount = find.text('3.500.000');
    final readOnlyAmount = find.byWidgetPredicate(
      (widget) =>
          widget is Semantics &&
          widget.properties.readOnly == true &&
          widget.properties.textField == true,
    );

    for (final brightness in [Brightness.dark, Brightness.light]) {
      tester.platformDispatcher.platformBrightnessTestValue = brightness;
      await tester.pumpAndSettle();
      final theme = Theme.of(tester.element(_employeePicker));
      expect(theme.brightness, brightness);
      expect(
        tester
            .widget<InputDecorator>(
              find.descendant(
                of: _employeePicker,
                matching: find.byType(InputDecorator),
              ),
            )
            .decoration
            .fillColor,
        brightness == Brightness.dark
            ? AppTheme.dark().colorScheme.surfaceContainerHighest
            : Colors.white,
      );
      expect(
        tester.widget<Text>(amount).style!.color,
        brightness == Brightness.dark
            ? const Color(0xFFCFD9E5)
            : theme.colorScheme.onSurface,
      );
      expect(
        tester.getSemantics(readOnlyAmount).getSemanticsData().value,
        'Rp 3.500.000',
      );
      expect(find.text('Andi'), findsOneWidget);
      expect(find.text('Gaji Karyawan'), findsOneWidget);
      expect(
        tester.widget<TextFormField>(_notes).controller!.text,
        'Gaji bulan ini',
      );
      expect(find.byType(TextFormField), findsOneWidget);
    }

    await tester.tap(find.text(_saveLabel));
    await tester.pump();
    final submission = repository.submissions.single;
    expect(submission.employeeId, 1);
    expect(submission.category, 'Gaji Karyawan');
    expect(submission.amount, 3500000);
    expect(submission.notes, 'Gaji bulan ini');
    repository.response.complete();
    await tester.pumpAndSettle();
  });

  testWidgets('gagal memuat daftar karyawan dapat dicoba ulang hingga kosong', (
    tester,
  ) async {
    var attempts = 0;
    await _openForm(
      tester,
      _ExpenseRepository(),
      loadEmployees: () async {
        if (++attempts == 1) throw StateError('Gagal membaca karyawan');
        return [];
      },
    );
    await _chooseCategory(tester, 'Operasional', 'Gaji Karyawan');
    expect(find.text('Karyawan gagal dimuat.'), findsOneWidget);
    await tester.tap(find.text('Coba lagi'));
    await tester.pumpAndSettle();
    expect(find.text('Belum ada karyawan bergaji bulanan'), findsOneWidget);
    expect(_employeePicker, findsNothing);
    expect(
      tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
      isNull,
    );
  });

  testWidgets('gaji lama diabaikan ketika kategori diganti', (tester) async {
    final pending = Completer<double?>();
    final repository = _ExpenseRepository();
    await _openForm(
      tester,
      repository,
      loadEmployees: () async => _employees,
      loadSalary: (_) => pending.future,
    );
    await _chooseCategory(tester, 'Operasional', 'Gaji Karyawan');
    await _chooseEmployee(tester, 'Budi', waitForSalary: false);
    expect(find.byType(LinearProgressIndicator), findsOneWidget);
    expect(
      tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
      isNull,
    );
    await tester.tap(find.text('Gaji Karyawan'));
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pump(const Duration(milliseconds: 350));
    await tester.tap(find.text('Operasional').last);
    await tester.pumpAndSettle();
    await tester.enterText(_amount, '25000');
    pending.complete(4000000);
    await tester.pumpAndSettle();
    expect(
      tester.widget<TextField>(find.byType(TextField).first).readOnly,
      isFalse,
    );
    expect(tester.widget<TextFormField>(_amount).controller!.text, '25000');
    await _chooseCategory(tester, 'Operasional', 'Gaji Karyawan');
    expect(find.text('Pilih karyawan'), findsOneWidget);
    expect(find.text('4.000.000'), findsNothing);
  });

  testWidgets('gagal memuat gaji dapat dicoba ulang hingga periode kosong', (
    tester,
  ) async {
    var attempts = 0;
    await _openForm(
      tester,
      _ExpenseRepository(),
      loadEmployees: () async => _employees,
      loadSalary: (_) async {
        if (++attempts == 1) throw StateError('Gagal membaca gaji');
        return null;
      },
    );
    await _chooseCategory(tester, 'Operasional', 'Gaji Karyawan');
    await _chooseEmployee(tester, 'Andi');
    expect(find.text('Gaji untuk periode ini gagal dimuat.'), findsOneWidget);
    await tester.ensureVisible(find.text('Coba lagi'));
    await tester.tap(find.text('Coba lagi'));
    await tester.pumpAndSettle();
    expect(find.text('Gaji untuk periode ini belum tersedia.'), findsOneWidget);
    expect(
      tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
      isNull,
    );
  });

  testWidgets('perubahan tanggal memuat gaji untuk periode yang dipilih', (
    tester,
  ) async {
    final dates = <DateTime>[];
    await _openForm(
      tester,
      _ExpenseRepository(),
      loadEmployees: () async => _employees,
      loadSalary: (selection) async {
        dates.add(selection.$2);
        return dates.length == 1 ? 3500000 : 2500000;
      },
    );
    await _chooseCategory(tester, 'Operasional', 'Gaji Karyawan');
    await _chooseEmployee(tester, 'Andi');
    expect(find.text('3.500.000'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.calendar_today_outlined));
    await tester.pumpAndSettle();
    final picker = find.byType(Dialog);
    final initial = tester
        .widget<CalendarDatePicker>(find.byType(CalendarDatePicker))
        .initialDate!;
    final selected = DateTime(initial.year, initial.month - 1, 15);
    final localizations = MaterialLocalizations.of(tester.element(picker));

    await tester.tap(find.byTooltip(localizations.inputDateModeButtonLabel));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.descendant(of: picker, matching: find.byType(TextField)),
      localizations.formatCompactDate(selected),
    );
    await tester.tap(find.text(localizations.okButtonLabel));
    await tester.pumpAndSettle();
    expect(dates, hasLength(2));
    expect(dates.last, selected);
    expect(find.text('2.500.000'), findsOneWidget);
    expect(find.text('3.500.000'), findsNothing);
  });

  testWidgets('tema sistem memperbarui form sambil mempertahankan isian', (
    tester,
  ) async {
    await _openForm(tester, _ExpenseRepository());
    await tester.tap(find.text('Operasional'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Bahan Baku').last);
    await tester.pumpAndSettle();
    await tester.enterText(_amount, '25000');
    await tester.enterText(_notes, 'Beli kemasan');

    for (final brightness in [Brightness.dark, Brightness.light]) {
      tester.platformDispatcher.platformBrightnessTestValue = brightness;
      await tester.pumpAndSettle();
      final theme = Theme.of(tester.element(_amount));
      expect(theme.brightness, brightness);
      expect(
        tester.widget<Scaffold>(find.byType(Scaffold)).backgroundColor,
        theme.scaffoldBackgroundColor,
      );
      expect(tester.widget<TextFormField>(_amount).controller!.text, '25.000');
      expect(
        tester.widget<TextFormField>(_notes).controller!.text,
        'Beli kemasan',
      );
      expect(find.text('Bahan Baku').hitTestable(), findsOneWidget);
    }
  });

  testWidgets(
    'pemilih tanggal mengikuti tema dan hanya menerapkan konfirmasi',
    (tester) async {
      await _openForm(tester, _ExpenseRepository());
      final dateIcon = find.byIcon(Icons.calendar_today_outlined);
      await tester.tap(dateIcon);
      await tester.pumpAndSettle();
      final picker = find.byType(Dialog);
      final calendar = find.byType(CalendarDatePicker);
      final calendarWidget = tester.widget<CalendarDatePicker>(calendar);
      final initial = calendarWidget.initialDate!;
      final selected = DateTime(initial.year, initial.month, initial.day - 1);
      final last = calendarWidget.lastDate;
      final future = DateTime(last.year, last.month, last.day + 1);
      final dateFormat = DateFormat('dd MMM yyyy', 'id_ID');
      final localizations = MaterialLocalizations.of(tester.element(picker));
      final input = find.descendant(
        of: picker,
        matching: find.byType(TextField),
      );
      final cancel = find.text(localizations.cancelButtonLabel);
      final confirm = find.text(localizations.okButtonLabel);
      final useInput = find.byTooltip(localizations.inputDateModeButtonLabel);
      final colors = AppTheme.dark().colorScheme;
      const selectedState = {WidgetState.selected};

      expect(Theme.of(tester.element(picker)).brightness, Brightness.light);
      expect(calendarWidget.firstDate, DateTime(2000));
      expect(last, DateUtils.dateOnly(DateTime.now()));
      await tester.tap(find.byTooltip(localizations.previousMonthTooltip));
      await tester.pumpAndSettle();
      final calendarSelection = DateTime(initial.year, initial.month - 1, 15);
      await tester.tap(
        find.descendant(
          of: calendar,
          matching: find.text(localizations.formatDecimal(15)),
        ),
      );
      await tester.pumpAndSettle();

      tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
      await tester.pumpAndSettle();
      expect(Theme.of(tester.element(picker)).brightness, Brightness.dark);
      expect(
        find.text(localizations.formatMediumDate(calendarSelection)),
        findsOneWidget,
      );
      final darkTheme = DatePickerTheme.of(tester.element(calendar));
      expect(tester.widget<Dialog>(picker).backgroundColor, colors.surface);
      expect(
        darkTheme.dayBackgroundColor!.resolve(selectedState),
        colors.primary,
      );
      expect(
        darkTheme.dayForegroundColor!.resolve(selectedState),
        colors.onPrimary,
      );
      expect(darkTheme.todayBorder!.color, colors.primary);
      expect(darkTheme.todayBackgroundColor!.resolve({}), isNull);
      expect(
        darkTheme.todayBackgroundColor!.resolve(selectedState),
        colors.primary,
      );
      expect(
        darkTheme.dayForegroundColor!.resolve({WidgetState.disabled}),
        colors.outline,
      );

      await tester.tap(useInput);
      await tester.pumpAndSettle();
      expect(
        tester.widget<TextField>(input).decoration!.labelText,
        localizations.dateInputLabel,
      );
      expect(
        tester.widget<TextField>(input).decoration!.fillColor,
        colors.surfaceContainerHighest,
      );
      await tester.enterText(input, localizations.formatCompactDate(future));
      await tester.tap(confirm);
      await tester.pumpAndSettle();
      expect(find.text(localizations.dateOutOfRangeLabel), findsOneWidget);
      expect(picker, findsOneWidget);
      final draft = localizations.formatCompactDate(selected);
      await tester.enterText(input, draft);
      await tester.tap(cancel);
      await tester.pumpAndSettle();
      expect(find.text(dateFormat.format(initial)), findsOneWidget);

      await tester.tap(dateIcon);
      await tester.pumpAndSettle();
      await tester.tap(useInput);
      await tester.pumpAndSettle();
      await tester.enterText(input, draft);
      tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
      await tester.pumpAndSettle();
      expect(Theme.of(tester.element(picker)).brightness, Brightness.light);
      expect(tester.widget<TextField>(input).controller!.text, draft);
      expect(calendar, findsNothing);
      await tester.tap(confirm);
      await tester.pumpAndSettle();
      expect(picker, findsNothing);
      expect(find.text(dateFormat.format(selected)), findsOneWidget);
    },
  );

  testWidgets(
    'validasi nominal dan aksi simpan terjangkau saat keyboard aktif',
    (tester) async {
      final repository = _ExpenseRepository();
      await _openForm(tester, repository);
      final save = find.text(_saveLabel);
      await tester.tap(save);
      await tester.pump();
      expect(find.text('Nominal tidak boleh kosong'), findsOneWidget);

      tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
      tester.view.viewInsets = const FakeViewPadding(bottom: 320);
      for (final value in ['0', '-1', 'NaN', 'Infinity', 'abc']) {
        await tester.ensureVisible(_amount);
        await tester.enterText(_amount, value);
        await tester.pumpAndSettle();
        final error = find.text(
          value == '0' || value == '-1'
              ? 'Nominal harus lebih besar dari nol'
              : 'Nominal tidak valid',
        );
        await tester.ensureVisible(error);
        await tester.pumpAndSettle();
        expect(error.hitTestable(), findsOneWidget);
        expect(save.hitTestable(), findsOneWidget);
        await tester.tap(save);
        await tester.pump();
      }
      expect(repository.submissions, isEmpty);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'gagal simpan mempertahankan isian dan percobaan ulang berhasil',
    (tester) async {
      final repository = _ExpenseRepository();
      await _openForm(tester, repository);
      tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
      await tester.pumpAndSettle();
      await tester.enterText(_amount, '12500');
      await tester.enterText(_notes, '  Beli kemasan  ');
      final save = find.text(_saveLabel);
      await tester.tap(save);
      await tester.tap(save);
      await tester.pump();
      expect(repository.submissions, hasLength(1));
      expect(
        tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
        isNull,
      );
      expect(find.byType(CircularProgressIndicator), findsOneWidget);

      repository.response.completeError(StateError('Penyimpanan gagal'));
      await tester.pumpAndSettle();
      expect(find.text('Penyimpanan gagal'), findsOneWidget);
      expect(tester.widget<TextFormField>(_amount).controller!.text, '12.500');
      expect(
        tester.widget<TextFormField>(_notes).controller!.text,
        '  Beli kemasan  ',
      );

      repository.response = Completer<void>();
      await tester.tap(save);
      await tester.pump();
      expect(repository.submissions, hasLength(2));
      expect(repository.submissions.last, repository.submissions.first);
      expect(repository.submissions.last.amount, 12500);
      expect(repository.submissions.last.notes, 'Beli kemasan');
      repository.response.complete();
      await tester.pumpAndSettle();
      expect(find.text('Pengeluaran berhasil disimpan'), findsOneWidget);
      expect(find.byType(TambahPengeluaranPage), findsNothing);
    },
  );
}
