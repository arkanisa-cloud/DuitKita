# Fase 2 — Pencatatan Lewat WhatsApp

Keputusan 23 Desember 2026: sistem keuangan diselesaikan dulu
sepenuhnya; urusan WhatsApp dan bot dibahas dan dibangun setelahnya.
Dokumen ini menyimpan rancangannya agar tidak hilang.

## Alur Utama

1. Nomor pengirim dikenali dari allowlist nomor keluarga dan dipetakan ke
   profil anggota. Nomor tidak dikenal diabaikan tanpa balasan.
2. Pesan bebas diparse, contoh: "belanja sayur 75 ribu",
   "jajan adek 10rb", "papa terima gaji 5 juta",
   "kasih adek uang saku 20 ribu" (transfer).
3. Bot membalas draf terstruktur — jenis, anggota pemilik, kategori,
   nominal, tanggal — dan menunggu konfirmasi. Balas "iya" untuk simpan,
   atau koreksi seperti "kategorinya transport" / "nominalnya 80 ribu".
4. Ambigu: bot bertanya, tidak menebak diam-diam.
5. Draf tidak dikonfirmasi dalam batas waktu kedaluwarsa, tidak tersimpan.

## Yang Diputuskan di Fase 2

- Parser aturan (rule-based), dibantu AI/LLM, atau campuran.
- Perintah selain catat: ringkasan bulan ini, transaksi terakhir,
  hapus/ubah terakhir, bantuan.
- Gateway dan nomor: tidak resmi, WhatsApp Cloud API resmi, atau
  pihak ketiga — termasuk biaya dan risiko nomor diblokir.
- Hosting backend bot dan batas biaya per bulan.

Uji pertama hanya dengan nomor pemilik sendiri; Papa/Mama dilibatkan
setelah alurnya terbukti dan pemilik menyetujui.
