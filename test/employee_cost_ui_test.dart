import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pujangga_pos/core/utils/app_date_formatting.dart';
import 'package:pujangga_pos/app/theme/app_theme.dart';
import 'package:pujangga_pos/core/utils/currency_formatter.dart';
import 'package:pujangga_pos/features/katalog/presentation/controllers/katalog_controller.dart';
import 'package:pujangga_pos/features/katalog/presentation/models/katalog_state.dart';
import 'package:pujangga_pos/features/katalog/presentation/pages/create_catalog_item_page.dart';
import 'package:pujangga_pos/features/karyawan/domain/entities/employee.dart';
import 'package:pujangga_pos/features/karyawan/presentation/controllers/employee_controller.dart';
import 'package:pujangga_pos/features/karyawan/presentation/pages/karyawan_page.dart';
import 'package:pujangga_pos/features/pengeluaran/presentation/pages/tambah_pengeluaran_page.dart';
import 'package:pujangga_pos/features/pengeluaran/data/repositories/expense_repository.dart';
import 'package:pujangga_pos/shared/widgets/profit_breakdown.dart';

class _EmptyCatalogController extends KatalogController {
  @override
  Future<KatalogState> build() async => const KatalogState();
}

void main() {
  setUpAll(initializeAppDateFormatting);
  // Providers are overridden; these UI checks never open an application database.
  testWidgets(
    'service zero cost requires explicit choice and disables cost field',
    (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            katalogControllerProvider.overrideWith(_EmptyCatalogController.new),
          ],
          child: const MaterialApp(home: CreateCatalogItemPage()),
        ),
      );
      await tester.tap(find.text('Layanan'));
      await tester.pumpAndSettle();
      final choice = find.text('Tanpa biaya dasar — Rp0');
      await tester.ensureVisible(choice);
      await tester.tap(choice);
      await tester.pumpAndSettle();
      final cost = tester
          .widgetList<TextField>(find.byType(TextField))
          .where((field) => field.enabled == false);
      expect(cost, hasLength(1));
      await tester.tap(choice);
      await tester.pumpAndSettle();
      expect(
        tester
            .widgetList<TextFormField>(find.byType(TextFormField))
            .where((f) => f.enabled == false),
        isEmpty,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('commission form offers all three scopes', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [employeesProvider.overrideWith((ref) async => [])],
        child: const MaterialApp(home: KaryawanPage()),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tambah'));
    await tester.pumpAndSettle();
    expect(find.text('Cakupan komisi'), findsOneWidget);
    await tester.tap(find.text('Barang dan jasa'));
    await tester.pumpAndSettle();
    expect(find.text('Jasa saja'), findsOneWidget);
    expect(find.text('Barang saja'), findsOneWidget);
    await tester.tap(find.text('Jasa saja'));
    await tester.pumpAndSettle();
    expect(find.text('Jasa saja'), findsOneWidget);
  });

  testWidgets('open employee form follows system theme and keeps the draft', (
    tester,
  ) async {
    final controller = _RecordingEmployeeController();
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 640);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await _pumpEmployeePage(tester, controller, Brightness.light);
    await _tapAndSettle(tester, find.text('Tambah'));
    expect(find.text('Tambah Karyawan'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField).first, 'Andi');
    await tester.enterText(find.byType(TextFormField).last, '101');
    await _tapAndSettle(tester, find.text('Barang dan jasa'));
    await _tapAndSettle(tester, find.text('Jasa saja').last);
    await _tapAndSettle(tester, find.byType(SwitchListTile));
    await _tapAndSettle(tester, find.text('Simpan'));
    expect(find.text('Nilai tidak valid'), findsOneWidget);

    for (final theme in [AppTheme.light(), AppTheme.dark(), AppTheme.light()]) {
      tester.platformDispatcher.platformBrightnessTestValue = theme.brightness;
      await tester.pumpAndSettle();
      final dialog = tester.widget<AlertDialog>(find.byType(AlertDialog));
      final input = tester.widget<InputDecorator>(
        find.descendant(
          of: find.byType(TextFormField).first,
          matching: find.byType(InputDecorator),
        ),
      );
      final save = tester.widget<FilledButton>(
        find.widgetWithText(FilledButton, 'Simpan'),
      );
      expect(dialog.backgroundColor, theme.colorScheme.surface);
      expect(dialog.titleTextStyle?.color, theme.colorScheme.onSurface);
      expect(input.decoration.fillColor, theme.inputDecorationTheme.fillColor);
      expect(
        save.style?.backgroundColor?.resolve({}),
        theme.colorScheme.primary,
      );
      expect(find.text('Andi'), findsOneWidget);
      expect(find.text('101'), findsOneWidget);
      expect(find.text('Jasa saja'), findsOneWidget);
      expect(find.text('Nilai tidak valid'), findsOneWidget);
      expect(
        tester.widget<SwitchListTile>(find.byType(SwitchListTile)).value,
        isFalse,
      );
    }

    await _tapAndSettle(tester, find.text('Batal'));
    expect(find.byType(AlertDialog), findsNothing);
    expect(controller.saves, isEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets('adds a commission employee in dark mode', (tester) async {
    final controller = _RecordingEmployeeController();
    await _pumpEmployeePage(tester, controller, Brightness.dark);
    await _tapAndSettle(tester, find.text('Tambah'));
    await _tapAndSettle(tester, find.text('Simpan'));
    expect(find.text('Wajib diisi'), findsOneWidget);
    expect(find.text('Nilai tidak valid'), findsOneWidget);
    expect(controller.saves, isEmpty);

    await tester.enterText(find.byType(TextFormField).first, 'Andi');
    await tester.enterText(find.byType(TextFormField).last, '7,5');
    await _tapAndSettle(tester, find.text('Barang dan jasa'));
    await _tapAndSettle(tester, find.text('Barang saja').last);
    await _tapAndSettle(tester, find.text('Simpan'));
    expect(find.byType(AlertDialog), findsNothing);
    expect(controller.saves.single, {
      'id': null,
      'name': 'Andi',
      'active': true,
      'type': 'commission',
      'scope': 'product',
      'commission': 7.5,
      'salary': null,
      'effectiveFrom': isA<DateTime>(),
    });
  });

  testWidgets('edits a salary employee and validates the selected scheme', (
    tester,
  ) async {
    final effectiveFrom = DateTime(2026, 9, 1);
    final controller = _RecordingEmployeeController();
    await _pumpEmployeePage(
      tester,
      controller,
      Brightness.dark,
      employees: [
        Employee(
          id: 8,
          name: 'Siti',
          isActive: true,
          compensationType: 'monthly_salary',
          monthlySalary: 3500000,
          effectiveFrom: effectiveFrom,
        ),
      ],
    );
    await _tapAndSettle(tester, find.text('Siti'));
    expect(find.text('Edit Karyawan'), findsOneWidget);
    expect(find.text('3500000.0'), findsOneWidget);
    expect(find.text('Rp'), findsOneWidget);
    expect(find.text('Cakupan komisi'), findsNothing);

    final scheme = find.byType(DropdownButtonFormField<String>);
    await _tapAndSettle(tester, scheme);
    await _tapAndSettle(tester, find.text('Komisi transaksi').last);
    expect(find.text('Cakupan komisi'), findsOneWidget);
    await _tapAndSettle(tester, find.text('Simpan'));
    expect(find.text('Nilai tidak valid'), findsOneWidget);

    await _tapAndSettle(tester, scheme.first);
    final salaryOption = find.descendant(
      of: find.byType(DropdownMenuItem<String>, skipOffstage: false),
      matching: find.text('Gaji bulanan'),
    );
    await _tapAndSettle(tester, salaryOption.last);
    expect(find.text('Cakupan komisi'), findsNothing);
    await tester.enterText(find.byType(TextFormField).last, '0');
    await _tapAndSettle(tester, find.text('Simpan'));
    expect(find.text('Nilai tidak valid'), findsOneWidget);
    expect(controller.saves, isEmpty);

    await tester.enterText(find.byType(TextFormField).last, '4000000');
    await _tapAndSettle(tester, find.byType(SwitchListTile));
    await _tapAndSettle(tester, find.text('Simpan'));
    expect(find.byType(AlertDialog), findsNothing);
    expect(controller.saves.single, {
      'id': 8,
      'name': 'Siti',
      'active': false,
      'type': 'monthly_salary',
      'scope': 'all',
      'commission': null,
      'salary': 4000000.0,
      'effectiveFrom': effectiveFrom,
    });
  });

  for (final (code, symbol, formattedSalary) in [
    ('USD', r'$', r'$1,234.56'),
    ('SGD', r'S$', r'S$1,234.56'),
  ]) {
    testWidgets('salary dialog and list use the configured $code currency', (
      tester,
    ) async {
      CurrencyFormatter.configure(currencyCode: code, currencySymbol: symbol);
      addTearDown(() {
        CurrencyFormatter.configure(currencyCode: 'IDR', currencySymbol: 'Rp');
      });
      final controller = _RecordingEmployeeController();
      await _pumpEmployeePage(
        tester,
        controller,
        Brightness.dark,
        employees: [
          Employee(
            id: 8,
            name: 'Siti',
            isActive: true,
            compensationType: 'monthly_salary',
            monthlySalary: 1234.56,
            effectiveFrom: DateTime(2026, 9, 1),
          ),
        ],
      );
      expect(find.text('Gaji bulanan $formattedSalary'), findsOneWidget);
      await _tapAndSettle(tester, find.text('Siti'));
      expect(find.text(symbol), findsOneWidget);
      expect(find.text('Rp'), findsNothing);
      expect(find.text('1234.56'), findsOneWidget);
      await _tapAndSettle(tester, find.text('Simpan'));
      expect(controller.saves.single['salary'], 1234.56);
    });
  }

  testWidgets('failed save leaves the employee draft available for retry', (
    tester,
  ) async {
    final controller = _RecordingEmployeeController()..failNextSave = true;
    await _pumpEmployeePage(tester, controller, Brightness.dark);
    await _tapAndSettle(tester, find.text('Tambah'));
    await tester.enterText(find.byType(TextFormField).first, 'Andi');
    await tester.enterText(find.byType(TextFormField).last, '20');
    await _tapAndSettle(tester, find.text('Simpan'));
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(find.text('Andi'), findsOneWidget);
    expect(find.text('20'), findsOneWidget);
    expect(find.byType(SnackBar), findsOneWidget);

    await _tapAndSettle(tester, find.text('Simpan'));
    expect(find.byType(AlertDialog), findsNothing);
    expect(controller.saves, hasLength(2));
    expect(controller.saves.last['commission'], 20.0);
  });

  testWidgets(
    'salary selection prefills locked monthly amount and excludes commission employees',
    (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            employeeSalaryForMonthProvider.overrideWith(
              (ref, selection) async => 3000000,
            ),
            activeEmployeesProvider.overrideWith(
              (ref) async => [
                Employee(
                  id: 1,
                  name: 'Gaji',
                  isActive: true,
                  compensationType: 'monthly_salary',
                  monthlySalary: 3000000,
                  effectiveFrom: DateTime(2026),
                ),
                Employee(
                  id: 2,
                  name: 'Komisi',
                  isActive: true,
                  compensationType: 'commission',
                  commissionPercent: 10,
                  effectiveFrom: DateTime(2026),
                ),
              ],
            ),
          ],
          child: const MaterialApp(home: TambahPengeluaranPage()),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Operasional'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Gaji Karyawan').last);
      await tester.pumpAndSettle();
      await tester.tap(find.byType(DropdownButtonFormField<int>));
      await tester.pumpAndSettle();
      expect(find.text('Komisi'), findsNothing);
      await tester.tap(find.text('Gaji').last);
      await tester.pumpAndSettle();
      expect(find.text('3.000.000'), findsOneWidget);
      expect(find.byType(TextField), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('profit shows commission separately without counting twice', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ProfitBreakdown(
            grossMargin: 100000,
            expenses: 40000,
            commissionExpenses: 10000,
            isComplete: true,
            onExpensesTap: () {},
          ),
        ),
      ),
    );
    expect(find.text('- Komisi karyawan'), findsOneWidget);
    expect(find.text('Rp10.000'), findsOneWidget);
    expect(find.text('- Pengeluaran lainnya'), findsOneWidget);
    expect(find.text('Rp30.000'), findsOneWidget);
    expect(find.text('Rp40.000'), findsNothing);
  });
}

