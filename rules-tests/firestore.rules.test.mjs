// Test Firestore Rules DuitKita di emulator (bukan data asli).
// Jalankan: npm test  (di folder ini; butuh Java untuk emulator)
import { test, before, after, beforeEach } from 'node:test';
import assert from 'node:assert';
import { readFileSync } from 'node:fs';
import {
  initializeTestEnvironment,
  assertSucceeds,
  assertFails,
} from '@firebase/rules-unit-testing';
import {
  doc, getDoc, setDoc, updateDoc, deleteDoc, collection, getDocs,
  writeBatch, runTransaction, Timestamp, serverTimestamp, query, where,
} from 'firebase/firestore';

let env;
const FAM = 'keluarga1';
const day = 24 * 60 * 60 * 1000;

const papa = () => env.authenticatedContext('uid-papa', { email: 'papa@test.id' }).firestore();
const kakak = () => env.authenticatedContext('uid-kakak', { email: 'kakak@test.id' }).firestore();
const luar = () => env.authenticatedContext('uid-luar', { email: 'luar@test.id' }).firestore();
const tamu = () => env.unauthenticatedContext().firestore();

function tx(forMemberId, extra = {}) {
  return {
    title: 'Belanja dapur', amount: 50000, type: 'expense',
    categoryId: 'sys-belanja', forMemberId, fromMemberId: null,
    toMemberId: null, createdBy: 'uid-papa', createdByMemberId: 'papa',
    date: Timestamp.now(), note: '', wallet: 'Tunai',
    createdAt: serverTimestamp(), ...extra,
  };
}

before(async () => {
  env = await initializeTestEnvironment({
    projectId: 'demo-duitkita',
    firestore: { rules: readFileSync('../firestore.rules', 'utf8') },
  });
});
after(async () => { await env.cleanup(); });

beforeEach(async () => {
  await env.clearFirestore();
  await env.withSecurityRulesDisabled(async (ctx) => {
    const db = ctx.firestore();
    await setDoc(doc(db, 'users/uid-papa'), {
      name: 'Papa', email: 'papa@test.id', familyId: FAM, role: 'parent', memberId: 'papa',
    });
    await setDoc(doc(db, 'users/uid-kakak'), {
      name: 'Kakak', email: 'kakak@test.id', familyId: FAM, role: 'sibling', memberId: 'kakak',
    });
    await setDoc(doc(db, 'users/uid-luar'), {
      name: 'Luar', email: 'luar@test.id', familyId: 'keluarga2', role: 'parent', memberId: 'luar',
    });
    await setDoc(doc(db, `families/${FAM}`), {
      name: 'Keluarga Uji', createdBy: 'uid-papa', isActive: true,
    });
    for (const [id, name, role, userId] of [
      ['papa', 'Papa', 'parent', 'uid-papa'],
      ['mama', 'Mama', 'parent', 'uid-mama'],
      ['kakak', 'Kakak', 'sibling', 'uid-kakak'],
      ['adek', 'Adek', 'child', null],
    ]) {
      await setDoc(doc(db, `families/${FAM}/members/${id}`), {
        name, role, color: '#1D6FB8', userId, openingBalance: 0, isActive: true,
      });
    }
    await setDoc(doc(db, `families/${FAM}/transactions/tx-papa`), tx('papa'));
    await setDoc(doc(db, `families/${FAM}/transactions/tx-kakak`),
      tx('kakak', { createdBy: 'uid-kakak', createdByMemberId: 'kakak' }));
    await setDoc(doc(db, `families/${FAM}/transactions/tx-adek`), tx('adek'));
    await setDoc(doc(db, `families/${FAM}/transactions/tx-transfer`), tx('kakak', {
      title: 'Transfer', type: 'transfer', categoryId: '',
      fromMemberId: 'kakak', toMemberId: 'papa', createdBy: 'uid-kakak',
    }));
    await setDoc(doc(db, `families/${FAM}/categories/sys-belanja`), {
      name: 'Belanja dapur', type: 'expense', icon: 'cart', color: '#607D8B',
      isSystem: true, isArchived: false,
    });
    await setDoc(doc(db, `families/${FAM}/categories/hobi`), {
      name: 'Hobi', type: 'expense', icon: 'star', color: '#607D8B',
      isSystem: false, isArchived: false,
    });
    await setDoc(doc(db, `families/${FAM}/categories/sys-sekolah`), {
      name: 'Sekolah', type: 'expense', icon: 'book', color: '#2E7D5B',
      isSystem: true, isArchived: true,
    });
    await setDoc(doc(db, `families/${FAM}/invites/ABCD1234`), {
      familyId: FAM, role: 'sibling', memberName: 'Kakak', isUsed: false, createdBy: 'uid-papa',
      expiredAt: Timestamp.fromMillis(Date.now() + 2 * day),
    });
    await setDoc(doc(db, `families/${FAM}/invites/KEDALUAR`), {
      familyId: FAM, role: 'sibling', memberName: 'Kakak', isUsed: false, createdBy: 'uid-papa',
      expiredAt: Timestamp.fromMillis(Date.now() - day),
    });
    await setDoc(doc(db, `families/${FAM}/waBotPrivate/main`), {
      status: 'menunggu_qr', qrPng: 'data:image/png;base64,uji',
    });
    await setDoc(doc(db, 'families/keluarga2/waBotPrivate/main'), {
      status: 'terhubung', maskedPhone: '0812••••7890',
    });
    await setDoc(doc(db, `families/${FAM}/waLinks/papa`), {
      phone: '6281100000001', familyId: FAM, revoked: false, source: 'env',
    });
    await setDoc(doc(db, `families/${FAM}/waLinks/kakak`), {
      phone: '6281100000003', familyId: FAM, revoked: false, source: 'code',
    });
    // Keluarga kedua untuk uji isolasi bot lintas keluarga.
    await setDoc(doc(db, 'families/keluarga2'), {
      name: 'Keluarga Teman', createdBy: 'uid-luar', isActive: true,
    });
    await setDoc(doc(db, 'families/keluarga2/members/luar'), {
      name: 'Teman', role: 'parent', color: '#1D6FB8', userId: 'uid-luar',
      openingBalance: 0, isActive: true,
    });
    await setDoc(doc(db, 'families/keluarga2/waLinks/luar'), {
      phone: '6281100000099', familyId: 'keluarga2', revoked: false, source: 'code',
    });
  });
});

