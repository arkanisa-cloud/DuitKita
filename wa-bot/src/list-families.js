// Cetak daftar keluarga di Firestore (id + nama anggota + role saja,
// tanpa data transaksi) untuk mengenali FAMILY_ID keluarga asli.
//
// Jalan di VPS setelah service-account.json asli terpasang:
//   docker compose run --rm wa-bot node src/list-families.js
// atau lokal: GOOGLE_APPLICATION_CREDENTIALS=./service-account.json \
//   node src/list-families.js
import { applicationDefault, initializeApp } from 'firebase-admin/app';
import { getFirestore } from 'firebase-admin/firestore';

initializeApp({ credential: applicationDefault() });
const db = getFirestore();

const families = await db.collection('families').get();
if (families.empty) {
  console.log('Tidak ada dokumen families. Keluarga asli sudah dibuat di aplikasi?');
  process.exit(0);
}

for (const family of families.docs) {
  const [members, transactions, categories, invites] = await Promise.all([
    family.ref.collection('members').get(),
    family.ref.collection('transactions').count().get(),
    family.ref.collection('categories').count().get(),
    family.ref.collection('invites').count().get(),
  ]);
  const list = members.docs
    .map((d) => {
      const m = d.data();
      return `${m.name ?? '?'} (${m.role ?? '?'})${m.isActive === false ? ' [nonaktif]' : ''}`;
    })
    .join(', ');
  console.log(`FAMILY_ID=${family.id}`);
  console.log(`  anggota: ${list || '(belum ada anggota)'}`);
  console.log(
    `  transaksi: ${transactions.data().count}, kategori: ${categories.data().count}, undangan: ${invites.data().count}`,
  );
}

const users = await db.collection('users').count().get();
console.log(`Dokumen users: ${users.data().count}`);
