# Rencana Fase 2 — Catat lewat WhatsApp (belum dibangun)

Disusun 24 Desember 2026 (paket Malam 8). Dokumen ini rencana untuk
dibahas bersama Arkan; tidak ada yang dibangun, tidak ada nomor atau
gateway yang dipakai, dan tidak ada biaya yang dikeluarkan.

## Tujuan

Papa/Mama cukup mengirim pesan WhatsApp seperti
"belanja dapur 50rb" atau "gaji masuk 8,5jt" dan transaksi tercatat
di DuitKita, dengan konfirmasi balasan. Aplikasi tetap sumber
kebenaran; WhatsApp hanya pintu masuk tambahan.

## Pilihan jalur (perlu keputusan Arkan)

1. **WhatsApp Cloud API resmi (Meta)**: nomor khusus, webhook ke
   backend kecil, gratis untuk percakapan layanan dalam batas tertentu,
   tetapi perlu verifikasi bisnis dan template pesan.
2. **Gateway pihak ketiga**: cepat dipasang, ada biaya langganan,
   nomor bisa diblokir bila melanggar ketentuan.
3. **Bot di nomor pribadi**: paling rapuh dan berisiko nomor keluarga
   diblokir; tidak disarankan.

Rekomendasi awal: jalur resmi, setelah versi 1 benar-benar dipakai
keluarga beberapa minggu dan kebutuhan pesannya jelas.

## Rancangan alur

1. Pengirim dikenali dari nomor HP yang didaftarkan orang tua di
   aplikasi (nomor tidak dikenal ditolak).
2. Parser membaca nominal (50rb, 50.000, 8,5jt), jenis
   (masuk/keluar), kategori dari kata kunci, dan untuk siapa
   ("untuk adek"). Bila ragu, bot bertanya, tidak menebak diam-diam.
3. Bot membalas ringkasan dan meminta konfirmasi "ya" sebelum simpan,
   atau menyimpan langsung dengan perintah "batal" — keputusan produk
   untuk dibahas.
4. Transaksi hasil WhatsApp ditandai sumbernya dan tetap tunduk pada
   hak peran yang sama: Kakak tidak bisa mencatat untuk Papa/Mama
   lewat WhatsApp juga.
5. Backend menulis ke Firestore dengan service account terbatas,
   bukan membuka rules untuk publik.

## Yang harus diputuskan sebelum membangun

- Nomor siapa yang dipakai dan siapa membayar bila ada biaya.
- Bahasa perintah yang paling mudah untuk Papa/Mama (uji kalimat asli
  mereka, bukan tebakan).
- Konfirmasi dulu atau simpan langsung.
- Di mana backend berjalan (biaya dan perawatan).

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