Future<void> _pumpEmployeePage(
  WidgetTester tester,
  _RecordingEmployeeController controller,
  Brightness brightness, {
  List<Employee> employees = const [],
}) async {
  final platform = tester.platformDispatcher;
  platform.platformBrightnessTestValue = brightness;
  addTearDown(platform.clearPlatformBrightnessTestValue);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        employeesProvider.overrideWith((ref) async => employees),
        employeeControllerProvider.overrideWith(() => controller),
      ],
      child: MaterialApp(
        theme: AppTheme.light(),
        darkTheme: AppTheme.dark(),
        themeMode: ThemeMode.system,
        home: const KaryawanPage(),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _tapAndSettle(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

class _RecordingEmployeeController extends EmployeeController {
  final saves = <Map<String, Object?>>[];
  bool failNextSave = false;

  @override
  Future<void> save({
    int? id,
    required String name,
    required bool isActive,
    required String compensationType,
    double? commissionPercent,
    String commissionScope = 'all',
    double? monthlySalary,
    required DateTime effectiveFrom,
    String? notes,
  }) async {
    saves.add({
      'id': id,
      'name': name,
      'active': isActive,
      'type': compensationType,
      'scope': commissionScope,
      'commission': commissionPercent,
      'salary': monthlySalary,
      'effectiveFrom': effectiveFrom,
    });
    await Future<void>.value();
    if (failNextSave) {
      failNextSave = false;
      state = AsyncError(StateError('Save failed'), StackTrace.current);
      return;
    }
    state = const AsyncData(null);
  }
}
