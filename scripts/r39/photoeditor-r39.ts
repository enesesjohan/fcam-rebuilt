// R39: editor foto lengkap — putar, balik, luruskan, pangkas (rasio bebas &
// preset), perbaikan (cerah/kontras/saturasi), ubah ukuran, bandingkan asli.
// Semua diproses DI PERANGKAT lewat kanvas. Hasil = SALINAN BARU yang ikut
// antre unggah (pola Potong latar R24 / Bersihkan suara R25) — foto asli
// TIDAK PERNAH diubah. Geometri dipecah jadi fungsi murni (ada unit test):
//   sumber (W×H)
//     -> orientasi   : putar 90° bertingkat + balik H/V        (ow × oh)
//     -> luruskan    : putar halus ±45° di kanvas diperbesar    (sw × sh)
//     -> pangkas     : ambil kotak crop dari kanvas lurus       (cw × ch)
//     -> ubah ukuran : turun-skala sisi terpanjang (tak pernah naik)
//     -> encode      : PNG bila sumber PNG (jaga transparan), selain itu JPEG
import { deleteBlob, putBlob } from './blobstore';
import { listPhotos, putPhoto, putThumb } from './db';
import { kick } from './sync';
import { sanitizeSegment } from '../../shared/filename';
import type { PhotoRec } from './types';

/** Batas aman hasil (server menolak foto > 25 MB). */
export const MAX_OUT = 24 * 1024 * 1024;
/** Ukuran sisi terpanjang crop minimum (px ruang gambar). */
export const EDIT_MIN_CROP = 32;
/** Batas slider luruskan (derajat, kiri-kanan). */
export const EDIT_MAX_ANGLE = 45;

export interface EditEnhance { bright: number; contrast: number; saturate: number } // -50..50
export interface EditRect { x: number; y: number; w: number; h: number }
export type EditAspect = 'free' | '1:1' | '4:3' | '3:4' | '16:9' | '9:16';

export const EDIT_ASPECTS: readonly { id: EditAspect; label: string }[] = [
  { id: 'free', label: 'Bebas' }, { id: '1:1', label: '1:1' }, { id: '4:3', label: '4:3' },
  { id: '3:4', label: '3:4' }, { id: '16:9', label: '16:9' }, { id: '9:16', label: '9:16' },
];

/** Pilihan sisi terpanjang hasil (0 = ukuran asli hasil crop). */
export const EDIT_SIZES: readonly number[] = [0, 2048, 1600, 1280, 1024, 800];
export const sizeLabel = (n: number): string => (n === 0 ? 'Asli' : `${n} px`);

export interface EditPlan {
  quarterTurns: 0 | 1 | 2 | 3; // putar 90° searah jarum jam
  flipH: boolean; flipV: boolean;
  angleDeg: number;             // luruskan: -45..45, langkah .5
  crop: EditRect;               // ruang kanvas lurus (sw × sh)
  aspect: EditAspect;
  enhance: EditEnhance;
  longest: number;              // 0 = asli; else sisi terpanjang hasil
}

export const NO_ENHANCE: EditEnhance = { bright: 0, contrast: 0, saturate: 0 };

export function initialPlan(w: number, h: number): EditPlan {
  return { quarterTurns: 0, flipH: false, flipV: false, angleDeg: 0, crop: { x: 0, y: 0, w, h }, aspect: 'free', enhance: { ...NO_ENHANCE }, longest: 0 };
}

/** Apakah ada perubahan sama sekali (untuk kunci tombol Simpan). */
export function editChanged(a: EditPlan, w: number, h: number, b: EditPlan = initialPlan(w, h)): boolean {
  return a.quarterTurns !== b.quarterTurns || a.flipH !== b.flipH || a.flipV !== b.flipV || a.angleDeg !== b.angleDeg
    || a.crop.x !== b.crop.x || a.crop.y !== b.crop.y || a.crop.w !== b.crop.w || a.crop.h !== b.crop.h
    || a.enhance.bright !== b.enhance.bright || a.enhance.contrast !== b.enhance.contrast || a.enhance.saturate !== b.enhance.saturate
    || a.longest !== b.longest;
}

// ============ fungsi murni (ada unit test) ============

const rad = (deg: number): number => (deg * Math.PI) / 180;

/** Ukuran setelah putar 90° bertingkat (putar ganjil = tukar sisi). */
export function orientedSize(w: number, h: number, quarterTurns: number): { w: number; h: number } {
  return quarterTurns % 2 === 1 ? { w: h, h: w } : { w, h };
}