test('orang luar dan tamu tidak bisa membaca data keluarga', async () => {
  await assertFails(getDoc(doc(luar(), `families/${FAM}`)));
  await assertFails(getDocs(collection(luar(), `families/${FAM}/members`)));
  await assertFails(getDocs(collection(luar(), `families/${FAM}/transactions`)));
  await assertFails(getDocs(collection(luar(), `families/${FAM}/categories`)));
  await assertFails(getDocs(collection(tamu(), `families/${FAM}/transactions`)));
  await assertFails(setDoc(doc(luar(), `families/${FAM}/transactions/tx-baru`), tx('papa')));
});

test('Kakak melihat semua, tapi hanya mengubah miliknya dan Adek', async () => {
  const db = kakak();
  await assertSucceeds(getDocs(collection(db, `families/${FAM}/transactions`)));
  await assertFails(updateDoc(doc(db, `families/${FAM}/transactions/tx-papa`), { amount: 1 }));
  await assertFails(deleteDoc(doc(db, `families/${FAM}/transactions/tx-papa`)));
  await assertSucceeds(updateDoc(doc(db, `families/${FAM}/transactions/tx-kakak`), { amount: 60000 }));
  await assertSucceeds(updateDoc(doc(db, `families/${FAM}/transactions/tx-adek`), { amount: 70000 }));
  // Memindahkan transaksi sendiri jadi milik Papa juga ditolak.
  await assertFails(updateDoc(doc(db, `families/${FAM}/transactions/tx-kakak`), { forMemberId: 'papa' }));
  // Mencatat untuk Papa ditolak, untuk Adek boleh.
  await assertFails(setDoc(doc(db, `families/${FAM}/transactions/tx-1`),
    tx('papa', { createdBy: 'uid-kakak' })));
  await assertSucceeds(setDoc(doc(db, `families/${FAM}/transactions/tx-2`),
    tx('adek', { createdBy: 'uid-kakak', createdByMemberId: 'kakak' })));
});

test('transfer hanya dari diri sendiri, ke siapa pun', async () => {
  const db = kakak();
  const transfer = (from, to, uid = 'uid-kakak') => tx(from, {
    title: 'Transfer', type: 'transfer', categoryId: '',
    fromMemberId: from, toMemberId: to, createdBy: uid,
  });
  // Kakak -> Papa boleh (dari diri sendiri), atas nama Papa tidak.
  await assertSucceeds(setDoc(doc(db, `families/${FAM}/transactions/tr-1`), transfer('kakak', 'papa')));
  await assertFails(setDoc(doc(db, `families/${FAM}/transactions/tr-2`), transfer('papa', 'adek')));
  await assertSucceeds(setDoc(doc(db, `families/${FAM}/transactions/tr-3`), transfer('kakak', 'adek')));
  // Transfer sendiri boleh dihapus pengirimnya.
  await assertSucceeds(deleteDoc(doc(db, `families/${FAM}/transactions/tx-transfer`)));
  // Papa -> Kakak boleh; Papa membuat transfer atas nama Mama ditolak.
  await assertSucceeds(setDoc(doc(papa(), `families/${FAM}/transactions/tr-4`),
    transfer('papa', 'kakak', 'uid-papa')));
  await assertFails(setDoc(doc(papa(), `families/${FAM}/transactions/tr-5`),
    transfer('mama', 'kakak', 'uid-papa')));
});

test('Papa pun hanya dirinya dan Adek; nominal tidak sah ditolak', async () => {
  const db = papa();
  // Membuat untuk Kakak ditolak, untuk diri sendiri dan Adek boleh.
  await assertFails(setDoc(doc(db, `families/${FAM}/transactions/tx-untuk-kakak`),
    tx('kakak')));
  await assertSucceeds(setDoc(doc(db, `families/${FAM}/transactions/tx-untuk-papa`),
    tx('papa')));
  await assertSucceeds(setDoc(doc(db, `families/${FAM}/transactions/tx-untuk-adek`),
    tx('adek')));
  // Ubah/hapus transaksi Kakak ditolak.
  await assertFails(updateDoc(doc(db, `families/${FAM}/transactions/tx-kakak`), { amount: 1 }));
  await assertFails(deleteDoc(doc(db, `families/${FAM}/transactions/tx-kakak`)));
  await assertSucceeds(updateDoc(doc(db, `families/${FAM}/transactions/tx-papa`), { amount: 51000 }));
  // createdBy tidak boleh mengaku orang lain.
  await assertFails(setDoc(doc(db, `families/${FAM}/transactions/tx-ngaku`),
    tx('papa', { createdBy: 'uid-kakak' })));
  await assertFails(setDoc(doc(db, `families/${FAM}/transactions/tx-nol`), tx('papa', { amount: 0 })));
  await assertFails(setDoc(doc(db, `families/${FAM}/transactions/tx-neg`), tx('papa', { amount: -5000 })));
  await assertFails(setDoc(doc(db, `families/${FAM}/transactions/tx-des`), tx('papa', { amount: 5000.5 })));
  await assertFails(setDoc(doc(db, `families/${FAM}/transactions/tx-aneh`), tx('papa', { type: 'lainnya' })));
  await assertFails(setDoc(doc(db, `families/${FAM}/transactions/tx-hantu`), tx('tidak-ada')));
});

