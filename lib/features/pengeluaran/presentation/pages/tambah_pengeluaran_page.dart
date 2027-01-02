import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../core/errors/app_exception.dart';
import '../../../../core/services/dataset_generation.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../karyawan/presentation/controllers/employee_controller.dart';
import '../../data/repositories/expense_repository.dart';
import '../controllers/tambah_pengeluaran_controller.dart';
import '../widgets/expense_action_bar.dart';
import '../widgets/expense_theme.dart';
import '../widgets/expense_date_picker.dart';

class TambahPengeluaranPage extends ConsumerStatefulWidget {
  const TambahPengeluaranPage({this.expense, super.key});

  final Map<String, Object?>? expense;

  @override
  ConsumerState<TambahPengeluaranPage> createState() =>
      _TambahPengeluaranPageState();
}

class _TambahPengeluaranPageState extends ConsumerState<TambahPengeluaranPage> {
  final _formKey = GlobalKey<FormState>();
  final _nominalController = TextEditingController();
  final _catatanController = TextEditingController();
  final _nominalFocus = FocusNode();

  DateTime _selectedDate = DateTime.now();
  String _selectedKategori = 'Operasional';
  int? _employeeId;

  late final int _datasetGeneration;
  int? get _expenseId => widget.expense?['id'] as int?;
  bool get _isEditing => _expenseId != null;
  bool get _isSalary =>
      !_isEditing && _selectedKategori == salaryExpenseCategory;

  @override
  void initState() {
    super.initState();
    _datasetGeneration = ref.read(datasetGenerationProvider);
    _nominalFocus.addListener(_formatNominal);
    final expense = widget.expense;
    if (expense == null) return;
    _selectedDate = DateTime.parse(expense['expense_date'] as String);
    _selectedKategori = expense['category'] as String;
    final amount = expense['amount'] as num;
    final formatted = CurrencyFormatter.formatForInput(amount);
    _nominalController.text = double.tryParse(formatted) == amount
        ? CurrencyFormatter.formatNoSymbol(amount)
        : amount.toString();
    _catatanController.text = expense['notes'] as String? ?? '';
  }

  @override
  void dispose() {
    _nominalFocus.dispose();
    _nominalController.dispose();
    _catatanController.dispose();
    super.dispose();
  }

