# Arsitektur DuitKita

## Tech Stack

- **Aplikasi**: Flutter (Dart), target utama Android. Platform lain dari
  template tidak difokuskan.
- **State management**: Riverpod (`flutter_riverpod`).
- **Autentikasi**: Firebase Auth, email + password.
- **Database**: Cloud Firestore.
- **Grafik**: `fl_chart`.
- **Format**: `intl` untuk Rupiah dan tanggal bahasa Indonesia.
- **ID unik**: `uuid`.

## Offline

Mencatat wajib bisa tanpa internet. Firestore di Android menyimpan data
lokal dan menyinkronkan sendiri saat online lagi. Aplikasi menampilkan
tanda "belum tersinkron" pada data yang belum terkirim, dan pengujian
harus memastikan transaksi offline tidak menjadi dobel setelah sinkron.

## Lingkungan Firebase

Satu proyek Firebase untuk uji dan asli (keputusan 23 Desember 2026)
supaya tes bisa langsung cepat tanpa konfigurasi tambahan. Pengamannya:
pengujian memakai keluarga uji terpisah di dalam proyek yang sama dengan
data uji bertanda jelas, dan perubahan Firestore Rules dilakukan
hati-hati karena langsung berlaku ke data asli.

Proyek: `flutter-firebase-app-cd11b`, milik akun pemilik repo.

## Repositori dan Cara Kerja

GitHub private `arkanisa-cloud/DuitKita`. Hasil build malam di-push ke
branch `dev-nuri` dengan commit rapi; pemilik repo pull dan mencoba tiap
pagi, lalu menjawab lanjut/revisi/stop. Branch `main` hanya berubah
setelah pemilik menyetujui.

## Fase 2

Backend bot WhatsApp adalah layanan terpisah yang menulis ke Firestore
memakai service account berizin terbatas. Rancangannya ada di
`FASE-2-WHATSAPP.md` dan baru dibangun setelah sistem keuangan jadi.