test('dokumen users tidak bisa dipakai naik peran atau pindah keluarga', async () => {
  const db = kakak();
  await assertFails(updateDoc(doc(db, 'users/uid-kakak'), { role: 'parent' }));
  await assertFails(updateDoc(doc(db, 'users/uid-kakak'), { familyId: 'keluarga2' }));
  await assertFails(updateDoc(doc(db, 'users/uid-kakak'), { memberId: 'papa' }));
  await assertSucceeds(updateDoc(doc(db, 'users/uid-kakak'), { name: 'Kakak Baru' }));
  await assertFails(getDoc(doc(db, 'users/uid-papa')));
  await assertFails(getDocs(collection(db, 'users')));
});

test('anggota dan kategori: Kakak kelola profil anak dan kategori', async () => {
  // Anggota biasa boleh menambah profil anak, bukan dewasa/admin.
  await assertSucceeds(setDoc(doc(kakak(), `families/${FAM}/members/baru`), {
    name: 'Baru', label: 'Adek', access: 'child', role: 'child',
    color: '#9C5E10', userId: null, openingBalance: 0, isActive: true,
  }));
  await assertFails(setDoc(doc(kakak(), `families/${FAM}/members/dewasa`), {
    name: 'Dewasa', label: 'Kakak', access: 'member', role: 'sibling',
    color: '#2E7D5B', userId: null, openingBalance: 0, isActive: true,
  }));
  await assertFails(setDoc(doc(kakak(), `families/${FAM}/members/admin-baru`), {
    name: 'Admin', label: 'Papa', access: 'admin', role: 'parent',
    color: '#1D6FB8', userId: null, openingBalance: 0, isActive: true,
  }));
  await assertSucceeds(setDoc(doc(papa(), `families/${FAM}/members/baru2`), {
    name: 'Baru2', role: 'child', color: '#9C5E10', openingBalance: 0, isActive: true,
  }));
  // Orang tua pun tidak bisa mengaitkan profil ke akun sembarangan.
  await assertFails(setDoc(doc(papa(), `families/${FAM}/members/siluman`), {
    name: 'Siluman', role: 'parent', color: '#1D6FB8', userId: 'uid-luar',
    openingBalance: 0, isActive: true,
  }));
  // Pengelola boleh menaikkan anggota lain; anggota tidak bisa menaikkan diri.
  await assertFails(updateDoc(doc(kakak(), `families/${FAM}/members/kakak`), { access: 'admin', role: 'parent' }));
  // Saldo awal: diri sendiri dan child boleh, dewasa lain ditolak.
  await assertSucceeds(updateDoc(doc(papa(), `families/${FAM}/members/adek`), {
    openingBalance: 20000,
    openingBalances: { tunai: 20000, ewallet: 0, bank: 0 },
  }));
  await assertSucceeds(updateDoc(doc(papa(), `families/${FAM}/members/papa`), {
    openingBalance: 100000,
    openingBalances: { tunai: 40000, ewallet: 10000, bank: 50000 },
  }));
  await assertFails(updateDoc(doc(papa(), `families/${FAM}/members/kakak`), {
    openingBalance: 1, openingBalances: { tunai: 1, ewallet: 0, bank: 0 },
  }));
  await assertSucceeds(updateDoc(doc(kakak(), `families/${FAM}/members/kakak`), {
    openingBalance: 5000, openingBalances: { tunai: 5000, ewallet: 0, bank: 0 },
  }));
  await assertFails(updateDoc(doc(kakak(), `families/${FAM}/members/papa`), {
    openingBalance: 1, openingBalances: { tunai: 1, ewallet: 0, bank: 0 },
  }));
  // Map yang jumlahnya tidak sama total, atau menyelundupkan nama, ditolak.
  await assertFails(updateDoc(doc(kakak(), `families/${FAM}/members/kakak`), {
    openingBalance: 9999, openingBalances: { tunai: 1, ewallet: 0, bank: 0 },
  }));
  await assertFails(updateDoc(doc(kakak(), `families/${FAM}/members/kakak`), {
    openingBalance: 5000, name: 'Nama Baru',
  }));
  // Nama/warna tetap orang tua saja.
  await assertFails(updateDoc(doc(kakak(), `families/${FAM}/members/kakak`), { name: 'X' }));
  await assertSucceeds(updateDoc(doc(papa(), `families/${FAM}/members/kakak`), { name: 'Kakak' }));
  // Anggota biasa menghapus profil anak kosong; dewasa ditolak.
  await assertSucceeds(deleteDoc(doc(kakak(), `families/${FAM}/members/baru`)));
  await assertFails(deleteDoc(doc(kakak(), `families/${FAM}/members/papa`)));
  await assertFails(deleteDoc(doc(kakak(), `families/${FAM}/members/mama`)));
  await assertFails(deleteDoc(doc(papa(), `families/${FAM}/members/papa`)));
  await assertSucceeds(setDoc(doc(kakak(), `families/${FAM}/categories/arisan`), {
    name: 'Arisan', type: 'expense', icon: 'star', color: '#607D8B',
    isSystem: false, isArchived: false,
  }));
  // Bug 1.3.1: kategori bawaan tidak dihapus permanen, tetapi
  // anggota/pengelola bisa mengarsipkan dan memulihkannya.
  await assertFails(deleteDoc(doc(kakak(), `families/${FAM}/categories/sys-belanja`)));
  await assertFails(deleteDoc(doc(papa(), `families/${FAM}/categories/sys-belanja`)));
  await assertSucceeds(updateDoc(doc(kakak(), `families/${FAM}/categories/sys-belanja`),
    { isArchived: true }));
  await assertSucceeds(updateDoc(doc(kakak(), `families/${FAM}/categories/sys-sekolah`),
    { isArchived: false }));
  // Penanda bawaan/jenis tidak bisa diubah untuk mengakali hapus.
  await assertFails(updateDoc(doc(kakak(), `families/${FAM}/categories/sys-belanja`),
    { isSystem: false }));
  await assertFails(updateDoc(doc(papa(), `families/${FAM}/categories/sys-belanja`),
    { type: 'income' }));
  // Custom boleh diarsipkan lalu dihapus permanen oleh anggota.
  await assertSucceeds(updateDoc(doc(kakak(), `families/${FAM}/categories/hobi`),
    { isArchived: true }));
  await assertSucceeds(deleteDoc(doc(kakak(), `families/${FAM}/categories/hobi`)));
  await assertFails(deleteDoc(doc(luar(), `families/${FAM}/categories/arisan`)));
});

