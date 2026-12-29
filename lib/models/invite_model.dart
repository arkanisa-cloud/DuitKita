import 'package:cloud_firestore/cloud_firestore.dart';

import '../core/enums.dart';

class InviteModel {
  final String code; // Document ID = code
  final String familyId;
  final MemberRole role; // 'parent' | 'sibling'
  final String memberName; // nama profil tujuan
  final String? memberId; // profil lama yang diklaim, bila ada
  final AccessLevel access;
  final String label;
  final DateTime expiredAt;
  final bool isUsed;
  final String createdBy;

  InviteModel({
    required this.code,
    required this.familyId,
    required this.role,
    this.memberName = '',
    this.memberId,
    AccessLevel? access,
    String? label,
    required this.expiredAt,
    this.isUsed = false,
    required this.createdBy,
  }) : access = access ?? accessFromData(null, role.name),
       label = label ?? memberName;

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
      memberId: data['memberId'] as String?,
      access: accessFromData(data['access'] as String?, data['role'] as String?),
      label: data['label'] as String? ?? data['memberName'] as String? ?? '',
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
      'memberId': memberId,
      'access': access.name,
      'label': label,
      'expiredAt': Timestamp.fromDate(expiredAt),
      'isUsed': isUsed,
      'createdBy': createdBy,
    };
  }
}
