// Pendaftaran mandiri bot WhatsApp: logika murni tanpa Firestore
// supaya bisa diuji. Kode daftar 8 karakter hanya tersimpan sebagai
// hash SHA-256 (id dokumen waLinkCodes); waLinks/{memberId} memetakan
// nomor ke anggota, revoked=true berarti dicabut dan tidak boleh
// hidup lagi dari allowlist env lama.
import { createHash } from 'node:crypto';

export function codeHash(code) {
  return createHash('sha256')
    .update(String(code).trim().toUpperCase())
    .digest('hex');
}

/// "daftar KODE" -> KODE, selain itu null.
export function parseDaftar(text) {
  const m = String(text ?? '').trim().match(/^daftar\s+([A-Za-z0-9]{8})$/i);
  return m ? m[1].toUpperCase() : null;
}

/// Dokumen waLinkCodes sah dipakai? Mengembalikan memberId atau null.
export function validLinkCode(doc, now = Date.now()) {
  if (!doc || !doc.memberId) return null;
  if (doc.usedAt) return null;
  const expires = doc.expiresAt?.toMillis?.() ??
    (doc.expiresAt instanceof Date ? doc.expiresAt.getTime() : doc.expiresAt);
  if (!expires || expires <= now) return null;
  return doc.memberId;
}

/// Siapa pengirim ini? waLinks sumber utama; allowlist env cadangan
/// hanya bila anggota itu belum punya dokumen waLinks sama sekali,
/// jadi nomor yang dicabut/diganti tidak hidup lagi dari env.
export function resolveSender({ number, links = [], members = [], allowlist }) {
  const byId = new Map(members.map((m) => [m.id, m]));
  const link = links.find((l) => l.phone === number);
  if (link) {
    if (link.revoked) return null;
    const member = byId.get(link.memberId);
    return member && member.role !== 'child' ? member : null;
  }
  const envName = allowlist?.get(number);
  if (!envName) return null;
  const member = members.find((m) => m.name === envName);
  if (!member || member.role === 'child') return null;
  if (links.some((l) => l.memberId === member.id)) return null;
  return member;
}

/// Dari kandidat waLinks lintas keluarga untuk satu nomor, pilih
/// tautan aktifnya. Nomor yang pindah keluarga: tautan aktif menang
/// atas penanda revoked lama; hanya revoked berarti tidak dilayani.
export function pickLink(candidates = []) {
  return candidates.find((c) => !c.revoked) ?? null;
}

/// Tautan awal dari allowlist env supaya status di aplikasi jujur:
/// hanya anggota dewasa tanpa dokumen waLinks, nomor belum diklaim.
export function seedPlan({ allowlist, members = [], links = [] }) {
  const plan = [];
  const claimed = new Set(links.map((l) => l.phone));
  for (const [number, name] of allowlist ?? []) {
    const member = members.find((m) => m.name === name);
    if (!member || member.role === 'child') continue;
    if (links.some((l) => l.memberId === member.id)) continue;
    if (claimed.has(number)) continue;
    claimed.add(number);
    plan.push({ memberId: member.id, phone: number });
  }
  return plan;
}

/// Pembatas percobaan kode salah per nomor, di memori proses.
export function createAttemptLimiter({ max = 5, windowMs = 15 * 60 * 1000 } = {}) {
  const attempts = new Map();
  return {
    blocked(number, now = Date.now()) {
      const list = (attempts.get(number) ?? [])
        .filter((t) => now - t < windowMs);
      attempts.set(number, list);
      return list.length >= max;
    },
    record(number, now = Date.now()) {
      const list = (attempts.get(number) ?? [])
        .filter((t) => now - t < windowMs);
      list.push(now);
      attempts.set(number, list);
    },
  };
}
