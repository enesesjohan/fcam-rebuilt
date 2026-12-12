export const MAX_PHOTO_BYTES = 25_000_000;
// R81: MAX_VIDEO_BYTES naik 80 MB -> 300 MB — kini hanya batas QUOTA/reservasi,
// bukan lagi batas body request: berkas besar WAJIB lewat unggah berkelah
// (rute /api/uploads/:id/chunk; klien memecah 8 MB per bongkah).
// Jalur tunggal (PUT content) tetap praktis dibatasi ±80-100 MB oleh batas
// body request Cloudflare — reserve menolak >MAX_SINGLE_PUT tanpa flag chunked.
export const MAX_VIDEO_BYTES = 300_000_000;
export const MAX_SINGLE_PUT_BYTES = 80_000_000; // R81: cap jalur tunggal lama
export const MAX_CHUNK_BYTES = 10_000_000; // R81: satu bongkah ≤ 10 MB
export const MAX_VIDEO_PARTS = 64; // R81: 300 MB / 8 MB ≈ 38 — plafon aman
export const ALLOWED_MIME = ['image/jpeg', 'image/png', 'image/webp'] as const;
export const VIDEO_MIME = ['video/webm', 'video/mp4'] as const;
export const AUDIO_MIME = ['audio/webm', 'audio/mp4', 'audio/wav', 'audio/mpeg', 'audio/ogg'] as const; // R20: audio, R21: +ogg
export const MAX_AUDIO_BYTES = 50_000_000; // R20: audio — harus sama dengan cap klien (audiostudio)
/** Deteksi AUDIO: WAV (RIFF/WAVE), MP3 (ID3v2 / frame-sync), OGG (OggS — R21). Audio dalam kontainer
 *  WebM/MP4 tidak bisa dibedakan dari video lewat magic bytes — keluarga kontainer
 *  ditangani r20MimeOk di rute unggah. */
export function detectAudioMime(b: Uint8Array): string | null {
  if (b.length >= 12 && b[0] === 0x52 && b[1] === 0x49 && b[2] === 0x46 && b[3] === 0x46 &&
      b[8] === 0x57 && b[9] === 0x41 && b[10] === 0x56 && b[11] === 0x45) return 'audio/wav';
  if (b.length >= 3 && b[0] === 0x49 && b[1] === 0x44 && b[2] === 0x33) return 'audio/mpeg';
  if (b.length >= 2 && b[0] === 0xff && (b[1] & 0xe0) === 0xe0 && (b[1] & 0x06) !== 0) return 'audio/mpeg';
  if (b.length >= 4 && b[0] === 0x4f && b[1] === 0x67 && b[2] === 0x67 && b[3] === 0x53) return 'audio/ogg'; // R21: sihir OggS
  return null;
}
export const isAllowedAudioMime = (m: unknown): m is (typeof AUDIO_MIME)[number] =>
  typeof m === 'string' && (AUDIO_MIME as readonly string[]).includes(m.split(';')[0]);

type R = { ok: true; value: string } | { ok: false; error: string };

/** Deteksi GAMBAR saja — dipakai untuk memastikan thumbnail bukan video. */
export function detectMime(b: Uint8Array): string | null {
  if (b.length >= 3 && b[0] === 0xff && b[1] === 0xd8 && b[2] === 0xff) return 'image/jpeg';
  if (b.length >= 8 && b[0] === 0x89 && b[1] === 0x50 && b[2] === 0x4e && b[3] === 0x47) return 'image/png';
  if (b.length >= 12 && b[0] === 0x52 && b[1] === 0x49 && b[2] === 0x46 && b[3] === 0x46 &&
      b[8] === 0x57 && b[9] === 0x45 && b[10] === 0x42 && b[11] === 0x50) return 'image/webp';
  return null;
}
/** Deteksi VIDEO: WebM (EBML) / MP4 (atom ftyp di byte ke-4). */
export function detectVideoMime(b: Uint8Array): string | null {
  if (b.length >= 4 && b[0] === 0x1a && b[1] === 0x45 && b[2] === 0xdf && b[3] === 0xa3) return 'video/webm';
  if (b.length >= 8 && b[4] === 0x66 && b[5] === 0x74 && b[6] === 0x79 && b[7] === 0x70) return 'video/mp4';
  return null;
}
/** Deteksi gambar ATAU video (untuk unggahan konten). */
export function detectMediaMime(b: Uint8Array): string | null {
  return detectMime(b) ?? detectVideoMime(b) ?? detectAudioMime(b); // R20: audio
}
export const isAllowedMime = (m: unknown): m is (typeof ALLOWED_MIME)[number] =>
  typeof m === 'string' && (ALLOWED_MIME as readonly string[]).includes(m.split(';')[0]);
