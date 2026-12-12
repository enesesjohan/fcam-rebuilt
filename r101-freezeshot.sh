#!/usr/bin/env bash
# =============================================================================
# R101 FREEZE-SHOT — "kamera zoom sendiri ±2 dtk saat memotret" (beberapa HP)
#
# Akar (hasil analisa, terkonfirmasi lapangan): jalur jepret R75 memindahkan
# kanvas kecil abu-abu ( getImageData ) + pencocokan isi WYSIWYG (NCC) +
# encode JPEG ke WORKER (stillworker.ts) — thread utama bebas, form ulas
# muncul lebih cepat. 2) FREEZE-SHOT: frame bekuan dari kanvas base ditampilkan
#   SEBELUM sensor direkonfigurasi (takePhoto/bump), sehingga lompatan FOV
#   ("zoom sendiri") tidak pernah terlihat; pengguna melihat: jepret → foto
#   beku → form. Chip "Memproses…" menandai kerja yang disengaja. 3) Pemanasan
#   worker + chunk layar ulas saat layar kamera dibuka (biaya muat pertama
#   tidak kena di momen rana). 4) Jalur lama utuh utk lingkungan tanpa worker
#   (WebView tua) — hasil foto TIDAK berubah (jaminan WYSIWYG R88 tetap).
#
# IDEMPOTEN: boleh dijalankan berulang — tiap langkah [OK]/[SKIP].
# GATE: tsc + vitest merah → deploy DIBATALKAN otomatis.
# =============================================================================
set -u
cd /opt/fcam-rebuilt || exit 1

DIE(){ echo "   [STOP] $1 — deploy DIBATALKAN"; exit 1; }

echo "== 1. tulis berkas baru: worker pasca-jepret + jembatan + uji =="
mkdir -p src/camera tests
cat > src/camera/stillworker.ts <<'R101EOF'
// R101: WORKER PASCA-JEPRET — pencocokan isi WYSIWYG (NCC) dan encode JPEG
// pindah ke luar thread utama. Akar keluhan lapangan: setelah rana ditekan,
// pratinjau "zoom sendiri" ±2 dtk lalu form baru muncul — rekonfigurasi sensor
// (bump/takePhoto) + pencocokan isi + encode JPEG berat semuanya di thread
// utama. Kini: thread utama segera menampilkan frame beku (freeze-shot R101),
// worker menghitung NCC + JPEG, form muncul lebih cepat, UI tak tersendat.
//
// Protokol (jembatan di stillpipe.ts):
//   IN  { id, kind:'match',  base:ImageBitmap, still:ImageBitmap } — bitmap
//       KECIL hasil pengecilan di thread utama (≤128/≤512px, rumus k sama
//       dengan canvasGray lama). Piksel dibaca DI SINI (getImageData worker),
//       lalu matchViewfinder (modul murni, uji penuh r88).
//   IN  { id, kind:'encode', bmp:ImageBitmap, q:number } — JPEG via
//       OffscreenCanvas.convertToBlob.
//   OUT { id, ...hasil } atau { id, err } — pemanggil selalu punya jalur
//       fallback di thread utama; kegagalan dilaporkan jujur, tak pernah
//       membisukan hasil.
// Bitmap yang diterima DITUTUP (close) setelah dipakai agar memori bebas;
// bitmap balasan tak perlu — hasil match berupa rect angka saja.
import { grayFromRgba, matchViewfinder, type GrayImg } from './wysiwyg';

type Req =
  | { id: number; kind: 'match'; base: ImageBitmap; still: ImageBitmap }
  | { id: number; kind: 'encode'; bmp: ImageBitmap; q: number };

const ctx = self as unknown as {
  onmessage: ((ev: MessageEvent<Req>) => void) | null;
  postMessage: (m: unknown) => void;
};

/** Bitmap kecil → citra abu-abu (rumus SAMA dgn canvasGray thread utama —
 *  lihat grayFromRgba di wysiwyg.ts). null bila lingkungan tak sanggup. */
function toGray(bmp: ImageBitmap, maxDim: number): GrayImg | null {
  try {
    const k = Math.min(1, maxDim / Math.max(bmp.width, bmp.height));
    const w = Math.max(1, Math.round(bmp.width * k));
    const h = Math.max(1, Math.round(bmp.height * k));
    const oc = new OffscreenCanvas(w, h);
    const g = oc.getContext('2d', { willReadFrequently: true }) as OffscreenCanvasRenderingContext2D | null;
    if (!g) return null;
    g.drawImage(bmp, 0, 0, w, h);
    const d = g.getImageData(0, 0, w, h).data;
    return { data: grayFromRgba(d, w, h), w, h };
  } catch { return null; }
}