test('undangan tidak bisa didaftar; hanya orang tua membuat, maks 3 hari', async () => {
  await assertFails(getDocs(collection(kakak(), `families/${FAM}/invites`)));
  await assertFails(getDoc(doc(kakak(), `families/${FAM}/invites/ABCD1234`)));
  await assertFails(getDocs(collection(luar(), `families/${FAM}/invites`)));
  await assertSucceeds(getDocs(collection(papa(), `families/${FAM}/invites`)));
  const invite = (days) => ({
    familyId: FAM, role: 'sibling', memberName: 'Kakak', isUsed: false, createdBy: 'uid-papa',
    expiredAt: Timestamp.fromMillis(Date.now() + days * day),
  });
  await assertSucceeds(setDoc(doc(papa(), `families/${FAM}/invites/BARU1234`), invite(3)));
  await assertFails(setDoc(doc(papa(), `families/${FAM}/invites/LAMA1234`), invite(30)));
  await assertFails(setDoc(doc(papa(), `families/${FAM}/invites/PENDEK`), invite(1)));
  await assertFails(setDoc(doc(kakak(), `families/${FAM}/invites/KAKAK123`), invite(1)));
});

async function buatAkunMenunggu(uid, email) {
  const db = env.authenticatedContext(uid, { email }).firestore();
  await assertSucceeds(setDoc(doc(db, `users/${uid}`), { name: 'Calon', email }));
  return db;
}

function gabung(db, uid, code, role = 'sibling', name = 'Kakak', fam = FAM) {
  return runTransaction(db, async (t) => {
    const inviteRef = doc(db, `families/${fam}/invites/${code}`);
    const snap = await t.get(inviteRef);
    if (!snap.exists()) throw new Error('undangan tidak ada');
    t.update(inviteRef, { isUsed: true });
    if (role === 'parent') t.update(doc(db, `families/${fam}`), { needsParent: false });
    t.set(doc(db, `families/${fam}/members/member-${uid}`), {
      name, role, color: '#2E7D5B', userId: uid,
      inviteCode: code, openingBalance: 0, isActive: true,
    });
    t.set(doc(db, `users/${uid}`),
      { familyId: fam, memberId: `member-${uid}`, role }, { merge: true });
  });
}

test('gabung dengan undangan sah berhasil dan hanya sekali pakai', async () => {
  const db = await buatAkunMenunggu('uid-calon', 'calon@test.id');
  // Calon anggota bisa mengambil kode persis yang ia ketik, bukan daftarnya.
  await assertSucceeds(getDoc(doc(db, `families/${FAM}/invites/ABCD1234`)));
  await assertFails(getDocs(collection(db, `families/${FAM}/invites`)));
  await assertSucceeds(gabung(db, 'uid-calon', 'ABCD1234'));
  await assertSucceeds(getDocs(collection(db, `families/${FAM}/transactions`)));

  const db2 = await buatAkunMenunggu('uid-calon2', 'calon2@test.id');
  await assertFails(gabung(db2, 'uid-calon2', 'ABCD1234'));
});

test('gabung tanpa undangan sah, kedaluwarsa, atau peran dinaikkan ditolak', async () => {
  const db = await buatAkunMenunggu('uid-penyusup', 'penyusup@test.id');
  await assert.rejects(gabung(db, 'uid-penyusup', 'TIDAKADA'));
  await assertFails(gabung(db, 'uid-penyusup', 'KEDALUAR'));
  // Undangan sibling tidak bisa dipakai jadi orang tua.
  await assertFails(gabung(db, 'uid-penyusup', 'ABCD1234', 'parent'));
  // Membuat anggota langsung tanpa undangan juga ditolak.
  await assertFails(setDoc(doc(db, `families/${FAM}/members/penyusup`), {
    name: 'Penyusup', role: 'parent', color: '#1D6FB8', userId: 'uid-penyusup',
    openingBalance: 0, isActive: true,
  }));
});

test('daftar dan buat keluarga dalam satu batch berhasil', async () => {
  const db = env.authenticatedContext('uid-baru', { email: 'baru@test.id' }).firestore();
  const batch = writeBatch(db);
  batch.set(doc(db, 'families/keluarga-baru'), {
    name: 'Keluarga', createdBy: 'uid-baru', needsParent: false, isActive: true,
    createdAt: serverTimestamp(),
  });
  batch.set(doc(db, 'families/keluarga-baru/members/member-baru'), {
    name: 'Baru', role: 'parent', color: '#1D6FB8', userId: 'uid-baru',
    openingBalance: 0, isActive: true, createdAt: serverTimestamp(),
  });
  batch.set(doc(db, 'users/uid-baru'), {
    name: 'Baru', email: 'baru@test.id', familyId: 'keluarga-baru',
    role: 'parent', memberId: 'member-baru', createdAt: serverTimestamp(),
  });
  await assertSucceeds(batch.commit());
});

test('mengaku keluarga orang lain saat daftar ditolak', async () => {
  const db = env.authenticatedContext('uid-ngaku', { email: 'ngaku@test.id' }).firestore();
  await assertFails(setDoc(doc(db, 'users/uid-ngaku'), {
    name: 'Ngaku', email: 'ngaku@test.id', familyId: FAM,
    role: 'parent', memberId: 'papa',
  }));
});

