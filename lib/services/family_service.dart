import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:uuid/uuid.dart';

import '../core/constants.dart';
import '../core/exceptions.dart';
import '../core/enums.dart';
import '../models/family_model.dart';
import '../models/member_model.dart';

/// Service untuk Family lifecycle:
/// - Join family via invite code (Atomic Transaction)
/// - Read family data
class FamilyService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final Uuid _uuid = const Uuid();

  // ─── Referensi ───────────────────────────────────
  DocumentReference _familyDoc(String familyId) =>
      _firestore.collection(FirestorePaths.families).doc(familyId);

  CollectionReference _membersCol(String familyId) =>
      _familyDoc(familyId).collection(FirestorePaths.members);

  CollectionReference _invitesCol(String familyId) =>
      _familyDoc(familyId).collection(FirestorePaths.invites);

  // ─── Helper ──────────────────────────────────────
  String _getRequiredUid() {
    final uid = _auth.currentUser?.uid;
    if (uid == null) {
      throw const AuthException('User belum login.');
    }
    return uid;
  }

  // ─── Join Family ─────────────────────────────────
  /// Join family via invite code using Firestore Transaction.
  ///
  /// Flow:
  /// 1. Parse rawInviteInput
  /// 2. Check user familyId (!= null)
  /// 3. Run Transaction:
  ///    - Read invite doc
  ///    - Validate (exists, familyId match, !used, !expired)
  ///    - Update invite (isUsed: true)
  ///    - Create member doc (ServerTimestamp)
  ///    - Update user doc (merge: true, role: MemberRole/UserRole)
  Future<void> joinFamily({
    required String rawInviteInput,
    required String name,
  }) async {
    final uid = _getRequiredUid();

    // Step 1: Parse invite string
    final parts = rawInviteInput.split(':');
    if (parts.length != 2 || parts[0].isEmpty || parts[1].isEmpty) {
      throw const InvalidInviteFormatException();
    }
    final familyId = parts[0];
    final code = parts[1];

    // Step 2: Cek user belum punya family
    final userDocSnapshot = await _firestore
        .collection(FirestorePaths.users)
        .doc(uid)
        .get();

    if (userDocSnapshot.exists) {
      final userData = userDocSnapshot.data();
      if (userData != null && userData['familyId'] != null) {
        throw const AlreadyInFamilyException();
      }
    }

    // Step 3: Transaction
    try {
      await _firestore.runTransaction((transaction) async {
        final inviteRef = _invitesCol(familyId).doc(code);
        final inviteDoc = await transaction.get(inviteRef);

        // Validation inside transaction
        if (!inviteDoc.exists) {
          throw const InviteNotFoundException();
        }

        final inviteData = inviteDoc.data() as Map<String, dynamic>;

        // Defensive checks
        if (inviteData['familyId'] != familyId) {
          throw const InviteNotFoundException();
        }

        if (inviteData['isUsed'] == true) {
          throw const InviteAlreadyUsedException();
        }

        final expiredAt = (inviteData['expiredAt'] as Timestamp).toDate();
        if (DateTime.now().isAfter(expiredAt)) {
          throw const InviteExpiredException();
        }

        // Hak dan label ditentukan undangan, bukan ketikan pendaftar.
        final access = accessFromData(
          inviteData['access'] as String?,
          inviteData['role'] as String?,
        );
        final memberRole = access.legacyRole;
        final userRole = access == AccessLevel.admin
            ? UserRole.parent
            : UserRole.sibling;
        final inviteName = (inviteData['memberName'] as String? ?? '').trim();
        final memberName = inviteName.isNotEmpty ? inviteName : name;
        final label = (inviteData['label'] as String? ?? '').trim().isNotEmpty
            ? inviteData['label'] as String
            : memberName;
        // Klaim profil lama (mis. profil anak yang sudah besar):
        // memberId sama, saldo dan riwayat tetap utuh.
        final claimMemberId = inviteData['memberId'] as String?;
        final memberId = claimMemberId ?? _uuid.v4();

        transaction.update(inviteRef, {'isUsed': true});
        if (access == AccessLevel.admin) {
          transaction.update(_familyDoc(familyId), {'needsParent': false});
        }

        final memberRef = _membersCol(familyId).doc(memberId);
        if (claimMemberId != null) {
          transaction.update(memberRef, {
            'name': memberName,
            'label': label,
            'access': access.name,
            'role': memberRole.name,
            'userId': uid,
            'inviteCode': code,
            'isActive': true,
          });
        } else {
          transaction.set(memberRef, {
            'name': memberName,
            'label': label,
            'access': access.name,
            'role': memberRole.name,
            'color': memberName.toLowerCase() == 'mama'
                ? DefaultColors.mama
                : access == AccessLevel.admin
                ? DefaultColors.parent
                : DefaultColors.sibling,
            'userId': uid,
            'inviteCode': code,
            'openingBalance': 0,
            'isActive': true,
            'createdAt': FieldValue.serverTimestamp(),
          });
        }

        final userRef = _firestore.collection(FirestorePaths.users).doc(uid);
        transaction.set(userRef, {
          'familyId': familyId,
          'memberId': memberId,
          'role': userRole.name,
          'access': access.name,
        }, SetOptions(merge: true));
      });
    } on AppException {
      rethrow; // Re-throw custom exceptions
    } catch (e) {
      throw AppException('Gagal bergabung ke keluarga: $e');
    }
  }

  // ─── Read Family ─────────────────────────────────
  Future<FamilyModel?> getFamily(String familyId) async {
    try {
      final doc = await _familyDoc(familyId).get();
      if (!doc.exists) return null;
      return FamilyModel.fromFirestore(doc);
    } on FirebaseException catch (e) {
      throw AppException('Gagal mengambil data keluarga: ${e.message}');
    }
  }

  Stream<FamilyModel?> watchFamily(String familyId) {
    return _familyDoc(familyId).snapshots().map((doc) {
      if (!doc.exists) return null;
      return FamilyModel.fromFirestore(doc);
    });
  }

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

  // ─── Update Family (Explicit) ────────────────────
  /// Update nama keluarga.
  Future<void> updateFamilyName(String familyId, String newName) async {
    if (newName.trim().isEmpty) {
      throw const AppException('Nama keluarga tidak boleh kosong.');
    }

    try {
      await _familyDoc(familyId).update({'name': newName.trim()});
    } on FirebaseException catch (e) {
      throw AppException('Gagal update nama keluarga: ${e.message}');
    }
  }
}
