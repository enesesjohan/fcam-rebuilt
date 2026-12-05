// R63: GERBANG PERANGKAT (fitur 3/5) — logika MURNI tanpa import runtime dari
// auth.ts supaya bebas siklus & dapat diuji langsung (tests/gate.test.ts).
// KEBIJAKAN (jawaban lapangan):
//   #1 Berlaku ke SEMUA perangkat (HP/tablet/PC — bukan hanya layar sentuh).
//   #2 Timer 3 menit: sesi perangkat yang belum lolos gerbang dibatasi waktu;
//       lewat waktu = dikeluarkan (401 gate_expired dari auth.getAuth).
//   #3 SEMUA rute tulis staf digerbang (requireWriteAuth di auth.ts).
//   #4 Perangkat LAMA (punya sesi saat migrasi 0018) = pengecualian permanen
//       (state 'legacy' — tidak pernah dihitung ulang).
// ATURAN NAMA DIRAHASIAKAN: syarat panjang nama HIDUP HANYA DI BERKAS INI
// (konstanta MIN_NAME). Tidak pernah muncul di respons, teks error, atau
// bundel klien — klien hanya menerima boolean nameOk. Pesan UI menyuruh
// "perjelas nama perangkat" tanpa menyebut angka apa pun.
import { HttpError, now } from './util';

/** Batas waktu mode terbatas (ms) — 3 menit (jawaban lapangan #2). */
export const GATE_MS = 180_000;

/** Syarat panjang nama perangkat — RAHASIA: jangan pernah dibocorkan ke luar. */
const MIN_NAME = 5;

export interface GateInfo {
  pass: boolean;                       // sesi perangkat ini boleh menulis?
  state: 'legacy' | 'ok' | 'pending';  // legacy = pengecualian; ok = lolos; pending = mode terbatas
  nameOk: boolean;                     // nama perangkat sudah sah?
  pwaOk: boolean;                      // aplikasi sudah terpasang (dilaporkan klien)?
  deadline: number;                    // epoch ms batas mode terbatas (0 = tanpa batas)
}
/** Tanpa deadline — dipakai resolveGate; deadline diisi pemanggil dari sesi. */
export type GateProgress = Omit<GateInfo, 'deadline'>;

/** Sesi seperti yang dilihat gate (struktural — Auth auth.ts memenuhi ini). */
export interface GateSession { deviceId: string; gateOk: boolean; gateDeadline: number }

/** Permukaan DB minimum supaya bisa diuji dengan fake (tests/gate.test.ts). */
export interface GateDb {
  prepare(query: string): { bind(...vals: unknown[]): { first<T>(): Promise<T | null>; run(): Promise<unknown> } };
}

/** Nama perangkat sah? (normalisasi spasi; aturan panangan DIRAHASIAKAN) */
export function nameOkOf(raw: unknown): boolean {
  const s = (typeof raw === 'string' ? raw : '').replace(/\s+/g, ' ').trim();
  return s.length >= MIN_NAME;
}

/** Pesan gerbang — ramah, menyebut LANGKAH, bukan aturan (anti bocor). */
export const GATE_MSG =
  'Perangkat belum selesai diatur — mode terbatas: galeri hanya tampilan kabur dan unggah/ubah/hapus dimatikan. ' +
  'Beri nama perangkat yang jelas di Pengaturan dan pasang aplikasi ke layar utama, lalu coba lagi.';

/**
 * Hitung/mutahirkan status gerbang satu perangkat (dipanggil saat login,
 * aktivasi, dan laporan POST /api/device/gate).
 * - deviceId kosong (klien pra-R44) = lolos — preseden R51 (isDeviceBanned).
 * - Baris 'legacy' = pengecualian permanen, tidak dihitung ulang (#4).
 * - pwa_ok LENGKET: pernah dilaporkan terpasang tetap sah (dibuka lagi di
 *   tab browser biasa tidak menurunkan status).
 * - name_ok dihitung ulang dari nama terbaru (ganti nama jadi tidak sah
 *   => kembali 'pending'; kembali sah => 'ok').
 */
export async function resolveGate(db: GateDb, deviceId: string, label: string, deviceName: string, pwaInstalled: boolean): Promise<GateProgress> {
  if (!deviceId) return { pass: true, state: 'legacy', nameOk: true, pwaOk: true };
  const nameOk = nameOkOf(deviceName);
  const row = await db.prepare('SELECT state,name_ok,pwa_ok FROM device_gate WHERE device_id=?1').bind(deviceId)
    .first<{ state: string; name_ok: number; pwa_ok: number }>();
  if (!row) {
    const pwaOk = pwaInstalled;
    const state: GateInfo['state'] = nameOk && pwaOk ? 'ok' : 'pending';
    await db.prepare('INSERT INTO device_gate(device_id,state,name_ok,pwa_ok,label,updated_at) VALUES(?1,?2,?3,?4,?5,?6)')
      .bind(deviceId, state, nameOk ? 1 : 0, pwaOk ? 1 : 0, label.slice(0, 60), now()).run();
    return { pass: state === 'ok', state, nameOk, pwaOk };
  }
  if (row.state === 'legacy') return { pass: true, state: 'legacy', nameOk: true, pwaOk: true };
  const pwaOk = pwaInstalled || row.pwa_ok === 1;
  const state: GateInfo['state'] = nameOk && pwaOk ? 'ok' : 'pending';
  const nameN = nameOk ? 1 : 0;
  const pwaN = pwaOk ? 1 : 0;
  if (state !== row.state || nameN !== row.name_ok || pwaN !== row.pwa_ok || label.slice(0, 60) !== '') {
    await db.prepare('UPDATE device_gate SET state=?2,name_ok=?3,pwa_ok=?4,label=?5,updated_at=?6 WHERE device_id=?1')
      .bind(deviceId, state, nameN, pwaN, label.slice(0, 60), now()).run();
  }
  return { pass: state === 'ok', state, nameOk, pwaOk };
}

/**
 * Status gerbang utk SESI yang sedang jalan (GET /api/auth/session & GET
 * /api/device/gate). `pass` mengikuti sesi (kolom gate_ok — kebenaran yang
 * dipakai enforcement); detail nameOk/pwaOk dari baris device_gate utk hint
 * UI. Tanpa baris (mis. dihapus admin): fail-closed mengikuti sesi.
 */
export async function sessionGate(db: GateDb, a: GateSession): Promise<GateInfo> {
  if (!a.deviceId) return { pass: true, state: 'legacy', nameOk: true, pwaOk: true, deadline: 0 };
  const row = await db.prepare('SELECT state,name_ok,pwa_ok FROM device_gate WHERE device_id=?1').bind(a.deviceId)
    .first<{ state: string; name_ok: number; pwa_ok: number }>();
  if (!row) return { pass: a.gateOk, state: a.gateOk ? 'ok' : 'pending', nameOk: false, pwaOk: false, deadline: a.gateOk ? 0 : a.gateDeadline };
  if (row.state === 'legacy') return { pass: true, state: 'legacy', nameOk: true, pwaOk: true, deadline: 0 };
  return { pass: a.gateOk, state: row.state === 'ok' ? 'ok' : 'pending', nameOk: row.name_ok === 1, pwaOk: row.pwa_ok === 1, deadline: a.gateOk ? 0 : a.gateDeadline };
}

/** Tolak bila sesi ini belum lolos gerbang. `msg` khusus utk konteks non-tulis. */
export function assertWriteAllowed(a: GateSession, msg?: string): void {
  if (!a.gateOk) throw new HttpError(403, 'device_gate', msg ?? GATE_MSG);
}
