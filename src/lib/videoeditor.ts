// R41: editor video lengkap (WebCodecs) — putar, balik, luruskan, pangkas
// (rasio bebas & preset), perbaikan warna, ubah ukuran, bandingkan asli.
// KEPUTUSAN TERKUNCI #4 (R34): jalur cepat WebCodecs — Chrome/Edge Android
// modern saja; perangkat lama DITOLAK dengan pesan jelas (user menerima
// risiko). Fitur Potong video (R19) tetap ada di semua peramban.
//
// R89: SUNTING VIDEO DI SEMUA PERANGKAT — lapangan: pengguna tak pernah
// melihat editor ini (gerbang R57 menyembunyikan menu total bila probe
// H.264 format 'avc' gagal; banyak enkoder hardware Android hanya menerima
// 'annexb'). Tiga lapis: (1) probe 'avc' LALU 'annexb' + konversi murni
// Annex-B → AVCC (avcC dibangun dari SPS/PPS in-band); (2) MESIN REALTIME
// BARU encodeVideoEditRealtime — canvas.captureStream + audio
// MediaElementSource → MediaRecorder (mime mp4 → webm dinegosiasi), proses
// ± selama durasi video, bisa dibatalkan (AbortSignal) — jalan di perangkat
// TANPA WebCodecs sekalipun; (3) menu editor tampil bila ada salah satu
// mesin (penyembunyian total R57 dicabut).
//
// Pipeline (semua DI PERANGKAT, tanpa dependensi baru):
//   sumber (elemen <video>, seek per frame — sama seperti strip film R19)
//     -> kanvas dengan komposisi transform IDENTIK editor foto R39:
//        T(-pangkas)·S(keluaran)·T(pusat)·R(luruskan)·R(putar90)·S(balik)
//     -> VideoEncoder H.264 AVCC (hardware bila ada) + AudioEncoder AAC
//        (suara didekode penuh via OfflineAudioContext.decodeAudioData)
//     -> MUXER MP4 MINIMAL (ftyp+moov+mdat) di berkas ini — fungsi murni,
//        ada unit test yang MEM-PARSE ulang keluarannya
//     -> SALINAN BARU _sunting.mp4 (video asli TIDAK PERNAH diubah) —
//        pola R19 potong / R24 cutout / R39 editor foto.
// Kualitas mengikuti ladder profil video R40 (bps + cap resolusi tier
// workspace) — konsisten dengan rekam/impor/potong. Catatan jujur: penundaan
// pengodean AAC (±2 frame, ±40 ms) tidak dikoreksi edit-list — tak terasa
// untuk dokumentasi; jangan pakai untuk dubbing presisi.
import { VIDEO_AUDIO_BPS, VIDEO_REC_SAFE_BYTES, firstFrameBlob, videoSpec, type VideoSpec } from './compression';
import { enhanceFilter, initialPlan, orientedSize, straightSize, clampRect, resizeDims, type EditPlan, type EditRect } from './photoeditor';
import { deleteBlob, putBlob } from './blobstore';
import { listPhotos, putPhoto, putThumb } from './db';
import { kick } from './sync';
import { MAX_VIDEO_BYTES } from '../../shared/validation';
import { sanitizeSegment } from '../../shared/filename';
import type { PhotoRec } from './types';

// ---- geometri & alat editor: diekspor ulang dari editor foto R39 (DRY) ----
export {
  EDIT_ASPECTS, EDIT_MAX_ANGLE, NO_ENHANCE, aspectRatio, clampRect, editChanged, enhanceFilter, enhanceSupported,
  fitRectToAspect, initialPlan, inscribeRect, moveRect, orientedSize, resizeDims, resizeRectByHandle, straightSize,
  type EditAspect, type EditEnhance, type EditHandle, type EditPlan, type EditRect,
} from './photoeditor';

/** Fps keluaran — sama dengan seluruh jalur re-encode aplikasi (rekam 30fps R40, impor, potong). */
export const OUT_FPS = 30;
/** Batas durasi sumber yang boleh disunting (proses per frame; RAM hasil terikat perkiraan byte). */
export const MAX_EDIT_SEC = 300;
/** Pilihan sisi terpanjang hasil VIDEO (0 = asli hasil crop) — lebih kecil dari foto: video berat. */
export const EDIT_VIDEO_SIZES: readonly number[] = [0, 1920, 1280, 720];
export const videoSizeLabel = (n: number): string => (n === 0 ? 'Asli' : `${n} px`);
/** Kandidat codec H.264 (baseline → main → high) — kompatibel iPhone (keputusan T7 R40). */
export const AVC_CANDIDATES = ['avc1.42E01E', 'avc1.4D401E', 'avc1.64001E'];
/** R89: format bitstream AVC yang dicoba berurutan — 'avc' (AVCC,
 *  description = kotak avcC) dulu lalu 'annexb' (start-code; banyak enkoder
 *  hardware Android HANYA menerima annexb — akar menu editor tersembunyi
 *  di lapangan). Sampel annexb dikonversi murni ke AVCC sebelum mux. */
export const AVC_FORMATS: readonly ('avc' | 'annexb')[] = ['avc', 'annexb'];

const rad = (deg: number): number => (deg * Math.PI) / 180;
const sleep = (ms: number): Promise<void> => new Promise((r) => setTimeout(r, ms));

// ============ fungsi murni (ada unit test) ============

/** H.264 (yuv420) wajib sisi genap — minimal 2 px. */
export function evenDim(n: number): number {
  const w = Math.round(n);
  return w < 2 ? 2 : w % 2 === 0 ? w : w - 1;
}

// ---- R89: konversi Annex-B → AVCC (murni — diuji tests/r89-videoedit.test.ts) ----

/** Pecah sampel Annex-B menjadi daftar NALU (start-code dibuang; nol ekstra
 *  tepat sebelum 00 00 01 diserap sebagai bagian kode start 4-byte — pola
 *  parser umum; byte nol di ujung NALU adalah trailing-zero yang diabaikan
 *  dekoder H.264, jadi serapan ini aman). Murni. */
export function splitAnnexbNalus(buf: Uint8Array): Uint8Array[] {
  const at: number[] = [];
  for (let i = 0; i + 2 < buf.length; i++) {
    if (buf[i] === 0 && buf[i + 1] === 0 && buf[i + 2] === 1) { at.push(i); i += 2; }
  }
  const out: Uint8Array[] = [];
  for (let k = 0; k < at.length; k++) {
    let cs = at[k]; // awal start-code (bisa jadi byte ke-4 dari kode 4-byte)
    if (cs > 0 && buf[cs - 1] === 0) cs--;
    const data = at[k] + 3; // byte pertama NALU (setelah 00 00 01)
    let end = k + 1 < at.length ? at[k + 1] : buf.length;
    if (k + 1 < at.length && end > 0 && buf[end - 1] === 0) end--; // nol depan kode berikut = bagian kode itu
    if (end > data) out.push(buf.subarray(data, end));
  }
  return out;
}

