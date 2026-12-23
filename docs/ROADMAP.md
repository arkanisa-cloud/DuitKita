# Roadmap DuitKita

## Cara Kerja

Satu milestone kecil per malam saat pemilik offline, commit rapi di
branch `dev-nuri`, laporan siap sebelum pemilik membuka laptop: apa yang
berubah, cara mencoba, yang terverifikasi dan belum, pilihan
lanjut/revisi/stop. Tanpa konfirmasi pagi, malam berikutnya tidak lanjut
ke milestone baru.

## Milestone Versi 1 (Sistem Keuangan)

1. Titik awal bersih + kategori sistem otomatis saat keluarga dibuat +
   rapikan peringatan analisis.
2. Detail, ubah, hapus transaksi.
3. Riwayat lengkap: cari dan filter.
4. Laporan per anggota + pie pemasukan + pilihan periode.
5. Transfer antaranggota + sumber dana + saldo awal per anggota.
6. Tampilan: dashboard saldo total keluarga + card per anggota, halaman
   anggota, navigasi 4 tab, form transaksi baru. (Mungkin 2 malam.)
7. Uji menyeluruh alur keluarga: buat keluarga, undang anggota, catat
   untuk Adek, transfer, laporan, catat offline lalu sinkron.
8. Pengetatan Firestore Rules (termasuk kode undangan) + ekspor CSV.
9. APK rilis + panduan singkat untuk Papa/Mama + uji di HP keluarga.
10. Cadangan revisi dari masukan keluarga.

Target: sekitar 10 malam kerja, selesai awal Januari 2027. Revisi bisa
menggesernya.

## Fase 2

Setelah sistem keuangan jadi sepenuhnya: pencatatan lewat WhatsApp.
Lihat `FASE-2-WHATSAPP.md`.

## Nanti

Transaksi berulang dan pengingat, anggaran bulanan per kategori.