test('daftar sebagai Kakak: sibling, profil Adek ikut, bootstrap undangan Papa', async () => {
  const db = env.authenticatedContext('uid-arkan', { email: 'arkan@test.id' }).firestore();
  const batch = writeBatch(db);
  batch.set(doc(db, 'families/keluarga-asli'), {
    name: 'Keluarga', createdBy: 'uid-arkan', needsParent: true, isActive: true,
    createdAt: serverTimestamp(),
  });
  batch.set(doc(db, 'families/keluarga-asli/members/kakak'), {
    name: 'Kakak', role: 'sibling', color: '#2E7D5B', userId: 'uid-arkan',
    openingBalance: 0, isActive: true, createdAt: serverTimestamp(),
  });
  batch.set(doc(db, 'families/keluarga-asli/members/adek'), {
    name: 'Adek', role: 'child', color: '#9C5E10', userId: null,
    openingBalance: 0, isActive: true, createdAt: serverTimestamp(),
  });
  batch.set(doc(db, 'users/uid-arkan'), {
    name: 'Kakak', email: 'arkan@test.id', familyId: 'keluarga-asli',
    role: 'sibling', memberId: 'kakak', createdAt: serverTimestamp(),
  });
  await assertSucceeds(batch.commit());

  // Kakak pembuat hanya boleh mengundang orang tua, bukan Kakak lain.
  const invite = (role, memberName) => ({
    familyId: 'keluarga-asli', role, memberName, isUsed: false,
    createdBy: 'uid-arkan',
    expiredAt: Timestamp.fromMillis(Date.now() + 2 * day),
  });
  await assertSucceeds(setDoc(doc(db, 'families/keluarga-asli/invites/PAPA1234'),
    invite('parent', 'Papa')));
  await assertFails(setDoc(doc(db, 'families/keluarga-asli/invites/KAKAK999'),
    invite('sibling', 'Kakak')));
  // Label bebas boleh, tetapi bootstrap tetap hanya hak pengelola.
  await assertSucceeds(setDoc(doc(db, 'families/keluarga-asli/invites/SALAH123'),
    invite('parent', 'Suami')));

  // Papa gabung dengan nama profil dari undangan; nama lain ditolak.
  const dbSalah = await buatAkunMenunggu('uid-salah', 'salah@test.id');
  await assertFails(gabung(dbSalah, 'uid-salah', 'PAPA1234', 'parent', 'Mama', 'keluarga-asli'));
  const dbPapa = await buatAkunMenunggu('uid-papa-asli', 'papa-asli@test.id');
  await assertSucceeds(gabung(dbPapa, 'uid-papa-asli', 'PAPA1234', 'parent', 'Papa', 'keluarga-asli'));

  // Bootstrap tertutup: Kakak tidak lagi bisa membuat undangan.
  await assertFails(setDoc(doc(db, 'families/keluarga-asli/invites/MAMA1234'),
    invite('parent', 'Mama')));
  // Dan Kakak tetap tidak bisa mencatat untuk Papa.
  await assertFails(setDoc(doc(db, 'families/keluarga-asli/transactions/tx-1'),
    tx('member-uid-papa-asli', { createdBy: 'uid-arkan', createdByMemberId: 'kakak' })));
  await assertSucceeds(setDoc(doc(db, 'families/keluarga-asli/transactions/tx-2'),
    tx('adek', { createdBy: 'uid-arkan', createdByMemberId: 'kakak' })));
});

test('kode bot: orang tua semua dewasa, Kakak hanya dirinya, maks 1 hari', async () => {
  const hash = 'a'.repeat(64);
  const code = (memberId, createdBy, days = 1, extra = {}) => ({
    memberId, familyId: FAM, codeHash: hash, createdBy, usedAt: null,
    createdAt: serverTimestamp(),
    expiresAt: Timestamp.fromMillis(Date.now() + days * day), ...extra,
  });
  // Papa membuat kode untuk Papa dan Kakak boleh.
  await assertSucceeds(setDoc(doc(papa(), `families/${FAM}/waLinkCodes/${hash}`),
    code('papa', 'uid-papa')));
  await assertSucceeds(setDoc(doc(papa(), `families/${FAM}/waLinkCodes/${'b'.repeat(64)}`),
    code('kakak', 'uid-papa', 1, { codeHash: 'b'.repeat(64) })));
  // Kakak membuat kode sendiri boleh, untuk Papa ditolak.
  await assertSucceeds(setDoc(doc(kakak(), `families/${FAM}/waLinkCodes/${'c'.repeat(64)}`),
    code('kakak', 'uid-kakak', 1, { codeHash: 'c'.repeat(64) })));
  await assertFails(setDoc(doc(kakak(), `families/${FAM}/waLinkCodes/${'d'.repeat(64)}`),
    code('papa', 'uid-kakak', 1, { codeHash: 'd'.repeat(64) })));
  // Child tidak punya kode bot; kedaluwarsa lebih dari 1 hari ditolak;
  // hash tidak cocok id dokumen ditolak.
  await assertFails(setDoc(doc(papa(), `families/${FAM}/waLinkCodes/${'e'.repeat(64)}`),
    code('adek', 'uid-papa', 1, { codeHash: 'e'.repeat(64) })));
  await assertFails(setDoc(doc(papa(), `families/${FAM}/waLinkCodes/${'f'.repeat(64)}`),
    code('papa', 'uid-papa', 3, { codeHash: 'f'.repeat(64) })));
  await assertFails(setDoc(doc(papa(), `families/${FAM}/waLinkCodes/${'0'.repeat(64)}`),
    code('papa', 'uid-papa', 1, { codeHash: '1'.repeat(64) })));
});

