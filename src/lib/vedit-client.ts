// R116 — PULIHAN EDITOR MOBILE ALA CAPCUT (keputusan pengguna 2026-12-09):
// R112 memensiunkan Studio video karena OpenReel (/editor/) menggantikannya,
// tapi OpenReel dioptimalkan layar lebar — di HP tampilannya rusak (R115
// menggerbangnya PC-saja). Maka HP memakai Studio BUILT-IN ini kembali.
// Berkas ini dipulihkan APA ADANYA dari kondisi final R109 (R111 tidak
// menyentuhnya) — mesin & kontrak timeline JSON v1 tak berubah.
// R117 — PORT FITUR OPENREEL (github.com/Augani/openreel-video) ke mesin
// render HP: kecepatan klip 0.25..2x (preservesPitch — "speed control"),
// volume suara asli ("volume per clip"), fade musik ("fade in/out"), dan
// preset ekspor 480p/720p/1080p + bitrate ("quality presets"). Kontrak
// timeline JSON v1 TETAP — semua medan baru opsional, data lama tetap sah.
// R109 — MESIN RENDER STUDIO VIDEO DI PERANGKAT (fase 1 — "render di HP ini").
// Pola mesin realtime R89 (encodeVideoEditRealtime) yang DIPERLUAS:
//   - mulai dari trim.from, berhenti di trim.to (bukan 0..durasi),
//   - tiap bingkai dilukis lewat drawVeditFrame (blur + teks + takarir +
//     tanda air — komposisi IDENTIK dengan pratinjau Studio),
//   - musik latar: AudioBufferSourceNode digabung dengan suara video di
//     MediaStreamDestination (duck = suara video diturunkan 35% bila musik
//     nyala dan duck dicentang),
//   - hasil = MediaRecorder (MP4 bila perangkat sanggup, selain itu WebM —
//     jujur dilabeli; konversi WebM→MP4 tetap tersedia lewat alat lama R58).
// JUJUR soal biaya: proses berjalan ± selama durasi potongan (30 dtk ≈ 30
// dtk), layar harus tetap menyala; AbortSignal membatalkan & membuang hasil.
import { VIDEO_AUDIO_BPS, videoSpec } from './compression';
import {
  containerMime, evenDim, loadVideoMeta, pickRecorderMime, planVideoEdit, saveEditedVideo,
} from './videoeditor';
import { drawVeditFrame } from './vedit-overlay';
import { validateVeditTimeline, VEDIT_MIN_TRIM_SEC, type VeditTimeline } from '../../shared/vedit';
import type { PhotoRec } from './types';

/** Tunggu satu event media dengan tenggat (lokal — sama pola R89). */
function waitEventLocal(el: HTMLMediaElement, ev: string, timeoutMs: number): Promise<void> {
  return new Promise<void>((res, rej) => {
    const to = setTimeout(() => { cleanup(); rej(new Error('Tunggu ' + ev + ' kehabisan waktu')); }, timeoutMs);
    const ok = () => { cleanup(); res(); };
    const bad = () => { cleanup(); rej(new Error('Media error')); };
    function cleanup() { clearTimeout(to); el.removeEventListener(ev, ok); el.removeEventListener('error', bad); }
    el.addEventListener(ev, ok, { once: true });
    el.addEventListener('error', bad, { once: true });
  });
}

export interface VeditClientResult {
  blob: Blob;
  mime: 'video/mp4' | 'video/webm';
  w: number; h: number;
  audioKept: boolean; // suara (video+musik) ikut direkam?
  engine: 'realtime';
}

/** Rasio keluaran yang ditawarkan di UI (R120 — port "canvas format"
 *  OpenReel): '' = aspek sumber; '1:1'/'9:16' = kanvas dengan rasio itu
 *  (video dijaga aspeknya, letterbox hitam — jujur & terprediksi). */
export type VeditOutRatio = '1:1' | '9:16';