ctx.onmessage = async (ev: MessageEvent<Req>) => {
  const msg = ev.data;
  try {
    if (msg.kind === 'match') {
      const gB = toGray(msg.base, 128);
      const gS = toGray(msg.still, 512);
      msg.base.close();
      msg.still.close();
      if (!gB || !gS) { ctx.postMessage({ id: msg.id, err: 'gray' }); return; }
      const m = matchViewfinder(gB, gS);
      ctx.postMessage({ id: msg.id, ok: m.ok, score: m.score, rot: m.rot, x: m.x, y: m.y, w: m.w, h: m.h, gw: gS.w, gh: gS.h });
      return;
    }
    if (msg.kind === 'encode') {
      const oc = new OffscreenCanvas(msg.bmp.width, msg.bmp.height);
      const g = oc.getContext('2d') as OffscreenCanvasRenderingContext2D | null;
      if (!g) { msg.bmp.close(); ctx.postMessage({ id: msg.id, err: 'ctx' }); return; }
      g.drawImage(msg.bmp, 0, 0);
      msg.bmp.close();
      const blob = await oc.convertToBlob({ type: 'image/jpeg', quality: Math.min(1, Math.max(0.05, msg.q)) });
      ctx.postMessage({ id: msg.id, blob });
      return;
    }
    ctx.postMessage({ id: (msg as { id: number }).id, err: 'kind' });
  } catch (e) {
    ctx.postMessage({ id: (msg as { id: number }).id, err: String((e as Error)?.message ?? e) });
  }
};
R101EOF
[ $? -eq 0 ] || DIE "gagal menulis stillworker.ts"

cat > src/camera/stillpipe.ts <<'R101EOF'
// R101: JEMBATAN WORKER PASCA-JEPRET (thread utama) — satu worker untuk
// seluruh sesi: NCC WYSIWYG + encode JPEG berjalan di luar thread utama
// supaya UI (freeze-shot, chip proses, form ulas) tetap responsif di HP
// lambat. Biaya start worker dipanaskan lebih awal (prewarmWorker dari
// layar kamera), bukan di momen rana ditekan.
//
// Kejujuran fallback — prinsip R88 tetap berlaku (hasil TIDAK PERNAH lebih
// sempit dari pratinjau):
//  - worker tak tersedia (WebView tua / tanpa createImageBitmap) →
//    'unavailable' → useCamera memakai jalur NCC thread-utama lama;
//  - worker menjawab "tidak sanggup" (err) → 'unavailable' juga;
//  - worker MACET (lewat 2 dtk) → 'timeout' → pemanggil memakai base
//    (aman) dan worker DITANDAI tidak dipercaya utk sisa sesi — tanpa
//    penalti menunggu berulang di tiap jepretan.
export type MatchReply = {
  ok: boolean; score: number; rot: 0 | 1 | 2 | 3;
  x: number; y: number; w: number; h: number; // ruang abu-abu still (keluaran matchViewfinder)
  gw: number; gh: number;                     // dimensi abu-abu still utk skala ke ruang penuh
};
export type MatchOut = MatchReply | 'unavailable' | 'timeout';

let worker: Worker | null | undefined; // undefined = belum dicoba; null = mustahil dibuat
let distrust = false;                  // sekali macet → sisa sesi tanpa worker
let seq = 0;
const pending = new Map<number, { res: (d: any) => void; timer: number }>();
const TIMEOUT_MS = 2000;

function ensureWorker(): Worker | null {
  if (worker !== undefined) return worker;
  worker = null;
  try {
    if (typeof Worker === 'undefined' || typeof createImageBitmap === 'undefined') return null;
    const w = new Worker(new URL('./stillworker.ts', import.meta.url), { type: 'module' });
    w.onmessage = (ev: MessageEvent) => {
      const d = ev.data as { id: number };
      const p = pending.get(d.id);
      if (!p) return;
      pending.delete(d.id);
      window.clearTimeout(p.timer);
      p.res(d);
    };
    w.onerror = () => { /* galat skrip worker → pemanggil kena timeout/fallback */ };
    worker = w;
  } catch { worker = null; }
  return worker;
}

/** Kirim satu permintaan dgn id unik; balasan pertama utk id itu yang menang,
 *  lewat batas waktu → null (dan worker ditandai tidak dipercaya). */
function call(payload: Record<string, unknown>, transfer: Transferable[], ms: number): Promise<any> {
  const w = ensureWorker();
  if (!w || distrust) return Promise.resolve(null);
  const id = ++seq;
  return new Promise((res) => {
    const timer = window.setTimeout(() => {
      pending.delete(id);
      distrust = true; // R101: tanpa penalti berulang di jepretan berikutnya
      res(null);
    }, ms);
    pending.set(id, { res, timer });
    try { w.postMessage({ ...payload, id }, transfer); }
    catch { pending.delete(id); window.clearTimeout(timer); res(null); }
  });
}

/** Kanvas kecil hasil pengecilan — rumus k SAMA dgn canvasGray lama supaya
 *  dimensi abu-abu (gw/gh) identik dgn jalur thread-utama. Tanpa getImageData
 *  di thread utama (itulah biaya yang ingin dipindah ke worker). */
function scaleSmall(c: HTMLCanvasElement, maxDim: number): HTMLCanvasElement | null {
  try {
    if (!c.width || !c.height) return null;
    const k = Math.min(1, maxDim / Math.max(c.width, c.height));
    const w = Math.max(1, Math.round(c.width * k));
    const h = Math.max(1, Math.round(c.height * k));
    const t = document.createElement('canvas');
    t.width = w; t.height = h;
    t.getContext('2d')!.drawImage(c, 0, 0, w, h);
    return t;
  } catch { return null; }
}

