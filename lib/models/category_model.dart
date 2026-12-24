import 'package:cloud_firestore/cloud_firestore.dart';

import '../core/enums.dart';

class CategoryModel {
  final String id;
  final String name;
  final TransactionType type; // 'income' | 'expense'
  final String icon;
  final String color;
  final bool isSystem;
  final bool isArchived;
  final DateTime? createdAt; // Nullable, handled by serverTimestamp

  CategoryModel({
    required this.id,
    required this.name,
    required this.type,
    required this.icon,
    this.color = '#607D8B',
    this.isSystem = false,
    this.isArchived = false,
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
      color: data['color'] as String? ?? '#607D8B',
      isSystem: data['isSystem'] as bool? ?? false,
      isArchived: data['isArchived'] as bool? ?? false,
      createdAt: (data['createdAt'] as Timestamp?)?.toDate(),
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'name': name,
      'type': type.name,
      'icon': icon,
      'color': color,
      'isSystem': isSystem,
      'isArchived': isArchived,
      // createdAt is handled by serverTimestamp in service layer
    };
  }
}
