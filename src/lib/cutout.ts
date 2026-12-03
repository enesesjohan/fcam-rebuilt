// R24: potong latar (cutout) — AI bekerja DI PERANGKAT, hasil salinan baru
// PNG dengan latar transparan. Mesin ONNX Runtime Web + model dimuat dari
// rute publik /api/models/* (R2, cache immutable) TANPA membebani bundel
// aplikasi: ort di-import dinamis saat fitur pertama dipakai, dan berkas
// model disimpan di Cache API supaya unduhan besar hanya sekali per
// perangkat. Dua model: MODNet-fp16 (512, ringan — HP; versi q8 terbukti
// rusak di uji sandbox sehingga TIDAK dipakai) dan BiRefNet-1024-fp16
// (kualitas tinggi — butuh WebGPU, untuk laptop Chrome/Edge terbaru).
import { deleteBlob, putBlob } from './blobstore';
import { listPhotos, putPhoto, putThumb } from './db';
import { kick } from './sync';
import { sanitizeSegment } from '../../shared/filename';
import { apiUrl } from './native'; // R74: URL absolut worker di APK
import type { PhotoRec } from './types';

export type CutoutModel = 'modnet' | 'birefnet';

export interface CutoutModelInfo { file: string; label: string; note: string; firstMB: number }

export const CUTOUT_MODELS: Record<CutoutModel, CutoutModelInfo> = {
  modnet: {
    file: 'modnet-fp16.onnx', label: 'MODNet (cepat, 13 MB)',
    note: 'Cukup untuk potret wajah/badan — direkomendasikan di HP. Sekali pakai pertama mengunduh sekitar 27 MB (mesin + model), selanjutnya tersimpan di perangkat.',
    firstMB: 27,
  },
  birefnet: {
    file: 'birefnet-1024-fp16.onnx', label: 'BiRefNet (kualitas, 115 MB)',
    note: 'Tepi rambut/detail lebih halus — butuh laptop dengan WebGPU (Chrome/Edge terbaru). Sekali pakai pertama mengunduh sekitar 143 MB (mesin + model) — pastikan lewat wifi.',
    firstMB: 143,
  },
};

// ---- tipe minimal ort (diimpor dinamis; tanpa dependensi npm baru) ----
interface OrtTensor { data: Float32Array; dims: readonly number[] }
interface OrtSession {
  inputNames: string[]; outputNames: string[];
  run(feeds: Record<string, OrtTensor>): Promise<Record<string, OrtTensor>>;
  release(): Promise<void>;
}
interface OrtCtor {
  new (type: 'float32', data: Float32Array, dims: number[]): OrtTensor;
}
interface OrtModule {
  Tensor: OrtCtor;
  InferenceSession: { create(buf: ArrayBuffer, opt?: { executionProviders?: string[] }): Promise<OrtSession> };
  env: { wasm: { wasmPaths?: string; numThreads?: number; proxy?: boolean } };
}

const ORT_URL = '/api/models/ort.min.mjs';
let ortPromise: Promise<OrtModule> | null = null;

/** Muat mesin ort sekali per sesi (unduhan ±0,4 MB + wasm 14 MB saat pertama). */
async function ensureOrt(): Promise<OrtModule> {
  if (!ortPromise) {
    ortPromise = (async () => {
      // URL lewat variabel supaya bundler tidak mencoba me-resolve-nya.
      const m = (await import(/* @vite-ignore */ ORT_URL)) as unknown as OrtModule;
      m.env.wasm.wasmPaths = '/api/models/';
      m.env.wasm.numThreads = 1; // tanpa COOP/COEP: pastikan single-thread
      m.env.wasm.proxy = false;
      return m;
    })().catch((e: unknown) => {
      ortPromise = null;
      throw new Error('Mesin AI gagal dimuat — periksa koneksi lalu coba lagi. (' + (e instanceof Error ? e.message : String(e)) + ')');
    });
  }
  return ortPromise;
}

// ---- unduh berkas model via Cache API (besar cukup sekali) ----
const MCACHE = 'r24-cutout-models-v1';

async function modelBuffer(file: string): Promise<ArrayBuffer> {
  const url = apiUrl('/api/models/' + file); // R74: URL absolut di APK (Cache API menerima URL absolut)
  try {
    const r = await (await caches.open(MCACHE)).match(url);
    if (r) return r.arrayBuffer();
  } catch { /* tanpa Cache API (mode privat?) — lanjut fetch */ }
  const res = await fetch(url);
  if (!res.ok) throw new Error(`Model ${file} tidak tersedia dari server (HTTP ${res.status}). Coba lagi beberapa saat.`);
  try { await (await caches.open(MCACHE)).put(url, res.clone()); } catch { /* cache penuh — unduhan tetap jalan */ }
  return res.arrayBuffer();
}

// ---- sesi inferensi (maksimal 1 sesi aktif agar hemat memori) ----
const sessBox: { model?: CutoutModel; sess?: OrtSession } = {};

