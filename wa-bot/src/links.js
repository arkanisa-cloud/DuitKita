// Pendaftaran mandiri bot WhatsApp: logika murni tanpa Firestore
// supaya bisa diuji. Kode daftar 8 karakter hanya tersimpan sebagai
// hash SHA-256 (id dokumen waLinkCodes); waLinks/{memberId} memetakan
// nomor ke anggota, revoked=true berarti dicabut dan tidak boleh
// hidup lagi dari allowlist env lama.
//
// PENTING (bug 1.2.0, 26 Des 2026): query collectionGroup equality
// (waLinks phone / waLinkCodes codeHash) butuh index COLLECTION_GROUP
// yang dibuat manual di Firebase Console; emulator tidak menangkapnya
// dan bot asli membalas "lagi ada gangguan". Jangan pakai lagi tanpa
// index ter-deploy. Jalurnya indeks global by-id: bot membaca
// waPhoneIndex/{sha256(nomor)} dan waLinkCodeIndex/{hash kode}
// langsung, tanpa query.
import { createHash } from 'node:crypto';

/// Hak akses dari data baru, fallback role lama.
export function accessOf(member) {
  if (['admin','member','child'].includes(member?.access)) return member.access;
  return member?.role === 'parent' ? 'admin'
    : member?.role === 'child' ? 'child' : 'member';
}
export const isChildMember = (m) => accessOf(m) === 'child';
export const isActiveMember = (m) => m && m.isActive !== false;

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
    return isActiveMember(member) && !isChildMember(member) ? member : null;
  }
  const envName = allowlist?.get(number);
  if (!envName) return null;
  const member = members.find((m) => m.name === envName);
  if (!isActiveMember(member) || isChildMember(member)) return null;
  if (links.some((l) => l.memberId === member.id)) return null;
  return member;
}

/// Id dokumen waPhoneIndex untuk satu nomor: hash, bukan nomor polos,
/// supaya indeks global tidak menjadi daftar nomor keluarga.
export function phoneHash(number) {
  return createHash('sha256').update(String(number)).digest('hex');
}

/// Rencana seed/migrasi waPhoneIndex dari hasil pindai langsung
/// families/*/waLinks (bukan collectionGroup). scanned: tautan semua
/// keluarga {familyId, memberId, phone, revoked, linkedAtMs};
/// existing: Map hash -> dokumen indeks yang sudah ada. Indeks yang
/// lebih baru tidak ditimpa; nomor yang hanya revoked ditulis sebagai
/// penanda revoked supaya tidak hidup lagi dari allowlist env.
export function planPhoneIndex(scanned = [], existing = new Map()) {
  const byPhone = new Map();
  for (const link of scanned) {
    if (!link.phone || !link.familyId || !link.memberId) continue;
    const list = byPhone.get(link.phone) ?? [];
    list.push(link);
    byPhone.set(link.phone, list);
  }
  const writes = [];
  for (const [phone, links] of byPhone) {
    const hash = phoneHash(phone);
    const current = existing.get(hash);
    const newest = (list) => list.reduce((a, b) =>
      (b.linkedAtMs ?? 0) > (a.linkedAtMs ?? 0) ? b : a);
    const active = links.filter((l) => !l.revoked);
    if (active.length) {
      const link = newest(active);
      const same = current && !current.revoked &&
        current.familyId === link.familyId &&
        current.memberId === link.memberId;
      if (same) continue;
      // Indeks lain yang lebih baru menang (pendaftaran ulang sesudah
      // pindai ini tidak boleh ditimpa data lama).
      if (current && (current.linkedAtMs ?? 0) > (link.linkedAtMs ?? 0)) {
        continue;
      }
      writes.push({
        hash, familyId: link.familyId, memberId: link.memberId,
        revoked: false, linkedAtMs: link.linkedAtMs ?? 0,
      });
    } else {
      const link = newest(links);
      if (current?.revoked) continue;
      if (current && !(current.familyId === link.familyId &&
          current.memberId === link.memberId)) continue;
      writes.push({
        hash, familyId: link.familyId, memberId: link.memberId,
        revoked: true, linkedAtMs: link.linkedAtMs ?? 0,
      });
    }
  }
  return writes;
}

/// Tautan awal dari allowlist env supaya status di aplikasi jujur:
/// hanya anggota dewasa tanpa dokumen waLinks, nomor belum diklaim.
export function seedPlan({ allowlist, members = [], links = [] }) {
  const plan = [];
  const claimed = new Set(links.map((l) => l.phone));
  for (const [number, name] of allowlist ?? []) {
    const member = members.find((m) => m.name === name);
    if (!isActiveMember(member) || isChildMember(member)) continue;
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
