// R52: Ekspor A4 300 DPI — susun foto terpilih jadi lembar siap cetak
// 2480×3508 piksel (210×297 mm @ 300 DPI), JPEG dengan penanda DPI di header
// JFIF supaya percetakan membaca 300 DPI otomatis. Semua proses di perangkat;
// foto asli tidak diubah; hasil = berkas unduhan (bukan item galeri).
import { buildZip, type ZipEntry } from './zip';
import { downloadFull } from './photos';
import { blobToFile, shareFiles } from './share';
import type { PhotoRec } from './types';

/** Ukuran A4 pada 300 DPI (portrait). */
export const A4_300 = { w: 2480, h: 3508 } as const;

export type A4LayoutKey = '1' | '2' | '4' | '8';
export interface A4LayoutDef { key: A4LayoutKey; label: string; per: number; cols: number; rows: number }
export const A4_LAYOUTS: A4LayoutDef[] = [
  { key: '1', label: '1 foto / lembar (besar)', per: 1, cols: 1, rows: 1 },
  { key: '2', label: '2 foto / lembar', per: 2, cols: 2, rows: 1 },
  { key: '4', label: '4 foto / lembar', per: 4, cols: 2, rows: 2 },
  { key: '8', label: '8 foto / lembar', per: 8, cols: 2, rows: 4 },
];
export const a4Layout = (k: A4LayoutKey): A4LayoutDef => A4_LAYOUTS.find((l) => l.key === k) ?? A4_LAYOUTS[0];

/** Kotak foto tiap lembar A4 (murni — ada unit test): kisi cols×rows dengan
 *  margin + jarak; sel diisi mode FIT (seluruh foto tampil, sisa putih —
 *  TIDAK memotong wajah seperti mode cover). */
export function a4Rects(def: A4LayoutDef, W: number, H: number, margin: number, gap: number): Rect[] {
  const m = Math.max(0, margin), g = Math.max(0, gap);
  const cw = (W - 2 * m - g * (def.cols - 1)) / def.cols;
  const ch = (H - 2 * m - g * (def.rows - 1)) / def.rows;
  const out: Rect[] = [];
  for (let r = 0; r < def.rows; r++)
    for (let c = 0; c < def.cols; c++)
      out.push({ x: m + c * (cw + g), y: m + r * (ch + g), w: cw, h: ch });
  return out.slice(0, def.per);
}
interface Rect { x: number; y: number; w: number; h: number }

/** Bagi n item jadi lembar (murni): [ [indeks...] per lembar ]. */
export function planA4Sheets<T>(items: T[], per: number): T[][] {
  const p = Math.max(1, Math.floor(per));
  const sheets: T[][] = [];
  for (let i = 0; i < items.length; i += p) sheets.push(items.slice(i, i + p));
  return sheets;
}

/** Gambar satu lembar: bitmap digambar FIT + dipusatkan di kotaknya. */
export function drawFit(ctx: CanvasRenderingContext2D, src: CanvasImageSource, sw: number, sh: number, r: Rect) {
  if (!sw || !sh) return;
  const s = Math.min(r.w / sw, r.h / sh);
  const dw = sw * s, dh = sh * s;
  ctx.drawImage(src, r.x + (r.w - dw) / 2, r.y + (r.h - dh) / 2, dw, dh);
}

// ---- penanda DPI di header JPEG (JFIF APP0) ---------------------------------
// Chrome menulis APP0 "JFIF" dengan density 1×1. Untuk cetak, ganti/ sisipkan
// segmen APP0 dengan X/Y density = 300, unit = titik per inci. Murni byte —
// ada unit test (sisip & ganti).
const APP0_DPI = (dpi: number): number[] => [
  0xFF, 0xE0, 0x00, 0x10, 0x4A, 0x46, 0x49, 0x46, 0x00, // APP0, len 16, "JFIF\0"
  0x01, 0x02, 0x01, // versi 1.2, unit = 1 (dpi)
  (dpi >> 8) & 0xFF, dpi & 0xFF, (dpi >> 8) & 0xFF, dpi & 0xFF,
  0x00, 0x00, // tanpa thumbnail
];

/** Sisip / ganti APP0 JFIF dengan density dpi. Mengembalikan byte baru. */
export function jpegWithDpi(bytes: Uint8Array<ArrayBuffer>, dpi: number): Uint8Array<ArrayBuffer> {
  if (!bytes || bytes.length < 4 || bytes[0] !== 0xFF || bytes[1] !== 0xD8) return bytes;
  const seg = APP0_DPI(Math.max(1, Math.min(0xFFFF, Math.round(dpi))));
  const hasApp0 = bytes[2] === 0xFF && bytes[3] === 0xE0;
  if (hasApp0) {
    const len = (bytes[4] << 8) | bytes[5]; // panjang segmen lama (MENCAKUP 2 byte panjang ini)
    const head = bytes.subarray(0, 2), rest = bytes.subarray(4 + len); // segmen = marker(2) + len
    const out = new Uint8Array(new ArrayBuffer(2 + seg.length + rest.length));
    out.set(head, 0); out.set(seg, 2); out.set(rest, 2 + seg.length);
    return out;
  }
  const out = new Uint8Array(new ArrayBuffer(bytes.length + seg.length));
  out.set(bytes.subarray(0, 2), 0); out.set(seg, 2); out.set(bytes.subarray(2), 2 + seg.length);
  return out;
}

