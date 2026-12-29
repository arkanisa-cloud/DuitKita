import { test } from 'node:test';
import assert from 'node:assert/strict';
import {
  privateAuthDir, routeDecision, qrExpired, maskPhone, planPrivateBot,
} from './private-bot.js';

test('bot pribadi hanya melayani keluarga pemiliknya', () => {
  assert.equal(routeDecision({
    botFamilyId: 'keluarga-a', isDaftar: false, senderFamilyId: 'keluarga-a',
  }), 'layani');
  // Isolasi: anggota keluarga B di bot pribadi keluarga A diabaikan.
  assert.equal(routeDecision({
    botFamilyId: 'keluarga-a', isDaftar: false, senderFamilyId: 'keluarga-b',
  }), 'abaikan');
  // Nomor asing di bot pribadi diabaikan.
  assert.equal(routeDecision({
    botFamilyId: 'keluarga-a', isDaftar: false, senderFamilyId: null,
  }), 'abaikan');
});

test('daftar kode tidak berlaku di bot pribadi, berlaku di bot bersama', () => {
  assert.equal(routeDecision({
    botFamilyId: 'keluarga-a', isDaftar: true, senderFamilyId: 'keluarga-a',
  }), 'abaikan');
  assert.equal(routeDecision({
    botFamilyId: null, isDaftar: true, senderFamilyId: null,
  }), 'daftar');
  assert.equal(routeDecision({
    botFamilyId: null, isDaftar: false, senderFamilyId: 'keluarga-b',
  }), 'layani');
  assert.equal(routeDecision({
    botFamilyId: null, isDaftar: false, senderFamilyId: null,
  }), 'abaikan');
});

test('dua bot pribadi tidak saling melayani', () => {
  for (const [bot, sender, hasil] of [
    ['a', 'a', 'layani'], ['a', 'b', 'abaikan'],
    ['b', 'b', 'layani'], ['b', 'a', 'abaikan'],
  ]) {
    assert.equal(routeDecision({
      botFamilyId: bot, isDaftar: false, senderFamilyId: sender,
    }), hasil);
  }
});

test('folder auth pribadi terpisah dan tidak bisa keluar folder', () => {
  assert.equal(privateAuthDir('/auth-private', 'keluargaA'),
    '/auth-private/keluargaA');
  assert.equal(privateAuthDir('/auth-private', '../jahat'),
    '/auth-private/jahat');
});

test('QR kedaluwarsa terdeteksi untuk dibersihkan', () => {
  assert.equal(qrExpired(1000, 2000), true);
  assert.equal(qrExpired(3000, 2000), false);
  assert.equal(qrExpired(null, 2000), true);
});

test('nomor bot pribadi tersamar', () => {
  assert.equal(maskPhone('6281234567890'), '0812••••7890');
});

test('rencana pairing, putus, dan pemulihan sesi', () => {
  assert.equal(planPrivateBot({
    request: { action: 'pair' }, status: null, sessionActive: false,
  }), 'mulai-pairing');
  assert.equal(planPrivateBot({
    request: { action: 'pair' }, status: 'terhubung', sessionActive: true,
  }), 'diam');
  assert.equal(planPrivateBot({
    request: { action: 'disconnect' }, status: 'terhubung',
    sessionActive: true,
  }), 'putuskan');
  // Restart manager: sesi terhubung dipulihkan tanpa pairing ulang.
  assert.equal(planPrivateBot({
    request: null, status: 'terhubung', sessionActive: false,
  }), 'pulihkan');
  assert.equal(planPrivateBot({
    request: null, status: 'putus', sessionActive: false,
  }), 'diam');
});
