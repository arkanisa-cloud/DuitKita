// Template pintar bot DuitKita: intent kata kunci deterministik tanpa AI.
// Menjawab pertanyaan yang paling mungkin ditanyakan keluarga dari data
// Firestore asli. Lapisan Gemini di ai.js tetap ada untuk masa depan,
// tetapi tidak diandalkan (wilayah IP VPS ditolak Gemini).

export const rupiah = (n) => `${n < 0 ? '-' : ''}Rp` +
  new Intl.NumberFormat('id-ID').format(Math.abs(Math.round(n)));

const norm = (text) => ` ${String(text ?? '').toLowerCase()
  .replace(/[^a-z0-9 ]/g, ' ').replace(/\s+/g, ' ').trim()} `;
const has = (t, ...phrases) => phrases.some((p) => t.includes(` ${p} `) ||
  t.includes(` ${p}`));

// Urutan penting: yang spesifik (saldo awal, cara transfer) sebelum
// yang umum (saldo, tur). Mengembalikan nama intent atau null.
export function detectIntent(text) {
  const t = norm(text);
  if (has(t, 'saldo awal', 'uang saat ini', 'isi saldo', 'nominal awal')) {
    return 'saldo-awal';
  }
  if (has(t, 'cara transfer', 'transfer gimana', 'gimana transfer',
    'bagaimana transfer') || t.trim() === 'transfer') return 'transfer';
  if (has(t, 'cara catat', 'gimana catat', 'bagaimana catat',
    'cara mencatat', 'contoh catat', 'contoh')) return 'cara-catat';
  if (has(t, 'transaksi terakhir', 'catatan terakhir', 'terakhir apa',
    'terakhir')) return 'terakhir';
  if (has(t, 'ringkasan', 'laporan', 'bulan ini')) return 'ringkasan';
  if (has(t, 'saldo', 'sisa uang', 'uangku berapa', 'uang saya berapa',
    'berapa uang', 'uang berapa')) return 'saldo';
  if (has(t, 'tur', 'panduan', 'cara pakai', 'cara menggunakan',
    'cara guna')) return 'tur';
  if (has(t, 'bantuan', 'menu', 'help', 'halo', 'hai', 'hei',
    'assalamualaikum', 'assalamu alaikum', 'permisi', 'pagi', 'siang',
    'sore', 'malam')) return 'bantuan';
  return null;
}

export const COMMANDS = [
  'Yang bisa diketik di sini:',
  '• Catat: belanja dapur 50rb, gaji masuk 5jt, uang saku untuk adek 20rb',
  '• saldo — sisa uang tiap anggota',
  '• ringkasan — pemasukan dan pengeluaran bulan ini',
  '• transaksi terakhir — 5 catatan terbaru',
  '• cara transfer — langkah transfer di aplikasi',
  '• bantuan — daftar ini',
].join('\n');

export function helpText(senderName) {
  return [
    `Halo ${senderName}! Saya bot DuitKita.`,
    '',
    COMMANDS,
    '',
    'Sesudah kirim catatan, saya balas ringkasannya. ' +
      'Balas YA untuk simpan, BATAL untuk batal. ' +
      'Catatan hanya untuk diri sendiri atau adek.',
    '',
    'Keluarga baru yang mau memakai bot ini: buat keluarga di ' +
      'aplikasi DuitKita, buka Keluarga > Bot WhatsApp, buat kode, ' +
      'lalu kirim "daftar KODE" ke nomor ini.',
  ].join('\n');
}

export function unknownText() {
  return [
    'Eh, yang ini belum nyambung nih. Maksudnya yang mana?',
    '',
    COMMANDS,
    '',
    'Contoh catat: "belanja dapur 50rb" lalu balas YA.',
  ].join('\n');
}

