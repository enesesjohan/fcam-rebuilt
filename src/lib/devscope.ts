// R116 — TAMPILAN AWAL GALERI = PERANGKAT INI (permintaan pengguna
// 2026-12-09): dulu galeri menampilkan SEMUA foto/video/audio dari semua
// perangkat workspace ("Semua Foto") — kini default-nya hanya media yang
// diambil/diunggah dari PERANGKAT PEMAKAI. Staf tetap bisa:
//   * 'this'   → hanya perangkat ini (DEFAULT BARU);
//   * 'pinned' → perangkat ini + perangkat yang DIPASANG (pin, maks 5);
//   * 'all'    → semua perangkat workspace (perilaku lama).
// Pilihan tersimpan PER-PERANGKAT (localStorage — tiap HP punya pilihannya
// sendiri), seperti preferensi tampilan lain (r29.view, r22.cols).
// Murni & tanpa React supaya bisa diuji (tests/r116-devscope.test.ts).
export type DevScope = 'this' | 'pinned' | 'all';

/** Batas jumlah perangkat yang bisa dipasang (PIN) selain perangkat ini. */
export const MAX_PINS = 5;

export const DEV_SCOPE_LABEL: Record<DevScope, string> = {
  this: 'Perangkat ini',
  pinned: 'Ini + yang dipasang',
  all: 'Semua perangkat',
};

const SCOPE_KEY = 'r116.scope';
const PINS_KEY = 'r116.pins';

/** Bersihkan nilai scope dari luar (localStorage lama/rusak) — 'this' bawaan. */
export function sanitizeScope(v: unknown): DevScope {
  return v === 'pinned' || v === 'all' ? v : 'this';
}

/** Baca pilihan scope tersimpan di perangkat ini (default: 'this'). */
export function loadScope(): DevScope {
  try { return sanitizeScope(JSON.parse(localStorage.getItem(SCOPE_KEY) ?? '""')); } catch { return 'this'; }
}

/** Simpan pilihan scope di perangkat ini. */
export function saveScope(s: DevScope): void {
  try { localStorage.setItem(SCOPE_KEY, JSON.stringify(s)); } catch { /* penyimpanan penuh/dilarang — abaikan */ }
}

/** Bersihkan daftar pin dari luar: unik, string sah, maks MAX_PINS. */
export function sanitizePins(v: unknown): string[] {
  if (!Array.isArray(v)) return [];
  const out: string[] = [];
  for (const x of v) {
    if (typeof x === 'string' && x && !out.includes(x) && out.length < MAX_PINS) out.push(x);
  }
  return out;
}

/** Baca daftar perangkat terpasang (pin) di perangkat ini. */
export function loadPins(): string[] {
  try { return sanitizePins(JSON.parse(localStorage.getItem(PINS_KEY) ?? '[]')); } catch { return []; }
}

/** Simpan daftar pin di perangkat ini (dibersihkan dulu). */
export function savePins(pins: string[]): void {
  try { localStorage.setItem(PINS_KEY, JSON.stringify(sanitizePins(pins))); } catch { /* */ }
}

/** Nyalakan/matikan pin sebuah perangkat. Perangkat sendiri tak bisa dipin
 *  (mode 'pinned' selalu menyertakannya). Maks MAX_PINS perangkat lain. */
export function togglePin(pins: readonly string[], deviceId: string, myId: string): string[] {
  if (!deviceId || deviceId === myId) return [...pins];
  if (pins.includes(deviceId)) return pins.filter((x) => x !== deviceId);
  if (pins.length >= MAX_PINS) return [...pins];
  return [...pins, deviceId];
}

/** Saring media menurut scope: himpunan deviceId yang boleh tampil.
 *  'all' = tanpa saringan (semua perangkat workspace). */
export function scopeAllows(scope: DevScope, myId: string, pins: readonly string[]): (deviceId: string) => boolean {
  if (scope === 'all') return () => true;
  if (scope === 'pinned') { const ok = new Set([myId, ...pins]); return (d: string) => ok.has(d); }
  return (d: string) => d === myId;
}

/** Terapkan scope ke daftar media (tipe apa pun yang punya deviceId). */
export function scopeFilter<T extends { deviceId: string }>(photos: readonly T[], scope: DevScope, myId: string, pins: readonly string[]): T[] {
  const allows = scopeAllows(scope, myId, pins);
  return photos.filter((p) => allows(p.deviceId));
}

/** Hitung jumlah media per perangkat (media aktif — hapus-pending tak ikut).
 *  Dipakai lembar scope & daftar pin supaya staf tahu isi tiap perangkat. */
export function countByDevice<T extends { deviceId: string; state?: string }>(photos: readonly T[]): Map<string, number> {
  const m = new Map<string, number>();
  for (const p of photos) {
    if (p.state === 'delete_pending') continue;
    m.set(p.deviceId, (m.get(p.deviceId) ?? 0) + 1);
  }
  return m;
}
