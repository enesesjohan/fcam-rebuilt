// R88: WYSIWYG TERJAMIN — verifikasi ISI frame pratinjau di dalam still foto.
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