function nalusToAvcc(nalus: Uint8Array[]): Uint8Array {
  let len = 0;
  for (const n of nalus) len += 4 + n.length;
  const out = new Uint8Array(len);
  let p = 0;
  for (const n of nalus) {
    out[p++] = (n.length >>> 24) & 255;
    out[p++] = (n.length >>> 16) & 255;
    out[p++] = (n.length >>> 8) & 255;
    out[p++] = n.length & 255;
    out.set(n, p);
    p += n.length;
  }
  return out;
}

/** R89: satu sampel Annex-B → sampel AVCC (tiap NALU diberi prefiks panjang
 *  4-byte — cocok dgn lengthSizeMinusOne=3 di avcC). Murni. */
export function annexbSampleToAvcc(buf: Uint8Array): Uint8Array {
  return nalusToAvcc(splitAnnexbNalus(buf));
}

/** R89: rakit kotak avcC v1 (satu SPS + satu PPS). Murni. */
export function buildAvcC(sps: Uint8Array, pps: Uint8Array): Uint8Array {
  if (sps.length < 4) throw new Error('buildAvcC: SPS terlalu pendek.');
  if (pps.length < 1) throw new Error('buildAvcC: PPS kosong.');
  const out = new Uint8Array(11 + sps.length + pps.length);
  let p = 0;
  out[p++] = 1; // configurationVersion
  out[p++] = sps[1]; out[p++] = sps[2]; out[p++] = sps[3]; // profile / compat / level
  out[p++] = 0xff; // 0xFC | lengthSizeMinusOne = 3 (prefiks panjang 4 byte)
  out[p++] = 0xe1; // 0xE0 | jumlah SPS = 1
  out[p++] = (sps.length >>> 8) & 255; out[p++] = sps.length & 255;
  out.set(sps, p); p += sps.length;
  out[p++] = 1; // jumlah PPS
  out[p++] = (pps.length >>> 8) & 255; out[p++] = pps.length & 255;
  out.set(pps, p);
  return out;
}

/** R89: konversi batch sampel annexb → { avcC, sampel avcc }. SPS (tipe 7) &
 *  PPS (tipe 8) dicari di seluruh keyframe (enkoder annexb mengulangnya
 *  in-band). null bila tak pernah muncul — encoder tak sehat, ditolak jujur.
 *  Murni. */
export function avccFromAnnexbSamples(samples: readonly Uint8Array[]): { avcC: Uint8Array; samples: Uint8Array[] } | null {
  let sps: Uint8Array | null = null;
  let pps: Uint8Array | null = null;
  const out: Uint8Array[] = [];
  for (const sm of samples) {
    const nalus = splitAnnexbNalus(sm);
    for (const nu of nalus) {
      const t = nu.length ? nu[0] & 31 : 0;
      if (t === 7 && !sps && nu.length >= 4) sps = nu;
      else if (t === 8 && !pps && nu.length >= 1) pps = nu;
    }
    out.push(nalus.length ? nalusToAvcc(nalus) : new Uint8Array(0));
  }
  if (!sps || !pps) return null;
  return { avcC: buildAvcC(sps, pps), samples: out };
}

/** Geometri lengkap suntingan video (ruang: sumber → orientasi → lurus → pangkas → keluaran).
 *  crop di-jepit dulu ke kanvas lurus, lalu sisi terpanjang dibatasi MIN(pilihan user, cap ladder
 *  R40) — tak pernah memperbesar — lalu digenapkan. */
export interface EditGeometry { o: { w: number; h: number }; s: { w: number; h: number }; crop: EditRect; w: number; h: number }
export function editGeometry(srcW: number, srcH: number, plan: EditPlan, ladderMaxDim: number | null): EditGeometry {
  const o = orientedSize(srcW, srcH, plan.quarterTurns);
  const s = straightSize(o.w, o.h, plan.angleDeg);
  const crop = clampRect(plan.crop, { w: s.w, h: s.h });
  const caps = [plan.longest || 0, ladderMaxDim || 0].filter((x) => x > 0);
  const cap = caps.length ? Math.min(...caps) : 0;
  const d = resizeDims(crop.w, crop.h, cap);
  return { o, s, crop, w: evenDim(d.w), h: evenDim(d.h) };
}

/** Perkiraan ukuran hasil (byte): (bps video + 96k audio) × durasi / 8. */
export function estEditBytes(durationSec: number, vs: VideoSpec): number {
  return Math.round(((vs.bps + VIDEO_AUDIO_BPS) * Math.max(0, durationSec)) / 8);
}

/** Rencanakan suntingan: validasi durasi, hitung frame, perkiraan byte vs batas aman 78 MB. */
export type EditPlanCheck = { ok: true; frames: number; estBytes: number } | { ok: false; error: string };
export function planVideoEdit(durationSec: number, vs: VideoSpec): EditPlanCheck {
  if (!Number.isFinite(durationSec) || durationSec <= 0) return { ok: false, error: 'Durasi video tidak terbaca — tidak bisa menyunting.' };
  if (durationSec > MAX_EDIT_SEC) return { ok: false, error: `Video ${durationSec.toFixed(0)} detik lebih dari ${MAX_EDIT_SEC / 60} menit — terlalu panjang untuk disunting di perangkat. Pangkas dulu lewat fitur Potong video.` };
  const est = estEditBytes(durationSec, vs);
  if (est > VIDEO_REC_SAFE_BYTES) return { ok: false, error: `Perkiraan hasil ${(est / 1e6).toFixed(0)} MB melebihi batas aman ${Math.floor(VIDEO_REC_SAFE_BYTES / 1e6)} MB — persingkat lewat Potong video atau tunggu profil kompresi lebih hemat.` };
  return { ok: true, frames: Math.max(1, Math.ceil(durationSec * OUT_FPS)), estBytes: est };
}

/** Nama berkas hasil: dasar nama sumber + akhiran (default _sunting; R58 konversi
 *  pakai _mp4), unik anti-tabrak (case-insensitive). */
export function editorVideoFilename(srcFilename: string, taken: Iterable<string>, fallbackBase: string, suffix = '_sunting', ext: 'mp4' | 'webm' = 'mp4'): string {
  const raw = (srcFilename || '').replace(/\.[^./\\]+$/, '').trim();
  const base = sanitizeSegment(raw || fallbackBase, 60, 'video');
  const used = new Set([...taken].map((x) => x.toLowerCase()));
  for (let n = 1; n < 100000; n++) {
    const f = `${base}${suffix}${n > 1 ? n : ''}.${ext}`;
    if (!used.has(f.toLowerCase())) return f;
  }
  return `${base}${suffix}_${Date.now()}.${ext}`;
}

