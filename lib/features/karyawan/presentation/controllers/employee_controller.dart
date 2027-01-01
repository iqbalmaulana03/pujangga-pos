import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/services/dataset_generation.dart';
import '../../../../core/services/mutation_revision.dart';
import '../../data/repositories/employee_repository.dart';
import '../../domain/entities/employee.dart';

final employeesProvider = FutureProvider.autoDispose<List<Employee>>((ref) {
  ref.watch(datasetGenerationProvider);
  ref.watch(mutationRevisionProvider.select((r) => r.financial));
  return ref.watch(employeeRepositoryProvider).getEmployees();
}, retry: (_, _) => null);

final activeEmployeesProvider = FutureProvider<List<Employee>>((ref) async {
  ref.watch(datasetGenerationProvider);
  ref.watch(mutationRevisionProvider.select((r) => r.financial));
  final employees = await ref.watch(employeeRepositoryProvider).getEmployees();
  return employees.where((employee) => employee.isActive).toList();
});

final employeeControllerProvider =
    AsyncNotifierProvider<EmployeeController, void>(EmployeeController.new);

class EmployeeController extends AsyncNotifier<void> {
  @override
  Future<void> build() async {}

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
  }) => _commit(
    (repository) => repository.save(
      id: id,
      name: name,
      isActive: isActive,
      compensationType: compensationType,
      commissionPercent: commissionPercent,
      commissionScope: commissionScope,
      monthlySalary: monthlySalary,
      effectiveFrom: effectiveFrom,
      notes: notes,
    ),
  );

  Future<void> setActive(int id, bool isActive) =>
      _commit((repository) => repository.setActive(id, isActive));

  Future<void> _commit(
    Future<void> Function(EmployeeRepository repository) write,
  ) async {
    state = const AsyncLoading();
    try {
      final repository = ref.read(employeeRepositoryProvider);
      await ref.read(mutationRevisionProvider.notifier).commit({
        MutationDomain.financial,
      }, () => write(repository));
      state = const AsyncData(null);
    } catch (error, stack) {
      state = AsyncError(error, stack);
    }
  }
}
