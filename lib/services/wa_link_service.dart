import 'dart:convert';
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:crypto/crypto.dart';

import '../core/constants.dart';
import '../core/exceptions.dart';
import '../models/wa_link_model.dart';
import '../models/wa_private_bot_model.dart';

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

  static String phoneHash(String phone) =>
      sha256.convert(utf8.encode(phone.replaceAll(RegExp(r'\D'), '')))
          .toString();

  /// Buat kode daftar untuk satu anggota dewasa, berlaku 1 hari,
  /// sekali pakai. Mengembalikan kode polos untuk ditampilkan sekali.
  /// Indeks global waLinkCodeIndex ditulis dalam batch yang sama
  /// supaya bot menemukan keluarga pemilik kode langsung by-id,
  /// tanpa query grup koleksi yang butuh index console.
  Future<String> createLinkCode({
    required String familyId,
    required String memberId,
    required String createdBy,
  }) async {
    try {
      final code = generateCode();
      final hash = codeHash(code);
      final data = {
        'memberId': memberId,
        'familyId': familyId,
        'codeHash': hash,
        'createdBy': createdBy,
        'createdAt': FieldValue.serverTimestamp(),
        'expiresAt': Timestamp.fromDate(
          DateTime.now().add(const Duration(days: 1)),
        ),
        'usedAt': null,
      };
      final batch = _firestore.batch();
      batch.set(_codesCol(familyId).doc(hash), data);
      batch.set(
        _firestore.collection(FirestorePaths.waLinkCodeIndex).doc(hash),
        data,
      );
      await batch.commit();
      return code;
    } on FirebaseException catch (e) {
      throw AppException('Gagal membuat kode bot: ${e.message}');
    }
  }

  /// Cabut tautan nomor anggota. Dokumen ditandai revoked (bukan
  /// dihapus) supaya nomor lama dari daftar izin server tidak hidup
  /// lagi, dan indeks nomor global ikut ditandai revoked supaya bot
  /// menolak nomor itu.
  Future<void> revokeLink({
    required String familyId,
    required String memberId,
  }) async {
    try {
      final link = await _linksCol(familyId).doc(memberId).get();
      final phone = (link.data() as Map?)?['phone'] as String?;
      final batch = _firestore.batch();
      batch.update(_linksCol(familyId).doc(memberId), {'revoked': true});
      if (phone != null && phone.isNotEmpty) {
        batch.set(
          _firestore
              .collection(FirestorePaths.waPhoneIndex)
              .doc(phoneHash(phone)),
          {'familyId': familyId, 'memberId': memberId, 'revoked': true},
          SetOptions(merge: true),
        );
      }
      await batch.commit();
    } on FirebaseException catch (e) {
      throw AppException('Gagal mencabut tautan bot: ${e.message}');
    }
  }

  /// Status bot nomor sendiri keluarga ini (ditulis bot server).
  Stream<WaPrivateBotModel> watchPrivateBot(String familyId) {
    return _firestore
        .collection(FirestorePaths.families)
        .doc(familyId)
        .collection(FirestorePaths.waBotPrivate)
        .doc('main')
        .snapshots()
        .map(
          (doc) => doc.exists
              ? WaPrivateBotModel.fromFirestore(doc)
              : const WaPrivateBotModel(),
        );
  }

  /// Minta bot server menerbitkan QR pairing nomor sendiri.
  /// Hanya orang tua (ditegakkan Firestore Rules).
  Future<void> requestPrivatePairing({
    required String familyId,
    required String requestedBy,
  }) => _requestPrivateBot(familyId, requestedBy, 'pair');

  /// Minta bot server memutuskan sesi nomor sendiri dan menghapus
  /// auth-nya. Hanya orang tua (ditegakkan Firestore Rules).
  Future<void> requestPrivateDisconnect({
    required String familyId,
    required String requestedBy,
  }) => _requestPrivateBot(familyId, requestedBy, 'disconnect');

  Future<void> _requestPrivateBot(
    String familyId,
    String requestedBy,
    String action,
  ) async {
    try {
      await _firestore
          .collection(FirestorePaths.waBotRequests)
          .doc(familyId)
          .set({
            'action': action,
            'requestedBy': requestedBy,
            'requestedAt': FieldValue.serverTimestamp(),
          });
    } on FirebaseException catch (e) {
      throw AppException('Permintaan bot belum terkirim: ${e.message}');
    }
  }
}
