import 'package:cloud_firestore/cloud_firestore.dart';

import '../core/constants.dart';
import '../core/default_categories.dart';
import '../core/exceptions.dart';
import '../core/enums.dart';
import '../models/category_model.dart';

/// Service untuk CRUD kategori.
/// Parent & Sibling boleh CRUD (enforced by security rules).
class CategoryService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  CollectionReference _categoriesCol(String familyId) => _firestore
      .collection(FirestorePaths.families)
      .doc(familyId)
      .collection(FirestorePaths.categories);

  // ─── Create ──────────────────────────────────────
  /// Tambah kategori baru.
  Future<String> createCategory({
    required String familyId,
    required String name,
    required TransactionType type,
    required String icon,
  }) async {
    try {
      final ref = _categoriesCol(familyId).doc();
      await ref.set({
        'name': name,
        'type': type.name,
        'icon': icon,
        'color': '#607D8B',
        'isSystem': false,
        'isArchived': false,
        'createdAt': FieldValue.serverTimestamp(),
      });
      return ref.id;
    } on FirebaseException catch (e) {
      throw CategoryException('Gagal menambah kategori: ${e.message}');
    }
  }

  // ─── Update ──────────────────────────────────────
  /// Update kategori.
  Future<void> updateCategory({
    required String familyId,
    required String categoryId,
    required Map<String, dynamic> data,
  }) async {
    // Sanitize Enum Type
    if (data.containsKey('type') && data['type'] is TransactionType) {
      data['type'] = (data['type'] as TransactionType).name;
    }

    try {
      await _categoriesCol(familyId).doc(categoryId).update(data);
    } on FirebaseException catch (e) {
      throw CategoryException('Gagal update kategori: ${e.message}');
    }
  }

  // ─── Kategori bawaan sistem ─────────────────────
  /// Buat kategori bawaan yang belum ada. Id tetap, jadi aman dipanggil
  /// ulang dan tidak menimpa kategori yang sudah diubah keluarga.
  /// Dipanggil setelah keluarga + user doc tersimpan, karena rules
  /// kategori mensyaratkan user sudah menjadi anggota keluarga.
  Future<void> seedSystemCategories(String familyId) async {
    try {
      final col = _categoriesCol(familyId);
      final existing = await Future.wait(
        defaultCategories.map((c) => col.doc(c.id).get()),
      );
      final batch = _firestore.batch();
      var missing = 0;
      for (var i = 0; i < defaultCategories.length; i++) {
        if (existing[i].exists) continue;
        final c = defaultCategories[i];
        missing++;
        batch.set(col.doc(c.id), {
          'name': c.name,
          'type': c.type.name,
          'icon': c.icon,
          'color': c.color,
          'isSystem': true,
          'isArchived': false,
          'createdAt': FieldValue.serverTimestamp(),
        });
      }
      if (missing > 0) await batch.commit();
    } on FirebaseException catch (e) {
      throw CategoryException('Gagal membuat kategori bawaan: ${e.message}');
    }
  }

  // ─── Hapus / arsip ───────────────────────────────
  /// Kategori yang sudah dipakai transaksi diarsipkan, bukan dihapus,
  /// agar laporan lama tetap punya nama kategori. Mengembalikan true
  /// bila diarsipkan, false bila benar-benar dihapus.
  Future<bool> deleteOrArchiveCategory({
    required String familyId,
    required String categoryId,
  }) async {
    try {
      final used = await _firestore
          .collection(FirestorePaths.families)
          .doc(familyId)
          .collection(FirestorePaths.transactions)
          .where('categoryId', isEqualTo: categoryId)
          .limit(1)
          .get();
      final ref = _categoriesCol(familyId).doc(categoryId);
      if (used.docs.isNotEmpty) {
        await ref.update({'isArchived': true});
        return true;
      }
      await ref.delete();
      return false;
    } on FirebaseException catch (e) {
      throw CategoryException('Gagal menghapus kategori: ${e.message}');
    }
  }

  // ─── Watch ───────────────────────────────────────
  Stream<List<CategoryModel>> watchCategories(String familyId) {
    return _categoriesCol(familyId)
        .orderBy('name')
        .snapshots()
        .map(
          (snapshot) => snapshot.docs
              .map((doc) => CategoryModel.fromFirestore(doc))
              .toList(),
        );
  }

  Stream<List<CategoryModel>> watchCategoriesByType(
    String familyId,
    TransactionType type,
  ) {
    // Urut di client, hindari composite index (lihat member_service).
    return _categoriesCol(familyId)
        .where('type', isEqualTo: type.name)
        .snapshots()
        .map(
          (snapshot) =>
              snapshot.docs
                  .map((doc) => CategoryModel.fromFirestore(doc))
                  .toList()
                ..sort((a, b) => a.name.compareTo(b.name)),
        );
  }
}
