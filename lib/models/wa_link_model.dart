import 'package:cloud_firestore/cloud_firestore.dart';

/// Tautan nomor WhatsApp ke profil anggota dewasa, dibuat bot saat
/// anggota mengirim "daftar KODE". Dokumennya families/{id}/waLinks/{memberId}.
class WaLinkModel {
  final String memberId;
  final String phone; // format internasional 628...
  final bool revoked;
  final DateTime? linkedAt;

  const WaLinkModel({
    required this.memberId,
    required this.phone,
    this.revoked = false,
    this.linkedAt,
  });

  bool get isLinked => phone.isNotEmpty && !revoked;

  /// Nomor tersamar untuk ditampilkan: 0812••••7890.
  String get maskedPhone {
    var digits = phone.replaceAll(RegExp(r'\D'), '');
    if (digits.startsWith('62')) digits = '0${digits.substring(2)}';
    if (digits.length <= 8) return digits;
    return '${digits.substring(0, 4)}••••'
        '${digits.substring(digits.length - 4)}';
  }

  factory WaLinkModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    return WaLinkModel(
      memberId: doc.id,
      phone: data['phone'] as String? ?? '',
      revoked: data['revoked'] as bool? ?? false,
      linkedAt: (data['linkedAt'] as Timestamp?)?.toDate(),
    );
  }
}
