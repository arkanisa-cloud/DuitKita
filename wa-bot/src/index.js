// Bot WhatsApp DuitKita (Baileys). Satu layanan, tanpa port publik:
// koneksi keluar ke WhatsApp dan Firestore saja.
//
// Env: WA_BOT_NUMBER (nomor bot untuk pairing code), WA_NUMBERS
// (allowlist "62812...:Papa,62813...:Mama,62814...:Kakak"), FAMILY_ID,
// GOOGLE_APPLICATION_CREDENTIALS (kunci service account), AUTH_DIR.
import { createHash } from 'node:crypto';
import { mkdir, rm } from 'node:fs/promises';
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
import {
  codeHash, parseDaftar, validLinkCode, resolveSender, seedPlan,
  phoneHash, planPhoneIndex, createAttemptLimiter, accessOf,
} from './links.js';
import {
  privateAuthDir, routeDecision, qrExpired, maskPhone, planPrivateBot,
} from './private-bot.js';

const AUTH_DIR = process.env.AUTH_DIR || './auth';
// Sesi bot nomor sendiri per keluarga, folder terpisah dari bot bersama.
const PRIVATE_AUTH_DIR = process.env.PRIVATE_AUTH_DIR || './auth-private';
const FAMILY_ID = process.env.FAMILY_ID || '';
const BOT_NUMBER = (process.env.WA_BOT_NUMBER || '').replace(/\D/g, '');

// Allowlist nomor pengirim -> nama anggota. Nomor lain diabaikan diam-diam.
const ALLOWLIST = new Map(
  (process.env.WA_NUMBERS || '').split(',').map((pair) => {
    const [number, name] = pair.split(':').map((s) => s?.trim());
    return [number?.replace(/\D/g, ''), name];
  }).filter(([number, name]) => number && name),
);

// Jawaban bebas: template pintar kata kunci (intents.js) untuk intent
// yang dikenal, lapisan Gemini untuk sisanya bila AI_ENABLED=1.
// Gemini menolak IP VPS ini (wilayah), jadi panggilan AI lewat relay
// di VPS Altare Dallas (AI_RELAY_URL/AI_RELAY_TOKEN, wa-bot/relay);
// relay mati -> jatuh ke template, mencatat tidak terganggu.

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

async function loadFamily(familyId = FAMILY_ID) {
  const family = firestore().collection('families').doc(familyId);
  const [members, categories, links] = await Promise.all([
    family.collection('members').get(),
    family.collection('categories').get(),
    family.collection('waLinks').get(),
  ]);
  return {
    family,
    familyId,
    members: members.docs.map((d) => ({ id: d.id, ...d.data() }))
      .filter((m) => m.isActive !== false),
    customCategories: categories.docs
      .map((d) => ({ id: d.id, ...d.data() }))
      .filter((c) => !c.isSystem && !c.isArchived),
    archivedCategoryIds: categories.docs
      .filter((d) => d.data().isArchived === true)
      .map((d) => d.id),
    links: links.docs.map((d) => ({ memberId: d.id, ...d.data() })),
  };
}

// Seed tautan dari allowlist env ke keluarga FAMILY_ID sekali per
// proses, supaya status di aplikasi jujur dan keluarga lama tidak
// putus. Penanda revoked tidak pernah ditimpa.
let seeded = false;
async function seedEnvLinks() {
  if (seeded || !FAMILY_ID || ALLOWLIST.size === 0) return;
  seeded = true;
  try {
    const fam = await loadFamily();
    const plan = seedPlan({
      allowlist: ALLOWLIST, members: fam.members, links: fam.links,
    });
    for (const { memberId, phone } of plan) {
      await fam.family.collection('waLinks').doc(memberId).set({
        phone, familyId: FAMILY_ID, revoked: false, source: 'env',
        linkedAt: FieldValue.serverTimestamp(),
      });
    }
    if (plan.length) console.log(`Tautan bot awal terisi: ${plan.length}.`);
  } catch (e) {
    console.error('gagal seed tautan bot:', e.message);
  }
}

