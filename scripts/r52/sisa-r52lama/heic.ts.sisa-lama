/** R52: dukungan HEIC/HEIF (foto iPhone/modern) — dekode DI PERANGKAT lewat
 *  libheif yang di-host sendiri (berkas ikut bundel aplikasi, TANPA CDN).
 *  Mesinnya dimuat MALAS: potongan ±1,35 MB baru diunduh saat pertama kali
 *  ada berkas HEIC yang perlu dikonversi; selanjutnya tersimpan di cache
 *  browser perangkat. Hasil konversi = JPEG biasa, lalu mengikuti jalur
 *  kompresi foto seperti impor lainnya (EXIF/GPS ikut hilang). */

/** Nama berkas berekstensi .heic/.heif? (Android sering memberi MIME kosong
 *  untuk HEIC, jadi ekstensi adalah deteksi utama yang bisa diandalkan.) */
export function isHeicName(name: string): boolean {
  return /\.hei[cf]$/i.test((name || '').trim());
}

/** Deteksi HEIC dari MIME atau nama berkas. Menerima objek longgar supaya
 *  mudah diuji (File, Blob berlabel, atau stub uji). */
export function isHeicFile(f: { type?: string; name?: string }): boolean {
  const t = (f.type || '').toLowerCase();
  if (t === 'image/heic' || t === 'image/heif' || t === 'image/heic-sequence' || t === 'image/heif-sequence') return true;
  return isHeicName(f.name || '');
}

/** Konversi satu berkas HEIC/HEIF menjadi JPEG di perangkat.
 *  Melempar Error dengan pesan Indonesia bila gagal (UI harus jujur). */
export async function heicToJpeg(file: Blob, quality = 0.92): Promise<Blob> {
  let mod: { default: (o: { blob: Blob; toType: string; quality: number }) => Promise<Blob | Blob[]> };
  try {
    mod = await import('./vendor/heic2any.js');
  } catch {
    throw new Error('Mesin konversi HEIC gagal dimuat. Periksa koneksi, lalu coba lagi.');
  }
  let out: Blob | Blob[];
  try {
    out = await mod.default({ blob: file, toType: 'image/jpeg', quality });
  } catch {
    throw new Error('Foto HEIC gagal dikonversi di perangkat ini. Coba ubah dulu menjadi JPEG dari galeri HP, lalu impor lagi.');
  }
  const blob = Array.isArray(out) ? out[0] : out;
  if (!blob || !blob.size) throw new Error('Hasil konversi HEIC kosong — berkas mungkin rusak.');
  return blob;
}
