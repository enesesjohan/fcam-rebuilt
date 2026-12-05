// R109 — KONTRAK TIMELINE STUDIO VIDEO (JSON v1), dipakai BERSAMA oleh:
//   1) renderer DI PERANGKAT  (src/lib/vedit-client.ts  — fase 1, aktif),
//   2) antrean render SERVER   (worker/src/vedit.ts     — fase 2, jalannya
//      sudah disiapkan: antrean job + daftar node + heartbeat + claim/result).
// Selama format datanya SATU, "dirender di mana" hanyalah parameter — HP bisa
// merender sendiri HARI INI, node server menyusul TANPA mengubah format.
// (Keputusan analisa 2026-12-03: "satu editor, satu timeline JSON, dua tempat
//  render" — staf boleh pilih: resource HP-nya sendiri atau resource server.)
//
// Berkas ini HARUS murni (tanpa DOM / tanpa API Cloudflare) supaya boleh
// diimpor oleh app (vite) MAUPUN worker (tsc terpisah) sekaligus.

export const VEDIT_SCHEMA_VERSION = 1;

/** Potongan minimal (detik) — sama dengan MIN_TRIM_SEM videostudio. */
export const VEDIT_MIN_TRIM_SEC = 1;
/** Batas aman jumlah overlay (teks + takarir + blur digabung). */
export const VEDIT_MAX_OVERLAYS = 16;
/** Maksimal karakter satu teks/takarir. */
export const VEDIT_TEXT_MAX = 200;
/** Kekuatan blur (px pada sisi pendek hasil 720p) — rentang sah. */
export const VEDIT_BLUR_MIN = 4;
export const VEDIT_BLUR_MAX = 64;
/** Durasi maksimal video yang boleh diproses (detik) — pagar seragam. */
export const VEDIT_MAX_SEC = 300;

/** Heartbeat node: dinyatakan ONLINE bila terdengar dalam rentang ini. */
export const VEDIT_NODE_TTL_MS = 180_000;
/** Job 'claimed' oleh node yang lalu diam > rentang ini direset ke 'queued'
 *  (node mati di tengah masak → setengah masakan dibuang, order diulang). */
export const VEDIT_CLAIM_STALE_MS = 30 * 60_000;

export type VeditTextPos = 'tl' | 'tc' | 'tr' | 'ml' | 'mc' | 'mr' | 'bl' | 'bc' | 'br';
export const VEDIT_TEXT_POS: readonly VeditTextPos[] = ['tl', 'tc', 'tr', 'ml', 'mc', 'mr', 'bl', 'bc', 'br'];

export interface VeditText {
  id: string;
  text: string;
  pos: VeditTextPos;
  /** Ukuran relatif tinggi frame (0.03..0.14). */
  size: number;
  color: string; // #rrggbb
  from: number; to: number; // detik ABSOLUT di video sumber
}

export interface VeditCaption { id: string; text: string; from: number; to: number }

/** Kotak blur privasi — koordinat 0..1 relatif frame (x,y,kiri-atas; w,h). */
export interface VeditBlur { id: string; x: number; y: number; w: number; h: number; strength: number }

export interface VeditMusic { name: string; photoId: string; volume: number; duck: boolean }

export interface VeditTimeline {
  v: typeof VEDIT_SCHEMA_VERSION;
  srcPhotoId: string;
  trim: { from: number; to: number };
  texts: VeditText[];
  captions: VeditCaption[];
  blurs: VeditBlur[];
  watermark: boolean;
  watermarkText: string;
  music: VeditMusic | null;
}

export type VeditCheck = { ok: true; duration: number } | { ok: false; error: string };

const isFin = (n: unknown): n is number => typeof n === 'number' && Number.isFinite(n);
const isHex = (s: string): boolean => /^#[0-9a-fA-F]{6}$/.test(s);
const idOk = (s: unknown): s is string => typeof s === 'string' && s.length >= 1 && s.length <= 64;

/** Durasi hasil = jendela trim (detik). */
export function veditDuration(tl: VeditTimeline): number {
  return Math.max(0, tl.trim.to - tl.trim.from);
}