// ---- R58: perbaikan video iPhone — lencana format + konversi WebM->MP4 ----

/** R58: format wadah video dari mime/nama berkas. Murni. Dipakai lencana MP4/WebM
 *  (grid, tabel, Detail) — video WebM TIDAK BISA diputar di iPhone/iPad (Safari
 *  tanpa dukungan WebM); itu akar keluhan staf, kini ditandai jelas + bisa dikonversi. */
export type VideoFormat = 'mp4' | 'webm' | null;
export function videoFormatOf(mime: string | null | undefined, filename: string): VideoFormat {
  const m = (mime || '').trim().toLowerCase();
  if (m.startsWith('video/mp4')) return 'mp4';
  if (m.startsWith('video/webm')) return 'webm';
  const e = (filename || '').toLowerCase().match(/\.([a-z0-9]{2,5})$/)?.[1] ?? '';
  if (e === 'mp4' || e === 'm4v') return 'mp4';
  if (e === 'webm') return 'webm';
  return null;
}

/** R58: teks petunjuk untuk video WebM. Murni — dua keadaan jujur:
 *  perangkat ini bisa mengonversi (Chrome/Edge modern) atau tidak (iPhone,
 *  perangkat lama) — petunjuknya berbeda, keduanya tanpa janji berlebih. */
export function webmHint(fmt: VideoFormat, canConvert: boolean): string {
  if (fmt !== 'webm') return '';
  return canConvert
    ? 'Format WebM — tidak dapat diputar di iPhone/iPad. Ketuk ikon konversi (strip alat di bawah) untuk membuat salinan MP4 yang bisa diputar di semua perangkat.'
    : 'Format WebM — tidak dapat diputar di iPhone/iPad. Konversi ke MP4 hanya bisa dijalankan di Android/PC (Chrome/Edge) — video ini tetap aman tersimpan dan bisa diputar di perangkat tersebut.';
}

/** R58: konversi WebM -> MP4 = MENYUNTING TANPA PERUBAHAN (rencana identitas)
 *  lewat pipeline encodeVideoEdit yang SAMA: seek per frame -> H.264, suara
 *  didekode penuh lalu AAC, muxer MP4 minimal. Batas durasi/ukuran dijaga
 *  planVideoEdit DI DALAM encode (jujur, pesan error lokal). Perangkat harus
 *  bisa MEMUTAR WebM sumbernya — Safari/iPhone tidak (tombolnya pun tak
 *  muncul di sana); kualitas mengikuti ladder profil video workspace. */
export async function convertVideoToMp4(file: Blob, onProgress?: (pct: number, stage: string) => void): Promise<EditResult> {
  onProgress?.(0, 'membaca video');
  const meta = await loadVideoMeta(file);
  if (await h264EncodeSupported()) return encodeVideoEdit(file, initialPlan(meta.w, meta.h), onProgress);
  if (realtimeEngineSupported() && recorderMp4Supported()) {
    // R89: tetap MP4 lewat mesin realtime (proses ± selama durasi video)
    return encodeVideoEditRealtime(file, initialPlan(meta.w, meta.h), { onProgress });
  }
  throw new Error('Perangkat ini tidak bisa membuat MP4 — konversi tersedia di Chrome/Edge Android modern (atau perangkat dengan WebCodecs).');
}

/** Deteksi dukungan WebCodecs (sinkron, gerbang UI). Perangkat lama → panel disembunyikan. */
export function videoEditorSupported(): boolean {
  try {
    return typeof window !== 'undefined' && typeof VideoEncoder !== 'undefined' && typeof AudioEncoder !== 'undefined'
      && typeof VideoFrame !== 'undefined' && typeof AudioData !== 'undefined' && typeof OfflineAudioContext !== 'undefined';
  } catch { return false; }
}

/** R57: apakah perangkat ini benar-benar BISA menyandikan H.264 (async, di-cache
 *  per sesi). Alasan: sebagian perangkat punya API WebCodecs tapi hardware-nya
 *  menolak H.264 — dulu staf baru tahu setelah membuka editor dan membaca pesan
 *  error. Sekarang menunya langsung DISSEMBUNYIKAN di perangkat yang tidak mampu
 *  (permintaan staf: "fitur ini dinonaktifkan saja karena dipandang tidak
 *  berguna" — kecuali bila perangkatnya ternyata sanggup). Probe memakai kanvas
 *  kecil 640×360 — perangkat yang menolak resolusi ini tidak akan sanggup
 *  menyandikan video penuh.
 *  R89: 'annexb' ikut dicoba — banyak enkoder hardware Android HANYA
 *  menerima annexb (akar menu editor tak pernah muncul di lapangan). */
let h264Cache: Promise<boolean> | null = null;
export function h264EncodeSupported(): Promise<boolean> {
  if (!videoEditorSupported()) return Promise.resolve(false);
  if (!h264Cache) {
    h264Cache = (async () => {
      for (const codec of AVC_CANDIDATES) {
        for (const format of AVC_FORMATS) {
          try {
            const cfg: VideoEncoderConfig = { codec, width: 640, height: 360, bitrate: 800_000, framerate: 30, avc: { format } };
            const s = await VideoEncoder.isConfigSupported(cfg);
            if (s.supported) return true;
          } catch { /* coba kombinasi berikutnya */ }
        }
      }
      return false;
    })().catch(() => false);
  }
  return h264Cache;
}

// ---- R89: mesin REALTIME MediaRecorder — editor video tanpa WebCodecs ----

/** Kandidat mime perekam — MP4 didahulukan (bisa diputar di iPhone/iPad);
 *  bila perangkat tak sanggup, WebM (VP9 lalu VP8) — tetap jujur
 *  dilabeli (badge R58). Murni. */
export const REC_MIME_CANDIDATES: readonly string[] = [
  'video/mp4;codecs="avc1.42E01E,mp4a.40.2"',
  'video/mp4;codecs=avc1.42E01E,mp4a.40.2',
  'video/mp4',
  'video/webm;codecs=vp9,opus',
  'video/webm;codecs=vp8,opus',
  'video/webm',
];

/** Pilih mime perekam pertama yang didukung. Murni — pemeriksa
 *  disuntikkan supaya bisa diuji. */
export function pickRecorderMime(isSupported: (m: string) => boolean): string | null {
  for (const m of REC_MIME_CANDIDATES) {
    try { if (isSupported(m)) return m; } catch { /* kandidat berikut */ }
  }
  return null;
}

/** Apakah perangkat ini bisa membuat MP4 lewat MediaRecorder (gerbang
 *  tombol Konversi WebM→MP4 di perangkat tanpa WebCodecs). */
