// R26: baca teks di foto (OCR) — mesin tesseract.js 7.0.0 berjalan DI
// PERANGKAT lewat Web Worker, seluruh aset di-host sendiri di R2 lewat
// rute publik /api/models/* (pola R24 ort.min.mjs + R25 dfn3): TANPA CDN
// pihak ketiga dan TANPA dependensi npm baru. Foto TIDAK diubah dan hasil
// teks TIDAK diunggah — hanya ditampilkan & bisa disalin.
//
// Rantai pemuatan (semuanya same-origin, cache HTTP immutable 1 thn):
//   1. /api/models/tesseract.esm.min.js  (63 KB)  — API utas-utama,
//      di-import dinamis (pola cutout.ts) supaya bundel app tak membesar.
//   2. /api/models/tesseract-worker.js   (111 KB) — skrip Web Worker
//      (blob importScripts — same-origin aman).
//   3. /api/models/tesseract-core-simd-lstm.wasm.js (3,9 MB) — mesin
//      leptonica+tesseract LSTM-only SIMD, wasm ter-embed base64.
//   4. /api/models/ind.traineddata.gz    (1,2 MB) — bahasa Indonesia
//      (tessdata 4.0.0_best_int); tesseract sendiri menyimpannya di
//      IndexedDB sehingga pemakai berikutnya tak mengunduh ulang.
// Pemakai pertama mengunduh ±5,3 MB — selanjutnya cepat (semua ter-cache).

// ---- URL lewat konstanta string pola cutout.ts (bundler tak ikutkan) ----
const TESS_URL = '/api/models/tesseract.esm.min.js';
const OCR_WORKER_PATH = '/api/models/tesseract-worker.js';
const OCR_CORE_PATH = '/api/models/tesseract-core-simd-lstm.wasm.js';
const OCR_LANG_PATH = '/api/models';
const OCR_LANG = 'ind';
const OEM_LSTM_ONLY = 1;

export const OCR_FIRST_MB = 5.3;
/** Batas sisi terpanjang foto yang diberikan ke mesin (foto HP 12 MP
 *  dipangkas agar proses 3x lebih cepat; teks cetak tetap terbaca). */
export const OCR_MAX_SIDE = 2200;

// ---- tipe minimal tesseract (di-import dinamis; tanpa dependensi npm) ----
interface TessLoggerMsg { status: string; progress: number }
interface TessWorker {
  recognize(image: Blob): Promise<{ data: { text: string } }>;
  terminate(): Promise<unknown>;
}
interface TessOptions {
  workerPath: string; corePath: string; langPath: string; gzip: boolean;
  logger: (m: TessLoggerMsg) => void;
}
interface TessModule {
  createWorker(langs?: string, oem?: number, options?: Partial<TessOptions>): Promise<TessWorker>;
}

/** Perangkat sanggup OCR? (butuh Web Worker + WebAssembly). */
export function ocrSupported(): boolean {
  try {
    return typeof Worker !== 'undefined'
      && typeof WebAssembly !== 'undefined'
      && typeof fetch !== 'undefined';
  } catch { return false; }
}

// ============ fungsi murni (ada unit test) ============

/** Peta status internal tesseract -> label jujur + persen (null = tak pasti). */
export function mapOcrStatus(status: string, progress: number): { label: string; pct: number | null } {
  const p = Math.max(0, Math.min(100, Math.round(progress * 100)));
  switch (status) {
    case 'loading tesseract core':
      return { label: 'memuat mesin OCR ±3,9 MB (sekali di awal — bisa lama di jaringan lambat)', pct: null };
    case 'initializing tesseract':
      return { label: 'menyiapkan mesin OCR', pct: null };
    case 'loading language traineddata':
      return { label: 'memuat data bahasa Indonesia', pct: p };
    case 'initializing api':
      return { label: 'menyiapkan pembaca teks', pct: null };
    case 'recognizing text':
      return { label: 'membaca teks di foto', pct: p };
    default:
      return { label: 'memproses (' + status + ')', pct: null };
  }
}

/** Ukuran kerja OCR: sisi terpanjang dibatasi OCR_MAX_SIDE (rasio dijaga). */
export function ocrTargetSize(w: number, h: number, maxSide = OCR_MAX_SIDE): { w: number; h: number } {
  const m = Math.max(w, h);
  if (m <= maxSide) return { w, h };
  const s = maxSide / m;
  return { w: Math.max(1, Math.round(w * s)), h: Math.max(1, Math.round(h * s)) };
}

/** Rapikan hasil mentah tesseract: spasi sisa di ujung baris + baris kosong beruntun. */
export function cleanOcrText(raw: string): string {
  return raw
    .replace(/[ \t]+\r?\n/g, '\n')
    .replace(/\r\n/g, '\n')
    .replace(/\n{3,}/g, '\n\n')
    .trim();
}

