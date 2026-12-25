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
  const members = await family.ref.collection('members').get();
  const list = members.docs
    .map((d) => {
      const m = d.data();
      return `${m.name ?? '?'} (${m.role ?? '?'})${m.isActive === false ? ' [nonaktif]' : ''}`;
    })
    .join(', ');
  console.log(`FAMILY_ID=${family.id}`);
  console.log(`  anggota: ${list || '(belum ada anggota)'}`);
}