/** Template awal dari video sumber (watermark menyala + nama aplikasi). */
export function defaultVeditTimeline(srcPhotoId: string, duration: number, watermarkText: string): VeditTimeline {
  const d = isFin(duration) && duration > VEDIT_MIN_TRIM_SEC ? duration : VEDIT_MIN_TRIM_SEC;
  return {
    v: VEDIT_SCHEMA_VERSION,
    srcPhotoId: srcPhotoId || '',
    trim: { from: 0, to: Math.min(d, VEDIT_MAX_SEC) },
    texts: [],
    captions: [],
    blurs: [],
    watermark: true,
    watermarkText: String(watermarkText || '').slice(0, 60) || 'OCAMI',
    music: null,
  };
}

/** Validasi menyeluruh (bentuk + batas). durasiSumber opsional (bila sudah
 *  terbaca) — to tidak boleh melewati durasi sumber saat itu diketahui. */
export function validateVeditTimeline(x: unknown, durasiSumber?: number | null): VeditCheck {
  if (typeof x !== 'object' || x === null) return { ok: false, error: 'Timeline tidak valid (bukan objek).' };
  const tl = x as Record<string, unknown>;
  if (tl.v !== VEDIT_SCHEMA_VERSION) return { ok: false, error: `Versi timeline tidak dikenal (harus ${VEDIT_SCHEMA_VERSION}).` };
  if (!idOk(tl.srcPhotoId)) return { ok: false, error: 'ID media sumber tidak valid.' };
  const tr = tl.trim as Record<string, unknown> | undefined;
  if (typeof tr !== 'object' || tr === null || !isFin(tr.from) || !isFin(tr.to))
    return { ok: false, error: 'Jendela potongan tidak valid.' };
  const from = tr.from, to = tr.to;
  if (from < 0) return { ok: false, error: 'Awal potongan tidak boleh negatif.' };
  if (to - from < VEDIT_MIN_TRIM_SEC) return { ok: false, error: `Panjang potongan minimal ${VEDIT_MIN_TRIM_SEC} detik.` };
  if (to - from > VEDIT_MAX_SEC) return { ok: false, error: `Panjang potongan maksimal ${VEDIT_MAX_SEC} detik.` };
  if (isFin(durasiSumber) && durasiSumber > 0 && to > durasiSumber + 0.05)
    return { ok: false, error: 'Akhir potongan melewati durasi video sumber.' };

  const texts = Array.isArray(tl.texts) ? tl.texts : null;
  const captions = Array.isArray(tl.captions) ? tl.captions : null;
  const blurs = Array.isArray(tl.blurs) ? tl.blurs : null;
  if (!texts || !captions || !blurs) return { ok: false, error: 'Daftar overlay tidak valid.' };
  const total = texts.length + captions.length + blurs.length;
  if (total > VEDIT_MAX_OVERLAYS) return { ok: false, error: `Terlalu banyak overlay (maks ${VEDIT_MAX_OVERLAYS} gabungan).` };

  for (const t of texts as Record<string, unknown>[]) {
    if (!idOk(t.id)) return { ok: false, error: 'ID teks tidak valid.' };
    if (typeof t.text !== 'string' || !t.text.trim() || t.text.length > VEDIT_TEXT_MAX)
      return { ok: false, error: `Teks harus 1-${VEDIT_TEXT_MAX} karakter.` };
    if (!isFin(t.size) || t.size < 0.03 || t.size > 0.14) return { ok: false, error: 'Ukuran teks di luar rentang aman.' };
    if (typeof t.pos !== 'string' || !(VEDIT_TEXT_POS as readonly string[]).includes(t.pos))
      return { ok: false, error: 'Posisi teks tidak dikenal.' };
    if (typeof t.color !== 'string' || !isHex(t.color)) return { ok: false, error: 'Warna teks harus #rrggbb.' };
    if (!isFin(t.from) || !isFin(t.to) || t.to <= t.from) return { ok: false, error: 'Jendela waktu teks tidak valid.' };
  }
  for (const c of captions as Record<string, unknown>[]) {
    if (!idOk(c.id)) return { ok: false, error: 'ID takarir tidak valid.' };
    if (typeof c.text !== 'string' || !c.text.trim() || c.text.length > VEDIT_TEXT_MAX)
      return { ok: false, error: `Takarir harus 1-${VEDIT_TEXT_MAX} karakter.` };
    if (!isFin(c.from) || !isFin(c.to) || c.to <= c.from) return { ok: false, error: 'Jendela waktu takarir tidak valid.' };
  }
  for (const b of blurs as Record<string, unknown>[]) {
    if (!idOk(b.id)) return { ok: false, error: 'ID blur tidak valid.' };
    if (!isFin(b.x) || !isFin(b.y) || !isFin(b.w) || !isFin(b.h))
      return { ok: false, error: 'Kotak blur tidak valid.' };
    if (b.x < 0 || b.y < 0 || b.w <= 0 || b.h <= 0 || b.x + b.w > 1.001 || b.y + b.h > 1.001)
      return { ok: false, error: 'Kotak blur di luar frame.' };
    if (!isFin(b.strength) || b.strength < VEDIT_BLUR_MIN || b.strength > VEDIT_BLUR_MAX)
      return { ok: false, error: `Kekuatan blur harus ${VEDIT_BLUR_MIN}-${VEDIT_BLUR_MAX}.` };
  }
  const music = tl.music as Record<string, unknown> | null | undefined;
  if (music != null) {
    if (typeof music !== 'object') return { ok: false, error: 'Data musik tidak valid.' };
    if (!idOk(music.photoId)) return { ok: false, error: 'ID media musik tidak valid.' };
    if (typeof music.name !== 'string' || !music.name.trim() || music.name.length > 120)
      return { ok: false, error: 'Nama musik tidak valid.' };
    if (!isFin(music.volume) || music.volume < 0 || music.volume > 1)
      return { ok: false, error: 'Volume musik harus 0..1.' };
  }
  if (typeof tl.watermark !== 'boolean') return { ok: false, error: 'Tanda air harus nyala/mati.' };
  if (typeof tl.watermarkText !== 'string' || tl.watermarkText.length > 60)
    return { ok: false, error: 'Teks tanda air maks 60 karakter.' };
  return { ok: true, duration: to - from };
}

