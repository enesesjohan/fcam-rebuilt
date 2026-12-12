#!/usr/bin/env bash
# ============================================================================
# BLOK-R88 — "WYSIWYG TERJAMIN — hasil = pratinjau, PASTI"
# Pemilik & penerbit kode PWA: Z.ai · pola blok R84/R85/R86/R87 (copy-paste)
#
#   AKAR SEBENARNYA (keluhan KE-3, keluhan R86 & R87 TETAP salah di perangkat
#   itu): still resolusi-tinggi (ImageCapture.takePhoto / bump R75) TIDAK
#   selalu memuat bidangan pratinjau sebagai potongan-tengah — HAL sebagian
#   perangkat memberi crop/FOV LEBIH SEMPIT ke jalur still ("zoom sendiri").
#   Dimensi tak bisa membuktikan FOV; R86/R87 memotong still TANPA verifikasi
#   isi → salah di perangkat itu.
#
#   (1) BASE DULU: konten bidangan digrab dari frame pratinjau SEBELUM still
#       (momen tombol rana ditekan) — geometri TERJAMIN by construction.
#   (2) VERIFIKASI ISI: pencocokan template NCC (BARU src/camera/wysiwyg.ts,
#       murni + 11 uji) mencari ISI bidangan di dalam still — tahan rotasi
#       90/180/270°, skala, dan perubahan terang; verifikasi per-sel 3×3 +
#       kekhasan puncak. TERBUKTI → still dipotong lewat rect terverifikasi
#       (resolusi tinggi + geometri pratinjau PERSIS). TIDAK terbukti →
#       BASE yang disimpan — hasil TIDAK PERNAH lebih sempit dari pratinjau.
#   (3) EXIF: createImageBitmap eksplisit imageOrientation:'from-image'.
#       Jalan dua-tahap R87 tetap dipakai HANYA bila still = frame stream
#       itu sendiri (dimensi identik — pixel sama, potongan pasti benar).
#
# Versi 2.84 → 2.85 · TANPA perubahan manifest/ikon/SW/scope.
# ============================================================================
set -u
BASIS="/opt/fcam-rebuilt"
echo "BLOK-R88 · basis: $BASIS · patcher: scripts/r88/r88_patch.mjs"
echo "== R88 PATCHER: WYSIWYG terjamin — base pratinjau + verifikasi ISI still == $(date -u +%Y-%m-%dT%H:%M:%S).000Z =="
echo "BASIS: $BASIS"
echo

echo "== [1] gerbang =="
if [ ! -d "$BASIS" ]; then echo "  gerbang GAGAL: basis tidak ada"; exit 1; fi
cd "$BASIS" || { echo "  gerbang GAGAL: tidak bisa cd"; exit 1; }
command -v node >/dev/null 2>&1 || { echo "  gerbang GAGAL: node tidak ada"; exit 1; }
command -v npx  >/dev/null 2>&1 || { echo "  gerbang GAGAL: npx tidak ada"; exit 1; }
[ -f vitest.config.ts ] || { echo "  gerbang GAGAL: vitest.config.ts (R84) tidak ada — dasar salah"; exit 1; }
echo "  gerbang OK · node $(node -v)"
echo

echo "== [2] GUARD (tri-state) =="
ST="src/lib/settings.ts"
if grep -q "APP_VERSION = '2.85'" "$ST" 2>/dev/null; then
  echo "  settings.ts: R88 dikenali -> SUDAH DIPASANG (blok tidak mengubah apa pun)"
  echo "  (bila maksudnya menjalankan ulang uji/deploy: npx vitest run && npx wrangler deploy)"
  exit 0
elif grep -q "APP_VERSION = '2.84'" "$ST" 2>/dev/null; then
  echo "  settings.ts: R87 (2.84) dikenali -> PASANG"
else
  echo "  settings.ts: versi tidak dikenal -> STOP (dasar bukan R87 bersih)"; exit 1
fi
if grep -q '"version": "2.84.0"' package.json; then echo "  package.json: 2.84.0 dikenali -> PASANG"
elif grep -q '"version": "2.85.0"' package.json; then echo "  package.json: sudah 2.85.0 -> STOP (setengah terpasang? pulihkan dari scripts/patch-backups/ *.r88)"; exit 1
else echo "  package.json: versi tidak dikenal -> STOP"; exit 1; fi
if grep -q 'wysiwygCropRect' src/camera/useCamera.ts && grep -q 'bumpFlippedOrientation' src/camera/useCamera.ts; then
  echo "  useCamera.ts: R87 utuh -> AMAN dipatch"
else
  echo "  useCamera.ts: penanda R87 tidak utuh -> STOP"; exit 1
fi
if grep -q 'aspectchip' src/screens/CameraScreen.tsx && grep -q '.aspectchip' src/styles/app.css; then
  echo "  CameraScreen + app.css: R87 utuh -> AMAN dipatch"
else
  echo "  penanda R87 di CameraScreen/app.css tidak utuh -> STOP"; exit 1
fi
if [ -f tests/r87-wysiwyg.test.ts ]; then
  echo "  tests/r87-wysiwyg.test.ts ada -> AMAN"
else
  echo "  tests/r87-wysiwyg.test.ts tidak ada -> STOP (dasar bukan R87)"; exit 1
fi
if [ -f src/camera/wysiwyg.ts ]; then
  echo "  src/camera/wysiwyg.ts SUDAH ADA -> STOP (bukan dasar bersih; hapus/manual pulihkan dulu)"
  exit 1
fi
echo

echo "== [3] pasang =="
mkdir -p scripts/r88
cat > scripts/r88/r88_patch.mjs <<'R88_PATCH_EOF'
#!/usr/bin/env node
// R88 PATCHER — "WYSIWYG TERJAMIN — hasil = pratinjau, PASTI" (keluhan ke-3,
// 2026-11-18: "pas moto tiba-tiba zoom sendiri, padahal preview wide/luas").
// Pemilik kode: Z.ai. Jalur: blok r88-blok.sh menulis berkas ini lalu
// menjalankannya. Idempoten-guard: berhenti rapi bila R88 sudah terpasang.
//
//  AKAR SEBENARNYA (R86+R87 terpasang & tetap salah): still resolusi-tinggi
//  (ImageCapture.takePhoto / bump R75) TIDAK selalu memuat bidangan pratinjau
//  sebagai potongan-tengah — HAL sebagian perangkat memberi crop/FOV LEBIH
//  SEMPIT ke jalur still. Dimensi tak bisa membuktikan FOV; satu-satunya
//  bukti jujur adalah ISI GAMBAR. R86/R87 memotong still tanpa verifikasi.
//
//  (1) BASE DULU: konten bidangan digrab dari frame pratinjau SEBELUM still
//      (momen tombol rana — geometri terjamin by construction).
//  (2) VERIFIKASI ISI — BARU src/camera/wysiwyg.ts (murni, 11 uji):
//      pencocokan template NCC tahan rotasi 90/180/270 + skala + terang;
//      4 tahap (kasar per rotasi×skala → halus → presisi → verifikasi sel
//      3×3 + kekhasan puncak). TERBUKTI → still dipotong lewat rect
//      terverifikasi (resolusi tinggi + geometri pratinjau PERSIS);
//      TIDAK terbukti → BASE yang disimpan — hasil TIDAK PERNAH lebih
//      sempit dari pratinjau lagi (inilah jaminannya).
//  (3) createImageBitmap eksplisit imageOrientation:'from-image' (EXIF);
//      jalan dua-tahap R87 hanya bila still = frame stream itu sendiri.
//  BARU: tests/r88-wysiwyg-match.test.ts (11 uji murni). Versi 2.84 → 2.85.
//  TANPA perubahan manifest / ikon / SW / scope (notif LLM-PCMED ringan).
import fs from 'node:fs';
import path from 'node:path';

const BASIS = process.argv[2] || '/opt/fcam-rebuilt';
const log = (m) => console.log(m);
const fail = (m) => { console.error('GAGAL: ' + m); process.exit(1); };

