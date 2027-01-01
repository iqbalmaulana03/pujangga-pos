import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/theme/app_semantic_colors.dart';
import '../../../../app/theme/catalog_theme.dart';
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
    final dark = theme.brightness == Brightness.dark;
    final background = dark
        ? theme.scaffoldBackgroundColor
        : const Color(0xFFFAF9F5);
    final ink = dark ? colors.onSurface : const Color(0xFF051E2C);
    final accent = dark ? colors.primary : CatalogTheme.accent;
    final employees = ref.watch(employeesProvider);
    return Scaffold(
      backgroundColor: background,
      appBar: AppBar(
        title: const Text('Karyawan'),
        titleTextStyle: TextStyle(
          color: ink,
          fontFamily: 'Geist',
          fontSize: 20,
          fontWeight: FontWeight.w700,
          height: 26 / 20,
        ),
        titleSpacing: 0,
        backgroundColor: dark ? colors.surface : background,
        foregroundColor: ink,
        elevation: 0,
        scrolledUnderElevation: 0,
      ),
      bottomNavigationBar: ColoredBox(
        color: dark ? colors.surface : background,
        child: SafeArea(
          top: false,
          minimum: const EdgeInsets.all(16),
          child: FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: accent,
              foregroundColor: dark ? colors.onPrimary : Colors.white,
              minimumSize: const Size.fromHeight(48),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              textStyle: const TextStyle(
                fontFamily: 'Geist',
                fontSize: 15,
                height: 20 / 15,
                fontWeight: FontWeight.w600,
              ),
            ),
            onPressed: () => _showForm(context),
            child: const Text('Tambah Karyawan'),
          ),
        ),
      ),
      body: employees.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => _EmployeeListMessage(
          'Gagal memuat data karyawan.',
          onRetry: () => ref.invalidate(employeesProvider),
        ),
        data: (items) => items.isEmpty
            ? const _EmployeeListMessage(
                'Belum ada karyawan',
                icon: Icons.people_outline,
                description: 'Tambahkan karyawan untuk mencatat penjualan dan kompensasi.',
              )
            : ListView.separated(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                itemCount: items.length,
                separatorBuilder: (_, _) => const SizedBox(height: 12),
                itemBuilder: (context, index) => _EmployeeListRow(
                  employee: items[index],
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => _EmployeeDesign(
                        child: _EmployeeDetailPage(id: items[index].id),
                      ),
                    ),
                  ),
                ),
              ),
      ),
    );
  }
}

class _EmployeeListRow extends StatelessWidget {
  const _EmployeeListRow({required this.employee, required this.onTap});