/** Kotak pembatas setelah putar halus di kanvas diperbesar (dibulatkan ke atas). */
export function straightSize(w: number, h: number, angleDeg: number): { w: number; h: number } {
  const a = Math.abs(rad(angleDeg));
  const c = Math.abs(Math.cos(a)); const s = Math.abs(Math.sin(a));
  return { w: Math.ceil(w * c + h * s), h: Math.ceil(w * s + h * c) };
}

/** Nilai rasio preset (null = bebas). */
export function aspectRatio(a: EditAspect): number | null {
  switch (a) {
    case '1:1': return 1; case '4:3': return 4 / 3; case '3:4': return 3 / 4;
    case '16:9': return 16 / 9; case '9:16': return 9 / 16; default: return null;
  }
}

/** Persegi panjang TERBESAR ber-rasio tertentu yang muat di (w,h), dipusatkan. */
export function inscribeRect(w: number, h: number, ratio: number | null): EditRect {
  if (!(w > 0) || !(h > 0)) return { x: 0, y: 0, w: Math.max(0, w), h: Math.max(0, h) };
  if (ratio == null || !(ratio > 0)) return { x: 0, y: 0, w, h };
  let rw = w; let rh = w / ratio;
  if (rh > h) { rh = h; rw = h * ratio; }
  return { x: (w - rw) / 2, y: (h - rh) / 2, w: rw, h: rh };
}

/** Jepit kotak ke batas + ukuran minimum (tanpa mengubah rasio bila terkunci). */
export function clampRect(r: EditRect, bounds: { w: number; h: number }, min = EDIT_MIN_CROP): EditRect {
  const w = Math.min(Math.max(r.w, Math.min(min, bounds.w)), bounds.w);
  const h = Math.min(Math.max(r.h, Math.min(min, bounds.h)), bounds.h);
  const x = Math.min(Math.max(r.x, 0), bounds.w - w);
  const y = Math.min(Math.max(r.y, 0), bounds.h - h);
  return { x, y, w, h };
}

/** Geser kotak (dipaksa tetap di dalam batas). */
export function moveRect(r: EditRect, dx: number, dy: number, bounds: { w: number; h: number }): EditRect {
  return clampRect({ ...r, x: r.x + dx, y: r.y + dy }, bounds);
}

/** Pasangkan ulang kotak ke rasio preset (pusat dipertahankan, muat di batas). */
export function fitRectToAspect(r: EditRect, ratio: number | null, bounds: { w: number; h: number }): EditRect {
  if (ratio == null || !(ratio > 0)) return clampRect(r, bounds);
  const cx = r.x + r.w / 2; const cy = r.y + r.h / 2;
  // mulai dari sisi panjang terbesar yang muat, lalu turunkan bila meluber.
  let w = Math.min(r.w, bounds.w); let h = w / ratio;
  if (h > Math.min(r.h, bounds.h)) { h = Math.min(r.h, bounds.h); w = h * ratio; }
  w = Math.min(w, bounds.w); h = Math.min(h, bounds.h);
  if (w < EDIT_MIN_CROP || h < EDIT_MIN_CROP) return inscribeRect(bounds.w, bounds.h, ratio);
  return { x: cx - w / 2, y: cy - h / 2, w, h };
}

export type EditHandle = 'nw' | 'ne' | 'sw' | 'se' | 'n' | 'e' | 's' | 'w';

/** Ubah ukuran lewat satu pegangan; rasio terkunci bila preset dipilih. */
export function resizeRectByHandle(r: EditRect, hnd: EditHandle, dx: number, dy: number, bounds: { w: number; h: number }, ratio: number | null, min = EDIT_MIN_CROP): EditRect {
  let { x, y, w, h } = r;
  const west = hnd === 'nw' || hnd === 'sw' || hnd === 'w';
  const east = hnd === 'ne' || hnd === 'se' || hnd === 'e';
  const north = hnd === 'nw' || hnd === 'ne' || hnd === 'n';
  const south = hnd === 'sw' || hnd === 'se' || hnd === 's';
  if (east) w += dx;
  if (west) { w -= dx; x += dx; }
  if (south) h += dy;
  if (north) { h -= dy; y += dy; }
  if (ratio != null && ratio > 0) {
    // kunci rasio: sisi yang berubah paling banyak menentukan pasangannya.
    const dw = east || west ? w - r.w : 0; const dh = south || north ? h - r.h : 0;
    if (Math.abs(dw) >= Math.abs(dh)) h = w / ratio; else w = h * ratio;
    if (north) y = r.y + (r.h - h);
    if (west) x = r.x + (r.w - w);
  }
  const c = clampRect({ x, y, w, h }, bounds, min);
  if (ratio != null && ratio > 0) {
    // pasca-jepit, rasio bisa meleset sedikit — samakan lagi lewat tinggi.
    const cw = Math.min(c.w, c.h * ratio); const ch = cw / ratio;
    return { x: c.x + (c.w - cw) / 2, y: c.y + (c.h - ch) / 2, w: cw, h: ch };
  }
  return c;
}

