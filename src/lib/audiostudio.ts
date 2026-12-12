// Rilis 20 — Suara & audio (sisi perangkat, alur sama seperti foto/video):
// 1) perekam suara (modal mic di galeri) — hasil jadi draft "Beri nama" lalu antre unggah;
// 2) ekstrak suara video menjadi WAV mono 32 kHz — SALINAN BARU (video asli utuh);
// 3) helper mime/nama untuk impor audio.
// Rilis 21 — impor audio OGG/Vorbis: alias x-ogg dinormalisasi ke audio/ogg
// (server R21 menerima audio/ogg; sihir OggS dideteksi worker).
// JUJUR soal batas: WAV mono 32 kHz = 64.044 byte + 64.000 byte/detik (±1,92 MB/menit).
// Ekstrak dibatasi sumber 5 menit demi RAM perangkat (decode buffer audio besar);
// lebih dari itu: potong dulu videonya (Rilis 19), lalu ekstrak potongannya.
import { mimeBase } from '../camera/recorder';
import { deleteBlob, putBlob } from './blobstore';
import { listPhotos, putPhoto } from './db';
import { kick } from './sync';
import { sanitizeSegment } from '../../shared/filename';
import type { PhotoRec } from './types';

/** Batas durasi rekaman via modal (detik) — berhenti otomatis, jujur diumumkan di UI. */
export const MAX_REC_SEC = 600;
/** Batas durasi sumber ekstrak WAV (detik) — demi memori perangkat. */
export const MAX_EXTRACT_SEC = 300;
/** Batas ukuran audio yang diterima server (byte) — HARUS SAMA dengan MAX_AUDIO_BYTES di worker (R20 patch). */
export const MAX_WAV_BYTES = 50_000_000;
/** Sample rate keluaran WAV (mono 16-bit). */
export const WAV_RATE = 32_000;

// ---- Fungsi murni (ada unit test) ----

/** Pilih mime perekam audio terbaik yang didukung browser (Chrome: webm/opus, iOS: mp4). */
export function pickAudioMime(isSupported: (m: string) => boolean): string | null {
  const CANDIDATES = ['audio/webm;codecs=opus', 'audio/webm', 'audio/mp4'];
  for (const m of CANDIDATES) {
    try { if (isSupported(m)) return m; } catch { /* cek berikutnya */ }
  }
  return null;
}

/** Normalisasi alias mime audio dari pemilih berkas (audio/mp3, x-wav, m4a, dsb.). */
export function normalizeAudioMime(t: string): string {
  const base = (t || '').split(';')[0].trim().toLowerCase();
  if (base === 'audio/mp3' || base === 'audio/mpeg3' || base === 'audio/x-mpeg') return 'audio/mpeg';
  if (base === 'audio/x-wav' || base === 'audio/wave' || base === 'audio/vnd.wave') return 'audio/wav';
  if (base === 'audio/m4a' || base === 'audio/x-m4a') return 'audio/mp4';
  if (base === 'audio/x-ogg' || base === 'application/ogg' || base === 'application/x-ogg') return 'audio/ogg';
  return base;
}

/** Mime audio yang diterima server (setelah patch R20 + R21 untuk ogg). */
export const IMPORT_AUDIO_MIMES = ['audio/webm', 'audio/mp4', 'audio/wav', 'audio/mpeg', 'audio/ogg'];

/** Ekstensi berkas untuk mime audio (fallback penamaan/berbagi). */
export const audioExtFor = (m: string) => (
  m === 'audio/wav' || m === 'audio/x-wav' ? 'wav'
    : m === 'audio/mp4' ? 'm4a'
      : m === 'audio/mpeg' || m === 'audio/mp3' ? 'mp3'
        : m === 'audio/ogg' || m === 'audio/x-ogg' ? 'ogg'
          : 'webm'
);

/** Format waktu rekam m:ss. */
export function fmtRecDur(t: number): string {
  if (!Number.isFinite(t) || t < 0) t = 0;
  const m = Math.floor(t / 60);
  const s = Math.floor(t % 60);
  return `${m}:${String(s).padStart(2, '0')}`;
}

