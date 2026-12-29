import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/errors/app_exception.dart';
import '../controllers/employee_controller.dart';
import '../../domain/entities/employee.dart';

class KaryawanPage extends ConsumerWidget {
  const KaryawanPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final employees = ref.watch(employeesProvider);
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAF8),
      appBar: AppBar(title: const Text('Karyawan')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showForm(context),
        label: const Text('Tambah'),
        icon: const Icon(Icons.person_add),
        backgroundColor: const Color(0xFF0D5C56),
        foregroundColor: Colors.white,
      ),
      body: employees.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Gagal memuat karyawan: $e')),
        data: (items) => items.isEmpty
            ? const Center(child: Text('Belum ada data karyawan.'))
            : ListView.separated(
                padding: const EdgeInsets.all(16),
                itemCount: items.length,
                separatorBuilder: (_, _) => const SizedBox(height: 8),
                itemBuilder: (context, index) => _EmployeeTile(
                  employee: items[index],
                  onTap: () => _showForm(context, items[index]),
                ),
              ),
      ),
    );
  }

  Future<void> _showForm(BuildContext context, [Employee? employee]) async {
    await showDialog<void>(
      context: context,
      builder: (_) => _EmployeeFormDialog(employee: employee),
    );
  }
}

class _EmployeeFormDialog extends ConsumerStatefulWidget {
  const _EmployeeFormDialog({this.employee});

  final Employee? employee;

  @override
  ConsumerState<_EmployeeFormDialog> createState() =>
      _EmployeeFormDialogState();
}

