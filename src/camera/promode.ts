import { tierSpec } from '../lib/compression';
import type { AspectOpt, GridOpt, ProPresetValues } from '../lib/settings';

/* ================================================================
   RILIS 18 — "PRO MODE JUJUR"
   Modul alat kamera profesional: histogram, focus peaking,
   verifikasi eksposur, potong rasio, watermark, preset.
   Prinsip: murni dihitung di perangkat, jujur soal batas
   perangkat, tidak pernah mengubah berkas asli tanpa seizin.
   ================================================================ */

export const GRID_LABEL: Record<GridOpt, string> = {
  off: 'Mati', thirds: 'Rule of Thirds', golden: 'Golden Ratio', center: 'Silang Tengah', level: 'Waterpas',
};
export const ASPECT_LABEL: Record<AspectOpt, string> = {
  free: 'Bebas', '4:3': '4:3', '16:9': '16:9', '1:1': '1:1 (kotak)',
};
export const TIMER_OPTS: Array<0 | 3 | 10> = [0, 3, 10];

/** Preset bawaan — hanya menyentuh hal yang relevan per adegan (bukan geo/watermark). */
export const PRO_PRESETS: Array<{ id: string; name: string; hint: string; values: ProPresetValues }> = [
  { id: 'standar', name: 'Standar', hint: 'netral, semua otomatis', values: { grid: 'thirds', timer: 0, aspect: 'free', histogram: false, peaking: false, expo: true, ev: null, iso: null, wbK: null } },
  { id: 'potret', name: 'Potret', hint: 'grid golden + timer 3 dtk', values: { grid: 'golden', timer: 3, aspect: '4:3', histogram: false, peaking: false, expo: true, ev: null, iso: null, wbK: null } },
  { id: 'aksi', name: 'Aksi', hint: 'peaking fokus, 16:9', values: { grid: 'thirds', timer: 0, aspect: '16:9', histogram: false, peaking: true, expo: true, ev: null, iso: null, wbK: null } },
  { id: 'malam', name: 'Malam', hint: 'histogram + timer 10 dtk', values: { grid: 'off', timer: 10, aspect: 'free', histogram: true, peaking: false, expo: true, ev: null, iso: null, wbK: null } },
];

// ---- Matematika murni (diuji otomatis di sandbox) ----

/** Rasio target sebagai angka, null bila bebas. */
export function aspectNum(a: AspectOpt): number | null {
  if (a === '4:3') return 4 / 3;
  if (a === '16:9') return 16 / 9;
  if (a === '1:1') return 1;
  return null;
}

/** Persegi panjang potong tengah (center-crop) dari kanvas w×h menuju rasio. */
export function cropRect(w: number, h: number, a: AspectOpt): { sx: number; sy: number; sw: number; sh: number } | null {
  let r = aspectNum(a);
  if (!r || w <= 0 || h <= 0) return null;
  // R86: rasio mengikuti ORIENTASI bidangan — kanvas tegak (w<h) + 4:3 berarti
  // 3:4 TEGAK (dulu: dipotong jadi 4:3 melintang dari tengah — tidak ada kamera
  // yang begitu; kini konsisten dgn perbaikan WYSIWYG di useCamera). Murni —
  // diuji di tests/r86-lapangan.test.ts.
  if (w < h && r > 1) r = 1 / r;
  const cur = w / h;
  if (Math.abs(cur - r) < 0.001) return null; // sudah pas — tidak perlu memotong
  if (cur > r) { // terlalu lebar → potong kiri-kanan
    const sw = Math.round(h * r);
    return { sx: Math.floor((w - sw) / 2), sy: 0, sw, sh: h };
  }
  const sh = Math.round(w / r); // terlalu tinggi → potong atas-bawah
  return { sx: 0, sy: Math.floor((h - sh) / 2), sw: w, sh };
}

/** Persegi sumber "object-fit: cover" — dipakai agar peaking sejajar dengan pratinjau. */
export function coverRect(vw: number, vh: number, dw: number, dh: number): { sx: number; sy: number; sw: number; sh: number } {
  if (vw <= 0 || vh <= 0 || dw <= 0 || dh <= 0) return { sx: 0, sy: 0, sw: vw, sh: vh };
  const scale = Math.max(dw / vw, dh / vh);
  const sw = Math.min(vw, dw / scale);
  const sh = Math.min(vh, dh / scale);
  return { sx: Math.floor((vw - sw) / 2), sy: Math.floor((vh - sh) / 2), sw: Math.floor(sw), sh: Math.floor(sh) };
}

/** R87: area panduan rasio di pratinjau — persegi tengah container cw×ch yang
 *  bertahan setelah cropRect R86 (sadar-orientasi: container tegak + 4:3 →
 *  panduan 3:4). null = bebas / sudah pas (tanpa panduan). Murni — diuji di
 *  tests/r87-wysiwyg.test.ts. */
