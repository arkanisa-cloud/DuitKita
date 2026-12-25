# Fase 2 — Catat lewat WhatsApp

Disusun 24 Desember 2026 (paket Malam 8) sebagai rencana. Keputusan
diambil Arkan 25 Desember 2026: **Baileys di VPS Arkan sendiri**,
bukan WhatsApp Cloud API resmi dan bukan gateway pihak ketiga
(termasuk gateway milik Papa, yang API-nya belum diketahui dan datanya
akan melewati akun orang lain). Alasan: gratis, cepat, skala keluarga,
dan datanya tetap di server sendiri; risikonya nomor bot bisa
dibatasi/diblokir WhatsApp, jadi wajib nomor khusus yang rela
dikorbankan.

## Status: fondasi dibangun 25 Desember 2026

Kode ada di folder `wa-bot/` (branch `dev-nuri`, belum merge `main`,
belum deploy ke mana pun):

- Satu layanan Node ESM kecil: Baileys + parser + tulis Firestore.
  Tanpa framework web, tanpa port publik.
- Parser murni (`wa-bot/src/parser.js`) + test `node:test`:
  nominal Indonesia (50rb, 50 ribu, 50.000, 8,5jt, 1,5 juta, 50000),
  jenis dari kata kunci dengan kata eksplisit masuk/keluar menang,
  kategori bawaan `sys-*` plus kategori custom keluarga dari namanya,
  target dari "untuk adek" atau nama anggota, bawaan pengirim.
  Bila nominal/kategori tidak jelas bot menjawab tidak paham,
  tidak menebak.
- Alur konfirmasi: bot membalas ringkasan, pengguna membalas YA untuk
  simpan atau BATAL untuk batal; draft kedaluwarsa 5 menit. Perintah
  `bantuan` tersedia.
- Allowlist nomor pengirim (`WA_NUMBERS` format
  `62812...:Papa,62813...:Mama,62814...:Kakak`); nomor tak dikenal,
  pesan grup, status, dan pesan dari bot sendiri diabaikan.
- Hak peran ditegakkan di server sama seperti aplikasi: Papa/Mama
  dirinya dan Adek saja, sama untuk semua peran.
- Transaksi ditulis lewat firebase-admin (service account terbatas)
  dengan field persis aplikasi, ditandai `source: "whatsapp"`,
  keterangan berisi teks pesan asli, dan id dokumen deterministik
  dari id pesan WhatsApp agar kiriman ulang tidak dobel.
- Pairing memakai kode pairing (`WA_BOT_NUMBER`), sesi tersimpan di
  folder auth. Dockerfile + docker-compose (tanpa ports, volume auth,
  kunci service account mount read-only) siap untuk VPS.
- Dilewati di versi ini: transfer antaranggota dan perintah saldo.

Belum terhubung ke WhatsApp maupun Firestore asli; itu menunggu
langkah Arkan di bawah.

## Yang masih menunggu Arkan sebelum bisa live

1. Nomor WhatsApp khusus DuitKita (rela risiko blokir) dan pairing
   kode dari log bot di HP nomor itu.
2. Kunci service account Firestore terbatas (Cloud Datastore User)
   ditaruh langsung di VPS sebagai `service-account.json` — tidak
   pernah lewat chat atau repo.
3. Keluarga asli dibuat di aplikasi (Arkan sebagai Kakak, Papa dan
   Mama gabung via kode undangan) agar `FAMILY_ID` bisa diisi.
4. Nomor pengirim Papa/Mama/Kakak untuk allowlist `WA_NUMBERS`.
5. Persetujuan deploy ke VPS Arkan (langkah terpisah; fondasi ini
   hanya di-push ke `dev-nuri`).

## Cadangan revisi versi 1 (dari sisa yang diketahui)

- Label kategori panjang terpotong satu baris di grid form.
- Chip filter riwayat bisa digeser; anggota terakhir sebagian terlihat.
- Layar daftar/gabung/profil/kategori belum diaudit visual seketat
  layar utama.
- Ekspor CSV di HP Android saat ini menyalin isi ke clipboard;
  bagikan berkas langsung bila keluarga membutuhkannya.
- APK rilis masih ditandatangani kunci debug (cukup untuk pasang
  manual di HP keluarga, bukan Play Store); buat keystore rilis
  sebelum penyebaran lebih luas.
- Temuan uji keluarga Jumat/Sabtu menjadi prioritas revisi pertama.