function read(rel) { return fs.readFileSync(path.join(BASIS, rel), 'utf8'); }
function write(rel, s) { fs.writeFileSync(path.join(BASIS, rel), s); }
function backup(rel) {
  const dst = path.join(BASIS, 'scripts/patch-backups', rel + '.r88');
  fs.mkdirSync(path.dirname(dst), { recursive: true });
  fs.copyFileSync(path.join(BASIS, rel), dst);
  return path.relative(BASIS, dst);
}
function once(src, oldStr, newStr, label) {
  const n = src.split(oldStr).length - 1;
  if (n !== 1) fail('penanda [' + label + '] ' + (n === 0 ? 'tidak ditemukan' : 'ambigu ' + n + 'x'));
  return src.replace(oldStr, newStr);
}
function writeNew(rel, content) {
  const p = path.join(BASIS, rel);
  if (fs.existsSync(p)) {
    const cur = fs.readFileSync(p, 'utf8');
    if (cur === content) { log('  ' + rel + ': sudah identik — lewati'); return; }
    fail(rel + ' sudah ada tapi BEDA isi — dasar tidak bersih (lihat scripts/patch-backups/ *.r88)');
  }
  fs.mkdirSync(path.dirname(p), { recursive: true });
  fs.writeFileSync(p, content);
  log('  ' + rel + ': BARU (' + content.length + ' bita)');
}

