// Reset total Firestore DuitKita: cadangkan dulu ke file JSON, lalu hapus
// semua families (beserta subkoleksinya) dan dokumen users.
//
// Berbahaya dan tidak bisa dibatalkan dari aplikasi. Hanya jalan bila
// CONFIRM_RESET=yes, dan backup wajib berhasil ditulis sebelum penghapusan.
//
// Jalan di VPS:
//   mkdir -p backup
//   docker compose run --rm -e CONFIRM_RESET=yes \
//     -v "$PWD/backup:/backup" wa-bot node src/reset-database.js
import { writeFileSync } from 'node:fs';
import { applicationDefault, initializeApp } from 'firebase-admin/app';
import { getFirestore } from 'firebase-admin/firestore';

if (process.env.CONFIRM_RESET !== 'yes') {
  console.error('Berhenti: set CONFIRM_RESET=yes untuk benar-benar mereset.');
  process.exit(1);
}

initializeApp({ credential: applicationDefault() });
const db = getFirestore();

async function dumpCollection(ref) {
  const snap = await ref.get();
  return snap.docs.map((d) => ({ id: d.id, data: d.data() }));
}

const families = [];
for (const family of (await db.collection('families').get()).docs) {
  families.push({
    id: family.id,
    data: family.data(),
    members: await dumpCollection(family.ref.collection('members')),
    transactions: await dumpCollection(family.ref.collection('transactions')),
    categories: await dumpCollection(family.ref.collection('categories')),
    invites: await dumpCollection(family.ref.collection('invites')),
  });
}
const users = await dumpCollection(db.collection('users'));

const backupPath =
  process.env.BACKUP_PATH ||
  `/backup/reset-${new Date().toISOString().replace(/[:.]/g, '-')}.json`;
writeFileSync(
  backupPath,
  JSON.stringify(
    { exportedAt: new Date().toISOString(), families, users },
    (key, value) =>
      value && typeof value.toDate === 'function'
        ? value.toDate().toISOString()
        : value,
    2,
  ),
);
console.log(
  `Backup tertulis: ${backupPath} (${families.length} keluarga, ${users.length} users)`,
);

for (const family of families) {
  await db.recursiveDelete(db.collection('families').doc(family.id));
  console.log(`Keluarga terhapus: ${family.id}`);
}
for (const user of users) {
  await db.collection('users').doc(user.id).delete();
}
console.log(`Dokumen users terhapus: ${users.length}`);

const [familiesAfter, usersAfter] = await Promise.all([
  db.collection('families').count().get(),
  db.collection('users').count().get(),
]);
console.log(
  `Sisa sesudah reset: families=${familiesAfter.data().count}, users=${usersAfter.data().count}`,
);
if (familiesAfter.data().count !== 0 || usersAfter.data().count !== 0) {
  console.error('Reset belum bersih!');
  process.exit(1);
}
console.log('Reset total selesai, database bersih.');
