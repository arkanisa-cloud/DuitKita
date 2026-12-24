# DuitKita — To-Do Build Malam sampai Versi 1 Jadi

Disusun 23 Desember 2026 atas permintaan Arkan: task per malam boleh besar,
tidak harus kecil. Satu malam satu paket besar, selesai dalam satu commit
rapi di branch `dev-nuri`. Arkan tidak perlu mengonfirmasi tiap paket:
build jalan terus tiap malam sesuai daftar ini, laporan pagi tetap dikirim
untuk ia baca kapan sempat. Konfirmasi Arkan hanya diminta untuk perubahan
besar: arah tampilan utama, perubahan model data yang menyentuh data asli,
deploy Firestore Rules, merge ke `main`, rilis APK ke keluarga, memulai
fase WhatsApp, mengeluarkan biaya, atau keputusan produk yang ambigu.
Di luar itu Nuri memutuskan sendiri sesuai spesifikasi yang sudah disepakati.

Versi 1 = sistem keuangan saja sampai benar-benar dipakai keluarga.
WhatsApp/bot, transaksi berulang, dan anggaran adalah fase berikutnya.

Cara kerja wajib (keputusan Arkan 23 Desember 2026):
- Menulis kode selalu memakai ponytail: perubahan terkecil yang lengkap,
  pakai pola dan dependency yang sudah ada, tidak menambah abstraksi atau
  fitur yang tidak diminta, logika non-trivial meninggalkan test kecil.
- Membuat UI/UX selalu memakai antislop mode during (inti + ui + human +
  layoutmobile + copywriting sesuai kebutuhan): desain sederhana, rapi,
  tapi menarik dan berkarakter, tidak polosan dan tidak generik AI.
- Acuan desain final (disepakati Arkan 24 Desember 2026):
  `~/workspace/keuangan-keluarga/design/DESIGN.md` beserta file
  `duitkita-ui.figcraft` dan ekspor PNG `design/exports/` di komputer
  Nuri (bisa diakses headless saat Arkan offline, tanpa laptopnya).
  Enam layar final: Dashboard, Tambah Transaksi, Riwayat, Detail
  Transaksi (kartu Keterangan), Laporan, Keluarga. Implementasi UI
  mengikuti acuan ini; mengubah arah tampilan utama adalah perubahan
  besar yang menunggu konfirmasi Arkan.
- UX pengguna adalah prioritas utama karena yang memakai bukan hanya
  Arkan, melainkan Papa, Mama, dan Adek: huruf dan tombol besar, kontras
  cukup, bahasa sederhana, alur mencatat secepat mungkin, keadaan
  kosong/error yang jelas dan menenangkan.

Gerbang kualitas sebelum laporan pagi (keputusan Arkan 23 Desember 2026):
- Selalu test dan pastikan tidak error sebelum melapor: `flutter analyze`
  bersih tanpa error/peringatan, seluruh test lulus, CI GitHub Actions
  hijau termasuk build APK debug, smoke test emulator Android, dan build
  Flutter Web. Screenshot emulator dilampirkan di laporan.
- Kode harus sudah rapi saat dilaporkan: review diff sendiri dengan
  ponytail-review (tidak ada kode berlebih, duplikasi, atau shortcut tanpa
  catatan), dan untuk perubahan UI lewati Delivery Gate antislop.
- Bila ada yang merah, perbaiki dulu malam itu juga. Bila benar-benar
  terhalang, laporan pagi menyebutnya terus terang sebagai belum selesai,
  tidak mengklaim beres, dan task-nya tidak dicentang.

Aturan tetap tiap malam:
- Push hanya ke `dev-nuri`, tidak pernah ke `main` tanpa persetujuan Arkan.
- Tidak deploy, tidak menghubungi keluarga, tidak memakai nomor/gateway
  WA asli, tidak mengeluarkan biaya, tidak menghapus data.
- Laporan pagi jujur: yang berubah, cara mencoba, yang terverifikasi,
  yang belum, pilihan lanjut/revisi/stop.
- Pengujian data memakai keluarga uji terpisah di proyek Firebase yang sama.

## Malam 1 — Audit, refactor fondasi, dan mesin verifikasi (23 Des 2026)

- [x] Audit kode lama dan refactor fondasi: naikkan dependency Flutter/
      Firebase/Riverpod yang sudah tua secara hati-hati, nominal uang jadi
      bilangan bulat rupiah (bukan double), pecah file layar yang terlalu
      besar, hapus error yang ditelan diam-diam. Lanjut project Flutter ini,
      tidak buat ulang dari nol (keputusan Arkan 23 Desember 2026).