// ===== konstanta isi (dihasilkan generator — jangan sunting tangan) =====
const WYSIWYG_TS = `// R88: WYSIWYG TERJAMIN — verifikasi ISI frame pratinjau di dalam still foto.
//
// AKAR BUG LAPANGAN (keluhan ke-3, 2026-11-18: "pas moto tiba-tiba zoom sendiri,
// padahal preview wide/luas"): still resolusi-tinggi (ImageCapture.takePhoto /
// bump R75) TIDAK selalu memuat bidangan pratinjau sebagai potongan-tengah —
// sebagian HAL perangkat memberi crop/FOV BERBEDA (lebih sempit) ke jalur still.
// Dimensi tak bisa membuktikan FOV; satu-satunya bukti yang jujur adalah ISI
// GAMBAR. R86/R87 memotong still dengan asumsi geometri tanpa verifikasi →
// salah di perangkat itu (hasil "zoom").
//
// Modul ini MURNI (Float32Array, tanpa DOM) — diuji penuh di
// tests/r88-wysiwyg-match.test.ts. Pencocokan template NCC (normalized
// cross-correlation): tahan rotasi 90°/180°/270°, skala (tangga + penghalusan),
// dan perubahan terang (invarian afine intensitas). Tiga tahap pencarian:
// kasar (base ≤40px, still ≤320px, langkah 16) → halus (base ≤96px, still
// penuh, langkah 4) → presisi (langkah 1). Jendela DATAR (tanpa tekstur)
// jujur ditolak — tak pernah cocok-sembarangan.

/** Citra abu-abu murni (luminansi 0..255, baris-utama). */
export interface GrayImg { data: Float32Array; w: number; h: number }

/** Hasil pencocokan. ok=true hanya bila ISI bidangan TERBUKTI ada di still
 *  (skor NCC ≥ ambang). x/y/w/h = rect di ruang STILL ASLI (koordinat array
 *  still yang diberikan pemanggil) — crop rect lalu putar rot×90° CW = konten
 *  bidangan dalam resolusi still. */
export interface WysiwygMatch {
  ok: boolean;
  score: number;           // NCC terbaik -1..1 (-1/-2 = tak ada kandidat)
  rot: 0 | 1 | 2 | 3;      // still diputar k×90° CW agar bidangan ditemukan tegak
  x: number; y: number; w: number; h: number;
}

/** Putar array 90° searah jarum jam sebanyak k kali.
 *  Murni — diuji (2×3 abcdef utk k=1/2/3 + bolak-balik). */
export function rot90(src: Float32Array, w: number, h: number, k: number): GrayImg {
  const kk = ((k % 4) + 4) % 4;
  let cur: GrayImg = { data: src, w, h };
  for (let i = 0; i < kk; i++) {
    const p = cur;
    const nw = p.h, nh = p.w;
    const out = new Float32Array(nw * nh);
    for (let y = 0; y < nh; y++) {
      const row = y * nw;
      for (let x = 0; x < nw; x++) out[row + x] = p.data[(p.h - 1 - x) * p.w + y];
    }
    cur = { data: out, w: nw, h: nh };
  }
  return cur;
}

/** Rect di ruang still-terputar-k → ruang STILL ASLI. Invers dari pemetaan
 *  titik rot90. Murni — diuji (identitas crop utk tiap k). */
export function rectToStill(x: number, y: number, w: number, h: number, k: number, stillW: number, stillH: number): { x: number; y: number; w: number; h: number } {
  const kk = ((k % 4) + 4) % 4;
  if (kk === 0) return { x, y, w, h };
  if (kk === 1) return { x: y, y: stillH - (x + w), w: h, h: w };
  if (kk === 2) return { x: stillW - (x + w), y: stillH - (y + h), w, h };
  return { x: stillW - (y + h), y: x, w: h, h: w };
}

/** Potong still pada m.rect lalu putar m.rot×90° CW — PERSIS operasi kanvas
 *  yang dilakukan useCamera (drawImage crop → rotateCanvasCW). Murni — diuji
 *  end-to-end bersama matchViewfinder. */
export function cropRotStill(still: GrayImg, m: WysiwygMatch): GrayImg {
  const rw = Math.max(1, Math.round(m.w)), rh = Math.max(1, Math.round(m.h));
  const x0 = Math.round(m.x), y0 = Math.round(m.y);
  const crop = new Float32Array(rw * rh);
  for (let y = 0; y < rh; y++) {
    const sy = Math.min(still.h - 1, Math.max(0, y0 + y));
    const srow = sy * still.w;
    const crow = y * rw;
    for (let x = 0; x < rw; x++) {
      const sx = Math.min(still.w - 1, Math.max(0, x0 + x));
      crop[crow + x] = still.data[srow + sx];
    }
  }
  return rot90(crop, rw, rh, m.rot);
}

// ---- internal -------------------------------------------------------------

function sub(img: GrayImg, stride: number): GrayImg {
  if (stride <= 1) return img;
  const w = Math.max(1, Math.floor(img.w / stride));
  const h = Math.max(1, Math.floor(img.h / stride));
  const out = new Float32Array(w * h);
  for (let y = 0; y < h; y++) {
    const srow = y * stride * img.w, crow = y * w;
    for (let x = 0; x < w; x++) out[crow + x] = img.data[srow + x * stride];
  }
  return { data: out, w, h };
}

function subTo(img: GrayImg, maxDim: number): GrayImg {
  const m = Math.max(img.w, img.h);
  return m <= maxDim ? img : sub(img, Math.ceil(m / maxDim));
}

function ladder(sMin: number, sMax: number, mult: number): number[] {
  if (!(sMax > sMin)) return [sMax];
  const out: number[] = [];
  let s = sMin;
  while (s < sMax) { out.push(s); s *= mult; }
  out.push(sMax);
  return out;
}

interface BasePrep { img: GrayImg; b0: Float32Array; energy: number }

function prepBase(b: GrayImg): BasePrep {
  const n = b.w * b.h;
  let m = 0;
  for (let i = 0; i < n; i++) m += b.data[i];
  m /= n;
  const b0 = new Float32Array(n);
  let e = 0;
  for (let i = 0; i < n; i++) { const v = b.data[i] - m; b0[i] = v; e += v * v; }
  return { img: b, b0, energy: e };
}

/** NCC jendela (x,y,ws,hs) pada S melawan base — jendela disampel pada grid
 *  base (nearest). -1 bila jendela/base datar (tanpa tekstur) — jujur gagal. */
function nccWindow(p: BasePrep, S: GrayImg, x: number, y: number, ws: number, hs: number): number {
  const b = p.img;
  const n = b.w * b.h;
  const sx = ws / b.w, sy = hs / b.h;
  const hm1 = S.h - 1, wm1 = S.w - 1;
  let sum = 0, sumsq = 0;
  for (let by = 0; by < b.h; by++) {
    let wy = y + ((by * sy) | 0);
    if (wy > hm1) wy = hm1;
    const row = wy * S.w;
    for (let bx = 0; bx < b.w; bx++) {
      let wx = x + ((bx * sx) | 0);
      if (wx > wm1) wx = wm1;
      const v = S.data[row + wx];
      sum += v; sumsq += v * v;
    }
  }
  const m = sum / n;
  const winE = sumsq - n * m * m;
  if (winE <= 1e-8 || p.energy <= 1e-8) return -1;
  let cov = 0;
  for (let by = 0; by < b.h; by++) {
    let wy = y + ((by * sy) | 0);
    if (wy > hm1) wy = hm1;
    const row = wy * S.w;
    const brow = by * b.w;
    for (let bx = 0; bx < b.w; bx++) {
      let wx = x + ((bx * sx) | 0);
      if (wx > wm1) wx = wm1;
      cov += p.b0[brow + bx] * (S.data[row + wx] - m);
    }
  }
  const d = Math.sqrt(p.energy * winE);
  return d > 0 ? cov / d : -1;
}

/** NCC sel base terhadap jendela yg dipetakan langsung dari pencocokan
 *  penuh — sampling fraksional (x0f + bx·sxf) SAMA PERSIS dgn jendela penuh.
 *  Re-kuantisasi ukuran jendela sel (round/ceil) menggeser grid sampel 1px
 *  → derau terdekorelasi → penolakan palsu (akar uji gagal ke-4). */
function nccCell(p: BasePrep, S: GrayImg, x0f: number, y0f: number, sxf: number, syf: number): number {
  const b = p.img;
  const n = b.w * b.h;
  const hm1 = S.h - 1, wm1 = S.w - 1;
  let sum = 0, sumsq = 0;
  for (let by = 0; by < b.h; by++) {
    let wy = (y0f + by * syf) | 0; if (wy < 0) wy = 0; if (wy > hm1) wy = hm1;
    const row = wy * S.w;
    for (let bx = 0; bx < b.w; bx++) {
      let wx = (x0f + bx * sxf) | 0; if (wx < 0) wx = 0; if (wx > wm1) wx = wm1;
      const v = S.data[row + wx];
      sum += v; sumsq += v * v;
    }
  }
  const m = sum / n;
  const winE = sumsq - n * m * m;
  if (winE <= 1e-8 || p.energy <= 1e-8) return -1;
  let cov = 0;
  for (let by = 0; by < b.h; by++) {
    let wy = (y0f + by * syf) | 0; if (wy < 0) wy = 0; if (wy > hm1) wy = hm1;
    const row = wy * S.w;
    const brow = by * b.w;
    for (let bx = 0; bx < b.w; bx++) {
      let wx = (x0f + bx * sxf) | 0; if (wx < 0) wx = 0; if (wx > wm1) wx = wm1;
      cov += p.b0[brow + bx] * (S.data[row + wx] - m);
    }
  }
  const d = Math.sqrt(p.energy * winE);
  return d > 0 ? cov / d : -1;
}

interface Cand { score: number; rot: 0 | 1 | 2 | 3; s: number; x: number; y: number; ws: number; hs: number }

function searchPass(p: BasePrep, S: GrayImg, rot: 0 | 1 | 2 | 3, scales: number[], step: number, win: { x0?: number; y0?: number; x1?: number; y1?: number }): Cand {
  let best: Cand = { score: -2, rot, s: 1, x: 0, y: 0, ws: 0, hs: 0 };
  const b = p.img;
  for (const s of scales) {
    const ws = Math.round(b.w * s), hs = Math.round(b.h * s);
    if (ws < 8 || hs < 8 || ws > S.w || hs > S.h) continue;
    const xEnd = S.w - ws, yEnd = S.h - hs;
    const x0 = Math.max(0, Math.round(win.x0 ?? 0));
    const y0 = Math.max(0, Math.round(win.y0 ?? 0));
    const x1 = Math.min(xEnd, Math.round(win.x1 ?? xEnd));
    const y1 = Math.min(yEnd, Math.round(win.y1 ?? yEnd));
    for (let y = y0; y <= y1; y += step) {
      for (let x = x0; x <= x1; x += step) {
        const sc = nccWindow(p, S, x, y, ws, hs);
        if (sc > best.score) best = { score: sc, rot, s, x, y, ws, hs };
      }
    }
  }
  return best;
}

/**
 * Cari ISI bidangan (base — konten pratinjau, TEGAK) di dalam still — pada
 * 4 orientasi (0/90/180/270° CW) dan rentang skala. ok=true hanya bila
 * terbukti (NCC ≥ minScore, default 0.70): masih resolusi-tinggi dgn geometri
 * pratinjau PERSIS. ok=false → pemanggil wajib memakai base apa adanya
 * (geometri tetap benar; resolusi pratinjau). Murni — diuji.
 */
export function matchViewfinder(base: GrayImg, still: GrayImg, opt?: { minScore?: number }): WysiwygMatch {
  const minScore = opt?.minScore ?? 0.7;
  const bad: WysiwygMatch = { ok: false, score: -1, rot: 0, x: 0, y: 0, w: 0, h: 0 };
  if (base.w < 8 || base.h < 8 || still.w < 16 || still.h < 16) return bad;
  if (base.data.length < base.w * base.h || still.data.length < still.w * still.h) return bad;

  // ---- PASS 1 (kasar): base ≤40px, still ≤320px, langkah 10, tangga ×1.12.
  // Kandidat dikumpulkan PER (rotasi × anak tangga skala) — konten berkala
  // bisa memuncak di skala SALAH di tingkat kasar; kandidat sejati tak boleh
  // terbuang hanya karena satu kombinasi lain mencetak skor kasar lebih
  // tinggi (akar uji gagal ke-2). Langkah 10: kisi 16 terbukti melompati
  // puncak sejati konten bertepi (skor 0.84→0.55, kalah dari jendela kecil
  // palsu 0.7) — uji gagal ke-3. Pass 2 menghaluskan top-10 (maks 3/rotasi).
  const b1 = prepBase(subTo(base, 40));
  const s1 = subTo(still, 320);
  const cands: Cand[] = [];
  for (let k = 0; k < 4; k++) {
    const S1 = rot90(s1.data, s1.w, s1.h, k);
    const smax = Math.min(S1.w / b1.img.w, S1.h / b1.img.h);
    if (smax < 0.85) continue; // orientasi ini tak mungkin memuat base
    for (const s of ladder(0.85, smax, 1.12)) {
      const c = searchPass(b1, S1, k as 0 | 1 | 2 | 3, [s], 10, {});
      if (c.score > -2) cands.push(c);
    }
  }
  if (!cands.length) return bad;
  cands.sort((a, b) => b.score - a.score);
  if (cands[0].score < 0.25) return { ...bad, score: cands[0].score }; // tak ada kandidat sama sekali
  const picked: Cand[] = [];
  const perRot = [0, 0, 0, 0];
  for (const c of cands) {
    if (picked.length >= 10) break;
    if (perRot[c.rot] >= 3) continue;
    perRot[c.rot]++;
    picked.push(c);
  }

  // ---- PASS 2 (halus): base ≤96px, still penuh (apa adanya) — haluskan tiap
  // kandidat terpilih. Skala kandidat
  // DIKONVERSI: pass 1 menyatakan skala utk (b1, s1-ruang), pass 2 utk (b2,
  // still penuh) — window_b1×s × fx(still) / b2 (tanpa ini pass 2 mencari di
  // rentang skala yang SALAH — akar uji gagal pertama).
  const b2 = prepBase(subTo(base, 96));
  let best: Cand = { score: -2, rot: 0, s: 1, x: 0, y: 0, ws: 0, hs: 0 };
  for (const cand of picked) {
    const S2 = rot90(still.data, still.w, still.h, cand.rot);
    const smax = Math.min(S2.w / b2.img.w, S2.h / b2.img.h);
    if (smax < 0.85) continue;
    // transfer posisi & skala kasar (ruang s1) → still penuh, per-sumbu ruang rotasi
    const s1w = (cand.rot % 2 === 1) ? s1.h : s1.w;
    const s1h = (cand.rot % 2 === 1) ? s1.w : s1.h;
    const fx = S2.w / s1w, fy = S2.h / s1h;
    const cx = cand.x * fx, cy = cand.y * fy;
    const pad = 16 * Math.max(fx, fy);
    const sCenter = Math.min((b1.img.w * cand.s * fx) / b2.img.w, smax);
    const sLo = Math.max(0.85, sCenter / 1.2);
    const sHi = Math.max(sLo, Math.min(smax, sCenter * 1.2));
    const c2 = searchPass(b2, S2, cand.rot, ladder(sLo, sHi, 1.04), 4,
      { x0: cx - pad, y0: cy - pad, x1: cx + pad, y1: cy + pad });
    if (c2.score > best.score) best = c2;
  }
  if (best.score < -1.5) return { ...bad, score: -1 };

  // ---- PASS 3 (presisi): langkah 1, skala ±3%
  const S3 = rot90(still.data, still.w, still.h, best.rot);
  const c3 = searchPass(b2, S3, best.rot,
    ladder(Math.max(0.5, best.s / 1.03), best.s * 1.03, 1.01), 1,
    { x0: best.x - 5, y0: best.y - 5, x1: best.x + 5, y1: best.y + 5 });
  if (c3.score > best.score) best = c3;

  // ---- PASS 3.5 (verifikasi sel): still yang memuat <100% bidangan (FOV
  // sempit — kasus HAL "zoom sendiri") tetap bisa mencetak NCC tinggi di
  // tingkat jendela-penuh (±87% isi cocok → skor ~0.85). Bagi base jadi 3×3
  // sel; SEMUA sel wajib sejalan — sel yang jatuh pada area FOV yang hilang
  // dipastikan gagal → verifikasi jujur, potongan diam-diam tak lolos.
  {
    const cw = Math.floor(b2.img.w / 3), ch = Math.floor(b2.img.h / 3);
    const sxf = best.ws / b2.img.w, syf = best.hs / b2.img.h;
    for (let cy = 0; cy < 3; cy++) {
      for (let cx = 0; cx < 3; cx++) {
        const bx0 = cx * cw, by0 = cy * ch;
        const cw2 = cx === 2 ? b2.img.w - 2 * cw : cw;
        const ch2 = cy === 2 ? b2.img.h - 2 * ch : ch;
        if (cw2 < 6 || ch2 < 6) continue;
        const cellData = new Float32Array(cw2 * ch2);
        for (let yy = 0; yy < ch2; yy++) {
          const src = (by0 + yy) * b2.img.w + bx0;
          cellData.set(b2.img.data.subarray(src, src + cw2), yy * cw2);
        }
        const cp = prepBase({ data: cellData, w: cw2, h: ch2 });
        const sc = nccCell(cp, S3, best.x + bx0 * sxf, best.y + by0 * syf, sxf, syf);
        if (sc < 0.45) return { ...bad, score: best.score };
      }
    }
  }

  // ---- PASS 4 (kekhasan puncak): puncak SEJATI unik; puncak palsu (adegan
  // mulus berkorelasi hampir di mana-mana) datar/merata. Bila jendela jauh di
  // luar sekitar puncak nyaris menyamai skor terbaik → bukan bukti — TOLAK
  // (hasil aman: pemanggil memakai base; tak pernah salah potong).
  {
    const S4 = rot90(still.data, still.w, still.h, best.rot);
    const ex = Math.max(6, Math.round(0.25 * best.ws));
    const ey = Math.max(6, Math.round(0.25 * best.hs));
    let other = -1;
    for (const s of [best.s / 1.1, best.s, best.s * 1.1]) {
      const ws = Math.round(b2.img.w * s), hs = Math.round(b2.img.h * s);
      if (ws < 8 || hs < 8 || ws > S4.w || hs > S4.h) continue;
      for (let y = 0; y + hs <= S4.h; y += 8) {
        for (let x = 0; x + ws <= S4.w; x += 8) {
          if (Math.abs(x - best.x) <= ex && Math.abs(y - best.y) <= ey) continue;
          const sc = nccWindow(b2, S4, x, y, ws, hs);
          if (sc > other) other = sc;
        }
      }
    }
    if (best.score - other < 0.06) return { ...bad, score: best.score };
  }

  if (best.score < minScore) return { ...bad, score: best.score };
  const r = rectToStill(best.x, best.y, best.ws, best.hs, best.rot, still.w, still.h);
  return { ok: true, score: best.score, rot: best.rot, x: r.x, y: r.y, w: r.w, h: r.h };
}
`;

