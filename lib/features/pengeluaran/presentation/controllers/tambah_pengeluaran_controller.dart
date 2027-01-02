import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/services/mutation_revision.dart';
import '../../data/repositories/expense_repository.dart';

final tambahPengeluaranControllerProvider =
    AsyncNotifierProvider<TambahPengeluaranController, void>(
      TambahPengeluaranController.new,
    );

class TambahPengeluaranController extends AsyncNotifier<void> {
  @override
  FutureOr<void> build() {}

  Future<void> simpanPengeluaran({
    required double nominal,
    required String kategori,
    required DateTime tanggal,
    String? catatan,
    int? employeeId,
    int? expenseId,
  }) => _write((repository) {
    if (expenseId != null) {
      return repository.updateManualExpense(
        id: expenseId,
        amount: nominal,
        category: kategori,
        date: tanggal,
        notes: catatan,
      );
    }
    return repository.addExpense(
      amount: nominal,
      category: kategori,
      date: tanggal,
      notes: catatan,
      employeeId: employeeId,
    );
  });

  Future<void> hapusPengeluaran(int id) =>
      _write((repository) => repository.deleteManualExpense(id));

  Future<void> _write(
    Future<void> Function(ExpenseRepository repository) mutation,
  ) async {
    state = const AsyncLoading();
    try {
      final repository = ref.read(expenseRepositoryProvider);
      await ref.read(mutationRevisionProvider.notifier).commit({
        MutationDomain.financial,
      }, () => mutation(repository));
      state = const AsyncData(null);
    } catch (e, st) {
      state = AsyncError(e, st);
    }
  }
}
