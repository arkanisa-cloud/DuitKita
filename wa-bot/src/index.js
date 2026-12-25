// Bot WhatsApp DuitKita (Baileys). Satu layanan, tanpa port publik:
// koneksi keluar ke WhatsApp dan Firestore saja.
//
// Env: WA_BOT_NUMBER (nomor bot untuk pairing code), WA_NUMBERS
// (allowlist "62812...:Papa,62813...:Mama,62814...:Kakak"), FAMILY_ID,
// GOOGLE_APPLICATION_CREDENTIALS (kunci service account), AUTH_DIR.
import { createHash } from 'node:crypto';
import QRCode from 'qrcode';
import makeWASocket, {
  DisconnectReason,
  useMultiFileAuthState,
} from '@whiskeysockets/baileys';
import { applicationDefault, initializeApp } from 'firebase-admin/app';
import { FieldValue, Timestamp, getFirestore } from 'firebase-admin/firestore';
import { parseMessage } from './parser.js';
import { askGemini, buildContext, summarize, validateDraft } from './ai.js';
import { answerIntent, detectIntent, helpText, unknownText }
  from './intents.js';

const AUTH_DIR = process.env.AUTH_DIR || './auth';
const FAMILY_ID = process.env.FAMILY_ID || '';
const BOT_NUMBER = (process.env.WA_BOT_NUMBER || '').replace(/\D/g, '');

// Allowlist nomor pengirim -> nama anggota. Nomor lain diabaikan diam-diam.
const ALLOWLIST = new Map(
  (process.env.WA_NUMBERS || '').split(',').map((pair) => {
    const [number, name] = pair.split(':').map((s) => s?.trim());
    return [number?.replace(/\D/g, ''), name];
  }).filter(([number, name]) => number && name),
);

// Jawaban bebas sekarang template pintar kata kunci (intents.js).
// Lapisan Gemini hanya jalan bila AI_ENABLED=1; dari IP VPS ini
// panggilan Gemini ditolak wilayah, jadi bawaan mati.

const rupiah = (n) => `Rp${new Intl.NumberFormat('id-ID').format(n)}`;

// Draft menunggu konfirmasi, per nomor pengirim, kedaluwarsa 5 menit.
const drafts = new Map();

// Riwayat chat pendek per nomor supaya jawaban AI nyambung.
const histories = new Map();
function remember(number, role, text) {
  const now = Date.now();
  const h = histories.get(number);
  const msgs = h && h.expiresAt > now ? h.msgs : [];
  msgs.push({ role, text: String(text).slice(0, 500) });
  histories.set(number, {
    msgs: msgs.slice(-6), expiresAt: now + 30 * 60 * 1000,
  });
}
function historyOf(number) {
  const h = histories.get(number);
  return h && h.expiresAt > Date.now() ? h.msgs : [];
}

let db = null;
function firestore() {
  if (!db) {
    initializeApp({ credential: applicationDefault() });
    db = getFirestore();
  }
  return db;
}

async function loadFamily() {
  const family = firestore().collection('families').doc(FAMILY_ID);
  const [members, categories] = await Promise.all([
    family.collection('members').get(),
    family.collection('categories').get(),
  ]);
  return {
    family,
    members: members.docs.map((d) => ({ id: d.id, ...d.data() }))
      .filter((m) => m.isActive !== false),
    customCategories: categories.docs
      .map((d) => ({ id: d.id, ...d.data() }))
      .filter((c) => !c.isSystem && !c.isArchived),
  };
}

// Aturan sama seperti aplikasi: semua peran hanya untuk diri
// sendiri dan child, termasuk orang tua.
function allowed(sender, target) {
  return target.id === sender.id || target.role === 'child';
}