  void _formatNominal() {
    final amount = CurrencyFormatter.parsePositiveInput(
      _nominalController.text,
    );
    if (amount == null) return;
    final text = _nominalFocus.hasFocus
        ? CurrencyFormatter.formatForInput(amount)
        : CurrencyFormatter.formatNoSymbol(amount);
    if (text != _nominalController.text) {
      _nominalController.value = TextEditingValue(
        text: text,
        selection: TextSelection.collapsed(offset: text.length),
      );
    }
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

    if (_isEditing &&
        ref.read(datasetGenerationProvider) != _datasetGeneration) {
      return;
    }
    final isSalary = _isSalary;
    final nominal = isSalary
        ? salary
        : CurrencyFormatter.parsePositiveInput(_nominalController.text);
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
          expenseId: _expenseId,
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
      SnackBar(
        content: Text(
          _isEditing
              ? 'Perubahan pengeluaran berhasil disimpan'
              : 'Pengeluaran berhasil disimpan',
        ),
      ),
    );
    Navigator.of(context).pop();
  }

  Future<void> _selectDate() async {
    FocusScope.of(context).unfocus();
    final picked = await showExpenseDatePicker(
      context: context,
      initialDate: _selectedDate,
    );
    if (mounted && picked != null) {
      setState(() {
        _selectedDate = picked;
      });
    }
  }

  @override
  Widget build(BuildContext context) => ExpenseTheme(builder: _buildPage);

  Widget _buildPage(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final surface = colors.surface;
    final cardColor = dark ? surface : colors.surfaceContainerLowest;
    final inputColor = dark ? colors.surfaceContainerHighest : colors.surface;
    final isLoading = ref.watch(tambahPengeluaranControllerProvider).isLoading;
    final isSalary = _isSalary;
    final datasetChanged =
        _isEditing &&
        ref.watch(datasetGenerationProvider) != _datasetGeneration;
    final categories = {
      if (_isEditing) widget.expense!['category'] as String,
      ...manualExpenseCategories.take(2),
      if (!_isEditing) salaryExpenseCategory,
      manualExpenseCategories.last,
    };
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
      fontSize: 18,
      fontWeight: FontWeight.w700,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    final currencyPrefix = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Text(
        CurrencyFormatter.symbol,
        style: fieldText.copyWith(color: colors.onSurfaceVariant),
      ),
    );
    final amountDecoration = InputDecoration(
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      prefixIcon: currencyPrefix,
      prefixIconConstraints: const BoxConstraints(),
    );
    const fieldPadding = EdgeInsets.symmetric(horizontal: 12, vertical: 12);
    final border = OutlineInputBorder(
      borderRadius: const BorderRadius.all(Radius.circular(12)),
      borderSide: BorderSide(color: colors.outline),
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
        Semantics(label: title, child: field),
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

    final scaffold = Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        title: Text(_isEditing ? 'Edit Pengeluaran' : 'Tambah Pengeluaran'),
        titleTextStyle: heading.copyWith(
          color: colors.onSurface,
          fontWeight: FontWeight.w700,
        ),
        foregroundColor: colors.onSurface,
        backgroundColor: dark ? surface : theme.scaffoldBackgroundColor,
      ),
      body: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(16, dark ? 16 : 12, 16, 16),
        child: Material(
          color: cardColor,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(
              color: dark && isSalary ? colors.outlineVariant : colors.outline,
            ),
          ),
          child: Theme(
            data: theme.copyWith(inputDecorationTheme: fieldTheme),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: dark ? 18 : 20,
                  children: [
                    labeled(
                      'Tanggal',
                      Semantics(
                        button: true,
                        child: InkWell(
                          onTap: isLoading ? null : _selectDate,
                          child: InputDecorator(
                            baseStyle: fieldText,
                            decoration: const InputDecoration(
                              suffixIcon: Icon(Icons.calendar_today_outlined),
                            ),
                            child: Text(
                              DateFormat('dd MMM yyyy', 'id_ID').format(date),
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
                        decoration: const InputDecoration(),
                        items: [
                          for (final category in categories)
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
                                decoration: const InputDecoration(),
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
                        'Nominal gaji',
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
                                decoration: amountDecoration.copyWith(
                                  suffixIcon: const Icon(Icons.lock_outline),
                                  fillColor: dark
                                      ? colors.surfaceContainerHigh
                                      : colors.surfaceContainerLow,
                                  enabledBorder: dark
                                      ? border.copyWith(
                                          borderSide: BorderSide(
                                            color: colors.outlineVariant,
                                          ),
                                        )
                                      : null,
                                ),
                                child: Text(
                                  formattedSalary ?? '—',
                                  style: salary == null
                                      ? amountText.copyWith(
                                          color: colors.onSurfaceVariant,
                                        )
                                      : amountText.copyWith(
                                          color: dark
                                              ? ExpenseTheme.darkReadOnlyText
                                              : null,
                                        ),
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
                              )
                            else if (salary != null)
                              Padding(
                                padding: const EdgeInsets.only(top: 6),
                                child: Text(
                                  'Mengikuti gaji karyawan untuk ${DateFormat('MMMM yyyy', 'id_ID').format(date)}.',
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
                          focusNode: _nominalFocus,
                          readOnly: isLoading,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          textInputAction: TextInputAction.next,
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
                            final decimal = double.tryParse(
                              value.trim().replaceAll(',', '.'),
                            );
                            if (decimal != null &&
                                decimal.isFinite &&
                                decimal <= 0) {
                              return 'Nominal harus lebih besar dari nol';
                            }
                            return CurrencyFormatter.parsePositiveInput(
                                      value,
                                    ) ==
                                    null
                                ? 'Nominal tidak valid'
                                : null;
                          },
                          autovalidateMode: AutovalidateMode.onUserInteraction,
                        ),
                      ),
                    labeled(
                      'Catatan (opsional)',
                      TextFormField(
                        controller: _catatanController,
                        readOnly: isLoading,
                        minLines: 3,
                        maxLines: 3,
                        style: fieldText,
                        decoration: const InputDecoration(
                          hintText: 'Tambahkan catatan pengeluaran…',
                        ),
                      ),
                    ),
                    if (datasetChanged)
                      Text(
                        'Data usaha telah berubah. Buka kembali rincian pengeluaran.',
                        style: label.copyWith(color: colors.error),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
      bottomNavigationBar: ExpenseActionBar(
        showDivider: _isEditing,
        surfaceInLight: _isEditing,
        onPressed: isLoading || datasetChanged || (isSalary && salary == null)
            ? null
            : () => _onSave(date: date, salary: salary, employeeId: employeeId),
        busy: isLoading,
        label: _isEditing ? 'Simpan Perubahan' : 'Simpan Pengeluaran',
      ),
    );
    return PopScope(canPop: !isLoading, child: scaffold);
  }
}