export function aspectGuideRect(cw: number, ch: number, a: AspectOpt): { x: number; y: number; w: number; h: number } | null {
  let r = aspectNum(a);
  if (!r || cw <= 0 || ch <= 0) return null;
  if (cw < ch && r > 1) r = 1 / r; // ikut orientasi container — konsisten dgn cropRect R86
  const cur = cw / ch;
  if (Math.abs(cur - r) < 0.005) return null;
  if (cur < r) { const h = Math.round(cw / r); return { x: 0, y: Math.floor((ch - h) / 2), w: cw, h }; }
  const w = Math.round(ch * r);
  return { x: Math.floor((cw - w) / 2), y: 0, w, h: ch };
}

/** R87: persegi potong WYSIWYG DUA-TAHAP untuk still: (1) ke ASPEK STREAM
 *  (buang kelebihan sensor foto yang tak terlihat di pratinjau — mis. still
 *  4:3 vs stream 16:9; tanpa tahap ini hasil lebih LUAS dari pratinjau),
 *  lalu (2) ke ASPEK BIDANG (object-fit: cover). Komposisi dua potong-tengah
 *  = potongan pratinjau PERSIS. null = tanpa kerja berarti. Murni — diuji. */
export function wysiwygCropRect(stillW: number, stillH: number, streamW: number, streamH: number, dw: number, dh: number): { sx: number; sy: number; sw: number; sh: number } | null {
  if (stillW <= 0 || stillH <= 0 || dw <= 0 || dh <= 0) return null;
  let sx = 0, sy = 0, sw = stillW, sh = stillH;
  if (streamW > 0 && streamH > 0) {
    const r1 = coverRect(sw, sh, streamW, streamH);
    sx += r1.sx; sy += r1.sy; sw = r1.sw; sh = r1.sh;
  }
  const r2 = coverRect(sw, sh, dw, dh);
  sx += r2.sx; sy += r2.sy; sw = r2.sw; sh = r2.sh;
  if (sw > stillW - 2 && sh > stillH - 2) return null;
  return { sx, sy, sw, sh };
}

export interface FrameStats {
  mean: number;        // 0..1 rata-rata luminansi
  clipLow: number;     // 0..1 porsi piksel hampir hitam
  clipHigh: number;    // 0..1 porsi piksel hampir putih
  sharp: number;       // variansi Laplacian (makin besar makin tajam)
  bins: Uint32Array;   // 64 keranjang luminansi
  at: number;          // waktu pengambilan contoh (ms)
}

const HIST_BINS = 64;

/** Statistik satu contoh bingkai (murni — dari ImageData). */
export function frameStats(img: ImageData): FrameStats {
  const d = img.data;
  const n = img.width * img.height;
  const bins = new Uint32Array(HIST_BINS);
  let sum = 0;
  let lo = 0;
  let hi = 0;
  for (let i = 0; i < d.length; i += 4) {
    // Luminansi cepat (BT.601) — cukup akurat untuk pemantauan.
    const y = (d[i] * 299 + d[i + 1] * 587 + d[i + 2] * 114) / 1000;
    sum += y;
    if (y < 8) lo++;
    if (y > 247) hi++;
    bins[Math.min(HIST_BINS - 1, (y * HIST_BINS) >> 8)]++;
  }
  // Ketajaman: variansi Laplacian pada luminansi.
  const w = img.width;
  if (!_statLum || _statLum.length !== n) _statLum = new Float32Array(n); // R69: reuse
  const lum = _statLum;
  for (let i = 0, p = 0; i < d.length; i += 4, p++) lum[p] = (d[i] * 299 + d[i + 1] * 587 + d[i + 2] * 114) / 1000;
  let s1 = 0;
  let s2 = 0;
  let cnt = 0;
  for (let y = 1; y < img.height - 1; y++) {
    for (let x = 1; x < w - 1; x++) {
      const p = y * w + x;
      const lap = 4 * lum[p] - lum[p - 1] - lum[p + 1] - lum[p - w] - lum[p + w];
      s1 += lap;
      s2 += lap * lap;
      cnt++;
    }
  }
  const mean = n ? sum / (n * 255) : 0;
  const varLap = cnt ? s2 / cnt - (s1 / cnt) * (s1 / cnt) : 0;
  return { mean, clipLow: n ? lo / n : 0, clipHigh: n ? hi / n : 0, sharp: Math.max(0, varLap), bins, at: Date.now() };
}

export interface ExpoVerdict { level: 'ok' | 'gelap' | 'terang'; blur: boolean }

