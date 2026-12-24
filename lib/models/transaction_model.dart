import 'package:cloud_firestore/cloud_firestore.dart';

import '../core/enums.dart';

class TransactionModel {
  final String id;
  final String title;

  /// Bilangan bulat rupiah.
  final int amount;
  final TransactionType type; // 'income' | 'expense'
  final String categoryId;
  final String forMemberId;
  final String createdBy; // Firebase Auth UID
  final String? createdByMemberId; // Anggota pencatat, untuk ditampilkan
  final DateTime date; // DateTime, stored as Timestamp
  final String note;
  final String wallet; // Sumber dana: Tunai / E-wallet / Bank, boleh kosong
  final DateTime? createdAt; // Nullable, handled by serverTimestamp

  TransactionModel({
    required this.id,
    required this.title,
    required this.amount,
    required this.type,
    required this.categoryId,
    required this.forMemberId,
    required this.createdBy,
    this.createdByMemberId,
    required this.date,
    this.note = '',
    this.wallet = '',
    this.createdAt,
  });

  bool get isIncome => type == TransactionType.income;
  bool get isExpense => type == TransactionType.expense;

  factory TransactionModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    return TransactionModel(
      id: doc.id,
      title: data['title'] as String? ?? '',
      // Data lama bisa double; dibulatkan saat dibaca.
      amount: (data['amount'] as num?)?.round() ?? 0,
      type: TransactionType.values.firstWhere(
        (e) => e.name == data['type'],
        orElse: () => TransactionType.expense,
      ),
      categoryId: data['categoryId'] as String? ?? '',
      forMemberId: data['forMemberId'] as String? ?? '',
      createdBy: data['createdBy'] as String? ?? '',
      createdByMemberId: data['createdByMemberId'] as String?,
      date: (data['date'] as Timestamp?)?.toDate() ?? DateTime.now(),
      note: data['note'] as String? ?? '',
      wallet: data['wallet'] as String? ?? '',
      createdAt: (data['createdAt'] as Timestamp?)?.toDate(),
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'title': title,
      'amount': amount,
      'type': type.name,
      'categoryId': categoryId,
      'forMemberId': forMemberId,
      'createdBy': createdBy,
      'createdByMemberId': createdByMemberId,
      'date': Timestamp.fromDate(date), // Store date as Timestamp
      'note': note,
      'wallet': wallet,
      // createdAt is handled by serverTimestamp in service layer
    };
  }
}