/** Ukuran hasil akhir (turun-skala saja; longest 0 = asli). */
export function resizeDims(w: number, h: number, longest: number): { w: number; h: number } {
  if (!(longest > 0)) return { w: Math.round(w), h: Math.round(h) };
  const m = Math.max(w, h);
  if (m <= longest) return { w: Math.round(w), h: Math.round(h) };
  const s = longest / m;
  return { w: Math.max(1, Math.round(w * s)), h: Math.max(1, Math.round(h * s)) };
}

/** String filter kanvas CSS utk perbaikan (0/0/0 -> 'none'). */
export function enhanceFilter(e: EditEnhance): string {
  const b = 1 + e.bright / 100; const c = 1 + e.contrast / 100; const s = 1 + e.saturate / 100;
  if (b === 1 && c === 1 && s === 1) return 'none';
  return `brightness(${b.toFixed(3)}) contrast(${c.toFixed(3)}) saturate(${s.toFixed(3)})`;
}

/** Apakah browser ini mendukung ctx.filter (perbaikan warna). Safari lama tidak. */
export function enhanceSupported(): boolean {
  try {
    const x = document.createElement('canvas').getContext('2d');
    return x != null && 'filter' in x;
  } catch { return false; }
}

/** Mime hasil: sumber PNG -> PNG (jaga transparan hasil cutout); selain itu JPEG. */
export function outMime(srcMime: string): 'image/png' | 'image/jpeg' {
  return srcMime === 'image/png' ? 'image/png' : 'image/jpeg';
}

/** Nama berkas hasil: dasar nama sumber + _sunting, unik anti-tabrak. */
export function editorFilename(srcFilename: string, taken: Iterable<string>, fallbackBase: string, ext = 'jpg'): string {
  const raw = (srcFilename || '').replace(/\.[^./\\]+$/, '').trim();
  const base = sanitizeSegment(raw || fallbackBase, 60, 'Foto');
  const used = new Set([...taken].map((x) => x.toLowerCase()));
  for (let n = 1; n < 100000; n++) {
    const f = `${base}_sunting${n > 1 ? n : ''}.${ext}`;
    if (!used.has(f.toLowerCase())) return f;
  }
  return `${base}_sunting_${Date.now()}.${ext}`;
}

// ============ DOM: proses inti ============

function mkCanvas(w: number, h: number): HTMLCanvasElement {
  const c = document.createElement('canvas');
  c.width = Math.max(1, Math.round(w)); c.height = Math.max(1, Math.round(h));
  return c;
}

/** Tahap 1+2: kanvas lurus (orientasi + luruskan). Ukurannya (sw, sh). */
export function straightCanvas(bmp: ImageBitmap | HTMLCanvasElement, plan: EditPlan, keepAlpha: boolean): HTMLCanvasElement {
  const W = bmp.width; const H = bmp.height;
  const o = orientedSize(W, H, plan.quarterTurns);
  // orientasi
  const oc = mkCanvas(o.w, o.h);
  const ox = oc.getContext('2d')!;
  ox.translate(o.w / 2, o.h / 2);
  if (plan.quarterTurns) ox.rotate(rad(plan.quarterTurns * 90));
  ox.scale(plan.flipH ? -1 : 1, plan.flipV ? -1 : 1);
  ox.drawImage(bmp, -W / 2, -H / 2);
  // luruskan
  const s = straightSize(o.w, o.h, plan.angleDeg);
  const sc = mkCanvas(s.w, s.h);
  const sx = sc.getContext('2d')!;
  if (!keepAlpha) { sx.fillStyle = '#fff'; sx.fillRect(0, 0, s.w, s.h); }
  sx.translate(s.w / 2, s.h / 2);
  if (plan.angleDeg) sx.rotate(rad(plan.angleDeg));
  sx.drawImage(oc, -o.w / 2, -o.h / 2);
  return sc;
}

/**
 * Render hasil suntingan penuh (pangkas + perbaikan + ubah ukuran) jadi Blob.
 * onStage dipanggil tiap ganti tahap supaya UI bisa menampilkan progres jujur.
 */
