import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/theme/app_semantic_colors.dart';
import '../../../../core/errors/app_exception.dart';
import '../../../../core/utils/currency_formatter.dart';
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

    Navigator.of(context).pop();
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
      child: Text(
        isCommission ? '%' : CurrencyFormatter.symbol,
        style: secondaryText,
      ),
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

    final salary = employee.monthlySalary;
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
              : 'Gaji bulanan ${salary == null ? '—' : CurrencyFormatter.format(salary)}',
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
