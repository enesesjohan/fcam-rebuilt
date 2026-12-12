/** R52: ekspor cetak A4 pada 300 DPI.
 *  A4 = 210 × 297 mm. Pada 300 DPI: 2480 × 3508 piksel (lanskap: 3508 × 2480).
 *  Foto ditempatkan "contain" di tengah kanvas putih (margin ±4%) sehingga
 *  bila dicetak pada skala 100% hasilnya pas satu lembar A4 tanpa terpotong.
 *  Penanda kepadatan JFIF 300 DPI disisipkan ke berkas JPEG agar dialog cetak
 *  aplikasi lain membaca kepadatannya dengan benar (bukan sekadar nama file).
 *  Perhatian: kanvas 2480×3508 memakai ±35 MB RAM — aman untuk HP modern.
 *  Modul ini MURNI (tanpa impor dari photos.ts) supaya arah dependensi jelas:
 *  photos.ts → print.ts, bukan sebaliknya. */

export const A4_DPI = 300;
/** 210 mm pada 300 DPI = 2480,03 px → dibulatkan 2480. */
export const A4_SHORT = 2480;
/** 297 mm pada 300 DPI = 3507,87 px → dibulatkan 3508. */
export const A4_LONG = 3508;

export interface A4Plan { W: number; H: number; dx: number; dy: number; dw: number; dh: number }

/** Rencana penempatan (murni — bisa diuji tanpa DOM): foto tegak → kanvas
 *  2480×3508; foto menyamping → kanvas 3508×2480; foto persegi diperlakukan
 *  tegak (sisakan margin merata dua sisi panjang). Gambar fit-contain dengan
 *  margin ±4% sisi pendek kanvas. */
export function planA4(w: number, h: number): A4Plan {
  const portrait = h >= w;
  const W = portrait ? A4_SHORT : A4_LONG;
  const H = portrait ? A4_LONG : A4_SHORT;
  const m = Math.round(Math.min(W, H) * 0.04);
  const s = Math.min((W - 2 * m) / w, (H - 2 * m) / h);
  const dw = Math.max(1, Math.round(w * s));
  const dh = Math.max(1, Math.round(h * s));
  return { W, H, dx: Math.round((W - dw) / 2), dy: Math.round((H - dh) / 2), dw, dh };
}

/** Sisipkan segmen APP0 JFIF (kepadatan DPI) tepat setelah penanda SOI JPEG.
 *  JFIF yang sah berukuran 16 byte payload; panjang segmen = 16 → 0x0010.
 *  Bila input bukan JPEG, kembalikan apa adanya (jujur, jangan merusak). */
export async function jpegWithDpi(jpeg: Blob, dpi = A4_DPI): Promise<Blob> {
  const buf = new Uint8Array(await jpeg.arrayBuffer());
  if (buf.length > 4 && buf[0] === 0xff && buf[1] === 0xd8) {
    const app0 = new Uint8Array([
      0xff, 0xe0, 0x00, 0x10, 0x4a, 0x46, 0x49, 0x46, 0x00, // penanda APP0 + "JFIF\0"
      0x01, 0x01,                                           // versi JFIF 1.01 (mayor 1, minor 1)
      0x01,                                                 // satuan kepadatan = inci
      (dpi >> 8) & 0xff, dpi & 0xff,                        // X density
      (dpi >> 8) & 0xff, dpi & 0xff,                        // Y density
      0x00, 0x00,                                           // tanpa gambar kecil (thumbnail)
    ]);
    const out = new Uint8Array(2 + app0.length + (buf.length - 2));
    out.set(buf.subarray(0, 2), 0);
    out.set(app0, 2);
    out.set(buf.subarray(2), 2 + app0.length);
    return new Blob([out], { type: 'image/jpeg' });
  }
  return jpeg;
}

/** Gambar satu foto menjadi lembar A4 300 DPI (JPEG + penanda DPI). */
export async function a4Jpeg(blob: Blob): Promise<Blob> {
  const bmp = await createImageBitmap(blob);
  try {
    const { W, H, dx, dy, dw, dh } = planA4(bmp.width, bmp.height);
    const c = document.createElement('canvas');
    c.width = W; c.height = H;
    const ctx = c.getContext('2d')!;
    ctx.fillStyle = '#ffffff';
    ctx.fillRect(0, 0, W, H);
    ctx.imageSmoothingEnabled = true;
    ctx.imageSmoothingQuality = 'high';
    ctx.drawImage(bmp, dx, dy, dw, dh);
    const raw = await new Promise<Blob | null>((res) => c.toBlob(res, 'image/jpeg', 0.92));
    if (!raw) throw new Error('Gagal membuat gambar A4.');
    return await jpegWithDpi(raw, A4_DPI);
  } finally {
    bmp.close();
  }
}
