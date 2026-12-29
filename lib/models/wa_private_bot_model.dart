import 'package:cloud_firestore/cloud_firestore.dart';

/// Status bot nomor sendiri satu keluarga.
/// Dokumennya families/{id}/waBotPrivate/main, ditulis bot server:
/// status menunggu_qr/terhubung/putus, QR pairing (data URL PNG,
/// kedaluwarsa pendek), dan nomor tersamar sesudah terhubung.
class WaPrivateBotModel {
  final String status;
  final String? maskedPhone;
  final String? qrPng;
  final DateTime? qrExpiresAt;

  const WaPrivateBotModel({
    this.status = 'putus',
    this.maskedPhone,
    this.qrPng,
    this.qrExpiresAt,
  });

  bool get isConnected => status == 'terhubung';

  /// QR hanya ditampilkan selama belum kedaluwarsa.
  bool get hasFreshQr =>
      status == 'menunggu_qr' &&
      qrPng != null &&
      qrPng!.isNotEmpty &&
      (qrExpiresAt == null || qrExpiresAt!.isAfter(DateTime.now()));

  factory WaPrivateBotModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    return WaPrivateBotModel(
      status: data['status'] as String? ?? 'putus',
      maskedPhone: data['maskedPhone'] as String?,
      qrPng: data['qrPng'] as String?,
      qrExpiresAt: (data['qrExpiresAt'] as Timestamp?)?.toDate(),
    );
  }
}