/** NCC WYSIWYG di worker: thread utama hanya mengecilkan kanvas lalu
 *  MENGTRANSFER bitmap kecil (zero-copy) — piksel dibaca di worker. */
export async function workerStillMatch(baseC: HTMLCanvasElement, stillC: HTMLCanvasElement): Promise<MatchOut> {
  const w = ensureWorker();
  if (!w || distrust) return 'unavailable';
  try {
    const bB = scaleSmall(baseC, 128);
    const bS = scaleSmall(stillC, 512);
    if (!bB || !bS) return 'unavailable';
    const [ib, is] = await Promise.all([createImageBitmap(bB), createImageBitmap(bS)]);
    const d = await call({ kind: 'match', base: ib, still: is }, [ib, is], TIMEOUT_MS);
    if (!d) return 'timeout';
    if (d.err) return 'unavailable';
    const m = d as { ok: boolean; score: number; rot: 0 | 1 | 2 | 3; x: number; y: number; w: number; h: number; gw: number; gh: number };
    if (typeof m.gw !== 'number' || !(m.gw > 0) || typeof m.gh !== 'number' || !(m.gh > 0)) return 'unavailable';
    return m;
  } catch { return 'unavailable'; }
}

/** Encode JPEG di worker (OffscreenCanvas.convertToBlob) — bitmap penuh
 *  DITRANSFER (zero-copy). null → pemanggil memakai canvasBlob (toBlob)
 *  seperti dulu; foto tidak pernah hilang karena worker. */
export async function workerEncodeBlob(c: HTMLCanvasElement, q: number): Promise<Blob | null> {
  const w = ensureWorker();
  if (!w || distrust) return null;
  try {
    const bmp = await createImageBitmap(c);
    const d = await call({ kind: 'encode', bmp, q }, [bmp], TIMEOUT_MS);
    if (!d || d.err || !(d.blob instanceof Blob)) return null;
    return d.blob as Blob;
  } catch { return null; }
}

/** Panaskan worker saat layar kamera dibuka — start ~puluhan ms tak kena
 *  di momen rana ditekan. */
export function prewarmWorker(): void { ensureWorker(); }
R101EOF
[ $? -eq 0 ] || DIE "gagal menulis stillpipe.ts"
echo "   [OK] stillworker.ts + stillpipe.ts"

cat > tests/r101-freezeshot.test.ts <<'R101EOF'
// R101: uji murni freeze-shot (tanpa DOM):
//  (1) grayFromRgba — rumus luminansi BERSAMA thread-utama/worker; paritas
//      persis dgn rumus lama canvasGray (jika rumus berubah di salah satu
//      sisi, hasil NCC main vs worker akan menyimpang — uji ini pagar-nya);
//  (2) matchRectScaled — skala rect ruang-abu → ruang still penuh, paritas
//      dgn hitungan kx/ky lama di stillViaMatch (incl. kasus identitas dan
//      alur matchViewfinder → skala yang dipakai crop kanvas).
import { describe, expect, it } from 'vitest';
import { grayFromRgba, matchRectScaled } from '../src/camera/wysiwyg';

describe('R101 grayFromRgba (rumus bersama main/worker)', () => {
  it('warna dasar: merah/hijau/biru/abu → luminansi BT.601', () => {
    const d = new Uint8ClampedArray([
      255, 0, 0, 255,
      0, 255, 0, 255,
      0, 0, 255, 255,
      128, 128, 128, 255,
    ]);
    const g = grayFromRgba(d, 4, 1);
    expect(g.length).toBe(4);
    expect(g[0]).toBeCloseTo(0.299 * 255, 4);
    expect(g[1]).toBeCloseTo(0.587 * 255, 4);
    expect(g[2]).toBeCloseTo(0.114 * 255, 4);
    expect(g[3]).toBeCloseTo(0.299 * 128 + 0.587 * 128 + 0.114 * 128, 4);
  });

  it('paritas persis dgn rumus lama canvasGray pada 500 piksel acak', () => {
    let s = 12345 >>> 0;
    const rnd = () => { s = (s * 1664525 + 1013904223) >>> 0; return s / 4294967296; };
    const d = new Uint8ClampedArray(500 * 4);
    for (let i = 0; i < 500; i++) {
      d[i * 4] = rnd() * 256; d[i * 4 + 1] = rnd() * 256; d[i * 4 + 2] = rnd() * 256; d[i * 4 + 3] = 255;
    }
    const g = grayFromRgba(d, 500, 1);
    const lama = new Float32Array(500);
    for (let i = 0; i < 500; i++) lama[i] = 0.299 * d[i * 4] + 0.587 * d[i * 4 + 1] + 0.114 * d[i * 4 + 2];
    for (let i = 0; i < 500; i++) expect(g[i]).toBe(lama[i]); // identik bit-per-bit
  });

  it('panjang keluaran = w×h (grid 4×3)', () => {
    const d = new Uint8ClampedArray(4 * 3 * 4);
    const g = grayFromRgba(d, 4, 3);
    expect(g.length).toBe(12);
  });
});

