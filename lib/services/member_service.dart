import 'package:cloud_firestore/cloud_firestore.dart';

import '../core/constants.dart';
import '../core/exceptions.dart';
import '../core/enums.dart'; // Import enums
import '../models/member_model.dart';

/// Service untuk CRUD member dalam keluarga.
/// Write operations: parent only (enforced by security rules).
class MemberService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  CollectionReference _membersCol(String familyId) => _firestore
      .collection(FirestorePaths.families)
      .doc(familyId)
      .collection(FirestorePaths.members);

  // ─── Read ────────────────────────────────────────
  Stream<List<MemberModel>> watchMembers(String familyId) {
    // Urut di client: where+orderBy butuh composite index Firestore,
    // padahal anggota keluarga cuma segelintir.
    return _membersCol(familyId)
        .where('isActive', isEqualTo: true)
        .snapshots()
        .map(
          (snapshot) =>
              snapshot.docs
                  .map((doc) => MemberModel.fromFirestore(doc))
                  .toList()
                ..sort(
                  (a, b) => (a.createdAt ?? DateTime(9999)).compareTo(
                    b.createdAt ?? DateTime(9999),
                  ),
                ),
        );
  }

  Future<MemberModel?> getMember(String familyId, String memberId) async {
    try {
      final doc = await _membersCol(familyId).doc(memberId).get();
      if (!doc.exists) return null;
      return MemberModel.fromFirestore(doc);
    } on FirebaseException catch (e) {
      throw AppException('Gagal mengambil data member: ${e.message}');
    }
  }

  Future<List<MemberModel>> getMembersByRole(
    String familyId,
    MemberRole role,
  ) async {
    // Use Enum
    try {
      final snapshot = await _membersCol(familyId)
          .where('role', isEqualTo: role.name) // Enum name
          .where('isActive', isEqualTo: true)
          .get();
      return snapshot.docs
          .map((doc) => MemberModel.fromFirestore(doc))
          .toList();
    } on FirebaseException catch (e) {
      throw AppException('Gagal mengambil data member: ${e.message}');
    }
  }

  // ─── Write (Parent Only) ─────────────────────────
  Future<String> addMember({
    required String familyId,
    required String name,
    required MemberRole role, // Use Enum
    required String color,
    int openingBalance = 0,
  }) async {
    try {
      final ref = _membersCol(familyId).doc();
      await ref.set({
        'name': name,
        'role': role.name,
        'color': color,
        'openingBalance': openingBalance,
        'isActive': true,
        'createdAt': FieldValue.serverTimestamp(), // ServerTimestamp
      });
      return ref.id;
    } on FirebaseException catch (e) {
      throw AppException('Gagal menambah member: ${e.message}');
    }
  }

  Future<void> updateMember({
    required String familyId,
    required String memberId,
    required Map<String, dynamic> data,
  }) async {
    // Sanitize Enum Role
    if (data.containsKey('role') && data['role'] is MemberRole) {
      data['role'] = (data['role'] as MemberRole).name;
    }

    try {
      await _membersCol(familyId).doc(memberId).update(data);
    } on FirebaseException catch (e) {
      throw AppException('Gagal update member: ${e.message}');
    }
  }

  Future<void> deactivateMember(String familyId, String memberId) async {
    try {
      await _membersCol(familyId).doc(memberId).update({'isActive': false});
    } on FirebaseException catch (e) {
      throw AppException('Gagal menonaktifkan member: ${e.message}');
    }
  }
}
