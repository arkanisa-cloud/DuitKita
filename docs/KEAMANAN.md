# Keamanan dan Privasi

Data keuangan keluarga adalah data sensitif. Akses dibuat seminimal
mungkin.

## Firestore Rules

- Data terisolasi per keluarga: hanya anggota keluarga itu yang bisa
  membaca dan menulis datanya.
- Hak catat/ubah mengikuti peran: `parent` akses penuh; `sibling` hanya
  untuk dirinya dan anggota `child`; semua anggota login boleh melihat
  semua transaksi keluarga. Tidak ada transaksi pribadi.
- Kode undangan tidak boleh bisa dibaca bebas oleh semua user login
  (kondisi sekarang perlu diketatkan), masa berlaku pendek, sekali pakai.
- Karena proyek Firebase uji dan asli adalah proyek yang sama, perubahan
  rules diuji hati-hati dengan keluarga uji sebelum dianggap aman.

## Akses Pengembang

- Firebase tetap milik akun pemilik repo. Akses bantuan dibatasi khusus
  proyek DuitKita, bukan login Google penuh.
- Service account, bila dipakai untuk deploy rules/backend, berizin
  seminimal mungkin (bukan Owner/Firebase Admin penuh) dan kuncinya
  hanya disimpan sebagai secret server/GitHub Actions.
- Kunci service account, token gateway, dan rahasia lain tidak pernah
  masuk repositori atau chat.

## Batas Persetujuan

Tanpa persetujuan eksplisit pemilik: tidak deploy, tidak menghubungi
anggota keluarga, tidak memakai nomor WhatsApp asli, tidak mengeluarkan
biaya, tidak menghapus data.