describe('R101 matchRectScaled (paritas kx/ky lama di stillViaMatch)', () => {
  it('skala linier: rect ruang-512 → ruang still 4032×3024', () => {
    const r = matchRectScaled(10, 20, 128, 96, 512, 384, 4032, 3024);
    const kx = 4032 / 512, ky = 3024 / 384;
    expect(r.x).toBeCloseTo(10 * kx, 6);
    expect(r.y).toBeCloseTo(20 * ky, 6);
    expect(r.w).toBeCloseTo(128 * kx, 6);
    expect(r.h).toBeCloseTo(96 * ky, 6);
  });

  it('identitas bila dimensi abu = dimensi still', () => {
    const r = matchRectScaled(3, 5, 100, 50, 800, 600, 800, 600);
    expect(r.x).toBe(3); expect(r.y).toBe(5); expect(r.w).toBe(100); expect(r.h).toBe(50);
  });

  it('alur utuh: rect matchViewfinder ruang-abu → rect crop kanvas (matematika lama)', () => {
    const m = { x: 16, y: 9, w: 480, h: 270 };
    const gS = { w: 512, h: 288 };
    const stillC = { w: 1920, h: 1080 };
    const r = matchRectScaled(m.x, m.y, m.w, m.h, gS.w, gS.h, stillC.w, stillC.h);
    const kx = stillC.w / gS.w, ky = stillC.h / gS.h;
    expect(r.x).toBeCloseTo(m.x * kx, 8);
    expect(r.y).toBeCloseTo(m.y * ky, 8);
    expect(r.w).toBeCloseTo(m.w * kx, 8);
    expect(r.h).toBeCloseTo(m.h * ky, 8);
    // batas penolakan lama: crop ≥98% bidangan base diterima, lebih sempit ditolak (base menang)
    const baseC = { width: 960, height: 540 };
    const tolak = r.w < baseC.width * 0.98 || r.h < baseC.height * 0.98;
    expect(tolak).toBe(false); // rect hampir-penuh (1800×1012) jelas meliputi base 960×540
    const sempit = matchRectScaled(100, 56, 96, 54, gS.w, gS.h, stillC.w, stillC.h);
    expect(sempit.w < baseC.width * 0.98).toBe(true); // crop kecil → ditolak, sesuai aturan R88
  });
});
R101EOF
[ $? -eq 0 ] || DIE "gagal menulis tests/r101-freezeshot.test.ts"
echo "   [OK] tests/r101-freezeshot.test.ts"

echo "== 2. fondasi murni wysiwyg.ts (grayFromRgba + matchRectScaled) =="
if grep -q "grayFromRgba" src/camera/wysiwyg.ts 2>/dev/null; then
  echo "   [SKIP] sudah ada"
else
cat >> src/camera/wysiwyg.ts <<'R101EOF'

// ---- R101: fondasi bersama freeze-shot (thread utama ↔ worker pasca-jepret) ----

/** Luminansi BT.601 dari piksel RGBA — DIPAKAI BERSAMA thread utama (canvasGray
 *  di useCamera) dan worker pasca-jepret (stillworker.ts). Satu rumus = hasil
 *  pencocokan NCC identik di kedua jalur. Murni — diuji di
 *  tests/r101-freezeshot.test.ts (paritas dgn rumus lama canvasGray). */
export function grayFromRgba(d: Uint8ClampedArray | Uint8Array, w: number, h: number): Float32Array {
  const out = new Float32Array(w * h);
  for (let i = 0; i < out.length; i++) out[i] = 0.299 * d[i * 4] + 0.587 * d[i * 4 + 1] + 0.114 * d[i * 4 + 2];
  return out;
}

/** Skala rect hasil matchViewfinder (ruang abu-abu gw×gh) → ruang still penuh
 *  (stillW×stillH). Paritas PERSIS dgn hitungan kx/ky lama di stillViaMatch —
 *  kini dipanggil useCamera untuk rect dari worker. Murni — diuji. */
export function matchRectScaled(x: number, y: number, w: number, h: number, gw: number, gh: number, stillW: number, stillH: number): { x: number; y: number; w: number; h: number } {
  const kx = stillW / gw, ky = stillH / gh;
  return { x: x * kx, y: y * ky, w: w * kx, h: h * ky };
}
R101EOF
  [ $? -eq 0 ] || DIE "gagal menambah blok R101 di wysiwyg.ts"
  echo "   [OK] blok R101 ditambahkan"
fi

echo "== 3. vitest abai salinan .gh-pak (sisa pagar R100-2, kalau belum) =="
if grep -q "gh-pak" vitest.config.ts 2>/dev/null; then
  echo "   [SKIP] sudah ada"
else
  node -e '
const fs = require("fs");
const p = "vitest.config.ts";
let s = fs.readFileSync(p, "utf8");
const old = "    exclude: [...configDefaults.exclude, \x27scripts/**\x27],";
const neu = "    exclude: [...configDefaults.exclude, \x27scripts/**\x27, \x27**/.gh-pak/**\x27], // R100-2: salinan push (up-gh) tak mengotori uji";
if (!s.includes(old)) { console.error("   [GAGAL] anchor exclude tidak ditemukan"); process.exit(1); }
fs.writeFileSync(p, s.replace(old, neu));
console.log("   [OK] exclude .gh-pak ditambahkan");
' || DIE "vitest.config.ts"
fi

