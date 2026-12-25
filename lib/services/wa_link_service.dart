import 'dart:convert';
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:crypto/crypto.dart';

import '../core/constants.dart';
import '../core/exceptions.dart';
import '../models/wa_link_model.dart';

/// Pendaftaran mandiri bot WhatsApp: aplikasi membuat kode 8 karakter
/// yang hanya tersimpan sebagai hash SHA-256 (id dokumen waLinkCodes),
/// anggota mengirim "daftar KODE" ke bot, bot mengikat nomornya.
/// Hak buat kode/cabut ditegakkan Firestore Rules: orang tua untuk
/// semua anggota dewasa, Kakak hanya untuk dirinya.
class WaLinkService {
  final FirebaseFirestore? _injected;

  WaLinkService({FirebaseFirestore? firestore}) : _injected = firestore;

  FirebaseFirestore get _firestore => _injected ?? FirebaseFirestore.instance;

  CollectionReference _codesCol(String familyId) => _firestore
      .collection(FirestorePaths.families)
      .doc(familyId)
      .collection(FirestorePaths.waLinkCodes);

  CollectionReference _linksCol(String familyId) => _firestore
      .collection(FirestorePaths.families)
      .doc(familyId)
      .collection(FirestorePaths.waLinks);

  Stream<List<WaLinkModel>> watchLinks(String familyId) {
    return _linksCol(familyId).snapshots().map(
      (snapshot) =>
          snapshot.docs.map((doc) => WaLinkModel.fromFirestore(doc)).toList(),
    );
  }

  String generateCode() {
    const chars = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789';
    final random = Random.secure();
    return List.generate(8, (_) => chars[random.nextInt(chars.length)]).join();
  }

  static String codeHash(String code) =>
      sha256.convert(utf8.encode(code.trim().toUpperCase())).toString();

  /// Buat kode daftar untuk satu anggota dewasa, berlaku 1 hari,
  /// sekali pakai. Mengembalikan kode polos untuk ditampilkan sekali.
  Future<String> createLinkCode({
    required String familyId,
    required String memberId,
    required String createdBy,
  }) async {
    try {
      final code = generateCode();
      await _codesCol(familyId).doc(codeHash(code)).set({
        'memberId': memberId,
        'familyId': familyId,
        'codeHash': codeHash(code),
        'createdBy': createdBy,
        'createdAt': FieldValue.serverTimestamp(),
        'expiresAt': Timestamp.fromDate(
          DateTime.now().add(const Duration(days: 1)),
        ),
        'usedAt': null,
      });
      return code;
    } on FirebaseException catch (e) {
      throw AppException('Gagal membuat kode bot: ${e.message}');
    }
  }

  /// Cabut tautan nomor anggota. Dokumen ditandai revoked (bukan
  /// dihapus) supaya nomor lama dari daftar izin server tidak hidup lagi.
  Future<void> revokeLink({
    required String familyId,
    required String memberId,
  }) async {
    try {
      await _linksCol(familyId).doc(memberId).update({'revoked': true});
    } on FirebaseException catch (e) {
      throw AppException('Gagal mencabut tautan bot: ${e.message}');
    }
  }
}