- [x] Kategori bawaan sistem dibuat otomatis saat keluarga dibuat:
      pengeluaran Belanja dapur, Makan & jajan, Transport, Sekolah,
      Tagihan, Kesehatan, Lainnya; pemasukan Gaji, Uang saku, Pemberian,
      Lainnya. Keluarga tetap bisa menambah kategori custom.
- [x] Kategori yang sudah dipakai transaksi diarsipkan, bukan dihapus
      permanen, agar laporan lama tidak rusak.
- [x] Rapikan semua peringatan analisis yang tersisa.
- [x] Unit test logika inti: hitung saldo, ringkasan bulan, pengelompokan
      kategori, format rupiah.
- [x] GitHub Actions CI: `flutter analyze` + `flutter test` otomatis tiap
      push ke `dev-nuri`, supaya hasil malam terverifikasi mesin, bukan
      hanya dibaca.
- [x] Jalur tes tanpa HP dan tanpa Android Studio (Arkan tidak pegang HP):
      CI juga membangun APK debug dan menjalankannya di emulator Android
      GitHub Actions untuk smoke test + screenshot layar utama sebagai
      artifact laporan pagi; plus build Flutter Web sebagai artifact
      pratinjau yang bisa Arkan buka di browser laptopnya untuk mencoba
      alur dan tampilan secara interaktif (target web dan konfigurasi
      Firebase web sudah ada di project). Tes HP asli hanya di malam rilis
      bersama keluarga.
- [x] Workflow manual deploy Firestore Rules memakai secret
      `FIREBASE_SERVICE_ACCOUNT` (hanya jalan saat dipicu, membuktikan
      secret Firebase Arkan bekerja; deploy rules sungguhan menunggu
      persetujuan Arkan).
- [x] `.gitignore` root yang benar agar file build/lokal tidak ikut commit.

Selesai bila: CI hijau, kategori bawaan muncul di keluarga uji baru,
Arkan pagi bisa membuat keluarga uji dan melihat kategorinya langsung ada.

## Malam 2 — Transaksi lengkap (24 Des 2026)

- [x] Detail transaksi: ketuk transaksi membuka detail lengkap (pemilik,
      pencatat, kategori, tanggal, catatan).
- [x] Ubah dan hapus transaksi dari detail, hapus dengan konfirmasi dan
      undo sesaat.
- [x] Hak ubah/hapus di tampilan mengikuti rules: Papa/Mama semua,
      Arkan hanya miliknya dan Adek; semua boleh melihat semua.
- [x] Riwayat lengkap di tab Transaksi: cari kata, filter anggota,
      kategori, jenis, rentang tanggal, urut terbaru.
- [x] Form tambah/ubah baru: pilihan Masuk/Keluar besar, nominal format
      ribuan otomatis, pemilik, grid kategori ikon, catatan singkat,
      tanggal bawaan hari ini, placeholder pendek.

Selesai bila: Arkan bisa mencatat, mencari, mengubah, menghapus, dan
meng-undo transaksi keluarga uji tanpa error.

## Malam 3 — Uang antar anggota dan dashboard (25 Des 2026)

- [x] Transfer antaranggota: pengirim, penerima, nominal, catatan;
      tidak dihitung pemasukan/pengeluaran keluarga, saldo per anggota
      berubah.
- [x] Sumber dana opsional Tunai/E-wallet/Bank di form, pilihan terakhir
      menjadi bawaan berikutnya.
- [x] Saldo awal per anggota saat anggota dibuat/diubah, dicatat sebagai
      titik mulai, bukan pemasukan bulan itu.
- [x] Dashboard baru: saldo besar = total saldo keluarga, card saldo
      Papa/Mama/Kakak/Adek dengan warna masing-masing, ringkasan bulan
      ini, transaksi terakhir.
- [x] Halaman anggota dari card: saldo besar anggota itu, ringkasan per
      bulan, transaksi terakhirnya.

Selesai bila: transfer Papa ke Adek mengubah saldo keduanya, total
keluarga tetap, dan dashboard menunjukkan angka yang benar.

## Malam 4 — Laporan (26 Des 2026)

- [x] Grafik pemasukan vs pengeluaran per anggota sebagai bar
      horizontal terurut berlabel langsung (nama, nominal, persen).
- [x] Bar pengeluaran per kategori dan bar pemasukan per kategori
      (bukan pie, mengikuti acuan desain final 04).
