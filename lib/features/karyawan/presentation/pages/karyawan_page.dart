import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/theme/app_semantic_colors.dart';
import '../../../../core/errors/app_exception.dart';
import '../../domain/entities/employee.dart';
import '../controllers/employee_controller.dart';

class KaryawanPage extends ConsumerWidget {
  const KaryawanPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final background = isDark ? theme.scaffoldBackgroundColor : colors.surface;
    final employees = ref.watch(employeesProvider);
    return Scaffold(
      backgroundColor: background,
      appBar: AppBar(
        title: const Text('Karyawan'),
        backgroundColor: background,
        foregroundColor: colors.onSurface,
        scrolledUnderElevation: 0,
        shape: Border(bottom: BorderSide(color: colors.outlineVariant)),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showForm(context),
        label: const Text('Tambah'),
        icon: const Icon(Icons.person_add_outlined),
        backgroundColor: colors.primary,
        foregroundColor: colors.onPrimary,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      body: employees.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => _EmployeeListMessage(
          'Gagal memuat data karyawan.',
          onRetry: () => ref.invalidate(employeesProvider),
        ),
        data: (items) => items.isEmpty
            ? const _EmployeeListMessage('Belum ada data karyawan.')
            : ListView.separated(
                padding: EdgeInsets.fromLTRB(
                  16,
                  16,
                  16,
                  88 + MediaQuery.paddingOf(context).bottom,
                ),
                itemCount: items.length,
                separatorBuilder: (_, _) => const SizedBox(height: 10),
                itemBuilder: (context, index) => _EmployeeTile(
                  employee: items[index],
                  onTap: () => _showForm(context, items[index]),
                ),
              ),
      ),
    );
  }

  Future<void> _showForm(BuildContext context, [Employee? employee]) {
    return showDialog<void>(
      context: context,
      builder: (_) => _EmployeeFormDialog(employee: employee),
    );
  }
}

class _EmployeeFormDialog extends ConsumerStatefulWidget {
  const _EmployeeFormDialog({required this.employee});

  final Employee? employee;

  @override
  ConsumerState<_EmployeeFormDialog> createState() =>
      _EmployeeFormDialogState();
}

class _EmployeeFormDialogState extends ConsumerState<_EmployeeFormDialog> {
  final formKey = GlobalKey<FormState>();
  late final TextEditingController name;
  late final TextEditingController value;
  late String type;
  late String scope;
  late bool active;

  @override
  void initState() {
    super.initState();
    final employee = widget.employee;
    name = TextEditingController(text: employee?.name);
    value = TextEditingController(
      text: employee?.isCommission == true
          ? '${employee?.commissionPercent ?? ''}'
          : '${employee?.monthlySalary ?? ''}',
    );
    type = employee?.compensationType ?? 'commission';
    scope = employee?.commissionScope ?? 'all';
    active = employee?.isActive ?? true;
  }

