// R116 — PULIHAN EDITOR MOBILE ALA CAPCUT (keputusan pengguna 2026-12-09):
// R112 memensiunkan Studio video karena OpenReel (/editor/) menggantikannya,
// tapi OpenReel dioptimalkan layar lebar — di HP tampilannya rusak (R115
// menggerbangnya PC-saja). Maka HP memakai Studio BUILT-IN ini kembali.
// Berkas ini dipulihkan APA ADANYA dari kondisi final R109 (R111 tidak
// menyentuhnya) — mesin & kontrak timeline JSON v1 tak berubah.
// R109 — DISPATCHER RENDER STUDIO VIDEO: "satu timeline, dua tempat render".
//   target 'client' → render di HP (mesin realtime universal, AKTIF hari ini),
//   target 'server' → masuk ANTREAN render (fase 2: node sekolah menarik job
//                     lewat koneksi keluar; jalan & kontrak sudah disiapkan).
// Inilah jembatan fase 1 → fase 2: format timeline SAMA, cukup ganti target.
import { renderVeditClient, saveVeditRender } from './vedit-client';
import { api, type VeditJobInfo, type VeditNodeInfo } from './api';
import { getBlob } from './blobstore';
import { downloadFull } from './photos';
import {
  validateVeditTimeline, veditJobPayload, type VeditTimeline,
} from '../../shared/vedit';
import type { PhotoRec } from './types';

export type VeditTarget = 'client' | 'server';

/** Muat blob media sumber — lokal dulu, tersinkron diunduh cloud (pola R39/R41). */
export async function loadMediaBlob(p: PhotoRec): Promise<Blob | null> {
  let b = await getBlob(p.id, p.loc).catch(() => null);
  if (!b) b = await downloadFull(p).catch(() => null);
  return b;
}

/** FASE 1 — render DI PERANGKAT staff (HP). Langsung jadi, offline pun bisa.
 *  R117: preset ekspor (outMaxDim/outBps — port "quality presets" OpenReel)
 *  diteruskan apa adanya ke mesin; absen = ikut spek kompresi workspace.
 *  R120: rasio hasil (outRatio '1:1'/'9:16' — port "canvas format" OpenReel)
 *  juga diteruskan; absen = aspek sumber. */
export async function renderVeditOnDevice(
  src: PhotoRec, file: Blob, tl: VeditTimeline,
  opts: { musicBlob?: Blob | null; onProgress?: (pct: number, stage: string) => void; signal?: AbortSignal; outMaxDim?: number | null; outBps?: number | null; outRatio?: '1:1' | '9:16' | null; outBg?: string | null } = {},
): Promise<PhotoRec> {
  const r = await renderVeditClient(file, tl, opts); // R122: outBg (latar hasil — port "background" OpenReel) ikut diteruskan
  return saveVeditRender(src, r);
}

/** FASE 2 (jalan disiapkan) — masukkan timeline ke ANTREAN render server.
 *  Job MENUNGGGU di antrean sampai node sekolah hidup & menariknya — jujur
 *  ditampilkan begitu di UI Studio. Video asli tidak diubah; hasil nanti
 *  disimpan node sebagai media baru lewat alur unggah yang sama. */
export async function enqueueVeditRender(src: PhotoRec, tl: VeditTimeline): Promise<VeditJobInfo> {
  const check = validateVeditTimeline(tl, null);
  if (!check.ok) throw new Error(check.error);
  const r = await api.veditJob(veditJobPayload({ ...tl, srcPhotoId: src.id }));
  return r.job;
}

/** Simpan hasil render SERVER (dipakai UI saat job 'done' — hasil node
 *  tersimpan sebagai PhotoRec lewat alur unggah biasa, jadi tinggal tautkan). */
export async function linkVeditJobResult(src: PhotoRec, resultPhotoId: string): Promise<void> {
  // hasil node adalah PhotoRec tersendiri (pola salinan baru) — tidak ada
  // yang perlu disalin: fungsi ini penanda kontrak fase 2 (UI membuka kartu
  // hasil). Sengaja no-op agar fase 2 cukup menambah, bukan membedah.
  void src; void resultPhotoId;
}

export type { VeditJobInfo, VeditNodeInfo };
