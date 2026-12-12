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
  /** R122 (port OpenReel — "text animations"): animasi MASUK teks/stiker —
   *  pop/naik/samping/fade/ketik/mantul selama 0,5 dtk pertama jendelanya
   *  (ketik: mengetik sepanjang 2 dtk pertama). Opsional — absen = tanpa animasi. */
  anim?: VeditTextAnim;
}

export interface VeditCaption {
  id: string; text: string; from: number; to: number;
  /** R123 (port "karaoke-style subtitles" OpenReel): kata disorot satu-satu
   *  sepanjang jendelanya (yang lampau kuning, yang belum putih pudar).
   *  Opsional — absen = takarir biasa (perilaku lama). Data lama tetap sah. */
  karaoke?: boolean;
}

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
  // ==== R120 — PORT OPENREEL "filters": saringan siap-pakai satu ketukan ====
  /** Saringan tampilan (port "filter presets" OpenReel): B&W / Hangat /
   *  Dingin / Vintage. Opsional — absen = Normal (tanpa saringan). Data lama
   *  tetap sah; berlaku pada BINGKAI VIDEO saja (teks/takarir tetap kontras).
   *  Gabungan dengan `adjust` didukung (keduanya diterapkan berurutan). */
  filter?: VeditFilter;
  // ==== R122 — PORT OPENREEL PASS 4 (semua OPSIONAL; data lama tetap sah) ====
  /** Transisi masuk (port "transitions"): tutupan 0,6 dtk di awal hasil. */
  transIn?: VeditTrans;
  /** Transisi keluar: tutupan 0,6 dtk di akhir hasil. */
  transOut?: VeditTrans;
  /** Efek layar (port "video effects"): 'vignette' = sudut digelapkan lembut. */
  fx?: VeditFx;
  /** Putar video sumber 0/90/180/270° (port "transform: rotation"). */
  rot?: VeditRot;
  /** Balik kiri-kanan (port "transform: flip"). */
  flipH?: boolean;
  /** Balik atas-bawah. */
  flipV?: boolean;
  /** Pudarkan suara asli di awal & akhir hasil (port "volume fade in/out"). */
  volFade?: boolean;
  /** Bentuk overlay (port "shape tools") — opsional; timeline lama tanpa
   *  medan ini tetap sah (diperlakukan sebagai daftar kosong). */
  shapes?: VeditShape[];
  // ==== R123 — PORT OPENREEL PASS 5 (semua OPSIONAL; data lama tetap sah) ====
  /** Zoom video 1..2.5 (port "crop & transform: scale" OpenReel) — video
   *  diperbesar dari tengah, tepi terpotong; overlay tetap menempel di
   *  kanvas (pratinjau & hasil sama). Bawaan 1 = tanpa zoom. */
  zoom?: number;
}

/** Kunci saringan yang sah (data) + labelnya di UI. Murni — dipakai UI, uji,
 *  dan validator; mesin mengubahnya jadi CSS filter via veFilterCss. */
export type VeditFilter = 'bw' | 'hangat' | 'dingin' | 'vintage';
export const VEDIT_FILTERS: readonly { key: VeditFilter; label: string }[] = [
  { key: 'bw', label: 'B&W' },
  { key: 'hangat', label: 'Hangat' },
  { key: 'dingin', label: 'Dingin' },
  { key: 'vintage', label: 'Vintage' },
];

// ==== R122 — PORT OPENREEL PASS 4: ANIMASI TEKS, TRANSISI, EFEK, BENTUK ====
// Masukan pengguna (2026-12-12): "ambil serta kerjakan lagi fitur fitur
// openreel yang masih belum ada di menu ocami video editor" — yang belum
// ada di vedit: animasi teks, transisi, efek layar (vignette), putar/balik,
// fade suara asli, latar hasil, dan bentuk. Semua medan baru OPSIONAL dan
// TANPA migrasi — timeline lama tetap sah (pola R117/R120/R121).

