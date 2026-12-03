// R52: Kolase 1:1 — gabungkan 2–12 foto jadi SATU foto baru persegi (1:1).
// Semua proses di perangkat: foto sumber diambil (lokal/Cloud), digambar ke
// kanvas persegi dengan kisi seimbang (baris atas lebih penuh), lalu disimpan
// sebagai foto baru yang langsung ikut antre unggah — meniru pola R41
// (ekspor frame video): foto asli TIDAK PERNAH diubah.
import { deleteBlob, putBlob } from './blobstore';
import { listPhotos, putPhoto, putThumb } from './db';
import { kick } from './sync';
import { downloadFull, makeThumb } from './photos';
import { uniqueFilename } from '../../shared/filename';
import { photoNames, type PhotoRec } from './types';

/** Maksimal foto per kolase (kisi 3×4 masih enak dilihat; lebih dari itu sepihak sel). */
export const KOLASE_MAX = 12;
/** Ukuran sisi kolase (piksel) yang ditawarkan di UI. */
export const KOLASE_SIZES = [1080, 2048, 3000] as const;
export type KolaseSize = (typeof KOLASE_SIZES)[number];

/** Baris kisi seimbang utk n foto (murni — ada unit test): jumlah sel per baris,
 *  baris awal lebih penuh. Sel berorientasi POTRET (foto sekolah umumnya 3:4)
 *  karena jumlah baris memakai ceil: 2→[2] · 3→[2,1] · 4→[2,2] · 5→[2,2,1] ·
 *  6→[2,2,2] · 7→[3,2,2] · 8→[3,3,2] · 9→[3,3,3] · 12→[3,3,3,3]. */
export function kolaseRows(n: number): number[] {
  const cnt = Math.max(1, Math.min(KOLASE_MAX, Math.floor(n)));
  const r = cnt <= 2 ? 1 : Math.ceil(Math.sqrt(cnt));
  const base = Math.floor(cnt / r), extra = cnt % r;
  const rows: number[] = [];
  let left = cnt;
  for (let i = 0; i < r; i++) {
    const c = Math.min(left, i < extra ? base + 1 : base);
    if (c <= 0) break;
    rows.push(c); left -= c;
  }
  if (left > 0) rows[rows.length - 1] += left; // pengaman pembulatan
  return rows;
}

export interface Rect { x: number; y: number; w: number; h: number }

/** Kotak sel tiap foto pada kanvas W×H (murni — ada unit test): tinggi baris
 *  seragam, tiap baris dipusatkan, jarak `gap` di semua sisi. */
export function kolaseCells(rows: number[], W: number, H: number, gap: number): Rect[] {
  const g = Math.max(0, Math.min(gap, Math.min(W, H) / 8));
  const nRows = rows.length || 1;
  const rowH = (H - g * (nRows + 1)) / nRows;
  const cells: Rect[] = [];
  let y = g;
  for (const cnt of rows) {
    const cw = (W - g * (cnt + 1)) / cnt;
    const x0 = (W - (cw * cnt + g * (cnt - 1))) / 2; // pusatkan baris
    for (let i = 0; i < cnt; i++) cells.push({ x: x0 + i * (cw + g), y, w: cw, h: rowH });
    y += rowH + g;
  }
  return cells;
}

/** Gambar sumber ke kotak sel dengan mode COVER (isi penuh, potong berlebih —
 *  rasio tiap sel konsisten, kolase terlihat rapi). */
export function drawCover(ctx: CanvasRenderingContext2D, src: CanvasImageSource, sw: number, sh: number, r: Rect) {
  if (!sw || !sh) return;
  const s = Math.max(r.w / sw, r.h / sh);
  const dw = sw * s, dh = sh * s;
  ctx.drawImage(src, r.x + (r.w - dw) / 2, r.y + (r.h - dh) / 2, dw, dh);
}

