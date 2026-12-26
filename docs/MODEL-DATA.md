# Model Data Firestore

Struktur mengikuti kode yang sudah ada, ditambah kebutuhan versi 1.

```
users/{uid}
  name, email, role (parent|sibling), familyId, memberId, createdAt

families/{familyId}
  name, createdBy, isActive, createdAt
  members/{memberId}
    name, role (parent|sibling|child), color, isActive, userId?, phone?,
    openingBalance, openingDate
  categories/{categoryId}
    name, type (income|expense), icon, color, isSystem, isArchived
  transactions/{transactionId}
    title, amount, type (income|expense|transfer), categoryId?,
    forMemberId, fromMemberId?, toMemberId?, createdBy, date, note,
    source (app|whatsapp), wallet?, createdAt, updatedAt
  invites/{code}
    createdBy, isUsed, expiredAt, createdAt
  waLinkCodes/{codeHash}        (hash SHA-256 kode daftar bot 8 karakter)
    memberId, familyId, codeHash, createdBy, createdAt, expiresAt, usedAt
  waLinks/{memberId}            (tautan nomor bot, ditulis bot)
    phone, familyId, revoked, source (code|env), linkedAt
waLinkCodeIndex/{codeHash}      (indeks global kode bot, by-id)
  memberId, familyId, codeHash, createdBy, createdAt, expiresAt, usedAt
waPhoneIndex/{sha256(phone)}    (indeks global nomor bot, by-id)
  familyId, memberId, revoked, linkedAtMs, updatedAt
```

## Catatan

- `forMemberId` adalah pemilik transaksi, `createdBy` adalah pencatat.
  Keduanya dibedakan karena anggota bisa mencatat untuk anggota lain.
- `openingBalance` adalah saldo awal anggota: titik mulai, bukan
  pemasukan. Saldo anggota = saldo awal + pemasukan − pengeluaran
  + transfer masuk − transfer keluar. Saldo keluarga adalah jumlah
  saldo semua anggota.
- Nominal idealnya bilangan bulat rupiah untuk menghindari galat
  pembulatan; kode sekarang memakai `double`, migrasinya direncanakan
  hati-hati.
- `isSystem` menandai kategori bawaan sistem; kategori custom dibuat
  keluarga. `isArchived` menyembunyikan kategori tanpa merusak laporan.
- Tautan bot ada di `waLinks`, bukan di profil anggota. Satu nomor
  hanya untuk satu anggota lintas keluarga; cabut menandai
  `revoked: true` (tidak dihapus) supaya nomor lama tidak hidup lagi
  dari allowlist env server. Bot menemukan pengirim/kode lewat
  indeks global by-id (`waPhoneIndex`/`waLinkCodeIndex`), bukan
  query grup koleksi: query itu butuh index console yang tidak
  ter-deploy dan membuat bot 1.2.0 error di data asli.
- Perubahan struktur data harus punya jalan migrasi untuk data yang
  sudah ada.
