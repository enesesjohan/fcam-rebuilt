/** R52: kolase 1:1 (persegi) dari 2–4 foto pilihan di galeri.
 *  Kanvas 2400 × 2400 piksel = 8 × 8 inci pada 300 DPI (pas dicetak ±20 × 20 cm
 *  pada skala 100%). Latar putih, jarak 24 piksel antarsel, tiap foto mengisi
 *  selnya gaya "cover" (sisi terpanjang mengikuti sel, kelebihan terpotong di
 *  tengah). Hasil JPEG 0,92 dengan penanda JFIF 300 DPI.
 *  Susunan: 2 foto = dua kolom tinggi · 3 foto = dua di atas + satu lebar di
 *  bawah · 4 foto = kisi 2 × 2. Modul ini MURNI (tanpa impor photos.ts). */

import { jpegWithDpi } from './print';

export const COLLAGE_SIZE = 2400;
export const COLLAGE_GAP = 24;

export type Cell = [x: number, y: number, w: number, h: number];

/** Rencana sel kolase (murni — bisa diuji tanpa DOM): koordinat [x, y, w, h]
 *  tiap foto pada kanvas persegi. Dua sel memenuhi (S-gap)/2 = 1188 px, jadi
 *  1188 + 24 + 1188 = 2400 — tanpa sisa piksel mengambang. */
export function collagePlan(n: number, S = COLLAGE_SIZE, gap = COLLAGE_GAP): Cell[] {
  const c = (S - gap) / 2;
  if (n <= 1) return [[0, 0, S, S]];
  if (n === 2) return [[0, 0, c, S], [c + gap, 0, c, S]];
  if (n === 3) return [[0, 0, c, c], [c + gap, 0, c, c], [0, c + gap, S, c]];
  return [[0, 0, c, c], [c + gap, 0, c, c], [0, c + gap, c, c], [c + gap, c + gap, c, c]];
}

/** Pemetaan "cover" (murni): gambar sumber bw×bh memenuhi sel cw×ch dengan
 *  mempertahankan rasio — kelebihan digeser ke tengah lalu terpotong. */
export function coverRect(bw: number, bh: number, cw: number, ch: number): { dx: number; dy: number; dw: number; dh: number } {
  const s = Math.max(cw / bw, ch / bh);
  const dw = bw * s;
  const dh = bh * s;
  return { dx: (cw - dw) / 2, dy: (ch - dh) / 2, dw, dh };
}

/** Gabungkan 2–4 foto menjadi satu JPEG kolase persegi 1:1 (300 DPI).
 *  Dekode berurutan (bukan paralel) supaya RAM HP terjaga. */
export async function buildCollage1x1(blobs: Blob[]): Promise<Blob> {
  if (blobs.length < 2 || blobs.length > 4) throw new Error('Kolase 1:1 memakai 2–4 foto.');
  const bmps: ImageBitmap[] = [];
  for (const b of blobs) bmps.push(await createImageBitmap(b));
  try {
    const S = COLLAGE_SIZE;
    const c = document.createElement('canvas');
    c.width = S; c.height = S;
    const ctx = c.getContext('2d')!;
    ctx.fillStyle = '#ffffff';
    ctx.fillRect(0, 0, S, S);
    ctx.imageSmoothingEnabled = true;
    ctx.imageSmoothingQuality = 'high';
    const plan = collagePlan(bmps.length);
    for (let i = 0; i < bmps.length; i++) {
      const [x, y, w, h] = plan[i];
      const { dx, dy, dw, dh } = coverRect(bmps[i].width, bmps[i].height, w, h);
      ctx.save();
      ctx.beginPath();
      ctx.rect(x, y, w, h);
      ctx.clip();
      ctx.drawImage(bmps[i], x + dx, y + dy, dw, dh);
      ctx.restore();
    }
    const raw = await new Promise<Blob | null>((res) => c.toBlob(res, 'image/jpeg', 0.92));
    if (!raw) throw new Error('Gagal membuat kolase.');
    return await jpegWithDpi(raw, 300);
  } finally {
    for (const b of bmps) b.close();
  }
}
