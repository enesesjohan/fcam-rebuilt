// R76: KAMERA FULL NATIVE — jembatan plugin Capacitor "NativeCam" (Java/
// CameraX, dipasang di proyek Android oleh blok R76-APK). Latar: di banyak
// WebView Capacitor, jalur kamera web (getUserMedia + ImageCapture +
// MediaRecorder) tidak berfungsi — foto tidak tersimpan / video tidak
// merekam. Plugin ini memindahkan SELURUH jalur kamera ke native: pratinjau
// (PreviewView overlay), jepret (ImageCapture sensor penuh), rekam video
// (Recorder MP4 H.264+AAC + bitrate ladder profil web), lampu/zoom/fokus/EV.
//
// Tanpa dependensi @capacitor/* — memakai global Capacitor yang disuntik
// runtime ke WebView (pola lib/native.ts R72), jadi bundel web murni dan
// npm ci VPS tak berubah. Di browser/PWA semua fungsi no-op/false — perilaku
// PWA NOL berubah (jalur getUserMedia lama tetap).
//
// Pola komunikasi: SEMUA permintaan/jawaban (tanpa event push) — JS memanggil
// metode plugin (Promise), rekaman dipantau dengan polling recStats().
// Berkas hasil (JPEG/MP4 di cacheDir Android) dibaca lintas jembatan
// per-bongkah base64 (nativeReadFile) lalu dihapus (release) — path di luar
// hasil plugin ditolak oleh native.

import { isNativeApp } from './native';

/** Bentuk bingkai overlay pratinjau (CSS px, relatif sudut kiri-atas WebView). */
export interface NativeFrame { x: number; y: number; w: number; h: number }

/** Hasil open() — kemampuan perangkat versi native (jujur dari CameraX). */
export interface NativeCamInfo {
  hasFlash: boolean;
  zoomMin: number;
  zoomMax: number;
  evMin: number | null;
  evMax: number | null;
  evStep: number | null;
  videoSupported: boolean;
  front: boolean;
}

/** Hasil capturePhoto() — berkas JPEG di cacheDir Android. */
export interface NativeShot { path: string; w: number; h: number; bytes: number }

/** Hasil stopRec() — berkas MP4 di cacheDir Android (ok=false bila gagal). */
export interface NativeRecResult { ok: boolean; path?: string | null; ms: number; bytes: number; none?: boolean; error?: string }

/** R80-apk Tahap 2: hasil layar kamera 100% native (NativeCamPlugin.full()). */
export interface NativeFullResult {
  kind: 'photo' | 'video';
  path: string | null;
  bytes: number;
  w?: number;
  h?: number;
  ms?: number;
  videoMs?: number;
  audio?: boolean;
  denied?: boolean;
  none?: boolean;
  /** R82-apk Tahap 4: poster video (bingkai @0,1 dtk) — boleh tidak ada. */
  posterPath?: string | null;
  posterBytes?: number;
  posterW?: number;
  posterH?: number;
  /** R82-apk Tahap 5: statistik bingkai terakhir saat jepret (0..1 mean,
   *  ketajaman Laplacian, usia statistik ms) — utk vonis eksposur = web. */
  stMean?: number;
  stSharp?: number;
  stAgeMs?: number;
}

/**
 * R80-apk Tahap 2: buka layar kamera FULL NATIVE (Activity Android sendiri —
 * pratinjau SurfaceView langsung, tombol jepret/rekam/zoom/lampu di Java,
 * tanpa WebView di jalur kamera). Menunggu pengguna selesai; hasilnya berkas
 * di cacheDir (baca dgn nativeReadFile lalu release). null = plugin tidak ada.
 * R82-apk Tahap 4: rasio/watermark/timer/grid kini dihormati di sisi Java.
 * R82-apk Tahap 5: histogram/peaking/expo digambar di Java + EV (stop).
 */
export async function nativeFullCapture(opts: {
  kind: 'photo' | 'video';
  facing: 'front' | 'back';
  quality: 'fhd' | 'hd';
  bps: number;
  aspect?: 'free' | '4:3' | '16:9' | '1:1';
  wm?: string;            // '' = tanpa watermark
  timer?: 0 | 3 | 10;
  grid?: 'off' | 'thirds' | 'golden' | 'center' | 'level';
  histogram?: boolean;    // chip histogram luminansi di layar native
  peaking?: boolean;      // sorot piksel tajam (berhenti saat merekam)
  expo?: boolean;         // stats bingkai dikirim balik utk vonis eksposur
  ev?: number | null;     // EV stop; null/absen = otomatis
}): Promise<NativeFullResult | undefined> {
  const p = nativeCamPlugin();
  if (!p) return undefined;
  try { return (await p.full(opts)) as NativeFullResult; } catch { return undefined; }
}

