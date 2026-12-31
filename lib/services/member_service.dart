import 'package:cloud_firestore/cloud_firestore.dart';

import '../core/constants.dart';
import '../core/offline_write.dart';
import '../core/exceptions.dart';
import '../core/enums.dart'; // Import enums
import '../models/member_model.dart';

/// Service untuk CRUD member dalam keluarga.
/// Pengelola mengelola semua anggota; anggota biasa hanya menambah
/// dan menghapus/menonaktifkan profil anak. Saldo awal diri sendiri
/// dan child. Semua ditegakkan Firestore Rules.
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
    AccessLevel? access,
    String? label,
  }) async {
    try {
      final ref = _membersCol(familyId).doc();
      await ref.set({
        'name': name,
        'label': (label ?? name).trim().isEmpty ? name : label!.trim(),
        'access': (access ?? accessFromData(null, role.name)).name,
        'role': (access ?? accessFromData(null, role.name)).legacyRole.name,
        'userId': null,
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
    'label',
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

  /// Penjaga hapus/nonaktifkan: admin terakhir dan diri sendiri
  /// tidak bisa dihapus dari layar ini.
  static String? removeBlockReason({
    required MemberModel target,
    required String myMemberId,
    required int adminCount,
    AccessLevel actorAccess = AccessLevel.admin,
  }) {
    if (actorAccess == AccessLevel.member && !target.isChild) {
      return 'Anggota hanya bisa menghapus profil anak. '
          'Minta pengelola keluarga untuk anggota dewasa.';
    }
    if (actorAccess == AccessLevel.child) {
      return 'Profil anak tidak bisa menghapus anggota.';
    }
    if (target.id == myMemberId) {
      return 'Kamu tidak bisa menghapus dirimu sendiri dari sini.';
    }
    if (target.isAdmin && adminCount <= 1) {
      return 'Pengelola terakhir tidak bisa dihapus. '
          'Jadikan anggota lain pengelola dulu.';
    }
    return null;
  }

  Future<bool> _hasTransactions(String familyId, String memberId) async {
    final tx = _firestore
        .collection(FirestorePaths.families)
        .doc(familyId)
        .collection(FirestorePaths.transactions);
    for (final field in ['forMemberId', 'fromMemberId', 'toMemberId']) {
      final snap = await tx.where(field, isEqualTo: memberId).limit(1).get();
      if (snap.docs.isNotEmpty) return true;
    }
    return false;
  }

  /// Hapus anggota yang tidak jadi ikut. Belum punya transaksi:
  /// profil dihapus permanen. Sudah punya riwayat: profil
  /// dinonaktifkan, nama dan saldo historis tetap, tautan bot
  /// dicabut, undangan dibatalkan, akun dilepas dari keluarga.
  /// Mengembalikan true bila dihapus permanen.
  Future<bool> removeOrDeactivate({
    required String familyId,
    required MemberModel target,
    required String myMemberId,
    required int adminCount,
    AccessLevel actorAccess = AccessLevel.admin,
  }) async {
    final blocked = removeBlockReason(
      target: target,
      myMemberId: myMemberId,
      adminCount: adminCount,
      actorAccess: actorAccess,
    );
    if (blocked != null) throw AppException(blocked);
    try {
      final hasTx = await _hasTransactions(familyId, target.id);
      final family = _firestore
          .collection(FirestorePaths.families)
          .doc(familyId);
      // Berurutan, bukan satu batch: rules tiap tulisan membaca
      // dokumen pengguna, batch besar melewati batas baca rules.
      // Urutan aman bila putus di tengah: bot mati dulu, akun
      // dilepas terakhir, dan proses bisa diulang.
      await family.collection(FirestorePaths.waLinks).doc(target.id).set({
        'revoked': true,
      }, SetOptions(merge: true));
      final invites = await family
          .collection(FirestorePaths.invites)
          .where('memberId', isEqualTo: target.id)
          .get();
      for (final invite in invites.docs) {
        await invite.reference.delete();
      }
      if (hasTx) {
        await _membersCol(familyId)
            .doc(target.id)
            .update({'isActive': false, 'userId': null});
      } else {
        await _membersCol(familyId).doc(target.id).delete();
      }
      if (target.userId != null) {
        await _firestore
            .collection(FirestorePaths.users)
            .doc(target.userId)
            .update({
              'familyId': null,
              'memberId': null,
              'role': null,
              'access': null,
            });
      }
      return !hasTx;
    } on FirebaseException catch (e) {
      throw AppException(
        friendlyErrorMessage(e, fallback: 'Belum bisa menghapus anggota.'),
      );
    }
  }

  /// Jalan kembali yang aman: anggota berakun dikembalikan menjadi
  /// profil anak tanpa akun (riwayat tetap, bot dicabut).
  Future<void> returnToChild({
    required String familyId,
    required MemberModel target,
  }) async {
    try {
      final family = _firestore
          .collection(FirestorePaths.families)
          .doc(familyId);
      await family.collection(FirestorePaths.waLinks).doc(target.id).set({
        'revoked': true,
      }, SetOptions(merge: true));
      await _membersCol(familyId).doc(target.id).update({
        'access': AccessLevel.child.name,
        'role': MemberRole.child.name,
        'userId': null,
        'isActive': true,
      });
      if (target.userId != null) {
        await _firestore
            .collection(FirestorePaths.users)
            .doc(target.userId)
            .update({
              'familyId': null,
              'memberId': null,
              'role': null,
              'access': null,
            });
      }
    } on FirebaseException catch (e) {
      throw AppException(
        friendlyErrorMessage(e, fallback: 'Belum bisa mengubah profil.'),
      );
    }
  }
}