export const isAllowedVideoMime = (m: unknown): m is (typeof VIDEO_MIME)[number] =>
  typeof m === 'string' && (VIDEO_MIME as readonly string[]).includes(m.split(';')[0]);
export const maxBytesForKind = (kind: unknown): number => (kind === 'video' ? MAX_VIDEO_BYTES : MAX_PHOTO_BYTES);
export const isValidSize = (n: unknown): n is number =>
  typeof n === 'number' && Number.isInteger(n) && n > 0 && n <= MAX_PHOTO_BYTES;

const clean = (s: string) => s.normalize('NFC').replace(/\s+/g, ' ').trim();
// Nama kini BOLEH BERANGKA (permintaan lapangan): huruf, angka, spasi, titik, apostrof, tanda hubung.
const NAME_RE = /^[\p{L}\p{M}\p{N}][\p{L}\p{M}\p{N}\s.'’-]*$/u;

export function validateName(raw: unknown): R {
  if (typeof raw !== 'string') return { ok: false, error: 'Nama wajib diisi.' };
  const v = clean(raw);
  if (v.length < 2) return { ok: false, error: 'Nama minimal 2 karakter.' };
  if (v.length > 60) return { ok: false, error: 'Nama maksimal 60 karakter.' };
  if (!NAME_RE.test(v)) return { ok: false, error: 'Nama hanya boleh berisi huruf, angka, spasi, titik, apostrof, dan tanda hubung.' };
  return { ok: true, value: v };
}
/** Nama opsional — untuk foto dokumentasi umum (tanpa nama anak). Bila diisi tetap divalidasi. */
export function validateNameOrEmpty(raw: unknown): R {
  if (raw == null || raw === '') return { ok: true, value: '' };
  return validateName(raw);
}
export function validateClass(raw: unknown): R {
  if (raw == null || raw === '') return { ok: true, value: '' };
  if (typeof raw !== 'string') return { ok: false, error: 'Kelas tidak valid.' };
  const v = clean(raw);
  if (v.length > 12 || !/^[\p{L}\p{N} .-]*$/u.test(v)) return { ok: false, error: 'Kelas tidak valid (maks. 12 karakter).' };
  return { ok: true, value: v };
}
export function validateActivity(raw: unknown): R {
  if (raw == null || raw === '') return { ok: true, value: '' };
  if (typeof raw !== 'string') return { ok: false, error: 'Kegiatan tidak valid.' };
  const v = clean(raw);
  if (v.length < 2 || v.length > 60 || /[\u0000-\u001f<>]/.test(v)) return { ok: false, error: 'Nama kegiatan 2–60 karakter.' };
  return { ok: true, value: v };
}
export const MAX_NOTE = 200;
/** Catatan bebas per foto (mis. cita-cita). Opsional, maks 200 karakter, tanpa karakter kontrol. */
export function validateNote(raw: unknown): R {
  if (raw == null || raw === '') return { ok: true, value: '' };
  if (typeof raw !== 'string') return { ok: false, error: 'Catatan tidak valid.' };
  const v = raw.normalize('NFC').replace(/\s+/g, ' ').trim();
  if (/[\u0000-\u001f]/.test(v)) return { ok: false, error: 'Catatan berisi karakter tidak valid.' };
  return { ok: true, value: v.slice(0, MAX_NOTE) };
}
/** Nama tampilan aplikasi (branding) — diatur admin. */
export function validateAppName(raw: unknown): R {
  if (typeof raw !== 'string') return { ok: false, error: 'Nama aplikasi wajib diisi.' };
  const v = clean(raw);
  if (v.length < 2) return { ok: false, error: 'Nama aplikasi minimal 2 karakter.' };
  if (v.length > 40) return { ok: false, error: 'Nama aplikasi maksimal 40 karakter.' };
  if (/[\u0000-\u001f<>"]/.test(v)) return { ok: false, error: 'Nama aplikasi berisi karakter tidak valid.' };
  return { ok: true, value: v };
}
/** R47: nama tambahan (foto bersama) — maks 11 tambahan (total 12 anak per foto).
 * Nama utama otomatis ikut divalidasi ulang; duplikat (termasuk yang sama dgn nama
 * utama) dibuang otomatis, urutan sisanya dipertahankan. */
export const MAX_EXTRA_NAMES = 11;
export function validateExtraNames(raw: unknown, primary: string): { ok: true; value: string[] } | { ok: false; error: string } {
  if (raw == null) return { ok: true, value: [] };
  if (!Array.isArray(raw)) return { ok: false, error: 'Daftar nama tambahan tidak valid.' };
  if (raw.length > MAX_EXTRA_NAMES) return { ok: false, error: `Maksimal ${MAX_EXTRA_NAMES + 1} nama anak per foto.` };
  const out: string[] = [];
  const seen = new Set<string>(primary ? [nameKey(primary)] : []);
  for (const r of raw) {
    const v = validateName(r);
    if (!v.ok) return v;
    const k = nameKey(v.value);
    if (seen.has(k)) continue;
    seen.add(k);
    out.push(v.value);
  }
  return { ok: true, value: out };
}
/** R47: ubah kolom extra_names (JSON string di D1 / array di API) jadi array nama yang aman. */
export function parseExtraNames(raw: unknown): string[] {
  if (Array.isArray(raw)) return raw.filter((x): x is string => typeof x === 'string');
  if (typeof raw === 'string' && raw) {
    try {
      const v = JSON.parse(raw);
      return Array.isArray(v) ? v.filter((x): x is string => typeof x === 'string') : [];
    } catch { return []; }
  }
  return [];
}
export const nameKey = (s: string) => clean(s).toLowerCase();
export const isUuid = (s: unknown): s is string =>
  typeof s === 'string' && /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(s);
export const isSafeFilename = (s: unknown): s is string =>
  typeof s === 'string' && s.length > 0 && s.length <= 140 && /^[\p{L}\p{N}_.-]+$/u.test(s) && !s.includes('..') && !s.startsWith('.');

export const PROJECT_TYPES = ['per_anak', 'per_anak_catatan', 'umum'] as const;
export type ProjectType = (typeof PROJECT_TYPES)[number];
export const isProjectType = (v: unknown): v is ProjectType =>
  typeof v === 'string' && (PROJECT_TYPES as readonly string[]).includes(v);

/** Jarak Levenshtein. R78: bila `max` diberikan (kasus pencarian galeri),
 *  pakai DP berpita (banded) + berhenti dini — hasil hanya dijamin utk
 *  keputusan `d <= max`, persis yang diminta pemanggilnya; biaya turun dari
 *  O(len²) ke O(len×max). Tanpa `max`: perilaku lama utuh (precap dkk.). */
export function editDistance(a: string, b: string, max = Infinity): number {
  const m = a.length, n = b.length;
  if (!isFinite(max)) {
    let prev = Array.from({ length: n + 1 }, (_, i) => i);
    for (let i = 1; i <= m; i++) {
      const cur = [i];
      for (let j = 1; j <= n; j++) cur[j] = Math.min(prev[j] + 1, cur[j - 1] + 1, prev[j - 1] + (a[i - 1] === b[j - 1] ? 0 : 1));
      prev = cur;
    }
    return prev[n];
  }
  if (Math.abs(m - n) > max) return max + 1;
  const INF = max + 1;
  const prev = new Array<number>(n + 1);
  for (let j = 0; j <= n; j++) prev[j] = j;
  for (let i = 1; i <= m; i++) {
    const cur = new Array<number>(n + 1).fill(INF);
    const lo = Math.max(0, i - max), hi = Math.min(n, i + max);
    let rowMin = INF;
    for (let j = lo; j <= hi; j++) {
      // j=0: hapus semua a[0..i-1] — satu-satunya jalan ke sel itu
      const d = j === 0 ? i : Math.min(prev[j] + 1, cur[j - 1] + 1, prev[j - 1] + (a[i - 1] === b[j - 1] ? 0 : 1));
      cur[j] = d;
      if (d < rowMin) rowMin = d;
    }
    // Teorema pita: semua sel dalam pita > max ⇒ jarak sebenarnya > max.
    if (rowMin > max) return INF;
    // salin cur → prev untuk baris berikutnya
    for (let j = 0; j <= hi; j++) prev[j] = cur[j];
    for (let j = hi + 1; j <= n; j++) prev[j] = INF;
  }
  return prev[n];
}
