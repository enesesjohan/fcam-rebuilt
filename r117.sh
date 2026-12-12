#!/usr/bin/env bash
# =============================================================================
# R117 — PORT OPENREEL KE EDITOR HP + UNDUH TANPA ZIP + POSISI CEKLIS SELEKSI
#
# Permintaan pengguna 2026-12-09 (kata kunci dipertahankan):
#   (1) "disempurnakan lagi fitur video editornya... ambil logika fungsi atau
#       fitur (OpenReel) kita terapkan di aplikasi ocami video editor internal
#       kita untuk mobile" — Studio HP kini memuat PORTEAN dari
#       github.com/Augani/openreel-video (semua OPSIONAL di timeline JSON v1 —
#       data lama tetap sah, tanpa migrasi):
#       * KECEPATAN klip 0.25x..2x (speed control) dengan nada suara terjaga
#         (preservesPitch) — pratinjau & render sama cepatnya;
#       * VOLUME suara asli video 0..100% (volume per clip) — tetap bisa duck;
#       * PENYESUAI WARNA cerah/kontras/warna (color grading lite, -50..+50)
#         — dilukis di kanvas, pratinjau = hasil; peramban tak dukung → alat
#         disembunyikan dengan jujur;
#       * LATAR TEKS (rich text styling) — kotak warna di belakang judul;
#       * FADE musik di awal & akhir (fade in/out) — ramp menyesuaikan durasi
#         hasil aktual (trim ÷ kecepatan);
#       * PRESET EKSPOR hemat 480p / sedang 720p / tajam 1080p + bitrate
#         (quality presets) — atau ikut pengaturan workspace (bawaan).
#   (2) "bisa nggak enable bulk download atau auto download tanpa dibuat zip,
#       saat download banyak... kalau memang terbentok aturan browser, harus
#       berdasarkan izin pengguna maka tampilkan edukasi mengenai hal tersebut
#       ke user, lalu keluarkan dialog perizinannya" — tombol Unduh (mode
#       Pilih) kini membuka LEMBAR PILIH CARA:
#       * "Berkas terpisah (tanpa ZIP)" — untuk dibawa ke editor pihak ketiga
#         (CapCut/VN/InShot memindai galeri unduhan, bukan isi ZIP). Chrome/
#         Edge/Android: satu dialog izin memilih FOLDER → semua berkas langsung
#         tertulis (File System Access). Peramban lain: unduhan beruntun —
#         peramban mengeluarkan dialog izin "unduh beberapa berkas" SEKALI.
#         EDUKASI ditampilkan SEBELUM unduhan dipicu (persis permintaan).
#       * "Satu berkas ZIP" — jalur lama (folder per kelas + CSV) tetap ada.
#   (3) "Posisi checklist (saat select item) digeser ke pojok kanan atas...
#       sekarang nutupin icon object dengan type video" — ceklis pindah ke
#       kanan-atas; ikon ▶ video/audio kiri-atas tetap terlihat; lencana Aa
#       mengalah saat mode pilih (tak bertumpuk di kanan-atas).
#
# Versi: paket 2.98.0 -> 2.99.0 · APP 3.07 -> 3.08 · SW tetap v37 (tak berubah).
# Uji: BARU tests/r117-portopenreel.test.ts (17); r110 + r111 + r116-editorbridge
#      naik asersi versi; 5 uji lama naik asersi versi.
#
# SYARAT: R116 sudah jalan (bash r116b.sh). Pagar langkah 0 memeriksa.
#         Idempoten: boleh dijalankan ulang kapan saja.
# GATE: asersi isi + suite uji penuh merah -> push/deploy DIBATALKAN.
# =============================================================================
set -u
cd /opt/fcam-rebuilt 2>/dev/null || cd "$(dirname "$0")" 2>/dev/null || exit 1

DIE(){ echo "   [STOP] $1 — deploy DIBATALKAN"; exit 1; }

echo "== 0. pagar: R116 harus sudah jalan =="
[ -f public/editor/index.html ] || DIE "Dist editor belum terpasang — jalankan dulu r112-r114, lalu r116b.sh."
[ -s public/editor/fonts/jetbrains-mono-latin.woff2 ] || DIE "Font editor R115 tiada."
[ -f src/lib/devscope.ts ] || DIE "R116 belum jalan — jalankan dulu: bash r116b.sh, tunggu selesai, lalu ulangi."
[ -f src/lib/vedit-overlay.ts ] || DIE "R116 (pulihan editor HP) belum jalan — jalankan dulu r116b.sh."
grep -q 'ocami-bridge.js' public/editor/index.html || DIE "Jembatan editor R116 tiada — jalankan dulu r116b.sh."
grep -q '"version": "2.98.0"\|"version": "2.99.0"' package.json || DIE "Versi paket tak dikenal (harusnya 2.98.0 pra-R117)."
grep -q "APP_VERSION = '3.07'\|APP_VERSION = '3.08'" src/lib/settings.ts || DIE "APP_VERSION tak dikenal (harusnya 3.07 pra-R117)."
grep -q "const VERSION = 'v37'" public/sw.js || DIE "SW bukan v37."
echo "   [OK] pra-syarat R116 terpasang"

echo "== 1. tulis ulang 11 berkas yang berubah (isi penuh — idempoten) =="

mkdir -p "$(dirname "shared/vedit.ts")"
cat > shared/vedit.ts <<'R117EOF'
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
  /** R117 (port OpenReel — rich text styling): warna LATAR teks #rrggbb.
   *  Opsional — absen = tanpa kotak latar (perilaku lama). Data lama tetap sah. */
  bg?: string;
}

export interface VeditCaption { id: string; text: string; from: number; to: number }

/** Kotak blur privasi — koordinat 0..1 relatif frame (x,y,kiri-atas; w,h). */
export interface VeditBlur { id: string; x: number; y: number; w: number; h: number; strength: number }

export interface VeditMusic { name: string; photoId: string; volume: number; duck: boolean; /** R117 (port OpenReel — fade in/out): pudarkan musik di awal & akhir hasil. Opsional, bawaan false. */ fade?: boolean }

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
  // ==== R117 — PORT FITUR OPENREEL (semua OPSIONAL; data lama tetap sah) ====
  /** Kecepatan klip 0.25..2 — durasi hasil = jendela trim ÷ speed. Bawaan 1. */
  speed?: number;
  /** Volume suara ASLI video 0..1 (0 = bisu). Bawaan 1. */
  vol?: number;
  /** Penyesuai warna (port "color grading" OpenReel) — tiap sumbu -0.5..0.5, bawaan 0 (netral). */
  adjust?: { bright: number; contrast: number; sat: number };
}

/** Pilihan kecepatan yang ditawarkan di UI (port "Speed control" OpenReel —
 *  0.25x..2x; OpenReel sampai 4x tapi MediaRecorder realtime HP jujurnya
 *  paling aman sampai 2x untuk memelihara kelancaran pratinjau & hasil). */
export const VEDIT_SPEEDS: readonly number[] = [0.25, 0.5, 0.75, 1, 1.25, 1.5, 1.75, 2];

/** Durasi HASIL (detik) — jendela trim dibagi kecepatan. Medan opsional
 *  (absen = 1) supaya timeline lama tetap dimengerti tanpa migrasi. */
export function veditOutSec(tl: VeditTimeline): number {
  const sp = typeof tl.speed === 'number' && Number.isFinite(tl.speed) && tl.speed > 0 ? tl.speed : 1;
  return Math.max(0, (tl.trim.to - tl.trim.from) / sp);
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
    if (t.bg !== undefined && (typeof t.bg !== 'string' || !isHex(t.bg))) return { ok: false, error: 'Warna latar teks harus #rrggbb.' };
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
    if (music.fade !== undefined && typeof music.fade !== 'boolean')
      return { ok: false, error: 'Fade musik harus nyala/mati.' };
  }
  // ---- R117: medan opsional port OpenReel — sah bila absen, diperiksa bila ada ----
  if (tl.speed !== undefined && (!isFin(tl.speed) || tl.speed < 0.25 || tl.speed > 2))
    return { ok: false, error: 'Kecepatan harus 0.25..2.' };
  if (tl.vol !== undefined && (!isFin(tl.vol) || tl.vol < 0 || tl.vol > 1))
    return { ok: false, error: 'Volume suara asli harus 0..1.' };
  if (tl.adjust !== undefined) {
    const a = tl.adjust as Record<string, unknown>;
    if (typeof a !== 'object' || a === null || !isFin(a.bright) || !isFin(a.contrast) || !isFin(a.sat))
      return { ok: false, error: 'Penyesuai warna tidak valid.' };
    for (const v of [a.bright, a.contrast, a.sat])
      if ((v as number) < -0.5 || (v as number) > 0.5)
        return { ok: false, error: 'Penyesuai warna harus -0.5..0.5 tiap sumbu.' };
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
R117EOF
echo "   [OK] shared/vedit.ts"

mkdir -p "$(dirname "src/lib/vedit-overlay.ts")"
cat > src/lib/vedit-overlay.ts <<'R117EOF'
// R116 — PULIHAN EDITOR MOBILE ALA CAPCUT (keputusan pengguna 2026-12-09):
// R112 memensiunkan Studio video karena OpenReel (/editor/) menggantikannya,
// tapi OpenReel dioptimalkan layar lebar — di HP tampilannya rusak (R115
// menggerbangnya PC-saja). Maka HP memakai Studio BUILT-IN ini kembali.
// Berkas ini dipulihkan APA ADANYA dari kondisi final R109 (R111 tidak
// menyentuhnya) — mesin & kontrak timeline JSON v1 tak berubah.
// R109 — LUKIS OVERLAY TIMELINE STUDIO VIDEO ke kanvas 2D.
// Dipakai DUA kali dengan hasil yang identik:
//   1) PRATINJAU di layar (VeditStudio: canvas di atas <video>),
//   2) RENDER AKHIR di perangkat (vedit-client.ts: kanvas yang direkam).
// Bagian MURNI (matematika posisi/ukuran — tanpa kanvas) dipisah di atas
// supaya bisa diuji unit tanpa peramban; bagian kanvas di bawah.
import {
  captionAt, overlaysAt, type VeditBlur, type VeditCaption, type VeditText,
  type VeditTimeline, VEDIT_BLUR_MAX,
} from '../../shared/vedit';

export interface VeditDims { w: number; h: number }
export interface PxRect { x: number; y: number; w: number; h: number }

export const VEDIT_FONT_STACK = '"Noto Sans", "Segoe UI", system-ui, sans-serif';
/** Warna garis luar teks — kontras di hampir semua latar. */
export const TEXT_OUTLINE = 'rgba(0,0,0,0.85)';

// ==== R117 — PORT OPENREEL: penyesuai warna ("color grading" lite) ============
// OpenReel (packages/core: brightness/contrast/saturation per klip) dipindah
// ke model kita: satu penyesuai untuk SATU video sumber, diterapkan persis di
// kanvas — pratinjau & hasil identik (WYSIWYG tetap).

/** Deteksi dukungan ctx.filter (jujur — dipakai UI untuk menyembunyikan alat
 *  bila peramban tak sanggup; Safari lama diam-diam mengabaikannya). */
let filterOk: boolean | null = null;
export function veditFilterSupported(): boolean {
  if (filterOk !== null) return filterOk;
  try {
    const c = document.createElement('canvas'); c.width = 2; c.height = 2;
    const cx = c.getContext('2d');
    if (!cx) { filterOk = false; return false; }
    cx.filter = 'blur(1px)';
    filterOk = cx.filter === 'blur(1px)';
  } catch { filterOk = false; }
  return filterOk;
}

/** CSS filter canvas dari penyesuai (murni): tiap sumbu -0.5..0.5 →
 *  brightness/contrast/saturate 0.5..1.5. Netral semua → '' (tanpa biaya).
 *  Masukan liar ditelan (diklem) — tak pernah melempar. */
export function veAdjustCss(a?: { bright: number; contrast: number; sat: number } | null): string {
  if (!a) return '';
  const k = (v: unknown): number => {
    const n = typeof v === 'number' && Number.isFinite(v) ? v : 0;
    return 1 + Math.max(-0.5, Math.min(0.5, n));
  };
  const b = k(a.bright), c = k(a.contrast), s = k(a.sat);
  if (b === 1 && c === 1 && s === 1) return '';
  return `brightness(${b.toFixed(3)}) contrast(${c.toFixed(3)}) saturate(${s.toFixed(3)})`;
}

/** Bantalan kotak latar teks (murni) — relatif ukuran font. */
export function textBgPad(fs: number): { px: number; py: number } {
  return { px: Math.max(4, Math.round(fs * 0.32)), py: Math.max(2, Math.round(fs * 0.16)) };
}

// ---------- MURNI (teruji unit) ----------

/** Kotak blur ternormalisasi → piksel frame (diklem agar tak keluar frame).
 *  Guard minimal 1 px dipakai di domain PIKSEL — bukan fraksi. */
export function blurPxRect(b: VeditBlur, dims: VeditDims): PxRect {
  const cx = Math.max(0, Math.min(1, b.x));
  const cy = Math.max(0, Math.min(1, b.y));
  const x = cx * dims.w;
  const y = cy * dims.h;
  const w = Math.max(1, Math.min(1 - cx, b.w) * dims.w);
  const h = Math.max(1, Math.min(1 - cy, b.h) * dims.h);
  return { x: Math.round(x), y: Math.round(y), w: Math.round(w), h: Math.round(h) };
}

/** Ukuran font teks (px) dari ukuran relatif tinggi frame. */
export function fontSizeFor(size: number, dims: VeditDims): number {
  return Math.max(10, Math.round(size * dims.h));
}

/** Jangkar 9 posisi → titik pijak + geser (fraksi). murni. */
export function textAnchor(pos: VeditText['pos']): { ax: number; ay: number; dx: number; dy: number } {
  const A: Record<string, { ax: number; ay: number; dx: number; dy: number }> = {
    tl: { ax: 0, ay: 0, dx: 0.03, dy: 0.05 },
    tc: { ax: 0.5, ay: 0, dx: 0, dy: 0.05 },
    tr: { ax: 1, ay: 0, dx: -0.03, dy: 0.05 },
    ml: { ax: 0, ay: 0.5, dx: 0.03, dy: 0 },
    mc: { ax: 0.5, ay: 0.5, dx: 0, dy: 0 },
    mr: { ax: 1, ay: 0.5, dx: -0.03, dy: 0 },
    bl: { ax: 0, ay: 1, dx: 0.03, dy: -0.07 },
    bc: { ax: 0.5, ay: 1, dx: 0, dy: -0.07 },
    br: { ax: 1, ay: 1, dx: -0.03, dy: -0.07 },
  };
  return A[pos] ?? A.mc;
}

/** Layout tanda air (kanan-bawah, kecil, tak menutupi takarir). Murni. */
export function watermarkLayout(dims: VeditDims, text: string): { x: number; y: number; size: number; text: string } {
  const size = Math.max(11, Math.round(dims.h * 0.028));
  return { x: Math.round(dims.w - dims.w * 0.02), y: Math.round(dims.h - dims.h * 0.025), size, text: text || 'OCAMI' };
}

/** Layout takarir (tengah-bawah, satu baris panjang dibungkus 2 baris). Murni. */
export function captionLayout(dims: VeditDims, text: string): { lines: string[]; y: number; size: number } {
  const size = Math.max(12, Math.round(dims.h * 0.05));
  const maxChars = Math.max(12, Math.round((dims.w / size) * 1.15));
  const words = text.split(/\s+/);
  const lines: string[] = [];
  let cur = '';
  for (const w of words) {
    if ((cur + ' ' + w).trim().length > maxChars && cur) { lines.push(cur); cur = w; }
    else cur = (cur ? cur + ' ' : '') + w;
    if (lines.length === 2) break;
  }
  if (cur && lines.length < 2) lines.push(cur);
  return { lines: lines.slice(0, 2), y: Math.round(dims.h - dims.h * 0.06), size };
}

/** Faktor mozaik blur dari strength (px sisi-pendek 720) untuk dims frame. */
export function pixelFactorFor(strength: number, dims: VeditDims): number {
  const s = Math.max(1, Math.min(VEDIT_BLUR_MAX, strength));
  return Math.max(2, Math.round((s / 720) * dims.h));
}

// ---------- KANVAS (pratinjau & render — sama persis) ----------

/** Mozaik (pixelate) satu kotak — deterministik, jalan di SEMUA peramban
 *  (ctx.filter blur belum seragam di iOS Safari lama; mozaik privasi cukup
 *  dan jauh lebih murah). Downscale → upscale tanpa penghalusan. */
export function pixelateRect(ctx: CanvasRenderingContext2D, r: PxRect, factor: number, tmp: HTMLCanvasElement): void {
  const iw = Math.max(1, Math.round(r.w / factor));
  const ih = Math.max(1, Math.round(r.h / factor));
  tmp.width = iw; tmp.height = ih;
  const tctx = tmp.getContext('2d');
  if (!tctx) return;
  tctx.imageSmoothingEnabled = false;
  tctx.drawImage(ctx.canvas, r.x, r.y, r.w, r.h, 0, 0, iw, ih);
  ctx.save();
  ctx.imageSmoothingEnabled = false;
  ctx.drawImage(tmp, 0, 0, iw, ih, r.x, r.y, r.w, r.h);
  ctx.restore();
}

/** Satu bingkai komposit lengkap: video + blur + teks + takarir + tanda air.
 *  t = detik ABSOLUT video sumber. Dipakai pratinjau & render final. */
export function drawVeditFrame(
  ctx: CanvasRenderingContext2D,
  video: CanvasImageSource,
  srcW: number, srcH: number,
  tl: VeditTimeline, t: number,
  dims: VeditDims,
  tmp?: HTMLCanvasElement,
): void {
  // 1) dasar: video (aspek dijaga, letterbox hitam — frame penuh terpakai).
  // R117 (port OpenReel): penyesuai warna diterapkan HANYA pada bingkai video
  // (blur/teks/takarir/tanda air tetap kontras) dan hanya bila peramban
  // sanggup — pratinjau & hasil identik karena keduanya lewat fungsi ini.
  ctx.setTransform(1, 0, 0, 1, 0, 0);
  ctx.fillStyle = '#000';
  ctx.fillRect(0, 0, dims.w, dims.h);
  if (srcW > 0 && srcH > 0) {
    const k = Math.min(dims.w / srcW, dims.h / srcH);
    const dw = srcW * k, dh = srcH * k;
    const adjCss = veditFilterSupported() ? veAdjustCss(tl.adjust) : '';
    if (adjCss) ctx.filter = adjCss;
    ctx.drawImage(video, (dims.w - dw) / 2, (dims.h - dh) / 2, dw, dh);
    if (adjCss) ctx.filter = 'none';
  }
  // 2) blur privasi (aktif sepanjang hasil — privasi tidak berjendela waktu)
  if (tmp) for (const b of tl.blurs) pixelateRect(ctx, blurPxRect(b, dims), pixelFactorFor(b.strength, dims), tmp);
  // 3) teks berjendela waktu (R117: kotak latar opsional ala CapCut/OpenReel —
  //     teks judul dengan latar terang lebih terbaca di video ramai)
  const ov = overlaysAt(tl, t);
  for (const tx of ov.texts) {
    const fs = fontSizeFor(tx.size, dims);
    const a = textAnchor(tx.pos);
    ctx.font = `700 ${fs}px ${VEDIT_FONT_STACK}`;
    ctx.textAlign = a.ax === 0 ? 'left' : a.ax === 1 ? 'right' : 'center';
    ctx.textBaseline = 'top';
    const x = dims.w * a.ax + dims.w * a.dx;
    const y = dims.h * a.ay + dims.h * a.dy;
    if (tx.bg) {
      const tw = ctx.measureText(tx.text).width;
      const pad = textBgPad(fs);
      // tepi kotak mengikuti jangkar teks: kiri/kanan = dari tepi, tengah = dihitung
      const left = a.ax === 0 ? x - pad.px : a.ax === 1 ? x + pad.px - tw - pad.px * 2 : x - tw / 2 - pad.px;
      const rr = Math.round(fs * 0.22);
      const w = tw + pad.px * 2, h = fs + pad.py * 2;
      ctx.save();
      ctx.globalAlpha = 0.92;
      ctx.fillStyle = tx.bg;
      ctx.beginPath();
      ctx.roundRect ? ctx.roundRect(left, y - pad.py, w, h, rr) : ctx.rect(left, y - pad.py, w, h);
      ctx.fill();
      ctx.restore();
    }
    ctx.lineWidth = Math.max(2, fs * 0.12);
    ctx.strokeStyle = TEXT_OUTLINE;
    ctx.strokeText(tx.text, x, y);
    ctx.fillStyle = tx.color;
    ctx.fillText(tx.text, x, y);
  }
  // 4) takarir aktif (satu yang menang — bawah tengah)
  const cap = captionAt(tl, t);
  if (cap) {
    const lay = captionLayout(dims, cap.text);
    ctx.font = `600 ${lay.size}px ${VEDIT_FONT_STACK}`;
    ctx.textAlign = 'center';
    ctx.textBaseline = 'alphabetic';
    lay.lines.forEach((ln, i) => {
      const y = lay.y - (lay.lines.length - 1 - i) * lay.size * 1.18;
      ctx.lineWidth = Math.max(2, lay.size * 0.14);
      ctx.strokeStyle = TEXT_OUTLINE;
      ctx.strokeText(ln, dims.w / 2, y);
      ctx.fillStyle = '#fff';
      ctx.fillText(ln, dims.w / 2, y);
    });
  }
  // 5) tanda air yayasan
  if (tl.watermark) {
    const wm = watermarkLayout(dims, tl.watermarkText);
    ctx.font = `500 ${wm.size}px ${VEDIT_FONT_STACK}`;
    ctx.textAlign = 'right';
    ctx.textBaseline = 'alphabetic';
    ctx.fillStyle = 'rgba(255,255,255,0.75)';
    ctx.shadowColor = 'rgba(0,0,0,0.6)';
    ctx.shadowBlur = Math.max(2, wm.size * 0.3);
    ctx.fillText(wm.text, wm.x, wm.y);
    ctx.shadowBlur = 0;
  }
}

/** Takarir aktif pada detik t — dipakai UI untuk pratinjau cepat (murni). */
export function captionTextAt(tl: VeditTimeline, t: number): string | null {
  const c: VeditCaption | null = captionAt(tl, t);
  return c ? c.text : null;
}

/** Daftar teks aktif pada detik t (murni — untuk uji jendela). */
export function activeTexts(tl: VeditTimeline, t: number): VeditText[] {
  return overlaysAt(tl, t).texts;
}
R117EOF
echo "   [OK] src/lib/vedit-overlay.ts"

mkdir -p "$(dirname "src/lib/vedit-client.ts")"
cat > src/lib/vedit-client.ts <<'R117EOF'
// R116 — PULIHAN EDITOR MOBILE ALA CAPCUT (keputusan pengguna 2026-12-09):
// R112 memensiunkan Studio video karena OpenReel (/editor/) menggantikannya,
// tapi OpenReel dioptimalkan layar lebar — di HP tampilannya rusak (R115
// menggerbangnya PC-saja). Maka HP memakai Studio BUILT-IN ini kembali.
// Berkas ini dipulihkan APA ADANYA dari kondisi final R109 (R111 tidak
// menyentuhnya) — mesin & kontrak timeline JSON v1 tak berubah.
// R117 — PORT FITUR OPENREEL (github.com/Augani/openreel-video) ke mesin
// render HP: kecepatan klip 0.25..2x (preservesPitch — "speed control"),
// volume suara asli ("volume per clip"), fade musik ("fade in/out"), dan
// preset ekspor 480p/720p/1080p + bitrate ("quality presets"). Kontrak
// timeline JSON v1 TETAP — semua medan baru opsional, data lama tetap sah.
// R109 — MESIN RENDER STUDIO VIDEO DI PERANGKAT (fase 1 — "render di HP ini").
// Pola mesin realtime R89 (encodeVideoEditRealtime) yang DIPERLUAS:
//   - mulai dari trim.from, berhenti di trim.to (bukan 0..durasi),
//   - tiap bingkai dilukis lewat drawVeditFrame (blur + teks + takarir +
//     tanda air — komposisi IDENTIK dengan pratinjau Studio),
//   - musik latar: AudioBufferSourceNode digabung dengan suara video di
//     MediaStreamDestination (duck = suara video diturunkan 35% bila musik
//     nyala dan duck dicentang),
//   - hasil = MediaRecorder (MP4 bila perangkat sanggup, selain itu WebM —
//     jujur dilabeli; konversi WebM→MP4 tetap tersedia lewat alat lama R58).
// JUJUR soal biaya: proses berjalan ± selama durasi potongan (30 dtk ≈ 30
// dtk), layar harus tetap menyala; AbortSignal membatalkan & membuang hasil.
import { VIDEO_AUDIO_BPS, videoSpec } from './compression';
import {
  containerMime, evenDim, loadVideoMeta, pickRecorderMime, planVideoEdit, saveEditedVideo,
} from './videoeditor';
import { drawVeditFrame } from './vedit-overlay';
import { validateVeditTimeline, VEDIT_MIN_TRIM_SEC, type VeditTimeline } from '../../shared/vedit';
import type { PhotoRec } from './types';

/** Tunggu satu event media dengan tenggat (lokal — sama pola R89). */
function waitEventLocal(el: HTMLMediaElement, ev: string, timeoutMs: number): Promise<void> {
  return new Promise<void>((res, rej) => {
    const to = setTimeout(() => { cleanup(); rej(new Error('Tunggu ' + ev + ' kehabisan waktu')); }, timeoutMs);
    const ok = () => { cleanup(); res(); };
    const bad = () => { cleanup(); rej(new Error('Media error')); };
    function cleanup() { clearTimeout(to); el.removeEventListener(ev, ok); el.removeEventListener('error', bad); }
    el.addEventListener(ev, ok, { once: true });
    el.addEventListener('error', bad, { once: true });
  });
}

export interface VeditClientResult {
  blob: Blob;
  mime: 'video/mp4' | 'video/webm';
  w: number; h: number;
  audioKept: boolean; // suara (video+musik) ikut direkam?
  engine: 'realtime';
}

/** Ukuran kanvas keluaran: aspek sumber, diklem tinggi kompresi workspace, genap. */
export function veditOutDims(w: number, h: number, maxDim: number | null): { w: number; h: number } {
  const k = maxDim && Math.max(w, h) > maxDim ? maxDim / Math.max(w, h) : 1;
  return { w: evenDim(Math.round(w * k)) || 2, h: evenDim(Math.round(h * k)) || 2 };
}

const sleep = (ms: number) => new Promise<void>((r) => setTimeout(r, ms));

/** Render timeline DI PERANGKAT ini (mesin realtime universal). */
export async function renderVeditClient(
  file: Blob,
  tl: VeditTimeline,
  opts: { musicBlob?: Blob | null; onProgress?: (pct: number, stage: string) => void; signal?: AbortSignal; outMaxDim?: number | null; outBps?: number | null } = {},
): Promise<VeditClientResult> {
  const { musicBlob, onProgress, signal } = opts;
  const speed = typeof tl.speed === 'number' && Number.isFinite(tl.speed) && tl.speed >= 0.25 && tl.speed <= 2 ? tl.speed : 1; // R117: port "speed control" OpenReel
  onProgress?.(0, 'memeriksa timeline');
  const meta = await loadVideoMeta(file);
  const check = validateVeditTimeline(tl, meta.duration);
  if (!check.ok) throw new Error(check.error);
  const plan = planVideoEdit(meta.duration, videoSpec());
  if (!plan.ok) throw new Error(plan.error);

  const mime = pickRecorderMime((m) => MediaRecorder.isTypeSupported(m));
  if (!mime) throw new Error('Peramban ini tidak bisa merekam video (MediaRecorder) — Studio tidak tersedia.');

  const url = URL.createObjectURL(file);
  let video: HTMLVideoElement | null = null;
  let ac: AudioContext | null = null;
  const tracks: MediaStreamTrack[] = [];
  try {
    onProgress?.(2, 'membuka video');
    video = document.createElement('video');
    video.playsInline = true; video.preload = 'auto'; video.src = url;
    await new Promise<void>((res, rej) => {
      const to = setTimeout(() => rej(new Error('Video terlalu lama dibaca')), 30_000);
      video!.onloadeddata = () => { clearTimeout(to); res(); };
      video!.onerror = () => { clearTimeout(to); rej(new Error('Video tidak dapat dibaca peramban ini')); };
    });
    // mulai dari AWAL potongan (bukan 0 — beda kunci dari R89); R117: kecepatan
    // diterapkan SEBELUM putar — perekam realtime merekam hasil yang dipercepat,
    // dan preservesPitch menjaga nada suara (persis semangat "pitch preservation"
    // speed control OpenReel; bila peramban tak kenal, biarkan bawaannya).
    video.currentTime = tl.trim.from;
    await waitEventLocal(video, 'seeked', 2500);
    try { video.preservesPitch = true; } catch { /* Safari lama */ }
    video.playbackRate = speed;

    const dims = veditOutDims(meta.w, meta.h, opts.outMaxDim !== undefined ? opts.outMaxDim : videoSpec().maxDim); // R117: preset ekspor (hemat/sedang/tajam) menimpa spek workspace
    const canvas = document.createElement('canvas');
    canvas.width = dims.w; canvas.height = dims.h;
    const ctx = canvas.getContext('2d', { alpha: false })!;
    const tmp = document.createElement('canvas'); // mozaik blur
    const stream = canvas.captureStream(30);
    tracks.push(...stream.getTracks());

    // ---- audio: suara video + (opsional) musik → satu trek ---
    let audioKept = false;
    try {
      ac = new AudioContext();
      const dest = ac.createMediaStreamDestination();
      const srcNode = ac.createMediaElementSource(video);
      const vidGain = ac.createGain();
      vidGain.gain.value = (typeof tl.vol === 'number' && Number.isFinite(tl.vol) ? Math.max(0, Math.min(1, tl.vol)) : 1) * (tl.music && tl.music.duck ? 0.35 : 1); // R117: volume suara asli × duck
      srcNode.connect(vidGain).connect(dest);
      let musicOk = false;
      if (musicBlob && tl.music) {
        try {
          const buf = await ac.decodeAudioData(await musicBlob.arrayBuffer());
          const ms = ac.createBufferSource();
          ms.buffer = buf;
          const mg = ac.createGain();
          const mvol = Math.max(0, Math.min(1, tl.music.volume));
          // R117: fade in/out musik (port "fade in/out" OpenReel) — dibentuk
          // sesuai durasi hasil AKTUAL (trim ÷ kecepatan); hasil pendek pakai
          // ramp makin pendek supaya tidak habis sebelum bunyi.
          const outSpan = Math.max(VEDIT_MIN_TRIM_SEC, (tl.trim.to - tl.trim.from) / speed);
          const ramp = Math.max(0.15, Math.min(1.2, outSpan / 3));
          const actx = ac; // alias ter-narrow (bukan null di titik ini) — aman dipakai closure
          const startMs = () => {
            try {
              const t0 = actx.currentTime + 0.03;
              if (tl.music?.fade) {
                mg.gain.setValueAtTime(0.0001, t0);
                mg.gain.linearRampToValueAtTime(mvol, t0 + ramp);
                mg.gain.setValueAtTime(mvol, Math.max(t0 + ramp, t0 + outSpan - ramp));
                mg.gain.linearRampToValueAtTime(0.0001, t0 + outSpan);
              } else {
                mg.gain.value = mvol;
              }
              ms.start(t0);
            } catch { /* sudah */ }
          };
          ms.connect(mg).connect(dest);
          (video as HTMLVideoElement & { __veditStartMusic?: () => void }).__veditStartMusic = startMs;
          musicOk = true;
        } catch { musicOk = false; } // musik tak terbaca → suara video saja
      }
      const at0 = dest.stream.getAudioTracks()[0];
      if (at0) { tracks.push(at0); stream.addTrack(at0); }
      await ac.resume();
      audioKept = !!at0;
      if (!musicOk && tl.music) onProgress?.(4, 'musik tidak terbaca — lanjut tanpa musik');
    } catch { video.muted = true; audioKept = false; }

    const rec = new MediaRecorder(stream, { mimeType: mime, videoBitsPerSecond: opts.outBps !== undefined && opts.outBps ? opts.outBps : videoSpec().bps, audioBitsPerSecond: VIDEO_AUDIO_BPS }); // R117: bitrate preset ekspor
    const chunks: Blob[] = [];
    rec.ondataavailable = (e) => { if (e.data && e.data.size) chunks.push(e.data); };
    const stopped = new Promise<void>((res, rej) => { rec.onstop = () => res(); rec.onerror = () => rej(new Error('Perekaman gagal — coba lagi.')); });
    stopped.catch(() => undefined);

    const span = Math.max(VEDIT_MIN_TRIM_SEC, tl.trim.to - tl.trim.from);
    const draw = () => drawVeditFrame(ctx, video!, meta.w, meta.h, tl, video!.currentTime, dims, tmp);

    const ended = new Promise<void>((res) => {
      const done = () => { video!.onended = null; video!.ontimeupdate = null; res(); };
      video!.onended = done;
      video!.ontimeupdate = () => { if (video!.currentTime >= tl.trim.to - 0.04) done(); };
    });
    const watchdog = signal ? new Promise<never>((_, rej) => {
      const iv = setInterval(() => { if (signal.aborted) { clearInterval(iv); rej(new Error('Dibatalkan.')); } }, 150);
      ended.then(() => clearInterval(iv)).catch(() => clearInterval(iv));
    }) : null;

    draw(); // bingkai pertama siap sebelum perekam menyala
    rec.start(500);
    await video.play();
    (video as HTMLVideoElement & { __veditStartMusic?: () => void }).__veditStartMusic?.();

    let done = false;
    const step = () => {
      if (done) return;
      draw();
      onProgress?.(Math.min(99, 2 + Math.round(((video!.currentTime - tl.trim.from) / span) * 96)), 'merender di perangkat');
      if (video!.ended || video!.currentTime >= tl.trim.to - 0.04) { done = true; return; }
      const rvfc = (video as HTMLVideoElement & { requestVideoFrameCallback?: (cb: () => void) => number }).requestVideoFrameCallback;
      if (typeof rvfc === 'function') rvfc.call(video, step);
      else requestAnimationFrame(step);
    };
    step();

    await (watchdog ? Promise.race([ended, watchdog]) : ended);
    done = true;
    await sleep(160); // bilas bingkai akhir ke perekam
    if (signal?.aborted) throw new Error('Dibatalkan.');
    try { rec.stop(); } catch { /* sudah */ }
    await stopped;
    if (!chunks.length) throw new Error('Hasil render kosong.');

    onProgress?.(99, 'menulis berkas');
    const outMime = containerMime(mime);
    const blob = new Blob(chunks, { type: outMime });
    if (!blob.size) throw new Error('Hasil render kosong.');
    onProgress?.(100, 'selesai');
    return { blob, mime: outMime, w: dims.w, h: dims.h, audioKept, engine: 'realtime' };
  } finally {
    try { video?.pause(); } catch { /* */ }
    try { ac?.close(); } catch { /* */ }
    for (const t of tracks) { try { t.stop(); } catch { /* */ } }
    URL.revokeObjectURL(url);
  }
}

/** Render + simpan sebagai SALINAN BARU (akhiran _studio — pola R19/R89). */
export async function saveVeditRender(src: PhotoRec, r: VeditClientResult): Promise<PhotoRec> {
  return saveEditedVideo(src, r.blob, '_studio', r.mime);
}
R117EOF
echo "   [OK] src/lib/vedit-client.ts"

mkdir -p "$(dirname "src/lib/vedit-render.ts")"
cat > src/lib/vedit-render.ts <<'R117EOF'
// R116 — PULIHAN EDITOR MOBILE ALA CAPCUT (keputusan pengguna 2026-12-09):
// R112 memensiunkan Studio video karena OpenReel (/editor/) menggantikannya,
// tapi OpenReel dioptimalkan layar lebar — di HP tampilannya rusak (R115
// menggerbangnya PC-saja). Maka HP memakai Studio BUILT-IN ini kembali.
// Berkas ini dipulihkan APA ADANYA dari kondisi final R109 (R111 tidak
// menyentuhnya) — mesin & kontrak timeline JSON v1 tak berubah.
// R109 — DISPATCHER RENDER STUDIO VIDEO: "satu timeline, dua tempat render".
//   target 'client' → render di HP (mesin realtime universal, AKTIF hari ini),
//   target 'server' → masuk ANTREAN render (fase 2: node sekolah menarik job
//                     lewat koneksi keluar; jalan & kontrak sudah disiapkan).
// Inilah jembatan fase 1 → fase 2: format timeline SAMA, cukup ganti target.
import { renderVeditClient, saveVeditRender } from './vedit-client';
import { api, type VeditJobInfo, type VeditNodeInfo } from './api';
import { getBlob } from './blobstore';
import { downloadFull } from './photos';
import {
  validateVeditTimeline, veditJobPayload, type VeditTimeline,
} from '../../shared/vedit';
import type { PhotoRec } from './types';

export type VeditTarget = 'client' | 'server';

/** Muat blob media sumber — lokal dulu, tersinkron diunduh cloud (pola R39/R41). */
export async function loadMediaBlob(p: PhotoRec): Promise<Blob | null> {
  let b = await getBlob(p.id, p.loc).catch(() => null);
  if (!b) b = await downloadFull(p).catch(() => null);
  return b;
}

/** FASE 1 — render DI PERANGKAT staff (HP). Langsung jadi, offline pun bisa.
 *  R117: preset ekspor (outMaxDim/outBps — port "quality presets" OpenReel)
 *  diteruskan apa adanya ke mesin; absen = ikut spek kompresi workspace. */
export async function renderVeditOnDevice(
  src: PhotoRec, file: Blob, tl: VeditTimeline,
  opts: { musicBlob?: Blob | null; onProgress?: (pct: number, stage: string) => void; signal?: AbortSignal; outMaxDim?: number | null; outBps?: number | null } = {},
): Promise<PhotoRec> {
  const r = await renderVeditClient(file, tl, opts);
  return saveVeditRender(src, r);
}

/** FASE 2 (jalan disiapkan) — masukkan timeline ke ANTREAN render server.
 *  Job MENUNGGGU di antrean sampai node sekolah hidup & menariknya — jujur
 *  ditampilkan begitu di UI Studio. Video asli tidak diubah; hasil nanti
 *  disimpan node sebagai media baru lewat alur unggah yang sama. */
export async function enqueueVeditRender(src: PhotoRec, tl: VeditTimeline): Promise<VeditJobInfo> {
  const check = validateVeditTimeline(tl, null);
  if (!check.ok) throw new Error(check.error);
  const r = await api.veditJob(veditJobPayload({ ...tl, srcPhotoId: src.id }));
  return r.job;
}

/** Simpan hasil render SERVER (dipakai UI saat job 'done' — hasil node
 *  tersimpan sebagai PhotoRec lewat alur unggah biasa, jadi tinggal tautkan). */
export async function linkVeditJobResult(src: PhotoRec, resultPhotoId: string): Promise<void> {
  // hasil node adalah PhotoRec tersendiri (pola salinan baru) — tidak ada
  // yang perlu disalin: fungsi ini penanda kontrak fase 2 (UI membuka kartu
  // hasil). Sengaja no-op agar fase 2 cukup menambah, bukan membedah.
  void src; void resultPhotoId;
}

export type { VeditJobInfo, VeditNodeInfo };
R117EOF
echo "   [OK] src/lib/vedit-render.ts"

mkdir -p "$(dirname "src/components/VeditStudio.tsx")"
cat > src/components/VeditStudio.tsx <<'R117EOF'
// R116 — PULIHAN EDITOR MOBILE ALA CAPCUT (keputusan pengguna 2026-12-09).
// R112 memensiunkan Studio ini saat OpenReel (/editor/) menggantikannya;
// R115 menggerbang OpenReel jadi PC-saja (di HP tampilannya rusak). Maka
// Studio video BUILT-IN ini dipulihkan sebagai editor HP — sama persis
// dengan kondisi final R111 (mesin & kontrak timeline JSON v1 tak berubah):
//   * PC/laptop  → OpenReel (/editor/, tab baru) + jembatan kirim video
//                  dari galeri (R116) — lihat src/lib/editorbridge.ts.
//   * HP         → Studio ini, dibuka dari kartu Detail video / menu konteks.
// R111 — STUDIO VIDEO: CENGKERAMAN CAPCUT PASS 2 (masukan staf: "masih
// kurang feel CapCut-nya — ayo disempurnakan"). R110 sudah punya linimasa,
// tapi masih ada 4 tanda tangan CapCut yang hilang — R111 menambalnya SATU-SATU,
// mesin render & kontrak timeline JSON v1 TIDAK disentuh:
//   * FILMSTRIP ala CapCut di klip VIDEO: bingkai-bingkai kecil video asli
//     dilukis ke strip di dalam klip (decoder <video> KEDUA, terpisah dari
//     pratinjau — jari staf di pratinjasa tak pernah terganggu). Strip
//     TERJANGKAR ke waktu sumber: digeser/dipanjangkan potongan, bingkai
//     tetap di detiknya (pola CapCut asli).
//   * TOMBOL PUTAR BULAT di kolom kiri linimasa (sejajar jalur video) +
//     TOMBOL TAMBAH (+) di bawahnya — lembar "Tambah apa?": Teks, Takarir,
//     Musik, Blur privasi, Tanda air. Waktu kini CHIP DI PRATINJAU atas
//     (posisi CapCut), bukan baris terpisah.
//   * CUBIT-ZOOM LINIMASA: dua jari mencubit = skala 24..240 px/dtk
//     (veClampPxps) dengan titik cubit TETAP DI WAKTU YANG SAMA (jangkar
//     scrollLeft). Dua jari di penggaris = zoom, bukan sapuan — dijaga.
//   * KULIT: tombol alat BULAT ikon+label ala CapCut, klip teks/takarir jadi
//     PIL dengan ikon di dalamnya, pegangan garis tunjuk ala CapCut,
//     layar HITAM PEKAT penuh (pratinjau tanpa margin).
//
// R110 — STUDIO VIDEO TAMPILAN ALA CAPCUT: LAYAR PENUH + LINIMASA VISUAL.
// Keluhan lapangan: "kok tampilannya nggak kayak CapCut? bayangan saya ada
// menu editor video sendiri — ada TIMELINE." R110 mengganti kulitnya:
//   * LAYAR PENUH ala CapCut mobile: kepala (kembali / urungkan / Ekspor),
//     pratinjau WYSIWYG di atas, strip alat, lalu LINIMASA di bawah.
//   * LINIMASA: penggaris detik + garis tunjuk merah yang bisa diseret,
//     jalur VIDEO (pegangan putih untuk memotong — area terpotong bergaris),
//     jalur TEKS (blok kuning), jalur TAKARIR (blok biru), jalur BLUR
//     (band ungu — privasi anak AKTIF SEPANJANG hasil, bukan berjendela
//     waktu), jalur MUSIK (blok hijau sepanjang potongan).
//   * Klip diseret: geser badan = pindah jendela, seret tepi = ubah panjang,
//     TEMPEL-SNAP ke tepi klip lain / potongan / garis tunjuk (±8 px).
//     Ketuk klip = pilih → panel sunting di atas linimasa.
//   * Video panjang: linimasa MENGGULIR (skala minimum 24 px/dtk) — garis
//     tunjuk mengikuti putaran otomatis; penggaris melompat 0,5 dtk…60 dtk
//     sesuai keramaian (veTickStep) supaya label selalu lega.
//   * URUNGKAN (maks 40 langkah; ketikan digabung ±1,5 dtk per langkah).
//   * Ekspor = lembar bawah pilih tempat render — fase 1 HP (mesin realtime)
//     atau fase 2 antrean server (node sekolah; heartbeat badge online).
// "Satu editor, satu timeline JSON, dua tempat render" TETAP: drawVeditFrame
// dipakai pratinjau & hasil; renderVeditOnDevice / enqueueVeditRender utuh.
// Video asli TIDAK PERNAH diubah — hasil = SALINAN BARU _studio (R19/R39/R41/R89).
import { useEffect, useMemo, useRef, useState } from 'react';
import {
  Captions, ChevronLeft, Download, Droplet, Gauge, GripVertical, Music, Palette, Pause, Play, Plus,
  Scissors, Server, Smartphone, Stamp, Trash2, Type, Undo2, Volume2, X,
} from 'lucide-react';
import { InfoDot } from './InfoDot';
import { toast } from '../lib/toast';
import { getBlob } from '../lib/blobstore';
import { downloadFull } from '../lib/photos';
import { listPhotos } from '../lib/db';
import { useObjectUrl } from '../lib/hooks';
import { useAppName } from '../lib/branding';
import { loadVideoMeta, realtimeEngineSupported } from '../lib/videoeditor';
import { fmtDur } from '../lib/videostudio';
import { drawVeditFrame, veditFilterSupported } from '../lib/vedit-overlay';
import { loadMediaBlob, renderVeditOnDevice, enqueueVeditRender } from '../lib/vedit-render';
import { api, type VeditJobInfo, type VeditNodeInfo } from '../lib/api';
import {
  defaultVeditTimeline, validateVeditTimeline, VEDIT_BLUR_MAX, VEDIT_BLUR_MIN, VEDIT_TEXT_POS,
  VEDIT_MAX_OVERLAYS, VEDIT_TL_MIN_CLIP, VEDIT_TL_MIN_PXPS, VEDIT_TL_SNAP_PX,
  veClampPxps, veMoveClip, veResizeClip, veSnap, veTickStep,
  VEDIT_SPEEDS, veditOutSec,
  type VeditText, type VeditTextPos, type VeditTimeline,
} from '../../shared/vedit';
import type { PhotoRec } from '../lib/types';

const JOB_LABEL: Record<VeditJobInfo['status'], string> = {
  queued: 'menunggu node (antrean)', claimed: 'diambil node', running: 'sedang dirender di server',
  done: 'selesai', failed: 'gagal', cancelled: 'dibatalkan',
};

/** R117 — port "quality presets" OpenReel: pilihan resolusi + bitrate hasil
 *  render di lembar Ekspor. 'auto' = ikut spek kompresi workspace (perilaku
 *  lama; medan diteruskan sebagai undefined). */
const EXPORT_PRESETS: Record<'auto' | 'hemat' | 'sedang' | 'tajam', { maxDim: number | null; bps: number; label: string }> = {
  auto: { maxDim: null, bps: 0, label: 'Ikut pengaturan workspace' },
  hemat: { maxDim: 854, bps: 1_000_000, label: 'Hemat 480p' },
  sedang: { maxDim: 1280, bps: 2_500_000, label: 'Sedang 720p' },
  tajam: { maxDim: 1920, bps: 5_000_000, label: 'Tajam 1080p' },
};

const uid = () => Math.random().toString(36).slice(2, 10);

/** Yang sedang dipilih di linimasa / strip alat → menentukan panel sunting. */
type Sel =
  | { k: 'trim' }
  | { k: 'text'; id: string }
  | { k: 'caption'; id: string }
  | { k: 'blur' }
  | { k: 'music' }
  | { k: 'tanda' };

/** Seretan aktif di linimasa (penggaris / pegangan potong / badan & tepi klip). */
type TlDrag =
  | { kind: 'scrub'; left: number; x0: number; t: number }
  | { kind: 'trim'; edge: 'from' | 'to'; v0: number; x0: number; moved: boolean }
  | {
    kind: 'clip'; ck: 'text' | 'caption'; id: string; edge: 'move' | 'l' | 'r';
    from0: number; to0: number; x0: number; moved: boolean; cands: number[];
  };

export function VeditStudio({ p, onClose, onSaved }: { p: PhotoRec; onClose: () => void; onSaved: (rec: PhotoRec) => void }) {
  const appName = useAppName();
  const [src, setSrc] = useState<Blob | null>(null);
  const [meta, setMeta] = useState<{ w: number; h: number; duration: number } | null>(null);
  const [loadErr, setLoadErr] = useState('');
  const [tl, setTl] = useState<VeditTimeline | null>(null);
  const [sel, setSel] = useState<Sel | null>(null);
  const [curT, setCurT] = useState(0);        // detik absolut sumber (garis tunjuk)
  const [playing, setPlaying] = useState(false);
  const [busy, setBusy] = useState(false);   // render di perangkat berjalan
  const [pct, setPct] = useState<number | null>(null);
  const [stage, setStage] = useState('');
  const [err, setErr] = useState('');
  const [expOpen, setExpOpen] = useState(false); // lembar Ekspor (pilih tempat render)
  const [expPreset, setExpPreset] = useState<'auto' | 'hemat' | 'sedang' | 'tajam'>('auto'); // R117: preset kualitas hasil (port OpenReel)
  const [histN, setHistN] = useState(0);     // jumlah langkah yang bisa diurungkan
  const [tlW, setTlW] = useState(0);        // lebar area linimasa (diukur)
  const [thumbs, setThumbs] = useState<(string | null)[]>([]); // filmstrip bingkai (R111)
  const [pxpsU, setPxpsU] = useState(0);     // R111: skala cubitan staf (0 = pas-layar otomatis)
  const [quickOpen, setQuickOpen] = useState(false); // R111: lembar "Tambah apa?" (+)
  // jalur server (fase 2)
  const [nodes, setNodes] = useState<VeditNodeInfo[] | null>(null);
  const [job, setJob] = useState<VeditJobInfo | null>(null);
  const [jobErr, setJobErr] = useState('');
  // musik
  const [audioList, setAudioList] = useState<PhotoRec[] | null>(null);

  const videoRef = useRef<HTMLVideoElement | null>(null);
  const canvasRef = useRef<HTMLCanvasElement | null>(null);
  const abortRef = useRef<AbortController | null>(null);
  const jobRef = useRef<VeditJobInfo | null>(null);
  const lastT = useRef(0);          // pelaporan waktu pratinjau (dithrottle)
  const pxpsRef = useRef(VEDIT_TL_MIN_PXPS); // skala linimasa untuk loop rAF
  const phRef = useRef<HTMLDivElement | null>(null);   // garis tunjuk
  const scrollerRef = useRef<HTMLDivElement | null>(null);
  const tlDragRef = useRef<TlDrag | null>(null);       // seretan linimasa
  const bDragRef = useRef<{ x0: number; y0: number; x1: number; y1: number } | null>(null); // seretan kotak blur di kanvas
  const lastSeekRef = useRef(0);
  const histRef = useRef<VeditTimeline[]>([]);
  const histMetaRef = useRef({ key: '', at: 0 });
  const pinchRef = useRef<{ d0: number; pxps0: number; tMid: number; cx: number } | null>(null); // cubit-zoom (R111)
  const tlPtrs = useRef<Set<number>>(new Set()); // jari yang menekan penggaris — 2 jari = cubit, bukan sapu
  jobRef.current = job;
  const url = useObjectUrl(src);

  const blurOn = sel?.k === 'blur'; // mode: seret di video = kotak blur privasi

  // ---- muat media sumber (pola R39/R41: lokal dulu, cloud bila tersinkron) ----
  useEffect(() => {
    let ok = true;
    setLoadErr(''); setSrc(null); setMeta(null); setTl(null); setSel(null);
    (async () => {
      let b = await getBlob(p.id, p.loc).catch(() => null);
      if (!b) b = await downloadFull(p).catch(() => null);
      if (!b) throw new Error('Berkas tidak tersedia — periksa koneksi lalu coba lagi.');
      const m = await loadVideoMeta(b);
      if (!ok) return;
      setSrc(b);
      setMeta(m);
      setTl(defaultVeditTimeline(p.id, m.duration, appName));
    })().catch((e: unknown) => { if (ok) setLoadErr(e instanceof Error ? e.message : 'Gagal memuat video.'); });
    return () => { ok = false; };
  }, [p.id, p.loc, appName]);

  // ---- geometri linimasa ----
  const dur = Math.max(0.1, meta?.duration ?? 0);
  const ready = !!(meta && tl);
  useEffect(() => {
    if (!ready) return;
    const el = scrollerRef.current;
    if (!el) return;
    const ro = new ResizeObserver((ents) => { const w = ents[0]?.contentRect.width ?? 0; if (w > 0) setTlW(w); });
    ro.observe(el);
    if (el.clientWidth > 0) setTlW(el.clientWidth);
    return () => ro.disconnect();
  }, [ready]);
  const pxpsAuto = useMemo(() => (tlW > 0 ? veClampPxps(tlW / dur) : VEDIT_TL_MIN_PXPS), [tlW, dur]); // pas-layar otomatis (diklem ke rentang cubit)
  const pxps = pxpsU > 0 ? veClampPxps(pxpsU) : pxpsAuto; // R111: cubitan staf menang atas otomatis
  pxpsRef.current = pxps;
  const tlWpx = Math.max(tlW, dur * pxps);            // lebar isi (menggulir bila perlu)
  const step = useMemo(() => veTickStep(pxps), [pxps]);
  const ticks = useMemo(() => {
    const arr: number[] = [];
    for (let t = 0; t <= dur + 1e-6; t += step) arr.push(Math.min(dur, Math.round(t * 1000) / 1000));
    return arr;
  }, [dur, step]);

  // ---- R111: FILMSTRIP ala CapCut — potret bingkai kecil video asli ----
  // Decoder KEDUA (terpisah dari pratinjau): pratinjau tak pernah tersentuh.
  // Slot bingkai TETAP di detiknya (k × dur/N) — gagal memotret = slot kosong,
// bukan bergeser (pemetaan waktu tetap jujur).
  useEffect(() => {
    setThumbs([]);
    if (!src || !meta || !(meta.duration > 0)) return;
    let alive = true;
    const u = URL.createObjectURL(src);
    const v = document.createElement('video');
    v.muted = true; v.playsInline = true; v.preload = 'auto'; v.src = u;
    const N = Math.max(8, Math.min(40, Math.ceil(meta.duration / 2))); // ±1 bingkai per 2 dtk
    const tw = 96, th = Math.max(24, Math.min(72, Math.round(96 * (meta.h / Math.max(1, meta.w)))));
    const cv = document.createElement('canvas'); cv.width = tw; cv.height = th;
    const cx = cv.getContext('2d');
    let fin = false;
    const cleanup = () => {
      if (fin) return; fin = true;
      try { v.pause(); v.removeAttribute('src'); v.load(); } catch { /* */ }
      URL.revokeObjectURL(u);
    };
    const grab = (t: number): Promise<string | null> => new Promise((res) => {
      let settled = false;
      const end = (s: string | null) => {
        if (settled) return; settled = true;
        v.onseeked = null; v.onerror = null; clearTimeout(tm); res(s);
      };
      const tm = setTimeout(() => end(null), 2500); // bingkai bandel → lewati slot, tak menggantung
      v.onseeked = () => {
        if (!cx) return end(null);
        try { cx.drawImage(v, 0, 0, tw, th); end(cv.toDataURL('image/jpeg', 0.5)); }
        catch { end(null); }
      };
      v.onerror = () => end(null);
      try { v.currentTime = Math.min(Math.max(0.02, t), Math.max(0.02, meta.duration - 0.05)); }
      catch { end(null); }
    });
    (async () => {
      await new Promise<void>((res) => { // tunggu metadata bingkai pertama siap
        if (v.readyState >= 1) return res();
        v.onloadeddata = () => res();
        v.onerror = () => res();
        setTimeout(res, 4000);
      });
      if (!alive) return;
      const out: (string | null)[] = [];
      for (let k = 0; k < N; k++) {
        if (!alive) return;
        out.push(await grab(((k + 0.5) / N) * meta.duration));
        if (!alive) return;
        setThumbs([...out]); // progresif — strip terisi pelan, pratinjau tetap jalan
      }
    })().finally(cleanup);
    return cleanup;
  }, [src, meta]);

  // ---- R111: CUBIT-ZOOM linimasa (pendengar sentuh NON-PASIF — preventDefault
  // dibutuhkan supaya dua jari mencubit jangan mem-zoom halaman). Jangkar:
  // waktu di titik tengah cubitan TETAP DI BAWAH JARI saat skala berubah.
  useEffect(() => {
    const el = scrollerRef.current;
    if (!el || !ready) return;
    const cX = (t: Touch): number => t.clientX - el.getBoundingClientRect().left + el.scrollLeft; // x isi (detik × pxps)
    const onStart = (e: TouchEvent) => {
      if (e.touches.length !== 2) return;
      const a = e.touches[0]!, b = e.touches[1]!;
      pinchRef.current = {
        d0: Math.max(1, Math.abs(a.clientX - b.clientX)),
        pxps0: pxpsRef.current,
        tMid: (cX(a) + cX(b)) / 2 / pxpsRef.current, // waktu di titik tengah cubitan
        cx: 0,
      };
      pinchRef.current.cx = ((a.clientX + b.clientX) / 2) - el.getBoundingClientRect().left; // px dari tepi kiri linimasa
    };
    const onMove = (e: TouchEvent) => {
      const d = pinchRef.current;
      if (!d || e.touches.length !== 2) return;
      e.preventDefault(); // cubit = ZOOM LINIMASA, bukan zoom halaman
      const a = e.touches[0]!, b = e.touches[1]!;
      const dist = Math.max(1, Math.abs(a.clientX - b.clientX));
      setPxpsU(veClampPxps(d.pxps0 * (dist / d.d0)));
    };
    const onEnd = () => { pinchRef.current = null; };
    el.addEventListener('touchstart', onStart, { passive: true });
    el.addEventListener('touchmove', onMove, { passive: false });
    el.addEventListener('touchend', onEnd, { passive: true });
    el.addEventListener('touchcancel', onEnd, { passive: true });
    return () => {
      el.removeEventListener('touchstart', onStart);
      el.removeEventListener('touchmove', onMove);
      el.removeEventListener('touchend', onEnd);
      el.removeEventListener('touchcancel', onEnd);
    };
  }, [ready]);
  // jangkar: sesudah skala berubah, gulir supaya waktu titik cubit tetap di tempat jari
  useEffect(() => {
    const el = scrollerRef.current, d = pinchRef.current;
    if (!el || !d || pxpsU <= 0) return;
    el.scrollLeft = Math.max(0, d.tMid * pxps - d.cx);
  }, [pxps, pxpsU]);
  // bocor jari: pointer yang mengangkat DI LUAR penggaris (bocor ke pratinjau)
  // tetap dibersihkan — kalau tidak, sapuan berikutnya salah dianggap cubitan.
  useEffect(() => {
    const clear = (e: PointerEvent) => { tlPtrs.current.delete(e.pointerId); };
    window.addEventListener('pointerup', clear);
    window.addEventListener('pointercancel', clear);
    return () => {
      window.removeEventListener('pointerup', clear);
      window.removeEventListener('pointercancel', clear);
    };
  }, []);

  // ---- pratinjau: SATU jalur lukis dengan render final (WYSIWYG) ----
  const pvDims = useMemo(() => {
    if (!meta) return { w: 720, h: 720 };
    const k = Math.min(1, 720 / Math.max(meta.w, meta.h));
    return { w: Math.max(2, Math.round(meta.w * k)) & ~1, h: Math.max(2, Math.round(meta.h * k)) & ~1 };
  }, [meta]);
  const redraw = () => {
    const v = videoRef.current, cv = canvasRef.current, ctx = cv?.getContext('2d');
    if (!v || !cv || !ctx || !tl || !meta || v.readyState < 2) return; // frame belum siap → lewati
    drawVeditFrame(ctx, v, meta.w, meta.h, tl, v.currentTime, pvDims, cv);
    const d = bDragRef.current; // kotak blur yang sedang diseret — umpan balik langsung
    if (d) {
      ctx.save();
      ctx.strokeStyle = '#8fd0ff'; ctx.lineWidth = 2; ctx.setLineDash([6, 4]);
      ctx.strokeRect(Math.min(d.x0, d.x1) * cv.width, Math.min(d.y0, d.y1) * cv.height, Math.abs(d.x1 - d.x0) * cv.width, Math.abs(d.y1 - d.y0) * cv.height);
      ctx.restore();
    }
  };
  useEffect(() => {
    let alive = true;
    const loop = () => {
      if (!alive) return;
      redraw();
      const v = videoRef.current;
      if (v) {
        // garis tunjuk ikut bingkai (60fps) TANPA re-render React
        const ph = phRef.current, sc = scrollerRef.current, x = v.currentTime * pxpsRef.current;
        if (ph) ph.style.left = `${x}px`;
        if (sc && !v.paused && !v.ended && sc.scrollWidth > sc.clientWidth + 4) {
          if (x < sc.scrollLeft + 24 || x > sc.scrollLeft + sc.clientWidth - 24) sc.scrollLeft = Math.max(0, x - sc.clientWidth * 0.4);
        }
        if (!v.paused && !v.ended && Math.abs(v.currentTime - lastT.current) > 0.2) {
          lastT.current = v.currentTime;
          setCurT(v.currentTime); // throttle ±5x/dtk — label waktu saja
        }
      }
      requestAnimationFrame(loop);
    };
    requestAnimationFrame(loop);
    return () => { alive = false; };
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [tl, meta, pvDims]);
  const seekTo = (t: number) => {
    const v = videoRef.current;
    if (!v || !meta) return;
    const t2 = Math.max(0, Math.min(meta.duration - 0.05, t));
    try { v.currentTime = t2; } catch { /* */ }
    setCurT(t2);
    setTimeout(redraw, 120); // setelah seek, lukis ulang
  };
  const scrubTo = (t: number) => { // seret penggaris: seek cukup sering, tanpa banjir
    const now = performance.now();
    if (now - lastSeekRef.current > 90) { lastSeekRef.current = now; seekTo(t); }
  };
  const togglePlay = () => {
    const v = videoRef.current;
    if (!v || !tl || !meta) return;
    if (v.paused) {
      if (v.currentTime < tl.trim.from || v.currentTime >= tl.trim.to - 0.05) seekTo(tl.trim.from);
      v.play().then(() => setPlaying(true)).catch(() => setPlaying(false));
      const onTime = () => {
        if (v.currentTime >= tl.trim.to - 0.04) { v.pause(); setPlaying(false); v.removeEventListener('timeupdate', onTime); }
      };
      v.addEventListener('timeupdate', onTime);
    } else { v.pause(); setPlaying(false); }
  };

  // ---- daftar musik (media audio galeri) + status job/nodes (lembar Ekspor) ----
  // R117 (port "speed control" OpenReel): pratinjau ikut kecepatan klip —
  // apa yang didengar staf = apa yang dirender (nada dijaga preservesPitch).
  useEffect(() => {
    const v = videoRef.current;
    if (v) v.playbackRate = tl && typeof tl.speed === 'number' && tl.speed > 0 ? tl.speed : 1;
  }, [tl, src]);
  useEffect(() => {
    if (sel?.k !== 'music' || audioList) return;
    listPhotos(p.accountId).then((all) => {
      setAudioList(all.filter((x) => x.kind === 'audio' && !x.archived).slice(0, 60));
    }).catch(() => setAudioList([]));
  }, [sel, audioList, p.accountId]);
  useEffect(() => {
    if (!expOpen) return;
    let alive = true;
    const pull = async () => {
      try {
        const n = await api.veditNodes();
        if (!alive) return;
        setNodes(n.nodes);
        if (jobRef.current) {
          const j = await api.veditJobGet(jobRef.current.id);
          if (alive) setJob(j.job);
        }
      } catch { if (alive) setNodes((x) => x ?? []); }
    };
    pull();
    const iv = setInterval(pull, 5000); // poll 5 dtk — node/jumlah antrean
    return () => { alive = false; clearInterval(iv); };
  }, [expOpen]);

  const guard = useMemo(() => (tl && meta ? validateVeditTimeline(tl, meta.duration) : null), [tl, meta]);
  const durSpan = tl ? Math.max(0, tl.trim.to - tl.trim.from) : 0;

  // ---- pengeditan timeline + URUNGKAN ----
  const patchTl = (fn: (t: VeditTimeline) => VeditTimeline) => setTl((t) => (t ? fn(t) : t));
  const pushHist = (key = '') => {
    if (!tl) return;
    const now = performance.now();
    if (key && histMetaRef.current.key === key && now - histMetaRef.current.at < 1500) return; // ketikan/slider = satu langkah per ±1,5 dtk
    histMetaRef.current = { key, at: now };
    histRef.current.push(tl);
    if (histRef.current.length > 40) histRef.current.shift();
    setHistN(histRef.current.length);
  };
  const withHist = (fn: (t: VeditTimeline) => VeditTimeline, key = '') => { pushHist(key); patchTl(fn); };
  const undo = () => {
    const prev = histRef.current.pop();
    setHistN(histRef.current.length);
    histMetaRef.current = { key: '', at: 0 };
    if (!prev) { toast('Tidak ada lagi yang bisa diurungkan.'); return; }
    setTl(prev);
  };
  const setTrim = (side: 'from' | 'to', v: number) => patchTl((t) => {
    const nv = Math.max(0, Math.min(meta?.duration ?? v, v));
    if (side === 'from') {
      const from = Math.min(nv, t.trim.to - 1);
      return { ...t, trim: { from: Math.max(0, from), to: t.trim.to } };
    }
    const to = Math.max(nv, t.trim.from + 1);
    return { ...t, trim: { from: t.trim.from, to: Math.min(meta?.duration ?? to, to) } };
  });
  const overlaysFull = (tl ? tl.texts.length + tl.captions.length + tl.blurs.length : 0) >= VEDIT_MAX_OVERLAYS;

  const addText = () => {
    if (!tl || !meta) return;
    if (overlaysFull) { toast(`Maksimal ${VEDIT_MAX_OVERLAYS} overlay gabungan — hapus yang tak perlu dulu.`); return; }
    const len = Math.min(3, Math.max(VEDIT_TL_MIN_CLIP, meta.duration));
    const from = Math.max(0, Math.min(curT, Math.max(0, meta.duration - len)));
    const id = uid();
    pushHist();
    patchTl((t) => ({ ...t, texts: [...t.texts, { id, text: 'Teks baru', pos: 'bc', size: 0.07, color: '#ffffff', from, to: Math.min(meta.duration, from + len) }] }));
    setSel({ k: 'text', id });
  };
  const addCaption = () => {
    if (!tl || !meta) return;
    if (overlaysFull) { toast(`Maksimal ${VEDIT_MAX_OVERLAYS} overlay gabungan — hapus yang tak perlu dulu.`); return; }
    const len = Math.min(3, Math.max(VEDIT_TL_MIN_CLIP, meta.duration));
    const from = Math.max(0, Math.min(curT, Math.max(0, meta.duration - len)));
    const id = uid();
    pushHist();
    patchTl((t) => ({ ...t, captions: [...t.captions, { id, text: 'Takarir baru', from, to: Math.min(meta.duration, from + len) }] }));
    setSel({ k: 'caption', id });
  };

  // ---- seretan linimasa: penggaris (scrub), pegangan potong, klip teks/takarir ----
  const snapCands = (): number[] => {
    if (!tl) return [0, dur];
    return [0, dur, tl.trim.from, tl.trim.to, curT,
      ...tl.texts.flatMap((x) => [x.from, x.to]), ...tl.captions.flatMap((x) => [x.from, x.to])];
  };
  const ruDown = (e: React.PointerEvent) => {
    tlPtrs.current.add(e.pointerId);
    if (tlPtrs.current.size > 1) { tlDragRef.current = null; return; } // dua jari di penggaris = CUBIT-ZOOM (R111), bukan sapuan
    if (!meta) return;
    (e.currentTarget as HTMLElement).setPointerCapture(e.pointerId);
    const v = videoRef.current;
    if (v && !v.paused) { v.pause(); setPlaying(false); }
    tlDragRef.current = { kind: 'scrub', left: e.currentTarget.getBoundingClientRect().left, x0: e.clientX, t: curT };
    ruMove(e); // ketuk penggaris = langsung lompat ke situ
  };
  const ruMove = (e: React.PointerEvent) => {
    const d = tlDragRef.current;
    if (!d || d.kind !== 'scrub' || !meta) return;
    d.t = Math.max(0, Math.min(meta.duration, (e.clientX - d.left) / pxps));
    scrubTo(d.t);
  };
  const ruUp = (e: React.PointerEvent) => {
    tlPtrs.current.delete(e.pointerId);
    const d = tlDragRef.current;
    if (d && d.kind === 'scrub') { seekTo(d.t); tlDragRef.current = null; }
  };
  const trimDown = (edge: 'from' | 'to') => (e: React.PointerEvent) => {
    if (!tl) return;
    e.stopPropagation(); e.preventDefault();
    (e.currentTarget as HTMLElement).setPointerCapture(e.pointerId);
    pushHist();
    tlDragRef.current = { kind: 'trim', edge, v0: edge === 'from' ? tl.trim.from : tl.trim.to, x0: e.clientX, moved: false };
  };
  const trimMove = (e: React.PointerEvent) => {
    const d = tlDragRef.current;
    if (!d || d.kind !== 'trim' || !tl) return;
    if (Math.abs(e.clientX - d.x0) > 4) d.moved = true;
    const v = veSnap(d.v0 + (e.clientX - d.x0) / pxps, snapCands(), VEDIT_TL_SNAP_PX / pxps);
    setTrim(d.edge, v);
    scrubTo(v); // pegangan menyeret pratinjau — umpan balik ala CapCut
  };
  const trimUp = () => {
    const d = tlDragRef.current;
    if (d && d.kind === 'trim') { if (!d.moved) setSel({ k: 'trim' }); tlDragRef.current = null; }
  };
  const clipDown = (ck: 'text' | 'caption', id: string, edge: 'move' | 'l' | 'r') => (e: React.PointerEvent) => {
    if (!tl) return;
    e.stopPropagation(); e.preventDefault();
    (e.currentTarget as HTMLElement).setPointerCapture(e.pointerId);
    const it = ck === 'text' ? tl.texts.find((x) => x.id === id) : tl.captions.find((x) => x.id === id);
    if (!it) return;
    pushHist();
    tlDragRef.current = {
      kind: 'clip', ck, id, edge, from0: it.from, to0: it.to, x0: e.clientX, moved: false,
      cands: snapCands().filter((c) => Math.abs(c - it.from) > 1e-9 && Math.abs(c - it.to) > 1e-9), // tepi sendiri tak menempel ke dirinya
    };
  };
  const clipMove = (e: React.PointerEvent) => {
    const d = tlDragRef.current;
    if (!d || d.kind !== 'clip') return;
    if (Math.abs(e.clientX - d.x0) > 4) d.moved = true;
    const dt = (e.clientX - d.x0) / pxps;
    const tol = VEDIT_TL_SNAP_PX / pxps;
    let w: { from: number; to: number };
    if (d.edge === 'move') {
      const sdt = veSnap(d.from0 + dt, d.cands, tol) - d.from0; // geser: panjang dijaga
      w = veMoveClip(d.from0, d.to0, sdt, dur);
    } else if (d.edge === 'l') {
      const v = veSnap(d.from0 + dt, d.cands, tol);
      w = veResizeClip(d.from0, d.to0, 'l', v - d.from0, dur);
    } else {
      const v = veSnap(d.to0 + dt, d.cands, tol);
      w = veResizeClip(d.from0, d.to0, 'r', v - d.to0, dur);
    }
    const ck = d.ck, id = d.id;
    patchTl((t) => ck === 'text'
      ? { ...t, texts: t.texts.map((x) => (x.id === id ? { ...x, from: w.from, to: w.to } : x)) }
      : { ...t, captions: t.captions.map((x) => (x.id === id ? { ...x, from: w.from, to: w.to } : x)) });
  };
  const clipUp = () => {
    const d = tlDragRef.current;
    if (d && d.kind === 'clip') { if (!d.moved) setSel({ k: d.ck, id: d.id }); tlDragRef.current = null; }
  };

  // ---- kotak blur: seret di kanvas → ternormalisasi 0..1 ----
  const pvDown = (e: React.PointerEvent<HTMLCanvasElement>) => {
    if (!blurOn || !tl) return;
    const r = e.currentTarget.getBoundingClientRect();
    bDragRef.current = { x0: (e.clientX - r.left) / r.width, y0: (e.clientY - r.top) / r.height, x1: (e.clientX - r.left) / r.width, y1: (e.clientY - r.top) / r.height };
    e.currentTarget.setPointerCapture(e.pointerId);
  };
  const pvMove = (e: React.PointerEvent<HTMLCanvasElement>) => {
    const d = bDragRef.current;
    if (!d) return;
    const r = e.currentTarget.getBoundingClientRect();
    d.x1 = (e.clientX - r.left) / r.width; d.y1 = (e.clientY - r.top) / r.height;
  };
  const pvUp = () => {
    const d = bDragRef.current;
    bDragRef.current = null;
    if (!d || !tl) return;
    const x = Math.max(0, Math.min(d.x0, d.x1)), y = Math.max(0, Math.min(d.y0, d.y1));
    const w = Math.min(1 - x, Math.abs(d.x1 - d.x0)), h = Math.min(1 - y, Math.abs(d.y1 - d.y0));
    if (w < 0.03 || h < 0.03) return; // ketukan = abaikan
    if (overlaysFull) { toast(`Maksimal ${VEDIT_MAX_OVERLAYS} overlay gabungan.`); return; }
    pushHist();
    patchTl((t) => ({ ...t, blurs: [...t.blurs, { id: uid(), x, y, w, h, strength: 16 }] }));
    toast('Kotak blur ditambahkan — privasi wajah/identitas anak.', 'ok');
  };

  // ---- eksekusi render (mesin R109 — tak berubah) ----
  const doRenderClient = async () => {
    if (!src || !tl || busy || !guard || !guard.ok) return;
    setBusy(true); setErr(''); setPct(0); setStage('menyiapkan…');
    const ctrl = new AbortController();
    abortRef.current = ctrl;
    try {
      const musicBlob = tl.music ? await loadMediaBlob({ ...p, id: tl.music.photoId, kind: 'audio' }).catch(() => null) : null;
      const rec = await renderVeditOnDevice(p, src, tl, {
        musicBlob,
        onProgress: (pc, st) => { setPct(pc); setStage(st); },
        signal: ctrl.signal,
        outMaxDim: expPreset === 'auto' ? undefined : EXPORT_PRESETS[expPreset].maxDim, // R117: preset ekspor
        outBps: expPreset === 'auto' ? undefined : EXPORT_PRESETS[expPreset].bps,
      });
      toast(`Studio selesai: ${rec.filename} tersimpan — ikut antre unggah.`, 'ok', 7000);
      onSaved(rec);
    } catch (e: unknown) {
      setErr(e instanceof Error ? e.message : 'Gagal merender video di perangkat ini.');
    } finally {
      setBusy(false); setStage(''); setPct(null); abortRef.current = null;
    }
  };
  const doEnqueue = async () => {
    if (!tl || !guard || !guard.ok) return;
    setJobErr('');
    try {
      const r = await enqueueVeditRender(p, tl);
      setJob(r);
      toast('Job masuk antrean render server — diproses saat node hidup.', 'ok', 6000);
    } catch (e: unknown) {
      setJobErr(e instanceof Error ? e.message : 'Gagal mengantrekan job render.');
    }
  };

  // ---- keyboard: Esc = kembali, Spasi = putar/jeda (saat bukan mengetik) ----
  useEffect(() => {
    const onKey = (e: KeyboardEvent) => {
      const t = e.target as HTMLElement | null;
      if (t && (t.tagName === 'INPUT' || t.tagName === 'TEXTAREA' || t.tagName === 'SELECT')) return;
      if (e.key === 'Escape') { e.preventDefault(); if (!busy) onClose(); }
      else if (e.key === ' ' || e.key === 'Spacebar') { e.preventDefault(); togglePlay(); }
    };
    window.addEventListener('keydown', onKey);
    return () => window.removeEventListener('keydown', onKey);
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [busy, tl, meta]);

  const nodesOnline = nodes ? nodes.filter((n) => n.online).length : 0;
  const selIs = (k: Sel['k'], id?: string): boolean =>
    sel != null && sel.k === k && (id === undefined || ('id' in sel && sel.id === id));

  // ============ layar penuh ala CapCut ============
  const head = (
    <header className="ve-top">
      <button type="button" className="ve-ib" onClick={() => { if (!busy) onClose(); }} aria-label="Kembali ke galeri" title="Kembali (Esc)"><ChevronLeft size={19} /></button>
      <div className="ve-title">
        <b>Studio video <InfoDot title="Studio video" text={'Editor video layar penuh ala CapCut, TANPA langganan dan tanpa tanda air pihak ketiga. Linimasa: geser badan klip teks/takarir untuk memindah, seret tepinya untuk memanjang, pegangan putih di jalur video untuk memotong, garis tunjuk merah untuk melompat waktu, penggaris untuk menyapu. CUBIT dua jari di linimasa untuk memperbesar/memperkecil (seperti CapCut). Tombol + di kiri linimasa membuka menu Tambah cepat (teks/takarir/musik/blur/tanda air). Kotak BLUR privasi aktif sepanjang hasil. Render di HP ini (langsung jadi, offline pun bisa) atau masuk antrean render server yayasan (fase 2 — node sekolah). Video asli tidak pernah berubah: hasil = salinan baru berakhiran _studio yang ikut antre unggah.'} /></b>
        <span className="ve-fname">{p.filename}</span>
      </div>
      <button type="button" className="ve-ib" onClick={undo} disabled={histN === 0} aria-label="Urungkan perubahan" title="Urungkan"><Undo2 size={17} /></button>
      <button type="button" className="ve-exp" onClick={() => setExpOpen(true)} disabled={busy} title="Pilih tempat render"><Download size={15} /> {busy ? `Merender… ${pct ?? 0}%` : 'Ekspor'}</button>
    </header>
  );

  if (loadErr) return (
    <div className="ve">
      {head}
      <div className="ve-center">
        <p className="err-text" role="alert">{loadErr}</p>
        <button type="button" className="ve-btn" onClick={onClose}>Tutup</button>
      </div>
    </div>
  );
  if (!ready) return (
    <div className="ve">
      {head}
      <div className="ve-center"><p className="hint">{p.state === 'synced' ? 'Mengunduh video dari cloud…' : 'Memuat video…'}</p></div>
    </div>
  );
  if (!realtimeEngineSupported()) return (
    <div className="ve">
      {head}
      <div className="ve-center">
        <p className="err-text" role="alert">Peramban ini tidak mendukung perekaman kanvas (MediaRecorder) — Studio tidak tersedia.</p>
        <p className="hint">Alat Sunting &amp; Potong video lama tetap tersedia di panel alat video.</p>
      </div>
    </div>
  );
  if (!tl) return null; // TypeScript: ready sudah menjamin tl ada

  // ---- panel sunting mengikuti pilihan di linimasa / strip alat ----
  const insp = (() => {
    if (sel?.k === 'trim') return (
      <div className="ve-insp">
        <div className="ve-lab2"><span>Potongan (awal → akhir)</span><b>{fmtDur(tl.trim.from)} – {fmtDur(tl.trim.to)} · panjang {fmtDur(durSpan)}</b></div>
        <p className="hint">Seret pegangan putih di jalur VIDEO untuk memotong — atau set ke posisi garis tunjuk sekarang:</p>
        <div className="ve-rowi">
          <button type="button" className="ve-btn" onClick={() => withHist((t) => {
            const nv = Math.max(0, Math.min(meta?.duration ?? curT, curT));
            const from = Math.max(0, Math.min(nv, t.trim.to - 1));
            return { ...t, trim: { from, to: t.trim.to } };
          }, 'trim')}>Jadikan awal di sini</button>
          <button type="button" className="ve-btn" onClick={() => withHist((t) => {
            const nv = Math.max(0, Math.min(meta?.duration ?? curT, curT));
            const to = Math.min(meta?.duration ?? nv, Math.max(nv, t.trim.from + 1));
            return { ...t, trim: { from: t.trim.from, to } };
          }, 'trim')}>Jadikan akhir di sini</button>
        </div>
        {/* ==== R117 — PORT OPENREEL: panel klip video ala CapCut ==== */}
        <div className="ve-lab2" style={{ marginTop: 10 }}>
          <span><Gauge size={13} aria-hidden /> Kecepatan</span>
          <b>{(tl.speed ?? 1) === 1 ? 'Normal' : `${tl.speed}x`} · hasil {fmtDur(veditOutSec(tl))}</b>
        </div>
        <div className="ve-spd" role="group" aria-label="Kecepatan klip">
          {VEDIT_SPEEDS.map((s) => (
            <button key={s} type="button" className={`ve-spd-b${(tl.speed ?? 1) === s ? ' on' : ''}`} onClick={() => withHist((t) => ({ ...t, speed: s === 1 ? undefined : s }), 'spd')} aria-pressed={(tl.speed ?? 1) === s}>{s}x</button>
          ))}
        </div>
        <div className="ve-lab2" style={{ marginTop: 8 }}>
          <span><Volume2 size={13} aria-hidden /> Volume suara asli</span>
          <b>{Math.round((tl.vol ?? 1) * 100)}%</b>
        </div>
        <div className="ve-rowi">
          <input type="range" min={0} max={1} step={0.05} value={tl.vol ?? 1} aria-label="Volume suara asli video"
            onChange={(e) => withHist((t) => ({ ...t, vol: +e.currentTarget.value }), 'vol')} style={{ flex: 1, minWidth: 90 }} />
          <button type="button" className="ve-btn" onClick={() => withHist((t) => ({ ...t, vol: undefined }), 'volr')}>Reset</button>
        </div>
        {veditFilterSupported() ? (
          <>
            <div className="ve-lab2" style={{ marginTop: 8 }}>
              <span><Palette size={13} aria-hidden /> Penyesuai warna</span>
              <button type="button" className="ve-btn" onClick={() => withHist((t) => ({ ...t, adjust: undefined }), 'adjr')}>Netralkan</button>
            </div>
            {([['bright', 'Cerah'], ['contrast', 'Kontras'], ['sat', 'Warna']] as const).map(([k, lab]) => (
              <label key={k} className="ve-rowi" style={{ marginTop: 4 }}>
                <span className="ve-t">{lab} {Math.round((tl.adjust?.[k] ?? 0) * 100) > 0 ? `+${Math.round((tl.adjust?.[k] ?? 0) * 100)}` : Math.round((tl.adjust?.[k] ?? 0) * 100)}</span>
                <input type="range" min={-0.5} max={0.5} step={0.05} value={tl.adjust?.[k] ?? 0} aria-label={`Penyesuai ${lab}`}
                  onChange={(e) => withHist((t) => ({ ...t, adjust: { bright: t.adjust?.bright ?? 0, contrast: t.adjust?.contrast ?? 0, sat: t.adjust?.sat ?? 0, [k]: +e.currentTarget.value } }), `adj:${k}`)}
                  style={{ flex: 1, minWidth: 90 }} />
              </label>
            ))}
          </>
        ) : <p className="hint" style={{ marginTop: 6 }}>Penyesuai warna tidak didukung peramban ini — pratinjau & hasil tetap konsisten (tanpa filter).</p>}
      </div>
    );
    if (sel?.k === 'text') {
      const tx = tl.texts.find((x) => x.id === sel.id);
      if (!tx) return null;
      return (
        <div className="ve-insp">
          <input className="ve-inp" value={tx.text} autoFocus aria-label="Isi teks" maxLength={200}
            onChange={(e) => withHist((t) => ({ ...t, texts: t.texts.map((x) => (x.id === tx.id ? { ...x, text: e.currentTarget.value.slice(0, 200) } : x)) }), `text:${tx.id}`)} />
          <div className="ve-rowi" style={{ marginTop: 8 }}>
            <select aria-label="Posisi teks" value={tx.pos} onChange={(e) => withHist((t) => ({ ...t, texts: t.texts.map((x) => (x.id === tx.id ? { ...x, pos: e.currentTarget.value as VeditTextPos } : x)) }), `tpos:${tx.id}`)}>
              {VEDIT_TEXT_POS.map((pp) => <option key={pp} value={pp}>{pp}</option>)}
            </select>
            <input type="color" value={tx.color} aria-label="Warna teks" onChange={(e) => withHist((t) => ({ ...t, texts: t.texts.map((x) => (x.id === tx.id ? { ...x, color: e.currentTarget.value } : x)) }), `tcol:${tx.id}`)} style={{ width: 42, height: 36 }} />
            <input type="range" min={0.03} max={0.14} step={0.005} value={tx.size} aria-label="Ukuran teks"
              onChange={(e) => withHist((t) => ({ ...t, texts: t.texts.map((x) => (x.id === tx.id ? { ...x, size: +e.currentTarget.value } : x)) }), `tsz:${tx.id}`)} style={{ flex: 1, minWidth: 90 }} />
          </div>
          {/* R117 — port "rich text styling" OpenReel: kotak latar teks (ala judul CapCut) */}
          <div className="ve-lab2"><span>Latar teks</span><b>{tx.bg ?? 'tanpa latar'}</b></div>
          <div className="ve-rowi">
            <input type="color" value={tx.bg ?? '#111111'} aria-label="Warna latar teks"
              onChange={(e) => withHist((t) => ({ ...t, texts: t.texts.map((x) => (x.id === tx.id ? { ...x, bg: e.currentTarget.value } : x)) }), `tbg:${tx.id}`)} style={{ width: 42, height: 36 }} />
            <button type="button" className="ve-btn" onClick={() => withHist((t) => ({ ...t, texts: t.texts.map((x) => (x.id === tx.id ? { ...x, bg: undefined } : x)) }), `tbgx:${tx.id}`)}>Tanpa latar</button>
          </div>
          <div className="ve-lab2"><span>Muncul</span><b>{fmtDur(tx.from)} – {fmtDur(tx.to)}</b></div>
          <div className="ve-rowi">
            <button type="button" className="ve-btn" onClick={() => withHist((t) => {
              const len = Math.max(VEDIT_TL_MIN_CLIP, tx.to - tx.from);
              const f = Math.max(0, Math.min(curT, Math.max(0, dur - len)));
              return { ...t, texts: t.texts.map((x) => (x.id === tx.id ? { ...x, from: f, to: Math.min(dur, f + len) } : x)) };
            })}>Pindahkan ke garis tunjuk</button>
            <button type="button" className="ve-btn dng" onClick={() => { withHist((t) => ({ ...t, texts: t.texts.filter((x) => x.id !== tx.id) })); setSel(null); }}><Trash2 size={14} /> Hapus</button>
          </div>
        </div>
      );
    }
    if (sel?.k === 'caption') {
      const cp = tl.captions.find((x) => x.id === sel.id);
      if (!cp) return null;
      return (
        <div className="ve-insp">
          <input className="ve-inp" value={cp.text} autoFocus aria-label="Isi takarir" maxLength={200}
            onChange={(e) => withHist((t) => ({ ...t, captions: t.captions.map((x) => (x.id === cp.id ? { ...x, text: e.currentTarget.value.slice(0, 200) } : x)) }), `cap:${cp.id}`)} />
          <div className="ve-lab2"><span>Muncul</span><b>{fmtDur(cp.from)} – {fmtDur(cp.to)}</b></div>
          <div className="ve-rowi">
            <button type="button" className="ve-btn" onClick={() => withHist((t) => {
              const len = Math.max(VEDIT_TL_MIN_CLIP, cp.to - cp.from);
              const f = Math.max(0, Math.min(curT, Math.max(0, dur - len)));
              return { ...t, captions: t.captions.map((x) => (x.id === cp.id ? { ...x, from: f, to: Math.min(dur, f + len) } : x)) };
            })}>Pindahkan ke garis tunjuk</button>
            <button type="button" className="ve-btn dng" onClick={() => { withHist((t) => ({ ...t, captions: t.captions.filter((x) => x.id !== cp.id) })); setSel(null); }}><Trash2 size={14} /> Hapus</button>
          </div>
        </div>
      );
    }
    if (sel?.k === 'blur') return (
      <div className="ve-insp">
        <p className="hint">Mode BLUR aktif — <b>seret di atas video</b> untuk membuat kotak. Kotak aktif SEPANJANG hasil (privasi anak tidak boleh bolong di detik tertentu).</p>
        {tl.blurs.map((b, i) => (
          <div key={b.id} className="ve-rowi" style={{ marginTop: 6 }}>
            <span className="ve-t">Kotak {i + 1} · x{b.x.toFixed(2)} y{b.y.toFixed(2)} w{b.w.toFixed(2)} h{b.h.toFixed(2)}</span>
            <select aria-label={`Kekuatan blur kotak ${i + 1}`} value={b.strength} onChange={(e) => withHist((t) => ({ ...t, blurs: t.blurs.map((x) => (x.id === b.id ? { ...x, strength: Math.max(VEDIT_BLUR_MIN, Math.min(VEDIT_BLUR_MAX, +e.currentTarget.value)) } : x)) }), `bstr:${b.id}`)}>
              {[4, 8, 16, 32, 64].map((s) => <option key={s} value={s}>Kekuatan {s}</option>)}
            </select>
            <button type="button" className="ve-btn dng" aria-label={`Hapus kotak blur ${i + 1}`} onClick={() => withHist((t) => ({ ...t, blurs: t.blurs.filter((x) => x.id !== b.id) }))}><Trash2 size={14} /></button>
          </div>
        ))}
        {!tl.blurs.length && <p className="hint">Belum ada kotak blur.</p>}
      </div>
    );
    if (sel?.k === 'music') return (
      <div className="ve-insp">
        {tl.music ? (
          <>
            <div className="ve-lab2"><span>Musik latar</span><b>{tl.music.name}</b></div>
            <div className="ve-rowi">
              <span className="ve-t">Volume {Math.round(tl.music.volume * 100)}%</span>
              <input type="range" min={0} max={1} step={0.05} value={tl.music.volume} aria-label="Volume musik"
                onChange={(e) => withHist((t) => t.music ? { ...t, music: { ...t.music, volume: +e.currentTarget.value } } : t, 'mvol')} style={{ flex: 1, minWidth: 90 }} />
            </div>
            <label className="ve-rowi" style={{ marginTop: 6 }}>
              <input type="checkbox" checked={tl.music.duck} onChange={(e) => withHist((t) => t.music ? { ...t, music: { ...t.music, duck: e.currentTarget.checked } } : t, 'mduck')} />
              <span className="ve-t">Kecilkan suara asli video saat musik nyala (duck)</span>
            </label>
            {/* R117 — port "fade in/out" OpenReel */}
            <label className="ve-rowi" style={{ marginTop: 6 }}>
              <input type="checkbox" checked={!!tl.music.fade} onChange={(e) => withHist((t) => t.music ? { ...t, music: { ...t.music, fade: e.currentTarget.checked } } : t, 'mfade')} />
              <span className="ve-t">Pudarkan musik di awal & akhir hasil (fade)</span>
            </label>
            <button type="button" className="ve-btn dng" style={{ marginTop: 8 }} onClick={() => withHist((t) => ({ ...t, music: null }))}><Trash2 size={14} /> Lepas musik</button>
          </>
        ) : audioList === null ? (
          <p className="hint">Memuat daftar audio galeri…</p>
        ) : audioList.length === 0 ? (
          <p className="hint">Belum ada media audio di galeri — rekam/impor audio dulu (alat suara), lalu kembali ke sini.</p>
        ) : (
          <div className="ve-list">
            {audioList.map((a) => (
              <button key={a.id} type="button" className="ve-mus" onClick={() => withHist((t) => ({ ...t, music: { name: a.filename, photoId: a.id, volume: 0.7, duck: true } }))}>
                <Music size={14} /> {a.filename}
              </button>
            ))}
          </div>
        )}
      </div>
    );
    if (sel?.k === 'tanda') return (
      <div className="ve-insp">
        <label className="ve-rowi">
          <input type="checkbox" checked={tl.watermark} onChange={(e) => withHist((t) => ({ ...t, watermark: e.currentTarget.checked }), 'wm')} />
          <span className="ve-t">Tanda air yayasan di pojok kanan-bawah</span>
        </label>
        {tl.watermark && <input className="ve-inp" style={{ marginTop: 8 }} value={tl.watermarkText} aria-label="Teks tanda air" maxLength={60}
          onChange={(e) => withHist((t) => ({ ...t, watermarkText: e.currentTarget.value }), 'wmt')} />}
      </div>
    );
    return null;
  })();

  const TOOLS: ReadonlyArray<{ id: string; Ic: typeof Scissors; lab: string; on: () => void; act: boolean }> = [
    { id: 'potong', Ic: Scissors, lab: 'Potong', on: () => setSel((s) => (s?.k === 'trim' ? null : { k: 'trim' })), act: selIs('trim') },
    { id: 'teks', Ic: Type, lab: 'Teks', on: addText, act: selIs('text') },
    { id: 'takarir', Ic: Captions, lab: 'Takarir', on: addCaption, act: selIs('caption') },
    { id: 'blur', Ic: Droplet, lab: 'Blur', on: () => setSel((s) => (s?.k === 'blur' ? null : { k: 'blur' })), act: selIs('blur') },
    { id: 'musik', Ic: Music, lab: 'Musik', on: () => setSel((s) => (s?.k === 'music' ? null : { k: 'music' })), act: selIs('music') },
    { id: 'tanda', Ic: Stamp, lab: 'Tanda air', on: () => setSel((s) => (s?.k === 'tanda' ? null : { k: 'tanda' })), act: selIs('tanda') },
  ];

  return (
    <div className="ve">
      {head}

      {/* PRATINJAU — video tersembunyi, kanvas = komposit akhir (WYSIWYG).
          R111: chip waktu ala CapCut menempel di atas pratinjau; tombol putar
          pindah ke kolom kiri linimasa (lihat .ve-gut di bawah). */}
      <div className="ve-stage">
        <video ref={videoRef} src={url ?? undefined} playsInline preload="auto" style={{ display: 'none' }}
          onLoadedData={redraw} onSeeked={redraw} />
        <canvas ref={canvasRef} width={pvDims.w} height={pvDims.h} className="ve-cv"
          onPointerDown={pvDown} onPointerMove={pvMove} onPointerUp={pvUp} onPointerCancel={() => { bDragRef.current = null; }} />
        <div className="ve-time" aria-hidden>{fmtDur(curT)}<span className="ve-dim"> / {fmtDur(dur)}</span></div>
        {blurOn && <span className="ve-hint">Seret di atas video untuk membuat kotak blur privasi</span>}
      </div>

      {/* strip alat ala CapCut — tombol BULAT ikon + label (R111) */}
      <nav className="ve-tools" role="toolbar" aria-label="Alat studio">
        {TOOLS.map(({ id, Ic, lab, on, act }) => (
          <button key={id} type="button" className={`ve-tb${act ? ' on' : ''}`} onClick={on} aria-pressed={act}>
            <span className="ve-tb-i" aria-hidden><Ic size={17} /></span>
            <span className="ve-tb-t">{lab}</span>
          </button>
        ))}
      </nav>

      {insp}

      {/* LINIMASA — kolom kiri ala CapCut: tombol PUTAR bulat sejajar jalur
          video + tombol TAMBAH (+) di bawahnya; penggaris + 5 jalur + garis tunjuk.
          R111: dua jari di area ini = cubit-zoom. Klik-ganda penggaris = pas-layar. */}
      <div className="ve-tl">
        <div className="ve-gut">
          <i className="sp" />
          <span className="slot v">
            <button type="button" className="ve-play" onClick={togglePlay} aria-label={playing ? 'Jeda' : 'Putar pratinjau'} title="Putar/jeda (Spasi)">{playing ? <Pause size={17} /> : <Play size={17} />}</button>
          </span>
          <span className="slot t">
            <button type="button" className="ve-add" onClick={() => setQuickOpen(true)} aria-label="Tambah elemen (teks, takarir, musik, blur, tanda air)" title="Tambah elemen"><Plus size={16} /></button>
          </span>
          <span className="slot c" />
          <span className="slot b" />
          <span className="slot m" />
        </div>
        <div className="ve-scroll" ref={scrollerRef}>
          <div className="ve-cnt" style={{ width: `${tlWpx}px` }}>
            <div className="ve-ruler" role="slider" tabIndex={0} aria-label="Posisi pratinjau" aria-valuemin={0} aria-valuemax={dur} aria-valuenow={curT}
              onPointerDown={ruDown} onPointerMove={ruMove} onPointerUp={ruUp} onPointerCancel={ruUp}
              onDoubleClick={() => setPxpsU(0)} title="Seret untuk menyapu — klik ganda: kembalikan skala pas-layar">
              {ticks.map((t) => <div key={t} className="ve-tick" style={{ left: `${t * pxps}px` }}><span>{fmtDur(t)}</span></div>)}
            </div>

            <div className="ve-row v" onClick={() => setSel({ k: 'trim' })}>
              <div className="ve-vdim" style={{ left: 0, width: `${tl.trim.from * pxps}px` }} />
              <div className="ve-vdim" style={{ left: `${tl.trim.to * pxps}px`, width: `${Math.max(0, dur - tl.trim.to) * pxps}px` }} />
              <div className={`ve-vclip${selIs('trim') ? ' sel' : ''}`} style={{ left: `${tl.trim.from * pxps}px`, width: `${Math.max(10, (tl.trim.to - tl.trim.from) * pxps)}px` }}>
                {/* R111: FILMSTRIP ala CapCut — strip terjangkar ke waktu sumber
                    (digeser potongan, bingkai tetap di detiknya; slot kosong = gelap) */}
                {thumbs.length > 0 && (
                  <div className="ve-fstrip" aria-hidden style={{ left: `${-tl.trim.from * pxps}px`, width: `${dur * pxps}px` }}>
                    {thumbs.map((s, k) => (s ? (
                      <img key={k} src={s} alt="" draggable={false}
                        style={{ left: `${(k * dur * pxps) / thumbs.length}px`, width: `${(dur * pxps) / thumbs.length}px` }} />
                    ) : null))}
                  </div>
                )}
                <span className="ve-vt">{fmtDur(tl.trim.from)}</span>
                <button type="button" className="ve-grip" aria-label="Seret awal potongan" title="Awal potongan"
                  onPointerDown={trimDown('from')} onPointerMove={trimMove} onPointerUp={trimUp} onPointerCancel={trimUp}><GripVertical size={14} /></button>
                <button type="button" className="ve-grip" aria-label="Seret akhir potongan" title="Akhir potongan"
                  onPointerDown={trimDown('to')} onPointerMove={trimMove} onPointerUp={trimUp} onPointerCancel={trimUp}><GripVertical size={14} /></button>
                <span className="ve-vt">{fmtDur(tl.trim.to)}</span>
              </div>
            </div>

            <div className="ve-row t">
              {tl.texts.map((tx) => (
                <div key={tx.id} className={`ve-clip tx${selIs('text', tx.id) ? ' sel' : ''}`}
                  style={{ left: `${tx.from * pxps}px`, width: `${Math.max(10, (tx.to - tx.from) * pxps)}px` }}
                  onPointerDown={clipDown('text', tx.id, 'move')} onPointerMove={clipMove} onPointerUp={clipUp} onPointerCancel={clipUp}>
                  <i className="ve-e l" onPointerDown={clipDown('text', tx.id, 'l')} onPointerMove={clipMove} onPointerUp={clipUp} onPointerCancel={clipUp} />
                  <span className="ve-lab"><Type size={10} aria-hidden /> {tx.text || 'Teks'}</span>
                  <i className="ve-e r" onPointerDown={clipDown('text', tx.id, 'r')} onPointerMove={clipMove} onPointerUp={clipUp} onPointerCancel={clipUp} />
                </div>
              ))}
              {!tl.texts.length && <span className="ve-ghost">Jalur teks — alat Teks menambah di garis tunjuk</span>}
            </div>

            <div className="ve-row c">
              {tl.captions.map((cp) => (
                <div key={cp.id} className={`ve-clip cp${selIs('caption', cp.id) ? ' sel' : ''}`}
                  style={{ left: `${cp.from * pxps}px`, width: `${Math.max(10, (cp.to - cp.from) * pxps)}px` }}
                  onPointerDown={clipDown('caption', cp.id, 'move')} onPointerMove={clipMove} onPointerUp={clipUp} onPointerCancel={clipUp}>
                  <i className="ve-e l" onPointerDown={clipDown('caption', cp.id, 'l')} onPointerMove={clipMove} onPointerUp={clipUp} onPointerCancel={clipUp} />
                  <span className="ve-lab"><Captions size={10} aria-hidden /> {cp.text || 'Takarir'}</span>
                  <i className="ve-e r" onPointerDown={clipDown('caption', cp.id, 'r')} onPointerMove={clipMove} onPointerUp={clipUp} onPointerCancel={clipUp} />
                </div>
              ))}
              {!tl.captions.length && <span className="ve-ghost">Jalur takarir — alat Takarir menambah di garis tunjuk</span>}
            </div>

            <div className="ve-row b" onClick={() => setSel({ k: 'blur' })}>
              {tl.blurs.length
                ? tl.blurs.map((b, i) => <span key={b.id} className="ve-bchip">Blur {i + 1} · {b.strength}</span>)
                : <span className="ve-ghost">Kotak blur privasi aktif SEPANJANG hasil — alat Blur, seret di video</span>}
            </div>

            <div className="ve-row m">
              {tl.music ? (
                <div className={`ve-clip mu${selIs('music') ? ' sel' : ''}`}
                  style={{ left: `${tl.trim.from * pxps}px`, width: `${Math.max(12, (tl.trim.to - tl.trim.from) * pxps)}px` }}
                  onClick={() => setSel({ k: 'music' })}>
                  <span className="ve-lab"><Music size={11} aria-hidden /> {tl.music.name}</span>
                </div>
              ) : <span className="ve-ghost">Jalur musik — alat Musik memakai audio galeri anak</span>}
            </div>

            <div className="ve-ph" ref={phRef} aria-hidden><i /></div>
          </div>
        </div>
      </div>

      {/* R111: LEMBAR TAMBAH CEPAT (+) — satu pintu untuk semua jenis elemen */}
      {quickOpen && (
        <div className="ve-quick" onClick={() => setQuickOpen(false)}>
          <div className="ve-quick-in" onClick={(e) => e.stopPropagation()}>
            <div className="ve-sheet-hd">
              <b><Plus size={15} /> Tambah apa?</b>
              <button type="button" className="ve-ib" onClick={() => setQuickOpen(false)} aria-label="Tutup lembar tambah"><X size={16} /></button>
            </div>
            <div className="ve-quick-grid">
              <button type="button" className="ve-qa" onClick={() => { setQuickOpen(false); addText(); }}>
                <span className="ve-qa-i"><Type size={17} /></span><b>Teks</b><span> judul/nama anak di atas video</span>
              </button>
              <button type="button" className="ve-qa" onClick={() => { setQuickOpen(false); addCaption(); }}>
                <span className="ve-qa-i"><Captions size={17} /></span><b>Takarir</b><span> kalimat yang ikut waktu</span>
              </button>
              <button type="button" className="ve-qa" onClick={() => { setQuickOpen(false); setSel({ k: 'music' }); }}>
                <span className="ve-qa-i"><Music size={17} /></span><b>Musik latar</b><span> dari audio galeri anak</span>
              </button>
              <button type="button" className="ve-qa" onClick={() => { setQuickOpen(false); setSel({ k: 'blur' }); }}>
                <span className="ve-qa-i"><Droplet size={17} /></span><b>Blur privasi</b><span> seret kotak di wajah/identitas</span>
              </button>
              <button type="button" className="ve-qa" onClick={() => { setQuickOpen(false); setSel({ k: 'tanda' }); }}>
                <span className="ve-qa-i"><Stamp size={17} /></span><b>Tanda air</b><span> nama yayasan di pojok hasil</span>
              </button>
            </div>
            {overlaysFull && <p className="hint" role="status">Maksimal {VEDIT_MAX_OVERLAYS} overlay gabungan — hapus yang tak perlu dulu.</p>}
            <p className="hint" style={{ marginTop: 8 }}>Elemen muncul di garis tunjuk (posisi waktu sekarang) — geser bloknya di linimasa untuk memindah.</p>
          </div>
        </div>
      )}

      {/* LEMBAR EKSPOR — pilih tempat render (fase 1 HP / fase 2 antrean server) */}
      {expOpen && (
        <div className="ve-sheet" onClick={() => { if (!busy) setExpOpen(false); }}>
          <div className="ve-sheet-in" onClick={(e) => e.stopPropagation()}>
            <div className="ve-sheet-hd">
              <b><Download size={15} /> Ekspor — pilih tempat render</b>
              <button type="button" className="ve-ib" onClick={() => { if (!busy) setExpOpen(false); }} aria-label="Tutup lembar ekspor"><X size={16} /></button>
            </div>
            {guard && !guard.ok && <p className="err-text" role="alert">{guard.error}</p>}
            <div className="ve-tgts">
              <div className="ve-tgt">
                <b><Smartphone size={15} /> Render di HP ini</b>
                {/* R117 — port "quality presets" OpenReel */}
                <div className="ve-lab2"><span>Kualitas hasil</span><b>{EXPORT_PRESETS[expPreset].label}</b></div>
                <div className="ve-spd" role="group" aria-label="Preset kualitas hasil">
                  {(Object.keys(EXPORT_PRESETS) as Array<keyof typeof EXPORT_PRESETS>).map((k) => (
                    <button key={k} type="button" className={`ve-spd-b${expPreset === k ? ' on' : ''}`} onClick={() => setExpPreset(k)} aria-pressed={expPreset === k}>
                      {k === 'auto' ? 'Ikut workspace' : EXPORT_PRESETS[k].label}
                    </button>
                  ))}
                </div>
                <p className="hint">Langsung jadi sekarang, offline pun bisa. Proses ± {fmtDur(veditOutSec(tl))}, layar harus tetap menyala. Hasil: salinan baru _studio (MP4/WebM mengikuti perangkat).</p>
                <button type="button" className="ve-btn pri" disabled={busy || !guard?.ok} onClick={doRenderClient}>
                  {busy ? 'Merender…' : 'Mulai render di perangkat'}
                </button>
                {busy && pct != null && (
                  <>
                    <div className="meter" role="progressbar" aria-valuenow={pct} aria-valuemin={0} aria-valuemax={100} aria-label="Progres render"><div style={{ width: `${pct}%` }} /></div>
                    <p className="hint">{stage} {pct}% — jangan tutup layar ini.</p>
                  </>
                )}
                {busy && <button type="button" className="ve-btn dng" onClick={() => abortRef.current?.abort()}>Batalkan</button>}
                {err && <p className="err-text" role="alert">{err}</p>}
              </div>
              <div className="ve-tgt">
                <b><Server size={15} /> Render di server (antrean)</b>
                <p className="hint">Timeline dikirim ke antrean; node sekolah (ThinkPad / ThinkCentre / PC media) menariknya lewat koneksi keluar saat hidup — HP tidak pernah bicara langsung ke sekolah.</p>
                {nodes === null ? <p className="hint">Memuat daftar node…</p> : (
                  <div className="ve-nodes">
                    {nodes.length === 0 && <p className="hint">Belum ada node terdaftar — job tetap bisa masuk antrean dan diproses begitu node pertama online (fase 2).</p>}
                    {nodes.map((n) => (
                      <span key={n.id} className={`ve-node ${n.online ? 'on' : 'off'}`}>
                        <i className="ve-dot" /> {n.label} · {n.online ? 'online' : 'offline'}
                      </span>
                    ))}
                    {nodes.length > 0 && <p className="hint">{nodesOnline} dari {nodes.length} node online.</p>}
                  </div>
                )}
                {job ? (
                  <div className="ve-job">
                    <p className="hint">Job <b>{job.id.slice(0, 8)}</b> — status: <b>{JOB_LABEL[job.status]}</b>{job.error ? ` — ${job.error}` : ''}</p>
                    {job.status === 'queued' && (
                      <button type="button" className="ve-btn dng" onClick={async () => { try { await api.veditJobCancel(job.id); setJob({ ...job, status: 'cancelled' }); } catch (e) { setJobErr(e instanceof Error ? e.message : 'Gagal membatalkan.'); } }}>Batalkan antrean</button>
                    )}
                    {job.status === 'done' && job.resultPhotoId && <p className="hint">Hasil tersimpan sebagai media baru di galeri.</p>}
                  </div>
                ) : (
                  <button type="button" className="ve-btn" disabled={!guard?.ok} onClick={doEnqueue}>Masukkan ke antrean render server</button>
                )}
                {jobErr && <p className="err-text" role="alert">{jobErr}</p>}
              </div>
            </div>
            <p className="hint" style={{ marginTop: 10 }}>Video asli tidak pernah berubah — hasil selalu SALINAN BARU berakhiran _studio yang ikut antre unggah.</p>
          </div>
        </div>
      )}
    </div>
  );
}

export type { VeditText, VeditTimeline };
R117EOF
echo "   [OK] src/components/VeditStudio.tsx"

mkdir -p "$(dirname "src/lib/photos.ts")"
cat > src/lib/photos.ts <<'R117EOF'
import { uniqueFilename, sanitizeSegment } from '../../shared/filename';
import { canTransition, type PhotoState } from '../../shared/states';
import { validateActivity, validateClass, validateName, validateNameOrEmpty, validateNote, validateExtraNames, nameKey, MAX_PHOTO_BYTES, MAX_VIDEO_BYTES } from '../../shared/validation';
import { deleteBlob, getBlob, putBlob } from './blobstore';
import { emitChange, getDb, getPhoto, listChildren, listPhotos, putChild, putPhoto, putThumb, getThumb, touchThumbUse } from './db';
import { planBulkEdit, type BulkEdit } from './bulk';
import { buildFrameFilename } from './frameName';
import { api } from './api';
import type { PhotoRec } from './types';
import { kick, noteCapture } from './sync';
import { buildZip, type ZipEntry } from './zip';
import { loadDevice } from './settings';
import { blobToFile, shareFiles, type ShareOutcome, type ShareResult } from './share';
import { compressImage, compressVideo, firstFrameBlob, tierSpec } from './compression';
import { heicToJpeg, isHeicFile } from './heic'; // R52: HEIC iPhone → JPEG otomatis (WASM self-hosted)
import { IMPORT_AUDIO_MIMES, normalizeAudioMime } from './audiostudio';
import { autoDownloadBlob, getParallelSaveMode } from './parallelsave'; // R98: simpan paralel (unduh otomatis ke perangkat)

export async function setState(r: PhotoRec, to: PhotoState, patch: Partial<PhotoRec> = {}): Promise<PhotoRec> {
  if (!canTransition(r.state, to)) throw new Error(`Transisi tidak valid: ${r.state} -> ${to}`);
  const next = { ...r, ...patch, state: to };
  await putPhoto(next);
  return next;
}

export async function makeThumb(blob: Blob): Promise<Blob | null> {
  try {
    const bmp = await createImageBitmap(blob);
    const s = 240 / Math.max(bmp.width, bmp.height);
    const c = document.createElement('canvas');
    c.width = Math.max(1, Math.round(bmp.width * s)); c.height = Math.max(1, Math.round(bmp.height * s));
    c.getContext('2d')!.drawImage(bmp, 0, 0, c.width, c.height);
    bmp.close();
    return await new Promise((res) => c.toBlob((b) => res(b), 'image/jpeg', 0.7));
  } catch { return null; }
}

/** Batas ukuran berkas audio yang diimpor (harus sama dengan batas server R20). */
const MAX_AUDIO_IMPORT_BYTES = 50_000_000;

/** Menyimpan hasil jepretan/rekaman sebagai draft lokal. Melempar error bila GAGAL (UI harus jujur). */
export async function saveDraft(accountId: string, blob: Blob, activityName: string, kind: 'photo' | 'video' | 'audio' = 'photo', poster?: Blob): Promise<PhotoRec> {
  const id = crypto.randomUUID();
  const loc = await putBlob(id, blob);
  // R98: SIMPAN PARALEL — bila staf memilih "Internal + unduh otomatis" di
  // Pengaturan, berkas sekalian ter-unduh ke perangkat (a[download], nama
  // ocami-<tgl>-<jenis>.<ext>). Gagal unduh TIDAK boleh mengganggu simpan.
  try { if (getParallelSaveMode() === 'both') void autoDownloadBlob(blob, kind, blob.type).catch(() => { /* unduhan gagal — simpan tetap jalan */ }); } catch { /* diam */ }
  const t = Date.now();
  const dev = loadDevice();
  const rec: PhotoRec = {
    id, accountId, kind, childName: '', className: '', activityName, capturedAt: t, savedAt: t,
    mime: (blob.type || (kind === 'video' ? 'video/webm' : kind === 'audio' ? 'audio/webm' : 'image/jpeg')).split(';')[0],
    size: blob.size, filename: '',
    deviceId: dev.id, deviceLabel: dev.label,
    state: 'needs_review', loc, attempts: 0, nextRetryAt: 0,
  };
  try { await putPhoto(rec); } catch (e) { await deleteBlob(id, loc); throw e; }
  noteCapture(); // R86: tunda unggah otomatis 12 dtk — pratinjau kamera stabil dulu
  if (kind === 'video') {
    if (poster) await putThumb(id, poster).catch(() => {});
  } else if (kind === 'audio') {
    // Rilis 20: audio tidak punya thumbnail — sengaja dilewati.
  } else {
    const th = await makeThumb(blob);
    if (th) await putThumb(id, th).catch(() => {});
  }
  return rec;
}

/** R102 INSTAN-JEPRET: ganti isi draf dengan versi TAJAM (frame pratinjau →
 *  still sensor penuh). Dipanggil photoupgrade dari belakang layar; putPhoto
 *  → emitChange membuat layar yang sedang terbuka (ulas/galeri) menyegarkan
 *  sendiri. DILEWATI bila rekaman sedang/telah terkirim — tak boleh menarik
 *  karpet di tengah unggahan. Galat melempar → pemanggil menelan (draf tetap). */
export async function upgradeDraft(id: string, blob: Blob): Promise<PhotoRec | null> {
  const r = await getPhoto(id);
  if (!r) return null;
  if (r.state === 'uploading' || r.state === 'synced' || r.state === 'delete_pending') return r;
  const loc = await putBlob(id, blob);
  const th = await makeThumb(blob);
  const next: PhotoRec = { ...r, size: blob.size, mime: (blob.type || r.mime).split(';')[0], loc };
  await putPhoto(next);
  if (th) await putThumb(id, th).catch(() => {});
  return next;
}

export interface Meta { childName: string; className: string; activityName: string; note?: string; extraNames?: string[] } // R47: foto bersama

export function checkMeta(m: Meta, nameRequired = true): { ok: true; v: Meta } | { ok: false; error: string } {
  const n = nameRequired ? validateName(m.childName) : validateNameOrEmpty(m.childName);
  if (!n.ok) return n;
  const k = validateClass(m.className); if (!k.ok) return k;
  const a = validateActivity(m.activityName); if (!a.ok) return a;
  const nt = validateNote(m.note); if (!nt.ok) return nt;
  const ex = validateExtraNames(m.extraNames, n.value); if (!ex.ok) return ex; // R47
  return { ok: true, v: { childName: n.value, className: k.value, activityName: a.value, note: nt.value, extraNames: ex.value } };
}

async function rememberChild(accountId: string, name: string, className: string) {
  if (!name) return;
  const key = nameKey(name);
  const existing = (await listChildren(accountId)).find((c) => nameKey(c.name) === key);
  const t = Date.now();
  await putChild(existing
    ? { ...existing, name, className: className || existing.className, lastUsedAt: t }
    : { id: crypto.randomUUID(), accountId, name, className, createdAt: t, lastUsedAt: t });
}

/** R47: semua anak dalam foto ikut tercatat di daftar (foto bersama). */
async function rememberChildren(accountId: string, v: Meta) {
  await rememberChild(accountId, v.childName, v.className);
  for (const extra of v.extraNames ?? []) await rememberChild(accountId, extra, '');
}

/** R47: nama file dari meta lengkap (nama utama + tambahan). */
function metaFilename(r: PhotoRec, v: Meta, taken: string[]): string {
  const fileChild = v.childName || r.activityName || 'Dokumentasi';
  return uniqueFilename({ capturedAt: r.capturedAt, offsetMin: new Date(r.capturedAt).getTimezoneOffset(), childName: fileChild, className: v.className, mime: r.mime, extraNames: v.extraNames }, taken);
}

export async function finalizeDraft(id: string, m: Meta, nameRequired = true): Promise<PhotoRec> {
  const r = await getPhoto(id);
  if (!r) throw new Error('Foto tidak ditemukan.');
  const c = checkMeta(m, nameRequired);
  if (!c.ok) throw new Error(c.error);
  const taken = (await listPhotos(r.accountId)).filter((p) => p.id !== id).map((p) => p.filename);
  const filename = metaFilename(r, c.v, taken);
  await rememberChildren(r.accountId, c.v);
  const next = await setState(r, 'ready_to_upload', { ...c.v, filename, savedAt: Date.now(), attempts: 0, nextRetryAt: 0 });
  kick();
  return next;
}

export async function updateMeta(id: string, m: Meta, nameRequired = true): Promise<PhotoRec> {
  const r = await getPhoto(id);
  if (!r) throw new Error('Foto tidak ditemukan.');
  const c = checkMeta(m, nameRequired);
  if (!c.ok) throw new Error(c.error);
  const taken = (await listPhotos(r.accountId)).filter((p) => p.id !== id).map((p) => p.filename);
  const filename = metaFilename(r, c.v, taken);
  await rememberChildren(r.accountId, c.v);
  const next = { ...r, ...c.v, filename, metaDirty: r.state === 'synced' ? true : r.metaDirty };
  await putPhoto(next);
  if (next.metaDirty) kick();
  return next;
}

// ---- R50: bintang favorit (sinkron cloud) + anti-dobel ----

/** R50: bintang favorit — balik nilai starred. Foto yang sudah tersinkron
 *  ditandai metaDirty sehingga mesin sinkron mengirim PATCH (kolom
 *  photos.starred) dan perangkat lain menerimanya lewat feed. Foto yang
 *  masih antre membawa nilainya saat selesai unggah (PATCH susulan). */
export async function toggleStar(id: string): Promise<PhotoRec | null> {
  const r = await getPhoto(id);
  if (!r) return null;
  const next: PhotoRec = { ...r, starred: (r.starred ?? 0) ? 0 : 1, metaDirty: r.state === 'synced' ? true : r.metaDirty };
  await putPhoto(next);
  if (next.metaDirty) kick();
  return next;
}

/** R50: bintang/batal bintang banyak (mode Pilih). Mengembalikan jumlah yang
 *  benar-benar berubah (yang sudah sesuai tidak dihitung, hemat tulis). */
export async function bulkStar(accountId: string, ids: string[], on: boolean): Promise<number> {
  let n = 0;
  for (const id of ids) {
    const r = await getPhoto(id);
    if (!r || r.accountId !== accountId) continue;
    if ((r.starred ?? 0) === (on ? 1 : 0)) continue;
    const next: PhotoRec = { ...r, starred: on ? 1 : 0, metaDirty: r.state === 'synced' ? true : r.metaDirty };
    await putPhoto(next);
    n++;
  }
  if (n) kick();
  return n;
}

// ---- R90: sampah foto (soft delete, sinkron cloud) ----

/** R90: masukkan/keluarkan foto dari sampah. Persis pola toggleStar R50:
 *  foto tersinkron ditandai metaDirty -> mesin sinkron mengirim PATCH
 *  (kolom photos.archived) dan perangkat lain menerima lewat feed
 *  (trigger photos_upd menulis photo_changes otomatis). Item di sampah
 *  TIDAK dihapus: berkas cloud, thumbnail, dan kuota tetap utuh; galeri
 *  utama menyembunyikannya, tampilan Sampah menampilkannya. Hapus
 *  permanen tetap lewat removePhoto (DELETE). Foto yang masih antre
 *  mengikuti nilai ini saat menjadi synced (PATCH susulan). */
export async function setArchived(id: string, on: boolean): Promise<PhotoRec | null> {
  const r = await getPhoto(id);
  if (!r) return null;
  const next: PhotoRec = { ...r, archived: on ? 1 : 0, metaDirty: r.state === 'synced' ? true : r.metaDirty };
  await putPhoto(next);
  if (next.metaDirty) kick();
  return next;
}

/** R90: sampah/pulihkan banyak (mode Pilih). Mengembalikan jumlah yang
 *  benar-benar berubah (pola bulkStar R50). */
export async function bulkArchive(accountId: string, ids: string[], on: boolean): Promise<number> {
  let n = 0;
  for (const id of ids) {
    const r = await getPhoto(id);
    if (!r || r.accountId !== accountId) continue;
    if ((r.archived ?? 0) === (on ? 1 : 0)) continue;
    const next: PhotoRec = { ...r, archived: on ? 1 : 0, metaDirty: r.state === 'synced' ? true : r.metaDirty };
    await putPhoto(next);
    n++;
  }
  if (n) kick();
  return n;
}

/** R50: keputusan anti-dobel untuk foto yang ditahan (dupHold).
 *  send=true  -> "Tetap kirim"  : dupOk=true, antre unggah lanjut.
 *  send=false -> "Lewati"        : uploadSkip=true — foto TETAP AMAN di
 *                perangkat, hanya tidak diunggah ke cloud (bisa dikirim
 *                nanti lewat tombol "Kirim juga ke cloud" di Detail). */
export async function resolveDup(id: string, send: boolean): Promise<PhotoRec | null> {
  const r = await getPhoto(id);
  if (!r || !r.dupHold) return null;
  const next: PhotoRec = send ? { ...r, dupHold: false, dupOk: true } : { ...r, dupHold: false, uploadSkip: true };
  await putPhoto(next);
  if (send) kick();
  return next;
}

/** R50: batalkan "Lewati" — kirim juga ke cloud (dupOk mencegah pemeriksaan
 *  ulang menahan foto yang sudah diputuskan staf). */
export async function unskipUpload(id: string): Promise<PhotoRec | null> {
  const r = await getPhoto(id);
  if (!r || !r.uploadSkip) return null;
  const next: PhotoRec = { ...r, uploadSkip: false, dupOk: true };
  await putPhoto(next);
  kick();
  return next;
}

// ---- Aksi massal ----

export async function bulkEditMeta(accountId: string, ids: string[], edit: BulkEdit): Promise<{ changed: number; skipped: number }> {
  const all = await listPhotos(accountId);
  const { changes, skipped } = planBulkEdit(all, new Set(ids), edit);
  for (const ch of changes) {
    const p = all.find((x) => x.id === ch.id);
    if (!p) continue;
    await putPhoto({ ...p, className: ch.className, activityName: ch.activityName, filename: ch.filename, metaDirty: ch.metaDirty });
  }
  if (changes.some((c) => c.metaDirty)) kick();
  return { changed: changes.length, skipped: skipped.length };
}

export async function bulkRemove(accountId: string, ids: string[]): Promise<{ removed: number; skipped: number }> {
  let removed = 0, skipped = 0;
  for (const id of ids) {
    try { await removePhoto(id); removed++; } catch { skipped++; }
  }
  kick();
  return { removed, skipped };
}

export async function discardDraft(id: string) {
  const r = await getPhoto(id);
  if (!r || r.state !== 'needs_review') return;
  await deleteBlob(id, r.loc);
  await (await getDb()).delete('photos', id);
  emitChange();
}

export async function removePhoto(id: string) {
  const r = await getPhoto(id);
  if (!r) return;
  if (r.state === 'synced') { await setState(r, 'delete_pending'); kick(); return; }
  if (r.state === 'uploading') throw new Error('Sedang diunggah. Coba lagi sebentar lagi.');
  await deleteBlob(id, r.loc);
  await (await getDb()).delete('photos', id);
  emitChange();
}

export async function downloadFull(r: PhotoRec): Promise<Blob | null> {
  const local = await getBlob(r.id, r.loc);
  if (local) return local;
  if (r.state !== 'synced') return null;
  const blob = await api.fetchContent(r.id);
  const loc = await putBlob(r.id, blob);
  const cur = await getPhoto(r.id);
  if (cur && cur.state === 'synced') await putPhoto({ ...cur, loc });
  return blob;
}

// ---- Ekspor frame video → foto ----

export async function exportVideoFrame(src: PhotoRec, atTime: number, videoEl?: HTMLVideoElement | null): Promise<PhotoRec> {
  let ownUrl: string | null = null;
  try {
    let v: HTMLVideoElement;
    if (videoEl && videoEl.readyState >= 2) {
      v = videoEl;
    } else {
      const local = await getBlob(src.id, src.loc).catch(() => null);
      const full = local ?? (src.state === 'synced' ? await api.fetchContent(src.id) : null);
      if (!full) throw new Error('Video tidak tersedia. Periksa koneksi lalu coba lagi.');
      const el = document.createElement('video');
      ownUrl = URL.createObjectURL(full);
      el.src = ownUrl; el.muted = true; el.playsInline = true; el.preload = 'auto';
      await new Promise<void>((res, rej) => {
        const to = setTimeout(() => rej(new Error('Video terlalu lama dibaca.')), 30_000);
        el.onloadeddata = () => { clearTimeout(to); res(); };
        el.onerror = () => { clearTimeout(to); rej(new Error('Video tidak dapat dibaca.')); };
      });
      v = el;
    }
    const dur = v.duration;
    const t = Number.isFinite(dur) ? Math.max(0, Math.min(atTime || 0, Math.max(0, dur - 0.05))) : Math.max(0, atTime || 0);
    if (t > 0 && Math.abs(v.currentTime - t) > 0.01) {
      await new Promise<void>((res) => {
        let done = false;
        const fin = () => { if (done) return; done = true; v.removeEventListener('seeked', fin); res(); };
        v.addEventListener('seeked', fin);
        v.currentTime = t;
        setTimeout(fin, 1500);
      });
    }
    if (!v.videoWidth || !v.videoHeight) throw new Error('Frame video tidak dapat dibaca.');
    const c = document.createElement('canvas');
    c.width = v.videoWidth; c.height = v.videoHeight;
    c.getContext('2d')!.drawImage(v, 0, 0);
    const jpeg = await new Promise<Blob | null>((res) => c.toBlob(res, 'image/jpeg', tierSpec().jpegQ));
    if (!jpeg) throw new Error('Gagal mengubah frame menjadi gambar.');

    const id = crypto.randomUUID();
    const loc = await putBlob(id, jpeg);
    const taken = (await listPhotos(src.accountId)).map((p) => p.filename);
    const filename = buildFrameFilename({
      capturedAt: src.capturedAt,
      offsetMin: new Date(src.capturedAt).getTimezoneOffset(),
      childName: src.childName || src.activityName || 'Dokumentasi',
      className: src.className,
    }, taken);
    const rec: PhotoRec = {
      id, accountId: src.accountId, kind: 'photo',
      childName: src.childName, className: src.className, activityName: src.activityName, note: src.note ?? '',
      capturedAt: src.capturedAt, savedAt: Date.now(),
      mime: 'image/jpeg', size: jpeg.size, filename,
      deviceId: src.deviceId, deviceLabel: src.deviceLabel,
      state: 'ready_to_upload', loc, attempts: 0, nextRetryAt: 0,
    };
    try { await putPhoto(rec); } catch (e) { await deleteBlob(id, loc); throw e; }
    const th = await makeThumb(jpeg);
    if (th) await putThumb(id, th).catch(() => {});
    kick();
    return rec;
  } finally {
    if (ownUrl) setTimeout(() => URL.revokeObjectURL(ownUrl!), 5000);
  }
}

// ---- Thumbnail ----
const inflight = new Map<string, Promise<Blob | null>>();
let active = 0;
const waiters: Array<() => void> = [];
async function slot() { if (active >= 4) await new Promise<void>((r) => waiters.push(r)); active++; }
function free() { active--; waiters.shift()?.(); }
export function ensureThumb(id: string, allowFull = false): Promise<Blob | null> {
  let p = inflight.get(id);
  if (!p) {
    p = (async () => {
      const have = await getThumb(id);
      if (have) { touchThumbUse(id).catch(() => {}); return have; }
      const rec = await getPhoto(id).catch(() => null);
      // Rilis 20: hanya FOTO yang digurat jadi thumbnail — video pakai poster, audio tidak punya.
      if (rec && rec.loc !== 'none' && rec.kind === 'photo') {
        const fb = await getBlob(rec.id, rec.loc).catch(() => null);
        const t2 = fb ? await makeThumb(fb) : null;
        if (t2) { await putThumb(id, t2).catch(() => {}); touchThumbUse(id).catch(() => {}); return t2; }
      }
      if (!navigator.onLine) return null;
      await slot();
      try {
        let b = await api.fetchThumb(id);
        if (!b && allowFull && rec && rec.kind === 'photo') {
          const full = await api.fetchContent(id).catch(() => null);
          b = full ? await makeThumb(full) : null;
          if (b) api.putThumb(id, b).catch(() => {});
        }
        if (b) { await putThumb(id, b).catch(() => {}); touchThumbUse(id).catch(() => {}); }
        return b;
      } finally { free(); }
    })().finally(() => inflight.delete(id));
    inflight.set(id, p);
  }
  return p;
}

// ---- Tembolok ekspor (RAM, 10 menit) ----
// Supaya tombol Bagikan yang ditekan ulang tidak menunggu unduhan lagi:
// browser hanya memberi ±5 detik sejak klik sampai panel berbagi terbuka.
const exportCache = new Map<string, { blob: Blob; at: number }>();
const EXPORT_TTL = 10 * 60_000;
const EXPORT_MAX_BYTES = 150_000_000;
function cacheGet(id: string): Blob | null {
  const e = exportCache.get(id);
  if (!e) return null;
  if (Date.now() - e.at > EXPORT_TTL) { exportCache.delete(id); return null; }
  return e.blob;
}
function cachePut(id: string, blob: Blob) {
  exportCache.set(id, { blob, at: Date.now() });
  let total = 0;
  for (const e of exportCache.values()) total += e.blob.size;
  while (total > EXPORT_MAX_BYTES && exportCache.size > 1) {
    const oldest = [...exportCache.entries()].sort((a, b) => a[1].at - b[1].at)[0];
    if (!oldest) break;
    total -= oldest[1].blob.size;
    exportCache.delete(oldest[0]);
  }
}

export async function blobForExport(r: PhotoRec): Promise<Blob | null> { // R93: diekspor — Quick Look galeri memuat ASLI agar pratinjau tajam
  const c = cacheGet(r.id);
  if (c) return c;
  const local = await getBlob(r.id, r.loc);
  if (local) { cachePut(r.id, local); return local; }
  if (r.state === 'synced') {
    const b = await api.fetchContent(r.id).catch(() => null);
    if (b) cachePut(r.id, b);
    return b;
  }
  return null;
}

/** Siapkan berkas di latar belakang (dipanggil saat detail dibuka) — agar menekan
 *  "Bagikan" terjadi seketika dan izin 5 detik browser tidak hangus.
 *  Berkas besar (>25 MB, video) sengaja tidak di-prefetch demi RAM HP. */
export function prefetchExportBlob(r: PhotoRec) {
  if (r.size > 25_000_000) return;
  void blobForExport(r).catch(() => {});
}

export async function exportPhoto(r: PhotoRec): Promise<boolean> {
  const blob = await blobForExport(r).catch(() => null);
  if (!blob) return false;
  const url = URL.createObjectURL(blob);
  const a = document.createElement('a');
  a.href = url; a.download = r.filename || `draft_${r.id}.webm`;
  document.body.appendChild(a); a.click(); a.remove();
  setTimeout(() => URL.revokeObjectURL(url), 10_000);
  return true;
}

// ---- Bagikan (Web Share → WhatsApp dsb.) ----

const extFor = (r: PhotoRec) => (r.mime === 'video/webm' ? 'webm' : r.mime === 'video/mp4' ? 'mp4' : r.mime === 'image/png' ? 'png'
  : r.mime === 'audio/wav' || r.mime === 'audio/x-wav' ? 'wav' : r.mime === 'audio/webm' ? 'webm' : r.mime === 'audio/mp4' ? 'm4a'
    : r.mime === 'audio/mpeg' || r.mime === 'audio/mp3' ? 'mp3' : r.mime === 'audio/ogg' || r.mime === 'audio/x-ogg' ? 'ogg' : 'jpg');

/** Bagikan SATU foto/video (berkas asli + label MIME dari catatan kita) ke aplikasi lain. */
export async function sharePhoto(r: PhotoRec): Promise<ShareOutcome> {
  const blob = await blobForExport(r).catch(() => null);
  if (!blob) return { result: 'failed', error: 'no-blob' };
  const file = blobToFile(blob, r.filename || `media_${r.id}.${extFor(r)}`, r.mime);
  return shareFiles([file]);
}

/** Bagikan banyak foto/video sekaligus (maks 10 berkas). */
export async function shareSelected(recs: PhotoRec[]): Promise<{ ok: number; failed: number; outcome: ShareOutcome }> {
  const list = recs.slice(0, 10);
  const files: File[] = [];
  let failed = 0;
  for (const r of list) {
    const blob = await blobForExport(r).catch(() => null);
    if (blob) files.push(blobToFile(blob, r.filename || `media_${r.id}.${extFor(r)}`, r.mime));
    else failed++;
  }
  if (!files.length) return { ok: 0, failed, outcome: { result: 'failed', error: 'no-blob' } };
  const outcome = await shareFiles(files);
  if (outcome.result !== 'shared') return { ok: 0, failed: failed + files.length, outcome };
  return { ok: files.length, failed, outcome };
}

export async function clearSyncedLocal(accountId: string): Promise<number> {
  let n = 0;
  for (const p of await listPhotos(accountId)) {
    if (p.state !== 'synced' || p.loc === 'none' || p.metaDirty) continue;
    await deleteBlob(p.id, p.loc, true);
    await putPhoto({ ...p, loc: 'none' });
    n++;
  }
  return n;
}

function saveBlob(blob: Blob, name: string) {
  const url = URL.createObjectURL(blob);
  const a = document.createElement('a');
  a.href = url; a.download = name;
  document.body.appendChild(a); a.click(); a.remove();
  setTimeout(() => URL.revokeObjectURL(url), 30_000);
}

// ---- CSV manifest ----
function csvField(v: string | number): string {
  const s = String(v ?? '');
  return /[",\n;]/.test(s) ? '"' + s.replace(/"/g, '""') + '"' : s;
}
function manifestCsv(items: PhotoRec[]): Blob {
  const head = ['nama_file', 'jenis', 'nama_anak', 'kelas', 'project', 'catatan', 'waktu_ambil', 'perangkat', 'status', 'ukuran_bytes'];
  const lines = [head.join(',')];
  for (const p of items) {
    lines.push([p.filename, p.kind, p.childName, p.className, p.activityName, p.note ?? '', new Date(p.capturedAt).toLocaleString('id-ID'),
      p.deviceLabel || p.deviceId.slice(0, 8), p.state, p.size].map(csvField).join(','));
  }
  return new Blob(['\uFEFF' + lines.join('\r\n')], { type: 'text/csv;charset=utf-8' });
}

export interface ExportOpts {
  project?: string;
  folders?: boolean;
  where?: (p: PhotoRec) => boolean;
  /** 'share' = kirim ZIP lewat panel berbagi (WhatsApp dsb.); 'download' (bawaan) = unduh berkas. */
  deliver?: 'download' | 'share';
}

/** Ekspor sebagai ZIP + CSV manifest, 40 item per berkas. Termasuk yang hanya ada di cloud.
 *  deliver:'share' — ZIP yang terkumpul (maks 4 berkas / 200 MB) dibagikan sekali;
 *  sisanya otomatis diunduh sebagai cadangan. */
export async function exportAllZip(accountId: string, onProgress: (done: number, total: number) => void, opts: ExportOpts = {}): Promise<{ ok: number; failed: number; share?: ShareResult }> {
  let list = (await listPhotos(accountId)).filter((p) => p.state !== 'delete_pending' && p.filename);
  if (opts.project !== undefined) list = list.filter((p) => p.activityName === opts.project);
  if (opts.where) list = list.filter(opts.where);
  list = list.reverse();
  const stamp = new Date().toISOString().slice(0, 10).replace(/-/g, '');
  const base = opts.project === undefined
    ? `sekolah-lens_${stamp}`
    : `sekolah-lens_${sanitizeSegment(opts.project || 'tanpa-project', 40)}_${stamp}`;
  const BATCH = 40;
  const wantShare = opts.deliver === 'share';
  const zips: File[] = [];
  let zipBytes = 0;
  let ok = 0, failed = 0;
  for (let i = 0; i < list.length; i += BATCH) {
    const part = list.slice(i, i + BATCH);
    const entries: ZipEntry[] = [];
    for (const p of part) {
      const blob = await blobForExport(p).catch(() => null);
      if (blob) {
        const folder = opts.folders ? `${sanitizeSegment(p.className || 'Tanpa_Kelas', 12, 'Tanpa_Kelas')}/` : '';
        entries.push({ name: `${folder}${p.filename}`, data: blob, mtime: p.capturedAt });
        ok++;
      } else failed++;
      onProgress(ok + failed, list.length);
    }
    if (entries.length) {
      const zipBlob = await buildZip([...entries, { name: 'daftar-foto.csv', data: manifestCsv(part), mtime: Date.now() }]);
      const zipName = `${base}_bagian${Math.floor(i / BATCH) + 1}.zip`;
      if (wantShare && zips.length < 4 && zipBytes + zipBlob.size <= 200_000_000) {
        zips.push(blobToFile(zipBlob, zipName, 'application/zip'));
        zipBytes += zipBlob.size;
      } else {
        saveBlob(zipBlob, zipName);
      }
      await new Promise((r) => setTimeout(r, 800));
    }
  }
  if (zips.length) {
    const out = await shareFiles(zips);
    if (out.result !== 'shared' && out.result !== 'cancelled') {
      for (const f of zips) saveBlob(f, f.name); // gagal/tak didukung → unduh agar data tetap sampai
    }
    return { ok, failed, share: out.result };
  }
  return { ok, failed };
}

// ==== R117 — UNDUH BANYAK TANPA ZIP (permintaan staf 2026-12-09) ==============
// Staf ingin memakai foto/video/audio di editor PIHAK KETIGA (CapCut, VN,
// InShot, dsb.): berkas harus ADA di galeri perangkat SATU PER SATU — ZIP
// justru menambah langkah ekstrak. Dua jalur, keduanya tanpa ZIP:
//   1) File System Access API (Chrome/Edge/Android): staf memilih SATU folder
//      → semua berkas ditulis langsung TANPA prompt berulang (izin sekali).
//   2) Fallback universal: unduhan anchor beruntun — peramban meminta izin
//      "izinkan situs mengunduh beberapa berkas" SEKALI (edukasi ditampilkan
//      di lembar pilih cara sebelum tombol ditekan, persis permintaan staf).

/** Apakah peramban mendukung pemilih folder (File System Access)? */
export function bulkSaveSupported(): boolean {
  return typeof (window as unknown as { showDirectoryPicker?: unknown }).showDirectoryPicker === 'function';
}

/** Nama unik: bila sudah terpakai → akhiran _2, _3, … sebelum ekstensi. */
export function uniqueExportName(used: Set<string>, name: string): string {
  if (!used.has(name.toLowerCase())) { used.add(name.toLowerCase()); return name; }
  const dot = name.lastIndexOf('.');
  const ext = dot > 0 ? name.slice(dot) : '';
  const base = dot > 0 ? name.slice(0, dot) : name;
  for (let i = 2; ; i++) {
    const c = `${base}_${i}${ext}`;
    if (!used.has(c.toLowerCase())) { used.add(c.toLowerCase()); return c; }
  }
}

/** Handle folder minimal (tanpa menggantung tipe DOM yang belum seragam). */
export interface ExportDirHandle {
  getFileHandle(name: string, opts?: { create?: boolean }): Promise<{
    createWritable(): Promise<{ write(b: Blob): Promise<void>; close(): Promise<void> }>;
  }>;
}

/** Minta staf memilih folder tujuan — null bila dibatalkan / tak didukung. */
export async function pickExportDir(): Promise<ExportDirHandle | null> {
  const w = window as unknown as { showDirectoryPicker?: (o?: { id?: string; mode?: string }) => Promise<ExportDirHandle> };
  if (typeof w.showDirectoryPicker !== 'function') return null;
  try { return await w.showDirectoryPicker({ id: 'ocami-export', mode: 'readwrite' }); }
  catch { return null; } // staf menekan batal — bukan error
}

/** Unduh daftar media SATU PER SATU (tanpa ZIP).
 *  dirHandle diberikan → tulis langsung ke folder pilihan (satu izin semua
 *  berkas). Tanpa dirHandle → unduhan anchor beruntun (jarak 350 ms supaya
 *  peramban sempat mengantre & meminta izin multi-unduhannya). */
export async function exportSelectedFiles(
  recs: PhotoRec[],
  onProgress: (done: number, total: number) => void,
  opts: { dirHandle?: ExportDirHandle | null } = {},
): Promise<{ ok: number; failed: number; mode: 'folder' | 'unduhan' }> {
  const used = new Set<string>();
  let ok = 0, failed = 0;
  for (let i = 0; i < recs.length; i++) {
    const r = recs[i];
    try {
      const blob = await blobForExport(r);
      if (!blob) throw new Error('blob');
      const name = uniqueExportName(used, r.filename || `media_${r.id}.jpg`);
      if (opts.dirHandle) {
        const fh = await opts.dirHandle.getFileHandle(name, { create: true });
        const wr = await fh.createWritable();
        await wr.write(blob);
        await wr.close();
      } else {
        saveBlob(blob, name);
        await new Promise<void>((res) => setTimeout(res, 350)); // beri napas peramban mengantre unduhan
      }
      ok++;
    } catch { failed++; }
    onProgress(i + 1, recs.length);
  }
  return { ok, failed, mode: opts.dirHandle ? 'folder' : 'unduhan' };
}

/** Impor berkas dari luar (WhatsApp/galeri) → diproses seperti hasil kamera:
 *  foto dikompres di perangkat sesuai tingkat workspace (EXIF hilang), video opsional dikompres ulang,
 *  audio disimpan apa adanya (Rilis 20 — tanpa kompresi, mime dinormalisasi). */
export async function importMediaFile(
  accountId: string, file: File, activityName: string,
  opts: { compressVideo: boolean; onProgress?: (pct: number, label: string) => void },
): Promise<{ rec: PhotoRec; notes: string[] }> {
  const notes: string[] = [];
  const isImage = file.type.startsWith('image/');
  const isVideo = file.type.startsWith('video/');
  const isAudio = file.type.startsWith('audio/');
  if (!isImage && !isVideo && !isAudio) throw new Error('Hanya foto, video, dan audio yang dapat diimpor.');
  if (isImage && file.size > 40_000_000) throw new Error('Foto terlalu besar (maks 40 MB sebelum diproses).');
  if (isVideo && file.size > MAX_VIDEO_BYTES) throw new Error(`Video terlalu besar (maks ${Math.floor(MAX_VIDEO_BYTES / 1e6)} MB).`);
  if (isAudio) {
    const mime = normalizeAudioMime(file.type);
    if (!IMPORT_AUDIO_MIMES.includes(mime)) {
      throw new Error(`Format audio "${mime || 'tidak dikenal'}" belum didukung — gunakan WAV, MP3, M4A/MP4, OGG, atau WebM.`);
    }
    if (file.size > MAX_AUDIO_IMPORT_BYTES) throw new Error(`Audio terlalu besar (maks ${Math.floor(MAX_AUDIO_IMPORT_BYTES / 1e6)} MB).`);
    opts.onProgress?.(60, 'menyimpan audio');
    const blob = new Blob([file], { type: mime }); // normalisasi mime agar cocok dengan server
    notes.push('Audio disimpan tanpa kompresi.');
    opts.onProgress?.(95, 'menyimpan');
    const rec = await saveDraft(accountId, blob, activityName, 'audio');
    return { rec, notes };
  }
  if (isImage) {
    let img: Blob = file;
    // R52: HEIC (iPhone) tidak terbaca createImageBitmap di Android/Chrome —
    // ubah dulu jadi JPEG di perangkat (dekode natif bila bisa, kalau tidak
    // pengubah WASM self-hosted /heic/libheif-bundle.mjs ±1,5 MB sekali muat).
    if (await isHeicFile(file)) {
      opts.onProgress?.(8, 'mengubah HEIC');
      try {
        img = await heicToJpeg(file, 0.95, (s) => opts.onProgress?.(8, s));
        notes.push('Foto HEIC iPhone diubah otomatis menjadi JPEG di perangkat ini (pengubah diunduh sekali, foto tidak dikirim ke mana pun).');
      } catch (e: any) {
        throw new Error(`Gagal membaca foto HEIC: ${e?.message ?? 'tidak diketahui'} — coba ubah ke JPG di aplikasi Kamera/iPhone, atau kirim lewat WhatsApp (otomatis jadi JPEG).`);
      }
    }
    opts.onProgress?.(20, 'memproses foto');
    const blob = await compressImage(img);
    if (blob.size > MAX_PHOTO_BYTES) throw new Error('Foto tetap lebih dari 25 MB setelah diproses — gunakan berkas lebih kecil.');
    opts.onProgress?.(80, 'menyimpan');
    const rec = await saveDraft(accountId, blob, activityName);
    return { rec, notes };
  }
  let blob: Blob = file;
  if (opts.compressVideo) {
    const r = await compressVideo(file, (p) => opts.onProgress?.(p, `mengompres video ${p}%`));
    blob = r.blob;
    if (!r.audioKept) notes.push('Audio tidak dapat ikut dikompres (kebijakan browser) — video tersimpan tanpa suara.');
  } else {
    notes.push('Video disimpan tanpa kompresi.');
  }
  if (blob.size > MAX_VIDEO_BYTES) throw new Error(`Video tetap lebih dari ${Math.floor(MAX_VIDEO_BYTES / 1e6)} MB setelah diproses.`);
  const poster = await firstFrameBlob(blob);
  opts.onProgress?.(95, 'menyimpan');
  const rec = await saveDraft(accountId, blob, activityName, 'video', poster ?? undefined);
  return { rec, notes };
}
R117EOF
echo "   [OK] src/lib/photos.ts"

mkdir -p "$(dirname "src/screens/GalleryScreen.tsx")"
cat > src/screens/GalleryScreen.tsx <<'R117EOF'
import { lazy, Suspense, useDeferredValue, useEffect, useLayoutEffect, useMemo, useRef, useState, useSyncExternalStore, type ReactNode } from 'react';
import { AlertTriangle, Archive, ArrowDownUp, Camera, CheckCheck, CheckSquare, ChevronLeft, ChevronRight, Clapperboard, ClipboardPaste, Cloud, CloudOff, Copy, Crop, Download, ExternalLink, Eye, FileText, FileVideo, Folder, FolderInput, FolderKanban, FolderPlus, Grip, HardDrive, Info, LayoutGrid, List, MapPin, MonitorSmartphone, MoreVertical, Music, Pencil, Pin, PinOff, Printer, RefreshCw, Rows3, ScanText, Scissors, Search, Server, Share2, SlidersHorizontal, Smartphone, Sparkles, Star, StarOff, StickyNote, Tag, Tags, Trash2, Undo2, Upload, Users, X, ZoomIn, ZoomOut } from 'lucide-react';
import { Bar } from '../components/Bar';
import { ContextMenu, type CtxItem } from '../components/ContextMenu';
// R79: modal-editor berat di-lazy-kan — kode + lib eksklusifnya (photoeditor,
// kolase, a4export) hanya diunduh saat modal pertama dibuka, bukan saat galeri.
const PhotoEditor = lazy(() => import('../components/PhotoEditor').then((m) => ({ default: m.PhotoEditor })));
// R112: editor video PC = APLIKASI TERPISAH OpenReel di /editor/ (dist dibangun CI).
// R116: editor HP = Studio video BUILT-IN (R109/R110/R111) DIHIDUPKAN KEMBALI —
// OpenReel PC-saja (R115), HP memakai Studio (layar penuh, linimasa cubit-zoom).
const VeditStudio = lazy(() => import('../components/VeditStudio').then((m) => ({ default: m.VeditStudio })));
const KolaseMaker = lazy(() => import('../components/KolaseMaker').then((m) => ({ default: m.KolaseMaker })));
const A4ExportDialog = lazy(() => import('../components/A4ExportDialog').then((m) => ({ default: m.A4ExportDialog })));
const FrameStrip = lazy(() => import('../components/FrameStrip').then((m) => ({ default: m.FrameStrip })));
/** R79: penampung Suspense — modal penuh tampil "Menyiapkan…" sesaat saat chunk diunduh. */
function EditorFallback() {
  return <div className="modal"><div className="sheet"><p className="muted">Menyiapkan…</p></div></div>;
}
function LazyModal({ children }: { children: ReactNode }) {
  return <Suspense fallback={<EditorFallback />}>{children}</Suspense>;
}
// R79: KolaseMaker & A4ExportDialog kini lazy (lihat const di atas)
import { VirtualGrid } from '../components/VirtualGrid';
import { validateClass } from '../../shared/validation';
import { getBlob } from '../lib/blobstore';
import { api } from '../lib/api';
import { listPhotos, listProjects, pruneThumbs } from '../lib/db';
import { useDb, useObjectUrl } from '../lib/hooks';
import { blobForExport, bulkArchive, bulkEditMeta, bulkRemove, bulkSaveSupported, bulkStar, downloadFull, ensureThumb, exportAllZip, exportPhoto, exportSelectedFiles, exportVideoFrame, importMediaFile, pickExportDir, prefetchExportBlob, removePhoto, resolveDup, setArchived, sharePhoto, shareSelected, toggleStar, unskipUpload } from '../lib/photos';
import { clearShareInbox, readShareInbox } from '../lib/shareinbox'; // R95: berkas dari Bagikan Android (share target)
import { retryAll, getSyncStatus, subscribeSync } from '../lib/sync';
// R34: bersih salinan lokal — aksi per foto di Detail (hanya media tersinkron)
import { cleanLocalOne } from '../lib/localclean';
import { getWorkspaceCompression, effectiveVideoProfile, videoMbPerMin, videoSpec } from '../lib/compression';
import { NOPROJ, buildSearchIndex, photoMatches, sortPhotos, tokenize, type Filters, type SortDir, type SortKey } from '../lib/search';
import { toast } from '../lib/toast';
import { syncBadge, syncBadgeTitle } from '../lib/syncbadge'; // R103: ikon status simpan (logika murni, diuji) — dipakai kisi/tabel/rincian
import { photoNames, type Account, type FolderRec, type PhotoRec } from '../lib/types';
import type { AiModules, Settings } from '../lib/settings';
// R22: folder galeri
import { childFolders, fetchFolders, folderLabel, folderPath, MAX_FOLDER_NOTE, moveSelectedToFolder, readFolderCache, sanitizeFolderNote, writeFolderCache } from '../lib/folders';
// R60: dual pane galeri — di layar lebar (≥960px) Detail jadi panel kanan, kisi kiri tetap hidup
import { useDualPane } from '../lib/dualpane';
// R61: zoom gestural media Detail (pinch 2 jari / geser saat zoom / ketuk-dua-kali / roda / tombol)
import { PinchZoom } from '../lib/pinchzoom';
// R63: gerbang perangkat — mode terbatas (thumbnail kabur, media asli terkunci)
import { getGateSnap, subscribeGate } from '../lib/devicegate';
// R23: salin/tempel fisik + tarik-lepas antar folder
import { copyPhotosToFolder } from '../lib/copyclip';
// R24: potong latar (cutout AI di perangkat)
import { CUTOUT_MODELS, cutoutOne, pickDefaultModel, saveCutoutPhoto, type CutoutModel } from '../lib/cutout';
// R25: bersihkan suara (peredam derau AI di perangkat)
import { DENOISE_LEVELS, DEFAULT_DENOISE_LEVEL, denoiseToWav, denoiseSupported, planDenoise, saveDenoisedAudio, type DenoiseLevel } from '../lib/denoise';
// R26: baca teks di foto (OCR AI di perangkat)
import { countWords, ocrPhoto, ocrSupported } from '../lib/ocr';
// R27: pencarian pintar (semantik e5-small, AI di perangkat)
import { applySimCut, embedForLabels, embedLabelQueries, rankByMeaning, SEM_MIN_SIM, smartSupported } from '../lib/semantic';
import { formatBytes } from '../../shared/quota';
// Rilis 18b: mesin album berbagi R17 — R45: dipakai ulang untuk "Bagikan folder";
// pintu album lama (tombol QR + Album...) dipensiunkan lembut, tautan lama tetap hidup di /s.
import {
  DURATIONS, MAX_ALBUM_TITLE, albumShareText, albumUrlAbsolute,
  createAlbum, pickAlbumReady, validateAlbumPin, validateAlbumTitle,
} from '../lib/albums';
import { addMoment, fmtTs, getMoments, pruneMoments, removeMoment, type MomentTag } from '../lib/moments';
// Rilis 19: studio video — strip film + potong salinan
import { fmtDur } from '../lib/videostudio';
import { askOpenVideoEditor, editorPcOk, EDITOR_NOTE } from '../lib/editorlink'; // R112+R115: Editor video (OpenReel) — khusus PC/laptop, via dialog penjelasan + tab baru
// R116: tampilan awal galeri = media PERANGKAT INI (bukan semua perangkat) + pin maks 5 perangkat
import { countByDevice, loadPins, loadScope, MAX_PINS, savePins, saveScope, scopeFilter, togglePin, type DevScope } from '../lib/devscope';
// R116: jembatan galeri → editor OpenReel (PC) — kirim video tanpa lewat server
import { sendToEditorTab } from '../lib/editorbridge';
import { loadDevice } from '../lib/settings';
import { qrMatrix } from '../lib/qr';
// Rilis 20: suara & audio — rekam, ekstrak suara video, pemutar
import { extractAudioWav, MAX_EXTRACT_SEC, planExtract, saveAudioCopy, wavBytesFor } from '../lib/audiostudio';
import { saveDraft } from '../lib/photos';
// R29: dialog aplikasi (pengganti confirm/alert/prompt browser)
import { appConfirm } from '../components/Dialog';
// R36: ikon info — penjelasan panjang (>=2 kalimat) dipindah ke dialog info
import { InfoDot } from '../components/InfoDot';
// R39: editor foto lengkap (putar/balik/luruskan/pangkas/perbaikan/ukuran)
// R112: videoeditor hanya untuk KONVERSI WebM→MP4 + pemeriksaan mesin —
// editing video pindah ke aplikasi OpenReel di /editor/ (lib/editorlink).
import { convertVideoToMp4, h264EncodeSupported, planVideoEdit, realtimeEngineSupported, recorderMp4Supported, saveEditedVideo, videoEditorSupported, videoFormatOf, webmHint } from '../lib/videoeditor';
// R59: Quick Look — tahan kartu foto utk pratinjau cepat
// R93: video ikut; pratinjau kecil tampil selama jari menahan + asli tajam.
import { PEEK_DRIFT_PX, PEEK_LOOK_MS, PEEK_MOVE_PX, PEEK_RING_MS, PEEK_TAP_MS, peekAllowed } from '../lib/quicklook'; // R104: cincin 0,35 dtk → Quick Look 1 dtk; lepas dini = menu
import { inGrace } from '../lib/closeguard'; // R105: masa rahia anti-kedip kartu & menu (peristiwa hantu iOS)
import { gridPinchActive } from '../lib/gridpinch'; // R107: cubit 2 jari di area grid → kepadatan kisi (bendera aktif)
import { swipeDownClose, SWIPE_DOMINANT, SWIPE_START_PX } from '../lib/swipeclose'; // R107: usap kartu Detail ke bawah = tutup
import { setNavHidden } from '../lib/navhide'; // R105: sembunyikan pil navigasi saat kartu Detail terbuka
// R30: korpus teks OCR — hasil baca teks tersimpan lokal & ikut dicari
import { OCR_BULK_MAX, ocrAll, ocrDelete, ocrPrune, ocrSave, onOcrChange, pickOcrTargets, planOcrSave, type OcrEntry } from '../lib/ocrcorpus';
import { PH_BULK_MAX, computePhash, onPhChange, phAll, phPrune, phSave, pickPhTargets, planPhSave, twinGroups, type PhEntry } from '../lib/phash';
import { labelSuggestions, onSlChange, pickSlTargets, planSlSave, slAll, slDelete, slPrune, slSave, slText, SL_BULK_MAX, SL_MIN_SIM, SL_TOP, SL_VOCAB, type SlEntry, type SlSuggestion } from '../lib/slabels';

type F = 'all' | 'review' | 'pending' | 'synced' | 'failed';
const FILTERS: [F, string][] = [['all', 'Semua'], ['review', 'Perlu nama'], ['pending', 'Menunggu'], ['synced', 'Tersinkron'], ['failed', 'Gagal']];
const matchS = (f: F, p: PhotoRec) => p.state !== 'delete_pending' && (
  f === 'all' || (f === 'review' && p.state === 'needs_review') || (f === 'pending' && (p.state === 'ready_to_upload' || p.state === 'uploading')) ||
  (f === 'synced' && p.state === 'synced') || (f === 'failed' && (p.state === 'upload_failed' || p.state === 'quota_blocked')));
// R103: IKON STATUS SIMPAN ala WhatsApp (permintaan pengguna) — logika murni di
// src/lib/syncbadge.ts (diuji tests/r103-uinav.test.ts), satu sumber untuk kisi
// (Cell), tabel (Row), dan rincian (DetailRow):
//   ✓✓ perangkat+cloud · awan hijau = R2 darurat · server = hanya gudang ·
//   panah naik = mengunggah (denyut pelan, .st-up di app.css).
const label = (p: PhotoRec, s = 13) => {
  const b = syncBadge(p);
  // R116: ikon status di pojok kanan bawah sel kisi diperkecil jadi 1/2
  // (permintaan staf) — tabel & rincian tetap 13.
  if (b.kind === 'double') return <CheckCheck size={s} style={{ color: '#4ade80' }} aria-label="Tersimpan di perangkat + cloud" />;
  if (b.kind === 'cloud') return <Cloud size={s} style={{ color: '#4ade80' }} aria-label="Tersimpan di R2 (cadangan cloud)" />;
  if (b.kind === 'server') return <Server size={s} style={{ color: '#e2e8f0' }} aria-label="Hanya di gudang lembaga (cloud)" />;
  if (b.kind === 'up') return <Upload size={s} className="st-up" aria-label="Sedang mengunggah" />;
  if (b.kind === 'queue') return <IcQueue s={s} />;
  if (b.kind === 'warn') return <IcWarn s={s} />;
  return b.text ?? '';
};
const cls = (s: PhotoRec['state']) => (s === 'synced' ? 'synced' : s === 'upload_failed' || s === 'quota_blocked' ? 'failed' : 'pend');
/** Rilis 20: deteksi media audio — cek kind DAN mime (tahan terhadap data lama/remote). */
const isAudio = (p: PhotoRec) => p.kind === 'audio' || p.mime.startsWith('audio/');

type Preset = '' | 'today' | '7d' | '30d' | 'month';
const PRESETS: [Preset, string][] = [['', 'Semua waktu'], ['today', 'Hari ini'], ['7d', '7 hari'], ['30d', '30 hari'], ['month', 'Bulan ini']];

/** R30: status dialog "Indeks teks" (bangun korpus OCR massal). */
type OcrBulkState = { open: boolean; busy: boolean; done: number; total: number; ok: number; fail: number; skip: number; words: number; label: string; pct: number | null; err: string };
const OCR_BULK_IDLE: OcrBulkState = { open: false, busy: false, done: 0, total: 0, ok: 0, fail: 0, skip: 0, words: 0, label: '', pct: null, err: '' };
/** R31: status dialog "Cari kembar" (bangun indeks pHash massal). */
type PhBulkState = { open: boolean; busy: boolean; done: number; total: number; ok: number; fail: number; skip: number; label: string; err: string };
const PH_BULK_IDLE: PhBulkState = { open: false, busy: false, done: 0, total: 0, ok: 0, fail: 0, skip: 0, label: '', err: '' };
/** R32: status dialog "Label pintar" (saran label AI massal). */
type SlBulkState = { open: boolean; busy: boolean; done: number; total: number; ok: number; fail: number; skip: number; label: string; pct: number | null; err: string };
const SL_BULK_IDLE: SlBulkState = { open: false, busy: false, done: 0, total: 0, ok: 0, fail: 0, skip: 0, label: '', pct: null, err: '' };
function presetRange(p: Preset): { from: number | null; to: number | null } {
  const n = new Date();
  const day = new Date(n.getFullYear(), n.getMonth(), n.getDate()).getTime();
  if (p === 'today') return { from: day, to: null };
  if (p === '7d') return { from: day - 6 * 86400000, to: null };
  if (p === '30d') return { from: day - 29 * 86400000, to: null };
  if (p === 'month') return { from: new Date(n.getFullYear(), n.getMonth(), 1).getTime(), to: null };
  return { from: null, to: null };
}
const SORTS: [SortKey, string][] = [
  ['captured', 'Waktu ambil'], ['name', 'Nama anak'], ['class', 'Kelas'],
  ['size', 'Ukuran berkas'], ['device', 'Perangkat'], ['status', 'Status'],
];

function shareToast(o: { result: string; error?: string }, okMsg?: string) {
  if (o.result === 'shared') { toast(okMsg || 'Dibagikan', 'ok'); return; }
  if (o.result === 'cancelled') { toast('Berbagi dibatalkan', 'info'); return; }
  if (o.result === 'unsupported') { toast('Perangkat ini tidak mendukung berbagi berkas', 'info', 4000); return; }
  if (o.error === 'no-blob') { toast('Berkas belum tersedia — periksa koneksi lalu coba lagi', 'err', 4500); return; }
  if (o.error === 'NotAllowedError' || o.error === 'InvalidStateError' || o.error === 'SecurityError') {
    toast('Berkas sudah disiapkan — tekan Bagikan sekali lagi', 'info', 4500); return;
  }
  toast(`Gagal berbagi (${o.error ?? 'tanpa keterangan'}) — coba lagi`, 'err', 4500);
}

async function copyText(s: string): Promise<boolean> {
  try { await navigator.clipboard.writeText(s); return true; } catch { /* coba cara lama */ }
  try {
    const ta = document.createElement('textarea');
    ta.value = s;
    ta.style.position = 'fixed';
    ta.style.opacity = '0';
    document.body.appendChild(ta);
    ta.select();
    const ok = document.execCommand('copy');
    ta.remove();
    return ok;
  } catch { return false; }
}

// R99: ikon lencana pengganti teks status — SVG inline, tanpa dependensi baru.
const IcCloud = ({ s = 13 }: { s?: number }) => (
  <svg width={s} height={s} viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2.4" strokeLinecap="round" strokeLinejoin="round" role="img" aria-label="Di cloud"><path d="M17.5 19H9a7 7 0 1 1 6.71-9h1.79a4.5 4.5 0 1 1 0 9Z" /></svg>
);
// R99b: ikon antre (kuning) — pelengkap IcCloud/IcWarn. R103: lencana "tersinkron"
// lama (IcCloudCheck) diganti keluarga ikon syncbadge (✓✓ / awan / server / panah).
const IcQueue = ({ s = 13 }: { s?: number }) => (
  <svg width={s} height={s} viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2.4" strokeLinecap="round" strokeLinejoin="round" role="img" aria-label="Antre" style={{ color: '#eab308' }}><circle cx="4.5" cy="6" r="2" /><path d="M9.5 6h11" /><circle cx="4.5" cy="12" r="2" /><path d="M9.5 12h11" /><circle cx="4.5" cy="18" r="2" /><path d="M9.5 18h11" /></svg>
);
const IcWarn = ({ s = 13 }: { s?: number }) => (
  <svg width={s} height={s} viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2.4" strokeLinecap="round" strokeLinejoin="round" role="img" aria-label="Gagal" style={{ color: '#f87171' }}><path d="m21.73 18-8-14a2 2 0 0 0-3.46 0l-8 14A2 2 0 0 0 4 21h16a2 2 0 0 0 1.73-3Z" /><path d="M12 9v4" /><path d="M12 17h.01" /></svg>
);

function Cell({ p, onOpen, syncTick, selMode, selected, active, onToggle, onCtx, ocr, twin, onPeek, onPeekMenu }: {
  p: PhotoRec; onOpen: () => void; syncTick: number | null;
  selMode: boolean; selected: boolean; active?: boolean; onToggle: () => void; onCtx: (p: PhotoRec, x: number, y: number) => void; ocr?: boolean; twin?: string[];
  onPeek?: (p: PhotoRec, x: number, y: number) => void; onPeekMenu?: (p: PhotoRec, x: number, y: number) => void; // R59: Quick Look (tak diteruskan saat mode seret aktif) — R93: +posisi tekan
}) {
  const [t, setT] = useState<Blob | null>(null);
  useEffect(() => {
    if (t) return;
    let ok = true;
    ensureThumb(p.id, false).then((b) => ok && setT(b));
    return () => { ok = false; };
  }, [p.id, p.loc, syncTick, t]);
  const url = useObjectUrl(t);
  const aud = isAudio(p);
  // R59: Quick Look — R104 (spesifikasi staf 2026-12-01): TAHAN kartu sampai
  // ±1 dtk (cincin progres mengisi mulai ±0,35 dtk) → Quick Look terbuka TANPA
  // menu konteks; menu hanya lewat tombol TITIK TIGA di pojok kartu Quick Look.
  // LEPAS antara PEEK_TAP_MS (0,25 dtk) dan 1 dtk → menu klik-kanan biasa
  // ("bila dia tekan kurang dari satu detik ya yang muncul pop up menu
  // seperti biasa"). Ketukan < 0,25 dtk tetap ketukan biasa = buka Detail.
  // Mouse tak berubah: klik = buka Detail, klik kanan = menu. Mode seret
  // (dragOn) memakai tahan 320ms sendiri — induk tak meneruskan onPeek saat itu.
  const tPeek = useRef<number | null>(null);
  const tRing = useRef<number | null>(null);
  const startPos = useRef<{ x: number; y: number } | null>(null);
  const downAt = useRef(0);
  const longFired = useRef(false);
  // R104: cincin progres (muncul ±0,35 dtk, penuh 1 dtk) — lihat .peckring di app.css
  const ringHidup = useRef(false);
  const [ringTampil, setRingTampil] = useState(false);
  useEffect(() => () => {
    if (tPeek.current != null) clearTimeout(tPeek.current);
    if (tRing.current != null) clearTimeout(tRing.current);
  }, []);
  const clearHold = () => {
    if (tPeek.current != null) { clearTimeout(tPeek.current); tPeek.current = null; }
    if (tRing.current != null) { clearTimeout(tRing.current); tRing.current = null; }
  };
  // R60: kartu yang sedang terbuka di panel kanan — sorot + pastikan terlihat
  const ref = useRef<HTMLButtonElement | null>(null);
  useEffect(() => { if (active) ref.current?.scrollIntoView({ block: 'nearest', inline: 'nearest' }); }, [active]);
  return (
    <button ref={ref} className={`cell${aud ? ' audcell' : ''}${active ? ' dp-on' : ''}`} style={url ? { width: '100%', height: '100%', backgroundImage: `url(${url})` } : { width: '100%', height: '100%' }}
      onPointerDown={(e) => {
        longFired.current = false;
        ringHidup.current = false;
        if (gridPinchActive()) return; // R107: cubit 2 jari grid sedang berlangsung — bukan tekan-lama
        if (!onPeek || !onPeekMenu || !peekAllowed(p.kind, selMode, e.pointerType)) return;
        startPos.current = { x: e.clientX, y: e.clientY };
        downAt.current = Date.now();
        clearHold();
        tRing.current = window.setTimeout(() => { // R104: ±0,35 dtk — cincin muncul & mulai mengisi
          tRing.current = null;
          if (longFired.current || gridPinchActive()) return; // R107: jari ke-2 mendarat = cubit, bukan tekan-lama
          ringHidup.current = true;
          setRingTampil(true);
          try { navigator.vibrate?.(10); } catch { /* iPhone tak punya getar */ }
        }, PEEK_RING_MS);
        tPeek.current = window.setTimeout(() => { // R104: 1 dtk — Quick Look SAJA, tanpa menu
          tPeek.current = null;
          if (gridPinchActive()) { startPos.current = null; return; } // R107: cubit mengambil alih
          longFired.current = true;
          ringHidup.current = false;
          setRingTampil(false);
          const sp = startPos.current;
          onPeek(p, sp?.x ?? 0, sp?.y ?? 0);
        }, PEEK_LOOK_MS);
      }}
      onPointerMove={(e) => {
        if (gridPinchActive()) { clearHold(); startPos.current = null; setRingTampil(false); ringHidup.current = false; return; } // R107: cubit grid — batalkan tekan-lama
        if ((tPeek.current == null && tRing.current == null) || !startPos.current) return;
        const dx = e.clientX - startPos.current.x, dy = e.clientY - startPos.current.y;
        const jauh = dx * dx + dy * dy;
        if (!ringHidup.current && jauh > PEEK_MOVE_PX * PEEK_MOVE_PX) { clearHold(); startPos.current = null; } // bergeser = maksud menggulir
        else if (ringHidup.current && jauh > PEEK_DRIFT_PX * PEEK_DRIFT_PX) { clearHold(); startPos.current = null; setRingTampil(false); ringHidup.current = false; } // geser jauh saat cincin = batal
      }}
      onPointerUp={(e) => { // R104: lepas SEBELUM Quick Look (0,25–1 dtk) → menu klik-kanan biasa
        clearHold();
        setRingTampil(false);
        ringHidup.current = false;
        // startPos null = tahanan sudah batal (maksud menggulir) → jangan buka menu
        // R107: cubit grid sedang berlangsung → jangan buka menu juga
        if (!longFired.current && startPos.current !== null && !gridPinchActive() && Date.now() - downAt.current >= PEEK_TAP_MS) {
          longFired.current = true; // telan klik sisa tahan-lama
          onPeekMenu?.(p, e.clientX, e.clientY);
        }
        startPos.current = null;
      }}
      onPointerCancel={() => { clearHold(); startPos.current = null; setRingTampil(false); ringHidup.current = false; }}
      onClick={(e) => {
        if (longFired.current) { longFired.current = false; e.preventDefault(); return; } // klik sisa tahan-lama: telan
        if (selMode) onToggle(); else onOpen();
      }}
      onContextMenu={(e) => { e.preventDefault(); if (longFired.current) return; onCtx(p, e.clientX, e.clientY); }}
      aria-label={photoNames(p).join(', ') || 'Media'} aria-pressed={selMode ? selected : undefined}>
      {ringTampil && <svg className="peckring" viewBox="0 0 44 44" aria-hidden="true"><circle className="pr-bg" cx="22" cy="22" r="18" /><circle className="pr-fg" cx="22" cy="22" r="18" /></svg>}
      {selMode && <span className={`selcheck ${selected ? 'on' : ''}`}>{selected ? '✓' : ''}</span>}
      {p.kind === 'video' && <span className="vidmark">▶</span>}
      {p.kind === 'video' && videoFormatOf(p.mime, p.filename) === 'webm' && <span className="vfmt webm oncell" title="WebM — tidak dapat diputar di iPhone/iPad">WebM</span>}
      {aud && <span className="audmark" aria-hidden="true">♪</span>}
      {ocr && !selMode && <span className="ocrmark" aria-hidden="true">Aa</span>}
      {!selMode && twin && twin.length >= 2 && <span className="twinmark" title={`Foto kembar — ${twin.length} foto mirip terdeteksi (indeks perangkat ini)`}>×{twin.length}</span>}
      {!selMode && !!p.starred && <span className="starmark" title="Favorit" aria-label="Favorit">★</span>}
      {!url && p.loc === 'none' && (
        <span className="cell-ph" aria-hidden="true"><CloudOff size={18} /><IcCloud /></span>
      )}
      <span className={`st ${cls(p.state)}`} title={syncBadgeTitle(p)}>{label(p, 7)}</span>
    </button>
  );
}

function Row({ p, onOpen, syncTick, selMode, selected, active, onToggle, onCtx, ocr, twin }: {
  p: PhotoRec; onOpen: () => void; syncTick: number | null;
  selMode: boolean; selected: boolean; active?: boolean; onToggle: () => void; onCtx: (p: PhotoRec, x: number, y: number) => void; ocr?: boolean; twin?: string[];
}) {
  const [t, setT] = useState<Blob | null>(null);
  useEffect(() => {
    if (t) return;
    let ok = true;
    ensureThumb(p.id, false).then((b) => ok && setT(b));
    return () => { ok = false; };
  }, [p.id, p.loc, syncTick, t]);
  const url = useObjectUrl(t);
  // R60: baris yang sedang terbuka di panel kanan — sorot + pastikan terlihat
  const ref = useRef<HTMLTableRowElement | null>(null);
  useEffect(() => { if (active) ref.current?.scrollIntoView({ block: 'nearest', inline: 'nearest' }); }, [active]);
  return (
    <tr ref={ref} className={`${selected ? 'trsel' : ''}${active ? ' dp-on' : ''}`} onClick={selMode ? onToggle : onOpen}
      onContextMenu={(e) => { e.preventDefault(); onCtx(p, e.clientX, e.clientY); }}>
      {selMode && <td className="tchk"><input type="checkbox" checked={selected} readOnly aria-label={`Pilih ${photoNames(p).join(', ') || 'media'}`} /></td>}
      <td className="tthumb">{url ? <img src={url} alt="" /> : <span className="tthumb-ph" />}</td>
      <td className="tfile">{!!p.starred && <span className="tstar" title="Favorit">★ </span>}{twin && twin.length >= 2 && <span className="twin-ic" title={`Foto kembar — ${twin.length} foto mirip terdeteksi (R31)`}><Copy size={11} aria-hidden="true" /></span>}{ocr && <span className="ocr-ic" title="Punya teks OCR tersimpan (R30)"><FileText size={11} aria-hidden="true" /></span>}{p.kind === 'video' && <span className="tvid">▶ </span>}{p.kind === 'video' && videoFormatOf(p.mime, p.filename) === 'webm' && <span className="vfmt webm" title="WebM — tidak dapat diputar di iPhone/iPad">WebM</span>}{isAudio(p) && <span className="tvid">♪ </span>}{p.filename || '—'}</td>
      <td title={photoNames(p).join(', ')}>{photoNames(p).join(', ') || '—'}</td>
      <td>{p.className || '—'}</td>
      <td className="tfile">{p.activityName || '—'}</td>
      <td className="tnote">{p.note || ''}</td>
      <td>{p.deviceLabel || p.deviceId.slice(0, 8)}</td>
      <td className="twhen">{new Date(p.capturedAt).toLocaleDateString('id-ID')}</td>
      <td><span className={`tchip ${cls(p.state)}`} title={syncBadgeTitle(p)}>{label(p)}</span></td>
    </tr>
  );
}

/** R29: baris Rincian — thumbnail besar + info lengkap (mode tampilan Rincian). */
function DetailRow({ p, onOpen, syncTick, selMode, selected, active, onToggle, onCtx, ocrWords, twin, slLabels }: {
  p: PhotoRec; onOpen: () => void; syncTick: number | null;
  selMode: boolean; selected: boolean; active?: boolean; onToggle: () => void; onCtx: (p: PhotoRec, x: number, y: number) => void; ocrWords?: number | null; twin?: string[]; slLabels?: string[];
}) {
  const [t, setT] = useState<Blob | null>(null);
  useEffect(() => {
    if (t) return;
    let ok = true;
    ensureThumb(p.id, false).then((b) => ok && setT(b));
    return () => { ok = false; };
  }, [p.id, p.loc, syncTick, t]);
  const url = useObjectUrl(t);
  const aud = isAudio(p);
  // R60: baris yang sedang terbuka di panel kanan — sorot + pastikan terlihat
  const ref = useRef<HTMLButtonElement | null>(null);
  useEffect(() => { if (active) ref.current?.scrollIntoView({ block: 'nearest', inline: 'nearest' }); }, [active]);
  return (
    <button ref={ref} className={'drow' + (selected ? ' drow-sel' : '') + (active ? ' dp-on' : '')} onClick={selMode ? onToggle : onOpen}
      onContextMenu={(e) => { e.preventDefault(); onCtx(p, e.clientX, e.clientY); }}>
      {selMode && <span className={`selcheck ${selected ? 'on' : ''}`}>{selected ? '✓' : ''}</span>}
      {url
        ? <img src={url} alt="" className="drow-thumb" />
        : <span className="drow-thumb drow-ph" aria-hidden="true">{aud ? '♪' : p.kind === 'video' ? '▶' : '·'}</span>}
      <span className="drow-body">
        <b className="drow-name">{photoNames(p).join(', ') || p.filename || 'Draft belum diberi nama'}</b>
        <span className="drow-sub">{[p.className, p.activityName].filter(Boolean).join(' · ') || '—'}</span>
        <span className="drow-sub dim">{new Date(p.capturedAt).toLocaleString('id-ID')} · {formatBytes(p.size)}{p.deviceLabel ? ` · ${p.deviceLabel}` : ''}</span>
        {ocrWords != null && ocrWords > 0 && <span className="ocr-chip" title="Teks OCR tersimpan di perangkat ini — bisa dicari"><FileText size={11} aria-hidden="true" />{ocrWords} kata</span>}
        {twin && twin.length >= 2 && <span className="twin-chip" title="Ada foto kembar (nyaris sama) — indeks perangkat ini"><Copy size={11} aria-hidden="true" />kembar ×{twin.length}</span>}
        {!!p.starred && <span className="twin-chip" title="Favorit — terlihat di semua perangkat"><Star size={11} aria-hidden="true" />favorit</span>}
        {slLabels && slLabels.length > 0 && <span className="sl-chip" title="Label pintar (AI di perangkat ini) — bisa difilter"><Tags size={11} aria-hidden="true" />{slLabels.slice(0, 2).join(' · ')}{slLabels.length > 2 ? ` +${slLabels.length - 2}` : ''}</span>}
      </span>
      <span className={`tchip ${cls(p.state)}`} title={syncBadgeTitle(p)}>{label(p)}</span>
    </button>
  );
}

/** R104: Quick Look ala Finder — kartu KECIL (±⅓ layar) di sisi BERLAWANAN
 *  titik tekan, terbuka setelah menahan kartu galeri ±1 dtk (spesifikasi staf
 *  2026-12-01). TIDAK lagi menutup saat jari dilepas — kartu TETAP TERBUKA
 *  supaya tombol TITIK TIGA (⋮) di pojoknya bisa diketuk: itu yang membuka
 *  menu klik-kanan (menu konteks tidak lagi muncul bersama Quick Look).
 *  Tutup dengan: ketuk kartu / ketuk di luarnya / geser jauh (PEEK_DRIFT_PX) /
 *  Esc. Foto: mini dulu lalu ASLI otomatis dimuat (blobForExport — cache
 *  sesi) supaya tajam. Video: poster mini lalu diputar langsung (senyap,
 *  streaming bila hanya ada di cloud; berkas lokal bila ada).
 *  R107: selama kartu terbuka, SELURUH isi galeri di belakangnya di-blur +
 *  digelapkan (kain .ql-scrim + CSS data-ql, dipasang layar ini) supaya fokus;
 *  menu klik-kanan hanya lewat tombol titik-tiga di pojok kartu — gestur
 *  tahan-lama di kartu lain tertutup kain, kartu tak terganggu apa pun. */
function QuickLook({ p, px, py, onMenu, onClose }: { p: PhotoRec; px: number; py: number; onMenu: (x: number, y: number) => void; onClose: () => void }) {
  const isVid = p.kind === 'video';
  const rootRef = useRef<HTMLDivElement | null>(null);
  const [t, setT] = useState<Blob | null>(null); // mini (foto) / poster (video)
  const [full, setFull] = useState<Blob | null>(null); // R93: asli foto (tajam)
  const [vb, setVb] = useState<Blob | null>(null); // R93: berkas video lokal bila ada
  useEffect(() => {
    let ok = true;
    ensureThumb(p.id, false).then((b) => { if (ok) setT(b); });
    if (!isVid) blobForExport(p).then((b) => { if (ok && b) setFull(b); }).catch(() => {});
    else if (p.loc !== 'none') getBlob(p.id, p.loc).then((b) => { if (ok && b) setVb(b); }).catch(() => {});
    return () => { ok = false; };
  }, [p.id, p.loc, isVid]);
  const thumbUrl = useObjectUrl(t);
  const fullUrl = useObjectUrl(full);
  const vUrl = useObjectUrl(vb);
  const [openedAt] = useState(() => Date.now()); // R105: masa rahia anti-kedip
  useEffect(() => {
    // R104: kartu TETAP TERBUKA setelah jari dilepas. Tutup bila:
    //  - ketuk/ketuk-tahan DI LUAR kartu (pointerdown), atau
    //  - jari yang menahan bergeser jauh (maksud menggulir), atau
    //  - Esc.
    // R105: kartu terbuka SAAT JARI MASIH MENAHAN — peristiwa pointerdown hantu
    // dari pelepasan/retarget iOS dalam masa rahia diabaikan (dulu kartu
    // terkedip: muncul sepersekian detik lalu tertutup sendiri).
    // R107: menu klik-kanan (titik-tiga) adalah PENDAMPING kartu, bukan "luar" —
    // ketuk/geser DI DALAM menu tidak menutup kartu (dulu kartu selalu sudah
    // tertutup saat menu terbuka, jadi tak pernah tabrakan; kini keduanya hidup
    // bersama supaya cincin penanda menempel pada kartunya).
    const dalamMenu = (t: EventTarget | null) => t instanceof Element && !!t.closest('.ctxmenu');
    const down = (e: PointerEvent) => {
      if (inGrace(openedAt)) return;
      if (dalamMenu(e.target)) return; // R107: ketuk item menu = aksi menu, bukan tutup kartu
      if (rootRef.current && !rootRef.current.contains(e.target as Node)) onClose();
    };
    const key = (e: KeyboardEvent) => { if (e.key === 'Escape') onClose(); };
    let origin: { x: number; y: number } | null = null;
    const move = (e: PointerEvent) => { // bergeser jauh = tutup (maksud menggulir)
      if (!e.isPrimary) return;
      if (dalamMenu(e.target)) return; // R107: menggeser menu menyamping ≠ maksud menutup kartu
      if (!origin) origin = { x: e.clientX, y: e.clientY };
      const dx = e.clientX - origin.x, dy = e.clientY - origin.y;
      if (dx * dx + dy * dy > PEEK_DRIFT_PX * PEEK_DRIFT_PX) onClose();
    };
    window.addEventListener('pointerdown', down, true);
    window.addEventListener('pointermove', move);
    window.addEventListener('keydown', key);
    return () => {
      window.removeEventListener('pointerdown', down, true);
      window.removeEventListener('pointermove', move);
      window.removeEventListener('keydown', key);
    };
  }, [onClose, openedAt]);
  // tampil di sisi berlawanan titik tekan: tekan di paruh atas -> kartu di bawah
  const below = py > 0 && py < (typeof window !== 'undefined' ? window.innerHeight * 0.5 : 1e9);
  const nama = photoNames(p).join(', ') || p.filename || 'Draft belum diberi nama';
  // R104: tombol titik tiga — buka menu klik-kanan di dekat tombol
  const bukaMenu = (e: React.MouseEvent<HTMLButtonElement>) => {
    e.stopPropagation();
    const r = e.currentTarget.getBoundingClientRect();
    onMenu(Math.min(r.left, window.innerWidth - 24), r.bottom + 6);
  };
  return (
    <div ref={rootRef} className={`qlk${below ? ' bawah' : ''}`} role="dialog" aria-label="Pratinjau cepat media" onPointerDown={(e) => { e.stopPropagation(); if (!inGrace(openedAt)) onClose(); }}> {/* R105: ketuk kartu menutup — tapi jangan saat masa rahia (pointerdown hantu iOS menarget kartu sendiri) */}
      <button className="qlk-more" type="button" onClick={bukaMenu} onPointerDown={(e) => e.stopPropagation()}
        aria-label="Menu lainnya — buka, ubah nama, bagikan, unduh, hapus, dll." title="Menu lainnya">
        <MoreVertical size={17} />
      </button>
      {isVid
        ? <video className="qlk-img" src={vUrl || `/api/photos/${p.id}/content`} muted playsInline autoPlay loop preload="metadata" />
        : (fullUrl || thumbUrl)
          ? <img className="qlk-img" src={(fullUrl ?? thumbUrl) || ''} alt={nama} />
          : <div className="qlk-load"><Eye size={22} aria-hidden="true" />memuat…</div>}
      <div className="qlk-cap">
        <b className="qlk-name">{nama}</b>
        <span className="qlk-sub">{new Date(p.capturedAt).toLocaleString('id-ID')}</span>
        {!isVid && !fullUrl && thumbUrl && <span className="qlk-hint">memuat asli…</span>}
      </div>
    </div>
  );
}

/** R57: navigasi antar item di modal Detail — panah ‹ › + usap kiri/kanan.
 *  `prev`/`next` null = tidak ada tetangga di sisi itu (tombol disembunyikan). */
type DetailNav = { prev: (() => void) | null; next: (() => void) | null };

/** R112+R115: buka Editor video — aplikasi terpisah OpenReel (ala CapCut) di
 *  /editor/, KHUSUS PC/LAPTOP (di HP tombol & pintasan disembunyikan).
 *  Sebelum membuka: dialog penjelasan jujur (semua proses di perangkat, video
 *  tidak diunggah, editor berbasis server masih dikembangkan); dibuka di
 *  TAB BARU supaya aplikasi ini tetap terbuka (menu OCAMI tidak "hilang"). */
function goEditor() {
  void askOpenVideoEditor();
}

function Detail({ ai, p, nav, veEng, pane, onClose, onEdit, onStudio, onSendEditor, edBusy, folderName, ocrEntry, onSaveOcr, onDeleteOcr, twinPeers = [], slEntry, onSuggestSl, onSaveSl, onDeleteSl }: { ai: AiModules; p: PhotoRec; nav?: DetailNav; veEng?: 'webcodecs' | 'realtime' | null; pane?: boolean; onClose: () => void; onEdit: () => void; onStudio: (p: PhotoRec) => void; onSendEditor: (p: PhotoRec) => void; edBusy: boolean; folderName?: string; ocrEntry?: OcrEntry; onSaveOcr: (text: string) => Promise<void>; onDeleteOcr: () => Promise<void>; twinPeers?: { id: string; name: string; at: number }[]; slEntry?: SlEntry; onSuggestSl: (onProgress: (label: string, pct: number | null) => void) => Promise<SlSuggestion[]>; onSaveSl: (labels: string[]) => Promise<void>; onDeleteSl: () => Promise<void> }) {
  const [blob, setBlob] = useState<Blob | null>(null);
  const [thumb, setThumb] = useState<Blob | null>(null);
  const [dl, setDl] = useState(false);
  const [sh, setSh] = useState(false);
  // R105 (permintaan staf 2026-12-02): selama kartu Detail (foto/video/audio)
  // terbuka, PIL NAVIGASI DISEMBUNYIKAN — dulu pil menutupi baris aksi di dasar
  // kartu. Pil kembali otomatis saat kartu ditutup (mount/unmount).
  useEffect(() => {
    setNavHidden(true);
    return () => setNavHidden(false);
  }, []);
  const [loaded, setLoaded] = useState(false);
  const vidRef = useRef<HTMLVideoElement>(null);
  const [frameBusy, setFrameBusy] = useState(false);
  // R18b: tag momen video (lokal per perangkat)
  const [moments, setMoments] = useState<MomentTag[]>([]);
  const [momLabel, setMomLabel] = useState('');
  // R19: studio video — durasi dari FrameStrip + potong salinan
  const [vdur, setVdur] = useState<number | null>(null);
  // Rilis 20: ekstrak suara video → WAV
  const [extOpen, setExtOpen] = useState(false);
  const [extBusy, setExtBusy] = useState(false);
  const [extPct, setExtPct] = useState<number | null>(null);
  const [extLabel, setExtLabel] = useState('');
  const [extErr, setExtErr] = useState('');
  // R25: bersihkan suara (peredam derau) untuk audio & video
  const [dnOpen, setDnOpen] = useState(false);
  const [dnBusy, setDnBusy] = useState(false);
  const [dnPct, setDnPct] = useState<number | null>(null);
  const [dnLabel, setDnLabel] = useState('');
  const [dnErr, setDnErr] = useState('');
  const [dnLevel, setDnLevel] = useState<DenoiseLevel>(DEFAULT_DENOISE_LEVEL);
  const [adur, setAdur] = useState<number | null>(null);
  // R26: baca teks di foto (OCR) untuk foto
  const [ocrBusy, setOcrBusy] = useState(false);
  const [ocrPct, setOcrPct] = useState<number | null>(null);
  const [ocrLabel, setOcrLabel] = useState('');
  const [ocrErr, setOcrErr] = useState('');
  const [ocrText, setOcrText] = useState('');
  // R30: simpan teks OCR ke korpus pencarian (lokal per perangkat)
  const [ocrSaveBusy, setOcrSaveBusy] = useState(false);
  const [ocrSaveErr, setOcrSaveErr] = useState('');
  // R32: label pintar — saran label AI dari teks foto (lokal per perangkat)
  const [dslBusy, setDslBusy] = useState(false);
  const [dslPct, setDslPct] = useState<number | null>(null);
  const [dslLbl, setDslLbl] = useState('');
  const [dslErr, setDslErr] = useState('');
  const [dslSug, setDslSug] = useState<SlSuggestion[] | null>(null);
  const [dslPick, setDslPick] = useState<Set<string>>(new Set());
  // R34: bersih salinan lokal (per foto)
  const [lcl, setLcl] = useState(false);
  // R39: editor foto lengkap — modal sunting (hasil = salinan baru, asli tak berubah)
  const [peOpen, setPeOpen] = useState(false);
  // R57: kepala modal ringkas — nama file paling atas; rincian di balik tombol (i);
  // alat video (tag/potong/sunting/suara/bersihkan) jadi strip ikon akordeon.
  const [infoOpen, setInfoOpen] = useState(false);
  const [vtool, setVtool] = useState<null | 'tag' | 'sound' | 'clean' | 'convert' | 'editor'>(null); // R112: satu tombol editor; R116: PC=OpenReel / HP=Studio built-in
  // R58: konversi WebM -> MP4 (perbaikan video iPhone) — salinan baru, progres + jujur
  const [cvBusy, setCvBusy] = useState(false);
  const [cvPct, setCvPct] = useState<number | null>(null);
  const [cvLabel, setCvLabel] = useState('');
  const [cvErr, setCvErr] = useState('');
  const swipe = useRef<{ x: number; y: number } | null>(null);
  // R107 (permintaan staf 2026-12-02): USAP KE BAWAH pada kartu Detail →
  // kartu MENGIKUTI jari lalu menutup (dorongan jauh ATAU sentakan cepat —
  // keputusan di lib/swipeclose.ts, teruji unit). Hanya dari kepala kartu &
  // area media (bukan tombol/pemutar/panel yang punya gesture sendiri);
  // zoom aktif → jari memindah media (R61), bukan menutup kartu.
  const sheetRef = useRef<HTMLDivElement | null>(null);
  const [sdY, setSdY] = useState(0); // geser kartu mengikuti jari (px)
  const sdNow = useRef(0);
  useEffect(() => {
    const el = sheetRef.current;
    if (!el) return;
    let t0: { x: number; y: number; at: number } | null = null;
    let seret = false;
    const start = (e: TouchEvent) => {
      seret = false; t0 = null; sdNow.current = 0;
      if (e.touches.length !== 1) return;
      const tgt = e.target as HTMLElement | null;
      if (!tgt || !tgt.closest('.dhead, .dmedia')) return; // hanya kepala kartu & area media
      if (tgt.closest('button, input, textarea, select, video, audio, a, [role="toolbar"], .frstrip, .dzctl, .dacts, .dtools')) return;
      if (pzRef.current?.isZoomed) return; // R61: zoom aktif → usap = geser media
      t0 = { x: e.touches[0].clientX, y: e.touches[0].clientY, at: Date.now() };
    };
    const move = (e: TouchEvent) => {
      if (!t0 || e.touches.length !== 1) return;
      const t = e.touches[0];
      const dy = t.clientY - t0.y;
      if (!seret) {
        const dx = Math.abs(t.clientX - t0.x);
        if (dy < SWIPE_START_PX || dy <= dx * SWIPE_DOMINANT) return; // tunggu arah jelas: ke bawah
        seret = true;
      }
      if (dy > 0) { e.preventDefault(); sdNow.current = dy; setSdY(dy); }
    };
    const end = () => {
      if (!t0) return;
      const dur = Date.now() - t0.at;
      t0 = null;
      if (seret) {
        seret = false;
        const d = sdNow.current; sdNow.current = 0; setSdY(0);
        if (swipeDownClose(d, dur)) onClose(); // usap jauh / sentakan cepat → tutup kartu
      }
    };
    el.addEventListener('touchstart', start, { passive: true });
    el.addEventListener('touchmove', move, { passive: false });
    el.addEventListener('touchend', end, { passive: true });
    el.addEventListener('touchcancel', end, { passive: true });
    return () => {
      el.removeEventListener('touchstart', start);
      el.removeEventListener('touchmove', move);
      el.removeEventListener('touchend', end);
      el.removeEventListener('touchcancel', end);
    };
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, []);
  // R61: mesin zoom media Detail — pinch 2 jari, geser saat zoom, ketuk-dua-kali
  // (1x↔2,5x), roda mouse/trackpad, tombol +/−. ARBITRASI GESTURE: saat belum
  // zoom (1x) mesin TIDAK menyentuh gesture 1 jari → usap antar-item (R57) tetap
  // jalan; begitu zoom aktif, usap 1 jari = geser media (pindah item ditahan).
  const dzVpRef = useRef<HTMLDivElement>(null);
  const dzStRef = useRef<HTMLDivElement>(null);
  const pzRef = useRef<PinchZoom | null>(null);
  const [dzLabel, setDzLabel] = useState('1×');
  const isVideo = p.kind === 'video';
  // R58: lencana format video — WebM tak bisa diputar di iPhone/iPad (akar keluhan staf)
  const fmt = isVideo ? videoFormatOf(p.mime, p.filename) : null;
  const audio = isAudio(p);
  // R89: gerbang Sunting video = ADA MESIN — 'webcodecs' (cepat) ATAU
  // 'realtime' (MediaRecorder, ± selama durasi video). R57 dulu menyembunyikan
  // menu total di perangkat tanpa H.264 'avc' — akar "fiturnya tidak ada" di
  // lapangan; sekarang editor tampil bila salah satu mesin hidup.
  const engNow = veEng ?? (videoEditorSupported() ? 'webcodecs' : realtimeEngineSupported() ? 'realtime' : null);
  const veConv = engNow === 'webcodecs' || recorderMp4Supported(); // R89: konversi WebM→MP4 butuh mesin yang pasti menghasilkan MP4
  const hasPrev = !!nav?.prev;
  const hasNext = !!nav?.next;
  // R57: panah kiri/kanan di papan tombol (desktop) — usap tetap utama di HP.
  useEffect(() => {
    if (!nav) return;
    const onKey = (e: KeyboardEvent) => {
      if (e.key === 'ArrowLeft' && nav.prev) nav.prev();
      else if (e.key === 'ArrowRight' && nav.next) nav.next();
    };
    window.addEventListener('keydown', onKey);
    return () => window.removeEventListener('keydown', onKey);
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [nav?.prev, nav?.next]);
  useEffect(() => { setLoaded(false); setBlob(null); getBlob(p.id, p.loc).then((b) => { setBlob(b); setLoaded(true); }); }, [p.id, p.loc]);
  // R61: pasang mesin zoom pada viewport media (foto & video; audio tak perlu zoom).
  // Sekali per jenis media; ganti item = hardReset (lihat efek p.id di bawah).
  useEffect(() => {
    if (audio) return;
    const vp = dzVpRef.current, st = dzStRef.current;
    if (!vp || !st) return;
    const pz = new PinchZoom({
      onZoom: (z) => setDzLabel(z.s < 1.05 ? '1×' : `${z.s.toFixed(1).replace('.', ',')}×`),
    });
    pz.attach(vp, st);
    pzRef.current = pz;
    return () => { pz.detach(); pzRef.current = null; };
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [audio]);
  // R61: pindah item (usap/panah/klik kartu lain) → kembali 1x tanpa sisa transform
  useEffect(() => { pzRef.current?.hardReset(); setDzLabel('1×'); }, [p.id]);
  useEffect(() => { if (!blob && !isVideo && !audio) ensureThumb(p.id, true).then(setThumb); }, [p.id, blob, isVideo, audio]);
  useEffect(() => { prefetchExportBlob(p); }, [p.id, p.loc, p.size]);
  useEffect(() => { setMoments(getMoments(p.id)); setMomLabel(''); }, [p.id]);
  useEffect(() => { setVdur(null); setExtOpen(false); setExtErr(''); setExtBusy(false); setExtPct(null); setAdur(null); setDnOpen(false); setDnBusy(false); setDnPct(null); setDnErr(''); setDnLevel(DEFAULT_DENOISE_LEVEL); setOcrBusy(false); setOcrPct(null); setOcrErr(''); setOcrText(ocrEntry?.text ?? ''); setDslBusy(false); setDslPct(null); setDslLbl(''); setDslErr(''); setDslSug(null); setDslPick(new Set()); setCvBusy(false); setCvPct(null); setCvLabel(''); setCvErr(''); }, [p.id]);
  const url = useObjectUrl(isVideo ? blob : blob ?? thumb);
  const missingLocal = loaded && !blob && p.loc !== 'none';
  const remoteOnly = p.loc === 'none' || missingLocal;
  const when = new Date(p.capturedAt).toLocaleString('id-ID');

  async function grabFrame() {
    setFrameBusy(true);
    try {
      const r = await exportVideoFrame(p, vidRef.current?.currentTime ?? 0, vidRef.current);
      toast(`Frame tersimpan sebagai foto: ${r.filename}`, 'ok', 4500);
    } catch (e: any) { toast(e?.message ?? 'Gagal mengambil frame.', 'err', 4500); }
    finally { setFrameBusy(false); }
  }

  /** R58: konversi WebM → MP4 (salinan baru) — jalur perbaikan video iPhone.
   *  Pipeline = editor video tanpa edit (identitas): H.264 + AAC + muxer MP4;
   *  tombol hanya muncul di perangkat yang sanggup (gerbang veConv — mesin MP4). */
  async function runConvert() {
    setCvErr(''); setCvPct(0); setCvLabel('Menyiapkan…'); setCvBusy(true);
    try { vidRef.current?.pause(); } catch { /* */ }
    try {
      let src = blob;
      if (!src) {
        setCvLabel('Mengunduh video dari cloud…');
        src = await downloadFull(p);
      }
      if (!src) throw new Error('Video tidak tersedia. Periksa koneksi lalu coba lagi.');
      const r = await convertVideoToMp4(src, (pct, stage) => { setCvPct(pct); setCvLabel(stage); });
      setCvLabel('Menyimpan…');
      const saved = await saveEditedVideo(p, r.blob, '_mp4', r.mime);
      toast(`Konversi tersimpan: ${saved.filename}${r.audioKept ? '' : ' (tanpa suara — kebijakan browser)'}`, 'ok', 5000);
      setVtool(null);
    } catch (e: any) {
      setCvErr(e?.message ?? 'Gagal mengonversi video.');
    } finally {
      setCvBusy(false); setCvPct(null);
    }
  }
  // Rilis 20: ambil suara video → rekaman audio WAV baru (video asli utuh).
  async function runExtract() {
    setExtErr('');
    setExtBusy(true);
    setExtPct(null);
    setExtLabel('Menyiapkan…');
    try {
      vidRef.current?.pause();
    } catch { /* */ }
    try {
      let src = blob;
      if (!src) {
        setExtLabel('Mengunduh video dari cloud…');
        src = await downloadFull(p);
      }
      if (!src) throw new Error('Video tidak tersedia. Periksa koneksi lalu coba lagi.');
      const r = await extractAudioWav(src, (label, pct) => { setExtLabel(label); setExtPct(pct); });
      const saved = await saveAudioCopy(p, r.blob);
      toast(`Rekaman audio tersimpan: ${saved.filename}`, 'ok', 5000);
      setExtOpen(false);
    } catch (e: any) {
      setExtErr(e?.message ?? 'Gagal mengambil suara video.');
    } finally {
      setExtBusy(false);
      setExtPct(null);
    }
  }
  // R25: bersihkan suara (audio/video) → salinan WAV mono 32 kHz, derau diredam AI.
  async function runDenoise() {
    setDnErr('');
    setDnBusy(true);
    setDnPct(null);
    setDnLabel('Menyiapkan…');
    try {
      vidRef.current?.pause();
    } catch { /* */ }
    try {
      let src = blob;
      if (!src) {
        setDnLabel('Mengunduh media dari cloud…');
        src = await downloadFull(p);
      }
      if (!src) throw new Error('Media tidak tersedia. Periksa koneksi lalu coba lagi.');
      const r = await denoiseToWav(src, dnLevel, (label, pct) => { setDnLabel(label); setDnPct(typeof pct === 'number' ? pct : null); });
      setDnLabel('Menyimpan…');
      const saved = await saveDenoisedAudio(p, r.blob);
      toast(`Suara bersih tersimpan: ${saved.filename}`, 'ok', 5000);
      setDnOpen(false);
    } catch (e: any) {
      setDnErr(e?.message ?? 'Gagal membersihkan suara.');
    } finally {
      setDnBusy(false);
      setDnPct(null);
    }
  }
  // R26: baca teks di foto -> tampil + salin (foto asli tidak berubah).
  async function runOcr() {
    setOcrErr('');
    setOcrBusy(true);
    setOcrPct(null);
    setOcrText('');
    setOcrLabel('Menyiapkan…');
    try {
      let src = blob;
      if (!src) {
        setOcrLabel('Mengunduh foto dari cloud…');
        src = await downloadFull(p);
      }
      if (!src) throw new Error('Foto tidak tersedia. Periksa koneksi lalu coba lagi.');
      const text = await ocrPhoto(src, (label, pct) => { setOcrLabel(label); setOcrPct(typeof pct === 'number' ? pct : null); });
      setOcrText(text);
    } catch (e: any) {
      setOcrErr(e?.message ?? 'Gagal membaca teks.');
    } finally {
      setOcrBusy(false);
      setOcrPct(null);
    }
  }
  /** R30: simpan/perbarui teks foto ini ke korpus pencarian (lokal). */
  async function doSaveOcr() {
    setOcrSaveErr('');
    setOcrSaveBusy(true);
    try { await onSaveOcr(ocrText); }
    catch (e: any) { setOcrSaveErr(e?.message ?? 'Gagal menyimpan teks.'); }
    finally { setOcrSaveBusy(false); }
  }
  /** R32: minta saran label pintar untuk foto ini (mesin AI di perangkat). */
  async function runSlSuggest() {
    setDslErr(''); setDslBusy(true); setDslPct(null); setDslLbl('Menyiapkan mesin label…');
    try {
      const sug = await onSuggestSl((l, pct) => { setDslLbl(l); setDslPct(typeof pct === 'number' ? pct : null); });
      setDslSug(sug);
      setDslPick(new Set(sug.map((s) => s.label)));
    } catch (e: any) { setDslErr(e?.message ?? 'Gagal menghitung saran label.'); }
    finally { setDslBusy(false); setDslPct(null); }
  }
  /** R32: simpan label terpilih untuk foto ini. */
  async function doSaveSl() {
    setDslErr('');
    try {
      await onSaveSl([...dslPick]);
      setDslSug(null);
    } catch (e: any) { setDslErr(e?.message ?? 'Gagal menyimpan label.'); }
  }
  return (
    <div className={`modal${pane ? ' dp' : ''}`} onClick={onClose}>
      {/* R36: tombol tutup eksplisit — klik backdrop & Esc tetap bisa.
          R107: tombol tutup PINDAH ke kepala kartu (dulu ✕ melayang sendirian
          di pojok kanan atas) + usap kartu ke bawah juga menutup (efek .sheetRef
          di atas). R108 (permintaan staf): pindah LAGI ke KANAN tombol panah
          (Berikutnya) + dibuat MERAH — kerap salah ketuk saat mau pindah
          item; merah = jelas itu tombol tutup. Kartu pil kepala galeri kini
          send-to-back (z 45 < modal z 50) — tidak lagi menutupi tombol ini. */}
      <div ref={sheetRef} className="sheet" onClick={(e) => e.stopPropagation()}
        style={sdY > 0 ? { transform: `translateY(${sdY}px)`, transition: 'none' } : { transition: 'transform .22s cubic-bezier(.2,.9,.25,1)' }}>
        {/* R57: kepala modal ringkas — NAMA FILE paling atas (permintaan staf),
            rincian di balik tombol (i), panah ‹ › untuk pindah antar item. */}
        <div className="dhead">
          {(hasPrev || hasNext) && (
            <button className="dnav" onClick={() => nav?.prev?.()} disabled={!hasPrev} aria-label="Item sebelumnya" title="Sebelumnya (atau usap ke kanan)"><ChevronLeft size={20} /></button>
          )}
          <b className="dfname" title={p.filename || 'Draft belum diberi nama'}>{p.filename || 'Draft belum diberi nama'}</b>
          {fmt && <span className={`vfmt ${fmt}`} title={fmt === 'webm' ? 'Format WebM — tidak dapat diputar di iPhone/iPad' : 'Format MP4 — bisa diputar di semua perangkat'}>{fmt === 'webm' ? 'WebM' : 'MP4'}</span>}
          <button className={`icon-btn ${infoOpen ? 'on' : ''}`} onClick={() => setInfoOpen((v) => !v)} aria-pressed={infoOpen} aria-label="Info detail item" title="Info detail"><Info size={17} /></button>
          {(hasPrev || hasNext) && (
            <button className="dnav" onClick={() => nav?.next?.()} disabled={!hasNext} aria-label="Item berikutnya" title="Berikutnya (atau usap ke kiri)"><ChevronRight size={20} /></button>
          )}
          {/* R108 (permintaan staf): tombol tutup paling KANAN — di KANAN tombol
              panah (Berikutnya), dulu di kirinya & kerap salah ketuk; kini juga
              MERAH (.dclose) biar jelas itu tombol tutup, bukan tombol pindah. */}
          <button className="dnav dclose" onClick={onClose} aria-label="Tutup tampilan" title="Tutup (Esc atau usap kartu ke bawah)"><X size={18} /></button>
        </div>
        {/* R57: media — usap kiri/kanan untuk pindah item (panah & papan tombol juga bisa).
            R61: saat media sedang di-zoom, usap 1 jari = GESER media (bukan pindah item). */}
        <div className="dmedia"
          onTouchStart={(e) => { const t = e.touches[0]; swipe.current = { x: t.clientX, y: t.clientY }; }}
          onTouchEnd={(e) => {
            const t0 = swipe.current; swipe.current = null;
            if (!t0 || !nav || pzRef.current?.isZoomed) return; // R61: zoom aktif → usap jangan pindah item
            const t = e.changedTouches[0];
            const dx = t.clientX - t0.x, dy = t.clientY - t0.y;
            if (Math.abs(dx) > 56 && Math.abs(dx) > Math.abs(dy) * 1.4) { if (dx < 0) nav.next?.(); else nav.prev?.(); }
          }}>
          {audio ? (
            <audio className="daud" controls preload="metadata" src={blob ? (url ?? undefined) : `/api/photos/${p.id}/content`} onLoadedMetadata={(e) => setAdur(e.currentTarget.duration)} />
          ) : (
            <div className="dzvp" ref={dzVpRef}>
              <div className="dzst" ref={dzStRef}>
                {isVideo ? (
                  <video ref={vidRef} src={blob ? (url ?? undefined) : `/api/photos/${p.id}/content`} controls playsInline preload="metadata" />
                ) : url ? <img src={url} alt={photoNames(p).join(', ')} /> : <p className="empty">{remoteOnly ? 'Foto ada di cloud. Unduh untuk melihatnya.' : 'Berkas lokal tidak ditemukan.'}</p>}
              </div>
              {(isVideo || url) && (
                <div className="dzctl" role="toolbar" aria-label="Zoom media">
                  <button className="dzb" type="button" onClick={() => pzRef.current?.zoomBy(1 / 1.3)} aria-label="Perkecil" title="Perkecil"><ZoomOut size={15} /></button>
                  <button className={`dzb dzlab${dzLabel !== '1×' ? ' on' : ''}`} type="button" onClick={() => pzRef.current?.reset()} aria-label="Kembalikan ke ukuran penuh" title="Kembali 1×">{dzLabel}</button>
                  <button className="dzb" type="button" onClick={() => pzRef.current?.zoomBy(1.3)} aria-label="Perbesar" title="Perbesar"><ZoomIn size={15} /></button>
                </div>
              )}
            </div>
          )}
        </div>
        {/* R58: video WebM — catatan jujur di bawah media (badge + arah solusi).
            Di perangkat yang tak bisa konversi (iPhone), petunjuk mengarah ke Android/PC. */}
        {isVideo && fmt === 'webm' && (
          <p className="webm-note"><AlertTriangle size={15} aria-hidden="true" />{webmHint(fmt, veConv)}</p>
        )}
        {/* R57: foto — editor + unduh berdampingan 2 KOLOM (permintaan staf:
            ringkas); penjelasan lengkap ada di kepala modal editor itu sendiri. */}
        {!isVideo && !audio && (blob || p.state === 'synced') && (
          <div className="dtwo">
            <button className="btn" onClick={() => setPeOpen(true)} title="Buka editor foto — putar/pangkas/perbaiki; hasil = salinan baru" aria-label="Buka editor foto"><Crop size={17} />Editor</button>
            <button className="btn" disabled={dl} onClick={async () => {
              setDl(true);
              try {
                if (remoteOnly) { setBlob(await downloadFull(p)); toast('Foto asli tersimpan di perangkat ini.', 'ok'); }
                else { const okE = await exportPhoto(p); toast(okE ? 'Foto asli diunduh' : 'Gagal mengekspor', okE ? 'ok' : 'err'); }
              } catch (e: any) { toast(e?.status === 0 ? 'Tidak ada koneksi.' : e?.message || 'Gagal mengunduh foto.', 'err'); }
              finally { setDl(false); }
            }} title={remoteOnly ? 'Unduh foto asli ke perangkat ini' : 'Unduh / ekspor foto asli'} aria-label="Unduh foto asli"><Download size={17} />{dl ? 'Memuat…' : 'Unduh'}</button>
          </div>
        )}
        {isVideo && (blob
          ? <Suspense fallback={<div className="hint" style={{ marginTop: 8 }}>Menyiapkan strip video…</div>}>
              <FrameStrip blob={blob} playerRef={vidRef} onGrab={grabFrame} grabBusy={frameBusy}
                grabLabel="Jadikan foto di posisi ini (strip film)" onReady={setVdur} />
            </Suspense>
          : <button className="btn block" style={{ marginTop: 8 }} disabled={frameBusy} onClick={grabFrame}>
              <Camera size={16} />{frameBusy ? 'Mengambil frame… (video besar bisa lama)' : 'Jadikan foto frame saat ini (posisi pemutar)'}
            </button>
        )}
        {/* R57: alat video jadi STRIP IKON ringkas (permintaan staf: dulu 4 panel
            menumpuk & berantakan) — ketuk ikon untuk membuka panelnya, satu
            panel terbuka pada satu waktu. */}
        {isVideo && (
          <div className="dtools" role="toolbar" aria-label="Alat video">
            <button className={`btn ico${vtool === 'tag' ? ' primary' : ''}`} onClick={() => setVtool((v) => (v === 'tag' ? null : 'tag'))} aria-pressed={vtool === 'tag'} title="Tag momen — tandai detik penting, ketuk chip utk lompat" aria-label="Tag momen video"><Tag size={17} /></button>
            {(editorPcOk() || !!veEng) && (
              <button className={`btn ico${vtool === 'editor' ? ' primary' : ''}`} onClick={() => setVtool((v) => (v === 'editor' ? null : 'editor'))} aria-pressed={vtool === 'editor'} title={editorPcOk() ? 'Editor video (OpenReel) — ala CapCut: linimasa multi-jalur, teks, transisi, efek, musik, ekspor MP4; semua diproses di PC ini' : 'Studio video — di HP ini: potong, teks, takarir, blur privasi, musik, tanda air (ala CapCut)'} aria-label="Editor video"><Clapperboard size={17} /></button>
            )}
            {veConv && fmt === 'webm' && (
              <button className={`btn ico${vtool === 'convert' ? ' primary' : ''}`} onClick={() => setVtool((v) => (v === 'convert' ? null : 'convert'))} aria-pressed={vtool === 'convert'} title="Konversi ke MP4 — salinan baru yang bisa diputar di iPhone/iPad" aria-label="Konversi ke MP4"><FileVideo size={17} /></button>
            )}
            <button className={`btn ico${vtool === 'sound' ? ' primary' : ''}`} onClick={() => setVtool((v) => (v === 'sound' ? null : 'sound'))} aria-pressed={vtool === 'sound'} title="Ambil suaranya — rekaman audio WAV baru dari video" aria-label="Ambil suaranya (WAV)"><Music size={17} /></button>
            {ai.denoise && denoiseSupported() && (
              <button className={`btn ico${vtool === 'clean' ? ' primary' : ''}`} onClick={() => setVtool((v) => (v === 'clean' ? null : 'clean'))} aria-pressed={vtool === 'clean'} title="Bersihkan suaranya — redam derau AI di perangkat" aria-label="Bersihkan suaranya"><Sparkles size={17} /></button>
            )}
          </div>
        )}
        {/* R57: audio — alat peredam derau juga jadi strip ikon. */}
        {audio && ai.denoise && denoiseSupported() && (blob || p.state === 'synced') && (
          <div className="dtools" role="toolbar" aria-label="Alat audio">
            <button className={`btn ico${vtool === 'clean' ? ' primary' : ''}`} onClick={() => setVtool((v) => (v === 'clean' ? null : 'clean'))} aria-pressed={vtool === 'clean'} title="Bersihkan suaranya — redam derau AI di perangkat" aria-label="Bersihkan suaranya"><Sparkles size={17} /></button>
          </div>
        )}
        {isVideo && vtool === 'tag' && (
          <div className="panel" style={{ marginTop: 10, marginBottom: 0 }}>
            <b><Tag size={15} /> Tag momen video<InfoDot title="Tag momen video" text={'Tandai detik penting (cth: sambutan, penampilan) — ketuk chip untuk melompat ke posisi itu. Tersimpan di perangkat ini, tidak diunggah.'} /></b>
            <div className="row" style={{ marginTop: 8 }}>
              <input className="input" style={{ flex: 1, minWidth: 0 }} maxLength={24} value={momLabel}
                onChange={(e) => setMomLabel(e.target.value)} placeholder="nama momen (opsional)" aria-label="Nama momen" />
              <button className="btn" onClick={() => {
                const t = vidRef.current?.currentTime ?? 0;
                const r = addMoment(p.id, t, momLabel);
                if (!r.ok) { toast(r.error, 'err'); return; }
                setMoments(r.tags); setMomLabel('');
                toast(`Tag ${fmtTs(t)} ditambahkan`, 'ok', 1600);
              }}><Tag size={16} />Tandai posisi pemutar</button>
            </div>
            {moments.length > 0 && (
              <div className="momchips" style={{ marginTop: 8 }}>
                {moments.map((m) => (
                  <span key={m.t} className="momchip">
                    <button className="momjump" title="Lompat ke posisi ini"
                      onClick={() => { const v = vidRef.current; if (v) { v.currentTime = m.t; v.play().catch(() => { }); } }}>
                      [{fmtTs(m.t)}]{m.label ? ` ${m.label}` : ''}
                    </button>
                    <button className="momdel" aria-label={`Hapus tag ${fmtTs(m.t)}`}
                      onClick={() => setMoments(removeMoment(p.id, m.t))}>×</button>
                  </span>
                ))}
              </div>
            )}
          </div>
        )}
        {/* R112+R115: EDITOR VIDEO (PC) — OpenReel, aplikasi terpisah ala CapCut
            di /editor/ (dist dibangun CI: .github/workflows/editor-build.yml).
            Semua editing diproses DI PC ini — tidak ada media yang diunggah.
            R116: tombol KIRIM VIDEO INI — video masuk otomatis ke panel media
            editor (jembatan BroadcastChannel, tanpa lewat server). */}
        {isVideo && editorPcOk() && (blob || p.state === 'synced') && vtool === 'editor' && (
          <div className="panel" style={{ marginTop: 10, marginBottom: 0 }}>
            <b><Clapperboard size={15} /> Editor video (OpenReel) — ala CapCut, tanpa langganan</b>
            <p className="hint">Editor video lengkap: linimasa multi-jalur, teks &amp; takarir, transisi, efek, keyframe, musik, ekspor MP4 — semuanya diproses DI PC ini, video tidak pernah diunggah. Video asli tidak pernah berubah.</p>
            <div className="row wrap" style={{ marginTop: 8 }}>
              <button className="btn primary" onClick={goEditor}><Clapperboard size={16} />Buka Editor</button>
              <button className="btn" disabled={edBusy} onClick={() => onSendEditor(p)} title="Video masuk otomatis ke panel media Editor — tab baru terbuka bila editor belum terbuka">{edBusy ? 'Mengirim…' : 'Kirim video ini ke Editor'}</button>
            </div>
          </div>
        )}
        {/* R116: STUDIO VIDEO (HP) — editor built-in ala CapCut, dipulihkan dari
            R109-R111 (OpenReel PC-saja; di HP tampilannya rusak). Render di HP
            ini (webcodecs/realtime) atau antrean render server. */}
        {isVideo && !editorPcOk() && !!veEng && vtool === 'editor' && (
          <div className="panel" style={{ marginTop: 10, marginBottom: 0 }}>
            <b><Clapperboard size={15} /> Studio video — di HP ini (ala CapCut)</b>
            <p className="hint">Potong, teks, takarir, blur privasi, musik, tanda air — linimasa yang bisa diseret &amp; dicubit-zoom, diproses DI HP ini (offline pun bisa; antrean render server juga tersedia). Editor penuh (multi-jalur, transisi, efek) tetap di PC. Video asli tidak berubah — hasil = salinan baru.</p>
            <button className="btn primary" style={{ marginTop: 8 }} onClick={() => onStudio(p)}><Sparkles size={16} />Buka Studio video</button>
          </div>
        )}
        {/* R58: konversi WebM -> MP4 — perbaikan video iPhone (salinan baru _mp4). */}
        {isVideo && fmt === 'webm' && veConv && (blob || p.state === 'synced') && vtool === 'convert' && (
          <div className="panel" style={{ marginTop: 10, marginBottom: 0 }}>
            <b><FileVideo size={15} /> Konversi ke MP4 (salinan baru)<InfoDot title="Konversi ke MP4 (salinan baru)" text={'Video WebM tidak bisa diputar di iPhone/iPad. Konversi ini membuat SALINAN BARU berformat MP4 (nama berakhiran _mp4) yang bisa diputar di semua perangkat — video asli tidak berubah dan tetap tersimpan. Diproses di perangkat ini dengan WebCodecs: video digambar ulang mengikuti tingkat kompresi workspace, suara ikut bila browser mengizinkan, proses kira-kira selama durasi video (biarkan layar menyala).'} /></b>
            <p className="hint">Salinan MP4 langsung ikut antre unggah seperti media baru.</p>
            {(() => { const pl = vdur != null ? planVideoEdit(vdur, videoSpec()) : null; return pl
              ? (pl.ok
                ? <p className="hint">Video ini {fmtDur(vdur ?? 0)} — perkiraan hasil ±{(pl.estBytes / 1e6).toFixed(0)} MB. Layar harus tetap menyala selama proses.</p>
                : <p className="err-text" role="alert">{pl.error}</p>)
              : <p className="hint">Durasi belum terbaca — proses tetap bisa jalan; batas aman diperiksa ulang saat mulai.</p>; })()}
            {cvErr && <p className="err-text" role="alert">{cvErr}</p>}
            {cvBusy ? (
              <div style={{ marginTop: 10 }}>
                {cvPct != null ? (
                  <>
                    <div className="meter" role="progressbar" aria-valuenow={cvPct} aria-valuemin={0} aria-valuemax={100} aria-label="Progres konversi"><div style={{ width: `${cvPct}%` }} /></div>
                    <p className="hint">{cvLabel} {cvPct}% — jangan tutup layar ini.</p>
                  </>
                ) : <p className="hint">{cvLabel} — jangan tutup layar ini.</p>}
              </div>
            ) : (
              <div className="row" style={{ marginTop: 10 }}>
                <button className="btn primary" disabled={vdur != null && !planVideoEdit(vdur, videoSpec()).ok} onClick={runConvert}><FileVideo size={16} />Konversi &amp; simpan</button>
              </div>
            )}
          </div>
        )}
        {isVideo && (blob || p.state === 'synced') && vtool === 'sound' && (
          <div className="panel" style={{ marginTop: 10, marginBottom: 0 }}>
            <b><Music size={15} /> Ambil suaranya (WAV)<InfoDot title="Ambil suaranya (WAV)" text={'Membuat REKAMAN AUDIO BARU dari suara video — video asli tidak berubah. Hasil: WAV mono 32 kHz (±2 MB/menit), langsung ikut antre unggah seperti media lain.'} /></b>
            {!extOpen ? (
              <button className="btn" style={{ marginTop: 8 }} disabled={vdur == null || extBusy} onClick={() => { setExtErr(''); setExtOpen(true); }}>
                {vdur == null ? 'Durasi belum terbaca…' : `Ambil suara ${fmtDur(vdur)} → ±${(wavBytesFor(vdur) / 1e6).toFixed(1)} MB`}
              </button>
            ) : extBusy ? (
              <div style={{ marginTop: 10 }}>
                {extPct != null ? (
                  <>
                    <div className="meter" role="progressbar" aria-valuenow={extPct} aria-valuemin={0} aria-valuemax={100} aria-label="Progres ekstrak audio"><div style={{ width: `${extPct}%` }} /></div>
                    <p className="hint">{extLabel} {extPct}% — jangan tutup layar ini.</p>
                  </>
                ) : <p className="hint">{extLabel}</p>}
              </div>
            ) : (
              <>
                {(() => { const pl = planExtract(vdur ?? 0); return pl.ok
                  ? <p className="hint">Video ini {fmtDur(vdur ?? 0)} — perkiraan hasil ±{(pl.bytes / 1e6).toFixed(1)} MB (mono 32 kHz).</p>
                  : <p className="err-text" role="alert">{pl.error}</p>; })()}
                {extErr && <p className="err-text" role="alert">{extErr}</p>}
                <div className="row" style={{ marginTop: 10 }}>
                  <button className="btn primary" disabled={vdur == null || !planExtract(vdur ?? 0).ok} onClick={runExtract}><Music size={16} />Ekstrak &amp; simpan</button>
                  <button className="btn" onClick={() => setExtOpen(false)}>Batal</button>
                </div>
              </>
            )}
          </div>
        )}
        {(audio || isVideo) && ai.denoise && denoiseSupported() && (blob || p.state === 'synced') && vtool === 'clean' && (
          <div className="panel" style={{ marginTop: 10, marginBottom: 0 }}>
            <b><Sparkles size={15} /> Bersihkan suaranya (peredam derau)<InfoDot title="Bersihkan suaranya (peredam derau)" text={'Membuat SALINAN AUDIO BARU dengan derau latar diredam AI di perangkat ini — media asli tidak berubah. Dirancang untuk SUARA BICARA (pidato, sambutan, wawancara); musik atau bunyi non-bicara bisa ikut teredam. Hasil: WAV mono 32 kHz (±2 MB/menit), langsung ikut antre unggah. Pemakai pertama mengunduh ±24 MB (mesin + model) — selanjutnya tersimpan di perangkat.'} /></b>
            {!dnOpen ? (
              <button className="btn" style={{ marginTop: 8 }} disabled={dnBusy || (isVideo ? vdur : adur) == null} onClick={() => { setDnErr(''); setDnOpen(true); }}>
                {(isVideo ? vdur : adur) == null ? 'Durasi belum terbaca…' : `Bersihkan suara ${fmtDur((isVideo ? vdur : adur) ?? 0)}…`}
              </button>
            ) : dnBusy ? (
              <div style={{ marginTop: 10 }}>
                {dnPct != null ? (
                  <>
                    <div className="meter" role="progressbar" aria-valuenow={dnPct} aria-valuemin={0} aria-valuemax={100} aria-label="Progres bersihkan suara"><div style={{ width: `${dnPct}%` }} /></div>
                    <p className="hint">{dnLabel} {dnPct}% — jangan tutup layar ini.</p>
                  </>
                ) : <p className="hint">{dnLabel} — jangan tutup layar ini.</p>}
              </div>
            ) : (
              <>
                <p className="fs-section">Tingkat peredaman</p>
                <div className="row wrap">
                  {DENOISE_LEVELS.map((lv) => (
                    <button key={lv.id} className={`chip ${dnLevel === lv.id ? 'sel' : ''}`} disabled={dnBusy} onClick={() => setDnLevel(lv.id)}>{lv.label}</button>
                  ))}
                </div>
                <p className="hint">{DENOISE_LEVELS.find((x) => x.id === dnLevel)?.note}</p>
                {(() => { const pl = planDenoise((isVideo ? vdur : adur) ?? 0); return pl.ok
                  ? <p className="hint">Media ini {fmtDur((isVideo ? vdur : adur) ?? 0)} — perkiraan hasil ±{(pl.bytes / 1e6).toFixed(1)} MB (mono 32 kHz). Layar harus tetap menyala selama proses.</p>
                  : <p className="err-text" role="alert">{pl.error}</p>; })()}
                {dnErr && <p className="err-text" role="alert">{dnErr}</p>}
                <div className="row" style={{ marginTop: 10 }}>
                  <button className="btn primary" disabled={!planDenoise((isVideo ? vdur : adur) ?? 0).ok} onClick={runDenoise}><Sparkles size={16} />Bersihkan &amp; simpan</button>
                  <button className="btn" onClick={() => setDnOpen(false)}>Batal</button>
                </div>
              </>
            )}
          </div>
        )}
        {!isVideo && !audio && false && twinPeers && twinPeers.length > 0 && ( /* R99: cari kembar dipensiunkan */
          <div className="panel" style={{ marginTop: 10, marginBottom: 0 }}>
            <b><Copy size={15} /> Foto kembar terdeteksi<InfoDot title="Foto kembar terdeteksi" text={`${twinPeers.length} foto lain di galeri ini terindikasi nyaris sama (retake, dobel unggah, salinan) — berdasarkan sidik jari visual yang dihitung di perangkat ini. Periksa dan hapus yang tidak diperlukan lewat menu tiap foto; penanda ini hanya tersimpan di perangkat ini, foto asli tidak berubah.`} /></b>
            <div>
              {twinPeers.slice(0, 10).map((t) => <span key={t.id} className="twin-peer">{t.name} · {new Date(t.at).toLocaleDateString('id-ID')}</span>)}
              {twinPeers.length > 10 && <span className="twin-peer">+{twinPeers.length - 10} lagi</span>}
            </div>
          </div>
        )}
        {!isVideo && !audio && ai.labels && smartSupported() && (
          <div className="panel" style={{ marginTop: 10, marginBottom: 0 }}>
            <b><Tags size={15} /> Label pintar (AI)<InfoDot title="Label pintar (AI)" text={'Saran label otomatis (mis. upacara, menggambar, dokumen) dihitung dari teks foto — nama, kelas, catatan, dan hasil Baca teks bila ada — dengan mesin AI DI PERANGKAT ini. Label tersimpan hanya di perangkat ini (TIDAK diunggah) dan bisa difilter lewat baris chip di galeri. Pemakai pertama mengunduh ±163 MB (sekali saja — lewat wifi).'} /></b>
            {slEntry && slEntry.labels.length > 0 && (
              <div className="sl-row">{slEntry.labels.map((l) => <span key={l} className="sl-tag sel"><Tags size={11} aria-hidden="true" />{l}</span>)}</div>
            )}
            {slEntry && slEntry.labels.length === 0 && <p className="hint">Sudah dianalisis — belum ada label yang cocok (teks foto ini terlalu minim).</p>}
            {dslSug ? (
              <>
                <p className="fs-section">{dslSug.length ? `Saran (${dslSug.length}) — pilih yang cocok lalu simpan` : 'Tidak ada saran'}</p>
                {dslSug.length === 0 && <p className="hint">Tidak ada label yang cukup mirip — teks foto ini terlalu minim. Tambah catatan atau jalankan Indeks teks dulu.</p>}
                <div className="sl-row">
                  {dslSug.map((s) => (
                    <button key={s.label} className={`sl-tag${dslPick.has(s.label) ? ' sel' : ''}`} onClick={() => setDslPick((m) => { const n = new Set(m); if (n.has(s.label)) n.delete(s.label); else n.add(s.label); return n; })}
                      aria-pressed={dslPick.has(s.label)}>{s.label} <span className="sl-sim">{Math.round(s.sim * 100)}%</span></button>
                  ))}
                </div>
                <div className="row wrap" style={{ marginTop: 8 }}>
                  <button className="btn primary" disabled={!dslPick.size} onClick={() => void doSaveSl()}><Tags size={16} />Simpan {dslPick.size} label</button>
                  <button className="btn" disabled={dslBusy} onClick={() => { setDslSug(null); setDslErr(''); }}>Tutup saran</button>
                </div>
              </>
            ) : dslBusy ? (
              <div style={{ marginTop: 10 }}>
                {dslPct != null ? (
                  <>
                    <div className="meter" role="progressbar" aria-valuenow={dslPct} aria-valuemin={0} aria-valuemax={100} aria-label="Progres label pintar"><div style={{ width: `${dslPct}%` }} /></div>
                    <p className="hint">{dslLbl} {dslPct}% — jangan tutup layar ini.</p>
                  </>
                ) : <p className="hint">{dslLbl} — jangan tutup layar ini.</p>}
              </div>
            ) : (
              <div className="row wrap" style={{ marginTop: 10 }}>
                <button className="btn primary" onClick={runSlSuggest}><Tags size={16} />{slEntry ? 'Sarankan ulang' : 'Sarankan label'}</button>
                {slEntry && slEntry.labels.length > 0 && (
                  <button className="btn danger" onClick={async () => {
                    if (await appConfirm('Label tersimpan pada foto ini akan dihapus dari perangkat ini. Foto aslinya tidak berubah.', { title: 'Hapus label pintar?', okLabel: 'Hapus label', danger: true })) {
                      try { await onDeleteSl(); setDslSug(null); } catch { toast('Gagal menghapus label.', 'err'); }
                    }
                  }}><Trash2 size={16} />Hapus label</button>
                )}
              </div>
            )}
            {dslErr && <p className="err-text" role="alert">{dslErr}</p>}
          </div>
        )}
        {!isVideo && !audio && ai.ocr && ocrSupported() && (blob || p.state === 'synced') && (
          <div className="panel" style={{ marginTop: 10, marginBottom: 0 }}>
            <b><FileText size={15} /> Baca teks di foto (OCR)<InfoDot title="Baca teks di foto (OCR)" text={'Mengubah tulisan di foto (pengumuman, spanduk, dokumen, papan tulis) menjadi teks yang bisa disalin — foto asli tidak berubah dan hasilnya TIDAK diunggah: tersimpan hanya di perangkat ini supaya bisa dicari lewat kotak pencarian galeri. Pemakai pertama mengunduh ±5 MB (mesin + data bahasa Indonesia), selanjutnya tersimpan di perangkat. Paling akurat untuk teks cetak yang jelas dan terang; tulisan tangan hasilnya sering berantakan — sunting hasilnya sebelum disimpan bila perlu.'} /></b>
            {ocrEntry && (
              <p className="ocr-saved"><FileText size={13} /> Terindeks pencarian — {ocrEntry.words} kata · {new Date(ocrEntry.at).toLocaleDateString('id-ID')}</p>
            )}
            {ocrBusy ? (
              <div style={{ marginTop: 10 }}>
                {ocrPct != null ? (
                  <>
                    <div className="meter" role="progressbar" aria-valuenow={ocrPct} aria-valuemin={0} aria-valuemax={100} aria-label="Progres baca teks"><div style={{ width: `${ocrPct}%` }} /></div>
                    <p className="hint">{ocrLabel} {ocrPct}% — jangan tutup layar ini.</p>
                  </>
                ) : <p className="hint">{ocrLabel} — jangan tutup layar ini.</p>}
              </div>
            ) : ocrText ? (
              <>
                <p className="fs-section">{ocrEntry ? 'Teks tersimpan — sunting bila perlu lalu perbarui' : 'Hasil'} ({countWords(ocrText)} kata) — periksa dulu sebelum dipakai</p>
                <textarea className="input" value={ocrText} spellCheck={false} onChange={(e) => setOcrText(e.target.value)}
                  style={{ height: 'auto', minHeight: 120, resize: 'vertical', fontSize: 13, lineHeight: 1.45 }}
                  aria-label="Hasil baca teks — bisa disunting sebelum disimpan" />
                <div className="row wrap" style={{ marginTop: 8 }}>
                  <button className="btn primary" disabled={ocrSaveBusy || !ocrText.trim()} onClick={() => void doSaveOcr()}>
                    {ocrSaveBusy ? 'Menyimpan…' : ocrEntry ? 'Perbarui teks tersimpan' : 'Simpan ke pencarian'}
                  </button>
                  <button className="btn" disabled={ocrSaveBusy} onClick={async () => { const ok = await copyText(ocrText); toast(ok ? 'Teks tersalin ke papan klip' : 'Gagal menyalin — salin manual dari kotak hasil', ok ? 'ok' : 'err'); }}><Copy size={16} />Salin teks</button>
                  {ocrEntry ? (
                    <button className="btn danger" disabled={ocrSaveBusy} onClick={async () => {
                      if (await appConfirm(`Teks ${ocrEntry.words} kata pada foto ini akan dihapus dari perangkat ini. Foto aslinya tidak berubah.`, { title: 'Hapus teks dari pencarian?', okLabel: 'Hapus teks', danger: true })) {
                        try { await onDeleteOcr(); } catch { toast('Gagal menghapus teks.', 'err'); }
                      }
                    }}><Trash2 size={16} />Hapus dari pencarian</button>
                  ) : (
                    <button className="btn" disabled={ocrSaveBusy} onClick={() => setOcrText('')}>Hapus hasil</button>
                  )}
                  <button className="btn" disabled={ocrSaveBusy} onClick={runOcr}><RefreshCw size={16} />Baca ulang</button>
                </div>
                {ocrSaveErr && <p className="err-text" role="alert">{ocrSaveErr}</p>}
              </>
            ) : (
              <>
                {ocrErr && <p className="err-text" role="alert">{ocrErr}</p>}
                <div className="row wrap" style={{ marginTop: 10 }}>
                  <button className="btn primary" onClick={runOcr}><FileText size={16} />Baca teks di foto ini</button>
                </div>
                {ocrEntry && <p className="hint">Sudah ada teks tersimpan — baca ulang hanya mengisi kotak hasil; teks tersimpan baru berubah setelah ditekan Perbarui.</p>}
              </>
            )}
          </div>
        )}
        {audio && remoteOnly && (
          <button className="btn block" style={{ marginTop: 8 }} disabled={dl} onClick={async () => {
            setDl(true);
            try { setBlob(await downloadFull(p)); }
            catch (e: any) { toast(e?.status === 0 ? 'Tidak ada koneksi.' : e?.message || 'Gagal mengunduh audio.', 'err'); }
            finally { setDl(false); }
          }}><Download size={18} />{dl ? 'Mengunduh…' : 'Simpan salinan audio di perangkat ini (untuk offline)'}</button>
        )}
        {isVideo && !blob && (
          <button className="btn block" style={{ marginTop: 8 }} disabled={dl} onClick={async () => {
            setDl(true);
            try { setBlob(await downloadFull(p)); }
            catch (e: any) { toast(e?.status === 0 ? 'Tidak ada koneksi.' : e?.message || 'Gagal mengunduh video.', 'err'); }
            finally { setDl(false); }
          }}><Download size={18} />{dl ? 'Menyimpan…' : 'Simpan salinan di perangkat ini (untuk offline)'}</button>
        )}
        {/* R57: rincian item di balik tombol (i) di kepala — modal tetap ringkas. */}
        {infoOpen && (
          <div className="dinfo">
            <div className="kv"><span>Jenis</span><b>{audio ? 'Audio' : isVideo ? 'Video' : 'Foto'}</b></div>
            <div className="kv"><span>Nama</span><b>{photoNames(p).join(', ') || '—'}</b></div>
            <div className="kv"><span>Kelas / Project</span><b>{[p.className, p.activityName].filter(Boolean).join(' · ') || '—'}</b></div>
            {p.note && <div className="kv"><span>Catatan</span><b>{p.note}</b></div>}
            {folderName && <div className="kv"><span>Folder</span><b>{folderName}</b></div>}
            <div className="kv"><span>Diambil</span><b>{when}</b></div>
            <div className="kv"><span>Ukuran</span><b>{formatBytes(p.size)}</b></div>
            <div className="kv"><span>Perangkat</span><b>{p.deviceLabel || p.deviceId.slice(0, 8)}</b></div>
            {p.gps && <div className="kv"><span>Tanda lokasi</span><b><MapPin size={13} style={{ verticalAlign: -2 }} /> ±{Math.round(p.gps.acc)} m — {new Date(p.gps.at).toLocaleDateString('id-ID')} (perangkat ini)</b></div>}
            <div className="kv"><span>Status</span><b>{label(p)}</b></div>
            {p.dupHold && <p className="err-text" role="status">Menunggu keputusan: mirip foto yang sudah ada di galeri ini (anti-dobel R50).</p>}
            {p.uploadSkip && <p className="hint">Sengaja tidak diunggah ke cloud (mirip foto lain) — tersimpan hanya di perangkat ini.</p>}
            {p.lastError && <p className="err-text">{p.lastError}</p>}
          </div>
        )}
        {/* R104: baris aksi Detail jadi STRIP IKON + LABEL TEKS di bawahnya,
            bisa DIGESER ke kiri/kanan (scroll-snap, pola .selstrip R103) —
            permintaan pengguna: staf ber-HP tak lagi menebak fungsi tiap ikon
            dan layar kecil tetap muat (menu digeser menyamping). */}
        <div className="dacts" role="toolbar" aria-label="Aksi media — geser menyamping untuk aksi lainnya">
          <button className="dact" onClick={onEdit} title={p.state === 'needs_review' ? 'Beri nama' : 'Ubah'} aria-label={p.state === 'needs_review' ? 'Beri nama' : 'Ubah'}><span className="dact-ic"><Pencil size={18} /></span><span className="dact-t">{p.state === 'needs_review' ? 'Beri nama' : 'Ubah'}</span></button>
          <button className="dact" onClick={async () => { const n = await toggleStar(p.id); if (n) toast(n.starred ? 'Ditandai favorit — ikut sinkron ke semua perangkat.' : 'Bintang favorit dilepas.', 'ok'); }} title={p.starred ? 'Batal favorit' : 'Favorit'} aria-label={p.starred ? 'Batal favorit' : 'Favorit'}><span className="dact-ic"><Star size={18} /></span><span className="dact-t">{p.starred ? 'Lepas ★' : 'Favorit'}</span></button>
          {p.state === 'synced' && ( // R90: sampah — tombol arsip/pulihkan di panel Detail
            <button className="dact" onClick={async () => { const n = await setArchived(p.id, !(p.archived ?? 0)); if (n) toast(n.archived ? 'Dipindahkan ke Sampah — bisa dipulihkan kapan saja lewat Saring → Sampah.' : 'Item dipulihkan ke galeri utama di semua perangkat.', 'ok'); }} title={p.archived ? 'Pulihkan dari sampah' : 'Masukkan ke Sampah'} aria-label={p.archived ? 'Pulihkan dari sampah' : 'Masukkan ke Sampah'}><span className="dact-ic">{!!p.archived ? <Undo2 size={18} /> : <Archive size={18} />}</span><span className="dact-t">{p.archived ? 'Pulihkan' : 'Sampah'}</span></button>
          )}
          {(p.state === 'upload_failed' || p.state === 'quota_blocked') && <button className="dact" onClick={() => { retryAll(); onClose(); }} title="Ulangi unggah ke cloud"><span className="dact-ic"><RefreshCw size={18} /></span><span className="dact-t">Coba lagi</span></button>}
          {p.dupHold && <button className="dact" onClick={async () => { await resolveDup(p.id, true); toast('Tetap dikirim — foto ikut antre unggah.', 'ok'); }} title="Tetap kirim ke cloud"><span className="dact-ic"><Upload size={18} /></span><span className="dact-t">Tetap kirim</span></button>}
          {p.dupHold && <button className="dact" onClick={async () => { await resolveDup(p.id, false); toast('Dilewati — foto tetap aman di perangkat ini dan tidak diunggah.', 'info', 5000); }} title="Lewati — simpan hanya di perangkat"><span className="dact-ic"><X size={18} /></span><span className="dact-t">Lewati</span></button>}
          {p.uploadSkip && <button className="dact" onClick={async () => { await unskipUpload(p.id); toast('Foto ikut antre dikirim ke cloud.', 'ok'); }} title="Kirim juga ke cloud"><span className="dact-ic"><Upload size={18} /></span><span className="dact-t">Kirim cloud</span></button>}
          <button className="dact" disabled={sh} onClick={async () => {
            setSh(true);
            try { shareToast(await sharePhoto(p)); }
            finally { setSh(false); }
          }} title={sh ? 'Menyiapkan…' : 'Bagikan'} aria-label={sh ? 'Menyiapkan…' : 'Bagikan'}><span className="dact-ic"><Share2 size={18} /></span><span className="dact-t">{sh ? 'Menyiapkan…' : 'Bagikan'}</span></button>
          <button className="dact" onClick={async () => { const ok = await exportPhoto(p); toast(ok ? 'Diunduh' : 'Gagal mengekspor', ok ? 'ok' : 'err'); }} title="Ekspor — unduh berkas asli ke perangkat ini" aria-label="Ekspor"><span className="dact-ic"><Download size={18} /></span><span className="dact-t">Unduh</span></button>
          {p.state === 'synced' && p.loc !== 'none' && (
            <button className="dact" disabled={lcl} onClick={async () => {
              const jenis = audio ? 'audio ini' : isVideo ? 'video ini' : 'foto ini';
              if (!(await appConfirm(`Hapus salinan lokal ${jenis} dari perangkat (±${formatBytes(p.size)})? Aman: tetap ada di cloud dan galeri tetap menampilkannya — dibuka lagi lewat unduhan cloud (perlu internet). Thumbnail kecil tetap tersimpan.`, { title: 'Hapus salinan lokal', danger: true, okLabel: 'Hapus salinan' }))) return;
              setLcl(true);
              try {
                const freed = await cleanLocalOne(p);
                toast(freed > 0 ? `Salinan lokal dihapus — ±${formatBytes(freed)} terbebaskan` : 'Sudah tidak ada salinan lokal di perangkat ini.', freed > 0 ? 'ok' : 'info');
              } catch { toast('Gagal menghapus salinan lokal. Coba lagi.', 'err'); }
              finally { setLcl(false); }
            }} title={lcl ? 'Menghapus…' : 'Hapus salinan lokal — aman, tetap ada di cloud'} aria-label="Hapus salinan lokal"><span className="dact-ic"><HardDrive size={18} /></span><span className="dact-t">{lcl ? 'Menghapus…' : 'Salinan lokal'}</span></button>
          )}
          <button className="dact danger" onClick={async () => {
            const msg = p.state === 'synced' ? 'Hapus item ini dari perangkat DAN dari cloud? Tindakan ini tidak dapat dibatalkan.' : 'Hapus item ini dari perangkat? Tindakan ini tidak dapat dibatalkan.';
            if (!(await appConfirm(msg, { title: 'Hapus item', danger: true, okLabel: 'Hapus' }))) return;
            try { await removePhoto(p.id); onClose(); } catch (e: any) { toast(e.message, 'err'); }
          }} title="Hapus" aria-label="Hapus"><span className="dact-ic"><Trash2 size={18} /></span><span className="dact-t">Hapus</span></button>
        </div>
      </div>
      {peOpen && <LazyModal><PhotoEditor p={p} onClose={() => setPeOpen(false)} onSaved={() => setPeOpen(false)} /></LazyModal>}
    </div>
  );
}

/** R50: gambar mini untuk modal tinjau kembar (pola Cell: ensureThumb + objectURL). */
function DupThumb({ p, syncTick }: { p: PhotoRec; syncTick: number | null }) {
  const [t, setT] = useState<Blob | null>(null);
  useEffect(() => {
    let ok = true;
    ensureThumb(p.id, false).then((b) => ok && setT(b));
    return () => { ok = false; };
  }, [p.id, syncTick]);
  const url = useObjectUrl(t);
  return url ? <img src={url} alt="" /> : <span className="dup-ph" aria-hidden="true">…</span>;
}

/** R50: modal tinjau foto yang ditahan anti-dobel — satu per satu dengan
 *  pembanding foto mirip yang sudah ada. Keputusan staf: "Tetap kirim" /
 *  "Lewati (simpan di perangkat)". Foto TIDAK PERNAH dihapus otomatis. */
function DupReview({ held, photos, syncTick, onClose }: { held: PhotoRec[]; photos: PhotoRec[]; syncTick: number | null; onClose: () => void }) {
  const [i, setI] = useState(0);
  const [busy, setBusy] = useState(false);
  const cur = held[Math.min(i, held.length - 1)];
  if (!cur) return null;
  const peers = (cur.dupOf ?? []).map((id) => photos.find((p) => p.id === id)).filter((p): p is PhotoRec => !!p).slice(0, 4);
  async function decide(send: boolean) {
    setBusy(true);
    try { await resolveDup(cur.id, send); }
    finally {
      setBusy(false);
      if (i + 1 < held.length) setI(i + 1); else onClose();
    }
  }
  return (
    <div className="modal" onClick={busy ? undefined : onClose}>
      <div className="sheet dup-modal" role="dialog" aria-label="Tinjau foto mirip" onClick={(e) => e.stopPropagation()}>
        <div className="row" style={{ alignItems: 'center', gap: 8 }}>
          <b style={{ flex: 1 }}>Foto mirip — {i + 1} dari {held.length}</b>
          <button className="btn" onClick={onClose} disabled={busy}><X size={16} />Tutup</button>
        </div>
        <p className="hint" style={{ margin: '6px 0 0' }}>Foto berikut terdeteksi mirip dengan foto yang sudah ada di galeri ini (sidik jari visual dihitung di perangkat; hash tidak diunggah). Periksa — kirim bila memang beda, lewati bila dobel.</p>
        <div className="dup-compare">
          <div className="dup-side">
            <DupThumb p={cur} syncTick={syncTick} />
            <b>Foto baru</b>
            <span className="hint">{photoNames(cur).join(', ') || cur.filename || 'Draft'} · {new Date(cur.capturedAt).toLocaleString('id-ID')}</span>
          </div>
          <div className="dup-side">
            <b>Mirip dengan</b>
            {peers.map((q) => (
              <div key={q.id} className="dup-peer">
                <DupThumb p={q} syncTick={syncTick} />
                <span className="hint">{photoNames(q).join(', ') || q.filename} · {q.state === 'synced' ? 'sudah di cloud' : 'ada di galeri'} · {new Date(q.capturedAt).toLocaleDateString('id-ID')}</span>
              </div>
            ))}
            {peers.length === 0 && <p className="hint">Foto pembanding sudah tidak ada di galeri.</p>}
          </div>
        </div>
        <div className="row" style={{ marginTop: 12 }}>
          <button className="btn primary" style={{ flex: 1 }} disabled={busy} onClick={() => decide(true)}><Upload size={16} />Tetap kirim</button>
          <button className="btn" style={{ flex: 1 }} disabled={busy} onClick={() => decide(false)}><X size={16} />Lewati (simpan di perangkat)</button>
        </div>
        <p className="hint" style={{ margin: '6px 0 0' }}>Foto yang dilewati tetap aman di perangkat ini — bisa dikirim nanti lewat Detail → "Kirim juga ke cloud".</p>
      </div>
    </div>
  );
}

/** Kartu QR (kanvas putih berpad 4 modul sunyi) untuk sebuah teks/URL. */
function QrCard({ text, size = 208 }: { text: string; size?: number }) {
  const ref = useRef<HTMLCanvasElement>(null);
  const [err, setErr] = useState('');
  useEffect(() => {
    const c = ref.current;
    if (!c) return;
    let m: boolean[][];
    try { m = qrMatrix(text, { ec: 'M' }); }
    catch (e: any) { setErr(e?.message ?? 'Gagal membuat QR'); return; }
    setErr('');
    const n = m.length;
    const quiet = 4;
    const dpr = window.devicePixelRatio || 1;
    const scale = Math.max(2, Math.floor((size * dpr) / (n + quiet * 2)));
    const px = (n + quiet * 2) * scale;
    c.width = px;
    c.height = px;
    c.style.width = `${size}px`;
    c.style.height = `${size}px`;
    const ctx = c.getContext('2d');
    if (!ctx) { setErr('Kanvas tidak tersedia'); return; }
    ctx.fillStyle = '#fff';
    ctx.fillRect(0, 0, px, px);
    ctx.fillStyle = '#000';
    for (let r = 0; r < n; r++) for (let col = 0; col < n; col++) if (m[r][col]) ctx.fillRect((col + quiet) * scale, (r + quiet) * scale, scale, scale);
  }, [text, size]);
  if (err) return <p className="err-text" style={{ textAlign: 'center' }}>{err}</p>;
  return <div className="albqrwrap"><canvas ref={ref} className="albqr" aria-label="Kode QR tautan" /></div>;
}

/** R45: modal "Bagikan folder" — tautan view-only dari isi folder saat ini (mesin album R17). */
function ShareLinkModal({ ready, skipped, audio, defaultTitle, onClose, onDone }: { ready: PhotoRec[]; skipped: number; audio: number; defaultTitle: string; onClose: () => void; onDone: () => void }) {
  const [title, setTitle] = useState(defaultTitle);
  const [dur, setDur] = useState<number | 'none'>(1440);
  const [custom, setCustom] = useState('');
  const [pin, setPin] = useState('');
  const [pin2, setPin2] = useState('');
  const [busy, setBusy] = useState(false);
  const [done, setDone] = useState<{ url: string; pin: string | null; label: string } | null>(null);

  const digits = (v: string) => v.replace(/\D/g, '').slice(0, 6);
  const customActive = custom.trim() !== '';
  const customMin = parseInt(custom.trim(), 10);
  const customValid = !customActive || (Number.isFinite(customMin) && customMin >= 1 && customMin <= 43200);
  const durVal: number | null = customActive ? customMin : dur === 'none' ? null : dur;
  const noExpiry = durVal === null;
  const titleCheck = validateAlbumTitle(title);
  const pinCheck = validateAlbumPin(pin);
  const pinErr = noExpiry && !pin ? 'Tautan tanpa batas waktu wajib memakai PIN.' : pin && !pinCheck.ok ? pinCheck.error : pin !== pin2 ? 'Konfirmasi PIN tidak sama.' : '';
  const canCreate = titleCheck.ok && customValid && !pinErr && !busy;
  const durLabel = customActive ? `${customMin} menit` : dur === 'none' ? 'tanpa batas waktu' : (DURATIONS.find(([m]) => m === dur)?.[1] ?? '');

  async function create() {
    if (!canCreate) return;
    setBusy(true);
    try {
      const r = await createAlbum({
        title,
        photoIds: ready.map((p) => p.id),
        durationMinutes: durVal,
        pin: pin || undefined,
      });
      setDone({ url: albumUrlAbsolute(r.url), pin: pin || null, label: durLabel });
    } catch (e: any) { toast(e?.message ?? 'Gagal membuat tautan.', 'err', 5000); }
    finally { setBusy(false); }
  }

  if (done) {
    return (
      <div className="modal" onClick={onDone}>
        <div className="sheet alb-sheet" onClick={(e) => e.stopPropagation()}>
          <b>Tautan siap dibagikan<InfoDot title="Tautan siap dibagikan" text={'Tautan berisi potret isi folder saat dibuat — item yang ditambahkan ke folder setelahnya tidak otomatis masuk. Item asli tetap utuh di arsip; penerima hanya bisa melihat &amp; mendengar (view-only), tidak bisa mengubah atau menghapus. Masa berlaku dihitung sejak tautan dibuat.'} /></b>
          <p className="hint">{ready.length} item{audio > 0 ? ` (termasuk ${audio} audio)` : ''} · {done.label} · potret isi folder saat ini</p>
          <QrCard text={done.url} />
          <div className="albcode">{done.url}</div>
          <div className="row wrap" style={{ marginTop: 10 }}>
            <button className="btn" onClick={async () => { toast(await copyText(done.url) ? 'Tautan disalin' : 'Gagal menyalin', 'ok'); }}><Copy size={16} />Salin tautan</button>
            <button className="btn" onClick={async () => {
              const text = albumShareText(titleCheck.ok ? titleCheck.v : defaultTitle, done.url, done.pin);
              try {
                if (navigator.share) { await navigator.share({ title: 'Tautan folder', text }); return; }
              } catch { return; }
              toast(await copyText(text) ? 'Teks disalin — tempel di WhatsApp' : 'Gagal menyalin', 'ok');
            }}><Share2 size={16} />Bagikan</button>
            <button className="btn" onClick={() => window.open(done.url, '_blank', 'noopener')}><ExternalLink size={16} />Buka</button>
          </div>
          {done.pin && <p className="hint" style={{ color: 'var(--warn)' }}>PIN tautan: <b>{done.pin}</b> — sampaikan PIN ini kepada penerima; tanpa PIN tautan tidak bisa dibuka.</p>}
          <button className="btn primary block" style={{ marginTop: 10 }} onClick={onDone}>Selesai</button>
        </div>
      </div>
    );
  }

  return (
    <div className="modal dlg-modal" onClick={onClose}>
      <div className="sheet alb-sheet dlg" onClick={(e) => e.stopPropagation()}>
        <b>Bagikan folder<InfoDot title="Bagikan folder" text={'Penerima tidak perlu login — cukup buka tautan (atau pindai QR). Item TIDAK disalin: tautan hanya menautkan foto/video/audio yang sudah ada di cloud. Isi tautan adalah potret folder ini saat dibuat (tanpa subfolder) — item yang ditambahkan nanti tidak otomatis masuk. Menghapus tautan tidak menghapus item asli.'} /></b>
        <p className="hint"><b>{ready.length} item siap</b> (sudah Cloud ✓){skipped > 0 ? ` · ${skipped} dilewati karena belum tersinkron ke cloud — tunggu unggahan selesai` : ''}{audio > 0 ? ` · termasuk ${audio} audio — diputar langsung di halaman publik` : ''}.</p>
        <div className="field" style={{ marginTop: 10 }}>
          <label htmlFor="albtitle">Judul tautan</label>
          <input id="albtitle" className="input" value={title} maxLength={MAX_ALBUM_TITLE}
            onChange={(e) => setTitle(e.target.value)} placeholder="cth: Dokumentasi Kelas 6A — Pramuka" />
          {!titleCheck.ok && title !== '' && <p className="err-text">{titleCheck.ok ? '' : titleCheck.error}</p>}
        </div>
        <div className="field">
          <label>Masa berlaku tautan</label>
          <div className="row wrap">
            {DURATIONS.map(([m, l]) => (
              <button key={m} className={`chip ${!customActive && dur === m ? 'sel' : ''}`} onClick={() => { setDur(m); setCustom(''); }}>{l}</button>
            ))}
            <button className={`chip ${!customActive && dur === 'none' ? 'sel' : ''}`} onClick={() => { setDur('none'); setCustom(''); }}>Tanpa batas (PIN)</button>
          </div>
          <input className="input" style={{ marginTop: 8 }} inputMode="numeric" value={custom}
            onChange={(e) => setCustom(e.target.value.replace(/\D/g, '').slice(0, 5))} placeholder="atau durasi khusus dalam menit (1–43200)" aria-label="Durasi khusus dalam menit" />
          {!customValid && <p className="err-text">Durasi harus 1 menit s.d. 30 hari (43200 menit).</p>}
          {customActive && customValid && <p className="hint">Memakai durasi khusus: {customMin} menit.</p>}
        </div>
        <div className="field">
          <label htmlFor="albpin">PIN 6 digit (opsional; wajib bila tanpa batas)</label>
          <input id="albpin" className="input pin" type="password" inputMode="numeric" autoComplete="new-password"
            value={pin} onChange={(e) => setPin(digits(e.target.value))} placeholder="——————" />
          <input className="input pin" style={{ marginTop: 6 }} type="password" inputMode="numeric" autoComplete="new-password"
            value={pin2} onChange={(e) => setPin2(digits(e.target.value))} placeholder="ulangi PIN" aria-label="Ulangi PIN" />
          {pinErr && <p className="err-text">{pinErr}</p>}
          {noExpiry && <p className="hint">Tanpa batas waktu hanya aman dengan PIN — siapa pun yang punya tautan akan bisa membukanya selamanya.</p>}
        </div>
        <div className="row">
          <button className="btn primary" style={{ flex: 1 }} disabled={!canCreate} onClick={create}>{busy ? 'Membuat…' : 'Buat tautan'}</button>
          <button className="btn" onClick={onClose}>Batal</button>
        </div>
      </div>
    </div>
  );
}

/** R22: kartu folder di mode Folder.
 *  R57: tata letak MENDATAR (permintaan staf iPhone SE) — nama & jumlah item
 *  di SAMPING KANAN ikon folder, satu baris + elipsis (….) bila kepanjangan;
 *  tombol sunting/hapus tetap di kaki kartu. */
function FolderCard({ f, nFoto, nSub, busy, dropHint, dropOver, onOpen, onRename, onDelete }: {
  f: FolderRec; nFoto: number; nSub: number; busy: boolean;
  dropHint?: boolean; dropOver?: boolean; // R23: sorot titik jatuh tarik-lepas
  onOpen: () => void; onRename: () => void; onDelete: () => void;
}) {
  return (
    <div className={'fcard' + (dropHint ? ' drop-hint' : '') + (dropOver ? ' drop-over' : '')} data-droptarget={f.id}>
      <button className="fcard-main" onClick={onOpen} aria-label={`Buka folder ${f.name} — ${nFoto} item`} title={f.name}>
        <Folder size={24} aria-hidden="true" />
        <span className="ftxt">
          <span className="fname">{f.name}</span>
          <span className="fmeta">{nFoto} item{nSub ? ` · ${nSub} subfolder` : ''}{!!f.note && <> · <span className="fnote-ic" title="Punya catatan" aria-label="Punya catatan"><StickyNote size={11} aria-hidden="true" /></span></>}</span>
        </span>
      </button>
      <div className="fbtns">
        <button className="icon-btn" onClick={onRename} disabled={busy} aria-label={`Ubah nama folder ${f.name}`} title="Ubah nama"><Pencil size={15} /></button>
        <button className="icon-btn" onClick={onDelete} disabled={busy} aria-label={`Hapus folder ${f.name}`} title="Hapus folder — isi naik ke induk"><Trash2 size={15} /></button>
      </div>
    </div>
  );
}

/** R23: posisi hantu seret — sedikit di atas kiri titik jari/kursor. */
const ghostPos = (d: { x: number; y: number }) => `translate(${d.x}px, ${d.y}px) translate(-50%, -150%)`;

/** R24: modal potong latar — salinan PNG latar transparan dibuat AI di perangkat. */
function CutoutModal({ list, onClose, onFinished }: { list: PhotoRec[]; onClose: () => void; onFinished: () => void }) {
  const [model, setModel] = useState<CutoutModel>(pickDefaultModel());
  const [busy, setBusy] = useState(false);
  const [stage, setStage] = useState<{ i: number; label: string } | null>(null);
  const [done, setDone] = useState<{ ok: number; fail: number; skipped: number } | null>(null);
  const gpu = typeof navigator !== 'undefined' && 'gpu' in navigator;
  const items = list.filter((p) => p.kind === 'photo' && p.state !== 'delete_pending' && !p.archived); // R90: item sampah tidak ditawarkan
  const skipped = list.length - items.length;

  async function run() {
    if (busy || !items.length) return;
    setBusy(true);
    const st = { ok: 0, fail: 0, skipped };
    let firstErr = '';
    try {
      for (let i = 0; i < items.length; i++) {
        const p = items[i];
        const set = (label: string) => setStage({ i: i + 1, label });
        try {
          set('mengambil berkas');
          let src = await getBlob(p.id, p.loc);
          if (!src) src = await downloadFull(p);
          if (!src) throw new Error('Berkas tidak tersedia — periksa koneksi lalu coba lagi.');
          const png = await cutoutOne(src, model, set);
          set('menyimpan hasil');
          await saveCutoutPhoto(p, png);
          st.ok++;
        } catch (e: any) {
          st.fail++;
          if (!firstErr) firstErr = `${photoNames(p).join(', ') || p.filename || 'foto'}: ${e?.message ?? 'gagal'}`;
        }
      }
    } finally {
      setBusy(false);
      setStage(null);
      setDone(st);
      if (firstErr) toast(firstErr, 'err', 6000);
    }
  }

  if (done) {
    return (
      <div className="modal" onClick={onFinished}>
        <div className="sheet" onClick={(e) => e.stopPropagation()}>
          <b>Potong latar selesai</b>
          <p className="hint">{done.ok} foto tersimpan sebagai salinan PNG latar transparan — muncul di galeri akar lalu ikut antre unggah.{done.fail ? ` ${done.fail} gagal (lihat pesan kesalahan).` : ''}{done.skipped ? ` ${done.skipped} dilewati (bukan foto).` : ''}</p>
          <button className="btn primary block" style={{ marginTop: 10 }} onClick={onFinished}>Selesai</button>
        </div>
      </div>
    );
  }

  return (
    <div className="modal" onClick={busy ? undefined : onClose}>
      <div className="sheet" onClick={(e) => e.stopPropagation()}>
        <b><Scissors size={16} /> Potong latar {items.length} foto<InfoDot title="Potong latar" text={'AI bekerja DI PERANGKAT ini — foto asli tidak berubah; hasilnya SALINAN BARU PNG dengan latar transparan, siap untuk ijazah/sertifikat/banner. Layar harus tetap menyala selama proses.'} /></b>
        <p className="fs-section">Pilih model</p>
        <div className="row wrap">
          <button className={`chip ${model === 'modnet' ? 'sel' : ''}`} disabled={busy} onClick={() => setModel('modnet')}>MODNet — cepat (13 MB)</button>
          <button className={`chip ${model === 'birefnet' ? 'sel' : ''}`} disabled={busy || !gpu}
            title={gpu ? undefined : 'Butuh laptop dengan WebGPU (Chrome/Edge terbaru)'}
            onClick={() => setModel('birefnet')}>BiRefNet — kualitas (115 MB){gpu ? '' : ' — butuh WebGPU'}</button>
        </div>
        <p className="hint">{CUTOUT_MODELS[model].note}</p>
        {stage && (
          <div style={{ marginTop: 10 }}>
            <div className="meter" role="progressbar" aria-valuenow={stage.i} aria-valuemin={0} aria-valuemax={items.length} aria-label="Progres potong latar">
              <div style={{ width: `${Math.round((stage.i / Math.max(1, items.length)) * 100)}%` }} />
            </div>
            <p className="hint">Foto {stage.i}/{items.length} — {stage.label}… jangan tutup layar ini.</p>
          </div>
        )}
        <div className="row" style={{ marginTop: 10 }}>
          <button className="btn primary" style={{ flex: 1 }} disabled={busy || !items.length} onClick={run}>{busy ? 'Memproses…' : `Mulai (${items.length})`}</button>
          <button className="btn" disabled={busy} onClick={onClose}>Batal</button>
        </div>
      </div>
    </div>
  );
}

// ===== GALERI UTAMA =====

export function GalleryScreen({ account, settings, back, go }: { account: Account; settings: Settings; back: () => void; go: (s: any, id?: string) => void }) {
  // R35: saklar modul AI (per perangkat — Pengaturan → Penyimpanan → Modul AI).
  // false menyembunyikan semua titik pancang fitur; data lama tetap tampil.
  const ai = settings.ai;
  // R99: penjaga pemakai — modul AI pensiun dipaksa mati walau setelan lama menyimpan true
  const __aiR99 = ai as unknown as Record<string, unknown> | null;
  if (__aiR99) for (const __k of Object.keys(__aiR99)) if (!/cutout|potong|denoise|bersih|suara/i.test(__k)) __aiR99[__k] = false;
  const [f, setF] = useState<F>('all');
  const [q, setQ] = useState('');
  const dq = useDeferredValue(q);
  const [proj, setProj] = useState('');
  const [clsF, setClsF] = useState('');
  const [dev, setDev] = useState('');
  const [gpsF, setGpsF] = useState<'' | 'with' | 'without'>(''); // R18b: filter tanda lokasi
  const [starF, setStarF] = useState<'' | 'star'>(''); // R50: filter bintang favorit
  const [trashF, setTrashF] = useState<'' | 'trash'>(''); // R90: tampilan Sampah — '' = galeri utama (item sampah disembunyikan), 'trash' = hanya item sampah
  // R116: TAMPILAN AWAL GALERI = MEDIA PERANGKAT INI (permintaan staf
  // 2026-12-09). Scope + pin tersimpan PER-PERANGKAT (tiap HP punya
  // pilihannya sendiri); locF = saringan "hanya yang sudah diunduh di
  // perangkat ini"; studioP = Studio video HP (ala CapCut, built-in);
  // edBusy = kirim video ke editor OpenReel di PC (jembatan R116).
  const [devScope, setDevScope] = useState<DevScope>(() => loadScope());
  useEffect(() => { saveScope(devScope); }, [devScope]);
  const [pins, setPins] = useState<string[]>(() => loadPins());
  useEffect(() => { savePins(pins); }, [pins]);
  const [scopeOpen, setScopeOpen] = useState(false);
  const [locF, setLocF] = useState<'' | 'local'>('');
  const [studioP, setStudioP] = useState<PhotoRec | null>(null);
  const [edBusy, setEdBusy] = useState(false);
  const myDev = useMemo(() => loadDevice(), []);
  const [dupOpen, setDupOpen] = useState(false); // R50: modal tinjau foto yang ditahan anti-dobel
  const [preset, setPreset] = useState<Preset>('');
  const [sortKey, setSortKey] = useState<SortKey>('captured');
  const [sortDir, setSortDir] = useState<SortDir>('desc');
  const [showFilters, setShowFilters] = useState(false);
  const [showSort, setShowSort] = useState(false);
  const [open, setOpen] = useState<string | null>(null);
  // R60: dual pane — layar lebar (≥960px) membuka Detail sebagai panel kanan
  const dp = useDualPane();
  const [peek, setPeek] = useState<{ p: PhotoRec; x: number; y: number } | null>(null); // R59+R93: Quick Look — kartu foto/video ditahan (posisi tekan disimpan)
  const [exp, setExp] = useState<string | null>(null);
  const [expPick, setExpPick] = useState(false); // R117: lembar pilih cara unduh (ZIP vs berkas terpisah tanpa ZIP)

  const [selMode, setSelMode] = useState(false);
  const [selIds, setSelIds] = useState<Set<string>>(new Set());
  const [bulkProject, setBulkProject] = useState(false);
  const [bulkClass, setBulkClass] = useState(false);
  const [bulkClassName, setBulkClassName] = useState('');
  const [bulkBusy, setBulkBusy] = useState(false);

  // R29: mode tampilan kisi / tabel / rincian — tersimpan di perangkat ini.
  const [view, setView] = useState<'grid' | 'tabel' | 'detail'>(() => {
    try { const v = localStorage.getItem('r29.view'); return v === 'tabel' || v === 'detail' ? v : 'grid'; } catch { return 'grid'; }
  });
  useEffect(() => { try { localStorage.setItem('r29.view', view); } catch { /* */ } }, [view]);
  const [rows, setRows] = useState(200);

  // impor manual (keluhan lapangan: foto dari guru/staf lain)
  const fileRef = useRef<HTMLInputElement>(null);
  const [upl, setUpl] = useState<string | null>(null);

  // klik kanan (PC) & kotak pencarian (R56: tombol cari pindah ke samping judul "Galeri")
  const [ctx, setCtx] = useState<{ p: PhotoRec; x: number; y: number } | null>(null);
  const [searchOpen, setSearchOpen] = useState(false);

  // R45: bagikan folder (mesin R17) — album lama dipensiunkan lembut, tautan lama tetap hidup di /s
  const [albumSel, setAlbumSel] = useState<{ ready: PhotoRec[]; skipped: number; audio: number; folderName: string } | null>(null);

  // R22: folder galeri — mode Folder, breadcrumb, kepadatan kisi, CRUD folder
  const [gmode, setGmode] = useState<'galeri' | 'folder'>(() => { try { return localStorage.getItem('r22.gmode') === 'folder' ? 'folder' : 'galeri'; } catch { return 'galeri'; } });
  const [curFolder, setCurFolder] = useState('');
  const [folders, setFolders] = useState<FolderRec[] | null>(null);
  const [folderBusy, setFolderBusy] = useState(false);
  const [newFolderOpen, setNewFolderOpen] = useState(false);
  const [newFolderName, setNewFolderName] = useState('');
  const [renFolder, setRenFolder] = useState<FolderRec | null>(null);
  const [renName, setRenName] = useState('');
  const [noteFolder, setNoteFolder] = useState<FolderRec | null>(null); // R59: dialog catatan folder
  const [noteText, setNoteText] = useState('');
  const [moveOpen, setMoveOpen] = useState(false);
  const [moveBusy, setMoveBusy] = useState(false);
  const [showDensity, setShowDensity] = useState(false);
  // R29: folder tampil sebagai baris ringkas ala Explorer/Finder (HP) atau kartu (PC).
  const [folderView, setFolderView] = useState<'kartu' | 'baris'>(() => {
    try {
      const v = localStorage.getItem('r29.folderview');
      if (v === 'kartu' || v === 'baris') return v;
    } catch { /* */ }
    return typeof matchMedia !== 'undefined' && matchMedia('(min-width: 960px)').matches ? 'kartu' : 'baris';
  });
  useEffect(() => { try { localStorage.setItem('r29.folderview', folderView); } catch { /* */ } }, [folderView]);
  const [colsSetting, setColsSetting] = useState<number>(() => { try { const v = parseInt(localStorage.getItem('r22.cols') ?? '0', 10); return v >= 3 && v <= 16 ? v : 0; } catch { return 0; } });
  // R23: salin/tempel fisik (papan salin) + tarik-lepas antar folder
  const [clip, setClip] = useState<string[] | null>(null);
  const [pasteBusy, setPasteBusy] = useState(false);
  const [drag, setDrag] = useState<{ count: number; over: string | null } | null>(null);
  const dragOn = gmode === 'folder' && view === 'grid';
  // R24: potong latar — modal cutout
  const [cutSel, setCutSel] = useState<PhotoRec[] | null>(null);
  const [editSel, setEditSel] = useState<PhotoRec | null>(null); // R39: editor foto (menu konteks)
  // R52: kolase 1:1 + ekspor A4 300 DPI — daftar foto terpilih (mode Pilih / menu konteks)
  const [kolaseSel, setKolaseSel] = useState<PhotoRec[] | null>(null);
  const [a4Sel, setA4Sel] = useState<PhotoRec[] | null>(null);

  // R27: pencarian pintar (semantik) — status, hasil, dan konfirmasi pertama
  const [smartOn, setSmartOn] = useState(() => { try { return localStorage.getItem('r27.smart') === '1'; } catch { return false; } });
  const [smartRank, setSmartRank] = useState<{ id: string; sim: number }[] | null>(null);
  const [smartNoText, setSmartNoText] = useState(0);
  const [smartStat, setSmartStat] = useState('');
  const [smartBusy, setSmartBusy] = useState(false);
  const [smartPct, setSmartPct] = useState<number | null>(null);
  const [smartLabel, setSmartLabel] = useState('');
  const [smartErr, setSmartErr] = useState('');
  const [smartAsk, setSmartAsk] = useState(false);
  const smartReady = useRef(false);


  const photos = useDb(() => listPhotos(account.id), [account.id], []);
  const projects = useDb(() => listProjects(account.id), [account.id], []);
  // R30: korpus teks OCR (lokal per perangkat — tidak diunggah). Peta id->teks
  // dipakai kotak pencarian; peta id->entri untuk penanda & panel Detail.
  const [ocrIdx, setOcrIdx] = useState<Map<string, OcrEntry>>(new Map());
  const ocrStop = useRef(false);
  const [ocrBulk, setOcrBulk] = useState<OcrBulkState>(OCR_BULK_IDLE);
  useEffect(() => {
    let alive = true;
    const load = () => { ocrAll().then((all) => { if (alive) setOcrIdx(new Map(all.map((e) => [e.id, e]))); }).catch(() => {}); };
    load();
    const off = onOcrChange(load);
    return () => { alive = false; off(); };
  }, []);
  const ocrTextMap = useMemo(() => { const m = new Map<string, string>(); ocrIdx.forEach((e, k) => m.set(k, e.text)); return m; }, [ocrIdx]);
  // R31: indeks pHash — "sidik jari visual" foto (lokal per perangkat, tidak
  // diunggah). twinCount: id -> array anggota grup kembar (>= 2 foto mirip).
  const [phIdx, setPhIdx] = useState<Map<string, PhEntry>>(new Map());
  const phStop = useRef(false);
  const [phBulk, setPhBulk] = useState<PhBulkState>(PH_BULK_IDLE);
  const [twinOnly, setTwinOnly] = useState(false);
  useEffect(() => {
    let alive = true;
    const load = () => { phAll().then((all) => { if (alive) setPhIdx(new Map(all.map((e) => [e.id, e]))); }).catch(() => {}); };
    load();
    const off = onPhChange(load);
    return () => { alive = false; off(); };
  }, []);
  const twinCount = useMemo(() => {
    const hm = new Map<string, string>();
    phIdx.forEach((e, k) => hm.set(k, e.hash));
    return twinGroups(hm);
  }, [phIdx]);
  // R32: label pintar — saran label AI per foto (lokal per perangkat, tidak
  // diunggah). slLabel = label filter aktif ('' = semua). slVecsRef = cache
  // vektor kosakata label per sesi (dihitung sekali lalu dipakai ulang).
  const [slIdx, setSlIdx] = useState<Map<string, SlEntry>>(new Map());
  const slStop = useRef(false);
  const [slBulk, setSlBulk] = useState<SlBulkState>(SL_BULK_IDLE);
  const [slLabel, setSlLabel] = useState('');
  const slVecsRef = useRef<Float32Array[] | null>(null);
  useEffect(() => {
    let alive = true;
    const load = () => { slAll().then((all) => { if (alive) setSlIdx(new Map(all.map((e) => [e.id, e]))); }).catch(() => {}); };
    load();
    const off = onSlChange(load);
    return () => { alive = false; off(); };
  }, []);
  const slLabelCounts = useMemo(() => {
    const m = new Map<string, number>();
    slIdx.forEach((e) => { for (const l of e.labels) m.set(l, (m.get(l) ?? 0) + 1); });
    return [...m.entries()].sort((a, b) => (b[1] - a[1]) || a[0].localeCompare(b[0]));
  }, [slIdx]);
  const slLabeled = useMemo(() => { let n = 0; slIdx.forEach((e) => { if (e.labels.length) n++; }); return n; }, [slIdx]);
  // R22: folder galeri — cache lokal dulu (supaya cepat/offline), lalu segarkan dari server
  useEffect(() => {
    const cached = readFolderCache(account.id);
    if (cached) setFolders(cached);
    let alive = true;
    fetchFolders().then((fs) => { if (!alive) return; setFolders(fs); writeFolderCache(account.id, fs); })
      .catch(() => { if (alive && !cached) setFolders([]); });
    return () => { alive = false; };
  }, [account.id]);

  const syncTick = useSyncExternalStore(subscribeSync, getSyncStatus).lastSyncAt;

  useEffect(() => { void pruneThumbs(3000); }, []);
  // R18b: buang tag momen untuk foto yang sudah tidak ada (murah — jalan saat jumlah berubah)
  useEffect(() => { if (photos.length) pruneMoments(photos.map((p) => p.id)); }, [photos.length]);
  // R30: buang entri korpus akun ini yang fotonya sudah tidak ada
  useEffect(() => { if (photos.length && ocrIdx.size) void ocrPrune(account.id, new Set(photos.map((p) => p.id))); }, [account.id, photos.length, ocrIdx.size]);
  const ocrPlan = useMemo(() => pickOcrTargets(photos, new Set(ocrIdx.keys())), [photos, ocrIdx]);
  // R31: buang hash akun ini yang fotonya sudah tidak ada + rencana putaran
  useEffect(() => { if (photos.length && phIdx.size) void phPrune(account.id, new Set(photos.map((p) => p.id))); }, [account.id, photos.length, phIdx.size]);
  const phPlan = useMemo(() => pickPhTargets(photos, new Set(phIdx.keys())), [photos, phIdx]);
  // R32: buang label akun ini yang fotonya sudah tidak ada + rencana putaran
  useEffect(() => { if (photos.length && slIdx.size) void slPrune(account.id, new Set(photos.map((p) => p.id))); }, [account.id, photos.length, slIdx.size]);
  const slPlan = useMemo(() => pickSlTargets(photos, new Set(slIdx.keys()), ocrTextMap), [photos, slIdx, ocrTextMap]);
  /** R31: bangun indeks kembar — hash foto satu per satu, tiap hasil langsung
   *  tersimpan (kemajuan tidak hangus bila dihentikan). 5 gagal beruntun =
   *  berhenti jujur. (Pola runOcrBulk R30.) */
  async function runPhBulk() {
    const targets = phPlan.targets;
    if (!targets.length || phBulk.busy) return;
    phStop.current = false;
    setPhBulk({ ...PH_BULK_IDLE, open: true, busy: true, total: targets.length, label: 'Menyiapkan…' });
    let ok = 0, fail = 0, skip = 0, consec = 0, stopped = false;
    for (let i = 0; i < targets.length; i++) {
      if (phStop.current) { stopped = true; break; }
      const t = targets[i];
      let bad = false;
      try {
        let src = await getBlob(t.id, t.loc);
        if (!src && t.state === 'synced') src = await downloadFull(t);
        if (!src) { skip++; bad = true; }
        else {
          const hash = await computePhash(src);
          const plan = planPhSave(t.id, account.id, hash);
          if (plan.ok && plan.entry) { await phSave(plan.entry); ok++; }
          else { skip++; bad = true; }
        }
      } catch { fail++; bad = true; }
      consec = bad ? consec + 1 : 0;
      setPhBulk((s) => ({ ...s, done: i + 1, ok, fail, skip, label: `${i + 1}/${targets.length}` }));
      if (consec >= 5) {
        setPhBulk((s) => ({ ...s, busy: false, err: 'Berhenti — 5 foto beruntun gagal (kemungkinan memori bermasalah). Muat ulang halaman lalu jalankan lagi; yang sudah tersimpan tidak diulang.' }));
        return;
      }
    }
    setPhBulk((s) => ({ ...s, busy: false, err: stopped ? 'Dihentikan — kemajuan yang sudah tersimpan tidak hilang. Jalankan lagi untuk melanjutkan sisa foto.' : s.err }));
    toast(`Indeks kembar${stopped ? ' dihentikan' : ' selesai'}: ${ok} dihitung, ${fail} gagal${skip ? `, ${skip} dilewati` : ''}.`, ok || stopped ? 'ok' : 'err');
  }
  /** R32: vektor kosakata label — dihitung sekali per sesi lalu di-cache. */
  async function ensureSlVecs(onProgress?: (label: string, pct: number | null) => void): Promise<Float32Array[]> {
    if (slVecsRef.current) return slVecsRef.current;
    const lv = await embedLabelQueries(SL_VOCAB, onProgress);
    slVecsRef.current = lv;
    return lv;
  }
  /** R32: saran label untuk satu foto (dipakai panel Detail). */
  async function slSuggest(ph: PhotoRec, onProgress?: (label: string, pct: number | null) => void): Promise<SlSuggestion[]> {
    const text = slText(ph, ocrTextMap.get(ph.id) ?? '');
    if (!text) throw new Error('Foto ini belum punya teks yang bisa dianalisis (nama, catatan, atau hasil Indeks teks).');
    const lv = await ensureSlVecs(onProgress);
    const v = await embedForLabels(text, onProgress);
    return labelSuggestions(v, lv, SL_VOCAB, SL_MIN_SIM, SL_TOP);
  }
  async function saveSlLabels(ph: PhotoRec, labels: string[]) {
    const text = slText(ph, ocrTextMap.get(ph.id) ?? '');
    const plan = planSlSave(ph.id, account.id, labels, text);
    if (!plan.ok || !plan.entry) throw new Error(plan.reason ?? 'Label tidak valid.');
    try { await slSave(plan.entry); } catch { throw new Error('Gagal menyimpan ke penyimpanan perangkat — coba lagi.'); }
    toast(`Label tersimpan (${plan.entry.labels.length}) — foto ini bisa difilter lewat baris chip label di galeri.`, 'ok');
  }
  async function deleteSlLabels(ph: PhotoRec) {
    await slDelete(ph.id);
    toast('Label dihapus dari perangkat ini (foto asli tidak berubah).', 'ok');
  }
  /** R32: labeli foto satu per satu — teks sudah ada di perangkat (metadata +
   *  korpus OCR), TANPA unduhan blob; tiap hasil langsung tersimpan. 5 gagal
   *  beruntun = berhenti jujur. (Pola runPhBulk R31.) */
  async function runSlBulk() {
    const targets = slPlan.targets;
    if (!targets.length || slBulk.busy) return;
    slStop.current = false;
    setSlBulk({ ...SL_BULK_IDLE, open: true, busy: true, total: targets.length, label: 'Menyiapkan mesin label…' });
    let lv: Float32Array[];
    try { lv = await ensureSlVecs((l, pct) => setSlBulk((s) => ({ ...s, label: l, pct: typeof pct === 'number' ? pct : null }))); }
    catch (e: any) {
      setSlBulk((s) => ({ ...s, busy: false, err: e?.message ?? 'Mesin label pintar gagal dimuat — periksa koneksi lalu coba lagi.' }));
      return;
    }
    let ok = 0, fail = 0, skip = 0, consec = 0, stopped = false;
    for (let i = 0; i < targets.length; i++) {
      if (slStop.current) { stopped = true; break; }
      const t = targets[i];
      let bad = false;
      try {
        const text = slText(t, ocrTextMap.get(t.id) ?? '');
        if (!text) { skip++; bad = true; }
        else {
          const v = await embedForLabels(text);
          const sug = labelSuggestions(v, lv, SL_VOCAB, SL_MIN_SIM, SL_TOP);
          const plan = planSlSave(t.id, account.id, sug.map((s) => s.label), text);
          if (plan.ok && plan.entry) { await slSave(plan.entry); ok++; }
          else { skip++; bad = true; }
        }
      } catch { fail++; bad = true; }
      consec = bad ? consec + 1 : 0;
      setSlBulk((s) => ({ ...s, done: i + 1, ok, fail, skip, label: `${i + 1}/${targets.length}`, pct: null }));
      if (consec >= 5) {
        setSlBulk((s) => ({ ...s, busy: false, err: 'Berhenti — 5 foto beruntun gagal (kemungkinan mesin/memori bermasalah). Muat ulang halaman lalu jalankan lagi; yang sudah tersimpan tidak diulang.' }));
        return;
      }
    }
    setSlBulk((s) => ({ ...s, busy: false, err: stopped ? 'Dihentikan — kemajuan yang sudah tersimpan tidak hilang. Jalankan lagi untuk melanjutkan sisa foto.' : s.err }));
    toast(`Label pintar${stopped ? ' dihentikan' : ' selesai'}: ${ok} foto dianalisis, ${fail} gagal${skip ? `, ${skip} dilewati` : ''}.`, ok || stopped ? 'ok' : 'err');
  }
  async function saveOcrText(ph: PhotoRec, text: string) {
    const plan = planOcrSave(ph.id, account.id, text);
    if (!plan.ok || !plan.entry) throw new Error(plan.reason ?? 'Teks tidak valid.');
    try { await ocrSave(plan.entry); } catch { throw new Error('Gagal menyimpan ke penyimpanan perangkat — coba lagi.'); }
    toast(`Teks ${plan.entry.words} kata tersimpan — foto ini kini bisa dicari lewat kotak pencarian.`, 'ok');
  }
  async function deleteOcrText(ph: PhotoRec) {
    await ocrDelete(ph.id);
    toast('Teks dihapus dari pencarian (foto asli tidak berubah).', 'ok');
  }
  /** R30: bangun korpus — baca teks foto satu per satu, tiap hasil langsung
   *  tersimpan (kemajuan tidak hangus bila dihentikan). 5 gagal beruntun =
   *  berhenti jujur (kemungkinan mesin/memori bermasalah). */
  async function runOcrBulk() {
    const targets = ocrPlan.targets;
    if (!targets.length || ocrBulk.busy) return;
    ocrStop.current = false;
    setOcrBulk({ ...OCR_BULK_IDLE, open: true, busy: true, total: targets.length, label: 'Menyiapkan…' });
    let ok = 0, fail = 0, skip = 0, words = 0, consec = 0, stopped = false;
    for (let i = 0; i < targets.length; i++) {
      if (ocrStop.current) { stopped = true; break; }
      const t = targets[i];
      let bad = false;
      try {
        let src = await getBlob(t.id, t.loc);
        if (!src && t.state === 'synced') src = await downloadFull(t);
        if (!src) { skip++; bad = true; }
        else {
          const text = await ocrPhoto(src, (label, pct) => { setOcrBulk((s) => ({ ...s, label: `${i + 1}/${targets.length} ${label}`, pct: typeof pct === 'number' ? pct : null })); });
          const plan = planOcrSave(t.id, account.id, text);
          if (plan.ok && plan.entry) { await ocrSave(plan.entry); ok++; words += plan.entry.words; }
          else { skip++; bad = true; }
        }
      } catch { fail++; bad = true; }
      consec = bad ? consec + 1 : 0;
      setOcrBulk((s) => ({ ...s, done: i + 1, ok, fail, skip, words, label: `${i + 1}/${targets.length}`, pct: null }));
      if (consec >= 5) {
        setOcrBulk((s) => ({ ...s, busy: false, err: 'Berhenti — 5 foto beruntun gagal (kemungkinan mesin/memori bermasalah). Muat ulang halaman lalu jalankan lagi; yang sudah tersimpan tidak diulang.' }));
        return;
      }
    }
    setOcrBulk((s) => ({ ...s, busy: false, pct: null, err: stopped ? 'Dihentikan — kemajuan yang sudah tersimpan tidak hilang. Jalankan lagi untuk melanjutkan sisa foto.' : s.err }));
    toast(`Indeks teks${stopped ? ' dihentikan' : ' selesai'}: ${ok} tersimpan (${words} kata), ${fail} gagal${skip ? `, ${skip} dilewati` : ''}.`, ok || stopped ? 'ok' : 'err');
  }
  useEffect(() => { setRows(200); }, [dq, f, proj, clsF, dev, gpsF, starF, trashF, preset, sortKey, sortDir, gmode, curFolder, twinOnly, slLabel]); // R22: reset juga saat pindah folder; R31: + filter kembar; R32: + filter label; R50: + favorit; R90: + sampah
  // R22: preferensi tampilan + himpunan folder (disimpan di perangkat ini)
  useEffect(() => { try { localStorage.setItem('r22.gmode', gmode); } catch { /* */ } }, [gmode]);
  useEffect(() => { try { localStorage.setItem('r22.cols', String(colsSetting)); } catch { /* */ } }, [colsSetting]);
  // R107: kartu kepala galeri MELAYANG di depan konten — tinggi kartu diukur
  // langsung (ResizeObserver) supaya isi galeri mulai DI BAWAH kartu, lalu
  // ketika digulir LEWAT DI BAWAH kacanya (jarak = padTop: dipakai VirtualGrid
  // topPad + padding .tscroll/.dscroll). Mode folder: kartu statis (.fm) —
  // tak perlu jarak. Ukuran berubah (pencarian dibuka, chip bertambah) →
  // terukur ulang otomatis.
  const gheadRef = useRef<HTMLDivElement | null>(null);
  const [gpad, setGpad] = useState(0);
  useLayoutEffect(() => {
    const el = gheadRef.current;
    if (!el) return;
    const ukur = () => {
      const perlu = Math.ceil(el.getBoundingClientRect().height) + 12; // kartu + celah bawahnya
      setGpad((v) => (Math.abs(v - perlu) < 2 ? v : perlu)); // tak mengguncang render
    };
    ukur();
    const ro = new ResizeObserver(ukur);
    ro.observe(el);
    return () => ro.disconnect();
  }, []);
  const padTop = gmode === 'folder' ? 0 : gpad;
  // R29: tombol +/− kepadatan kisi — dari "oto" mulai 4 (HP) / 8 (PC), jangkauan 3-16.
  function stepCols(d: number) {
    const base = colsSetting || (typeof matchMedia !== 'undefined' && matchMedia('(min-width: 960px)').matches ? 8 : 4);
    setColsSetting(Math.min(16, Math.max(3, base + d)));
  }
  // R27: preferensi Pintar tersimpan di perangkat ini; hasil pintar hangus
  // saat kata kunci / sumber foto berubah — ketik ulang lalu tekan Enter.
  useEffect(() => { try { localStorage.setItem('r27.smart', smartOn ? '1' : '0'); } catch { /* */ } }, [smartOn]);
  // R35: modul Pintar dimatikan di Pengaturan → pastikan Pintar ikut mati (preferensi lama diabaikan).
  useEffect(() => { if (!ai.smart && smartOn) setSmartOn(false); }, [ai.smart, smartOn]);
  useEffect(() => { setSmartRank(null); setSmartErr(''); setSmartStat(''); setSmartNoText(0); }, [dq, smartOn, gmode, curFolder]);
  const subs = useMemo(() => childFolders(folders, curFolder), [folders, curFolder]);
  const crumbs = useMemo(() => folderPath(folders ?? [], curFolder), [folders, curFolder]);
  const curFolderRec = useMemo(() => (curFolder === '' ? null : folders?.find((x) => x.id === curFolder) ?? null), [folders, curFolder]);
  const directCounts = useMemo(() => {
    const m = new Map<string, number>();
    for (const p of photos) { if (p.state === 'delete_pending' || p.archived || !p.folderId) continue; m.set(p.folderId, (m.get(p.folderId) ?? 0) + 1); } // R90: item sampah tidak dihitung
    return m;
  }, [photos]);
  const subCounts = useMemo(() => {
    const m = new Map<string, number>();
    for (const f of folders ?? []) m.set(f.id, 0);
    for (const f of folders ?? []) if (f.parentId) m.set(f.parentId, (m.get(f.parentId) ?? 0) + 1);
    return m;
  }, [folders]);


  const tokens = useMemo(() => tokenize(dq), [dq]);
  // R27: saat Pintar aktif + ada kata kunci, pencocokan kata persis dimatikan —
  // teks diarahkan lewat peringkat kemiripan makna (simMap) di hilir; saringan
  // lain (kelas/project/perangkat/waktu) tetap bekerja seperti biasa.
  const smartLive = smartOn && dq.trim().length > 0;
  const effTokens = smartLive ? [] : tokens;
  const range = useMemo(() => presetRange(preset), [preset]);
  const filters = useMemo<Filters>(() => ({ tokens: effTokens, className: clsF, project: proj, device: dev, from: range.from, to: range.to }), [effTokens, clsF, proj, dev, range.from, range.to]);

  // R22: di mode Folder, himpunan foto mengikuti lokasi (akar = foto lepas).
  // R90: item di sampah tidak ikut pool mode Folder (folder & tautan folder
  // hanya menampilkan item aktif; tampilan Sampah tidak tersedia di mode Folder).
  const pool = useMemo(() => {
    const base = gmode === 'folder' ? photos.filter((p) => ((curFolder === '' ? !p.folderId : p.folderId === curFolder) && !(p.archived ?? 0))) : photos;
    // R116: di mode galeri, tampilan mengikuti pilihan perangkat — default:
    // hanya media perangkat INI; 'pinned' = ini + perangkat terpasang; 'all'
    // = semua perangkat workspace (perilaku lama). Mode Folder TIDAK disaring.
    if (gmode !== 'galeri') return base;
    return scopeFilter(base, devScope, myDev.id, pins);
  }, [photos, gmode, curFolder, devScope, myDev, pins]);
  // R78: indeks pencarian dibangun SEKALI per pool (bukan per ketukan) —
  // blob teks + himpunan kata; fuzzy dihitung sekali per token (cache).
  const index = useMemo(() => buildSearchIndex(pool, ocrTextMap), [pool, ocrTextMap]);
  const matched = useMemo(() => {
    const base = pool.filter((p) => photoMatches(p, filters, ocrTextMap, index));
    // R31: filter "Kembar" — hanya foto yang punya grup kembar (indeks pHash)
    const tw = twinOnly ? base.filter((p) => (twinCount.get(p.id)?.length ?? 0) >= 2) : base;
    // R32: filter label pintar — hanya foto berlabel terpilih
    return slLabel ? tw.filter((p) => (slIdx.get(p.id)?.labels ?? []).includes(slLabel)) : tw;
  }, [pool, filters, ocrTextMap, index, twinOnly, twinCount, slLabel, slIdx]);
  // R27: hasil pintar (id -> kemiripan) dari runSmart; null = carian biasa.
  const simMap = useMemo(() => (smartRank ? new Map(smartRank.map((r) => [r.id, r.sim])) : null), [smartRank]);

  const counts = useMemo(() => {
    const c = { all: 0, review: 0, pending: 0, synced: 0, failed: 0 } as Record<F, number>;
    for (const p of matched) {
      if (p.state === 'delete_pending') continue;
      c.all++;
      if (p.state === 'needs_review') c.review++;
      else if (p.state === 'ready_to_upload' || p.state === 'uploading') c.pending++;
      else if (p.state === 'synced') c.synced++;
      else c.failed++;
    }
    return c;
  }, [matched]);
  const filtered = useMemo(() => matched
    .filter((p) => matchS(f, p))
    .filter((p) => (trashF === 'trash' ? !!(p.archived ?? 0) : !(p.archived ?? 0))) // R90: galeri utama menyembunyikan item sampah; tampilan Sampah hanya menampilkannya
    .filter((p) => (gpsF === '' ? true : gpsF === 'with' ? !!p.gps : !p.gps))
    .filter((p) => (starF === '' ? true : !!p.starred)) // R50: bintang favorit
    .filter((p) => (locF === 'local' ? p.loc !== 'none' : true)) // R116: hanya yang sudah diunduh di perangkat ini
    .filter((p) => (simMap ? simMap.has(p.id) : true)), [matched, f, trashF, gpsF, starF, locF, simMap]);
  // R50: foto yang ditahan anti-dobel (kembar terdeteksi saat mau diunggah;
  // menunggu keputusan staf "Tetap kirim" / "Lewati" lewat banner Tinjau).
  const dupHeld = useMemo(() => photos.filter((p) => p.dupHold), [photos]);
  // R90: jumlah item di sampah (untuk chip Saring → Sampah + banner Sampah).
  const trashCount = useMemo(() => photos.filter((p) => (p.archived ?? 0) === 1 && p.state !== 'delete_pending').length, [photos]);
  const sorted = useMemo(() => {
    if (simMap && smartLive) {
      // R27: urutan = kemiripan turun (terkemirip paling atas), seri fallback id.
      return [...filtered].sort((a, b) => (simMap.get(b.id) ?? 0) - (simMap.get(a.id) ?? 0) || a.id.localeCompare(b.id));
    }
    return sortPhotos(filtered, sortKey, sortDir);
  }, [filtered, sortKey, sortDir, simMap, smartLive]);

  const classes = useMemo(() => Array.from(new Set(photos.map((p) => p.className).filter(Boolean))).sort((a, b) => a.localeCompare(b)), [photos]);
  const devices = useMemo(() => {
    const m = new Map<string, string>();
    for (const p of photos) if (!m.has(p.deviceId)) m.set(p.deviceId, p.deviceLabel || p.deviceId.slice(0, 8));
    return [...m.entries()].map(([id, l]) => ({ id, label: l })).sort((a, b) => a.label.localeCompare(b.label));
  }, [photos]);
  // R116: jumlah media per perangkat (lembar scope + chip) & total tampilan aktif.
  const devCount = useMemo(() => countByDevice(photos), [photos]);
  const scopeTotal = useMemo(() => scopeFilter(photos, devScope, myDev.id, pins).filter((p) => p.state !== 'delete_pending').length, [photos, devScope, myDev.id, pins]);
  const scopeChipLabel = devScope === 'all' ? 'Semua perangkat' : devScope === 'pinned' && pins.length ? `Ini + ${pins.length} dipasang` : 'Perangkat ini';
  // R116: jumlah item terunduh (berkas asli ada di perangkat ini — bisa offline).
  const localCount = useMemo(() => pool.filter((p) => p.loc !== 'none' && p.state !== 'delete_pending').length, [pool]);
  const hasNoProject = photos.some((p) => !p.activityName && p.state !== 'delete_pending');
  const gpsCount = useMemo(() => photos.filter((p) => p.gps && p.state !== 'delete_pending').length, [photos]);

  const activeFilters = (clsF ? 1 : 0) + (proj ? 1 : 0) + (dev ? 1 : 0) + (gpsF ? 1 : 0) + (starF ? 1 : 0) + (trashF ? 1 : 0) + (locF ? 1 : 0) + (preset ? 1 : 0) + (tokens.length ? 1 : 0); // R50: + favorit; R90: + sampah; R116: + unduhan
  const sortLabel = SORTS.find(([k]) => k === sortKey)?.[1] ?? 'Waktu ambil';
  const sel = photos.find((p) => p.id === open);

  // R89: gerbang jadi PILIHAN MESIN — 'webcodecs' (cepat, probe H.264 async
  // di-cache per sesi, format 'avc'/'annexb' R89) → 'realtime' (MediaRecorder,
  // proses ± selama durasi video) → null. Editor & menu tampil bila ADA
  // salah satu mesin (penyembunyian total R57 dicabut); konversi MP4
  // digerbangkan terpisah (recorderMp4Supported / mesin webcodecs).
  const [veEng, setVeEng] = useState<'webcodecs' | 'realtime' | null>(() => (videoEditorSupported() ? 'webcodecs' : realtimeEngineSupported() ? 'realtime' : null));
  useEffect(() => {
    if (veEng !== 'webcodecs') return;
    let ok = true;
    h264EncodeSupported().then((v) => { if (ok && !v) setVeEng(realtimeEngineSupported() ? 'realtime' : null); });
    return () => { ok = false; };
  }, []);

  // R57: navigasi antar item di modal Detail (panah ‹ › + usap) — mengikuti
  // urutan daftar yang sedang tampil (saringan/urutan tetap dihormati).
  const openIdx = sel ? sorted.findIndex((q) => q.id === sel.id) : -1;
  const detailNav: DetailNav | undefined = sel && sorted.length > 1 && openIdx >= 0
    ? { prev: openIdx > 0 ? () => openDetail(sorted[openIdx - 1].id) : null, next: openIdx < sorted.length - 1 ? () => openDetail(sorted[openIdx + 1].id) : null }
    : undefined;

  function toggleSel(id: string) {
    setSelIds((prev) => { const n = new Set(prev); if (n.has(id)) n.delete(id); else n.add(id); return n; });
  }
  function exitSel() { setSelMode(false); setSelIds(new Set()); }

  // R63: gerbang perangkat — mode terbatas: media asli TIDAK bisa dibuka
  // (server juga menolak /content; ini antarmuka awalnya). Grid tetap hidup
  // sebagai thumbnail kabur (kelas .gated di akar layar).
  const gate = useSyncExternalStore(subscribeGate, getGateSnap);
  const gateBlocked = !!gate && !gate.pass;
  function openDetail(id: string) {
    if (gateBlocked) { toast('Mode terbatas: media hanya tampilan kabur sampai perangkat selesai diatur (nama perangkat + pasang aplikasi).', 'info', 6000); return; }
    setOpen(id);
  }

  const onCtx = (p: PhotoRec, x: number, y: number) => setCtx({ p, x, y });

  /** R116: kirim video ke editor OpenReel (PC) — tab baru bila editor belum
   *  terbuka; berkas TIDAK melewati server (BroadcastChannel satu origin,
   *  structured clone). Unduh dulu bila salinan lokalnya sudah dibersihkan. */
  async function sendVideoToEditor(p: PhotoRec) {
    setEdBusy(true);
    try {
      let src: Blob | null = null;
      try { src = await getBlob(p.id, p.loc); } catch { src = null; }
      if (!src && p.state === 'synced') src = await downloadFull(p);
      if (!src) { toast('Video belum tersedia di perangkat ini — periksa koneksi lalu coba lagi.', 'err', 5500); return; }
      const r = await sendToEditorTab([{ name: p.filename || `video-${p.id.slice(0, 6)}.mp4`, mime: p.mime, blob: src }]);
      if (r.delivered) toast('Video terkirim ke Editor — periksa tab Editor video (masuk otomatis ke panel media).', 'ok', 6500);
      else if (r.tabBaru) toast('Tab Editor terbuka — bila video belum masuk, buka/buat proyek dulu lalu tekan kirim ulang.', 'info', 7000);
      else toast('Tab editor terhalang (pemblokir pop-up?) — izinkan pop-up untuk situs ini lalu coba lagi.', 'err', 6500);
    } catch (e: any) { toast(e?.message ?? 'Gagal mengirim ke Editor', 'err', 5000); }
    finally { setEdBusy(false); }
  }

  const ctxItems = (p: PhotoRec): CtxItem[] => [
    { label: 'Buka', icon: <Eye size={16} />, onClick: () => openDetail(p.id) },
    { // R104: masuk mode pilih-banyak langsung dari menu konteks (item ini ikut terpilih)
      label: 'Pilih', icon: <CheckSquare size={16} />,
      onClick: () => { setSelMode(true); setSelIds(new Set([p.id])); },
    },
    { label: p.state === 'needs_review' ? 'Beri nama…' : 'Ubah nama / project…', icon: <Pencil size={16} />, onClick: () => go('review', p.id) },
    { label: 'Bagikan', icon: <Share2 size={16} />, onClick: () => { void sharePhoto(p).then(shareToast); } },
    { label: 'Salin ke papan…', icon: <Copy size={16} />, onClick: () => { if (p.state !== 'synced') { toast('Item belum tersinkron (Cloud) — tidak bisa disalin.', 'info', 4000); return; } setClip([p.id]); toast('1 item tersalin ke papan — buka folder tujuan lalu tekan Tempel', 'ok', 4500); } },
    ...(p.kind === 'photo' ? [{ label: 'Sunting foto…', icon: <Crop size={16} />, onClick: () => setEditSel(p) }] : []),
    ...(p.kind === 'photo' ? [{ label: 'Ekspor A4 300 DPI…', icon: <Printer size={16} />, onClick: () => setA4Sel([p]) }] : []), // R52
    // R116: PC → kirim video ini ke editor OpenReel (tab baru, tanpa lewat
    // server); HP → Studio video built-in (ala CapCut, render di HP).
    ...((p.kind === 'video' && (editorPcOk() || !!veEng)) ? [{
      label: editorPcOk() ? 'Edit video (OpenReel)…' : 'Edit video (Studio HP)…', icon: <Clapperboard size={16} />,
      onClick: () => {
        if (editorPcOk()) void (async () => {
          if (await appConfirm(EDITOR_NOTE, { title: 'Kirim video ke Editor (PC ini)', okLabel: 'Kirim ke Editor', cancelLabel: 'Kembali' })) void sendVideoToEditor(p);
        })();
        else setStudioP(p);
      },
    }] : []),
    ...(ai.cutout && p.kind === 'photo' ? [{ label: 'Potong latar…', icon: <Scissors size={16} />, onClick: () => setCutSel([p]) }] : []),
    { label: 'Ekspor (unduh)', icon: <Download size={16} />, onClick: () => { void exportPhoto(p).then((ok) => toast(ok ? 'Diunduh' : 'Gagal mengekspor', ok ? 'ok' : 'err')); } },
    // R90: sampah — tampilan Sampah: Pulihkan + Hapus permanen; galeri utama
    // (item tersinkron): Masukkan ke Sampah (soft delete, bisa dipulihkan).
    ...(trashF === 'trash' ? [
      {
        label: 'Pulihkan', icon: <Undo2 size={16} />, onClick: () => {
          void setArchived(p.id, false).then((n) => { if (n) toast('Item dipulihkan — muncul lagi di galeri utama di semua perangkat.', 'ok'); });
        },
      },
      {
        label: 'Hapus permanen', icon: <Trash2 size={16} />, danger: true,
        onClick: () => {
          void (async () => {
            if (!(await appConfirm('Hapus PERMANEN item ini dari cloud dan semua perangkat? Tindakan ini tidak dapat dibatalkan.', { title: 'Hapus permanen', danger: true, okLabel: 'Hapus permanen' }))) return;
            removePhoto(p.id).catch((e: any) => toast(e?.message ?? 'Gagal menghapus', 'err'));
          })();
        },
      },
    ] : [
      ...(p.state === 'synced' ? [{
        label: 'Masukkan ke Sampah', icon: <Archive size={16} />, onClick: () => {
          void setArchived(p.id, true).then((n) => { if (n) toast('Dipindahkan ke Sampah — bisa dipulihkan kapan saja lewat Saring → Sampah.', 'ok', 5000); });
        },
      }] : []),
      {
        label: 'Hapus', icon: <Trash2 size={16} />, danger: true,
        onClick: () => {
          void (async () => {
            const msg = p.state === 'synced' ? 'Hapus item ini dari perangkat DAN dari cloud? Tindakan ini tidak dapat dibatalkan.\n\nKiat: pilih "Masukkan ke Sampah" bila masih ragu — bisa dipulihkan kapan saja.' : 'Hapus item ini dari perangkat? Tindakan ini tidak dapat dibatalkan.';
            if (!(await appConfirm(msg, { title: 'Hapus item', danger: true, okLabel: 'Hapus' }))) return;
            removePhoto(p.id).catch((e: any) => toast(e?.message ?? 'Gagal menghapus', 'err'));
          })();
        },
      },
    ]),
  ];

  // R27: jalankan pencarian pintar untuk kata kunci saat ini (dipanggil oleh
  // Enter / tombol Pintar). Hasil: id -> kemiripan; saringan lain tetap di hilir.
  async function runSmart() {
    const query = dq.trim();
    if (!query || smartBusy || !ai.smart) return; // R35: pengaman — modul Pintar dimatikan
    setSmartErr(''); setSmartRank(null); setSmartNoText(0); setSmartStat('');
    setSmartBusy(true); setSmartLabel('Menyiapkan…'); setSmartPct(null);
    try {
      const res = await rankByMeaning(pool, query, (label, pct) => { setSmartLabel(label); setSmartPct(typeof pct === 'number' ? pct : null); });
      const cut = applySimCut(res.ranked, SEM_MIN_SIM);
      setSmartRank(cut.kept.map((r) => ({ id: r.p.id, sim: r.sim })));
      setSmartNoText(res.noText);
      const bits: string[] = [];
      if (res.embedded) bits.push(`indeks baru ${res.embedded} item (lainnya dari cache perangkat)`);
      if (res.cacheHit) bits.push(`${res.cacheHit} dari cache`);
      if (res.noText) bits.push(`${res.noText} item tanpa teks dilewati`);
      setSmartStat(bits.join(' · '));
      smartReady.current = true;
    } catch (e: any) {
      setSmartErr(e?.message ?? 'Pencarian pintar gagal.');
    } finally {
      setSmartBusy(false); setSmartPct(null);
    }
  }

  function toggleSmart() {
    if (smartOn) { setSmartOn(false); return; }
    if (!ai.smart) return; // R35: pengaman — modul dimatikan (tombol memang disembunyikan)
    if (!smartSupported()) { toast('Perangkat/browser ini tidak mendukung pencarian pintar (butuh WebAssembly + IndexedDB).', 'err', 5000); return; }
    let asked = false;
    try { asked = localStorage.getItem('r27.smart') !== null; } catch { /* */ }
    if (asked || smartReady.current) { setSmartOn(true); if (dq.trim()) void runSmart(); return; }
    setSmartAsk(true); // pertama kali: jelaskan biaya sebelum mengaktifkan
  }

  // R95: jalur impor dipisah agar bisa dipakai DUA pintu — tombol unggah di
  // galeri DAN berkas dari "Bagikan ke aplikasi" (Android share target).
  async function importFiles(files: File[]) {
    if (!files.length || upl !== null) return;
    const tier = getWorkspaceCompression();
    const videos = files.filter((x) => x.type.startsWith('video/'));
    let compressVideos = false;
    if (videos.length && tier !== 'original') {
      // R40: estimasi jujur di dialog impor — profil perangkat + tier workspace
      const est = videoMbPerMin(videoSpec(tier));
      compressVideos = await appConfirm(
        `Kompres ${videos.length} video sesuai pengaturan workspace?\n\n` +
        `Perkiraan hasil: ±${est.toFixed(1)} MB/menit video (profil ${effectiveVideoProfile().toUpperCase()} · tingkat ${tier}).\n` +
        'Video besar (cth: 4K) otomatis dikecilkan ke batas resolusi tingkat ini.\n\n' +
        'Proses berjalan SEBANDING DURASI VIDEO (video 2 menit ± perlu 2 menit) dan layar harus tetap menyala.\n\n' +
        'OK = kompres (hemat kuota) · Batal = simpan apa adanya.',
        { title: 'Kompres video?', okLabel: 'Kompres', cancelLabel: 'Tanpa kompresi' },
      );
    }
    let ok = 0;
    const errs: string[] = [];
    const notes: string[] = [];
    let first: PhotoRec | null = null;
    for (let i = 0; i < files.length; i++) {
      const file = files[i];
      const label = file.name || `berkas ${i + 1}`;
      try {
        setUpl(`${i + 1}/${files.length}`);
        const r = await importMediaFile(account.id, file, settings.activityName, {
          compressVideo: compressVideos,
          onProgress: (pct, msg) => setUpl(`${i + 1}/${files.length} · ${msg} ${pct}%`),
        });
        if (!first) first = r.rec;
        ok++;
        for (const n of r.notes) if (!notes.includes(n)) notes.push(n);
      } catch (err: any) {
        errs.push(`${label}: ${err?.message ?? 'gagal'}`);
      }
    }
    setUpl(null);
    if (ok) toast(`${ok} berkas diimpor — menunggu diberi nama${errs.length ? `, ${errs.length} gagal` : ''}`, errs.length ? 'info' : 'ok', 4500);
    if (notes.length) toast(notes[0], 'info', 5000);
    if (errs.length) toast(errs[0], 'err', 5000);
    if (first) go('review', first.id);
  }

  async function onUpload(e: React.ChangeEvent<HTMLInputElement>) {
    const files = Array.from(e.target.files ?? []);
    e.target.value = '';
    await importFiles(files);
  }

  // R95: BAGIKAN KE APLIKASI — Android share target menyimpan berkas di kotak
  // masuk SW (lihat sw.js & src/lib/shareinbox.ts); begitu galeri terbuka,
  // impor lewat jalur yang sama dengan tombol unggah — HEIC, kompresi video,
  // dan review penamaan tetap berlaku, workspace = yang sedang aktif.
  useEffect(() => {
    void (async () => {
      const files = await readShareInbox();
      if (!files.length) return;
      await clearShareInbox();
      await importFiles(files);
    })();
  }, []);

  // R56: ekspor "yang tampil" kini lewat mode Pilih (pilih semua → Unduh) —
  // tombol unduh di bar galeri dipensiunkan (bar dirapikan: tinggal Cari).
  // R117: tombol Unduh terpilih membuka LEMBAR PILIH CARA dulu — ZIP (satu
  // berkas + CSV, untuk arsip) atau BERKAS TERPISAH tanpa ZIP (untuk dibawa
  // ke editor video pihak ketiga: CapCut/VN/InShot memindai galeri unduhan,
  // bukan isi ZIP). Edukasi izin peramban ditampilkan DI SANA sebelum unduhan
  // beruntun dipicu (persis permintaan staf 2026-12-09).

  async function doExportSelZip() {
    if (exp !== null || selIds.size === 0) return;
    setExpPick(false);
    setExp('0');
    try {
      const ids = new Set(selIds);
      const r = await exportAllZip(account.id, (d, t) => setExp(`${d}/${t}`), { where: (p) => ids.has(p.id), folders: true });
      toast(r.failed ? `${r.ok} item masuk ZIP, ${r.failed} gagal` : `${r.ok} item terpilih diekspor (folder per kelas + CSV)`, r.failed ? 'err' : 'ok', 5000);
      exitSel();
    } catch { toast('Ekspor gagal. Coba lagi.', 'err'); }
    finally { setExp(null); }
  }

  async function doExportSelFiles() {
    if (exp !== null || selIds.size === 0) return;
    setExpPick(false);
    const list = [...selIds].map((id) => photos.find((p) => p.id === id)).filter((p): p is PhotoRec => !!p);
    if (!list.length) return;
    // Jalur utama: File System Access (Chrome/Edge/Android) — satu izin folder,
    // semua berkas langsung tertulis, tanpa ZIP & tanpa prompt berulang.
    let dir = null as Awaited<ReturnType<typeof pickExportDir>>;
    if (bulkSaveSupported()) {
      dir = await pickExportDir();
      if (!dir) return; // batal — kembali ke lembar (staf tak ingin lanjut)
    }
    setExp('0');
    try {
      const r = await exportSelectedFiles(list, (d, t) => setExp(`${d}/${t}`), { dirHandle: dir });
      toast(r.failed ? `${r.ok} berkas tersimpan, ${r.failed} gagal` : `${r.ok} berkas tersimpan SATU PER SATU (tanpa ZIP) — siap dipakai di editor lain`, r.failed ? 'err' : 'ok', 6000);
      exitSel();
    } catch { toast('Unduhan terpisah gagal. Coba lagi atau pakai ZIP.', 'err'); }
    finally { setExp(null); }
  }

  function doExportSel() { setExpPick(true); }

  async function doShareSel() {
    if (!selIds.size || bulkBusy) return;
    if (selIds.size > 10) { toast('Maksimal 10 berkas sekali berbagi — pilih lebih sedikit, atau pakai Ekspor ZIP.', 'info', 4500); return; }
    setBulkBusy(true);
    try {
      const list = [...selIds].map((id) => photos.find((p) => p.id === id)).filter((p): p is PhotoRec => !!p);
      const r = await shareSelected(list);
      shareToast(r.outcome, `${r.ok} berkas dibagikan`);
      if (r.outcome.result === 'shared') exitSel();
    } finally { setBulkBusy(false); }
  }

  async function applyBulkProject(project: string) {
    setBulkProject(false);
    setBulkBusy(true);
    try {
      const r = await bulkEditMeta(account.id, [...selIds], { project });
      toast(r.skipped ? `${r.changed} item dipindahkan, ${r.skipped} dilewati (sedang mengunggah)` : `${r.changed} item dipindahkan ke ${project || 'tanpa project'}`, 'ok', 4000);
      exitSel();
    } catch (e: any) { toast(e?.message ?? 'Gagal memindahkan.', 'err'); }
    finally { setBulkBusy(false); }
  }

  async function applyBulkClass() {
    const v = validateClass(bulkClassName);
    if (!v.ok) { toast(v.error, 'err'); return; }
    setBulkClass(false);
    setBulkBusy(true);
    try {
      const r = await bulkEditMeta(account.id, [...selIds], { className: v.value });
      toast(r.skipped ? `${r.changed} item diperbarui, ${r.skipped} dilewati (sedang mengunggah)` : `${r.changed} item diperbarui`, 'ok', 4000);
      exitSel();
    } catch (e: any) { toast(e?.message ?? 'Gagal memperbarui.', 'err'); }
    finally { setBulkBusy(false); }
  }

  async function doBulkRemove() {
    const list = [...selIds].map((id) => photos.find((p) => p.id === id)).filter((p): p is PhotoRec => !!p);
    if (!list.length) return;
    const nCloud = list.filter((p) => p.state === 'synced').length;
    const nLocal = list.length - nCloud;
    const msg = `Hapus ${trashF === 'trash' ? 'PERMANEN ' : ''}${list.length} item terpilih?\n` + // R90: di tampilan Sampah tombol ini berarti permanen
      (nCloud ? `${nCloud} di antaranya juga dihapus dari CLOUD (seluruh perangkat).\n` : '') +
      (nLocal ? `${nLocal} hanya ada di perangkat ini dan TIDAK bisa dikembalikan.` : 'Tindakan ini tidak dapat dibatalkan.');
    if (!(await appConfirm(msg, { title: trashF === 'trash' ? 'Hapus permanen terpilih' : 'Hapus terpilih', danger: true, okLabel: 'Hapus' }))) return;
    setBulkBusy(true);
    try {
      const r = await bulkRemove(account.id, [...selIds]);
      toast(`${r.removed} item dihapus${r.skipped ? `, ${r.skipped} dilewati (sedang mengunggah)` : ''}`, 'ok', 4000);
      exitSel();
    } finally { setBulkBusy(false); }
  }

  // R90: sampah — masukkan terpilih ke sampah (galeri utama) / pulihkan (tampilan Sampah).
  async function doBulkArchive() {
    if (!selIds.size) return;
    setBulkBusy(true);
    try {
      const n = await bulkArchive(account.id, [...selIds], true);
      toast(n > 0 ? `${n} item dipindahkan ke Sampah — bisa dipulihkan kapan saja (Saring → Sampah).` : 'Semua pilihan sudah di sampah.', n > 0 ? 'ok' : 'info', 5000);
      exitSel();
    } finally { setBulkBusy(false); }
  }
  async function doBulkRestore() {
    if (!selIds.size) return;
    setBulkBusy(true);
    try {
      const n = await bulkArchive(account.id, [...selIds], false);
      toast(n > 0 ? `${n} item dipulihkan ke galeri utama di semua perangkat.` : 'Tidak ada yang perlu dipulihkan.', n > 0 ? 'ok' : 'info');
      exitSel();
    } finally { setBulkBusy(false); }
  }

  // R45: bagikan folder — isi folder SAAT INI (langsung, tanpa subfolder) jadi tautan view-only.
  function openShareFolder() {
    if (!curFolderRec) return;
    const { ready, skipped, audio } = pickAlbumReady(pool);
    if (!ready.length) {
      toast('Folder ini belum punya item tersinkron (Cloud ✓) — tunggu unggahan selesai dulu, lalu coba lagi.', 'info', 5000);
      return;
    }
    setAlbumSel({ ready, skipped: skipped.length, audio: audio.length, folderName: curFolderRec.name });
  }
  // R22: folder — segarkan daftar, buat/ubah nama/hapus, pindah foto terpilih
  async function refreshFolders(silent = false) {
    try { const fs = await fetchFolders(); setFolders(fs); writeFolderCache(account.id, fs); }
    catch (e: any) { if (!silent) toast(e?.message ?? 'Gagal memuat folder.', 'err'); }
  }
  async function createFolderNow() {
    const name = newFolderName.trim();
    if (!name || folderBusy) return;
    setFolderBusy(true);
    try {
      const r = await api.createFolder({ name, parentId: curFolder });
      toast(`Folder "${r.folder.name}" dibuat`, 'ok');
      setNewFolderOpen(false); setNewFolderName('');
      await refreshFolders();
    } catch (e: any) { toast(e?.message ?? 'Gagal membuat folder.', 'err'); }
    finally { setFolderBusy(false); }
  }
  async function renameFolderNow() {
    const name = renName.trim();
    if (!name || !renFolder || folderBusy) return;
    setFolderBusy(true);
    try {
      await api.renameFolder(renFolder.id, name);
      toast('Nama folder diubah', 'ok');
      setRenFolder(null);
      await refreshFolders();
    } catch (e: any) { toast(e?.message ?? 'Gagal mengubah nama.', 'err'); }
    finally { setFolderBusy(false); }
  }
  /** R59: simpan / hapus catatan folder — tersimpan di server (D1), tampil
   *  di galeri semua perangkat staf. Teks dirapihkan klien dulu (cermin
   *  validasi server); string kosong = hapus catatan. */
  async function saveFolderNote(hapus = false) {
    const v = hapus ? '' : sanitizeFolderNote(noteText);
    if (!noteFolder || folderBusy) return;
    if (v === (noteFolder.note ?? '')) { setNoteFolder(null); return; } // tak ada perubahan
    setFolderBusy(true);
    try {
      await api.setFolderNote(noteFolder.id, v);
      toast(v ? 'Catatan folder tersimpan — tampil di semua perangkat.' : 'Catatan folder dihapus.', 'ok', v ? 4000 : 3000);
      setNoteFolder(null);
      await refreshFolders();
    } catch (e: any) { toast(e?.message ?? 'Gagal menyimpan catatan.', 'err'); }
    finally { setFolderBusy(false); }
  }
  async function deleteFolderAsk(f: FolderRec) {
    const n = directCounts.get(f.id) ?? 0;
    if (!(await appConfirm(`Hapus folder "${f.name}"?${n ? `\n${n} foto di dalamnya NAIK ke folder induk (foto tidak terhapus).` : ''} Subfolder juga ikut naik.`, { title: 'Hapus folder', danger: true, okLabel: 'Hapus' }))) return;
    setFolderBusy(true);
    try {
      const r = await api.deleteFolder(f.id);
      toast(`Folder dihapus${r.movedPhotos ? ` — ${r.movedPhotos} foto naik ke induk` : ''}`, 'ok', 4500);
      if (curFolder === f.id) setCurFolder(f.parentId);
      await refreshFolders();
    } catch (e: any) { toast(e?.message ?? 'Gagal menghapus folder.', 'err'); }
    finally { setFolderBusy(false); }
  }
  async function moveSel(target: string | null) {
    if (moveBusy) return;
    setMoveBusy(true);
    try {
      const r = await moveSelectedToFolder(photos, selIds, target);
      if (!r.moved) toast(r.skipped ? `Tidak ada yang dipindah — ${r.skipped} item belum tersinkron (Cloud).` : 'Tidak ada yang berubah.', 'info', 4500);
      else toast(r.skipped ? `${r.moved} item dipindahkan, ${r.skipped} dilewati (belum tersinkron)` : `${r.moved} item dipindahkan`, 'ok', 4000);
      setMoveOpen(false);
      exitSel();
    } catch (e: any) { toast(e?.message ?? 'Gagal memindahkan.', 'err'); }
    finally { setMoveBusy(false); }
  }
  // R23: salin/tempel fisik — papan salin (pilih -> Salin; folder tujuan -> Tempel)
  function salinSel() {
    if (!selIds.size) return;
    const ok = photos.filter((p) => selIds.has(p.id) && p.state === 'synced' && !p.metaDirty);
    if (!ok.length) { toast('Pilihan belum ada yang tersinkron (Cloud) — tunggu unggahan selesai.', 'info', 4500); return; }
    setClip(ok.map((p) => p.id));
    toast(`${ok.length} item tersalin ke papan — buka folder tujuan lalu tekan Tempel`, 'ok', 4500);
  }
  async function pasteClip() {
    if (!clip || !clip.length || pasteBusy) return;
    const target = gmode === 'folder' ? curFolder || null : null;
    setPasteBusy(true);
    try {
      const r = await copyPhotosToFolder(photos, clip, target);
      const tujuan = target === null ? 'galeri akar' : folderLabel(folders ?? [], target) || 'folder';
      if (r.copied) {
        toast(`${r.copied} item disalin ke ${tujuan} — salinan muncul setelah sinkron`, 'ok', 5000);
        setClip(r.remaining.length ? r.remaining : null);
      } else if (r.error) {
        toast(r.error, 'err', 5000);
        if (r.remaining.length) setClip(r.remaining);
      } else {
        toast(r.skipped ? `Tidak ada yang disalin — ${r.skipped} item belum tersinkron.` : 'Tidak ada yang disalin.', 'info', 4500);
        setClip(null);
      }
      if (r.failed) toast(`${r.failed} item ditolak server saat disalin.`, 'info', 5000);
    } finally { setPasteBusy(false); }
  }

  // R23: tarik-lepas antar folder — sentuh: tahan +-1/3 detik lalu geser; PC: tahan klik kiri.
  const dragRef = useRef<{ ids: string[]; x: number; y: number; over: string | null } | null>(null);
  const ghostRef = useRef<HTMLDivElement | null>(null);
  const dragCleanRef = useRef<(() => void) | null>(null);
  useEffect(() => () => { dragCleanRef.current?.(); }, []); // lepas semua pendengar bila layar ditutup
  function dragStart(e: React.PointerEvent, p: PhotoRec) {
    if (dragRef.current || dragCleanRef.current) return; // seretan lain sedang berjalan
    if (e.pointerType === 'mouse' && e.button !== 0) return;
    const wrapEl = e.currentTarget as HTMLDivElement;
    const pid = e.pointerId;
    const startX = e.clientX; const startY = e.clientY;
    const picked = selMode && selIds.has(p.id) ? [...selIds] : [p.id];
    let timer = 0;
    let done = false;
    const detachAll = () => {
      window.removeEventListener('pointermove', onMove);
      window.removeEventListener('pointerup', onUp);
      window.removeEventListener('pointercancel', onCancel);
      window.removeEventListener('touchmove', blockTouch);
      document.removeEventListener('contextmenu', blockCtx);
    };
    const finish = () => {
      if (done) return;
      done = true;
      if (timer) clearTimeout(timer);
      timer = 0;
      detachAll();
      dragRef.current = null;
      setDrag(null);
      document.body.classList.remove('r23-dragging');
      setTimeout(() => document.removeEventListener('click', blockClick, true), 0);
      dragCleanRef.current = null;
    };
    const blockClick = (ev: Event) => { ev.stopPropagation(); ev.preventDefault(); }; // seretan tidak boleh menjadi klik
    const blockTouch = (ev: TouchEvent) => { if (dragRef.current) ev.preventDefault(); }; // cegah gulir layar saat menyeret
    const blockCtx = (ev: Event) => { if (dragRef.current) ev.preventDefault(); };
    const onMove = (ev: PointerEvent) => {
      const d = dragRef.current;
      if (!d) { // belum aktif: bergeser jauh = sedang menggulir, bukan menyeret
        if (Math.hypot(ev.clientX - startX, ev.clientY - startY) > 10) finish();
        return;
      }
      d.x = ev.clientX; d.y = ev.clientY;
      if (ghostRef.current) ghostRef.current.style.transform = ghostPos(d);
      const el = document.elementFromPoint(d.x, d.y)?.closest('[data-droptarget]');
      const over = el ? el.getAttribute('data-droptarget') : null;
      if (over !== d.over) { d.over = over; setDrag({ count: d.ids.length, over }); }
    };
    const onUp = (ev: PointerEvent) => {
      const d = dragRef.current;
      if (!d) { finish(); return; } // ketukan biasa — klik dibiarkan lewat ke sel
      const x = ev.clientX; const y = ev.clientY;
      const ids = d.ids;
      finish();
      const el = document.elementFromPoint(x, y)?.closest('[data-droptarget]');
      if (!el) return; // dilepas bukan di atas folder — batal tanpa pesan
      const attr = el.getAttribute('data-droptarget');
      const target = attr === 'root' ? null : attr;
      const eff = ids.filter((id) => { const q = photos.find((z) => z.id === id); return !!q && (q.folderId ?? null) !== target; });
      if (!eff.length) { toast('Sudah berada di folder itu — tidak ada yang berubah.', 'info', 3500); return; }
      void (async () => {
        try {
          const r = await moveSelectedToFolder(photos, new Set(eff), target);
          if (!r.moved) toast(r.skipped ? `Tidak ada yang dipindah — ${r.skipped} item belum tersinkron (Cloud).` : 'Tidak ada yang berubah.', 'info', 4500);
          else toast(r.skipped ? `${r.moved} item dipindahkan, ${r.skipped} dilewati (belum tersinkron)` : `${r.moved} item dipindahkan`, 'ok', 4000);
        } catch (err: any) { toast(err?.message ?? 'Gagal memindahkan.', 'err'); }
      })();
    };
    const onCancel = () => finish();
    const activate = () => {
      timer = 0;
      const okIds = photos.filter((q) => picked.includes(q.id) && q.state === 'synced' && !q.metaDirty).map((q) => q.id);
      if (!okIds.length) { toast('Item belum tersinkron (Cloud) — tidak bisa dipindah.', 'info', 4000); finish(); return; }
      dragRef.current = { ids: okIds, x: startX, y: startY, over: null };
      setDrag({ count: okIds.length, over: null });
      document.body.classList.add('r23-dragging');
      try { wrapEl.setPointerCapture(pid); } catch { /* tak didukung — pendengar window sudah cukup */ }
      window.addEventListener('touchmove', blockTouch, { passive: false });
      document.addEventListener('contextmenu', blockCtx);
      document.addEventListener('click', blockClick, true);
    };
    window.addEventListener('pointermove', onMove);
    window.addEventListener('pointerup', onUp);
    window.addEventListener('pointercancel', onCancel);
    dragCleanRef.current = finish;
    timer = window.setTimeout(activate, 320);
  }


  return (
    <div className={`screen${dp && sel ? ' dp-open' : ''}${gateBlocked ? ' gated' : ''}`}>
      <Bar title="Galeri" onBack={back}
        right={(
          <>
            {/* R106 (permintaan staf 2026-12-02): SARING, URUTKAN, PILIH & IMPOR
                pindah ke BAR ATAS, di samping tombol Cari — dulu mereka baris
                alat tersendiri (.fbar) di bawah tab. Kotak pencarian tetap
                mengembang ke BAWAH saat diketuk, jadi aman. Dalam mode pilih
                banyak: Saring & Urutkan tetap ada (untuk pilih-semua hasil
                saringan), Cari/Pilih/Impor disembunyikan seperti sebelumnya. */}
            {!selMode && (
              <button className={`icon-btn ${searchOpen || q ? 'on' : ''}`} onClick={() => { if (searchOpen) { setSearchOpen(false); setQ(''); } else setSearchOpen(true); }}
                aria-label="Cari di galeri" aria-expanded={searchOpen || !!q} title="Cari: nama, kelas, project, catatan, teks foto…"><Search size={20} /></button>
            )}
            <button className="icon-btn" onClick={() => setShowFilters(true)} title={`Saring${activeFilters ? ` — ${activeFilters} aktif` : ''}`} aria-label={activeFilters ? `Saring (${activeFilters} saringan aktif)` : 'Saring'}>
              <SlidersHorizontal size={20} />{activeFilters ? <i className="fbdot" aria-hidden="true">{activeFilters}</i> : null}
            </button>
            <button className="icon-btn" data-dir={sortDir} onClick={() => setShowSort(true)} title={`Urutkan: ${sortLabel} (${sortDir === 'asc' ? 'menaik' : 'menurun'})`} aria-label="Urutkan">
              <ArrowDownUp size={20} />
            </button>
            {!selMode && (
              <button className="icon-btn" onClick={() => setSelMode(true)} disabled={sorted.length === 0} title="Pilih beberapa foto/video" aria-label="Pilih"><CheckSquare size={20} /></button>
            )}
            {!selMode && (
              <button className="icon-btn" onClick={() => fileRef.current?.click()} disabled={upl !== null} title="Impor foto/video dari perangkat" aria-label="Impor"><Upload size={20} /></button>
            )}
          </>
        )} />

      {/* R107 (permintaan staf 2026-12-02): baris galeri, baris project/nama
          project, baris jumlah item sampai pilihan tampilan Rincian — SEMUA
          dikelompokkan jadi SATU KARTU PIL MELAYANG BERKACA (pola pil
          navigasi: blur latar + tepi melengkung). Kartu DI DEPAN konten —
          isi galeri yang digulir LEWAT DI BAWAH kacanya (jarak atas diukur
          gheadRef → padTop). Saat Quick Look terbuka, isi di balik kartu
          di-blur (data-ql + kain .ql-scrim). Mode folder: kartu statis
          (kelas .fm) — alur folder tidak berubah. */}
      <div className={`gal-wrap${gmode === 'folder' ? ' fm' : ''}`} data-ql={peek ? '1' : undefined}>
      <div className="ghead" ref={gheadRef}>
        <div className="ghead-card">

      {(searchOpen || q) && (
        <div className="gsearch">
          <input className="input" autoFocus style={{ flex: 1, minWidth: 0 }} value={q} onChange={(e) => setQ(e.target.value)}
            placeholder="Cari: nama, kelas, project, catatan, teks foto…" enterKeyHint="search" aria-label="Pencarian"
            onKeyDown={(e) => { if (e.key === 'Enter' && smartOn && ai.smart && dq.trim()) void runSmart(); } } />
          {q && <button className="icon-btn" onClick={() => setQ('')} aria-label="Hapus pencarian">✕</button>}
          {ai.smart && (
            <button className={`chip ${smartOn ? 'sel' : ''}`} onClick={toggleSmart} aria-pressed={smartOn}
              title="Pintar — cari berdasar makna (bukan kata persis). Aktifkan lalu tekan Enter."><Sparkles size={14} />Pintar</button>
          )}
        </div>
      )}

      {/* R116: TAMPILAN PERANGKAT — default galeri kini media PERANGKAT INI
          (bukan semua perangkat workspace). Ketuk untuk ganti pilihan &
          memasang pin (maks 5); chip "Sudah diunduh" = saringan R116. */}
      <div className="chips-row sc-row" role="group" aria-label="Tampilkan media dari perangkat mana">
        <button className={`chip sc-chip${devScope === 'all' ? '' : ' sel'}`} onClick={() => setScopeOpen(true)} aria-haspopup="dialog"
          title="Tampilkan media dari perangkat mana — Perangkat ini / Ini + yang dipasang (pin) / Semua perangkat">
          <MonitorSmartphone size={13} aria-hidden="true" />{scopeChipLabel} ({scopeTotal})
        </button>
        {locF === 'local' && (
          <button className="chip sel" onClick={() => setLocF('')} aria-pressed="true" title="Matikan saringan unduhan">
            <HardDrive size={13} aria-hidden="true" />Sudah diunduh ({localCount}) ✕
          </button>
        )}
      </div>

      <div className="tabs">{FILTERS.map(([k, l]) => <button key={k} className={f === k ? 'sel' : ''} onClick={() => setF(k)}>{l} ({counts[k]})</button>)}</div>

      {(dupHeld.length > 0 || trashF === 'trash') && (
        <div className="dup-banner" role="status">
          {dupHeld.length > 0 && (<>
            <b>{dupHeld.length} foto mirip menunggu keputusan</b>
            <button className="btn" onClick={() => setDupOpen(true)}><Eye size={16} />Tinjau</button>
            <span className="hint">Pemeriksaan dobel sebelum kirim ke cloud — sidik jari visual di perangkat ini (hash tidak diunggah).</span>
          </>)}
          {trashF === 'trash' && (<>
            <b><Archive size={15} /> Sampah ({trashCount})</b>
            <span className="hint">Item di sampah disembunyikan dari galeri utama di semua perangkat, tapi tidak dihapus — berkas & kuota cloud tetap utuh. Pulihkan lewat menu tiap item / mode Pilih; tombol Hapus di tampilan ini berarti permanen.</span>
          </>)}
        </div>
      )}

      {projects.length > 0 && (
        <div className="chips-row">
          <button className={`chip ${proj === '' ? 'sel' : ''}`} onClick={() => setProj('')}>Semua project</button>
          {projects.map((p) => <button key={p.id} className={`chip ${proj === p.name ? 'sel' : ''}`} onClick={() => setProj(p.name)}>{p.name}</button>)}
          {hasNoProject && <button className={`chip ${proj === NOPROJ ? 'sel' : ''}`} onClick={() => setProj(NOPROJ)}>— tanpa project</button>}
        </div>
      )}

      {(twinCount.size > 0 || twinOnly) && (
        <div className="chips-row">
          <button className={`chip ${twinOnly ? 'sel' : ''}`} onClick={() => setTwinOnly((v) => !v)} aria-pressed={twinOnly}
            title="Tampilkan hanya foto yang punya kembar (nyaris sama) — perlu indeks kembar dulu"><Copy size={13} />Kembar ({twinCount.size})</button>
        </div>
      )}

      {slLabelCounts.length > 0 && (
        <div className="chips-row">
          {slLabelCounts.slice(0, 10).map(([lb, n]) => (
            <button key={lb} className={`chip ${slLabel === lb ? 'sel' : ''}`} onClick={() => setSlLabel((v) => (v === lb ? '' : lb))} aria-pressed={slLabel === lb}
              title={`Tampilkan hanya foto berlabel &quot;${lb}&quot; — saran AI di perangkat ini`}>{lb} ({n})</button>
          ))}
        </div>
      )}

      {/* R106: baris alat pertama (.fbar-ic: Saring/Urutkan/Pilih/Impor)
          DIHAPUS — keempatnya naik ke bar atas (lihat Bar right di atas).
          Alat AI massal ada di baris tersendiri di bawah. */}
      {((ai.ocr && ocrSupported()) || ai.twins || (ai.labels && smartSupported())) && (
        <div className="fbar fbar-ic">
          <span className="hint">Alat AI:</span>
          {ai.ocr && ocrSupported() && (
            <button className="btn" onClick={() => setOcrBulk((s) => ({ ...OCR_BULK_IDLE, open: true }))} disabled={ocrBulk.busy}
              title="Indeks teks foto (OCR) — simpan teks di perangkat supaya bisa dicari" aria-label="Indeks teks (OCR)"><ScanText size={16} /></button>
          )}
          {ai.twins && (
            <button className="btn" onClick={() => setPhBulk((s) => ({ ...PH_BULK_IDLE, open: true }))} disabled={phBulk.busy}
              title="Cari foto kembar (nyaris sama) — sidik jari visual" aria-label="Cari kembar"><Copy size={16} /></button>
          )}
          {ai.labels && smartSupported() && (
            <button className="btn" onClick={() => setSlBulk((s) => ({ ...SL_BULK_IDLE, open: true }))} disabled={slBulk.busy}
              title="Saran label otomatis dari teks foto (AI di perangkat)" aria-label="Label pintar"><Tags size={16} /></button>
          )}
        </div>
      )}
      <div className="fbar">
        <span className="hint">{sorted.length} item{smartLive && smartRank ? ' (diurutkan kemiripan makna)' : ''}</span>
        <span className="spacer" />
        <button className={`btn ${gmode === 'folder' ? 'primary' : ''}`} onClick={() => { setGmode(gmode === 'folder' ? 'galeri' : 'folder'); setCurFolder(''); }} aria-pressed={gmode === 'folder'} title="Mode folder — telusuri & tata folder" aria-label="Folder"><Folder size={16} /></button>
        {view === 'grid' && (
          <span className="colstep" role="group" aria-label="Kepadatan kisi">
            <button onClick={() => stepCols(-1)} aria-label="Kolom lebih sedikit" disabled={colsSetting === 0}>−</button>
            <button className="colstep-n" onClick={() => setShowDensity(true)} aria-label="Atur kepadatan kisi" title="Kepadatan kisi (jumlah kolom)">{colsSetting === 0 ? 'oto' : colsSetting}</button>
            <button onClick={() => stepCols(1)} aria-label="Kolom lebih banyak">+</button>
          </span>
        )}
        <button className={`btn ${view === 'grid' ? 'primary' : ''}`} onClick={() => setView('grid')} aria-label="Tampilan kisi" aria-pressed={view === 'grid'} title="Tampilan kisi"><LayoutGrid size={16} /></button>
        <button className={`btn ${view === 'tabel' ? 'primary' : ''}`} onClick={() => setView('tabel')} aria-label="Tampilan tabel" aria-pressed={view === 'tabel'} title="Tampilan tabel (ringkas)"><List size={16} /></button>
        <button className={`btn ${view === 'detail' ? 'primary' : ''}`} onClick={() => setView('detail')} aria-label="Tampilan rincian" aria-pressed={view === 'detail'} title="Tampilan rincian (thumbnail + info)"><Rows3 size={16} /></button>
      </div>

        </div>{/* .ghead-card */}
      </div>{/* .ghead */}
      {/* R107: baris status Pintar & unggahan berada DI BAWAH kartu melayang
          (jarak padTop) — bukan tertutup kacanya. Pembungkus hanya tampil
          bila ada isinya (tak menggeser konten saat kosong). */}
      {(smartBusy || (smartLive && !smartBusy && (smartErr || smartRank))) && (
        <div style={{ paddingTop: padTop }}>
      {smartBusy && (
        <div style={{ padding: '6px 12px' }}>
          {smartPct != null ? (
            <>
              <div className="meter" role="progressbar" aria-valuenow={smartPct} aria-valuemin={0} aria-valuemax={100} aria-label="Progres pencarian pintar"><div style={{ width: `${smartPct}%` }} /></div>
              <p className="hint">{smartLabel} {smartPct}% — jangan tutup layar ini.</p>
            </>
          ) : <p className="hint">{smartLabel} — jangan tutup layar ini.</p>}
        </div>
      )}
      {smartLive && !smartBusy && smartErr && (
        <p className="err-text" style={{ margin: '0 12px' }} role="alert">{smartErr} <button className="btn sm" style={{ marginLeft: 8 }} onClick={() => setSmartOn(false)}>Matikan Pintar</button></p>
      )}
      {smartLive && !smartBusy && !smartErr && smartRank && smartRank.length === 0 && (
        <p className="hint" style={{ margin: '0 12px' }}>Tidak ada yang cukup mirip dengan “{dq}” — coba frasa lain, atau matikan Pintar untuk pencarian kata persis.</p>
      )}
      {smartLive && !smartBusy && !smartErr && smartRank && smartRank.length > 0 && smartStat && (
        <p className="hint" style={{ margin: '0 12px' }}>Pintar: {smartStat}. Cth: frasa beda tetap ketemu asal maknanya mirip — kata persis tidak diwajibkan.</p>
      )}
        </div>
      )}
      {smartAsk && (
        <div className="modal" onClick={() => setSmartAsk(false)}>
          <div className="sheet" onClick={(e) => e.stopPropagation()}>
            <b><Sparkles size={16} /> Pencarian pintar</b>
            <p className="hint">Mencari berdasar MAKNA — “upacara bendera” juga menemukan item bertulis “hari kemerdekaan”, tanpa perlu kata yang sama. Saringan lain (kelas/project/perangkat/waktu) tetap bekerja.</p>
            <p className="fs-section">Jujur soal biaya</p>
            <p className="hint">• Sekali pakai pertama mengunduh ±136 MB (model 118 MB + kamus 17 MB + mesin 0,6 MB) — selanjutnya tersimpan di perangkat. Sebaiknya lewat wifi.<br />• Mesin wasm ±14 MB sudah ada bila pernah memakai Potong latar.<br />• AI bekerja DI PERANGKAT: teks nama/kelas/project/catatan TIDAK diunggah.<br />• Pencarian pertama membuat indeks per item — bisa 1–3 menit untuk ratusan foto (tergantung perangkat); layar tetap menyala.<br />• HP dengan RAM kecil bisa gagal memuat model — kalau gagal, matikan Pintar dan pakai pencarian biasa.</p>
            <div className="row" style={{ marginTop: 10 }}>
              <button className="btn primary" onClick={() => { setSmartAsk(false); setSmartOn(true); if (dq.trim()) void runSmart(); }}>Aktifkan</button>
              <button className="btn" onClick={() => setSmartAsk(false)}>Jangan dulu</button>
            </div>
          </div>
        </div>
      )}
      {ocrBulk.open && (
        <div className="modal" onClick={() => { if (!ocrBulk.busy) setOcrBulk((s) => ({ ...s, open: false })); }}>
          <div className="sheet" onClick={(e) => e.stopPropagation()}>
            <b><ScanText size={16} /> Indeks teks foto (OCR)<InfoDot title="Indeks teks foto (OCR)" text={'Mesin membaca tulisan di foto (pengumuman, spanduk, dokumen) lalu menyimpan teksnya di perangkat ini supaya kotak pencarian galeri bisa menemukannya. Foto asli tidak berubah; teks TIDAK diunggah. Kesalahan baca bisa diperbaiki lewat Detail foto → Baca teks → sunting → Perbarui.'} /></b>
            <div className="kv"><span>Sudah terindeks</span><b>{ocrIdx.size} foto</b></div>
            <div className="kv"><span>Menunggu indeks</span><b>{ocrPlan.targets.length} foto{ocrPlan.capped ? ` — ditutup ${OCR_BULK_MAX} per putaran, jalankan ulang untuk lanjut` : ''}</b></div>
            {ocrPlan.cloud > 0 && <div className="kv"><span>Perlu unduhan cloud</span><b>{ocrPlan.cloud} foto (memakai kuota internet)</b></div>}
            {ocrPlan.targets.length > 0 && (
              <p className="hint">Jujur soal biaya: pemakai pertama mengunduh ±5,3 MB (sekali saja); ±2–6 detik per foto di laptop, lebih lama di HP; layar ini jangan ditutup selama proses. Foto tanpa tulisan terbaca dihitung gagal — itu normal. Pencarian Pintar (R27) belum membaca teks OCR — kotak pencarian biasa yang membacanya.</p>
            )}
            {ocrBulk.busy ? (
              <>
                {ocrBulk.pct != null && (
                  <div className="meter" role="progressbar" aria-valuenow={ocrBulk.pct} aria-valuemin={0} aria-valuemax={100} aria-label="Progres indeks teks"><div style={{ width: `${ocrBulk.pct}%` }} /></div>
                )}
                <p className="hint">{ocrBulk.label}{ocrBulk.pct != null ? ` — ${ocrBulk.pct}%` : ''} — jangan tutup layar ini.</p>
                <p className="hint">Tersimpan {ocrBulk.ok} · gagal {ocrBulk.fail}{ocrBulk.skip ? ` · dilewati ${ocrBulk.skip}` : ''} dari {ocrBulk.total}</p>
                <button className="btn block" style={{ marginTop: 8 }} onClick={() => { ocrStop.current = true; }}>Hentikan (kemajuan tersimpan)</button>
              </>
            ) : (
              <>
                {ocrBulk.err && <p className="err-text" role="alert">{ocrBulk.err}</p>}
                {ocrBulk.done > 0 && <p className="hint">Putaran terakhir: {ocrBulk.ok} tersimpan ({ocrBulk.words} kata){ocrBulk.fail ? `, ${ocrBulk.fail} gagal` : ''}{ocrBulk.skip ? `, ${ocrBulk.skip} dilewati` : ''}.</p>}
                <div className="row" style={{ marginTop: 10 }}>
                  <button className="btn primary" disabled={!ocrPlan.targets.length} onClick={() => void runOcrBulk()}>
                    <ScanText size={16} />{ocrPlan.targets.length ? `Mulai baca ${ocrPlan.targets.length} foto` : 'Semua sudah terindeks'}
                  </button>
                  <button className="btn" onClick={() => setOcrBulk((s) => ({ ...s, open: false }))}>Tutup</button>
                </div>
              </>
            )}
          </div>
        </div>
      )}
      {phBulk.open && (
        <div className="modal" onClick={() => { if (!phBulk.busy) setPhBulk((s) => ({ ...s, open: false })); }}>
          <div className="sheet" onClick={(e) => e.stopPropagation()}>
            <b><Copy size={16} /> Cari foto kembar (pHash)<InfoDot title="Cari foto kembar (pHash)" text={'Sidik jari visual tiap foto dihitung di perangkat ini (foto dikecilkan ke 32×32 lalu DCT — cepat, tanpa unduhan mesin apa pun). Foto dengan kemiripan nyaris sama (retake, dobel unggah, salinan) ditandai badge ×N, bisa difilter lewat chip “Kembar”, dan daftarnya terlihat di Detail foto. Hash TIDAK diunggah; foto asli tidak berubah.'} /></b>
            <div className="kv"><span>Sudah terindeks</span><b>{phIdx.size} foto</b></div>
            <div className="kv"><span>Kembar terdeteksi</span><b>{twinCount.size} foto</b></div>
            <div className="kv"><span>Menunggu indeks</span><b>{phPlan.targets.length} foto{phPlan.capped ? ` — ditutup ${PH_BULK_MAX} per putaran, jalankan ulang untuk lanjut` : ''}</b></div>
            {phPlan.cloud > 0 && <div className="kv"><span>Perlu unduhan cloud</span><b>{phPlan.cloud} foto (memakai kuota internet)</b></div>}
            {phPlan.targets.length > 0 && (
              <p className="hint">Jujur soal biaya: cepat — ±0,1–0,5 detik per foto di laptop, sedikit lebih lama di HP; foto yang tinggal di cloud diunduh sementara untuk dihitung. Layar ini jangan ditutup selama proses. Tanda kembar muncul setelah proses selesai.</p>
            )}
            {phBulk.busy ? (
              <>
                {phBulk.total > 0 && (
                  <div className="meter" role="progressbar" aria-valuenow={Math.round((phBulk.done / phBulk.total) * 100)} aria-valuemin={0} aria-valuemax={100} aria-label="Progres indeks kembar"><div style={{ width: `${Math.round((phBulk.done / phBulk.total) * 100)}%` }} /></div>
                )}
                <p className="hint">{phBulk.label} — jangan tutup layar ini.</p>
                <p className="hint">Tersimpan {phBulk.ok} · gagal {phBulk.fail}{phBulk.skip ? ` · dilewati ${phBulk.skip}` : ''} dari {phBulk.total}</p>
                <button className="btn block" style={{ marginTop: 8 }} onClick={() => { phStop.current = true; }}>Hentikan (kemajuan tersimpan)</button>
              </>
            ) : (
              <>
                {phBulk.err && <p className="err-text" role="alert">{phBulk.err}</p>}
                {phBulk.done > 0 && <p className="hint">Putaran terakhir: {phBulk.ok} dihitung{phBulk.fail ? `, ${phBulk.fail} gagal` : ''}{phBulk.skip ? `, ${phBulk.skip} dilewati` : ''}.</p>}
                <div className="row" style={{ marginTop: 10 }}>
                  <button className="btn primary" disabled={!phPlan.targets.length} onClick={() => void runPhBulk()}>
                    <Copy size={16} />{phPlan.targets.length ? `Hitung ${phPlan.targets.length} foto` : 'Semua sudah terindeks'}
                  </button>
                  <button className="btn" onClick={() => setPhBulk((s) => ({ ...s, open: false }))}>Tutup</button>
                </div>
              </>
            )}
          </div>
        </div>
      )}
      {slBulk.open && (
        <div className="modal" onClick={() => { if (!slBulk.busy) setSlBulk((s) => ({ ...s, open: false })); }}>
          <div className="sheet" onClick={(e) => e.stopPropagation()}>
            <b><Tags size={16} /> Label pintar (saran AI)<InfoDot title="Label pintar (saran AI)" text={'Mesin AI pencari pintar membaca teks tiap foto — nama, kelas, project, catatan, dan hasil Indeks teks bila ada — lalu menyarankan label (mis. upacara, menggambar, dokumen) yang bisa difilter lewat baris chip di galeri. Semuanya dihitung DI PERANGKAT ini; label TIDAK diunggah, foto asli tidak berubah, dan tidak ada unduhan foto — foto yang ada di cloud pun tak perlu diunduh.'} /></b>
            <div className="kv"><span>Sudah dianalisis</span><b>{slIdx.size} foto</b></div>
            <div className="kv"><span>Berlabel</span><b>{slLabeled} foto</b></div>
            <div className="kv"><span>Menunggu</span><b>{slPlan.targets.length} foto{slPlan.capped ? ` — ditutup ${SL_BULK_MAX} per putaran, jalankan ulang untuk lanjut` : ''}{slPlan.noText ? ` · ${slPlan.noText} tanpa teks (dilewati)` : ''}</b></div>
            {slPlan.targets.length > 0 && (
              <p className="hint">Jujur soal biaya: pemakai pertama mesin mengunduh ±163 MB (sekali saja — lewat wifi); setelah itu ±0,3–1 detik per foto. Layar ini jangan ditutup selama proses. Label tiap foto bisa diperiksa & disunting lewat Detail foto → Label pintar.</p>
            )}
            {slBulk.busy ? (
              <>
                {slBulk.total > 0 && (
                  <div className="meter" role="progressbar" aria-valuenow={Math.round((slBulk.done / slBulk.total) * 100)} aria-valuemin={0} aria-valuemax={100} aria-label="Progres label pintar"><div style={{ width: `${Math.round((slBulk.done / slBulk.total) * 100)}%` }} /></div>
                )}
                <p className="hint">{slBulk.label} — jangan tutup layar ini.</p>
                <p className="hint">Tersimpan {slBulk.ok} · gagal {slBulk.fail}{slBulk.skip ? ` · dilewati ${slBulk.skip}` : ''} dari {slBulk.total}</p>
                <button className="btn block" style={{ marginTop: 8 }} onClick={() => { slStop.current = true; }}>Hentikan (kemajuan tersimpan)</button>
              </>
            ) : (
              <>
                {slBulk.err && <p className="err-text" role="alert">{slBulk.err}</p>}
                {slBulk.done > 0 && <p className="hint">Putaran terakhir: {slBulk.ok} dianalisis{slBulk.fail ? `, ${slBulk.fail} gagal` : ''}{slBulk.skip ? `, ${slBulk.skip} dilewati` : ''}.</p>}
                <div className="row" style={{ marginTop: 10 }}>
                  <button className="btn primary" disabled={!slPlan.targets.length} onClick={() => void runSlBulk()}>
                    <Tags size={16} />{slPlan.targets.length ? `Labeli ${slPlan.targets.length} foto` : 'Semua sudah dianalisis'}
                  </button>
                  <button className="btn" onClick={() => setSlBulk((s) => ({ ...s, open: false }))}>Tutup</button>
                </div>
              </>
            )}
          </div>
        </div>
      )}

      {gmode === 'folder' && (
        <div className="fbrowse">
          <div className="fcrumbs" aria-label="Lokasi folder saat ini">
            <button className={`fcrumb${curFolder === '' ? ' cur' : ''}${drag ? ' drop-hint' : ''}${drag?.over === 'root' ? ' drop-over' : ''}`} data-droptarget="root" onClick={() => setCurFolder('')}>Akar</button>
            {crumbs.map((c) => (
              <span key={c.id} className="fcrumbseg">
                <span className="fsep" aria-hidden="true"><ChevronRight size={13} /></span>
                <button className={`fcrumb${c.id === curFolder ? ' cur' : ''}${drag ? ' drop-hint' : ''}${drag?.over === c.id ? ' drop-over' : ''}`} data-droptarget={c.id} onClick={() => setCurFolder(c.id)}>{c.name}</button>
              </span>
            ))}
          </div>
          {/* R57: tombol folder IKON-SAJA (permintaan staf: ringkas di layar
              kecil) — keterangan penuh di tooltip (title) + label aksesibilitas. */}
          <div className="fbar" style={{ padding: '6px 0', border: 0, background: 'none' }}>
            <button className="btn ico" onClick={() => { setNewFolderName(''); setNewFolderOpen(true); }} disabled={folderBusy || folders === null} title="Folder baru — buat subfolder di sini" aria-label="Folder baru"><FolderPlus size={17} /></button>
            {clip && (
              <button className="btn primary" onClick={() => void pasteClip()} disabled={folderBusy || pasteBusy} title="Tempel salinan ke sini (berkas baru)">
                <ClipboardPaste size={16} />Tempel{clip.length ? ` (${clip.length})` : ''}
              </button>
            )}
            {curFolderRec && (
              <>
                <button className="btn ico primary" onClick={openShareFolder} disabled={folderBusy} title="Bagikan folder — tautan view-only untuk wali murid (isi folder saat ini, tanpa subfolder); pilih masa berlaku / PIN" aria-label="Bagikan folder"><Share2 size={17} /></button>
                <button className="btn ico" onClick={() => { setNoteText(curFolderRec.note ?? ''); setNoteFolder(curFolderRec); }} disabled={folderBusy} title="Catatan folder — pengingat (mis. seragam / urutan foto) yang tampil di galeri semua perangkat" aria-label="Catatan folder"><StickyNote size={17} /></button>
                <button className="btn ico" onClick={() => { setRenName(curFolderRec.name); setRenFolder(curFolderRec); }} disabled={folderBusy} title="Ubah nama folder ini" aria-label="Ubah nama"><Pencil size={17} /></button>
                <button className="btn ico danger" onClick={() => void deleteFolderAsk(curFolderRec)} disabled={folderBusy} title="Hapus folder — isi naik ke folder induk (tidak terhapus)" aria-label="Hapus folder"><Trash2 size={17} /></button>
              </>
            )}
            <span className="spacer" />
            {/* R29: status ringkas inline — dulu blok besar "Tidak ada subfolder" menutupi foto */}
            <span className="hint">{folders === null ? 'Memuat folder…' : subs.length === 0 ? (curFolder === '' ? 'belum ada folder' : 'belum ada subfolder') : `${subs.length} folder`}</span>
            <button className={`btn sm ${folderView === 'baris' ? 'primary' : ''}`} onClick={() => setFolderView('baris')} aria-pressed={folderView === 'baris'} title="Folder: baris ringkas" aria-label="Folder: baris"><List size={15} /></button>
            <button className={`btn sm ${folderView === 'kartu' ? 'primary' : ''}`} onClick={() => setFolderView('kartu')} aria-pressed={folderView === 'kartu'} title="Folder: kartu" aria-label="Folder: kartu"><LayoutGrid size={15} /></button>
          </div>
          {curFolderRec?.note && (
            <button className="fnote" onClick={() => { setNoteText(curFolderRec.note ?? ''); setNoteFolder(curFolderRec); }} title="Sunting catatan folder ini" aria-label="Sunting catatan folder">
              <StickyNote size={14} aria-hidden="true" />
              <span className="fnote-txt">{curFolderRec.note}</span>
            </button>
          )}
          {folders !== null && subs.length > 0 && (folderView === 'baris' ? (
            <div className="frows">
              {subs.map((f) => (
                <div key={f.id} className={'frow' + (drag ? ' drop-hint' : '') + (drag?.over === f.id ? ' drop-over' : '')} data-droptarget={f.id}>
                  <button className="frow-main" onClick={() => setCurFolder(f.id)} aria-label={`Buka folder ${f.name}`}>
                    <Folder size={16} aria-hidden="true" />
                    <span className="frow-name">{f.name}</span>{!!f.note && <span className="fnote-ic" title="Punya catatan" aria-label="Punya catatan"><StickyNote size={12} aria-hidden="true" /></span>}
                    <span className="frow-meta">{directCounts.get(f.id) ?? 0} item{subCounts.get(f.id) ? ` · ${subCounts.get(f.id)} sub` : ''}</span>
                    <ChevronRight size={14} className="frow-chev" aria-hidden="true" />
                  </button>
                  <button className="icon-btn frow-act" onClick={() => { setRenName(f.name); setRenFolder(f); }} disabled={folderBusy} aria-label={`Ubah nama folder ${f.name}`} title="Ubah nama"><Pencil size={14} /></button>
                  <button className="icon-btn frow-act" onClick={() => void deleteFolderAsk(f)} disabled={folderBusy} aria-label={`Hapus folder ${f.name}`} title="Hapus folder — isi naik ke induk"><Trash2 size={14} /></button>
                </div>
              ))}
            </div>
          ) : (
            <div className="fgrid">
              {subs.map((f) => (
                <FolderCard key={f.id} f={f} nFoto={directCounts.get(f.id) ?? 0} nSub={subCounts.get(f.id) ?? 0} busy={folderBusy}
                  onOpen={() => setCurFolder(f.id)}
                  onRename={() => { setRenName(f.name); setRenFolder(f); }}
                  onDelete={() => void deleteFolderAsk(f)} />
              ))}
            </div>
          ))}
          {curFolder === '' && photos.some((p) => !p.folderId) && (
            <p className="hint" style={{ padding: '0 0 4px' }}>Foto di bawah ini belum masuk folder mana pun (galeri akar). Pilih foto lalu tekan Folder… untuk memindahkan.</p>
          )}
        </div>
      )}
      <input ref={fileRef} type="file" accept="image/*,video/*,audio/*" multiple style={{ display: 'none' }} onChange={onUpload} />
      {(exp !== null || upl !== null) && <p className="hint" style={{ padding: '6px 12px', paddingTop: Math.max(6, padTop + 6), margin: 0 }}>{upl !== null ? `Mengimpor… ${upl}` : `Menyiapkan ZIP… ${exp}`}</p>}

      {photos.length === 0 ? (
        <div style={{ padding: 16, paddingTop: padTop + 16 }}>
          <p className="empty">Belum ada foto. Motret dari kamera, rekam audio lewat ikon mic, atau impor foto/video/audio dari perangkat.</p>
          <button className="btn block" onClick={() => fileRef.current?.click()} disabled={upl !== null}><Upload size={18} />Impor foto / video dari perangkat</button>
        </div>
      ) : sorted.length === 0 ? (
        <p className="hint" style={{ padding: '10px 14px', paddingTop: padTop + 10, textAlign: 'center' }}>{gmode === 'folder' && curFolder === '' && photos.length > 0 ? 'Semua foto sudah berada di folder — tidak ada foto lepas di galeri akar.' : 'Tidak ada yang cocok. Coba ubah pencarian atau saringan.'}</p>
      ) : view === 'tabel' ? (
        <div className="tscroll" style={{ paddingTop: padTop, '--thead-top': `${padTop}px` } as React.CSSProperties}>
          <table className="tbl">
            <thead>
              <tr>
                {selMode && <th />}
                <th />
                <th>Nama file</th><th>Anak</th><th>Kelas</th><th>Project</th><th>Catatan</th><th>Perangkat</th><th>Tanggal</th><th>Status</th>
              </tr>
            </thead>
            <tbody>
              {sorted.slice(0, rows).map((p) => (
                <Row key={p.id} p={p} syncTick={syncTick} selMode={selMode} selected={selIds.has(p.id)} active={dp && open === p.id} ocr={ocrIdx.has(p.id)} twin={twinCount.get(p.id)}
                  onToggle={() => toggleSel(p.id)} onOpen={() => openDetail(p.id)} onCtx={onCtx} />
              ))}
            </tbody>
          </table>
          {sorted.length > rows && (
            <button className="btn tmore" onClick={() => setRows((r) => r + 200)}>
              Tampilkan {Math.min(200, sorted.length - rows)} baris lagi ({rows} dari {sorted.length})
            </button>
          )}
        </div>
      ) : view === 'detail' ? (
        <div className="dscroll" style={{ paddingTop: padTop }}>
          {sorted.slice(0, rows).map((p) => (
            <DetailRow key={p.id} p={p} syncTick={syncTick} selMode={selMode} selected={selIds.has(p.id)} active={dp && open === p.id} ocrWords={ocrIdx.get(p.id)?.words ?? null} twin={twinCount.get(p.id)} slLabels={slIdx.get(p.id)?.labels}
              onToggle={() => toggleSel(p.id)} onOpen={() => openDetail(p.id)} onCtx={onCtx} />
          ))}
          {sorted.length > rows && (
            <button className="btn tmore" onClick={() => setRows((r) => r + 200)}>
              Tampilkan {Math.min(200, sorted.length - rows)} lagi ({rows} dari {sorted.length})
            </button>
          )}
        </div>
      ) : (
        <VirtualGrid items={sorted} keyOf={(p) => p.id} ariaLabel="Galeri" cols={colsSetting || undefined} topPad={padTop} onPinchCols={(d) => stepCols(d)}
          render={(p) => (
            <div className="celldragwrap" onPointerDown={dragOn ? (e) => dragStart(e, p) : undefined}>
              <Cell p={p} syncTick={syncTick} selMode={selMode} selected={selIds.has(p.id)} active={dp && open === p.id} ocr={ocrIdx.has(p.id)} twin={twinCount.get(p.id)}
                onToggle={() => toggleSel(p.id)} onOpen={() => openDetail(p.id)} onCtx={onCtx}
                onPeek={dragOn ? undefined : (q, x, y) => setPeek({ p: q, x, y })} onPeekMenu={dragOn ? undefined : (q, x, y) => onCtx(q, x, y)} /> {/* R93: menu muncul TANPA menutup pratinjau — tutup saat jari dilepas */}
            </div>
          )} />
      )}

      {selMode && (
        <div className="selbar">
          <div className="row" style={{ marginBottom: 6 }}>
            <button className="btn ico" onClick={exitSel} title="Batal" aria-label="Batal"><X size={16} /></button>
            <span className="hint" style={{ flex: 1, textAlign: 'center' }}><b>{selIds.size}</b> dipilih</span>
            <button className="btn ico" onClick={() => setSelIds(new Set(sorted.map((p) => p.id)))} title={`Pilih semua (${sorted.length})`} aria-label={`Pilih semua (${sorted.length})`}><CheckCheck size={16} /></button>
          </div>
          {/* R103: aksi pilihan jadi STRIP IKON + LABEL TEKS di bawahnya, bisa
              DIGESER ke kanan/kiri (scroll-snap, lihat .selstrip di app.css) —
              pengguna tahu tiap ikon apa tanpa menebak (permintaan pengguna:
              "biar user juga tahu itu menu yang mau dia klik itu aslinya menu apa"). */}
          <div className="selstrip" role="toolbar" aria-label="Aksi item terpilih — geser menyamping untuk menu lainnya">
            <button className="selact" disabled={!selIds.size || bulkBusy} onClick={doShareSel} title="Bagikan"><span className="selact-ic"><Share2 size={19} /></span><span className="selact-t">Bagikan</span></button>
            <button className="selact" disabled={!selIds.size || bulkBusy} onClick={doExportSel} title="Ekspor — unduh berkas terpilih"><span className="selact-ic"><Download size={19} /></span><span className="selact-t">Unduh</span></button>
            <button className="selact" disabled={!selIds.size || bulkBusy} onClick={() => setBulkProject(true)} title="Pindah ke project…"><span className="selact-ic"><FolderKanban size={19} /></span><span className="selact-t">Project</span></button>
            <button className="selact" disabled={!selIds.size || bulkBusy} onClick={() => { setBulkClassName(''); setBulkClass(true); }} title="Ubah kelas…"><span className="selact-ic"><Users size={19} /></span><span className="selact-t">Kelas</span></button>
            <button className="selact" disabled={!selIds.size || bulkBusy} title="Favorit" onClick={async () => { const n = await bulkStar(account.id, [...selIds], true); toast(n > 0 ? `${n} item ditandai favorit.` : 'Semua pilihan sudah favorit.', 'ok'); }}><span className="selact-ic"><Star size={19} /></span><span className="selact-t">Favorit</span></button>
            <button className="selact" disabled={!selIds.size || bulkBusy} title="Batal favorit — lepas bintang dari pilihan" onClick={async () => { const n = await bulkStar(account.id, [...selIds], false); toast(n > 0 ? `${n} item dilepas dari favorit.` : 'Tidak ada yang perlu dilepas.', 'info'); }}><span className="selact-ic"><StarOff size={19} /></span><span className="selact-t">Lepas ★</span></button>
            <button className="selact" disabled={!selIds.size || bulkBusy} onClick={salinSel} title="Salin ke papan — tempel di folder lain sebagai berkas baru"><span className="selact-ic"><Copy size={19} /></span><span className="selact-t">Salin</span></button>
            <button className="selact" disabled={!selIds.size || bulkBusy} onClick={() => setKolaseSel(photos.filter((p) => selIds.has(p.id) && p.kind === 'photo' && p.state !== 'delete_pending'))} title="Kolase — gabungkan foto terpilih jadi SATU foto kolase persegi (1:1) — karya baru, foto asli tidak diubah"><span className="selact-ic"><LayoutGrid size={19} /></span><span className="selact-t">Kolase</span></button>
            <button className="selact" disabled={!selIds.size || bulkBusy} onClick={() => setA4Sel(photos.filter((p) => selIds.has(p.id) && p.kind === 'photo' && p.state !== 'delete_pending'))} title="A4 — susun foto terpilih jadi lembar cetak A4 300 DPI (unduhan JPEG siap cetak)"><span className="selact-ic"><Printer size={19} /></span><span className="selact-t">A4</span></button>
            {ai.cutout && (
              <button className="selact" disabled={!selIds.size || bulkBusy} onClick={() => setCutSel(photos.filter((p) => selIds.has(p.id) && p.kind === 'photo' && p.state !== 'delete_pending'))} title="Potong latar — salinan baru dengan latar transparan (AI di perangkat)"><span className="selact-ic"><Scissors size={19} /></span><span className="selact-t">Potong bg</span></button>
            )}
            <button className="selact" disabled={!selIds.size || bulkBusy} onClick={() => setMoveOpen(true)} title="Pindah ke folder…"><span className="selact-ic"><FolderInput size={19} /></span><span className="selact-t">Folder</span></button>
            {trashF === 'trash' ? ( // R90: tampilan Sampah — pulihkan terpilih
              <button className="selact" disabled={!selIds.size || bulkBusy} onClick={doBulkRestore} title="Pulihkan terpilih ke galeri utama"><span className="selact-ic"><Undo2 size={19} /></span><span className="selact-t">Pulihkan</span></button>
            ) : ( // R90: galeri utama — masukkan terpilih ke sampah (bisa dipulihkan)
              <button className="selact" disabled={!selIds.size || bulkBusy} onClick={doBulkArchive} title="Masukkan terpilih ke Sampah — bisa dipulihkan kapan saja"><span className="selact-ic"><Archive size={19} /></span><span className="selact-t">Sampah</span></button>
            )}
            <button className="selact danger" disabled={!selIds.size || bulkBusy} onClick={doBulkRemove} title={trashF === 'trash' ? 'Hapus permanen' : 'Hapus'}><span className="selact-ic"><Trash2 size={19} /></span><span className="selact-t">{trashF === 'trash' ? 'Hapus permanen' : 'Hapus'}</span></button>
          </div>
        </div>
      )}

      {/* R117: LEMBAR PILIH CARA UNDUH — ZIP vs BERKAS TERPISAH (tanpa ZIP).
          Edukasi izin peramban DITAMPILKAN SEBELUM unduhan beruntun dipicu
          (permintaan staf: "tampilkan edukasi, lalu keluarkan dialog izin"). */}
      {expPick && (
        <div className="ve-sheet expm" onClick={() => setExpPick(false)}>
          <div className="ve-sheet-in" onClick={(e) => e.stopPropagation()}>
            <div className="ve-sheet-hd">
              <b><Download size={15} /> Unduh {selIds.size} item — pilih cara</b>
              <button type="button" className="ve-ib" onClick={() => setExpPick(false)} aria-label="Tutup"><X size={16} /></button>
            </div>
            <div className="expm-edu">
              <b>Izin peramban untuk banyak unduhan</b>
              <p>Unduh <b>berkas terpisah (tanpa ZIP)</b> membuat peramban menyimpan banyak berkas sekaligus. Aturan keamanan peramban mewajibkan IZIN PENGGUNA lebih dulu — itulah sebabnya kami menjelaskan ini sebelum mulai:</p>
              <p>• <b>Chrome/Edge/Android</b>: setelah tombol ditekan, muncul dialog <b>“Izinkan situs ini mengunduh beberapa berkas?”</b> — pilih <b>Izinkan</b> sekali, semua berkas masuk ke folder Unduhan.</p>
              <p>• Bila didukung, Anda akan diminta <b>memilih folder tujuan sekali saja</b> — semua berkas langsung ditulis ke sana, tanpa ZIP dan tanpa dialog berulang (paling cepat untuk dibawa ke editor video lain).</p>
              <p>• <b>iPhone/iPad (Safari)</b> membatasi banyak unduhan — bila hanya 1 berkas yang tersimpan, gunakan cara ZIP.</p>
            </div>
            <div className="expm-btns">
              <button type="button" className="ve-btn pri" onClick={doExportSelFiles}>
                <Download size={15} /> Berkas terpisah (tanpa ZIP)
              </button>
              <p className="hint" style={{ margin: '2px 0 10px' }}>Cocok untuk dibawa ke CapCut / VN / InShot — tiap berkas tersimpan satu per satu.</p>
              <button type="button" className="ve-btn" onClick={doExportSelZip}>
                Satu berkas ZIP (+ daftar CSV)
              </button>
              <p className="hint" style={{ margin: '2px 0 0' }}>Rapi untuk arsip — semua item + folder per kelas dalam 1 ZIP.</p>
            </div>
          </div>
        </div>
      )}

      {/* R107: kain fokus Quick Look — menutup SELURUH isi galeri di belakang
          kartu pratinjau (isi di-blur via CSS data-ql di .gal-wrap). Ketuk di
          mana pun di kain = tutup pratinjau (ditangani pendengar
          pointerdown-luar Quick Look); gestur tahan-lama di kartu lain jadi
          tak mungkin terjadi — kartu Quick Look tidak terganggu apa pun. */}
      {peek && <div className="ql-scrim" aria-hidden="true" />}
      </div>{/* .gal-wrap */}

      {showFilters && (
        <div className="modal" onClick={() => setShowFilters(false)}>
          <div className="sheet" onClick={(e) => e.stopPropagation()}>
            <b>Saring galeri</b>
            <p className="fs-section">Kelas</p>
            <div className="row wrap">
              <button className={`chip ${!clsF ? 'sel' : ''}`} onClick={() => setClsF('')}>Semua</button>
              {classes.map((c) => <button key={c} className={`chip ${clsF === c ? 'sel' : ''}`} onClick={() => setClsF(c)}>{c}</button>)}
            </div>
            <p className="fs-section">Perangkat pengambil</p>
            <div className="row wrap">
              <button className={`chip ${!dev ? 'sel' : ''}`} onClick={() => setDev('')}>Semua</button>
              {devices.map((d) => <button key={d.id} className={`chip ${dev === d.id ? 'sel' : ''}`} onClick={() => setDev(d.id)}>{d.label}</button>)}
            </div>
            <p className="fs-section">Tanda lokasi GPS</p>
            <div className="row wrap">
              <button className={`chip ${gpsF === '' ? 'sel' : ''}`} onClick={() => setGpsF('')}>Semua</button>
              <button className={`chip ${gpsF === 'with' ? 'sel' : ''}`} onClick={() => setGpsF('with')}>Dengan lokasi ({gpsCount})</button>
              <button className={`chip ${gpsF === 'without' ? 'sel' : ''}`} onClick={() => setGpsF('without')}>Tanpa lokasi</button>
            </div>
            <p className="hint">Tanda lokasi hanya tercatat pada foto yang diambil lewat kamera aplikasi (Rilis 18+) dengan izin lokasi aktif — tersimpan di perangkat ini, tidak diunggah.</p>
            <p className="fs-section">Favorit</p>
            <div className="row wrap" style={{ gap: 6 }}>
              <button className={`chip ${starF === '' ? 'sel' : ''}`} onClick={() => setStarF('')}>Semua</button>
              <button className={`chip ${starF === 'star' ? 'sel' : ''}`} onClick={() => setStarF('star')}><Star size={13} aria-hidden="true" /> Bintang favorit ({photos.filter((p) => p.starred && p.state !== 'delete_pending' && !p.archived).length})</button>
            </div>
            <p className="hint">Bintang favorit ditandai staf di galeri — tersimpan di cloud dan terlihat di semua perangkat.</p>
            <p className="fs-section">Tersimpan di perangkat ini (R116)</p>
            <div className="row wrap" style={{ gap: 6 }}>
              <button className={`chip ${locF === '' ? 'sel' : ''}`} onClick={() => setLocF('')}>Semua</button>
              <button className={`chip ${locF === 'local' ? 'sel' : ''}`} onClick={() => setLocF('local')} title="Hanya media yang berkas aslinya sudah ada di perangkat ini (bisa dibuka offline)"><HardDrive size={13} aria-hidden="true" /> Sudah diunduh ({localCount})</button>
            </div>
            <p className="hint">"Sudah diunduh" = berkas aslinya tersimpan di perangkat ini; sisanya hanya ada di cloud (perlu unduh dulu untuk dipakai di luar jaringan).</p>
            <p className="fs-section">Sampah (R90)</p>
            <div className="row wrap" style={{ gap: 6 }}>
              <button className={`chip ${trashF === '' ? 'sel' : ''}`} onClick={() => setTrashF('')}>Galeri utama (tanpa item sampah)</button>
              <button className={`chip ${trashF === 'trash' ? 'sel' : ''}`} onClick={() => setTrashF('trash')}><Archive size={13} aria-hidden="true" /> Lihat Sampah ({trashCount})</button>
            </div>
            <p className="hint">Item yang dimasukkan ke sampah disembunyikan dari galeri utama di semua perangkat, tapi TIDAK dihapus — berkas dan kuota cloud tetap utuh sampai dihapus permanen dari dalam tampilan Sampah.</p>
            <p className="fs-section">Periode</p>
            <div className="row wrap">
              {PRESETS.map(([p, l]) => <button key={p} className={`chip ${preset === p ? 'sel' : ''}`} onClick={() => setPreset(p)}>{l}</button>)}
            </div>
            <p className="hint">Nama anak spesifik tinggal diketik di kotak pencarian.</p>
            <button className="btn block" style={{ marginTop: 10 }} onClick={() => { setClsF(''); setDev(''); setGpsF(''); setPreset(''); setStarF(''); setTrashF(''); setLocF(''); }}>Reset saringan</button>
            <button className="btn primary block" style={{ marginTop: 8 }} onClick={() => setShowFilters(false)}>Selesai ({sorted.length} item)</button>
          </div>
        </div>
      )}

      {/* R116: lembar TAMPILAN PERANGKAT — pilihan default galeri (tersimpan
          per perangkat) + pasang pin (maks 5 perangkat lain). */}
      {scopeOpen && (
        <div className="modal" onClick={() => setScopeOpen(false)}>
          <div className="sheet" onClick={(e) => e.stopPropagation()}>
            <b>Tampilkan media dari…</b>
            <p className="hint">Tampilan awal galeri mengikuti pilihan ini dan tersimpan DI PERANGKAT INI (tiap perangkat punya pilihannya sendiri). Mode Folder tidak terpengaruh.</p>
            <button className={`list-item${devScope === 'this' ? ' sel' : ''}`} onClick={() => setDevScope('this')} aria-pressed={devScope === 'this'}>
              <Smartphone size={16} aria-hidden="true" />
              <span style={{ flex: 1 }}>Perangkat ini ({devCount.get(myDev.id) ?? 0} item)</span>
              {devScope === 'this' && <span className="chip sel">dipakai</span>}
            </button>
            <button className={`list-item${devScope === 'pinned' ? ' sel' : ''}`} onClick={() => setDevScope('pinned')} aria-pressed={devScope === 'pinned'}>
              <Pin size={16} aria-hidden="true" />
              <span style={{ flex: 1 }}>Ini + perangkat terpasang ({(devCount.get(myDev.id) ?? 0) + pins.reduce((n, id) => n + (devCount.get(id) ?? 0), 0)} item)</span>
              {devScope === 'pinned' && <span className="chip sel">dipakai</span>}
            </button>
            <button className={`list-item${devScope === 'all' ? ' sel' : ''}`} onClick={() => setDevScope('all')} aria-pressed={devScope === 'all'}>
              <Users size={16} aria-hidden="true" />
              <span style={{ flex: 1 }}>Semua perangkat ({photos.filter((p) => p.state !== 'delete_pending').length} item)</span>
              {devScope === 'all' && <span className="chip sel">dipakai</span>}
            </button>
            <p className="fs-section">Pasang perangkat lain (maks {MAX_PINS})</p>
            {devices.length === 0 && <p className="hint">Belum ada media dari perangkat lain di perangkat ini.</p>}
            {devices.map((d) => { const on = pins.includes(d.id); const mine = d.id === myDev.id; return (
              <button key={d.id} className="list-item" disabled={mine || (!on && pins.length >= MAX_PINS)}
                onClick={() => setPins((v) => togglePin(v, d.id, myDev.id))}
                title={mine ? 'Perangkat ini selalu ikut pada pilihan "Ini + perangkat terpasang"' : on ? 'Lepas pin' : 'Pasang pin — tampil bersama perangkat ini'}>
                {on ? <Pin size={15} aria-hidden="true" /> : <PinOff size={15} aria-hidden="true" />}
                <span style={{ flex: 1 }}>{d.label} ({devCount.get(d.id) ?? 0}){mine ? ' — perangkat ini' : ''}</span>
                {on && <span className="chip sel">terpasang</span>}
              </button>
            ); })}
            <p className="hint">Perangkat terpasang tampil BERSAMA perangkat ini pada pilihan "Ini + perangkat terpasang" — berguna untuk melihat hasil beberapa HP sekaligus.</p>
            <button className="btn primary block" style={{ marginTop: 8 }} onClick={() => setScopeOpen(false)}>Selesai</button>
          </div>
        </div>
      )}

      {showSort && (
        <div className="modal" onClick={() => setShowSort(false)}>
          <button type="button" className="mx" onClick={() => setShowSort(false)} aria-label="Tutup" title="Tutup (Esc)">×</button>
          <div className="sheet" onClick={(e) => e.stopPropagation()}>
            <b>Urutkan</b>
            {SORTS.map(([k, l]) => (
              <button key={k} className="list-item" onClick={() => setSortKey(k)}>
                <span style={{ flex: 1 }}>{l}</span>
                {sortKey === k && <span className="chip sel">{sortDir === 'asc' ? '↑ naik' : '↓ turun'}</span>}
              </button>
            ))}
            <button className="btn block" style={{ marginTop: 8 }} onClick={() => setSortDir((d) => (d === 'asc' ? 'desc' : 'asc'))}>
              Balik arah: {sortDir === 'asc' ? 'naik → turun' : 'turun → naik'}
            </button>
          </div>
        </div>
      )}

      {bulkProject && (
        <div className="modal" onClick={() => setBulkProject(false)}>
          <div className="sheet" onClick={(e) => e.stopPropagation()}>
            <b>Pindahkan {selIds.size} item ke project:</b>
            <button className="list-item" onClick={() => applyBulkProject('')}><span style={{ flex: 1 }}>Tanpa project</span></button>
            {projects.map((p) => (
              <button key={p.id} className="list-item" onClick={() => applyBulkProject(p.name)}>
                <span style={{ flex: 1 }}>{p.name}</span>
              </button>
            ))}
            <button className="btn block" style={{ marginTop: 10 }} onClick={() => setBulkProject(false)}>Batal</button>
          </div>
        </div>
      )}

      {bulkClass && (
        <div className="modal dlg-modal" onClick={() => setBulkClass(false)}>
          <div className="sheet dlg" onClick={(e) => e.stopPropagation()}>
            <b>Ubah kelas {selIds.size} item</b>
            <div className="field" style={{ marginTop: 10 }}>
              <label htmlFor="bcls">Kelas baru (kosongkan untuk menghapus kelas)</label>
              <input id="bcls" className="input" value={bulkClassName} onChange={(e) => setBulkClassName(e.target.value)} placeholder="cth: 6B" />
              <div className="row wrap" style={{ marginTop: 6 }}>
                {classes.map((c) => <button key={c} className={`chip ${bulkClassName === c ? 'sel' : ''}`} onClick={() => setBulkClassName(c)}>{c}</button>)}
              </div>
            </div>
            <div className="row">
              <button className="btn primary" style={{ flex: 1 }} disabled={bulkBusy} onClick={applyBulkClass}>Terapkan</button>
              <button className="btn" onClick={() => setBulkClass(false)}>Batal</button>
            </div>
          </div>
        </div>
      )}

      {newFolderOpen && (
        <div className="modal dlg-modal" onClick={() => setNewFolderOpen(false)}>
          <div className="sheet dlg" onClick={(e) => e.stopPropagation()}>
            <b>Folder baru{curFolderRec ? ` di "${curFolderRec.name}"` : ' di akar'}</b>
            <p className="hint">Folder membantu menata foto per kegiatan/kelas. Foto TIDAK disalin — hanya ditandai letaknya, dan bisa dipindah kapan saja.</p>
            <div className="field" style={{ marginTop: 10 }}>
              <label htmlFor="r22nfd">Nama folder (1–60 karakter)</label>
              <input id="r22nfd" className="input" value={newFolderName} maxLength={60} autoFocus
                onChange={(e) => setNewFolderName(e.target.value)}
                onKeyDown={(e) => { if (e.key === 'Enter') void createFolderNow(); }}
                placeholder="cth: Dokumentasi Kelas 6A" />
            </div>
            <div className="row">
              <button className="btn primary" style={{ flex: 1 }} disabled={folderBusy || newFolderName.trim() === ''} onClick={() => void createFolderNow()}>{folderBusy ? 'Menyimpan…' : 'Buat folder'}</button>
              <button className="btn" onClick={() => setNewFolderOpen(false)}>Batal</button>
            </div>
          </div>
        </div>
      )}

      {renFolder && (
        <div className="modal dlg-modal" onClick={() => setRenFolder(null)}>
          <div className="sheet dlg" onClick={(e) => e.stopPropagation()}>
            <b>Ubah nama folder</b>
            <div className="field" style={{ marginTop: 10 }}>
              <label htmlFor="r22rfd">Nama baru (1–60 karakter)</label>
              <input id="r22rfd" className="input" value={renName} maxLength={60} autoFocus
                onChange={(e) => setRenName(e.target.value)}
                onKeyDown={(e) => { if (e.key === 'Enter') void renameFolderNow(); }}
                placeholder="nama folder" />
            </div>
            <div className="row">
              <button className="btn primary" style={{ flex: 1 }} disabled={folderBusy || renName.trim() === ''} onClick={() => void renameFolderNow()}>{folderBusy ? 'Menyimpan…' : 'Simpan'}</button>
              <button className="btn" onClick={() => setRenFolder(null)}>Batal</button>
            </div>
          </div>
        </div>
      )}

      {noteFolder && (
        <div className="modal dlg-modal" onClick={() => setNoteFolder(null)}>
          <div className="sheet dlg" onClick={(e) => e.stopPropagation()}>
            <b>Catatan folder &quot;{noteFolder.name}&quot;</b>
            <div className="field" style={{ marginTop: 10 }}>
              <label htmlFor="r59fnote">Catatan (maks {MAX_FOLDER_NOTE} karakter — tampil di galeri semua perangkat staf)</label>
              <textarea id="r59fnote" className="input" rows={4} maxLength={MAX_FOLDER_NOTE} autoFocus value={noteText}
                onChange={(e) => setNoteText(e.target.value)}
                placeholder={'mis. kelas 6A pakai seragam pramuka:\nfoto formal dulu, lalu candid kegiatan'} />
            </div>
            <div className="row">
              <button className="btn primary" style={{ flex: 1 }} disabled={folderBusy || sanitizeFolderNote(noteText) === (noteFolder.note ?? '')} onClick={() => void saveFolderNote()}>{folderBusy ? 'Menyimpan…' : 'Simpan'}</button>
              {!!noteFolder.note && <button className="btn danger" disabled={folderBusy} onClick={() => void saveFolderNote(true)}>Hapus</button>}
              <button className="btn" onClick={() => setNoteFolder(null)}>Tutup</button>
            </div>
          </div>
        </div>
      )}

      {moveOpen && (
        <div className="modal" onClick={() => setMoveOpen(false)}>
          <div className="sheet" onClick={(e) => e.stopPropagation()}>
            <b>Pindah {selIds.size} item ke folder</b>
            <p className="hint">Hanya item berstatus Cloud yang bisa dipindah. Letak folder tersimpan di server dan tersinkron ke semua perangkat.</p>
            <button className="list-item" disabled={moveBusy} onClick={() => void moveSel(null)}><span style={{ flex: 1 }}>— Keluar dari folder (galeri akar)</span></button>
            {(folders ?? []).map((f) => (
              <button key={f.id} className="list-item" disabled={moveBusy} onClick={() => void moveSel(f.id)}>
                <Folder size={16} />
                <span style={{ flex: 1 }}>{folderLabel(folders ?? [], f.id)}</span>
              </button>
            ))}
            <button className="btn block" style={{ marginTop: 10 }} onClick={() => setMoveOpen(false)}>Batal</button>
          </div>
        </div>
      )}

      {showDensity && (
        <div className="modal dlg-modal" onClick={() => setShowDensity(false)}>
          <div className="sheet dlg" onClick={(e) => e.stopPropagation()}>
            <b>Kepadatan kisi foto</b>
            <p className="hint">Jumlah kolom pada tampilan kisi — berlaku di galeri maupun folder. Tersimpan di perangkat ini.</p>
            <div className="row wrap" style={{ marginTop: 8 }}>
              <button className={`chip ${colsSetting === 0 ? 'sel' : ''}`} onClick={() => setColsSetting(0)}>Otomatis</button>
            </div>
            <div className="fslider" style={{ marginTop: 10 }}>
              <input type="range" min={3} max={16} step={1} disabled={colsSetting === 0}
                value={colsSetting === 0 ? 6 : colsSetting}
                onChange={(e) => setColsSetting(parseInt(e.target.value, 10) || 3)}
                aria-label="Jumlah kolom kisi" />
              <b className="fcolnum">{colsSetting === 0 ? 'oto' : colsSetting}</b>
            </div>
            <p className="hint">{colsSetting === 0 ? 'Otomatis: kolom mengikuti lebar layar (HP sekitar 3–4, PC sekitar 6–10).' : `${colsSetting} kolom — makin banyak kolom, makin kecil fotonya.`}</p>
            <button className="btn primary block" style={{ marginTop: 10 }} onClick={() => setShowDensity(false)}>Selesai</button>
          </div>
        </div>
      )}

      {clip && !selMode && (
        <div className="r23-clipchip" role="status" aria-label="Papan salin">
          <ClipboardPaste size={17} aria-hidden="true" />
          <span className="r23-clipinfo">
            <b>{clip.length} item di papan salin</b>
            <span className="r23-clipdest">{pasteBusy ? 'Menyalin…' : 'Tempel ke: ' + (gmode === 'folder' && curFolderRec ? curFolderRec.name : 'galeri akar')}</span>
          </span>
          <button className="btn primary" onClick={() => void pasteClip()} disabled={pasteBusy}>Tempel</button>
          <button className="icon-btn" onClick={() => setClip(null)} disabled={pasteBusy} aria-label="Kosongkan papan salin" title="Kosongkan papan salin"><X size={15} /></button>
        </div>
      )}
      {drag && (
        <div className="r23-dragghost" aria-hidden="true"
          ref={(el) => {
            ghostRef.current = el;
            const d = dragRef.current;
            if (el && d) el.style.transform = ghostPos(d);
          }}>
          <Grip size={15} />
          <span>{drag.count} item</span>
        </div>
      )}
      {/* R107: setiap aksi menu juga MENUTUP Quick Look bila sedang terbuka
          (menu lewat titik-tiga kartu) — supaya aksi tidak membuka panelnya
          DI ATAS latar yang masih blur. */}
      {ctx && <ContextMenu x={ctx.x} y={ctx.y}
        items={ctxItems(ctx.p).map((it) => ({ ...it, onClick: () => { setPeek(null); it.onClick(); } }))}
        onClose={() => setCtx(null)} />}
      {albumSel && <ShareLinkModal ready={albumSel.ready} skipped={albumSel.skipped} audio={albumSel.audio} defaultTitle={albumSel.folderName}
        onClose={() => setAlbumSel(null)}
        onDone={() => setAlbumSel(null)} />}
      {cutSel && <CutoutModal list={cutSel} onClose={() => setCutSel(null)} onFinished={() => { setCutSel(null); exitSel(); }} />}
      {editSel && <LazyModal><PhotoEditor p={editSel} onClose={() => setEditSel(null)} onSaved={() => setEditSel(null)} /></LazyModal>}
      {/* R116: Studio video HP (ala CapCut, built-in) — dari kartu Detail
          (tombol Studio) maupun menu konteks "Edit video (Studio HP)…". */}
      {studioP && <LazyModal><VeditStudio p={studioP} onClose={() => setStudioP(null)} onSaved={() => setStudioP(null)} /></LazyModal>}
      {/* R52: kolase 1:1 + ekspor A4 300 DPI */}
      {kolaseSel && <LazyModal><KolaseMaker accountId={account.id} list={kolaseSel} onClose={() => setKolaseSel(null)} onFinished={() => { setKolaseSel(null); exitSel(); }} /></LazyModal>}
      {a4Sel && <LazyModal><A4ExportDialog list={a4Sel} onClose={() => setA4Sel(null)} onFinished={() => setA4Sel(null)} /></LazyModal>}
      {/* R57: key = id — saat pindah item (panah/usap) modal dibangun ulang
          supaya state internal (blob, panel alat, posisi pemutar) ikut reset. */}
      {sel && <Detail key={sel.id} ai={ai} p={sel} nav={detailNav} veEng={veEng} pane={dp} onStudio={setStudioP} onSendEditor={(x) => void sendVideoToEditor(x)} edBusy={edBusy} folderName={sel.folderId ? folders?.find((x) => x.id === sel.folderId)?.name : undefined} onClose={() => setOpen(null)} onEdit={() => { setOpen(null); go('review', sel.id); }}
        ocrEntry={ocrIdx.get(sel.id)} onSaveOcr={(t) => saveOcrText(sel, t)} onDeleteOcr={() => deleteOcrText(sel)}
        slEntry={slIdx.get(sel.id)} onSuggestSl={(onProgress) => slSuggest(sel, onProgress)} onSaveSl={(labels) => saveSlLabels(sel, labels)} onDeleteSl={() => deleteSlLabels(sel)}
        twinPeers={(() => { const g = twinCount.get(sel.id); if (!g || g.length < 2) return undefined; return photos.filter((q) => q.id !== sel.id && g.includes(q.id)).map((q) => ({ id: q.id, name: q.childName || q.filename || '—', at: q.capturedAt })); })()} />}
      {/* R104: Quick Look — tetap terbuka setelah jari dilepas; titik tiga di
          pojoknya membuka menu klik-kanan (menu tidak lagi muncul bersamaan).
          R107: menu lewat titik tiga TIDAK lagi menutup kartu — cincin
          penanda kini mengelilingi KARTU Quick Look itu sendiri (dulu kartu
          ditutup lebih dulu sehingga cincin nyasar ke kartu lain di bawahnya
          — akar keluhan "shape di tempat yang salah / isinya sudah nggak
          ada"); bila kartu kemudian ditutup, menu + cincin ikut menutup
          (ContextMenu memantau elemen asalnya). Aksi menu menutup kartu
          (lihat pembungkus items di atas). */}
      {peek && <QuickLook p={peek.p} px={peek.x} py={peek.y} onClose={() => setPeek(null)}
        onMenu={(x, y) => setCtx({ p: peek.p, x, y })} />}
      {dupOpen && dupHeld.length > 0 && <DupReview held={dupHeld} photos={photos} syncTick={syncTick} onClose={() => setDupOpen(false)} />}
    </div>
  );
}
R117EOF
echo "   [OK] src/screens/GalleryScreen.tsx"

mkdir -p "$(dirname "src/styles/app.css")"
cat > src/styles/app.css <<'R117EOF'
* { box-sizing: border-box; -webkit-tap-highlight-color: transparent; }
html, body, #root { height: 100%; margin: 0; }
body { background: var(--bg); color: var(--text); font-family: var(--font); font-size: var(--fs-m); overscroll-behavior: none; font-variant-numeric: tabular-nums; }
button, input, select { font: inherit; color: inherit; }
button { cursor: pointer; border: 0; background: none; }
:focus-visible { outline: 2px solid var(--accent); outline-offset: 2px; }

.app { height: 100dvh; display: flex; flex-direction: column; padding-top: var(--safe-t); background: var(--bg); }
.screen { flex: 1; min-height: 0; display: flex; flex-direction: column; }
.scroll { flex: 1; min-height: 0; overflow-y: auto; padding: var(--sp-4); padding-bottom: calc(var(--sp-4) + var(--safe-b)); }
/* R105: gulir tanpa padding sisi (tab Project/Nama anak/Checklist di layar Daftar)
   — TANPA kehilangan jarak bawah. Dulu layar-layar ini menulis style={{padding:0}}
   inline yang MENIMPA padding-bottom pil (R104) sehingga baris terakhir tak bisa
   naik dari balik pil navigasi. Kelas ini: sisi 0, bawah tetap aman (safe-area);
   di HP (<960px) aturan @media R104 menaikkan padding-bottom-nya lagi untuk pil. */
.scroll.nopad { padding: 0; padding-bottom: calc(var(--sp-4) + var(--safe-b)); }

/* bar */
.bar { display: flex; align-items: center; gap: var(--sp-2); min-height: 52px; padding: 0 var(--sp-3); background: var(--surface); border-bottom: 1px solid var(--line); z-index: var(--z-bar); }
.bar h1 { flex: 1; margin: 0; font-size: var(--fs-m); font-weight: 700; letter-spacing: .02em; }
.brand { font-weight: 800; letter-spacing: .14em; font-size: var(--fs-s); display: flex; align-items: center; gap: 8px; }
.brand i { width: 10px; height: 10px; border-radius: 50%; background: var(--accent); display: inline-block; }
.icon-btn { width: calc(44px * var(--ui-k)); height: calc(44px * var(--ui-k)); display: grid; place-items: center; border-radius: var(--r-m); color: var(--text); position: relative; }
.icon-btn:active { background: var(--line); }
.icon-btn.on { color: var(--accent); }
.chip { display: inline-flex; align-items: center; gap: 6px; min-height: calc(32px * var(--ui-k)); padding: 0 calc(10px * var(--ui-k)); border-radius: var(--r-s); border: 1px solid var(--line); font-size: var(--fs-xs); color: var(--text-2); background: var(--surface-2); max-width: 46vw; overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
.chip.sel { background: var(--accent-fill); color: var(--on-accent); border-color: transparent; font-weight: 700; }
.chip.ok { color: var(--ok); } .chip.warn { color: var(--warn); } .chip.err { color: var(--err); }
.spacer { flex: 1; }

/* tombol & form */
.btn { min-height: calc(38px * var(--ui-k)); padding: 0 calc(11px * var(--ui-k)); border-radius: var(--r-m); border: 1px solid var(--line); background: var(--surface); font-weight: 600; font-size: var(--fs-s); display: inline-flex; align-items: center; justify-content: center; gap: 6px; }
.btn.primary { background: var(--accent-fill); color: var(--on-accent); border-color: transparent; font-weight: 700; }
.btn.danger { color: var(--err); }
.btn:disabled { opacity: .45; cursor: not-allowed; }
.btn.block { width: 100%; }
.field { display: flex; flex-direction: column; gap: 6px; margin-bottom: var(--sp-4); }
.field label { font-size: var(--fs-xs); color: var(--text-2); text-transform: uppercase; letter-spacing: .08em; }
.input { height: var(--ctl-h); padding: 0 var(--sp-3); border-radius: var(--r-m); border: 1px solid var(--line); background: var(--surface-2); width: 100%; }
.input:focus { border-color: var(--accent); outline: none; box-shadow: 0 0 0 1px var(--accent); }
.input.big { height: calc(56px * var(--ui-k)); font-size: var(--fs-l); font-weight: 700; }
.hint { font-size: var(--fs-xs); color: var(--text-2); margin: 4px 0 0; }
.err-text { color: var(--err); font-size: var(--fs-s); margin: 6px 0; }
.muted { color: var(--text-2); } .dim { color: var(--text-3); }
.row { display: flex; align-items: center; gap: var(--sp-2); }
.row.wrap { flex-wrap: wrap; }
.panel { background: var(--surface); border: 1px solid var(--line); border-radius: var(--r-m); padding: var(--sp-4); margin-bottom: var(--sp-4); }
.kv { display: flex; justify-content: space-between; gap: 12px; padding: 10px 0; border-bottom: 1px solid var(--line); font-size: var(--fs-s); }
.kv:last-child { border: 0; } .kv b { font-weight: 600; text-align: right; }
.seg { display: flex; border: 1px solid var(--line); border-radius: var(--r-m); overflow: hidden; }
.seg button { flex: 1; min-height: calc(36px * var(--ui-k)); background: var(--surface-2); color: var(--text-2); font-weight: 600; font-size: var(--fs-s); }
.seg button.sel { background: var(--accent-fill); color: var(--on-accent); font-weight: 700; }
.tabs { display: flex; gap: 2px; padding: 0 var(--sp-2); background: var(--surface); border-bottom: 1px solid var(--line); overflow-x: auto; }
.tabs button { min-height: calc(46px * var(--ui-k)); padding: 0 calc(14px * var(--ui-k)); color: var(--text-2); font-weight: 600; font-size: var(--fs-s); border-bottom: 3px solid transparent; white-space: nowrap; }
.tabs button.sel { color: var(--text); border-bottom-color: var(--accent); }
.list-item { display: flex; align-items: center; gap: 12px; min-height: calc(52px * var(--ui-k)); padding: 6px var(--sp-3); border-bottom: 1px solid var(--line); width: 100%; text-align: left; }
.list-item:active, .list-item.sel { background: var(--surface); }
.empty { text-align: center; color: var(--text-2); padding: 40px 16px; }

/* auth */
.auth { max-width: 420px; margin: 0 auto; width: 100%; padding: var(--sp-5) var(--sp-4); }
.auth .brand { font-size: var(--fs-l); margin-bottom: 4px; }
.pin { letter-spacing: .5em; text-align: center; font-size: var(--fs-l); }

/* kamera */
.cam { flex: 1; min-height: 0; display: flex; flex-direction: column; background: #000; }
.preview { position: relative; flex: 1; min-height: 0; overflow: hidden; background: #000; }
.preview video { width: 100%; height: 100%; object-fit: cover; display: block; }
.preview video.mirror { transform: scaleX(-1); }
.grid-ov { position: absolute; inset: 0; pointer-events: none; background:
  linear-gradient(to right, transparent calc(33.33% - .5px), rgba(255,255,255,.35) calc(33.33% - .5px) calc(33.33% + .5px), transparent calc(33.33% + .5px) calc(66.66% - .5px), rgba(255,255,255,.35) calc(66.66% - .5px) calc(66.66% + .5px), transparent calc(66.66% + .5px)),
  linear-gradient(to bottom, transparent calc(33.33% - .5px), rgba(255,255,255,.35) calc(33.33% - .5px) calc(33.33% + .5px), transparent calc(33.33% + .5px) calc(66.66% - .5px), rgba(255,255,255,.35) calc(66.66% - .5px) calc(66.66% + .5px), transparent calc(66.66% + .5px)); }
.flash { position: absolute; inset: 0; background: #fff; opacity: 0; pointer-events: none; }
.flash.go { animation: flash var(--t-med) ease-out; }
@keyframes flash { 0% { opacity: .7; } 100% { opacity: 0; } }
.cam-msg { position: absolute; inset: 0; display: grid; place-content: center; text-align: center; padding: 24px; gap: 12px; color: #fff; background: #0a0a0a; }
.cam-msg p { margin: 0; color: #A0A0A0; font-size: var(--fs-s); max-width: 320px; }
.controls { display: grid; grid-template-columns: 1fr auto 1fr; align-items: center; padding: calc(14px * var(--ui-k)) calc(20px * var(--ui-k)) calc(10px * var(--ui-k)); background: var(--surface-2); border-top: 1px solid var(--line); }
.controls .side { display: flex; align-items: center; gap: 4px; }
.controls .side.r { justify-content: flex-end; }
/* R48: rana & klaster kamera ikut skala tampilan — target sentuh lebih besar di skala Besar/XL */
.shutter { width: calc(80px * var(--ui-k)); height: calc(80px * var(--ui-k)); border-radius: 50%; border: calc(4px * var(--ui-k)) solid var(--accent); display: grid; place-items: center; background: transparent; transition: transform var(--t-fast); }
.shutter::after { content: ''; width: calc(58px * var(--ui-k)); height: calc(58px * var(--ui-k)); border-radius: 50%; background: var(--accent); transition: transform var(--t-fast); }
.shutter:active::after { transform: scale(.88); }
.shutter:disabled { opacity: .4; }
.thumb-btn { width: calc(48px * var(--ui-k)); height: calc(48px * var(--ui-k)); border-radius: var(--r-s); border: 1px solid var(--line); background: var(--surface) center/cover no-repeat; display: grid; place-items: center; color: var(--text-2); }
.infobar { display: flex; align-items: center; gap: 10px; min-height: calc(36px * var(--ui-k)); padding: 6px 14px calc(6px + var(--safe-b)); background: var(--surface-2); font-size: var(--fs-xs); color: var(--text-2); white-space: nowrap; overflow: hidden; }
.infobar b { color: var(--text); font-weight: 600; overflow: hidden; text-overflow: ellipsis; }
.draft-banner { position: absolute; left: 12px; right: 12px; top: 12px; }
.draft-banner button { width: 100%; min-height: calc(44px * var(--ui-k)); border-radius: var(--r-m); background: var(--accent-fill); color: var(--on-accent); font-weight: 700; padding: 0 12px; }

/* review */
.review-img { background: #000; height: 36dvh; min-height: 160px; display: grid; place-items: center; }
.review-img img { max-width: 100%; max-height: 100%; object-fit: contain; }
.suggest { margin-top: 6px; border: 1px solid var(--line); border-radius: var(--r-m); overflow: hidden; background: var(--surface-2); }
.suggest button { width: 100%; text-align: left; min-height: calc(46px * var(--ui-k)); padding: 0 12px; border-bottom: 1px solid var(--line); display: flex; justify-content: space-between; align-items: center; }
.suggest button:last-child { border: 0; }
.footer { display: flex; gap: var(--sp-2); padding: var(--sp-3); padding-bottom: calc(var(--sp-3) + var(--safe-b)); background: var(--surface); border-top: 1px solid var(--line); }
.footer .btn.primary { flex: 1; }

/* galeri */
.grid { display: grid; grid-template-columns: repeat(3, 1fr); gap: 2px; }
.cell { position: relative; aspect-ratio: 1; background: var(--surface) center/cover no-repeat; border: 0; padding: 0; }
.cell .st { position: absolute; right: 4px; bottom: 4px; font-size: calc(8px * var(--ui-k)); font-weight: 700; padding: 1px 3px; border-radius: 4px; background: rgba(0,0,0,.72); color: #fff; } /* R116: ikon & bantalan diperkecil jadi 1/2 (permintaan staf 2026-12-09) */
.cell .st.synced { color: var(--ok); } .cell .st.failed { color: var(--err); } .cell .st.pend { color: var(--warn); }
.modal { position: fixed; inset: 0; z-index: var(--z-modal); background: rgba(0,0,0,.6); display: flex; align-items: flex-end; }
.sheet { width: 100%; max-height: 92dvh; overflow-y: auto; background: var(--surface); border-radius: var(--r-m) var(--r-m) 0 0; padding: var(--sp-4); padding-bottom: calc(var(--sp-4) + var(--safe-b)); }
.sheet img { width: 100%; border-radius: var(--r-s); background: #000; }
.sheet h2 { font-size: var(--fs-m); word-break: break-all; }

/* meter & toast */
.meter { height: 8px; border-radius: 4px; background: var(--line); overflow: hidden; margin: 10px 0; }
.meter div { height: 100%; background: var(--accent); }
.toast-wrap { position: fixed; left: 0; right: 0; bottom: calc(16px + var(--safe-b)); display: flex; flex-direction: column; align-items: center; gap: 8px; z-index: 100; pointer-events: none; }
.toast { max-width: 90vw; padding: 10px 16px; border-radius: var(--r-m); background: var(--surface); color: var(--text); border: 1px solid var(--line); box-shadow: 0 4px 16px rgba(0,0,0,.4); font-size: var(--fs-s); }
.toast.ok { border-color: var(--ok); } .toast.err { border-color: var(--err); }

/* rilis 3: banner "foto berikutnya" (checklist) */
.next-banner { position: absolute; left: 12px; right: 12px; bottom: 12px; display: flex; align-items: center; gap: 8px; min-height: 46px; padding: 4px 6px 4px 14px; border-radius: var(--r-m); background: rgba(0,0,0,.78); color: #fff; font-size: var(--fs-s); border: 1px solid rgba(255,255,255,.18); }
.next-banner button { width: 38px; height: 38px; border-radius: var(--r-s); color: #fff; font-size: 18px; flex: none; }

/* rilis 4: progres unggah + baris kemampuan perangkat */
.upbar-wrap { position: absolute; top: 0; left: 0; right: 0; height: 3px; background: rgba(255,255,255,.16); z-index: 4; }
.upbar { height: 100%; background: var(--accent); transition: width .25s ease-out; }
.caprow { display: flex; justify-content: space-between; align-items: center; gap: 10px; padding: 9px 0; border-bottom: 1px solid var(--line); font-size: var(--fs-s); }
.caprow:last-child { border: 0; }
.caprow .chip { flex: none; }

/* rilis 5: project (pendahuluan) */
.ptype { border: 1px solid var(--line); border-radius: var(--r-m); overflow: hidden; }
.ptype button { display: block; width: 100%; text-align: left; padding: 12px 14px; min-height: 44px; border-bottom: 1px solid var(--line); background: var(--surface-2); }
.ptype button:last-child { border-bottom: 0; }
.ptype button.sel { background: var(--accent-fill); color: var(--on-accent); }
.ptype .d { display: block; font-size: var(--fs-xs); opacity: .75; margin-top: 2px; }

/* rilis 5b: baris chip project di galeri */
.chips-row { display: flex; gap: 6px; padding: 8px 12px; overflow-x: auto; border-bottom: 1px solid var(--line); background: var(--surface); }

/* rilis 5: project (pendahuluan) */
.ptype { border: 1px solid var(--line); border-radius: var(--r-m); overflow: hidden; }
.ptype button { display: block; width: 100%; text-align: left; padding: 12px 14px; min-height: calc(44px * var(--ui-k)); border-bottom: 1px solid var(--line); background: var(--surface-2); }
.ptype button:last-child { border-bottom: 0; }
.ptype button.sel { background: var(--accent-fill); color: var(--on-accent); }
.ptype .d { display: block; font-size: var(--fs-xs); opacity: .75; margin-top: 2px; }

/* rilis 6: galeri pro — pencarian, saringan, grid virtual */
.gsearch { display: flex; align-items: center; gap: 8px; padding: 8px 12px; background: var(--surface); border-bottom: 1px solid var(--line); color: var(--text-2); }
.gsearch .input { flex: 1; min-width: 0; }
.fbar { display: flex; align-items: center; gap: 8px; padding: 8px 12px; background: var(--surface); border-bottom: 1px solid var(--line); }
.fbar .btn { min-height: calc(40px * var(--ui-k)); padding: 0 calc(12px * var(--ui-k)); font-size: var(--fs-s); }
.fs-section { font-size: var(--fs-xs); color: var(--text-2); text-transform: uppercase; letter-spacing: .08em; margin: 14px 0 6px; }
.vgrid { flex: 1; min-height: 0; overflow-y: auto; -webkit-overflow-scrolling: touch; padding: 2px; touch-action: pan-y; } /* R107: pan-y saja — cubit 2 jari tidak direbut browser (kepadatan kisi), gulir 1 jari tetap jalan */
.vgcell { position: absolute; }
.vgcell .cell { width: 100%; height: 100%; }

/* rilis 7: pilih banyak + aksi massal */
.selbar { border-top: 1px solid var(--line); background: var(--surface); padding: 8px 12px calc(8px + var(--safe-b)); }
.selbar .row { gap: 6px; }
/* R117: checklist seleksi dipindah ke POJOK KANAN ATAS — dulu kiri-atas dan
   menutupi ikon ▶ video (laporan staf 2026-12-09). Ikon tipe tetap terlihat. */
.selcheck { position: absolute; top: 6px; right: 6px; width: 26px; height: 26px; border-radius: 50%; display: grid; place-items: center; font-size: 15px; font-weight: 700; border: 2px solid #fff; background: rgba(0,0,0,.55); color: #fff; z-index: 3; }
.selcheck.on { background: var(--accent); border-color: var(--accent); }

/* ===== rilis 8: tampilan PC administratif (≥960px) + tabel galeri ===== */
.sidebar { display: none; }
@media (min-width: 960px) {
  .app { flex-direction: row; padding-top: 0; }
  .sidebar { display: flex; flex-direction: column; width: 224px; flex: none; background: var(--surface); border-right: 1px solid var(--line); padding: 14px 10px; }
  .sidebar .brand { padding: 0 12px; margin-bottom: 16px; }
  .sidebar nav { display: flex; flex-direction: column; gap: 4px; }
  .snav { display: flex; align-items: center; gap: 10px; min-height: 44px; padding: 0 12px; border-radius: var(--r-m); color: var(--text-2); font-weight: 600; }
  .snav:hover { background: var(--surface-2); }
  .snav.sel { background: var(--accent-fill); color: var(--on-accent); }
  .sfoot { margin-top: auto; padding: 12px 12px 4px; border-top: 1px solid var(--line); display: flex; flex-direction: column; gap: 2px; }
  .sfname { font-size: var(--fs-s); }
  .sfcode { letter-spacing: .08em; }
  .modal { align-items: center; justify-content: center; padding: 28px; }
  .sheet { width: auto; min-width: 320px; max-width: 780px; border-radius: var(--r-m); }
}

/* tabel galeri (mode Tabel) */
.tscroll { flex: 1; min-height: 0; overflow: auto; }
table.tbl { width: 100%; border-collapse: collapse; font-size: var(--fs-s); }
table.tbl th { position: sticky; top: var(--thead-top, 0px); z-index: 2; background: var(--surface); color: var(--text-2); font-size: var(--fs-xs); text-transform: uppercase; letter-spacing: .05em; } /* R107: top mengikuti kartu kepala melayang (--thead-top, dipasang .tscroll) */
table.tbl th, table.tbl td { text-align: left; padding: 7px 10px; border-bottom: 1px solid var(--line); white-space: nowrap; }
table.tbl tbody tr { cursor: pointer; }
table.tbl tbody tr:hover { background: var(--surface-2); }
tr.trsel { background: var(--accent-fill); }
tr.trsel td { color: var(--on-accent); }
tr.trsel .tchip { color: var(--on-accent) !important; }
.tthumb img { width: 40px; height: 40px; object-fit: cover; border-radius: 6px; display: block; background: var(--surface-2); }
.tthumb-ph { display: block; width: 40px; height: 40px; border-radius: 6px; background: var(--surface-2); }
.tfile, .tnote { max-width: 200px; overflow: hidden; text-overflow: ellipsis; }
.twhen { color: var(--text-2); }
.tchip { font-size: var(--fs-xs); font-weight: 700; }
.tchip.synced { color: var(--ok); } .tchip.failed { color: var(--err); } .tchip.pend { color: var(--warn); }
input[type='checkbox'] { accent-color: var(--accent); width: 18px; height: 18px; }
.tmore { display: block; margin: 12px auto; }

/* ===== rilis 9: perekaman video ===== */
.modepill { position: absolute; top: 12px; left: 50%; transform: translateX(-50%); display: flex; background: rgba(0,0,0,.72); border: 1px solid rgba(255,255,255,.18); border-radius: 999px; overflow: hidden; z-index: 4; }
.modepill button { min-height: 34px; padding: 0 16px; color: #fff; font-size: var(--fs-xs); font-weight: 700; letter-spacing: .06em; }
.modepill button.sel { background: var(--accent); }
.preview .draft-banner { top: 62px; } /* turunkan agar tidak menabrak modepill */
.recpill { position: absolute; top: 12px; left: 50%; transform: translateX(-50%); display: flex; align-items: center; gap: 8px; min-height: 34px; padding: 0 14px; border-radius: 999px; background: rgba(0,0,0,.72); color: #fff; font-size: var(--fs-xs); font-weight: 700; z-index: 4; border: 1px solid rgba(255,255,255,.18); }
.recdot { width: 9px; height: 9px; border-radius: 50%; background: #e5484d; animation: recblink 1.1s infinite; }
@keyframes recblink { 50% { opacity: .25; } }
.shutter.vid::after { background: #e5484d; }
.shutter.rec { border-color: #e5484d; }
.shutter.rec::after { border-radius: 10px; background: #e5484d; transform: scale(.6); }
.vidmark { position: absolute; top: 6px; left: 6px; width: 22px; height: 22px; border-radius: 50%; background: rgba(0,0,0,.6); color: #fff; display: grid; place-items: center; font-size: 10px; }
.review-img video { max-width: 100%; max-height: 100%; }
.sheet video { width: 100%; max-height: 56dvh; background: #000; border-radius: var(--r-s); }
.tvid { color: var(--accent); }

/* ===== rilis 10: review kokoh + frame video ===== */
.rev-media { background: #000; overflow: hidden; border-radius: var(--r-m); }
.rev-media img, .rev-media video { display: block; width: 100%; height: auto; max-height: 38dvh; object-fit: contain; }
@media (max-height: 480px) { .rev-media img, .rev-media video { max-height: 96px; } } /* keyboard terbuka → pratinjau mengecil */
.field label { font-weight: 700; }
.suggest { max-height: 240px; overflow-y: auto; box-shadow: 0 10px 28px rgba(0,0,0,.5); }

/* ===== rilis 11: remote shutter + unduh semua ===== */
.remotepill { position: absolute; top: 12px; right: 12px; display: flex; align-items: center; gap: 7px; min-height: 32px; padding: 0 12px; border-radius: 999px; background: rgba(0,0,0,.72); color: #fff; font-size: var(--fs-xs); font-weight: 700; letter-spacing: .05em; z-index: 4; border: 1px solid rgba(255,255,255,.18); }
.livedot { width: 9px; height: 9px; border-radius: 50%; background: var(--ok); animation: recblink 1.4s infinite; }
.desktop-only { display: none !important; }
@media (min-width: 960px) {
  .desktop-only { display: inline-flex !important; }
  .remotebtn { position: absolute; right: 16px; bottom: 16px; z-index: 6; }
}

/* ===== rilis 13: animasi halus (murni GPU: transform & opacity) =====
   Semua durasi 120–300 ms agar alur kerja lapangan tetap cepat.
   Pengguna yang menyalakan "kurangi animasi" di HP otomatis tanpa animasi
   (aturan global prefers-reduced-motion di tokens.css). ===== */
@keyframes slScreenIn { from { opacity: 0; transform: translateY(8px); } }
@keyframes slFade { from { opacity: 0; } }
@keyframes slSheet { from { opacity: 0; transform: translateY(26px); } }
@keyframes slToast { from { opacity: 0; transform: translateY(10px) scale(.97); } }
@keyframes slCell { from { opacity: 0; transform: scale(.965); } }
@keyframes slDrop { from { opacity: 0; transform: translateY(-8px); } }
@keyframes slPop { 0% { opacity: 0; transform: scale(.8); } 70% { opacity: 1; transform: scale(1.05); } 100% { opacity: 1; transform: scale(1); } }

/* R106: fill-mode DIGANTI both → backwards. Akar masalah nyata yang lama
   dilaporkan staf ("pil navigasi menutupi panel Saring/Urutkan, kartu pilih,
   kartu Detail, dsb."): animasi ber-fill `both` pada pembungkus layar ini
   MEMPERTAHANKAN stacking context SELAMANYA — semua layer fixed di dalam
   layar (modal z 50, Quick Look z 80, menu konteks z 9999) terjebak DI BAWAH
   pil navigasi (z 10, saudara .screen di .app). Fill `backwards` memberi
   visual masuk yang sama persis (keyframe only-from; nilai akhir = gaya
   alami elemen) tetapi melepaskan konteks itu setelah 0,22 dtk selesai —
   seluruh layer kembali naik di atas pil sesuai z-index masing-masing. */
.scr-enter { animation: slScreenIn .22s cubic-bezier(.2, .8, .3, 1) backwards; }
.toast { animation: slToast .22s cubic-bezier(.2, .8, .3, 1); }
.modal { animation: slFade .15s ease-out; }
.sheet { animation: slSheet .28s cubic-bezier(.2, .9, .25, 1); }
@media (min-width: 960px) { .sheet { animation: slPop .24s cubic-bezier(.2, .8, .3, 1); } }
.suggest { animation: slSheet .18s ease-out; }
.vgcell { animation: slCell .16s ease-out; }
.draft-banner, .next-banner, .modepill, .recpill, .remotepill { animation: slDrop .24s ease-out; }
.chip.sel { animation: slPop .25s cubic-bezier(.2, .8, .3, 1); }
.cell { transition: transform .12s ease; }
.cell:active { transform: scale(.97); }
.btn, .chip, .icon-btn, .list-item, .seg button { transition: transform .12s ease, background-color .15s ease, color .15s ease, border-color .15s ease, filter .15s ease; }
.btn:active, .chip:active, .seg button:active { transform: scale(.96); }
.icon-btn:active { transform: scale(.92); }
.tabs button { transition: color .18s ease, border-color .18s ease; }
.meter div { transition: width .45s cubic-bezier(.2, .8, .3, 1); }
@media (hover: hover) {
  .btn:hover { filter: brightness(1.08); }
  .icon-btn:hover { background: var(--line); }
  .list-item:hover { background: var(--surface-2); }
}

/* Nama aplikasi panjang tetap rapi (tidak menabrak chip status) */
.bar .brand { max-width: 32vw; overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
.sidebar .brand { overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
.adm-head .brand { overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }

/* ===== rilis 14: zoom & fokus sentuh ===== */
.preview { touch-action: none; } /* cubitan kita yang mengatur zoom, bukan browser */
.zoomchip { position: absolute; bottom: 12px; left: 50%; transform: translateX(-50%); min-height: 28px; padding: 0 12px; border-radius: 999px; background: rgba(0,0,0,.72); color: #fff; font-size: 12px; font-weight: 700; display: grid; place-items: center; z-index: 4; border: 1px solid rgba(255,255,255,.18); }
/* ---- R101: freeze-shot pasca-rana + chip proses ---------------------------- */
.freezeov { position: absolute; inset: 0; pointer-events: none; z-index: 3; overflow: hidden; background: #000; }
.freezeov canvas { width: 100%; height: 100%; object-fit: cover; display: block; }
.freezeov.mirror canvas { transform: scaleX(-1); }
.procchip { position: absolute; left: 50%; top: 50%; transform: translate(-50%, -50%); min-height: 34px; padding: 0 16px; border-radius: 999px; background: rgba(0,0,0,.74); color: #fff; font-size: 12px; font-weight: 700; letter-spacing: .04em; display: inline-flex; align-items: center; gap: 8px; z-index: 6; border: 1px solid rgba(255,255,255,.18); animation: slDrop .18s ease-out; pointer-events: none; }
.procchip::before { content: ''; width: 10px; height: 10px; border-radius: 50%; border: 2px solid rgba(255,255,255,.35); border-top-color: #fff; animation: r101spin .8s linear infinite; }
@keyframes r101spin { to { transform: rotate(360deg); } }
.focusring { position: absolute; width: 56px; height: 56px; border: 2px solid #fff; border-radius: 50%; pointer-events: none; animation: focuspop .8s ease-out forwards; z-index: 5; }
@keyframes focuspop { 0% { transform: scale(1.4); opacity: .95; } 70% { transform: scale(1); opacity: .9; } 100% { opacity: 0; } }

/* ===== rilis 15: keluhan lapangan ===== */
/* Tekan-lama: matikan seleksi teks & menu sentuh di seluruh aplikasi (kolom isian tetap normal) */
body { -webkit-user-select: none; user-select: none; -webkit-touch-callout: none; }
input, textarea, [contenteditable] { -webkit-user-select: text; user-select: text; }
button, .btn, .chip, .icon-btn, .tabs button, .seg button { touch-action: manipulation; }

/* Lanskap: kontrol menumpuk di dasar preview, bilah info disembunyikan */
@media (orientation: landscape) {
  .cam { position: relative; }
  .cam .controls {
    position: absolute; left: 0; right: 0; bottom: 0;
    background: linear-gradient(to top, rgba(0,0,0,.62), transparent);
    border-top: 0;
    padding: 10px 20px calc(10px + var(--safe-b));
  }
  .cam .infobar { display: none; }
}

/* Tombol "Frame" (muncul di atas rana saat merekam) */
.grabframe { min-height: 40px; padding: 0 16px; background: rgba(0,0,0,.6); color: #fff; border: 1px solid rgba(255,255,255,.28); font-size: 13px; font-weight: 700; border-radius: 999px; }

/* ===== rilis 16: impor manual + info sistem ===== */
.sysinfo { user-select: text; -webkit-user-select: text; } /* boleh disalin untuk laporan kendala */
.cmp-details { margin-top: 10px; }
.cmp-details summary { cursor: pointer; font-weight: 600; color: var(--text-2); min-height: calc(44px * var(--ui-k)); display: flex; align-items: center; }
.cmp-details .tbl { font-size: 12px; }

/* ===== Rilis 16b: kerapian mobile + menu klik kanan ===== */
.fbar { flex-wrap: wrap; row-gap: 8px; }
.fbar .btn { flex: 0 0 auto; white-space: nowrap; }
.sortbtn { max-width: 40vw; min-width: 0; overflow: hidden; }
.sortbtn .sortlbl { display: block; overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
.tabs { flex-wrap: nowrap; overflow-x: auto; scrollbar-width: none; }
.tabs::-webkit-scrollbar { display: none; }
.tabs button { flex: 0 0 auto; white-space: nowrap; }
.chips-row { flex-wrap: nowrap; overflow-x: auto; scrollbar-width: none; -webkit-overflow-scrolling: touch; }
.chips-row::-webkit-scrollbar { display: none; }
.chips-row .chip { flex: 0 0 auto; white-space: nowrap; }
.cell .st { max-width: calc(100% - 12px); overflow: hidden; text-overflow: ellipsis; white-space: nowrap; text-shadow: 0 1px 2px rgba(0,0,0,.85); }
.selbar { padding-bottom: calc(10px + env(safe-area-inset-bottom, 0px)); }
/* R104: menu klik-kanan jadi STRIP MENDATAR (slider kiri↔kanan) — ikon di atas,
   LABEL TEKS di bawah (user tahu fungsinya), digeser menyamping bila tak muat
   di layar kecil. Item mati (disabled) & aksi bahaya (danger) tetap dibedakan. */
.ctxmenu { position: fixed; z-index: 9999; max-width: min(94vw, 560px); padding: 8px 6px; border-radius: 14px; background: var(--bg-2, #1d1e24); border: 1px solid rgba(255,255,255,.08); box-shadow: 0 10px 30px rgba(0,0,0,.5); display: flex; gap: 2px; overflow-x: auto; overflow-y: hidden; -webkit-overflow-scrolling: touch; scroll-snap-type: x proximity; scrollbar-width: none; }
.ctxmenu::-webkit-scrollbar { display: none; }
.ctxitem { flex: none; display: flex; flex-direction: column; align-items: center; justify-content: center; gap: 5px; min-width: calc(64px * var(--ui-k)); max-width: calc(84px * var(--ui-k)); padding: 6px 6px 4px; border: 0; border-radius: 10px; background: transparent; color: var(--text-1, #ECEDEE); font: inherit; scroll-snap-align: start; cursor: pointer; }
.ctxitem-ic { display: grid; place-items: center; width: calc(34px * var(--ui-k)); height: calc(34px * var(--ui-k)); border-radius: 50%; background: rgba(255,255,255,.06); border: 1px solid rgba(255,255,255,.09); color: var(--text-1, #ECEDEE); }
.ctxitem-t { font-size: calc(10.5px * var(--ui-k)); font-weight: 600; line-height: 1.15; text-align: center; max-width: calc(80px * var(--ui-k)); overflow: hidden; display: -webkit-box; -webkit-line-clamp: 2; -webkit-box-orient: vertical; }
.ctxitem:disabled { opacity: .45; cursor: default; }
.ctxitem:not(:disabled):hover, .ctxitem:not(:disabled):active { background: rgba(255,255,255,.08); }
.ctxitem.danger { color: #ff7a76; }
.ctxitem.danger .ctxitem-ic { color: #ff7a76; border-color: rgba(255,122,118,.4); }
.ctxitem.danger:not(:disabled):hover { background: rgba(255,90,80,.12); }

/* ===== R106: penanda "menu ini punya siapa" — cincin di kartu/baris ASAL +
   panah di tepi menu yang menunjuknya (keluhan staf: "kadang kami bingung
   pop up menu right click punya foto/video yang mana — feel connected").
   Cincin: kotak fixed persis di atas item asal (dipasang ContextMenu sejak
   buka). Panah: segitiga 14×8 menempel di tepi atas (menu di bawah item,
   .atas) atau tepi bawah (menu di atas item, .bawah) badan menu — z 10000
   di atas menu (9999) supaya garis tepi menu terputus rapi di pangkalnya;
   warna isi = latar menu supaya terlihat satu kesatuan. */
.ctx-anchor { position: fixed; z-index: 9998; pointer-events: none; border-radius: 12px; box-shadow: 0 0 0 2.5px var(--accent, #FF4D00), 0 0 0 6.5px rgba(255, 77, 0, .28), 0 0 18px rgba(255, 77, 0, .3); animation: slFade .12s ease-out; }
.ctx-arrow { position: fixed; z-index: 10000; width: 0; height: 0; border-left: 7px solid transparent; border-right: 7px solid transparent; pointer-events: none; }
.ctx-arrow.atas { border-bottom: 8px solid var(--bg-2, #1d1e24); }
.ctx-arrow.bawah { border-top: 8px solid var(--bg-2, #1d1e24); }

/* ===== R107 (permintaan staf 2026-12-02) — KEPALA GALERI SATU KARTU PIL
   MELAYANG BERKACA + FOKUS QUICK LOOK + rapi-rapi kecil =====
   (A) KEPALA BERKELOMPOK: tab galeri, baris project/nama project, baris
       jumlah item, kepadatan kisi sampai pilihan tampilan Rincian digabung
       jadi SATU kartu kaca (pola pil navigasi: blur latar + tepi melengkung)
       yang MELAYANG DI DEPAN isi — konten yang digulir LEWAT DI BAWAH kaca
       kartu (jarak atas diberikan VirtualGrid topPad / padding .tscroll &
       .dscroll dari layar). Mode folder (.fm): kartu statis di alur. */
.gal-wrap { position: relative; flex: 1; min-height: 0; display: flex; flex-direction: column; }
/* R108 (permintaan staf): kartu pil kepala SEND-TO-BACK saat kartu Detail
   terbuka — z-index turun 60 -> 45, DI BAWAH .modal (z 50): dulu kaca pil
   menutupi tombol tutup kartu Detail. Tetap DI ATAS isi galeri, pil navigasi
   (z 10) & bilah pilih (z 11); Quick Look (kain z 70, kartu z 80), keyboard
   (z 90) & menu konteks (z 9999) tetap DI ATAS kartu pil. */
.ghead { position: absolute; top: 0; left: 0; right: 0; z-index: 45; padding: 8px 8px 0; pointer-events: none; }
.gal-wrap.fm .ghead { position: static; padding: 8px; pointer-events: auto; } /* mode folder: kartu biasa, tak melayang */
.ghead-card { pointer-events: auto; border-radius: 18px; background: color-mix(in srgb, var(--surface) 82%, transparent); -webkit-backdrop-filter: blur(16px) saturate(1.35); backdrop-filter: blur(16px) saturate(1.35); border: 1px solid var(--line); box-shadow: 0 12px 30px rgba(0,0,0,.34), 0 2px 8px rgba(0,0,0,.2); overflow: hidden; }
.ghead-card .tabs, .ghead-card .chips-row, .ghead-card .fbar, .ghead-card .gsearch, .ghead-card .dup-banner { background: transparent; border-bottom: 1px solid var(--line); }
.ghead-card .tabs { padding: 0 6px; }
.ghead-card .chips-row, .ghead-card .fbar, .ghead-card .gsearch, .ghead-card .dup-banner { padding-left: 10px; padding-right: 10px; }
/* (B) FOKUS QUICK LOOK: saat kartu Quick Look terbuka, SELURUH isi galeri di
       belakangnya di-BLUR + digelapkan kain .ql-scrim — menu klik-kanan
       tidak bisa muncul dari gestur tahan-lama (tertutup kain), kartu
       pratinjau tak terganggu apa pun. */
.ql-scrim { position: absolute; inset: 0; z-index: 70; background: rgba(8,8,12,.44); animation: slFade .12s ease-out; }
.gal-wrap[data-ql='1'] > :not(.modal):not(.ql-scrim) { filter: blur(6px) saturate(.92); pointer-events: none; }

/* ===== rilis 18: Mode PRO — panel, bingkai, pemantauan ===== */

/* Tombol PRO di pojok kiri atas pratinjau */
/* R103: PRO + ikon offline sejajar — pembungkus kiri-atas pratinjau (prochip kini statis di dalamnya) */
.chips-topleft { position: absolute; top: 12px; left: 12px; display: flex; align-items: center; gap: 8px; z-index: 4; }
.prochip { position: static; display: inline-flex; align-items: center; gap: 6px; min-height: 32px; padding: 0 14px; border-radius: 999px; background: rgba(0,0,0,.72); color: #fff; font-size: 12px; font-weight: 800; letter-spacing: .08em; z-index: 4; border: 1px solid rgba(255,255,255,.18); animation: slDrop .24s ease-out; }

/* Histogram mini di bawah tombol PRO */
.histchip { position: absolute; top: 52px; left: 12px; width: 108px; height: 44px; border-radius: 8px; background: rgba(0,0,0,.6); border: 1px solid rgba(255,255,255,.18); z-index: 4; pointer-events: none; }
.preview.with-hist .draft-banner { top: 104px; } /* jangan menabrak histogram */

/* Gaya grid tambahan */
.grid-ov.golden { background:
  linear-gradient(to right, transparent calc(38.2% - .5px), rgba(255,215,120,.5) calc(38.2% - .5px) calc(38.2% + .5px), transparent calc(38.2% + .5px) calc(61.8% - .5px), rgba(255,215,120,.5) calc(61.8% - .5px) calc(61.8% + .5px), transparent calc(61.8% + .5px)),
  linear-gradient(to bottom, transparent calc(38.2% - .5px), rgba(255,215,120,.5) calc(38.2% - .5px) calc(38.2% + .5px), transparent calc(38.2% + .5px) calc(61.8% - .5px), rgba(255,215,120,.5) calc(61.8% - .5px) calc(61.8% + .5px), transparent calc(61.8% + .5px)); }
.grid-ov.center { background:
  linear-gradient(to right, transparent calc(50% - .5px), rgba(255,255,255,.45) calc(50% - .5px) calc(50% + .5px), transparent calc(50% + .5px)),
  linear-gradient(to bottom, transparent calc(50% - .5px), rgba(255,255,255,.45) calc(50% - .5px) calc(50% + .5px), transparent calc(50% + .5px)),
  radial-gradient(circle at 50% 50%, transparent 46px, rgba(255,255,255,.35) 46px 47.5px, transparent 48px); }

/* Waterpas */
.levelov { position: absolute; inset: 0; pointer-events: none; z-index: 3; }
.levelline { position: absolute; left: 0; right: 0; top: 50%; height: 0; border-top: 1.5px solid #4ade80; transition: border-color .2s ease, transform .12s ease-out; }
.lvlbadge { position: absolute; top: calc(50% + 14px); left: 50%; transform: translateX(-50%); font-size: 12px; font-weight: 800; color: #4ade80; text-shadow: 0 1px 3px rgba(0,0,0,.8); }
.lvlhint { position: absolute; top: calc(50% - 30px); left: 50%; transform: translateX(-50%); font-size: 11px; color: rgba(255,255,255,.85); background: rgba(0,0,0,.6); padding: 3px 10px; border-radius: 999px; white-space: nowrap; }

/* Bingkai rasio — pas-di-kontainer (portrait dibatasi lebar, landscape dibatasi tinggi) */
.aspectov { position: absolute; inset: 0; overflow: hidden; pointer-events: none; z-index: 3; display: grid; place-items: center; }
.aspectov .aframe { position: relative; max-width: 100%; max-height: 100%; border: 1.5px solid rgba(255,255,255,.92); box-shadow: 0 0 0 9999px rgba(0,0,0,.35); }
@media (orientation: portrait) {
  .aspectov .aframe { width: 100%; height: auto; }
}
@media (orientation: landscape) {
  .aspectov .aframe { height: 100%; width: auto; }
}
.aspectov .aframe.a43 { aspect-ratio: 4 / 3; }
.aspectov .aframe.a169 { aspect-ratio: 16 / 9; }
.aspectov .aframe.a11 { aspect-ratio: 1 / 1; }
.aspectov .aframe::before, .aspectov .aframe::after { content: ''; position: absolute; width: 14px; height: 14px; border: 2px solid rgba(255,255,255,.95); }
.aspectov .aframe::before { top: -2px; left: -2px; border-right: 0; border-bottom: 0; }
.aspectov .aframe::after { bottom: -2px; right: -2px; border-left: 0; border-top: 0; }

/* Focus peaking (kanvas resolusi rendah, tampil blok — ciri khas kamera pro) */
.peakov { position: absolute; inset: 0; width: 100%; height: 100%; pointer-events: none; z-index: 2; opacity: 0; image-rendering: pixelated; }
.peakov.on { opacity: 1; }

/* ===== R82-apk Tahap 9: gaya kamera One UI (bersih) ===== */
/* Mode FOTO/VIDEO jadi teks polos terang (terpilih) / redup — tanpa pil gelap */
.cam:not(.cam-land) .modepill { top: auto; bottom: 10px; background: transparent; border: none; }
.modepill { background: transparent; border: none; box-shadow: none; }
.modepill button { color: rgba(255,255,255,.55); background: none; text-shadow: 0 1px 6px rgba(0,0,0,.8); }
.modepill button.sel { color: #fff; background: none; text-shadow: 0 1px 6px rgba(0,0,0,.8); }
.preview .draft-banner { top: 12px; } /* modepill pindah bawah — banner kembali atas */
/* Rana putih ala kamera bawaan (ring + inti putih) */
.shutter { border-color: rgba(255,255,255,.92); }
.shutter::after { background: rgba(255,255,255,.95); }
.shutter.vid::after { background: #e5484d; }
.shutter.rec::after { border-radius: 10px; background: #e5484d; transform: scale(.6); }
/* Pil zoom cepat 1×/2× */
.zoompills { display: flex; gap: 10px; }
.zoompills button { min-width: 42px; min-height: 42px; padding: 0 10px; border-radius: 999px; background: rgba(0,0,0,.55); border: 1px solid rgba(255,255,255,.18); color: rgba(255,255,255,.85); font-size: 13px; font-weight: 800; }
.zoompills button.sel { background: rgba(255,255,255,.92); border-color: transparent; color: #111; }

/* Hitung mundur timer */
.cdov { position: absolute; inset: 0; display: flex; flex-direction: column; align-items: center; justify-content: center; gap: 10px; z-index: 6; pointer-events: none; background: rgba(0,0,0,.18); }
.cdnum { font-size: 96px; font-weight: 800; color: #fff; line-height: 1; text-shadow: 0 4px 24px rgba(0,0,0,.6); animation: slPop .5s cubic-bezier(.2,.8,.3,1); }
.cdhint { font-size: 13px; color: rgba(255,255,255,.9); background: rgba(0,0,0,.55); padding: 4px 12px; border-radius: 999px; }

/* Cip timer di atas rana */
.timerchip { display: inline-flex; align-items: center; gap: 5px; min-height: 26px; padding: 0 10px; border-radius: 999px; background: rgba(0,0,0,.6); color: #fff; font-size: 12px; font-weight: 700; border: 1px solid rgba(255,255,255,.25); cursor: pointer; }

/* Panel PRO */
.prosheet { max-width: 620px; }
.prohead { display: flex; align-items: center; justify-content: space-between; gap: 10px; margin-bottom: 6px; }
.prohead h2 { display: flex; align-items: center; gap: 8px; margin: 0; }
.prorow { padding: 7px 0; border-bottom: 1px solid var(--line); }
.prorow:last-of-type { border-bottom: 0; }
.prolabel { display: flex; align-items: center; gap: 8px; font-size: var(--fs-s); font-weight: 600; margin-bottom: 6px; }
.proctl { display: flex; align-items: center; gap: 10px; }
.proctl input[type='range'] { flex: 1; min-width: 0; accent-color: var(--accent); }
.prores { font-size: 11px; font-weight: 700; padding: 2px 8px; border-radius: 999px; border: 1px solid var(--line); color: var(--text-2); }
.prores.applied { color: var(--ok); border-color: var(--ok); }
.prores.rejected { color: var(--err); border-color: var(--err); }
.prores.unsupported { color: var(--warn); border-color: var(--warn); }

/* Slider di panel PRO */
input[type='range'] { accent-color: var(--accent); }
/* ===== R18b: Album berbagi + tag momen + filter lokasi ===== */
/* (Blok idempoten — hanya ditambahkan sekali oleh blok kirim-an R18b.) */

/* Baris album di modal kelola */
.albrow { padding: 12px 0; border-bottom: 1px solid var(--line); }
.albrow:last-of-type { border-bottom: 0; }
.albhead { display: flex; align-items: center; justify-content: space-between; gap: 8px; flex-wrap: wrap; }
.albhead b { word-break: break-word; }
.albmeta { font-size: var(--fs-s); color: var(--text-2); margin-top: 2px; }
.albbtns { margin-top: 8px; }
.albbtns .btn { min-height: 30px; padding: 4px 10px; font-size: var(--fs-s); }
.btn.sm { min-height: 30px; padding: 4px 10px; font-size: var(--fs-s); }

/* Kartu QR — wajib latar terang agar terbaca pemindai */
.albqrwrap { display: flex; justify-content: center; margin-top: 12px; }
.albqr { background: #fff; border-radius: 10px; box-shadow: 0 2px 12px rgba(0,0,0,.25); display: block; }
.albcode { margin-top: 8px; font-family: var(--mono, monospace); font-size: 12px; word-break: break-all; text-align: center; color: var(--text-2); user-select: all; padding: 8px; border: 1px dashed var(--line); border-radius: 8px; }
.alb-sheet { max-width: 560px; }

/* Chip tag momen video */
.momchips { display: flex; flex-wrap: wrap; gap: 6px; }
.momchip { display: inline-flex; align-items: center; border: 1px solid var(--line); border-radius: 999px; overflow: hidden; background: var(--bg-2, rgba(255,255,255,.06)); }
.momjump { border: 0; background: transparent; color: inherit; padding: 4px 10px; font-size: var(--fs-s); font-weight: 600; cursor: pointer; }
.momjump:active { opacity: .6; }
.momdel { border: 0; background: transparent; color: var(--text-2); padding: 4px 8px; font-size: 15px; line-height: 1; cursor: pointer; border-left: 1px solid var(--line); }
.momdel:hover { color: var(--err); }

/* ===== R19: Studio video + tema kamera ===== */
/* (Blok idempoten — hanya ditambahkan sekali oleh blok kirim-an R19.) */

/* --- Strip film (FrameStrip) --- */
.fstrip-head { display: flex; align-items: baseline; gap: 8px; margin-bottom: 6px; flex-wrap: wrap; }
.fstrip-head b { font-size: var(--fs-s); }
.fstrip-row { overflow-x: auto; padding-bottom: 6px; scrollbar-width: thin; }
.fstrip-inner { position: relative; display: flex; gap: 4px; width: max-content; }
.fsthumb { flex: none; width: 84px; border-radius: 8px; overflow: hidden; border: 2px solid var(--line); background: var(--surface-2); padding: 0; }
.fsthumb img { display: block; width: 100%; aspect-ratio: 16/10; object-fit: cover; background: #000; }
.fsthumb span { display: block; font-size: 10px; color: var(--text-2); padding: 2px 4px; text-align: center; font-variant-numeric: tabular-nums; }
.fsthumb.on { border-color: var(--accent); }
.fsthumb.on span { color: var(--accent); font-weight: 700; }
.fsph { position: absolute; top: 0; bottom: 18px; width: 2px; background: #e5484d; z-index: 2; pointer-events: none; box-shadow: 0 0 5px rgba(229,72,77,.9); }
.fsskel { flex: none; height: 74px; border-radius: 8px; background: linear-gradient(100deg, var(--surface-2) 40%, var(--surface) 50%, var(--surface-2) 60%); background-size: 200% 100%; animation: fssk 1.2s infinite; }
@keyframes fssk { to { background-position: -200% 0; } }
.fs-step { display: flex; align-items: center; gap: 6px; margin: 8px 0 10px; }
.fs-step .fscur { flex: 1; text-align: center; font-weight: 700; font-variant-numeric: tabular-nums; font-size: var(--fs-s); }
.fs-step button { min-height: 36px; min-width: 54px; padding: 0 10px; border: 1px solid var(--line); border-radius: var(--r-s); background: var(--surface-2); font-variant-numeric: tabular-nums; font-size: var(--fs-s); }
.fscur2 { min-width: 64px; text-align: center; font-weight: 700; font-variant-numeric: tabular-nums; border: 1px solid var(--line); border-radius: var(--r-s); padding: 7px 8px; background: var(--surface-2); font-size: var(--fs-s); }

/* --- Panel potong video --- */
.trimrow { display: flex; align-items: center; gap: 6px; margin-top: 8px; flex-wrap: wrap; }
.trimrow .trimlab { width: 52px; font-size: var(--fs-xs); color: var(--text-2); text-transform: uppercase; letter-spacing: .06em; }
.trimrow > button:not(.btn) { min-height: 36px; min-width: 48px; padding: 0 10px; border: 1px solid var(--line); border-radius: var(--r-s); background: var(--surface-2); font-variant-numeric: tabular-nums; font-size: var(--fs-s); }
.trimwarn { font-size: var(--fs-xs); color: var(--text-2); border-left: 3px solid var(--warn); padding: 4px 0 4px 10px; margin-top: 10px; }

/* --- Tema tampilan kamera (kosmetik; FOCAS = bawaan, tanpa override) --- */
/* Minimal: ala kamera iPhone — bilah mengapung gelap, rana putih. */
.cam[data-camtheme='minimal'] .controls { margin: 0 10px 10px; border-radius: 18px; background: rgba(12,12,12,.94); border: 1px solid rgba(255,255,255,.16); }
.cam[data-camtheme='minimal'] .infobar { background: rgba(12,12,12,.94); }
.cam[data-camtheme='minimal'] .shutter { border: 3px solid #fff; }
.cam[data-camtheme='minimal'] .shutter::after { background: #fff; }
.cam[data-camtheme='minimal'] .shutter.vid::after { background: #e5484d; }
.cam[data-camtheme='minimal'] .shutter.rec { border-color: #e5484d; }
.cam[data-camtheme='minimal'] .modepill { background: rgba(0,0,0,.5); border-color: rgba(255,255,255,.32); }
.cam[data-camtheme='minimal'] .modepill button { min-height: 30px; padding: 0 14px; font-weight: 600; }
/* DSLR: ala LCD kamera — huruf monospace amber di panel gelap. */
.cam[data-camtheme='dslr'] .modepill { border-radius: 6px; }
.cam[data-camtheme='dslr'] .modepill button { font-family: var(--mono, monospace); letter-spacing: .1em; }
.cam[data-camtheme='dslr'] .recpill { border-radius: 6px; font-family: var(--mono, monospace); }
.cam[data-camtheme='dslr'] .infobar { background: #101010; font-family: var(--mono, monospace); color: #ffb454; }
.cam[data-camtheme='dslr'] .infobar b { color: #ffd9a0; }
.cam[data-camtheme='dslr'] .controls { border-top: 2px solid #ffb454; }
.cam[data-camtheme='dslr'] .shutter { border: 5px solid #ffb454; }
/* Lumix: aksen biru camcorder klasik. */
.cam[data-camtheme='lumix'] { --accent: #4CC2FF; --accent-fill: #4CC2FF; --on-accent: #04263C; }
.cam[data-camtheme='lumix'] .controls { background: #10141A; border-top: 1px solid #24425C; }
.cam[data-camtheme='lumix'] .infobar { background: #10141A; }
.cam[data-camtheme='lumix'] .shutter::after { background: #4CC2FF; }
.cam[data-camtheme='lumix'] .brand i { background: #4CC2FF; }

/* ===== R20: Suara & audio ===== */
/* (Blok idempoten — hanya ditambahkan sekali oleh blok kirim-an R20.) */

/* Kartu audio di kisi galeri (tanpa thumbnail — permukaan kalem + tanda nada) */
.cell.audcell { background: linear-gradient(160deg, var(--surface-2), var(--surface)); }
.audmark { position: absolute; left: 50%; top: 50%; transform: translate(-50%, -50%); font-size: 26px; line-height: 1; color: var(--text-2); pointer-events: none; opacity: .92; }

/* Pemutar audio di modal Detail */
.daud { width: 100%; margin: 6px 0 2px; }

/* Pemutar audio di layar Beri nama */
.rev-media audio { width: 100%; }

/* Modal perekam audio */
.arec { display: flex; flex-direction: column; align-items: center; gap: 12px; margin-top: 12px; }
.arec-time { display: flex; align-items: center; gap: 10px; font-size: 34px; font-weight: 700; font-variant-numeric: tabular-nums; letter-spacing: .04em; }
.arec-dot { width: 12px; height: 12px; border-radius: 50%; background: #e5484d; animation: arecblink 1.1s infinite; }
@keyframes arecblink { 50% { opacity: .25; } }
.arec-btn { width: 78px; height: 78px; border-radius: 50%; border: 0; background: var(--accent); color: var(--on-accent); display: inline-flex; align-items: center; justify-content: center; cursor: pointer; transition: transform .08s; }
.arec-btn:active { transform: scale(.94); }
.arec-btn.stop { width: 64px; height: 64px; background: #e5484d; color: #fff; }
.arec-prev { width: 100%; }

/* ===== R22: folder galeri (mode Folder) ===== */
/* (Blok idempoten — hanya ditambahkan sekali oleh blok kirim-an R22.) */

/* Breadcrumb lokasi folder */
.fbrowse { padding: 8px 12px 0; }
.fcrumbs { display: flex; align-items: center; flex-wrap: wrap; gap: 2px; min-height: 34px; }
.fcrumbseg { display: inline-flex; align-items: center; gap: 2px; min-width: 0; }
.fcrumb { min-height: calc(30px * var(--ui-k)); padding: 0 8px; border-radius: var(--r-m); font-size: var(--fs-s); font-weight: 600; color: var(--text-2); max-width: 40vw; overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
.fcrumb:active { background: var(--line); }
.fcrumb.cur { color: var(--text); font-weight: 700; }
.fsep { color: var(--text-3); display: inline-flex; }

/* Kisi kartu folder — R57: kartu MENDATAR, minmax lebih lebar supaya nama
   + jumlah item muat satu baris di samping ikon. */
.fgrid { display: grid; grid-template-columns: repeat(auto-fill, minmax(196px, 1fr)); gap: 8px; margin-top: 8px; }
.fcard { border: 1px solid var(--line); border-radius: var(--r-m); background: var(--surface); display: flex; flex-direction: column; overflow: hidden; }
/* R57 (permintaan staf iPhone SE): nama & jumlah item di KANAN ikon folder,
   satu baris + elipsis (…) bila melebihi lebar kartu. */
.fcard-main { padding: 10px; display: flex; flex-direction: row; align-items: center; gap: 10px; min-height: 0; color: var(--text); text-align: left; }
.fcard-main:active { background: var(--surface-2); }
.ftxt { flex: 1; min-width: 0; display: flex; flex-direction: column; gap: 2px; }
.fname { font-weight: 700; font-size: var(--fs-s); white-space: nowrap; overflow: hidden; text-overflow: ellipsis; }
.fmeta { font-size: var(--fs-xs); color: var(--text-2); white-space: nowrap; overflow: hidden; text-overflow: ellipsis; }
.fbtns { display: flex; border-top: 1px solid var(--line); }
.fbtns .icon-btn { flex: 1; width: auto; height: 38px; border-radius: 0; }

/* Slider kepadatan kisi */
.fslider { display: flex; align-items: center; gap: 10px; }
.fslider input[type='range'] { flex: 1; accent-color: var(--accent); }
.fcolnum { min-width: 34px; text-align: center; font-variant-numeric: tabular-nums; }
/* ===== R23: salin/tempel fisik + tarik-lepas ===== */
/* (Blok idempoten — hanya ditambahkan sekali oleh blok kirim-an R23.) */

/* Pembungkus sel foto (titik tekan untuk menyeret — hanya aktif di mode Folder) */
.celldragwrap { width: 100%; height: 100%; }

/* Selama menyeret: foto di bawah jari tidak bisa diklik/di-hover */
body.r23-dragging { user-select: none; -webkit-user-select: none; }
body.r23-dragging .cell { pointer-events: none; }

/* Hantu seret yang mengikuti jari/kursor */
.r23-dragghost { position: fixed; left: 0; top: 0; z-index: 70; pointer-events: none; display: inline-flex; align-items: center; gap: 6px; padding: 7px 12px; border-radius: 999px; background: var(--accent); color: var(--on-accent); font-size: var(--fs-s); font-weight: 700; box-shadow: 0 8px 22px rgba(0,0,0,.35); opacity: .95; will-change: transform; }

/* Titik jatuh: kartu folder + remah jalur (breadcrumb) */
.drop-hint { outline: 2px dashed var(--accent); outline-offset: -2px; }
.drop-over { outline: 2px solid var(--accent); outline-offset: -2px; background: var(--surface-2); }
.fcrumb.drop-over { background: var(--accent); color: var(--on-accent); }

/* Chip papan salin melayang (kanan bawah) */
.r23-clipchip { position: fixed; right: 12px; bottom: calc(78px + var(--safe-b, 0px)); z-index: 40; display: flex; align-items: center; gap: 8px; padding: 8px 10px; border-radius: var(--r-m); background: var(--surface); border: 1px solid var(--line); box-shadow: 0 8px 24px rgba(0,0,0,.3); max-width: min(92vw, 340px); }
.r23-clipinfo { display: flex; flex-direction: column; min-width: 0; line-height: 1.25; }
.r23-clipinfo b { font-size: var(--fs-s); }
.r23-clipdest { font-size: var(--fs-xs); color: var(--text-2); overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
/* ===== R24: potong latar (cutout AI di perangkat) ===== */
/* (Blok idempoten — hanya ditambahkan sekali oleh blok kirim-an R24 BLOK 2.) */

/* Chip pilihan model yang sedang tidak tersedia (cth. BiRefNet tanpa WebGPU) */
.chip:disabled { opacity: .45; cursor: not-allowed; }

/* ===== R29: overhau UI/UX seluler ===== */
/* (1) Baris atas galeri lebih ringkas di HP — foto tidak terdesak ke bawah.
      R48: tinggi tombol/chip sekarang mengikuti skala tampilan (var --ui-k). */
@media (max-width: 959.98px) {
  .chips-row { padding: 5px 10px; gap: 5px; }
  .chips-row .chip { min-height: calc(28px * var(--ui-k)); padding: 0 8px; font-size: 11.5px; gap: 4px; }
  .tabs button { min-height: calc(38px * var(--ui-k)); padding: 0 11px; font-size: var(--fs-xs); }
  .gsearch { padding: 6px 10px; }
  .fbar { padding: 5px 10px; }
  .fbar .btn { min-height: calc(38px * var(--ui-k)); padding: 0 10px; }
  .fgrid { grid-template-columns: repeat(auto-fill, minmax(168px, 1fr)); gap: 6px; }
  .fcard-main { padding: 8px; gap: 8px; }
  .empty { padding: 22px 12px; }
}

/* (2) Folder sebagai baris ringkas ala Explorer/Finder */
.frows { display: flex; flex-direction: column; margin-top: 6px; border-top: 1px solid var(--line); }
.frow { display: flex; align-items: center; border-bottom: 1px solid var(--line); }
.frow.drop-hint { outline: 2px dashed var(--accent); outline-offset: -2px; }
.frow.drop-over { outline: 2px solid var(--accent); outline-offset: -2px; background: var(--surface-2); }
.frow-main { flex: 1; min-width: 0; display: flex; align-items: center; gap: 8px; min-height: 44px; padding: 0 4px 0 2px; text-align: left; color: var(--text); }
.frow-main:active { background: var(--surface-2); }
.frow-name { font-weight: 600; font-size: var(--fs-s); overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
.frow-meta { font-size: var(--fs-xs); color: var(--text-2); white-space: nowrap; }
.frow-chev { color: var(--text-3); flex: none; }
.frow .icon-btn { width: 36px; height: 38px; flex: none; color: var(--text-2); }

/* (3) Dialog ringkas di tengah (pengganti alert/confirm browser + modal form kecil) */
.dlg-modal { align-items: center; justify-content: center; padding: 22px; }
.dlg-modal .sheet.dlg { width: auto; min-width: min(92vw, 330px); max-width: 430px; max-height: 84dvh; padding: 16px; border-radius: var(--r-m); }
@media (min-width: 960px) { .dlg-modal .sheet.dlg { animation: slPop .22s cubic-bezier(.2, .8, .3, 1); } }
.dlg .chip { min-height: 27px; padding: 0 8px; font-size: 11.5px; }
.dlg-card { width: min(92vw, 380px); background: var(--surface); border: 1px solid var(--line); border-radius: 16px; padding: 18px 16px 14px; box-shadow: 0 18px 50px rgba(0,0,0,.45); animation: slPop .2s cubic-bezier(.2, .8, .3, 1); }
.dlg-title { font-size: var(--fs-m); font-weight: 800; margin: 0 0 6px; }
.dlg-msg { font-size: var(--fs-s); color: var(--text-2); margin: 0 0 14px; white-space: pre-line; line-height: 1.5; }
.dlg-input { margin-bottom: 14px; }
.dlg-btns { display: flex; gap: 8px; }
.dlg-btns .btn { flex: 1; min-height: calc(42px * var(--ui-k)); }
.dlg-btns .btn.dlg-danger { background: #e5484d; color: #fff; border-color: transparent; font-weight: 700; }

/* (4) Navigasi bawah 4 tombol (HP/tablet) — PC tetap Sidebar. R48: Pengaturan
   pindah ke sheet Lainnya (menu jarang dipakai); tombol lebih tinggi & teks
   label lebih besar, semuanya ikut skala tampilan. */
/* R103: PILL NAVIGASI MENGAMBANG 5 TOMBOL (Galeri · Project · Kamera (tengah)
   · Pengaturan · WorkSpace) — melayang di atas konten.
   R104 (permintaan pengguna): .bnav-space DIHAPUS — dulu ia tampak sebagai
   "layer kotak hitam" permanen di bawah pil karena berada DI LUAR kontainer
   gulir layar. Kini konten mengalir sampai tepi bawah layar dan TERLIHAT di
   balik pil transparan; jarak agar konten terakhir tidak tertutup pil diberikan
   lewat padding-bottom kontainer gulir (aturan @media di bawah) — area gelap
   (latar aplikasi) baru TERLIHAT saat gulir mentok ke paling bawah. */
.app { --bnav-h: calc(62px * var(--ui-k)); }
.bnav { position: fixed; left: 14px; right: 14px; bottom: calc(12px + var(--safe-b)); display: flex; align-items: stretch; min-height: var(--bnav-h); padding: 6px 8px; background: var(--surface); background: color-mix(in srgb, var(--surface) 84%, transparent); -webkit-backdrop-filter: blur(16px) saturate(1.35); backdrop-filter: blur(16px) saturate(1.35); border: 1px solid var(--line); border-radius: 999px; box-shadow: 0 14px 34px rgba(0,0,0,.42), 0 2px 8px rgba(0,0,0,.24); z-index: var(--z-bar); }
.bnav-item { flex: 1; min-width: 0; display: flex; flex-direction: column; align-items: center; justify-content: center; gap: 2px; color: var(--text-2); font-size: calc(11px * var(--ui-k)); font-weight: 600; border-radius: calc(20px * var(--ui-k)); padding: 4px 0; }
.bnav-item .bnav-ic { display: grid; place-items: center; min-height: calc(26px * var(--ui-k)); }
.bnav-item.sel { color: var(--accent); }
.bnav-item:active { background: var(--line); }
/* tombol KAMERA (tengah) — lingkaran menonjol ke atas pil, ala menu apung */
.bnav-item.cam .bnav-ic { width: calc(52px * var(--ui-k)); height: calc(52px * var(--ui-k)); margin-top: calc(-22px * var(--ui-k)); border-radius: 50%; background: var(--accent); color: var(--on-accent); border: 4px solid var(--surface); box-shadow: 0 8px 20px rgba(0,0,0,.35); }
.bnav-item.cam.sel .bnav-ic { color: #fff; }
/* penahan ruang pil (.bnav-space) DIHAPUS R104 — lihat komentar blok di atas */
/* R104: jarak bawah konten gulir (hanya HP/tablet <960px, saat pil tampil).
   Konten TETAP mengalir sampai tepi bawah layar (foto terlihat di balik pil);
   padding hanya menambah ruang Gulir di ujung — saat mentok, konten terakhir
   bisa naik di atas pil dan area gelap di bawahnya terlihat. */
@media (max-width: 959.98px) {
  .app:not(.camfull) .screen .scroll,
  .app:not(.camfull) .screen .vgrid,
  .app:not(.camfull) .screen .tscroll,
  .app:not(.camfull) .screen .dscroll { padding-bottom: calc(var(--bnav-h) + 34px + var(--safe-b)); }
}
@media (min-width: 960px) { .bnav { display: none; } }

/* Banner saran pasang-aplikasi (di atas navigasi bawah) */
.pwabanner { display: flex; align-items: center; gap: 10px; margin: 0 10px 6px; padding: 9px 12px; border-radius: var(--r-m); background: var(--surface-2); border: 1px solid var(--line); font-size: var(--fs-s); animation: slDrop .24s ease-out; }
.pwabanner .hint { margin: 0; }

/* (5) UI1: Lanskap HP — navigasi bawah TETAP tampil, tapi ramping & ikon-saja.
   Dulu: rail ikon 58px di sisi kiri (menu Lainnya jadi TAK TERJANGKAU —
   Pengaturan/Keluar/Periksa pembaruan hilang di lanskap — dan rail memakan
   lebar pratinjau). Kini: nav bawah setinggi ±46px penuh fungsi seperti di
   potret; label disembunyikan, item terpilih diberi garis aksen bawah ikon.
   Seluruh sisa tinggi layar tetap untuk konten. */
@media (orientation: landscape) and (max-width: 959.98px) {
  .app { flex-direction: column; padding-top: var(--safe-t); --bnav-h: calc(46px * var(--ui-k)); }
  .app .screen { min-width: 0; }
  .sidebar { display: none; }
  .bnav { min-height: var(--bnav-h); padding: 3px 8px; bottom: calc(8px + var(--safe-b)); }
  .bnav-item { flex-direction: row; align-items: center; justify-content: center; gap: 7px; padding: 0 14px; }
  .bnav-item .bnav-ic { min-height: 22px; }
  .bnav-item.cam .bnav-ic { width: calc(32px * var(--ui-k)); height: calc(32px * var(--ui-k)); margin-top: 0; border-width: 0; box-shadow: 0 4px 12px rgba(0,0,0,.3); }
  .bnav-item > span:not(.bnav-ic) { display: none; }
  .bnav-item.sel .bnav-ic { position: relative; }
  .bnav-item.sel .bnav-ic::after { content: ''; position: absolute; left: 50%; transform: translateX(-50%); bottom: -4px; width: 16px; height: 3px; border-radius: 2px; background: var(--accent); }
  /* R104: .bnav-space dihapus — jarak mentok via padding kontainer gulir */
  /* toast & chip papan-salin tidak menutupi pil melayang */
  .toast-wrap { bottom: calc(var(--bnav-h) + 18px + var(--safe-b)); }
  .r23-clipchip { bottom: calc(var(--bnav-h) + 82px + var(--safe-b, 0px)); }
  /* sheet tak lagi menempel dasar layar pendek — jadi kartu tengah yang bisa digulir */
  .modal { align-items: center; padding: 14px; }
  .modal .sheet { width: min(600px, 100%); border-radius: var(--r-m); }
}

/* (6) Rana kamera TEPAT di tengah (absolut) + thumbnail galeri lebih kecil */
.controls { display: flex; justify-content: space-between; position: relative; }
.shutter-wrap { position: absolute; left: 50%; bottom: 14px; transform: translateX(-50%); display: flex; flex-direction: column; align-items: center; gap: 8px; z-index: 2; }
@media (orientation: landscape) { .shutter-wrap { bottom: calc(10px + var(--safe-b)); } }
@media (min-width: 960px) { .shutter-wrap { bottom: 18px; } }
.thumb-btn { width: calc(40px * var(--ui-k)); height: calc(40px * var(--ui-k)); }

/* (7) Stepper kepadatan kisi (+/-) */
.colstep { display: inline-flex; align-items: center; border: 1px solid var(--line); border-radius: var(--r-m); overflow: hidden; background: var(--surface-2); }
.colstep button { min-width: calc(34px * var(--ui-k)); min-height: calc(34px * var(--ui-k)); font-size: 17px; font-weight: 700; color: var(--text-2); }
.colstep button:disabled { opacity: .35; }
.colstep .colstep-n { min-width: calc(42px * var(--ui-k)); min-height: calc(34px * var(--ui-k)); font-weight: 700; font-variant-numeric: tabular-nums; color: var(--text); border-left: 1px solid var(--line); border-right: 1px solid var(--line); }

/* (8) Mode tampilan Rincian (thumbnail besar + info per baris) */
.dscroll { flex: 1; min-height: 0; overflow-y: auto; -webkit-overflow-scrolling: touch; }
.drow { display: flex; align-items: center; gap: 12px; width: 100%; min-height: calc(74px * var(--ui-k)); padding: 8px 12px; border-bottom: 1px solid var(--line); text-align: left; }
.drow:active, .drow.drow-sel { background: var(--surface-2); }
.drow-thumb { width: calc(56px * var(--ui-k)); height: calc(56px * var(--ui-k)); border-radius: 8px; object-fit: cover; background: var(--surface-2); flex: none; display: block; }
.drow-ph { display: grid; place-items: center; color: var(--text-2); font-size: 20px; }
.drow-body { flex: 1; min-width: 0; display: flex; flex-direction: column; gap: 2px; }
.drow-name { font-size: var(--fs-s); font-weight: 700; overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
.drow-sub { font-size: var(--fs-xs); color: var(--text-2); overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
.drow .selcheck { position: static; flex: none; }
.drow .tchip { flex: none; }

/* (9) Toast & chip papan salin tidak menabrak pil + tombol kamera menonjol (R103) */
@media (max-width: 959.98px) and (orientation: portrait) {
  .toast-wrap { bottom: calc(var(--bnav-h, 62px) + 38px + var(--safe-b)); }
  .r23-clipchip { bottom: calc(var(--bnav-h, 62px) + 104px + var(--safe-b, 0px)); }
}


/* ---- R30: korpus teks OCR — tanda "terindeks" + panel/dialog terkait ---- */
.ocrmark { position: absolute; top: 6px; right: 6px; width: 22px; height: 22px; border-radius: 50%; background: rgba(0,0,0,.6); color: #fff; display: grid; place-items: center; font-size: 9px; font-weight: 700; letter-spacing: .2px; pointer-events: none; }
.ocr-ic { color: var(--text-2); vertical-align: -1px; margin-right: 3px; }
.ocr-chip { display: inline-flex; align-items: center; gap: 3px; font-size: var(--fs-xs); color: var(--text-2); border: 1px solid var(--line); border-radius: 999px; padding: 1px 7px; width: fit-content; margin-top: 3px; }
.ocr-saved { display: flex; align-items: center; gap: 6px; margin: 8px 0 0; font-size: var(--fs-xs); color: var(--ok); font-weight: 600; }
.ocr-saved svg { flex: none; }
/* ---- R31: indeks pHash — tanda foto kembar (badge xN, ikon, chip, panel) ---- */
.twinmark { position: absolute; top: 6px; left: 6px; min-width: 22px; height: 22px; padding: 0 5px; border-radius: 999px; background: var(--accent); color: #fff; display: grid; place-items: center; font-size: 9px; font-weight: 700; pointer-events: none; z-index: 2; }
.twin-ic { color: var(--text-2); vertical-align: -1px; margin-right: 3px; }
.twin-chip { display: inline-flex; align-items: center; gap: 3px; font-size: var(--fs-xs); color: var(--text-2); border: 1px solid var(--line); border-radius: 999px; padding: 1px 7px; width: fit-content; margin-top: 3px; }
.twin-peer { display: inline-block; font-size: var(--fs-xs); color: var(--text-2); border: 1px solid var(--line); border-radius: 999px; padding: 1px 7px; margin: 6px 4px 0 0; }


/* ---- R32: label pintar — chip & tag label (filter baris, detail, saran) ---- */
.sl-chip { display: inline-flex; align-items: center; gap: 3px; font-size: var(--fs-xs); color: var(--text-2); border: 1px solid var(--line); border-radius: 999px; padding: 1px 7px; width: fit-content; margin-top: 3px; }
.sl-row { display: flex; flex-wrap: wrap; gap: 6px; margin-top: 8px; }
.sl-tag { display: inline-flex; align-items: center; gap: 4px; font-size: var(--fs-xs); color: var(--text-2); background: var(--surface-2); border: 1px solid var(--line); border-radius: 999px; padding: 3px 9px; cursor: default; }
button.sl-tag { cursor: pointer; }
.sl-tag.sel, button.sl-tag.sel { border-color: var(--accent); color: var(--accent); font-weight: 600; }
.sl-sim { font-size: 10px; color: var(--text-2); font-variant-numeric: tabular-nums; }
.sl-tag.sel .sl-sim, button.sl-tag.sel .sl-sim { color: var(--accent); }
/* ================= R33: dasbor penyimpanan (rincian lokal) ================= */
.sd-list { margin-top: 10px; }
.sd-row { padding: 8px 0 12px; border-bottom: 1px solid var(--line); font-size: var(--fs-s); }
.sd-row:last-child { border: 0; }
.sd-l { display: inline-block; max-width: 58%; }
.sd-n { color: var(--text-2); margin-left: 8px; font-variant-numeric: tabular-nums; }
.sd-b { float: right; font-weight: 600; font-variant-numeric: tabular-nums; }
.sd-bar { height: 6px; border-radius: 3px; background: var(--line); overflow: hidden; margin-top: 6px; clear: both; }
.sd-bar i { display: block; height: 100%; background: var(--accent); transition: width .45s cubic-bezier(.2, .8, .3, 1); }

/* ================= R35: saklar modul AI (Pengaturan → Penyimpanan → Modul AI) ================= */
.ai-list { margin-top: 10px; }
.ai-row { display: flex; align-items: center; gap: 12px; padding: 10px 0; border-bottom: 1px solid var(--line); }
.ai-row:last-child { border: 0; }
.ai-txt { flex: 1; min-width: 0; display: flex; flex-direction: column; gap: 2px; }
.ai-txt b { font-size: var(--fs-s); }
.ai-desc { color: var(--text-2); font-size: var(--fs-xs); line-height: 1.45; }
.ai-row input[type='checkbox'] { flex: none; }


/* ===== R36: tombol tutup X + Esc global + ikon info ===== */
/* X bulat kanan-atas layar — untuk overlay TANPA tombol tutup sendiri
   (Detail foto/video/audio, Rekam audio, Urutkan). Selalu terlihat walau
   sheet digulir. Esc menutup overlay teratas (mesin di Dialog.tsx). */
.mx { position: fixed; top: calc(var(--safe-t) + 10px); right: 10px; z-index: 2; width: 40px; height: 40px; display: inline-flex; align-items: center; justify-content: center; border-radius: 50%; border: 1px solid rgba(255,255,255,.45); background: rgba(0,0,0,.62); color: #fff; font-size: 22px; line-height: 1; cursor: pointer; padding: 0; backdrop-filter: blur(3px); }
.mx:hover { background: rgba(0,0,0,.82); }
.mx:active { transform: scale(.94); }
/* X kecil di pojok kartu dialog (appAlert/appConfirm/appPrompt) */
.dlg-card { position: relative; }
.dlg-x { position: absolute; top: 8px; right: 8px; width: 30px; height: 30px; display: inline-flex; align-items: center; justify-content: center; border-radius: 50%; border: 0; background: transparent; color: var(--text-2); font-size: 18px; line-height: 1; cursor: pointer; padding: 0; }
.dlg-x:hover { background: var(--surface-2); color: var(--text); }
.dlg-title, .dlg-msg { padding-right: 26px; }
/* Ikon info — penjelasan panjang (>= 2 kalimat) ada di balik ikon ini */
.idot { display: inline-flex; align-items: center; justify-content: center; width: 20px; height: 20px; margin-left: 6px; border-radius: 50%; border: 1px solid var(--line); background: transparent; color: var(--text-2); cursor: pointer; padding: 0; vertical-align: -4px; }
.idot:hover { color: var(--accent); border-color: var(--accent); }


/* ---- R37: lanskap HP — rana & kontrol kamera pindah ke SISI KANAN ----
   Jempol kanan menggapai rana tanpa menutupi bidangan; tombol kamera jadi
   kolom pil di sisi dalam rana; tombol sekunder jadi pil kolom di kiri;
   bilah info langsing kembali tampil; banner menghindari kedua kolom.
   Hanya lanskap HP/tablet (lebar <960px) — potret & desktop tak berubah. */
@media (orientation: landscape) and (max-width: 959.98px) {
  .r37land { --r37-land: 1; } /* penanda build R37 (tak dipakai elemen mana pun) */
  /* wadah kontrol: selebar layar, anak diposisikan manual, ketukan tembus ke pratinjau */
  .cam .controls { left: 0; right: 0; top: 0; bottom: 0; display: block; padding: 0; background: none; border-top: 0; pointer-events: none; }
  .cam[data-camtheme='minimal'] .controls,
  .cam[data-camtheme='lumix'] .controls { margin: 0; border: 0; border-radius: 0; background: none; }
  .cam[data-camtheme='dslr'] .controls { border-top: 0; background: none; }
  /* tombol sekunder (galeri / daftar anak / remote) — pil kolom kiri-tengah */
  .cam .controls .side { position: absolute; left: calc(10px + env(safe-area-inset-left, 0px)); top: 50%; transform: translateY(-50%); flex-direction: column; justify-content: center; pointer-events: auto; background: rgba(0,0,0,.45); border-radius: 999px; padding: 7px 4px; }
  /* tombol kamera (lampu / grid / ganti kamera) — pil kolom di sisi dalam rana */
  .cam .controls .side.r { position: absolute; right: calc(112px + env(safe-area-inset-right, 0px)); top: 50%; transform: translateY(-50%); flex-direction: column; justify-content: center; pointer-events: auto; background: rgba(0,0,0,.45); border-radius: 999px; padding: 7px 4px; }
  /* rana: tepi kanan, tengah vertikal */
  .cam .shutter-wrap { position: absolute; left: auto; right: calc(12px + env(safe-area-inset-right, 0px)); top: 50%; bottom: auto; transform: translate(0, -50%); }
  /* bilah info kembali tampil (langsing) */
  .cam .infobar { display: flex; min-height: 24px; padding: 2px 12px calc(2px + var(--safe-b)); }
  /* banner menunggu-nama & anak-berikutnya menghindari kedua kolom */
  .cam .draft-banner, .cam .next-banner { left: 64px; right: 170px; }
}

/* ---- R39: editor foto lengkap (modal Sunting foto) ----
   Panggung pratinjau: kanvas + overlay pangkas interaktif (pointer = mouse &
   sentuh). Kotak pangkas = garis aksen + garis bantu sepertiga + 8 pegangan;
   luar kotak digelapkan lewat bayangan besar (satu div, tanpa 4 masker). */
.pe-stage { position: relative; width: 100%; margin-top: 10px; display: grid; place-items: center; background: #000; border-radius: var(--r-s); overflow: hidden; }
.pe-stage canvas { display: block; border-radius: var(--r-s); }
.pe-ov { position: absolute; touch-action: none; cursor: grab; }
.pe-ov:active { cursor: grabbing; }
.pe-mask { position: absolute; pointer-events: none; box-shadow: 0 0 0 9999px rgba(0,0,0,.55); }
.pe-rect { position: absolute; pointer-events: none; border: 1.5px solid var(--accent); }
.pe-gv, .pe-gh { position: absolute; background: rgba(255,255,255,.4); pointer-events: none; }
.pe-gv { top: 0; bottom: 0; width: 1px; } .pe-gh { left: 0; right: 0; height: 1px; }
.pe-h { position: absolute; width: 14px; height: 14px; background: #fff; border: 1.5px solid var(--accent); border-radius: 3px; box-sizing: border-box; pointer-events: none; }
.pe-h.nw, .pe-h.se { cursor: nwse-resize; } .pe-h.ne, .pe-h.sw { cursor: nesw-resize; }
.pe-h.n, .pe-h.s { cursor: ns-resize; } .pe-h.e, .pe-h.w { cursor: ew-resize; }
.pe-tag { position: absolute; left: 8px; top: 8px; background: rgba(0,0,0,.7); color: #fff; font-size: var(--fs-xs); font-weight: 700; letter-spacing: .08em; padding: 3px 9px; border-radius: 999px; }
.pe-lab { display: flex; justify-content: space-between; font-size: var(--fs-xs); color: var(--text-2); margin: 8px 0 2px; }
.pe-lab b { color: var(--text); }
.pe-rng { width: 100%; accent-color: var(--accent); margin: 0; }

/* ===================== R50: favorit + anti-dobel (idempoten) ===================== */
.starmark { position: absolute; top: 6px; right: 6px; width: 22px; height: 22px; border-radius: 999px; background: rgba(0,0,0,.55); color: #ffb400; display: grid; place-items: center; font-size: 12px; pointer-events: none; z-index: 2; }
.tstar { color: #ffb400; }
.dup-banner { display: flex; flex-wrap: wrap; align-items: center; gap: 8px; margin: 0 0 10px; padding: 8px 12px; border: 1px solid var(--accent); border-radius: var(--r-m); }
.dup-banner b { flex: 1 1 auto; }
.dup-banner .hint { flex-basis: 100%; margin: 0; }
.dup-modal { display: flex; flex-direction: column; gap: 8px; }
.dup-compare { display: flex; gap: 12px; }
.dup-side { flex: 1; min-width: 0; display: flex; flex-direction: column; gap: 6px; }
.dup-side img, .dup-peer img { width: 100%; border-radius: 8px; display: block; }
.dup-peer { margin-bottom: 8px; }
.dup-ph { display: grid; place-items: center; min-height: 90px; color: var(--text-2); }
@media (max-width: 640px) { .dup-compare { flex-direction: column; } }

/* ---- R51: peringatan kuota - meter kuning >= 80%, merah >= 95% (dasbor + tabel admin) ---- */
.meter.warn div { background: var(--warn); }
.meter.err div { background: var(--err); }

/* ===================== UI1 (v2.50): PC dirapikan + galeri ringkas =====================
   (A) PC (>=960px): konten tidak lagi melebar tak berbatas sampai tepi monitor —
       dibatasi 1120px & dipusatkan; isi gulir 1000px; pratinjau ulas lebih besar;
       saran pasang-PWA disembunyikan (itu untuk HP; di PC dia bisa muncul sebagai
       kartu nyempil di kanan). Sidebar dipoles: item terpilih diberi garis aksen. */
@media (min-width: 960px) {
  .screen { max-width: 1120px; margin-inline: auto; width: 100%; }
  .screen .scroll, .screen .tscroll, .screen .dscroll { width: 100%; max-width: 1000px; margin-inline: auto; }
  .screen .scroll { padding: 20px 24px 32px; }
  .rev-media img, .rev-media video { max-height: min(56dvh, 560px); }
  .pwabanner { display: none; }
  .sidebar { width: 232px; padding: 16px 12px; }
  .sidebar .brand { padding: 2px 12px 14px; }
  .snav { border-radius: 10px; position: relative; }
  .snav.sel::before { content: ''; position: absolute; left: -12px; top: 50%; transform: translateY(-50%); width: 3px; height: 55%; border-radius: 0 3px 3px 0; background: var(--accent); }
}
/* pintasan Admin di sidebar PC (UI1) — selalu hijau lembut agar mudah dikenali */
.snav-admin:hover { background: var(--surface-2); color: var(--ok); }

/* (B) Tombol IKON-SAJA di baris aksi galeri (UI1): lebih ringkas, keterangan
       pindah ke tooltip + label aksesibilitas. Titik aksen = jumlah saringan
       aktif; tanda kecil naik/turun = arah urutan. */
.fbar-ic .btn { position: relative; min-height: calc(42px * var(--ui-k)); padding: 0 11px; }
.fbar-ic .btn[data-dir]::after { content: '↓'; font-size: 9.5px; font-weight: 800; color: var(--text-2); margin-left: -4px; align-self: flex-start; margin-top: 4px; }
.fbar-ic .btn[data-dir='asc']::after { content: '↑'; }
/* R106: tombol Urutkan pindah ke bar atas (ikon di samping Cari) — penanda
   arah urut jadi sudut kecil di pojok tombol ikon (dulu ::after sejajar di
   baris .fbar-ic yang sudah tidak ada). */
.bar .icon-btn[data-dir]::after { content: '↓'; position: absolute; right: 3px; bottom: 2px; font-size: 9px; font-weight: 800; font-style: normal; color: var(--text-2); line-height: 1; pointer-events: none; }
.bar .icon-btn[data-dir='asc']::after { content: '↑'; }
.fbdot { position: absolute; top: -5px; right: -5px; min-width: 16px; height: 16px; padding: 0 4px; border-radius: 999px; background: var(--accent); color: #fff; font-size: 10px; font-weight: 700; font-style: normal; display: grid; place-items: center; line-height: 1; pointer-events: none; }

/* ===== R55: Ruang Kendali (laptop) — tile CCTV + form + tombol JEPRET + strip pratinjau ===== */
.rk { width: 100%; max-width: 1180px; margin: 0 auto; padding: 18px 20px 32px; }
.rk-top { display: flex; align-items: flex-start; justify-content: space-between; gap: 12px; margin-bottom: 14px; flex-wrap: wrap; }
.rk-title { display: flex; align-items: center; gap: 9px; font-size: var(--fs-l); font-weight: 800; margin: 0 0 3px; }
.rk-pill { position: static; animation: none; }
.rk-grid { display: grid; grid-template-columns: minmax(0, 1fr) 360px; gap: 16px; align-items: start; }
@media (max-width: 900px) { .rk-grid { grid-template-columns: 1fr; } }
.rk-view { position: relative; padding: 0; overflow: hidden; background: #000; min-height: 280px; display: grid; place-items: center; }
.rk-view video, .rk-view img { width: 100%; max-height: min(58vh, 540px); object-fit: contain; display: block; background: #000; }
.rk-badge { position: absolute; top: 10px; left: 10px; display: flex; align-items: center; gap: 7px; min-height: 28px; padding: 0 11px; border-radius: 999px; background: rgba(0,0,0,.72); color: #fff; font-size: var(--fs-xs); font-weight: 700; letter-spacing: .05em; border: 1px solid rgba(255,255,255,.18); z-index: 2; }
.rk-noview { display: grid; place-items: center; gap: 12px; padding: 48px 28px; text-align: center; color: var(--text-2); }
.rk-nv-t { font-weight: 700; color: var(--text); margin: 0; }
.rk-nv-hint { max-width: 420px; }
.rk-jepret { width: 100%; min-height: calc(64px * var(--ui-k)); font-size: var(--fs-l); font-weight: 800; letter-spacing: .14em; }
.rk-jepret-hint { margin-top: 10px; }
.rk-shots { margin-top: 16px; }
.rk-strip { display: grid; grid-template-columns: repeat(auto-fill, minmax(86px, 1fr)); gap: 8px; }
.rk-shot { aspect-ratio: 1; border-radius: var(--r-s); overflow: hidden; border: 1px solid var(--line); background: var(--surface-2); display: grid; place-items: center; }
.rk-shot img { width: 100%; height: 100%; object-fit: cover; }
.rk-shot.none { opacity: .55; }
.rk-shot-none { font-weight: 800; color: var(--text-3); font-size: var(--fs-l); }
.rk-spin { width: 22px; height: 22px; border-radius: 50%; border: 3px solid var(--line); border-top-color: var(--accent); animation: rkRot 1s linear infinite; }
@keyframes rkRot { to { transform: rotate(360deg); } }

/* Tombol ikon-saja (bar aksi seleksi & detail galeri) — teks pindah ke title/aria-label. */
.btn.ico { min-height: calc(38px * var(--ui-k)); min-width: calc(38px * var(--ui-k)); padding: 0; gap: 0; }
.btn.ico:disabled { opacity: .45; }
/* Sunting foto — slider luruskan + perbaikan warna jadi 2 kolom (lebih ringkas). */
.pe-grid2 { display: grid; grid-template-columns: 1fr 1fr; column-gap: 18px; }
.pe-grid2 > div:only-child { grid-column: 1 / -1; }

/* R56: wave form real-time — rekaman suara (modal mic).
   R57: gelombang kini bergaya TIMELINE (mengalir kanan→kiri); pil perekaman
   video diganti meter puncak (lihat .peakmet di bawah). */
.arec-wave { width: 100%; height: 64px; display: block; margin: 10px 0 4px; border-radius: var(--r-m); background: var(--surface-2); }

/* ===== R57: rapikan UI (masukan staf) ===== */
/* Meter puncak L/R saat merekam video — semi-transparan, R107: TENGAH bawah
   frame (dulu pojok kiri), hijau→kuning→merah + label MONO / L R (digambar
   di kanvas; layout menyesuaikan ukuran kanvas otomatis). */
.peakmet { position: absolute; left: 50%; bottom: 12px; transform: translateX(-50%); width: 150px; height: 40px; pointer-events: none; z-index: 4; background: rgba(0,0,0,.6); border-radius: 999px; border: 1px solid rgba(255,255,255,.28); } /* R107 (permintaan staf): align TENGAH (dulu mepet kiri) + tinggi & kelangsingan sama dengan tombol Frame (min-height 40px, radius pil) — layout bilah mengikuti ukuran kanvas via peakLayout */

/* Kepala modal Detail: nama file paling atas + tombol info (i) + panah ‹ › */
.dhead { display: flex; align-items: center; gap: 8px; margin-bottom: 10px; }
.dhead .dfname { flex: 1; min-width: 0; font-size: var(--fs-m); overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
.dhead .icon-btn { flex: 0 0 auto; }
.dnav { flex: 0 0 auto; width: calc(36px * var(--ui-k)); height: calc(36px * var(--ui-k)); display: inline-flex; align-items: center; justify-content: center; border-radius: 999px; border: 1px solid var(--line); background: var(--surface); color: var(--text-2); }
.dnav:active { background: var(--surface-2); }
.dnav:disabled { opacity: .3; }
.dnav.dclose { border-color: #e5484d; background: #e5484d; color: #fff; box-shadow: 0 3px 12px rgba(229,72,77,.35); } /* R108 (permintaan staf): tombol tutup kartu Detail jadi MERAH — "ngasih tahu kalau itu tombol close" */
.dnav.dclose:active { background: #c93a3f; }

/* Media di modal Detail — usap horizontal utk pindah item (vertikal tetap scroll) */
/* R93: media Detail — GUTTER kiri/kanan + tinggi wajar: foto potret tidak
   lagi menutupi seluruh layar sehingga jempol punya celah untuk menggulir
   turun ke info (nama file, tombol sunting/unduh) — keluhan lapangan
   2026-11-23 "kalau gap/margin agak lebar, jempol mau scroll enak".
   .dzvp tetap touch-action:none (mesin zoom R61) tapi kini dibatasi
   tinggi; area gutter milik .dmedia (pan-y) = bisa menggulir halaman. */
.dmedia { touch-action: pan-y; padding: 0 24px; }
.dzvp { position: relative; touch-action: none; overflow: hidden; border-radius: var(--r-s); max-height: 66dvh; background: #000; display: flex; align-items: center; justify-content: center; }
.dzst { transform-origin: 0 0; will-change: transform; }
.dzst img, .dzst video { display: block; max-height: 66dvh; max-width: 100%; width: auto; height: auto; margin: 0 auto; }

/* Foto: editor + unduh 2 kolom (permintaan staf) */
.dtwo { display: grid; grid-template-columns: 1fr 1fr; gap: 8px; margin-top: 10px; }

/* Video/audio: strip alat ikon ringkas (akordeon — satu panel terbuka) */
.dtools { display: flex; gap: 6px; flex-wrap: wrap; margin-top: 10px; }

/* Rincian item (di balik tombol i) */
.dinfo { margin-top: 12px; border-top: 1px dashed var(--line); padding-top: 10px; }

/* Folder di layar kecil: daftar folder bisa DIGULIR sendiri supaya tidak
   mendorong foto ke luar layar (permintaan staf iPhone SE). */
@media (max-width: 560px) {
  .fbrowse .fgrid, .fbrowse .frows { max-height: 46vh; overflow-y: auto; -webkit-overflow-scrolling: touch; }
}

/* R58: perbaikan video iPhone — lencana format video (WebM tak bisa diputar di
   iPhone/iPad; MP4 aman). WebM = amber (peringatan), MP4 = hijau lembut. */
.vfmt { display: inline-block; padding: 1px 7px; border-radius: 999px; font-size: 10px; font-weight: 700; letter-spacing: .04em; line-height: 1.6; white-space: nowrap; }
.vfmt.mp4 { background: rgba(52, 199, 89, .16); color: #1e8e3e; }
.vfmt.webm { background: rgba(255, 214, 10, .22); color: #8a5a00; }
.vfmt.oncell { position: absolute; top: 7px; left: 33px; z-index: 1; box-shadow: 0 0 0 2px rgba(0, 0, 0, .35); }
.td .vfmt, .tfile .vfmt { font-size: 9px; padding: 0 5px; margin-right: 4px; vertical-align: 1px; }
.dhead .vfmt { flex: 0 0 auto; }

/* R58: catatan WebM di bawah media Detail — jujur: tak bisa diputar di iPhone,
   arah solusi jelas (konversi di sini / di perangkat lain). */
.webm-note { display: flex; gap: 8px; align-items: flex-start; margin: 10px 0 0; padding: 8px 11px; border-radius: 10px; background: rgba(255, 214, 10, .12); color: #8a5a00; font-size: var(--fs-s); line-height: 1.5; }
.webm-note svg { flex: 0 0 auto; margin-top: 2px; }

/* R93: Quick Look ala Finder Mac — KARTU KECIL (±⅓ layar, permintaan
   lapangan 2026-11-23 "jangan sebesar itu, cukup seperempat-sepertiga")
   di sisi BERLAWANAN titik tekan (.bawah = jari menekan paruh atas).
   Tampil selama jari masih menahan kartu; lepas/ggeser jauh = tutup.
   Menu konteks (1 dtk) muncul bersamaan & bertahan setelah jari diangkat. */
.qlk { position: fixed; left: 50%; top: max(14px, 9dvh); transform: translateX(-50%); z-index: 80; width: min(72vw, 330px); background: var(--surface); border: 1px solid var(--line); border-radius: var(--r-m); box-shadow: 0 14px 44px rgba(0, 0, 0, .55); padding: 8px; animation: qlkIn .14s ease-out; }
.qlk.bawah { top: auto; bottom: max(14px, 9dvh); }
/* R105: di HP kartu Quick Look bawah NAIK DI ATAS pil navigasi — dulu dasar
   kartu (kapsi nama) tertutup pil karena 9dvh < tinggi pil + jaraknya.
   Desktop (≥960px, tanpa pil) tak berubah. */
@media (max-width: 959.98px) {
  .qlk.bawah { bottom: calc(var(--bnav-h) + 26px + var(--safe-b)); }
}
/* R104: tombol TITIK TIGA (⋮) di pojok kartu — pembuka menu klik-kanan;
   menu konteks tidak lagi muncul bersama Quick Look (spesifikasi staf). */
.qlk-more { position: absolute; top: 6px; right: 6px; z-index: 3; width: 32px; height: 32px; display: grid; place-items: center; border-radius: 50%; border: 1px solid rgba(255,255,255,.16); background: rgba(0,0,0,.6); color: #fff; box-shadow: 0 2px 8px rgba(0,0,0,.4); }
.qlk-more:active { background: rgba(0,0,0,.82); }
.qlk-img { display: block; width: 100%; max-height: 42dvh; object-fit: contain; border-radius: calc(var(--r-m) - 4px); background: #000; }
.qlk-load { display: flex; align-items: center; justify-content: center; gap: 8px; color: var(--text-2); opacity: .85; font-size: var(--fs-s); min-height: 110px; }
.qlk-cap { display: flex; flex-direction: column; align-items: center; gap: 2px; max-width: 100%; text-align: center; color: var(--text-1); padding: 8px 4px 2px; }
.qlk-name { font-size: var(--fs-s); max-width: 100%; overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
.qlk-sub { font-size: var(--fs-xs); color: var(--text-2); }
.qlk-hint { font-size: var(--fs-xs); color: var(--text-3); }
@keyframes qlkIn { from { opacity: 0; transform: translateX(-50%) translateY(6px); } to { opacity: 1; transform: translateX(-50%); } }

/* R59: catatan folder — strip di bawah bar alat folder (ketuk utk sunting) +
   penanda kecil di kartu/baris folder yang punya catatan. */
.fnote { display: flex; align-items: flex-start; gap: 8px; width: 100%; margin: 0 0 8px; padding: 8px 11px; border-radius: 10px; background: rgba(127, 127, 127, .13); border: 1px dashed var(--line); color: var(--text-1); font-size: var(--fs-s); line-height: 1.45; text-align: left; }
.fnote-txt { flex: 1; min-width: 0; word-break: break-word; white-space: pre-line; }
.fnote svg { flex: 0 0 auto; margin-top: 2px; opacity: .75; }
.fnote-ic { vertical-align: -1.5px; opacity: .7; }
textarea.input { height: auto; min-height: 92px; padding: 8px var(--sp-3); resize: vertical; line-height: 1.45; }

/* ===== R60: dual pane galeri — R71 (OPSI B): zona dilebarkan ke ≥800px =====
   Detail foto jadi PANEL KANAN yang menempel (bukan kartu di tengah): kiri
   tetap kisi/daftar galeri yang hidup — klik kartu lain = item di panel
   kanan langsung berganti, panah ‹ › tetap jalan. Kartu yang sedang
   terbuka disorot; .sheet tetap overflow-y:auto = aman digulir di layar
   pendek (HP lanskap tinggi ~390px).
   R71: 800px = HP besar saat mendatar (812-844px) & tablet besar tegak
   (810-834px); HP kecil lanskap (667-768px) tetap modal penuh seperti biasa.
   Breakpoint PC lain (sidebar/bnav 960px) TIDAK ikut pindah — hanya zona
   dual pane. Selaras dengan src/lib/dualpane.ts (DUAL_PANE_MIN_PX) —
   satu angka, dua tempat, satu sumber. */
@media (min-width: 800px) {
  :root { --dp-w: clamp(340px, 36vw, 520px); }
  /* isi galeri digeser keluar dari balik panel kanan (bar alat ikut menyusut) */
  .screen.dp-open { padding-right: var(--dp-w); }
  /* chip papan-salin (fixed kanan-bawah) ikut digeser agar tombolnya tak tersembunyi panel */
  .screen.dp-open .r23-clipchip { right: calc(12px + var(--dp-w)); }
  /* panel kanan: modal jadi pane menempel + garis pemisah + bayangan kiri */
  .modal.dp { left: auto; right: 0; width: var(--dp-w); align-items: stretch; justify-content: flex-end; padding: 0; background: var(--surface); border-left: 1px solid var(--line); box-shadow: -14px 0 34px rgba(0, 0, 0, .3); animation: dpIn .18s ease-out; }
  .modal.dp .sheet { width: 100%; min-width: 0; max-width: none; height: 100%; max-height: none; border-radius: 0; animation: none; }
}
@keyframes dpIn { from { transform: translateX(26px); opacity: 0; } to { transform: none; opacity: 1; } }
/* penanda item yang sedang terbuka di panel kanan (kisi / baris tabel / baris rincian) */
.cell.dp-on { outline: 2px solid var(--accent); outline-offset: -2px; }
tr.dp-on { box-shadow: inset 3px 0 0 var(--accent); background: var(--surface-2); }
.drow.dp-on { outline: 2px solid var(--accent); outline-offset: -2px; }

/* ===== R61: rasa native + zoom gestural media Detail =====
   (1) Zoom halaman browser dimatikan global: meta viewport (index.html) +
       pan-x pan-y di bawah = GULIR tetap jalan, cubitan & ketuk-dua-kali
       browser MATI (iOS Safari 13+ juga patuh). Sabuk pengaman event
       gesturestart/ctrl+roda: src/lib/nativefeel.ts (main.tsx).
   (2) Area media Detail = domain mesin zoom (src/lib/pinchzoom.ts):
       panggung .dzst di-transform (origin 0 0 — matematika mesin), viewport
       .dzvp memotong & menerima gesture. */
html, body { touch-action: pan-x pan-y; overscroll-behavior-y: contain; }
/* R93 (sama dengan blok di atas — diulang di sini agar kaskade R61 tidak
   menimpa): .dzvp dibatasi tinggi + latar hitam; media max 66dvh. */
.dzvp { position: relative; touch-action: none; overflow: hidden; border-radius: var(--r-s); max-height: 66dvh; background: #000; display: flex; align-items: center; justify-content: center; }
.dzst { transform-origin: 0 0; will-change: transform; }
.dzst img, .dzst video { display: block; max-height: 66dvh; max-width: 100%; width: auto; height: auto; margin: 0 auto; }
/* tombol zoom mengambang — pojok kanan-atas area media */
.dzctl { position: absolute; right: 8px; top: 8px; display: flex; gap: 4px; z-index: 5; }
.dzb { min-width: calc(32px * var(--ui-k)); height: calc(32px * var(--ui-k)); padding: 0 calc(8px * var(--ui-k)); display: inline-flex; align-items: center; justify-content: center; border-radius: 999px; border: 1px solid var(--line); background: var(--surface); color: var(--text-2); font-size: var(--fs-s); font-weight: 700; box-shadow: 0 2px 8px rgba(0,0,0,.25); }
.dzb:active { background: var(--surface-2); }
.dzlab.on { color: var(--accent); border-color: var(--accent); }

/* ===== R104: strip aksi modal Detail — ikon + LABEL di bawah, geser menyamping =====
   Pola sama dengan .selstrip (R103): layar kecil tetap muat, fungsi tiap ikon
   terbaca tanpa menebak (permintaan staf ber-HP). */
.dacts { display: flex; gap: 2px; overflow-x: auto; overflow-y: hidden; -webkit-overflow-scrolling: touch; scroll-snap-type: x proximity; scrollbar-width: none; margin-top: 12px; padding: 2px 24px 2px 2px; }
.dacts::-webkit-scrollbar { display: none; }
.dact { flex: none; display: flex; flex-direction: column; align-items: center; gap: 5px; min-width: calc(64px * var(--ui-k)); padding: 4px 4px 2px; border: 0; border-radius: 14px; background: transparent; color: var(--text-2); font: inherit; scroll-snap-align: start; }
.dact:active { background: var(--line); }
.dact:disabled { opacity: .38; }
.dact-ic { width: calc(46px * var(--ui-k)); height: calc(46px * var(--ui-k)); border-radius: 50%; display: grid; place-items: center; background: var(--surface-2); border: 1px solid var(--line); color: var(--text-1); }
.dact-t { font-size: calc(10.5px * var(--ui-k)); font-weight: 700; max-width: calc(78px * var(--ui-k)); overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
.dact.danger { color: var(--err); }
.dact.danger .dact-ic { color: var(--err); border-color: var(--err); }

/* ===== R62: keyboard dalam aplikasi (src/lib/kbd.ts) =====
   Keyboard bawaan Android menyusutkan viewport -> UI bergeser saat mengetik.
   Solusi: inputmode="none" (keyboard OS tak muncul) + papan tombol overlay
   fixed di bawah -> viewport DIAM. Hanya perangkat sentuh (pointer coarse);
   PC tetap keyboard fisik. Dua papan: TEKS (QWERTY/123/#+=) & PIN (angka).
   z 90 = di atas modal (50) & Quick Look (80), di bawah menu konteks (9999). */
.kbd { position: fixed; left: 0; right: 0; bottom: 0; z-index: 90; display: flex; flex-direction: column; gap: calc(6px * var(--ui-k)); padding: calc(8px * var(--ui-k)) calc(6px * var(--ui-k)) calc(8px * var(--ui-k) + var(--safe-b, 0px)); background: var(--surface); border-top: 1px solid var(--line); box-shadow: 0 -10px 30px rgba(0, 0, 0, .3); user-select: none; -webkit-user-select: none; -webkit-tap-highlight-color: transparent; animation: kbdIn .14s ease-out; }
.kbd[hidden] { display: none; }
@keyframes kbdIn { from { transform: translateY(101%); } to { transform: none; } }
.kbdr { display: flex; gap: calc(5px * var(--ui-k)); }
.kbdk { flex: 1 1 0; min-width: 0; height: calc(46px * var(--ui-k)); display: inline-flex; align-items: center; justify-content: center; padding: 0; border-radius: calc(9px * var(--ui-k)); background: var(--surface-2); color: var(--text); border: 1px solid var(--line); font-family: var(--font); font-size: calc(17px * var(--ui-k)); font-weight: 500; line-height: 1; touch-action: manipulation; }
.kbdk:active { background: var(--accent-fill); color: var(--on-accent); border-color: var(--accent-fill); }
.kbdk.mod { flex: 1.5 1 0; color: var(--text-2); font-size: var(--fs-s); font-weight: 700; }
.kbdk.mod.on { color: var(--accent); border-color: var(--accent); }
.kbdk.space { flex: 5 1 0; color: var(--text-2); font-size: var(--fs-s); font-weight: 700; letter-spacing: .08em; }
.kbdk.go { background: var(--accent-fill); color: var(--on-accent); border-color: transparent; font-weight: 700; }
.kbdk.done { flex: 2 1 0; color: var(--text-2); font-size: var(--fs-s); font-weight: 700; }
/* baris angka papan PIN: tombol lebih besar & tebal */
.pinr .kbdk { height: calc(50px * var(--ui-k)); font-size: var(--fs-l); font-weight: 600; }

/* ===== R63: gerbang perangkat — mode terbatas (src/lib/devicegate.ts) =====
   Perangkat baru yang belum selesai diatur (nama sah + PWA terpasang):
   galeri hanya THUMBNAIL KABUR (server menolak /content & semua rute tulis),
   banner di atas layar menampilkan langkah yang kurang + hitung mundur
   sesi tamu 3 menit. Kelas .gated dipasang di akar layar Galeri. */
.gated .cell, .gated img { filter: blur(14px) saturate(.72); }
.gated .cell { background-blend-mode: normal; }
/* banner mode terbatas — di dalam kolom layar (di atas Bar), mendorong
   konten turun; tidak menutupi apa pun, aman di HP & layar lebar (dual pane) */
.gban { display: flex; flex-direction: column; gap: calc(6px * var(--ui-k)); padding: calc(10px * var(--ui-k)) calc(14px * var(--ui-k)); background: #3a2c10; color: #ffe9c2; border-bottom: 1px solid rgba(255, 210, 130, .35); font-size: var(--fs-s); }
.gban b { color: #ffd286; }
.gban ul { margin: 0; padding: 0; list-style: none; display: flex; flex-direction: column; gap: calc(4px * var(--ui-k)); }
.gban li { display: flex; gap: calc(8px * var(--ui-k)); align-items: flex-start; line-height: 1.45; }
.gban li i { flex: none; font-style: normal; font-weight: 800; color: #ffb84d; }
.gban li.ok { color: #b6e2a1; }
.gban li.ok i { color: #7fd65a; }
.gban-foot { display: flex; align-items: center; justify-content: space-between; gap: calc(8px * var(--ui-k)); flex-wrap: wrap; }
.gban-time { font-weight: 800; font-variant-numeric: tabular-nums; color: #ffd286; }
.gban .btn { background: #ffd286; color: #3a2c10; border-color: transparent; font-weight: 700; }
.gban .btn:active { background: #ffdf9e; }
/* panel status gerbang di Pengaturan (Identitas perangkat) */
.gpanel { border-color: rgba(255, 184, 77, .5); background: rgba(255, 184, 77, .07); display: flex; flex-direction: column; gap: calc(6px * var(--ui-k)); margin-top: calc(10px * var(--ui-k)); }

/* ---- R67: MODE LANSKAP RINGKAS — lanskap sentuh hanya untuk memotret ----
   Keputusan pengguna: daripada merapikan tata letak lanskap penuh yang "tidak
   akan pernah habis", lanskap HP/tablet sentuh dibuat SEDERHANA dan PASTI:
   (1) layar Kamera menampilkan HANYA rana + pilihan Foto/Video (pil atas) +
   grid + lampu + tombol info — kelas .cam-land dipasang lewat JS
   (useTouchLandscape, src/lib/orient.ts), BUKAN media query, supaya keputusan
   punya satu sumber kebenaran dan bisa diuji unit; (2) SEMUA layar lain
   (galeri/daftar/pengaturan/ulas/kendali) diganti kartu .landlock "putar HP
   ke posisi tegak" (App.tsx) — navigasi bawah & sidebar ikut hilang.
   PC/laptop (pointer fine) & posisi tegak TIDAK tersentuh sama sekali.
   Blok R65 (.glock/.bnav-lock/.snav-lock) dan R67-lama (perapian lanskap
   kamera) telah dicabut bersama basisnya — ini pengganti keduanya. */

/* (1) R68 — alat pindah ke POJOK KIRI ATAS sebagai rel vertikal (permintaan
   pengguna: "biar enak lihatnya"), rana bulat tetap kanan-bawah, pil
   Foto/Video tetap atas-tengah; menu PRO lanskap = ikon-saja 3×3 tanpa teks.
   Menimpa semua rule lanskap lama (.cam .controls R29/R37, tema kamera)
   karena lebih spesifik (.cam.cam-land ...) dan berada paling akhir. */
.cam.cam-land { position: relative; }
/* wadah overlay lanskap: ketukan tembus ke pratinjau kecuali tombolnya */
.cam.cam-land .land-ui { position: absolute; inset: 0; z-index: 5; pointer-events: none; }
.cam.cam-land .land-ui > * { pointer-events: auto; }
/* rel alat vertikal — pojok kiri-atas (lampu/grid/info/PRO) */
.cam.cam-land .land-rail {
  position: absolute; top: calc(10px + var(--safe-t));
  left: calc(10px + env(safe-area-inset-left, 0px));
  display: flex; flex-direction: column; align-items: center; gap: 4px;
  background: rgba(0, 0, 0, .55); border: 1px solid rgba(255, 255, 255, .16);
  border-radius: 999px; padding: 6px 5px;
}
/* rana bulat besar — pojok kanan-bawah (kini tanpa bar gradasi dasar) */
.cam.cam-land .land-ui .shutter-wrap {
  position: absolute; left: auto; right: calc(18px + env(safe-area-inset-right, 0px));
  bottom: calc(16px + var(--safe-b)); top: auto; transform: none;
}
.cam.cam-land .shutter { width: calc(66px * var(--ui-k)); height: calc(66px * var(--ui-k)); }
.cam.cam-land .shutter::after { width: calc(46px * var(--ui-k)); height: calc(46px * var(--ui-k)); }
/* menu PRO ringkas — HANYA ikon 3×3 tanpa teks; sejenak menggantikan rel
   (rel disembunyikan selama terbuka — JSX R68) supaya pojok tidak sesak */
.cam.cam-land .landpro {
  position: absolute; top: calc(10px + var(--safe-t));
  left: calc(10px + env(safe-area-inset-left, 0px));
  display: grid; grid-template-columns: repeat(3, calc(48px * var(--ui-k)));
  gap: 6px; padding: 10px;
  background: rgba(10, 10, 10, .88); border: 1px solid rgba(255, 255, 255, .18);
  border-radius: 16px; box-shadow: 0 12px 32px rgba(0, 0, 0, .5);
  backdrop-filter: blur(6px);
}
.cam.cam-land .landpro .icon-btn {
  width: calc(48px * var(--ui-k)); height: calc(48px * var(--ui-k));
  position: relative;
}
.cam.cam-land .landpro .icon-btn.on { background: rgba(255, 77, 0, .16); }
/* lencana nilai kecil (angka timer, rasio) — data, bukan label teks */
.cam.cam-land .lpbadge {
  position: absolute; right: -4px; bottom: -4px;
  min-width: 17px; height: 17px; padding: 0 4px;
  display: inline-flex; align-items: center; justify-content: center;
  border-radius: 999px; background: var(--accent); color: #fff;
  border: 2px solid #0a0a0a; font-size: 10px; font-weight: 800; line-height: 1;
  letter-spacing: 0; pointer-events: none;
}
/* pil Foto/Video & pil rekaman turun sedikit agar tidak menempel tepi atas */
.cam.cam-land .modepill, .cam.cam-land .recpill { top: calc(10px + var(--safe-t)); }

/* (2) kartu kunci portrait — menggantikan layar non-kamera saat lanskap
   sentuh (App.tsx LandLockCard). Full-screen, di bawah toast (z-100). */
.landlock {
  position: fixed; inset: 0; z-index: 85;
  display: grid; place-content: center; text-align: center;
  padding: 24px; gap: 12px; background: #0a0a0a; color: #fff;
}
.landlock h2 { margin: 0; font-size: var(--fs-l); }
.landlock p { margin: 0; color: #A0A0A0; font-size: var(--fs-s); max-width: 320px; margin-inline: auto; }
.landlock .btn { margin-top: 4px; justify-self: center; }
.landlock-hint { font-size: var(--fs-xs); color: #6E6E6E; }
.landlock-ic {
  display: inline-flex; align-items: center; justify-content: center;
  width: 56px; height: 56px; margin-inline: auto; border-radius: 50%;
  background: rgba(255, 77, 0, .14); color: var(--accent);
  animation: landTilt 2.6s ease-in-out infinite;
}
@keyframes landTilt {
  0%, 15% { transform: rotate(0deg); }
  45%, 65% { transform: rotate(90deg); }
  95%, 100% { transform: rotate(0deg); }
}

/* ---- R70: offline rapi (banner offline global + placeholder sel cloud) ---- */
.offban { display: flex; align-items: center; gap: 8px; margin: 0 var(--sp-3) var(--sp-2); padding: 8px 12px; border: 1px solid var(--line); border-left: 3px solid var(--warn); border-radius: var(--r-s); background: var(--surface-2); color: var(--text-2); font-size: var(--fs-s); }
.offban-dot { width: 8px; height: 8px; border-radius: 50%; background: var(--warn); flex: none; animation: offban-pulse 2s ease-in-out infinite; }
@keyframes offban-pulse { 0%, 100% { opacity: 1; } 50% { opacity: .35; } }
/* sel galeri: foto yang hanya ada di cloud (diambil perangkat lain) dan
   pratinjaunya belum pernah diunduh — tampil kartu "Di cloud" yang rapi,
   bukan kotak gelap kosong yang terkesan rusak */
.cell-ph { position: absolute; inset: 0; display: flex; flex-direction: column; align-items: center; justify-content: center; gap: 4px; color: var(--text-3); font-size: calc(10px * var(--ui-k)); font-weight: 700; letter-spacing: .02em; background: var(--surface-2); }
.cell-ph svg { opacity: .85; }

/* ===== R77a: PRATINJAU NATIVE DI BELAKANG WEBVIEW (Bug 1: UI tertutup) =====
   PreviewView kini lapisan paling bawah jendela; plugin Java membikin WebView
   transparan saat pratinjau tampil. Saat kamera native HIDUP, CameraScreen
   memasang kelas natcam di <html> — rantai latar DOM (body → .app → .cam →
   .preview) ikut transparan sehingga pratinjau terlihat menembus "jendela"
   itu, dan SEMUA kontrol web (pil FOTO/VIDEO, PRO, grid, cincin fokus,
   banner, rana) melapis DI ATAS pratinjau: terlihat & tersentuh.
   Di luar momen itu (PWA, kamera jeda/mulai) kelas tidak terpasang —
   tampilan & perilaku web NOL berubah.
   R77i: elemen <html> itu sendiri kini ikut transparan — latar kanvas
   dulu mewaris dari body (canvas background propagation); eksplisit =
   tak ada latar tersisa yang menutup jendela pratinjau. */
html.natcam,
html.natcam body,
html.natcam .app,
html.natcam .cam,
html.natcam .cam .preview { background: transparent; }

/* ===== R82-apk Tahap 10: tab Kamera FULLSCREEN (immersif) ===== */
.cam { position: relative; } /* acuan elemen melayang di atas pratinjau */
.cam .cam-gear { display: none; } /* default tersembunyi — hanya di mode fullscreen HP */
@media (max-width: 959.98px) {
  /* Kamera aktif (nav.screen === 'camera') → buang SEMUA chrome non-kamera:
     padding atas app, sidebar (PC lebar tetap dikecualikan lewat ambang ini),
     nav bawah, banner pasang PWA, bar atas & infobar. Pratinjau mengisi
     seluruh layar sampai bawah — status bar tetap milik sistem. */
  .app.camfull { padding-top: 0; }
  .app.camfull .sidebar,
  .app.camfull .bnav,
  .app.camfull .pwabanner { display: none !important; }
  .app.camfull .cam .bar,
  .app.camfull .cam .infobar { display: none; }
  /* Satu-satunya jalan ke Pengaturan dari tab kamera: gear melayang
     kanan-atas, di bawah status bar/lubang kamera (safe-area). */
  .app.camfull .cam .cam-gear {
    display: grid;
    position: absolute;
    top: calc(8px + env(safe-area-inset-top, 0px));
    right: calc(10px + env(safe-area-inset-right, 0px));
    z-index: var(--z-bar);
    color: #fff;
    background: rgba(0, 0, 0, .45);
    border: 1px solid rgba(255, 255, 255, .18);
    border-radius: 999px;
  }
  .app.camfull .cam .cam-gear:active { background: rgba(0, 0, 0, .7); }
}

/* ===== R82-apk Tahap 11: keterangan project naik ke ATAS + tombol sembunyikan =====
   Keluhan: banner "Pilih data anak & judul kegiatan…" (next-banner, dulu di
   bawah pratinjau) menimpa FOTO/VIDEO (modepill) & pil zoom 1×/2×. */
/* Banner pindah ke ATAS pratinjau — bawah kini bersih utk modepill + zoom. */
.cam:not(.cam-land) .preview .next-banner { top: 56px; bottom: auto; }
.cam:not(.cam-land) .preview .draft-banner { top: 108px; } /* tumpuk di bawah banner project */
/* Histogram aktif: chip hist paling atas, banner & draf turun di bawahnya */
.cam:not(.cam-land) .preview.with-hist .histchip { top: 52px; } /* R85: di bawah prochip — dulu menimpa */
.cam:not(.cam-land) .preview.with-hist .next-banner { top: 110px; }
.cam:not(.cam-land) .preview.with-hist .draft-banner { top: 162px; }
/* Mode fullscreen (Tahap 10): banner berhenti sebelum gear ⚙ melayang */
.app.camfull .cam .next-banner { right: calc(62px + env(safe-area-inset-right, 0px)); }
/* Tombol info transparan pengganti banner saat disembunyikan (kiri-atas) */
/* R85: tombol ⓘ info project turun ke bawah prochip — dulu satu titik
   dgn prochip (tertutup, tak bisa dibuka). */
.cam:not(.cam-land) .preinfo {
  position: absolute; top: 52px; left: 12px; width: 36px; height: 36px;
  color: #fff; background: transparent; border: 1px solid rgba(255, 255, 255, .25);
  border-radius: 999px; text-shadow: 0 1px 6px rgba(0, 0, 0, .8);
}
.cam:not(.cam-land) .preview.with-hist .preinfo { top: 104px; }
/* Chevron sembunyikan di ujung banner — lebih kecil dari tombol ✕ lepas pilihan */
.next-banner button[aria-label='Sembunyikan keterangan project'] { width: 30px; height: 30px; opacity: .75; }


/* ===== R85: tata letak kamera — pil zoom di pratinjau + dock ikon PRO ===== */
/* Pil zoom cepat pindah KE DALAM pratinjau, tepat di atas modepill FOTO/VIDEO
   (dulu di kolom rana — menumpuk & menimpa toggle mode). Cip indikator zoom
   (cubit) ikut naik supaya tidak menimpa modepill. */
.cam:not(.cam-land) .preview .zoompills { position: absolute; bottom: 56px; left: 50%; transform: translateX(-50%); z-index: 4; }
.cam:not(.cam-land) .preview .zoomchip { bottom: 108px; }

/* Dock ikon PRO (R85) — pengganti sheet besar yang menutupi layar.
   Ketuk ikon = nilai langsung berganti; ikon ber-slider membuka modal kecil. */
.prodim { position: absolute; inset: 0; z-index: 40; background: rgba(0,0,0,.32); animation: slFade .12s ease-out; }
.prodock { position: absolute; top: 52px; left: 12px; right: 12px; max-width: 300px; padding: 10px 12px 12px; border-radius: var(--r-m); background: rgba(16,17,20,.97); border: 1px solid rgba(255,255,255,.16); box-shadow: 0 10px 34px rgba(0,0,0,.5); animation: slDrop .18s ease-out; }
.prodock-head { display: flex; align-items: center; justify-content: space-between; gap: 8px; margin-bottom: 8px; color: #fff; }
.prodock-head b { display: inline-flex; align-items: center; gap: 6px; font-size: 12px; font-weight: 800; letter-spacing: .08em; }
.prodock-grid { display: grid; grid-template-columns: repeat(4, 1fr); gap: 8px; }
.pdico { position: relative; display: grid; place-items: center; min-width: 0; min-height: 48px; border-radius: 12px; background: rgba(255,255,255,.07); border: 1px solid rgba(255,255,255,.12); color: #fff; }
.pdico:active { background: rgba(255,255,255,.18); }
.pdico.on { border-color: var(--accent); color: var(--accent); }
.pdbadge { position: absolute; bottom: 3px; left: 50%; transform: translateX(-50%); max-width: 90%; overflow: hidden; text-overflow: ellipsis; white-space: nowrap; font-size: 9px; font-weight: 800; color: rgba(255,255,255,.85); }
.pdico.on .pdbadge { color: var(--accent); }

/* Modal kecil fokus PRO (preset/EV/ISO/WB/fokus/watermark/kemampuan) */
.prosub { max-width: 380px; }

/* ===== R86: MASUKAN LAPANGAN — pil mode terpisah (FOTO kiri, VIDEO kanan) ===== */
/* (A) Dua pil TERPISAH di kiri & kanan baris bawah pratinjau (coretan merah
   pengguna: "rawan salah pencet. sangat rawan") — tidak pernah bersebelahan.
   Aktif = pil putih pekat, senada pil zoom. Kontainer tidak menangkap sentuhan
   (pointer-events:none) — hanya pil yang bisa diketuk. */
.moderow { position: absolute; left: 14px; right: 14px; bottom: 10px; display: flex; justify-content: space-between; align-items: center; z-index: 4; pointer-events: none; }
.modebtn { pointer-events: auto; min-height: 40px; padding: 0 22px; border-radius: 999px; background: rgba(0,0,0,.55); border: 1px solid rgba(255,255,255,.22); color: rgba(255,255,255,.62); font-size: var(--fs-xs); font-weight: 800; letter-spacing: .07em; text-shadow: 0 1px 6px rgba(0,0,0,.8); transition: transform .12s ease, background-color .15s ease, color .15s ease, border-color .15s ease; animation: slPop .25s cubic-bezier(.2, .8, .3, 1); }
.modebtn:active { transform: scale(.96); }
.modebtn.sel { background: rgba(255,255,255,.94); border-color: transparent; color: #101114; text-shadow: none; }
.modebtn:disabled { opacity: .45; }
/* Lanskap: tetap DUA PIL terpisah (renggang) di atas-tengah — tak menabrak
   rel alat kiri-atas (R68). */
.cam.cam-land .moderow { left: 50%; right: auto; bottom: auto; top: calc(10px + var(--safe-t)); transform: translateX(-50%); justify-content: center; gap: 16px; width: max-content; }
/* Tema kamera hanya mewarnai ulang pil yang sama ("berlaku di setiap tema"). */
.cam[data-camtheme='minimal'] .modebtn { background: rgba(0,0,0,.5); border-color: rgba(255,255,255,.32); min-height: 32px; padding: 0 16px; font-weight: 600; }
.cam[data-camtheme='dslr'] .modebtn { border-radius: 6px; font-family: var(--mono, monospace); letter-spacing: .1em; }
.cam[data-camtheme='dslr'] .modebtn.sel { background: #ffb454; color: #17130a; text-shadow: none; }

/* ===== R87: PANDUAN RASIO (WYSIWYG jujur) + chip rasio ===== */
/* Area di luar bingkai jepret digelapkan (z-3: di atas grid, di bawah pil/
   banner/cip kontrol z-4+) — bingkai putih tipis menandai area yang tersimpan. */
.aspect-guide { position: absolute; inset: 0; pointer-events: none; z-index: 3; }
.ag-dim { position: absolute; background: rgba(0,0,0,.55); }
.ag-keep { position: absolute; border: 1.5px solid rgba(255,255,255,.7); border-radius: 2px; box-shadow: 0 0 0 1px rgba(0,0,0,.3); }
/* Chip rasio di kolom rana — kembar .timerchip, ketuk = ganti rasio. */
.aspectchip { display: inline-flex; align-items: center; gap: 5px; min-height: 26px; padding: 0 10px; border-radius: 999px; background: rgba(0,0,0,.6); color: #fff; font-size: 12px; font-weight: 700; border: 1px solid rgba(255,255,255,.25); cursor: pointer; }


/* ============================================================
   R95: rem sinkronisasi + ganti workspace + bagikan ke aplikasi
   ============================================================ */
/* banner rem Berhenti — senada offline (R70) tapi aksen netral-hijau
   (menandakan pilihan sadar, bukan gangguan jaringan) */
.syncban { border-left-color: var(--ok); }
.syncban .offban-dot { background: var(--ok); animation: none; }
/* baris workspace di Pengaturan → Akun: nama+kode kiri, aksi kanan */
.kv.wsline { align-items: center; padding: 6px 0; border-bottom: 1px solid var(--line); }
.kv.wsline:last-of-type { border-bottom: 0; }


/* ===== R98: cincin Quick Look (tahan 1→2,5 dtk) + preferensi keyboard ===== */
.peckring { position: absolute; inset: 0; margin: auto; width: 44px; height: 44px; pointer-events: none; z-index: 6; transform: rotate(-90deg); }
.peckring .pr-bg { fill: none; stroke: rgba(0, 0, 0, 0.55); stroke-width: 5; }
.peckring .pr-fg { fill: none; stroke: #4da3ff; stroke-width: 5; stroke-linecap: round; stroke-dasharray: 113; stroke-dashoffset: 113; animation: peckfill 650ms linear forwards; } /* R104: cincin mengisi 0,35→1 dtk (PEEK_RING_MS→PEEK_LOOK_MS) */
@keyframes peckfill { from { stroke-dashoffset: 113; } to { stroke-dashoffset: 0; } }
.kbd.apung { left: 50%; transform: translateX(-50%); bottom: 14px; width: min(94vw, 560px); border-radius: 16px; box-shadow: 0 12px 32px rgba(0, 0, 0, 0.4); padding-top: 18px; }
.kbdgrip { display: none; position: absolute; top: 4px; left: 50%; transform: translateX(-50%); width: 64px; height: 8px; border-radius: 6px; background: rgba(128, 128, 128, 0.6); cursor: grab; touch-action: none; }
.kbd.apung .kbdgrip { display: block; }
.kbd.t-rendah .kbdk { height: 34px; }
.kbd.t-tinggi .kbdk { height: 58px; }

/* R100[4]: keyboard internal — kolom terbawah sheet bisa naik di atas panel
   (tinggi panel diumumkan lewat var --kbd-h oleh lib/kbd.ts). */
.sheet { scroll-padding-bottom: var(--kbd-h, 0px); }
/* R100[2]: chip pindah workspace cepat (WsQuick) */
.wsquick { display: flex; flex-wrap: wrap; gap: 8px; margin: 8px 0; }

/* ===== R103: IKON OFFLINE PULSING + STRIP AKSI PILIHAN + IKON STATUS SIMPAN ===== */

/* OFFLINE — ikon kuning berdenyut semi-transparan DI SAMPING tombol PRO
   (pengganti banner offline global yang panjang — "biar lebih bersih").
   Ketuk = toast keterangan lengkap (lihat CameraScreen). */
.offchip { display: inline-flex; align-items: center; justify-content: center; gap: 6px; min-height: 32px; padding: 0 11px; border-radius: 999px; background: rgba(0,0,0,.45); color: #ffd24d; border: 1px solid rgba(255,210,77,.38); font-size: 12px; font-weight: 800; letter-spacing: .04em; z-index: 4; animation: offchipPulse 1.6s ease-in-out infinite; }
.offchip:active { background: rgba(0,0,0,.7); }
@keyframes offchipPulse { 0%, 100% { opacity: .55; } 50% { opacity: 1; } }
/* varian ikon-saja di rel lanskap (kiri-atas) */
.land-rail .offrail { color: #ffd24d; opacity: .8; border: 1px solid rgba(255,210,77,.35); animation: offchipPulse 1.6s ease-in-out infinite; }

/* IKON STATUS SIMPAN — panah "sedang mengunggah" berdenyut pelan
   (✓✓ / awan / server statis, lihat src/lib/syncbadge.ts) */
.st-up { animation: stUpPulse 1.15s ease-in-out infinite; }
@keyframes stUpPulse { 0%, 100% { opacity: 1; transform: translateY(0); } 50% { opacity: .4; transform: translateY(-1.5px); } }

/* STRIP AKSI MODE PILIH — ikon + label teks di bawahnya, DIGESER ke
   kanan/kiri (scroll-snap) supaya semua aksi muat & tiap ikon jelas apa */
.selstrip { display: flex; gap: 2px; overflow-x: auto; overflow-y: hidden; -webkit-overflow-scrolling: touch; scroll-snap-type: x proximity; scrollbar-width: none; padding: 2px 24px 2px 2px; }
.selstrip::-webkit-scrollbar { display: none; }
.selact { flex: none; display: flex; flex-direction: column; align-items: center; gap: 5px; min-width: calc(66px * var(--ui-k)); padding: 4px 4px 2px; border: 0; border-radius: 14px; background: transparent; color: var(--text-2); font: inherit; scroll-snap-align: start; }
.selact:active { background: var(--line); }
.selact:disabled { opacity: .38; }
.selact-ic { width: calc(46px * var(--ui-k)); height: calc(46px * var(--ui-k)); border-radius: 50%; display: grid; place-items: center; background: var(--surface-2); border: 1px solid var(--line); color: var(--text-1); }
.selact-t { font-size: calc(10.5px * var(--ui-k)); font-weight: 700; max-width: calc(78px * var(--ui-k)); overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
.selact.danger { color: var(--err); }
.selact.danger .selact-ic { color: var(--err); border-color: var(--err); }
/* gradasi tepi kanan strip = isyarat masih ada aksi lain (geser) */
.selbar { position: relative; }
/* R106 (permintaan staf: "cardnya di bring to front saja biar gampang"):
   kartu pilih-banyak NAIK DI ATAS pil navigasi — dulu pil (fixed, z 10)
   menutupi strip aksi .selstrip-nya; kini kartu ini menutupi pil selama mode
   pilih aktif (penuh lebar sampai tepi bawah layar, latar solid). */
.selbar { z-index: calc(var(--z-bar) + 1); }
.selbar::after { content: ''; position: absolute; top: 44px; right: 0; bottom: 0; width: 26px; background: linear-gradient(to right, transparent, var(--surface)); pointer-events: none; }

/* Banner pasang PWA — melayang TETAP di atas pil + tombol kamera menonjol */
@media (max-width: 959.98px) {
  .pwabanner { position: fixed; left: 14px; right: 14px; bottom: calc(var(--bnav-h, 62px) + 38px + var(--safe-b)); margin: 0; z-index: var(--z-bar); }
}


/* ============ R116: EDITOR VIDEO DUA JALUR ============
   PC/laptop → OpenReel (/editor/, dist dibangun CI — lihat
   scripts/editor/README.md). HP → Studio video BUILT-IN (R109-R111)
   DIHIDUPKAN KEMBALI sebagai editor mobile ala CapCut — OpenReel rusak
   di layar HP (R115 menggerbangnya PC-saja). Kulit .ve/.ve-* R111
   dipulihkan di bawah ini apa adanya. */
/* ============ R110: STUDIO VIDEO TAMPILAN ALA CAPCUT (layar penuh + linimasa) ============
   ============ R111: CENGKERAMAN CAPCUT PASS 2 — HITAM PEKAT + FILMSTRIP ============
   Kulit editor saja — mesin & kontrak timeline JSON (R109) tidak berubah.
   R111 menambah tanda tangan CapCut yang paling terasa di R110:
   filmstrip bingkai di klip video (.ve-fstrip), tombol putar bulat di
   kolom kiri linimasa (.ve-play), tombol tambah (+) (.ve-add + .ve-quick),
   chip waktu di pratinjau (.ve-time), tombol alat BULAT (.ve-tb-i) dan
   klip teks/takarir jadi PIL ber-ikon. */
.ve { position: fixed; inset: 0; z-index: 70; background: #000; color: #eef0f4; display: flex; flex-direction: column; animation: slFade .15s ease-out; }
.ve .hint { color: #9aa0b4; }
.ve .err-text { color: #ff98a2; }
.ve-top { display: flex; align-items: center; gap: 8px; padding: calc(var(--safe-t) + 8px) 10px 8px; }
.ve-title { flex: 1; min-width: 0; display: flex; flex-direction: column; gap: 2px; }
.ve-title b { display: inline-flex; align-items: center; gap: 6px; font-size: var(--fs-m); }
.ve-title b .idot { color: #8b8fa3; }
.ve-fname { font-size: var(--fs-xs); color: #8b8fa3; white-space: nowrap; overflow: hidden; text-overflow: ellipsis; }
.ve-ib { flex: none; width: 38px; height: 38px; display: inline-flex; align-items: center; justify-content: center; border-radius: 12px; border: 1px solid #26262e; background: #17171d; color: #eef0f4; }
.ve-ib:active { transform: scale(.94); }
.ve-ib[disabled] { opacity: .35; }
.ve-exp { flex: none; display: inline-flex; align-items: center; gap: 6px; min-height: 38px; padding: 0 16px; border-radius: 12px; border: none; background: var(--accent-fill); color: var(--on-accent); font-size: var(--fs-s); font-weight: 800; }
.ve-exp:active { transform: scale(.96); }
.ve-exp[disabled] { opacity: .6; }
.ve-center { flex: 1; display: flex; flex-direction: column; align-items: center; justify-content: center; gap: 10px; padding: 24px; text-align: center; }
.ve-stage { position: relative; flex: 1; min-height: 110px; margin: 0; background: #000; overflow: hidden; display: flex; align-items: center; justify-content: center; } /* R111: pratinjau murni hitam tepi-ke-tepi ala CapCut */
.ve-cv { width: 100%; height: 100%; object-fit: contain; display: block; touch-action: none; }
.ve-hint { position: absolute; left: 50%; bottom: 10px; transform: translateX(-50%); background: rgba(0,0,0,.66); color: #fff; font-size: var(--fs-xs); padding: 6px 12px; border-radius: 999px; pointer-events: none; white-space: nowrap; max-width: 94%; overflow: hidden; text-overflow: ellipsis; }
.ve-time { position: absolute; top: 8px; left: 50%; transform: translateX(-50%); background: rgba(0,0,0,.5); color: #e8ebf2; font-size: 11px; font-weight: 800; letter-spacing: .02em; padding: 3px 11px; border-radius: 999px; font-variant-numeric: tabular-nums; pointer-events: none; z-index: 2; } /* R111: chip waktu ala CapCut di atas pratinjau */
.ve-t { font-size: var(--fs-s); color: #c6cad9; font-variant-numeric: tabular-nums; }
.ve-dim { color: #6d7286; }
.ve-tools { display: flex; gap: 2px; padding: 6px 10px 8px; overflow-x: auto; scrollbar-width: none; }
.ve-tools::-webkit-scrollbar { display: none; }
.ve-tb { flex: none; display: inline-flex; flex-direction: column; align-items: center; gap: 4px; min-width: 64px; padding: 2px 6px; border-radius: 12px; border: none; background: transparent; color: #c6cad9; }
.ve-tb-i { width: 46px; height: 46px; border-radius: 50%; display: grid; place-items: center; background: #17171d; border: 1px solid #26262e; color: #eef0f4; transition: transform .12s ease; } /* R111: tombol alat BULAT ikon di atas + label di bawah ala CapCut */
.ve-tb-t { font-size: 10.5px; font-weight: 700; }
.ve-tb.on .ve-tb-i { background: var(--accent-fill); border-color: transparent; color: var(--on-accent); }
.ve-tb:active .ve-tb-i { transform: scale(.9); }
.ve-insp { margin: 0 10px 6px; border: 1px solid #22222a; background: #0d0d12; border-radius: 12px; padding: 10px; max-height: 30dvh; overflow-y: auto; }
.ve-insp select, .ve-sheet-in select { background: #1b1b22; color: #eef0f4; border: 1px solid #2c2c35; border-radius: 10px; min-height: 36px; padding: 0 8px; font-size: var(--fs-s); }
.ve-insp input[type='range'], .ve-sheet-in input[type='range'] { accent-color: var(--accent-fill); }
.ve-insp input[type='color'] { border: 1px solid #2c2c35; background: #1b1b22; border-radius: 8px; padding: 2px; }
.ve-inp { width: 100%; min-height: 40px; background: #1b1b22; border: 1px solid #2c2c35; color: #eef0f4; border-radius: 10px; padding: 8px 10px; font-size: var(--fs-s); }
.ve-lab2 { display: flex; justify-content: space-between; align-items: center; gap: 8px; font-size: var(--fs-xs); color: #9aa0b4; font-weight: 700; margin: 8px 0 4px; }
.ve-rowi { display: flex; align-items: center; gap: 8px; flex-wrap: wrap; }
.ve-btn { display: inline-flex; align-items: center; gap: 6px; min-height: 36px; padding: 0 14px; border-radius: 10px; border: 1px solid #2c2c35; background: #1b1b22; color: #eef0f4; font-size: var(--fs-s); font-weight: 700; }
.ve-btn:active { transform: scale(.96); }
.ve-btn[disabled] { opacity: .45; }
.ve-btn.pri { background: var(--accent-fill); color: var(--on-accent); border-color: transparent; }
.ve-btn.dng { background: #3a171b; border-color: #5c2229; color: #ff9ba3; }
.ve-list { display: flex; flex-direction: column; gap: 6px; max-height: 200px; overflow-y: auto; }
.ve-mus { display: flex; align-items: center; gap: 8px; text-align: left; padding: 9px 10px; border: 1px solid #2c2c35; border-radius: 10px; background: #17171d; color: #eef0f4; font-size: var(--fs-s); }
.ve-mus:active { background: #20202a; }
.ve-tl { flex: none; border-top: 1px solid #1c1c24; background: #000; padding: 6px 8px calc(8px + var(--safe-b)); display: flex; gap: 6px; }
/* R111: kolom kiri linimasa ala CapCut — tombol PUTAR bulat sejajar jalur video,
   tombol TAMBAH (+) di bawahnya; tinggi slot = tinggi jalurnya (rata). */
.ve-gut { flex: none; width: 48px; display: flex; flex-direction: column; color: #5b6070; }
.ve-gut .sp { display: block; height: 20px; }
.ve-gut .slot { display: flex; align-items: center; justify-content: center; margin-top: 3px; }
.ve-gut .slot.v { height: 48px; }
.ve-gut .slot.t, .ve-gut .slot.c { height: 34px; }
.ve-gut .slot.b { height: 26px; }
.ve-gut .slot.m { height: 32px; }
.ve-play { width: 40px; height: 40px; border-radius: 50%; border: none; background: #fff; color: #101014; display: grid; place-items: center; box-shadow: 0 2px 10px rgba(0,0,0,.5); }
.ve-play:active { transform: scale(.92); }
.ve-add { width: 32px; height: 32px; border-radius: 50%; border: 1px dashed #565b6a; background: #15151b; color: #eef0f4; display: grid; place-items: center; }
.ve-add:active { transform: scale(.92); background: #20202a; }
.ve-scroll { flex: 1; overflow-x: auto; overflow-y: hidden; position: relative; scrollbar-width: none; }
.ve-scroll::-webkit-scrollbar { display: none; }
.ve-cnt { position: relative; }
.ve-ruler { position: relative; height: 20px; touch-action: none; cursor: pointer; }
.ve-tick { position: absolute; top: 0; bottom: 0; width: 1px; background: #2a2a33; }
.ve-tick span { position: absolute; top: 3px; left: 3px; font-size: 10px; line-height: 1; color: #8b8fa3; font-variant-numeric: tabular-nums; white-space: nowrap; }
.ve-row { position: relative; margin-top: 3px; border-radius: 10px; background: #131318; overflow: hidden; }
.ve-row.v { height: 48px; }
.ve-row.t, .ve-row.c { height: 34px; }
.ve-row.b { height: 26px; display: flex; align-items: center; gap: 6px; padding: 0 6px; }
.ve-row.m { height: 32px; }
.ve-ghost { display: block; width: 100%; text-align: center; font-size: 10px; line-height: 1.3; color: #5b6070; padding: 0 6px; }
.ve-bchip { flex: none; display: inline-flex; align-items: center; font-size: 10px; font-weight: 700; color: #e6d7ff; background: #42348a; border: 1px solid #6b56c9; border-radius: 999px; padding: 2px 8px; }
.ve-vdim { position: absolute; top: 0; bottom: 0; background: repeating-linear-gradient(-45deg, #101014 0 6px, #0a0a0e 6px 12px); }
.ve-vclip { position: absolute; top: 0; bottom: 0; display: flex; align-items: center; justify-content: space-between; gap: 2px; padding: 0 4px; background: #141824; border: 1px solid #23293a; border-radius: 10px; overflow: hidden; } /* R111: wadah filmstrip — gelap netral, bukan blok biru polos */
.ve-vclip.sel { outline: 2px solid #fff; outline-offset: -2px; }
.ve-vclip::after { content: ''; position: absolute; inset: 0; z-index: 1; pointer-events: none; background: linear-gradient(90deg, rgba(0,0,0,.45), transparent 14%, transparent 86%, rgba(0,0,0,.45)); } /* pegangan lebih terbaca di atas filmstrip */
.ve-fstrip { position: absolute; top: 0; bottom: 0; z-index: 0; pointer-events: none; } /* R111: filmstrip bingkai ala CapCut — terjangkar ke waktu sumber */
.ve-fstrip img { position: absolute; top: 0; height: 100%; object-fit: cover; pointer-events: none; -webkit-user-drag: none; user-select: none; }
.ve-vt { position: relative; z-index: 2; font-size: 10px; font-weight: 700; color: #dbe6ff; text-shadow: 0 1px 2px rgba(0,0,0,.8); font-variant-numeric: tabular-nums; white-space: nowrap; overflow: hidden; }
.ve-grip { position: relative; z-index: 2; flex: none; width: 22px; height: 32px; display: inline-flex; align-items: center; justify-content: center; border-radius: 9px; background: #fff; color: #1b1b22; border: none; touch-action: none; box-shadow: 0 1px 4px rgba(0,0,0,.55); }
.ve-grip:active { transform: scale(1.08); }
.ve-vclip.sel .ve-grip { animation: vePulse 1s ease-in-out 3; }
@keyframes vePulse { 50% { transform: scale(1.14); } }
.ve-clip { position: absolute; top: 3px; bottom: 3px; border-radius: 999px; touch-action: none; display: flex; align-items: center; overflow: hidden; } /* R111: klip overlay jadi PIL ala CapCut */
.ve-clip .ve-lab { flex: 1; min-width: 0; font-size: 10px; font-weight: 700; padding: 0 6px; white-space: nowrap; overflow: hidden; text-overflow: ellipsis; text-align: center; display: inline-flex; align-items: center; justify-content: center; gap: 4px; }
.ve-clip.tx { background: #7a5a17; color: #ffe9c2; border: 1px solid #a97f2c; }
.ve-clip.tx.sel { border: 2px solid #ffd27d; box-shadow: 0 0 0 2px rgba(255,210,125,.25); }
.ve-clip.cp { background: #1b4a7d; color: #cfe6ff; border: 1px solid #3f74ad; }
.ve-clip.cp.sel { border: 2px solid #8fc4ff; box-shadow: 0 0 0 2px rgba(143,196,255,.25); }
.ve-clip.mu { background: #1d5c3f; color: #c9f4dd; border: 1px solid #35815d; }
.ve-clip.mu.sel { border: 2px solid #7de2b0; }
.ve-e { position: absolute; top: 0; bottom: 0; width: 14px; touch-action: none; z-index: 2; }
.ve-e.l { left: 0; } .ve-e.r { right: 0; }
.ve-e::after { content: ''; position: absolute; top: 20%; bottom: 20%; width: 4px; border-radius: 3px; background: rgba(255,255,255,.8); }
.ve-e.l::after { left: 4px; } .ve-e.r::after { right: 4px; }
.ve-clip.sel .ve-e { background: rgba(255,255,255,.14); }
.ve-ph { position: absolute; top: 0; bottom: 0; width: 2px; margin-left: -1px; background: #ff4d5e; pointer-events: none; z-index: 4; }
.ve-ph i { position: absolute; top: 0; left: 50%; transform: translateX(-50%); width: 18px; height: 13px; border-radius: 6px 6px 3px 3px; background: #ff4d5e; border: 1.5px solid rgba(255,255,255,.95); box-sizing: border-box; box-shadow: 0 1px 6px rgba(255,77,94,.4); } /* R111: pegangan garis tunjuk ala CapCut (persegi merah bingkai putih) */
.ve-quick { position: absolute; inset: 0; z-index: 6; background: rgba(0,0,0,.5); display: flex; align-items: flex-end; } /* R111: lembar Tambah cepat (+) */
.ve-quick-in { width: 100%; background: #121218; border-top: 1px solid #2c2c35; border-radius: 16px 16px 0 0; padding: 14px 14px calc(14px + var(--safe-b)); animation: slSheet .28s cubic-bezier(.2,.9,.25,1); }
.ve-quick-grid { display: grid; grid-template-columns: 1fr 1fr; gap: 8px; }
@media (min-width: 560px) { .ve-quick-grid { grid-template-columns: 1fr 1fr 1fr; } }
.ve-qa { display: flex; flex-direction: column; align-items: flex-start; gap: 2px; padding: 10px; border-radius: 12px; border: 1px solid #2c2c35; background: #17171d; color: #eef0f4; text-align: left; }
.ve-qa:active { transform: scale(.97); background: #20202a; }
.ve-qa b { font-size: var(--fs-s); }
.ve-qa-i { width: 38px; height: 38px; border-radius: 11px; display: grid; place-items: center; background: #23232e; color: #7ee2ac; margin-bottom: 4px; }
.ve-sheet { position: absolute; inset: 0; z-index: 5; background: rgba(0,0,0,.55); display: flex; align-items: flex-end; }
.ve-sheet-in { width: 100%; max-height: 86dvh; overflow-y: auto; background: #121218; border-top: 1px solid #2c2c35; border-radius: 16px 16px 0 0; padding: 14px 14px calc(14px + var(--safe-b)); animation: slSheet .28s cubic-bezier(.2,.9,.25,1); }
.ve-sheet-hd { display: flex; align-items: center; justify-content: space-between; gap: 8px; margin-bottom: 10px; }
.ve-sheet-hd b { display: inline-flex; align-items: center; gap: 6px; font-size: var(--fs-m); }
.ve-tgts { display: grid; grid-template-columns: 1fr; gap: 10px; }
@media (min-width: 720px) { .ve-tgts { grid-template-columns: 1fr 1fr; } }
.ve-tgt { border: 1px solid #2c2c35; border-radius: 12px; padding: 10px; display: flex; flex-direction: column; align-items: flex-start; gap: 8px; }
.ve-tgt b { display: inline-flex; align-items: center; gap: 6px; font-size: var(--fs-s); }
.ve-tgt .ve-btn { align-self: stretch; justify-content: center; }
.ve-nodes { display: flex; flex-wrap: wrap; gap: 6px; width: 100%; }
.ve-node { display: inline-flex; align-items: center; gap: 6px; font-size: var(--fs-xs); border: 1px solid #2c2c35; border-radius: 999px; padding: 4px 10px; color: #9aa0b4; }
.ve-dot { width: 8px; height: 8px; border-radius: 50%; background: #ff4d5e; display: inline-block; }
.ve-node.on { color: #7ee2ac; border-color: #2c6e4e; }
.ve-node.on .ve-dot { background: #3ecf8e; }
.ve-job { border: 1px dashed #2c2c35; border-radius: 10px; padding: 8px; width: 100%; }

/* ============ R116: TAMPILAN PERANGKAT (default galeri = perangkat ini) ============ */
.sc-row { flex-wrap: nowrap; align-items: center; }
.sc-chip { max-width: 70vw; }
.sc-chip svg { flex: none; }

/* ============ R117: PORT OPENREEL — chip kecepatan & preset kualitas Studio ============ */
.ve-spd { display: flex; gap: 6px; flex-wrap: wrap; margin-top: 2px; }
.ve-spd-b { min-width: 44px; min-height: 34px; padding: 0 9px; border-radius: 10px; border: 1px solid #2c2c35; background: #1b1b22; color: #9aa0b4; font-weight: 700; font-size: var(--fs-s); display: inline-flex; align-items: center; justify-content: center; }
.ve-spd-b:active { transform: scale(.95); }
.ve-spd-b.on { background: var(--accent); border-color: var(--accent); color: #fff; }

/* ============ R117: LEMBAR PILIH CARA UNDUH (ZIP vs berkas terpisah tanpa ZIP) ============
   Overlay mandiri (fixed — .ve-sheet milik Studio absolute terhadap induknya). */
.expm { position: fixed; inset: 0; z-index: 64; background: rgba(0,0,0,.5); display: flex; align-items: flex-end; }
.expm .ve-sheet-in { width: 100%; max-height: 86dvh; overflow-y: auto; background: var(--surface); border-top: 1px solid var(--line); border-radius: 16px 16px 0 0; padding: 14px 14px calc(14px + var(--safe-b, 0px)); animation: slSheet .28s cubic-bezier(.2,.9,.25,1); }
.expm .ve-sheet-hd b { color: var(--text-1); }
.expm .ve-ib { background: var(--surface); color: var(--text-1); border-color: var(--line); }
.expm-edu { border: 1px dashed var(--line); background: rgba(127,127,127,.07); border-radius: 12px; padding: 10px 12px; margin: 4px 0 12px; }
.expm-edu > b { display: block; margin-bottom: 6px; color: var(--text-1); }
.expm-edu p { margin: 0 0 6px; font-size: var(--fs-s); color: var(--text-2); line-height: 1.45; }
.expm-edu p:last-child { margin-bottom: 0; }
.expm-btns { display: flex; flex-direction: column; gap: 4px; }
.expm-btns .ve-btn { justify-content: center; width: 100%; background: var(--surface); border: 1px solid var(--line); color: var(--text-1); }
.expm-btns .ve-btn.pri { background: var(--accent); border-color: var(--accent); color: #fff; }
R117EOF
echo "   [OK] src/styles/app.css"

mkdir -p "$(dirname "tests/r110-vedit-timeline.test.ts")"
cat > tests/r110-vedit-timeline.test.ts <<'R117EOF'
// R116 — PULIHAN: uji R110/R111 final; hanya asersi versi diperbarui ke
// paket 2.99.0 / SW v37 / APP 3.08 (R117: port OpenReel ke editor HP).
// R110: UJI STUDIO VIDEO TAMPILAN ALA CAPCUT.
// 1) Geometri linimasa (shared/vedit.ts — MURNI, tanpa DOM): loncatan centang
//    penggaris (veTickStep), tempelan-snap (veSnap), geser/ubah-tepi klip
//    (veMoveClip / veResizeClip) — semua bisa diuji tanpa kanvas.
// 2) Struktur tampilan: komponen memakai linimasa + penggaris + garis tunjuk
//    + pegangan potong; gaya gelap .ve-* ada; galeri tetap membuka Studio;
//    mesin fase 1 (drawVeditFrame, renderVeditOnDevice) & jalur fase 2
//    (enqueueVeditRender, api.veditNodes) TIDAK tersentuh.
// 3) Regresi kontrak: helper baru tidak mengubah validasi timeline v1.
import { describe, expect, it } from 'vitest';
import { readFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import {
  VEDIT_TL_MIN_CLIP, VEDIT_TL_MIN_PXPS, VEDIT_TL_SNAP_PX,
  defaultVeditTimeline, validateVeditTimeline,
  veMoveClip, veResizeClip, veSnap, veTickStep,
} from '../shared/vedit';

const src = (rel: string) => readFileSync(fileURLToPath(new URL(rel, import.meta.url)), 'utf8');

describe('R110 — geometri linimasa (murni, tanpa DOM)', () => {
  it('veTickStep: label penggaris selalu lega (>=56px antar label) di semua skala', () => {
    expect(veTickStep(120)).toBe(0.5); // 60px per label
    expect(veTickStep(60)).toBe(1);   // 60px
    expect(veTickStep(30)).toBe(2);   // 60px
    expect(veTickStep(10)).toBe(10);  // 100px
    expect(veTickStep(1)).toBe(60);   // fallback terjauh
    expect(veTickStep(56 / 15)).toBe(15); // tepat 56px → 15 dtk lolos
  });

  it('veTickStep tak pernah melempar pada masukan liar', () => {
    expect(Number.isFinite(veTickStep(0))).toBe(true);
    expect(Number.isFinite(veTickStep(-5))).toBe(true);
    expect(Number.isFinite(veTickStep(1e9))).toBe(true);
  });

  it('veSnap: menempel ke kandidat terdekat dalam toleransi; di luar toleransi bebas', () => {
    expect(veSnap(4.2, [4, 10], 0.3)).toBe(4);   // 4.2 dekat 4
    expect(veSnap(4.2, [10], 0.3)).toBe(4.2);    // tak ada yang dekat
    expect(veSnap(1.0, [0, 2], 0.05)).toBe(1);   // tak lompat liar
    expect(veSnap(0.02, [0, 5], 0.05)).toBe(0);  // nol ikut menempel (<=)
    expect(veSnap(7.68, [7.5, 8], 0.2)).toBe(7.5); // kandidat TERDEKAT yang menang
  });

  it('veMoveClip: geser menjaga PANJANG, diklem ke [0, max]', () => {
    expect(veMoveClip(2, 5, 1.5, 20)).toEqual({ from: 3.5, to: 6.5 });
    expect(veMoveClip(2, 5, -3, 20)).toEqual({ from: 0, to: 3 });   // mentok kiri
    expect(veMoveClip(2, 5, 100, 20)).toEqual({ from: 17, to: 20 }); // mentok kanan (20-3=17)
    expect(veMoveClip(2, 5, 0.4, 20)).toEqual({ from: 2.4, to: 5.4 });
  });

  it('veMoveClip: klip sepanjang video tidak bisa digeser', () => {
    expect(veMoveClip(0, 30, 5, 30)).toEqual({ from: 0, to: 30 });
    expect(veMoveClip(0, 30, -5, 30)).toEqual({ from: 0, to: 30 });
  });

  it('veResizeClip: tepi satunya diam; panjang minimal dijaga', () => {
    expect(veResizeClip(2, 5, 'l', -10, 20)).toEqual({ from: 0, to: 5 });    // mentok 0
    expect(veResizeClip(2, 5, 'r', 100, 20)).toEqual({ from: 2, to: 20 });   // mentok max
    expect(veResizeClip(2, 5, 'l', 1, 20)).toEqual({ from: 3, to: 5 });
    expect(veResizeClip(2, 5, 'l', 4, 20)).toEqual({ from: 4.7, to: 5 });    // min 0.3 dtk
    expect(veResizeClip(2, 5, 'r', -10, 20)).toEqual({ from: 2, to: 2.3 });  // min 0.3 dtk
  });

  it('konstanta skala & sapuan masuk akal (piksel per detik, px snap, detik min)', () => {
    expect(VEDIT_TL_MIN_PXPS).toBeGreaterThanOrEqual(12); // klip tetap tergenggam jari
    expect(VEDIT_TL_SNAP_PX).toBeGreaterThan(0);
    expect(VEDIT_TL_SNAP_PX).toBeLessThanOrEqual(16);     // snap tak makan setengah layar
    expect(VEDIT_TL_MIN_CLIP).toBeGreaterThan(0);
  });
});

describe('R110 — regresi kontrak timeline v1 (helper baru tak merusak validasi)', () => {
  it('timeline bawaan + hasil geser/resize tetap lolos validasi', () => {
    const tl = defaultVeditTimeline('src-1', 30, 'OCAMI');
    expect(validateVeditTimeline(tl, 30).ok).toBe(true);
    const w = veMoveClip(1, 4, 2, 30);   // geser jadi 3..6
    expect(w).toEqual({ from: 3, to: 6 });
    expect(veSnap(w.from, [0, 30, 1, 4], 0.05)).toBe(3); // bebas — bukan menempel liar
  });
});

describe('R110 — struktur tampilan Studio ala CapCut (berkas)', () => {
  it('VeditStudio: linimasa + penggaris + garis tunjuk + pegangan potong + snap + urungkan', () => {
    const c = src('../src/components/VeditStudio.tsx');
    for (const m of ['ve-ruler', 've-ph', 've-grip', 've-clip', 've-scroll', 've-tools', 've-insp', 've-sheet',
      'pxps', 'veTickStep', 'veSnap', 'veMoveClip', 'veResizeClip', 'pushHist', 'undo', 'Ekspor']) {
      expect(c, `penanda hilang: ${m}`).toContain(m);
    }
  });

  it('mesin fase 1 & jalur fase 2 tetap terpakai (tak tersentuh)', () => {
    const c = src('../src/components/VeditStudio.tsx');
    expect(c).toContain('drawVeditFrame');
    expect(c).toContain("from '../lib/vedit-overlay'");
    expect(c).toContain("from '../lib/vedit-render'");
    expect(c).toContain('renderVeditOnDevice');
    expect(c).toContain('enqueueVeditRender');
    expect(c).toContain('api.veditNodes');
    expect(c).toContain('validateVeditTimeline');
  });

  it('gaya gelap ala CapCut ada di app.css (blok .ve lengkap, .vs- lama habis)', () => {
    const css = src('../src/styles/app.css');
    for (const m of ['.ve {', '.ve-tools', '.ve-ruler', '.ve-clip', '.ve-ph', '.ve-sheet', '.ve-insp', '.ve-grip']) {
      expect(css, `gaya hilang: ${m}`).toContain(m);
    }
    expect(css).not.toContain('.vs-');
  });

  it('galeri tetap membuka Studio (jalur masuk tak berubah)', () => {
    expect(src('../src/screens/GalleryScreen.tsx')).toContain('<VeditStudio');
  });

  it('versi naik (R117: kini 2.99.0 / SW v37 / APP 3.08 — port OpenReel ke editor HP)', () => {
    expect(src('../package.json')).toContain('"version": "2.99.0"');
    expect(src('../public/sw.js')).toContain("const VERSION = 'v37'");
    expect(src('../src/lib/settings.ts')).toContain("APP_VERSION = '3.08'");
  });
});
R117EOF
echo "   [OK] tests/r110-vedit-timeline.test.ts"

mkdir -p "$(dirname "tests/r111-capcutfeel.test.ts")"
cat > tests/r111-capcutfeel.test.ts <<'R117EOF'
// R116 — PULIHAN: uji R110/R111 final; hanya asersi versi diperbarui ke
// paket 2.99.0 / SW v37 / APP 3.08 (R117: port OpenReel ke editor HP).
// R111: UJI CENGKERAMAN CAPCUT PASS 2 (masukan staf: "masih kurang feel
// CapCut-nya — ayo disempurnakan"). Yang diuji:
// 1) Geometri cubit-zoom MURNI (shared/vedit.ts — tanpa DOM): veClampPxps
//    menglem skala linimasa ke [24, 240] px/dtk dan menelan masukan liar.
// 2) Struktur tampilan: FILMSTRIP bingkai di klip video (decoder kedua),
//    tombol putar bulat + tombol tambah (+) di kolom kiri linimasa, lembar
//    Tambah apa?, chip waktu di pratinjau, tombol alat bulat, pendengar
//    sentuh non-pasif untuk cubit-zoom, jangkar titik cubit.
// 3) Mesin & kontrak fase 1/2 TETAP terpakai dan tak tersentuh
//    (drawVeditFrame, renderVeditOnDevice, enqueueVeditRender, galeri).
// 4) Regresi kontrak: helper baru tak mengubah validasi timeline v1.
import { describe, expect, it } from 'vitest';
import { readFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import {
  VEDIT_TL_MAX_PXPS, VEDIT_TL_MIN_PXPS,
  defaultVeditTimeline, validateVeditTimeline, veClampPxps,
} from '../shared/vedit';

const src = (rel: string) => readFileSync(fileURLToPath(new URL(rel, import.meta.url)), 'utf8');

describe('R111 — klem skala cubit-zoom (murni, tanpa DOM)', () => {
  it('veClampPxps: dalam rentang lolos; di luar diklem ke [MIN, MAKS]', () => {
    expect(veClampPxps(60)).toBe(60);                       // bebas — dalam rentang
    expect(veClampPxps(200)).toBe(200);
    expect(veClampPxps(1)).toBe(VEDIT_TL_MIN_PXPS);         // terlalu kecil → MIN
    expect(veClampPxps(100_000)).toBe(VEDIT_TL_MAX_PXPS);   // terlalu besar → MAKS
  });

  it('veClampPxps: masukan liar (NaN / negatif / 0 / persis batas) tak pernah melempar', () => {
    expect(veClampPxps(Number.NaN)).toBe(VEDIT_TL_MIN_PXPS);
    expect(veClampPxps(-5)).toBe(VEDIT_TL_MIN_PXPS);
    expect(veClampPxps(0)).toBe(VEDIT_TL_MIN_PXPS);
    expect(veClampPxps(VEDIT_TL_MIN_PXPS)).toBe(VEDIT_TL_MIN_PXPS);
    expect(veClampPxps(VEDIT_TL_MAX_PXPS)).toBe(VEDIT_TL_MAX_PXPS);
  });

  it('rentang cubit masuk akal: MAKS >= MIN, dan klip 0,3 dtk masih tergenggam (>= 72 px)', () => {
    expect(VEDIT_TL_MAX_PXPS).toBeGreaterThanOrEqual(VEDIT_TL_MIN_PXPS);
    expect(VEDIT_TL_MAX_PXPS).toBeLessThanOrEqual(600);
    expect(0.3 * VEDIT_TL_MAX_PXPS).toBeGreaterThanOrEqual(72); // klip terpendek tetap terlihat
  });
});

describe('R111 — struktur Studio pass 2 (berkas)', () => {
  it('FILMSTRIP ala CapCut di klip video: decoder kedua + strip terjangkar waktu sumber', () => {
    const c = src('../src/components/VeditStudio.tsx');
    expect(c).toContain('ve-fstrip');
    expect(c).toContain("createElement('video')");  // decoder KEDUA — pratinjau tak terganggu
    expect(c).toContain('toDataURL');                // potret bingkai kecil
    expect(c).toContain('-tl.trim.from * pxps');    // strip digeser mengikuti potongan (jangkar waktu)
  });

  it('tombol putar bulat + tombol tambah (+) DI LINIMASA ala CapCut', () => {
    const c = src('../src/components/VeditStudio.tsx');
    expect(c).toContain('ve-play');
    expect(c).toContain('togglePlay');   // tetap satu jalur putar/jeda (Spasi tak berubah)
    expect(c).toContain('ve-add');
    expect(c).toContain('ve-quick');    // lembar "Tambah apa?"
    for (const menu of ['Teks', 'Takarir', 'Musik latar', 'Blur privasi', 'Tanda air']) {
      expect(c, `menu tambah hilang: ${menu}`).toContain(menu);
    }
  });

  it('cubit-zoom linimasa: pendengar sentuh NON-PASIF + jangkar titik cubit', () => {
    const c = src('../src/components/VeditStudio.tsx');
    expect(c).toContain('touchmove');
    expect(c).toContain('passive: false');      // preventDefault cubitan diperbolehkan
    expect(c).toContain('pxpsU');                // skala cubitan staf
    expect(c).toContain('veClampPxps');          // diklem ke rentang aman
    expect(c).toContain('el.scrollLeft = ');     // jangkar: titik cubit tetap di waktu yang sama
  });

  it('dua jari di penggaris = cubit-zoom, BUKAN sapuan ganda', () => {
    const c = src('../src/components/VeditStudio.tsx');
    expect(c).toContain('tlPtrs');
    expect(c).toContain('size > 1');             // jari kedua membatalkan sapuan penggaris
  });

  it('chip waktu di pratinjau + tombol alat BULAT ikon+label', () => {
    const c = src('../src/components/VeditStudio.tsx');
    expect(c).toContain('ve-time');
    expect(c).toContain('ve-tb-i');
    expect(c).toContain('ve-tb-t');
  });

  it('gaya baru ada di app.css (filmstrip, putar, tambah, lembar tambah, chip waktu)', () => {
    const css = src('../src/styles/app.css');
    for (const m of ['.ve-fstrip', '.ve-play', '.ve-add', '.ve-quick-grid', '.ve-time', '.ve-tb-i']) {
      expect(css, `gaya hilang: ${m}`).toContain(m);
    }
  });

  it('mesin fase 1 & jalur fase 2 tetap terpakai (tak tersentuh)', () => {
    const c = src('../src/components/VeditStudio.tsx');
    expect(c).toContain('drawVeditFrame');
    expect(c).toContain("from '../lib/vedit-overlay'");
    expect(c).toContain("from '../lib/vedit-render'");
    expect(c).toContain('renderVeditOnDevice');
    expect(c).toContain('enqueueVeditRender');
    expect(c).toContain('api.veditNodes');
    expect(c).toContain('validateVeditTimeline');
  });

  it('galeri tetap membuka Studio (jalur masuk tak berubah)', () => {
    expect(src('../src/screens/GalleryScreen.tsx')).toContain('<VeditStudio');
  });

  it('regresi kontrak: helper baru tak mengubah timeline v1', () => {
    const tl = defaultVeditTimeline('src-1', 25, 'OCAMI');
    expect(validateVeditTimeline(tl, 25).ok).toBe(true);
    // skala hanyalah urusan tampilan — timeline tak punya field skala
    expect('pxps' in tl).toBe(false);
    expect('scale' in tl).toBe(false);
  });

  it('versi naik: package.json 2.99.0, SW v37, APP_VERSION 3.08', () => {
    expect(src('../package.json')).toContain('"version": "2.99.0"');
    expect(src('../public/sw.js')).toContain("const VERSION = 'v37'");
    expect(src('../src/lib/settings.ts')).toContain("APP_VERSION = '3.08'");
  });
});
R117EOF
echo "   [OK] tests/r111-capcutfeel.test.ts"

mkdir -p "$(dirname "tests/r117-portopenreel.test.ts")"
cat > tests/r117-portopenreel.test.ts <<'R117EOF'
// R117 — UJI PORT FITUR OPENREEL KE EDITOR HP + GALERI TANPA-ZIP + POSISI CEKLIS.
// (1) KONTRAK timeline v1 + medan opsional baru (speed/vol/adjust/bg/fade):
//     data lama TETAP sah (tanpa migrasi), data baru diperiksa bantunya —
//     murni di shared/vedit.ts, bisa diuji tanpa DOM.
// (2) Helper murni port OpenReel: veAdjustCss (color grading lite) dan
//     textBgPad di vedit-overlay; veditOutSec (durasi hasil ÷ kecepatan).
// (3) Unduh banyak TANPA ZIP (photos.ts): uniqueExportName bebas tabrakan;
//     deteksi File System Access; jalur sekuensial + jalur folder.
// (4) Struktur: panel & chip Studio memuat kecepatan/volume/penyesuai warna/
//     preset ekspor; lembar pilih cara unduh galeri berisi EDUKASI izin
//     peramban + dua jalur; ceklis seleksi pindah ke kanan-atas.
import { describe, expect, it } from 'vitest';
import { readFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import {
  VEDIT_SPEEDS, defaultVeditTimeline, validateVeditTimeline, veditOutSec,
} from '../shared/vedit';
import { textBgPad, veAdjustCss, veditFilterSupported } from '../src/lib/vedit-overlay';
import { uniqueExportName } from '../src/lib/photos';

const src = (rel: string) => readFileSync(fileURLToPath(new URL(rel, import.meta.url)), 'utf8');

describe('R117 — kontrak v1 + medan opsional port OpenReel', () => {
  it('timeline lama (tanpa medan baru) tetap lolos validasi — tanpa migrasi', () => {
    const tl = defaultVeditTimeline('src-1', 30, 'OCAMI');
    expect(validateVeditTimeline(tl, 30).ok).toBe(true);
    expect('speed' in tl).toBe(false); // medan baru opsional — bawaan tak menulisnya
    expect(tl.speed).toBeUndefined();
    expect(tl.vol).toBeUndefined();
    expect(tl.adjust).toBeUndefined();
  });

  it('speed sah 0.25..2 lolos; di luar rentang ditolak', () => {
    const tl = defaultVeditTimeline('src-1', 30, 'OCAMI');
    expect(validateVeditTimeline({ ...tl, speed: 0.25 }, 30).ok).toBe(true);
    expect(validateVeditTimeline({ ...tl, speed: 2 }, 30).ok).toBe(true);
    expect(validateVeditTimeline({ ...tl, speed: 3 }, 30).ok).toBe(false);
    expect(validateVeditTimeline({ ...tl, speed: 0 }, 30).ok).toBe(false);
  });

  it('vol 0..1 dan adjust -0.5..0.5 diperiksa bantunya', () => {
    const tl = defaultVeditTimeline('src-1', 30, 'OCAMI');
    expect(validateVeditTimeline({ ...tl, vol: 0 }, 30).ok).toBe(true);
    expect(validateVeditTimeline({ ...tl, vol: 1.5 }, 30).ok).toBe(false);
    expect(validateVeditTimeline({ ...tl, adjust: { bright: 0.5, contrast: -0.5, sat: 0 } }, 30).ok).toBe(true);
    expect(validateVeditTimeline({ ...tl, adjust: { bright: 0.9, contrast: 0, sat: 0 } }, 30).ok).toBe(false);
    expect(validateVeditTimeline({ ...tl, adjust: { bright: 0, contrast: 'x' as unknown as number, sat: 0 } }, 30).ok).toBe(false);
  });

  it('teks: bg #rrggbb opsional sah; bukan hex ditolak', () => {
    const tl = defaultVeditTimeline('src-1', 30, 'OCAMI');
    const t = { ...tl, texts: [{ id: 't1', text: 'Halo', pos: 'bc' as const, size: 0.07, color: '#ffffff', from: 0, to: 5, bg: '#ffcc00' }] };
    expect(validateVeditTimeline(t, 30).ok).toBe(true);
    const bad = { ...tl, texts: [{ id: 't1', text: 'Halo', pos: 'bc' as const, size: 0.07, color: '#ffffff', from: 0, to: 5, bg: 'kuning' }] };
    expect(validateVeditTimeline(bad, 30).ok).toBe(false);
  });

  it('musik: fade opsional boolean — salah jenis ditolak', () => {
    const tl = defaultVeditTimeline('src-1', 30, 'OCAMI');
    const m = { name: 'lagu.mp3', photoId: 'au-1', volume: 0.7, duck: true, fade: true };
    expect(validateVeditTimeline({ ...tl, music: m }, 30).ok).toBe(true);
    const bad = { ...tl, music: { ...m, fade: 'yes' as unknown as boolean } };
    expect(validateVeditTimeline(bad, 30).ok).toBe(false);
  });

  it('veditOutSec: jendela trim ÷ kecepatan; tanpa speed = jendela penuh', () => {
    const tl = defaultVeditTimeline('src-1', 30, 'OCAMI'); // trim 0..30
    expect(veditOutSec(tl)).toBe(30);
    expect(veditOutSec({ ...tl, speed: 2 })).toBe(15);
    expect(veditOutSec({ ...tl, speed: 0.25 })).toBe(120);
    expect(veditOutSec({ ...tl, speed: 0 })).toBe(30); // masukan liar ditelan → 1x
    expect(veditOutSec({ ...tl, speed: Number.NaN })).toBe(30);
  });

  it('VEDIT_SPEEDS: rentang 0.25..2, naik monoton, memuat 1', () => {
    expect(VEDIT_SPEEDS[0]).toBe(0.25);
    expect(VEDIT_SPEEDS[VEDIT_SPEEDS.length - 1]).toBe(2);
    expect(VEDIT_SPEEDS).toContain(1);
    for (let i = 1; i < VEDIT_SPEEDS.length; i++) expect(VEDIT_SPEEDS[i]! > VEDIT_SPEEDS[i - 1]!).toBe(true);
  });
});

describe('R117 — helper murni port OpenReel (vedit-overlay)', () => {
  it('veAdjustCss: kosong/netral → tanpa biaya; tiap sumbu dipetakan 0.5..1.5', () => {
    expect(veAdjustCss(undefined)).toBe('');
    expect(veAdjustCss(null)).toBe('');
    expect(veAdjustCss({ bright: 0, contrast: 0, sat: 0 })).toBe('');
    expect(veAdjustCss({ bright: 0.5, contrast: 0, sat: 0 })).toContain('brightness(1.500)');
    expect(veAdjustCss({ bright: 0, contrast: -0.5, sat: 0 })).toContain('contrast(0.500)');
    expect(veAdjustCss({ bright: 0, contrast: 0, sat: 0.25 })).toContain('saturate(1.250)');
  });

  it('veAdjustCss: masukan liar diklem, tak pernah melempar', () => {
    const a = veAdjustCss({ bright: 99 as unknown as number, contrast: -99 as unknown as number, sat: Number.NaN });
    expect(a).toContain('brightness(1.500)');
    expect(a).toContain('contrast(0.500)');
    expect(a).toContain('saturate(1.000)');
  });

  it('textBgPad: bantalan positif relatif ukuran font', () => {
    const p = textBgPad(50);
    expect(p.px).toBeGreaterThan(0);
    expect(p.py).toBeGreaterThan(0);
    expect(textBgPad(50).px).toBeGreaterThanOrEqual(textBgPad(20).px);
  });

  it('veditFilterSupported: diuji aman tanpa DOM (node → false, bukan lemparan)', () => {
    expect(typeof veditFilterSupported).toBe('function');
    expect(typeof veditFilterSupported()).toBe('boolean'); // tak boleh melempar di node
  });
});

describe('R117 — unduh banyak tanpa ZIP (photos.ts)', () => {
  it('uniqueExportName: nama bebas tabrakan; huruf besar-kecil dianggap sama', () => {
    const used = new Set<string>();
    expect(uniqueExportName(used, 'a.jpg')).toBe('a.jpg');
    expect(uniqueExportName(used, 'a.jpg')).toBe('a_2.jpg');
    expect(uniqueExportName(used, 'A.JPG')).toBe('A_3.JPG');
    expect(uniqueExportName(used, 'b.mp4')).toBe('b.mp4');
    expect(used.size).toBe(4);
  });

  it('uniqueExportName: nama tanpa ekstensi tetap aman', () => {
    const used = new Set<string>(['catatan']);
    expect(uniqueExportName(used, 'catatan')).toBe('catatan_2');
  });

  it('sumber menyediakan dua jalur: folder (File System Access) & unduhan beruntun', () => {
    const c = src('../src/lib/photos.ts');
    expect(c).toContain('showDirectoryPicker');
    expect(c).toContain('exportSelectedFiles');
    expect(c).toContain('pickExportDir');
    expect(c).toContain('bulkSaveSupported');
    expect(c).toContain('createWritable'); // tulis langsung ke folder pilihan
  });
});

describe('R117 — struktur Studio & galeri (berkas)', () => {
  it('VeditStudio: panel klip memuat kecepatan, volume, penyesuai warna, latar teks, fade, preset', () => {
    const c = src('../src/components/VeditStudio.tsx');
    for (const m of ['VEDIT_SPEEDS', 've-spd', 'Kecepatan', 'Volume suara asli', 'Penyesuai warna',
      'Latar teks', 'Tanpa latar', 'Pudarkan musik di awal & akhir', 'EXPORT_PRESETS', 'veditOutSec',
      'playbackRate', 'Hemat 480p', 'Tajam 1080p']) {
      expect(c, `penanda hilang: ${m}`).toContain(m);
    }
  });

  it('mesin render menerapkan speed/pitch/volume/fade/preset — pratinjau & hasil satu jalur', () => {
    const k = src('../src/lib/vedit-client.ts');
    for (const m of ['preservesPitch', 'playbackRate = speed', 'outMaxDim', 'outBps', 'linearRampToValueAtTime']) {
      expect(k, `penanda hilang: ${m}`).toContain(m);
    }
    expect(src('../src/lib/vedit-overlay.ts')).toContain('veAdjustCss');
    expect(src('../src/lib/vedit-render.ts')).toContain('outMaxDim'); // dispatcher meneruskan preset
  });

  it('galeri: lembar pilih cara unduh — edukasi izin peramban + ZIP tetap tersedia', () => {
    const g = src('../src/screens/GalleryScreen.tsx');
    for (const m of ['expPick', 'doExportSelFiles', 'doExportSelZip', 'Berkas terpisah (tanpa ZIP)',
      'Izinkan situs ini mengunduh beberapa berkas', 'Satu berkas ZIP', 'pickExportDir']) {
      expect(g, `penanda hilang: ${m}`).toContain(m);
    }
  });

  it('ceklis seleksi: pindah ke kanan-atas (CSS) & lencana Aa mengalah saat mode pilih', () => {
    const css = src('../src/styles/app.css');
    expect(css).toContain('.selcheck { position: absolute; top: 6px; right: 6px;');
    const g = src('../src/screens/GalleryScreen.tsx');
    expect(g).toContain("{ocr && !selMode && <span className=\"ocrmark\"");
    expect(g).toContain('className={`selcheck'); // ceklis tetap dipakai di sel & detail row
  });

  it('gaya baru ada: chip kecepatan/preset + lembar pilih cara unduh', () => {
    const css = src('../src/styles/app.css');
    for (const m of ['.ve-spd', '.ve-spd-b', '.expm', '.expm-edu', '.expm-btns']) {
      expect(css, `gaya hilang: ${m}`).toContain(m);
    }
  });

  it('versi naik: paket 2.99.0 · APP 3.08 · SW tetap v37', () => {
    expect(src('../package.json')).toContain('"version": "2.99.0"');
    expect(src('../src/lib/settings.ts')).toContain("APP_VERSION = '3.08'");
    expect(src('../public/sw.js')).toContain("const VERSION = 'v37'");
  });
});
R117EOF
echo "   [OK] tests/r117-portopenreel.test.ts"

echo "== 2. tambalan terarah (python; idempoten — melompati yang sudah ditempa) =="
python3 - <<'PYEOF'
import io, sys

def patch(path, pairs):
    s = io.open(path, encoding='utf-8').read()
    changed = False
    for old, new in pairs:
        if old in s:
            s = s.replace(old, new, 1); changed = True
        elif new not in s:
            sys.exit('GAGAL ' + path + ': jangkar tidak ketemu: ' + repr(old[:90]))
    io.open(path, 'w', encoding='utf-8').write(s)
    print('   [OK] ' + path + ('' if changed else ' (sudah ditempa)'))

# --- Naik versi: settings.ts (APP 3.07 -> 3.08) ---
patch('src/lib/settings.ts', [
  ("export const APP_VERSION = '3.07'; // R116:",
   "export const APP_VERSION = '3.08'; // R117: PORT OPENREEL KE EDITOR HP (github.com/Augani/openreel-video) — kecepatan klip 0.25..2x dengan nada terjaga (preservesPitch) + volume suara asli + penyesuai warna cerah/kontras/warna (port color grading) + latar teks (rich text styling) + fade musik + preset ekspor hemat/sedang/tajam (quality presets) + galeri: UNDUH TERPISAH TANPA ZIP (folder pilihan via File System Access / unduhan beruntun + lembar EDUKASI izin peramban sebelum dialog izin muncul) + ceklis seleksi pindah ke POJOK KANAN ATAS (tak lagi menutup ikon video). n 3.07 -> 3.08. // R116:"),
])

# --- Naik versi: package.json (2.98.0 -> 2.99.0) ---
patch('package.json', [
  ('"version": "2.98.0",', '"version": "2.99.0",'),
])

# --- 5 uji lama + r116-editorbridge: naik asersi versi ---
patch('tests/r103-uinav.test.ts', [
  ("  it('naik 2.96 → 2.97 (nav pill + ikon status + kartu rapi) — R112: 3.05; R115: 3.06; R116: 3.07 — Editor PC=OpenReel, HP=Studio built-in, galeri default perangkat ini', () => {\n    expect(APP_VERSION).toBe('3.07');",
   "  it('naik 2.96 → 2.97 (nav pill + ikon status + kartu rapi) — R112: 3.05; R115: 3.06; R116: 3.07; R117: 3.08 — port OpenReel ke editor HP + unduh tanpa ZIP + ceklis kanan-atas', () => {\n    expect(APP_VERSION).toBe('3.08');"),
])
patch('tests/r106-frontlayer.test.ts', [
  ("it('versi naik (R116: kini APP 3.07, paket 2.98.0, service worker v37 — galeri perangkat ini + editor HP + jembatan editor)', () => {\n    expect(APP_VERSION).toBe('3.07');\n    expect(JSON.parse(src('../package.json')).version).toBe('2.98.0');",
   "it('versi naik (R117: kini APP 3.08, paket 2.99.0, service worker v37 — port OpenReel ke editor HP + unduh tanpa ZIP + ceklis kanan-atas)', () => {\n    expect(APP_VERSION).toBe('3.08');\n    expect(JSON.parse(src('../package.json')).version).toBe('2.99.0');"),
])
patch('tests/r107-qlfocus.test.ts', [
  ("it('versi naik (R116: kini APP 3.07, paket 2.98.0, service worker v37 — galeri perangkat ini + editor HP + jembatan editor)', () => {\n    expect(APP_VERSION).toBe('3.07');\n    expect(JSON.parse(src('../package.json')).version).toBe('2.98.0');",
   "it('versi naik (R117: kini APP 3.08, paket 2.99.0, service worker v37 — port OpenReel ke editor HP + unduh tanpa ZIP + ceklis kanan-atas)', () => {\n    expect(APP_VERSION).toBe('3.08');\n    expect(JSON.parse(src('../package.json')).version).toBe('2.99.0');"),
])
patch('tests/r108-closefront.test.ts', [
  ("it('APP 3.07, paket 2.98.0, service worker v37 (R116: galeri perangkat ini + editor HP + jembatan editor)', () => {\n    expect(APP_VERSION).toBe('3.07');\n    expect(JSON.parse(src('../package.json')).version).toBe('2.98.0');",
   "it('APP 3.08, paket 2.99.0, service worker v37 (R117: port OpenReel ke editor HP + unduh tanpa ZIP + ceklis kanan-atas)', () => {\n    expect(APP_VERSION).toBe('3.08');\n    expect(JSON.parse(src('../package.json')).version).toBe('2.99.0');"),
])
patch('tests/r98-lapangan.test.ts', [
  ("R112: 3.05; R115: 3.06; R116: 3.07 — galeri perangkat ini + editor HP)', () => { expect(APP_VERSION).toBe('3.07'); }",
   "R112: 3.05; R115: 3.06; R116: 3.07; R117: 3.08 — port OpenReel + unduh tanpa ZIP)', () => { expect(APP_VERSION).toBe('3.08'); }"),
])
patch('tests/r116-editorbridge.test.ts', [
  ("it('paket 2.98.0 · APP 3.07 · SW tetap v37 (sw.js tak berubah R116)', () => {",
   "it('paket 2.99.0 · APP 3.08 · SW tetap v37 (tak berubah R117)', () => {"),
  ("    expect(read('package.json')).toContain('\"version\": \"2.98.0\"');\n    expect(read('src/lib/settings.ts')).toContain(\"APP_VERSION = '3.07'\");",
   "    expect(read('package.json')).toContain('\"version\": \"2.99.0\"');\n    expect(read('src/lib/settings.ts')).toContain(\"APP_VERSION = '3.08'\");"),
])
print('   [OK] semua tambalan terarah R117 selesai')
PYEOF
[ $? -eq 0 ] || DIE "tambalan terarah gagal — lihat pesan di atas (jangkar berubah?)"

echo "== 3. pintu cepat: asersi isi (semua harus ketemu) =="
grep -q "APP_VERSION = '3.08'" src/lib/settings.ts || DIE "APP_VERSION bukan 3.08"
grep -q '"version": "2.99.0"' package.json || DIE "versi paket bukan 2.99.0"
grep -q 'veditOutSec' shared/vedit.ts || DIE "kontrak: veditOutSec hilang"
grep -q 'Kecepatan harus 0.25..2.' shared/vedit.ts || DIE "kontrak: validasi speed hilang"
grep -q 'VEDIT_SPEEDS' shared/vedit.ts || DIE "kontrak: VEDIT_SPEEDS hilang"
grep -q 'veAdjustCss' src/lib/vedit-overlay.ts || DIE "overlay: penyesuai warna hilang"
grep -q 'preservesPitch' src/lib/vedit-client.ts || DIE "render: pitch terjaga hilang"
grep -q 'playbackRate = speed' src/lib/vedit-client.ts || DIE "render: kecepatan hilang"
grep -q 'outMaxDim' src/lib/vedit-render.ts || DIE "dispatcher: preset tak diteruskan"
grep -q 'VEDIT_SPEEDS' src/components/VeditStudio.tsx || DIE "Studio: chip kecepatan hilang"
grep -q 'Penyesuai warna' src/components/VeditStudio.tsx || DIE "Studio: penyesuai warna hilang"
grep -q 'Latar teks' src/components/VeditStudio.tsx || DIE "Studio: latar teks hilang"
grep -q 'Pudarkan musik di awal' src/components/VeditStudio.tsx || DIE "Studio: fade musik hilang"
grep -q 'EXPORT_PRESETS' src/components/VeditStudio.tsx || DIE "Studio: preset ekspor hilang"
grep -q 'exportSelectedFiles' src/lib/photos.ts || DIE "photos: unduh terpisah hilang"
grep -q 'uniqueExportName' src/lib/photos.ts || DIE "photos: nama unik hilang"
grep -q 'bulkSaveSupported' src/lib/photos.ts || DIE "photos: deteksi folder hilang"
grep -q 'expPick' src/screens/GalleryScreen.tsx || DIE "galeri: lembar pilih cara hilang"
grep -q 'Berkas terpisah (tanpa ZIP)' src/screens/GalleryScreen.tsx || DIE "galeri: tombol terpisah hilang"
grep -q 'Izinkan situs ini mengunduh beberapa berkas' src/screens/GalleryScreen.tsx || DIE "galeri: edukasi izin hilang"
grep -qF '.selcheck { position: absolute; top: 6px; right: 6px;' src/styles/app.css || DIE "css: ceklis belum ke kanan-atas"
grep -q '.ve-spd-b' src/styles/app.css || DIE "css: chip kecepatan hilang"
grep -q '.expm' src/styles/app.css || DIE "css: lembar pilih cara hilang"
echo "   [OK] semua asersi isi lolos"

echo "== 4. uji penuh (suite penuh; dist editor ada di VPS — semua harus hijau) =="
npx vitest run > .r117-uji.log 2>&1
UJI=$?
tail -6 .r117-uji.log
[ $UJI -eq 0 ] || DIE "suite uji merah — lihat .r117-uji.log (jangan deploy)"
echo "   [OK] suite hijau"

echo "== 5. push sumber ke GitHub (sinkron) =="
echo "    (jawab 'y' saat konfirmasi scan rahasia)"
bash up-gh.sh || DIE "push GitHub gagal — cek koneksi lalu ulangi skrip ini (aman diulang)"

echo "== 6. build + deploy =="
npm run deploy || DIE "deploy gagal — cek koneksi ke dash.cloudflare.com lalu ulangi skrip ini (aman diulang)."
echo "   [OK] deploy selesai — paket 2.99.0 · APP 3.08 · SW v37"

echo "== 7. verifikasi produksi (best-effort — propagasi CDN bisa molor ±1 menit) =="
for U in "https://ocami.alfurqon.or.id/" "https://ocami.alfurqon.or.id/editor/" "https://ocami.alfurqon.or.id/sw.js" "https://ocami.alfurqon.or.id/editor/ocami-bridge.js"; do
  KODE="$(curl -s -o /dev/null -w '%{http_code}' --max-time 25 "$U" 2>/dev/null || echo gagal)"
  echo "   [$KODE] $U"
done

echo ""
echo "[SELESAI] R117 terpasang:"
echo "  - STUDIO HP (tombol editor video di kartu Detail / menu konteks) kini:"
echo "    Potong → KECEPATAN 0.25x-2x (nada terjaga), VOLUME suara asli,"
echo "    PENYESUAI WARNA cerah/kontras/warna (peramban tak dukung → disembunyikan"
echo "    jujur); Teks → LATAR TEKS (kotak warna); Musik → FADE awal & akhir;"
echo "    Ekspor → preset HEMAT/SEDANG/TAJAM 480p/720p/1080p + bitrate."
echo "    Semua tersimpan di timeline (opsional, data lama tetap sah) dan ikut"
echo "    dijalur render server fase 2 nanti."
echo "  - GALERI: mode Pilih → Unduh → LEMBAR PILIH CARA:"
echo "    'Berkas terpisah (tanpa ZIP)' (bawaan untuk editor pihak ketiga;"
echo "    Chrome/Edge/Android memilih folder SEKALI; peramban lain mengunduh"
echo "    beruntun + dialog izin peramban; edukasi tampil lebih dulu) atau"
echo "    'Satu berkas ZIP' (jalur lama)."
echo "  - CEKLIS seleksi kini di POJOK KANAN ATAS — ikon ▶ video tidak lagi"
echo "    tertutup."
echo "  - Versi: paket 2.99.0 · APP 3.08 · SW v37 — restart aplikasi 1-2x"
echo "    bila tampilan belum berganti (Ctrl+Shift+R di PC)."
echo "Sisa kerja manual: rm -f .r117-uji.log  (opsional, hanya merapikan)"