class _EmployeeFormDialogState extends ConsumerState<_EmployeeFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _value;
  late String _type;
  late String _scope;
  late bool _active;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final employee = widget.employee;
    _name = TextEditingController(text: employee?.name);
    _value = TextEditingController(
      text:
          (employee?.isCommission == true
                  ? employee?.commissionPercent
                  : employee?.monthlySalary)
              ?.toString(),
    );
    _type = employee?.compensationType ?? 'commission';
    _scope = employee?.commissionScope ?? 'all';
    _active = employee?.isActive ?? true;
  }

  @override
  void dispose() {
    _name.dispose();
    _value.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving || !_formKey.currentState!.validate()) return;

    setState(() => _saving = true);
    final employee = widget.employee;
    final amount = double.parse(_value.text.replaceAll(',', '.'));
    await ref
        .read(employeeControllerProvider.notifier)
        .save(
          id: employee?.id,
          name: _name.text,
          isActive: _active,
          compensationType: _type,
          commissionScope: _scope,
          commissionPercent: _type == 'commission' ? amount : null,
          monthlySalary: _type == 'monthly_salary' ? amount : null,
          effectiveFrom: employee?.effectiveFrom ?? DateTime.now(),
        );
    if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;

    final saveState = ref.read(employeeControllerProvider);
    if (saveState.hasError) {
      setState(() => _saving = false);
      final error = saveState.error;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            error is AppException
                ? error.message
                : 'Karyawan gagal disimpan. Periksa data lalu coba lagi.',
          ),
        ),
      );
      return;
    }

    FocusManager.instance.primaryFocus?.unfocus();
    await Future<void>.delayed(const Duration(milliseconds: 100));
    if (mounted && ModalRoute.of(context)?.isCurrent == true) {
      Navigator.of(context).pop();
    }
  }

  Widget _field(String label, Widget child) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ExcludeSemantics(
          child: Text(
            label,
            style: theme.textTheme.labelMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
        const SizedBox(height: 6),
        Semantics(label: label, child: child),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isCommission = _type == 'commission';
    final secondaryText = theme.textTheme.bodyMedium?.copyWith(
      color: colors.onSurfaceVariant,
    );
    final unit = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Text(isCommission ? '%' : 'Rp', style: secondaryText),
    );
    final buttonShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(12),
    );

    return AlertDialog(
      scrollable: true,
      constraints: const BoxConstraints(maxWidth: 342),
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      backgroundColor: colors.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: colors.outlineVariant),
      ),
      titlePadding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
      titleTextStyle: theme.textTheme.titleLarge?.copyWith(
        color: colors.onSurface,
        fontSize: 20,
        fontWeight: FontWeight.w600,
      ),
      title: Text(
        widget.employee == null ? 'Tambah Karyawan' : 'Edit Karyawan',
      ),
      contentPadding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _field(
              'Nama karyawan',
              TextFormField(
                controller: _name,
                decoration: const InputDecoration(
                  hintText: 'Masukkan nama karyawan',
                ),
                validator: (value) =>
                    value!.trim().isEmpty ? 'Wajib diisi' : null,
              ),
            ),
            const SizedBox(height: 16),
            _field(
              'Skema kompensasi',
              DropdownButtonFormField<String>(
                initialValue: _type,
                isExpanded: true,
                dropdownColor: colors.surfaceContainerHighest,
                iconEnabledColor: colors.onSurfaceVariant,
                decoration: const InputDecoration(),
                items: const [
                  DropdownMenuItem(
                    value: 'commission',
                    child: Text(
                      'Komisi transaksi',
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  DropdownMenuItem(
                    value: 'monthly_salary',
                    child: Text(
                      'Gaji bulanan',
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
                onChanged: _saving
                    ? null
                    : (value) => setState(() => _type = value!),
              ),
            ),
            const SizedBox(height: 16),
            _field(
              isCommission ? 'Persentase komisi (%)' : 'Gaji bulanan',
              TextFormField(
                controller: _value,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: InputDecoration(
                  prefixIcon: isCommission ? null : unit,
                  suffixIcon: isCommission ? unit : null,
                  prefixIconConstraints: const BoxConstraints(),
                  suffixIconConstraints: const BoxConstraints(),
                ),
                validator: (value) {
                  final amount = double.tryParse(value!.replaceAll(',', '.'));
                  if (amount == null ||
                      !amount.isFinite ||
                      amount <= 0 ||
                      (isCommission && amount > 100)) {
                    return 'Nilai tidak valid';
                  }
                  return null;
                },
              ),
            ),
            if (isCommission) ...[
              const SizedBox(height: 16),
              _field(
                'Cakupan komisi',
                DropdownButtonFormField<String>(
                  initialValue: _scope,
                  isExpanded: true,
                  dropdownColor: colors.surfaceContainerHighest,
                  iconEnabledColor: colors.onSurfaceVariant,
                  decoration: const InputDecoration(),
                  items: const [
                    DropdownMenuItem(
                      value: 'all',
                      child: Text(
                        'Barang dan jasa',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    DropdownMenuItem(
                      value: 'product',
                      child: Text(
                        'Barang saja',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    DropdownMenuItem(
                      value: 'service',
                      child: Text('Jasa saja', overflow: TextOverflow.ellipsis),
                    ),
                  ],
                  onChanged: _saving
                      ? null
                      : (value) => setState(() => _scope = value!),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Dihitung setelah diskon, tanpa pajak.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
            ],
            const SizedBox(height: 8),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(
                'Karyawan aktif',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: colors.onSurface,
                ),
              ),
              value: _active,
              onChanged: (value) => setState(() => _active = value),
              activeThumbColor: colors.onPrimary,
              activeTrackColor: colors.primary,
              inactiveThumbColor: colors.onSurfaceVariant,
              inactiveTrackColor: colors.outlineVariant,
            ),
          ],
        ),
      ),
      actionsPadding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
      actions: [
        TextButton(
          style: TextButton.styleFrom(
            foregroundColor: colors.onSurfaceVariant,
            shape: buttonShape,
          ),
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Batal'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: colors.primary,
            foregroundColor: colors.onPrimary,
            shape: buttonShape,
          ),
          onPressed: _saving ? null : _save,
          child: const Text('Simpan'),
        ),
      ],
    );
  }
}

class _EmployeeTile extends StatelessWidget {
  const _EmployeeTile({required this.employee, required this.onTap});
  final Employee employee;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Card(
    child: ListTile(
      onTap: onTap,
      leading: CircleAvatar(
        child: Text(
          employee.name.isEmpty ? '?' : employee.name[0].toUpperCase(),
        ),
      ),
      title: Text(employee.name),
      subtitle: Text(
        employee.isCommission
            ? 'Komisi ${employee.commissionPercent?.toStringAsFixed(1)}% · ${employee.commissionScopeLabel}'
            : 'Gaji bulanan Rp ${employee.monthlySalary?.toStringAsFixed(0)}',
      ),
      trailing: Chip(label: Text(employee.isActive ? 'Aktif' : 'Nonaktif')),
    ),
  );
}
