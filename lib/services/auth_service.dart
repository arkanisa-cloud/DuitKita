import 'dart:developer' as developer;

import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:uuid/uuid.dart';

import '../core/constants.dart';
import '../core/offline_write.dart';
import '../core/exceptions.dart';
import '../core/enums.dart';
import 'category_service.dart';

/// Service untuk Firebase Authentication (Email & Password).
/// Register flow menggunakan WriteBatch untuk atomic consistency.
/// Semua FirebaseAuth error di-wrap ke AuthException.
class AuthService {
  // Lazy agar service bisa dibuat di test tanpa Firebase terinisialisasi.
  FirebaseAuth get _auth => FirebaseAuth.instance;
  FirebaseFirestore get _firestore => FirebaseFirestore.instance;
  final Uuid _uuid = const Uuid();

  // ─── Auth State ──────────────────────────────────
  User? get currentUser => _auth.currentUser;
  String? get currentUid => _auth.currentUser?.uid;
  bool get isLoggedIn => _auth.currentUser != null;

  /// Helper untuk mendapatkan UID yang wajib ada.
  /// Throws AuthException jika user belum login.
  String getRequiredUid() {
    final uid = currentUid;
    if (uid == null) {
      throw const AuthException('User belum login.');
    }
    return uid;
  }

  /// Stream perubahan auth state (login/logout).
  Stream<User?> authStateChanges() => _auth.authStateChanges();

  // ─── Register + buat keluarga ────────────────────
  /// Register user baru + buat family + member + user doc (atomic).
  /// Pembuat memilih profilnya sendiri: Papa/Mama (parent) atau
  /// Kakak (sibling). Pembuat TIDAK otomatis jadi orang tua.
  Future<UserCredential> register({
    required String name,
    required String email,
    required String password,
    required MemberRole role,
    bool addAdek = true,
  }) async {
    UserCredential credential;

    // Step 1: Create Firebase Auth account
    try {
      credential = await _auth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );
    } on FirebaseAuthException catch (e) {
      throw AuthException(mapAuthCodeToMessage(e.code));
    } catch (e) {
      throw AuthException('Gagal membuat akun: $e');
    }

    // Step 2: Atomic Firestore writes
    try {
      final uid = credential.user!.uid;
      final batch = _firestore.batch();

      // 2a. Buat family doc (autoId)
      final familyRef = _firestore.collection(FirestorePaths.families).doc();
      batch.set(familyRef, {
        'name': 'Keluarga',
        'createdBy': uid,
        // Kakak yang membuat keluarga tetap sibling; ia hanya boleh
        // mengundang orang tua sampai orang tua pertama bergabung.
        'needsParent': role == MemberRole.sibling,
        'isActive': true,
        'createdAt': FieldValue.serverTimestamp(), // ServerTimestamp
      });

      // 2b. Buat member doc sesuai profil pilihan pembuat
      final memberId = _uuid.v4();
      final memberRef = familyRef
          .collection(FirestorePaths.members)
          .doc(memberId);
      batch.set(memberRef, {
        'name': name,
        'label': name,
        'access': (role == MemberRole.parent
                ? AccessLevel.admin
                : AccessLevel.member)
            .name,
        'role': role.name,
        'color': name.trim().toLowerCase() == 'mama'
            ? DefaultColors.mama
            : role == MemberRole.parent
            ? DefaultColors.parent
            : DefaultColors.sibling,
        'userId': uid,
        'openingBalance': 0,
        'isActive': true,
        'createdAt': FieldValue.serverTimestamp(), // ServerTimestamp
      });

      // 2c. Buat user doc
      final userRef = _firestore.collection(FirestorePaths.users).doc(uid);
      batch.set(userRef, {
        'name': name,
        'email': email,
        'familyId': familyRef.id,
        'role': (role == MemberRole.parent
                ? UserRole.parent
                : UserRole.sibling)
            .name,
        'access': (role == MemberRole.parent
                ? AccessLevel.admin
                : AccessLevel.member)
            .name,
        'memberId': memberId,
        'createdAt': FieldValue.serverTimestamp(), // ServerTimestamp
      });

      // 2d. Profil Adek tanpa akun, bila diminta.
      if (addAdek) {
        batch.set(familyRef.collection(FirestorePaths.members).doc(_uuid.v4()), {
          'name': 'Adek',
          'label': 'Adek',
          'access': AccessLevel.child.name,
          'role': MemberRole.child.name,
          'color': DefaultColors.child,
          'userId': null,
          'openingBalance': 0,
          'isActive': true,
          'createdAt': FieldValue.serverTimestamp(),
        });
      }

      await batch.commit();

      // Kategori bawaan dibuat setelah user doc tersimpan: rules kategori
      // mensyaratkan user sudah anggota keluarga, jadi tidak bisa satu
      // batch dengan pembuatan keluarga. Gagal seeding tidak membatalkan
      // akun; keluarga bisa membuatnya dari menu Kelola Kategori.
      for (var attempt = 0; attempt < 2; attempt++) {
        try {
          await CategoryService().seedSystemCategories(familyRef.id);
          break;
        } catch (e) {
          developer.log('Seeding kategori bawaan gagal: $e', name: 'DuitKita');
        }
      }
    } catch (e) {
      // Rollback: hapus Firebase Auth user agar tidak ada orphan account
      try {
        await credential.user!.delete();
      } catch (rollbackError) {
        developer.log('Rollback akun gagal: $rollbackError', name: 'DuitKita');
      }
      throw const AuthException(
        'Gagal membuat data keluarga. Silakan coba lagi.',
      );
    }