async function handleText(sock, jid, number, senderName, text, messageId) {
  const reply = (msg) => sock.sendMessage(jid, { text: msg });
  const command = text.trim().toLowerCase();

  if (['bantuan', 'help', 'menu'].includes(command)) {
    return reply(helpText(senderName));
  }
  if (command === 'batal') {
    drafts.delete(number);
    return reply('Dibatalkan. Tidak ada yang dicatat.');
  }
  if (['ya', 'iya', 'ok', 'simpan'].includes(command)) {
    const draft = drafts.get(number);
    drafts.delete(number);
    if (!draft || draft.expiresAt < Date.now()) {
      return reply('Tidak ada catatan yang menunggu. Kirim catatan dulu, ' +
        'misalnya "belanja dapur 50rb".');
    }
    return save(reply, draft);
  }

  if (!FAMILY_ID) {
    console.error('FAMILY_ID belum diisi; bot belum bisa mencatat.');
    return reply('Maaf, bot belum diatur lengkap. Hubungi Arkan ya.');
  }

  let fam;
  try {
    fam = await loadFamily();
  } catch (e) {
    console.error('gagal membaca Firestore:', e.message);
    return reply('Maaf, lagi ada gangguan. Coba lagi sebentar ya.');
  }
  const sender = fam.members.find((m) => m.name === senderName);
  if (!sender) {
    console.error(`anggota "${senderName}" tidak ada di keluarga ${FAMILY_ID}`);
    return reply('Maaf, nama Anda belum terdaftar di keluarga. Hubungi Arkan ya.');
  }

  // Profil anak bisa bernama lain (mis. Fafa); "adek" tetap dikenali.
  const child = fam.members.find((m) => m.role === 'child');
  const parsed = parseMessage(text, {
    senderName,
    memberNames: fam.members.map((m) => m.name),
    aliases: child && child.name.toLowerCase() !== 'adek'
      ? { adek: child.name }
      : {},
    customCategories: fam.customCategories,
  });
  if (parsed.ok) {
    const target = fam.members.find((m) => m.name === parsed.targetName);
    if (!target || !allowed(sender, target)) {
      return reply(`Maaf, ${senderName} tidak bisa mencatat untuk ` +
        `${parsed.targetName}. Catatan hanya untuk diri sendiri atau adek.`);
    }
    return offerDraft(reply, {
      number, parsed, sender, target, fam, text, messageId,
    });
  }

  // Bukan transaksi yang parser yakini: intent kata kunci dulu
  // (saldo, ringkasan, panduan, sapaan), dijawab dari data asli.
  const intent = detectIntent(text);
  const loadSummary = async () => {
    const txSnap = await fam.family.collection('transactions').get();
    return {
      transactions: txSnap.docs.map((d) => d.data()),
    };
  };
  if (intent) {
    const needsData = ['saldo', 'ringkasan', 'terakhir'].includes(intent);
    const summary = needsData
      ? summarize({ members: fam.members, ...(await loadSummary()) })
      : null;
    return reply(answerIntent(intent,
      { senderName, members: fam.members, summary, text }));
  }

  // Mirip transaksi tapi parser gagal (ada nominal): alasan parser
  // lebih membantu daripada daftar perintah.
  if (/\d/.test(text) && parsed.reason) return reply(parsed.reason);

  // Jalur AI masa depan, hanya bila diaktifkan eksplisit. AI hanya
  // menjawab/mengusulkan; draft tetap validasi + konfirmasi YA sama.
  if (process.env.AI_ENABLED === '1') {
    try {
      const { transactions } = await loadSummary();
      const contextText = buildContext({
        members: fam.members, transactions,
        customCategories: fam.customCategories,
      });
      const { reply: aiReply, draft } = await askGemini({
        apiKey: process.env.GEMINI_API_KEY,
        model: process.env.GEMINI_MODEL || undefined,
        senderName,
        contextText,
        history: historyOf(number),
        userText: text.trim(),
      });
      remember(number, 'user', text.trim());
      remember(number, 'bot', aiReply);
      const valid = validateDraft(draft, {
        sender, members: fam.members,
        customCategories: fam.customCategories, allowed,
      });
      if (!valid) return reply(aiReply || unknownText());
      const intro = aiReply ? `${aiReply}\n\n` : '';
      return offerDraft(reply, {
        number, parsed: valid, sender, target: valid.target, fam, text,
        messageId, intro,
      });
    } catch (e) {
      console.error('AI tidak tersedia, pakai template pintar:', e.message);
    }
  }
  return reply(unknownText());
}

function offerDraft(reply, { number, parsed, sender, target, fam, text,
  messageId, intro = '' }) {
  drafts.set(number, {
    parsed, sender, target, family: fam.family,
    note: text.trim(), messageId, expiresAt: Date.now() + 5 * 60 * 1000,
  });
  const jenis = parsed.type === 'income' ? 'Pemasukan' : 'Pengeluaran';
  return reply(intro + [
    `${jenis} ${rupiah(parsed.amount)}`,
    `Kategori: ${parsed.categoryName}`,
    `Untuk: ${target.name}`,
    '',
    'Balas YA untuk simpan, BATAL untuk batal.',
  ].join('\n'));
}