/** Patch DPI sebuah JPEG Blob (idempoten: APP0 lama diganti, bukan ditumpuk). */
export async function blobWithDpi(blob: Blob, dpi = 300): Promise<Blob> {
  const bytes = new Uint8Array(await blob.arrayBuffer());
  return new Blob([jpegWithDpi(bytes, dpi)], { type: 'image/jpeg' });
}

// ---- orkestrasi ekspor -------------------------------------------------------

function saveBlob(blob: Blob, name: string) {
  const url = URL.createObjectURL(blob);
  const a = document.createElement('a');
  a.href = url; a.download = name;
  document.body.appendChild(a); a.click(); a.remove();
  setTimeout(() => URL.revokeObjectURL(url), 30_000);
}

export interface A4ExportOpts {
  layout: A4LayoutKey;
  margin?: number;   // default 60 px (±5 mm)
  gap?: number;      // default 40 px
  quality?: number;  // default 0.92
  deliver?: 'download' | 'share'; // default download
  onProgress?: (done: number, total: number, label: string) => void;
}
export interface A4ExportResult { sheets: number; files: number; bytes: number; share?: string }

/** Ekspor foto terpilih jadi lembar A4 300 DPI (JPEG, ZIP bila >1 lembar). */
export async function exportA4(recs: PhotoRec[], opts: A4ExportOpts): Promise<A4ExportResult> {
  if (!recs.length) throw new Error('Tidak ada foto terpilih.');
  const def = a4Layout(opts.layout);
  const margin = opts.margin ?? 60, gap = opts.gap ?? 40, q = opts.quality ?? 0.92;
  const sheets = planA4Sheets(recs, def.per);
  const stamp = new Date().toISOString().slice(0, 10).replace(/-/g, '');
  const entries: ZipEntry[] = [];
  let bytes = 0, done = 0;
  const total = recs.length + sheets.length;

  for (let si = 0; si < sheets.length; si++) {
    const part = sheets[si];
    const canvas = document.createElement('canvas');
    canvas.width = A4_300.w; canvas.height = A4_300.h;
    const ctx = canvas.getContext('2d')!;
    ctx.fillStyle = '#ffffff'; ctx.fillRect(0, 0, A4_300.w, A4_300.h);
    const rects = a4Rects(def, A4_300.w, A4_300.h, margin, gap);
    for (let i = 0; i < part.length; i++) {
      opts.onProgress?.(done, total, `mengambil foto ${done + 1}/${recs.length}`);
      const src = part[i];
      const blob = await downloadFull(src);
      if (!blob) throw new Error(`Foto "${src.filename || src.id.slice(0, 8)}" tidak tersedia (lokal/cloud). Periksa koneksi lalu coba lagi.`);
      const bmp = await createImageBitmap(blob);
      drawFit(ctx, bmp, bmp.width, bmp.height, rects[i] ?? rects[rects.length - 1]);
      bmp.close();
      done++;
    }
    opts.onProgress?.(done, total, `menulis lembar ${si + 1}/${sheets.length}`);
    const raw = await new Promise<Blob | null>((res) => canvas.toBlob(res, 'image/jpeg', q));
    if (!raw) throw new Error('Gagal membuat lembar A4.');
    const withDpi = await blobWithDpi(raw, 300);
    bytes += withDpi.size;
    entries.push({ name: `A4-300dpi_${stamp}_lembar${si + 1}-dari-${sheets.length}.jpg`, data: withDpi, mtime: Date.now() });
    done++;
  }

  if (entries.length === 1) {
    const e = entries[0];
    if (opts.deliver === 'share') {
      const out = await shareFiles([blobToFile(e.data, e.name, 'image/jpeg')]);
      return { sheets: 1, files: 1, bytes, share: out.result };
    }
    saveBlob(e.data, e.name);
    return { sheets: 1, files: 1, bytes };
  }
  const zip = await buildZip(entries);
  const zipName = `A4-300dpi_${stamp}_${sheets.length}-lembar.zip`;
  if (opts.deliver === 'share') {
    const out = await shareFiles([blobToFile(zip, zipName, 'application/zip')]);
    if (out.result !== 'shared' && out.result !== 'cancelled') saveBlob(zip, zipName);
    return { sheets: sheets.length, files: entries.length, bytes, share: out.result };
  }
  saveBlob(zip, zipName);
  return { sheets: sheets.length, files: entries.length, bytes };
}
