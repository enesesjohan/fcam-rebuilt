export type ShareResult = 'shared' | 'cancelled' | 'unsupported' | 'failed';
/** Hasil berbagi + NAMA error asli bila gagal (diagnosa, bukan tebakan). */
export interface ShareOutcome { result: ShareResult; error?: string }

export function canShareFiles(files: File[]): boolean {
  try {
    if (typeof navigator === 'undefined' || !navigator.share || !files.length) return false;
    if (navigator.canShare) return navigator.canShare({ files });
    return true;
  } catch { return false; }
}

/** Buka panel berbagi bawaan HP dengan berkas. HARUS dipicu aksi pengguna (klik),
 *  dan browser hanya memberi ±5 detik sejak klik — pemanggil bertanggung jawab
 *  menyiapkan berkas SEBELUM/menyegerakannya (lihat prefetchExportBlob). */
export async function shareFiles(files: File[]): Promise<ShareOutcome> {
  if (!files.length) return { result: 'failed', error: 'no-files' };
  try {
    if (typeof navigator === 'undefined' || !navigator.share) return { result: 'unsupported' };
    const payload: ShareData = { files };
    if (navigator.canShare && !navigator.canShare(payload)) return { result: 'unsupported' };
    await navigator.share(payload);
    return { result: 'shared' };
  } catch (e: any) {
    if (e?.name === 'AbortError') return { result: 'cancelled' };
    return { result: 'failed', error: String(e?.name || e?.message || 'unknown') };
  }
}

/** Blob → File dengan tipe MIME EKSLISITIT. Penting: berkas dari OPFS tidak
 *  menyimpan tipe (blob.type kosong) — tanpa label, panel berbagi bingung. */
export function blobToFile(b: Blob, name: string, mime?: string): File {
  const t = (mime && mime.split(';')[0]) || (b.type && b.type.split(';')[0]) || 'application/octet-stream';
  return new File([b], name, { type: t });
}
