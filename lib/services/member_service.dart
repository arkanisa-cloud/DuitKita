import 'package:cloud_firestore/cloud_firestore.dart';

import '../core/constants.dart';
import '../core/offline_write.dart';
import '../core/exceptions.dart';
import '../core/enums.dart'; // Import enums
import '../models/member_model.dart';

/// Service untuk CRUD member dalam keluarga.
/// Tulis: nama/warna/arsip orang tua; saldo awal diri sendiri dan
/// child. Semua ditegakkan Firestore Rules.
class MemberService {
  // Lazy agar service bisa dibuat di test tanpa Firebase terinisialisasi.
  FirebaseFirestore get _firestore => FirebaseFirestore.instance;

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

  // ─── Write ───────────────────────────────────────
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
        'openingBalances': {'tunai': openingBalance, 'ewallet': 0, 'bank': 0},
        'isActive': true,
        'createdAt': FieldValue.serverTimestamp(), // ServerTimestamp
      });
      return ref.id;
    } on FirebaseException catch (e) {
      throw AppException(
        friendlyErrorMessage(e, fallback: 'Gagal menambah. Coba lagi.'),
      );
    }
  }

  /// Field yang boleh diubah dari aplikasi. Peran dan kaitan akun
  /// tidak diubah di sini; siapa boleh mengubah apa ditegakkan rules.
  static const _allowedUpdateFields = {
    'name',
    'color',
    'colorCustom',
    'openingBalance',
    'openingBalances',
    'isActive',
  };

  /// Kembali true bila tersinkron, false bila menunggu internet.
  Future<bool> updateMember({
    required String familyId,
    required String memberId,
    required Map<String, dynamic> data,
  }) async {
    final sanitized = {
      for (final e in data.entries)
        if (_allowedUpdateFields.contains(e.key)) e.key: e.value,
    };
    if (sanitized.isEmpty) {
      throw const AppException('Tidak ada yang diubah.');
    }
    try {
      return await waitWriteAck(
        _membersCol(familyId).doc(memberId).update(sanitized),
      );
    } on FirebaseException catch (e) {
      throw AppException(
        friendlyErrorMessage(e, fallback: 'Gagal menyimpan. Coba lagi.'),
      );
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