test('waLinks: baca keluarga sendiri, cabut sesuai hak, isolasi antar-keluarga', async () => {
  // Anggota keluarga membaca status tautan keluarganya.
  await assertSucceeds(getDocs(collection(kakak(), `families/${FAM}/waLinks`)));
  await assertSucceeds(getDocs(collection(papa(), `families/${FAM}/waLinkCodes`)));
  // Keluarga B tidak bisa membaca waLinks/kode keluarga A, dan sebaliknya.
  await assertFails(getDocs(collection(luar(), `families/${FAM}/waLinks`)));
  await assertFails(getDoc(doc(luar(), `families/${FAM}/waLinks/papa`)));
  await assertFails(getDocs(collection(luar(), `families/${FAM}/waLinkCodes`)));
  await assertFails(getDocs(collection(papa(), 'families/keluarga2/waLinks')));
  await assertFails(getDoc(doc(papa(), 'families/keluarga2/waLinks/luar')));
  // Aplikasi tidak bisa membuat tautan sendiri (itu tugas bot).
  await assertFails(setDoc(doc(papa(), `families/${FAM}/waLinks/mama`), {
    phone: '6281100000002', familyId: FAM, revoked: false,
  }));
  // Kakak mencabut miliknya boleh, milik Papa ditolak; Papa mencabut
  // milik Kakak boleh. Cabut hanya mengubah revoked jadi true.
  await assertFails(updateDoc(doc(kakak(), `families/${FAM}/waLinks/papa`),
    { revoked: true }));
  await assertSucceeds(updateDoc(doc(kakak(), `families/${FAM}/waLinks/kakak`),
    { revoked: true }));
  await assertFails(updateDoc(doc(papa(), `families/${FAM}/waLinks/papa`),
    { phone: '6289999999999' }));
  await assertSucceeds(updateDoc(doc(papa(), `families/${FAM}/waLinks/papa`),
    { revoked: true }));
  // Penanda revoked tidak bisa dihapus dari aplikasi.
  await assertFails(deleteDoc(doc(papa(), `families/${FAM}/waLinks/papa`)));
});

test('indeks global bot: tidak terbaca user, buat kode dan cabut sesuai hak', async () => {
  const hash = 'a'.repeat(64);
  const codeIndex = (memberId, createdBy, familyId = FAM, days = 1) => ({
    memberId, familyId, codeHash: hash, createdBy, usedAt: null,
    createdAt: serverTimestamp(),
    expiresAt: Timestamp.fromMillis(Date.now() + days * day),
  });
  // Papa membuat indeks kode untuk Kakak boleh; Kakak untuk Papa
  // ditolak; keluarga B membuat indeks atas nama keluarga A ditolak.
  await assertSucceeds(setDoc(doc(papa(), `waLinkCodeIndex/${hash}`),
    codeIndex('kakak', 'uid-papa')));
  await assertFails(setDoc(doc(kakak(), `waLinkCodeIndex/${'b'.repeat(64)}`),
    { ...codeIndex('papa', 'uid-kakak'), codeHash: 'b'.repeat(64) }));
  await assertFails(setDoc(doc(luar(), `waLinkCodeIndex/${'c'.repeat(64)}`),
    { ...codeIndex('papa', 'uid-luar'), codeHash: 'c'.repeat(64) }));
  // Indeks tidak bisa dibaca/didaftar siapa pun, termasuk pemiliknya.
  await assertFails(getDoc(doc(papa(), `waLinkCodeIndex/${hash}`)));
  await assertFails(getDocs(collection(papa(), 'waLinkCodeIndex')));
  await assertFails(getDocs(collection(luar(), 'waPhoneIndex')));
  // Indeks kode tidak diubah/dihapus dari aplikasi.
  await assertFails(updateDoc(doc(papa(), `waLinkCodeIndex/${hash}`),
    { usedAt: serverTimestamp() }));
  await assertFails(deleteDoc(doc(papa(), `waLinkCodeIndex/${hash}`)));

  // Indeks nomor aktif hanya ditulis bot: aplikasi tidak bisa
  // membuat tautan aktif, hanya penanda revoked yang ia kelola.
  const phoneHash = 'd'.repeat(64);
  await assertFails(setDoc(doc(papa(), `waPhoneIndex/${phoneHash}`),
    { familyId: FAM, memberId: 'papa', revoked: false }));
  await assertFails(setDoc(doc(kakak(), `waPhoneIndex/${phoneHash}`),
    { familyId: FAM, memberId: 'papa', revoked: true }));
  await assertFails(setDoc(doc(luar(), `waPhoneIndex/${phoneHash}`),
    { familyId: FAM, memberId: 'papa', revoked: true }));
  await assertSucceeds(setDoc(doc(papa(), `waPhoneIndex/${phoneHash}`),
    { familyId: FAM, memberId: 'papa', revoked: true }));

  // Cabut indeks aktif yang ditulis bot: pengelola boleh, yang
  // bukan pengelola dan pemindahan keluarga ditolak.
  await env.withSecurityRulesDisabled(async (ctx) => {
    await setDoc(doc(ctx.firestore(), `waPhoneIndex/${'e'.repeat(64)}`),
      { familyId: FAM, memberId: 'kakak', revoked: false, linkedAtMs: 1 });
  });
  await assertFails(updateDoc(doc(luar(), `waPhoneIndex/${'e'.repeat(64)}`),
    { revoked: true }));
  await assertFails(updateDoc(doc(kakak(), `waPhoneIndex/${'e'.repeat(64)}`),
    { revoked: true, familyId: 'keluarga2' }));
  await assertSucceeds(updateDoc(doc(kakak(), `waPhoneIndex/${'e'.repeat(64)}`),
    { revoked: true }));
  await assertFails(deleteDoc(doc(papa(), `waPhoneIndex/${'e'.repeat(64)}`)));
  await assertFails(getDoc(doc(papa(), `waPhoneIndex/${'e'.repeat(64)}`)));
});