/** Overlay yang AKTIF pada detik t (absolut sumber). Jendela [from, to). */
export function overlaysAt(tl: VeditTimeline, t: number): { texts: VeditText[]; captions: VeditCaption[] } {
  const win = (a: { from: number; to: number }): boolean => t >= a.from && t < a.to;
  return { texts: tl.texts.filter(win), captions: tl.captions.filter(win) };
}

/** Takarir aktif pada detik t (yang terakhir ditambahkan menang — penentu). */
export function captionAt(tl: VeditTimeline, t: number): VeditCaption | null {
  const c = overlaysAt(tl, t).captions;
  return c.length ? c[c.length - 1] : null;
}

/** Isi persis yang dikirim ke POST /api/vedit/jobs (antrean render server). */
export function veditJobPayload(tl: VeditTimeline): { photoId: string; timeline: VeditTimeline } {
  return { photoId: tl.srcPhotoId, timeline: JSON.parse(JSON.stringify(tl)) as VeditTimeline };
}

/** Node online? (heartbeat < TTL lalu). */
export function veditNodeOnline(lastSeen: number, atMs: number): boolean {
  return atMs - lastSeen < VEDIT_NODE_TTL_MS;
}

/** Klaim node basi? (claimed terlalu lama tanpa hasil). */
export function veditClaimStale(claimedAt: number, atMs: number): boolean {
  return atMs - claimedAt > VEDIT_CLAIM_STALE_MS;
}

/** Bungkus JSON timeline untuk kolom DB (ukuran dibatasi). */
export function timelineJson(tl: VeditTimeline): string {
  const s = JSON.stringify(tl);
  if (s.length > 64_000) throw new Error('Timeline terlalu besar untuk disimpan.');
  return s;
}

