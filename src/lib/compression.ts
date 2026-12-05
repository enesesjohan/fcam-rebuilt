import { pickRecorderMime, mimeBase } from '../camera/recorder';

/** Tingkat kompresi media workspace — diatur admin, dijalankan PERANGKAT staf (bukan server). */
export type CompressionTier = 'original' | 'low' | 'medium' | 'high' | 'extreme';
export const COMPRESSION_TIERS: CompressionTier[] = ['original', 'low', 'medium', 'high', 'extreme'];
export const isCompressionTier = (v: unknown): v is CompressionTier =>
  typeof v === 'string' && (COMPRESSION_TIERS as string[]).includes(v);

// ---- R40: profil kompresi video (A/B/C) -----------------------------------------------
/** Profil video A/B/C — admin workspace menetapkan BATAS ATAS; perangkat staf memilih
 *  profil sederajat atau di bawahnya (A tertinggi → B → C). Semua jalur video memakai
 *  ladder ini: rekam kamera, kompresi impor, dan potong video. */
export type VideoProfile = 'a' | 'b' | 'c';
export const VIDEO_PROFILES: VideoProfile[] = ['a', 'b', 'c'];
export const isVideoProfile = (v: unknown): v is VideoProfile =>
  typeof v === 'string' && (VIDEO_PROFILES as string[]).includes(v);
/** Urutan tinggi-rendah: A di atas B di atas C (batas admin memotong ke atas). */
export const VIDEO_PROFILE_RANK: Record<VideoProfile, number> = { a: 2, b: 1, c: 0 };

export interface VideoProfileInfo { value: VideoProfile; label: string; desc: string }
export const VIDEO_PROFILE_INFO: VideoProfileInfo[] = [
  { value: 'a', label: 'A — Seimbang (rekomendasi)', desc: 'Kualitas per frame naik 2× pada ukuran berkas yang sama (kamera 30fps). Perkiraan video tingkat sedang: ±12 MB/menit.' },
  { value: 'b', label: 'B — Kualitas', desc: 'Detail terbaik; berkas ±31% lebih besar di tingkat sedang (±15,7 MB/menit). Cocok bila kuota longgar.' },
  { value: 'c', label: 'C — Hemat kuota', desc: 'Berkas ±31% lebih kecil di tingkat sedang (±8,2 MB/menit). Cocok bila kuota menipis.' },
];
export const videoProfileLabel = (p: VideoProfile): string =>
  VIDEO_PROFILE_INFO.find((x) => x.value === p)?.label ?? 'A — Seimbang (rekomendasi)';

export interface TierInfo { value: CompressionTier; label: string; desc: string }
export const TIER_INFO: TierInfo[] = [
  { value: 'original', label: 'Asli — berkas besar', desc: 'Tanpa kompresi. Foto ±3–8 MB (R75: jepretan upaya resolusi penuh sensor), video 1080p ±46 MB/menit (profil A). Kuota cepat penuh.' },
  { value: 'low', label: 'Kompresi rendah — kualitas tinggi', desc: 'Foto ±1–2 MB. Cocok untuk arsip yang mungkin dicetak.' },
  { value: 'medium', label: 'Kompresi sedang — kualitas standar (bawaan)', desc: 'Foto ±300–800 KB. Seimbang untuk dokumentasi harian.' },
  { value: 'high', label: 'Kompresi tinggi — kualitas standar', desc: 'Foto ±150–300 KB. Hemat kuota, tetap jelas di layar.' },
  { value: 'extreme', label: 'Kompresi ekstrem — kualitas rendah', desc: 'Foto ±60–200 KB. Untuk kebutuhan banyak-dan-cepat saja.' },
];

export interface TierSpec { jpegQ: number; maxDim: number | null }
const SPECS: Record<CompressionTier, TierSpec> = {
  original: { jpegQ: 0.95, maxDim: null },
  low:      { jpegQ: 0.85, maxDim: null },
  medium:   { jpegQ: 0.75, maxDim: 2560 },
  high:     { jpegQ: 0.62, maxDim: 1920 },
  extreme:  { jpegQ: 0.45, maxDim: 1280 },
};
export const specFor = (t: CompressionTier): TierSpec => SPECS[t];

