import { test } from 'node:test';
import assert from 'node:assert/strict';
import { askGemini, buildContext, cleanWaFormat, extractDraft,
  systemPrompt, validateDraft } from './ai.js';

const members = [
  { id: 'papa', name: 'Papa', role: 'parent', openingBalance: 100000 },
  { id: 'mama', name: 'Mama', role: 'parent', openingBalance: 0 },
  { id: 'kakak', name: 'Kakak', role: 'sibling', openingBalance: 0 },
  { id: 'fafa', name: 'Fafa', role: 'child', openingBalance: 0 },
];
const allowed = (sender, target) =>
  target.id === sender.id || target.role === 'child';
const mama = members[1];

test('konteks: saldo, bulan ini, transaksi terakhir, transfer netral', () => {
  const now = new Date(2026, 11, 25);
  const ctx = buildContext({
    members,
    customCategories: [{ id: 'cat-1', name: 'Arisan', type: 'expense' }],
    now,
    transactions: [
      { amount: 50000, type: 'expense', title: 'Belanja dapur',
        forMemberId: 'mama', date: new Date(2026, 11, 20) },
      { amount: 5000000, type: 'income', title: 'Gaji',
        forMemberId: 'papa', date: new Date(2026, 11, 1) },
      { amount: 20000, type: 'transfer', title: 'Transfer',
        fromMemberId: 'papa', toMemberId: 'fafa',
        date: new Date(2026, 11, 21) },
      { amount: 999000, type: 'expense', title: 'Lama',
        forMemberId: 'papa', date: new Date(2026, 10, 2) },
    ],
  });
  assert.match(ctx, /Papa Rp4\.081\.000/);
  assert.match(ctx, /Mama -Rp50\.000/);
  assert.match(ctx, /Fafa Rp20\.000/);
  assert.match(ctx, /pemasukan Rp5\.000\.000, pengeluaran Rp50\.000/);
  assert.match(ctx, /Arisan \(cat-1, expense\)/);
});

test('extractDraft memisahkan jawaban dan JSON draft', () => {
  const r = extractDraft('Siap, saya usulkan ini.\n' +
    '{"draft":{"amount":30000,"type":"expense",' +
    '"categoryId":"sys-transport","targetName":"Mama"}}');
  assert.equal(r.reply, 'Siap, saya usulkan ini.');
  assert.equal(r.draft.amount, 30000);
  assert.deepEqual(extractDraft('Halo saja'), { reply: 'Halo saja', draft: null });
});

test('cleanWaFormat: markdown jadi format WhatsApp rapi', () => {
  const messy = [
    '### Ringkasan Bulan Ini',
    '',
    '',
    '**Pengeluaran terbesar** adalah belanja dapur Rp450.000.  ',
    '',
    '| Kategori | Nominal |',
    '|---|---|',
    '| Belanja dapur | Rp450.000 |',
    '| Transport | Rp120.000 |',
    '',
    '- Makan & jajan Rp80.000',
    '* Tagihan Rp200.000',
    '',
    '```',
    'saldo Mama Rp50.000',
    '```',
    'Semangat ya Mama 😊🎉💪',
  ].join('\n');
  const out = cleanWaFormat(messy);
  assert.equal(out, [
    '*Ringkasan Bulan Ini*',
    '',
    '*Pengeluaran terbesar* adalah belanja dapur Rp450.000.',
    '',
    'Kategori • Nominal',
    'Belanja dapur • Rp450.000',
    'Transport • Rp120.000',
    '',
    '• Makan & jajan Rp80.000',
    '• Tagihan Rp200.000',
    '',
    'saldo Mama Rp50.000',
    'Semangat ya Mama 😊',
  ].join('\n'));
  // Nominal dan nama tidak rusak, miring WA dipertahankan.
  assert.equal(cleanWaFormat('_Hemat_ ya, Kakak: Rp1.250.000'),
    '_Hemat_ ya, Kakak: Rp1.250.000');
});

test('systemPrompt: hangat, anti bahasa korporat, format WA', () => {
  const p = systemPrompt('Mama');
  assert.match(p, /hangat, santai, dan asik/);
  assert.match(p, /Sebagai asisten/);
  assert.match(p, /\*teks\*/);
  assert.match(p, /Rp50\.000/);
  assert.doesNotMatch(p, /Fafa/); // generik untuk semua keluarga
  // Klarifikasi santai tanpa maaf, boleh diajak bercanda.
  assert.match(p, /kategori apa nihh/);
  assert.match(p, /jangan bilang maaf/);
  assert.match(p, /diajak bercanda/);
});

