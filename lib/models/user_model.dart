import 'package:cloud_firestore/cloud_firestore.dart';

import '../core/enums.dart';

class UserModel {
  final String uid;
  final String name;
  final String email;
  final String? familyId;
  final UserRole? role; // 'parent' | 'sibling'
  final String? memberId;
  final DateTime? createdAt; // Nullable, handled by serverTimestamp

  UserModel({
    required this.uid,
    required this.name,
    required this.email,
    this.familyId,
    this.role,
    this.memberId,
    this.createdAt,
  });

  factory UserModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    return UserModel(
      uid: doc.id,
      name: data['name'] as String? ?? '',
      email: data['email'] as String? ?? '',
      familyId: data['familyId'] as String?,
      role: data['role'] != null
          ? UserRole.values.firstWhere(
              (e) => e.name == data['role'],
              orElse: () => UserRole.sibling, // Default safe fallback
            )
          : null,
      memberId: data['memberId'] as String?,
      createdAt: (data['createdAt'] as Timestamp?)?.toDate(),
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'name': name,
      'email': email,
      'familyId': familyId,
      'role': role?.name,
      'memberId': memberId,
      // createdAt is handled by serverTimestamp in service layer
    };
  }

  UserModel copyWith({
    String? uid,
    String? name,
    String? email,
    String? familyId,
    UserRole? role,
    String? memberId,
    DateTime? createdAt,
  }) {
    return UserModel(
      uid: uid ?? this.uid,
      name: name ?? this.name,
      email: email ?? this.email,
      familyId: familyId ?? this.familyId,
      role: role ?? this.role,
      memberId: memberId ?? this.memberId,
      createdAt: createdAt ?? this.createdAt,
    );
  }
}
