/// Base exception class for all DuitKita domain exceptions.
class AppException implements Exception {
  final String message;
  const AppException(this.message);

  @override
  String toString() => message;
}

// ─── Auth Exceptions ──────────────────────────────
class AuthException extends AppException {
  const AuthException(super.message);
}

/// Maps FirebaseAuth error codes to user-friendly messages.
String mapAuthCodeToMessage(String code) {
  switch (code) {
    case 'email-already-in-use':
      return 'Email sudah terdaftar. Gunakan email lain.';
    case 'invalid-email':
      return 'Format email tidak valid.';
    case 'weak-password':
      return 'Password terlalu lemah. Minimal 6 karakter.';
    case 'user-not-found':
      return 'Akun tidak ditemukan.';
    case 'wrong-password':
      return 'Password salah.';
    case 'user-disabled':
      return 'Akun ini telah dinonaktifkan.';
    case 'too-many-requests':
      return 'Terlalu banyak percobaan. Coba lagi nanti.';
    case 'invalid-credential':
      return 'Email atau password salah.';
    default:
      return 'Terjadi kesalahan autentikasi. ($code)';
  }
}

// ─── Invite / Join Exceptions ────────────────────
class InvalidInviteFormatException extends AppException {
  const InvalidInviteFormatException()
      : super('Format invite tidak valid. Gunakan format: familyId:CODE');
}

class InviteNotFoundException extends AppException {
  const InviteNotFoundException()
      : super('Invite code tidak ditemukan.');
}

class InviteExpiredException extends AppException {
  const InviteExpiredException()
      : super('Invite code sudah expired.');
}

class InviteAlreadyUsedException extends AppException {
  const InviteAlreadyUsedException()
      : super('Invite code sudah digunakan.');
}

class AlreadyInFamilyException extends AppException {
  const AlreadyInFamilyException()
      : super('Kamu sudah bergabung dalam keluarga.');
}

// ─── Transaction Exceptions ─────────────────────
class TransactionException extends AppException {
  const TransactionException(super.message);
}

// ─── Category Exceptions ────────────────────────
class CategoryException extends AppException {
  const CategoryException(super.message);
}