test('bot nomor sendiri: QR/status hanya keluarga sendiri, pairing orang tua saja', async () => {
  // Anggota keluarga membaca status/QR keluarganya (Kakak boleh lihat).
  await assertSucceeds(getDoc(doc(papa(), `families/${FAM}/waBotPrivate/main`)));
  await assertSucceeds(getDoc(doc(kakak(), `families/${FAM}/waBotPrivate/main`)));
  // Keluarga B tidak bisa membaca QR/status keluarga A, dan sebaliknya.
  await assertFails(getDoc(doc(luar(), `families/${FAM}/waBotPrivate/main`)));
  await assertFails(getDoc(doc(papa(), 'families/keluarga2/waBotPrivate/main')));
  await assertFails(getDocs(collection(luar(), `families/${FAM}/waBotPrivate`)));
  // Aplikasi tidak bisa menulis status/QR (itu wilayah bot).
  await assertFails(setDoc(doc(papa(), `families/${FAM}/waBotPrivate/main`), {
    status: 'terhubung',
  }));
  // Orang tua meminta pairing dan putus.
  await assertSucceeds(setDoc(doc(papa(), `waBotRequests/${FAM}`), {
    action: 'pair', requestedBy: 'uid-papa', requestedAt: serverTimestamp(),
  }));
  await assertSucceeds(setDoc(doc(papa(), `waBotRequests/${FAM}`), {
    action: 'disconnect', requestedBy: 'uid-papa',
    requestedAt: serverTimestamp(),
  }));
  // Kakak tidak bisa menghubungkan/memutuskan, keluarga lain juga tidak.
  await assertFails(setDoc(doc(kakak(), `waBotRequests/${FAM}`), {
    action: 'pair', requestedBy: 'uid-kakak', requestedAt: serverTimestamp(),
  }));
  await assertFails(setDoc(doc(luar(), `waBotRequests/${FAM}`), {
    action: 'pair', requestedBy: 'uid-luar', requestedAt: serverTimestamp(),
  }));
  await assertFails(setDoc(doc(papa(), 'waBotRequests/keluarga2'), {
    action: 'pair', requestedBy: 'uid-papa', requestedAt: serverTimestamp(),
  }));
  // Aksi tidak dikenal dan kolom ekstra ditolak; permintaan tidak terbaca user.
  await assertFails(setDoc(doc(papa(), `waBotRequests/${FAM}`), {
    action: 'restart', requestedBy: 'uid-papa',
    requestedAt: serverTimestamp(),
  }));
  await assertFails(getDoc(doc(papa(), `waBotRequests/${FAM}`)));
});


test('peran bebas: banyak anggota sejenis, label bebas, isolasi keluarga', async () => {
  const db = papa();
  for (const [id, name, label, access, role] of [
    ['kakak2', 'Sinta', 'Kakak', 'member', 'sibling'],
    ['kos', 'Rian', 'Anak kos', 'member', 'sibling'],
    ['adek2', 'Dede', 'Adek', 'child', 'child'],
  ]) {
    await assertSucceeds(setDoc(doc(db, `families/${FAM}/members/${id}`), {
      name, label, access, role, color: '#2E7D5B', userId: null,
      openingBalance: 0, isActive: true,
    }));
  }
  // Anggota biasa hanya menambah profil anak; keluarga lain terisolasi.
  await assertSucceeds(setDoc(doc(kakak(), `families/${FAM}/members/adek3`), {
    name: 'Tiga', label: 'Adek', access: 'child', role: 'child',
    color: '#9C5E10', userId: null, openingBalance: 0, isActive: true,
  }));
  await assertFails(setDoc(doc(kakak(), `families/${FAM}/members/siluman2`), {
    name: 'X', label: 'Kakak', access: 'member', role: 'sibling',
    color: '#000000', userId: null, openingBalance: 0, isActive: true,
  }));
  await assertFails(deleteDoc(doc(luar(), `families/${FAM}/members/kos`)));
  // Undangan label bebas untuk profil tujuan yang sudah ada.
  await assertSucceeds(setDoc(doc(db, `families/${FAM}/invites/KOS12345`), {
    familyId: FAM, role: 'sibling', access: 'member', label: 'Anak kos',
    memberName: 'Rian', memberId: 'kos', isUsed: false,
    createdBy: 'uid-papa',
    expiredAt: Timestamp.fromMillis(Date.now() + 2 * day),
  }));
  // Klaim profil lama: memberId sama, riwayat adek tetap menunjuk profil itu.
  await assertSucceeds(setDoc(doc(db, `families/${FAM}/invites/FAFA1234`), {
    familyId: FAM, role: 'sibling', access: 'member', label: 'Adek',
    memberName: 'Adek', memberId: 'adek', isUsed: false,
    createdBy: 'uid-papa',
    expiredAt: Timestamp.fromMillis(Date.now() + 2 * day),
  }));
  await assertFails(setDoc(doc(kakak(), `families/${FAM}/invites/FAFA9999`), {
    familyId: FAM, role: 'sibling', access: 'member', label: 'Adek',
    memberName: 'Adek', memberId: 'adek', isUsed: false,
    createdBy: 'uid-kakak',
    expiredAt: Timestamp.fromMillis(Date.now() + 2 * day),
  }));
  const dbFafa = await buatAkunMenunggu('uid-fafa', 'fafa@test.id');
  await assertSucceeds(runTransaction(dbFafa, async (t) => {
    const inviteRef = doc(dbFafa, `families/${FAM}/invites/FAFA1234`);
    await t.get(inviteRef);
    t.update(inviteRef, { isUsed: true });
    t.update(doc(dbFafa, `families/${FAM}/members/adek`), {
      name: 'Adek', label: 'Adek', access: 'member', role: 'sibling',
      userId: 'uid-fafa', inviteCode: 'FAFA1234', isActive: true,
    });
    t.set(doc(dbFafa, 'users/uid-fafa'), {
      familyId: FAM, memberId: 'adek', role: 'sibling', access: 'member',
    }, { merge: true });
  }));
  const member = await getDoc(doc(dbFafa, `families/${FAM}/members/adek`));
  assert.equal(member.data().access, 'member');
  const oldTx = await getDoc(doc(dbFafa, `families/${FAM}/transactions/tx-adek`));
  assert.equal(oldTx.data().forMemberId, 'adek');
  // Sekali pakai: akun lain tidak bisa mengklaim ulang kode yang sama.
  const dbLain = await buatAkunMenunggu('uid-lain', 'lain@test.id');
  await assertFails(runTransaction(dbLain, async (t) => {
    const inviteRef = doc(dbLain, `families/${FAM}/invites/FAFA1234`);
    await t.get(inviteRef);
    t.update(inviteRef, { isUsed: true });
    t.update(doc(dbLain, `families/${FAM}/members/adek`), {
      userId: 'uid-lain', inviteCode: 'FAFA1234',
    });
    t.set(doc(dbLain, 'users/uid-lain'), {
      familyId: FAM, memberId: 'adek', role: 'sibling', access: 'member',
    }, { merge: true });
  }));
});