test('validateDraft: sah, alias adek, dan penolakan server', () => {
  const base = { sender: mama, members, customCategories: [], allowed };
  const ok = validateDraft({ amount: 20000, type: 'income',
    categoryId: 'sys-uang-saku', targetName: 'adek' }, base);
  assert.equal(ok.targetName, 'Fafa');
  // Orang tua tetap tidak boleh mencatat untuk Kakak.
  assert.equal(validateDraft({ amount: 20000, type: 'expense',
    categoryId: 'sys-makan-jajan', targetName: 'Kakak' }, base), null);
  // Kategori tidak dikenal / jenis tidak cocok / nominal aneh.
  assert.equal(validateDraft({ amount: 20000, type: 'expense',
    categoryId: 'sys-ngawur', targetName: 'Mama' }, base), null);
  assert.equal(validateDraft({ amount: 20000, type: 'income',
    categoryId: 'sys-transport', targetName: 'Mama' }, base), null);
  assert.equal(validateDraft({ amount: -5, type: 'expense',
    categoryId: 'sys-transport', targetName: 'Mama' }, base), null);
  assert.equal(validateDraft(null, base), null);
  // Kategori yang disembunyikan keluarga ditolak untuk draft AI.
  assert.equal(validateDraft({ amount: 20000, type: 'expense',
    categoryId: 'sys-transport', targetName: 'Mama' },
  { ...base, archivedCategoryIds: ['sys-transport'] }), null);
});

test('askGemini memakai mock fetch dan mengembalikan draft', async () => {
  let seenUrl = '';
  const fetchImpl = async (url, opts) => {
    seenUrl = url;
    assert.equal(opts.headers['x-goog-api-key'], 'kunci-uji');
    return {
      ok: true,
      json: async () => ({
        candidates: [{ content: { parts: [{ text:
          'Boleh, ini usulannya.\n{"draft":{"amount":15000,' +
          '"type":"expense","categoryId":"sys-makan-jajan",' +
          '"targetName":"Mama"}}' }] } }],
      }),
    };
  };
  const r = await askGemini({
    apiKey: 'kunci-uji', fetchImpl, senderName: 'Mama',
    contextText: 'konteks', userText: 'tadi jajan bakso',
  });
  assert.match(seenUrl, /gemini-3\.5-flash-lite:generateContent/);
  assert.equal(r.draft.amount, 15000);
});

test('askGemini lewat relay: token relay, tanpa kunci Gemini di bot', async () => {
  let seen = null;
  const fetchImpl = async (url, opts) => {
    seen = { url, opts };
    return {
      ok: true,
      json: async () => ({
        candidates: [{ content: { parts: [{ text: '**Halo Mama!**' }] } }],
      }),
    };
  };
  const r = await askGemini({
    relayUrl: 'http://host.docker.internal:18080/',
    relayToken: 'token-relay-uji',
    fetchImpl, senderName: 'Mama', contextText: 'konteks',
    userText: 'halo, apa kabar?',
  });
  assert.equal(seen.url, 'http://host.docker.internal:18080/generate');
  assert.equal(seen.opts.headers.authorization, 'Bearer token-relay-uji');
  assert.equal(seen.opts.headers['x-goog-api-key'], undefined);
  const body = JSON.parse(seen.opts.body);
  assert.equal(body.model, 'gemini-3.5-flash-lite');
  assert.ok(body.request.contents.length >= 1);
  assert.equal(r.reply, '*Halo Mama!*'); // dibersihkan ke format WA
});

test('askGemini gagal -> melempar, pemanggil jatuh ke template', async () => {
  const fetchImpl = async () => ({ ok: false, status: 500 });
  await assert.rejects(askGemini({
    apiKey: 'kunci-uji', fetchImpl, senderName: 'Mama',
    contextText: '', userText: 'halo',
  }), /HTTP 500/);
  await assert.rejects(askGemini({
    apiKey: '', fetchImpl, senderName: 'Mama',
    contextText: '', userText: 'halo',
  }), /kosong/);
});
