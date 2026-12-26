import 'package:flutter/material.dart';

import '../../core/utils/currency_formatter.dart';

class ProfitBreakdown extends StatelessWidget {
  const ProfitBreakdown({
    required this.grossMargin,
    required this.expenses,
    required this.isComplete,
    required this.onExpensesTap,
    this.expenseLabel = 'Pengeluaran',
    this.commissionExpenses = 0,
    super.key,
  });

  final double grossMargin;
  final double expenses;
  final double commissionExpenses;
  final bool isComplete;
  final VoidCallback onExpensesTap;
  final String expenseLabel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final neutral = dark
        ? theme.colorScheme.onSurfaceVariant
        : const Color(0xFF3F4947);
    final danger = dark ? theme.colorScheme.error : const Color(0xFFBA1A1A);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _row(
          'Margin kotor',
          isComplete ? CurrencyFormatter.format(grossMargin) : 'Belum lengkap',
          neutral: neutral,
        ),
        const SizedBox(height: 4),
        if (commissionExpenses > 0)
          InkWell(
            onTap: onExpensesTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: _row(
                '- Komisi karyawan',
                CurrencyFormatter.format(commissionExpenses),
                expense: true,
                neutral: neutral,
                danger: danger,
              ),
            ),
          ),
        InkWell(
          onTap: onExpensesTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: _row(
              commissionExpenses > 0
                  ? '- Pengeluaran lainnya'
                  : '- $expenseLabel',
              CurrencyFormatter.format(expenses - commissionExpenses),
              expense: true,
              neutral: neutral,
              danger: danger,
            ),
          ),
        ),
        if (!isComplete)
          Text(
            'Lengkapi harga modal / biaya dasar untuk menghitung laba.',
            style: TextStyle(fontSize: 11, color: neutral),
          ),
      ],
    );
  }

  Widget _row(
    String label,
    String amount, {
    required Color neutral,
    Color? danger,
    bool expense = false,
  }) {
    final color = expense ? danger! : neutral;
    return Row(
      children: [
        Expanded(
          child: Text(label, style: TextStyle(fontSize: 12, color: color)),
        ),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            amount,
            textAlign: TextAlign.end,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ),
        if (expense) Icon(Icons.chevron_right, size: 16, color: neutral),
      ],
    );
  }
}