test('hapus anggota: pengelola saja, lepas akun, nonaktif riwayat utuh', async () => {
  const db = papa();
  // Profil kosong boleh dihapus permanen oleh pengelola.
  await assertSucceeds(setDoc(doc(db, `families/${FAM}/members/kosong`), {
    name: 'Kosong', label: 'Kakak', access: 'member', role: 'sibling',
    color: '#2E7D5B', userId: null, openingBalance: 0, isActive: true,
  }));
  await assertSucceeds(deleteDoc(doc(db, `families/${FAM}/members/kosong`)));
  // Anggota bertransaksi dinonaktifkan + akun dilepas (berurutan,
  // seperti aplikasi; batch besar melewati batas baca rules).
  await assertSucceeds(setDoc(doc(db, `families/${FAM}/waLinks/kakak`),
    { revoked: true }, { merge: true }));
  await assertSucceeds(updateDoc(doc(db, `families/${FAM}/members/kakak`), {
    isActive: false, userId: null,
  }));
  await assertSucceeds(updateDoc(doc(db, 'users/uid-kakak'), {
    familyId: null, memberId: null, role: null, access: null,
  }));
  const txSnap = await getDoc(doc(db, `families/${FAM}/transactions/tx-kakak`));
  assert.equal(txSnap.data().forMemberId, 'kakak');
  // Anggota biasa tidak bisa melepas akun orang lain.
  await assertFails(updateDoc(doc(kakak(), 'users/uid-papa'), {
    familyId: null, memberId: null, role: null, access: null,
  }));
});


test('anggota biasa menghapus Adek: kosong permanen, berriwayat nonaktif', async () => {
  const db = kakak();
  // Undangan klaim Adek dibuat pengelola; Kakak tetap tidak bisa
  // membuat kode klaim, tetapi bisa membatalkannya saat menghapus.
  await assertSucceeds(setDoc(doc(papa(), `families/${FAM}/invites/CLAIM123`), {
    familyId: FAM, role: 'sibling', access: 'member', label: 'Adek',
    memberName: 'Adek', memberId: 'adek', isUsed: false,
    createdBy: 'uid-papa',
    expiredAt: Timestamp.fromMillis(Date.now() + 2 * day),
  }));
  await assertFails(setDoc(doc(db, `families/${FAM}/invites/CLAIM999`), {
    familyId: FAM, role: 'sibling', access: 'member', label: 'Adek',
    memberName: 'Adek', memberId: 'adek', isUsed: false,
    createdBy: 'uid-kakak',
    expiredAt: Timestamp.fromMillis(Date.now() + 2 * day),
  }));
  // Alur aplikasi berurutan: cabut bot, batalkan undangan profil
  // anak, lalu nonaktifkan karena Adek punya transaksi.
  await assertSucceeds(setDoc(doc(db, `families/${FAM}/waLinks/adek`),
    { revoked: true }, { merge: true }));
  const invites = await assertSucceeds(getDocs(query(
    collection(db, `families/${FAM}/invites`),
    where('memberId', '==', 'adek'))));
  // Query aplikasi menyaring memberId; rules list di atas hanya
  // membuka dokumen undangan profil anak untuk anggota biasa.
  await assertFails(getDocs(collection(db, `families/${FAM}/invites`)));
  assert.ok(invites.docs.some((d) => d.id === 'CLAIM123'));
  await assertSucceeds(deleteDoc(doc(db, `families/${FAM}/invites/CLAIM123`)));
  await assertSucceeds(updateDoc(doc(db, `families/${FAM}/members/adek`), {
    isActive: false, userId: null,
  }));
  const member = await getDoc(doc(db, `families/${FAM}/members/adek`));
  assert.equal(member.data().isActive, false);
  const txSnap = await getDoc(doc(db, `families/${FAM}/transactions/tx-adek`));
  assert.equal(txSnap.data().forMemberId, 'adek');
  // Dewasa/admin dan keluarga lain tetap ditolak.
  await assertFails(updateDoc(doc(db, `families/${FAM}/members/papa`), {
    isActive: false, userId: null,
  }));
  await assertFails(deleteDoc(doc(db, `families/${FAM}/members/mama`)));
  await assertFails(deleteDoc(doc(luar(), `families/${FAM}/members/adek`)));
  // Profil anak kosong lain dihapus permanen oleh anggota biasa.
  await assertSucceeds(setDoc(doc(db, `families/${FAM}/members/adek-kosong`), {
    name: 'Kosong', label: 'Adek', access: 'child', role: 'child',
    color: '#9C5E10', userId: null, openingBalance: 0, isActive: true,
  }));
  await assertSucceeds(deleteDoc(doc(db, `families/${FAM}/members/adek-kosong`)));
});
