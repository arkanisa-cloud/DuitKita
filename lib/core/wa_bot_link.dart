import 'package:url_launcher/url_launcher.dart';

/// Nomor bot WhatsApp DuitKita, satu untuk semua keluarga.
const waBotNumber = '6285157443676';
const waBotNumberDisplay = '0851-5744-3676';

/// Tautan chat bot, dengan teks terisi bila [text] diberikan.
Uri waBotUri([String? text]) => Uri.https(
  'wa.me',
  '/$waBotNumber',
  text == null || text.isEmpty ? null : {'text': text},
);

/// Membuka chat bot di WhatsApp. Mengembalikan false bila WhatsApp
/// tidak terpasang atau tautan gagal dibuka, supaya pemanggil bisa
/// menawarkan jalan salin manual.
Future<bool> openWaBotChat([String? text]) async {
  try {
    return await launchUrl(
      waBotUri(text),
      mode: LaunchMode.externalApplication,
    );
  } catch (_) {
    return false;
  }
}
