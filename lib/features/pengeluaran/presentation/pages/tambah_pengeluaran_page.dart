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
  final _formKey = GlobalKey<FormState>();
  final _nominalController = TextEditingController();
  final _catatanController = TextEditingController();

  DateTime _selectedDate = DateTime.now();
  String _selectedKategori = 'Operasional';
  int? _employeeId;

  static const _kategoriOptions = [
    'Operasional',
    'Bahan Baku',
    'Gaji Karyawan',
    'Lain-lain',
  ];

  @override
  void dispose() {
    _nominalController.dispose();
    _catatanController.dispose();
    super.dispose();
  }

  Future<void> _onSave() async {
    if (ref.read(tambahPengeluaranControllerProvider).isLoading ||
        !_formKey.currentState!.validate()) {
      return;
    }

    final nominal = _parseNominal(_nominalController.text)!;
    final catatan = _catatanController.text.trim();
    FocusScope.of(context).unfocus();

    await ref
        .read(tambahPengeluaranControllerProvider.notifier)
        .simpanPengeluaran(
          nominal: nominal,
          kategori: _selectedKategori,
          tanggal: _selectedDate,
          catatan: catatan.isEmpty ? null : catatan,
          employeeId: _employeeId,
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

  Future<void> _loadMonthlySalary() async {
    final id = _employeeId;
    final date = _selectedDate;
    _nominalController.clear();
    if (id == null || _selectedKategori != 'Gaji Karyawan') return;
    bool isCurrentSelection() =>
        mounted &&
        _employeeId == id &&
        _selectedDate == date &&
        _selectedKategori == 'Gaji Karyawan';
    try {
      final salary = await ref.read(
        employeeSalaryForMonthProvider((id, date)).future,
      );
      if (!mounted || !isCurrentSelection()) return;
      _nominalController.text = salary?.toStringAsFixed(0) ?? '';
    } catch (_) {
      if (!mounted || !isCurrentSelection()) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Gaji untuk periode ini gagal dimuat.')),
      );
    }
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
      if (_selectedKategori == 'Gaji Karyawan') await _loadMonthlySalary();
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
    final isSalary = _selectedKategori == 'Gaji Karyawan';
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
          color: cardColor,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(color: colors.outlineVariant),
          ),
          child: Theme(
            data: theme.copyWith(inputDecorationTheme: fieldTheme),
            child: Padding(
              padding: const EdgeInsets.all(16),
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
                            decoration: const InputDecoration(
                              prefixIcon: Icon(Icons.calendar_today_outlined),
                            ),
                            child: Text(
                              DateFormat('dd MMM yyyy').format(_selectedDate),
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
                    if (isSalary)
                      ref
                          .watch(activeEmployeesProvider)
                          .when(
                            loading: () => const LinearProgressIndicator(),
                            error: (_, _) => Text(
                              'Karyawan gagal dimuat.',
                              style: label.copyWith(color: colors.error),
                            ),
                            data: (employees) {
                              final salaried = employees
                                  .where((employee) => !employee.isCommission)
                                  .toList();
                              return labeled(
                                'Karyawan',
                                DropdownButtonFormField<int>(
                                  initialValue: _employeeId,
                                  isExpanded: true,
                                  dropdownColor: surface,
                                  style: fieldText,
                                  onChanged: isLoading
                                      ? null
                                      : (id) {
                                          setState(() => _employeeId = id);
                                          _loadMonthlySalary();
                                        },
                                  hint: Text(
                                    salaried.isEmpty
                                        ? 'Belum ada karyawan bergaji bulanan'
                                        : 'Pilih karyawan',
                                    overflow: TextOverflow.ellipsis,
                                    style: fieldTheme.hintStyle,
                                  ),
                                  items: [
                                    for (final employee in salaried)
                                      DropdownMenuItem(
                                        value: employee.id,
                                        child: Text(employee.name),
                                      ),
                                  ],
                                  validator: (value) => value == null
                                      ? 'Pilih karyawan bergaji bulanan'
                                      : null,
                                ),
                              );
                            },
                          ),
                    labeled(
                      'Nominal',
                      TextFormField(
                        controller: _nominalController,
                        readOnly: isSalary || isLoading,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        textInputAction: TextInputAction.next,
                        textAlign: TextAlign.end,
                        style: fieldText.copyWith(
                          fontSize: 32,
                          fontWeight: FontWeight.w700,
                        ),
                        scrollPadding: const EdgeInsets.all(32),
                        decoration: InputDecoration(
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 4,
                          ),
                          hintText: '0',
                          hintStyle: fieldText.copyWith(
                            color: colors.onSurfaceVariant,
                            fontSize: 32,
                            fontWeight: FontWeight.w700,
                          ),
                          prefixIcon: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            child: Text(
                              CurrencyFormatter.symbol,
                              style: fieldText.copyWith(
                                color: colors.onSurfaceVariant,
                              ),
                            ),
                          ),
                          prefixIconConstraints: const BoxConstraints(),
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
                onPressed: isLoading ? null : _onSave,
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