/** Ukuran kanvas keluaran: aspek sumber, diklem tinggi kompresi workspace, genap.
 *  R120: rasio opsional — sisi panjang mengikuti klem maxDim sumber, sisi
 *  lainnya dihitung dari rasio (1:1 kotak untuk umpan; 9:16 untuk status
 *  WA/reels). Tanpa rasio = perilaku lama persis.
 *  R122: putaran (port "transform" OpenReel) — 90/270 menukar lebar×tinggi
 *  SEBELUM rasio (rasio adalah bentuk kanvas akhir yang DIMINTA pengguna,
 *  jadi tetap dipegang terakhir). */
export function veditOutDims(w: number, h: number, maxDim: number | null, ratio?: VeditOutRatio | null, rot?: number | null): { w: number; h: number } {
  const k = maxDim && Math.max(w, h) > maxDim ? maxDim / Math.max(w, h) : 1;
  let ow = w * k, oh = h * k;
  if (rot === 90 || rot === 270) { const t = ow; ow = oh; oh = t; }
  if (ratio === '1:1') {
    const s = Math.max(ow, oh);
    return { w: evenDim(Math.round(s)) || 2, h: evenDim(Math.round(s)) || 2 };
  }
  if (ratio === '9:16') {
    const hh = Math.max(ow, oh);
    return { w: evenDim(Math.round((hh * 9) / 16)) || 2, h: evenDim(Math.round(hh)) || 2 };
  }
  return { w: evenDim(Math.round(ow)) || 2, h: evenDim(Math.round(oh)) || 2 };
}

const sleep = (ms: number) => new Promise<void>((r) => setTimeout(r, ms));