// ==== R110 — GEOMETRI LINIMASA STUDIO (murni, tanpa DOM) =====================
// "Kenapa tampilannya nggak kayak CapCut?" — karena fase 1 dulu memakai panel
// formulir; R110 menggantinya LINIMASA VISUAL yang bisa diseret. Mesin render
// & kontrak JSON TIDAK berubah — hanya cara staf memegangnya.
// Helper di bawah murni agar bisa diuji vitest TANPA kanvas (pola R109).

/** Skala minimum linimasa (piksel per detik) — video panjang MENGGULIR
 *  mendatar, bukan menyusut sampai tepi klip tak bisa digenggam jari. */
export const VEDIT_TL_MIN_PXPS = 24;
/** Jarak klik-lengket (piksel): tepi klip menempel ke kandidat sedekat ini. */
export const VEDIT_TL_SNAP_PX = 8;
/** Panjang klip teks/takarir minimal (detik) — lebih pendek tak terjangkau. */
export const VEDIT_TL_MIN_CLIP = 0.3;

/** Loncatan centang penggaris (detik): terkecil yang antar-labelnya masih
 *  lega (>= 56 px) — dari 0,5 dtk (video pendek) sampai 60 dtk (rekap panjang). */
export function veTickStep(pxPerSec: number): number {
  const px = Math.max(0.001, pxPerSec);
  for (const s of [0.5, 1, 2, 5, 10, 15, 30, 60]) if (s * px >= 56) return s;
  return 60;
}

// ==== R111 — CENGKERAMAN CAPCUT PASS 2: CUBIT-ZOOM (murni, tanpa DOM) ========
// Masukan staf: "masih kurang feel CapCut-nya." Yang paling terasa kurang di
// R110: klip video TANPA filmstrip bingkai, tombol putar terpisah dari linimasa,
// tak ada tombol tambah (+), dan tak bisa mencubit untuk zoom. Helper di bawah
// MURNI (tanpa DOM) supaya bisa diuji vitest — UI-nya di VeditStudio.

/** Skala MAKSIMUM linimasa (piksel per detik) — cubit memperbesar sampai sini
 *  (klip 0,3 dtk tetap terlihat >= 72 px: 0.3 × 240). */
export const VEDIT_TL_MAX_PXPS = 240;

/** Klem skala linimasa ke [MIN, MAKS]. Masukan liar (NaN / negatif / 0) →
 *  minimum — cubitan salah tinggal skala terkecil, TAK PERNAH melempar. */
export function veClampPxps(px: number): number {
  if (!Number.isFinite(px) || px <= 0) return VEDIT_TL_MIN_PXPS;
  return Math.min(VEDIT_TL_MAX_PXPS, Math.max(VEDIT_TL_MIN_PXPS, px));
}

/** Tempel ke kandidat terdekat bila dalam toleransi — kalau tidak, biarkan. */
export function veSnap(t: number, candidates: readonly number[], tolSec: number): number {
  let best = t, bd = tolSec;
  for (const c of candidates) {
    const d = Math.abs(t - c);
    if (d <= bd) { best = c; bd = d; } // <= bukan < → kandidat 0 ikut menempel
  }
  return best;
}

/** Geser jendela klip sebesar dt — PANJANG dijaga, diklem ke [0, maxSec]. */
export function veMoveClip(from: number, to: number, dt: number, maxSec: number): { from: number; to: number } {
  const len = Math.max(VEDIT_TL_MIN_CLIP, to - from);
  const m = Math.max(VEDIT_TL_MIN_CLIP, maxSec);
  if (len >= m) return { from: 0, to: m };
  const f = Math.max(0, Math.min(m - len, from + dt));
  return { from: f, to: f + len };
}

/** Ubah SATU tepi klip — tepi satunya diam, panjang minimal dijaga. */
export function veResizeClip(from: number, to: number, edge: 'l' | 'r', dt: number, maxSec: number): { from: number; to: number } {
  const m = Math.max(VEDIT_TL_MIN_CLIP, maxSec);
  if (edge === 'l') {
    const f = Math.max(0, Math.min(to - VEDIT_TL_MIN_CLIP, from + dt));
    return { from: f, to };
  }
  const t2 = Math.min(m, Math.max(from + VEDIT_TL_MIN_CLIP, to + dt));
  return { from, to: t2 };
}