// ---- plugin handle (memo; null = tidak tersedia) ---------------------------

let pluginMemo: unknown;

/** Proxy plugin NativeCam, atau null bila tidak berjalan di APK. */
export function nativeCamPlugin(): Record<string, (arg?: unknown) => Promise<any>> | null {
  if (pluginMemo !== undefined) return pluginMemo as Record<string, (arg?: unknown) => Promise<any>> | null;
  pluginMemo = null;
  if (!isNativeApp()) return null;
  const cap = (globalThis as { Capacitor?: any }).Capacitor;
  try {
    // Capacitor 3–7: registerPlugin global milik jembatan menyuntik proxy
    // yang merutekan panggilan ke plugin Java terdaftar.
    if (cap && typeof cap.registerPlugin === 'function') pluginMemo = cap.registerPlugin('NativeCam');
    else if (cap?.Plugins?.NativeCam) pluginMemo = cap.Plugins.NativeCam;
  } catch { pluginMemo = null; }
  return pluginMemo as Record<string, (arg?: unknown) => Promise<any>> | null;
}

/** True bila kode berjalan di APK DAN plugin NativeCam tersedia. */
export function nativeCamOk(): boolean { return nativeCamPlugin() != null; }

/** Hanya untuk pengujian: bersihkan memo plugin + bingkai tersimpan. */
export function __resetNativeCamForTests(): void { pluginMemo = undefined; lastFrame = null; natChain = Promise.resolve(); }

// ---- R77a: ANTREAN SESI KAMERA (anti "busy" palsu) --------------------------
// Akar Bug 2: efek React dapat mengirim open→close→open beruntun (pindah
// kamera cepat, keluar-masuk layar, jeda-lanjut rekam suara). Panggilan jembatan
// itu SALING BALAP dengan open yang masih berjalan di Java → ditolak "busy"
// → layar kamera mati dengan pesan keliru. Antrean ini menjamin open/close
// (dan stopRec pembersihan) berjalan BERGILIRAN: panggilan berikutnya menunggu
// yang sebelumnya BENAR-BENAR selesai baru berangkat.
let natChain: Promise<unknown> = Promise.resolve();

/** Antrekan operasi sesi kamera native agar bergilir (open/close tak balapan). */
export function natSessionQ<T>(f: () => Promise<T>): Promise<T> {
  const run = natChain.then(f, f);
  natChain = run.then(() => undefined, () => undefined);
  return run;
}

/**
 * R77a: keputusan satu tick poller rekaman native (murni — diuji unit).
 * AKAR "video langsung berhenti": tick pertama (±250 ms) membaca
 * running=false sebelum event Start CameraX sampai, lalu MEMATIKAN rekaman
 * yang baru saja dimulai. Aturan (URUTAN = prioritas):
 * - batas durasi/ukuran tercapai → SELESAIKAN SEGERA (watchdog dua lapis —
 *   MENIMPA running=true: event terakhir bisa basi/tidak sampai, batas keras
 *   tidak boleh ditunda; Java menjaga lapis kedua);
 * - running=true → tunggu (rekaman hidup);
 * - pernah jalan (seenStart) lalu berhenti → selesaikan (Finalize/watchdog);
 * - Start BELUM tiba → TUNGGU (grace) — kecuali sudah 4 dtk (rekaman mati
 *   tidak menggantung selamanya, pesan "Rekaman kosong" yang jujur).
 * R77c: batas durasi/ukuran kini DICEK PALING AWAL (dulu di bawah cek
 * running → tak pernah menembak — tertangkap 2 uji vitest R77a).
 */
export function recTickDecision(seenStart: boolean, running: boolean, ms: number, maxMs: number, bytes: number, safeBytes: number, waitedMs: number): 'wait' | 'finish' {
  if ((maxMs > 0 && ms >= maxMs) || (safeBytes > 0 && bytes >= safeBytes)) return 'finish';
  if (running) return 'wait';
  if (seenStart) return 'finish';
  return waitedMs >= 4000 ? 'finish' : 'wait';
}

/**
 * R77a (Bug 3 mikrofon): pastikan izin mikrofon APLIKASI diberikan —
 * memunculkan dialog izin RECORD_AUDIO bila belum. false = dialog baru
 * muncul (panggil ulang setelah pengguna mengizinkan). Di luar APK selalu
 * true (jalur browser mengurus izinnya sendiri).
 */
export async function nativeEnsureMic(): Promise<boolean> {
  const p = nativeCamPlugin();
  if (!p) return true;
  try { return (await p.ensureMic())?.granted === true; } catch { return true; }
}

// ---- overlay pratinjau ------------------------------------------------------

let lastFrame: NativeFrame | null = null;

/** Bingkai overlay terakhir yang diketahui (dipakai ulang saat buka ulang kamera). */
export function nativeLastFrame(): NativeFrame | null { return lastFrame; }

