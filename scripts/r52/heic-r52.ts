// R52: HEIC → JPEG otomatis saat impor — pengubah WASM SELF-HOSTED.
// Foto iPhone (.heic) tidak bisa dibaca createImageBitmap di Android/Chrome.
// Strategi dua tahap (jujur & hemat):
//   1. Coba dekoder NATIF peramban dulu (iOS Safari / macOS bisa HEIC — nol unduhan).
//   2. Bila gagal: muat pengubah WASM libheif dari SERVER SENDIRI
//      /heic/libheif-bundle.mjs (±1,5 MB, sekali saja; TIDAK dari CDN luar),
//      lalu dekode di perangkat. Tidak ada berkas yang dikirim ke luar.
// Lisensi libheif (LGPL-3): teks lengkap ada di /heic/LICENSE.
// API decode mengikuti pola HeifDecoder libheif-js (display → RGBA).

/** Brand ISOBMFF di byte 8–12 menandai berkas HEIC/HEIF (mif1/msf1/heic/heix/hevc/hevx). */
const HEIC_BRANDS = ['mif1', 'msf1', 'heic', 'heix', 'hevc', 'hev1', 'hevx'];

/** Nama berkas terlihat seperti HEIC/HEIF? (ekstensi umum dari iPhone/WhatsApp) */
export function heicNameLike(name: string): boolean {
  return /\.(heic|heif|hif)$/i.test(name || '');
}

/** Baca 12 byte pertama dan periksa brand HEIC (murni, bisa diuji). */
export function heicBrandBytes(b: Uint8Array): boolean {
  if (!b || b.length < 12) return false;
  let brand = '';
  for (let i = 8; i < 12; i++) brand += String.fromCharCode(b[i]);
  return HEIC_BRANDS.includes(brand.replace('\0', ' ').trim());
}

/** Apakah berkas ini HEIC? (mime ATAU nama ATAU isi brand — WhatsApp kadang
 *  memberi mime kosong/salah, jadi isi berkas selalu diperiksa terakhir). */
export async function isHeicFile(file: Blob & { name?: string }): Promise<boolean> {
  const mime = (file.type || '').toLowerCase();
  if (mime === 'image/heic' || mime === 'image/heif' || mime === 'image/heic-sequence') return true;
  const name = (file as { name?: string }).name || '';
  if (!heicNameLike(name) && !mime.startsWith('image/') && !mime.startsWith('application/octet-stream')) {
    // mime jelas bukan gambar & nama bukan .heic — jangan baca isi
    if (mime && mime !== '') return false;
  }
  try {
    const head = new Uint8Array(await file.slice(0, 16).arrayBuffer());
    return heicBrandBytes(head);
  } catch { return false; }
}

/** Modul libheif sekali muat (cache). Diisi oleh loadLibheif(). */
let libheifCache: any = null;
let libheifLoading: Promise<any> | null = null;

/** Muat pengubah WASM self-hosted (±1,5 MB, satu kali per perangkat). */
export async function loadLibheif(): Promise<any> {
  if (libheifCache) return libheifCache;
  if (!libheifLoading) {
    libheifLoading = (async () => {
      const url = '/heic/libheif-bundle.mjs?v=r52';
      const mod: any = await import(/* @vite-ignore */ url);
      const factory = mod && mod.default ? mod.default : mod;
      const lib = factory();
      if (lib && lib.ready) await lib.ready;
      libheifCache = lib;
      return lib;
    })().catch((e) => { libheifLoading = null; throw e; });
  }
  return libheifLoading;
}

/** Status pengubah (untuk InfoDot/keterangan): sudah termuat? */
export function libheifLoaded(): boolean { return !!libheifCache; }

/** Dekode HEIC jadi kanvas RGBA. Native dulu; WASM sebagai fallback. */
export async function decodeHeic(file: Blob, onStage?: (s: string) => void): Promise<HTMLCanvasElement> {
  // 1) jalur natif (iOS Safari / macOS bisa membaca HEIC tanpa unduhan apa pun)
  try {
    onStage?.('membaca foto');
    const bmp = await createImageBitmap(file);
    const c = document.createElement('canvas');
    c.width = bmp.width; c.height = bmp.height;
    c.getContext('2d')!.drawImage(bmp, 0, 0);
    bmp.close();
    return c;
  } catch { /* peramban ini tidak bisa HEIC natif → lanjut WASM */ }

  // 2) jalur WASM self-hosted
  onStage?.('memuat pengubah HEIC (±1,5 MB, sekali saja)');
  const libheif = await loadLibheif();
  onStage?.('mengubah HEIC');
  const buf = new Uint8Array(await file.arrayBuffer());
  const decoder = new libheif.HeifDecoder();
  let images: any[] = [];
  try {
    images = decoder.decode(buf) || [];
    if (!images.length) throw new Error('Foto HEIC tidak berisi gambar yang bisa dibaca.');
  } catch (e) {
    try { decoder.decoder.delete(); } catch { /* */ }
    throw e;
  }
  const img = images[0];
  try {
    const w = img.get_width(), h = img.get_height();
    if (!w || !h) throw new Error('Dimensi HEIC tidak terbaca.');
    const out = await new Promise<{ data: Uint8ClampedArray<ArrayBuffer>; width: number; height: number }>((res, rej) => {
      try {
        img.display({ data: new Uint8ClampedArray(w * h * 4), width: w, height: h }, (d: any) => (d ? res(d) : rej(new Error('Gagal memproses HEIC.'))));
      } catch (e) { rej(e); }
    });
    const c = document.createElement('canvas');
    c.width = out.width; c.height = out.height;
    const ctx = c.getContext('2d')!;
    ctx.putImageData(new ImageData(out.data, out.width, out.height), 0, 0);
    return c;
  } finally {
    try { img.free(); } catch { /* */ }
    try { decoder.decoder.delete(); } catch { /* */ }
  }
}

/** HEIC → JPEG (kualitas 0–1). Hasil siap masuk pipeline kompresi tier biasa. */
export async function heicToJpeg(file: Blob, quality = 0.92, onStage?: (s: string) => void): Promise<Blob> {
  const c = await decodeHeic(file, onStage);
  const blob = await new Promise<Blob | null>((res) => c.toBlob(res, 'image/jpeg', quality));
  if (!blob) throw new Error('Gagal mengubah HEIC menjadi JPEG.');
  return blob;
}
