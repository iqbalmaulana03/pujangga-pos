import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:logging/logging.dart';
import 'package:pujangga_pos/core/database/app_database.dart';
import 'package:pujangga_pos/features/pengaturan/data/services/sales_report_csv_export_service.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  test('menulis file CSV dari transaksi selesai pada database uji', () async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    final root = await Directory.systemTemp.createTemp('sales_csv_test_');
    final database = _TestDatabase(
      '${root.path}${Platform.pathSeparator}sales.sqlite',
    );
    addTearDown(() async {
      await database.reset();
      await root.delete(recursive: true);
    });
    final db = await database.database();
    const older = '2026-07-12T09:00:00.000';
    const newer = '2026-07-12T10:00:00.000';
    final itemId = await db.insert('items', {
      'name': 'Produk uji',
      'item_type': 'product',
      'sale_price': 45000,
      'created_at': older,
      'updated_at': older,
    });
    final batch = db.batch();
    for (final (id, date, total, method, status) in [
      (1, older, 125000.5, 'qris', 'completed'),
      (2, newer, 45000, 'cash', 'completed'),
      (3, newer, 10000, 'cash', 'voided'),
    ]) {
      batch.insert('sales_transactions', {
        'id': id,
        'invoice_no': 'INV-00$id',
        'transaction_date': date,
        'total_amount': total,
        'payment_method': method,
        'status': status,
        'created_at': date,
        'updated_at': date,
      });
    }
    batch.insert('sales_transaction_items', {
      'transaction_id': 2,
      'item_id': itemId,
      'item_name_snapshot': 'Paket "Hemat", Es Teh',
      'item_type_snapshot': 'product',
      'price_snapshot': 45000,
      'qty': 1,
      'line_subtotal': 45000,
      'line_total': 45000,
      'created_at': newer,
    });
    await batch.commit();

    final service = SalesReportCsvExportService(
      database: database,
      logger: Logger.root,
      exportDirectoryProvider: () async => root,
    );
    final result = await service.exportSalesReport();
    expect(result.transactionCount, 2);
    expect(result.fileName, matches(r'^sales_report_.*\.csv$'));
    expect(
      await File(result.filePath).readAsString(),
      'nomor_invoice,tanggal_transaksi,total_transaksi,metode_pembayaran,jumlah_item,ringkasan_item\n'
      '"INV-002","$newer","45000.00","Tunai","1","Paket ""Hemat"", Es Teh"\n'
      '"INV-001","$older","125000.50","QRIS","0",""\n',
    );
  });

  test('membangun CSV laporan penjualan dengan header yang konsisten', () {
    final service = SalesReportCsvExportService(
      database: AppDatabase.instance,
      logger: Logger.root,
    );

    final csv = service.buildCsvForRows([
      {
        'invoice_no': 'INV-001',
        'transaction_date': '2026-07-12T09:00:00.000',
        'total_amount': 125000.0,
        'payment_method': 'qris',
        'item_count': 2,
        'item_summary': 'Es Kopi Susu | Croffle',
      },
    ]);

    final lines = csv.trim().split('\n');
    expect(
      lines.first,
      'nomor_invoice,tanggal_transaksi,total_transaksi,metode_pembayaran,jumlah_item,ringkasan_item',
    );
    expect(lines.last, contains('"INV-001"'));
    expect(lines.last, contains('"QRIS"'));
    expect(lines.last, contains('"2"'));
    expect(lines.last, contains('"Es Kopi Susu | Croffle"'));
  });

  test('meng-escape nilai CSV yang mengandung koma dan kutip', () {
    final service = SalesReportCsvExportService(
      database: AppDatabase.instance,
      logger: Logger.root,
    );

    final csv = service.buildCsvForRows([
      {
        'invoice_no': 'INV-002',
        'transaction_date': '2026-07-12T10:00:00.000',
        'total_amount': 45000.0,
        'payment_method': 'cash',
        'item_count': 1,
        'item_summary': 'Paket "Hemat", Es Teh',
      },
    ]);

    final lines = csv.trim().split('\n');
    expect(lines.last, contains('"Tunai"'));
    expect(lines.last, contains('"Paket ""Hemat"", Es Teh"'));
  });

  test('menetralkan awalan formula dan tetap mengutip newline pada teks', () {
    final service = SalesReportCsvExportService(
      database: AppDatabase.instance,
      logger: Logger.root,
    );

    final csv = service.buildCsvForRows([
      {
        'invoice_no': 'INV-003',
        'transaction_date': '2026-07-12T11:00:00.000',
        'total_amount': 12000.0,
        'payment_method': 'cash',
        'item_count': 1,
        'item_summary': '=HYPERLINK("https://invalid", "click"),\n@SUM(A1:A2)',
      },
      {
        'invoice_no': '+CMD',
        'transaction_date': '2026-07-12T12:00:00.000',
        'total_amount': 1.0,
        'payment_method': 'cash',
        'item_count': 1,
        'item_summary': '-1 + @name',
      },
    ]);

    expect(csv, contains("\"'=HYPERLINK("));
    expect(csv, contains("\"'+CMD\""));
    expect(csv, contains("\"'-1 + @name\""));
    expect(csv, contains('\n@SUM(A1:A2)'));
  });
}

class _TestDatabase extends AppDatabase {
  _TestDatabase(this.path);

  final String path;

  @override
  Future<String> databasePath() async => path;
}