/** Ladder video R40: [profil][tier] -> { bps, maxDim (cap resolusi video; null = tanpa cap) }.
 *  Cap dipisah dari cap foto — foto arsip boleh besar, video cukup 1080p ke bawah.
 *  R75: bitrate tier "Asli" dinaikkan (A 4→6, B 5→8 Mbps) — menopang pratinjau
 *  1080p mode video (videoStartSize) & menutup jarak ke kamera native; tier
 *  kompresi (low/medium/high/extreme) TIDAK disentuh — itu tuas penyimpanan admin. */
export interface VideoSpec { bps: number; maxDim: number | null }
const VIDEO_LADDERS: Record<VideoProfile, Record<CompressionTier, VideoSpec>> = {
  a: { original: { bps: 6_000_000, maxDim: null }, low: { bps: 2_500_000, maxDim: 1920 }, medium: { bps: 1_500_000, maxDim: 1920 }, high: { bps: 800_000, maxDim: 1280 }, extreme: { bps: 350_000, maxDim: 854 } },
  b: { original: { bps: 8_000_000, maxDim: null }, low: { bps: 3_000_000, maxDim: 1920 }, medium: { bps: 2_000_000, maxDim: 1920 }, high: { bps: 1_000_000, maxDim: 1280 }, extreme: { bps: 500_000, maxDim: 854 } },
  c: { original: { bps: 3_000_000, maxDim: null }, low: { bps: 2_000_000, maxDim: 1920 }, medium: { bps: 1_000_000, maxDim: 1920 }, high: { bps: 500_000, maxDim: 1280 }, extreme: { bps: 250_000, maxDim: 854 } },
};
/** Bitrate audio perekam (tetap di semua profil/tier). */
export const VIDEO_AUDIO_BPS = 96_000;

let currentTier: CompressionTier = 'medium';
export function setWorkspaceCompression(t: unknown) { currentTier = isCompressionTier(t) ? t : 'medium'; }
export function getWorkspaceCompression(): CompressionTier { return currentTier; }
export const tierSpec = (): TierSpec => SPECS[currentTier];

// ---- R52: format foto hemat WebP (pilihan per perangkat, default mati) -------
/** Server menerima image/webp (ALLOWED_MIME + deteksi magic byte), jadi saklar
 *  ini murni urusan perangkat: hasil kompresi foto impor/kamera menjadi .webp
 *  (±12–30% lebih kecil dari JPEG pada kualitas setara, transparan PNG terjaga).
 *  Foto LAMA tidak berubah — hanya media baru yang dikompres setelah saklar aktif. */
let devicePhotoWebp = false;
export function setDevicePhotoWebp(v: unknown) { devicePhotoWebp = v === true; }
export function getDevicePhotoWebp(): boolean { return devicePhotoWebp; }
let webpOk: boolean | null = null;
/** Apakah perangkat ini bisa mengodekan WebP dari canvas? (dicek sekali, jujur) */
export function webpEncodeSupported(): boolean {
  if (webpOk !== null) return webpOk;
  try {
    const c = document.createElement('canvas'); c.width = 2; c.height = 2;
    webpOk = c.toDataURL('image/webp').startsWith('data:image/webp');
  } catch { webpOk = false; }
  return webpOk;
}

