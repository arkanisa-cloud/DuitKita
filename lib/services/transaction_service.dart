import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'package:uuid/uuid.dart';

import '../core/constants.dart';
import '../core/offline_write.dart';
import '../core/exceptions.dart';
import '../core/enums.dart';
import '../models/transaction_model.dart';

/// Service untuk CRUD transaksi.
/// Access control di-enforce oleh Firestore Security Rules.
/// createdBy selalu diambil dari FirebaseAuth.instance.currentUser.
class TransactionService {
  // Lazy agar service bisa dibuat di test tanpa Firebase terinisialisasi.
  FirebaseFirestore get _firestore => FirebaseFirestore.instance;
  FirebaseAuth get _auth => FirebaseAuth.instance;

  CollectionReference _transactionsCol(String familyId) => _firestore
      .collection(FirestorePaths.families)
      .doc(familyId)
      .collection(FirestorePaths.transactions);

  /// Field yang boleh di-update (client-side guard).
  static const _allowedUpdateFields = {
    'title',
    'amount',
    'type',
    'categoryId',
    'forMemberId',
    'fromMemberId',
    'toMemberId',
    'note',
    'wallet',
    'date',
  };

  String _getRequiredUid() {
    final uid = _auth.currentUser?.uid;
    if (uid == null) {
      throw const AuthException('User belum login.');
    }
    return uid;
  }

  // ─── Create ──────────────────────────────────────
  /// Tambah transaksi baru. Kembali true bila sudah tersinkron ke
  /// server, false bila tersimpan lokal menunggu internet (offline).
  /// createdBy otomatis dari currentUser.uid — tidak bisa di-override.
  /// [id] dibuat di klien sekali per form: ketuk ganda/retry menulis
  /// dokumen yang sama, tidak menggandakan transaksi.
  Future<bool> createTransaction({
    String? id,
    required String familyId,
    required String title,
    required int amount,
    required TransactionType type,
    required String categoryId,
    required String forMemberId,
    String? fromMemberId,
    String? toMemberId,
    required DateTime date,
    String? note,
    String wallet = '',
    String? createdByMemberId,
  }) async {
    final uid = _getRequiredUid();

    if (amount <= 0) {
      throw const TransactionException('Jumlah transaksi harus lebih dari 0.');
    }

    try {
      final ref = _transactionsCol(familyId).doc(id ?? const Uuid().v4());
      return await waitWriteAck(
        ref.set({
          'title': title,
          'amount': amount,
          'type': type.name, // Enum name
          'categoryId': categoryId,
          'forMemberId': forMemberId,
          'fromMemberId': fromMemberId,
          'toMemberId': toMemberId,
          'createdBy': uid,
          'createdByMemberId': createdByMemberId,
          'date': Timestamp.fromDate(date), // Date as Timestamp
          'note': note ?? '',
          'wallet': wallet,
          'createdAt': FieldValue.serverTimestamp(), // ServerTimestamp
        }),
      );
    } on FirebaseException catch (e) {
      throw TransactionException(
        friendlyErrorMessage(e, fallback: 'Gagal menyimpan. Coba lagi.'),
      );
    }
  }

  // ─── Update ──────────────────────────────────────
  /// Update transaksi dengan client-side guard:
  /// - createdBy TIDAK BOLEH diubah
  /// - Hanya field yang diizinkan yang diteruskan; pemilik baru dibatasi
  ///   pilihan form sesuai hak peran, dan rules tetap penjaga terakhir.
  Future<bool> updateTransaction({
    required String familyId,
    required String transactionId,
    required Map<String, dynamic> data,
  }) async {
    // Client-side guard: strip field yang tidak boleh diubah
    final sanitizedData = <String, dynamic>{};
    for (final entry in data.entries) {
      if (_allowedUpdateFields.contains(entry.key)) {
        sanitizedData[entry.key] = entry.value;
      }
    }

    if (sanitizedData.isEmpty) {
      throw const TransactionException(
        'Tidak ada field yang valid untuk di-update.',
      );
    }

    // Sanitize Amount
    if (sanitizedData.containsKey('amount')) {
      final amount = (sanitizedData['amount'] as num).round();
      sanitizedData['amount'] = amount;
      if (amount <= 0) {
        throw const TransactionException(
          'Jumlah transaksi harus lebih dari 0.',
        );
      }
    }

    // Sanitize Enum Type
    if (sanitizedData.containsKey('type') &&
        sanitizedData['type'] is TransactionType) {
      sanitizedData['type'] = (sanitizedData['type'] as TransactionType).name;
    }

    // Sanitize Date
    if (sanitizedData.containsKey('date') &&
        sanitizedData['date'] is DateTime) {
      sanitizedData['date'] = Timestamp.fromDate(sanitizedData['date']);
    }

    try {
      return await waitWriteAck(
        _transactionsCol(familyId).doc(transactionId).update(sanitizedData),
      );
    } on FirebaseException catch (e) {
      throw TransactionException(
        friendlyErrorMessage(e, fallback: 'Gagal menyimpan. Coba lagi.'),
      );
    }
  }

  // ─── Delete ──────────────────────────────────────
  Future<bool> deleteTransaction({
    required String familyId,
    required String transactionId,
  }) async {
    try {
      return await waitWriteAck(
        _transactionsCol(familyId).doc(transactionId).delete(),
      );
    } on FirebaseException catch (e) {
      throw TransactionException(
        friendlyErrorMessage(e, fallback: 'Gagal menghapus. Coba lagi.'),
      );
    }
  }

  /// Kembalikan transaksi yang baru dihapus (undo), id dan isi sama persis.
  Future<bool> restoreTransaction({
    required String familyId,
    required TransactionModel transaction,
  }) async {
    try {
      return await waitWriteAck(
        _transactionsCol(familyId).doc(transaction.id).set({
          ...transaction.toFirestore(),
          'createdAt': transaction.createdAt == null
              ? FieldValue.serverTimestamp()
              : Timestamp.fromDate(transaction.createdAt!),
        }),
      );
    } on FirebaseException catch (e) {
      throw TransactionException(
        friendlyErrorMessage(e, fallback: 'Gagal mengembalikan. Coba lagi.'),
      );
    }
  }

  // ─── Watch ───────────────────────────────────────
  Stream<List<TransactionModel>> watchTransactions(String familyId) {
    // Urut di client, hindari composite index (lihat member_service).
    // includeMetadataChanges: label "belum tersinkron" harus hilang
    // begitu server mengakui, walau isi dokumen tidak berubah.
    return _transactionsCol(familyId)
        .snapshots(includeMetadataChanges: true)
        .map(
          (snapshot) =>
              snapshot.docs
                  .map((doc) => TransactionModel.fromFirestore(doc))
                  .toList()
                ..sort((a, b) {
                  final byDate = b.date.compareTo(a.date);
                  if (byDate != 0) return byDate;
                  return (b.createdAt ?? DateTime(0)).compareTo(
                    a.createdAt ?? DateTime(0),
                  );
                }),
        );
  }

  Stream<List<TransactionModel>> watchTransactionsForMember(
    String familyId,
    String memberId,
  ) {
    // Urut di client, hindari composite index (lihat member_service).
    return _transactionsCol(familyId)
        .where('forMemberId', isEqualTo: memberId)
        .snapshots()
        .map(
          (snapshot) =>
              snapshot.docs
                  .map((doc) => TransactionModel.fromFirestore(doc))
                  .toList()
                ..sort((a, b) => b.date.compareTo(a.date)),
        );
  }
}
