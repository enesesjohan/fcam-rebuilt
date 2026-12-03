// Rilis 19 — Studio video (sisi perangkat, tanpa perubahan worker):
// 1) strip film (thumbnail berjarak) untuk memilih frame,
// 2) potong video menjadi SALINAN BARU (video asli tidak disentuh).
// Semua proses berat terjadi di perangkat; hasil disimpan sebagai PhotoRec
// biasa (state ready_to_upload) lalu ikut alur unggah yang sama.
import { mimeBase, pickRecorderMime } from '../camera/recorder';
import { firstFrameBlob, planImageResize, videoSpec, VIDEO_AUDIO_BPS } from './compression';
import { deleteBlob, putBlob } from './blobstore';
import { listPhotos, putPhoto, putThumb } from './db';
import { kick } from './sync';
import { MAX_VIDEO_BYTES } from '../../shared/validation';
import { sanitizeSegment } from '../../shared/filename';
import type { PhotoRec } from './types';

/** Potongan minimal (detik) — di bawah ini hasil re-encode tidak berguna. */
export const MIN_TRIM_SEC = 1;

// ---- Fungsi murni (ada unit test) ----

/** Waktu sampel strip film: merata dari awal ke akhir, digeser masuk sedikit
 *  agar frame terakhir tidak gagal dicari (seek di batas durasi sering gagal). */
export function stripTimes(duration: number, count: number): number[] {
  if (!Number.isFinite(duration) || duration <= 0 || count < 2) return [];
  const hi = Math.max(0, duration - 0.05);
  const out: number[] = [];
  for (let i = 0; i < count; i++) {
    const t = (i / (count - 1)) * duration;
    out.push(Math.min(Math.max(0.02, t), hi));
  }
  return out;
}

/** Rencanakan potongan: klem ke batas durasi + validasi panjang minimal. */
export function planTrim(duration: number, from: number, to: number): { ok: true; from: number; to: number } | { ok: false; error: string } {
  if (!Number.isFinite(duration) || duration <= 0) return { ok: false, error: 'Durasi video tidak terbaca — tidak bisa memotong.' };
  if (!Number.isFinite(from) || !Number.isFinite(to)) return { ok: false, error: 'Waktu potongan tidak valid.' };
  const f = Math.min(Math.max(from, 0), duration);
  const t = Math.min(Math.max(to, 0), duration);
  if (t - f < MIN_TRIM_SEC) return { ok: false, error: `Potongan minimal ${MIN_TRIM_SEC} detik.` };
  return { ok: true, from: f, to: t };
}

/** Format waktu singkat: m:ss.d (cth 0:07.3). */
export function fmtDur(t: number): string {
  if (!Number.isFinite(t) || t < 0) t = 0;
  const m = Math.floor(t / 60);
  const s = Math.floor(t % 60);
  const d = Math.floor((t % 1) * 10);
  return `${m}:${String(s).padStart(2, '0')}.${d}`;
}

const extForVideo = (mime: string) => (mimeBase(mime) === 'video/mp4' ? 'mp4' : 'webm');

/** Nama file salinan potongan: nama-asli_potong.webm (nomor naik bila bentrok,
 *  perbandingan case-insensitive seperti uniqueFilename). */
export function trimFilename(srcFilename: string, taken: Iterable<string>, outMime: string, fallbackBase = 'video'): string {
  const ext = extForVideo(outMime);
  const raw = (srcFilename || '').replace(/\.[^./\\]+$/, '').trim();
  const base = sanitizeSegment(raw || fallbackBase, 60, 'video');
  const used = new Set([...taken].map((x) => x.toLowerCase()));
  for (let n = 1; n < 100000; n++) {
    const f = `${base}_potong${n > 1 ? n : ''}.${ext}`;
    if (!used.has(f.toLowerCase())) return f;
  }
  return `${base}_potong_${Date.now()}.${ext}`;
}

// ---- DOM: pembuatan strip film ----

export interface StripThumb { t: number; url: string }
export interface StripResult { thumbs: StripThumb[]; duration: number | null }

function waitEvent(el: HTMLMediaElement, ev: string, timeoutMs: number): Promise<void> {
  return new Promise((res) => {
    let done = false;
    const fin = () => { if (done) return; done = true; el.removeEventListener(ev, fin); clearTimeout(to); res(); };
    const to = setTimeout(fin, timeoutMs);
    el.addEventListener(ev, fin);
  });
}

