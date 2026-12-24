import 'dart:async';

/// Tunggu pengakuan server untuk satu tulisan Firestore, tapi tidak
/// selamanya. Firestore menyimpan tulisan di cache lokal lebih dulu dan
/// mengantrekannya saat offline; Future-nya baru selesai setelah server
/// mengakui. Tanpa batas ini, form akan berputar terus dalam mode
/// pesawat padahal catatan sudah aman di HP.
///
/// Kembali `true` bila server mengakui dalam [grace] (tersinkron),
/// `false` bila belum (tersimpan lokal, akan terkirim sendiri saat ada
/// internet). Error yang datang dalam masa tunggu dilempar apa adanya;
/// error sesudahnya tidak bisa lagi ditampilkan ke pengguna, jadi
/// ditelan di sini agar tidak jadi error tak tertangani — tulisan yang
/// ditolak server akan hilang dari snapshot berikutnya.
Future<bool> waitWriteAck(
  Future<void> write, {
  Duration grace = const Duration(milliseconds: 2500),
}) async {
  var settled = false;
  final completer = Completer<bool>();
  write.then(
    (_) {
      settled = true;
      if (!completer.isCompleted) completer.complete(true);
    },
    onError: (Object e, StackTrace st) {
      if (!settled && !completer.isCompleted) {
        completer.completeError(e, st);
      }
      settled = true;
    },
  );
  return completer.future.timeout(
    grace,
    onTimeout: () {
      settled = true;
      return false;
    },
  );
}

/// Pesan simpan yang jujur soal status sinkron.
String savedSyncMessage({required bool synced, required String syncedText}) =>
    synced
    ? syncedText
    : 'Tersimpan di HP ini. Akan tersinkron sendiri saat ada internet.';
