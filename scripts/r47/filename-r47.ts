/** Stempel waktu lokal. offsetMin = Date#getTimezoneOffset() (UTC dikurangi lokal, dalam menit). */
export function formatStamp(ms: number, offsetMin: number): string {
  const d = new Date(ms - offsetMin * 60000);
  const p = (n: number, l = 2) => String(n).padStart(l, '0');
  return `${d.getUTCFullYear()}${p(d.getUTCMonth() + 1)}${p(d.getUTCDate())}_${p(d.getUTCHours())}${p(d.getUTCMinutes())}${p(d.getUTCSeconds())}`;
}

export function sanitizeSegment(s: string, max = 40, fallback = 'Tanpa_Nama'): string {
  const v = s.normalize('NFC').replace(/[^\p{L}\p{N}]+/gu, '_').replace(/^_+|_+$/g, '').slice(0, max).replace(/_+$/g, '');
  return v || fallback;
}

// Rilis 20: ekstensi kini mengikuti mime video/audio juga (dulu semua yang bukan
// gambar jatuh ke .jpg — video pun pernah ikut kena; ini memperbaiki nama FILE BARU,
// nama lama tidak diubah).
// Rilis 21: audio/ogg (dan alias x-ogg) → ogg — rekaman .ogg dari Android kini
// bernama benar, bukan jatuh ke .jpg.
export const extForMime = (m: string) => (
  m === 'image/png' ? 'png' : m === 'image/webp' ? 'webp'
    : m === 'video/webm' ? 'webm' : m === 'video/mp4' || m === 'video/quicktime' ? 'mp4'
      : m === 'audio/wav' || m === 'audio/x-wav' ? 'wav' : m === 'audio/webm' ? 'webm'
        : m === 'audio/ogg' || m === 'audio/x-ogg' ? 'ogg'
          : m === 'audio/mp4' ? 'm4a' : m === 'audio/mpeg' || m === 'audio/mp3' ? 'mp3'
            : 'jpg'
);

export interface NameParts { capturedAt: number; offsetMin: number; childName: string; className?: string; mime: string; extraNames?: string[] } // R47: foto bersama

export function buildFilename(p: NameParts, seq: number): string {
  // R47: nama file foto bersama = gabungan semua nama (setara), dipatok 96 karakter.
  // Satu nama tetap perilaku LAMA (maks 40 kar.) supaya nama file foto lama tak berubah.
  const names = [p.childName, ...(p.extraNames ?? [])].filter(Boolean);
  const nameSeg = names.length > 1 ? sanitizeSegment(names.join('_'), 96) : sanitizeSegment(p.childName, 40);
  const parts = [formatStamp(p.capturedAt, p.offsetMin), nameSeg];
  // Kelas hanya ikut nama file bila SATU anak (foto bersama bisa lintas kelas).
  if (names.length <= 1 && p.className && p.className.trim()) parts.push(sanitizeSegment(p.className, 12, ''));
  parts.push(String(seq).padStart(3, '0'));
  return `${parts.filter(Boolean).join('_')}.${extForMime(p.mime)}`;
}

/** Menaikkan nomor urut sampai nama belum dipakai (perbandingan case-insensitive). */
export function uniqueFilename(p: NameParts, existing: Iterable<string>): string {
  const used = new Set([...existing].map((x) => x.toLowerCase()));
  for (let seq = 1; seq < 100000; seq++) {
    const f = buildFilename(p, seq);
    if (!used.has(f.toLowerCase())) return f;
  }
  throw new Error('Tidak dapat membuat nama file unik');
}