/** Vonis jujur (konservatif — hanya bersuara bila benar-benar buruk). */
export function expoVerdict(s: FrameStats | null): ExpoVerdict | null {
  if (!s || Date.now() - s.at > 4000) return null;
  let level: ExpoVerdict['level'] = 'ok';
  if (s.mean < 0.13) level = 'gelap';
  else if (s.mean > 0.90) level = 'terang';
  return { level, blur: s.sharp < 25 };
}

export function verdictToast(v: ExpoVerdict | null): string | null {
  if (!v) return null;
  if (v.level === 'gelap') return 'Foto TERSIMPAN, namun bingkai tampak sangat gelap — pertimbangkan nyalakan lampu atau naikkan EV, lalu jepret ulang.';
  if (v.level === 'terang') return 'Foto TERSIMPAN, namun bingkai tampak silang/terlalu terang — turunkan EV atau ubah arah bidik, lalu jepret ulang.';
  if (v.blur) return 'Foto TERSIMPAN, namun tampak kurang fokus/kabur — tahan HP lebih stabil atau ketuk layar untuk fokus, lalu jepret ulang.';
  return null;
}

// ---- Perekat kanvas (berjalan di browser saja) ----

const STAT_W = 160;
const STAT_H = 90;

// R69: kanvas & buffer DIPAKAI ULANG (alokasi sekali per ukuran). Sebelumnya
// setiap putaran 260ms membuat canvas + Float32Array baru — tekanan GC terasa
// di HP lemah saat histogram/peaking/verifikasi eksposur menyala. Buffer tak
// pernah keluar dari modul ini; frameStats tetap mengembalikan bins segar.
let _statCanvas: HTMLCanvasElement | null = null;
let _statLum: Float32Array | null = null;
let _peakLum: Float32Array | null = null;

function sampleCtx(c: HTMLCanvasElement, w: number, h: number): CanvasRenderingContext2D | null {
  if (c.width !== w || c.height !== h) { c.width = w; c.height = h; }
  const ctx = c.getContext('2d', { willReadFrequently: true });
  if (!ctx) return null;
  ctx.imageSmoothingEnabled = false;
  return ctx;
}

/**
 * Satu putaran pemrosesan bingkai:
 * - histogram (bilah kecil di pojok) bila histC diberikan;
 * - focus peaking (piksel tajam disorot) bila peakC diberikan;
 * - selalu mengembalikan statistik bingkai terbaru (untuk verifikasi eksposur).
 */
export function processFrame(v: HTMLVideoElement, histC: HTMLCanvasElement | null, peakC: HTMLCanvasElement | null): FrameStats | null {
  if (!v.videoWidth || !v.videoHeight || document.hidden) return null;
  // 1) Statistik dari contoh kecil (selisih cover tidak berpengaruh ke statistik).
  if (!_statCanvas) _statCanvas = document.createElement('canvas'); // R69: reuse
  const sc = _statCanvas;
  const sctx = sampleCtx(sc, STAT_W, STAT_H);
  if (!sctx) return null;
  sctx.drawImage(v, 0, 0, STAT_W, STAT_H);
  let img: ImageData;
  try { img = sctx.getImageData(0, 0, STAT_W, STAT_H); } catch { return null; }
  const stats = frameStats(img);

  // 2) Histogram — gambar kurva luminansi.
  if (histC) {
    const hw = 216;
    const hh = 88;
    const ctx = sampleCtx(histC, hw, hh);
    if (ctx) {
      ctx.clearRect(0, 0, hw, hh);
      // cari puncak (dengan penguatan agar kurva terlihat; minimal 1)
      let max = 1;
      for (let i = 1; i < HIST_BINS - 1; i++) if (stats.bins[i] > max) max = stats.bins[i];
      ctx.fillStyle = 'rgba(255,255,255,.9)';
      ctx.beginPath();
      ctx.moveTo(0, hh);
      const gain = (hh - 10) / Math.sqrt(max);
      for (let i = 0; i < HIST_BINS; i++) {
        const x = (i / (HIST_BINS - 1)) * hw;
        const y = hh - Math.min(hh - 2, Math.sqrt(stats.bins[i]) * gain);
        ctx.lineTo(x, y);
      }
      ctx.lineTo(hw, hh);
      ctx.closePath();
      ctx.fill();
      // penanda zona gelap/terang
      ctx.fillStyle = 'rgba(255,110,110,.35)';
      ctx.fillRect(0, 0, hw * 0.07, hh);
      ctx.fillRect(hw * 0.93, 0, hw * 0.07, hh);
      ctx.strokeStyle = 'rgba(255,255,255,.25)';
      ctx.beginPath();
      ctx.moveTo(hw / 2, 0); ctx.lineTo(hw / 2, hh);
      ctx.stroke();
    }
  }

  // 3) Focus peaking — sorot piksel bertepi tajam (sejajar pratinjau object-fit: cover).
  if (peakC) {
    const cw = peakC.clientWidth || 192;
    const ch = peakC.clientHeight || 108;
    const pw = Math.max(96, Math.min(320, Math.round(cw / 3)));
    const ph = Math.max(54, Math.round((pw * ch) / Math.max(1, cw)));
    const ctx = sampleCtx(peakC, pw, ph);
    if (ctx) {
      const src = coverRect(v.videoWidth, v.videoHeight, pw, ph);
      ctx.clearRect(0, 0, pw, ph);
      ctx.drawImage(v, src.sx, src.sy, src.sw, src.sh, 0, 0, pw, ph);
      let p: ImageData;
      try { p = ctx.getImageData(0, 0, pw, ph); } catch { return stats; }
      const d = p.data;
      if (!_peakLum || _peakLum.length !== pw * ph) _peakLum = new Float32Array(pw * ph); // R69: reuse
      const lum = _peakLum;
      for (let i = 0, q = 0; i < d.length; i += 4, q++) lum[q] = (d[i] * 299 + d[i + 1] * 587 + d[i + 2] * 114) / 1000;
      for (let i = 0; i < d.length; i += 4) { d[i + 3] = 0; } // mulai transparan
      const TH = 64; // ambang gradien
      for (let y = 1; y < ph - 1; y++) {
        for (let x = 1; x < pw - 1; x++) {
          const q = y * pw + x;
          const gx = Math.abs(lum[q + 1] - lum[q - 1]);
          const gy = Math.abs(lum[q + pw] - lum[q - pw]);
          if (gx + gy >= TH) {
            const i = q * 4;
            d[i] = 255; d[i + 1] = 214; d[i + 2] = 64; d[i + 3] = 200; // amber
          }
        }
      }
      ctx.putImageData(p, 0, 0);
    }
  }
  return stats;
}

