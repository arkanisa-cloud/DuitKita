import 'package:cloud_firestore/cloud_firestore.dart';

import '../core/enums.dart';

class InviteModel {
  final String code; // Document ID = code
  final String familyId;
  final MemberRole role; // 'parent' | 'sibling'
  final String memberName; // profil tujuan: Papa | Mama | Kakak
  final DateTime expiredAt;
  final bool isUsed;
  final String createdBy;

  InviteModel({
    required this.code,
    required this.familyId,
    required this.role,
    this.memberName = '',
    required this.expiredAt,
    this.isUsed = false,
    required this.createdBy,
  });

  bool get isExpired => DateTime.now().isAfter(expiredAt);
  bool get isValid => !isUsed && !isExpired;

  factory InviteModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    return InviteModel(
      code: doc.id,
      familyId: data['familyId'] as String? ?? '',
      role: MemberRole.values.firstWhere(
        (e) => e.name == data['role'],
        orElse: () => MemberRole.sibling, // Default fallback
      ),
      memberName: data['memberName'] as String? ?? '',
      expiredAt: (data['expiredAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      isUsed: data['isUsed'] as bool? ?? false,
      createdBy: data['createdBy'] as String? ?? '',
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'familyId': familyId,
      'role': role.name,
      'memberName': memberName,
      'expiredAt': Timestamp.fromDate(expiredAt),
      'isUsed': isUsed,
      'createdBy': createdBy,
    };
  }
}