/** Animasi masuk teks/stiker (port "text animations" OpenReel — dipilih yang
 *  paling terasa di CapCut dan aman di kanvas 2D semua peramban; R123 menambah
 *  Elastis & Glitch — OpenReel sendiri menawarkan 20+ varian). */
export type VeditTextAnim = 'pop' | 'naik' | 'samping' | 'fade' | 'ketik' | 'mantul' | 'elastis' | 'glitch';
export const VEDIT_ANIMS: readonly { key: VeditTextAnim; label: string }[] = [
  { key: 'pop', label: 'Pop' },
  { key: 'naik', label: 'Naik' },
  { key: 'samping', label: 'Samping' },
  { key: 'fade', label: 'Fade' },
  { key: 'ketik', label: 'Ketik' },
  { key: 'mantul', label: 'Mantul' },
  { key: 'elastis', label: 'Elastis' },
  { key: 'glitch', label: 'Glitch' },
];
/** Durasi animasi masuk (detik) — seragam untuk semua varian. */
export const VEDIT_ANIM_SEC = 0.5;

/** Keadaan animasi teks pada detik t (absolut sumber). Murni, tanpa DOM.
 *  scale/dx/dy (fraksi tinggi frame)/alpha = transformasi lukisan;
 *  chars = jumlah karakter terlihat (Infinity = tampil penuh — dipakai
 *  animasi "ketik"). Masukan liar ditelan → identitas; tak pernah melempar. */
export interface VeAnimState { scale: number; dx: number; dy: number; alpha: number; chars: number }
const veEaseOutC = (p: number): number => 1 - (1 - p) ** 3;
export function veAnimState(tx: Pick<VeditText, 'text' | 'from' | 'to' | 'anim'>, t: number): VeAnimState {
  const full: VeAnimState = { scale: 1, dx: 0, dy: 0, alpha: 1, chars: Number.POSITIVE_INFINITY };
  const a = tx.anim;
  if (typeof a !== 'string') return full;
  let p = (t - tx.from) / VEDIT_ANIM_SEC;
  if (!Number.isFinite(p)) p = 0; // masukan liar (NaN) ditelan → awal animasi
  p = Math.max(0, Math.min(1, p));
  switch (a) {
    case 'pop': {
      // easeOutBack: 0 → 1, sempat melewati 1 (overshoot) — rasa "pop".
      const c1 = 1.70158, c3 = c1 + 1;
      const e = 1 + c3 * (p - 1) ** 3 + c1 * (p - 1) ** 2;
      return { ...full, scale: Math.max(0.05, e) };
    }
    case 'naik':
      return { ...full, dy: (1 - veEaseOutC(p)) * 0.3 };
    case 'samping':
      return { ...full, dx: (1 - veEaseOutC(p)) * 0.3 };
    case 'fade':
      return { ...full, alpha: veEaseOutC(p) };
    case 'ketik': {
      // mesin ketik: karakter muncul berurut sepanjang 2 dtk pertama klip
      // (atau sepanjang klip bila lebih pendek) — min 1 karakter.
      const len = Math.max(0, Math.floor(String(tx.text ?? '').length));
      const span = Math.max(0.05, Math.min(2, (tx.to ?? tx.from + 2) - tx.from));
      const kt = Math.max(0, Math.min(1, (t - tx.from) / span));
      return { ...full, chars: Math.max(1, Math.ceil(len * kt)) };
    }
    case 'mantul': {
      // easeOutBounce klasik: jatuh dari atas dengan beberapa pantulan.
      const n1 = 7.5625, d1 = 2.75;
      let e: number;
      if (p < 1 / d1) e = n1 * p * p;
      else if (p < 2 / d1) e = n1 * (p - 1.5 / d1) ** 2 + 0.75;
      else if (p < 2.5 / d1) e = n1 * (p - 2.25 / d1) ** 2 + 0.9375;
      else e = n1 * (p - 2.625 / d1) ** 2 + 0.984375;
      return { ...full, dy: -(1 - e) * 0.25 };
    }
    case 'elastis': {
      // R123 (port "elastic" OpenReel): easeOutElastic — membesar melewati 1
      // lalu berosilasi mengecil sebelum diam tepat 1.
      if (p === 0) return { ...full, scale: 0.05 };
      if (p >= 1) return full;
      const c4 = (2 * Math.PI) / 3;
      const e = 2 ** (-10 * p) * Math.sin((p * 10 - 0.75) * c4) + 1;
      return { ...full, scale: Math.max(0.05, e) };
    }
    case 'glitch': {
      // R123 (port "glitch" OpenReel): getar horizontal cepat yang mereda —
      // deterministik dari indeks bingkai (t×40) supaya pratinjau & hasil
      // (yang sama-sama menggambar pada t) identik; penuh di awal, diam di akhir.
      const fade = 1 - p;
      const fi = Math.floor(Math.max(0, t - tx.from) * 40);
      const h = Math.sin(fi * 12.9898 + 78.233) * 43758.5453;
      const j = (h - Math.floor(h)) * 2 - 1; // -1..1 deterministik
      return { ...full, dx: j * 0.035 * fade };
    }
    default:
      return full; // kunci asing → tanpa animasi
  }
}

