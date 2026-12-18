import 'package:pujangga_pos/features/setup_usaha/domain/entities/business_profile.dart';
import 'package:pujangga_pos/features/transaksi/domain/entities/transaksi_cart_item.dart';
import 'package:pujangga_pos/features/transaksi/domain/entities/transaksi_item.dart';
import 'package:pujangga_pos/features/transaksi/domain/entities/transaksi_receipt.dart';
import 'package:pujangga_pos/features/transaksi/domain/entities/transaksi_submit_request.dart';
import 'package:pujangga_pos/features/transaksi/domain/repositories/transaction_repository.dart';

const profile = BusinessProfile(
  businessName: 'Toko Contoh',
  businessType: 'campuran',
  address: 'Jalan Contoh',
  contactNumber: '080000000',
  ownerName: 'INTERNAL OWNER',
  modalAwalUsaha: 987654321,
);

TransaksiReceipt receipt({
  String method = 'tunai',
  List<String> types = const ['barang', 'jasa'],
}) => TransaksiReceipt(
  invoiceNumber: 'INV-STORED-55',
  createdAt: DateTime(2026, 11, 11, 9, 30),
  paymentMethod: method,
  subtotalAmount: types.length * 15000,
  itemDiscountAmount: types.length * 1000,
  orderDiscountAmount: 2000,
  taxAmount: 500,
  totalAmount: types.length * 14000 - 1500,
  cashPaidAmount: 30000,
  changeAmount: 3500,
  employeeName: 'INTERNAL EMPLOYEE',
  compensationType: 'commission',
  commissionPercent: 17,
  commissionAmount: 7654321,
  items: [
    for (final type in types)
      TransaksiCartItem(
        item: TransaksiItem(
          id: type,
          name: 'Item $type',
          category: '',
          itemType: type,
          sellingPrice: 10000,
          isActive: true,
          unitLabel: 'unit',
        ),
        quantity: 1.5,
        itemDiscountAmount: 1000,
      ),
  ],
);

// Fully in-memory repository, counts all writes; runtime database is forbidden.
class ReceiptRepository implements TransactionRepository {
  TransaksiReceipt? stored = receipt();
  int writes = 0;
  final invoices = <String>[];
  @override
  Future<TransaksiReceipt?> getReceiptByInvoice(String invoiceNumber) async {
    invoices.add(invoiceNumber);
    return stored;
  }

  @override
  Future<List<TransaksiItem>> getCatalogItems() async => [];
  @override
  Future<TransaksiReceipt> saveTransaction(
    TransaksiSubmitRequest request,
  ) async {
    writes++;
    throw StateError('Sharing must never save a transaction');
  }
}
