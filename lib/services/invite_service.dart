import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../core/constants.dart';
import '../core/exceptions.dart';
import '../core/enums.dart';
import '../models/invite_model.dart';

/// Service untuk invite code management.
/// Create/Delete: parent only (enforced by security rules).
class InviteService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  CollectionReference _invitesCol(String familyId) => _firestore
      .collection(FirestorePaths.families)
      .doc(familyId)
      .collection(FirestorePaths.invites);

  // ─── Generate Code ───────────────────────────────
  String generateCode() {
    const chars = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789';
    final random = Random.secure();
    return List.generate(8, (_) => chars[random.nextInt(chars.length)]).join();
  }

  String formatInviteString(String familyId, String code) {
    return '$familyId:$code';
  }

  // ─── Read ────────────────────────────────────────
  Stream<List<InviteModel>> watchInvites(String familyId) {
    return _invitesCol(familyId)
        .orderBy('expiredAt', descending: true)
        .snapshots()
        .map(
          (snapshot) => snapshot.docs
              .map((doc) => InviteModel.fromFirestore(doc))
              .toList(),
        );
  }

  Future<InviteModel?> getInviteByCode(String familyId, String code) async {
    try {
      final doc = await _invitesCol(familyId).doc(code).get();
      if (!doc.exists) return null;
      return InviteModel.fromFirestore(doc);
    } on FirebaseException catch (e) {
      throw AppException('Gagal mengambil invite: ${e.message}');
    }
  }

  // ─── Write (Parent Only) ─────────────────────────
  Future<InviteModel> createInvite({
    required String familyId,
    required MemberRole role,
    required String memberName,
    required String createdBy,
    String? memberId,
    AccessLevel? access,
    String? label,
    Duration expireIn = const Duration(days: 3),
  }) async {
    try {
      final code = generateCode();
      final expiredAt = DateTime.now().add(expireIn);
      final invite = InviteModel(
        code: code,
        familyId: familyId,
        role: role,
        memberName: memberName,
        memberId: memberId,
        access: access,
        label: label,
        expiredAt: expiredAt,
        createdBy: createdBy,
      );

      // Use set but ensure model uses Timestamp
      // We manually construct map here to ensure consistency if needed,
      // but InviteModel.toFirestore already converts expiredAt to Timestamp.
      // createdAt is NOT on invite, but if we added it, it'd use ServerTimestamp.
      // InviteModel doesn't have createdAt field (it has expiredAt).
      // We trust model's toFirestore for standard fields.

      await _invitesCol(familyId).doc(code).set(invite.toFirestore());
      return invite;
    } on FirebaseException catch (e) {
      throw AppException('Gagal membuat invite: ${e.message}');
    }
  }

  Future<void> deleteInvite(String familyId, String code) async {
    try {
      await _invitesCol(familyId).doc(code).delete();
    } on FirebaseException catch (e) {
      throw AppException('Gagal menghapus invite: ${e.message}');
    }
  }
}