/** Susun kolase: blobs → kanvas persegi → JPEG. Progres 0–100 per foto. */
export async function composeKolase(
  sources: { blob: Blob }[],
  opts: { size: KolaseSize; gap?: number; bg?: string; quality?: number; onProgress?: (pct: number, label: string) => void },
): Promise<Blob> {
  const n = sources.length;
  if (!n) throw new Error('Tidak ada foto untuk kolase.');
  const W = opts.size, H = opts.size;
  const canvas = document.createElement('canvas');
  canvas.width = W; canvas.height = H;
  const ctx = canvas.getContext('2d')!;
  ctx.fillStyle = opts.bg ?? '#ffffff';
  ctx.fillRect(0, 0, W, H);
  const cells = kolaseCells(kolaseRows(n), W, H, opts.gap ?? 10);
  for (let i = 0; i < n; i++) {
    opts.onProgress?.(Math.round((i / n) * 90), `menyusun foto ${i + 1}/${n}`);
    const bmp = await createImageBitmap(sources[i].blob);
    drawCover(ctx, bmp, bmp.width, bmp.height, cells[i] ?? cells[cells.length - 1]);
    bmp.close();
  }
  opts.onProgress?.(95, 'menyimpan kolase');
  const out = await new Promise<Blob | null>((res) => canvas.toBlob(res, 'image/jpeg', opts.quality ?? 0.88));
  if (!out) throw new Error('Gagal menyusun kolase.');
  return out;
}

export interface KolaseResult { rec: PhotoRec; blob: Blob }

/** Buat kolase dari rekaman foto + LANGSUNG jadi foto baru (antre unggah).
 *  Metadata diwarisi dari foto pertama; catatan menyebut jumlah sumber.
 *  Foto asli tidak berubah (hasil = berkas baru, pola R41 ekspor frame). */
export async function createKolasePhoto(
  accountId: string,
  recs: PhotoRec[],
  opts: { size: KolaseSize; gap?: number; bg?: string; onProgress?: (pct: number, label: string) => void },
): Promise<KolaseResult> {
  if (!recs.length) throw new Error('Tidak ada foto terpilih.');
  const blobs: Blob[] = [];
  for (let i = 0; i < recs.length; i++) {
    opts.onProgress?.(Math.round((i / recs.length) * 40), `mengambil foto ${i + 1}/${recs.length}`);
    const b = await downloadFull(recs[i]);
    if (!b) throw new Error(`Foto "${recs[i].filename || recs[i].id.slice(0, 8)}" tidak tersedia (lokal/cloud). Periksa koneksi lalu coba lagi.`);
    blobs.push(b);
  }
  const jpeg = await composeKolase(blobs.map((blob) => ({ blob })), {
    size: opts.size, gap: opts.gap, bg: opts.bg,
    onProgress: (p, l) => opts.onProgress?.(40 + Math.round(p * 0.5), l),
  });

  const id = crypto.randomUUID();
  const loc = await putBlob(id, jpeg);
  const src = recs[0];
  const names = recs.flatMap((r) => photoNames(r)).filter(Boolean).slice(0, 4);
  const t = Date.now();
  const taken = (await listPhotos(accountId)).map((p) => p.filename);
  const filename = uniqueFilename({
    capturedAt: t, offsetMin: new Date(t).getTimezoneOffset(),
    childName: names[0] || 'Kolase', className: src.className, mime: 'image/jpeg',
    extraNames: names.length > 1 ? names.slice(1) : undefined,
  }, taken);
  const rec: PhotoRec = {
    id, accountId, kind: 'photo',
    childName: names[0] || '', className: src.className || '', activityName: src.activityName || 'Dokumentasi',
    note: `Kolase ${recs.length} foto (dibuat di perangkat ini — foto asli tidak berubah).`,
    capturedAt: t, savedAt: t,
    mime: 'image/jpeg', size: jpeg.size, filename,
    deviceId: src.deviceId, deviceLabel: src.deviceLabel,
    state: 'ready_to_upload', loc, attempts: 0, nextRetryAt: 0,
  };
  try { await putPhoto(rec); } catch (e) { await deleteBlob(id, loc); throw e; }
  const th = await makeThumb(jpeg);
  if (th) await putThumb(id, th).catch(() => {});
  opts.onProgress?.(100, 'selesai');
  kick();
  return { rec, blob: jpeg };
}
