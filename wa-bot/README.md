# Bot WhatsApp DuitKita

Fase 2 DuitKita: Papa/Mama/Kakak mencatat transaksi lewat chat WhatsApp
ke nomor khusus bot, misalnya `belanja dapur 50rb` atau
`uang saku untuk adek 20rb`. Bot membalas ringkasan; balas **YA** untuk
simpan, **BATAL** untuk batal. Kirim `bantuan` untuk contoh.

Jalur yang dipilih Arkan 25 Desember 2026: Baileys di VPS Arkan sendiri.
Satu layanan Node kecil, tanpa framework web dan tanpa port publik —
bot hanya membuka koneksi keluar ke WhatsApp dan Firestore.

Hak sama seperti aplikasi dan ditegakkan di server: semua peran,
termasuk Papa/Mama, hanya mencatat untuk dirinya dan Adek.
Satu nomor bot melayani banyak keluarga: pengirim dikenali dari
indeks global waPhoneIndex/{hash nomor} yang dibaca langsung by-id
(bukan query grup koleksi, yang butuh index console dan membuat
bot 1.2.0 error), dan semua baca/tulis memakai data keluarga
pengirim itu saja. Nomor asing diabaikan
diam-diam, kecuali perintah pendaftaran. Pesan grup, status, dan
pesan dari nomor bot sendiri diabaikan.

## Dua pilihan nomor bot

- **Nomor bot disediakan**: satu nomor bersama melayani banyak
  keluarga, anggota mendaftar pakai kode (di bawah).
- **Nomor bot sendiri**: keluarga menyiapkan nomor WhatsApp khusus
  bot (bukan nomor pribadi), orang tua menekan "Hubungkan nomor
  sendiri" di aplikasi lalu memindai QR yang tampil. Manager
  menjalankan sesi Baileys terpisah per keluarga (folder
  `auth-private/{familyId}`), status/QR di
  `families/{id}/waBotPrivate/main`, permintaan di
  `waBotRequests/{familyId}`. Bot pribadi hanya melayani anggota
  keluarga pemiliknya yang sudah terdaftar; `daftar KODE` tidak
  berlaku di sana. Putuskan dari aplikasi menghapus sesi. Restart
  manager memulihkan sesi yang pernah terhubung tanpa pairing ulang.
  Sesi tetap di server kami: lebih terisolasi, bukan sepenuhnya
  privat seperti bot di perangkat keluarga sendiri.

## Pendaftaran mandiri (multi-keluarga)

Keluarga baru memasang aplikasi, membuat keluarganya sendiri, lalu
di menu Keluarga > Bot WhatsApp membuat kode untuk profilnya dan
mengirim `daftar KODE` ke nomor bot yang sama. Kode 8 karakter
berlaku 1 hari, sekali pakai, hanya tersimpan sebagai hash SHA-256;
percobaan kode salah dibatasi per nomor dan jawabannya generik.
Nomor terikat ke profil itu; mendaftar ulang mengganti nomor lama,
satu nomor hanya untuk satu anggota. Orang tua mengelola semua
anggota dewasa, Kakak hanya dirinya, child tidak punya bot. Cabut
dari aplikasi menandai tautan revoked dan nomor itu berhenti
dilayani. Allowlist env lama tetap cadangan/seed untuk keluarga
FAMILY_ID supaya yang sudah jalan tidak putus.

Di luar mencatat, bot template pintar kata kunci (tanpa AI) menjawab
dari data asli: `saldo` (atau `saldo mama`), `ringkasan` bulan ini,
`transaksi terakhir`, `cara catat`, `cara transfer`, `saldo awal`,
`tur`, dan `bantuan`/sapaan. Pesan tak dikenal dibalas daftar perintah.
Transfer antaranggota tetap hanya lewat aplikasi.

