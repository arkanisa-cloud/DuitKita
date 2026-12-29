import { test } from 'node:test';
import assert from 'node:assert/strict';
import { summarize } from './ai.js';
import { answerIntent, detectIntent, helpText, unknownText }
  from './intents.js';
import { parseMessage } from './parser.js';

const members = [
  { id: 'papa', name: 'Papa', role: 'parent', openingBalance: 1000000 },
  { id: 'mama', name: 'Mama', role: 'parent', openingBalance: 500000 },
  { id: 'kakak', name: 'Kakak', role: 'sibling', openingBalance: 100000 },
  { id: 'fafa', name: 'Fafa', role: 'child', openingBalance: 0 },
];
const now = new Date(2026, 11, 25);
const transactions = [
  { type: 'income', amount: 5000000, title: 'Gaji', forMemberId: 'papa',
    date: new Date(2026, 11, 1) },
  { type: 'expense', amount: 200000, title: 'Belanja dapur',
    forMemberId: 'mama', date: new Date(2026, 11, 20) },
  { type: 'expense', amount: 50000, title: 'Makan & jajan',
    forMemberId: 'kakak', date: new Date(2026, 11, 24) },
  { type: 'transfer', amount: 100000, title: 'Transfer',
    fromMemberId: 'papa', toMemberId: 'fafa', date: new Date(2026, 11, 24) },
  { type: 'expense', amount: 999000, title: 'Tagihan',
    forMemberId: 'papa', date: new Date(2026, 10, 15) },
];
const summary = summarize({ members, transactions, now });
const answer = (intent, text = '') => answerIntent(intent,
  { senderName: 'Mama', members, summary, text });

test('deteksi intent kata kunci', () => {
  assert.equal(detectIntent('saldo'), 'saldo');
  assert.equal(detectIntent('Saldo Mama berapa?'), 'saldo');
  assert.equal(detectIntent('sisa uangku berapa'), 'saldo');
  assert.equal(detectIntent('ringkasan bulan ini'), 'ringkasan');
  assert.equal(detectIntent('laporan'), 'ringkasan');
  assert.equal(detectIntent('transaksi terakhir'), 'terakhir');
  assert.equal(detectIntent('gimana cara catat?'), 'cara-catat');
  assert.equal(detectIntent('cara transfer gimana'), 'transfer');
  assert.equal(detectIntent('cara isi saldo awal'), 'saldo-awal');
  assert.equal(detectIntent('lihat tur'), 'tur');
  assert.equal(detectIntent('Assalamualaikum'), 'bantuan');
  assert.equal(detectIntent('halo'), 'bantuan');
  assert.equal(detectIntent('besok hujan tidak'), null);
});

test('saldo termasuk transfer, fokus nama anggota', () => {
  // Papa 1jt + 5jt - 100rb transfer - 999rb bulan lalu; Fafa +100rb.
  assert.match(answer('saldo', 'saldo'), /Papa: Rp4\.901\.000/);
  assert.match(answer('saldo', 'saldo'), /Mama: Rp300\.000/);
  assert.match(answer('saldo', 'saldo'), /Fafa: Rp100\.000/);
  assert.equal(answer('saldo', 'saldo mama berapa'),
    'Saldo Mama sekarang Rp300.000.');
  assert.equal(answer('saldo', 'saldo adek'),
    'Saldo Fafa sekarang Rp100.000.');
});

test('ringkasan bulan ini dan kategori terbesar', () => {
  const text = answer('ringkasan');
  assert.match(text, /Pemasukan: Rp5\.000\.000/);
  assert.match(text, /Pengeluaran: Rp250\.000/);
  assert.match(text, /Selisih: Rp4\.750\.000/);
  assert.match(text, /terbesar: Belanja dapur Rp200\.000/);
});

test('transaksi terakhir bertanda dan transfer terbaca', () => {
  const text = answer('terakhir');
  assert.match(text, /Makan & jajan -Rp50\.000 untuk Kakak/);
  assert.match(text, /Transfer Rp100\.000 Papa ke Fafa/);
  assert.match(text, /Gaji \+Rp5\.000\.000 untuk Papa/);
});

test('panduan dan bantuan menyebut perintah nyata', () => {
  assert.match(answer('cara-catat'), /uang saku untuk adek 20rb/);
  assert.match(answer('transfer'), /hanya lewat aplikasi/);
  assert.match(answer('saldo-awal'), /Saldo uang saat ini/);
  assert.match(answer('tur'), /Lihat tur lagi/);
  assert.match(helpText('Mama'), /Halo Mama!/);
  assert.match(helpText('Mama'), /• saldo/);
  assert.match(unknownText(), /belum nyambung/);
  assert.doesNotMatch(unknownText(), /maaf/i);
  assert.match(unknownText(), /• ringkasan/);
});

test('transaksi asli menang atas kata intent', () => {
  // Routing index.js: parser ok -> draft, intent tidak dijalankan.
  const parsed = parseMessage('belanja dapur 50rb untuk saldo', {
    senderName: 'Mama',
    memberNames: members.map((m) => m.name),
    aliases: { adek: 'Fafa' },
  });
  assert.equal(parsed.ok, true);
  assert.equal(parsed.targetName, 'Mama');
});
