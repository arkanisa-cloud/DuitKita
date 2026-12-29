/// Firestore collection path constants.
class FirestorePaths {
  FirestorePaths._();

  static const String users = 'users';
  static const String families = 'families';
  static const String members = 'members';
  static const String transactions = 'transactions';
  static const String categories = 'categories';
  static const String invites = 'invites';
  static const String waLinkCodes = 'waLinkCodes';
  static const String waLinks = 'waLinks';

  // Indeks global by-id untuk bot (tanpa query grup koleksi yang
  // butuh index console): waLinkCodeIndex/{hash kode} dan
  // waPhoneIndex/{hash nomor}.
  static const String waLinkCodeIndex = 'waLinkCodeIndex';
  static const String waPhoneIndex = 'waPhoneIndex';

  // Bot nomor sendiri: status/QR di families/{id}/waBotPrivate/main,
  // permintaan pairing/putus top-level waBotRequests/{familyId}.
  static const String waBotPrivate = 'waBotPrivate';
  static const String waBotRequests = 'waBotRequests';
}

/// Default member colors for new members.
class DefaultColors {
  DefaultColors._();

  static const String parent = '#1D6FB8';
  static const String mama = '#B84A6B';
  static const String sibling = '#2E7D5B';
  static const String child = '#9C5E10';

  static const List<String> palette = [
    '#4CAF50', // Green
    '#2196F3', // Blue
    '#FF9800', // Orange
    '#E91E63', // Pink
    '#9C27B0', // Purple
    '#00BCD4', // Cyan
    '#FF5722', // Deep Orange
    '#607D8B', // Blue Grey
  ];
}
