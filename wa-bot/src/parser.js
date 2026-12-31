// Parser pesan WhatsApp DuitKita. Murni: tanpa jaringan, tanpa Firestore.
// Mengembalikan { ok: true, amount, type, categoryId, categoryName,
// targetName } atau { ok: false, reason }. Bila ragu, tidak menebak.

// Urutan penting: frasa spesifik ("uang saku", "belanja dapur") dicek
// sebelum kata umum ("jajan", "belanja").
const CATEGORIES = [
  { id: 'sys-uang-saku', name: 'Uang saku', type: 'income',
    words: ['uang saku', 'saku'] },
  { id: 'sys-gaji', name: 'Gaji', type: 'income',
    words: ['gaji', 'upah', 'honor'] },
  { id: 'sys-pemberian', name: 'Pemberian', type: 'income',
    words: ['pemberian', 'dikasih', 'diberi', 'hadiah', 'thr', 'angpao'] },
  { id: 'sys-belanja-dapur', name: 'Belanja dapur', type: 'expense',
    words: ['belanja dapur', 'dapur', 'sembako', 'beras', 'sayur', 'belanja'] },
  { id: 'sys-makan-jajan', name: 'Makan & jajan', type: 'expense',
    words: ['makan', 'jajan', 'kopi', 'warung', 'nasi', 'bakso', 'mie',
      'minum', 'snack', 'resto', 'kuliner'] },
  { id: 'sys-transport', name: 'Transport', type: 'expense',
    words: ['transport', 'bensin', 'ojek', 'grab', 'gojek', 'parkir', 'tol',
      'bus', 'kereta', 'angkot', 'solar', 'pertalite', 'pertamax'] },
  { id: 'sys-sekolah', name: 'Sekolah', type: 'expense',
    words: ['sekolah', 'spp', 'buku', 'seragam', 'les', 'kuliah', 'ujian',
      'alat tulis'] },
  { id: 'sys-tagihan', name: 'Tagihan', type: 'expense',
    words: ['tagihan', 'listrik', 'internet', 'wifi', 'pulsa', 'kuota',
      'pln', 'pdam', 'iuran', 'cicilan', 'bpjs'] },
  { id: 'sys-kesehatan', name: 'Kesehatan', type: 'expense',
    words: ['kesehatan', 'obat', 'dokter', 'apotek', 'sakit', 'rumah sakit',
      'vitamin', 'klinik'] },
];

const LAINNYA = {
  income: { id: 'sys-lainnya-masuk', name: 'Lainnya', type: 'income' },
  expense: { id: 'sys-lainnya-keluar', name: 'Lainnya', type: 'expense' },
};

// Daftar kategori sistem untuk validasi draft AI di ai.js.
export const SYSTEM_CATEGORIES = [
  ...CATEGORIES.map(({ id, name, type }) => ({ id, name, type })),
  LAINNYA.income,
  LAINNYA.expense,
];

const MULTIPLIER = { rb: 1e3, ribu: 1e3, jt: 1e6, juta: 1e6 };

// Nominal: "50rb", "50 ribu", "8,5jt", "1,5 juta", "50.000", "50000",
// boleh diawali "Rp". Angka polos di bawah 100 dianggap bukan nominal.
const AMOUNT_RE =
  /(?:rp\.?\s*)?(\d+(?:[.,]\d+)?)\s*(rb|ribu|jt|juta)\b|(?:rp\.?\s*)?(\d{1,3}(?:\.\d{3})+|\d+)/gi;

function parseAmount(text) {
  const found = [];
  for (const m of text.matchAll(AMOUNT_RE)) {
    let value;
    if (m[2]) {
      // "1.500rb" = 1500 ribu; "8,5jt" = 8.5 juta.
      const num = /^\d{1,3}(\.\d{3})+$/.test(m[1])
        ? Number(m[1].replaceAll('.', ''))
        : Number(m[1].replace(',', '.'));
      value = Math.round(num * MULTIPLIER[m[2]]);
    } else {
      value = Number(m[3].replaceAll('.', ''));
      if (value < 100) continue;
    }
    if (value > 0) found.push(value);
  }
  if (found.length === 0) return { error: 'nominal tidak ditemukan' };
  if (new Set(found).size > 1) return { error: 'nominal lebih dari satu' };
  return { amount: found[0] };
}

