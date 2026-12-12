#!/usr/bin/env bash
# =============================================================================
# R123 — EDITOR VIDEO PASS 5: PORT OPENREEL LAGI + PERINGKAS UI
#
# Permintaan pengguna 2026-12-12 (kata kunci dipertahankan):
#   "mendalami dan menelusuri dan meneliti lagi repo github openreel, pelajari
#    dan ambil lagi fiturnya dan tambah lagi fitur video editornya dan kamu
#    peringkas lagi UI nya. tanpa mengurangi fitur saat ini agar lebih mirip
#    lagi dengan openreel fitur video editor kita."
# → Delve lagi repo Augani/openreel-video, ambil fitur yang BELUM ada di vedit.
#   Delapan port + peringkas UI; kontrak inti timeline JSON v1 TETAP (semua
#   medan baru opsional — data lama sah tanpa migrasi, mesin fase 2 tak
#   tersentuh karena validator bersama):
#
# PORT (semua dalam skrip ini):
#   (A) TAKARIR KARAOKE (port "karaoke-style subtitles: word-by-word
#       highlighting"): kata disorot satu-satu sepanjang jendelanya — yang
#       sudah "dinyanyikan" KUNING, yang belum putih pudar; pemenggalan 2
#       baris tetap (captionLayout). Chip "Gaya takarir" di panel sunting
#       takarir; pratinjau & hasil sama (veKaraokeWord murni).
#   (B) IMPOR SRT (port "subtitle support: SRT import"): alat Takarir kini
#       membuka PANEL — "Takarir baru" (perilaku lama, sekali ketuk) + TEMPEL
#       SRT untuk membuat banyak takarir sekaligus lengkap jendela waktunya
#       (parseSrt murni: koma/titik desimal, CRLF/BOM, tag dibuang, klem
#       durasi, jendela sekejap dipanjangkan 0,3 dtk, maks 40, pagar 16
#       overlay dipegang di UI).
#   (C) SIMPAN/BUKA PROYEK (port "project sharing: export/import project
#       files"): lembar Ekspor dapat mengunduh berkas .ocami _proyek.json
#       (app:ocami-vedit, photoId, timeline) dan membukanya lagi DI VIDEO
#       YANG SAMA (photoId diperiksa, timeline divalidasi penuh).
#   (D) ZOOM VIDEO (port "crop & transform: scale"): 1× / 1,25× / 1,5× / 2×
#       di tab Klip — video diperbesar dari tengah, tepi terpotong, overlay
#       tetap menempel kanvas; pratinjau WYSIWYG; lencana "1,5×" di panggung.
#   (E) ANIMASI TEKS +2 (port "20+ text animations: elastic, glitch"):
#       Elastis (easeOutElastic, menembus 1 lalu tenang) & Glitch (getar
#       horizontal deterministik per t — pratinjau & hasil identik, 0,5 dtk).
#   (F) TRANSISI +2 (port "transitions: slide"): Geser (bidai vertikal) &
#       Lingkar (iris lingkaran evenodd — lubang mengecil/membesar).
#   (G) LATAR GRADASI (port "background generator: gradients"): dua kunci
#       gradasi (Biru #0b2545→#8ecae6, Senja #ff9e00→#ff5d8f) di lembar
#       Ekspor — mengisi bar letterbox saat rasio 1:1/9:16 (veBgFill).
#   (H) TOMBOL ULANGI (port "unlimited undo/redo"): tumpukan redo (maks 40)
#       di kepala, sebelah Urungkan; suntingan baru membatalkan cabang.
#
# PERINGKAS UI (tanpa mengurangi fitur — hanya kelompok & teks):
#   * Panel klip video dipecah jadi TAB ala CapCut: Klip (potongan/kecepatan/
#     zoom/volume+fade/putar&balik) · Warna (saringan+penyesuai) · Efek
#     (transisi masuk/keluar + efek layar). Semua kontrol LAMA tetap ada —
#     tinggal tidak lagi satu kolom panjang menggulir.
#   * Teks menu & petunjuk diringkas (InfoDot, petunjuk stiker/bentuk/lembar
#     Tambah, petunjuk potongan); alat Takarir dibuka-panel (menambah tetap
#     sekali ketuk dari lembar Tambah +).
#
# Versi: paket 3.0.4 -> 3.0.5 · APP 3.13 -> 3.14 · SW tetap v37 (tak berubah).
# Uji: BARU tests/r123-openreel5.test.ts (20) — parseSrt (5 blok skenario),
#      karaoke (3), anim elastis/glitch (3), validasi medan baru (4), struktur
#      mesin/UI/CSS (4), regresi (1). 14 uji lama naik asersi versi (r98,
#      r103, r106, r107, r108, r110, r111, r116, r117, r118, r119, r120,
#      r121, r122) + uji r122 memperbarui daftar anim (6->8) & trans (3->5).
#
# SYARAT: R122 sudah jalan (bash r122.sh). Pagar langkah 0 memeriksa.
#         Idempoten: boleh dijalankan ulang kapan saja.
# GATE: asersi isi + suite uji penuh merah -> push/deploy DIBATALKAN.
# =============================================================================
set -u
cd /opt/fcam-rebuilt 2>/dev/null || cd "$(dirname "$0")" 2>/dev/null || exit 1

DIE(){ echo "   [STOP] $1 — deploy DIBATALKAN"; exit 1; }

echo "== 0. pagar: R122 harus sudah jalan =="
[ -f src/lib/photos.ts ] || DIE "sumber tak dikenali"
grep -q 'export const VEDIT_STICKERS' shared/vedit.ts || DIE "R121 (stiker) tiada."
grep -qF 'case '"'"'mantul'"'"':' shared/vedit.ts || DIE "R122 (animasi teks) tiada — jalankan dulu r122.sh."
grep -qF 'drawVeditShape' src/lib/vedit-overlay.ts || DIE "R122 (bentuk) tiada — jalankan dulu: bash r122.sh, tunggu selesai, lalu ulangi."
grep -qF 'const addShape = (kind: VeditShapeKind)' src/components/VeditStudio.tsx || DIE "R122 (panel bentuk) tiada — jalankan dulu r122.sh."
grep -q "APP_VERSION = '3.13'\|APP_VERSION = '3.14'" src/lib/settings.ts || DIE "APP_VERSION tak dikenal (harusnya 3.13 pra-R123)."
grep -q '"version": "3.0.4"\|"version": "3.0.5"' package.json || DIE "Versi paket tak dikenal (harusnya 3.0.4 pra-R123)."
grep -q "const VERSION = 'v37'" public/sw.js || DIE "SW bukan v37."
echo "   [OK] pra-syarat R122 terpasang"

echo "== 1. tulis ulang 5 berkas yang berubah (isi penuh — idempoten) =="

mkdir -p "$(dirname shared/vedit.ts)"
cat > shared/vedit.ts <<'R123EOF'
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
R123EOF
echo "   [OK] shared/vedit.ts"

mkdir -p "$(dirname src/lib/vedit-overlay.ts)"
cat > src/lib/vedit-overlay.ts <<'R123EOF'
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
  captionAt, isEmojiOnly, overlaysAt, veAnimState, veKaraokeWord, veTransAmount,
  type VeditBlur, type VeditCaption, type VeditShape, type VeditText,
  type VeditTimeline, VEDIT_BLUR_MAX, type VeditTrans,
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

// ==== R120 — PORT OPENREEL "filter presets": saringan siap-pakai ============
// OpenReel menawarkan saringan sekali ketukan (B&W, hangat, dingin, vintage);
// dipindah ke model kita sebagai MEDAN OPSIONAL `tl.filter` + fungsi murni
// ini. Pratinjau & hasil IDENTIK karena keduanya lewat drawVeditFrame.
// Fungsi dipilih dari yang didukung kanvas 2D di SEMUA peramban modern
// (grayscale/sepia/saturate/contrast/brightness); hue-rotate sengaja
// dihindari demi konsistensi lintas mesin.

/** CSS filter canvas dari saringan (murni). '' = tanpa saringan (Normal).
 *  Kunci tak dikenal ditelan jadi '' — tak pernah melempar. */
export function veFilterCss(filter?: string | null): string {
  switch (filter) {
    case 'bw': return 'grayscale(1) contrast(1.06)';
    case 'hangat': return 'sepia(.26) saturate(1.16) brightness(1.04)';
    case 'dingin': return 'saturate(.92) brightness(1.05) contrast(1.04)';
    case 'vintage': return 'sepia(.4) saturate(.85) contrast(.95) brightness(1.06)';
    default: return '';
  }
}

/** Gabungan saringan + penyesuai jadi SATU string ctx.filter (murni).
 *  Keduanya opsional; hasil '' bila tak ada satu pun → tanpa biaya mesin. */
