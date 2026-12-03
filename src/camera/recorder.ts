/** Kandidat format perekaman — MP4 DULU (diputar di iPhone), WebM fallback (Android lama).
 *  MediaRecorder memakai kandidat pertama yang didukung browser. */
export const RECORDER_MIME_CANDIDATES = [
  'video/mp4;codecs=avc1.42E01E,mp4a.40.2',
  'video/mp4;codecs=avc1,mp4a',
  'video/mp4',
  'video/webm;codecs=vp9,opus',
  'video/webm;codecs=vp8,opus',
  'video/webm',
] as const;

export function pickRecorderMime(supported: (m: string) => boolean): string {
  for (const m of RECORDER_MIME_CANDIDATES) {
    try { if (supported(m)) return m; } catch { /* lanjut kandidat berikutnya */ }
  }
  return '';
}

/** Bagian dasar mime: 'video/mp4;codecs=avc1' → 'video/mp4'. */
export const mimeBase = (m: string) => (m || 'video/webm').split(';')[0];