/** Perkiraan ukuran WAV mono 16-bit untuk durasi (detik). */
export function wavBytesFor(seconds: number): number {
  if (!Number.isFinite(seconds) || seconds <= 0) return 0;
  return 44 + Math.ceil(seconds) * WAV_RATE * 2;
}

/** Rencanakan ekstrak: gerbang durasi + perkiraan ukuran. */
export function planExtract(durationSec: number): { ok: true; bytes: number } | { ok: false; error: string } {
  if (!Number.isFinite(durationSec) || durationSec <= 0) return { ok: false, error: 'Durasi video belum terbaca — tidak bisa mengambil suaranya.' };
  if (durationSec > MAX_EXTRACT_SEC) {
    return { ok: false, error: `Sumber ${fmtRecDur(durationSec)} terlalu panjang — maksimal ${MAX_EXTRACT_SEC / 60} menit demi memori perangkat. Potong videonya dulu (panel Potong video), lalu ekstrak potongannya.` };
  }
  const bytes = wavBytesFor(durationSec);
  if (bytes > MAX_WAV_BYTES) {
    return { ok: false, error: `Perkiraan WAV ${(bytes / 1e6).toFixed(1)} MB melebihi batas ${Math.floor(MAX_WAV_BYTES / 1e6)} MB.` };
  }
  return { ok: true, bytes };
}

/** Nama file salinan audio: nama-asli_audio.wav (nomor naik bila bentrok, case-insensitive). */
export function audioCopyFilename(srcFilename: string, taken: Iterable<string>, fallbackBase = 'audio'): string {
  const raw = (srcFilename || '').replace(/\.[^./\\]+$/, '').trim();
  const base = sanitizeSegment(raw || fallbackBase, 60, 'audio');
  const used = new Set([...taken].map((x) => x.toLowerCase()));
  for (let n = 1; n < 100000; n++) {
    const f = `${base}_audio${n > 1 ? n : ''}.wav`;
    if (!used.has(f.toLowerCase())) return f;
  }
  return `${base}_audio_${Date.now()}.wav`;
}

/** Susun WAV PCM 16-bit mono dari sampel float. Progres dilaporkan per blok (jujur, bisa dihitung). */
export function encodeWav(samples: Float32Array, sampleRate: number, onProgress?: (pct: number) => void): Blob {
  const n = samples.length;
  const buf = new ArrayBuffer(44 + n * 2);
  const v = new DataView(buf);
  const wstr = (off: number, s: string) => { for (let i = 0; i < s.length; i++) v.setUint8(off + i, s.charCodeAt(i)); };
  wstr(0, 'RIFF'); v.setUint32(4, 36 + n * 2, true); wstr(8, 'WAVE');
  wstr(12, 'fmt '); v.setUint32(16, 16, true); v.setUint16(20, 1, true); v.setUint16(22, 1, true); // PCM, mono
  v.setUint32(24, sampleRate, true); v.setUint32(28, sampleRate * 2, true); v.setUint16(32, 2, true); v.setUint16(34, 16, true);
  wstr(36, 'data'); v.setUint32(40, n * 2, true);
  const STEP = 65536;
  for (let i = 0; i < n; i++) {
    const s = samples[i] < -1 ? -1 : samples[i] > 1 ? 1 : samples[i];
    v.setInt16(44 + i * 2, s < 0 ? s * 0x8000 : s * 0x7FFF, true);
    if (onProgress && (i % STEP === 0 || i === n - 1)) onProgress(Math.min(100, Math.round(((i + 1) / n) * 100)));
  }
  return new Blob([buf], { type: 'audio/wav' });
}

// ---- DOM: ekstrak suara video → WAV ----

export interface ExtractResult { blob: Blob; seconds: number }

/** Ambil suara video sebagai WAV mono 32 kHz. Tahap "membaca" tidak punya persentase
 *  sejati (decodeAudioData tanpa progres) — dilaporkan sebagai label, bukan persen palsu. */
