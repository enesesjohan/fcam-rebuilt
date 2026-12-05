// ============================================================================
// Rilis 18b — Klien API Album Berbagi (backend Rilis 17 di worker).
//
// Aturan server (share.ts r17.1):
//  - create: judul ≤80 karakter; durasi 1 menit..30 hari (43200 menit) dengan
//    PIN opsional ATAU durasi null (tanpa batas) yang WAJIB PIN 6 digit;
//    maksimal 500 item per album; item harus milik workspace sesi.
//  - extend: hanya album berbatas waktu; tambahan 1 menit..30 hari; hasil
//    dibatasi maksimal now+30 hari.
//  - revoke: tautan mati permanen (tidak bisa diaktifkan lagi).
//  - delete: album + daftar isinya dihapus; FOTO ASLI TIDAK IKUT TERHAPUS.
//  - Album hanya MENAUTKAN foto (referensi), bukan menyalin.
//
// Klien ini mencoba dua prefix API (/api/share bawaan, /api/pubshare bila
// patcher R17 mendeteksi konflik rute) lewat endpoint /ping — pengguna tidak
// perlu tahu konfigurasi server.
// ============================================================================

import type { PhotoRec } from './types';

export type AlbumStatus = 'active' | 'pin' | 'expired' | 'revoked';

export interface ShareAlbum {
  id: string;
  title: string;
  status: AlbumStatus;
  count: number;
  expires_at: number | null;
  created_at: number;
  url: string; // path relatif, mis. /s/AbCd…
}

export interface AlbumCreateResult { id: string; url: string }

export const MAX_PHOTOS_PER_ALBUM = 500;
export const MAX_ALBUM_TITLE = 80;
export const MAX_DURATION_MINUTES = 43200; // 30 hari
/** Preset durasi [menit, label] untuk UI pembuatan album. */
export const DURATIONS: [number, string][] = [
  [60, '1 jam'], [360, '6 jam'], [1440, '24 jam'], [4320, '3 hari'], [10080, '7 hari'], [43200, '30 hari'],
];
/** Preset tambahan waktu untuk tombol perpanjang. */
export const EXTENDS: [number, string][] = [[60, '+1 jam'], [1440, '+24 jam'], [10080, '+7 hari']];

export class AlbumError extends Error {
  constructor(message: string, public status: number, public code: string) { super(message); }
}

import { apiUrl, apiCredentials } from './native'; // R74: URL absolut worker + kredensial include di APK

const PREFIXES = ['/api/share', '/api/pubshare'];
let cachedBase: string | null = null;

/** Kosongkan cache prefix (untuk uji, atau setelah login ulang). */
export function resetShareBaseCache() { cachedBase = null; }

async function req(method: 'GET' | 'POST', base: string, seg: string, body?: unknown): Promise<any> {
  let res: Response;
  try {
    res = await fetch(apiUrl(base + seg), { // R74: URL absolut di APK
      method,
      credentials: apiCredentials(),
      headers: body !== undefined ? { 'content-type': 'application/json' } : undefined,
      body: body !== undefined ? JSON.stringify(body) : undefined,
      signal: AbortSignal.timeout(20_000),
    });
  } catch { throw new AlbumError('Tidak dapat terhubung ke server.', 0, 'network'); }
  const data = await res.json().catch(() => null);
  if (!res.ok) throw new AlbumError(data?.message || 'Terjadi kesalahan.', res.status, data?.error || 'error');
  if (data && data.ok === false) throw new AlbumError(data.message || 'Terjadi kesalahan.', res.status, data.error || 'error');
  return data;
}

async function shareBase(): Promise<string> {
  if (cachedBase) return cachedBase;
  for (const base of PREFIXES) {
    try {
      const r = await fetch(apiUrl(base + '/ping'), { credentials: apiCredentials(), signal: AbortSignal.timeout(10_000) }); // R74
      if (r.ok) {
        const j = await r.json().catch(() => null);
        if (j && j.ok && typeof j.r17 === 'string') { cachedBase = base; return base; }
      }
    } catch { /* coba prefix berikutnya */ }
  }
  throw new AlbumError('Fitur album berbagi belum terpasang di server ini (Rilis 17). Hubungi pengelola.', 0, 'r17_missing');
}

// ---------------------------------------------------------------------------
// Validasi sisi klien (server tetap memvalidasi ulang — ini ramah-pengguna dulu)
// ---------------------------------------------------------------------------

export function validateAlbumTitle(t: string): { ok: true; v: string } | { ok: false; error: string } {
  const v = t.trim().slice(0, MAX_ALBUM_TITLE);
  if (!v) return { ok: false, error: 'Judul album wajib diisi.' };
  return { ok: true, v };
}

export function validateAlbumPin(p: string): { ok: true } | { ok: false; error: string } {
  if (!/^\d{6}$/.test(p)) return { ok: false, error: 'PIN harus 6 digit angka.' };
  return { ok: true };
}

export function validateDurationMinutes(m: number | null): { ok: true } | { ok: false; error: string } {
  if (m === null) return { ok: true }; // tanpa batas — PIN wajib dicek terpisah
  if (!Number.isFinite(m) || Math.floor(m) !== m || m < 1 || m > MAX_DURATION_MINUTES) {
    return { ok: false, error: 'Durasi harus 1 menit s.d. 30 hari (43200 menit).' };
  }
  return { ok: true };
}