- [x] Daftar pengeluaran terbesar dan anggota terurut pengeluaran
      terbesar.
- [x] Pilihan periode: bulan ini, bulan lalu, rentang bebas.
- [x] Ringkasan periode: total masuk, total keluar, sisa, rata-rata
      pengeluaran harian, persentase tabungan, perbandingan dengan
      periode sebelumnya.
- [x] Transfer tidak masuk hitungan laporan pemasukan/pengeluaran.

Selesai bila: angka laporan cocok dengan data keluarga uji yang diketahui
dan grafik terbaca jelas di layar HP.

## Malam 5 — Tampilan ramah Papa/Mama dan offline (27 Des 2026)

- [ ] Navigasi bawah 4 tab (Dashboard, Transaksi, Laporan, Keluarga)
      dengan tombol tambah besar selalu terlihat.
- [ ] Tema biru seperti BRI dari dasar `#1565C0`, nama panggilan
      Papa/Mama/Kakak/Adek, warna anggota konsisten di semua layar.
- [ ] Huruf dan target sentuh besar, bahasa Indonesia sederhana,
      keadaan kosong yang ramah dengan tombol aksi.
- [ ] Catat offline wajib jalan: transaksi tersimpan lokal, tanda
      "belum tersinkron" jelas, sinkron otomatis saat online, tidak dobel.
- [ ] Lupa password lewat email, ganti nama/warna anggota, pengaturan
      akun di tab Keluarga.
- [ ] Tanpa mode gelap: acuan desain final Arkan 24 Des 2026 menolak
      dark mode, jadi tema terang biru BRI konsisten di semua layar.

Selesai bila: Arkan mencatat dalam mode pesawat, menyalakan internet,
dan transaksi tersinkron sekali saja; tampilan terasa mudah untuk orang tua.

## Malam 6 — Keamanan dan ekspor (28 Des 2026)

- [ ] Firestore Rules diketatkan: isolasi per keluarga, hak per peran
      sesuai matriks, kode undangan tidak bisa dibaca bebas semua user
      login, masa berlaku pendek, sekali pakai.
- [ ] Test rules otomatis di CI (emulator) membuktikan Arkan tidak bisa
      mengubah transaksi Papa/Mama dan orang luar tidak bisa membaca
      data keluarga.
- [ ] Ekspor transaksi ke CSV per periode dari tab Keluarga.
- [ ] Audit rahasia: tidak ada kunci/token di repo, konfigurasi Firebase
      publik memang aman, secret hanya di GitHub Actions.
- [ ] Siapkan deploy rules lewat workflow; eksekusi deploy menunggu
      persetujuan Arkan pagi harinya karena langsung berlaku ke data asli.

Selesai bila: test rules hijau, CSV terbuka benar, dan Arkan menyetujui
atau menunda deploy rules dengan sadar.

## Malam 7 — Rilis untuk keluarga (29 Des 2026)

- [ ] APK rilis dibangun otomatis di GitHub Actions sebagai artifact
      yang bisa Arkan unduh dan pasang di HP keluarga.
- [ ] Ikon dan nama aplikasi final, versi 1.0.0.
- [ ] Panduan singkat satu halaman untuk Papa/Mama: cara mencatat,
      melihat saldo, dan apa yang dilakukan bila salah catat.
- [ ] Checklist uji di HP keluarga: buat keluarga oleh Papa/Mama, Arkan
      gabung kode undangan, profil Adek, saldo awal, catat untuk Adek,
      transfer uang saku, lihat laporan.
- [ ] Merge `dev-nuri` ke `main` dan tag `v1.0.0` hanya setelah
      persetujuan Arkan.

Selesai bila: aplikasi terpasang di HP Papa/Mama/Arkan dan keluarga
mencatat transaksi asli pertama.

## Malam 8 — Cadangan revisi (30 Des 2026, bila perlu)

- [ ] Perbaiki temuan uji keluarga: yang membingungkan Papa/Mama,
      angka yang janggal, layar yang lambat.
- [ ] Rapikan dokumentasi sesuai keadaan akhir versi 1.
- [ ] Susun rencana fase 2 WhatsApp untuk dibahas bersama Arkan
      (parser, gateway, nomor, biaya) tanpa membangun apa pun dulu.

Target: versi 1 dipakai keluarga sekitar 30 Desember 2026–3 Januari 2027,
sebelum deadline GDGoC 6 Januari 2027. Revisi dari Arkan bisa menggeser jadwal; tanpa revisi, build jalan terus tiap malam.