/** Buat strip film dari blob video: elemen video tersembunyi, seek berurutan,
 *  gambar ke canvas kecil (tinggi 64px), hasilnya objectURL JPEG.
 *  onThumb dipanggil bertahap agar UI bisa menampilkan satu per satu.
 *  abort.dipakai untuk membatalkan saat komponen ditutup. */
export async function buildFilmstrip(blob: Blob, count: number, onThumb?: (th: StripThumb) => void, abort?: { aborted: boolean }): Promise<StripResult> {
  const url = URL.createObjectURL(blob);
  const v = document.createElement('video');
  v.muted = true;
  v.playsInline = true;
  v.preload = 'auto';
  v.src = url;
  try {
    const loaded = await new Promise<boolean>((res) => {
      const to = setTimeout(() => res(false), 30_000);
      v.onloadeddata = () => { clearTimeout(to); res(true); };
      v.onerror = () => { clearTimeout(to); res(false); };
    });
    if (!loaded || !v.videoWidth) return { thumbs: [], duration: null };
    // WebM hasil MediaRecorder sering berdurasi "Infinity" — trik seek jauh
    // memaksa browser menghitung durasi aslinya.
    if (!Number.isFinite(v.duration)) {
      const before = v.currentTime;
      v.currentTime = 1e7;
      await waitEvent(v, 'durationchange', 3000);
      v.currentTime = before;
      await waitEvent(v, 'seeked', 1500);
    }
    const dur = Number.isFinite(v.duration) ? v.duration : null;
    if (dur == null || dur <= 0) return { thumbs: [], duration: null };
    const times = stripTimes(dur, count);
    const thumbs: StripThumb[] = [];
    const c = document.createElement('canvas');
    c.height = 64;
    for (const t of times) {
      if (abort?.aborted) break;
      v.currentTime = t;
      await waitEvent(v, 'seeked', 2500);
      if (abort?.aborted) break;
      const w = Math.max(1, Math.round((v.videoWidth / v.videoHeight) * 64));
      c.width = w;
      c.getContext('2d')!.drawImage(v, 0, 0, w, 64);
      const jpeg = await new Promise<Blob | null>((res) => c.toBlob(res, 'image/jpeg', 0.55));
      if (!jpeg) continue;
      const th: StripThumb = { t, url: URL.createObjectURL(jpeg) };
      thumbs.push(th);
      onThumb?.(th);
    }
    return { thumbs, duration: dur };
  } finally {
    try { v.pause(); v.removeAttribute('src'); v.load(); } catch { /* */ }
    URL.revokeObjectURL(url);
  }
}

// ---- DOM: potong video (re-encode via canvas, audio best-effort) ----

export interface TrimResult { blob: Blob; audioKept: boolean }

/** Potong video dari `from` sampai `to` (detik) dengan menggambar ulang ke
 *  canvas dan merekam ulang (re-encode). JUJUR:
 *  - lamanya memproses ± sama dengan panjang potongan (layar harus menyala);
 *  - kualitas mengikuti profil video R40 (ladder A/B/C + cap resolusi tier workspace);
 *  - audio ikut BILA kebijakan autoplay browser mengizinkan — kalau tidak,
 *    potongan tersimpan tanpa suara (dilaporkan lewat audioKept). */