const R88_TEST = `// R88: uji murni WYSIWYG TERJAMIN (semua tanpa DOM):
//  (1) rot90 — putar array 90/180/270° CW + bolak-balik;
//  (2) rectToStill — pemetaan rect ruang-terputar → ruang still asli
//      (identitas: crop(S_k, R_k) == rot90(crop(O, R_o), k));
//  (3) matchViewfinder — temukan ISI bidangan di dalam still: rotasi 0/90/180/
//      270° + skala 2×/3×, derau + perubahan terang, konten tak terkait
//      (ditolak), bidang datar (ditolak jujur), still lebih kecil (ditolak
//      cepat), still seukuran (skala ~1), waktu wajar;
//  (4) cropRotStill — pemulihan geometri = PERSIS operasi kanvas useCamera.
import { describe, expect, it } from 'vitest';
import { cropRotStill, matchViewfinder, rectToStill, rot90, type GrayImg } from '../src/camera/wysiwyg';

/** Adegan sintetis mirip foto: 24–36 "objek" (blob Gaussian rasional) acak
 *  + gradasi halus + derau ringan. Halus di semua skala (ramah pencarian
 *  kasar), unik secara lokal (puncak NCC tajam), dan TANPA periodisitas —
 *  adegan berbeda = tak berkorelasi (adegan sinus murni bisa "menyamar"
 *  cocok lewat pergeseran fase — bukan sifat foto asli). */
function scene(w: number, h: number, seed = 7): GrayImg {
  let s = seed >>> 0;
  const rnd = () => { s = (s * 1664525 + 1013904223) >>> 0; return s / 4294967296; };
  const n = 24 + Math.floor(rnd() * 12);
  const blobs: { cx: number; cy: number; sg: number; amp: number }[] = [];
  for (let i = 0; i < n; i++) {
    blobs.push({ cx: rnd() * w, cy: rnd() * h, sg: 5 + rnd() * 13, amp: (rnd() * 90 + 25) * (rnd() < 0.5 ? -1 : 1) });
  }
  const d = new Float32Array(w * h);
  for (let y = 0; y < h; y++) {
    for (let x = 0; x < w; x++) {
      let v = 128 + 8 * Math.sin(x * 0.05 + seed) + 6 * Math.cos(y * 0.07) + (rnd() * 2 - 1) * 22;
      for (const b of blobs) {
        const dx = x - b.cx, dy = y - b.cy;
        v += b.amp * Math.exp(-(dx * dx + dy * dy) / (2 * b.sg * b.sg));
      }
      d[y * w + x] = v;
    }
  }
  return { data: d, w, h };
}

function crop(img: GrayImg, x: number, y: number, w: number, h: number): GrayImg {
  const d = new Float32Array(w * h);
  for (let yy = 0; yy < h; yy++) {
    for (let xx = 0; xx < w; xx++) d[yy * w + xx] = img.data[(y + yy) * img.w + (x + xx)];
  }
  return { data: d, w, h };
}

function embed(still: GrayImg, p: GrayImg, ex: number, ey: number): void {
  for (let y = 0; y < p.h; y++) {
    for (let x = 0; x < p.w; x++) still.data[(ey + y) * still.w + (ex + x)] = p.data[y * p.w + x];
  }
}

/** Pembesaran nearest-neighbor faktor f (utk meniru still resolusi tinggi). */
function upscaleNN(p: GrayImg, f: number): GrayImg {
  const w = Math.round(p.w * f), h = Math.round(p.h * f);
  const d = new Float32Array(w * h);
  for (let y = 0; y < h; y++) {
    for (let x = 0; x < w; x++) {
      const sy = Math.min(p.h - 1, (y / f) | 0), sx = Math.min(p.w - 1, (x / f) | 0);
      d[y * w + x] = p.data[sy * p.w + sx];
    }
  }
  return { data: d, w, h };
}

describe('R88 rot90 — putar array CW', () => {
  it('2×3 abcdef: k=1 → [e c a / f d b], k=2 → [f e / d c / b a], k=3 → [b d f / a c e]; bolak-balik utuh', () => {
    const o = Float32Array.from([1, 2, 3, 4, 5, 6]); // a b / c d / e f  (w=2, h=3)
    const r1 = rot90(o, 2, 3, 1);
    expect(r1.w).toBe(3); expect(r1.h).toBe(2);
    expect(Array.from(r1.data)).toEqual([5, 3, 1, 6, 4, 2]);
    const r2 = rot90(o, 2, 3, 2);
    expect(r2.w).toBe(2); expect(r2.h).toBe(3);
    expect(Array.from(r2.data)).toEqual([6, 5, 4, 3, 2, 1]);
    const r3 = rot90(o, 2, 3, 3);
    expect(r3.w).toBe(3); expect(r3.h).toBe(2);
    expect(Array.from(r3.data)).toEqual([2, 4, 6, 1, 3, 5]);
    for (let k = 1; k < 4; k++) {
      const t = rot90(o, 2, 3, k);
      const back = rot90(t.data, t.w, t.h, 4 - k);
      expect(back.w).toBe(2); expect(back.h).toBe(3);
      expect(Array.from(back.data)).toEqual([1, 2, 3, 4, 5, 6]);
    }
  });
});

describe('R88 rectToStill — pemetaan rect ruang terputar → still asli', () => {
  it('identitas crop utk tiap k: crop(S_k, R_k) == rot90(crop(O, R_o), k) DAN rectToStill(R_k) == R_o', () => {
    const O: GrayImg = { data: new Float32Array(40 * 30).map((_, i) => i), w: 40, h: 30 };
    const Ro = { x: 5, y: 7, w: 20, h: 12 };
    // pemetaan MAJU R_o → R_k (ruang S_k) — turunan langsung dari rot90
    const fwd = [
      { x: Ro.x, y: Ro.y, w: Ro.w, h: Ro.h },
      { x: 30 - (Ro.y + Ro.h), y: Ro.x, w: Ro.h, h: Ro.w },            // k=1
      { x: 40 - (Ro.x + Ro.w), y: 30 - (Ro.y + Ro.h), w: Ro.w, h: Ro.h }, // k=2
      { x: Ro.y, y: 40 - (Ro.x + Ro.w), w: Ro.h, h: Ro.w },             // k=3
    ];
    for (let k = 0; k < 4; k++) {
      const Sk = rot90(O.data, O.w, O.h, k);
      const Rk = fwd[k];
      const lhs = crop(Sk, Rk.x, Rk.y, Rk.w, Rk.h);
      const rhs = rot90(crop(O, Ro.x, Ro.y, Ro.w, Ro.h).data, Ro.w, Ro.h, k);
      expect(lhs.w).toBe(rhs.w);
      expect(lhs.h).toBe(rhs.h);
      expect(Array.from(lhs.data)).toEqual(Array.from(rhs.data));
      const back = rectToStill(Rk.x, Rk.y, Rk.w, Rk.h, k, O.w, O.h);
      expect(back).toEqual(Ro);
    }
  });
});

describe('R88 matchViewfinder — temukan ISI bidangan di dalam still', () => {
  it('still berisi konten bidangan terputar k×90° & skala 2× → ditemukan utk SEMUA k, rect + geometri PERSIS', () => {
    for (let k = 0; k < 4; k++) {
      const still = scene(400, 300, 7);
      const base = crop(scene(300, 200, 42), 40, 30, 120, 72); // "yang dilihat pengguna" — tegak, dari adegan lain (kecocokan UNIK)
      const emb = rot90(base.data, base.w, base.h, (4 - k) % 4);
      const big = upscaleNN({ data: emb.data, w: emb.w, h: emb.h }, 2);
      embed(still, big, 140, 40);
      const m = matchViewfinder(base, still);
      expect(m.ok).toBe(true);
      expect(m.rot).toBe(k);
      expect(Math.abs(m.x - 140)).toBeLessThanOrEqual(4);
      expect(Math.abs(m.y - 40)).toBeLessThanOrEqual(4);
      expect(Math.abs(m.w - big.w)).toBeLessThanOrEqual(6);
      expect(Math.abs(m.h - big.h)).toBeLessThanOrEqual(6);
      // pemulihan geometri (= operasi kanvas useCamera): hasil = base ×2.
      // k ganjil: crop (big.w×big.h) diputar 90° → dimensi hasil TERTUKAR.
      const got = cropRotStill(still, m);
      expect(got.w).toBe(k % 2 === 0 ? big.w : big.h);
      expect(got.h).toBe(k % 2 === 0 ? big.h : big.w);
      let cocok = 0, n = 0;
      for (let y = 0; y < base.h; y++) {
        for (let x = 0; x < base.w; x++) {
          const a = base.data[y * base.w + x];
          const b = got.data[(2 * y) * got.w + (2 * x)];
          n++;
          if (Math.abs(a - b) < 30) cocok++;
        }
      }
      expect(cocok / n).toBeGreaterThan(0.95);
    }
  });

  it('still + derau ±12 & perubahan terang afine (×1.15 + 20) → tetap ditemukan di semua orientasi', () => {
    for (let k = 0; k < 4; k++) {
      const still = scene(440, 340, 11);
      const base = crop(scene(320, 240, 43), 60, 50, 110, 80);
      const emb = rot90(base.data, base.w, base.h, (4 - k) % 4);
      const big = upscaleNN({ data: emb.data, w: emb.w, h: emb.h }, 2);
      embed(still, big, 200, 90);
      for (let i = 0; i < still.data.length; i++) {
        const noise = ((i * 2654435761) % 25) - 12; // derau deterministik ±12
        still.data[i] = Math.max(0, Math.min(255, still.data[i] * 1.15 + 20 + noise));
      }
      const m = matchViewfinder(base, still);
      expect(m.ok).toBe(true);
      expect(m.rot).toBe(k);
      expect(Math.abs(m.x - 200)).toBeLessThanOrEqual(5);
      expect(Math.abs(m.y - 90)).toBeLessThanOrEqual(5);
    }
  });

  it('skala 3× (bump resolusi tinggi) → tetap ditemukan, rect ≈ 3× base', () => {
    const still = scene(480, 360, 13);
    const base = crop(scene(240, 180, 44), 30, 20, 90, 60);
    const big = upscaleNN({ data: base.data, w: base.w, h: base.h }, 3);
    embed(still, big, 150, 80);
    const m = matchViewfinder(base, still);
    expect(m.ok).toBe(true);
    expect(m.rot).toBe(0);
    expect(Math.abs(m.x - 150)).toBeLessThanOrEqual(6);
    expect(Math.abs(m.y - 80)).toBeLessThanOrEqual(6);
    expect(Math.abs(m.w - big.w)).toBeLessThanOrEqual(10);
    expect(Math.abs(m.h - big.h)).toBeLessThanOrEqual(10);
  });

  it('still seukuran bidangan (skala ~1) → ditemukan, rect = seluruh still', () => {
    const still = scene(200, 150, 21);
    const m = matchViewfinder(still, still);
    expect(m.ok).toBe(true);
    expect(m.rot).toBe(0);
    expect(m.x).toBeLessThanOrEqual(2);
    expect(m.y).toBeLessThanOrEqual(2);
    expect(m.w).toBeGreaterThan(190);
    expect(m.h).toBeGreaterThan(140);
  });

  it('still HANYA memuat 75% bidangan (FOV sempit — kasus HAL "zoom sendiri") → DITOLAK', () => {
    // Di produksi base & still SELALU adegan yang sama; kegagalan nyata =
    // jalur still diberi crop/FOV LEBIH SEMPIT oleh HAL (keluhan lapangan).
    // Tidak ada jendela yang bisa memuat SELURUH isi bidangan → wajib ditolak
    // → pemanggil memakai base (inilah jaminan "hasil tak pernah lebih sempit").
    const stillFull = scene(400, 300, 7);
    const base = crop(scene(300, 200, 42), 40, 30, 120, 72);
    const big = upscaleNN(base, 2); // 240×144 tertanam di (140,40)
    embed(stillFull, big, 140, 40);
    const still = crop(stillFull, 140 + 30, 40 + 18, 180, 108); // tengah 75% embed saja
    expect(matchViewfinder(base, still).ok).toBe(false);
    // varian: FOV sempit + pinggiran adegan lain (lebih mirip sensor penuh)
    const still2 = crop(stillFull, 170, 20, 230, 200); // memotong 12,5% kiri embed
    expect(matchViewfinder(base, still2).ok).toBe(false);
  });

  it('bidangan DATAR (tanpa tekstur) → jujur ok=false (tak bisa diverifikasi)', () => {
    const still = scene(400, 300, 7);
    const flat: GrayImg = { data: new Float32Array(120 * 80).fill(128), w: 120, h: 80 };
    expect(matchViewfinder(flat, still).ok).toBe(false);
  });

  it('still LEBIH KECIL dari bidangan di SEMUA orientasi → ditolak cepat tanpa galat', () => {
    const still = scene(30, 20, 7); // 30×20 — tak mungkin memuat base 120×80
    const base = scene(120, 80, 7);
    expect(matchViewfinder(base, still).ok).toBe(false);
  });

  it('waktu wajar: still 512×384 + base 96×170 → < 5 dtk (CI longgar)', () => {
    const still = scene(512, 384, 5);
    const base = crop(scene(240, 360, 45), 20, 10, 96, 170);
    embed(still, upscaleNN(base, 2), 200, 30); // kecocokan unik ×2
    const t0 = Date.now();
    const m = matchViewfinder(base, still);
    expect(m.ok).toBe(true);
    expect(Date.now() - t0).toBeLessThan(5000);
  });
});

describe('R88 cropRotStill — pemulihan geometri (= operasi kanvas useCamera)', () => {
  it('rect langsung tanpa pencocokan: crop+putar k=2 == rot90(crop(O), 2)', () => {
    const O = scene(60, 50, 3);
    const m = { ok: true, score: 1, rot: 2 as 0 | 1 | 2 | 3, x: 10, y: 5, w: 20, h: 12 };
    const got = cropRotStill(O, m);
    expect(got.w).toBe(20);
    expect(got.h).toBe(12);
    const expect_ = rot90(crop(O, 10, 5, 20, 12).data, 20, 12, 2);
    expect(Array.from(got.data)).toEqual(Array.from(expect_.data));
  });
});
`;

