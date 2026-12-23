import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/user_model.dart';
import '../services/auth_service.dart';

/// Provider untuk AuthService instance.
final authServiceProvider = Provider<AuthService>((ref) {
  return AuthService();
});

/// Stream provider untuk Firebase Auth state (login/logout).
/// Returns null jika user belum login.
final authStateProvider = StreamProvider<User?>((ref) {
  final authService = ref.watch(authServiceProvider);
  return authService.authStateChanges();
});

/// Stream provider untuk user doc di Firestore.
/// Depends on authStateProvider — jika auth null, returns null.
///
/// Routing logic:
/// - auth null → LoginScreen
/// - auth ada & userDoc.familyId null → JoinFamilyScreen
/// - auth ada & userDoc.familyId ada → HomeScreen
final currentUserDocProvider = StreamProvider<UserModel?>((ref) {
  final authState = ref.watch(authStateProvider);

  return authState.when(
    data: (user) {
      if (user == null) return Stream.value(null);

      return FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .snapshots()
          .map((doc) {
            if (!doc.exists) return null;
            return UserModel.fromFirestore(doc);
          });
    },
    loading: () => Stream.value(null),
    error: (e, st) => Stream.error(e, st),
  );
});
