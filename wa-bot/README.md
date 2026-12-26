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

Lapisan AI Gemini tetap ada di kode untuk masa depan (hanya menjawab/
mengusulkan draft, tidak pernah menulis transaksi), tetapi mati secara
bawaan: Gemini API menolak panggilan dari IP VPS Arkan saat ini
("User location is not supported") dan Arkan memilih bot template dulu
daripada billing Vertex/provider lain. Aktifkan hanya bila jalur
wilayah yang didukung tersedia, dengan `AI_ENABLED=1`.

## Env yang dibutuhkan

Salin `.env.example` menjadi `.env` lalu isi:

| Env | Isi |
| --- | --- |
| `WA_BOT_NUMBER` | Nomor WhatsApp khusus bot, format internasional tanpa `+` (mis. `62812...`). Dipakai untuk pairing code. |
| `WA_NUMBERS` | Allowlist cadangan/seed keluarga FAMILY_ID: `62812...:Papa,62813...:Mama,62814...:Kakak`. Keluarga lain mendaftar mandiri pakai kode dari aplikasi. |
| `FAMILY_ID` | ID keluarga pemilik bot untuk seed allowlist env. Keluarga lain dikenali dari tautan kodenya. |
| `GOOGLE_APPLICATION_CREDENTIALS` | Path kunci JSON service account terbatas (role Cloud Datastore User saja). |
| `AUTH_DIR` | Folder sesi WhatsApp hasil pairing (bawaan `./auth`). |
| `GEMINI_API_KEY` | Kunci Gemini untuk lapisan AI masa depan (opsional). Jangan masuk repo/chat. |
| `AI_ENABLED` | `1` mengaktifkan lapisan AI; bawaan mati, bot template pintar kata kunci. |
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
