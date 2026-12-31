# PRD — DuitKita Versi 1

Keputusan produk disepakati Arkan pada 23 Desember 2026; hak catat
sempit (semua peran hanya diri sendiri + child, transfer dari diri
sendiri) diputuskan 25 Desember 2026 untuk versi 1.1.0, bersama tur
fitur dan saldo awal per jenis uang (Tunai/E-wallet/Bank). Versi
1.1.1 mengganti tur halaman menjadi tur sorot di layar asli (tombol
catat, form pengeluaran/pemasukan, transfer, Riwayat, Laporan,
Keluarga, contoh chat WhatsApp, lalu halaman isi saldo asli; tanpa
menyuruh mencoba). Bot WhatsApp template pintar kata kunci tanpa AI
(saldo, ringkasan, transaksi terakhir, cara catat/transfer, saldo
awal, tur, bantuan) menjawab dari data asli; lapisan AI Gemini ada di
kode tetapi belum hidup karena wilayah IP VPS ditolak dan Arkan
memilih tidak billing dulu. Mencatat tetap parser + konfirmasi YA.
Versi 1.2.0 menambah pendaftaran mandiri bot multi-keluarga: keluarga
baru membuat keluarganya di aplikasi, membuat kode di Keluarga > Bot
WhatsApp, mengirim "daftar KODE" ke nomor bot yang sama, dan bot
melayaninya dengan data keluarganya sendiri; isolasi antar-keluarga
ditegakkan rules dan indeks global by-id di bot. Versi 1.2.1
memperbaiki bug 1.2.0: pencarian pengirim/kode memakai query grup
koleksi yang butuh index console sehingga bot asli error; sekarang
bot membaca indeks global waPhoneIndex/waLinkCodeIndex langsung
by-id, dengan allowlist env sebagai cadangan keluarga lama.
Versi 1.2.3 menambah pilihan nomor bot sendiri: selain nomor bot
disediakan (bersama, daftar pakai kode), keluarga bisa menghubungkan
nomor WhatsApp khusus bot miliknya sendiri dengan memindai QR di
aplikasi. Hanya orang tua yang menghubungkan/memutuskan, Kakak hanya
melihat status. Bot nomor sendiri hanya melayani anggota keluarga
pemiliknya yang nomornya sudah terdaftar; pendaftaran nomor anggota
tetap lewat nomor bersama. Nomor khusus bot, bukan nomor pribadi.
Dokumen ini adalah
sumber kebenaran kebutuhan produk; perubahan keputusan dicatat di sini.

## 1. Tujuan

Aplikasi pencatatan keuangan keluarga untuk Papa, Mama, Arkan, dan Adek
(kelas 4 SD). Versi 1 menyelesaikan sistem keuangannya sampai jadi dan
dipakai keluarga. Pencatatan lewat WhatsApp adalah fase 2.

## 2. Pengguna dan Hak Akses

| Aksi | Papa/Mama (`parent`) | Arkan (`sibling`) | Adek (`child`) |
|---|---|---|---|
| Lihat semua transaksi keluarga | Ya | Ya | Tidak login |
| Catat untuk diri sendiri | Ya | Ya | Dicatat orang lain |
| Catat untuk Adek | Ya | Ya | — |
| Catat untuk anggota dewasa lain | Tidak | Tidak | — |
| Ubah/hapus transaksi | Milik sendiri + Adek | Milik sendiri + Adek | — |
| Transfer | Dari diri sendiri ke siapa pun | Dari diri sendiri ke siapa pun | — |
| Ubah saldo awal | Diri sendiri + Adek | Diri sendiri + Adek | — |
| Kelola anggota & kode undangan | Ya | Profil anak saja; kode undangan tidak | — |
| Kelola kategori | Ya | Ya | — |

Tidak ada konsep transaksi pribadi. Nama anggota ditampilkan dengan
panggilan: Papa, Mama, Kakak, Adek.

## 3. Akun dan Keluarga

- Register/login email + password (Firebase Auth).
- Papa atau Mama membuat keluarga; Arkan gabung lewat kode undangan
  sebagai `sibling`; profil Adek ditambahkan tanpa akun.
