import { formatStamp, sanitizeSegment } from '../../shared/filename';

/**
 * R52: penyusun umum — nama file foto turunan (frame video, kolase) — sama
 * seperti nama foto biasa, tetapi memuat segmen penanda jenis sebelum nomor
 * urut. Contoh Frame: 20261014_073952_Rega_Kenzie_Pranaja_4A_Frame_001.jpg
 */
export function buildKindFilename(
  p: { capturedAt: number; offsetMin: number; childName: string; className?: string },
  kind: string,
  existing: Iterable<string>,
): string {
  const parts = [formatStamp(p.capturedAt, p.offsetMin), sanitizeSegment(p.childName, 40)];
  if (p.className && p.className.trim()) parts.push(sanitizeSegment(p.className, 12, ''));
  parts.push(kind);
  const used = new Set([...existing].map((x) => x.toLowerCase()).filter(Boolean));
  for (let seq = 1; seq < 100000; seq++) {
    const f = `${parts.filter(Boolean).join('_')}_${String(seq).padStart(3, '0')}.jpg`;
    if (!used.has(f.toLowerCase())) return f;
  }
  throw new Error('Tidak dapat membuat nama file unik');
}

/**
 * Nama file untuk foto hasil ekspres frame video.
 * Contoh: 20261014_073952_Rega_Kenzie_Pranaja_4A_Frame_001.jpg
 */
export function buildFrameFilename(
  p: { capturedAt: number; offsetMin: number; childName: string; className?: string },
  existing: Iterable<string>,
): string {
  return buildKindFilename(p, 'Frame', existing);
}
