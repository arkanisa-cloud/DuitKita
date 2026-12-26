import { test } from 'node:test';
import assert from 'node:assert/strict';
import {
  codeHash, parseDaftar, validLinkCode, resolveSender, seedPlan,
  phoneHash, planPhoneIndex, createAttemptLimiter,
} from './links.js';

const members = [
  { id: 'papa', name: 'Papa', role: 'parent' },
  { id: 'mama', name: 'Mama', role: 'parent' },
  { id: 'kakak', name: 'Kakak', role: 'sibling' },
  { id: 'fafa', name: 'Fafa', role: 'child' },
];
const allowlist = new Map([
  ['6281100000001', 'Papa'],
  ['6281100000002', 'Mama'],
  ['6281100000003', 'Kakak'],
]);

test('parseDaftar hanya perintah daftar dengan kode 8 karakter', () => {
  assert.equal(parseDaftar('daftar abcd1234'), 'ABCD1234');
  assert.equal(parseDaftar('  Daftar ABCD1234 '), 'ABCD1234');
  assert.equal(parseDaftar('daftar pendek'), null);
  assert.equal(parseDaftar('belanja dapur 50rb'), null);
  assert.equal(codeHash('abcd1234'), codeHash('ABCD1234'));
  assert.equal(codeHash('ABCD1234').length, 64);
});

test('kode sah, kedaluwarsa, dan sudah dipakai', () => {
  const now = Date.now();
  const doc = { memberId: 'mama', expiresAt: now + 3600e3, usedAt: null };
  assert.equal(validLinkCode(doc, now), 'mama');
  assert.equal(validLinkCode({ ...doc, expiresAt: now - 1 }, now), null);
  assert.equal(validLinkCode({ ...doc, usedAt: now }, now), null);
  assert.equal(validLinkCode(null, now), null);
  assert.equal(validLinkCode({ expiresAt: now + 1 }, now), null);
});

test('pengirim dari waLinks, env cadangan, dan nomor tak dikenal', () => {
  const links = [{ memberId: 'mama', phone: '6281299990002', revoked: false }];
  // Nomor baru Mama dari pendaftaran kode dikenali.
  assert.equal(resolveSender({
    number: '6281299990002', links, members, allowlist,
  })?.id, 'mama');
  // Nomor lama Mama di env tidak hidup lagi sesudah terganti.
  assert.equal(resolveSender({
    number: '6281100000002', links, members, allowlist,
  }), null);
  // Papa belum punya waLinks: env cadangan tetap jalan.
  assert.equal(resolveSender({
    number: '6281100000001', links, members, allowlist,
  })?.id, 'papa');
  // Nomor asing tidak dilayani.
  assert.equal(resolveSender({
    number: '6287777777777', links, members, allowlist,
  }), null);
});

test('cabut tidak hidup lagi dari env', () => {
  const links = [{ memberId: 'papa', phone: '6281100000001', revoked: true }];
  assert.equal(resolveSender({
    number: '6281100000001', links, members, allowlist,
  }), null);
  // Seed juga tidak menimpa penanda revoked.
  assert.deepEqual(seedPlan({ allowlist, members, links }), [
    { memberId: 'mama', phone: '6281100000002' },
    { memberId: 'kakak', phone: '6281100000003' },
  ]);
});

test('seedPlan hanya anggota dewasa tanpa tautan, nomor tak dobel', () => {
  assert.deepEqual(seedPlan({ allowlist, members, links: [] }), [
    { memberId: 'papa', phone: '6281100000001' },
    { memberId: 'mama', phone: '6281100000002' },
    { memberId: 'kakak', phone: '6281100000003' },
  ]);
  const links = [{ memberId: 'kakak', phone: '6281100000001', revoked: false }];
  assert.deepEqual(seedPlan({ allowlist, members, links }), [
    { memberId: 'mama', phone: '6281100000002' },
  ]);
});