/** Transisi masuk/keluar klip (port "transitions" OpenReel, versi klip
 *  tunggal: tutupan di AWAL / AKHIR hasil). 'sapu' = bidai penghapus;
 *  R123 menambah 'geser' (sapuan vertikal) & 'lingkar' (iris lingkaran). */
export type VeditTrans = 'gelap' | 'terang' | 'sapu' | 'geser' | 'lingkar';
export const VEDIT_TRANS: readonly { key: VeditTrans; label: string }[] = [
  { key: 'gelap', label: 'Gelap' },
  { key: 'terang', label: 'Terang' },
  { key: 'sapu', label: 'Sapu' },
  { key: 'geser', label: 'Geser' },
  { key: 'lingkar', label: 'Lingkar' },
];
/** Durasi tutupan transisi (detik) — masuk & keluar sama. */
export const VEDIT_TRANS_SEC = 0.6;

/** Kuat tutupan transisi pada detik t (absolut sumber). Murni, tanpa DOM.
 *  kind = null bila tak ada transisi aktif di detik itu; bila jendela masuk
 *  & keluar BERIRISAN (klip < 1,2 dtk) yang KUAT menang — jujur & stabil.
 *  edge memberi tahu arah ('in' membuka, 'out' menutup) — dipakai sapu. */
export function veTransAmount(tl: Pick<VeditTimeline, 'trim' | 'transIn' | 'transOut'>, t: number): { kind: VeditTrans | null; edge: 'in' | 'out' | null; p: number } {
  let kind: VeditTrans | null = null, edge: 'in' | 'out' | null = null, p = 0;
  if (tl.transIn && t < tl.trim.from + VEDIT_TRANS_SEC) {
    const q = 1 - (t - tl.trim.from) / VEDIT_TRANS_SEC; // 1 → 0 (membuka)
    if (q > p) { p = q; kind = tl.transIn; edge = 'in'; }
  }
  if (tl.transOut && t > tl.trim.to - VEDIT_TRANS_SEC) {
    const q = 1 - (tl.trim.to - t) / VEDIT_TRANS_SEC; // 0 → 1 (menutup)
    if (q > p) { p = q; kind = tl.transOut; edge = 'out'; }
  }
  return { kind, edge, p: Math.max(0, Math.min(1, p)) };
}

/** Efek layar (port "video effects" OpenReel — dipilih yang aman kanvas 2D
 *  di semua peramban; vignette = sudut digelapkan lembut). */
export type VeditFx = 'vignette';
export const VEDIT_FX: readonly { key: VeditFx; label: string }[] = [
  { key: 'vignette', label: 'Vignette' },
];

/** Putaran video sumber (port "transform: rotation" OpenReel), derajat searah
 *  jarum jam. Overlay (teks/takarir/bentuk/blur) TETAP tegak — hanya video
 *  yang berputar. */
