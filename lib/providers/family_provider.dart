import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/family_model.dart';
import '../models/member_model.dart';
import '../services/family_service.dart';
import '../services/member_service.dart';
import 'auth_provider.dart';

/// Provider untuk MemberService instance.
final memberServiceProvider = Provider<MemberService>((ref) {
  return MemberService();
});

/// Provider untuk FamilyService instance.
final familyServiceProvider = Provider<FamilyService>((ref) {
  return FamilyService();
});

/// Stream provider untuk family doc.
/// Depends on currentUserDocProvider — jika familyId null, returns Stream.empty().
/// Ini mencegah Firestore read tanpa familyId yang valid.
final familyProvider = StreamProvider<FamilyModel?>((ref) {
  final userDoc = ref.watch(currentUserDocProvider);

  return userDoc.when(
    data: (user) {
      if (user == null || user.familyId == null) {
        return Stream.value(null);
      }
      final familyService = ref.read(familyServiceProvider);
      return familyService.watchFamily(user.familyId!);
    },
    loading: () => Stream.value(null),
    error: (e, st) => Stream.error(e, st),
  );
});

/// Stream provider untuk daftar member aktif.
/// Depends on currentUserDocProvider — jika familyId null, returns empty list.
final membersProvider = StreamProvider<List<MemberModel>>((ref) {
  final userDoc = ref.watch(currentUserDocProvider);

  return userDoc.when(
    data: (user) {
      if (user == null || user.familyId == null) {
        return Stream.value([]);
      }
      final familyService = ref.read(familyServiceProvider);
      return familyService.watchMembers(user.familyId!);
    },
    loading: () => Stream.value([]),
    error: (e, st) => Stream.error(e, st),
  );
});
