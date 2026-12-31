import 'package:cloud_firestore/cloud_firestore.dart';

import '../core/enums.dart';

class UserModel {
  bool get isAdmin =>
      access == AccessLevel.admin ||
      (access == null && role == UserRole.parent);

  /// Hak efektif termasuk data lama tanpa field access.
  AccessLevel? get effectiveAccess => familyId == null
      ? null
      : access ??
            (role == UserRole.parent ? AccessLevel.admin : AccessLevel.member);

  bool get isRegularMember => effectiveAccess == AccessLevel.member;

  final String uid;
  final String name;
  final String email;
  final String? familyId;
  final UserRole? role; // lama: parent | sibling
  final AccessLevel? access;
  final String? memberId;
  final DateTime? createdAt; // Nullable, handled by serverTimestamp

  UserModel({
    required this.uid,
    required this.name,
    required this.email,
    this.familyId,
    this.role,
    this.access,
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
      access: data['familyId'] == null
          ? null
          : accessFromData(data['access'] as String?, data['role'] as String?),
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
      'access': access?.name,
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
    AccessLevel? access,
    String? memberId,
    DateTime? createdAt,
  }) {
    return UserModel(
      uid: uid ?? this.uid,
      name: name ?? this.name,
      email: email ?? this.email,
      familyId: familyId ?? this.familyId,
      role: role ?? this.role,
      access: access ?? this.access,
      memberId: memberId ?? this.memberId,
      createdAt: createdAt ?? this.createdAt,
    );
  }
}