/** Render timeline DI PERANGKAT ini (mesin realtime universal). */
export async function renderVeditClient(
  file: Blob,
  tl: VeditTimeline,
  opts: { musicBlob?: Blob | null; onProgress?: (pct: number, stage: string) => void; signal?: AbortSignal; outMaxDim?: number | null; outBps?: number | null; outRatio?: VeditOutRatio | null; outBg?: string | null } = {},
): Promise<VeditClientResult> {
  const { musicBlob, onProgress, signal } = opts;
  const speed = typeof tl.speed === 'number' && Number.isFinite(tl.speed) && tl.speed >= 0.25 && tl.speed <= 2 ? tl.speed : 1; // R117: port "speed control" OpenReel
  onProgress?.(0, 'memeriksa timeline');
  const meta = await loadVideoMeta(file);
  const check = validateVeditTimeline(tl, meta.duration);
  if (!check.ok) throw new Error(check.error);
  const plan = planVideoEdit(meta.duration, videoSpec());
  if (!plan.ok) throw new Error(plan.error);

  const mime = pickRecorderMime((m) => MediaRecorder.isTypeSupported(m));
  if (!mime) throw new Error('Peramban ini tidak bisa merekam video (MediaRecorder) — Studio tidak tersedia.');

  const url = URL.createObjectURL(file);
  let video: HTMLVideoElement | null = null;
  let ac: AudioContext | null = null;
  const tracks: MediaStreamTrack[] = [];
  try {
    onProgress?.(2, 'membuka video');
    video = document.createElement('video');
    video.playsInline = true; video.preload = 'auto'; video.src = url;
    await new Promise<void>((res, rej) => {
      const to = setTimeout(() => rej(new Error('Video terlalu lama dibaca')), 30_000);
      video!.onloadeddata = () => { clearTimeout(to); res(); };
      video!.onerror = () => { clearTimeout(to); rej(new Error('Video tidak dapat dibaca peramban ini')); };
    });
    // mulai dari AWAL potongan (bukan 0 — beda kunci dari R89); R117: kecepatan
    // diterapkan SEBELUM putar — perekam realtime merekam hasil yang dipercepat,
    // dan preservesPitch menjaga nada suara (persis semangat "pitch preservation"
    // speed control OpenReel; bila peramban tak kenal, biarkan bawaannya).
    video.currentTime = tl.trim.from;
    await waitEventLocal(video, 'seeked', 2500);
    try { video.preservesPitch = true; } catch { /* Safari lama */ }
    video.playbackRate = speed;

    const dims = veditOutDims(meta.w, meta.h, opts.outMaxDim !== undefined ? opts.outMaxDim : videoSpec().maxDim, opts.outRatio, tl.rot); // R117: preset ekspor (hemat/sedang/tajam) menimpa spek workspace; R120: rasio hasil (port OpenReel); R122: putaran (port "transform")
    const canvas = document.createElement('canvas');
    canvas.width = dims.w; canvas.height = dims.h;
    const ctx = canvas.getContext('2d', { alpha: false })!;
    const tmp = document.createElement('canvas'); // mozaik blur
    const stream = canvas.captureStream(30);
    tracks.push(...stream.getTracks());

    // ---- audio: suara video + (opsional) musik → satu trek ---
    let audioKept = false;
    // R117/R122: durasi hasil AKTUAL (trim ÷ kecepatan) — dipakai ramp fade
    // musik & fade suara asli (keduanya jujur mengikuti kecepatan klip).
    const outSpan = Math.max(VEDIT_MIN_TRIM_SEC, (tl.trim.to - tl.trim.from) / speed);
    try {
      ac = new AudioContext();
      const dest = ac.createMediaStreamDestination();
      const srcNode = ac.createMediaElementSource(video);
      const vidGain = ac.createGain();
      const volBase = (typeof tl.vol === 'number' && Number.isFinite(tl.vol) ? Math.max(0, Math.min(1, tl.vol)) : 1) * (tl.music && tl.music.duck ? 0.35 : 1); // R117: volume suara asli × duck
      vidGain.gain.value = volBase;
      // R122 — FADE SUARA ASLI (port "volume fade in/out per clip" OpenReel):
      // ramp linear naik-turun di ujung hasil, bentuk sama dengan veFadeFactor
      // (dipakai pratinjau). Dijadwalkan saat PUTAR (bukan saat graf dibangun)
      // supaya sejajar dengan perekam — pola __veditStartMusic.
      const actx0 = ac;
      const startVidFade = () => {
        if (!tl.volFade) return;
        try {
          const g = vidGain.gain, t0 = actx0.currentTime + 0.03;
          const r = Math.max(0.15, Math.min(0.6, outSpan / 4));
          g.setValueAtTime(0.0001, t0);
          g.linearRampToValueAtTime(volBase, t0 + r);
          g.setValueAtTime(volBase, Math.max(t0 + r, t0 + outSpan - r));
          g.linearRampToValueAtTime(0.0001, t0 + outSpan);
        } catch { /* sudah berjalan */ }
      };
      (video as HTMLVideoElement & { __veditStartVidFade?: () => void }).__veditStartVidFade = startVidFade;
      srcNode.connect(vidGain).connect(dest);
      let musicOk = false;
      if (musicBlob && tl.music) {
        try {
          const buf = await ac.decodeAudioData(await musicBlob.arrayBuffer());
          const ms = ac.createBufferSource();
          ms.buffer = buf;
          // R121: musik lebih pendek dari hasil → BERULANG sampai hasil habis
          // (port "loop music" OpenReel; dulu musik berhenti bisu di tengah).
          ms.loop = true;
          const mg = ac.createGain();
          const mvol = Math.max(0, Math.min(1, tl.music.volume));
          // R117: fade in/out musik (port "fade in/out" OpenReel) — dibentuk
          // sesuai durasi hasil AKTUAL (trim ÷ kecepatan); hasil pendek pakai
          // ramp makin pendek supaya tidak habis sebelum bunyi.
          const ramp = Math.max(0.15, Math.min(1.2, outSpan / 3));
          const actx = ac; // alias ter-narrow (bukan null di titik ini) — aman dipakai closure
          const startMs = () => {
            try {
              const t0 = actx.currentTime + 0.03;
              if (tl.music?.fade) {
                mg.gain.setValueAtTime(0.0001, t0);
                mg.gain.linearRampToValueAtTime(mvol, t0 + ramp);
                mg.gain.setValueAtTime(mvol, Math.max(t0 + ramp, t0 + outSpan - ramp));
                mg.gain.linearRampToValueAtTime(0.0001, t0 + outSpan);
              } else {
                mg.gain.value = mvol;
              }
              ms.start(t0);
            } catch { /* sudah */ }
          };
          ms.connect(mg).connect(dest);
          (video as HTMLVideoElement & { __veditStartMusic?: () => void }).__veditStartMusic = startMs;
          musicOk = true;
        } catch { musicOk = false; } // musik tak terbaca → suara video saja
      }
      const at0 = dest.stream.getAudioTracks()[0];
      if (at0) { tracks.push(at0); stream.addTrack(at0); }
      await ac.resume();
      audioKept = !!at0;
      if (!musicOk && tl.music) onProgress?.(4, 'musik tidak terbaca — lanjut tanpa musik');
    } catch { video.muted = true; audioKept = false; }

    const rec = new MediaRecorder(stream, { mimeType: mime, videoBitsPerSecond: opts.outBps !== undefined && opts.outBps ? opts.outBps : videoSpec().bps, audioBitsPerSecond: VIDEO_AUDIO_BPS }); // R117: bitrate preset ekspor
    const chunks: Blob[] = [];
    rec.ondataavailable = (e) => { if (e.data && e.data.size) chunks.push(e.data); };
    const stopped = new Promise<void>((res, rej) => { rec.onstop = () => res(); rec.onerror = () => rej(new Error('Perekaman gagal — coba lagi.')); });
    stopped.catch(() => undefined);

    const span = Math.max(VEDIT_MIN_TRIM_SEC, tl.trim.to - tl.trim.from);
    const draw = () => drawVeditFrame(ctx, video!, meta.w, meta.h, tl, video!.currentTime, dims, tmp, { bg: opts.outBg }); // R122: latar hasil (port "background" OpenReel)

    const ended = new Promise<void>((res) => {
      const done = () => { video!.onended = null; video!.ontimeupdate = null; res(); };
      video!.onended = done;
      video!.ontimeupdate = () => { if (video!.currentTime >= tl.trim.to - 0.04) done(); };
    });
    const watchdog = signal ? new Promise<never>((_, rej) => {
      const iv = setInterval(() => { if (signal.aborted) { clearInterval(iv); rej(new Error('Dibatalkan.')); } }, 150);
      ended.then(() => clearInterval(iv)).catch(() => clearInterval(iv));
    }) : null;

    draw(); // bingkai pertama siap sebelum perekam menyala
    rec.start(500);
    await video.play();
    (video as HTMLVideoElement & { __veditStartMusic?: () => void }).__veditStartMusic?.();
    (video as HTMLVideoElement & { __veditStartVidFade?: () => void }).__veditStartVidFade?.(); // R122: fade suara asli

    let done = false;
    const step = () => {
      if (done) return;
      draw();
      onProgress?.(Math.min(99, 2 + Math.round(((video!.currentTime - tl.trim.from) / span) * 96)), 'merender di perangkat');
      if (video!.ended || video!.currentTime >= tl.trim.to - 0.04) { done = true; return; }
      const rvfc = (video as HTMLVideoElement & { requestVideoFrameCallback?: (cb: () => void) => number }).requestVideoFrameCallback;
      if (typeof rvfc === 'function') rvfc.call(video, step);
      else requestAnimationFrame(step);
    };
    step();

    await (watchdog ? Promise.race([ended, watchdog]) : ended);
    done = true;
    await sleep(160); // bilas bingkai akhir ke perekam
    if (signal?.aborted) throw new Error('Dibatalkan.');
    try { rec.stop(); } catch { /* sudah */ }
    await stopped;
    if (!chunks.length) throw new Error('Hasil render kosong.');

    onProgress?.(99, 'menulis berkas');
    const outMime = containerMime(mime);
    const blob = new Blob(chunks, { type: outMime });
    if (!blob.size) throw new Error('Hasil render kosong.');
    onProgress?.(100, 'selesai');
    return { blob, mime: outMime, w: dims.w, h: dims.h, audioKept, engine: 'realtime' };
  } finally {
    try { video?.pause(); } catch { /* */ }
    try { ac?.close(); } catch { /* */ }
    for (const t of tracks) { try { t.stop(); } catch { /* */ } }
    URL.revokeObjectURL(url);
  }
}

/** Render + simpan sebagai SALINAN BARU (akhiran _studio — pola R19/R89). */
export async function saveVeditRender(src: PhotoRec, r: VeditClientResult): Promise<PhotoRec> {
  return saveEditedVideo(src, r.blob, '_studio', r.mime);
}