- Kode undangan punya masa berlaku dan sekali pakai.
- Saldo awal per anggota bersifat opsional, dicatat sebagai titik mulai
  dan bukan pemasukan bulan itu.

## 4. Transaksi

Tiga jenis: pemasukan (`income`), pengeluaran (`expense`), transfer
antaranggota (`transfer`). Transfer, misalnya uang saku Papa ke Adek,
tidak dihitung sebagai pemasukan/pengeluaran keluarga agar total tidak
dobel, tetapi saldo per anggota tetap berubah.

Setiap transaksi mencatat pemilik (`forMemberId`) dan pencatat
(`createdBy`) secara terpisah, judul, nominal rupiah, kategori, tanggal,
catatan opsional, sumber dana opsional (Tunai/E-wallet/Bank), dan asal
pencatatan. Transfer mencatat pengirim dan penerima, tanpa kategori.

Aksi: tambah, lihat detail, ubah, hapus dengan konfirmasi. Riwayat
lengkap mendukung cari kata dan filter anggota/kategori/jenis/tanggal.

## 5. Kategori

Dua lapis: kategori bawaan sistem dibuat otomatis saat keluarga dibuat,
dan keluarga bisa menambah kategori custom bila belum ada di menu.

- Pengeluaran: Belanja dapur, Makan & jajan, Transport, Sekolah,
  Tagihan, Kesehatan, Lainnya.
- Pemasukan: Gaji, Uang saku, Pemberian, Lainnya.

Kategori bawaan dan kategori yang sudah dipakai transaksi diarsipkan/
disembunyikan, bukan dihapus permanen, agar laporan lama tidak rusak;
kategori terarsip bisa dipulihkan. Hanya kategori buatan keluarga yang
belum pernah dipakai yang dihapus permanen.

## 6. Ringkasan dan Laporan

- Dashboard: total saldo keluarga dan card saldo per anggota.
- Halaman anggota: saldo anggota dan ringkasan per bulan.
- Laporan grafik per periode: pemasukan vs pengeluaran per anggota, pie
  pengeluaran per kategori, pie pemasukan per kategori, daftar anggota
  terurut pengeluaran terbesar.

## 7. Kebutuhan Non-Fungsional

- Catat offline wajib bisa; sinkron otomatis saat online, dengan tanda
  "belum tersinkron" dan tanpa transaksi dobel.
- Ramah Papa/Mama: huruf dan tombol besar, bahasa sederhana.
- Ekspor CSV agar keluarga tidak terkunci di aplikasi.
- Data terisolasi per keluarga lewat Firestore Rules.

## 8. Di Luar Versi 1

WhatsApp/bot (fase 2), transaksi berulang dan pengingat, anggaran per
kategori, transaksi pribadi.
Versi 1.3.0 membuat peran anggota bebas: nama tampil, label hubungan bebas (Papa, Kakak, Suami, Anak kos, dan lain-lain), dan hak akses terpisah (pengelola keluarga, anggota, profil anak tanpa akun). Jumlah anggota tidak dibatasi pola Papa/Mama/Kakak/Adek; boleh banyak kakak, banyak adek, dan anggota lain. Profil anak yang sudah besar bisa naik menjadi anggota berakun lewat kode khusus profilnya tanpa kehilangan saldo dan riwayat, dan bisa dikembalikan menjadi profil anak. Pengelola bisa menghapus profil yang belum punya catatan, atau menonaktifkan anggota yang sudah punya riwayat (nama dan saldo historis tetap, bot dicabut, akun dilepas). Aturan catat sempit tetap: hanya diri sendiri dan profil anak; transfer dari diri sendiri ke siapa pun.
 Versi 1.3.1 memperbaiki kategori bawaan yang kadang gagal dihapus (sekarang jujur disembunyikan/diarsipkan dan bisa dipulihkan; bot juga tidak memakai kategori terarsip) dan memberi anggota biasa hak menambah serta menghapus/menonaktifkan profil anak saja, tanpa hak atas anggota dewasa/admin atau kode klaim.
