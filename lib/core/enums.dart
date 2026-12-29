/// Hak akses berbasis kemampuan, terpisah dari nama dan label
/// hubungan: admin mengelola keluarga, member mencatat untuk
/// dirinya dan profil anak, child profil tanpa akun.
enum AccessLevel { admin, member, child }

extension AccessLevelX on AccessLevel {
  /// Role lama yang tetap ditulis untuk kompatibilitas aplikasi/bot lama.
  MemberRole get legacyRole => switch (this) {
    AccessLevel.admin => MemberRole.parent,
    AccessLevel.member => MemberRole.sibling,
    AccessLevel.child => MemberRole.child,
  };

  String get humanLabel => switch (this) {
    AccessLevel.admin => 'Pengelola keluarga',
    AccessLevel.member => 'Anggota',
    AccessLevel.child => 'Profil anak (tanpa akun)',
  };
}

AccessLevel accessFromData(String? access, String? legacyRole) {
  for (final value in AccessLevel.values) {
    if (value.name == access) return value;
  }
  return switch (legacyRole) {
    'parent' => AccessLevel.admin,
    'child' => AccessLevel.child,
    _ => AccessLevel.member,
  };
}

/// Role yang dapat dimiliki oleh user (parent / sibling).
enum UserRole { parent, sibling }

/// Role yang dapat dimiliki oleh member dalam family (parent / sibling / child).
enum MemberRole { parent, sibling, child }

/// Tipe transaksi (income / expense / transfer). Kategori hanya memakai
/// income dan expense; transfer tidak berkategori.
enum TransactionType { income, expense, transfer }