export async function extractAudioWav(src: Blob, onPhase?: (label: string, pct: number | null) => void): Promise<ExtractResult> {
  const AC = (window.AudioContext || (window as any).webkitAudioContext);
  const OAC = (window.OfflineAudioContext || (window as any).webkitOfflineAudioContext);
  if (!AC || !OAC) throw new Error('Browser ini tidak mendukung pengolahan audio.');
  onPhase?.('Membaca suara video… (besar bisa lama)', null);
  const actx = new AC();
  let decoded: AudioBuffer;
  try {
    decoded = await actx.decodeAudioData(await src.arrayBuffer());
  } catch {
    try { await actx.close(); } catch { /* */ }
    throw new Error('Suara video tidak dapat dibaca browser ini — mungkin videonya tanpa audio atau formatnya tidak dikenal.');
  }
  try { await actx.close(); } catch { /* */ }
  const dur = decoded.duration;
  const plan = planExtract(dur);
  if (!plan.ok) throw new Error(plan.error);

  // Resample + campur ke mono 32 kHz lewat OfflineAudioContext (satu langkah, hemat memori).
  onPhase?.('Merender suara (mono 32 kHz)…', null);
  const frames = Math.max(1, Math.ceil(dur * WAV_RATE));
  const off = new OAC(1, frames, WAV_RATE);
  const s = off.createBufferSource();
  s.buffer = decoded;
  s.connect(off.destination);
  s.start(0);
  const rendered = await off.startRendering();

  onPhase?.('Menyusun WAV…', 0);
  const blob = encodeWav(rendered.getChannelData(0), WAV_RATE, (pct) => onPhase?.('Menyusun WAV…', pct));
  if (blob.size > MAX_WAV_BYTES) {
    throw new Error(`Hasil WAV ${(blob.size / 1e6).toFixed(1)} MB melebihi batas ${Math.floor(MAX_WAV_BYTES / 1e6)} MB.`);
  }
  return { blob, seconds: dur };
}

// ---- Penyimpanan (meniru pola saveTrimmedVideo Rilis 19) ----

/** Simpan berkas audio sebagai PhotoRec BARU (metadata disalin dari sumber bila ada).
 *  State ready_to_upload → langsung ikut antre unggah. Tanpa thumbnail (audio). */
export async function saveAudioCopy(src: PhotoRec, audio: Blob, mime?: string): Promise<PhotoRec> {
  const outMime = normalizeAudioMime(mime || audio.type || 'audio/wav');
  if (audio.size > MAX_WAV_BYTES) {
    throw new Error(`Hasil audio ${(audio.size / 1e6).toFixed(1)} MB melebihi batas ${Math.floor(MAX_WAV_BYTES / 1e6)} MB.`);
  }
  const id = crypto.randomUUID();
  const loc = await putBlob(id, audio);
  const taken = (await listPhotos(src.accountId)).map((p) => p.filename);
  const fallback = sanitizeSegment(src.childName || src.activityName || 'Dokumentasi', 40);
  const filename = audioCopyFilename(src.filename, taken, fallback);
  const rec: PhotoRec = {
    id, accountId: src.accountId, kind: 'audio',
    childName: src.childName, className: src.className, activityName: src.activityName, note: src.note ?? '',
    capturedAt: src.capturedAt, savedAt: Date.now(),
    mime: outMime === 'audio/wav' || outMime === 'audio/webm' || outMime === 'audio/mp4' || outMime === 'audio/mpeg' || outMime === 'audio/ogg' ? outMime : mimeBase(outMime),
    size: audio.size, filename,
    deviceId: src.deviceId, deviceLabel: src.deviceLabel,
    state: 'ready_to_upload', loc, attempts: 0, nextRetryAt: 0,
  };
  try { await putPhoto(rec); } catch (e) { await deleteBlob(id, loc); throw e; }
  kick();
  return rec;
}
