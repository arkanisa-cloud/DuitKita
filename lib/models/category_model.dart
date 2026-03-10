import 'package:cloud_firestore/cloud_firestore.dart';
import '../core/enums.dart';

class CategoryModel {
  final String id;
  final String name;
  final TransactionType type; // 'income' | 'expense'
  final String icon;
  final DateTime? createdAt; // Nullable, handled by serverTimestamp

  CategoryModel({
    required this.id,
    required this.name,
    required this.type,
    required this.icon,
    this.createdAt,
  });

  bool get isIncome => type == TransactionType.income;
  bool get isExpense => type == TransactionType.expense;

  factory CategoryModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    return CategoryModel(
      id: doc.id,
      name: data['name'] as String? ?? '',
      type: TransactionType.values.firstWhere(
        (e) => e.name == data['type'],
        orElse: () => TransactionType.expense,
      ),
      icon: data['icon'] as String? ?? 'category',
      createdAt: (data['createdAt'] as Timestamp?)?.toDate(),
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'name': name,
      'type': type.name,
      'icon': icon,
      // createdAt is handled by serverTimestamp in service layer
    };
  }
}