export type VeditRot = 0 | 90 | 180 | 270;

/** Ukuran kanvas setelah putaran (murni): 90/270 menukar lebar×tinggi. */
export function veRotDims(w: number, h: number, rot?: number): { w: number; h: number } {
  return rot === 90 || rot === 270 ? { w: h, h: w } : { w, h };
}

/** Kurva fade suara (port "volume fade in/out per clip" OpenReel). Murni —
 *  dipakai pratinjau (volume per bingkai) & mesin (ramp linear Web Audio,
 *  bentuknya sama). 0 di kedua ujung, 1 di tengah, linear naik/turun r dtk. */
export function veFadeFactor(outSec: number, pos: number): number {
  const span = typeof outSec === 'number' && Number.isFinite(outSec) && outSec > 0 ? outSec : 1;
  const p = typeof pos === 'number' && Number.isFinite(pos) ? pos : 0;
  const r = Math.max(0.15, Math.min(0.6, span / 4));
  if (p <= 0 || p >= span) return 0;
  if (p < r) return p / r;
  if (p > span - r) return (span - p) / r;
  return 1;
}

/** Bentuk overlay (port "shape tools" OpenReel) — kotak/bulat/panah/bintang
 *  warna polos, berjendela waktu seperti teks. */
export type VeditShapeKind = 'kotak' | 'bulat' | 'panah' | 'bintang';
export const VEDIT_SHAPES: readonly { key: VeditShapeKind; label: string }[] = [
  { key: 'kotak', label: 'Kotak' },
  { key: 'bulat', label: 'Bulat' },
  { key: 'panah', label: 'Panah' },
  { key: 'bintang', label: 'Bintang' },
];
/** Rentang ukuran bentuk (fraksi tinggi frame). */
export const VEDIT_SHAPE_SIZE_MIN = 0.05;
export const VEDIT_SHAPE_SIZE_MAX = 0.45;
export interface VeditShape {
  id: string;
  kind: VeditShapeKind;
  pos: VeditTextPos;
  size: number;
  color: string; // #rrggbb
  from: number; to: number; // detik absolut sumber
}

// ==== R123 — PORT OPENREEL PASS 5: SRT, KARAOKE, ZOOM =========================
// Masukan pengguna (2026-12-12): "pelajari dan ambil lagi fiturnya... agar
// lebih mirip lagi dengan openreel" — yang belum ada di vedit: impor SRT,
// takarir karaoke (kata-demi-kata), zoom video, latar gradasi, animasi
// elastis/glitch, transisi geser/lingkar, simpan/buka proyek, tombol ulangi.
// Semua medan baru OPSIONAL dan TANPA migrasi — timeline lama tetap sah.

/** Impor SRT (port "subtitle support: SRT import" OpenReel) — MURNI tanpa
 *  DOM. Menerima format SubRip umum: indeks bebas, "HH:MM:SS,mmm --> ..."
 *  (koma ATAU titik desimal), CRLF/BOM/berkas campuran tak masalah. Hasil:
 *  daftar draf {text, from, to} DETIK ABSOLUT sumber, diklem ke durasi,
 *  jendela minimal 0,3 dtk, teks kosong dibuang, maks 40 butir (sisa
 *  diabaikan jujur — pagar overlay 16 tetap dipegang pemanggilnya).
 *  Masukan sampah → daftar kosong; TIDAK PERNAH melempar. */