export function recorderMp4Supported(): boolean {
  try {
    if (typeof MediaRecorder === 'undefined') return false;
    return REC_MIME_CANDIDATES.some((m) => m.startsWith('video/mp4') && MediaRecorder.isTypeSupported(m));
  } catch { return false; }
}

/** Normalisasi mime hasil → wadah bersih (dibaca lencana format R58). Murni. */
export function containerMime(mime: string): 'video/mp4' | 'video/webm' {
  return /webm/i.test(mime || '') ? 'video/webm' : 'video/mp4';
}

/** Ekstensi berkas hasil dari mime wadah. Murni. */
export function containerExt(mime: string): 'mp4' | 'webm' {
  return containerMime(mime) === 'video/webm' ? 'webm' : 'mp4';
}

/** Gerbang sinkron mesin realtime: MediaRecorder + canvas.captureStream +
 *  minimal satu mime hidup. Jalan di Chrome/Edge/WebView modern — termasuk
 *  perangkat TANPA WebCodecs. */
export function realtimeEngineSupported(): boolean {
  try {
    if (typeof window === 'undefined' || typeof MediaRecorder === 'undefined' || typeof HTMLCanvasElement === 'undefined') return false;
    if (typeof HTMLCanvasElement.prototype.captureStream !== 'function') return false;
    return pickRecorderMime((m) => MediaRecorder.isTypeSupported(m)) != null;
  } catch { return false; }
}

// ============ muxer MP4 minimal (murni — diparse ulang di unit test) ============
// Satu chunk per trek; timescale video 90000 (delta = 90000/fps), audio = sampleRate
// (delta 1024 per frame AAC). stco dua-laluan: moov dibangun dengan offset 0 untuk
// diukur, lalu dibangun ulang dengan offset sesungguhnya (stco tetap 4 byte — panjang
// moov stabil, deterministik).

class BW {
  private parts: Uint8Array[] = [];
  private len = 0;
  get length(): number { return this.len; }
  u8(...v: number[]): this { return this.raw(new Uint8Array(v)); }
  u16(...v: number[]): this {
    const o = new Uint8Array(v.length * 2);
    v.forEach((x, i) => { o[i * 2] = (x >>> 8) & 255; o[i * 2 + 1] = x & 255; });
    return this.raw(o);
  }
  u24(...v: number[]): this {
    const out: number[] = [];
    for (const x of v) out.push((x >>> 16) & 255, (x >>> 8) & 255, x & 255);
    return this.raw(new Uint8Array(out));
  }
  u32(...v: number[]): this {
    const out: number[] = [];
    for (const x of v) out.push((x >>> 24) & 255, (x >>> 16) & 255, (x >>> 8) & 255, x & 255);
    return this.raw(new Uint8Array(out));
  }
  str(s: string): this { return this.raw(new Uint8Array(Array.from(s, (c) => c.charCodeAt(0)))); }
  raw(b: Uint8Array): this { this.parts.push(b); this.len += b.length; return this; }
  cat(b: BW): this { for (const p of b.parts) this.raw(p); return this; }
  u8out(): Uint8Array {
    const o = new Uint8Array(this.len);
    let at = 0;
    for (const p of this.parts) { o.set(p, at); at += p.length; }
    return o;
  }
}
const box = (name: string, ...payload: (BW | Uint8Array)[]): BW => {
  const body = new BW();
  for (const p of payload) p instanceof Uint8Array ? body.raw(p) : body.cat(p);
  return new BW().u32(8 + body.length).str(name).cat(body);
};
const fullBox = (name: string, version: number, flags: number, ...payload: (BW | Uint8Array)[]): BW =>
  box(name, new BW().u8(version, (flags >>> 16) & 255, (flags >>> 8) & 255, flags & 255), ...payload);
const MATRIX = (): BW => new BW().u32(0x00010000, 0, 0, 0, 0x00010000, 0, 0, 0, 0x40000000);
const LANG_UND = 0x55c4; // 'und'

function ftypBox(): BW { return box('ftyp', new BW().str('isom').u32(0).str('isom').str('iso2').str('avc1').str('mp41')); }
function mvhdBox(durMs: number, nextTrack: number): BW {
  return fullBox('mvhd', 0, 0, new BW().u32(0, 0).u32(1000).u32(Math.max(0, Math.round(durMs)))
    .u32(0x00010000).u16(0x0100).u16(0).u32(0, 0).cat(MATRIX()).u32(0, 0, 0, 0, 0, 0).u32(nextTrack));
}
function sttsBox(count: number, delta: number): BW { return fullBox('stts', 0, 0, new BW().u32(1).u32(count).u32(delta)); }
function stscBox(count: number): BW { return fullBox('stsc', 0, 0, new BW().u32(1).u32(1).u32(count).u32(1)); }
function stszBox(sizes: number[]): BW { return fullBox('stsz', 0, 0, new BW().u32(0).u32(sizes.length).u32(...sizes)); }
function stcoBox(offset: number): BW { return fullBox('stco', 0, 0, new BW().u32(1).u32(offset)); }
function stssBox(keys: number[]): BW { return fullBox('stss', 0, 0, new BW().u32(keys.length).u32(...keys)); }
function drefBox(): BW { return fullBox('dref', 0, 0, new BW().u32(1).cat(box('url ', new BW().u8(0, 0, 0, 1)))); }

/** Deskriptor MPEG-4 (panjang selalu < 128 di sini — bentuk pendek 1 byte). */
function descr(tag: number, payload: BW | Uint8Array): BW {
  const body = payload instanceof Uint8Array ? new BW().raw(payload) : payload;
  return new BW().u8(tag).u8(body.length).cat(body);
}
/** esds untuk AAC-LC: objectTypeIndication 0x40, streamType audio, ASC dari encoder.
 *  DecoderSpecificInfo HARUS di DALAM DecoderConfigDescriptor (bukan sejajar). */
function esdsBox(asc: Uint8Array, bps: number): BW {
  const dcd = descr(0x04, new BW().u8(0x40).u8(0x15).u24(6144).u32(bps).u32(bps).cat(descr(0x05, asc)));
  const es = descr(0x03, new BW().u16(0).u8(0).cat(dcd).cat(descr(0x06, new Uint8Array([0x02]))));
  return fullBox('esds', 0, 0, es);
}

export interface MuxVideoSample { data: Uint8Array; key?: boolean }
export interface MuxAudio { sampleRate: number; channels: number; asc: Uint8Array; frames: Uint8Array[] }
export interface MuxMp4Args {
  width: number; height: number; fps: number;
  video: MuxVideoSample[]; avcC: Uint8Array;
  audio?: MuxAudio | null;
}
export interface MuxParts { head: Uint8Array; video: Uint8Array[]; audio: Uint8Array[] }

