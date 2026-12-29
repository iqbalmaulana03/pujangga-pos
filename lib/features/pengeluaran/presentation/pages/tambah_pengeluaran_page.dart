import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../../core/errors/app_exception.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../karyawan/presentation/controllers/employee_controller.dart';
import '../../data/repositories/expense_repository.dart'
    show employeeSalaryForMonthProvider;
import '../controllers/tambah_pengeluaran_controller.dart';

class TambahPengeluaranPage extends ConsumerStatefulWidget {
  const TambahPengeluaranPage({super.key});

  @override
  ConsumerState<TambahPengeluaranPage> createState() =>
      _TambahPengeluaranPageState();
}

class _TambahPengeluaranPageState extends ConsumerState<TambahPengeluaranPage> {
  static const _salaryCategory = 'Gaji Karyawan';

  final _formKey = GlobalKey<FormState>();
  final _nominalController = TextEditingController();
  final _catatanController = TextEditingController();

  DateTime _selectedDate = DateTime.now();
  String _selectedKategori = 'Operasional';
  int? _employeeId;

  static const _kategoriOptions = [
    'Operasional',
    'Bahan Baku',
    _salaryCategory,
    'Lain-lain',
  ];

  @override
  void dispose() {
    _nominalController.dispose();
    _catatanController.dispose();
    super.dispose();
  }

