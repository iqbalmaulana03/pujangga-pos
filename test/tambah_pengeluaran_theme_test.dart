import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:pujangga_pos/app/theme/app_theme.dart';
import 'package:pujangga_pos/features/pengeluaran/data/repositories/expense_repository.dart';
import 'package:pujangga_pos/features/pengeluaran/presentation/pages/tambah_pengeluaran_page.dart';

class _ExpenseRepository extends Fake implements ExpenseRepository {
  final submissions =
      <({double amount, String category, DateTime date, String? notes})>[];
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
    ));
    return response.future;
  }
}

const _saveLabel = 'Simpan Pengeluaran';
final _amount = find.byType(TextFormField).first;
final _notes = find.byType(TextFormField).last;

Future<void> _openForm(
  WidgetTester tester,
  _ExpenseRepository repository,
) async {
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
      overrides: [expenseRepositoryProvider.overrideWithValue(repository)],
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

void main() {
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
        brightness == Brightness.dark
            ? AppTheme.dark().scaffoldBackgroundColor
            : AppTheme.light().colorScheme.surface,
      );
      expect(tester.widget<TextFormField>(_amount).controller!.text, '25000');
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
      final picker = find.byType(DatePickerDialog);
      final initial = tester.widget<DatePickerDialog>(picker).initialDate!;
      final selected = DateTime(initial.year, initial.month, initial.day - 1);
      final dateFormat = DateFormat('dd MMM yyyy');
      final localizations = MaterialLocalizations.of(tester.element(picker));

      tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
      await tester.pumpAndSettle();
      expect(Theme.of(tester.element(picker)).brightness, Brightness.dark);
      await tester.tap(find.text(localizations.cancelButtonLabel));
      await tester.pumpAndSettle();
      expect(find.text(dateFormat.format(initial)), findsOneWidget);

      await tester.tap(dateIcon);
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip(localizations.inputDateModeButtonLabel));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.descendant(of: picker, matching: find.byType(TextField)),
        localizations.formatCompactDate(selected),
      );
      await tester.tap(find.text(localizations.okButtonLabel));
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
        final error = find.text('Nominal tidak valid');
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
      await tester.enterText(_amount, '12500,50');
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
      expect(
        tester.widget<TextFormField>(_amount).controller!.text,
        '12500,50',
      );
      expect(
        tester.widget<TextFormField>(_notes).controller!.text,
        '  Beli kemasan  ',
      );

      repository.response = Completer<void>();
      await tester.tap(save);
      await tester.pump();
      expect(repository.submissions, hasLength(2));
      expect(repository.submissions.last, repository.submissions.first);
      expect(repository.submissions.last.amount, 12500.50);
      expect(repository.submissions.last.notes, 'Beli kemasan');
      repository.response.complete();
      await tester.pumpAndSettle();
      expect(find.text('Pengeluaran berhasil disimpan'), findsOneWidget);
      expect(find.byType(TambahPengeluaranPage), findsNothing);
    },
  );
}