// ---- R40: state profil video (batas admin workspace + pilihan perangkat) --------------
let wsVideoProfile: VideoProfile = 'a';   // batas atas dari admin (payload akun)
let devVideoProfile: VideoProfile = 'a';  // pilihan perangkat ini (Pengaturan -> Kamera)
export function setWorkspaceVideoProfile(v: unknown) { if (isVideoProfile(v)) wsVideoProfile = v; }
export function getWorkspaceVideoProfile(): VideoProfile { return wsVideoProfile; }
export function setDeviceVideoProfile(v: unknown) { if (isVideoProfile(v)) devVideoProfile = v; }
export function getDeviceVideoProfile(): VideoProfile { return devVideoProfile; }
/** Profil efektif = pilihan perangkat, dipatok ke batas admin (tidak boleh lebih tinggi). */
export function effectiveVideoProfile(): VideoProfile {
  return VIDEO_PROFILE_RANK[devVideoProfile] <= VIDEO_PROFILE_RANK[wsVideoProfile] ? devVideoProfile : wsVideoProfile;
}
/** Spek video efektif utk tier workspace (bps + cap resolusi). */
export function videoSpec(t: CompressionTier = currentTier, p: VideoProfile = effectiveVideoProfile()): VideoSpec {
  return VIDEO_LADDERS[p][t];
}
/** Estimasi ukuran hasil (MB per menit) — video + audio 96 kbps. */
export function videoMbPerMin(s: VideoSpec): number {
  return ((s.bps + VIDEO_AUDIO_BPS) * 60) / 8 / 1_000_000;
}
/** Batas durasi rekam agar hasil SELALU lolos batas unggah (margin 290 MB).
 *  R81: batas 80 MB (body request) tiada lagi — unggahan berkelah mengantar
 *  video besar; plafon 3 MENIT kini yang mengikat di semua kualitas
 *  (12 Mbps × 180 dtk ≈ 270 MB). */
export const VIDEO_REC_LIMIT_MS = 180_000; // plafon 3 menit
export const VIDEO_REC_SAFE_BYTES = 290_000_000;
export function videoMaxRecMs(s: VideoSpec = videoSpec()): number {
  const byBytes = Math.floor((VIDEO_REC_SAFE_BYTES * 8) / (s.bps + VIDEO_AUDIO_BPS)) * 1000;
  return Math.min(VIDEO_REC_LIMIT_MS, byBytes);
}

/** Rencana ubah ukuran (murni — ada unit test): tak pernah memperbesar; tak mengubah bila di bawah batas. */
export function planImageResize(w: number, h: number, maxDim: number | null): { w: number; h: number } {
  if (!maxDim || Math.max(w, h) <= maxDim) return { w, h };
  const s = maxDim / Math.max(w, h);
  return { w: Math.round(w * s), h: Math.round(h * s) };
}

/** Kompres FOTO di perangkat: decode → (perkecil) → encode sesuai tingkat
 *  (JPEG bawaan; WebP bila saklar hemat R52 aktif dan didukung perangkat).
 *  Bonus: hasil lewat canvas = EXIF/GPS hilang (kebijakan privasi). PNG diberi latar
 *  putih saat hasil JPEG (WebP mempertahankan transparan). */
export async function compressImage(blob: Blob): Promise<Blob> {
  const spec = tierSpec();
  const bmp = await createImageBitmap(blob);
  const { w, h } = planImageResize(bmp.width, bmp.height, spec.maxDim);
  const c = document.createElement('canvas');
  c.width = w; c.height = h;
  const ctx = c.getContext('2d')!;
  const wantWebp = devicePhotoWebp && webpEncodeSupported(); // R52
  if (blob.type === 'image/png' && !wantWebp) { ctx.fillStyle = '#fff'; ctx.fillRect(0, 0, w, h); } // JPEG tanpa transparan
  ctx.drawImage(bmp, 0, 0, w, h);
  bmp.close();
  const mime = wantWebp ? 'image/webp' : 'image/jpeg';
  const out = await new Promise<Blob | null>((res) => c.toBlob(res, mime, spec.jpegQ));
  if (!out || out.type !== mime) return blob; // gagal encode/peramban jatuh ke format lain → kembalikan asli (jujur)
  return out.size < blob.size ? out : blob; // tak pernah memperbesar berkas
}

/** Kompres VIDEO di perangkat (R40: ladder profil A/B/C — rekam, impor, potong seragam):
 *  putar → gambar ulang ke canvas (cap resolusi video) → rekam ulang sesuai profil+tier.
 *  Waktu proses ≈ DURASI VIDEO (layar harus menyala). Audio ikut bila kebijakan browser mengizinkan. */