/** Rakit MP4 (H.264 AVCC + AAC-LC). Murni; unit test mem-parse ulang seluruh kotak. */
export function muxMp4(a: MuxMp4Args): MuxParts {
  if (!a.video.length) throw new Error('muxMp4: tidak ada sampel video.');
  if (!(a.fps > 0)) throw new Error('muxMp4: fps tidak valid.');
  const N = a.video.length;
  const delta = Math.round(90000 / a.fps);
  const keys: number[] = [];
  a.video.forEach((s, i) => { if (s.key) keys.push(i + 1); });
  const sizes = a.video.map((s) => s.data.length);
  const videoBytes = sizes.reduce((x, y) => x + y, 0);
  const aFrames = a.audio ? a.audio.frames : [];
  const audioBytes = aFrames.reduce((x, b) => x + b.length, 0);

  const avc1 = box('avc1', new BW().u8(0, 0, 0, 0, 0, 0).u16(1)          // reserved[6] + data_ref_index
    .u16(0).u16(0).u32(0, 0, 0)                                   // pre_defined/reserved
    .u16(a.width).u16(a.height)                                   // dimensi keluaran
    .u32(0x00480000).u32(0x00480000).u32(0)                       // 72 dpi + reserved
    .u16(1).u8(...new Array(32).fill(0))                          // frame_count + compressorname kosong
    .u16(0x0018).u16(0xffff),                                     // depth 24 + pre_defined -1
    box('avcC', a.avcC));                                         // avcC = KOTAK, bukan byte mentah
  const videoTrak = (offset: number, durMs: number): BW => {
    // stbl dibangun DI DALAM builder: stcoBox(offset) harus bernilai offset sungguhan
    const vstbl = box('stbl', fullBox('stsd', 0, 0, new BW().u32(1).cat(avc1)),
      sttsBox(N, delta),
      ...(keys.length && keys.length < N ? [stssBox(keys)] : []),
      stscBox(N), stszBox(sizes), stcoBox(offset));
    return box('trak',
      fullBox('tkhd', 0, 7, new BW().u32(0, 0).u32(1).u32(0).u32(Math.max(1, Math.round(durMs)))
        .u32(0, 0).u16(0).u16(0).u16(0).u16(0).cat(MATRIX())
        .u32(a.width << 16).u32(a.height << 16)),
      box('mdia',
        fullBox('mdhd', 0, 0, new BW().u32(0, 0).u32(90000).u32(N * delta).u16(LANG_UND).u16(0)),
        fullBox('hdlr', 0, 0, new BW().u32(0).str('vide').u32(0, 0, 0).str('VideoHandler').u8(0)),
        box('minf', fullBox('vmhd', 0, 1, new BW().u16(0).u16(0, 0, 0, 0)), drefBox(), vstbl)));
  };

  let audioTrak: ((offset: number, durMs: number) => BW) | null = null;
  if (a.audio && aFrames.length) {
    const au = a.audio;
    const mp4a = box('mp4a', new BW().u8(0, 0, 0, 0, 0, 0).u16(1)  // reserved[6] + data_ref_index
      .u32(0, 0)                                                   // reserved[8]
      .u16(au.channels).u16(16).u16(0).u16(0)                      // channel, samplesize, pre_defined, reserved
      .u32(Math.min(0xffff, au.sampleRate) << 16),                 // samplerate 16.16
      esdsBox(au.asc, VIDEO_AUDIO_BPS));
    const A = aFrames.length * 1024;
    audioTrak = (offset: number, durMs: number): BW => {
      const astbl = box('stbl', fullBox('stsd', 0, 0, new BW().u32(1).cat(mp4a)),
        sttsBox(aFrames.length, 1024), stscBox(aFrames.length),
        stszBox(aFrames.map((b) => b.length)), stcoBox(offset));
      return box('trak',
        fullBox('tkhd', 0, 7, new BW().u32(0, 0).u32(2).u32(0).u32(Math.max(1, Math.round(durMs)))
          .u32(0, 0).u16(0).u16(0).u16(0x0100).u16(0).cat(MATRIX()).u32(0).u32(0)),
        box('mdia',
          fullBox('mdhd', 0, 0, new BW().u32(0, 0).u32(au.sampleRate).u32(A).u16(LANG_UND).u16(0)),
          fullBox('hdlr', 0, 0, new BW().u32(0).str('soun').u32(0, 0, 0).str('SoundHandler').u8(0)),
          box('minf', fullBox('smhd', 0, 0, new BW().u16(0).u16(0)), drefBox(), astbl)));
    };
  }

  const vDurMs = (N * delta) / 90;                                 // 90000 → ms
  const aDurMs = audioTrak && a.audio ? (aFrames.length * 1024 * 1000) / a.audio.sampleRate : 0;
  const durMs = Math.max(vDurMs, aDurMs);
  const build = (vOff: number, aOff: number): BW => {
    const body = new BW().cat(mvhdBox(durMs, audioTrak ? 3 : 2));
    body.cat(videoTrak(vOff, durMs));
    if (audioTrak) body.cat(audioTrak(aOff, durMs));
    return box('moov', body); // WAJIB dibungkus: offset mdat dihitung dari panjang moov utuh
  };
  const ftyp = ftypBox();
  const m0 = build(0, 0);                                          // laluan 1: ukur
  const vOff = ftyp.length + m0.length + 8;
  const aOff = vOff + videoBytes;
  const moov = build(vOff, aOff);                                  // laluan 2: offset sesungguhnya
  const head = new BW().cat(ftyp).cat(moov).u32(8 + videoBytes + audioBytes).str('mdat');
  return { head: head.u8out(), video: a.video.map((s) => s.data), audio: aFrames };
}
export const muxToBlob = (r: MuxParts): Blob => new Blob([r.head, ...r.video, ...r.audio] as unknown as BlobPart[], { type: 'video/mp4' });

// ============ DOM: proses inti ============

export interface VideoMeta { w: number; h: number; duration: number }

function waitEvent(el: HTMLMediaElement, ev: string, timeoutMs: number): Promise<void> {
  return new Promise((res) => {
    let done = false;
    const fin = () => { if (done) return; done = true; el.removeEventListener(ev, fin); clearTimeout(to); res(); };
    const to = setTimeout(fin, timeoutMs);
    el.addEventListener(ev, fin);
  });
}