  final Employee employee;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final dark = colors.brightness == Brightness.dark;
    final active = employee.isActive;
    final primary = dark ? colors.primary : const Color(0xFF003FB0);
    final ink = dark ? colors.onSurface : const Color(0xFF051E2C);
    final secondary = dark ? colors.onSurfaceVariant : const Color(0xFF4B6172);
    final avatarBackground = active
        ? dark
              ? const Color(0xFF263C63)
              : const Color(0xFFDBE1FF)
        : dark
        ? colors.surfaceContainerHighest
        : const Color(0xFFEFEEEA);
    final avatarInk = active
        ? dark
              ? const Color(0xFFBED1FF)
              : const Color(0xFF003DAB)
        : secondary;
    final rate = employee.commissionPercent;
    final summary = employee.isCommission && rate != null
        ? 'Komisi ${rate.toString().replaceFirst(RegExp(r'\.0$'), '')}% · ${employee.commissionScopeLabel}'
        : _compensationSummary(employee);
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(12),
      side: BorderSide(color: dark ? colors.outline : const Color(0xFFC3C6D6)),
    );
    return Material(
      color: dark ? colors.surface : Colors.white,
      shape: shape,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            children: [
              ExcludeSemantics(
                child: CircleAvatar(
                  radius: 20,
                  backgroundColor: avatarBackground,
                  foregroundColor: avatarInk,
                  child: Text(
                    _initials(employee.name),
                    style: const TextStyle(
                      fontFamily: 'Geist',
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Tooltip(
                      message: employee.name,
                      excludeFromSemantics: true,
                      child: Text(
                        employee.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: ink,
                          fontFamily: 'Geist',
                          fontSize: 15,
                          height: 20 / 15,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    Text(
                      summary,
                      style: TextStyle(
                        color: secondary,
                        fontFamily: 'Geist',
                        fontSize: 14,
                        height: 20 / 14,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Text(
                active ? 'Aktif' : 'Nonaktif',
                style: TextStyle(
                  color: active ? primary : secondary,
                  fontFamily: 'Geist',
                  fontSize: 13,
                  height: 16 / 13,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

const _employeeBorder = Color(0xFFC3C6D6);
const _employeePaper = Color(0xFFFAF9F5);
const _employeeInk = Color(0xFF051E2C);

class _EmployeeDesign extends StatelessWidget {
  const _EmployeeDesign({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final light = theme.brightness == Brightness.light;
    final colors = light
        ? theme.colorScheme.copyWith(
            primary: CatalogTheme.accent,
            onPrimary: Colors.white,
            surface: Colors.white,
            surfaceContainerLow: const Color(0xFFF5F4F0),
            surfaceContainerHighest: const Color(0xFFEFEEEA),
            onSurface: _employeeInk,
            onSurfaceVariant: const Color(0xFF434654),
            outline: _employeeBorder,
            outlineVariant: _employeeBorder,
            error: const Color(0xFFBA1A1A),
            onError: Colors.white,
          )
        : theme.colorScheme;
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(8),
      borderSide: BorderSide(color: colors.outlineVariant),
    );
    return Theme(
      data: theme.copyWith(
        colorScheme: colors,
        scaffoldBackgroundColor: light
            ? _employeePaper
            : theme.scaffoldBackgroundColor,
        textTheme: theme.textTheme.apply(
          fontFamily: 'Geist',
          bodyColor: colors.onSurface,
          displayColor: colors.onSurface,
        ),
        appBarTheme: theme.appBarTheme.copyWith(
          backgroundColor: light ? _employeePaper : colors.surface,
          foregroundColor: colors.onSurface,
          titleSpacing: 0,
          elevation: 0,
          scrolledUnderElevation: 0,
          titleTextStyle: TextStyle(
            color: colors.onSurface,
            fontFamily: 'Geist',
            fontSize: 18,
            fontWeight: FontWeight.w700,
          ),
        ),
        cardTheme: theme.cardTheme.copyWith(
          color: colors.surface,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(
              color: light ? colors.outlineVariant : colors.outline,
            ),
          ),
        ),
        inputDecorationTheme: light
            ? theme.inputDecorationTheme.copyWith(
                filled: true,
                fillColor: colors.surface,
                hintStyle: const TextStyle(color: Color(0xFF516778)),
                border: border,
                enabledBorder: border,
                focusedBorder: border.copyWith(
                  borderSide: BorderSide(color: colors.primary, width: 1.4),
                ),
              )
            : theme.inputDecorationTheme,
      ),
      child: child,
    );
  }
}

Future<void> _showForm(BuildContext context, [Employee? employee]) =>
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            _EmployeeDesign(child: _EmployeeFormPage(employee: employee)),
      ),
    );

String _statusAction(bool active) =>
    active ? 'Aktifkan kembali' : 'Nonaktifkan karyawan';

Future<bool> _confirmStatus(
  BuildContext context, {
  required Employee employee,
}) async {
  final active = !employee.isActive;
  final confirmed = await showModalBottomSheet<bool>(
    context: Navigator.of(context).context,
    useSafeArea: true,
    isScrollControlled: true,
    showDragHandle: false,
    backgroundColor: Colors.transparent,
    builder: (_) => _EmployeeDesign(
      child: Builder(
        builder: (context) {
          final theme = Theme.of(context);
          final colors = theme.colorScheme;
          final dark = theme.brightness == Brightness.dark;
          final outline = dark ? colors.outline : colors.outlineVariant;
          final buttonShape = RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
          );
          return Material(
            color: colors.surface,
            shape: RoundedRectangleBorder(
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(8),
              ),
              side: BorderSide(color: outline),
            ),
            child: SafeArea(
              top: false,
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: Container(
                        width: 36,
                        height: 4,
                        decoration: BoxDecoration(
                          color: outline,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      active
                          ? 'Aktifkan kembali karyawan?'
                          : 'Nonaktifkan karyawan?',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 12),
                    _EmployeeTile(employee: employee, showAvatar: !active),
                    const SizedBox(height: 12),
                    Text(
                      active
                          ? '${employee.name} akan kembali tersedia untuk transaksi baru.'
                          : '${employee.name} tidak akan tersedia untuk transaksi baru. Riwayat transaksi dan kompensasi tetap tersimpan.',
                      style: theme.textTheme.bodyMedium,
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size(0, 48),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                              ),
                              foregroundColor: colors.onSurface,
                              side: BorderSide(color: outline),
                              shape: buttonShape,
                            ),
                            onPressed: () => Navigator.of(context).pop(false),
                            child: const Text('Batal'),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: FilledButton(
                            style: FilledButton.styleFrom(
                              minimumSize: const Size(0, 48),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                              ),
                              backgroundColor: active
                                  ? colors.primary
                                  : colors.error,
                              foregroundColor: active
                                  ? colors.onPrimary
                                  : colors.onError,
                              shape: buttonShape,
                            ),
                            onPressed: () => Navigator.of(context).pop(true),
                            child: Text(
                              active ? 'Aktifkan kembali' : 'Nonaktifkan',
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    ),
  );
  return confirmed ?? false;
}

void _showMessage(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}

class _EmployeeDetailPage extends ConsumerStatefulWidget {
  const _EmployeeDetailPage({required this.id});

  final int id;

  @override
  ConsumerState<_EmployeeDetailPage> createState() =>
      _EmployeeDetailPageState();
}

class _EmployeeDetailPageState extends ConsumerState<_EmployeeDetailPage> {
  bool _busy = false;
  bool _writing = false;

  Future<void> _changeStatus(Employee employee) async {
    if (_busy) return;
    setState(() => _busy = true);
    final active = !employee.isActive;
    final confirmed = await _confirmStatus(context, employee: employee);
    if (!mounted) return;
    if (!confirmed) {
      setState(() => _busy = false);
      return;
    }

    setState(() => _writing = true);
    await ref
        .read(employeeControllerProvider.notifier)
        .setActive(employee.id, active);
    if (!mounted) return;
    final failed = ref.read(employeeControllerProvider).hasError;
    setState(() {
      _busy = false;
      _writing = false;
    });
    _showMessage(
      context,
      failed
          ? 'Status karyawan gagal diubah. Coba lagi.'
          : active
          ? 'Karyawan diaktifkan kembali.'
          : 'Karyawan dinonaktifkan.',
    );
  }

  @override
  Widget build(BuildContext context) {
    final employees = ref.watch(employeesProvider);
    final theme = Theme.of(context);
    final employee = employees.value
        ?.where((employee) => employee.id == widget.id)
        .firstOrNull;
    return PopScope(
      canPop: !_writing,
      child: Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: !_writing,
          title: const Text('Rincian Karyawan'),
          actions: [
            if (employee != null && !employees.hasError)
              PopupMenuButton<void>(
                tooltip: 'Aksi karyawan',
                enabled: !_busy,
                itemBuilder: (context) => [
                  PopupMenuItem<void>(
                    onTap: () => _changeStatus(employee),
                    child: Text(
                      _statusAction(!employee.isActive),
                      style: employee.isActive
                          ? TextStyle(color: theme.colorScheme.error)
                          : null,
                    ),
                  ),
                ],
              ),
          ],
        ),
        body: employees.when(
          skipLoadingOnReload: true,
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (_, _) => _EmployeeListMessage(
            'Gagal memuat data karyawan.',
            onRetry: () => ref.invalidate(employeesProvider),
          ),
          data: (_) => employee == null
              ? const _EmployeeListMessage('Karyawan tidak ditemukan.')
              : ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    Card(
                      margin: EdgeInsets.zero,
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          children: [
                            Row(
                              children: [
                                _EmployeeAvatar(name: employee.name),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Text(
                                    employee.name,
                                    style: theme.textTheme.titleMedium,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                _EmployeeStatusBadge(active: employee.isActive),
                              ],
                            ),
                            const Divider(height: 24),
                            _CompensationRow(
                              label: 'Skema kompensasi',
                              value: employee.isCommission
                                  ? 'Komisi transaksi'
                                  : 'Gaji bulanan',
                            ),
                            _CompensationRow(
                              label: employee.isCommission
                                  ? 'Persentase komisi'
                                  : 'Gaji bulanan',
                              value: _compensationAmount(employee),
                            ),
                            if (employee.isCommission)
                              _CompensationRow(
                                label: 'Cakupan komisi',
                                value: employee.commissionScopeLabel,
                              ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
        ),
        bottomNavigationBar: employee == null || employees.hasError
            ? null
            : _EmployeeFooter(
                label: _writing ? 'Menyimpan…' : 'Edit Karyawan',
                onPressed: _busy ? null : () => _showForm(context, employee),
              ),
      ),
    );
  }
}

class _CompensationRow extends StatelessWidget {
  const _CompensationRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _EmployeeFormPage extends ConsumerStatefulWidget {
  const _EmployeeFormPage({required this.employee});

  final Employee? employee;

  @override
  ConsumerState<_EmployeeFormPage> createState() => _EmployeeFormPageState();
}

class _EmployeeFormPageState extends ConsumerState<_EmployeeFormPage> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _commission;
  late final TextEditingController _salary;
  late String _type;
  late String _scope;
  late bool _active;
  bool _saving = false;
  bool _confirming = false;

  bool get _busy => _saving || _confirming;
  bool get _isCommission => _type == 'commission';
  TextEditingController get _value => _isCommission ? _commission : _salary;

  @override
  void initState() {
    super.initState();
    final employee = widget.employee;
    _name = TextEditingController(text: employee?.name);
    _commission = TextEditingController(
      text: employee?.commissionPercent?.toString(),
    );
    final salary = employee?.monthlySalary;
    _salary = TextEditingController(
      text: salary == null ? null : CurrencyFormatter.formatNoSymbol(salary),
    );
    _type = employee?.compensationType ?? 'commission';
    _scope = employee?.commissionScope ?? 'all';
    _active = employee?.isActive ?? true;
  }

  double? _parseAmount(String text) {
    if (_isCommission) return double.tryParse(text.replaceAll(',', '.'));
    final saved = widget.employee?.monthlySalary;
    if (saved != null &&
        text.trim() == CurrencyFormatter.formatNoSymbol(saved)) {
      return saved;
    }
    return CurrencyFormatter.tryParseInput(text);
  }

  @override
  void dispose() {
    _name.dispose();
    _commission.dispose();
    _salary.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_busy || !_formKey.currentState!.validate()) return;
    final employee = widget.employee;
    final amount = _parseAmount(_value.text)!;
    final effectiveFrom = employee?.effectiveFrom ?? DateTime.now();
    FocusScope.of(context).unfocus();
    if (_active != (employee?.isActive ?? true)) {
      setState(() => _confirming = true);
      final confirmed = await _confirmStatus(
        context,
        employee: Employee(
          id: employee?.id ?? 0,
          name: _name.text.trim(),
          isActive: !_active,
          compensationType: _type,
          commissionScope: _scope,
          commissionPercent: _isCommission ? amount : null,
          monthlySalary: _isCommission ? null : amount,
          effectiveFrom: effectiveFrom,
        ),
      );
      if (!mounted) return;
      setState(() => _confirming = false);
      if (!confirmed) return;
    }

    setState(() => _saving = true);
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
          effectiveFrom: effectiveFrom,
          notes: employee?.notes,
        );
    if (!mounted) return;

    final saveState = ref.read(employeeControllerProvider);
    if (saveState.hasError) {
      setState(() => _saving = false);
      final error = saveState.error;
      _showMessage(
        context,
        error is AppException
            ? error.message
            : 'Karyawan gagal disimpan. Periksa data lalu coba lagi.',
      );
      return;
    }
    _showMessage(
      context,
      employee == null
          ? 'Karyawan ditambahkan.'
          : 'Perubahan karyawan disimpan.',
    );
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
    final isCommission = _isCommission;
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
    return PopScope(
      canPop: !_saving,
      child: Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: !_saving,
          title: Text(
            widget.employee == null ? 'Tambah Karyawan' : 'Edit Karyawan',
          ),
        ),
        body: Form(
          key: _formKey,
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Card(
              margin: EdgeInsets.zero,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _field(
                      'Nama karyawan',
                      TextFormField(
                        controller: _name,
                        enabled: !_busy,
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
                      _CompensationSchemeSelector(
                        selected: _type,
                        onChanged: _busy
                            ? null
                            : (value) => setState(() => _type = value),
                      ),
                    ),
                    const SizedBox(height: 16),
                    _field(
                      isCommission ? 'Persentase komisi (%)' : 'Gaji bulanan',
                      TextFormField(
                        key: ValueKey(_type),
                        controller: _value,
                        enabled: !_busy,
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
                          final amount = _parseAmount(value!);
                          if (amount == null ||
                              !amount.isFinite ||
                              (isCommission
                                  ? amount < 0 || amount > 100
                                  : amount <= 0)) {
                            return isCommission
                                ? 'Masukkan komisi 0 sampai 100%.'
                                : 'Masukkan gaji lebih besar dari nol.';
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
                              child: Text(
                                'Jasa saja',
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                          onChanged: _busy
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
                    const Divider(),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        'Karyawan aktif',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: colors.onSurface,
                        ),
                      ),
                      value: _active,
                      onChanged: _busy
                          ? null
                          : (value) => setState(() => _active = value),
                      activeThumbColor: colors.onPrimary,
                      activeTrackColor: colors.primary,
                      inactiveThumbColor: colors.onSurfaceVariant,
                      inactiveTrackColor: colors.outlineVariant,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        bottomNavigationBar: _EmployeeFooter(
          label: _saving
              ? 'Menyimpan…'
              : widget.employee == null
              ? 'Simpan Karyawan'
              : 'Simpan Perubahan',
          onPressed: _busy ? null : _save,
        ),
      ),
    );
  }
}

class _CompensationSchemeSelector extends StatelessWidget {
  const _CompensationSchemeSelector({
    required this.selected,
    required this.onChanged,
  });

  final String selected;
  final ValueChanged<String>? onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final dark = colors.brightness == Brightness.dark;
    final radius = BorderRadius.circular(8);
    final selectedColor = dark ? context.catalogSelection : colors.primary;
    final selectedText = dark ? context.catalogSelectedText : colors.onPrimary;
    return DecoratedBox(
      key: const ValueKey('employee-compensation-scheme'),
      decoration: BoxDecoration(
        color: dark
            ? colors.surfaceContainerHighest
            : colors.surfaceContainerLow,
        borderRadius: radius,
        border: Border.all(
          color: dark ? colors.outline : colors.outlineVariant,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: Row(
          children: [
            for (final (value, label) in [
              ('monthly_salary', 'Gaji bulanan'),
              ('commission', 'Komisi transaksi'),
            ])
              Expanded(
                child: Semantics(
                  selected: value == selected,
                  inMutuallyExclusiveGroup: true,
                  child: TextButton(
                    style: TextButton.styleFrom(
                      backgroundColor: value == selected
                          ? selectedColor
                          : Colors.transparent,
                      foregroundColor: value == selected
                          ? selectedText
                          : colors.onSurfaceVariant,
                      minimumSize: const Size(0, 40),
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(6),
                      ),
                    ),
                    onPressed: onChanged == null
                        ? null
                        : () => onChanged!(value),
                    child: Text(label, textAlign: TextAlign.center),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _EmployeeFooter extends StatelessWidget {
  const _EmployeeFooter({required this.label, required this.onPressed});

  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border(
          top: BorderSide(
            color: colors.brightness == Brightness.dark
                ? colors.outline
                : colors.outlineVariant,
          ),
        ),
      ),
      child: SafeArea(
        top: false,
        minimum: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        child: Padding(
          // Scaffold anchors bottomNavigationBar to the screen edge.
          // Lift the save button above the keyboard inside that slot.
          padding: EdgeInsets.only(
            bottom: MediaQuery.viewInsetsOf(context).bottom,
          ),
          child: SizedBox(
            width: double.infinity,
            child: FilledButton(
              style: FilledButton.styleFrom(
                minimumSize: const Size(0, 48),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onPressed: onPressed,
              child: Text(label),
            ),
          ),
        ),
      ),
    );
  }
}

class _EmployeeListMessage extends StatelessWidget {
  const _EmployeeListMessage(
    this.message, {
    this.onRetry,
    this.icon,
    this.description,
  });

  final String message;
  final VoidCallback? onRetry;
  final IconData? icon;
  final String? description;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final dark = colors.brightness == Brightness.dark;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Container(
                width: 60,
                height: 60,
                decoration: BoxDecoration(
                  color: dark ? colors.surface : colors.surfaceContainerLow,
                  border: Border.all(
                    color: dark ? colors.outline : colors.outlineVariant,
                  ),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  icon,
                  size: 28,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 20),
            ],
            Text(
              message,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                color: Theme.of(context).colorScheme.onSurface,
                fontFamily: 'Geist',
                fontSize: 18,
                fontWeight: FontWeight.w600,
              ),
            ),
            if (description != null) ...[
              const SizedBox(height: 4),
              Text(
                description!,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                  fontFamily: 'Geist',
                  fontSize: 14,
                  height: 20 / 14,
                ),
              ),
            ],
            if (onRetry != null)
              TextButton(onPressed: onRetry, child: const Text('Coba lagi')),
          ],
        ),
      ),
    );
  }
}

class _EmployeeTile extends StatelessWidget {
  const _EmployeeTile({required this.employee, required this.showAvatar});
  final Employee employee;
  final bool showAvatar;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
        side: BorderSide(
          color: colors.brightness == Brightness.dark
              ? colors.outline
              : colors.outlineVariant,
        ),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        leading: showAvatar ? _EmployeeAvatar(name: employee.name) : null,
        title: Text(
          employee.name,
          style: theme.textTheme.titleMedium?.copyWith(
            color: colors.onSurface,
            fontWeight: FontWeight.w600,
          ),
        ),
        subtitle: Text(
          employee.isCommission
              ? _compensationSummary(employee)
              : 'Gaji bulanan',
          style: theme.textTheme.bodySmall?.copyWith(
            color: colors.onSurfaceVariant,
          ),
        ),
        trailing: _EmployeeStatusBadge(active: employee.isActive),
      ),
    );
  }
}

String _compensationSummary(Employee employee) => employee.isCommission
    ? 'Komisi ${_compensationAmount(employee)} · ${employee.commissionScopeLabel}'
    : 'Gaji bulanan ${_compensationAmount(employee)}';

String _compensationAmount(Employee employee) {
  final rate = employee.commissionPercent;
  final salary = employee.monthlySalary;
  if (employee.isCommission) return rate == null ? '—' : '$rate%';
  return salary == null ? '—' : CurrencyFormatter.format(salary);
}

String _initials(String name) {
  final words = name.trim().split(RegExp(r'\s+'));
  return words.first.isEmpty
      ? '?'
      : words.take(2).map((word) => word.characters.first).join().toUpperCase();
}

class _EmployeeAvatar extends StatelessWidget {
  const _EmployeeAvatar({required this.name});

  final String name;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    return ExcludeSemantics(
      child: CircleAvatar(
        radius: 22,
        backgroundColor: isDark
            ? const Color(0xFF263C63)
            : const Color(0xFFDBE1FF),
        child: Text(
          _initials(name),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.labelLarge?.copyWith(
            color: isDark ? const Color(0xFFBED1FF) : const Color(0xFF003DAB),
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}

class _EmployeeStatusBadge extends StatelessWidget {
  const _EmployeeStatusBadge({required this.active});

  final bool active;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final statusColors =
        theme.extension<AppSemanticColors>() ??
        (theme.brightness == Brightness.dark
            ? AppSemanticColors.dark
            : AppSemanticColors.light);
    final dark = theme.brightness == Brightness.dark;
    final colors = theme.colorScheme;
    final background = active
        ? (dark ? const Color(0xFF263C63) : const Color(0xFFDBE1FF))
        : statusColors.neutral.background;
    final foreground = active
        ? (dark ? const Color(0xFFBED1FF) : colors.primary)
        : statusColors.neutral.foreground;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(4),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        child: Text(
          active ? 'Aktif' : 'Nonaktif',
          style: theme.textTheme.labelSmall?.copyWith(color: foreground),
        ),
      ),
    );
  }
}
