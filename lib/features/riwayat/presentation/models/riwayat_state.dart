import '../../domain/entities/riwayat_transaksi_summary.dart';

DateTime localTransactionDay(DateTime timestamp) {
  final local = timestamp.toLocal();
  return DateTime(local.year, local.month, local.day);
}

String normalizeHistoryPayment(String value) => switch (value) {
  'cash' => 'tunai',
  'card' => 'kartu',
  _ => value,
};

class RiwayatState {
  const RiwayatState({
    this.allTransactions = const [],
    this.filteredTransactions = const [],
    this.searchQuery = '',
    this.paymentFilter = 'semua',
    this.dateFilter = 'semua',
  });

  final List<RiwayatTransaksiSummary> allTransactions;
  final List<RiwayatTransaksiSummary> filteredTransactions;
  final String searchQuery;
  final String paymentFilter;
  final String dateFilter;

  List<String> get paymentOptions => {
    'semua',
    'tunai',
    'qris',
    'transfer',
    'ewallet',
    'kartu',
    normalizeHistoryPayment(paymentFilter),
    for (final transaction in allTransactions)
      normalizeHistoryPayment(transaction.paymentMethod),
  }.toList();

  Map<DateTime, List<RiwayatTransaksiSummary>> get transactionsByDay {
    final groups = <DateTime, List<RiwayatTransaksiSummary>>{};
    for (final transaction in filteredTransactions) {
      final day = localTransactionDay(transaction.createdAt);
      (groups[day] ??= []).add(transaction);
    }
    return groups;
  }

  RiwayatState copyWith({
    List<RiwayatTransaksiSummary>? allTransactions,
    List<RiwayatTransaksiSummary>? filteredTransactions,
    String? searchQuery,
    String? paymentFilter,
    String? dateFilter,
  }) {
    return RiwayatState(
      allTransactions: allTransactions ?? this.allTransactions,
      filteredTransactions: filteredTransactions ?? this.filteredTransactions,
      searchQuery: searchQuery ?? this.searchQuery,
      paymentFilter: paymentFilter ?? this.paymentFilter,
      dateFilter: dateFilter ?? this.dateFilter,
    );
  }
}