  @override
  void dispose() {
    name.dispose();
    value.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!formKey.currentState!.validate()) return;
    final employee = widget.employee;
    final n = double.parse(value.text.replaceAll(',', '.'));
    await ref
        .read(employeeControllerProvider.notifier)
        .save(
          id: employee?.id,
          name: name.text,
          isActive: active,
          compensationType: type,
          commissionScope: scope,
          commissionPercent: type == 'commission' ? n : null,
          monthlySalary: type == 'monthly_salary' ? n : null,
          effectiveFrom: employee?.effectiveFrom ?? DateTime.now(),
        );
    if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
    final saveState = ref.read(employeeControllerProvider);
    if (saveState.hasError) {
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
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.employee == null ? 'Tambah Karyawan' : 'Edit Karyawan'),
    content: Form(
      key: formKey,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextFormField(
              controller: name,
              decoration: const InputDecoration(labelText: 'Nama karyawan'),
              validator: (v) => v!.trim().isEmpty ? 'Wajib diisi' : null,
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: type,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Skema kompensasi'),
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
                  child: Text('Gaji bulanan', overflow: TextOverflow.ellipsis),
                ),
              ],
              onChanged: (v) => setState(() => type = v!),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: value,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: InputDecoration(
                labelText: type == 'commission'
                    ? 'Persentase komisi (%)'
                    : 'Gaji bulanan',
              ),
              validator: (v) {
                final n = double.tryParse(v!.replaceAll(',', '.'));
                if (n == null ||
                    !n.isFinite ||
                    n <= 0 ||
                    (type == 'commission' && n > 100)) {
                  return 'Nilai tidak valid';
                }
                return null;
              },
            ),
            if (type == 'commission') ...[
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: scope,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Cakupan komisi'),
                items: const [
                  DropdownMenuItem(
                    value: 'all',
                    child: Text(
                      'Barang dan jasa',
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  DropdownMenuItem(
                    value: 'service',
                    child: Text('Jasa saja', overflow: TextOverflow.ellipsis),
                  ),
                  DropdownMenuItem(
                    value: 'product',
                    child: Text('Barang saja', overflow: TextOverflow.ellipsis),
                  ),
                ],
                onChanged: (v) => setState(() => scope = v!),
              ),
              const Text(
                'Dihitung setelah diskon, tanpa pajak.',
                style: TextStyle(fontSize: 12),
              ),
            ],
            SwitchListTile(
              title: const Text('Karyawan aktif'),
              value: active,
              onChanged: (v) => setState(() => active = v),
            ),
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: const Text('Batal'),
      ),
      FilledButton(onPressed: _save, child: const Text('Simpan')),
    ],
  );
}

class _EmployeeListMessage extends StatelessWidget {
  const _EmployeeListMessage(this.message, {this.onRetry});

  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            message,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
          if (onRetry != null)
            TextButton(onPressed: onRetry, child: const Text('Coba lagi')),
        ],
      ),
    ),
  );
}

class _EmployeeTile extends StatelessWidget {
  const _EmployeeTile({required this.employee, required this.onTap});
  final Employee employee;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final statusColors =
        theme.extension<AppSemanticColors>() ??
        (isDark ? AppSemanticColors.dark : AppSemanticColors.light);
    final status = employee.isActive
        ? statusColors.success
        : statusColors.neutral;
    final words = employee.name.trim().split(RegExp(r'\s+'));
    final initials = words.first.isEmpty
        ? '?'
        : words
              .take(2)
              .map((word) => word.characters.first)
              .join()
              .toUpperCase();

    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
        side: BorderSide(color: colors.outlineVariant),
      ),
      child: ListTile(
        onTap: onTap,
        internalAddSemanticForOnTap: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
        leading: ExcludeSemantics(
          child: Container(
            alignment: Alignment.center,
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF263C63) : colors.primaryContainer,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              initials,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelLarge?.copyWith(
                color: isDark
                    ? const Color(0xFFBED1FF)
                    : colors.onPrimaryContainer,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
        title: Text(
          employee.name,
          style: theme.textTheme.titleMedium?.copyWith(
            color: colors.onSurface,
            fontWeight: FontWeight.w600,
          ),
        ),
        subtitle: Text(
          employee.isCommission
              ? 'Komisi ${employee.commissionPercent?.toStringAsFixed(1)}% · ${employee.commissionScopeLabel}'
              : 'Gaji bulanan Rp ${employee.monthlySalary?.toStringAsFixed(0)}',
          style: theme.textTheme.bodySmall?.copyWith(
            color: colors.onSurfaceVariant,
          ),
        ),
        trailing: DecoratedBox(
          decoration: BoxDecoration(
            color: status.background,
            borderRadius: BorderRadius.circular(24),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            child: Text(
              employee.isActive ? 'Aktif' : 'Nonaktif',
              style: theme.textTheme.labelSmall?.copyWith(
                color: status.foreground,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