async function getSession(model: CutoutModel): Promise<OrtSession> {
  if (sessBox.model === model && sessBox.sess) return sessBox.sess;
  if (sessBox.sess) {
    const old = sessBox.sess;
    sessBox.sess = undefined; sessBox.model = undefined;
    void old.release().catch(() => { /* sesi lama dilepas best-effort */ });
  }
  const ort = await ensureOrt();
  const buf = await modelBuffer(CUTOUT_MODELS[model].file);
  let sess: OrtSession;
  if (model === 'birefnet') {
    if (!('gpu' in navigator)) throw new Error('BiRefNet butuh WebGPU — pilih MODNet di perangkat ini, atau jalankan di laptop Chrome/Edge terbaru.');
    try {
      sess = await ort.InferenceSession.create(buf, { executionProviders: ['webgpu'] });
    } catch (e) {
      throw new Error('WebGPU tidak siap di perangkat ini (' + (e instanceof Error ? e.message : String(e)) + ') — pilih MODNet saja.');
    }
  } else {
    sess = await ort.InferenceSession.create(buf, { executionProviders: ['wasm'] });
  }
  sessBox.model = model;
  sessBox.sess = sess;
  return sess;
}

// ============ fungsi murni (ada unit test) ============

/** Ukuran input MODNet: sisi terpendek 512, kedua sisi kelipatan 32 (div 32). */
export function modnetTarget(w: number, h: number): { w: number; h: number } {
  const s = 512 / Math.min(w, h);
  const snap = (v: number) => Math.max(32, Math.round((v * s) / 32) * 32);
  return { w: snap(w), h: snap(h) };
}

/** RGBA kanvas -> NCHW float32 ternormalisasi (mean/std per kanal, rescale 1/255). */
export function toNCHW(d: Uint8ClampedArray | Uint8Array, w: number, h: number, mean: number[], std: number[]): Float32Array {
  const n = w * h;
  const out = new Float32Array(3 * n);
  for (let i = 0, j = 0; j < n; i += 4, j++) {
    out[j] = (d[i] / 255 - mean[0]) / std[0];
    out[n + j] = (d[i + 1] / 255 - mean[1]) / std[1];
    out[2 * n + j] = (d[i + 2] / 255 - mean[2]) / std[2];
  }
  return out;
}

/** Ambil plane matte terakhir dari tensor output [1,1,h,w] maupun [1,h,w]. */
export function mattePlane(t: { data: ArrayLike<number>; dims: readonly number[] }): { data: ArrayLike<number>; w: number; h: number; off: number } {
  const w = t.dims[t.dims.length - 1];
  const h = t.dims[t.dims.length - 2];
  const off = Math.max(0, t.data.length - h * w);
  return { data: t.data, w, h, off };
}

/** Nama berkas hasil: dasar dari nama sumber + _potonglatar, unik anti-tabrak. */
export function cutoutFilename(srcFilename: string, taken: Iterable<string>, fallbackBase: string): string {
  const raw = (srcFilename || '').replace(/\.[^./\\]+$/, '').trim();
  const base = sanitizeSegment(raw || fallbackBase, 60, 'Foto');
  const used = new Set([...taken].map((x) => x.toLowerCase()));
  for (let n = 1; n < 100000; n++) {
    const f = `${base}_potonglatar${n > 1 ? n : ''}.png`;
    if (!used.has(f.toLowerCase())) return f;
  }
  return `${base}_potonglatar_${Date.now()}.png`;
}

/** Model bawaan per perangkat: laptop dengan WebGPU -> BiRefNet; lainnya MODNet. */
export function pickDefaultModel(finePointer?: boolean, hasGpu?: boolean): CutoutModel {
  const fine = finePointer ?? (typeof matchMedia !== 'undefined' && matchMedia('(pointer: fine)').matches);
  const gpu = hasGpu ?? (typeof navigator !== 'undefined' && 'gpu' in navigator);
  return fine && gpu ? 'birefnet' : 'modnet';
}

// ============ DOM: proses inti ============

const HALF_MEAN = [0.5, 0.5, 0.5];
const IMAGENET_MEAN = [0.485, 0.456, 0.406];
const IMAGENET_STD = [0.229, 0.224, 0.225];
/** Batas aman hasil PNG (server menolak foto > 25 MB). */
const MAX_PNG = 24 * 1024 * 1024;

async function blobToPng(bmp: ImageBitmap, mask: HTMLCanvasElement, scale: number): Promise<Blob> {
  const c = document.createElement('canvas');
  c.width = Math.max(1, Math.round(bmp.width * scale));
  c.height = Math.max(1, Math.round(bmp.height * scale));
  const x = c.getContext('2d')!;
  x.drawImage(bmp, 0, 0, c.width, c.height);
  x.globalCompositeOperation = 'destination-in';
  x.drawImage(mask, 0, 0, c.width, c.height);
  const b = await new Promise<Blob | null>((res) => c.toBlob((bb) => res(bb), 'image/png'));
  if (!b) throw new Error('Gagal menyusun hasil (kanvas penuh?).');
  return b;
}