echo "== 4. pasang R101 ke useCamera.ts + CameraScreen.tsx + app.css (berancker) =="
rm -rf .r101-work && mkdir -p .r101-work

# ---- uc-1: impor stillpipe + rumus bersama ----
cat > .r101-work/uc-1.old <<'R101EOF'
import { matchViewfinder, type GrayImg } from './wysiwyg'; // R88: verifikasi ISI still — WYSIWYG terjamin
R101EOF
cat > .r101-work/uc-1.new <<'R101EOF'
import { matchViewfinder, grayFromRgba, matchRectScaled, type GrayImg } from './wysiwyg'; // R88: WYSIWYG terjamin + R101: rumus bersama main/worker
import { workerStillMatch, workerEncodeBlob, type MatchReply } from './stillpipe'; // R101: NCC + JPEG di luar thread utama
R101EOF

# ---- uc-2: canvasGray memakai rumus bersama ----
cat > .r101-work/uc-2.old <<'R101EOF'
      const d = ctx.getImageData(0, 0, w, h).data;
      const out = new Float32Array(w * h);
      for (let i = 0; i < out.length; i++) out[i] = 0.299 * d[i * 4] + 0.587 * d[i * 4 + 1] + 0.114 * d[i * 4 + 2];
      return { data: out, w, h };
R101EOF
cat > .r101-work/uc-2.new <<'R101EOF'
      const d = ctx.getImageData(0, 0, w, h).data;
      return { data: grayFromRgba(d, w, h), w, h }; // R101: rumus bersama main/worker (paritas NCC)
R101EOF

# ---- uc-3: stillViaMatch → worker-first + jalur lama utk tanpa-worker ----
cat > .r101-work/uc-3.old <<'R101EOF'
  const stillViaMatch = (baseC: HTMLCanvasElement, stillC: HTMLCanvasElement): HTMLCanvasElement | null => {
    try {
      const gB = canvasGray(baseC, 128);
      const gS = canvasGray(stillC, 512);
      if (!gB || !gS) return null;
      const m = matchViewfinder(gB, gS);
      if (!m.ok) return null;
      const kx = stillC.width / gS.w, ky = stillC.height / gS.h;
      const rx = m.x * kx, ry = m.y * ky, rw = m.w * kx, rh = m.h * ky;
      if (rw < baseC.width * 0.98 || rh < baseC.height * 0.98) return null; // still tak menambah resolusi → base menang
      if (rx < -1 || ry < -1 || rw > stillC.width + 2 || rh > stillC.height + 2) return null;
      const c1 = document.createElement('canvas');
      c1.width = Math.max(1, Math.round(rw));
      c1.height = Math.max(1, Math.round(rh));
      c1.getContext('2d')!.drawImage(stillC, rx, ry, rw, rh, 0, 0, c1.width, c1.height);
      return rotateCanvasCW(c1, m.rot);
    } catch { return null; }
  };
R101EOF
cat > .r101-work/uc-3.new <<'R101EOF'
  const nccMainThread = (baseC: HTMLCanvasElement, stillC: HTMLCanvasElement): MatchReply | null => {
    // R101: jalur NCC thread-utama — HANYA utk lingkungan tanpa worker (WebView
    // tua). Matematika identik dgn worker (grayFromRgba bersama + matchViewfinder).
    try {
      const gB = canvasGray(baseC, 128);
      const gS = canvasGray(stillC, 512);
      if (!gB || !gS) return null;
      const m = matchViewfinder(gB, gS);
      return { ok: m.ok, score: m.score, rot: m.rot, x: m.x, y: m.y, w: m.w, h: m.h, gw: gS.w, gh: gS.h };
    } catch { return null; }
  };

  const stillViaMatch = async (baseC: HTMLCanvasElement, stillC: HTMLCanvasElement): Promise<HTMLCanvasElement | null> => {
    try {
      // R101: NCC jalan di worker (bila ada) — thread utama bebas menampilkan
      // freeze-shot & menyiapkan form. 'unavailable' → jalur lama di thread
      // utama; 'timeout'/tak-ok → base menang (hasil TIDAK PERNAH lebih sempit
      // dari pratinjau — jaminan R88 tetap berlaku).
      const w = await workerStillMatch(baseC, stillC);
      const m: MatchReply | null = w === 'unavailable' ? nccMainThread(baseC, stillC) : w === 'timeout' ? null : w;
      if (!m || !m.ok) return null;
      const r = matchRectScaled(m.x, m.y, m.w, m.h, m.gw, m.gh, stillC.width, stillC.height);
      const rx = r.x, ry = r.y, rw = r.w, rh = r.h;
      if (rw < baseC.width * 0.98 || rh < baseC.height * 0.98) return null; // still tak menambah resolusi → base menang
      if (rx < -1 || ry < -1 || rw > stillC.width + 2 || rh > stillC.height + 2) return null;
      const c1 = document.createElement('canvas');
      c1.width = Math.max(1, Math.round(rw));
      c1.height = Math.max(1, Math.round(rh));
      c1.getContext('2d')!.drawImage(stillC, rx, ry, rw, rh, 0, 0, c1.width, c1.height);
      return rotateCanvasCW(c1, m.rot);
    } catch { return null; }
  };