/** Baca metadata video (dimensi + durasi; trik seek jauh utk WebM "Infinity" ala R19). */
export async function loadVideoMeta(file: Blob): Promise<VideoMeta> {
  const url = URL.createObjectURL(file);
  try {
    const v = document.createElement('video');
    v.muted = true; v.playsInline = true; v.preload = 'auto'; v.src = url;
    const loaded = await new Promise<boolean>((res) => {
      const to = setTimeout(() => res(false), 30_000);
      v.onloadeddata = () => { clearTimeout(to); res(true); };
      v.onerror = () => { clearTimeout(to); res(false); };
    });
    if (!loaded || !v.videoWidth || !v.videoHeight) throw new Error('Video tidak dapat dibaca browser ini.');
    if (!Number.isFinite(v.duration)) {
      const before = v.currentTime;
      v.currentTime = 1e7;
      await waitEvent(v, 'durationchange', 3000);
      v.currentTime = before;
      await waitEvent(v, 'seeked', 1500);
    }
    if (!Number.isFinite(v.duration) || v.duration <= 0) throw new Error('Durasi video tidak terbaca.');
    return { w: v.videoWidth, h: v.videoHeight, duration: v.duration };
  } finally { URL.revokeObjectURL(url); }
}

export interface EncoderSupport { ok: boolean; codec: string; avcFormat: 'avc' | 'annexb'; error: string }

/** Cek codec H.264 yang didukung encoder ini (async, gerbang di dalam modal).
 *  R89: dua format bitstream dicoba — 'avc' (AVCC + description avcC) lalu
 *  'annexb' (start-code; dikonversi murni ke AVCC saat mux — banyak enkoder
 *  hardware Android HANYA menerima annexb). */
export async function checkEncoderSupport(w: number, h: number, bitrate: number): Promise<EncoderSupport> {
  if (!videoEditorSupported()) return { ok: false, codec: '', avcFormat: 'avc', error: 'Perangkat ini belum mendukung WebCodecs — mesin realtime akan dipakai bila tersedia.' };
  for (const codec of AVC_CANDIDATES) {
    for (const format of AVC_FORMATS) {
      try {
        const cfg: VideoEncoderConfig = { codec, width: evenDim(w), height: evenDim(h), bitrate, framerate: OUT_FPS, avc: { format } };
        const s = await VideoEncoder.isConfigSupported(cfg);
        if (s.supported) return { ok: true, codec, avcFormat: format, error: '' };
      } catch { /* kombinasi berikut */ }
    }
  }
  return { ok: false, codec: '', avcFormat: 'avc', error: 'Perangkat ini tidak bisa menyandikan video H.264 (WebCodecs) — mesin realtime akan dipakai bila tersedia.' };
}

function copyChunk(chunk: EncodedVideoChunk | EncodedAudioChunk): Uint8Array {
  const u = new Uint8Array(chunk.byteLength);
  chunk.copyTo(u);
  return u;
}
/** Salin deskripsi decoder (avcC/ASC) dari encoder — selalu ArrayBuffer saat runtime. */
function descBytes(d: AllowSharedBufferSource): Uint8Array {
  return new Uint8Array((d as ArrayBuffer).slice(0));
}

export interface EditResult { blob: Blob; w: number; h: number; audioKept: boolean; frames: number; codec: string; mime: string; engine: 'webcodecs' | 'realtime' }

/** Sanding seluruh video dengan rencana suntingan. JUJUR:
 *  - frame dibaca satu per satu lewat seek (presisi frame, tak butuh layar menyala,
 *    tapi total waktu ± beberapa menit utk video panjang — progres per frame);
 *  - kualitas mengikuti ladder profil video R40 (bps + cap resolusi);
 *  - suara ikut bila decoder/encoder AAC tersedia — kalau tidak, hasil tanpa suara. */