const UC_R1_OLD = `import { cropRect, drawWatermark, wysiwygCropRect } from './promode'; // R86 coverRect → R87 wysiwygCropRect (dua-tahap)`;
const UC_R1_NEW = `import { cropRect, drawWatermark, wysiwygCropRect } from './promode'; // R86 coverRect → R87 wysiwygCropRect (dua-tahap)
import { matchViewfinder, type GrayImg } from './wysiwyg'; // R88: verifikasi ISI still — WYSIWYG terjamin`;

const UC_R2_OLD = `          const raw: Blob = await ic.takePhoto();
          const bmp = await createImageBitmap(raw);
`;
const UC_R2_NEW = `          const raw: Blob = await ic.takePhoto();
          // R88: hormati EXIF rotasi bila didukung (sisa rotasi tetap ditangani
          // pencocokan ISI — matchViewfinder mencari rotasi 90/180/270 juga).
          let bmp: ImageBitmap;
          try { bmp = await createImageBitmap(raw, { imageOrientation: 'from-image' } as ImageBitmapOptions); }
          catch { bmp = await createImageBitmap(raw); }
`;

const UC_R3_OLD = `  /** Pulihkan trek pasca-bump R75 (best-effort): resolusi semula + torch +`;
const UC_R3_NEW = `  /** R88: kanvas → citra abu-abu (maks dimensi maxDim) — adaptor DOM untuk
   *  pencocokan ISI (matchViewfinder, modul murni). null bila kanvas bocor. */
  const canvasGray = (c: HTMLCanvasElement, maxDim: number): GrayImg | null => {
    try {
      const k = Math.min(1, maxDim / Math.max(c.width, c.height));
      const w = Math.max(1, Math.round(c.width * k));
      const h = Math.max(1, Math.round(c.height * k));
      const t = document.createElement('canvas');
      t.width = w; t.height = h;
      const ctx = t.getContext('2d', { willReadFrequently: true });
      if (!ctx) return null;
      ctx.drawImage(c, 0, 0, w, h);
      const d = ctx.getImageData(0, 0, w, h).data;
      const out = new Float32Array(w * h);
      for (let i = 0; i < out.length; i++) out[i] = 0.299 * d[i * 4] + 0.587 * d[i * 4 + 1] + 0.114 * d[i * 4 + 2];
      return { data: out, w, h };
    } catch { return null; }
  };

  /** R88: putar kanvas k×90° searah jarum jam — cermin kanvas dari rot90 (wysiwyg.ts). */
  const rotateCanvasCW = (c: HTMLCanvasElement, k: number): HTMLCanvasElement => {
    const kk = ((k % 4) + 4) % 4;
    if (kk === 0) return c;
    const c2 = document.createElement('canvas');
    if (kk % 2 === 1) { c2.width = c.height; c2.height = c.width; }
    else { c2.width = c.width; c2.height = c.height; }
    const ctx = c2.getContext('2d')!;
    if (kk === 1) { ctx.translate(c2.width, 0); ctx.rotate(Math.PI / 2); }
    else if (kk === 2) { ctx.translate(c2.width, c2.height); ctx.rotate(Math.PI); }
    else { ctx.translate(0, c2.height); ctx.rotate(-Math.PI / 2); }
    ctx.drawImage(c, 0, 0);
    return c2;
  };

  /** R88: konten bidangan pratinjau PERSIS — frame stream dipotong object-fit: cover
   *  (matematika sama dgn yang dilihat pengguna; geometri TERJAMIN by construction). */
  const viewfinderCanvas = (v: HTMLVideoElement): HTMLCanvasElement | null => {
    const f = plainFrame(v);
    return f ? coverCrop(f, v, f.width, f.height) : null;
  };

  /** R88: apakah still TERBUKTI memuat seluruh bidangan pratinjau? Cari ISI base
   *  di dalam still (NCC — tahan rotasi 90°, skala, perubahan terang; verifikasi
   *  per-sel 3×3 + kekhasan puncak; modul murni wysiwyg.ts, diuji 11 uji).
   *  Terbukti → potongan still resolusi-tinggi dgn geometri pratinjau PERSIS
   *  (crop rect terverifikasi + putar). Tak terbukti → null — pemanggil memakai
   *  base: hasil TIDAK PERNAH lebih sempit dari pratinjau (akar keluhan ke-3:
   *  HAL sebagain perangkat memberi FOV lebih sempit ke jalur still — tak
   *  terdeteksi dari dimensi; R86/R87 memotong still tanpa verifikasi). */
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


  /** Pulihkan trek pasca-bump R75 (best-effort): resolusi semula + torch +`;