/** Gambar teks watermark pojok kanan-bawah (halus, mudah dibaca di terang/gelap). */
export function drawWatermark(c: HTMLCanvasElement, text: string): void {
  const ctx = c.getContext('2d');
  if (!ctx || !text) return;
  const t = text.trim().slice(0, 40);
  if (!t) return;
  const fs = Math.max(13, Math.round(c.width / 34));
  ctx.font = `600 ${fs}px system-ui, -apple-system, 'Segoe UI', Roboto, sans-serif`;
  ctx.textAlign = 'right';
  ctx.textBaseline = 'bottom';
  const pad = Math.round(fs * 0.9);
  ctx.shadowColor = 'rgba(0,0,0,.55)';
  ctx.shadowBlur = Math.max(2, Math.round(fs / 5));
  ctx.fillStyle = 'rgba(255,255,255,.88)';
  ctx.fillText(t, c.width - pad, c.height - pad);
  ctx.shadowBlur = 0;
}

/** Enkode ulang kanvas jadi JPEG dengan kualitas tingkat kompresi workspace. */
export function canvasJpeg(c: HTMLCanvasElement): Promise<Blob> {
  return new Promise((res, rej) => c.toBlob((b) => (b ? res(b) : rej(new Error('encode'))), 'image/jpeg', tierSpec().jpegQ));
}

/** Terapkan pasca-proses hasil jepret: potong rasio + watermark. */
export async function postProcessImage(blob: Blob, aspect: AspectOpt, watermark: string): Promise<Blob> {
  if (aspect === 'free' && !watermark.trim()) return blob;
  const bmp = await createImageBitmap(blob);
  const c = document.createElement('canvas');
  const rect = cropRect(bmp.width, bmp.height, aspect);
  c.width = rect ? rect.sw : bmp.width;
  c.height = rect ? rect.sh : bmp.height;
  const ctx = c.getContext('2d')!;
  if (rect) ctx.drawImage(bmp, rect.sx, rect.sy, rect.sw, rect.sh, 0, 0, c.width, c.height);
  else ctx.drawImage(bmp, 0, 0);
  bmp.close();
  if (watermark.trim()) drawWatermark(c, watermark);
  return canvasJpeg(c);
}

/** Nilai slider terdekat yang valid menurut rentang perangkat. */
export function snapToRange(v: number, min: number, max: number, step: number): number {
  if (step <= 0) step = (max - min) / 100 || 1;
  let s = Math.round((v - min) / step) * step + min;
  s = Math.min(max, Math.max(min, s));
  // buang artefak floating point untuk tampilan
  return Math.abs(s - Math.round(s)) < 1e-9 ? Math.round(s) : Math.round(s * 100) / 100;
}

/** Warna label level airpas. */
export function levelColor(tilt: number): string {
  const a = Math.abs(tilt);
  return a <= 2 ? '#4ade80' : a <= 6 ? '#fbbf24' : '#ff7a76';
}