export async function encodeVideoEdit(file: Blob, plan: EditPlan, onProgress?: (pct: number, stage: string) => void, signal?: AbortSignal): Promise<EditResult> {
  onProgress?.(0, 'membaca video');
  const vs = videoSpec();
  const meta = await loadVideoMeta(file);
  const check = planVideoEdit(meta.duration, vs);
  if (!check.ok) throw new Error(check.error);
  const g = editGeometry(meta.w, meta.h, plan, vs.maxDim);
  const sup = await checkEncoderSupport(g.w, g.h, vs.bps);
  if (!sup.ok) throw new Error(sup.error);
  const N = check.frames;

  // ---- suara: dekode penuh (resample 48 kHz) lalu sandi AAC 96 kbps ----
  onProgress?.(2, 'menyandi suara');
  let audio: MuxAudio | null = null;
  let audioKept = false;
  if (typeof AudioEncoder !== 'undefined') {
    try {
      const ac = new OfflineAudioContext(1, 1, 48000);
      const buf = await ac.decodeAudioData(await file.arrayBuffer());
      const ch = Math.min(2, buf.numberOfChannels);
      const acfg: AudioEncoderConfig = { codec: 'mp4a.40.2', sampleRate: buf.sampleRate, numberOfChannels: ch, bitrate: VIDEO_AUDIO_BPS };
      const asup = await AudioEncoder.isConfigSupported(acfg);
      if (asup.supported) {
        const aframes: Uint8Array[] = [];
        let asc: Uint8Array | null = null;
        let aerr = false;
        const aenc = new AudioEncoder({
          output: (chunk, m) => { aframes.push(copyChunk(chunk)); if (!asc && m?.decoderConfig?.description) asc = descBytes(m.decoderConfig.description); },
          error: () => { aerr = true; },
        });
        aenc.configure(acfg);
        const STEP = 4096;
        const chData: Float32Array[] = [];
        for (let c = 0; c < ch; c++) chData.push(buf.getChannelData(c));
        for (let off = 0; off < buf.length && !aerr; off += STEP) {
          if (signal?.aborted) throw new Error('Dibatalkan.');
          const n = Math.min(STEP, buf.length - off);
          const data = new Float32Array(n * ch);
          for (let c = 0; c < ch; c++) data.set(chData[c].subarray(off, off + n), c * n);
          const ad = new AudioData({ format: 'f32-planar', sampleRate: buf.sampleRate, numberOfFrames: n, numberOfChannels: ch, timestamp: Math.round((off / buf.sampleRate) * 1e6), data });
          aenc.encode(ad);
          ad.close();
          while (aenc.encodeQueueSize > 16) await sleep(3);
        }
        await aenc.flush();
        aenc.close();
        if (!aerr && aframes.length && asc) { audio = { sampleRate: buf.sampleRate, channels: ch, asc, frames: aframes }; audioKept = true; }
      }
    } catch { audio = null; audioKept = false; } // tanpa suara — jujur, bukan fatal
  }

  // ---- video: seek per frame → kanvas (komposisi IDENTIK pratinjau) → H.264 ----
  onProgress?.(6, 'menyandi video');
  const url = URL.createObjectURL(file);
  try {
    const video = document.createElement('video');
    video.muted = true; video.playsInline = true; video.preload = 'auto'; video.src = url;
    await new Promise<void>((res, rej) => {
      const to = setTimeout(() => rej(new Error('Video terlalu lama dibaca')), 30_000);
      video.onloadeddata = () => { clearTimeout(to); res(); };
      video.onerror = () => { clearTimeout(to); rej(new Error('Video tidak dapat dibaca browser ini')); };
    });
    const canvas = document.createElement('canvas');
    canvas.width = g.w; canvas.height = g.h;
    const ctx = canvas.getContext('2d', { alpha: false })!;
    const kOut = g.w / g.crop.w;
    const vsamples: MuxVideoSample[] = [];
    let avcC: Uint8Array | null = null;
    let encErr: Error | null = null;
    const enc = new VideoEncoder({
      output: (chunk, m) => {
        vsamples.push({ data: copyChunk(chunk), key: chunk.type === 'key' });
        if (!avcC && m?.decoderConfig?.description) avcC = descBytes(m.decoderConfig.description);
      },
      error: (e) => { encErr = e instanceof Error ? e : new Error(String(e)); },
    });
    enc.configure({ codec: sup.codec, width: g.w, height: g.h, bitrate: vs.bps, framerate: OUT_FPS, avc: { format: sup.avcFormat } } as VideoEncoderConfig);
    const KEY_INT = OUT_FPS * 2; // keyframe tiap ±2 detik (seek pemutar tetap ringan)
    for (let k = 0; k < N; k++) {
      if (signal?.aborted) { try { enc.close(); } catch { /* sudah tertutup */ } throw new Error('Dibatalkan.'); }
      if (encErr) break;
      video.currentTime = Math.min(k / OUT_FPS, Math.max(0, meta.duration - 0.001));
      await waitEvent(video, 'seeked', 2500);
      if (encErr) break;
      ctx.setTransform(1, 0, 0, 1, 0, 0);
      ctx.fillStyle = '#000';
      ctx.fillRect(0, 0, g.w, g.h);
      // komposisi IDENTIK pratinjau editor (T(-pangkas)·S(k)·T(pusat)·R(lurus)·R(90)·S(balik))
      ctx.setTransform(kOut, 0, 0, kOut, -g.crop.x * kOut, -g.crop.y * kOut);
      ctx.translate(g.s.w / 2, g.s.h / 2);
      if (plan.angleDeg) ctx.rotate(rad(plan.angleDeg));
      if (plan.quarterTurns) ctx.rotate(rad(plan.quarterTurns * 90));
      ctx.scale(plan.flipH ? -1 : 1, plan.flipV ? -1 : 1);
      ctx.filter = enhanceFilter(plan.enhance);
      ctx.drawImage(video, -meta.w / 2, -meta.h / 2);
      ctx.filter = 'none';
      const frame = new VideoFrame(canvas, { timestamp: Math.round((k * 1e6) / OUT_FPS), duration: Math.round(1e6 / OUT_FPS) });
      enc.encode(frame, { keyFrame: k % KEY_INT === 0 });
      frame.close();
      while (enc.encodeQueueSize > 8) await sleep(4);
      onProgress?.(6 + Math.round((k / N) * 88), 'menyandi video');
    }
    const vErr = encErr as Error | null; // asersi: penugasan lewat closure tak terlacak control-flow TS
    if (vErr) throw new Error('Penyandian video gagal: ' + vErr.message);
    await enc.flush();
    enc.close();
    if (!vsamples.length) throw new Error('Hasil penyandian kosong.');
    let muxSamples: MuxVideoSample[] = vsamples;
    if (sup.avcFormat === 'annexb') {
      // R89: sampel annexb dikonversi murni ke AVCC (avcC dari SPS/PPS in-band)
      const conv = avccFromAnnexbSamples(vsamples.map((x) => x.data));
      if (!conv) throw new Error('Penyandi annexb tidak mengirim SPS/PPS — MP4 tidak bisa dirakit.');
      muxSamples = conv.samples.map((data, i) => ({ data, key: vsamples[i].key }));
      avcC = conv.avcC;
    }
    if (!avcC) throw new Error('Hasil penyandian kosong.');

    onProgress?.(96, 'menulis berkas');
    const blob = muxToBlob(muxMp4({ width: g.w, height: g.h, fps: OUT_FPS, video: muxSamples, avcC, audio }));
    if (!blob.size) throw new Error('Hasil suntingan kosong.');
    onProgress?.(100, 'selesai');
    return { blob, w: g.w, h: g.h, audioKept, frames: N, codec: sup.codec, mime: 'video/mp4', engine: 'webcodecs' };
  } finally {
    URL.revokeObjectURL(url);
  }
}


/** R89: sanding suntingan lewat MESIN REALTIME (MediaRecorder) — untuk
 *  perangkat TANPA WebCodecs/H.264. Video diputar 1× sementara tiap frame
 *  digambar ke kanvas dengan komposisi IDENTIK encodeVideoEdit (dan
 *  pratinjau editor), lalu direkam bersama suaranya (MediaElementSource →
 *  MediaStreamDestination — graph TIDAK disambung ke speaker, jadi tak
 *  terdengar keras). JUJUR:
 *  - proses berjalan ± selama durasi video (30 dtk ≈ 30 dtk) — layar
 *    harus tetap menyala & tab tetap terbuka;
 *  - hasil MP4 bila perangkat sanggup (Chrome/WebView modern), WebM bila
 *    tidak — dilabeli jujur (badge R58);
 *  - signal.abort() membatalkan: perekaman dihentikan & hasil dibuang. */