/** Filter pilihan untuk album: hanya item TERSINKRON yang bisa masuk.
 *  Rilis 20: audio TIDAK BISA masuk album (halaman publik hanya menampilkan gambar).
 *  Rilis 21: audio yang sudah tersinkron KINI BOLEH masuk — halaman publik R21
 *  menampilkan audio (ikon ♪, pemutar di lightbox) seperti foto/video; audio
 *  tidak butuh bucket thumbnail apa pun. Var. `audio` tetap diisi (item audio
 *  yang lolos) supaya UI bisa menjelaskan isinya. */
export function pickAlbumReady(photos: PhotoRec[]): { ready: PhotoRec[]; skipped: PhotoRec[]; audio: PhotoRec[] } {
  const ready: PhotoRec[] = [];
  const skipped: PhotoRec[] = [];
  const audio: PhotoRec[] = [];
  for (const p of photos) {
    const isAudio = p.kind === 'audio' || p.mime.startsWith('audio/');
    if (p.state === 'synced') {
      ready.push(p);
      if (isAudio) audio.push(p);
    } else {
      skipped.push(p);
    }
  }
  if (ready.length > MAX_PHOTOS_PER_ALBUM) {
    skipped.push(...ready.splice(MAX_PHOTOS_PER_ALBUM));
  }
  return { ready, skipped, audio };
}

/** URL absolut untuk tautan/QR — tahan terhadap pemanggilan di luar browser (uji). */
export function albumUrlAbsolute(url: string): string {
  if (/^https?:\/\//.test(url)) return url;
  try { return location.origin + url; } catch { return url; }
}

/** Sisa waktu berbunyi manusiawi: "2 hari 3 jam", "45 menit", "<1 menit". */
export function fmtRemaining(ms: number): string {
  if (ms <= 0) return 'kedaluwarsa';
  const min = Math.floor(ms / 60000);
  if (min < 1) return 'kurang dari 1 menit';
  if (min < 60) return `${min} menit`;
  const jam = Math.floor(min / 60);
  if (jam < 24) return `${jam} jam${min % 60 ? ` ${min % 60} menit` : ''}`;
  const hari = Math.floor(jam / 24);
  return `${hari} hari${jam % 24 ? ` ${jam % 24} jam` : ''}`;
}

export const ALBUM_STATUS_TEXT: Record<AlbumStatus, string> = {
  active: 'Aktif', pin: 'Aktif + PIN', expired: 'Kedaluwarsa', revoked: 'Dicabut',
};

export function isAlbumOpen(a: ShareAlbum): boolean {
  return (a.status === 'active' || a.status === 'pin');
}

// ---------------------------------------------------------------------------
// Panggilan API
// ---------------------------------------------------------------------------

export async function listAlbums(): Promise<ShareAlbum[]> {
  const base = await shareBase();
  const d = await req('GET', base, '/list');
  if (!Array.isArray(d?.albums)) return [];
  return d.albums.map((a: any): ShareAlbum => ({
    id: String(a.id),
    title: String(a.title ?? ''),
    status: (['active', 'pin', 'expired', 'revoked'].includes(a.status) ? a.status : 'active') as AlbumStatus,
    count: Number(a.count) || 0,
    expires_at: a.expires_at == null ? null : Number(a.expires_at),
    created_at: Number(a.created_at) || 0,
    url: String(a.url ?? ''),
  }));
}

export async function createAlbum(p: { title: string; photoIds: string[]; durationMinutes: number | null; pin?: string }): Promise<AlbumCreateResult> {
  const t = validateAlbumTitle(p.title);
  if (!t.ok) throw new AlbumError(t.error, 0, 'validation');
  const d = validateDurationMinutes(p.durationMinutes);
  if (!d.ok) throw new AlbumError(d.error, 0, 'validation');
  if (p.durationMinutes === null && !p.pin) throw new AlbumError('Album tanpa batas waktu wajib memakai PIN 6 digit.', 0, 'validation');
  if (p.pin) { const v = validateAlbumPin(p.pin); if (!v.ok) throw new AlbumError(v.error, 0, 'validation'); }
  if (!p.photoIds.length) throw new AlbumError('Pilih minimal 1 item.', 0, 'validation');
  if (p.photoIds.length > MAX_PHOTOS_PER_ALBUM) throw new AlbumError(`Maksimal ${MAX_PHOTOS_PER_ALBUM} item per album.`, 0, 'validation');
  const base = await shareBase();
  const r = await req('POST', base, '/create', {
    title: t.v,
    photoIds: p.photoIds,
    durationMinutes: p.durationMinutes,
    pin: p.pin || undefined,
  });
  return { id: String(r.id), url: String(r.url) };
}

export async function revokeAlbum(id: string): Promise<void> {
  const base = await shareBase();
  await req('POST', base, '/revoke', { id });
}

export async function extendAlbum(id: string, durationMinutes: number): Promise<number> {
  const d = validateDurationMinutes(durationMinutes);
  if (!d.ok) throw new AlbumError(d.error, 0, 'validation');
  const base = await shareBase();
  const r = await req('POST', base, '/extend', { id, durationMinutes });
  return Number(r.expires_at) || 0;
}

export async function deleteAlbum(id: string): Promise<void> {
  const base = await shareBase();
  await req('POST', base, '/delete', { id });
}

/** Teks siap-kirim untuk tombol Bagikan / WhatsApp. */
export function albumShareText(title: string, url: string, pin?: string | null): string {
  const abs = albumUrlAbsolute(url);
  return pin ? `${title}\n${abs}\nPIN: ${pin}` : `${title}\n${abs}`;
}