export function parseSrt(raw: unknown, dur?: number | null): { text: string; from: number; to: number }[] {
  const out: { text: string; from: number; to: number }[] = [];
  if (typeof raw !== 'string' || !raw.trim()) return out;
  const maxSec = typeof dur === 'number' && Number.isFinite(dur) && dur > 0 ? dur : Number.POSITIVE_INFINITY;
  const stamp = (s: string): number | null => {
    const m = /^\s*(\d{1,2}):(\d{1,2}):(\d{1,2})[,.](\d{1,3})\s*$/.exec(s);
    if (!m) return null;
    const sec = (+m[1]!) * 3600 + (+m[2]!) * 60 + (+m[3]!) + (+m[4]!.padEnd(3, '0')) / 1000;
    return Number.isFinite(sec) && sec >= 0 ? sec : null;
  };
  // pisah jadi blok (baris kosong pemisah); baris pertama blok boleh indeks.
  const blocks = raw.replace(/^\uFEFF/, '').split(/\r?\n\s*\r?\n/);
  for (const b of blocks) {
    const lines = b.split(/\r?\n/).filter((l) => l.trim().length > 0);
    if (!lines.length) continue;
    let i = /^\d+\s*$/.test(lines[0]!) ? 1 : 0;
    const arrow = lines[i] ?? '';
    const mm = /^\s*(.+?)\s*-->\s*(.+?)\s*$/.exec(arrow);
    if (!mm) continue; // blok tanpa jeda waktu → bukan SRT, lewati
    const a = stamp(mm[1]!), z = stamp(mm[2]!);
    if (a == null || z == null) continue;
    const text = lines.slice(i + 1).join(' ').replace(/<[^>]+>/g, '').trim().slice(0, VEDIT_TEXT_MAX);
    if (!text) continue;
    const from = Math.max(0, a);
    // jendela sangat pendek DIPANJANGKAN ke 0,3 dtk (minimal terbaca), bukan
    // dibuang — teksnya tetap bernilai, staf bisa menggeser waktunya nanti.
    const to = Math.min(maxSec, Math.max(from + 0.3, z));
    out.push({ text, from, to });
    if (out.length >= 40) break;
  }
  return out;
}

/** Progres karaoke takarir (port "karaoke-style subtitles" OpenReel) — murni.
 *  Mengembalikan INDEKS kata yang sedang disorot (0..n-1; n = jumlah kata),
 *  atau -1 bila bukan karaoke / di luar jendela / masukan liar. Kata ke-0
 *  mulai di `from`; kata terakhir menyala sampai detik terakhir. Tidak melempar. */
export function veKaraokeWord(cp: Pick<VeditCaption, 'text' | 'from' | 'to' | 'karaoke'>, t: number): number {
  if (cp.karaoke !== true) return -1;
  const from = typeof cp.from === 'number' && Number.isFinite(cp.from) ? cp.from : 0;
  const to = typeof cp.to === 'number' && Number.isFinite(cp.to) ? cp.to : from + 1;
  if (to <= from || !(t >= from) || !(t < to)) return -1; // NaN juga tertangkap
  const n = veKaraokeCount(cp.text ?? '');
  const idx = Math.floor(((t - from) / (to - from)) * n);
  return Math.max(0, Math.min(n - 1, idx));
}

/** Jumlah "kata" karaoke — spasi memisah; string aneh tetap 1 kata (aman). */
export function veKaraokeCount(text: string): number {
  const n = String(text ?? '').trim().split(/\s+/).filter(Boolean).length;
  return Math.max(1, n);
}

// ==== R121 — SEMPURNAKAN EDITOR PASS 3: STIKER EMOJI (port OpenReel) ====
// "Stickers" OpenReel/CapCut dipindah ke model teks: stiker = overlay teks
// yang isinya EMOJI SAJA (bisa lebih dari satu). Mesin mengenalinya lewat
// isEmojiOnly() lalu melukisnya TANPA garis luar & tanpa kotak latar —
// glif emoji sudah berwarna sendiri, outline hanya membuatnya kotor.

/** Rentang ukuran teks/stiker (fraksi tinggi frame). Naik 0.14 → 0.20
 *  (R121) supaya stiker bisa BESAR; melonggarkan — data lama tetap sah. */
export const VEDIT_TEXT_SIZE_MIN = 0.03;
export const VEDIT_TEXT_SIZE_MAX = 0.20;