  Future<void> _onSave({
    required DateTime date,
    double? salary,
    int? employeeId,
  }) async {
    if (ref.read(tambahPengeluaranControllerProvider).isLoading ||
        !_formKey.currentState!.validate()) {
      return;
    }

    final isSalary = _selectedKategori == _salaryCategory;
    final nominal = isSalary ? salary : _parseNominal(_nominalController.text);
    if (nominal == null ||
        (isSalary &&
            (employeeId == null ||
                employeeId != _employeeId ||
                date != _selectedDate))) {
      return;
    }
    final catatan = _catatanController.text.trim();
    FocusScope.of(context).unfocus();

    await ref
        .read(tambahPengeluaranControllerProvider.notifier)
        .simpanPengeluaran(
          nominal: nominal,
          kategori: _selectedKategori,
          tanggal: date,
          catatan: catatan.isEmpty ? null : catatan,
          employeeId: isSalary ? employeeId : null,
        );

    if (!mounted) return;
    final state = ref.read(tambahPengeluaranControllerProvider);
    final messenger = ScaffoldMessenger.of(context)..hideCurrentSnackBar();
    if (state.hasError) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(switch (state.error) {
            AppException(:final message) => message,
            StateError(:final message) => message.toString(),
            _ => 'Pengeluaran gagal disimpan. Silakan coba lagi.',
          }),
        ),
      );
      return;
    }
    messenger.showSnackBar(
      const SnackBar(content: Text('Pengeluaran berhasil disimpan')),
    );
    context.pop();
  }

  double? _parseNominal(String? value) {
    final normalized = value?.trim().replaceAll(',', '.') ?? '';
    final nominal = double.tryParse(normalized);
    return nominal != null && nominal.isFinite && nominal > 0 ? nominal : null;
  }

  Future<void> _selectDate() async {
    FocusScope.of(context).unfocus();
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2000),
      lastDate: DateTime.now(),
    );
    if (mounted && picked != null) {
      setState(() {
        _selectedDate = picked;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final surface = colors.surface;
    final cardColor = dark ? surface : colors.surfaceContainerLowest;
    final inputColor = dark
        ? colors.surfaceContainerHighest
        : colors.surfaceContainerLow;
    final isLoading = ref.watch(tambahPengeluaranControllerProvider).isLoading;
    final isSalary = _selectedKategori == _salaryCategory;
    final date = _selectedDate;
    final employees = isSalary ? ref.watch(activeEmployeesProvider) : null;
    final salaried =
        employees?.asData?.value
            .where((employee) => employee.compensationType == 'monthly_salary')
            .toList() ??
        [];
    final employeeId =
        employees?.isLoading == false &&
            salaried.any((employee) => employee.id == _employeeId)
        ? _employeeId
        : null;
    final salaryProvider = employeeId == null
        ? null
        : employeeSalaryForMonthProvider((employeeId, date));
    final salaryState = salaryProvider == null
        ? null
        : ref.watch(salaryProvider);
    final loadedSalary = (salaryState?.isLoading ?? false)
        ? null
        : salaryState?.asData?.value;
    final salary =
        loadedSalary != null && loadedSalary.isFinite && loadedSalary > 0
        ? loadedSalary
        : null;
    final formattedSalary = salary == null
        ? null
        : CurrencyFormatter.formatNoSymbol(salary);
    final heading = theme.textTheme.titleLarge!.copyWith(
      fontFamily: 'Geist',
      fontSize: 20,
      fontWeight: FontWeight.w600,
    );
    final fieldText = theme.textTheme.bodyLarge!.copyWith(
      fontFamily: 'Geist',
      color: colors.onSurface,
    );
    final label = theme.textTheme.labelMedium!.copyWith(
      fontFamily: 'Geist',
      fontWeight: FontWeight.w600,
      color: colors.onSurfaceVariant,
    );
    final amountText = fieldText.copyWith(
      fontSize: 32,
      fontWeight: FontWeight.w700,
    );
    final currencyPrefix = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Text(
        CurrencyFormatter.symbol,
        style: fieldText.copyWith(color: colors.onSurfaceVariant),
      ),
    );
    final amountDecoration = InputDecoration(
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      prefixIcon: currencyPrefix,
      prefixIconConstraints: const BoxConstraints(),
    );
    const fieldPadding = EdgeInsets.symmetric(horizontal: 12, vertical: 12);
    final border = UnderlineInputBorder(
      borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
      borderSide: BorderSide(color: colors.outlineVariant),
    );
    final fieldTheme = theme.inputDecorationTheme.copyWith(
      filled: true,
      fillColor: inputColor,
      contentPadding: fieldPadding,
      hintStyle: fieldText.copyWith(color: colors.onSurfaceVariant),
      prefixIconColor: colors.outline,
      border: border,
      enabledBorder: border,
      disabledBorder: border,
      focusedBorder: border.copyWith(
        borderSide: BorderSide(color: colors.primary, width: 2),
      ),
      errorBorder: border.copyWith(borderSide: BorderSide(color: colors.error)),
      focusedErrorBorder: border.copyWith(
        borderSide: BorderSide(color: colors.error, width: 2),
      ),
      errorStyle: label.copyWith(color: colors.error),
      errorMaxLines: 2,
    );

    Widget labeled(String title, Widget field) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(title, style: label),
        const SizedBox(height: 4),
        field,
      ],
    );

    Widget loadError(String message, VoidCallback retry) => Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 8,
      children: [
        Text(message, style: label.copyWith(color: colors.error)),
        TextButton(onPressed: retry, child: const Text('Coba lagi')),
      ],
    );

    return Scaffold(
      backgroundColor: dark ? theme.scaffoldBackgroundColor : surface,
      appBar: AppBar(
        title: const Text('Tambah Pengeluaran'),
        toolbarHeight: 48,
        titleSpacing: 0,
        titleTextStyle: heading.copyWith(color: colors.primary),
        foregroundColor: colors.primary,
        backgroundColor: surface,
        shape: Border(bottom: BorderSide(color: colors.outlineVariant)),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Material(
          type: isSalary ? MaterialType.transparency : MaterialType.canvas,
          color: isSalary ? null : cardColor,
          shape: isSalary
              ? null
              : RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                  side: BorderSide(color: colors.outlineVariant),
                ),
          child: Theme(
            data: theme.copyWith(inputDecorationTheme: fieldTheme),
            child: Padding(
              padding: isSalary ? EdgeInsets.zero : const EdgeInsets.all(16),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 24,
                  children: [
                    labeled(
                      'Tanggal',
                      Semantics(
                        button: true,
                        child: InkWell(
                          onTap: isLoading ? null : _selectDate,
                          child: InputDecorator(
                            baseStyle: fieldText,
                            decoration: InputDecoration(
                              prefixIcon: isSalary
                                  ? null
                                  : const Icon(Icons.calendar_today_outlined),
                              suffixIcon: isSalary
                                  ? const Icon(Icons.calendar_today_outlined)
                                  : null,
                            ),
                            child: Text(
                              DateFormat('dd MMM yyyy').format(date),
                              style: fieldText,
                            ),
                          ),
                        ),
                      ),
                    ),
                    labeled(
                      'Kategori',
                      DropdownButtonFormField<String>(
                        initialValue: _selectedKategori,
                        isExpanded: true,
                        dropdownColor: surface,
                        icon: const Icon(Icons.expand_more),
                        iconEnabledColor: colors.outline,
                        style: fieldText,
                        decoration: const InputDecoration(
                          prefixIcon: Icon(Icons.category_outlined),
                        ),
                        items: [
                          for (final category in _kategoriOptions)
                            DropdownMenuItem(
                              value: category,
                              child: Text(category),
                            ),
                        ],
                        onChanged: isLoading
                            ? null
                            : (category) {
                                if (category == null) return;
                                setState(() {
                                  _selectedKategori = category;
                                  _employeeId = null;
                                  _nominalController.clear();
                                });
                              },
                      ),
                    ),
                    if (employees != null)
                      labeled(
                        'Karyawan',
                        employees.hasError
                            ? loadError(
                                'Karyawan gagal dimuat.',
                                () => ref.invalidate(activeEmployeesProvider),
                              )
                            : employees.isLoading
                            ? const LinearProgressIndicator(
                                semanticsLabel: 'Memuat karyawan',
                              )
                            : salaried.isEmpty
                            ? InputDecorator(
                                decoration: const InputDecoration(
                                  enabled: false,
                                  prefixIcon: Icon(Icons.person_outline),
                                ),
                                child: Text(
                                  'Belum ada karyawan bergaji bulanan',
                                  style: fieldTheme.hintStyle,
                                ),
                              )
                            : DropdownButtonFormField<int>(
                                key: ValueKey(employeeId),
                                initialValue: employeeId,
                                isExpanded: true,
                                dropdownColor: surface,
                                icon: const Icon(Icons.expand_more),
                                iconEnabledColor: colors.outline,
                                iconDisabledColor: colors.outline,
                                style: fieldText,
                                decoration: const InputDecoration(
                                  prefixIcon: Icon(Icons.person_outline),
                                ),
                                onChanged: isLoading
                                    ? null
                                    : (id) => setState(() => _employeeId = id),
                                hint: const Text('Pilih karyawan'),
                                items: [
                                  for (final employee in salaried)
                                    DropdownMenuItem(
                                      value: employee.id,
                                      child: Text(
                                        employee.name,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                ],
                              ),
                      ),
                    if (isSalary)
                      labeled(
                        'Nominal',
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Semantics(
                              label: 'Nominal',
                              value: formattedSalary == null
                                  ? 'Belum tersedia'
                                  : '${CurrencyFormatter.symbol} $formattedSalary',
                              textField: true,
                              readOnly: true,
                              excludeSemantics: true,
                              child: InputDecorator(
                                decoration: amountDecoration,
                                child: Text(
                                  formattedSalary ?? '—',
                                  textAlign: TextAlign.end,
                                  style: salary == null
                                      ? amountText.copyWith(
                                          color: colors.onSurfaceVariant,
                                        )
                                      : amountText,
                                ),
                              ),
                            ),
                            if (salaryState?.hasError ?? false)
                              loadError(
                                'Gaji untuk periode ini gagal dimuat.',
                                () => ref.invalidate(salaryProvider!),
                              )
                            else if (salaryState?.isLoading ?? false)
                              const LinearProgressIndicator(
                                semanticsLabel: 'Memuat gaji',
                              )
                            else if (salaryState != null && salary == null)
                              Padding(
                                padding: const EdgeInsets.only(top: 4),
                                child: Text(
                                  'Gaji untuk periode ini belum tersedia.',
                                  style: label,
                                ),
                              ),
                          ],
                        ),
                      )
                    else
                      labeled(
                        'Nominal',
                        TextFormField(
                          controller: _nominalController,
                          readOnly: isLoading,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          textInputAction: TextInputAction.next,
                          textAlign: TextAlign.end,
                          style: amountText,
                          scrollPadding: const EdgeInsets.all(32),
                          decoration: amountDecoration.copyWith(
                            hintText: '0',
                            hintStyle: amountText.copyWith(
                              color: colors.onSurfaceVariant,
                            ),
                          ),
                          validator: (value) {
                            if (value == null || value.trim().isEmpty) {
                              return 'Nominal tidak boleh kosong';
                            }
                            return _parseNominal(value) == null
                                ? 'Nominal tidak valid'
                                : null;
                          },
                          autovalidateMode: AutovalidateMode.onUserInteraction,
                        ),
                      ),
                    labeled(
                      'Catatan',
                      TextFormField(
                        controller: _catatanController,
                        readOnly: isLoading,
                        maxLines: 3,
                        style: fieldText,
                        decoration: InputDecoration(
                          hintText: 'Tambah catatan (opsional)',
                          prefixIcon: const Padding(
                            padding: EdgeInsets.only(bottom: 48),
                            child: Icon(Icons.notes),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
      bottomNavigationBar: Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: surface,
            border: Border(top: BorderSide(color: colors.outlineVariant)),
          ),
          child: SafeArea(
            top: false,
            minimum: const EdgeInsets.all(16),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: isLoading || (isSalary && salary == null)
                    ? null
                    : () => _onSave(
                        date: date,
                        salary: salary,
                        employeeId: employeeId,
                      ),
                style: FilledButton.styleFrom(
                  minimumSize: const Size(0, 48),
                  textStyle: heading,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                child: isLoading
                    ? SizedBox.square(
                        dimension: 24,
                        child: CircularProgressIndicator(
                          color: colors.primary,
                          strokeWidth: 2,
                          semanticsLabel: 'Menyimpan pengeluaran',
                        ),
                      )
                    : const Text('Simpan Pengeluaran'),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