    return credential;
  }

  // ─── Register untuk gabung via kode ──────────────
  /// Buat akun saja, tanpa keluarga. AuthGate lalu mengarahkan ke
  /// layar kode undangan; peran ditentukan undangan, bukan pendaftar.
  Future<UserCredential> registerJoiner({
    required String name,
    required String email,
    required String password,
  }) async {
    UserCredential credential;
    try {
      credential = await _auth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );
    } on FirebaseAuthException catch (e) {
      throw AuthException(mapAuthCodeToMessage(e.code));
    } catch (e) {
      throw AuthException('Gagal membuat akun: $e');
    }
    try {
      await _firestore.collection(FirestorePaths.users).doc(credential.user!.uid).set({
        'name': name,
        'email': email,
        'createdAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      try {
        await credential.user!.delete();
      } catch (rollbackError) {
        developer.log('Rollback akun gagal: $rollbackError', name: 'DuitKita');
      }
      throw const AuthException('Gagal membuat akun. Silakan coba lagi.');
    }
    return credential;
  }

  // ─── Login ───────────────────────────────────────
  Future<UserCredential> login({
    required String email,
    required String password,
  }) async {
    try {
      return await _auth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );
    } on FirebaseAuthException catch (e) {
      throw AuthException(mapAuthCodeToMessage(e.code));
    } catch (e) {
      throw AuthException('Gagal login: $e');
    }
  }

  // ─── Lupa kata sandi ─────────────────────────────
  /// Kirim email atur ulang kata sandi. Email yang tidak terdaftar
  /// disamarkan sebagai sukses agar tidak membocorkan siapa punya akun.
  Future<void> sendPasswordReset(String email) async {
    try {
      await _auth.sendPasswordResetEmail(email: email.trim());
    } on FirebaseAuthException catch (e) {
      final message = passwordResetErrorMessage(e.code);
      if (message != null) throw AuthException(message);
    } catch (e) {
      throw const AuthException(
        'Email atur ulang belum bisa dikirim. Coba lagi sebentar.',
      );
    }
  }

  /// Ganti nama akun sendiri (dokumen users milik sendiri; rules
  /// mengizinkan). Kembali true bila tersinkron, false bila offline.
  Future<bool> updateOwnName(String name) async {
    final uid = getRequiredUid();
    try {
      return await waitWriteAck(
        _firestore.collection(FirestorePaths.users).doc(uid).update({
          'name': name.trim(),
        }),
      );
    } on FirebaseException catch (e) {
      throw AuthException(
        friendlyErrorMessage(e, fallback: 'Gagal menyimpan. Coba lagi.'),
      );
    }
  }

  // ─── Logout ──────────────────────────────────────
  Future<void> logout() async {
    try {
      await _auth.signOut();
    } catch (e) {
      throw AuthException('Gagal logout: $e');
    }
  }

  // ─── User Doc Stream ────────────────────────────
  Stream<Map<String, dynamic>?> userDocStream(String uid) {
    return _firestore.collection(FirestorePaths.users).doc(uid).snapshots().map(
      (doc) {
        if (!doc.exists) return null;
        return {'uid': doc.id, ...doc.data()!};
      },
    );
  }
}