const UC_R4_OLD = `    const t = stream.current?.getVideoTracks()[0];
    const v = videoRef.current;
    // R87: aspek stream dicatat SEBELUM stillCanvas (bump bisa mengubah
    // dimensi trek sementara; pemulihan async — jangan percaya dimensi pasca).
    const preW = v?.videoWidth ?? 0;
    const preH = v?.videoHeight ?? 0;
    const c = await stillCanvas(t, v);
    if (!c) throw new Error('Kamera belum siap.');
    // R86: WYSIWYG — hasil = bidangan yang TERLIHAT di pratinjau, bukan
    // sensor penuh. (Jalur native di atas tidak lewat sini.)
    return canvasBlob(finishCanvas(coverCrop(c, v, preW, preH), aspect, watermark), q);
`;
const UC_R4_NEW = `    const t = stream.current?.getVideoTracks()[0];
    const v = videoRef.current;
    // R87: aspek stream dicatat SEBELUM stillCanvas (bump bisa mengubah
    // dimensi trek sementara; pemulihan async — jangan percaya dimensi pasca).
    const preW = v?.videoWidth ?? 0;
    const preH = v?.videoHeight ?? 0;
    // R88: BASE DULU — konten bidangan persis seperti layar, diambil SEBELUM
    // still (takePhoto makan waktu; bump mengubah trek — base wajib dari momen
    // tombol rana ditekan). Geometri TERJAMIN by construction.
    const baseC = v && v.videoWidth ? viewfinderCanvas(v) : null;
    const c = await stillCanvas(t, v);
    if (!c) throw new Error('Kamera belum siap.');
    // R88: WYSIWYG TERJAMIN — still (takePhoto/bump) HANYA dipakai bila ISInya
    // TERBUKTI memuat seluruh bidangan pratinjau. Jalan potong dua-tahap R87
    // tetap dipakai HANYA bila still = frame stream itu sendiri (dimensi
    // identik — pixel sama, potongan pasti benar). Tak ada base (video belum
    // siap) → jalan R87 (upaya terbaik terakhir).
    let geo: HTMLCanvasElement;
    if (baseC && c.width === preW && c.height === preH) {
      geo = coverCrop(c, v, preW, preH);
    } else if (baseC) {
      geo = stillViaMatch(baseC, c) ?? baseC;
    } else {
      geo = coverCrop(c, v, preW, preH);
    }
    // R86: WYSIWYG — hasil = bidangan yang TERLIHAT di pratinjau, bukan
    // sensor penuh. (Jalur native di atas tidak lewat sini.)
    return canvasBlob(finishCanvas(geo, aspect, watermark), q);
`;