// Migrasi/seed waPhoneIndex: pindai langsung families/*/waLinks
// (daftar dokumen biasa, tanpa query grup koleksi yang butuh index
// console). Indeks yang lebih baru tidak ditimpa, yang revoked
// tidak dihidupkan.
async function seedPhoneIndex() {
  try {
    const families = await firestore().collection('families').get();
    const scanned = [];
    for (const family of families.docs) {
      // Migrasi peran bebas: isi access/label dari role/nama lama.
      const members = await family.ref.collection('members').get();
      for (const doc of members.docs) {
        const d = doc.data();
        if (!d.access || !d.label) {
          await doc.ref.update({
            access: d.access || accessOf(d),
            label: d.label || d.name || '',
          });
        }
      }
      const links = await family.ref.collection('waLinks').get();
      for (const doc of links.docs) {
        const data = doc.data();
        scanned.push({
          familyId: family.id, memberId: doc.id, phone: data.phone,
          revoked: data.revoked === true,
          linkedAtMs: data.linkedAt?.toMillis?.() ?? 0,
        });
      }
    }
    if (!scanned.length) return;
    const hashes = [...new Set(scanned.filter((l) => l.phone)
      .map((l) => phoneHash(l.phone)))];
    const refs = hashes.map((h) =>
      firestore().collection('waPhoneIndex').doc(h));
    const existing = new Map();
    for (const snap of await firestore().getAll(...refs)) {
      if (snap.exists) existing.set(snap.id, snap.data());
    }
    const writes = planPhoneIndex(scanned, existing);
    if (!writes.length) return;
    const batch = firestore().batch();
    for (const w of writes) {
      batch.set(firestore().collection('waPhoneIndex').doc(w.hash), {
        familyId: w.familyId, memberId: w.memberId, revoked: w.revoked,
        linkedAtMs: w.linkedAtMs,
        updatedAt: FieldValue.serverTimestamp(),
      });
    }
    await batch.commit();
    console.log(`Indeks nomor bot terisi: ${writes.length}.`);
  } catch (e) {
    console.error('gagal seed indeks nomor bot:', e.message);
  }
}

// Pengirim dicari di indeks global waPhoneIndex/{sha256(nomor)}
// langsung by-id; satu nomor bot melayani banyak keluarga, dan
// semua baca/tulis memakai keluarga pengirim. Bila indeks hilang
// atau gagal dibaca, nomor keluarga FAMILY_ID yang dikenal
// allowlist env tetap dilayani (cadangan terbukti), kecuali
// tautannya sudah dicabut/diganti menurut waLinks keluarga itu.
async function findSenderContext(number, botFamilyId = null) {
  if (botFamilyId) {
    // Bot pribadi: hanya anggota keluarga pemiliknya yang nomornya
    // terdaftar di waLinks keluarga itu. Tanpa fallback env/indeks
    // global, supaya tidak ada jalan masuk keluarga lain.
    const fam = await loadFamily(botFamilyId);
    const link = fam.links.find((l) => l.phone === number && !l.revoked);
    const sender = link && fam.members.find((m) => m.id === link.memberId);
    if (!sender || accessOf(sender) === 'child') return null;
    return { fam, sender };
  }
  let index = null;
  try {
    const snap = await firestore().collection('waPhoneIndex')
      .doc(phoneHash(number)).get();
    if (snap.exists) index = snap.data();
  } catch (e) {
    console.error('gagal membaca indeks nomor bot:', e.message);
  }
  if (index?.revoked) return null; // dicabut: jangan hidup dari env
  if (index?.familyId && index?.memberId) {
    const fam = await loadFamily(index.familyId);
    const link = fam.links.find((l) => l.memberId === index.memberId);
    const sender = fam.members.find((m) => m.id === index.memberId);
    // Status tautan keluarga adalah kebenaran terakhir: indeks basi
    // (dicabut/diganti nomor) tidak melayani siapa pun.
    if (!link || link.revoked || link.phone !== number ||
        !sender || accessOf(sender) === 'child') return null;
    return { fam, sender };
  }
  if (!FAMILY_ID || !ALLOWLIST.has(number)) return null;
  const fam = await loadFamily();
  const sender = resolveSender({
    number, links: fam.links, members: fam.members, allowlist: ALLOWLIST,
  });
  return sender ? { fam, sender } : null;
}

const daftarLimiter = createAttemptLimiter();
const DAFTAR_GAGAL = 'Kode tidak dikenal atau sudah tidak berlaku. ' +
  'Buat kode baru di aplikasi DuitKita, menu Keluarga > Bot WhatsApp, ' +
  'lalu kirim lagi "daftar KODE".';

