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
  waDrafts/{draftId}            (fase 2, sementara dan kedaluwarsa)
    phone, memberId, parsed fields, status, expiresAt, createdAt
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
- `phone` anggota hanya untuk allowlist WhatsApp fase 2.
- Perubahan struktur data harus punya jalan migrasi untuk data yang
  sudah ada.
