import { test } from 'node:test';
import assert from 'node:assert/strict';
import { parseMessage } from './parser.js';

const ctx = { senderName: 'Mama',
  memberNames: ['Papa', 'Mama', 'Kakak', 'Adek'] };
const parse = (text, extra = {}) => parseMessage(text, { ...ctx, ...extra });

test('nominal Indonesia berbagai format', () => {
  assert.equal(parse('belanja dapur 50rb').amount, 50000);
  assert.equal(parse('belanja 50 ribu').amount, 50000);
  assert.equal(parse('belanja 50.000').amount, 50000);
  assert.equal(parse('belanja Rp50.000').amount, 50000);
  assert.equal(parse('gaji 8,5jt').amount, 8500000);
  assert.equal(parse('gaji 1,5 juta').amount, 1500000);
  assert.equal(parse('jajan 50000').amount, 50000);
  assert.equal(parse('parkir 2000').amount, 2000);
});

test('kategori bawaan dan jenisnya', () => {
  const cases = [
    ['belanja dapur 50rb', 'sys-belanja-dapur', 'expense'],
    ['jajan bakso 15rb', 'sys-makan-jajan', 'expense'],
    ['bensin 100rb', 'sys-transport', 'expense'],
    ['spp sekolah 300rb', 'sys-sekolah', 'expense'],
    ['bayar listrik 200rb', 'sys-tagihan', 'expense'],
    ['beli obat 75rb', 'sys-kesehatan', 'expense'],
    ['gaji masuk 8,5jt', 'sys-gaji', 'income'],
    ['uang saku 20rb', 'sys-uang-saku', 'income'],
    ['dikasih thr 500rb', 'sys-pemberian', 'income'],
  ];
  for (const [text, categoryId, type] of cases) {
    const r = parse(text);
    assert.equal(r.ok, true, text);
    assert.equal(r.categoryId, categoryId, text);
    assert.equal(r.type, type, text);
  }
});

test('uang saku bukan jajan', () => {
  assert.equal(parse('uang saku adek 20rb').categoryId, 'sys-uang-saku');
});

test('kata eksplisit masuk/keluar menang', () => {
  const masuk = parse('masuk 100rb');
  assert.deepEqual([masuk.type, masuk.categoryId],
    ['income', 'sys-lainnya-masuk']);
  const keluar = parse('keluar 100rb');
  assert.deepEqual([keluar.type, keluar.categoryId],
    ['expense', 'sys-lainnya-keluar']);
  // Kategori bertentangan dengan kata eksplisit -> Lainnya jenis itu.
  const bentrok = parse('gaji keluar 500rb');
  assert.deepEqual([bentrok.type, bentrok.categoryId],
    ['expense', 'sys-lainnya-keluar']);
});

test('target anggota', () => {
  assert.equal(parse('jajan 10rb').targetName, 'Mama'); // bawaan pengirim
  assert.equal(parse('uang saku untuk adek 20rb').targetName, 'Adek');
  assert.equal(parse('uang saku adek 20rb').targetName, 'Adek');
  assert.equal(parse('gaji papa 8jt').targetName, 'Papa');
  assert.equal(parse('mama kasih uang saku adek 20rb').targetName, 'Adek');
});

test('alias adek untuk profil anak bernama lain', () => {
  const ctxFafa = { senderName: 'Kakak',
    memberNames: ['Papa', 'Mama', 'Kakak', 'Fafa'],
    aliases: { adek: 'Fafa' } };
  assert.equal(
    parseMessage('uang saku untuk adek 20rb', ctxFafa).targetName, 'Fafa');
  assert.equal(
    parseMessage('jajan fafa 10rb', ctxFafa).targetName, 'Fafa');
});

test('kategori custom keluarga dicocokkan namanya', () => {
  const r = parse('arisan 100rb', {
    customCategories: [{ id: 'cat-1', name: 'Arisan', type: 'expense' }],
  });
  assert.deepEqual([r.ok, r.categoryId, r.categoryName],
    [true, 'cat-1', 'Arisan']);
});

test('tidak paham: tanpa nominal, nominal ganda, tanpa kategori', () => {
  assert.equal(parse('belanja dapur').ok, false);
  assert.equal(parse('belanja 50rb jajan 20rb').ok, false);
  assert.equal(parse('halo 50000').ok, false);
  assert.equal(parse('').ok, false);
  assert.match(parse('belanja dapur').reason, /Nominalnya berapa nih/);
  assert.match(parse('halo 50000').reason, /Kategori apa nihh/);
  for (const r of [parse('belanja dapur'), parse('halo 50000'),
    parse('belanja 50rb jajan 20rb')]) {
    assert.doesNotMatch(r.reason, /maaf/i);
  }
});


test('kategori terarsip tidak dipakai bot', () => {
  const archived = { archivedCategoryIds: ['sys-transport'] };
  assert.equal(parse('bensin 100rb', archived).ok, false);
  assert.equal(parse('pengeluaran bensin 100rb', archived).categoryId,
    'sys-lainnya-keluar');
  assert.equal(parse('arisan 100rb', {
    customCategories: [{ id: 'cat-1', name: 'Arisan', type: 'expense' }],
    archivedCategoryIds: ['cat-1'],
  }).ok, false);
});