export async function encodeVideoEditRealtime(file: Blob, plan: EditPlan, opts: { onProgress?: (pct: number, stage: string) => void; signal?: AbortSignal } = {}): Promise<EditResult> {
  const { onProgress, signal } = opts;
  onProgress?.(0, 'membaca video');
  const vs = videoSpec();
  const meta = await loadVideoMeta(file);
  const check = planVideoEdit(meta.duration, vs);
  if (!check.ok) throw new Error(check.error);
  const g = editGeometry(meta.w, meta.h, plan, vs.maxDim);
  const mime = pickRecorderMime((m) => MediaRecorder.isTypeSupported(m));
  if (!mime) throw new Error('Peramban ini tidak bisa merekam video (MediaRecorder) — sunting tidak tersedia.');

  const url = URL.createObjectURL(file);
  let video: HTMLVideoElement | null = null;
  let ac: AudioContext | null = null;
  const tracks: MediaStreamTrack[] = [];
  try {
    video = document.createElement('video');
    video.playsInline = true; video.preload = 'auto'; video.src = url;
    await new Promise<void>((res, rej) => {
      const to = setTimeout(() => rej(new Error('Video terlalu lama dibaca')), 30_000);
      video!.onloadeddata = () => { clearTimeout(to); res(); };
      video!.onerror = () => { clearTimeout(to); rej(new Error('Video tidak dapat dibaca browser ini')); };
    });
    if (video.currentTime > 0.05) { // seek ke awal hanya bila perlu (hemat waktu)
      video.currentTime = 0;
      await waitEvent(video, 'seeked', 2500);
    }

    const canvas = document.createElement('canvas');
    canvas.width = g.w; canvas.height = g.h;
    const ctx = canvas.getContext('2d', { alpha: false })!;
    const stream = canvas.captureStream(OUT_FPS);
    tracks.push(...stream.getTracks());

    // suara: graph AudioContext TANPA sambungan ke speaker (tak terdengar)
    let audioKept = false;
    try {
      ac = new AudioContext();
      const src = ac.createMediaElementSource(video);
      const dest = ac.createMediaStreamDestination();
      src.connect(dest);
      const at0 = dest.stream.getAudioTracks()[0];
      if (at0) { tracks.push(at0); stream.addTrack(at0); }
      await ac.resume();
      audioKept = !!at0;
    } catch { video.muted = true; audioKept = false; }

    const rec = new MediaRecorder(stream, { mimeType: mime, videoBitsPerSecond: vs.bps, audioBitsPerSecond: VIDEO_AUDIO_BPS });
    const chunks: Blob[] = [];
    rec.ondataavailable = (e) => { if (e.data && e.data.size) chunks.push(e.data); };
    const stopped = new Promise<void>((res, rej) => { rec.onstop = () => res(); rec.onerror = () => rej(new Error('Perekaman gagal — coba lagi.')); });
    stopped.catch(() => undefined); // cegah unhandled-rejection di jalur batal (await tetap melempar)

    // komposisi IDENTIK encodeVideoEdit: T(-pangkas)·S(k)·T(pusat)·R(lurus)·R(90)·S(balik)
    const draw = () => {
      ctx.setTransform(1, 0, 0, 1, 0, 0);
      ctx.fillStyle = '#000';
      ctx.fillRect(0, 0, g.w, g.h);
      const kOut = g.w / g.crop.w;
      ctx.setTransform(kOut, 0, 0, kOut, -g.crop.x * kOut, -g.crop.y * kOut);
      ctx.translate(g.s.w / 2, g.s.h / 2);
      if (plan.angleDeg) ctx.rotate(rad(plan.angleDeg));
      if (plan.quarterTurns) ctx.rotate(rad(plan.quarterTurns * 90));
      ctx.scale(plan.flipH ? -1 : 1, plan.flipV ? -1 : 1);
      ctx.filter = enhanceFilter(plan.enhance);
      ctx.drawImage(video!, -meta.w / 2, -meta.h / 2);
      ctx.filter = 'none';
    };

    const ended = new Promise<void>((res) => { video!.onended = () => res(); });
    const watchdog = signal ? new Promise<never>((_, rej) => {
      const iv = setInterval(() => { if (signal.aborted) { clearInterval(iv); rej(new Error('Dibatalkan.')); } }, 150);
      ended.then(() => clearInterval(iv)).catch(() => clearInterval(iv));
    }) : null;

    draw(); // frame pertama siap sebelum perekam menyala
    rec.start(500);
    await video.play();

    let done = false;
    const step = () => {
      if (done) return;
      draw();
      onProgress?.(Math.min(99, 2 + Math.round((video!.currentTime / Math.max(0.01, meta.duration)) * 96)), 'menyandi (realtime)');
      if (video!.ended || video!.currentTime >= meta.duration - 0.04) { done = true; return; }
      const rvfc = (video as HTMLVideoElement & { requestVideoFrameCallback?: (cb: () => void) => number }).requestVideoFrameCallback;
      if (typeof rvfc === 'function') rvfc.call(video, step);
      else requestAnimationFrame(step);
    };
    step();

    await (watchdog ? Promise.race([ended, watchdog]) : ended);
    done = true;
    await sleep(160); // bilas frame akhir ke perekam
    if (signal?.aborted) throw new Error('Dibatalkan.');
    try { rec.stop(); } catch { /* sudah berhenti */ }
    await stopped;
    if (!chunks.length) throw new Error('Hasil perekaman kosong.');

    onProgress?.(99, 'menulis berkas');
    const outMime = containerMime(mime);
    const blob = new Blob(chunks, { type: outMime });
    if (!blob.size) throw new Error('Hasil suntingan kosong.');
    onProgress?.(100, 'selesai');
    return { blob, w: g.w, h: g.h, audioKept, frames: Math.max(1, Math.round(meta.duration * OUT_FPS)), codec: mime, mime: outMime, engine: 'realtime' };
  } finally {
    try { video?.pause(); } catch { /* */ }
    try { ac?.close(); } catch { /* */ }
    for (const t of tracks) { try { t.stop(); } catch { /* */ } }
    URL.revokeObjectURL(url);
  }
}

/** Simpan hasil suntingan sebagai video BARU (meniru jalur R19 saveTrimmedVideo).
 *  R58: suffix nama bisa dipilih — '_sunting' (editor) / '_mp4' (konversi). */
export async function saveEditedVideo(src: PhotoRec, out: Blob, suffix = '_sunting', mime?: string): Promise<PhotoRec> {
  if (out.size > MAX_VIDEO_BYTES) {
    throw new Error(`Hasil suntingan ${(out.size / 1e6).toFixed(1)} MB melebihi batas video ${Math.floor(MAX_VIDEO_BYTES / 1e6)} MB. Pilih ukuran hasil lebih kecil lalu coba lagi.`);
  }
  const id = crypto.randomUUID();
  const loc = await putBlob(id, out);
  const taken = (await listPhotos(src.accountId)).map((p) => p.filename);
  const fallback = sanitizeSegment(src.childName || src.activityName || 'Dokumentasi', 40);
  const outMime = containerMime(mime || out.type || 'video/mp4');
  const filename = editorVideoFilename(src.filename, taken, fallback, suffix, containerExt(outMime));
  const rec: PhotoRec = {
    id, accountId: src.accountId, kind: 'video',
    childName: src.childName, className: src.className, activityName: src.activityName, note: src.note ?? '',
    capturedAt: src.capturedAt, savedAt: Date.now(),
    mime: outMime, size: out.size, filename,
    deviceId: src.deviceId, deviceLabel: src.deviceLabel,
    state: 'ready_to_upload', loc, attempts: 0, nextRetryAt: 0,
  };
  try { await putPhoto(rec); } catch (e) { await deleteBlob(id, loc); throw e; }
  const poster = await firstFrameBlob(out);
  if (poster) await putThumb(id, poster).catch(() => {});
  kick();
  return rec;
}