export async function trimVideo(file: Blob, from: number, to: number, onProgress: (pct: number) => void): Promise<TrimResult> {
  const url = URL.createObjectURL(file);
  let audioKept = true;
  try {
    const video = document.createElement('video');
    video.src = url;
    video.playsInline = true;
    video.preload = 'auto';
    await new Promise<void>((res, rej) => {
      const to = setTimeout(() => rej(new Error('Video terlalu lama dibaca')), 30_000);
      video.onloadeddata = () => { clearTimeout(to); res(); };
      video.onerror = () => { clearTimeout(to); rej(new Error('Video tidak dapat dibaca browser ini')); };
    });
    if (!video.videoWidth || !video.videoHeight) throw new Error('Dimensi video tidak terbaca.');
    if (!Number.isFinite(video.duration)) throw new Error('Durasi video tidak terbaca — tidak bisa memotong.');

    video.currentTime = from;
    await waitEvent(video, 'seeked', 3000);

    const vs = videoSpec(); // R40: ladder profil — bitrate + cap resolusi (4K tak lagi dire-encode 4K)
    const canvas = document.createElement('canvas');
    const cd = planImageResize(video.videoWidth, video.videoHeight, vs.maxDim);
    canvas.width = cd.w;
    canvas.height = cd.h;
    const ctx = canvas.getContext('2d')!;
    const cstream = canvas.captureStream(30);
    const tracks: MediaStreamTrack[] = [...cstream.getVideoTracks()];
    let actx: AudioContext | null = null;
    try {
      const AC = (window.AudioContext || (window as any).webkitAudioContext);
      if (AC) {
        actx = new AC();
        const src = actx.createMediaElementSource(video);
        const dest = actx.createMediaStreamDestination();
        src.connect(dest);
        tracks.push(...dest.stream.getAudioTracks());
      }
    } catch { actx = null; }

    const mime = pickRecorderMime((m) => { try { return MediaRecorder.isTypeSupported(m); } catch { return false; } });
    if (!mime) throw new Error('Browser ini tidak mendukung pengodean video — potongan tidak dapat dibuat.');
    const rec = new MediaRecorder(new MediaStream(tracks), { mimeType: mime, videoBitsPerSecond: vs.bps, audioBitsPerSecond: VIDEO_AUDIO_BPS });
    const chunks: Blob[] = [];
    rec.ondataavailable = (e) => { if (e.data && e.data.size) chunks.push(e.data); };
    const stopped = new Promise<Blob>((res) => {
      rec.onstop = () => res(new Blob(chunks, { type: mimeBase(rec.mimeType || mime) }));
    });

    let finished = false;
    const finish = () => {
      if (finished) return;
      finished = true;
      try { video.pause(); } catch { /* */ }
      try { rec.stop(); } catch { /* */ }
      try { actx?.close(); } catch { /* */ }
    };
    video.onended = finish;
    rec.start(1000);
    try {
      await video.play();
    } catch {
      // Kebijakan autoplay menolak suara → ulangi tanpa suara (audio hilang, jujur).
      audioKept = false;
      video.muted = true;
      try { actx?.close(); } catch { /* */ }
      actx = null;
      await video.play();
    }

    const span = to - from;
    const loop = () => {
      if (finished) return;
      if (video.currentTime >= to - 0.03) { finish(); return; }
      ctx.drawImage(video, 0, 0, canvas.width, canvas.height);
      onProgress(Math.min(99, Math.max(0, Math.round(((video.currentTime - from) / span) * 100))));
      requestAnimationFrame(loop);
    };
    requestAnimationFrame(loop);
    const out = await stopped;
    onProgress(100);
    if (!out.size) throw new Error('Hasil potongan kosong.');
    return { blob: out, audioKept };
  } finally {
    URL.revokeObjectURL(url);
  }
}

/** Simpan potongan sebagai PhotoRec video BARU (meniru pola exportVideoFrame):
 *  metadata disalin dari sumber, state ready_to_upload, poster dibuat ulang.
 *  Video ASLI tidak disentuh sama sekali. */
export async function saveTrimmedVideo(src: PhotoRec, out: Blob): Promise<PhotoRec> {
  if (out.size > MAX_VIDEO_BYTES) {
    throw new Error(`Hasil potongan ${(out.size / 1e6).toFixed(1)} MB melebihi batas video ${Math.floor(MAX_VIDEO_BYTES / 1e6)} MB. Potong bagian yang lebih pendek.`);
  }
  const id = crypto.randomUUID();
  const loc = await putBlob(id, out);
  const taken = (await listPhotos(src.accountId)).map((p) => p.filename);
  const fallback = sanitizeSegment(src.childName || src.activityName || 'Dokumentasi', 40);
  const filename = trimFilename(src.filename, taken, out.type, fallback);
  const rec: PhotoRec = {
    id, accountId: src.accountId, kind: 'video',
    childName: src.childName, className: src.className, activityName: src.activityName, note: src.note ?? '',
    capturedAt: src.capturedAt, savedAt: Date.now(),
    mime: out.type.split(';')[0] || 'video/webm', size: out.size, filename,
    deviceId: src.deviceId, deviceLabel: src.deviceLabel,
    state: 'ready_to_upload', loc, attempts: 0, nextRetryAt: 0,
  };
  try { await putPhoto(rec); } catch (e) { await deleteBlob(id, loc); throw e; }
  const poster = await firstFrameBlob(out);
  if (poster) await putThumb(id, poster).catch(() => {});
  kick();
  return rec;
}