Lapisan AI Gemini menjawab bebas dan mengusulkan draft (tidak pernah
menulis transaksi; draft tetap validasi server + konfirmasi YA).
Gemini API menolak panggilan dari IP VPS bot ("User location is not
supported"), jadi sejak 26 Desember 2026 panggilan AI lewat relay
kecil `relay/gemini_relay.py` di VPS Altare Dallas Arkan, diteruskan
reverse SSH tunnel ke 127.0.0.1:18080 host bot. Kunci Gemini hanya
ada di `.env` relay; bot memegang token relay saja. Relay/tunnel mati
-> bot jatuh ke template pintar, mencatat tidak terganggu. Urutan
tetap: parser transaksi yang yakin, lalu intent kata kunci, lalu AI,
terakhir daftar perintah.

## Env yang dibutuhkan

Salin `.env.example` menjadi `.env` lalu isi:

| Env | Isi |
| --- | --- |
| `WA_BOT_NUMBER` | Nomor WhatsApp khusus bot, format internasional tanpa `+` (mis. `62812...`). Dipakai untuk pairing code. |
| `WA_NUMBERS` | Allowlist cadangan/seed keluarga FAMILY_ID: `62812...:Papa,62813...:Mama,62814...:Kakak`. Keluarga lain mendaftar mandiri pakai kode dari aplikasi. |
| `FAMILY_ID` | ID keluarga pemilik bot untuk seed allowlist env. Keluarga lain dikenali dari tautan kodenya. |
| `GOOGLE_APPLICATION_CREDENTIALS` | Path kunci JSON service account terbatas (role Cloud Datastore User saja). |
| `AUTH_DIR` | Folder sesi WhatsApp hasil pairing (bawaan `./auth`). |
| `GEMINI_API_KEY` | Kunci Gemini langsung (opsional; tidak perlu bila memakai relay). Jangan masuk repo/chat. |
| `AI_ENABLED` | `1` mengaktifkan lapisan AI jawaban bebas. |
| `AI_RELAY_URL` | Alamat relay Gemini, mis. `http://host.docker.internal:18080`. |
| `AI_RELAY_TOKEN` | Token bersama bot-relay (hanya di `.env` server). |
| `GEMINI_MODEL` | Model Gemini (bawaan `gemini-3.5-flash-lite`). |

## Jalan lokal

Butuh Node 22+.

```bash
cd wa-bot
npm install
cp .env.example .env   # isi nilainya
npm test               # test parser
npm start
```

## Pairing nomor bot

1. Isi `WA_BOT_NUMBER` di `.env`, jalankan bot.
2. Log menampilkan kode pairing 8 karakter.
3. Di HP nomor bot: WhatsApp → Perangkat tertaut → Tautkan perangkat →
   "Tautkan dengan nomor telepon", masukkan kodenya.
4. Sesi tersimpan di `AUTH_DIR`; pairing berikutnya tidak perlu diulang.
   Bila log bilang sesi keluar (logged out), hapus isi folder auth lalu
   pairing ulang.

## Jalan di VPS (Docker)

```bash
cd wa-bot
cp .env.example .env   # isi nilainya
# taruh kunci service account sebagai ./service-account.json (chmod 600)
docker compose up -d --build
docker compose logs -f   # ambil kode pairing dari log
```

Sesi WhatsApp tersimpan di volume `wa-auth` agar tidak pairing ulang
setiap container dibuat ulang. Tidak ada port yang dibuka.

## Batas keamanan

- Baileys tidak resmi: nomor bot berisiko dibatasi/diblokir WhatsApp.
  Wajib nomor khusus yang rela dikorbankan, bukan nomor pribadi
  Papa/Mama/Arkan.
- Kunci service account tidak pernah lewat chat dan tidak pernah masuk
  repo. Taruh langsung di server sebagai `service-account.json`
  (sudah masuk `.gitignore`), role sesempit mungkin
  (Cloud Datastore User).
- `.env` dan folder `auth/` juga tidak masuk repo (`.gitignore`).
  Folder auth setara sesi login WhatsApp nomor bot; jaga seperti kata
  sandi.
- Bot menulis transaksi dengan id deterministik dari id pesan WhatsApp,
  jadi pesan yang terkirim ulang tidak menjadi transaksi dobel.
  Transaksi hasil bot ditandai `source: "whatsapp"` dan keterangan
  berisi teks pesan aslinya.
Bot memakai nama dan label anggota dari data (mis. Anak kos, Suami), alias adek/kakak mengikuti label, dan profil anak mana pun bisa disebut namanya. Anggota nonaktif/dihapus tidak dilayani. Saat start bot mengisi access/label data lama dari role/nama.

Kategori yang diarsipkan/disembunyikan di aplikasi tidak dipakai parser maupun draft AI bot untuk catatan baru; riwayat lama tetap terbaca.
