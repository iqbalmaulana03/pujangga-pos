import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';
import 'package:pujangga_pos/app/theme/app_theme.dart';
import 'package:pujangga_pos/features/pengeluaran/data/repositories/expense_repository.dart';
import 'package:pujangga_pos/features/pengeluaran/presentation/pages/pengeluaran_page.dart';
import 'package:pujangga_pos/shared/widgets/profit_breakdown.dart';

void main() {
  setUpAll(() => initializeDateFormatting('id_ID'));

  testWidgets('known expenses remain visible when margin is incomplete', (
    tester,
  ) async {
    var opened = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ProfitBreakdown(
            grossMargin: 100000,
            expenses: 12345,
            isComplete: false,
            expenseLabel: 'Pengeluaran hari ini',
            onExpensesTap: () => opened = true,
          ),
        ),
      ),
    );
    expect(find.text('- Pengeluaran hari ini'), findsOneWidget);
    expect(find.text('Rp12.345'), findsOneWidget);
    expect(find.text('Belum lengkap'), findsOneWidget);
    expect(find.text('Rp100.000'), findsNothing);
    await tester.tap(find.text('- Pengeluaran hari ini'));
    expect(opened, isTrue);
  });

  testWidgets('profit breakdown memakai warna tema terang dan gelap', (
    tester,
  ) async {
    for (final dark in [false, true]) {
      await tester.pumpWidget(
        MaterialApp(
          theme: dark ? AppTheme.dark() : AppTheme.light(),
          home: Scaffold(
            body: ProfitBreakdown(
              grossMargin: 100000,
              expenses: 40000,
              commissionExpenses: 10000,
              isComplete: false,
              onExpensesTap: () {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final neutral = dark ? const Color(0xFFB4C2D1) : const Color(0xFF3F4947);
      final danger = dark ? const Color(0xFFFFB4C0) : const Color(0xFFBA1A1A);
      expect(
        tester.widget<Text>(find.text('Margin kotor')).style!.color,
        neutral,
      );
      for (final label in [
        '- Komisi karyawan',
        'Rp10.000',
        '- Pengeluaran lainnya',
        'Rp30.000',
      ]) {
        expect(
          tester.widget<Text>(find.text(label)).style!.color,
          danger,
          reason: label,
        );
      }
      expect(
        tester
            .widget<Text>(
              find.text(
                'Lengkapi harga modal / biaya dasar untuk menghitung laba.',
              ),
            )
            .style!
            .color,
        neutral,
      );
      for (final icon in tester.widgetList<Icon>(
        find.byIcon(Icons.chevron_right),
      )) {
        expect(icon.color, neutral);
      }
    }
  });

  testWidgets(
    'riwayat menyesuaikan tema sistem sambil mempertahankan periode',
    (tester) async {
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final tomorrow = DateTime(now.year, now.month, now.day + 1);
      final platform = tester.binding.platformDispatcher;
      addTearDown(platform.clearPlatformBrightnessTestValue);
      platform.platformBrightnessTestValue = Brightness.light;
      final requestedRanges = <(DateTime, DateTime)>[];
      final router = GoRouter(
        routes: [
          GoRoute(path: '/', builder: (_, _) => const PengeluaranPage()),
          GoRoute(
            path: '/add-expense',
            builder: (_, _) => const Scaffold(body: Text('Form Pengeluaran')),
          ),
        ],
      );
      addTearDown(router.dispose);
      // Entire family is overridden: this widget test never opens an application database.
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            expenseEntriesProvider.overrideWith((ref, range) async {
              requestedRanges.add(range);
              return range == (today, tomorrow)
                  ? []
                  : [
                      {
                        'amount': 10000.0,
                        'category': 'Komisi Karyawan',
                        'notes': 'Komisi karyawan',
                        'expense_date': today.toIso8601String(),
                      },
                      {
                        'amount': 3000000.0,
                        'category': 'Gaji Karyawan',
                        'notes': 'Gaji karyawan',
                        'expense_date': today.toIso8601String(),
                      },
                    ];
            }),
          ],
          child: MaterialApp.router(
            routerConfig: router,
            theme: AppTheme.light(),
            darkTheme: AppTheme.dark(),
            themeMode: ThemeMode.system,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Pengeluaran'), findsOneWidget);
      expect(find.text('Rp3.010.000'), findsOneWidget);
      expect(find.text('Komisi Karyawan'), findsOneWidget);
      expect(find.text('Gaji Karyawan'), findsOneWidget);
      Color? textColor(String text) =>
          tester.widget<Text>(find.text(text)).style?.color;
      bool isSelected(String text) => tester
          .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, text))
          .selected;

      expect(textColor('Rp3.010.000'), AppTheme.light().colorScheme.onSurface);
      expect(isSelected('Bulan ini'), isTrue);
      platform.platformBrightnessTestValue = Brightness.dark;
      await tester.pumpAndSettle();
      expect(isSelected('Bulan ini'), isTrue);
      expect(
        tester.getTopLeft(find.widgetWithText(ChoiceChip, 'Hari ini')).dx,
        16,
      );
      expect(textColor('Rp3.010.000'), AppTheme.darkScheme.onSurface);
      expect(textColor('Rp3.000.000'), AppTheme.darkScheme.onSurface);
      expect(
        textColor('Komisi karyawan'),
        AppTheme.darkScheme.onSurfaceVariant,
      );

      await tester.tap(find.text('Hari ini'));
      await tester.pumpAndSettle();
      expect(requestedRanges.last, (today, tomorrow));
      expect(textColor('Rp0'), AppTheme.darkScheme.onSurface);
      final dateFormat = DateFormat('d MMM yyyy', 'id_ID');
      expect(
        textColor(dateFormat.format(today)),
        AppTheme.darkScheme.onSurfaceVariant,
      );
      expect(
        textColor('Belum ada pengeluaran pada periode ini.'),
        AppTheme.darkScheme.onSurfaceVariant,
      );

      await tester.tap(find.text('Pilih tanggal'));
      await tester.pumpAndSettle();
      final picker = find.byType(DateRangePickerDialog);
      expect(picker, findsOneWidget);
      Navigator.of(tester.element(picker)).pop();
      await tester.pumpAndSettle();
      expect(isSelected('Hari ini'), isTrue);
      expect(requestedRanges.last, (today, tomorrow));

      await tester.tap(find.text('Pilih tanggal'));
      await tester.pumpAndSettle();
      final customStart = DateTime(now.year, now.month, now.day - 2);
      Navigator.of(tester.element(picker))
          .pop(DateTimeRange(start: customStart, end: today));
      await tester.pumpAndSettle();
      expect(isSelected('Pilih tanggal'), isTrue);
      expect(requestedRanges.last, (customStart, tomorrow));
      expect(
        textColor(
          DateUtils.isSameMonth(customStart, today)
              ? '${customStart.day}–${dateFormat.format(today)}'
              : '${dateFormat.format(customStart)} – ${dateFormat.format(today)}',
        ),
        AppTheme.darkScheme.onSurfaceVariant,
      );
      expect(find.text('Rp3.010.000'), findsOneWidget);

      platform.platformBrightnessTestValue = Brightness.light;
      await tester.pumpAndSettle();
      expect(isSelected('Pilih tanggal'), isTrue);
      expect(requestedRanges.last, (customStart, tomorrow));
      expect(textColor('Rp3.010.000'), AppTheme.light().colorScheme.onSurface);

      await tester.tap(find.text('Bulan ini'));
      await tester.pumpAndSettle();
      expect(isSelected('Bulan ini'), isTrue);
      await tester.tap(find.text('Hari ini'));
      await tester.pumpAndSettle();
      expect(
        find.text('Belum ada pengeluaran pada periode ini.'),
        findsOneWidget,
      );

      platform.platformBrightnessTestValue = Brightness.dark;
      await tester.pumpAndSettle();
      final add = find.widgetWithText(
        FilledButton,
        'Tambah Pengeluaran',
      );
      expect(
        tester
            .widget<FilledButton>(add)
            .defaultStyleOf(tester.element(add))
            .backgroundColor
            ?.resolve({}),
        AppTheme.darkScheme.primary,
      );
      await tester.tap(find.text('Tambah Pengeluaran'));
      await tester.pumpAndSettle();
      expect(find.text('Form Pengeluaran'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('riwayat mode gelap menampilkan galat dan dapat memuat ulang', (
    tester,
  ) async {
    var attempts = 0;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          expenseEntriesProvider.overrideWith((ref, range) async {
            if (++attempts == 1) throw StateError('Gagal memuat pengeluaran');
            return [];
          }),
        ],
        child: MaterialApp(
          theme: AppTheme.dark(),
          home: const PengeluaranPage(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final error = find.text('Data pengeluaran gagal dimuat.');
    expect(
      tester.widget<Text>(error).style?.color,
      AppTheme.darkScheme.onSurface,
    );
    await tester.tap(find.text('Coba lagi'));
    await tester.pumpAndSettle();
    expect(error, findsNothing);
    expect(find.text('Rp0'), findsOneWidget);
    expect(attempts, 2);
  });
}