R101EOF

# ---- uc-4: tipe opts capture + onFreeze ----
cat > .r101-work/uc-4.old <<'R101EOF'
  const capture = useCallback(async (opts?: { aspect?: AspectOpt; watermark?: string }): Promise<Blob> => {
R101EOF
cat > .r101-work/uc-4.new <<'R101EOF'
  const capture = useCallback(async (opts?: { aspect?: AspectOpt; watermark?: string; onFreeze?: (c: HTMLCanvasElement) => void }): Promise<Blob> => {
R101EOF

# ---- uc-5: serahkan freeze-shot SEBELUM rekonfigurasi sensor ----
cat > .r101-work/uc-5.old <<'R101EOF'
    const baseC = v && v.videoWidth ? viewfinderCanvas(v) : null;
    const c = await stillCanvas(t, v);
R101EOF
cat > .r101-work/uc-5.new <<'R101EOF'
    const baseC = v && v.videoWidth ? viewfinderCanvas(v) : null;
    // R101 FREEZE-SHOT: frame beku diserahkan ke layar SEBELUM sensor
    // direkonfigurasi (takePhoto/bump) — lompatan FOV yang terlihat seperti
    // "zoom sendiri" tak pernah sampai ke mata pengguna. baseC adalah
    // satu-satunya frame yang geometrinya dijamin (dipakai juga utk WYSIWYG).
    if (baseC && opts?.onFreeze) opts.onFreeze(baseC);
    const c = await stillCanvas(t, v);
R101EOF

# ---- uc-6: panggilan stillViaMatch kini await ----
cat > .r101-work/uc-6.old <<'R101EOF'
    } else if (baseC) {
      geo = stillViaMatch(baseC, c) ?? baseC;
    } else {
R101EOF
cat > .r101-work/uc-6.new <<'R101EOF'
    } else if (baseC) {
      geo = (await stillViaMatch(baseC, c)) ?? baseC; // R101: await — pencocokan kini di worker
    } else {
R101EOF

# ---- uc-7: encode JPEG via worker dgn fallback toBlob ----
cat > .r101-work/uc-7.old <<'R101EOF'
    // R86: WYSIWYG — hasil = bidangan yang TERLIHAT di pratinjau, bukan
    // sensor penuh. (Jalur native di atas tidak lewat sini.)
    return canvasBlob(finishCanvas(geo, aspect, watermark), q);
R101EOF
cat > .r101-work/uc-7.new <<'R101EOF'
    // R86: WYSIWYG — hasil = bidangan yang TERLIHAT di pratinjau, bukan
    // sensor penuh. (Jalur native di atas tidak lewat sini.)
    const fin = finishCanvas(geo, aspect, watermark);
    // R101: JPEG di-encode di worker (UI tetap responsif); gagal → toBlob seperti dulu.
    return (await workerEncodeBlob(fin, q)) ?? canvasBlob(fin, q);
R101EOF

# ---- cs-1: impor useLayoutEffect ----
cat > .r101-work/cs-1.old <<'R101EOF'
import { useEffect, useRef, useState, useSyncExternalStore, type MouseEvent as ReactMouseEvent, type TouchEvent as ReactTouchEvent } from 'react';
R101EOF
cat > .r101-work/cs-1.new <<'R101EOF'
import { useEffect, useLayoutEffect, useRef, useState, useSyncExternalStore, type MouseEvent as ReactMouseEvent, type TouchEvent as ReactTouchEvent } from 'react';
R101EOF

# ---- cs-2: state freeze + efek pemanasan worker/chunk-ulas ----
cat > .r101-work/cs-2.old <<'R101EOF'
  const [flash, setFlash] = useState(0);
  const [busy, setBusy] = useState(false);
R101EOF
cat > .r101-work/cs-2.new <<'R101EOF'
  const [flash, setFlash] = useState(0);
  // R101 FREEZE-SHOT: frame bekuan yang ditampilkan sesaat rana ditekan —
  // menutupi rekonfigurasi sensor (bump/takePhoto) yang tadinya terlihat
  // seperti "kamera zoom sendiri ±2 dtk". Diangkat setelah simpan (atau saat
  // layar berganti ke form ulas).
  const [freeze, setFreeze] = useState<HTMLCanvasElement | null>(null);
  // R101: panaskan worker pasca-jepret + chunk layar ulas — biaya muat pertama
  // (start worker / unduh modul form) tak boleh kena di momen rana ditekan.
  useEffect(() => {
    void import('../camera/stillpipe').then((m) => m.prewarmWorker()).catch(() => { /* abaikan */ });
    void import('./ReviewScreen').catch(() => { /* abaikan */ });
  }, []);
  const [busy, setBusy] = useState(false);
R101EOF

# ---- cs-3: doShoot — onFreeze + angkat beku ----
cat > .r101-work/cs-3.old <<'R101EOF'
  async function doShoot() {
    if (busy || cam.status !== 'live') return;
    await warnStorage();
    setBusy(true);
    try {
      const blob = await cam.capture({ aspect: proRef.current.aspect, watermark: proRef.current.wmOn ? proRef.current.watermark : '' });
      await simpanShot(blob);
    } catch (e: any) {
      remoteFormRef.current = null;
      toast(`Foto TIDAK tersimpan. ${e?.message ?? ''}`, 'err', 6000);
    } finally { setBusy(false); }
  }
R101EOF
cat > .r101-work/cs-3.new <<'R101EOF'
  async function doShoot() {
    if (busy || cam.status !== 'live') return;
    await warnStorage();
    setBusy(true);
    try {
      // R101: onFreeze — frame beku dipasang SEBELUM sensor direkonfigurasi,
      // sehingga lompatan bump/takePhoto ("zoom sendiri") tak terlihat. Yang
      // dilihat pengguna: jepret → foto beku → form ulas muncul.
      const blob = await cam.capture({
        aspect: proRef.current.aspect,
        watermark: proRef.current.wmOn ? proRef.current.watermark : '',
        onFreeze: (fc) => setFreeze(fc),
      });
      await simpanShot(blob);
    } catch (e: any) {
      remoteFormRef.current = null;
      toast(`Foto TIDAK tersimpan. ${e?.message ?? ''}`, 'err', 6000);
    } finally {
      setBusy(false);
      // R101: angkat beku setelah rasa "jepret" — saat menuju form ulas layar
      // berganti lebih dulu (beku hilang bersama unmount); jalur autosave
      // (tanpa navigasi) kembali ke pratinjau hidup dengan halus.
      window.setTimeout(() => setFreeze(null), 420);
    }
  }
R101EOF

# ---- cs-4: JSX overlay freeze + chip proses ----
cat > .r101-work/cs-4.old <<'R101EOF'
        <video ref={videoRef} playsInline muted autoPlay className={cam.facing === 'user' ? 'mirror' : ''} />
R101EOF
cat > .r101-work/cs-4.new <<'R101EOF'
        <video ref={videoRef} playsInline muted autoPlay className={cam.facing === 'user' ? 'mirror' : ''} />
        {/* R101 FREEZE-SHOT: foto beku menutupi pratinjau hidup selama memproses
            — sensor boleh lompat/bump di baliknya tanpa terlihat; chip proses
            menandakan aplikasi sedang bekerja, bukan lag. */}
        {freeze && <FreezeShot canvas={freeze} mirror={cam.facing === 'user'} />}
        {busy && freeze && <div className="procchip" role="status">Memproses…</div>}
R101EOF

# ---- css-1: freezeov + procchip ----
cat > .r101-work/css-1.old <<'R101EOF'
.zoomchip { position: absolute; bottom: 12px; left: 50%; transform: translateX(-50%); min-height: 28px; padding: 0 12px; border-radius: 999px; background: rgba(0,0,0,.72); color: #fff; font-size: 12px; font-weight: 700; display: grid; place-items: center; z-index: 4; border: 1px solid rgba(255,255,255,.18); }
R101EOF
cat > .r101-work/css-1.new <<'R101EOF'
.zoomchip { position: absolute; bottom: 12px; left: 50%; transform: translateX(-50%); min-height: 28px; padding: 0 12px; border-radius: 999px; background: rgba(0,0,0,.72); color: #fff; font-size: 12px; font-weight: 700; display: grid; place-items: center; z-index: 4; border: 1px solid rgba(255,255,255,.18); }
/* ---- R101: freeze-shot pasca-rana + chip proses ---------------------------- */
.freezeov { position: absolute; inset: 0; pointer-events: none; z-index: 3; overflow: hidden; background: #000; }
.freezeov canvas { width: 100%; height: 100%; object-fit: cover; display: block; }
.freezeov.mirror canvas { transform: scaleX(-1); }
.procchip { position: absolute; left: 50%; top: 50%; transform: translate(-50%, -50%); min-height: 34px; padding: 0 16px; border-radius: 999px; background: rgba(0,0,0,.74); color: #fff; font-size: 12px; font-weight: 700; letter-spacing: .04em; display: inline-flex; align-items: center; gap: 8px; z-index: 6; border: 1px solid rgba(255,255,255,.18); animation: slDrop .18s ease-out; pointer-events: none; }
.procchip::before { content: ''; width: 10px; height: 10px; border-radius: 50%; border: 2px solid rgba(255,255,255,.35); border-top-color: #fff; animation: r101spin .8s linear infinite; }
@keyframes r101spin { to { transform: rotate(360deg); } }
R101EOF

# ---- cs-5: komponen FreezeShot (lampir di akhir berkas) ----
cat > .r101-work/cs-5.new <<'R101EOF'
/** R101 FREEZE-SHOT — kanvas frame bekuan dipasang imperatif (elemen kanvas
 *  hasil viewfinder dipindah ke DOM, bukan digambar ulang React) supaya tampil
 *  di frame yang sama dengan tekanan rana. useLayoutEffect = terpasang SEBELUM
 *  cat layar — tak ada kilat pratinjau hidup di antaranya. */
function FreezeShot({ canvas, mirror }: { canvas: HTMLCanvasElement; mirror: boolean }) {
  const hostRef = useRef<HTMLDivElement | null>(null);
  useLayoutEffect(() => {
    const host = hostRef.current;
    if (!host) return;
    host.replaceChildren(canvas);
    return () => { if (canvas.parentNode === host) canvas.remove(); };
  }, [canvas]);
  return <div ref={hostRef} className={'freezeov' + (mirror ? ' mirror' : '')} aria-hidden="true" />;
}
R101EOF

cat > .r101-work/terapkan.mjs <<'R101EOF'
import fs from 'node:fs';
// [berkas, id, penanda-skip] — penanda ada = sudah dipasang → SKIP.
const REPLACE = [
  ['src/camera/useCamera.ts', 'uc-1', './stillpipe'],
  ['src/camera/useCamera.ts', 'uc-2', 'rumus bersama main/worker (paritas NCC)'],
  ['src/camera/useCamera.ts', 'uc-3', 'nccMainThread'],
  ['src/camera/useCamera.ts', 'uc-4', 'onFreeze?: (c: HTMLCanvasElement) => void'],
  ['src/camera/useCamera.ts', 'uc-5', 'if (baseC && opts?.onFreeze) opts.onFreeze(baseC);'],
  ['src/camera/useCamera.ts', 'uc-6', 'await stillViaMatch(baseC, c)'],
  ['src/camera/useCamera.ts', 'uc-7', 'workerEncodeBlob(fin, q)'],
  ['src/screens/CameraScreen.tsx', 'cs-1', 'useLayoutEffect'],
  ['src/screens/CameraScreen.tsx', 'cs-2', 'const [freeze, setFreeze] = useState<HTMLCanvasElement'],
  ['src/screens/CameraScreen.tsx', 'cs-3', 'onFreeze: (fc) => setFreeze(fc)'],
  ['src/screens/CameraScreen.tsx', 'cs-4', '<FreezeShot canvas={freeze}'],
  ['src/styles/app.css', 'css-1', '.freezeov'],
];
const APPEND = [
  ['src/screens/CameraScreen.tsx', 'cs-5', 'function FreezeShot'],
];
let gagal = 0;
for (const [file, id, marker] of REPLACE) {
  let s;
  try { s = fs.readFileSync(file, 'utf8'); } catch { console.log(`   [GAGAL] ${id}: berkas ${file} tidak ada`); gagal++; continue; }
  if (s.includes(marker)) { console.log(`   [SKIP] ${id}`); continue; }
  const old = fs.readFileSync(`.r101-work/${id}.old`, 'utf8');
  const neu = fs.readFileSync(`.r101-work/${id}.new`, 'utf8');
  if (!s.includes(old)) { console.log(`   [GAGAL] ${id}: anchor tidak ditemukan di ${file}`); gagal++; continue; }
  fs.writeFileSync(file, s.replace(old, neu));
  console.log(`   [OK] ${id}`);
}
for (const [file, id, marker] of APPEND) {
  let s;
  try { s = fs.readFileSync(file, 'utf8'); } catch { console.log(`   [GAGAL] ${id}: berkas ${file} tidak ada`); gagal++; continue; }
  if (s.includes(marker)) { console.log(`   [SKIP] ${id}`); continue; }
  const neu = fs.readFileSync(`.r101-work/${id}.new`, 'utf8');
  if (!s.endsWith('\n')) s += '\n';
  fs.writeFileSync(file, s + '\n' + neu);
  console.log(`   [OK] ${id} (lampir akhir berkas)`);
}
process.exit(gagal ? 1 : 0);
R101EOF

node .r101-work/terapkan.mjs || DIE "ada anchor yang gagal — kirim output ini ke asisten"
rm -rf .r101-work

echo "== 5. tsc (pintu cepat — sama dengan build) =="
npx tsc --noEmit -p tsconfig.json || DIE "tsc app merah"
npx tsc --noEmit -p worker/tsconfig.json || DIE "tsc worker merah"
echo "   [OK] tsc bersih"

echo "== 6. vitest seluruh suite (sekitar 1-3 menit) =="
npx vitest run > .r101-uji.log 2>&1
UJI=$?
tail -5 .r101-uji.log
[ $UJI -eq 0 ] || DIE "uji merah — lihat .r101-uji.log"
echo "   [OK] uji hijau"

echo "== 7. build + deploy =="
npm run deploy || DIE "deploy gagal"
echo "   [OK] deploy selesai — versi 2.96 + freeze-shot R101 aktif"

echo "== 8. push snapshot bersih ke GitHub =="
echo "    (jawab 'y' saat konfirmasi scan rahasia)"
chmod +x up-gh.sh 2>/dev/null || true; bash up-gh.sh || DIE "push GitHub gagal"

echo ""
echo "[SELESAI] R101 freeze-shot terpasang: rana → foto beku instan → form; tanpa 'zoom sendiri' lagi."
echo "Sisa kerja manual: rm -f .r101-uji.log  (opsional, hanya merapikan)"
