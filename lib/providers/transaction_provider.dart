import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/transaction_model.dart';
import '../models/category_model.dart';
import '../services/transaction_service.dart';
import '../services/category_service.dart';
import 'auth_provider.dart';

/// Provider untuk TransactionService instance.
final transactionServiceProvider = Provider<TransactionService>((ref) {
  return TransactionService();
});

/// Provider untuk CategoryService instance.
final categoryServiceProvider = Provider<CategoryService>((ref) {
  return CategoryService();
});

/// Stream provider untuk semua transaksi keluarga.
/// Depends on currentUserDocProvider — jika familyId null, returns empty list.
final transactionsProvider =
    StreamProvider<List<TransactionModel>>((ref) {
  final userDoc = ref.watch(currentUserDocProvider);

  return userDoc.when(
    data: (user) {
      if (user == null || user.familyId == null) {
        return Stream.value([]);
      }
      final service = ref.read(transactionServiceProvider);
      return service.watchTransactions(user.familyId!);
    },
    loading: () => Stream.value([]),
    error: (_, __) => Stream.value([]),
  );
});

/// Stream provider untuk semua kategori keluarga.
/// Depends on currentUserDocProvider — jika familyId null, returns empty list.
final categoriesProvider =
    StreamProvider<List<CategoryModel>>((ref) {
  final userDoc = ref.watch(currentUserDocProvider);

  return userDoc.when(
    data: (user) {
      if (user == null || user.familyId == null) {
        return Stream.value([]);
      }
      final service = ref.read(categoryServiceProvider);
      return service.watchCategories(user.familyId!);
    },
    loading: () => Stream.value([]),
    error: (_, __) => Stream.value([]),
  );
});