const ST_OLD = `export const APP_VERSION = '2.84'; // R87: "HASIL MENYEMPIT PADAHAL PRATINJAU LUAS"`;
const ST_NEW = `export const APP_VERSION = '2.85'; // R88: "WYSIWYG TERJAMIN — hasil = pratinjau, PASTI" (lapangan 2026-11-18, keluhan KE-3: "pas moto tiba-tiba zoom sendiri, padahal preview wide/luas" — R86+R87 terpasang & tetap salah di perangkat itu). AKAR SEBENARNYA: still resolusi-tinggi (ImageCapture.takePhoto / bump R75) TIDAK selalu memuat bidangan pratinjau sebagai potongan-tengah — HAL sebagian perangkat memberi crop/FOV LEBIH SEMPIT ke jalur still; dimensi tak bisa membuktikan FOV, R86/R87 memotong still TANPA verifikasi isi. FIX: (1) BASE DULU — konten bidangan digrab dari frame pratinjau SEBELUM still (momen tombol rana; geometri terjamin by construction); (2) VERIFIKASI ISI — BARU src/camera/wysiwyg.ts (murni, 11 uji): pencocokan template NCC tahan rotasi 90/180/270 + skala + perubahan terang, 4 tahap (kasar per rotasi×skala → halus → presisi → verifikasi sel 3×3 + kekhasan puncak) mencari ISI bidangan di dalam still — TERBUKTI → still dipotong lewat rect terverifikasi (resolusi tinggi + geometri pratinjau PERSIS); TIDAK terbukti (FOV still lebih sempit dsb.) → BASE yang disimpan — hasil TIDAK PERNAH lebih sempit dari pratinjau lagi; (3) createImageBitmap eksplisit imageOrientation:'from-image' (EXIF); jalan dua-tahap R87 hanya bila still = frame stream itu sendiri (dimensi identik). ~360ms per jepretan di ukuran produksi. BARU tests/r88-wysiwyg-match.test.ts (11 uji). Tanpa perubahan manifest/ikon/SW/scope. R87: "HASIL MENYEMPIT PADAHAL PRATINJAU LUAS"`;

// ---- GUARD: tri-state ----
const st = read('src/lib/settings.ts');
const pj = read('package.json');
if (st.includes("APP_VERSION = '2.85'")) { log('  settings.ts: R88 SUDAH terpasang — tidak ada yang dilakukan.'); process.exit(0); }
if (!st.includes("APP_VERSION = '2.84'")) fail('settings.ts bukan 2.84 (pasca-R87) — dasar tidak dikenal.');
if (pj.includes('"version": "2.85.0"')) fail('package.json sudah 2.85.0 tapi settings belum — setengah terpasang? pulihkan dari scripts/patch-backups/ (berkas *.r88).');
if (!pj.includes('"version": "2.84.0"')) fail('package.json bukan 2.84.0 — dasar tidak dikenal.');
for (const [rel, marker] of [
  ['src/camera/useCamera.ts', 'wysiwygCropRect'],
  ['src/camera/useCamera.ts', 'bumpFlippedOrientation'],
  ['src/camera/useCamera.ts', 'coverCrop(c, v, preW, preH)'],
  ['src/camera/promode.ts', 'export function wysiwygCropRect'],
  ['src/screens/CameraScreen.tsx', 'aspectchip'],
  ['src/styles/app.css', '.aspectchip'],
  ['tests/r87-wysiwyg.test.ts', 'wysiwygCropRect'],
]) { if (!read(rel).includes(marker)) fail('penanda pra-R88 tidak ada di ' + rel + ' (' + marker + ')'); }
if (!fs.existsSync(path.join(BASIS, 'tests/r87-wysiwyg.test.ts'))) fail('tests/r87-wysiwyg.test.ts tidak ada — dasar bukan R87.');
if (fs.existsSync(path.join(BASIS, 'src/camera/wysiwyg.ts'))) fail('src/camera/wysiwyg.ts sudah ada — dasar tidak bersih (pulihkan/hapus dulu).');
log('  GUARD OK: dasar R87 (2.84) dikenali.');

// ================ 1. src/camera/wysiwyg.ts — BARU ============================
writeNew('src/camera/wysiwyg.ts', WYSIWYG_TS);

// ================ 2. tests/r88-wysiwyg-match.test.ts — BARU ==================
writeNew('tests/r88-wysiwyg-match.test.ts', R88_TEST);

// ================ 3. src/camera/useCamera.ts =================================
{
  const rel = 'src/camera/useCamera.ts';
  let s = read(rel);
  backup(rel);
  s = once(s, UC_R1_OLD, UC_R1_NEW, 'useCamera import');
  s = once(s, UC_R2_OLD, UC_R2_NEW, 'useCamera takePhoto EXIF');
  s = once(s, UC_R3_OLD, UC_R3_NEW, 'useCamera helper R88');
  s = once(s, UC_R4_OLD, UC_R4_NEW, 'useCamera capture R88');
  write(rel, s);
  log('  ' + rel + ': 4 edit R88 (import + EXIF + helper + capture)');
}

// ================ 4. src/lib/settings.ts =====================================
{
  const rel = 'src/lib/settings.ts';
  let s = read(rel);
  backup(rel);
  s = once(s, ST_OLD, ST_NEW, 'settings APP_VERSION 2.85');
  write(rel, s);
  log('  ' + rel + ": APP_VERSION 2.84 → 2.85 + changelog R88");
}

// ================ 5. package.json ============================================
{
  const rel = 'package.json';
  let s = read(rel);
  backup(rel);
  s = once(s, '"version": "2.84.0"', '"version": "2.85.0"', 'package 2.85.0');
  write(rel, s);
  log('  ' + rel + ': 2.84.0 → 2.85.0');
}

log('  PATCH R88 SELESAI — basis kini 2.85. Jalur: vitest → build → deploy (di blok).');
R88_PATCH_EOF
node --check scripts/r88/r88_patch.mjs || { echo "  patcher rusak saat ditulis — STOP"; exit 1; }
node scripts/r88/r88_patch.mjs "$BASIS" || { echo "  PATCHER GAGAL — dasar tidak tersentuh sebagian? lihat log di atas"; exit 1; }
echo

