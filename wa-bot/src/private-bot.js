// Bot nomor sendiri per keluarga: helper murni supaya routing dan
// isolasinya teruji tanpa WhatsApp/Firestore asli.
//
// Sesi pribadi hanya melayani anggota keluarga pemiliknya yang
// nomornya sudah terdaftar di waLinks keluarga itu. Perintah
// "daftar KODE" tidak berlaku di bot pribadi (pendaftaran nomor
// anggota tetap lewat bot bersama), nomor asing diabaikan diam.

import { join } from 'node:path';

/** Folder auth sesi pribadi, terpisah per keluarga. */
export function privateAuthDir(baseDir, familyId) {
  // familyId dari Firestore, tetap saring supaya tidak bisa keluar
  // dari folder sesi pribadi.
  const safe = String(familyId).replace(/[^A-Za-z0-9_-]/g, '');
  return join(baseDir, safe);
}

/**
 * Keputusan routing satu pesan masuk.
 * botFamilyId null = bot bersama; selain itu bot pribadi keluarga itu.
 * Mengembalikan 'daftar' | 'layani' | 'abaikan'.
 */
export function routeDecision({ botFamilyId, isDaftar, senderFamilyId }) {
  if (botFamilyId) {
    if (isDaftar) return 'abaikan';
    return senderFamilyId === botFamilyId ? 'layani' : 'abaikan';
  }
  if (isDaftar) return 'daftar';
  return senderFamilyId ? 'layani' : 'abaikan';
}

/** QR pairing kedaluwarsa: harus dibersihkan dari Firestore. */
export function qrExpired(qrExpiresAtMs, nowMs = Date.now()) {
  return !qrExpiresAtMs || qrExpiresAtMs <= nowMs;
}

/** Nomor tersamar untuk status di aplikasi: 0812••••7890. */
export function maskPhone(phone) {
  let digits = String(phone || '').replace(/\D/g, '');
  if (digits.startsWith('62')) digits = `0${digits.slice(2)}`;
  if (digits.length <= 8) return digits;
  return `${digits.slice(0, 4)}••••${digits.slice(-4)}`;
}

/**
 * Rencana tindak lanjut permintaan aplikasi untuk satu keluarga.
 * request: {action:'pair'|'disconnect'} | null
 * status: 'menunggu_qr'|'terhubung'|'putus'|null
 * sessionActive: sesi pribadi sedang jalan di manager.
 * Mengembalikan 'mulai-pairing' | 'putuskan' | 'pulihkan' | 'diam'.
 */
export function planPrivateBot({ request, status, sessionActive }) {
  if (request?.action === 'disconnect') return 'putuskan';
  if (request?.action === 'pair') {
    return sessionActive && status === 'terhubung' ? 'diam' : 'mulai-pairing';
  }
  // Tanpa permintaan: sesi yang pernah terhubung dipulihkan sesudah
  // restart manager, tanpa pairing ulang.
  if (status === 'terhubung' && !sessionActive) return 'pulihkan';
  return 'diam';
}
