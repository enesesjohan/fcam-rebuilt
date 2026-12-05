// R98: SIMPAN PARALEL — permintaan staf (2026-11-25): hasil take foto/video/
// audio bisa tersimpan ke internal aplikasi Ocami DAN/ATAU ter-unduh otomatis
// ke perangkat, supaya langsung bisa diedit di aplikasi pihak ketiga tanpa
// membuka galeri lalu mengunduh manual. Mode disimpan di localStorage
// ('sl.psave'); dibaca dari saveDraft (photos.ts). Unduhan yang gagal TIDAK
// boleh mengganggu penyimpanan internal.
// Mode 'device' (unduh saja, tanpa internal) menunggu penyambungan di sisi
// layar kamera (r99) karena harus melewati alur draf/penamaan.
export type ParallelSaveMode = 'internal' | 'both';

const KEY = 'sl.psave';

export function getParallelSaveMode(): ParallelSaveMode {
  try {
    const v = typeof localStorage !== 'undefined' ? localStorage.getItem(KEY) : null;
    return v === 'both' ? 'both' : 'internal';
  } catch { return 'internal'; }
}

export function setParallelSaveMode(m: ParallelSaveMode): void {
  try { if (typeof localStorage !== 'undefined') localStorage.setItem(KEY, m); } catch { /* penyimpanan tak tersedia */ }
}

export function parallelSaveLabel(m: ParallelSaveMode): string {
  return m === 'both' ? 'Internal + unduh otomatis' : 'Internal saja';
}

/** Ekstensi berkas unduhan menurut jenis/MIME. Murni — teruji unit. */
export function extFor(kind: 'photo' | 'video' | 'audio', mime?: string): string {
  const m = String(mime ?? '').split(';')[0].trim().toLowerCase();
  if (m === 'image/jpeg') return 'jpg';
  if (m === 'image/png') return 'png';
  if (m === 'image/webp') return 'webp';
  if (m === 'image/heic' || m === 'image/heif') return 'heic';
  if (m === 'video/mp4') return 'mp4';
  if (m === 'video/webm' || m === 'audio/webm') return 'webm';
  if (m === 'video/quicktime') return 'mov';
  if (m === 'audio/mp4' || m === 'audio/x-m4a' || m === 'audio/m4a') return 'm4a';
  if (m === 'audio/mpeg') return 'mp3';
  if (m === 'audio/wav' || m === 'audio/x-wav') return 'wav';
  if (m === 'audio/ogg') return 'ogg';
  return kind === 'photo' ? 'jpg' : kind === 'video' ? 'mp4' : 'm4a';
}

/** Nama berkas unduhan: ocami-<YYYYMMDD>-<HHmmss>-<jenis>.<ext>. Murni. */
export function parallelFileName(kind: 'photo' | 'video' | 'audio', date: Date = new Date(), mime?: string): string {
  const p = (n: number) => String(n).padStart(2, '0');
  const kata = kind === 'photo' ? 'foto' : kind === 'video' ? 'video' : 'suara';
  return `ocami-${date.getFullYear()}${p(date.getMonth() + 1)}${p(date.getDate())}-${p(date.getHours())}${p(date.getMinutes())}${p(date.getSeconds())}-${kata}.${extFor(kind, mime)}`;
}

/** Unduh blob ke perangkat lewat a[download] — gagal → false, tak pernah melempar. */
export async function autoDownloadBlob(blob: Blob, kind: 'photo' | 'video' | 'audio', mime?: string): Promise<boolean> {
  try {
    if (typeof document === 'undefined' || !document.createElement || !document.body) return false;
    const a = document.createElement('a');
    const url = URL.createObjectURL(blob);
    a.href = url;
    a.download = parallelFileName(kind, new Date(), mime ?? ((blob && blob.type) || undefined));
    a.rel = 'noopener';
    document.body.appendChild(a);
    a.click();
    setTimeout(() => { try { a.remove(); URL.revokeObjectURL(url); } catch { /* sudah bersih */ } }, 4000);
    return true;
  } catch { return false; }
}