// summary dari summarize() di ai.js: { balances: Map id->saldo,
// monthIn, monthOut, topCategory: {name, amount}|null, dated: [...] }
export function answerIntent(intent, { senderName, members, summary,
  text }) {
  const child = members.find((m) => (m.access || m.role) === 'child');
  const childName = child?.name || 'Adek';
  switch (intent) {
    case 'bantuan':
      return helpText(senderName);
    case 'saldo': {
      const t = norm(text);
      const named = members.find((m) =>
        t.includes(` ${m.name.toLowerCase()} `) ||
        t.includes(` ${m.name.toLowerCase()}`) ||
        (m.label && t.includes(` ${String(m.label).toLowerCase()}`))) ||
        (has(t, 'adek') ? child : null);
      if (named) {
        return `Saldo ${named.name} sekarang ` +
          `${rupiah(summary.balances.get(named.id) || 0)}.`;
      }
      return ['Saldo keluarga sekarang:',
        ...members.map((m) =>
          `• ${m.name}: ${rupiah(summary.balances.get(m.id) || 0)}`),
      ].join('\n');
    }
    case 'ringkasan': {
      const selisih = summary.monthIn - summary.monthOut;
      const lines = [
        'Ringkasan bulan ini:',
        `• Pemasukan: ${rupiah(summary.monthIn)}`,
        `• Pengeluaran: ${rupiah(summary.monthOut)}`,
        `• Selisih: ${rupiah(selisih)}`,
      ];
      if (summary.topCategory) {
        lines.push(`Pengeluaran terbesar: ${summary.topCategory.name} ` +
          rupiah(summary.topCategory.amount) + '.');
      }
      return lines.join('\n');
    }
    case 'terakhir': {
      if (!summary.dated.length) {
        return 'Belum ada transaksi tercatat. Kirim catatan pertama, ' +
          'misalnya "belanja dapur 50rb".';
      }
      const nameOf = (id) => members.find((m) => m.id === id)?.name ?? '?';
      const lines = ['5 transaksi terakhir:'];
      for (const t of summary.dated.slice(0, 5)) {
        const tanggal = t.when.toLocaleDateString('id-ID',
          { day: 'numeric', month: 'short' });
        if (t.type === 'transfer') {
          lines.push(`• ${tanggal} Transfer ${rupiah(t.amount)} ` +
            `${nameOf(t.fromMemberId)} ke ${nameOf(t.toMemberId)}`);
        } else {
          const tanda = t.type === 'income' ? '+' : '-';
          lines.push(`• ${tanggal} ${t.title || 'Transaksi'} ` +
            `${tanda}${rupiah(t.amount)} untuk ${nameOf(t.forMemberId)}`);
        }
      }
      return lines.join('\n');
    }
    case 'cara-catat':
      return [
        'Cara catat lewat chat ini, kirim seperti:',
        '• Pengeluaran: belanja dapur 50rb',
        '• Pemasukan: gaji masuk 5jt',
        `• Untuk ${childName}: uang saku untuk adek 20rb`,
        '',
        'Saya balas ringkasannya, lalu balas YA untuk simpan atau ' +
          'BATAL untuk batal.',
        'Setiap orang hanya bisa mencatat untuk dirinya sendiri dan ' +
          `${childName}, termasuk pengelola keluarga.`,
      ].join('\n');
    case 'transfer':
      return [
        'Transfer hanya lewat aplikasi, tidak bisa lewat chat ini.',
        '',
        'Caranya: buka aplikasi, ketuk tombol + di tengah bawah, ' +
          'pilih Transfer, isi nominal dan mau ke siapa, lalu simpan.',
        'Transfer boleh dari diri sendiri ke anggota mana pun. ' +
          'Uangnya berpindah, bukan hilang, dan tidak dihitung ' +
          'pengeluaran.',
      ].join('\n');
    case 'saldo-awal':
      return [
        'Saldo uang saat ini diisi dan diubah di aplikasi: ' +
          'tab Keluarga, lalu "Saldo uang saat ini".',
        'Isinya tiga jenis: Tunai (uang di dompet), E-wallet ' +
          '(DANA, OVO, GoPay), dan Bank/ATM. Boleh dikosongkan ' +
          'yang tidak ada.',
        'Setiap orang mengisi miliknya sendiri, dan punya ' +
          `${childName} bisa diisikan anggota lain.`,
      ].join('\n');
    case 'tur':
      return [
        'Panduan fitur ada di aplikasi: tab Keluarga, lalu ' +
          '"Lihat tur lagi". Turnya menunjukkan tombol catat, ' +
          'pengeluaran, pemasukan, transfer, riwayat, laporan, ' +
          'dan cara catat lewat WhatsApp ini.',
        '',
        COMMANDS,
      ].join('\n');
    default:
      return unknownText();
  }
}