export async function renderEdited(blob: Blob, plan: EditPlan, onStage?: (label: string) => void): Promise<{ blob: Blob; w: number; h: number; mime: string }> {
  onStage?.('membaca foto');
  const bmp = await createImageBitmap(blob, { imageOrientation: 'from-image' });
  try {
    onStage?.('menyusun hasil');
    const mime = outMime(blob.type);
    const keepAlpha = mime === 'image/png';
    const sc = straightCanvas(bmp, plan, keepAlpha);
    const cr = clampRect(plan.crop, { w: sc.width, h: sc.height });
    const dims = resizeDims(cr.w, cr.h, plan.longest);
    const fc = mkCanvas(dims.w, dims.h);
    const fx = fc.getContext('2d')!;
    if (!keepAlpha) { fx.fillStyle = '#fff'; fx.fillRect(0, 0, dims.w, dims.h); }
    fx.filter = enhanceFilter(plan.enhance);
    fx.drawImage(sc, cr.x, cr.y, cr.w, cr.h, 0, 0, dims.w, dims.h);
    fx.filter = 'none';
    onStage?.('menyimpan berkas');
    for (const q of mime === 'image/png' ? [undefined] : [0.92, 0.85, 0.75]) {
      const out = await new Promise<Blob | null>((res) => fc.toBlob((b) => res(b), mime, q));
      if (!out) throw new Error('Gagal menyusun hasil (kanvas penuh?).');
      if (out.size <= MAX_OUT) return { blob: out, w: dims.w, h: dims.h, mime };
      if (mime === 'image/png') {
        // PNG bengkak (cth. hasil cutout) -> turun-skala bertahap ala R24.
        if (dims.w > 1200 || dims.h > 1200) {
          const s = Math.min(1200 / Math.max(dims.w, dims.h), 1);
          const dc = mkCanvas(dims.w * s, dims.h * s);
          const dx = dc.getContext('2d')!;
          dx.drawImage(fc, 0, 0, dc.width, dc.height);
          const small = await new Promise<Blob | null>((res) => dc.toBlob((b) => res(b), 'image/png'));
          if (small && small.size <= MAX_OUT) return { blob: small, w: dc.width, h: dc.height, mime };
        }
        throw new Error(`Hasil PNG masih ${Math.round(out.size / 1e6)} MB (batas 24 MB) — mulai dari foto yang lebih kecil.`);
      }
    }
    throw new Error('Hasil melebihi 24 MB — pilih ukuran lebih kecil lalu coba lagi.');
  } finally {
    bmp.close();
  }
}

/** Simpan hasil suntingan sebagai foto BARU (meniru jalur R24 saveCutoutPhoto). */
export async function saveEditedPhoto(src: PhotoRec, out: Blob, mime: string): Promise<PhotoRec> {
  const id = crypto.randomUUID();
  const loc = await putBlob(id, out);
  const taken = (await listPhotos(src.accountId)).map((p) => p.filename);
  const fallback = sanitizeSegment(src.childName || src.activityName || 'Dokumentasi', 40);
  const ext = mime === 'image/png' ? 'png' : 'jpg';
  const filename = editorFilename(src.filename, taken, fallback, ext);
  const rec: PhotoRec = {
    id, accountId: src.accountId, kind: 'photo',
    childName: src.childName, className: src.className, activityName: src.activityName, note: src.note ?? '',
    capturedAt: src.capturedAt, savedAt: Date.now(),
    mime, size: out.size, filename,
    deviceId: src.deviceId, deviceLabel: src.deviceLabel,
    state: 'ready_to_upload', loc, attempts: 0, nextRetryAt: 0,
  };
  try { await putPhoto(rec); } catch (e) { await deleteBlob(id, loc); throw e; }
  try {
    const th = await (async (): Promise<Blob | null> => {
      try {
        const b = await createImageBitmap(out);
        const s = Math.min(1, 240 / Math.max(b.width, b.height));
        const c = mkCanvas(b.width * s, b.height * s);
        c.getContext('2d')!.drawImage(b, 0, 0, c.width, c.height);
        b.close();
        return await new Promise<Blob | null>((res) => c.toBlob((bb) => res(bb), 'image/jpeg', 0.8));
      } catch { return null; }
    })();
    if (th) await putThumb(id, th).catch(() => { /* thumb gagal bukan fatal */ });
  } catch { /* thumb gagal bukan fatal */ }
  kick();
  return rec;
}
