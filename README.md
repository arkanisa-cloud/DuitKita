# DuitKita

Aplikasi pencatatan keuangan keluarga untuk Papa, Mama, Arkan, dan Adek.
Mencatat pemasukan, pengeluaran, dan transfer antaranggota jadi cepat dan
mudah, lalu ringkasannya terlihat jelas per anggota dan per kategori.

> Status: pengembangan versi 1 — fokus menyelesaikan sistem keuangan.
> Pencatatan lewat WhatsApp adalah fase 2, setelah sistem keuangan jadi
> sepenuhnya. Keputusan produk disepakati 23 Desember 2026.

## Tech Stack

| Bagian | Teknologi |
|---|---|
| Aplikasi | Flutter (Dart), target utama Android |
| State management | Riverpod (`flutter_riverpod`) |
| Autentikasi | Firebase Auth (email + password) |
| Database | Cloud Firestore (offline-first, sinkron otomatis) |
| Grafik | `fl_chart` |
| Format mata uang & tanggal | `intl` (Rupiah, bahasa Indonesia) |
| ID unik | `uuid` |
| Repositori | GitHub private `arkanisa-cloud/DuitKita` |

Dependensi utama di `pubspec.yaml`: `firebase_core`, `firebase_auth`,
`cloud_firestore`, `flutter_riverpod`, `fl_chart`, `intl`, `uuid`,
`cupertino_icons`.

## PRD Ringkas (Product Requirements)

### Masalah
Mencatat keuangan keluarga gagal bukan karena fiturnya kurang, tetapi
karena membuka aplikasi untuk setiap transaksi kecil terasa merepotkan,
dan ringkasannya tidak terlihat per anggota.

### Pengguna
- **Papa dan Mama** (`parent`): membuat keluarga, mengelola anggota dan
  kategori; mencatat/mengubah hanya untuk dirinya dan Adek.
- **Arkan** (`sibling`): mencatat/mengubah transaksi untuk dirinya dan
  Adek; boleh melihat semua transaksi keluarga. Transfer untuk semua
  peran hanya dari diri sendiri.
- **Adek** (`child`, kelas 4 SD): profil tanpa akun, transaksinya dicatat
  anggota lain.
- Nama ditampilkan dengan panggilan: Papa, Mama, Kakak, Adek.

### Kebutuhan utama versi 1
1. Login/register, buat keluarga, gabung dengan kode undangan.
2. Transaksi pemasukan, pengeluaran, dan transfer antaranggota.
   Transfer tidak dihitung sebagai pemasukan/pengeluaran keluarga.
3. Pemilik transaksi dan pencatat dibedakan (`forMemberId` + `createdBy`)
   karena anggota bisa mencatat untuk anggota lain.
4. Saldo awal per anggota, dicatat sebagai titik mulai dan bukan
   pemasukan bulan itu.
5. Kategori dua lapis: bawaan sistem yang dibuat otomatis saat keluarga
   dibuat, plus kategori custom bila belum ada di menu.
6. Sumber dana opsional: Tunai, E-wallet, Bank.
7. Dashboard: saldo besar adalah total saldo keluarga, di bawahnya card
   saldo per anggota. Halaman anggota: saldo anggota itu dan ringkasan
   per bulannya.
8. Riwayat transaksi lengkap dengan pencarian dan filter, detail,
   ubah, dan hapus transaksi.
9. Laporan grafik: pemasukan vs pengeluaran per anggota, pie pengeluaran
   dan pemasukan per kategori, daftar pengeluaran terbesar.
10. Catat offline wajib bisa; data tersinkron sendiri saat online lagi.
11. Ekspor CSV, pengetatan Firestore Rules, APK rilis, panduan keluarga.

### Di luar versi 1
- Pencatatan lewat WhatsApp dan bot (fase 2).
- Transaksi berulang dan pengingat.
- Anggaran bulanan per kategori.
- Transaksi pribadi (semua anggota login boleh melihat semua transaksi).

### Prinsip produk
- Papa/Mama harus merasa mudah: huruf dan tombol besar, bahasa sederhana,
  placeholder pendek, tanpa istilah teknis di layar.
- Warna utama biru seperti BRI; warna tiap anggota konsisten di semua
  layar dan grafik.
- Aplikasi tidak menebak diam-diam; data ambigu selalu ditanyakan.
- Data keuangan keluarga adalah data sensitif: akses seminimal mungkin.

## Dokumentasi

Dokumentasi dipisah berdasarkan fungsi di folder `docs/`:

- [`docs/PRD.md`](docs/PRD.md) — kebutuhan produk lengkap: pengguna,
  hak akses, fitur, dan ruang lingkup.
- [`docs/TAMPILAN.md`](docs/TAMPILAN.md) — navigasi, dashboard, halaman
  anggota, form transaksi, dan prinsip visual.
- [`docs/ARSITEKTUR.md`](docs/ARSITEKTUR.md) — arsitektur aplikasi,
  offline, dan lingkungan Firebase.
- [`docs/MODEL-DATA.md`](docs/MODEL-DATA.md) — struktur koleksi Firestore.
- [`docs/KEAMANAN.md`](docs/KEAMANAN.md) — Firestore Rules, hak akses,
  dan pengelolaan rahasia.
- [`docs/ROADMAP.md`](docs/ROADMAP.md) — rencana milestone dan cara kerja.
- [`docs/FASE-2-WHATSAPP.md`](docs/FASE-2-WHATSAPP.md) — rancangan
  pencatatan lewat WhatsApp untuk fase berikutnya.

## Menjalankan Aplikasi

```bash
flutter pub get
flutter run
```

Konfigurasi Firebase memakai proyek milik pemilik repo
(`flutter-firebase-app-cd11b`). Jangan pernah memasukkan kunci service
account atau rahasia lain ke repositori.