/** Hitung kata hasil OCR (untuk label "N kata" yang jujur). */
export function countWords(t: string): number {
  const s = t.trim();
  if (!s) return 0;
  return s.split(/\s+/).length;
}

// ============ DOM: pemuatan mesin + proses inti ============

type OcrProgressFn = (label: string, pct: number | null) => void;

/** Progress aktif diteruskan ke logger worker (worker dibuat sekali lalu
 *  dipakai ulang — logger tetap satu, penerimanya berganti per sesi). */
let activeProgress: OcrProgressFn | null = null;

let tessPromise: Promise<TessModule> | null = null;

/** Muat modul utas-utama tesseract sekali per sesi (unduhan ±63 KB). */
async function ensureTess(): Promise<TessModule> {
  if (!tessPromise) {
    tessPromise = (async () => {
      const m = (await import(/* @vite-ignore */ TESS_URL)) as unknown as { default: TessModule };
      if (!m || typeof m.default?.createWorker !== 'function') throw new Error('bentuk modul tesseract tak dikenal');
      return m.default;
    })().catch((e: unknown) => {
      tessPromise = null;
      throw new Error('Mesin OCR gagal dimuat dari server — periksa koneksi lalu coba lagi. ('
        + (e instanceof Error ? e.message : String(e)) + ')');
    });
  }
  return tessPromise;
}

let workerPromise: Promise<TessWorker> | null = null;

/** Ambil worker OCR (dibuat sekali per sesi, dipakai ulang antar foto). */
async function getOcrWorker(): Promise<TessWorker> {
  if (!workerPromise) {
    workerPromise = (async () => {
      const tess = await ensureTess();
      return await tess.createWorker(OCR_LANG, OEM_LSTM_ONLY, {
        workerPath: OCR_WORKER_PATH,
        corePath: OCR_CORE_PATH, // berakhiran .js -> dipakai apa adanya (SIMD LSTM)
        langPath: OCR_LANG_PATH, // + /ind.traineddata.gz (gzip default)
        gzip: true,
        logger: (m) => {
          const p = mapOcrStatus(m.status, m.progress);
          activeProgress?.(p.label, p.pct);
        },
      });
    })().catch((e: unknown) => {
      workerPromise = null; // gagal init -> sesi berikutnya coba lagi dari awal
      throw new Error('Mesin OCR gagal disiapkan di perangkat ini ('
        + (e instanceof Error ? e.message : String(e)) + '). Coba muat ulang halaman lalu ulangi.');
    });
  }
  return workerPromise;
}

/** Kecilkan foto besar (dan bakar orientasi EXIF) sebelum masuk mesin. */
async function prepareImage(blob: Blob): Promise<Blob> {
  let bmp: ImageBitmap;
  try {
    bmp = await createImageBitmap(blob);
  } catch (e: unknown) {
    throw new Error('Foto gagal dibuka di perangkat ini ('
      + (e instanceof Error ? e.message : String(e)) + '). Berkas mungkin rusak atau formatnya tidak didukung browser.');
  }
  try {
    const t = ocrTargetSize(bmp.width, bmp.height);
    if (t.w === bmp.width && t.h === bmp.height) return blob; // kecil: apa adanya
    const c = document.createElement('canvas');
    c.width = t.w;
    c.height = t.h;
    const x = c.getContext('2d')!;
    x.fillStyle = '#ffffff'; // PNG transparan (hasil potong latar) -> dasar putih
    x.fillRect(0, 0, t.w, t.h);
    x.drawImage(bmp, 0, 0, t.w, t.h);
    const out = await new Promise<Blob | null>((res) => c.toBlob((b) => res(b), 'image/jpeg', 0.92));
    return out ?? blob; // kanvas penuh? teruskan yang asli (jangan gagal total)
  } finally {
    bmp.close();
  }
}

/**
 * Baca teks pada satu foto. onProgress dipanggil dengan label jujur +
 * persen bila diketahui (null = tahap tanpa persen, mis. unduhan mesin).
 * Foto asli tidak diubah; hasil teks tidak diunggah.
 */
export async function ocrPhoto(blob: Blob, onProgress?: OcrProgressFn): Promise<string> {
  activeProgress = onProgress ?? null;
  try {
    onProgress?.('menyiapkan foto', null);
    const img = await prepareImage(blob);
    const w = await getOcrWorker();
    const { data } = await w.recognize(img);
    const text = cleanOcrText(data?.text ?? '');
    if (!text) {
      throw new Error('Tidak ada teks yang terbaca. Paling jitu untuk teks CETAK yang jelas dan terang — dekati objeknya atau perbaiki pencahayaan, lalu coba lagi.');
    }
    return text;
  } finally {
    activeProgress = null;
  }
}