async function handleDaftar(sock, jid, number, code) {
  const reply = (msg) => sock.sendMessage(jid, { text: msg });
  if (daftarLimiter.blocked(number)) {
    return reply('Terlalu banyak percobaan kode. Tunggu 15 menit, ' +
      'lalu coba lagi dengan kode baru dari aplikasi.');
  }
  const fail = () => {
    daftarLimiter.record(number);
    return reply(DAFTAR_GAGAL);
  };
  // Kode dicari di indeks global waLinkCodeIndex/{hash} by-id.
  // Kode lama buatan aplikasi 1.2.0 belum punya indeks: pindai
  // langsung waLinkCodes tiap keluarga sebagai cadangan.
  const hash = codeHash(code);
  let index = null;
  try {
    const snap = await firestore().collection('waLinkCodeIndex')
      .doc(hash).get();
    if (snap.exists) index = snap.data();
  } catch (e) {
    console.error('gagal membaca indeks kode bot:', e.message);
  }
  let familyId = index?.familyId;
  if (!familyId) {
    try {
      const families = await firestore().collection('families').get();
      for (const family of families.docs) {
        const snap = await family.ref.collection('waLinkCodes')
          .doc(hash).get();
        if (snap.exists) { familyId = family.id; break; }
      }
    } catch (e) {
      console.error('gagal memindai kode daftar:', e.message);
      return reply('Maaf, lagi ada gangguan. Coba lagi sebentar ya.');
    }
  }
  if (!familyId) return fail();
  const fam = await loadFamily(familyId);
  // Dokumen kode di keluarga adalah kebenaran terakhir (sekali
  // pakai, kedaluwarsa); indeks hanya penunjuk keluarganya.
  const codeSnap = await fam.family.collection('waLinkCodes')
    .doc(hash).get();
  const memberId = codeSnap.exists ? validLinkCode(codeSnap.data()) : null;
  if (!memberId) return fail();
  const member = fam.members.find((m) => m.id === memberId);
  if (!member || accessOf(member) === 'child') return fail();

  let prevIndex = null;
  try {
    const snap = await firestore().collection('waPhoneIndex')
      .doc(phoneHash(number)).get();
    if (snap.exists) prevIndex = snap.data();
  } catch (e) {
    console.error('gagal membaca indeks nomor bot:', e.message);
    return reply('Maaf, lagi ada gangguan. Coba lagi sebentar ya.');
  }
  const oldLink = fam.links.find((l) => l.memberId === memberId);
  const batch = firestore().batch();
  batch.set(fam.family.collection('waLinks').doc(memberId), {
    phone: number, familyId, revoked: false, source: 'code',
    linkedAt: FieldValue.serverTimestamp(),
  });
  batch.update(codeSnap.ref, { usedAt: FieldValue.serverTimestamp() });
  batch.set(firestore().collection('waLinkCodeIndex').doc(hash), {
    familyId, memberId, codeHash: hash,
    usedAt: FieldValue.serverTimestamp(),
  }, { merge: true });
  batch.set(firestore().collection('waPhoneIndex')
    .doc(phoneHash(number)), {
    familyId, memberId, revoked: false, linkedAtMs: Date.now(),
    updatedAt: FieldValue.serverTimestamp(),
  });
  // Satu nomor hanya untuk satu anggota: tautan lama nomor ini di
  // keluarga lain dicabut, dan indeks nomor lama anggota ini mati.
  if (prevIndex && !prevIndex.revoked &&
      (prevIndex.familyId !== familyId ||
       prevIndex.memberId !== memberId)) {
    batch.set(firestore().collection('families')
      .doc(prevIndex.familyId).collection('waLinks')
      .doc(prevIndex.memberId), { revoked: true }, { merge: true });
  }
  if (oldLink?.phone && oldLink.phone !== number) {
    batch.set(firestore().collection('waPhoneIndex')
      .doc(phoneHash(oldLink.phone)), {
      familyId, memberId, revoked: true,
      updatedAt: FieldValue.serverTimestamp(),
    }, { merge: true });
  }
  await batch.commit();
  return reply([
    `Halo ${member.name}! Nomor ini sekarang terhubung ke bot DuitKita.`,
    '',
    'Yang bisa diketik di sini:',
    '• Catat: belanja dapur 50rb, gaji masuk 5jt, uang saku untuk adek 20rb',
    '• saldo — sisa uang tiap anggota',
    '• ringkasan — pemasukan dan pengeluaran bulan ini',
    '• bantuan — daftar perintah',
    '',
    'Sesudah kirim catatan, balas YA untuk simpan.',
  ].join('\n'));
}

// Aturan sama seperti aplikasi: semua peran hanya untuk diri
// sendiri dan child, termasuk orang tua.
function allowed(sender, target) {
  return target.id === sender.id || accessOf(target) === 'child';
}

