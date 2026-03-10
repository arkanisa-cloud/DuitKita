import 'package:cloud_firestore/cloud_firestore.dart';

class FamilyModel {
  final String id;
  final String name;
  final String createdBy;
  final bool isActive;
  final DateTime? createdAt; // Nullable, handled by serverTimestamp

  FamilyModel({
    required this.id,
    required this.name,
    required this.createdBy,
    this.isActive = true,
    this.createdAt,
  });

  factory FamilyModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    return FamilyModel(
      id: doc.id,
      name: data['name'] as String? ?? '',
      createdBy: data['createdBy'] as String? ?? '',
      isActive: data['isActive'] as bool? ?? true,
      createdAt: (data['createdAt'] as Timestamp?)?.toDate(),
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'name': name,
      'createdBy': createdBy,
      'isActive': isActive,
      // createdAt is handled by serverTimestamp in service layer
    };
  }
}
