# Keamanan dan Privasi

Data keuangan keluarga adalah data sensitif. Akses dibuat seminimal
mungkin.

## Firestore Rules

- Data terisolasi per keluarga: hanya anggota keluarga itu yang bisa
  membaca dan menulis datanya.
- Hak catat/ubah sama untuk semua peran (25 Des 2026): hanya untuk
  dirinya dan anggota `child`, termasuk `parent`. Transfer hanya dari
  diri sendiri; saldo awal hanya diri sendiri dan `child`; nama/warna
  anggota dan kode undangan tetap `parent`. Semua anggota login boleh
  melihat semua transaksi keluarga. Tidak ada transaksi pribadi.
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

## Bot WhatsApp Multi-Keluarga

- Kode daftar bot hanya tersimpan sebagai hash SHA-256, berlaku
  maks 1 hari, sekali pakai; percobaan salah dibatasi per nomor dan
  jawaban gagal generik. Orang tua membuat kode/cabut untuk semua
  anggota dewasa, Kakak hanya dirinya, child tidak punya bot.
- Bot mencari pengirim di indeks global waPhoneIndex/{hash nomor}
  dan kode di waLinkCodeIndex/{hash kode}, dibaca langsung by-id,
  lalu hanya membaca/menulis keluarga pengirim itu dan memeriksa
  status waLinks keluarga itu sebagai kebenaran terakhir. Indeks
  global tidak bisa dibaca/didaftar user biasa (Firestore Rules);
  aplikasi hanya menulis indeks kode keluarganya dan menandai
  indeks nomor revoked saat mencabut. Query grup koleksi equality
  tidak dipakai: butuh index console dan pernah membuat bot error
  di 1.2.0.
- Nomor yang dicabut ditandai revoked dan tidak hidup lagi dari
  allowlist env lama.
- Bot nomor sendiri: sesi Baileys per keluarga di folder auth
  terpisah izin ketat di server kami. QR pairing adalah kredensial
  sesi: hanya diterbitkan saat orang tua keluarga itu meminta,
  hanya terbaca anggota keluarga itu (waBotPrivate), kedaluwarsa
  60 detik, dihapus sesudah terhubung/gagal, tidak pernah di-log.
  Permintaan hubungkan/putuskan hanya orang tua (waBotRequests).
  Bot pribadi hanya melayani waLinks keluarga pemiliknya, perintah
  daftar kode tidak berlaku di sana, dan memutuskan menghapus sesi.
  Batas privasi jujur: sesi tetap jalan di server kami, jadi ini
  lebih terisolasi dari nomor bersama, bukan bot di perangkat
  keluarga sendiri.

## Batas Persetujuan

Tanpa persetujuan eksplisit pemilik: tidak deploy, tidak menghubungi
anggota keluarga, tidak memakai nomor WhatsApp asli, tidak mengeluarkan
biaya, tidak menghapus data.
Peran bebas 1.3.0: hak ditentukan field access (admin/member/child), bukan nama atau label. Data lama termigrasi dari role (parent menjadi admin, sibling menjadi member, child tetap child) saat dibaca aplikasi/bot dan diisi bot saat start. Anggota tidak bisa menaikkan haknya sendiri; hanya pengelola keluarga yang menambah/mengundang/menghapus anggota dewasa atau pengelola, membuat kode klaim profil anak, dan melepas akun anggota yang dihapus. Sejak 1.3.1 anggota biasa boleh menambah dan menghapus/menonaktifkan profil anak saja; rules menolak profil dewasa/admin dan kode klaim dari anggota biasa. Kategori bawaan tidak bisa dihapus permanen atau diubah penandanya; ia hanya diarsipkan/dipulihkan. Kode klaim terikat satu profil, sekali pakai, kedaluwarsa 3 hari. Pengelola terakhir dan diri sendiri tidak bisa dihapus dari aplikasi.