/**
 * Posisikan overlay pratinjau native (CSS px) — null = sembunyikan.
 * R77i: jawaban {above} dari plugin dibalikkan — true = fallback aktif
 * (pratinjau dipindah KE DEPAN WebView karena di belakang tak pernah
 * mengalir); pemanggil melepas kelas html.natcam agar DOM kembali normal.
 */
export async function nativeSetFrame(f: NativeFrame | null): Promise<boolean> {
  lastFrame = f;
  const p = nativeCamPlugin();
  if (!p) return false;
  try {
    const r = (await p.setFrame({ frame: f })) as { above?: boolean } | undefined;
    return r?.above === true;
  } catch { return false; /* overlay best-effort */ }
}

// ---- pembacaan berkas native → Blob (per-bongkah base64) ---------------------

/** Ukuran bongkahan baca (1 MiB — keseimbangan laju jembatan vs jumlah panggilan). */
export const NATIVE_CHUNK = 1 << 20;

/** Rencana baca [offset, panjang] per bongkah — murni (diuji unit). */
export function chunkPlan(total: number, chunk: number = NATIVE_CHUNK): Array<[number, number]> {
  const out: Array<[number, number]> = [];
  if (!Number.isFinite(total) || total <= 0 || !(chunk > 0)) return out;
  for (let off = 0; off < total; off += chunk) out.push([off, Math.min(chunk, total - off)]);
  return out;
}

/** Base64 → bytes (atob tersedia di WebView & node modern). Murni (diuji unit). */
export function b64ToBytes(b64: string): Uint8Array<ArrayBuffer> {
  const bin = atob(b64);
  const buf = new ArrayBuffer(bin.length);
  const out = new Uint8Array(buf);
  for (let i = 0; i < bin.length; i++) out[i] = bin.charCodeAt(i);
  return out;
}

/**
 * Baca berkas hasil kamera native menjadi Blob. Jembatan Capacitor tidak bisa
 * memindahkan berkas besar sekaligus — dibaca per-bongkah base64 lalu
 * dirakit. Ukuran berkas diketahui dari hasil stopRec/capturePhoto, dipakai
 * utk progres jujur; eof native yang menjadi penentu berhenti.
 */
export async function nativeReadFile(path: string, mime: string, totalBytes?: number, onProgress?: (pct: number) => void): Promise<Blob> {
  const p = nativeCamPlugin();
  if (!p) throw new Error('Kamera native tidak tersedia di sini.');
  const parts: BlobPart[] = [];
  let off = 0;
  let done = false;
  let got = 0;
  while (!done) {
    const r = await p.readChunk({ path, offset: off, len: NATIVE_CHUNK });
    const b64 = typeof r?.b64 === 'string' ? r.b64 : '';
    if (b64) {
      const u8 = b64ToBytes(b64);
      parts.push(u8);
      got += u8.length;
      off += u8.length;
    }
    done = r?.eof === true;
    if (!b64 && !done) done = true; // jaga-jaga: baca kosong = berhenti
    if (onProgress && totalBytes && totalBytes > 0) {
      onProgress(Math.min(100, Math.floor((got / totalBytes) * 100)));
    }
  }
  return new Blob(parts, { type: mime });
}

// ---- frame pratinjau kecil (poster + siaran snapshot) ------------------------

/** Ambil frame pratinjau sebagai data URL JPEG kecil (null bila belum siap). */
export async function nativeGrabDataUrl(maxW: number, quality: number): Promise<string | null> {
  const p = nativeCamPlugin();
  if (!p) return null;
  try {
    const r = await p.grabJpeg({ maxW, quality: Math.round(quality * 100) });
    return typeof r?.b64 === 'string' && r.b64 ? `data:image/jpeg;base64,${r.b64}` : null;
  } catch { return null; }
}

// ---- konversi EV native ↔ satuan stop web (murni — diuji unit) ----------------

/** Rentang EV (stop) dari indeks+step kompensasi CameraX — null bila tak didukung. */
export function evRangeFromIndices(minIdx: number, maxIdx: number, step: number): { min: number; max: number; step: number } | null {
  if (!(step > 0) || !Number.isFinite(minIdx) || !Number.isFinite(maxIdx) || maxIdx <= minIdx) return null;
  const round2 = (v: number) => Math.round(v * 100) / 100;
  return { min: round2(minIdx * step), max: round2(maxIdx * step), step: round2(step) };
}

/** Nilai EV (stop) → indeks kompensasi terdekat, dipatok ke rentang. */
export function evToIndex(ev: number, step: number, minIdx: number, maxIdx: number): number {
  if (!(step > 0)) return 0;
  const raw = Math.round(ev / step);
  return Math.min(maxIdx, Math.max(minIdx, Number.isFinite(raw) ? raw : 0));
}
