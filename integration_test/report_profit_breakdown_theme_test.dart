import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:pujangga_pos/app/app.dart';
import 'package:pujangga_pos/core/database/app_database.dart';
import 'package:pujangga_pos/core/services/app_startup_service.dart';
import 'package:pujangga_pos/core/services/mutation_revision.dart';
import 'package:pujangga_pos/core/utils/app_date_formatting.dart';
import 'package:pujangga_pos/core/utils/currency_formatter.dart';
import 'package:pujangga_pos/features/laporan/presentation/controllers/laporan_controller.dart';
import 'package:pujangga_pos/features/laporan/presentation/pages/laporan_page.dart';
import 'package:pujangga_pos/features/pengeluaran/data/repositories/expense_repository.dart';
import 'package:pujangga_pos/features/pengeluaran/presentation/pages/pengeluaran_page.dart';

const _package = 'com.pujanggapos.pujangga_pos.issue167e2e';

class _TestDatabase extends AppDatabase {
  _TestDatabase(this.file);

  final String file;

  @override
  Future<String> databasePath() async => file;
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'Android menampilkan rincian laba, komisi, pengeluaran, dan status belum lengkap di kedua tema',
    (tester) async {
      initializeAppDateFormatting();
      CurrencyFormatter.configure(currencyCode: 'IDR', currencySymbol: 'Rp');
      final cache = await getTemporaryDirectory();
      expect(p.split(cache.path), contains(_package));
      expect(
        tester.view.physicalSize.width / tester.view.devicePixelRatio,
        closeTo(360, 0.01),
      );
      final directory = await cache.createTemp('issue167-db-');
      final database = _TestDatabase(p.join(directory.path, 'isolated.sqlite'));
      final container = ProviderContainer(
        retry: (_, _) => null,
        overrides: [appDatabaseProvider.overrideWithValue(database)],
      );
      addTearDown(() async {
        container.dispose();
        await database.reset();
        await directory.delete(recursive: true);
      });
      final db = await database.database();
      final main = (await db.rawQuery('PRAGMA database_list'))
          .singleWhere((row) => row['name'] == 'main');
      expect(main['file'], database.file);
      expect(p.isWithin(directory.path, main['file']! as String), isTrue);
      debugPrint(
        'E2E167_ISOLATED: dedicated package, temporary SQLite, 360 dp',
      );

      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final stamp = today.toIso8601String();
      final batch = db.batch();
      batch.insert('business_profile', {
        'business_name': 'Kedai Uji Laba',
        'business_type': 'Kedai kopi',
        'created_at': stamp,
        'updated_at': stamp,
      });
      batch.insert('categories', {
        'name': 'Minuman',
        'item_type': 'product',
        'created_at': stamp,
        'updated_at': stamp,
      });
      batch.insert('items', {
        'category_id': 1,
        'name': 'Kopi Susu',
        'sku': 'SKU-167',
        'item_type': 'product',
        'unit': 'gelas',
        'sale_price': 18000,
        'harga_modal': 12000,
        'stock_qty': 10,
        'created_at': stamp,
        'updated_at': stamp,
      });
      batch.insert('employees', {
        'id': 1,
        'name': 'Ari',
        'compensation_type': 'commission',
        'commission_percent': 10,
        'effective_from': stamp,
        'created_at': stamp,
        'updated_at': stamp,
      });
      batch.insert('sales_transactions', {
        'id': 1,
        'invoice_no': 'QA167-1',
        'transaction_date': stamp,
        'subtotal_amount': 36000,
        'total_amount': 36000,
        'payment_method': 'cash',
        'employee_id': 1,
        'employee_name_snapshot': 'Ari',
        'compensation_type_snapshot': 'commission',
        'commission_percent_snapshot': 10,
        'commission_amount': 3600,
        'status': 'completed',
        'created_at': stamp,
        'updated_at': stamp,
      });
      batch.insert('sales_transaction_items', {
        'transaction_id': 1,
        'item_id': 1,
        'item_name_snapshot': 'Kopi Susu',
        'item_type_snapshot': 'product',
        'unit_snapshot': 'gelas',
        'price_snapshot': 18000,
        'qty': 2,
        'line_subtotal': 36000,
        'line_total': 36000,
        'cost_price_snapshot': 12000,
        'created_at': stamp,
      });
      for (final (amount, category, notes, source) in [
        (1000, 'Komisi', 'Komisi Ari', 'commission'),
        (1500, 'Operasional', 'Listrik', null),
      ]) {
        batch.insert('expenses', {
          'amount': amount,
          'category': category,
          'notes': notes,
          'source_type': source,
          'employee_id': source == null ? null : 1,
          'expense_date': stamp,
          'created_at': stamp,
          'updated_at': stamp,
        });
      }
      await batch.commit(noResult: true);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const PujanggaPosApp(),
        ),
      );
      await tester.pumpAndSettle();

      final report = find.byType(LaporanPage);
      final profitTitle = find.text('Rincian laba');
      const incompleteMessage =
          'Margin belum lengkap. Lengkapi harga modal atau biaya dasar.';
      const darkSurface = Color(0xFF19232E);
      const darkInk = Color(0xFFEDF3F9);
      const darkSecondary = Color(0xFFB4C2D1);
      const darkNegative = Color(0xFFFFB4C0);
      const darkAccent = Color(0xFF9BB9FF);
      const lightSecondary = Color(0xFF434654);
      const lightInk = Color(0xFF061D2D);
      const lightNegative = Color(0xFFBA1A1A);
      const lightAccent = Color(0xFF003FB0);

      Future<void> waitFor(bool Function() condition) async {
        final deadline = DateTime.now().add(const Duration(seconds: 35));
        while (!condition() && DateTime.now().isBefore(deadline)) {
          await Future<void>.delayed(const Duration(milliseconds: 150));
          await tester.pump(const Duration(milliseconds: 150));
        }
        expect(condition(), isTrue);
      }

      Future<void> tap(Finder finder) async {
        expect(finder, findsOneWidget);
        await tester.ensureVisible(finder);
        await tester.pumpAndSettle();
        await tester.tap(finder);
        await tester.pumpAndSettle();
      }

      Future<void> setTheme(Brightness brightness) async {
        debugPrint('E2E167_THEME:${brightness.name}');
        await waitFor(() {
          return Theme.of(tester.element(report)).brightness == brightness;
        });
      }

      Future<void> capture(String name) async {
        await tester.pumpAndSettle();
        final pending = File(p.join(cache.path, 'issue167_pending_$name'));
        await pending.create();
        addTearDown(() async {
          if (await pending.exists()) await pending.delete();
        });
        debugPrint('E2E167_FRAME:$name');
        final deadline = DateTime.now().add(const Duration(seconds: 45));
        while (await pending.exists() && DateTime.now().isBefore(deadline)) {
          await Future<void>.delayed(const Duration(milliseconds: 150));
          await tester.pump();
        }
        expect(await pending.exists(), isFalse, reason: 'ADB capture $name');
      }

      Color? colorOf(Finder target) {
        expect(target, findsOneWidget);
        return tester.widget<Text>(target).style?.color;
      }

      Color? textColor(String label) => colorOf(find.text(label));

      Color? surfaceColor(Finder target) {
        Color? color;
        tester.element(target).visitAncestorElements((ancestor) {
          final widget = ancestor.widget;
          if (widget is Material &&
              widget.color != null &&
              widget.color!.a > 0) {
            color = widget.color;
            return false;
          }
          return true;
        });
        return color;
      }

      await tap(find.widgetWithText(NavigationDestination, 'Laporan'));
      await waitFor(() => profitTitle.evaluate().isNotEmpty);
      final snapshot = await container.read(salesReportSnapshotProvider.future);
      expect(snapshot.marginIsComplete, isTrue);
      expect(snapshot.margin, 12000);
      expect(snapshot.totalExpenses, 2500);
      expect(snapshot.commissionExpenses, 1000);

      // Panel tertutup pada tema terang.
      expect(profitTitle, findsOneWidget);
      expect(textColor('Rincian laba'), lightSecondary);
      expect(surfaceColor(profitTitle), Colors.white);
      expect(find.text('Margin Kotor'), findsNothing);
      expect(find.text(incompleteMessage), findsNothing);
      expect(find.text('Keuntungan Bersih'), findsOneWidget);
      expect(
        find.text(CurrencyFormatter.format(snapshot.netProfit)),
        findsOneWidget,
      );
      await capture('01-rincian-tertutup-terang');

      // Panel tertutup pada tema gelap.
      await setTheme(Brightness.dark);
      expect(textColor('Rincian laba'), darkSecondary);
      expect(surfaceColor(profitTitle), darkSurface);
      expect(find.text('Margin Kotor'), findsNothing);
      expect(find.text(incompleteMessage), findsNothing);
      await capture('02-rincian-tertutup-gelap');

      // Panel terbuka pada tema gelap: margin, pengeluaran (termasuk
      // komisi), dan tautan.
      await tap(profitTitle);
      expect(find.text('Margin Kotor'), findsOneWidget);
      expect(
        find.text(CurrencyFormatter.format(snapshot.margin)),
        findsOneWidget,
      );
      expect(find.text('Pengeluaran (termasuk komisi)'), findsOneWidget);
      expect(
        find.text(CurrencyFormatter.format(-snapshot.totalExpenses)),
        findsOneWidget,
      );
      expect(
        find.text(CurrencyFormatter.format(snapshot.commissionExpenses)),
        findsNothing,
      );
      expect(find.text(incompleteMessage), findsNothing);
      expect(textColor('Margin Kotor'), darkSecondary);
      expect(textColor(CurrencyFormatter.format(snapshot.margin)), darkInk);
      expect(textColor('Pengeluaran (termasuk komisi)'), darkSecondary);
      expect(
        textColor(CurrencyFormatter.format(-snapshot.totalExpenses)),
        darkNegative,
      );
      expect(textColor('Rincian Pengeluaran'), darkAccent);
      expect(surfaceColor(find.text('Margin Kotor')), darkSurface);
      final link = find.widgetWithText(InkWell, 'Rincian Pengeluaran');
      expect(link, findsOneWidget);
      expect(tester.getSize(link).height, greaterThanOrEqualTo(48));
      final chevron = find.descendant(
        of: link,
        matching: find.byIcon(Icons.chevron_right),
      );
      expect(chevron, findsOneWidget);
      expect(tester.widget<Icon>(chevron).color, darkAccent);
      await capture('03-rincian-terbuka-gelap');

      // Perubahan tema saat panel terbuka mempertahankan isi dan state buka.
      await setTheme(Brightness.light);
      expect(find.text('Margin Kotor'), findsOneWidget);
      expect(textColor('Margin Kotor'), lightSecondary);
      expect(textColor(CurrencyFormatter.format(snapshot.margin)), lightInk);
      expect(
        textColor(CurrencyFormatter.format(-snapshot.totalExpenses)),
        lightNegative,
      );
      expect(textColor('Rincian Pengeluaran'), lightAccent);
      expect(surfaceColor(find.text('Margin Kotor')), Colors.white);
      await capture('04-rincian-terbuka-terang');

      // Tautan Pengeluaran tetap membawa rentang laporan yang sama.
      await tap(find.text('Rincian Pengeluaran'));
      expect(find.byType(PengeluaranPage), findsOneWidget);
      final expensePage = tester.widget<PengeluaranPage>(
        find.byType(PengeluaranPage),
      );
      expect(expensePage.start, snapshot.start);
      expect(expensePage.end, snapshot.endExclusive);
      final entries = await container.read(
        expenseEntriesProvider((expensePage.start!, expensePage.end!)).future,
      );
      expect(entries, hasLength(2));
      expect(entries.map((row) => row['notes']).toSet(), {
        'Komisi Ari',
        'Listrik',
      });
      await tester.pumpAndSettle();
      expect(find.text('Komisi Ari'), findsOneWidget);
      expect(find.text('Listrik'), findsOneWidget);
      expect(find.text(CurrencyFormatter.format(2500)), findsOneWidget);
      await capture('05-halaman-pengeluaran-dari-tautan');

      // Kembali ke Laporan dengan panel tetap terbuka.
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(report, findsOneWidget);
      expect(find.text('Margin Kotor'), findsOneWidget);

      // Data belum lengkap: baris dan pesan status terbaca di kedua tema.
      await container.read(mutationRevisionProvider.notifier).commit(
        {MutationDomain.financial},
        () async {
          await db.insert('sales_transactions', {
            'id': 2,
            'invoice_no': 'QA167-2',
            'transaction_date': stamp,
            'subtotal_amount': 10000,
            'total_amount': 10000,
            'payment_method': 'cash',
            'status': 'completed',
            'created_at': stamp,
            'updated_at': stamp,
          });
          await db.insert('sales_transaction_items', {
            'transaction_id': 2,
            'item_id': 1,
            'item_name_snapshot': 'Kopi Susu',
            'item_type_snapshot': 'product',
            'price_snapshot': 10000,
            'qty': 1,
            'line_subtotal': 10000,
            'line_total': 10000,
            'created_at': stamp,
          });
        },
      );
      await waitFor(() => find.text('Belum lengkap').evaluate().isNotEmpty);
      await setTheme(Brightness.dark);
      expect(find.text('Belum lengkap'), findsNWidgets(2));
      expect(find.text(incompleteMessage), findsOneWidget);
      expect(colorOf(find.text('Belum lengkap').last), darkInk);
      expect(colorOf(find.text('Belum lengkap').first), darkNegative);
      expect(textColor(incompleteMessage), darkSecondary);
      expect(
        textColor(CurrencyFormatter.format(-snapshot.totalExpenses)),
        darkNegative,
      );
      expect(find.text('Rincian Pengeluaran'), findsOneWidget);
      await capture('06-rincian-belum-lengkap-gelap');

      await setTheme(Brightness.light);
      expect(find.text('Belum lengkap'), findsNWidgets(2));
      expect(find.text(incompleteMessage), findsOneWidget);
      expect(colorOf(find.text('Belum lengkap').last), lightInk);
      expect(colorOf(find.text('Belum lengkap').first), lightNegative);
      expect(textColor(incompleteMessage), lightSecondary);
      expect(surfaceColor(find.text('Margin Kotor')), Colors.white);
      await capture('07-rincian-belum-lengkap-terang');

      // Panel tertutup: status belum lengkap tetap terbaca pada ringkasan.
      await tap(profitTitle);
      expect(find.text('Margin Kotor'), findsNothing);
      expect(find.text(incompleteMessage), findsNothing);
      expect(find.text('Belum lengkap'), findsOneWidget);
      expect(textColor('Belum lengkap'), lightNegative);
      expect(find.text('Keuntungan Bersih'), findsOneWidget);
      await capture('08-tertutup-belum-lengkap-terang');

      final readback = await db.rawQuery(
        'SELECT COUNT(*) AS count FROM expenses',
      );
      expect(readback.single['count'], 2);
      expect(tester.takeException(), isNull);
      debugPrint(
        'E2E167_RESULT: margin, komisi, pengeluaran, belum lengkap, tautan',
      );
    },
  );
}
