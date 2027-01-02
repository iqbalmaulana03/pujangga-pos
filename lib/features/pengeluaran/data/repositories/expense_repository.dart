import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/database/app_database.dart';
import '../../../../core/database/employee_compensation_history.dart';
import '../../../../core/services/app_startup_service.dart';
import '../../../../core/services/dataset_generation.dart';
import '../../../../core/services/mutation_revision.dart';
import '../services/employee_expense_service.dart';

const salaryExpenseCategory = 'Gaji Karyawan';
const manualExpenseCategories = ['Operasional', 'Bahan Baku', 'Lain-lain'];

bool isManualExpense(Map<String, Object?> row) => row['source_type'] == null;

({String? employee, DateTime? month, String? note}) expenseSalarySnapshot(
  Map<String, Object?> row,
) {
  final period = row['period_key'] as String?;
  final month = period == null ? null : DateTime.tryParse('$period-01');
  final note = row['notes'] as String?;
  if (row['source_type'] == 'monthly_salary' &&
      period != null &&
      note != null &&
      note.startsWith('Gaji ')) {
    final lines = note.split('\n');
    final suffix = ' - $period';
    if (lines.first.endsWith(suffix)) {
      return (
        employee: lines.first.substring(5, lines.first.length - suffix.length),
        month: month,
        note: lines.skip(1).join('\n'),
      );
    }
  }
  return (employee: null, month: month, note: note);
}

final expenseRepositoryProvider = Provider<ExpenseRepository>((ref) {
  return ExpenseRepository(database: ref.watch(appDatabaseProvider));
});

class ExpenseRepository {
  const ExpenseRepository({required this.database, this.now = DateTime.now});

  final AppDatabase database;
  final DateTime Function() now;

  Future<double?> salaryForMonth(int employeeId, DateTime month) =>
      database.runWrite(() async {
        final db = await database.database();
        return db.transaction((txn) async {
          await EmployeeCompensationHistory.seedMissing(txn);
          final period = await EmployeeCompensationHistory.salaryForMonth(
            txn,
            employeeId,
            month,
          );
          return (period?['monthly_salary'] as num?)?.toDouble();
        });
      });

  Future<void> addExpense({
    required double amount,
    required String category,
    required DateTime date,
    String? notes,
    int? employeeId,
  }) => database.runWrite(() async {
    final db = await database.database();
    final timestamp = DateTime.now().toIso8601String();
    if (category == salaryExpenseCategory) {
      if (employeeId == null) {
        throw ArgumentError('Pilih karyawan untuk pengeluaran gaji.');
      }
      await db.transaction((txn) async {
        await EmployeeCompensationHistory.seedMissing(txn);
        final employee = await EmployeeCompensationHistory.salaryForMonth(
          txn,
          employeeId,
          date,
        );
        if (employee == null) {
          throw StateError(
            'Karyawan bergaji bulanan tidak tersedia pada periode ini.',
          );
        }
        final salary = (employee['monthly_salary'] as num?)?.toDouble() ?? 0;
        if (!salary.isFinite || salary <= 0) {
          throw StateError('Gaji karyawan belum valid.');
        }
        final effective = DateTime.parse(employee['valid_from'] as String);
        if (date.isBefore(
          DateTime(effective.year, effective.month, effective.day),
        )) {
          throw StateError(
            'Tanggal pengeluaran mendahului tanggal mulai karyawan.',
          );
        }
        final period =
            '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}';
        final existing = await txn.query(
          'expenses',
          where: 'source_type = ? AND source_id = ? AND period_key = ?',
          whereArgs: ['monthly_salary', employeeId, period],
        );
        if (existing.isNotEmpty) {
          throw StateError('Gaji karyawan untuk bulan ini sudah tercatat.');
        }
        await txn.insert('expenses', {
          'amount': salary, 'category': category,
          'notes':
              'Gaji ${employee['employee_name']} - $period${notes == null ? '' : '\n$notes'}',
          // Match the automatic accrual date, independent of read/entry order.
          'expense_date':
              (effective.isAfter(DateTime(date.year, date.month))
                      ? effective
                      : DateTime(date.year, date.month))
                  .toIso8601String(),
          'created_at': timestamp, 'updated_at': timestamp,
          'source_type': 'monthly_salary', 'source_id': employeeId,
          'employee_id': employeeId, 'period_key': period,
        });
      });
      return;
    }
    if (!amount.isFinite || amount <= 0) {
      throw ArgumentError('Nominal tidak valid.');
    }

    await db.insert('expenses', {
      'amount': amount,
      'category': category,
      'notes': notes,
      'expense_date': date.toIso8601String(),
      'created_at': timestamp,
      'updated_at': timestamp,
    });
  });

