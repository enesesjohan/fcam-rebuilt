// R95: REM SINKRONISASI (permintaan staf lapangan 2026-11-23: "bisa nggak kita
// buat fitur untuk stop sinkronisasi even ketika kita sedang online... selain
// itu juga kita bisa memperlambatnya: full speed, medium speed, low speed,
// full stop"). Empat kedudukan rem, tersimpan per perangkat (localStorage
// 'sl.syncspeed'), tanpa perubahan server:
//   penuh    — perilaku biasa (tanpa rem).
//   sedang   — unggahan dipaksa berkelah 384 KB/bongkah @ ±96 KB/s + jeda
//              antar-item 1,5 dtk (HP tetap nyaman dipakai sambil sinkron).
//   lambat   — 128 KB/bongkah @ ±24 KB/s + jeda antar-item 8 dtk (kuota/sinyal tipis).
//   berhenti — SEMUA trafik sinkron berhenti (unggah, meta, thumbnail, tarik
//              perubahan); antrean AMAN di perangkat dan lanjut otomatis begitu
//              rem dilepas. Banner global tampil di semua layar (App.tsx).
// Pacing berkas besar presisi lewat bongkah (applySpeedCap); berkas kecil
// (satu permintaan) diatur lewat jeda antar-item. Murni — diuji di
// tests/r95-lapangan.test.ts.
export type SyncSpeed = 'penuh' | 'sedang' | 'lambat' | 'berhenti';

const KEY = 'sl.syncspeed';

export interface SpeedInfo { label: string; desc: string; chunkBytes: number; bytesPerSec: number; itemPauseMs: number }

export const SPEED_INFO: Record<SyncSpeed, SpeedInfo> = {
  penuh: { label: 'Penuh', desc: 'Kecepatan penuh — perilaku biasa, tanpa rem.', chunkBytes: 0, bytesPerSec: 0, itemPauseMs: 0 },
  sedang: { label: 'Sedang', desc: '±96 KB/s — unggahan jalan pelan; HP tetap lancar dipakai sambil menunggu.', chunkBytes: 384_000, bytesPerSec: 96_000, itemPauseMs: 1_500 },
  lambat: { label: 'Lambat', desc: '±24 KB/s — paling hemat kuota, untuk sinyal/kuota tipis.', chunkBytes: 128_000, bytesPerSec: 24_000, itemPauseMs: 8_000 },
  berhenti: { label: 'Berhenti', desc: 'Semua unggahan & tarik data DITAHAN. Antrean aman di perangkat — lanjut otomatis saat rem dilepas.', chunkBytes: 0, bytesPerSec: 0, itemPauseMs: 0 },
};

export function normSpeed(v: unknown): SyncSpeed {
  return v === 'sedang' || v === 'lambat' || v === 'berhenti' ? v : 'penuh';
}

let speed: SyncSpeed = 'penuh';
try { speed = normSpeed(JSON.parse(localStorage.getItem(KEY) ?? '""')); } catch { /* lingkungan uji tanpa DOM */ }

const subs = new Set<() => void>();
export const subscribeSpeed = (f: () => void) => { subs.add(f); return () => { subs.delete(f); }; };
export const getSyncSpeed = (): SyncSpeed => speed;

/** Dipanggil sync.ts saat registrasi agar pelepasan rem langsung menendang mesin. */
let kickHook: (() => void) | null = null;
export function setSpeedKick(fn: (() => void) | null) { kickHook = fn; }

export function setSyncSpeed(v: unknown): SyncSpeed {
  const n = normSpeed(v);
  if (n === speed) return speed;
  speed = n;
  try { localStorage.setItem(KEY, JSON.stringify(n)); } catch { /* */ }
  subs.forEach((f) => f());
  try { kickHook?.(); } catch { /* */ }
  return speed;
}

/** Rem ditarik di tengah unggah berkelah — berkas dikembalikan ke antrean UTUH. */
export class SyncPausedError extends Error {
  constructor() { super('Sinkronisasi dijeda (rem sinkron).'); this.name = 'SyncPausedError'; }
}

export interface SpeedPlan { chunked: boolean; chunkSize: number; minMsPerChunk: number }

/** R95: sadar-rem — rencana dasar (R81 berkelah + R86 hemat-kamera) diperketat
 *  sesuai kedudukan rem. Murni (tanpa import balik ke sync.ts — bebas siklus).
 *  Sedang/Lambat SELALU lebih ketat dari mode hemat-kamera R86 (200 KB/s):
 *  sedang 96 KB/s < 200 KB/s < penuh. */
export function applySpeedCap(base: SpeedPlan, size: number, sp: SyncSpeed): SpeedPlan {
  if (sp !== 'sedang' && sp !== 'lambat') return base; // penuh/berhenti: pola lama (berhenti tak pernah sampai sini)
  const cap = SPEED_INFO[sp];
  if (size <= cap.chunkBytes) return { chunked: false, chunkSize: 0, minMsPerChunk: 0 };
  const minMs = Math.round((cap.chunkBytes / cap.bytesPerSec) * 1000);
  return { chunked: true, chunkSize: cap.chunkBytes, minMsPerChunk: minMs };
}

export function speedItemPauseMs(sp: SyncSpeed): number { return SPEED_INFO[sp].itemPauseMs; }