function hasWord(text, word) {
  return new RegExp(`\\b${word.replaceAll(' ', '\\s+')}\\b`).test(text);
}

// text: pesan asli. senderName: nama anggota pengirim (Papa/Mama/Kakak).
// memberNames: nama semua anggota keluarga. aliases: panggilan lain ke
// nama anggota, mis. { adek: 'Fafa' } bila profil anak tidak bernama Adek.
// customCategories: kategori buatan keluarga [{ id, name, type }],
// dicocokkan dari namanya. archivedCategoryIds: kategori yang
// disembunyikan keluarga, tidak dipakai mencatat lagi.
export function parseMessage(text, { senderName, memberNames = [],
  aliases = {}, customCategories = [], archivedCategoryIds = [] } = {}) {
  const archived = new Set(archivedCategoryIds);
  const t = ` ${String(text ?? '').toLowerCase().replace(/\s+/g, ' ').trim()} `;

  const { amount, error } = parseAmount(t);
  if (error) {
    return { ok: false, reason: error === 'nominal lebih dari satu'
      ? 'Nominalnya yang mana nih? Sebut satu aja ya.'
      : 'Nominalnya berapa nih? Contoh: "belanja dapur 50rb".' };
  }

  // Kata eksplisit masuk/keluar menang atas kecenderungan kategori.
  const explicit = hasWord(t, 'masuk') || hasWord(t, 'pemasukan')
    ? 'income'
    : hasWord(t, 'keluar') || hasWord(t, 'pengeluaran')
      ? 'expense'
      : null;

  let category = null;
  const customs = [...customCategories]
    .filter((c) => c.name && !archived.has(c.id) &&
      (c.type === 'income' || c.type === 'expense'))
    .sort((a, b) => b.name.length - a.name.length);
  for (const c of customs) {
    if (hasWord(t, c.name.toLowerCase())) { category = c; break; }
  }
  if (!category) {
    for (const c of CATEGORIES) {
      if (!archived.has(c.id) && c.words.some((w) => hasWord(t, w))) {
        category = c; break;
      }
    }
  }
  if (!category && explicit && !archived.has(LAINNYA[explicit].id)) {
    category = LAINNYA[explicit];
  }
  if (!category) {
    return { ok: false,
      reason: 'Kategori apa nihh?? Belanja, jajan, transport, ' +
        'tagihan, gaji, atau uang saku?' };
  }

  const type = explicit ?? category.type;
  if (category.type !== type) {
    if (archived.has(LAINNYA[type].id)) {
      return { ok: false,
        reason: 'Kategori apa nihh?? Belanja, jajan, transport, ' +
          'tagihan, gaji, atau uang saku?' };
    }
    category = LAINNYA[type];
  }

  // Target: "untuk X" menang; selain itu nama anggota terakhir yang
  // disebut ("mama kasih uang saku adek" -> Adek); bawaan pengirim.
  let targetName = senderName;
  const entries = memberNames.filter(Boolean)
    .map((n) => ({ match: n.toLowerCase(), real: n }))
    .concat(Object.entries(aliases)
      .map(([alias, real]) => ({ match: alias.toLowerCase(), real })));
  const untuk = t.match(/\buntuk\s+([a-z]+)/);
  const untukEntry = untuk && entries.find((e) => e.match === untuk[1]);
  if (untukEntry) {
    targetName = untukEntry.real;
  } else {
    let lastAt = -1;
    for (const e of entries) {
      const at = t.lastIndexOf(` ${e.match} `);
      if (at > lastAt) { lastAt = at; targetName = e.real; }
    }
  }

  return { ok: true, amount, type, categoryId: category.id,
    categoryName: category.name, targetName };
}