async function save(reply, { parsed, sender, target, family, note, messageId }) {
  // Id deterministik dari id pesan WhatsApp: kiriman ulang tidak dobel.
  const id = `wa-${createHash('sha256').update(messageId).digest('hex').slice(0, 32)}`;
  try {
    await family.collection('transactions').doc(id).create({
      title: parsed.categoryName,
      amount: parsed.amount,
      type: parsed.type,
      categoryId: parsed.categoryId,
      forMemberId: target.id,
      fromMemberId: null,
      toMemberId: null,
      createdBy: sender.userId || 'whatsapp',
      createdByMemberId: sender.id,
      date: Timestamp.now(),
      note,
      wallet: '',
      source: 'whatsapp',
      createdAt: FieldValue.serverTimestamp(),
    });
  } catch (e) {
    if (e.code === 6) return reply('Catatan itu sudah pernah tersimpan.');
    console.error('gagal menyimpan transaksi:', e.message);
    return reply('Maaf, gagal menyimpan. Coba kirim lagi ya.');
  }
  return reply(`Tersimpan: ${parsed.categoryName} ${rupiah(parsed.amount)} ` +
    `untuk ${target.name}.`);
}

const quietLogger = {
  level: 'silent', child: () => quietLogger,
  trace() {}, debug() {}, info() {},
  warn: (...a) => console.warn(...a),
  error: (...a) => console.error(...a),
  fatal: (...a) => console.error(...a),
};

// Kode pairing hanya diminta sekali per proses. Memintanya di setiap
// reconnect membuat WhatsApp membatasi nomor (rate-overlimit).
let pairingRequested = false;

async function start() {
  const { state, saveCreds } = await useMultiFileAuthState(AUTH_DIR);
  const sock = makeWASocket({ auth: state, logger: quietLogger });

  sock.ev.on('creds.update', saveCreds);
  sock.ev.on('connection.update', ({ connection, lastDisconnect, qr }) => {
    if (qr) {
      // QR ditulis ke file supaya bisa diambil dan dipindai dari HP bot,
      // cadangan bila pairing code kena batas WhatsApp. QR berganti
      // berkala, jadi file ini selalu yang terbaru.
      QRCode.toFile(`${AUTH_DIR}/qr.png`, qr, { width: 512 })
        .then(() => console.log('QR pairing diperbarui: auth/qr.png'))
        .catch((e) => console.error('gagal menulis QR:', e.message));
    }
    if (connection === 'open') console.log('Terhubung ke WhatsApp.');
    if (connection === 'close') {
      const code = lastDisconnect?.error?.output?.statusCode;
      if (code === DisconnectReason.loggedOut) {
        console.error('Sesi WhatsApp keluar (logged out). Hapus folder auth ' +
          'lalu pairing ulang.');
        return;
      }
      console.log('Koneksi putus, menyambung ulang 10 detik lagi...');
      setTimeout(() => {
        start().catch((e) =>
          console.error('gagal menyambung ulang:', e.message));
      }, 10000);
    }
  });

  // Bawaan pairing lewat QR (auth/qr.png). Kode pairing hanya bila
  // WA_PAIRING=code, karena memintanya berulang kena batas WhatsApp.
  if (!state.creds.registered && BOT_NUMBER && !pairingRequested &&
      process.env.WA_PAIRING === 'code') {
    pairingRequested = true;
    // Pairing code: masukkan di WhatsApp nomor bot
    // (Perangkat tertaut > Tautkan dengan nomor telepon).
    await new Promise((r) => setTimeout(r, 3000));
    try {
      const code = await sock.requestPairingCode(BOT_NUMBER);
      console.log(`Kode pairing untuk ${BOT_NUMBER}: ${code}`);
    } catch (e) {
      console.error('gagal meminta kode pairing:', e.message);
      if (e.message.includes('rate-overlimit')) {
        console.error('WhatsApp sedang membatasi permintaan kode. ' +
          'Tunggu beberapa saat, lalu restart bot untuk kode baru.');
      }
    }
  }

  sock.ev.on('messages.upsert', async ({ messages, type }) => {
    if (type !== 'notify') return;
    for (const msg of messages) {
      const jid = msg.key.remoteJid || '';
      if (msg.key.fromMe || jid.endsWith('@g.us') ||
          jid === 'status@broadcast') continue;
      // Baileys baru bisa memberi JID @lid; nomor aslinya di remoteJidAlt.
      const phoneJid = jid.endsWith('@lid') ? msg.key.remoteJidAlt || '' : jid;
      const number = phoneJid.split('@')[0].split(':')[0];
      const senderName = ALLOWLIST.get(number);
      if (!senderName) continue; // nomor tak dikenal: diam saja
      const text = msg.message?.conversation ||
        msg.message?.extendedTextMessage?.text;
      if (!text) continue;
      try {
        await handleText(sock, jid, number, senderName, text, msg.key.id);
      } catch (e) {
        console.error('gagal menangani pesan:', e.message);
      }
    }
  });
}

if (ALLOWLIST.size === 0) {
  console.warn('WA_NUMBERS kosong: tidak ada nomor yang boleh mencatat.');
}
start().catch((e) => {
  console.error('bot gagal jalan:', e.message);
  process.exit(1);
});