/**
 * Potong latar satu foto. onStage dipanggil tiap ganti tahap supaya UI bisa
 * menampilkan progres yang jujur (unduhan pertama bisa lama di jaringan lambat).
 */
export async function cutoutOne(blob: Blob, model: CutoutModel, onStage?: (label: string) => void): Promise<Blob> {
  const bmp = await createImageBitmap(blob);
  try {
    const t = model === 'modnet' ? modnetTarget(bmp.width, bmp.height) : { w: 1024, h: 1024 };
    const cv = document.createElement('canvas');
    cv.width = t.w; cv.height = t.h;
    const cx = cv.getContext('2d', { willReadFrequently: true })!;
    cx.drawImage(bmp, 0, 0, t.w, t.h);
    const px = cx.getImageData(0, 0, t.w, t.h).data;
    onStage?.('memuat mesin & model AI (sekali di awal — bisa lama)');
    const ort = await ensureOrt();
    const sess = await getSession(model);
    onStage?.('AI memproses');
    const mean = model === 'modnet' ? HALF_MEAN : IMAGENET_MEAN;
    const std = model === 'modnet' ? HALF_MEAN : IMAGENET_STD;
    const input = new ort.Tensor('float32', toNCHW(px, t.w, t.h, mean, std), [1, 3, t.h, t.w]);
    const out = await sess.run({ [sess.inputNames[0]]: input });
    const matte = mattePlane(out[sess.outputNames[0]]);

    // mask alpha dari matte (kanvas kecil, diskalakan saat komposit)
    const mv = document.createElement('canvas');
    mv.width = matte.w; mv.height = matte.h;
    const mx = mv.getContext('2d')!;
    const img = mx.createImageData(matte.w, matte.h);
    for (let i = 0, j = 0; j < matte.w * matte.h; i += 4, j++) {
      const a = matte.data[matte.off + j];
      const v = a < 0 ? 0 : a > 1 ? 1 : a;
      img.data[i] = 255; img.data[i + 1] = 255; img.data[i + 2] = 255; img.data[i + 3] = Math.round(v * 255);
    }
    mx.putImageData(img, 0, 0);

    onStage?.('menyusun PNG');
    // PNG transparan bisa membengkak — bila melebihi batas aman, kecilkan bertahap.
    for (const scale of [1, 0.75, 0.5625, 0.42]) {
      const png = await blobToPng(bmp, mv, scale);
      if (png.size <= MAX_PNG || scale === 0.42) {
        if (png.size > MAX_PNG) throw new Error(`Hasil PNG masih ${Math.round(png.size / 1e6)} MB (batas 24 MB) — mulai dari foto yang lebih kecil.`);
        return png;
      }
    }
    throw new Error('Gagal menyusun PNG.');
  } finally {
    bmp.close();
  }
}

/** Thumbnail PNG kecil (alpha dijaga — berbeda dari makeThumb yang JPEG). */
async function pngThumb(blob: Blob, max = 240): Promise<Blob | null> {
  try {
    const bmp = await createImageBitmap(blob);
    const s = Math.min(1, max / Math.max(bmp.width, bmp.height));
    const c = document.createElement('canvas');
    c.width = Math.max(1, Math.round(bmp.width * s));
    c.height = Math.max(1, Math.round(bmp.height * s));
    c.getContext('2d')!.drawImage(bmp, 0, 0, c.width, c.height);
    bmp.close();
    return await new Promise((res) => c.toBlob((b) => res(b), 'image/png'));
  } catch { return null; }
}

/**
 * Simpan hasil cutout sebagai foto BARU (meniru jalur "potong video" R19):
 * metadata disalin dari foto sumber, state ready_to_upload, lalu sinkronisasi
 * digenjot. Hasil muncul di galeri akar (folder tidak di-copy — letak folder
 * milik server dan hanya berlaku untuk foto yang sudah tersinkron).
 */
export async function saveCutoutPhoto(src: PhotoRec, png: Blob): Promise<PhotoRec> {
  const id = crypto.randomUUID();
  const loc = await putBlob(id, png);
  const taken = (await listPhotos(src.accountId)).map((p) => p.filename);
  const fallback = sanitizeSegment(src.childName || src.activityName || 'Dokumentasi', 40);
  const filename = cutoutFilename(src.filename, taken, fallback);
  const rec: PhotoRec = {
    id, accountId: src.accountId, kind: 'photo',
    childName: src.childName, className: src.className, activityName: src.activityName, note: src.note ?? '',
    capturedAt: src.capturedAt, savedAt: Date.now(),
    mime: 'image/png', size: png.size, filename,
    deviceId: src.deviceId, deviceLabel: src.deviceLabel,
    state: 'ready_to_upload', loc, attempts: 0, nextRetryAt: 0,
  };
  try { await putPhoto(rec); } catch (e) { await deleteBlob(id, loc); throw e; }
  const th = await pngThumb(png);
  if (th) await putThumb(id, th).catch(() => { /* thumb gagal bukan fatal */ });
  kick();
  return rec;
}