export function veFrameFx(tl: { filter?: string | null; adjust?: { bright: number; contrast: number; sat: number } | null }): string {
  return [veFilterCss(tl.filter), veAdjustCss(tl.adjust)].filter(Boolean).join(' ');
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

// ==== R122 — PORT OPENREEL PASS 4: lukis animasi/transisi/efek/bentuk/putar ====

/** Satu BENTUK overlay (port "shape tools" OpenReel) — kotak/bulat/panah/
 *  bintang polos pada jangkar 9 posisi (sama dengan teks). Murni kanvas —
 *  dipakai pratinjau & render (identik). */
export function drawVeditShape(ctx: CanvasRenderingContext2D, sh: VeditShape, dims: VeditDims): void {
  const a = textAnchor(sh.pos);
  const cx = dims.w * a.ax + dims.w * a.dx;
  const cy = dims.h * a.ay + dims.h * a.dy;
  const h = Math.max(4, (typeof sh.size === 'number' && Number.isFinite(sh.size) ? sh.size : 0.2) * dims.h);
  ctx.save();
  ctx.fillStyle = /^#[0-9a-fA-F]{6}$/.test(sh.color) ? sh.color : '#ffd43b';
  if (sh.kind === 'kotak') {
    const r = Math.round(h * 0.18);
    ctx.beginPath();
    ctx.roundRect ? ctx.roundRect(cx - h / 2, cy - h / 2, h, h, r) : ctx.rect(cx - h / 2, cy - h / 2, h, h);
    ctx.fill();
  } else if (sh.kind === 'bulat') {
    ctx.beginPath();
    ctx.ellipse(cx, cy, h / 2, h / 2, 0, 0, Math.PI * 2);
    ctx.fill();
  } else if (sh.kind === 'panah') {
    // panah menunjuk ke kanan — badan + kepala segitiga (lebar total ≈ 1,7×h)
    const L = h * 1.7, b = h * 0.42;
    ctx.beginPath();
    ctx.moveTo(cx - L / 2, cy - b / 2);
    ctx.lineTo(cx + L / 2 - h * 0.55, cy - b / 2);
    ctx.lineTo(cx + L / 2 - h * 0.55, cy - h / 2);
    ctx.lineTo(cx + L / 2, cy);
    ctx.lineTo(cx + L / 2 - h * 0.55, cy + h / 2);
    ctx.lineTo(cx + L / 2 - h * 0.55, cy + b / 2);
    ctx.lineTo(cx - L / 2, cy + b / 2);
    ctx.closePath();
    ctx.fill();
  } else { // bintang — 5 ujung, rasio dalam 0.42
    ctx.beginPath();
    for (let i = 0; i < 10; i++) {
      const ang = -Math.PI / 2 + (i * Math.PI) / 5;
      const rr = i % 2 === 0 ? h / 2 : h / 2 * 0.42;
      const px = cx + Math.cos(ang) * rr, py = cy + Math.sin(ang) * rr;
      if (i === 0) ctx.moveTo(px, py); else ctx.lineTo(px, py);
    }
    ctx.closePath();
    ctx.fill();
  }
  ctx.restore();
}

/** Tutupan TRANSISI masuk/keluar (port "transitions" OpenReel) — digambar
 *  PALING AKHIR di atas semua lapisan (pola CapCut: dip-to-black/white &
 *  wipe menutup seluruh komposit). 'gelap'/'terang' = alfa penuh bidang;
 *  'sapu' = bidai penghapus (masuk: terbuka dari kiri; keluar: menutup dari kiri);
 *  R123: 'geser' = bidai vertikal (masuk: menyusut ke bawah; keluar: menutup dari atas);
 *  'lingkar' = iris lingkaran di tengah (evenodd — lubang mengecil/membesar). */
export function drawTransCover(ctx: CanvasRenderingContext2D, dims: VeditDims, tr: { kind: VeditTrans | null; edge: 'in' | 'out' | null; p: number }): void {
  if (!tr.kind || !(tr.p > 0)) return;
  const p = Math.max(0, Math.min(1, tr.p));
  if (tr.kind === 'sapu') {
    const x0 = tr.edge === 'out' ? 0 : (1 - p) * dims.w;
    ctx.fillStyle = '#000';
    ctx.fillRect(x0, 0, p * dims.w, dims.h);
  } else if (tr.kind === 'geser') {
    // R123: sapuan VERTIKAL — beda rasa dari 'sapu' yang mendatar.
    const h = p * dims.h;
    const y0 = tr.edge === 'out' ? 0 : dims.h - h;
    ctx.fillStyle = '#000';
    ctx.fillRect(0, y0, dims.w, h);
  } else if (tr.kind === 'lingkar') {
    // R123: iris lingkaran — lubang (1-p)·R di tengah; penuh tertutup di p=1.
    const R = Math.hypot(dims.w, dims.h) / 2;
    const r = (1 - p) * R;
    ctx.fillStyle = '#000';
    ctx.beginPath();
    ctx.rect(0, 0, dims.w, dims.h);
    if (r > 0.5) ctx.arc(dims.w / 2, dims.h / 2, r, 0, Math.PI * 2, true);
    ctx.fill('evenodd');
  } else {
    ctx.fillStyle = tr.kind === 'gelap' ? `rgba(0,0,0,${p.toFixed(4)})` : `rgba(255,255,255,${p.toFixed(4)})`;
    ctx.fillRect(0, 0, dims.w, dims.h);
  }
}

// ==== R123 — PORT OPENREEL PASS 5: LATAR GRADASI + ZOOM + KARAOKE ============

/** Latar gradasi (port "background generator: gradients" OpenReel) — kunci
 *  yang sah di sisi mesin; UI menawarkan daftar yang sama. Murni data. */
export const VEDIT_BG_GRADS: readonly { key: string; label: string; a: string; b: string }[] = [
  { key: 'g-biru', label: 'Gradasi Biru', a: '#0b2545', b: '#8ecae6' },
  { key: 'g-senja', label: 'Gradasi Senja', a: '#ff9e00', b: '#ff5d8f' },
];

/** Lukis latar kanvas (murni kanvas): '#rrggbb' polos, kunci gradasi, atau
 *  hitam bila tak dikenal. Tidak pernah melempar. */
export function veBgFill(ctx: CanvasRenderingContext2D, dims: VeditDims, bg: string | null | undefined): void {
  if (typeof bg === 'string' && /^#[0-9a-fA-F]{6}$/.test(bg)) {
    ctx.fillStyle = bg;
  } else if (typeof bg === 'string') {
    const g = VEDIT_BG_GRADS.find((x) => x.key === bg);
    if (g) {
      const lg = ctx.createLinearGradient(0, 0, 0, dims.h);
      lg.addColorStop(0, g.a);
      lg.addColorStop(1, g.b);
      ctx.fillStyle = lg;
    } else ctx.fillStyle = '#000';
  } else ctx.fillStyle = '#000';
  ctx.fillRect(0, 0, dims.w, dims.h);
}

/** Satu bingkai komposit lengkap: video + efek layar + blur + bentuk + teks +
 *  takarir + tanda air + transisi. t = detik ABSOLUT video sumber. Dipakai
 *  pratinjau & render final (identik — WYSIWYG).
 *  R122: opts.bg = warna latar kanvas (port "background" OpenReel; bawaan
 *  hitam) — dipakai jalur render saat rasio hasil 1:1/9:16 menghasilkan bar. */
export function drawVeditFrame(
  ctx: CanvasRenderingContext2D,
  video: CanvasImageSource,
  srcW: number, srcH: number,
  tl: VeditTimeline, t: number,
  dims: VeditDims,
  tmp?: HTMLCanvasElement,
  opts?: { bg?: string | null },
): void {
  // 1) dasar: latar kanvas (R122: bg opsional — pola lama = hitam; R123: kunci
  //     gradasi g-biru/g-senja dikenal veBgFill, port "background gradients").
  ctx.setTransform(1, 0, 0, 1, 0, 0);
  veBgFill(ctx, dims, opts && typeof opts.bg === 'string' ? opts.bg : null);
  if (srcW > 0 && srcH > 0) {
    // R122 — PUTAR & BALIK (port "transform: rotation/flip" OpenReel):
    // video digambar DALAM transformasi; overlay (teks/takarir/bentuk/blur)
    // tetap TEGAK di ruang hasil — persis perilaku CapCut.
    const rot = tl.rot ?? 0;
    const swap = rot === 90 || rot === 270;
    // R123 — ZOOM (port "crop & transform: scale" OpenReel): video
    // diperbesar dari tengah, tepi terpotong; overlay tetap menempel kanvas.
    const zoom = typeof tl.zoom === 'number' && Number.isFinite(tl.zoom) && tl.zoom >= 1 && tl.zoom <= 2.5 ? tl.zoom : 1;
    const k = Math.min((swap ? dims.h : dims.w) / srcW, (swap ? dims.w : dims.h) / srcH) * zoom;
    const dw = srcW * k, dh = srcH * k;
    // R117 (penyesuai warna) + R120 (saringan port OpenReel — B&W/hangat/
    // dingin/vintage): keduanya hanya pada bingkai VIDEO (blur/teks/takarir/
    // tanda air tetap kontras) & hanya bila peramban sanggup; pratinjau &
    // hasil identik karena keduanya lewat fungsi ini.
    const fxCss = veditFilterSupported() ? veFrameFx(tl) : '';
    ctx.save();
    if (fxCss) ctx.filter = fxCss;
    ctx.translate(dims.w / 2, dims.h / 2);
    if (rot) ctx.rotate((rot * Math.PI) / 180);
    if (tl.flipH || tl.flipV) ctx.scale(tl.flipH ? -1 : 1, tl.flipV ? -1 : 1);
    ctx.drawImage(video, -dw / 2, -dh / 2, dw, dh);
    ctx.restore();
  }
  // 1b) R122 — EFEK LAYAR vignette (port "video effects" OpenReel): sudut
  //     digelapkan lembut; di bawah overlay supaya teks tetap terbaca.
  if (tl.fx === 'vignette') {
    const g = ctx.createRadialGradient(dims.w / 2, dims.h / 2, Math.min(dims.w, dims.h) * 0.44, dims.w / 2, dims.h / 2, Math.max(dims.w, dims.h) * 0.72);
    g.addColorStop(0, 'rgba(0,0,0,0)');
    g.addColorStop(1, 'rgba(0,0,0,0.42)');
    ctx.fillStyle = g;
    ctx.fillRect(0, 0, dims.w, dims.h);
  }
  // 2) blur privasi (aktif sepanjang hasil — privasi tidak berjendela waktu)
  if (tmp) for (const b of tl.blurs) pixelateRect(ctx, blurPxRect(b, dims), pixelFactorFor(b.strength, dims), tmp);
  const ov = overlaysAt(tl, t);
  // 2b) R122 — BENTUK (port "shape tools") — berjendela waktu seperti teks,
  //     digambar DI BAWAH teks (pola CapCut: grafis lalu tulisan).
  for (const sh of ov.shapes) drawVeditShape(ctx, sh, dims);
  // 3) teks berjendela waktu (R117: kotak latar opsional ala CapCut/OpenReel —
  //     teks judul dengan latar terang lebih terbaca di video ramai).
  //     R121: STIKER (teks emoji-saja) dilukis TANPA garis luar & tanpa kotak
  //     latar — glif emoji sudah berwarna; outline hanya membuatnya kotor.
  //     R122: ANIMASI MASUK (port "text animations" OpenReel) — pop/naik/
  //     samping/fade/ketik/mantul selama 0,5 dtk pertama jendelanya.
  for (const tx of ov.texts) {
    const sticker = isEmojiOnly(tx.text);
    const st = veAnimState(tx, t);
    const shown = st.chars === Number.POSITIVE_INFINITY ? tx.text : tx.text.slice(0, st.chars);
    const fs = fontSizeFor(tx.size, dims);
    const a = textAnchor(tx.pos);
    ctx.save();
    // pindah ke titik jangkar + offset animasi; teks dilukis di (0,0) supaya
    // skala/geser animasi berporos di posisinya sendiri.
    ctx.translate(dims.w * a.ax + dims.w * a.dx + st.dx * dims.w, dims.h * a.ay + dims.h * a.dy + st.dy * dims.h);
    if (st.scale !== 1) ctx.scale(st.scale, st.scale);
    if (st.alpha !== 1) ctx.globalAlpha *= Math.max(0, Math.min(1, st.alpha));
    ctx.font = `700 ${fs}px ${VEDIT_FONT_STACK}`;
    ctx.textAlign = a.ax === 0 ? 'left' : a.ax === 1 ? 'right' : 'center';
    ctx.textBaseline = 'top';
    if (!sticker && tx.bg) {
      const tw = ctx.measureText(shown).width;
      const pad = textBgPad(fs);
      // tepi kotak mengikuti jangkar teks: kiri/kanan = dari tepi, tengah = dihitung
      const left = a.ax === 0 ? -pad.px : a.ax === 1 ? pad.px - tw - pad.px * 2 : -tw / 2 - pad.px;
      const rr = Math.round(fs * 0.22);
      const w = tw + pad.px * 2, h = fs + pad.py * 2;
      ctx.globalAlpha *= 0.92;
      ctx.fillStyle = tx.bg;
      ctx.beginPath();
      ctx.roundRect ? ctx.roundRect(left, -pad.py, w, h, rr) : ctx.rect(left, -pad.py, w, h);
      ctx.fill();
      ctx.globalAlpha /= 0.92;
    }
    if (!sticker) {
      ctx.lineWidth = Math.max(2, fs * 0.12);
      ctx.strokeStyle = TEXT_OUTLINE;
      ctx.strokeText(shown, 0, 0);
    }
    ctx.fillStyle = tx.color;
    ctx.fillText(shown, 0, 0);
    ctx.restore();
  }
  // 4) takarir aktif (satu yang menang — bawah tengah)
  const cap = captionAt(tl, t);
  if (cap) {
    const lay = captionLayout(dims, cap.text);
    ctx.font = `600 ${lay.size}px ${VEDIT_FONT_STACK}`;
    ctx.textBaseline = 'alphabetic';
    // R123 — KARAOKE (port "karaoke-style subtitles" OpenReel): kata disorot
    // satu-satu sepanjang jendelanya — yang sudah "dinyanyikan" (indeks <=
    // kata aktif) KUNING, yang belum putih pudar. Pemenggalan baris tetap
    // pakai captionLayout (2 baris maks) supaya teks panjang tak meluber;
    // posisi kata diukur per-bingkai (pratinjau & hasil identik).
    const kw = veKaraokeWord(cap, t);
    if (kw >= 0) {
      ctx.textAlign = 'left';
      let gi = 0;
      const sp = ctx.measureText(' ').width;
      lay.lines.forEach((ln, i) => {
        const y = lay.y - (lay.lines.length - 1 - i) * lay.size * 1.18;
        const words = ln.split(/\s+/).filter(Boolean);
        const ws = words.map((w) => ctx.measureText(w).width);
        const total = ws.reduce((a, b) => a + b, 0) + sp * Math.max(0, words.length - 1);
        let x = dims.w / 2 - total / 2;
        words.forEach((w, k) => {
          ctx.lineWidth = Math.max(2, lay.size * 0.14);
          ctx.strokeStyle = TEXT_OUTLINE;
          ctx.strokeText(w, x, y);
          ctx.fillStyle = gi + k <= kw ? '#ffe066' : 'rgba(255,255,255,0.55)';
          ctx.fillText(w, x, y);
          x += (ws[k] ?? 0) + sp;
        });
        gi += words.length;
      });
      ctx.textAlign = 'center';
    } else {
      // takarir biasa (perilaku lama — utuh)
      ctx.textAlign = 'center';
      lay.lines.forEach((ln, i) => {
        const y = lay.y - (lay.lines.length - 1 - i) * lay.size * 1.18;
        ctx.lineWidth = Math.max(2, lay.size * 0.14);
        ctx.strokeStyle = TEXT_OUTLINE;
        ctx.strokeText(ln, dims.w / 2, y);
        ctx.fillStyle = '#fff';
        ctx.fillText(ln, dims.w / 2, y);
      });
    }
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
  // 6) R122 — TRANSISI masuk/keluar (port "transitions" OpenReel): tutupan
  //    PALING AKHIR — menutup SEMUA lapisan (pola CapCut dip-to-black/white).
  drawTransCover(ctx, dims, veTransAmount(tl, t));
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
R123EOF
echo "   [OK] src/lib/vedit-overlay.ts"

mkdir -p "$(dirname src/components/VeditStudio.tsx)"
cat > src/components/VeditStudio.tsx <<'R123EOF'
// R121 — SEMPURNAKAN EDITOR PASS 3 (permintaan: "sempurnakan lagi video
// editornya fitur fiturnya"). Enam tambalan, kontrak inti timeline v1 tetap:
//   * STIKER EMOJI (port "stickers" OpenReel/CapCut): overlay teks emoji-saja
//     (isEmojiOnly) dilukis TANPA outline/latar — dipilih dari VEDIT_STICKERS,
//     panel alat Stiker + lembar Tambah cepat.
//   * POSISI TEKS JADI GRID 3×3 (dulu <select> mentah tl/tc/tr… yang teknis —
//     kini ketuk kotak posisi ala CapCut, label manusiawi).
//   * WARNA CEPAT: chip 6 warna umum di samping pemilih warna bebas.
//   * PRATINJAU MUSIK: dulu musik hanya terdengar di HASIL — menyuntingnya
//     bisu. Kini <audio> loop tersinkron putar/jeda/seek; volume suara asli
//     + duck ikut di pratinjau (WYSIWYG suara penuh).
//   * MUSIK PENDEK BERULANG di render (ms.loop — port "loop music" OpenReel).
//   * DUPLIKAT teks/takarir sekali ketuk + lencana panggung (kecepatan/
//     saringan/volume/musik) + PRATINJAU MINI saringan (bingkai filmstrip
//     pertama + CSS filter veFilterCss di chip saringan).
//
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
  Captions, ChevronLeft, Copy, Download, Droplet, FlipHorizontal, FlipVertical, FolderOpen, Gauge, GripVertical, Music,
  Palette, Pause, Play, Plus, Redo2, RotateCw, Save, Scissors, Server, Shapes, Smartphone, Smile, Sparkles, Stamp, Trash2,
  Type, Undo2, Volume2, Wand2, X, ZoomIn,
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
import { drawVeditFrame, veFilterCss, veditFilterSupported } from '../lib/vedit-overlay';
import { loadMediaBlob, renderVeditOnDevice, enqueueVeditRender } from '../lib/vedit-render';
import { api, type VeditJobInfo, type VeditNodeInfo } from '../lib/api';
import {
  defaultVeditTimeline, isEmojiOnly, parseSrt, validateVeditTimeline, VEDIT_BLUR_MAX, VEDIT_BLUR_MIN, VEDIT_FILTERS, VEDIT_STICKERS,
  VEDIT_TEXT_POS, VEDIT_TEXT_SIZE_MAX, VEDIT_TEXT_SIZE_MIN,
  VEDIT_MAX_OVERLAYS, VEDIT_TL_MIN_CLIP, VEDIT_TL_MIN_PXPS, VEDIT_TL_SNAP_PX,
  veClampPxps, veFadeFactor, veMoveClip, veResizeClip, veRotDims, veSnap, veTickStep,
  VEDIT_SPEEDS, veditOutSec,
  VEDIT_ANIMS, VEDIT_FX, VEDIT_SHAPES, VEDIT_TRANS, VEDIT_SHAPE_SIZE_MAX, VEDIT_SHAPE_SIZE_MIN,
  type VeditFilter, type VeditRot, type VeditShape, type VeditShapeKind, type VeditText, type VeditTextPos, type VeditTimeline,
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

/** R122 — port "background generator (solid colors)" OpenReel: warna papan
 *  hasil — mengisi bar letterbox saat rasio 1:1 / 9:16 dipilih di lembar
 *  Ekspor. Bawaan hitam = perilaku lama.
 *  R123 — port "background gradients": dua kunci gradasi (g-biru/g-senja)
 *  dikenali mesin lewat VEDIT_BG_GRADS di vedit-overlay. */
const EXPORT_BGS: readonly [string, string][] = [
  ['#000000', 'Hitam'],
  ['#ffffff', 'Putih'],
  ['#102a43', 'Biru'],
  ['#2b2b33', 'Abu'],
  ['g-biru', 'Gradasi Biru'],
  ['g-senja', 'Gradasi Senja'],
];

const uid = () => Math.random().toString(36).slice(2, 10);

/** R121 — label posisi teks yang manusiawi (dipakai grid 3×3 + aksesibilitas). */
const POS_LABEL: Record<VeditTextPos, string> = {
  tl: 'kiri atas', tc: 'tengah atas', tr: 'kanan atas',
  ml: 'kiri tengah', mc: 'tengah', mr: 'kanan tengah',
  bl: 'kiri bawah', bc: 'tengah bawah', br: 'kanan bawah',
};

/** R121 — chip warna teks cepat (ala CapCut), di samping pemilih warna bebas. */
const TEXT_COLORS = ['#ffffff', '#ffe066', '#ff6b6b', '#51cf66', '#339af0', '#111111'];

/** R123 — pilihan zoom video (port "crop & transform: scale" OpenReel). */
const EXPORT_ZOOMS: readonly number[] = [1, 1.25, 1.5, 2];

/** Yang sedang dipilih di linimasa / strip alat → menentukan panel sunting. */
type Sel =
  | { k: 'trim' }
  | { k: 'text'; id: string }
  | { k: 'caption'; id: string }
  | { k: 'takarir' }
  | { k: 'stiker' }
  | { k: 'bentuk' }
  | { k: 'shape'; id: string }
  | { k: 'blur' }
  | { k: 'music' }
  | { k: 'tanda' };

/** Seretan aktif di linimasa (penggaris / pegangan potong / badan & tepi klip). */
type TlDrag =
  | { kind: 'scrub'; left: number; x0: number; t: number }
  | { kind: 'trim'; edge: 'from' | 'to'; v0: number; x0: number; moved: boolean }
  | {
    kind: 'clip'; ck: 'text' | 'caption' | 'shape'; id: string; edge: 'move' | 'l' | 'r';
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
  const [expRatio, setExpRatio] = useState<'' | '1:1' | '9:16'>(''); // R120: rasio hasil (port "canvas format" OpenReel) — '' = aspek sumber
  const [expBg, setExpBg] = useState(EXPORT_BGS[0]![0]); // R122: latar hasil (port "background" OpenReel) — bawaan hitam = perilaku lama
  const [histN, setHistN] = useState(0);     // jumlah langkah yang bisa diurungkan
  const [redoN, setRedoN] = useState(0);     // R123: jumlah langkah yang bisa diulangi
  const [trimTab, setTrimTab] = useState<'klip' | 'warna' | 'efek'>('klip'); // R123: panel klip bertab (peringkas)
  const [srtText, setSrtText] = useState(''); // R123: textarea impor SRT (panel Takarir)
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
  // R121 — pratinjau musik: URL blob musik terpilih (null = tanpa musik)
  const [musicUrl, setMusicUrl] = useState<string | null>(null);

  const videoRef = useRef<HTMLVideoElement | null>(null);
  const musicRef = useRef<HTMLAudioElement | null>(null); // R121: pratinjau musik
  const tmpCvRef = useRef<HTMLCanvasElement | null>(null); // R122: kanvas sementara mozaik pratinjau — SENDIRI (bukan kanvas pratinjau)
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
  const redoRef = useRef<VeditTimeline[]>([]); // R123: tumpukan ULANGI (port "undo/redo" OpenReel)
  const projInputRef = useRef<HTMLInputElement | null>(null); // R123: berkas proyek .json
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
    // R122: ikut PUTARAN (port "transform" OpenReel) — 90/270 menukar lebar×
    // tinggi kanvas pratinjau supaya WYSIWYG dengan hasil.
    const rd = veRotDims(meta.w, meta.h, tl?.rot);
    const k = Math.min(1, 720 / Math.max(rd.w, rd.h));
    return { w: Math.max(2, Math.round(rd.w * k)) & ~1, h: Math.max(2, Math.round(rd.h * k)) & ~1 };
  }, [meta, tl?.rot]);
  const redraw = () => {
    const v = videoRef.current, cv = canvasRef.current, ctx = cv?.getContext('2d');
    if (!v || !cv || !ctx || !tl || !meta || v.readyState < 2) return; // frame belum siap → lewati
    // R122: kanvas sementara SENDIRI untuk mozaik pratinjau — dulu kanvas
    // pratinjau sendiri dipakai sebagai tmp (pixelateRect mengubah ukurannya
    // → bingkai hancur setiap ada kotak blur).
    if (!tmpCvRef.current) tmpCvRef.current = document.createElement('canvas');
    drawVeditFrame(ctx, v, meta.w, meta.h, tl, v.currentTime, pvDims, tmpCvRef.current);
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
      // R122 — WYSIWYG fade suara asli: volume pratinjau mengikuti kurva
      // veFadeFactor (bentuk sama dengan ramp mesin) selama memutar.
      if (v && tl && !v.paused && tl.volFade) {
        const sp = typeof tl.speed === 'number' && tl.speed > 0 ? tl.speed : 1;
        const outSpan = Math.max(0.1, (tl.trim.to - tl.trim.from) / sp);
        const base = (typeof tl.vol === 'number' && Number.isFinite(tl.vol) ? Math.max(0, Math.min(1, tl.vol)) : 1) * (tl.music && tl.music.duck ? 0.35 : 1);
        v.volume = Math.max(0, Math.min(1, base * veFadeFactor(outSpan, (v.currentTime - tl.trim.from) / sp)));
      }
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
  // R121 — posisi musik pratinjau: offset dalam hasil (currentTime − trim.from)
  // dibungkus ke durasi lagu (audio loop = true — musik pendek berulang).
  const musPos = (): number => {
    const a = musicRef.current, v = videoRef.current;
    if (!a || !v || !tl) return 0;
    const d = a.duration && Number.isFinite(a.duration) && a.duration > 0 ? a.duration : 0;
    const off = Math.max(0, v.currentTime - tl.trim.from);
    return d > 0 ? off % d : 0;
  };
  const seekTo = (t: number) => {
    const v = videoRef.current;
    if (!v || !meta) return;
    const t2 = Math.max(0, Math.min(meta.duration - 0.05, t));
    try { v.currentTime = t2; } catch { /* */ }
    const a = musicRef.current; // R121: musik ikut pindah saat pratinjau di-seek
    if (a && !a.paused) { try { a.currentTime = musPos(); } catch { /* */ } }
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
        if (v.currentTime >= tl.trim.to - 0.04) { v.pause(); musicRef.current?.pause(); setPlaying(false); v.removeEventListener('timeupdate', onTime); }
      };
      v.addEventListener('timeupdate', onTime);
      // R121: musik ikut berbunyi di pratinjau — loop, mulai dari offset hasil
      const a = musicRef.current;
      if (a && tl.music && musicUrl) {
        try { a.currentTime = musPos(); } catch { /* */ }
        a.play().catch(() => { /* pratinjau tanpa musik */ });
      }
    } else { v.pause(); musicRef.current?.pause(); setPlaying(false); }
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
  // R121 — PRATINJAU MUSIK: dengar musik sambil menyunting (dulu musik hanya
  // terdengar di hasil — menyuntingnya bisu). Blob musik dimuat lokal dulu
  // (blobstore, cloud bila perlu); <audio> di bawah disinkronkan dengan
  // putar/jeda/seek pratinjau. Gagal memuat → pratinjau tanpa musik (render
  // tetap jujur mencoba memuatnya sendiri).
  useEffect(() => {
    let alive = true; let u: string | null = null;
    const mid = tl?.music?.photoId;
    if (!mid) { setMusicUrl(null); return; }
    setMusicUrl(null);
    loadMediaBlob({ ...p, id: mid, kind: 'audio' }).then((b) => {
      if (!alive || !b) return;
      u = URL.createObjectURL(b);
      setMusicUrl(u);
    }).catch(() => { /* pratinjau tanpa musik */ });
    return () => { alive = false; if (u) URL.revokeObjectURL(u); };
  }, [tl?.music?.photoId, p]);
  // R121 — WYSIWYG SUARA: volume pratinjau = tl.vol × duck; volume musik =
  // tl.music.volume. Dulu pratinjau selalu 100% — hasil mengejutkan staf yang
  // menurunkan volume di panel.
  useEffect(() => {
    const v = videoRef.current, a = musicRef.current;
    if (v) {
      const vol = tl && typeof tl.vol === 'number' && Number.isFinite(tl.vol) ? Math.max(0, Math.min(1, tl.vol)) : 1;
      v.volume = vol * (tl?.music && tl.music.duck ? 0.35 : 1);
    }
    if (a && tl?.music) a.volume = Math.max(0, Math.min(1, tl.music.volume));
  }, [tl, musicUrl, src]);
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

  // ---- pengeditan timeline + URUNGKAN + ULANGI (R123: port "undo/redo" OpenReel) ----
  const patchTl = (fn: (t: VeditTimeline) => VeditTimeline) => setTl((t) => (t ? fn(t) : t));
  const pushHist = (key = '') => {
    if (!tl) return;
    const now = performance.now();
    if (key && histMetaRef.current.key === key && now - histMetaRef.current.at < 1500) return; // ketikan/slider = satu langkah per ±1,5 dtk
    histMetaRef.current = { key, at: now };
    histRef.current.push(tl);
    if (histRef.current.length > 40) histRef.current.shift();
    setHistN(histRef.current.length);
    // suntingan baru membatalkan cabang ulangi (pola undo/redo standar)
    redoRef.current = [];
    setRedoN(0);
  };
  const withHist = (fn: (t: VeditTimeline) => VeditTimeline, key = '') => { pushHist(key); patchTl(fn); };
  const undo = () => {
    const prev = histRef.current.pop();
    setHistN(histRef.current.length);
    histMetaRef.current = { key: '', at: 0 };
    if (!prev) { toast('Tidak ada lagi yang bisa diurungkan.'); return; }
    if (tl) {
      redoRef.current.push(tl);
      if (redoRef.current.length > 40) redoRef.current.shift();
      setRedoN(redoRef.current.length);
    }
    setTl(prev);
  };
  const redo = () => {
    const nx = redoRef.current.pop();
    if (!nx) { toast('Tidak ada lagi yang bisa diulangi.'); return; }
    setRedoN(redoRef.current.length);
    histMetaRef.current = { key: '', at: 0 };
    if (tl) {
      histRef.current.push(tl);
      if (histRef.current.length > 40) histRef.current.shift();
      setHistN(histRef.current.length);
    }
    setTl(nx);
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
  const overlaysFull = (tl ? tl.texts.length + tl.captions.length + tl.blurs.length + (tl.shapes?.length ?? 0) : 0) >= VEDIT_MAX_OVERLAYS; // R122: bentuk ikut dihitung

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
  // R121 — STIKER: overlay teks emoji-saja (mesin melukisnya tanpa outline/
  // latar — lihat drawVeditFrame). Dipasang di TENGAH pada garis tunjuk;
  // panel dibiarkan terbuka supaya staf bisa menempel beberapa stiker beruntun.
  const addSticker = (emoji: string) => {
    if (!tl || !meta) return;
    if (overlaysFull) { toast(`Maksimal ${VEDIT_MAX_OVERLAYS} overlay gabungan — hapus yang tak perlu dulu.`); return; }
    const len = Math.min(3, Math.max(VEDIT_TL_MIN_CLIP, meta.duration));
    const from = Math.max(0, Math.min(curT, Math.max(0, meta.duration - len)));
    pushHist();
    patchTl((t) => ({ ...t, texts: [...t.texts, { id: uid(), text: emoji, pos: 'mc', size: 0.16, color: '#ffffff', from, to: Math.min(meta.duration, from + len) }] }));
  };
  // R122 — BENTUK (port "shape tools" OpenReel): kotak/bulat/panah/bintang
  // ditempel di TENGAH pada garis tunjuk; panel dibiarkan terbuka supaya staf
  // bisa menempel beberapa bentuk beruntun (pola panel Stiker).
  const addShape = (kind: VeditShapeKind) => {
    if (!tl || !meta) return;
    if (overlaysFull) { toast(`Maksimal ${VEDIT_MAX_OVERLAYS} overlay gabungan — hapus yang tak perlu dulu.`); return; }
    const len = Math.min(3, Math.max(VEDIT_TL_MIN_CLIP, meta.duration));
    const from = Math.max(0, Math.min(curT, Math.max(0, meta.duration - len)));
    pushHist();
    patchTl((t) => ({ ...t, shapes: [...(t.shapes ?? []), { id: uid(), kind, pos: 'mc', size: 0.22, color: '#ffd43b', from, to: Math.min(meta.duration, from + len) }] }));
  };
  // R121 — DUPLIKAT teks/takarir: salinan +0,4 dtk setelah aslinya (diklem ke
  // durasi sumber), langsung terpilih — pola CapCut "duplicate".
  const dupText = (id: string) => {
    if (!tl || !meta) return;
    const tx = tl.texts.find((x) => x.id === id);
    if (!tx) return;
    if (overlaysFull) { toast(`Maksimal ${VEDIT_MAX_OVERLAYS} overlay gabungan — hapus yang tak perlu dulu.`); return; }
    const len = Math.max(VEDIT_TL_MIN_CLIP, tx.to - tx.from);
    const from = Math.min(Math.max(0, tx.from + 0.4), Math.max(0, meta.duration - len));
    const nid = uid();
    pushHist();
    patchTl((t) => ({ ...t, texts: [...t.texts, { ...tx, id: nid, from, to: Math.min(meta.duration, from + len) }] }));
    setSel({ k: 'text', id: nid });
  };
  const dupCaption = (id: string) => {
    if (!tl || !meta) return;
    const cp = tl.captions.find((x) => x.id === id);
    if (!cp) return;
    if (overlaysFull) { toast(`Maksimal ${VEDIT_MAX_OVERLAYS} overlay gabungan — hapus yang tak perlu dulu.`); return; }
    const len = Math.max(VEDIT_TL_MIN_CLIP, cp.to - cp.from);
    const from = Math.min(Math.max(0, cp.from + 0.4), Math.max(0, meta.duration - len));
    const nid = uid();
    pushHist();
    patchTl((t) => ({ ...t, captions: [...t.captions, { ...cp, id: nid, from, to: Math.min(meta.duration, from + len) }] }));
    setSel({ k: 'caption', id: nid });
  };

  // R123 — IMPOR SRT (port "subtitle support: SRT import" OpenReel): tempel isi
  // berkas .srt di panel Takarir → semua takarir dibuat sekaligus dengan
  // jendela waktunya. Pagar 16 overlay dipegang di sini (parseSrt murni).
  const srtCount = useMemo(() => parseSrt(srtText, meta?.duration ?? null).length, [srtText, meta]);
  const doSrtImport = () => {
    if (!tl || !meta) return;
    const items = parseSrt(srtText, meta.duration);
    if (!items.length) { toast('Tidak ada takarir yang terbaca — periksa format SRT.'); return; }
    const room = VEDIT_MAX_OVERLAYS - (tl.texts.length + tl.captions.length + tl.blurs.length + (tl.shapes?.length ?? 0));
    if (room <= 0) { toast(`Maksimal ${VEDIT_MAX_OVERLAYS} overlay gabungan — hapus yang tak perlu dulu.`); return; }
    const add = items.slice(0, room).map((it) => ({ id: uid(), text: it.text, from: it.from, to: it.to }));
    pushHist('srt');
    patchTl((t) => ({ ...t, captions: [...t.captions, ...add] }));
    setSrtText('');
    setSel({ k: 'caption', id: add[add.length - 1]!.id });
    toast(`${add.length} takarir diimpor${items.length > add.length ? ` (${items.length - add.length} kelewat pagar 16)` : ''}.`, 'ok', 6000);
  };

  // R123 — SIMPAN/BUKA PROYEK (port "project sharing: export/import project
  // files" OpenReel): berkas .json kecil berisi seluruh suntingan; dibuka
  // lagi di video YANG SAMA (photoId diperiksa — proyek terikat medianya).
  const saveProject = () => {
    if (!tl) return;
    try {
      const data = JSON.stringify({ app: 'ocami-vedit', v: 1, photoId: p.id, filename: p.filename, timeline: tl }, null, 2);
      const blob = new Blob([data], { type: 'application/json' });
      const a = document.createElement('a');
      a.href = URL.createObjectURL(blob);
      a.download = `${(p.filename || 'video').replace(/\.[^.]+$/, '')}_proyek.json`;
      a.click();
      setTimeout(() => URL.revokeObjectURL(a.href), 30_000);
      toast('Proyek tersimpan — berkas .json di folder unduhan.', 'ok');
    } catch { toast('Gagal menyimpan proyek.'); }
  };
  const openProject = async (e: React.ChangeEvent<HTMLInputElement>) => {
    const f = e.currentTarget.files?.[0];
    e.currentTarget.value = '';
    if (!f || !tl) return;
    try {
      const obj = JSON.parse(await f.text()) as { app?: string; photoId?: string; timeline?: unknown };
      if (obj.app !== 'ocami-vedit' || !obj.timeline) throw new Error('Berkas ini bukan proyek editor.');
      if (obj.photoId !== p.id) throw new Error('Proyek ini untuk video lain — buka di video yang sama.');
      const check = validateVeditTimeline(obj.timeline, meta?.duration ?? null);
      if (!check.ok) throw new Error(check.error);
      pushHist('proyek');
      setTl(obj.timeline as VeditTimeline);
      setSel(null);
      setExpOpen(false);
      toast('Proyek dibuka — seluruh suntingan dipulihkan.', 'ok');
    } catch (er: unknown) {
      toast(er instanceof Error ? er.message : 'Gagal membuka proyek.');
    }
  };

  // ---- seretan linimasa: penggaris (scrub), pegangan potong, klip teks/takarir ----
  const snapCands = (): number[] => {
    if (!tl) return [0, dur];
    return [0, dur, tl.trim.from, tl.trim.to, curT,
      ...tl.texts.flatMap((x) => [x.from, x.to]), ...tl.captions.flatMap((x) => [x.from, x.to]),
      ...(tl.shapes ?? []).flatMap((x) => [x.from, x.to])]; // R122: tepi bentuk ikut jadi kandidat tempel
  };
  const ruDown = (e: React.PointerEvent) => {
    tlPtrs.current.add(e.pointerId);
    if (tlPtrs.current.size > 1) { tlDragRef.current = null; return; } // dua jari di penggaris = CUBIT-ZOOM (R111), bukan sapuan
    if (!meta) return;
    (e.currentTarget as HTMLElement).setPointerCapture(e.pointerId);
    const v = videoRef.current;
    if (v && !v.paused) { v.pause(); musicRef.current?.pause(); setPlaying(false); }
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
  const clipDown = (ck: 'text' | 'caption' | 'shape', id: string, edge: 'move' | 'l' | 'r') => (e: React.PointerEvent) => {
    if (!tl) return;
    e.stopPropagation(); e.preventDefault();
    (e.currentTarget as HTMLElement).setPointerCapture(e.pointerId);
    const it = ck === 'text' ? tl.texts.find((x) => x.id === id) : ck === 'caption' ? tl.captions.find((x) => x.id === id) : (tl.shapes ?? []).find((x) => x.id === id);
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
      : ck === 'caption'
        ? { ...t, captions: t.captions.map((x) => (x.id === id ? { ...x, from: w.from, to: w.to } : x)) }
        : { ...t, shapes: (t.shapes ?? []).map((x) => (x.id === id ? { ...x, from: w.from, to: w.to } : x)) });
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
        outRatio: expRatio || undefined, // R120: rasio hasil (port "canvas format" OpenReel)
        outBg: expBg, // R122: latar hasil (port "background" OpenReel)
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
        <b>Studio video <InfoDot title="Studio video" text={'Potong, kecepatan, zoom, volume, warna, saringan, teks, takarir (karaoke + impor SRT), stiker, bentuk, musik, transisi, efek, putar/balik, blur, tanda air. Hasil = salinan _studio — video asli tak berubah. Render di HP (offline) atau server.'} /></b>
        <span className="ve-fname">{p.filename}</span>
      </div>
      <button type="button" className="ve-ib" onClick={undo} disabled={histN === 0} aria-label="Urungkan perubahan" title="Urungkan"><Undo2 size={17} /></button>
      <button type="button" className="ve-ib" onClick={redo} disabled={redoN === 0} aria-label="Ulangi perubahan" title="Ulangi"><Redo2 size={17} /></button>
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

  // R121 — bingkai pertama filmstrip: PRATINJAU MINI di chip saringan (pola
  // CapCut — staf melihat efek saringan pada video SENDIRI, bukan teks saja).
  const fthumb = thumbs.find((t) => !!t) ?? null;
  // R121 — LENCANA PANGGUNG: ringkasan efek aktif (kecepatan/saringan/volume/
  // musik) — terlihat sekilas tanpa membuka panel; hanya tampil bila ada.
  const badges: string[] = [];
  if (tl.speed && tl.speed !== 1) badges.push(`${tl.speed}x`);
  if (tl.filter) badges.push(VEDIT_FILTERS.find((f) => f.key === tl.filter)?.label ?? 'Saringan');
  if (typeof tl.vol === 'number' && tl.vol !== 1) badges.push(`Suara ${Math.round(tl.vol * 100)}%`);
  if (tl.music) badges.push('Musik');
  if (tl.rot) badges.push(`${tl.rot}°`); // R122: putar/balik, efek layar & transisi ikut dilencana
  if (tl.zoom && tl.zoom !== 1) badges.push(`${tl.zoom}×`); // R123: zoom video (port "scale" OpenReel)
  if (tl.fx) badges.push(VEDIT_FX.find((x) => x.key === tl.fx)?.label ?? 'Efek');
  if (tl.transIn || tl.transOut) badges.push('Transisi');

  // ---- panel sunting mengikuti pilihan di linimasa / strip alat ----
  const insp = (() => {
    if (sel?.k === 'trim') return (
      <div className="ve-insp">
        {/* R123 — PERINGKAS: panel klip panjang dipecah jadi TAB ala CapCut
            (semua kontrol LAMA tetap ada — hanya dikelompokkan): Klip (potong/
            kecepatan/zoom/volume/putar), Warna (saringan/penyesuai), Efek
            (transisi/efek layar). Tab terakhir diingat selama sesi. */}
        <div className="ve-tabs" role="tablist" aria-label="Bagian suntingan klip">
          {([['klip', 'Klip'], ['warna', 'Warna'], ['efek', 'Efek']] as const).map(([k, lab]) => (
            <button key={k} type="button" role="tab" aria-selected={trimTab === k} className={`ve-tab${trimTab === k ? ' on' : ''}`} onClick={() => setTrimTab(k)}>{lab}</button>
          ))}
        </div>
        {trimTab === 'klip' && (<>
          <div className="ve-lab2" style={{ marginTop: 2 }}><span>Potongan</span><b>{fmtDur(tl.trim.from)} – {fmtDur(tl.trim.to)} · {fmtDur(durSpan)}</b></div>
          <p className="hint">Seret pegangan putih di klip video, atau:</p>
          <div className="ve-rowi">
            <button type="button" className="ve-btn" onClick={() => withHist((t) => {
              const nv = Math.max(0, Math.min(meta?.duration ?? curT, curT));
              const from = Math.max(0, Math.min(nv, t.trim.to - 1));
              return { ...t, trim: { from, to: t.trim.to } };
            }, 'trim')}>Awal di sini</button>
            <button type="button" className="ve-btn" onClick={() => withHist((t) => {
              const nv = Math.max(0, Math.min(meta?.duration ?? curT, curT));
              const to = Math.min(meta?.duration ?? nv, Math.max(nv, t.trim.from + 1));
              return { ...t, trim: { from: t.trim.from, to } };
            }, 'trim')}>Akhir di sini</button>
          </div>
          <div className="ve-lab2" style={{ marginTop: 10 }}>
            <span><Gauge size={13} aria-hidden /> Kecepatan</span>
            <b>{(tl.speed ?? 1) === 1 ? 'Normal' : `${tl.speed}x`} · hasil {fmtDur(veditOutSec(tl))}</b>
          </div>
          <div className="ve-spd" role="group" aria-label="Kecepatan klip">
            {VEDIT_SPEEDS.map((s) => (
              <button key={s} type="button" className={`ve-spd-b${(tl.speed ?? 1) === s ? ' on' : ''}`} onClick={() => withHist((t) => ({ ...t, speed: s === 1 ? undefined : s }), 'spd')} aria-pressed={(tl.speed ?? 1) === s}>{s}x</button>
            ))}
          </div>
          {/* R123 — ZOOM (port "crop & transform: scale" OpenReel): video
              diperbesar dari tengah, tepi terpotong; pratinjau WYSIWYG. */}
          <div className="ve-lab2" style={{ marginTop: 8 }}>
            <span><ZoomIn size={13} aria-hidden /> Zoom</span>
            <b>{(tl.zoom ?? 1) === 1 ? 'Asli' : `${tl.zoom}×`}</b>
          </div>
          <div className="ve-spd" role="group" aria-label="Zoom video">
            {EXPORT_ZOOMS.map((z) => (
              <button key={z} type="button" className={`ve-spd-b${(tl.zoom ?? 1) === z ? ' on' : ''}`} onClick={() => withHist((t) => ({ ...t, zoom: z === 1 ? undefined : z }), 'zoom')} aria-pressed={(tl.zoom ?? 1) === z}>{z === 1 ? 'Asli' : `${z}×`}</button>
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
          <label className="ve-rowi" style={{ marginTop: 6 }}>
            <input type="checkbox" checked={!!tl.volFade} onChange={(e) => withHist((t) => ({ ...t, volFade: e.currentTarget.checked || undefined }), 'vfade')} />
            <span className="ve-t">Pudarkan suara video di awal &amp; akhir</span>
          </label>
          <div className="ve-lab2" style={{ marginTop: 8 }}>
            <span><RotateCw size={13} aria-hidden /> Putar &amp; balik</span>
            <b>{tl.rot ?? 0}°{tl.flipH || tl.flipV ? ' · balik' : ''}</b>
          </div>
          <div className="ve-rowi">
            <button type="button" className="ve-btn" onClick={() => withHist((t) => ({ ...t, rot: (((t.rot ?? 0) + 90) % 360) as VeditRot }), 'rot')}><RotateCw size={14} /> Putar</button>
            <button type="button" className={`ve-btn${tl.flipH ? ' pri' : ''}`} aria-pressed={!!tl.flipH} onClick={() => withHist((t) => ({ ...t, flipH: t.flipH ? undefined : true }), 'flh')}><FlipHorizontal size={14} /> Balik ↔</button>
            <button type="button" className={`ve-btn${tl.flipV ? ' pri' : ''}`} aria-pressed={!!tl.flipV} onClick={() => withHist((t) => ({ ...t, flipV: t.flipV ? undefined : true }), 'flv')}><FlipVertical size={14} /> Balik ↕</button>
            <button type="button" className="ve-btn" onClick={() => withHist((t) => ({ ...t, rot: undefined, flipH: undefined, flipV: undefined }), 'rot0')}>Normal</button>
          </div>
        </>)}
        {trimTab === 'warna' && (<>
          {/* ==== R120 — PORT OPENREEL "filter presets": saringan sekali ketukan ====
              ala CapCut/OpenReel — Normal / B&W / Hangat / Dingin / Vintage.
              Diterapkan pada bingkai video saja; gabungan dengan Penyesuai
              warna tetap boleh (keduanya berlaku berurutan). */}
          <div className="ve-lab2" style={{ marginTop: 2 }}>
            <span><Palette size={13} aria-hidden /> Saringan</span>
            <b>{tl.filter ? (VEDIT_FILTERS.find((f) => f.key === tl.filter)?.label ?? '—') : 'Normal'}</b>
          </div>
          <div className="ve-spd" role="group" aria-label="Saringan tampilan">
            <button type="button" className={`ve-spd-b${!tl.filter ? ' on' : ''}${fthumb ? ' pv' : ''}`} onClick={() => withHist((t) => ({ ...t, filter: undefined }), 'fx')} aria-pressed={!tl.filter}>
              {fthumb && <span className="ve-fp" style={{ backgroundImage: `url(${fthumb})` }} aria-hidden />}
              Normal
            </button>
            {VEDIT_FILTERS.map((f) => (
              <button key={f.key} type="button" className={`ve-spd-b${tl.filter === f.key ? ' on' : ''}${fthumb ? ' pv' : ''}`} onClick={() => withHist((t) => ({ ...t, filter: f.key as VeditFilter }), `fx:${f.key}`)} aria-pressed={tl.filter === f.key}>
                {fthumb && <span className="ve-fp" style={{ backgroundImage: `url(${fthumb})`, filter: veFilterCss(f.key) || 'none' }} aria-hidden />}
                {f.label}
              </button>
            ))}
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
        </>)}
        {trimTab === 'efek' && (<>
          {/* R122 — TRANSISI masuk/keluar (port "transitions" OpenReel): tutupan
              0,6 dtk di awal/akhir hasil — terlihat di pratinjau (WYSIWYG). */}
          <div className="ve-lab2" style={{ marginTop: 2 }}>
            <span><Wand2 size={13} aria-hidden /> Transisi masuk</span>
            <b>{tl.transIn ? (VEDIT_TRANS.find((x) => x.key === tl.transIn)?.label ?? '—') : 'Tanpa'}</b>
          </div>
          <div className="ve-spd" role="group" aria-label="Transisi masuk">
            <button type="button" className={`ve-spd-b${!tl.transIn ? ' on' : ''}`} onClick={() => withHist((t) => ({ ...t, transIn: undefined }), 'tin')} aria-pressed={!tl.transIn}>Tanpa</button>
            {VEDIT_TRANS.map((x) => (
              <button key={x.key} type="button" className={`ve-spd-b${tl.transIn === x.key ? ' on' : ''}`} onClick={() => withHist((t) => ({ ...t, transIn: x.key }), `tin:${x.key}`)} aria-pressed={tl.transIn === x.key}>{x.label}</button>
            ))}
          </div>
          <div className="ve-lab2" style={{ marginTop: 8 }}>
            <span><Wand2 size={13} aria-hidden /> Transisi keluar</span>
            <b>{tl.transOut ? (VEDIT_TRANS.find((x) => x.key === tl.transOut)?.label ?? '—') : 'Tanpa'}</b>
          </div>
          <div className="ve-spd" role="group" aria-label="Transisi keluar">
            <button type="button" className={`ve-spd-b${!tl.transOut ? ' on' : ''}`} onClick={() => withHist((t) => ({ ...t, transOut: undefined }), 'tout')} aria-pressed={!tl.transOut}>Tanpa</button>
            {VEDIT_TRANS.map((x) => (
              <button key={x.key} type="button" className={`ve-spd-b${tl.transOut === x.key ? ' on' : ''}`} onClick={() => withHist((t) => ({ ...t, transOut: x.key }), `tout:${x.key}`)} aria-pressed={tl.transOut === x.key}>{x.label}</button>
            ))}
          </div>
          {/* R122 — EFEK LAYAR (port "video effects: vignette" OpenReel) */}
          <div className="ve-lab2" style={{ marginTop: 8 }}>
            <span><Sparkles size={13} aria-hidden /> Efek layar</span>
            <b>{tl.fx ? (VEDIT_FX.find((x) => x.key === tl.fx)?.label ?? '—') : 'Tanpa'}</b>
          </div>
          <div className="ve-spd" role="group" aria-label="Efek layar">
            <button type="button" className={`ve-spd-b${!tl.fx ? ' on' : ''}`} onClick={() => withHist((t) => ({ ...t, fx: undefined }), 'fxv')} aria-pressed={!tl.fx}>Tanpa</button>
            {VEDIT_FX.map((x) => (
              <button key={x.key} type="button" className={`ve-spd-b${tl.fx === x.key ? ' on' : ''}`} onClick={() => withHist((t) => ({ ...t, fx: x.key }), `fxv:${x.key}`)} aria-pressed={tl.fx === x.key}>{x.label}</button>
            ))}
          </div>
        </>)}
      </div>
    );
    if (sel?.k === 'text') {
      const tx = tl.texts.find((x) => x.id === sel.id);
      if (!tx) return null;
      return (
        <div className="ve-insp">
          <input className="ve-inp" value={tx.text} autoFocus aria-label="Isi teks" maxLength={200}
            onChange={(e) => withHist((t) => ({ ...t, texts: t.texts.map((x) => (x.id === tx.id ? { ...x, text: e.currentTarget.value.slice(0, 200) } : x)) }), `text:${tx.id}`)} />
          {/* R121 — chip warna cepat + pemilih warna bebas (dulu cuma color input) */}
          <div className="ve-lab2" style={{ marginTop: 8 }}><span>Warna</span><b>{tx.color}</b></div>
          <div className="ve-rowi">
            <div className="ve-chipcol" role="group" aria-label="Warna teks cepat">
              {TEXT_COLORS.map((c) => (
                <button key={c} type="button" className={`ve-chip${tx.color === c ? ' on' : ''}`} style={{ background: c }}
                  aria-label={`Warna cepat ${c}`} aria-pressed={tx.color === c}
                  onClick={() => withHist((t) => ({ ...t, texts: t.texts.map((x) => (x.id === tx.id ? { ...x, color: c } : x)) }), `tcol:${tx.id}`)} />
              ))}
            </div>
            <input type="color" value={tx.color} aria-label="Warna teks" onChange={(e) => withHist((t) => ({ ...t, texts: t.texts.map((x) => (x.id === tx.id ? { ...x, color: e.currentTarget.value } : x)) }), `tcol:${tx.id}`)} style={{ width: 42, height: 36 }} />
          </div>
          {/* R121 — ukuran (maks naik ke 0.20 utk stiker besar) */}
          <div className="ve-lab2" style={{ marginTop: 8 }}><span>Ukuran</span><b>{Math.round(tx.size * 100)}</b></div>
          <input type="range" min={VEDIT_TEXT_SIZE_MIN} max={VEDIT_TEXT_SIZE_MAX} step={0.005} value={tx.size} aria-label="Ukuran teks"
            onChange={(e) => withHist((t) => ({ ...t, texts: t.texts.map((x) => (x.id === tx.id ? { ...x, size: +e.currentTarget.value } : x)) }), `tsz:${tx.id}`)} style={{ width: '100%' }} />
          {/* R121 — POSISI jadi GRID 3×3 yang bisa diketuk (dulu <select> mentah
              tl/tc/tr… yang membingungkan staf) */}
          <div className="ve-lab2" style={{ marginTop: 8 }}><span>Posisi</span><b>{POS_LABEL[tx.pos]}</b></div>
          <div className="ve-pos3" role="group" aria-label="Posisi teks">
            {VEDIT_TEXT_POS.map((pp) => (
              <button key={pp} type="button" className={`ve-pos3-b${tx.pos === pp ? ' on' : ''}`} aria-label={`Posisi ${POS_LABEL[pp]}`} aria-pressed={tx.pos === pp}
                onClick={() => withHist((t) => ({ ...t, texts: t.texts.map((x) => (x.id === tx.id ? { ...x, pos: pp } : x)) }), `tpos:${tx.id}`)}><i /></button>
            ))}
          </div>
          {/* R117 — port "rich text styling" OpenReel: kotak latar teks (ala judul CapCut) */}
          <div className="ve-lab2"><span>Latar teks</span><b>{tx.bg ?? 'tanpa latar'}</b></div>
          <div className="ve-rowi">
            <input type="color" value={tx.bg ?? '#111111'} aria-label="Warna latar teks"
              onChange={(e) => withHist((t) => ({ ...t, texts: t.texts.map((x) => (x.id === tx.id ? { ...x, bg: e.currentTarget.value } : x)) }), `tbg:${tx.id}`)} style={{ width: 42, height: 36 }} />
            <button type="button" className="ve-btn" onClick={() => withHist((t) => ({ ...t, texts: t.texts.map((x) => (x.id === tx.id ? { ...x, bg: undefined } : x)) }), `tbgx:${tx.id}`)}>Tanpa latar</button>
          </div>
          {/* R122 — ANIMASI MASUK (port "text animations" OpenReel): pop/naik/
              samping/fade/ketik/mantul — pratinjau & hasil ikut (WYSIWYG). */}
          <div className="ve-lab2" style={{ marginTop: 8 }}><span><Sparkles size={13} aria-hidden /> Animasi</span><b>{tx.anim ? (VEDIT_ANIMS.find((a) => a.key === tx.anim)?.label ?? '—') : 'Tanpa'}</b></div>
          <div className="ve-spd" role="group" aria-label="Animasi teks">
            <button type="button" className={`ve-spd-b${!tx.anim ? ' on' : ''}`} onClick={() => withHist((t) => ({ ...t, texts: t.texts.map((x) => (x.id === tx.id ? { ...x, anim: undefined } : x)) }), `tan:${tx.id}`)} aria-pressed={!tx.anim}>Tanpa</button>
            {VEDIT_ANIMS.map((a) => (
              <button key={a.key} type="button" className={`ve-spd-b${tx.anim === a.key ? ' on' : ''}`} onClick={() => withHist((t) => ({ ...t, texts: t.texts.map((x) => (x.id === tx.id ? { ...x, anim: a.key } : x)) }), `tan:${a.key}`)} aria-pressed={tx.anim === a.key}>{a.label}</button>
            ))}
          </div>
          <div className="ve-lab2"><span>Muncul</span><b>{fmtDur(tx.from)} – {fmtDur(tx.to)}</b></div>
          <div className="ve-rowi">
            <button type="button" className="ve-btn" onClick={() => withHist((t) => {
              const len = Math.max(VEDIT_TL_MIN_CLIP, tx.to - tx.from);
              const f = Math.max(0, Math.min(curT, Math.max(0, dur - len)));
              return { ...t, texts: t.texts.map((x) => (x.id === tx.id ? { ...x, from: f, to: Math.min(dur, f + len) } : x)) };
            })}>Ke garis tunjuk</button>
            {/* R121 — Duplikat sekali ketuk (pola CapCut) */}
            <button type="button" className="ve-btn" onClick={() => dupText(tx.id)}><Copy size={14} /> Duplikat</button>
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
          {/* R123 — KARAOKE (port "karaoke-style subtitles" OpenReel): kata
              disorot satu-satu mengikuti waktu — pratinjau & hasil sama. */}
          <div className="ve-lab2" style={{ marginTop: 8 }}><span><Sparkles size={13} aria-hidden /> Gaya takarir</span><b>{cp.karaoke ? 'Karaoke' : 'Biasa'}</b></div>
          <div className="ve-spd" role="group" aria-label="Gaya takarir">
            <button type="button" className={`ve-spd-b${!cp.karaoke ? ' on' : ''}`} aria-pressed={!cp.karaoke}
              onClick={() => withHist((t) => ({ ...t, captions: t.captions.map((x) => (x.id === cp.id ? { ...x, karaoke: undefined } : x)) }), `kx:${cp.id}`)}>Biasa</button>
            <button type="button" className={`ve-spd-b${cp.karaoke ? ' on' : ''}`} aria-pressed={!!cp.karaoke}
              onClick={() => withHist((t) => ({ ...t, captions: t.captions.map((x) => (x.id === cp.id ? { ...x, karaoke: true } : x)) }), `kx:${cp.id}`)}>Karaoke</button>
          </div>
          <div className="ve-lab2"><span>Muncul</span><b>{fmtDur(cp.from)} – {fmtDur(cp.to)}</b></div>
          <div className="ve-rowi">
            <button type="button" className="ve-btn" onClick={() => withHist((t) => {
              const len = Math.max(VEDIT_TL_MIN_CLIP, cp.to - cp.from);
              const f = Math.max(0, Math.min(curT, Math.max(0, dur - len)));
              return { ...t, captions: t.captions.map((x) => (x.id === cp.id ? { ...x, from: f, to: Math.min(dur, f + len) } : x)) };
            })}>Ke garis tunjuk</button>
            {/* R121 — Duplikat sekali ketuk (pola CapCut) */}
            <button type="button" className="ve-btn" onClick={() => dupCaption(cp.id)}><Copy size={14} /> Duplikat</button>
            <button type="button" className="ve-btn dng" onClick={() => { withHist((t) => ({ ...t, captions: t.captions.filter((x) => x.id !== cp.id) })); setSel(null); }}><Trash2 size={14} /> Hapus</button>
          </div>
        </div>
      );
    }
    // R123 — PANEL TAKARIR (port "SRT import" OpenReel): satu pintu — takarir
    // baru SEKALI KETUK (perilaku lama tombol alat) + TEMPEL SRT untuk membuat
    // banyak takarir sekaligus lengkap jendela waktunya.
    if (sel?.k === 'takarir') return (
      <div className="ve-insp">
        <div className="ve-lab2">
          <span><Captions size={13} aria-hidden /> Takarir</span>
          <b>{tl.captions.length} terpasang</b>
        </div>
        <div className="ve-rowi">
          <button type="button" className="ve-btn pri" onClick={addCaption}><Plus size={14} /> Takarir baru</button>
        </div>
        <div className="ve-lab2" style={{ marginTop: 10 }}><span>Impor SRT</span><b>{srtCount ? `${srtCount} terbaca` : 'tempel isi berkas'}</b></div>
        <textarea className="ve-srt" rows={3} value={srtText} aria-label="Teks SRT"
          placeholder={'1\n00:00:01,000 --> 00:00:03,500\nAssalamualaikum'}
          onChange={(e) => setSrtText(e.currentTarget.value)} />
        <div className="ve-rowi" style={{ marginTop: 6 }}>
          <button type="button" className="ve-btn" disabled={!srtText.trim()} onClick={doSrtImport}>Impor takarir</button>
          <button type="button" className="ve-btn" disabled={!srtText} onClick={() => setSrtText('')}>Bersihkan</button>
        </div>
        <p className="hint" style={{ marginTop: 6 }}>Tempel isi berkas .srt — waktunya mengikuti video ini. Ketuk blok takarir di jalur untuk menyunting &amp; mengatur gaya karaoke.</p>
      </div>
    );
    // R121 — PANEL STIKER: emoji sekali ketuk (port "stickers" OpenReel/CapCut).
    // Panel dibiarkan terbuka — menempel beberapa stiker beruntun terasa cepat.
    if (sel?.k === 'stiker') return (
      <div className="ve-insp">
        <div className="ve-lab2">
          <span><Smile size={13} aria-hidden /> Stiker</span>
          <b>{tl.texts.filter((x) => isEmojiOnly(x.text)).length} terpasang</b>
        </div>
        <div className="ve-stkgrid" role="group" aria-label="Stiker emoji">
          {VEDIT_STICKERS.map((e) => (
            <button key={e} type="button" className="ve-stk" aria-label={`Tambah stiker ${e}`} onClick={() => addSticker(e)}>{e}</button>
          ))}
        </div>
        <p className="hint" style={{ marginTop: 8 }}>Ketuk untuk menempel di garis tunjuk — geser bloknya di jalur teks untuk waktunya.</p>
      </div>
    );
    // R122 — PANEL BENTUK: pilihan jenis (port "shape tools" OpenReel); ketuk
    // = menempel di tengah pada garis tunjuk (pola panel Stiker).
    if (sel?.k === 'bentuk') return (
      <div className="ve-insp">
        <div className="ve-lab2">
          <span><Shapes size={13} aria-hidden /> Bentuk</span>
          <b>{tl.shapes?.length ?? 0} terpasang</b>
        </div>
        <div className="ve-spd" role="group" aria-label="Tambah bentuk">
          {VEDIT_SHAPES.map((s) => (
            <button key={s.key} type="button" className="ve-spd-b" onClick={() => addShape(s.key)}>{s.label}</button>
          ))}
        </div>
        <p className="hint" style={{ marginTop: 8 }}>Ketuk untuk menempel di garis tunjuk — geser bloknya di jalur bentuk untuk waktunya.</p>
      </div>
    );
    // R122 — sunting SATU bentuk: jenis/warna/ukuran/posisi/jendela waktu.
    if (sel?.k === 'shape') {
      const sh = (tl.shapes ?? []).find((x) => x.id === sel.id);
      if (!sh) return null;
      const putShape = (fn: (s: VeditShape) => VeditShape, key: string) => withHist((t) => ({ ...t, shapes: (t.shapes ?? []).map((x) => (x.id === sh.id ? fn(x) : x)) }), key);
      return (
        <div className="ve-insp">
          <div className="ve-lab2">
            <span><Shapes size={13} aria-hidden /> Bentuk</span>
            <b>{VEDIT_SHAPES.find((s) => s.key === sh.kind)?.label ?? '—'}</b>
          </div>
          <div className="ve-spd" role="group" aria-label="Jenis bentuk">
            {VEDIT_SHAPES.map((s) => (
              <button key={s.key} type="button" className={`ve-spd-b${sh.kind === s.key ? ' on' : ''}`} aria-pressed={sh.kind === s.key}
                onClick={() => putShape((x) => ({ ...x, kind: s.key }), `shk:${s.key}`)}>{s.label}</button>
            ))}
          </div>
          <div className="ve-lab2" style={{ marginTop: 8 }}><span>Warna</span><b>{sh.color}</b></div>
          <div className="ve-rowi">
            <div className="ve-chipcol" role="group" aria-label="Warna bentuk cepat">
              {TEXT_COLORS.map((c) => (
                <button key={c} type="button" className={`ve-chip${sh.color === c ? ' on' : ''}`} style={{ background: c }}
                  aria-label={`Warna cepat ${c}`} aria-pressed={sh.color === c}
                  onClick={() => putShape((x) => ({ ...x, color: c }), `shc:${c}`)} />
              ))}
            </div>
            <input type="color" value={sh.color} aria-label="Warna bentuk" onChange={(e) => putShape((x) => ({ ...x, color: e.currentTarget.value }), 'shcf')} style={{ width: 42, height: 36 }} />
          </div>
          <div className="ve-lab2" style={{ marginTop: 8 }}><span>Ukuran</span><b>{Math.round(sh.size * 100)}</b></div>
          <input type="range" min={VEDIT_SHAPE_SIZE_MIN} max={VEDIT_SHAPE_SIZE_MAX} step={0.01} value={sh.size} aria-label="Ukuran bentuk"
            onChange={(e) => putShape((x) => ({ ...x, size: +e.currentTarget.value }), 'shsz')} style={{ width: '100%' }} />
          <div className="ve-lab2" style={{ marginTop: 8 }}><span>Posisi</span><b>{POS_LABEL[sh.pos]}</b></div>
          <div className="ve-pos3" role="group" aria-label="Posisi bentuk">
            {VEDIT_TEXT_POS.map((pp) => (
              <button key={pp} type="button" className={`ve-pos3-b${sh.pos === pp ? ' on' : ''}`} aria-label={`Posisi ${POS_LABEL[pp]}`} aria-pressed={sh.pos === pp}
                onClick={() => putShape((x) => ({ ...x, pos: pp }), `shp:${pp}`)}><i /></button>
            ))}
          </div>
          <div className="ve-lab2"><span>Muncul</span><b>{fmtDur(sh.from)} – {fmtDur(sh.to)}</b></div>
          <div className="ve-rowi">
            <button type="button" className="ve-btn" onClick={() => withHist((t) => {
              const len = Math.max(VEDIT_TL_MIN_CLIP, sh.to - sh.from);
              const f = Math.max(0, Math.min(curT, Math.max(0, dur - len)));
              return { ...t, shapes: (t.shapes ?? []).map((x) => (x.id === sh.id ? { ...x, from: f, to: Math.min(dur, f + len) } : x)) };
            })}>Ke garis tunjuk</button>
            <button type="button" className="ve-btn dng" onClick={() => { withHist((t) => ({ ...t, shapes: (t.shapes ?? []).filter((x) => x.id !== sh.id) })); setSel(null); }}><Trash2 size={14} /> Hapus</button>
          </div>
        </div>
      );
    }
    if (sel?.k === 'blur') return (
      <div className="ve-insp">
        <p className="hint">Mode BLUR aktif — <b>seret di atas video</b> untuk kotak privasi. Aktif sepanjang hasil.</p>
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
              <span className="ve-t">Pelankan suara video saat musik nyala (duck)</span>
            </label>
            {/* R117 — port "fade in/out" OpenReel */}
            <label className="ve-rowi" style={{ marginTop: 6 }}>
              <input type="checkbox" checked={!!tl.music.fade} onChange={(e) => withHist((t) => t.music ? { ...t, music: { ...t.music, fade: e.currentTarget.checked } } : t, 'mfade')} />
              <span className="ve-t">Pudarkan musik di awal & akhir (fade)</span>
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
          <span className="ve-t">Tanda air di pojok kanan-bawah</span>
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
    // R123: alat Takarir kini membuka PANEL (takarir baru + impor SRT + karaoke)
    // — menambah takarir tetap sekali ketuk di lembar Tambah (+).
    { id: 'takarir', Ic: Captions, lab: 'Takarir', on: () => setSel((s) => (s?.k === 'takarir' ? null : { k: 'takarir' })), act: selIs('takarir') },
    { id: 'stiker', Ic: Smile, lab: 'Stiker', on: () => setSel((s) => (s?.k === 'stiker' ? null : { k: 'stiker' })), act: selIs('stiker') },
    { id: 'bentuk', Ic: Shapes, lab: 'Bentuk', on: () => setSel((s) => (s?.k === 'bentuk' ? null : { k: 'bentuk' })), act: selIs('bentuk') },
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
        {/* R121 — pratinjau musik: loop, tersinkron putar/jeda/seek pratinjau */}
        <audio ref={musicRef} src={musicUrl ?? undefined} loop preload="auto" />
        <canvas ref={canvasRef} width={pvDims.w} height={pvDims.h} className="ve-cv"
          onPointerDown={pvDown} onPointerMove={pvMove} onPointerUp={pvUp} onPointerCancel={() => { bDragRef.current = null; }} />
        <div className="ve-time" aria-hidden>{fmtDur(curT)}<span className="ve-dim"> / {fmtDur(dur)}</span></div>
        {/* R121 — lencana efek aktif (kecepatan/saringan/volume/musik) */}
        {badges.length > 0 && (
          <div className="ve-badges" aria-hidden>
            {badges.map((b) => <span key={b}>{b}</span>)}
          </div>
        )}
        {blurOn && <span className="ve-hint">Seret di video untuk kotak blur</span>}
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
          <span className="slot s" />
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
              {!tl.texts.length && <span className="ve-ghost">Jalur teks</span>}
            </div>

            {/* R122 — JALUR BENTUK (port "shape tools" OpenReel): klip bisa
                diseret/dipanjangkan seperti teks & takarir. */}
            <div className="ve-row s">
              {(tl.shapes ?? []).map((sh) => (
                <div key={sh.id} className={`ve-clip sh${selIs('shape', sh.id) ? ' sel' : ''}`}
                  style={{ left: `${sh.from * pxps}px`, width: `${Math.max(10, (sh.to - sh.from) * pxps)}px` }}
                  onPointerDown={clipDown('shape', sh.id, 'move')} onPointerMove={clipMove} onPointerUp={clipUp} onPointerCancel={clipUp}>
                  <i className="ve-e l" onPointerDown={clipDown('shape', sh.id, 'l')} onPointerMove={clipMove} onPointerUp={clipUp} onPointerCancel={clipUp} />
                  <span className="ve-lab"><Shapes size={10} aria-hidden /> {VEDIT_SHAPES.find((s) => s.key === sh.kind)?.label ?? 'Bentuk'}</span>
                  <i className="ve-e r" onPointerDown={clipDown('shape', sh.id, 'r')} onPointerMove={clipMove} onPointerUp={clipUp} onPointerCancel={clipUp} />
                </div>
              ))}
              {!(tl.shapes ?? []).length && <span className="ve-ghost">Jalur bentuk</span>}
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
              {!tl.captions.length && <span className="ve-ghost">Jalur takarir</span>}
            </div>

            <div className="ve-row b" onClick={() => setSel({ k: 'blur' })}>
              {tl.blurs.length
                ? tl.blurs.map((b, i) => <span key={b.id} className="ve-bchip">Blur {i + 1} · {b.strength}</span>)
                : <span className="ve-ghost">Jalur blur — kotak privasi aktif sepanjang hasil</span>}
            </div>

            <div className="ve-row m">
              {tl.music ? (
                <div className={`ve-clip mu${selIs('music') ? ' sel' : ''}`}
                  style={{ left: `${tl.trim.from * pxps}px`, width: `${Math.max(12, (tl.trim.to - tl.trim.from) * pxps)}px` }}
                  onClick={() => setSel({ k: 'music' })}>
                  <span className="ve-lab"><Music size={11} aria-hidden /> {tl.music.name}</span>
                </div>
              ) : <span className="ve-ghost">Jalur musik</span>}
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
                <span className="ve-qa-i"><Type size={17} /></span><b>Teks</b>
              </button>
              <button type="button" className="ve-qa" onClick={() => { setQuickOpen(false); addCaption(); }}>
                <span className="ve-qa-i"><Captions size={17} /></span><b>Takarir</b>
              </button>
              <button type="button" className="ve-qa" onClick={() => { setQuickOpen(false); setSel({ k: 'stiker' }); }}>
                <span className="ve-qa-i"><Smile size={17} /></span><b>Stiker</b>
              </button>
              <button type="button" className="ve-qa" onClick={() => { setQuickOpen(false); setSel({ k: 'bentuk' }); }}>
                <span className="ve-qa-i"><Shapes size={17} /></span><b>Bentuk</b>
              </button>
              <button type="button" className="ve-qa" onClick={() => { setQuickOpen(false); setSel({ k: 'music' }); }}>
                <span className="ve-qa-i"><Music size={17} /></span><b>Musik latar</b>
              </button>
              <button type="button" className="ve-qa" onClick={() => { setQuickOpen(false); setSel({ k: 'blur' }); }}>
                <span className="ve-qa-i"><Droplet size={17} /></span><b>Blur privasi</b>
              </button>
              <button type="button" className="ve-qa" onClick={() => { setQuickOpen(false); setSel({ k: 'tanda' }); }}>
                <span className="ve-qa-i"><Stamp size={17} /></span><b>Tanda air</b>
              </button>
            </div>
            {overlaysFull && <p className="hint" role="status">Maksimal {VEDIT_MAX_OVERLAYS} overlay gabungan — hapus yang tak perlu dulu.</p>}
            <p className="hint" style={{ marginTop: 8 }}>Elemen baru muncul di garis tunjuk — geser bloknya untuk memindah.</p>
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
                      {k === 'auto' ? 'Auto' : EXPORT_PRESETS[k].label}
                    </button>
                  ))}
                </div>
                {/* R120 — port "canvas format" OpenReel: rasio kanvas hasil */}
                <div className="ve-lab2"><span>Rasio hasil</span><b>{expRatio === '1:1' ? 'Kotak 1:1' : expRatio === '9:16' ? 'Tegak 9:16' : 'Asli'}</b></div>
                <div className="ve-spd" role="group" aria-label="Rasio hasil">
                  {([['', 'Asli'], ['1:1', '1:1'], ['9:16', '9:16']] as const).map(([k, lab]) => (
                    <button key={k || 'asli'} type="button" className={`ve-spd-b${expRatio === k ? ' on' : ''}`} onClick={() => setExpRatio(k)} aria-pressed={expRatio === k}>{lab}</button>
                  ))}
                </div>
                {/* R122 — port "background generator (solid colors)" OpenReel:
                    warna bar letterbox hasil (berlaku saat rasio ≠ Asli).
                    R123 — port "background gradients": dua gradasi baru. */}
                <div className="ve-lab2"><span>Latar hasil</span><b>{EXPORT_BGS.find(([h]) => h === expBg)?.[1] ?? 'Hitam'}</b></div>
                <div className="ve-spd" role="group" aria-label="Latar hasil">
                  {EXPORT_BGS.map(([hex, lab]) => (
                    <button key={hex} type="button" className={`ve-spd-b${expBg === hex ? ' on' : ''}`} onClick={() => setExpBg(hex)} aria-pressed={expBg === hex}>
                      {hex === 'g-biru' && <i className="ve-grad" style={{ background: 'linear-gradient(135deg,#0b2545,#8ecae6)' }} aria-hidden />}
                      {hex === 'g-senja' && <i className="ve-grad" style={{ background: 'linear-gradient(135deg,#ff9e00,#ff5d8f)' }} aria-hidden />}
                      {lab}
                    </button>
                  ))}
                </div>
                <p className="hint">Langsung jadi, offline bisa. ± {fmtDur(veditOutSec(tl))}, layar tetap menyala. Hasil: salinan _studio.</p>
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
                <p className="hint">Job diproses node sekolah saat online — HP tak pernah bicara langsung ke sekolah.</p>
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
            {/* R123 — SIMPAN/BUKA PROYEK (port "project sharing" OpenReel): berkas
                .json kecil berisi seluruh suntingan; dibuka lagi di video ini. */}
            <div className="ve-lab2" style={{ marginTop: 12 }}>
              <span><Save size={13} aria-hidden /> Proyek</span>
              <b>berkas .json</b>
            </div>
            <div className="ve-rowi">
              <button type="button" className="ve-btn" disabled={busy} onClick={saveProject}><Save size={14} /> Simpan proyek</button>
              <button type="button" className="ve-btn" disabled={busy} onClick={() => projInputRef.current?.click()}><FolderOpen size={14} /> Buka proyek…</button>
              <input ref={projInputRef} type="file" accept=".json,application/json" style={{ display: 'none' }} aria-label="Buka berkas proyek" onChange={openProject} />
            </div>
            <p className="hint" style={{ marginTop: 6 }}>Berkas kecil berisi seluruh suntingan — bisa dibuka lagi kapan saja di video yang sama.</p>
            <p className="hint" style={{ marginTop: 10 }}>Video asli tak berubah — hasil = salinan baru _studio.</p>
          </div>
        </div>
      )}
    </div>
  );
}

export type { VeditText, VeditTimeline };
R123EOF
echo "   [OK] src/components/VeditStudio.tsx"

mkdir -p "$(dirname src/styles/app.css)"
cat > src/styles/app.css <<'R123EOF'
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

/* ==== R118: GALERI PER TANGGAL — kepala grup + pil tanggal melayang ====
   (permintaan pengguna 2026-12-10: "dipisah pisah berdasarkan tanggal... chip
   kecil keterangan detail tanggalnya" + "pas scroll kebawah dimunculkan
   tanggalnya secara detail"). */
/* .vgridwrap: wadah posisi-relatif agar pil tanggal (.vgpin) bisa terpaku
   di tepi atas kisi TANPA ikut tergulir. DOM .vgrid tak berubah — hanya
   dibungkus; pemilih turunan (.screen .vgrid dkk.) tetap kena. */
.vgridwrap { position: relative; flex: 1; min-height: 0; display: flex; flex-direction: column; }
/* kepala grup hari di dalam kisi — label ramah (Hari Ini/Kemarin/Minggu
   Lalu/…) + chip tanggal detail (mis. "16 Oktober 2026") */
.vgsec { position: absolute; left: 0; right: 0; display: flex; align-items: flex-end; padding: 10px 12px 8px; z-index: 1; }
.dayhead { display: inline-flex; align-items: baseline; gap: 8px; min-width: 0; }
.dayhead b { font-size: calc(15px * var(--ui-k)); font-weight: 800; letter-spacing: .01em; }
.daychip { font-size: calc(11px * var(--ui-k)); font-weight: 700; color: var(--text-2); border: 1px solid var(--line); background: color-mix(in srgb, var(--surface) 82%, transparent); padding: 2px 9px; border-radius: 999px; white-space: nowrap; }
/* PIL TANGGAL — terpaku di bawah kartu kepala galeri selama menggulir;
   hanya tampil saat kepala grupnya sendiri sudah tergeser keluar tepi atas
   (pola Google Foto) supaya staf yang memakai bilah gulir selalu tahu
   tanggal apa yang sedang dilewati. pointer-events:none — tak menghalangi. */
.vgpin { position: absolute; left: 10px; z-index: 6; display: inline-flex; align-items: baseline; gap: 8px; padding: 6px 13px; border-radius: 999px; background: color-mix(in srgb, var(--surface) 92%, transparent); -webkit-backdrop-filter: blur(14px) saturate(1.35); backdrop-filter: blur(14px) saturate(1.35); border: 1px solid var(--line); box-shadow: 0 10px 26px rgba(0,0,0,.32), 0 2px 8px rgba(0,0,0,.18); pointer-events: none; animation: vgpinIn .14s ease-out; }
.vgpin b { font-size: calc(13.5px * var(--ui-k)); font-weight: 800; }
.vgpin-d { font-size: calc(11.5px * var(--ui-k)); font-weight: 600; color: var(--text-2); white-space: nowrap; }
@keyframes vgpinIn { from { opacity: 0; transform: translateY(-5px); } to { opacity: 1; transform: none; } }
/* tampilan Rincian: kepala tanggal LENGKET di tepi gulir (.dscroll).
   R120 (laporan pengguna: "stickynya terlalu ke bawah dan bentuknya tidak
   pill-like seperti di gallery Tampilan Kisi"): bukan lagi BAR LEBAR penuh —
   label + chip dibungkus SATU PIL MELAYANG (pola .vgpin kisi: kaca blur,
   sudut bundar penuh, bayangan) supaya serasi dengan pil tanggal kisi. */
.dayhead-row { position: sticky; z-index: 3; display: flex; align-items: flex-end; padding: 8px 12px; }
.dayhead-row .dayhead { padding: 6px 13px; border-radius: 999px; background: color-mix(in srgb, var(--surface) 92%, transparent); -webkit-backdrop-filter: blur(14px) saturate(1.35); backdrop-filter: blur(14px) saturate(1.35); border: 1px solid var(--line); box-shadow: 0 10px 26px rgba(0,0,0,.32), 0 2px 8px rgba(0,0,0,.18); }

/* R120: tombol TUTUP MERAH BULAT + GENGAM seret-turun pada lembar bawah
   (permintaan pengguna utk lembar "Tampilkan media dari…"). */
.sheet { position: relative; }
.sheet.dragging { animation: none; transition: transform .12s ease-out; }
.sheet-grip { display: flex; justify-content: center; padding: 4px 0 10px; touch-action: none; cursor: grab; }
.sheet-grip:active { cursor: grabbing; }
.sheet-grip .sheet-bar { width: 46px; height: 5px; border-radius: 999px; background: var(--line); }
.sheet-xbtn { position: absolute; top: 10px; right: 10px; width: 34px; height: 34px; border-radius: 50%; background: #e5484d; color: #fff; display: grid; place-items: center; box-shadow: 0 4px 14px rgba(229,72,77,.4); z-index: 2; }
.sheet-xbtn:active { transform: scale(.92); }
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
/* R119: animasi masuk sel kisi HANYA pada muat pertama kisi (bendera
   data-fresh dilepas ±0,45 dtk setelah kisi muncul — lihat VirtualGrid.tsx).
   Sebelumnya animasi dijalankan ulang SETIAP sel yang dipasang ulang oleh
   jendela virtual saat menggulir → sel pudar-muncul terus-menerus
   ("muncul hilang muncul hilang" — laporan pengguna 2026-12-10). */
.vgridwrap[data-fresh] .vgcell { animation: slCell .16s ease-out; }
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
.bnav { position: fixed; left: 14px; right: 14px; bottom: calc(32px + var(--safe-b)); display: flex; align-items: stretch; min-height: var(--bnav-h); padding: 6px 8px; background: var(--surface); background: color-mix(in srgb, var(--surface) 84%, transparent); -webkit-backdrop-filter: blur(16px) saturate(1.35); backdrop-filter: blur(16px) saturate(1.35); border: 1px solid var(--line); border-radius: 999px; box-shadow: 0 14px 34px rgba(0,0,0,.42), 0 2px 8px rgba(0,0,0,.24); z-index: var(--z-bar); } /* R118: pil dinaikkan 12→32px dari tepi bawah (permintaan pengguna 2026-12-10: "masih terlalu kebawah") */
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
  .app:not(.camfull) .screen .dscroll { padding-bottom: calc(var(--bnav-h) + 54px + var(--safe-b)); } /* R118: +20px — pil nav naik, jarak mentok-bawah ikut naik */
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
  .bnav { min-height: var(--bnav-h); padding: 3px 8px; bottom: calc(28px + var(--safe-b)); } /* R118: 8→28px — pil lanskap ikut naik */
  .bnav-item { flex-direction: row; align-items: center; justify-content: center; gap: 7px; padding: 0 14px; }
  .bnav-item .bnav-ic { min-height: 22px; }
  .bnav-item.cam .bnav-ic { width: calc(32px * var(--ui-k)); height: calc(32px * var(--ui-k)); margin-top: 0; border-width: 0; box-shadow: 0 4px 12px rgba(0,0,0,.3); }
  .bnav-item > span:not(.bnav-ic) { display: none; }
  .bnav-item.sel .bnav-ic { position: relative; }
  .bnav-item.sel .bnav-ic::after { content: ''; position: absolute; left: 50%; transform: translateX(-50%); bottom: -4px; width: 16px; height: 3px; border-radius: 2px; background: var(--accent); }
  /* R104: .bnav-space dihapus — jarak mentok via padding kontainer gulir */
  /* toast & chip papan-salin tidak menutupi pil melayang */
  .toast-wrap { bottom: calc(var(--bnav-h) + 38px + var(--safe-b)); } /* R118: +20px ikut pil yang naik */
  .r23-clipchip { bottom: calc(var(--bnav-h) + 102px + var(--safe-b, 0px)); } /* R118: +20px ikut pil yang naik */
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
  .toast-wrap { bottom: calc(var(--bnav-h, 62px) + 58px + var(--safe-b)); } /* R118: +20px ikut pil yang naik */
  .r23-clipchip { bottom: calc(var(--bnav-h, 62px) + 124px + var(--safe-b, 0px)); } /* R118: +20px ikut pil yang naik */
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
  .pwabanner { position: fixed; left: 14px; right: 14px; bottom: calc(var(--bnav-h, 62px) + 58px + var(--safe-b)); margin: 0; z-index: var(--z-bar); } /* R118: +20px ikut pil yang naik */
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

/* R123 — TAB panel klip (peringkas): Klip / Warna / Efek ala CapCut. */
.ve-tabs { display: flex; gap: 6px; margin-bottom: 8px; }
.ve-tab { flex: 1; min-height: 32px; border: 1px solid #2c2c35; background: #16161d; color: #9aa0b4;
  border-radius: 999px; font-size: var(--fs-s); font-weight: 700; padding: 4px 0; }
.ve-tab.on { border-color: var(--accent-fill); color: #fff; background: #123b33; }

/* R123 — textarea impor SRT (panel Takarir). */
.ve-srt { width: 100%; min-height: 64px; resize: vertical; background: #1b1b22; color: #eef0f4;
  border: 1px solid #2c2c35; border-radius: 10px; padding: 8px 10px; font-size: var(--fs-s);
  font-family: var(--font-mono, ui-monospace, monospace); line-height: 1.45; }
.ve-srt::placeholder { color: #6a7080; }

/* R123 — titik gradasi di chip Latar hasil (g-biru / g-senja). */
.ve-grad { display: inline-block; width: 12px; height: 12px; border-radius: 4px; margin-right: 5px;
  vertical-align: -2px; border: 1px solid rgba(255,255,255,.35); }
.ve-spd-b { min-width: 44px; min-height: 34px; padding: 0 9px; border-radius: 10px; border: 1px solid #2c2c35; background: #1b1b22; color: #9aa0b4; font-weight: 700; font-size: var(--fs-s); display: inline-flex; align-items: center; justify-content: center; }
.ve-spd-b:active { transform: scale(.95); }
.ve-spd-b.on { background: var(--accent); border-color: var(--accent); color: #fff; }

/* ============ R121: EDITOR PASS 3 — stiker, grid posisi, chip warna, lencana ============ */
.ve-spd-b.pv { flex-direction: column; gap: 3px; padding: 4px 9px; min-width: 58px; } /* chip saringan dengan PRATINJAU MINI */
.ve-fp { display: block; width: 100%; min-width: 44px; height: 26px; border-radius: 6px; background-size: cover; background-position: center; border: 1px solid rgba(255,255,255,.08); }
.ve-pos3 { display: grid; grid-template-columns: repeat(3, 1fr); gap: 4px; max-width: 180px; }
.ve-pos3-b { height: 34px; border-radius: 8px; border: 1px solid #2c2c35; background: #1b1b22; display: grid; place-items: center; }
.ve-pos3-b i { width: 6px; height: 6px; border-radius: 50%; background: #4a4a58; transition: background .12s ease; }
.ve-pos3-b:active { transform: scale(.92); }
.ve-pos3-b.on { border-color: var(--accent); background: var(--accent); }
.ve-pos3-b.on i { background: #fff; }
.ve-chipcol { display: flex; gap: 6px; flex: 1; min-width: 0; flex-wrap: wrap; }
.ve-chip { width: 28px; height: 28px; border-radius: 50%; border: 2px solid #2c2c35; flex: none; }
.ve-chip:active { transform: scale(.88); }
.ve-chip.on { border-color: var(--accent); box-shadow: 0 0 0 2px rgba(126,226,172,.35); }
.ve-stkgrid { display: grid; grid-template-columns: repeat(6, 1fr); gap: 6px; }
@media (max-width: 380px) { .ve-stkgrid { grid-template-columns: repeat(5, 1fr); } }
.ve-stk { min-height: 42px; border-radius: 10px; border: 1px solid #2c2c35; background: #1b1b22; font-size: 21px; line-height: 1; display: grid; place-items: center; }
.ve-stk:active { transform: scale(.86); }
.ve-badges { position: absolute; top: 8px; left: 8px; display: flex; gap: 4px; flex-wrap: wrap; max-width: 42%; pointer-events: none; z-index: 2; }
.ve-badges span { background: rgba(0,0,0,.55); color: #e8ebf2; font-size: 10.5px; font-weight: 800; padding: 3px 8px; border-radius: 999px; border: 1px solid rgba(255,255,255,.12); }

/* ============ R122: EDITOR PASS 4 — bentuk, animasi, transisi, putar/balik (port OpenReel) ============ */
.ve-gut .slot.s { height: 34px; } /* jalur bentuk — setinggi jalur teks/takarir */
.ve-row.s { height: 34px; }
.ve-clip.sh { background: #0d4440; color: #c9f5ef; border: 1px solid #2e8f85; } /* klip bentuk — pil hijau-teal */
.ve-clip.sh.sel { border: 2px solid #5fd3c4; box-shadow: 0 0 0 2px rgba(95,211,196,.25); }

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
R123EOF
echo "   [OK] src/styles/app.css"

mkdir -p "$(dirname tests/r123-openreel5.test.ts)"
cat > tests/r123-openreel5.test.ts <<'R123EOF'
// R123 — UJI PORT OPENREEL PASS 5 + PERINGKAS UI. Permintaan pengguna
// 2026-12-12: "pelajari dan ambil lagi fiturnya dan tambah lagi fitur video
// editornya dan kamu peringkas lagi UI nya" — yang diambil dari OpenReel
// (github.com/Augani/openreel-video) yang belum ada di vedit:
//   (1) MURNI: parseSrt — impor SRT (blok indeks/panah, koma ATAU titik
//       desimal, CRLF/BOM, tag dibuang, klem durasi, min jendela, maks 40,
//       sampah → kosong tanpa melempar).
//   (2) MURNI: veKaraokeWord/veKaraokeCount — kata aktif karaoke mengikuti
//       waktu (0..n-1, -1 bila bukan karaoke/luar jendela/NaN).
//   (3) MURNI: animasi Elastis & Glitch — identitas SETELAH jendela 0,5 dtk
//       (glitch dx=0 persis; deterministik per t), daftar jadi 8.
//   (4) VALIDASI: medan baru opsional (zoom 1..2.5, karaoke boolean pada
//       takarir) — data lama sah; nilai asing ditolak.
//   (5) STRUKTUR: overlay (veBgFill/gradasi/zoom/geser/lingkar/karaoke),
//       UI (tab Klip/Warna/Efek, zoom chips, panel Takarir + SRT + karaoke,
//       ULANGI, simpan/buka proyek, latar gradasi), CSS (ve-tab/ve-srt/
//       ve-grad).
//   (6) REGRESI: timeline default tanpa medan baru tetap sah; kontrak v1
//       tak bertambah medan wajib; jangkar lama utuh.
import { describe, expect, it } from 'vitest';
import { readFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { APP_VERSION } from '../src/lib/settings';
import {
  defaultVeditTimeline, overlaysAt, validateVeditTimeline, veditOutSec,
  VEDIT_ANIMS, VEDIT_ANIM_SEC, VEDIT_FX, VEDIT_SHAPES, VEDIT_TRANS, VEDIT_TRANS_SEC,
  parseSrt, veAnimState, veKaraokeCount, veKaraokeWord,
  type VeditText,
} from '../shared/vedit';

const src = (rel: string) => readFileSync(fileURLToPath(new URL(rel, import.meta.url)), 'utf8');

const TL = () => defaultVeditTimeline('src-1', 30, 'OCAMI');
const TX = (over: Partial<VeditText> = {}): VeditText => ({
  id: 't1', text: 'Halo sekolah', pos: 'bc', size: 0.07, color: '#ffffff', from: 5, to: 10, ...over,
});

describe('R123 — parseSrt (murni: port "SRT import" OpenReel)', () => {
  it('dua blok standar terbaca: waktu koma, indeks dibuang, teks utuh', () => {
    const r = parseSrt('1\n00:00:01,000 --> 00:00:03,500\nHalo semuanya\n\n2\n00:00:04,000 --> 00:00:06,000\nSelamat datang\n', 30);
    expect(r).toEqual([
      { text: 'Halo semuanya', from: 1, to: 3.5 },
      { text: 'Selamat datang', from: 4, to: 6 },
    ]);
  });

  it('toleran: titik desimal, CRLF, BOM, tanpa indeks, tag dibuang', () => {
    const r = parseSrt('\uFEFF00:00:01.250 --> 00:00:02.750\r\n<i>bismillah</i> mulai\r\n\r\n00:00:03.000 --> 00:00:04.000\r\ntes kedua\r\n', 30);
    expect(r).toEqual([
      { text: 'bismillah mulai', from: 1.25, to: 2.75 },
      { text: 'tes kedua', from: 3, to: 4 },
    ]);
  });

  it('sampah & string kosong → daftar kosong; tak pernah melempar', () => {
    expect(parseSrt('', 30)).toEqual([]);
    expect(parseSrt(null, 30)).toEqual([]);
    expect(parseSrt(123, 30)).toEqual([]);
    expect(parseSrt('bukan srt sama sekali\nbaris kedua', 30)).toEqual([]);
    expect(parseSrt('1\nbukan --> waktu\n00:00:99,000 --> 00:00:99,500\nx', 30)).toEqual([]);
  });

  it('diklem ke durasi sumber; jendela sekejap dipanjangkan 0,3 dtk; maks 40 butir', () => {
    // akhir melewati durasi → diklem ke 30
    const r = parseSrt('00:00:29,000 --> 00:00:59,000\nujung\n', 30);
    expect(r).toEqual([{ text: 'ujung', from: 29, to: 30 }]);
    // jendela 0,1 dtk → DIPANJANGKAN ke 0,3 dtk (minimal terbaca), bukan dibuang
    expect(parseSrt('00:00:05,000 --> 00:00:05,100\nsekejap\n', 30)).toEqual([{ text: 'sekejap', from: 5, to: 5.3 }]);
    // 45 blok valid → hanya 40 pertama
    const fmt = (sec: number) => {
      const h = Math.floor(sec / 3600), m = Math.floor((sec % 3600) / 60);
      const s = Math.floor(sec % 60), ms = Math.round((sec - Math.floor(sec)) * 1000);
      return `${String(h).padStart(2, '0')}:${String(m).padStart(2, '0')}:${String(s).padStart(2, '0')},${String(ms).padStart(3, '0')}`;
    };
    const many = Array.from({ length: 45 }, (_, i) =>
      `${i + 1}\n${fmt(i * 0.5)} --> ${fmt(i * 0.5 + 0.4)}\nkata ${i}\n`).join('\n\n');
    const got = parseSrt(many, 30);
    expect(got).toHaveLength(40);
    expect(got[0]).toEqual({ text: 'kata 0', from: 0, to: 0.4 });
    expect(got[39]).toEqual({ text: 'kata 39', from: 19.5, to: 19.9 });
    // teks kosong (hanya tag) → dibuang
    expect(parseSrt('1\n00:00:01,000 --> 00:00:02,000\n<i></i>\n', 30)).toEqual([]);
  });
});

describe('R123 — karaoke (murni: port "karaoke-style subtitles" OpenReel)', () => {
  const cp = { text: 'satu dua tiga empat', from: 5, to: 10, karaoke: true as const };

  it('kata aktif maju seiring waktu; terakhir bertahan sampai ujung', () => {
    expect(veKaraokeWord(cp, 5.0)).toBe(0);                    // kata pertama sejak awal
    expect(veKaraokeWord(cp, 6.2)).toBeLessThanOrEqual(1);      // ± kata kedua
    expect(veKaraokeWord(cp, 7.6)).toBeGreaterThanOrEqual(2);    // paruh kedua
    expect(veKaraokeWord(cp, 9.999)).toBe(3);                    // kata terakhir
    // monoton tak melompat mundur
    let last = -1;
    for (let t = 5; t < 10; t += 0.25) {
      const k = veKaraokeWord(cp, t);
      expect(k).toBeGreaterThanOrEqual(last);
      last = k;
    }
  });

  it('bukan karaoke / luar jendela / masukan liar → -1', () => {
    expect(veKaraokeWord({ ...cp, karaoke: false }, 6)).toBe(-1);
    expect(veKaraokeWord(cp, 4.9)).toBe(-1);
    expect(veKaraokeWord(cp, 10)).toBe(-1);
    expect(veKaraokeWord(cp, Number.NaN)).toBe(-1);
  });

  it('veKaraokeCount — spasi memisah; kosong tetap 1 (aman)', () => {
    expect(veKaraokeCount('satu dua tiga')).toBe(3);
    expect(veKaraokeCount('  bismillah  ')).toBe(1);
    expect(veKaraokeCount('')).toBe(1);
    expect(veKaraokeCount(String(null))).toBe(1); // 'null' = satu kata
  });
});

describe('R123 — animasi Elastis & Glitch (murni)', () => {
  it('8 animasi terdaftar; semua identitas SETELAH jendela 0,5 dtk', () => {
    expect(VEDIT_ANIMS.map((a) => a.key)).toEqual(['pop', 'naik', 'samping', 'fade', 'ketik', 'mantul', 'elastis', 'glitch']);
    expect(VEDIT_ANIM_SEC).toBe(0.5);
    for (const a of VEDIT_ANIMS.map((x) => x.key)) {
      const st = veAnimState(TX({ anim: a }), 5 + VEDIT_ANIM_SEC + 1);
      expect(st.scale, `${a} scale`).toBeCloseTo(1, 5);
      expect(st.dx, `${a} dx`).toBeCloseTo(0, 5);
      expect(st.dy, `${a} dy`).toBeCloseTo(0, 5);
      expect(st.alpha, `${a} alpha`).toBe(1);
    }
  });

  it('elastis: mulai kecil, sempat melewati 1 (overshoot), diam tepat 1', () => {
    const e0 = veAnimState(TX({ anim: 'elastis' }), 5.02);
    expect(e0.scale).toBeLessThan(0.75);
    let over = false;
    for (let t = 5; t <= 5.5; t += 0.02) if (veAnimState(TX({ anim: 'elastis' }), t).scale > 1.01) over = true;
    expect(over).toBe(true); // easeOutElastic menembus 1 sebelum tenang
    expect(veAnimState(TX({ anim: 'elastis' }), 5.5).scale).toBe(1); // p klem 1 → tepat 1
  });

  it('glitch: getar terbatas, DETERMINISTIK per t, dan persis 0 di akhir jendela', () => {
    const mid = veAnimState(TX({ anim: 'glitch' }), 5.12);
    expect(Math.abs(mid.dx)).toBeGreaterThan(0); // awal animasi pasti bergetar
    expect(Math.abs(mid.dx)).toBeLessThanOrEqual(0.035 + 1e-9);
    // deterministik: t sama → hasil sama (pratinjau == hasil)
    expect(veAnimState(TX({ anim: 'glitch' }), 5.1234).dx)
      .toBe(veAnimState(TX({ anim: 'glitch' }), 5.1234).dx);
    expect(veAnimState(TX({ anim: 'glitch' }), 5.5).dx).toBe(0);
    expect(veAnimState(TX({ anim: 'glitch' }), 9).dx).toBe(0);
  });
});

describe('R123 — validasi medan baru (opsional; data lama sah)', () => {
  it('timeline default TANPA medan R123 — dan tetap sah', () => {
    const tl = TL();
    expect(validateVeditTimeline(tl, 30).ok).toBe(true);
    expect(tl.zoom).toBeUndefined();
    expect(tl.captions).toEqual([]);
  });

  it('zoom 1..2.5 sah; di luar rentang / jenis salah ditolak', () => {
    const bad = (over: Record<string, unknown>) => validateVeditTimeline({ ...TL(), ...over }, 30).ok === false;
    expect(validateVeditTimeline({ ...TL(), zoom: 1.25 }, 30).ok).toBe(true);
    expect(validateVeditTimeline({ ...TL(), zoom: 2.5 }, 30).ok).toBe(true);
    expect(bad({ zoom: 3 })).toBe(true);
    expect(bad({ zoom: 0.5 })).toBe(true);
    expect(bad({ zoom: 'besar' as never })).toBe(true);
  });

  it('karaoke takarir: boolean sah; jenis lain ditolak; data lama sah', () => {
    const caps = [{ id: 'c1', text: 'Halo', from: 1, to: 3, karaoke: true }];
    expect(validateVeditTimeline({ ...TL(), captions: caps }, 30).ok).toBe(true);
    const bad = [{ id: 'c1', text: 'Halo', from: 1, to: 3, karaoke: 'ya' as never }];
    expect(validateVeditTimeline({ ...TL(), captions: bad }, 30).ok).toBe(false);
    const lama = [{ id: 'c1', text: 'Halo', from: 1, to: 3 }];
    expect(validateVeditTimeline({ ...TL(), captions: lama }, 30).ok).toBe(true);
  });

  it('5 kunci transisi terdaftar (Gelap/Terang/Sapu/Geser/Lingkar) + animasi 8', () => {
    expect(VEDIT_TRANS.map((x) => x.key)).toEqual(['gelap', 'terang', 'sapu', 'geser', 'lingkar']);
    expect(VEDIT_TRANS_SEC).toBe(0.6);
    expect(validateVeditTimeline({ ...TL(), transIn: 'geser', transOut: 'lingkar' }, 30).ok).toBe(true);
    expect(validateVeditTimeline({ ...TL(), transIn: 'kilat' as never }, 30).ok).toBe(false);
  });
});

describe('R123 — struktur mesin & UI (berkas)', () => {
  it('kontrak: parseSrt + karaoke + zoom diekspor murni; anim elastis/glitch di mesin murni', () => {
    const s = src('../shared/vedit.ts');
    for (const m of ['export function parseSrt', 'export function veKaraokeWord', 'export function veKaraokeCount', 'zoom?: number', 'karaoke?: boolean', "case 'elastis'", "case 'glitch'"]) {
      expect(s, `penanda hilang: ${m}`).toContain(m);
    }
  });

  it('overlay: zoom digunakan di k; gradasi + karaoke + transisi baru dilukis', () => {
    const o = src('../src/lib/vedit-overlay.ts');
    for (const m of ['VEDIT_BG_GRADS', 'export function veBgFill', 'veBgFill(ctx, dims', '* zoom',
      'veKaraokeWord(cap, t)', "'#ffe066'", "tr.kind === 'geser'", "tr.kind === 'lingkar'"]) {
      expect(o, `penanda hilang: ${m}`).toContain(m);
    }
    // jangkar lama utuh (r122)
    expect(o).toContain('veAnimState(tx, t)');
    expect(o).toContain('drawTransCover(ctx, dims, veTransAmount(tl, t));');
    expect(o).toContain('if (!sticker && tx.bg) {');
  });

  it('UI: tab Klip/Warna/Efek + zoom + panel Takarir (SRT + karaoke) + ulangi + proyek', () => {
    const c = src('../src/components/VeditStudio.tsx');
    for (const m of ['ve-tabs', 'role="tab"', 'aria-label="Bagian suntingan klip"', 'EXPORT_ZOOMS', 'aria-label="Zoom video"',
      '{ k: \'takarir\' }', 'Impor SRT', 've-srt', 'doSrtImport', 'aria-label="Gaya takarir"', 'Karaoke',
      'Redo2', 'redoRef', 'saveProject', 'openProject', 'ocami-vedit', 'Buka proyek', 'g-biru', 'g-senja',
      'badges.push(`${tl.zoom}×`)']) {
      expect(c, `penanda hilang: ${m}`).toContain(m);
    }
    // jangkar lama utuh (r110-r122)
    for (const m of ['ve-fstrip', 've-play', 've-add', 've-quick', 've-tb-i', 've-tb-t', 've-stkgrid',
      've-pos3', 'dupText', 'dupCaption', 've-badges', 'EXPORT_BGS', 'outBg: expBg',
      'Transisi masuk', 'Efek layar', 'Putar &amp; balik', 'Balik ↔', 'Musik latar']) {
      expect(c, `jangkar lama hilang: ${m}`).toContain(m);
    }
  });

  it('CSS: tab + textarea SRT + titik gradasi', () => {
    const css = src('../src/styles/app.css');
    for (const m of ['.ve-tabs {', '.ve-tab {', '.ve-tab.on', '.ve-srt {', '.ve-grad {']) {
      expect(css, `penanda hilang: ${m}`).toContain(m);
    }
  });
});

describe('R123 — regresi kontrak v1', () => {
  it('medan baru opsional: overlaysAt/veditOutSec tak tersentuh untuk data lama', () => {
    const tl = TL();
    expect(overlaysAt(tl, 1)).toEqual({ texts: [], captions: [], shapes: [] });
    expect(veditOutSec(tl)).toBe(30);
    expect(validateVeditTimeline({ ...tl, zoom: 1.25, speed: 1.5 }, 30).ok).toBe(true);
    expect(veditOutSec({ ...tl, speed: 1.5, zoom: 2 })).toBe(20); // zoom TIDAK mengubah durasi
  });

  it('versi naik: APP 3.14, paket 3.0.5, service worker v37', () => {
    expect(APP_VERSION).toBe('3.14');
    expect(JSON.parse(src('../package.json')).version).toBe('3.0.5');
    expect(src('../public/sw.js')).toContain("const VERSION = 'v37'");
  });
});
R123EOF
echo "   [OK] tests/r123-openreel5.test.ts"

echo "== 2. tambalan terarah (python; idempoten — melompati yang sudah ditempa) =="
python3 - <<'PYEOF'
import io, sys

def patch(path, pairs):
    s = io.open(path, encoding='utf-8').read()
    changed = False
    for old, new in pairs:
        if old in s:
            s = s.replace(old, new)
            changed = True
        elif new not in s:
            sys.exit('GAGAL ' + path + ': jangkar tidak ketemu: ' + repr(old[:90]))
    io.open(path, 'w', encoding='utf-8').write(s)
    print('   [OK] ' + path + ('' if changed else ' (sudah ditempa)'))

# --- Naik versi: settings.ts (APP 3.13 -> 3.14) ---
patch('src/lib/settings.ts', [
  ("export const APP_VERSION = '3.13';",
   "export const APP_VERSION = '3.14'; // R123: EDITOR PASS 5 (port OpenReel lagi) — takarir karaoke (kata-demi-kata), IMPOR SRT, simpan/buka proyek (.json), zoom video, latar gradasi, animasi Elastis & Glitch, transisi Geser & Lingkar, tombol ULANGI (redo); UI diringkas: panel klip dipecah jadi tab Klip/Warna/Efek + teks menu diringkas. Naik 3.13 -> 3.14."),
])

# --- Naik versi: package.json (3.0.4 -> 3.0.5) ---
patch('package.json', [
  ('"version": "3.0.4",', '"version": "3.0.5",'),
])

# --- 14 uji lama: asersi versi naik (lemah — sudah ada = lewat) ---
BODY = [
    ("expect(APP_VERSION).toBe('3.13')", "expect(APP_VERSION).toBe('3.14')"),
    (".version).toBe('3.0.4')", ".version).toBe('3.0.5')"),
    ('"version": "3.0.4"', '"version": "3.0.5"'),
    ("APP_VERSION = '3.13'", "APP_VERSION = '3.14'"),
]
# --- judul uji jujur menyebut R123 (kosmetik, lemah) ---
TITLES = [
    ("it('versi naik (R122: kini APP 3.13, paket 3.0.4, service worker v37 — animasi, transisi, bentuk)', () => {",
     "it('versi naik (R123: kini APP 3.14, paket 3.0.5, SW v37 — karaoke, SRT, proyek, zoom; R122: 3.13 animasi, transisi, bentuk)', () => {"),
    ("it('APP 3.13, paket 3.0.4, service worker v37 (R122: animasi, transisi, bentuk)', () => {",
     "it('APP 3.14, paket 3.0.5, SW v37 (R123: karaoke, SRT, proyek, zoom; R122: animasi, transisi, bentuk)', () => {"),
    ("it('versi naik (R122: kini 3.0.4 / SW v37 / APP 3.13 — animasi, transisi, bentuk)', () => {",
     "it('versi naik (R123: kini 3.0.5 / SW v37 / APP 3.14 — karaoke, SRT, proyek, zoom; R122: animasi, transisi, bentuk)', () => {"),
    ("it('versi naik: package.json 3.0.4, SW v37, APP_VERSION 3.13', () => {",
     "it('versi naik: package.json 3.0.5, SW v37, APP_VERSION 3.14 (R123: karaoke, SRT, proyek, zoom)', () => {"),
    ("it('versi naik: paket 3.0.4 · APP 3.13 · SW tetap v37', () => {",
     "it('versi naik: paket 3.0.5 · APP 3.14 · SW tetap v37 (R123: karaoke, SRT, proyek, zoom)', () => {"),
    ("describe('R120 — versi naik (paket 3.0.4 · APP 3.13 · SW tetap v37)', () => {",
     "describe('R120 — versi naik (R123: paket 3.0.5 · APP 3.14 · SW tetap v37 — karaoke, SRT, proyek, zoom)', () => {"),
    ("R122: 3.13 — animasi, transisi, bentuk)', () => {",
     "R122: 3.13 — animasi, transisi, bentuk; R123: 3.14 — karaoke, SRT, proyek, zoom)', () => {"),
]
# --- uji r122: daftar anim 6 -> 8 & trans 3 -> 5 (R123 menambah) ---
R122_ANIM = (
    "expect(VEDIT_ANIMS.map((a) => a.key)).toEqual(['pop', 'naik', 'samping', 'fade', 'ketik', 'mantul']);",
    "expect(VEDIT_ANIMS.map((a) => a.key)).toEqual(['pop', 'naik', 'samping', 'fade', 'ketik', 'mantul', 'elastis', 'glitch']); // R123: +2",
)
R122_TR_OLD = "it('3 kunci transisi terdaftar (Gelap/Terang/Sapu)', () => {\n    expect(VEDIT_TRANS.map((x) => x.key)).toEqual(['gelap', 'terang', 'sapu']);"
R122_TR_NEW = "it('5 kunci transisi terdaftar (Gelap/Terang/Sapu/Geser/Lingkar — R123 menambah 2)', () => {\n    expect(VEDIT_TRANS.map((x) => x.key)).toEqual(['gelap', 'terang', 'sapu', 'geser', 'lingkar']);"

OLD_TESTS = ['tests/r98-lapangan.test.ts', 'tests/r103-uinav.test.ts', 'tests/r106-frontlayer.test.ts',
             'tests/r107-qlfocus.test.ts', 'tests/r108-closefront.test.ts', 'tests/r110-vedit-timeline.test.ts',
             'tests/r111-capcutfeel.test.ts', 'tests/r116-editorbridge.test.ts', 'tests/r117-portopenreel.test.ts',
             'tests/r118-galeritanggal.test.ts', 'tests/r119-antikilat.test.ts', 'tests/r120-sticky-vedit.test.ts',
             'tests/r121-vedit-perfekt.test.ts', 'tests/r122-openreel4.test.ts']
for f in OLD_TESTS:
    s = io.open(f, encoding='utf-8').read()
    for lama, baru in BODY + TITLES:
        s = s.replace(lama, baru)
    if f == 'tests/r122-openreel4.test.ts':
        # daftar anim 6 -> 8 (idempoten: sudah baru = lewat, tak ketemu = gagal)
        if R122_ANIM[0] in s:
            s = s.replace(*R122_ANIM)
        elif R122_ANIM[1] not in s:
            sys.exit('GAGAL r122: daftar anim tak ketemu')
        # daftar trans 3 -> 5 + judulnya (idempoten)
        if R122_TR_OLD in s:
            s = s.replace(R122_TR_OLD, R122_TR_NEW)
        elif R122_TR_NEW not in s:
            sys.exit('GAGAL r122: daftar trans tak ketemu')
    io.open(f, 'w', encoding='utf-8').write(s)
    print('   [OK] ' + f)

# POST-CHECK ketat: tak boleh ada lagi asersi versi lama di 14 uji itu
for f in OLD_TESTS:
    s = io.open(f, encoding='utf-8').read()
    for sisa in ("toBe('3.13')", "toBe('3.0.4')", '"version": "3.0.4"', "APP_VERSION = '3.13'",
                 "toEqual(['pop', 'naik', 'samping', 'fade', 'ketik', 'mantul']);",
                 "toEqual(['gelap', 'terang', 'sapu']);"):
        if sisa in s:
            sys.exit('GAGAL ' + f + ' masih memuat versi/daftar lama: ' + sisa)
print('   [OK] semua tambalan terarah R123 selesai (post-check lolos)')
PYEOF
[ $? -eq 0 ] || DIE "tambalan terarah gagal — lihat pesan di atas (jangkar berubah?)"

echo "== 3. pintu cepat: asersi isi (semua harus ketemu) =="
grep -q "APP_VERSION = '3.14'" src/lib/settings.ts || DIE "APP_VERSION bukan 3.14"
grep -q '"version": "3.0.5"' package.json || DIE "versi paket bukan 3.0.5"
grep -qF 'export function parseSrt' shared/vedit.ts || DIE "kontrak: impor SRT hilang"
grep -qF 'export function veKaraokeWord' shared/vedit.ts || DIE "kontrak: karaoke hilang"
grep -qF 'export function veKaraokeCount' shared/vedit.ts || DIE "kontrak: hitung kata karaoke hilang"
grep -qF 'zoom?: number' shared/vedit.ts || DIE "kontrak: zoom hilang"
grep -qF 'karaoke?: boolean' shared/vedit.ts || DIE "kontrak: karaoke takarir hilang"
grep -qF "case 'elastis'" shared/vedit.ts || DIE "kontrak: animasi elastis hilang"
grep -qF "case 'glitch'" shared/vedit.ts || DIE "kontrak: animasi glitch hilang"
grep -qF "'lingkar'" shared/vedit.ts || DIE "kontrak: transisi lingkar hilang"
grep -qF 'export const VEDIT_BG_GRADS' src/lib/vedit-overlay.ts || DIE "mesin: latar gradasi hilang"
grep -qF 'export function veBgFill' src/lib/vedit-overlay.ts || DIE "mesin: veBgFill hilang"
grep -qF 'veBgFill(ctx, dims' src/lib/vedit-overlay.ts || DIE "mesin: latar tak dipakai di bingkai"
grep -qF '* zoom' src/lib/vedit-overlay.ts || DIE "mesin: zoom tak diterapkan pada bingkai video"
grep -qF 'veKaraokeWord(cap, t)' src/lib/vedit-overlay.ts || DIE "mesin: karaoke tak dilukis"
grep -qF "tr.kind === 'geser'" src/lib/vedit-overlay.ts || DIE "mesin: transisi geser hilang"
grep -qF "tr.kind === 'lingkar'" src/lib/vedit-overlay.ts || DIE "mesin: transisi lingkar hilang"
grep -qF 'drawTransCover(ctx, dims, veTransAmount(tl, t));' src/lib/vedit-overlay.ts || DIE "mesin: tutupan transisi lama hilang"
grep -qF 'if (!sticker && tx.bg) {' src/lib/vedit-overlay.ts || DIE "mesin: jangkar stiker lama hilang"
grep -qF 've-tabs' src/components/VeditStudio.tsx || DIE "editor: tab panel klip hilang"
grep -qF 'aria-label="Bagian suntingan klip"' src/components/VeditStudio.tsx || DIE "editor: tabpanel tak berlabel"
grep -qF 'EXPORT_ZOOMS' src/components/VeditStudio.tsx || DIE "editor: chips zoom hilang"
grep -qF 'aria-label="Zoom video"' src/components/VeditStudio.tsx || DIE "editor: label zoom hilang"
grep -qF "{ k: 'takarir' }" src/components/VeditStudio.tsx || DIE "editor: panel Takarir hilang"
grep -qF 'doSrtImport' src/components/VeditStudio.tsx || DIE "editor: impor SRT hilang"
grep -qF 'aria-label="Gaya takarir"' src/components/VeditStudio.tsx || DIE "editor: chip karaoke hilang"
grep -qF 've-srt' src/components/VeditStudio.tsx || DIE "editor: textarea SRT hilang"
grep -qF 'Redo2' src/components/VeditStudio.tsx || DIE "editor: tombol ulangi hilang"
grep -qF 'redoRef' src/components/VeditStudio.tsx || DIE "editor: tumpukan ulangi hilang"
grep -qF 'saveProject' src/components/VeditStudio.tsx || DIE "editor: simpan proyek hilang"
grep -qF 'openProject' src/components/VeditStudio.tsx || DIE "editor: buka proyek hilang"
grep -qF 'ocami-vedit' src/components/VeditStudio.tsx || DIE "editor: penanda berkas proyek hilang"
grep -qF 'g-biru' src/components/VeditStudio.tsx || DIE "editor: latar gradasi biru hilang"
grep -qF 'badges.push(`' src/components/VeditStudio.tsx || DIE "editor: lencana hilang"
grep -qF "badges.push('Transisi')" src/components/VeditStudio.tsx || DIE "editor: lencana transisi lama hilang"
grep -qF 'aria-label="Animasi teks"' src/components/VeditStudio.tsx || DIE "editor: panel animasi lama hilang"
grep -qF 'addCaption' src/components/VeditStudio.tsx || DIE "editor: takarir baru hilang"
grep -qF 'addSticker' src/components/VeditStudio.tsx || DIE "editor: stiker lama hilang"
grep -qF 'outBg: expBg' src/components/VeditStudio.tsx || DIE "editor: latar tak diteruskan ke mesin"
grep -qF '.ve-tabs {' src/styles/app.css || DIE "css: tab hilang"
grep -qF '.ve-tab {' src/styles/app.css || DIE "css: tombol tab hilang"
grep -qF '.ve-srt {' src/styles/app.css || DIE "css: textarea SRT hilang"
grep -qF '.ve-grad {' src/styles/app.css || DIE "css: titik gradasi hilang"
grep -qF '.ve-row.s { height: 34px; }' src/styles/app.css || DIE "css: jalur bentuk lama hilang"
grep -qF "expect(APP_VERSION).toBe('3.14')" tests/r123-openreel5.test.ts || DIE "uji baru R123 tak memuat asersi versi"
# CATATAN: r110 memakai gaya pembaca-berkas — toContain("APP_VERSION = '…'")
# dan toContain('"version": "…"') — BUKAN expect(APP_VERSION).toBe('…').
# (Bugfix R123: asersi lama mengecek pola toBe yang tak pernah ada di r110.)
grep -qF "APP_VERSION = '3.14'" tests/r110-vedit-timeline.test.ts || DIE "uji lama r110 belum naik versi (APP)"
grep -qF '"version": "3.0.5"' tests/r110-vedit-timeline.test.ts || DIE "uji lama r110 belum naik versi (paket)"
grep -qF "expect(APP_VERSION).toBe('3.14')" tests/r122-openreel4.test.ts || DIE "uji r122 belum naik versi"
echo "   [OK] semua asersi isi lolos"

echo "== 4. uji penuh (suite penuh; dist editor ada di VPS — semua harus hijau) =="
npx vitest run > .r123-uji.log 2>&1
UJI=$?
tail -6 .r123-uji.log
[ $UJI -eq 0 ] || DIE "suite uji merah — lihat .r123-uji.log (jangan deploy)"
echo "   [OK] suite hijau"

echo "== 5. push sumber ke GitHub (sinkron) =="
echo "    (jawab 'y' saat konfirmasi scan rahasia)"
bash up-gh.sh || DIE "push GitHub gagal — cek koneksi lalu ulangi skrip ini (aman diulang)"

echo "== 6. build + deploy =="
npm run deploy || DIE "deploy gagal — cek koneksi ke dash.cloudflare.com lalu ulangi skrip ini (aman diulang)"
echo "   [OK] deploy selesai — paket 3.0.5 · APP 3.14 · SW v37"

echo "== 7. verifikasi produksi (best-effort — propagasi CDN bisa molor ±1 menit) =="
for U in "https://ocami.alfurqon.or.id/" "https://ocami.alfurqon.or.id/editor/" "https://ocami.alfurqon.or.id/sw.js"; do
  KODE="$(curl -s -o /dev/null -w '%{http_code}' --max-time 25 "$U" 2>/dev/null || echo gagal)"
  echo "   [$KODE] $U"
done

echo ""
echo "[SELESAI] R123 terpasang — editor video pass 5 (port OpenReel + peringkas):"
echo "  - TAKARIR KARAOKE: kata disorot satu-satu mengikuti waktu (chip Gaya"
echo "    takarir di panel sunting takarir) — pratinjau & hasil sama."
echo "  - IMPOR SRT: alat Takarir → tempel isi berkas .srt → semua takarir"
echo "    dibuat sekaligus lengkap jendela waktunya (takarir baru tetap ada)."
echo "  - SIMPAN/BUKA PROYEK: lembar Ekspor → unduh .json / buka lagi di"
echo "    video yang sama (suntingan dipulihkan utuh)."
echo "  - ZOOM VIDEO 1×/1,25×/1,5×/2× di tab Klip (lencana di panggung)."
echo "  - ANIMASI +Elastis & Glitch (jadi 8); TRANSISI +Geser & Lingkar"
echo "    (jadi 5). LATAR HASIL +Gradasi Biru/Senja. Tombol ULANGI di kepala."
echo "  - UI DIRINGKAS: panel klip dibagi TAB Klip/Warna/Efek (semua kontrol"
echo "    lama tetap ada); teks menu & petunjuk diringkas."
echo "  - Versi: paket 3.0.5 · APP 3.14 · SW v37 — restart aplikasi 1-2x bila"
echo "    tampilan belum berganti (Ctrl+Shift+R di PC)."
echo "Sisa kerja manual: rm -f .r123-uji.log  (opsional, hanya merapikan)"
