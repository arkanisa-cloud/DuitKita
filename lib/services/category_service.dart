import 'package:cloud_firestore/cloud_firestore.dart';
import '../core/constants.dart';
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
        'type': type.name, // Enum Name
        'icon': icon,
        'createdAt': FieldValue.serverTimestamp(), // ServerTimestamp
      });
      return ref.id;
    } on FirebaseException catch (e) {
      throw CategoryException(
          'Gagal menambah kategori: ${e.message}');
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
      throw CategoryException(
          'Gagal update kategori: ${e.message}');
    }
  }

  // ─── Delete ──────────────────────────────────────
  Future<void> deleteCategory({
    required String familyId,
    required String categoryId,
  }) async {
    try {
      await _categoriesCol(familyId).doc(categoryId).delete();
    } on FirebaseException catch (e) {
      throw CategoryException(
          'Gagal menghapus kategori: ${e.message}');
    }
  }

  // ─── Watch ───────────────────────────────────────
  Stream<List<CategoryModel>> watchCategories(String familyId) {
    return _categoriesCol(familyId)
        .orderBy('name')
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map((doc) => CategoryModel.fromFirestore(doc))
            .toList());
  }

  Stream<List<CategoryModel>> watchCategoriesByType(
      String familyId, TransactionType type) {
    return _categoriesCol(familyId)
        .where('type', isEqualTo: type.name)
        .orderBy('name')
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map((doc) => CategoryModel.fromFirestore(doc))
            .toList());
  }
}