  Future<List<Map<String, Object?>>> getExpenses(
    DateTime start,
    DateTime end,
  ) async {
    await EmployeeExpenseService(database: database, now: now).reconcile();
    final db = await database.database();
    return db.query(
      'expenses',
      where: 'expense_date >= ? AND expense_date < ?',
      whereArgs: [start.toIso8601String(), end.toIso8601String()],
      orderBy: 'expense_date DESC, id DESC',
    );
  }

  Future<Map<String, Object?>?> getExpense(int id) async {
    final db = await database.database();
    final rows = await db.query('expenses', where: 'id = ?', whereArgs: [id]);
    return rows.singleOrNull;
  }

  Future<void> updateManualExpense({
    required int id,
    required double amount,
    required String category,
    required DateTime date,
    String? notes,
  }) => database.runWrite(() async {
    if (!amount.isFinite || amount <= 0) {
      throw ArgumentError('Nominal tidak valid.');
    }
    final db = await database.database();
    final changed = await db.update(
      'expenses',
      {
        'amount': amount,
        'category': category,
        'notes': notes,
        'expense_date': date.toIso8601String(),
        'updated_at': now().toIso8601String(),
      },
      where: '''
        id = ? AND source_type IS NULL
        AND (category = ? OR ? IN (?, ?, ?))
      ''',
      whereArgs: [id, category, category, ...manualExpenseCategories],
    );
    _requireManualChange(changed);
  });

  Future<void> deleteManualExpense(int id) => database.runWrite(() async {
    final db = await database.database();
    final changed = await db.delete(
      'expenses',
      where: 'id = ? AND source_type IS NULL',
      whereArgs: [id],
    );
    _requireManualChange(changed);
  });

  void _requireManualChange(int changed) {
    if (changed != 1) {
      throw StateError('Pengeluaran manual sudah tidak tersedia.');
    }
  }
}

final expenseDetailProvider = FutureProvider.autoDispose
    .family<Map<String, Object?>?, int>((ref, id) {
      ref.watch(datasetGenerationProvider);
      ref.watch(mutationRevisionProvider.select((r) => r.financial));
      return ref.watch(expenseRepositoryProvider).getExpense(id);
    }, retry: (_, _) => null);

// Tampilkan kegagalan segera agar pengguna dapat memilih Coba lagi.
final expenseEntriesProvider = FutureProvider.autoDispose
    .family<List<Map<String, Object?>>, (DateTime, DateTime)>((ref, range) {
      ref.watch(datasetGenerationProvider);
      ref.watch(mutationRevisionProvider.select((r) => r.financial));
      return ref
          .watch(expenseRepositoryProvider)
          .getExpenses(range.$1, range.$2);
    }, retry: (_, _) => null);

final employeeSalaryForMonthProvider = FutureProvider.autoDispose
    .family<double?, (int, DateTime)>((ref, selection) {
      ref.watch(datasetGenerationProvider);
      ref.watch(mutationRevisionProvider.select((r) => r.financial));
      return ref
          .watch(expenseRepositoryProvider)
          .salaryForMonth(selection.$1, selection.$2);
    });