async function handleText(sock, jid, number, text, messageId, botFamilyId = null) {
  const reply = (msg) => sock.sendMessage(jid, { text: msg });
  const command = text.trim().toLowerCase();
  // Draft dan riwayat dipisah per bot supaya bot pribadi dan bot
  // bersama tidak saling menimpa untuk nomor yang sama.
  const scope = `${botFamilyId || 'bersama'}:${number}`;

  if (command === 'batal') {
    drafts.delete(scope);
    return reply('Dibatalkan. Tidak ada yang dicatat.');
  }
  if (['ya', 'iya', 'ok', 'simpan'].includes(command)) {
    const draft = drafts.get(scope);
    drafts.delete(scope);
    if (!draft || draft.expiresAt < Date.now()) {
      return reply('Tidak ada catatan yang menunggu. Kirim catatan dulu, ' +
        'misalnya "belanja dapur 50rb".');
    }
    return save(reply, draft);
  }

  let ctx;
  try {
    ctx = await findSenderContext(number, botFamilyId);
  } catch (e) {
    console.error('gagal membaca Firestore:', e.message);
    return reply('Maaf, lagi ada gangguan. Coba lagi sebentar ya.');
  }
  if (!ctx) return; // nomor tak dikenal/dicabut/bukan keluarga bot ini: diam
  if (routeDecision({
    botFamilyId, isDaftar: false, senderFamilyId: ctx.fam.familyId,
  }) !== 'layani') return;
  const { fam, sender } = ctx;
  const senderName = sender.name;

  if (['bantuan', 'help', 'menu'].includes(command)) {
    return reply(helpText(senderName));
  }

  // Nama dan label bebas dikenali; "adek"/"kakak" mengikuti label.
  const aliases = {};
  for (const m of fam.members) {
    const label = String(m.label || '').trim().toLowerCase();
    if (label && label !== m.name.toLowerCase() && !aliases[label]) {
      aliases[label] = m.name;
    }
  }
  const child = fam.members.find((m) => accessOf(m) === 'child');
  if (child && !aliases.adek && child.name.toLowerCase() !== 'adek') {
    aliases.adek = child.name;
  }
  const parsed = parseMessage(text, {
    senderName,
    memberNames: fam.members.map((m) => m.name),
    aliases,
    customCategories: fam.customCategories,
    archivedCategoryIds: fam.archivedCategoryIds,
  });
  if (parsed.ok) {
    const target = fam.members.find((m) => m.name === parsed.targetName);
    if (!target || !allowed(sender, target)) {
      return reply(`Maaf, ${senderName} tidak bisa mencatat untuk ` +
        `${parsed.targetName}. Catatan hanya untuk diri sendiri atau profil anak.`);
    }
    return offerDraft(reply, {
      number: scope, parsed, sender, target, fam, text, messageId,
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
        archivedCategoryIds: fam.archivedCategoryIds,
      });
      const { reply: aiReply, draft } = await askGemini({
        apiKey: process.env.GEMINI_API_KEY,
        relayUrl: process.env.AI_RELAY_URL || undefined,
        relayToken: process.env.AI_RELAY_TOKEN || undefined,
        model: process.env.GEMINI_MODEL || undefined,
        senderName,
        contextText,
        history: historyOf(scope),
        userText: text.trim(),
      });
      remember(scope, 'user', text.trim());
      remember(scope, 'bot', aiReply);
      const valid = validateDraft(draft, {
        sender, members: fam.members,
        customCategories: fam.customCategories,
        archivedCategoryIds: fam.archivedCategoryIds, allowed,
      });
      if (!valid) return reply(aiReply || unknownText());
      const intro = aiReply ? `${aiReply}\n\n` : '';
      return offerDraft(reply, {
        number: scope, parsed: valid, sender, target: valid.target, fam, text,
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

// ─── Manager multi-sesi ─────────────────────────────────────
// Sesi bersama (botFamilyId null) jalan persis seperti sebelumnya.
// Sesi pribadi per keluarga memakai folder auth terpisah dan hanya
// melayani keluarga pemiliknya. Status/QR sesi pribadi ditulis ke
// families/{id}/waBotPrivate/main (dibaca aplikasi keluarga itu
// saja); permintaan pairing/putus dibaca dari waBotRequests/{familyId}
// yang hanya bisa ditulis orang tua keluarga itu (rules).
const privateSessions = new Map(); // familyId -> {sock, stopping}

function privateStatusRef(familyId) {
  return firestore().collection('families').doc(familyId)
    .collection('waBotPrivate').doc('main');
}

async function writePrivateStatus(familyId, data) {
  try {
    await privateStatusRef(familyId).set({
      ...data, updatedAt: FieldValue.serverTimestamp(),
    }, { merge: true });
  } catch (e) {
    console.error('gagal menulis status bot pribadi:', e.message);
  }
}

async function startSession(botFamilyId) {
  const authDir = botFamilyId
    ? privateAuthDir(PRIVATE_AUTH_DIR, botFamilyId)
    : AUTH_DIR;
  await mkdir(authDir, { recursive: true, mode: 0o700 });
  const { state, saveCreds } = await useMultiFileAuthState(authDir);
  const sock = makeWASocket({ auth: state, logger: quietLogger });
  if (botFamilyId) {
    privateSessions.set(botFamilyId, { sock, stopping: false });
  }

  sock.ev.on('creds.update', saveCreds);
  sock.ev.on('connection.update', async ({ connection, lastDisconnect, qr }) => {
    if (qr) {
      if (botFamilyId) {
        // QR adalah kredensial sesi: hanya ke dokumen keluarga
        // pemilik, kedaluwarsa pendek, tidak pernah di-log.
        try {
          const png = await QRCode.toDataURL(qr, { width: 512, margin: 2 });
          await writePrivateStatus(botFamilyId, {
            status: 'menunggu_qr', qrPng: png,
            qrExpiresAt: Timestamp.fromMillis(Date.now() + 60 * 1000),
          });
        } catch (e) {
          console.error('gagal menerbitkan QR bot pribadi:', e.message);
        }
      } else {
        QRCode.toFile(`${AUTH_DIR}/qr.png`, qr, { width: 512 })
          .then(() => console.log('QR pairing diperbarui: auth/qr.png'))
          .catch((e) => console.error('gagal menulis QR:', e.message));
      }
    }
    if (connection === 'open') {
      if (botFamilyId) {
        const phone = (sock.user?.id || '').split('@')[0].split(':')[0];
        console.log('Bot pribadi satu keluarga terhubung.');
        await writePrivateStatus(botFamilyId, {
          status: 'terhubung', phone, maskedPhone: maskPhone(phone),
          qrPng: null, qrExpiresAt: null,
          connectedAt: FieldValue.serverTimestamp(),
        });
      } else {
        console.log('Terhubung ke WhatsApp.');
      }
    }
    if (connection === 'close') {
      const session = botFamilyId && privateSessions.get(botFamilyId);
      if (session?.stopping) return; // diputuskan dari aplikasi
      const code = lastDisconnect?.error?.output?.statusCode;
      if (code === DisconnectReason.loggedOut) {
        if (botFamilyId) {
          privateSessions.delete(botFamilyId);
          await writePrivateStatus(botFamilyId, {
            status: 'putus', qrPng: null, qrExpiresAt: null,
          });
          console.error('Bot pribadi keluar (logged out), perlu pairing ulang.');
        } else {
          console.error('Sesi WhatsApp keluar (logged out). Hapus folder auth ' +
            'lalu pairing ulang.');
        }
        return;
      }
      console.log(botFamilyId
        ? 'Bot pribadi putus, menyambung ulang 10 detik lagi...'
        : 'Koneksi putus, menyambung ulang 10 detik lagi...');
      setTimeout(() => {
        startSession(botFamilyId).catch((e) =>
          console.error('gagal menyambung ulang:', e.message));
      }, 10000);
    }
  });

  // Pairing code bot bersama hanya bila WA_PAIRING=code, karena
  // memintanya berulang kena batas WhatsApp. Bot pribadi selalu QR.
  if (!botFamilyId && !state.creds.registered && BOT_NUMBER &&
      !pairingRequested && process.env.WA_PAIRING === 'code') {
    pairingRequested = true;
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
      const phoneJid = jid.endsWith('@lid') ? msg.key.remoteJidAlt || '' : jid;
      const number = phoneJid.split('@')[0].split(':')[0];
      const text = msg.message?.conversation ||
        msg.message?.extendedTextMessage?.text;
      if (!text) continue;
      try {
        const code = parseDaftar(text);
        const route = routeDecision({
          botFamilyId, isDaftar: !!code,
          // Keluarga pengirim baru diketahui sesudah pencarian di
          // handleText; di sini daftar hanya untuk bot bersama.
          senderFamilyId: botFamilyId,
        });
        if (code && route === 'daftar') {
          await handleDaftar(sock, jid, number, code);
        } else if (!code) {
          await handleText(sock, jid, number, text, msg.key.id, botFamilyId);
        }
        // "daftar KODE" ke bot pribadi: diabaikan diam.
      } catch (e) {
        console.error('gagal menangani pesan:', e.message);
      }
    }
  });
  return sock;
}

async function disconnectPrivate(familyId) {
  const session = privateSessions.get(familyId);
  if (session) {
    session.stopping = true;
    privateSessions.delete(familyId);
    try { await session.sock.logout(); } catch { /* sudah putus */ }
    try { session.sock.end(undefined); } catch { /* abaikan */ }
  }
  // Sesi/auth bot pribadi dihapus: keluarga kembali bisa memakai
  // nomor bersama, dan nomor khusus itu bebas ditautkan ulang.
  await rm(privateAuthDir(PRIVATE_AUTH_DIR, familyId),
    { recursive: true, force: true });
  await writePrivateStatus(familyId, {
    status: 'putus', phone: null, maskedPhone: null,
    qrPng: null, qrExpiresAt: null,
  });
  console.log('Bot pribadi satu keluarga diputuskan dan sesinya dihapus.');
}

// Permintaan pairing/putus: aplikasi menulis dokumen top-level
// waBotRequests/{familyId} (rules: hanya orang tua keluarga itu),
// bot mendengarkan koleksi itu saja. Memindai semua keluarga tiap
// beberapa detik akan membakar kuota baca Firestore gratisan.
async function handlePrivateRequest(familyId, request) {
  const statusSnap = await privateStatusRef(familyId).get();
  const status = statusSnap.exists ? statusSnap.data() : null;
  const plan = planPrivateBot({
    request, status: status?.status ?? null,
    sessionActive: privateSessions.has(familyId),
  });
  if (plan === 'diam') return;
  if (plan === 'putuskan') return disconnectPrivate(familyId);
  if (privateSessions.has(familyId)) {
    // Sesi lama belum terhubung: mulai bersih supaya QR baru.
    const old = privateSessions.get(familyId);
    old.stopping = true;
    privateSessions.delete(familyId);
    try { old.sock.end(undefined); } catch { /* abaikan */ }
    await rm(privateAuthDir(PRIVATE_AUTH_DIR, familyId),
      { recursive: true, force: true });
  }
  await writePrivateStatus(familyId, { status: 'menunggu_qr' });
  startSession(familyId).catch((e) =>
    console.error('gagal memulai bot pribadi:', e.message));
}

function watchPrivateRequests() {
  firestore().collection('waBotRequests').onSnapshot((snap) => {
    for (const change of snap.docChanges()) {
      if (change.type === 'removed') continue;
      const familyId = change.doc.id;
      const request = change.doc.data();
      // Permintaan sekali jalan: hapus dulu supaya restart bot
      // tidak mengulang pairing/putus lama.
      change.doc.ref.delete().catch(() => {});
      handlePrivateRequest(familyId, request).catch((e) =>
        console.error('gagal menangani permintaan bot pribadi:', e.message));
    }
  }, (e) => console.error('gagal mendengarkan permintaan bot pribadi:',
    e.message));
}

// Sekali saat manager start: pulihkan sesi pribadi yang pernah
// terhubung (tanpa pairing ulang) dan bersihkan QR kedaluwarsa.
async function recoverPrivateBots() {
  try {
    const families = await firestore().collection('families').get();
    for (const family of families.docs) {
      const snap = await family.ref.collection('waBotPrivate')
        .doc('main').get();
      if (!snap.exists) continue;
      const status = snap.data();
      if (status.qrPng &&
          qrExpired(status.qrExpiresAt?.toMillis?.() ?? 0)) {
        await writePrivateStatus(family.id,
          { qrPng: null, qrExpiresAt: null });
      }
      if (planPrivateBot({
        request: null, status: status.status,
        sessionActive: privateSessions.has(family.id),
      }) === 'pulihkan') {
        startSession(family.id).catch((e) =>
          console.error('gagal memulihkan bot pribadi:', e.message));
      }
    }
  } catch (e) {
    console.error('gagal memulihkan bot pribadi:', e.message);
  }
}


seedEnvLinks().then(seedPhoneIndex).then(recoverPrivateBots);
watchPrivateRequests();
if (ALLOWLIST.size === 0) {
  console.warn('WA_NUMBERS kosong: pengirim hanya dari pendaftaran kode.');
}
startSession(null).catch((e) => {
  console.error('bot gagal jalan:', e.message);
  process.exit(1);
});