export async function compressVideo(file: Blob, onProgress: (pct: number) => void): Promise<{ blob: Blob; audioKept: boolean }> {
  const vs = videoSpec();
  const url = URL.createObjectURL(file);
  let audioKept = true;
  try {
    const video = document.createElement('video');
    video.src = url; video.playsInline = true; video.preload = 'auto';
    await new Promise<void>((res, rej) => {
      const to = setTimeout(() => rej(new Error('Video terlalu lama dibaca')), 30_000);
      video.onloadeddata = () => { clearTimeout(to); res(); };
      video.onerror = () => { clearTimeout(to); rej(new Error('Video tidak dapat dibaca browser ini')); };
    });
    if (!video.videoWidth || !video.videoHeight) throw new Error('Dimensi video tidak terbaca.');
    const { w, h } = planImageResize(video.videoWidth, video.videoHeight, vs.maxDim);
    const canvas = document.createElement('canvas');
    canvas.width = w; canvas.height = h;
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
    if (!mime) throw new Error('Browser ini tidak mendukung pengodean video.');
    const rec = new MediaRecorder(new MediaStream(tracks), { mimeType: mime, videoBitsPerSecond: vs.bps, audioBitsPerSecond: VIDEO_AUDIO_BPS });
    const chunks: Blob[] = [];
    rec.ondataavailable = (e) => { if (e.data && e.data.size) chunks.push(e.data); };
    const stopped = new Promise<Blob>((res) => {
      rec.onstop = () => res(new Blob(chunks, { type: mimeBase(rec.mimeType || mime) }));
    });
    let finished = false;
    const finish = () => { if (finished) return; finished = true; try { rec.stop(); } catch { /* */ } };
    video.onended = finish;
    rec.start(1000);
    try {
      await video.play();
    } catch {
      // Kebijakan autoplay menolak suara → ulangi tanpa suara (audio hilang — dilaporkan jujur).
      audioKept = false;
      video.muted = true;
      try { actx?.close(); } catch { /* */ }
      await video.play();
    }
    const dur = Number.isFinite(video.duration) ? video.duration : 0;
    const loop = () => {
      if (finished) return;
      ctx.drawImage(video, 0, 0, w, h);
      if (dur > 0) onProgress(Math.min(99, Math.round((video.currentTime / dur) * 100)));
      requestAnimationFrame(loop);
    };
    requestAnimationFrame(loop);
    const out = await stopped;
    onProgress(100);
    if (!out.size) throw new Error('Hasil kompresi kosong.');
    return { blob: out, audioKept };
  } finally {
    URL.revokeObjectURL(url);
  }
}

/** Poster (frame pertama) sebuah video — untuk thumbnail. */
export async function firstFrameBlob(video: Blob): Promise<Blob | null> {
  const url = URL.createObjectURL(video);
  try {
    const v = document.createElement('video');
    v.src = url; v.muted = true; v.playsInline = true; v.preload = 'auto';
    const loaded = await new Promise<boolean>((res) => {
      const to = setTimeout(() => res(false), 15_000);
      v.onloadeddata = () => { clearTimeout(to); res(true); };
      v.onerror = () => { clearTimeout(to); res(false); };
    });
    if (!loaded || !v.videoWidth) return null;
    try {
      v.currentTime = 0.1;
      await new Promise((r) => {
        const fin = () => { v.removeEventListener('seeked', fin); r(null); };
        v.addEventListener('seeked', fin);
        setTimeout(fin, 1500);
      });
    } catch { /* pakai frame apa adanya */ }
    const c = document.createElement('canvas');
    c.width = v.videoWidth; c.height = v.videoHeight;
    c.getContext('2d')!.drawImage(v, 0, 0);
    return await new Promise<Blob | null>((res) => c.toBlob(res, 'image/jpeg', 0.85));
  } finally { URL.revokeObjectURL(url); }
}