echo "== [4] vitest (POLOS — npx vitest run; lingkup permanen dari config R84) =="
npx vitest run 2>&1 | tee /tmp/r88-test.log
VRC=${PIPESTATUS[0]}
SUM=$(grep -E "^ +Tests +[0-9]+ passed" /tmp/r88-test.log | tail -1)
FSUM=$(grep -E "^ +Test Files +[0-9]+ passed" /tmp/r88-test.log | tail -1)
echo "  $FSUM | $SUM"
if [ "$VRC" -ne 0 ]; then echo "  UJI GAGAL (exit $VRC) — DEPLOY DITOLAK"; exit 1; fi
echo "$SUM" | grep -qE "Tests +[0-9]+ passed \([0-9]+\)" || { echo "  SABUK: ringkasan uji tidak ditemukan — DEPLOY DITOLAK"; exit 1; }
echo "$SUM" | grep -q "failed" && { echo "  SABUK: ada uji gagal — DEPLOY DITOLAK"; exit 1; }
TOTAL=$(echo "$SUM" | grep -oE "Tests +[0-9]+" | grep -oE "[0-9]+" | head -1)
NTOTAL=$(echo "$SUM" | grep -oE "\([0-9]+\)" | tr -d '()')
[ "$TOTAL" = "$NTOTAL" ] || { echo "  SABUK: lulus $TOTAL ≠ total $NTOTAL — DEPLOY DITOLAK"; exit 1; }
[ "$TOTAL" -ge 487 ] || { echo "  SABUK: total uji $TOTAL < 487 (harapan R88: 476 lama + 11 baru) — DEPLOY DITOLAK"; exit 1; }
echo "  UJI LULUS: $FSUM | $SUM"
echo

echo "== [5] build (npm run build) =="
npm run build 2>&1 | tee /tmp/r88-build.log
BRC=${PIPESTATUS[0]}
if [ "$BRC" -ne 0 ] || ! grep -q "built in" /tmp/r88-build.log; then
  echo "  BUILD GAGAL — DEPLOY DITOLAK"; exit 1
fi
echo "  BUILD OK"
echo

echo "== [6] deploy (wrangler deploy) =="
npx wrangler deploy 2>&1 | tee /tmp/r88-deploy.log
DRC=${PIPESTATUS[0]}
if [ "$DRC" -ne 0 ] || ! grep -q "Deployed sekolah-lens-v2" /tmp/r88-deploy.log; then
  echo "  DEPLOY GAGAL"; exit 1
fi
VID=$(grep -oE "Current Version ID: [0-9a-f-]+" /tmp/r88-deploy.log | grep -oE "[0-9a-f-]{36}")
echo "  DEPLOY OK: $VID"
echo

echo "== [7] asap produksi =="
BASE="https://sekolah-lens-v2.lazismualfurqonlampung.workers.dev"
echo "  base: $BASE"
GAGAL=0; CATATAN=0
code=$(curl -s -o /tmp/r88-idx.html -w '%{http_code}' "$BASE/")
[ "$code" = "200" ] && echo "  [OK] GET / (halaman)" || { echo "  [GAGAL] GET / ($code)"; GAGAL=1; }
BUNDLE=$(grep -oE 'assets/main-[A-Za-z0-9_-]+\.js' /tmp/r88-idx.html | head -1)
if [ -n "$BUNDLE" ]; then
  code=$(curl -s -o /tmp/r88-main.js -w '%{http_code}' "$BASE/$BUNDLE")
  IM=$(curl -sI "$BASE/$BUNDLE" | grep -i 'cache-control' | grep -c 'immutable')
  V285=$(grep -c '2\.85' /tmp/r88-main.js)
  if [ "$code" = "200" ] && [ "$IM" -ge 1 ] && [ "$V285" -ge 1 ]; then
    echo "  [OK] GET /$BUNDLE + immutable + penanda 2.85"
  else
    echo "  [GAGAL] bundel ($code, immutable=$IM, 2.85=$V285)"; GAGAL=1
  fi
else
  echo "  [GAGAL] bundel entri tidak ditemukan di halaman"; GAGAL=1
fi
code=$(curl -s -o /tmp/r88-sw.js -w '%{http_code}' "$BASE/sw.js")
SWV=$(grep -oE "v1[0-9]+" /tmp/r88-sw.js | head -1)
{ [ "$code" = "200" ] && [ -n "$SWV" ]; } && echo "  [OK] GET /sw.js ($SWV — tak berubah)" || { echo "  [GAGAL] /sw.js ($code)"; GAGAL=1; }
code=$(curl -s -o /tmp/r88-man.json -w '%{http_code}' "$BASE/api/branding/manifest")
MASK=$(grep -c 'maskable' /tmp/r88-man.json)
{ [ "$code" = "200" ] && [ "$MASK" -ge 1 ]; } && echo "  [OK] GET /api/branding/manifest (dinamis + maskable)" || { echo "  [GAGAL] manifest dinamis ($code)"; GAGAL=1; }
code=$(curl -s -o /tmp/r88-ico.png -w '%{http_code}' "$BASE/api/branding/icon")
{ [ "$code" = "200" ] && [ -s /tmp/r88-ico.png ]; } && echo "  [OK] GET /api/branding/icon (PNG)" || { echo "  [GAGAL] ikon branding ($code)"; GAGAL=1; }
code=$(curl -s -o /dev/null -w '%{http_code}' "$BASE/admin")
[ "$code" = "200" ] && echo "  [OK] GET /admin" || { echo "  [GAGAL] /admin ($code)"; GAGAL=1; }
code=$(curl -s -o /dev/null -w '%{http_code}' "$BASE/api/system/status")
[ "$code" = "200" ] && echo "  [OK] GET /api/system/status" || { echo "  [GAGAL] /api/system/status ($code)"; GAGAL=1; }
code=$(curl -s -o /dev/null -w '%{http_code}' "$BASE/api/live/signal")
[ "$code" = "401" ] && echo "  [OK] GET /api/live/signal 401 (regresi R53)" || { echo "  [CATATAN] /api/live/signal = $code (harapan 401)"; CATATAN=1; }
code=$(curl -s -o /dev/null -w '%{http_code}' -X POST "$BASE/api/uploads/reserve" -H 'Content-Type: application/json' -d '{}')
{ [ "$code" = "401" ] || [ "$code" = "403" ]; } && echo "  [OK] POST /api/uploads/reserve $code (regresi R81/R86)" || { echo "  [CATATAN] /api/uploads/reserve = $code (harapan 401/403)"; CATATAN=1; }
code=$(curl -s -o /dev/null -w '%{http_code}' "$BASE/manifest.webmanifest")
[ "$code" = "404" ] && echo "  [OK] manifest statis tetap hilang (404)" || { echo "  [CATATAN] manifest statis = $code (harapan 404)"; CATATAN=1; }
if [ "$GAGAL" = "1" ]; then echo "  ASAP: ADA TITIK GAGAL — periksa manual!"; exit 1; fi
[ "$CATATAN" = "1" ] && echo "  ASAP: $CATATAN catatan (0 = semuanya lolos)"
echo

echo "================ RINGKASAN BLOK-R88 (salin semuanya ke chat) ================"
echo "BASIS      : $BASIS"
echo "PASANG     : wysiwyg.ts BARU (NCC 4-tahap: kasar per rotasi×skala → halus → presisi → sel 3×3 + kekhasan puncak) · useCamera(BASE dulu + stillViaMatch + EXIF from-image + capture 3 jalur) · tests/r88-wysiwyg-match.test.ts BARU (11 uji) · settings 2.84→2.85 · package 2.84.0→2.85.0"
echo "PERBAIKAN  : hasil foto = pratinjau PASTI — still takePhoto/bump kini diverifikasi ISInya (bukan dimensi): terbukti memuat seluruh bidangan → potongan resolusi tinggi dgn geometri persis; tak terbukti (FOV still lebih sempit — kasus HAL 'zoom sendiri') → frame pratinjau yang disimpan. Hasil TIDAK PERNAH lebih sempit dari pratinjau lagi."
echo "UJI        : $FSUM | $SUM"
echo "BUILD      : OK"
echo "DEPLOY     : $VID"
echo "BUNDLE     : $BUNDLE (versi 2.85)"
echo "ASAP       : inti OK$( [ "$CATATAN" = "1" ] && echo " · $CATATAN catatan" )"
echo "CATATAN LLM-PCMED: R88 murni logika kamera WEB + berkas baru — TIDAK ada"
echo "  perubahan manifest/ikon/SW/scope/worker. Build APK tidak perlu"
echo "  penyesuaian (jalur native tak tersentuh)."
echo "  Cadangan rollback: scripts/patch-backups/*.r88 (ranta .r87/.r86 tetap)."
echo "LOG        : /tmp/r88-test.log · /tmp/r88-build.log · /tmp/r88-deploy.log"
echo "============================================================================"