/** Daftar stiker yang ditawarkan di UI (sekolah Islam — netral & gembira).
 *  Murni data; tiap butir WAJIB lolos isEmojiOnly (dijaga uji R121). */
export const VEDIT_STICKERS: readonly string[] = [
  '⭐', '❤️', '🎉', '🎓', '📚', '🎈', '🌟', '👏',
  '🥇', '🎵', '🕌', '🌙', '✨', '🎁', '🏆', '💐',
  '🎂', '🚌', '☀️', '🌈', '😀', '🤩', '👍', '🔔',
];

/** Apakah string ini STIKER murni (emoji saja, boleh gabungan)? Murni.
 *  Menerima rangkaian ZWJ, variasi FE0F, dan pengunci keycap 20E3; menolak
 *  campuran huruf/angka dan string kosong. Tidak pernah melempar. */
export function isEmojiOnly(s: string): boolean {
  if (typeof s !== 'string' || !s.length || s.length > 12) return false;
  if (!/^(?:\p{Extended_Pictographic}|\u200D|\uFE0F|\u20E3)+$/u.test(s)) return false;
  return /\p{Extended_Pictographic}/u.test(s);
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
  const shapes = tl.shapes === undefined ? [] : tl.shapes; // R122: opsional — absen = kosong
  if (!texts || !captions || !blurs) return { ok: false, error: 'Daftar overlay tidak valid.' };
  if (!Array.isArray(shapes)) return { ok: false, error: 'Daftar bentuk tidak valid.' };
  const total = texts.length + captions.length + blurs.length + shapes.length;
  if (total > VEDIT_MAX_OVERLAYS) return { ok: false, error: `Terlalu banyak overlay (maks ${VEDIT_MAX_OVERLAYS} gabungan).` };

  for (const t of texts as Record<string, unknown>[]) {
    if (!idOk(t.id)) return { ok: false, error: 'ID teks tidak valid.' };
    if (typeof t.text !== 'string' || !t.text.trim() || t.text.length > VEDIT_TEXT_MAX)
      return { ok: false, error: `Teks harus 1-${VEDIT_TEXT_MAX} karakter.` };
    if (!isFin(t.size) || t.size < VEDIT_TEXT_SIZE_MIN || t.size > VEDIT_TEXT_SIZE_MAX) return { ok: false, error: 'Ukuran teks di luar rentang aman.' };
    if (typeof t.pos !== 'string' || !(VEDIT_TEXT_POS as readonly string[]).includes(t.pos))
      return { ok: false, error: 'Posisi teks tidak dikenal.' };
    if (typeof t.color !== 'string' || !isHex(t.color)) return { ok: false, error: 'Warna teks harus #rrggbb.' };
    if (t.bg !== undefined && (typeof t.bg !== 'string' || !isHex(t.bg))) return { ok: false, error: 'Warna latar teks harus #rrggbb.' };
    if (t.anim !== undefined && !(VEDIT_ANIMS.some((a) => a.key === t.anim))) return { ok: false, error: 'Animasi teks tidak dikenal.' };
    if (!isFin(t.from) || !isFin(t.to) || t.to <= t.from) return { ok: false, error: 'Jendela waktu teks tidak valid.' };
  }
  for (const c of captions as Record<string, unknown>[]) {
    if (!idOk(c.id)) return { ok: false, error: 'ID takarir tidak valid.' };
    if (typeof c.text !== 'string' || !c.text.trim() || c.text.length > VEDIT_TEXT_MAX)
      return { ok: false, error: `Takarir harus 1-${VEDIT_TEXT_MAX} karakter.` };
    if (!isFin(c.from) || !isFin(c.to) || c.to <= c.from) return { ok: false, error: 'Jendela waktu takarir tidak valid.' };
    // R123: karaoke opsional — hanya diperiksa JIKA ada (data lama tetap sah)
    if (c.karaoke !== undefined && typeof c.karaoke !== 'boolean')
      return { ok: false, error: 'Karaoke takarir harus nyala/mati.' };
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
  // ---- R122: bentuk (port "shape tools") — opsional, diperiksa bila ada ----
  for (const sh of shapes as Record<string, unknown>[]) {
    if (!idOk(sh.id)) return { ok: false, error: 'ID bentuk tidak valid.' };
    if (typeof sh.kind !== 'string' || !VEDIT_SHAPES.some((s) => s.key === sh.kind)) return { ok: false, error: 'Jenis bentuk tidak dikenal.' };
    if (typeof sh.pos !== 'string' || !(VEDIT_TEXT_POS as readonly string[]).includes(sh.pos)) return { ok: false, error: 'Posisi bentuk tidak dikenal.' };
    if (!isFin(sh.size) || sh.size < VEDIT_SHAPE_SIZE_MIN || sh.size > VEDIT_SHAPE_SIZE_MAX) return { ok: false, error: 'Ukuran bentuk di luar rentang aman.' };
    if (typeof sh.color !== 'string' || !isHex(sh.color)) return { ok: false, error: 'Warna bentuk harus #rrggbb.' };
    if (!isFin(sh.from) || !isFin(sh.to) || sh.to <= sh.from) return { ok: false, error: 'Jendela waktu bentuk tidak valid.' };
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
  // ---- R120: saringan port OpenReel — kunci harus salah satu VEDIT_FILTERS ----
  if (tl.filter !== undefined && !VEDIT_FILTERS.some((f) => f.key === tl.filter))
    return { ok: false, error: 'Saringan tidak dikenal.' };
  // ---- R122: port OpenReel pass 4 — opsional, diperiksa bila ada ----
  if (tl.transIn !== undefined && !VEDIT_TRANS.some((x) => x.key === tl.transIn))
    return { ok: false, error: 'Transisi masuk tidak dikenal.' };
  if (tl.transOut !== undefined && !VEDIT_TRANS.some((x) => x.key === tl.transOut))
    return { ok: false, error: 'Transisi keluar tidak dikenal.' };
  if (tl.fx !== undefined && !VEDIT_FX.some((x) => x.key === tl.fx))
    return { ok: false, error: 'Efek layar tidak dikenal.' };
  if (tl.rot !== undefined && ![0, 90, 180, 270].includes(tl.rot as number))
    return { ok: false, error: 'Putaran harus 0/90/180/270 derajat.' };
  if (tl.flipH !== undefined && typeof tl.flipH !== 'boolean') return { ok: false, error: 'Balik samping harus nyala/mati.' };
  if (tl.flipV !== undefined && typeof tl.flipV !== 'boolean') return { ok: false, error: 'Balik atas-bawah harus nyala/mati.' };
  if (tl.volFade !== undefined && typeof tl.volFade !== 'boolean') return { ok: false, error: 'Fade suara harus nyala/mati.' };
  // ---- R123: port OpenReel pass 5 — opsional, diperiksa bila ada ----
  if (tl.zoom !== undefined && (!isFin(tl.zoom) || tl.zoom < 1 || tl.zoom > 2.5))
    return { ok: false, error: 'Zoom harus 1..2.5.' };
  if (typeof tl.watermark !== 'boolean') return { ok: false, error: 'Tanda air harus nyala/mati.' };
  if (typeof tl.watermarkText !== 'string' || tl.watermarkText.length > 60)
    return { ok: false, error: 'Teks tanda air maks 60 karakter.' };
  return { ok: true, duration: to - from };
}

/** Overlay yang AKTIF pada detik t (absolut sumber). Jendela [from, to).
 *  R122: bentuk ikut dikembalikan (timeline lama tanpa medan shapes → kosong). */
export function overlaysAt(tl: VeditTimeline, t: number): { texts: VeditText[]; captions: VeditCaption[]; shapes: VeditShape[] } {
  const win = (a: { from: number; to: number }): boolean => t >= a.from && t < a.to;
  return { texts: tl.texts.filter(win), captions: tl.captions.filter(win), shapes: (tl.shapes ?? []).filter(win) };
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