test('isolasi dua keluarga: indeks nomor menentukan keluarganya', () => {
  // Nomor sama pernah di keluarga A (dicabut), kini aktif di B:
  // indeks menunjuk B, bukan A.
  const scanned = [
    { familyId: 'keluarga-a', memberId: 'papa', phone: '6281',
      revoked: true, linkedAtMs: 100 },
    { familyId: 'keluarga-b', memberId: 'teman', phone: '6281',
      revoked: false, linkedAtMs: 200 },
  ];
  assert.deepEqual(planPhoneIndex(scanned), [{
    hash: phoneHash('6281'), familyId: 'keluarga-b', memberId: 'teman',
    revoked: false, linkedAtMs: 200,
  }]);
  // Pengirim keluarga B tidak dikenali sebagai anggota keluarga A.
  const membersB = [{ id: 'teman', name: 'Teman', role: 'parent' }];
  assert.equal(resolveSender({
    number: '6281',
    links: [{ memberId: 'teman', phone: '6281', revoked: false }],
    members: membersB,
    allowlist: new Map(),
  })?.id, 'teman');
  assert.equal(resolveSender({
    number: '6281',
    links: [{ memberId: 'teman', phone: '6281', revoked: false }],
    members, // anggota keluarga A: id teman tidak ada di sini
    allowlist: new Map(),
  }), null);
});

test('seed indeks: hilang diisi, revoked ditandai, yang baru menang', () => {
  const scanned = [
    { familyId: 'a', memberId: 'papa', phone: '6281100000001',
      revoked: false, linkedAtMs: 100 },
    { familyId: 'a', memberId: 'mama', phone: '6281100000002',
      revoked: true, linkedAtMs: 100 },
    { familyId: 'a', memberId: 'kakak', phone: '6281100000003',
      revoked: false, linkedAtMs: 100 },
  ];
  // Indeks hilang semua: aktif diisi, revoked jadi penanda.
  const writes = planPhoneIndex(scanned);
  assert.equal(writes.length, 3);
  assert.equal(writes.find((w) => w.memberId === 'mama').revoked, true);
  assert.equal(writes.find((w) => w.memberId === 'papa').hash,
    phoneHash('6281100000001'));
  // Indeks kakak sudah benar: tidak ditulis ulang.
  const existing = new Map([[phoneHash('6281100000003'), {
    familyId: 'a', memberId: 'kakak', revoked: false, linkedAtMs: 100,
  }]]);
  assert.equal(planPhoneIndex(scanned, existing)
    .some((w) => w.memberId === 'kakak'), false);
  // Nomor terganti: indeks menunjuk pendaftaran yang lebih baru di
  // keluarga lain, pindai lama tidak menimpanya.
  const moved = new Map([[phoneHash('6281100000001'), {
    familyId: 'b', memberId: 'teman', revoked: false, linkedAtMs: 500,
  }]]);
  assert.equal(planPhoneIndex(scanned, moved)
    .some((w) => w.hash === phoneHash('6281100000001')), false);
  // Cabut sesudah indeks aktif: penanda revoked ditulis.
  const active = new Map([[phoneHash('6281100000002'), {
    familyId: 'a', memberId: 'mama', revoked: false, linkedAtMs: 50,
  }]]);
  assert.deepEqual(planPhoneIndex(scanned, active)
    .find((w) => w.memberId === 'mama'), {
    hash: phoneHash('6281100000002'), familyId: 'a', memberId: 'mama',
    revoked: true, linkedAtMs: 100,
  });
});

test('fallback env saat indeks hilang, tapi tidak sesudah cabut/ganti', () => {
  // Indeks hilang/gagal: nomor env keluarga Arkan tetap dilayani.
  assert.equal(resolveSender({
    number: '6281100000001', links: [], members, allowlist,
  })?.id, 'papa');
  // Sesudah dicabut, env tidak menghidupkan lagi.
  assert.equal(resolveSender({
    number: '6281100000001',
    links: [{ memberId: 'papa', phone: '6281100000001', revoked: true }],
    members, allowlist,
  }), null);
  // Sesudah ganti nomor lewat kode, nomor env lama mati.
  assert.equal(resolveSender({
    number: '6281100000001',
    links: [{ memberId: 'papa', phone: '6281299990001', revoked: false }],
    members, allowlist,
  }), null);
});

test('pembatas percobaan kode salah per nomor', () => {
  const limiter = createAttemptLimiter({ max: 3, windowMs: 1000 });
  const now = Date.now();
  assert.equal(limiter.blocked('6281', now), false);
  limiter.record('6281', now);
  limiter.record('6281', now);
  assert.equal(limiter.blocked('6281', now), false);
  limiter.record('6281', now);
  assert.equal(limiter.blocked('6281', now), true);
  assert.equal(limiter.blocked('6282', now), false);
  assert.equal(limiter.blocked('6281', now + 1001), false);
});
