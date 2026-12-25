# Panduan Pasang Bot WhatsApp DuitKita

Botnya sudah terpasang di VPS Arkan di folder `/home/nuri/apps/duitkita-wa`
dan image Docker-nya sudah terbangun. Container sengaja **belum dijalankan**:
kode pairing WhatsApp cepat kedaluwarsa, jadi pairing dilakukan saat HP nomor
bot (085157443676) ada di tangan.

Yang masih harus dilakukan Arkan sendiri, urut dari atas. Perkiraan total
30–45 menit, sebagian menunggu Papa/Mama bergabung.

## 1. Buat service account khusus bot (Google Cloud Console)

Bot menulis transaksi ke Firestore memakai kunci service account. Buat yang
baru dan sempit haknya, jangan pakai kunci lama.

1. Buka https://console.cloud.google.com/iam-admin/serviceaccounts dan
   pastikan proyek yang dipilih di atas adalah **flutter-firebase-app-cd11b**.
2. Klik **Create service account**.
3. Service account name: `duitkita-wa-bot`. Klik **Create and continue**.
4. Di langkah "Grant this service account access to project", pilih role
   **Cloud Datastore User** saja. Jangan Firebase Admin, jangan Owner,
   jangan role lain. Klik **Continue**, lalu **Done**.
5. Klik service account `duitkita-wa-bot` yang baru dibuat, buka tab
   **Keys**, klik **Add key > Create new key**, pilih **JSON**, klik
   **Create**. File JSON terunduh ke laptop.

Catatan: kunci service account lama `duitkita-nuri` haknya lebih luas
(termasuk Firebase Rules Admin) dan hanya untuk GitHub Actions. Jangan
dipakai untuk bot ini.

**File JSON ini adalah kunci.** Jangan dikirim lewat chat, jangan masuk
repo, jangan diunggah ke mana pun selain langkah 2.

## 2. Upload kunci ke VPS

Dari laptop Arkan (Tailscale menyala), di folder file JSON hasil unduhan:

```bash
scp <nama-file-unduhan>.json nuri@100.94.233.81:/home/nuri/apps/duitkita-wa/service-account.json
ssh nuri@100.94.233.81 'chmod 600 /home/nuri/apps/duitkita-wa/service-account.json'
```

Ini menggantikan file placeholder kosong yang sudah ada di sana.

Bila `scp`/`ssh` ke user `nuri` ditolak (Permission denied), pakai user
login VPS Arkan sendiri, lalu pindahkan dengan sudo:

```bash
scp <nama-file-unduhan>.json <user-vps-arkan>@100.94.233.81:~/service-account.json
ssh <user-vps-arkan>@100.94.233.81
sudo mv ~/service-account.json /home/nuri/apps/duitkita-wa/service-account.json
sudo chown nuri:nuri /home/nuri/apps/duitkita-wa/service-account.json
sudo chmod 600 /home/nuri/apps/duitkita-wa/service-account.json
```

Setelah terupload, hapus file JSON dari folder unduhan laptop.

## 3. Buat keluarga asli di aplikasi

Bot menulis ke keluarga asli, jadi keluarga itu harus ada dulu:

1. Pasang APK DuitKita 1.0.1, keluar dari akun keluarga uji.
2. Ketuk **Buat keluarga baru**, pilih profil **Kakak**, profil Adek tetap
   tercentang, daftar dengan email Arkan.
3. Tab **Keluarga > Kode undangan**, pilih **Papa**, berikan kodenya ke Papa
   (berlaku 3 hari, sekali pakai). Di HP Papa: pasang APK, ketuk **Gabung
   dengan kode undangan**, daftar akun Papa sendiri, masukkan kode.
4. Ulangi untuk **Mama** setelah Papa bergabung. Adek tidak perlu akun.
5. Tes penutup: dari akun Arkan, form Tambah hanya menampilkan
   **Saya (Kakak)** dan **Adek**.

## 4. Temukan FAMILY_ID dan isi .env

Di VPS:

```bash
cd /home/nuri/apps/duitkita-wa
docker compose run --rm wa-bot node src/list-families.js
```

Keluarannya daftar keluarga beserta nama anggota dan role-nya (tanpa data
transaksi). Keluarga asli adalah yang anggotanya Papa/Mama/Kakak/Adek;
keluarga uji lama juga akan muncul, jangan sampai tertukar. Salin
`FAMILY_ID=...` keluarga asli.

Lalu edit `.env` di folder yang sama:

```bash
nano .env
```

Isi dua baris ini (WA_BOT_NUMBER sudah terisi nomor bot):

```ini
WA_NUMBERS=628xxxxxxxxxx:Papa,628xxxxxxxxxx:Mama,628xxxxxxxxxx:Kakak
FAMILY_ID=<id keluarga asli dari langkah di atas>
```

Format nomor: kode negara 62 tanpa tanda +, tanpa spasi, nama anggota
persis seperti di aplikasi. Simpan (Ctrl+O, Enter, Ctrl+X), lalu:

```bash
chmod 600 .env
```

Nomor pengirim dan FAMILY_ID boleh juga diberikan ke Nuri untuk diisikan;
yang tidak boleh lewat chat hanya file kunci JSON di langkah 1–2.

## 5. Pairing WhatsApp

Siapkan HP dengan nomor bot 085157443676, lalu di VPS:

```bash
cd /home/nuri/apps/duitkita-wa
docker compose up -d
docker compose logs -f wa-bot
```

Di log akan muncul baris `Kode pairing untuk 6285157443676: XXXXXXXX`.
Kode ini cepat kedaluwarsa, jadi segera di HP nomor bot buka WhatsApp >
**Perangkat tertaut > Tautkan perangkat > Tautkan dengan nomor telepon**,
lalu masukkan kodenya. Log akan menampilkan `Terhubung ke WhatsApp.`
Tekan Ctrl+C untuk keluar dari tampilan log (bot tetap jalan).

Bila kode kedaluwarsa sebelum sempat dimasukkan:
`docker compose restart wa-bot` lalu ulangi melihat log.

## 6. Tes pertama

Dari nomor WhatsApp Kakak (Arkan), chat ke nomor bot 085157443676:

1. Kirim `bantuan` — bot membalas cara mencatat.
2. Kirim `belanja dapur 50rb` — bot membalas ringkasan dan meminta
   konfirmasi. Balas `YA`, lalu cek di aplikasi: transaksi Belanja dapur
   Rp50.000 untuk Kakak harus muncul.
3. Tes batas hak: kirim `belanja dapur 50rb untuk papa` — bot harus
   menolak, karena Kakak hanya boleh mencatat untuk dirinya dan Adek.
4. Kirim `uang saku untuk adek 20rb`, balas `YA`, cek di aplikasi tercatat
   untuk Adek.

Bila ada yang tidak beres, lihat `docker compose logs wa-bot` di VPS dan
kirimkan isi lognya ke Nuri (log tidak berisi kunci).

## Menghentikan / membatalkan

```bash
cd /home/nuri/apps/duitkita-wa
docker compose down
```

Bot berhenti, sesi WhatsApp tetap tersimpan di volume `wa-auth` dan bisa
dijalankan lagi dengan `docker compose up -d` tanpa pairing ulang.
Menghapus total: `docker compose down -v` lalu hapus folder
`/home/nuri/apps/duitkita-wa` saja. Project lain di VPS tidak terpengaruh.
