import { uniqueFilename, sanitizeSegment } from '../../shared/filename';
import { canTransition, type PhotoState } from '../../shared/states';
import { validateActivity, validateClass, validateName, validateNameOrEmpty, validateNote, validateExtraNames, nameKey, MAX_PHOTO_BYTES, MAX_VIDEO_BYTES } from '../../shared/validation';
import { deleteBlob, getBlob, putBlob } from './blobstore';
import { emitChange, getDb, getPhoto, listChildren, listPhotos, putChild, putPhoto, putThumb, getThumb, touchThumbUse } from './db';
import { planBulkEdit, type BulkEdit } from './bulk';
import { buildFrameFilename } from './frameName';
import { api } from './api';
import type { PhotoRec } from './types';
import { kick, noteCapture } from './sync';
import { buildZip, type ZipEntry } from './zip';
import { loadDevice } from './settings';
import { blobToFile, shareFiles, type ShareOutcome, type ShareResult } from './share';
import { compressImage, compressVideo, firstFrameBlob, tierSpec } from './compression';
import { heicToJpeg, isHeicFile } from './heic'; // R52: HEIC iPhone → JPEG otomatis (WASM self-hosted)
import { IMPORT_AUDIO_MIMES, normalizeAudioMime } from './audiostudio';
import { autoDownloadBlob, getParallelSaveMode } from './parallelsave'; // R98: simpan paralel (unduh otomatis ke perangkat)

export async function setState(r: PhotoRec, to: PhotoState, patch: Partial<PhotoRec> = {}): Promise<PhotoRec> {
  if (!canTransition(r.state, to)) throw new Error(`Transisi tidak valid: ${r.state} -> ${to}`);
  const next = { ...r, ...patch, state: to };
  await putPhoto(next);
  return next;
}

export async function makeThumb(blob: Blob): Promise<Blob | null> {
  try {
    const bmp = await createImageBitmap(blob);
    const s = 240 / Math.max(bmp.width, bmp.height);
    const c = document.createElement('canvas');
    c.width = Math.max(1, Math.round(bmp.width * s)); c.height = Math.max(1, Math.round(bmp.height * s));
    c.getContext('2d')!.drawImage(bmp, 0, 0, c.width, c.height);
    bmp.close();
    return await new Promise((res) => c.toBlob((b) => res(b), 'image/jpeg', 0.7));
  } catch { return null; }
}

/** Batas ukuran berkas audio yang diimpor (harus sama dengan batas server R20). */
const MAX_AUDIO_IMPORT_BYTES = 50_000_000;

/** Menyimpan hasil jepretan/rekaman sebagai draft lokal. Melempar error bila GAGAL (UI harus jujur). */
export async function saveDraft(accountId: string, blob: Blob, activityName: string, kind: 'photo' | 'video' | 'audio' = 'photo', poster?: Blob): Promise<PhotoRec> {
  const id = crypto.randomUUID();
  const loc = await putBlob(id, blob);
  // R98: SIMPAN PARALEL — bila staf memilih "Internal + unduh otomatis" di
  // Pengaturan, berkas sekalian ter-unduh ke perangkat (a[download], nama
  // ocami-<tgl>-<jenis>.<ext>). Gagal unduh TIDAK boleh mengganggu simpan.
  try { if (getParallelSaveMode() === 'both') void autoDownloadBlob(blob, kind, blob.type).catch(() => { /* unduhan gagal — simpan tetap jalan */ }); } catch { /* diam */ }
  const t = Date.now();
  const dev = loadDevice();
  const rec: PhotoRec = {
    id, accountId, kind, childName: '', className: '', activityName, capturedAt: t, savedAt: t,
    mime: (blob.type || (kind === 'video' ? 'video/webm' : kind === 'audio' ? 'audio/webm' : 'image/jpeg')).split(';')[0],
    size: blob.size, filename: '',
    deviceId: dev.id, deviceLabel: dev.label,
    state: 'needs_review', loc, attempts: 0, nextRetryAt: 0,
  };
  try { await putPhoto(rec); } catch (e) { await deleteBlob(id, loc); throw e; }
  noteCapture(); // R86: tunda unggah otomatis 12 dtk — pratinjau kamera stabil dulu
  if (kind === 'video') {
    if (poster) await putThumb(id, poster).catch(() => {});
  } else if (kind === 'audio') {
    // Rilis 20: audio tidak punya thumbnail — sengaja dilewati.
  } else {
    const th = await makeThumb(blob);
    if (th) await putThumb(id, th).catch(() => {});
  }
  return rec;
}

/** R102 INSTAN-JEPRET: ganti isi draf dengan versi TAJAM (frame pratinjau →
 *  still sensor penuh). Dipanggil photoupgrade dari belakang layar; putPhoto
 *  → emitChange membuat layar yang sedang terbuka (ulas/galeri) menyegarkan
 *  sendiri. DILEWATI bila rekaman sedang/telah terkirim — tak boleh menarik
 *  karpet di tengah unggahan. Galat melempar → pemanggil menelan (draf tetap). */
export async function upgradeDraft(id: string, blob: Blob): Promise<PhotoRec | null> {
  const r = await getPhoto(id);
  if (!r) return null;
  if (r.state === 'uploading' || r.state === 'synced' || r.state === 'delete_pending') return r;
  const loc = await putBlob(id, blob);
  const th = await makeThumb(blob);
  const next: PhotoRec = { ...r, size: blob.size, mime: (blob.type || r.mime).split(';')[0], loc };
  await putPhoto(next);
  if (th) await putThumb(id, th).catch(() => {});
  return next;
}

export interface Meta { childName: string; className: string; activityName: string; note?: string; extraNames?: string[] } // R47: foto bersama

export function checkMeta(m: Meta, nameRequired = true): { ok: true; v: Meta } | { ok: false; error: string } {
  const n = nameRequired ? validateName(m.childName) : validateNameOrEmpty(m.childName);
  if (!n.ok) return n;
  const k = validateClass(m.className); if (!k.ok) return k;
  const a = validateActivity(m.activityName); if (!a.ok) return a;
  const nt = validateNote(m.note); if (!nt.ok) return nt;
  const ex = validateExtraNames(m.extraNames, n.value); if (!ex.ok) return ex; // R47
  return { ok: true, v: { childName: n.value, className: k.value, activityName: a.value, note: nt.value, extraNames: ex.value } };
}

async function rememberChild(accountId: string, name: string, className: string) {
  if (!name) return;
  const key = nameKey(name);
  const existing = (await listChildren(accountId)).find((c) => nameKey(c.name) === key);
  const t = Date.now();
  await putChild(existing
    ? { ...existing, name, className: className || existing.className, lastUsedAt: t }
    : { id: crypto.randomUUID(), accountId, name, className, createdAt: t, lastUsedAt: t });
}

/** R47: semua anak dalam foto ikut tercatat di daftar (foto bersama). */
async function rememberChildren(accountId: string, v: Meta) {
  await rememberChild(accountId, v.childName, v.className);
  for (const extra of v.extraNames ?? []) await rememberChild(accountId, extra, '');
}

/** R47: nama file dari meta lengkap (nama utama + tambahan). */
function metaFilename(r: PhotoRec, v: Meta, taken: string[]): string {
  const fileChild = v.childName || r.activityName || 'Dokumentasi';
  return uniqueFilename({ capturedAt: r.capturedAt, offsetMin: new Date(r.capturedAt).getTimezoneOffset(), childName: fileChild, className: v.className, mime: r.mime, extraNames: v.extraNames }, taken);
}

export async function finalizeDraft(id: string, m: Meta, nameRequired = true): Promise<PhotoRec> {
  const r = await getPhoto(id);
  if (!r) throw new Error('Foto tidak ditemukan.');
  const c = checkMeta(m, nameRequired);
  if (!c.ok) throw new Error(c.error);
  const taken = (await listPhotos(r.accountId)).filter((p) => p.id !== id).map((p) => p.filename);
  const filename = metaFilename(r, c.v, taken);
  await rememberChildren(r.accountId, c.v);
  const next = await setState(r, 'ready_to_upload', { ...c.v, filename, savedAt: Date.now(), attempts: 0, nextRetryAt: 0 });
  kick();
  return next;
}

export async function updateMeta(id: string, m: Meta, nameRequired = true): Promise<PhotoRec> {
  const r = await getPhoto(id);
  if (!r) throw new Error('Foto tidak ditemukan.');
  const c = checkMeta(m, nameRequired);
  if (!c.ok) throw new Error(c.error);
  const taken = (await listPhotos(r.accountId)).filter((p) => p.id !== id).map((p) => p.filename);
  const filename = metaFilename(r, c.v, taken);
  await rememberChildren(r.accountId, c.v);
  const next = { ...r, ...c.v, filename, metaDirty: r.state === 'synced' ? true : r.metaDirty };
  await putPhoto(next);
  if (next.metaDirty) kick();
  return next;
}

// ---- R50: bintang favorit (sinkron cloud) + anti-dobel ----

/** R50: bintang favorit — balik nilai starred. Foto yang sudah tersinkron
 *  ditandai metaDirty sehingga mesin sinkron mengirim PATCH (kolom
 *  photos.starred) dan perangkat lain menerimanya lewat feed. Foto yang
 *  masih antre membawa nilainya saat selesai unggah (PATCH susulan). */
export async function toggleStar(id: string): Promise<PhotoRec | null> {
  const r = await getPhoto(id);
  if (!r) return null;
  const next: PhotoRec = { ...r, starred: (r.starred ?? 0) ? 0 : 1, metaDirty: r.state === 'synced' ? true : r.metaDirty };
  await putPhoto(next);
  if (next.metaDirty) kick();
  return next;
}

/** R50: bintang/batal bintang banyak (mode Pilih). Mengembalikan jumlah yang
 *  benar-benar berubah (yang sudah sesuai tidak dihitung, hemat tulis). */
export async function bulkStar(accountId: string, ids: string[], on: boolean): Promise<number> {
  let n = 0;
  for (const id of ids) {
    const r = await getPhoto(id);
    if (!r || r.accountId !== accountId) continue;
    if ((r.starred ?? 0) === (on ? 1 : 0)) continue;
    const next: PhotoRec = { ...r, starred: on ? 1 : 0, metaDirty: r.state === 'synced' ? true : r.metaDirty };
    await putPhoto(next);
    n++;
  }
  if (n) kick();
  return n;
}

// ---- R90: sampah foto (soft delete, sinkron cloud) ----

/** R90: masukkan/keluarkan foto dari sampah. Persis pola toggleStar R50:
 *  foto tersinkron ditandai metaDirty -> mesin sinkron mengirim PATCH
 *  (kolom photos.archived) dan perangkat lain menerima lewat feed
 *  (trigger photos_upd menulis photo_changes otomatis). Item di sampah
 *  TIDAK dihapus: berkas cloud, thumbnail, dan kuota tetap utuh; galeri
 *  utama menyembunyikannya, tampilan Sampah menampilkannya. Hapus
 *  permanen tetap lewat removePhoto (DELETE). Foto yang masih antre
 *  mengikuti nilai ini saat menjadi synced (PATCH susulan). */
export async function setArchived(id: string, on: boolean): Promise<PhotoRec | null> {
  const r = await getPhoto(id);
  if (!r) return null;
  const next: PhotoRec = { ...r, archived: on ? 1 : 0, metaDirty: r.state === 'synced' ? true : r.metaDirty };
  await putPhoto(next);
  if (next.metaDirty) kick();
  return next;
}

/** R90: sampah/pulihkan banyak (mode Pilih). Mengembalikan jumlah yang
 *  benar-benar berubah (pola bulkStar R50). */
export async function bulkArchive(accountId: string, ids: string[], on: boolean): Promise<number> {
  let n = 0;
  for (const id of ids) {
    const r = await getPhoto(id);
    if (!r || r.accountId !== accountId) continue;
    if ((r.archived ?? 0) === (on ? 1 : 0)) continue;
    const next: PhotoRec = { ...r, archived: on ? 1 : 0, metaDirty: r.state === 'synced' ? true : r.metaDirty };
    await putPhoto(next);
    n++;
  }
  if (n) kick();
  return n;
}

/** R50: keputusan anti-dobel untuk foto yang ditahan (dupHold).
 *  send=true  -> "Tetap kirim"  : dupOk=true, antre unggah lanjut.
 *  send=false -> "Lewati"        : uploadSkip=true — foto TETAP AMAN di
 *                perangkat, hanya tidak diunggah ke cloud (bisa dikirim
 *                nanti lewat tombol "Kirim juga ke cloud" di Detail). */
export async function resolveDup(id: string, send: boolean): Promise<PhotoRec | null> {
  const r = await getPhoto(id);
  if (!r || !r.dupHold) return null;
  const next: PhotoRec = send ? { ...r, dupHold: false, dupOk: true } : { ...r, dupHold: false, uploadSkip: true };
  await putPhoto(next);
  if (send) kick();
  return next;
}

/** R50: batalkan "Lewati" — kirim juga ke cloud (dupOk mencegah pemeriksaan
 *  ulang menahan foto yang sudah diputuskan staf). */
export async function unskipUpload(id: string): Promise<PhotoRec | null> {
  const r = await getPhoto(id);
  if (!r || !r.uploadSkip) return null;
  const next: PhotoRec = { ...r, uploadSkip: false, dupOk: true };
  await putPhoto(next);
  kick();
  return next;
}

// ---- Aksi massal ----

export async function bulkEditMeta(accountId: string, ids: string[], edit: BulkEdit): Promise<{ changed: number; skipped: number }> {
  const all = await listPhotos(accountId);
  const { changes, skipped } = planBulkEdit(all, new Set(ids), edit);
  for (const ch of changes) {
    const p = all.find((x) => x.id === ch.id);
    if (!p) continue;
    await putPhoto({ ...p, className: ch.className, activityName: ch.activityName, filename: ch.filename, metaDirty: ch.metaDirty });
  }
  if (changes.some((c) => c.metaDirty)) kick();
  return { changed: changes.length, skipped: skipped.length };
}

export async function bulkRemove(accountId: string, ids: string[]): Promise<{ removed: number; skipped: number }> {
  let removed = 0, skipped = 0;
  for (const id of ids) {
    try { await removePhoto(id); removed++; } catch { skipped++; }
  }
  kick();
  return { removed, skipped };
}

export async function discardDraft(id: string) {
  const r = await getPhoto(id);
  if (!r || r.state !== 'needs_review') return;
  await deleteBlob(id, r.loc);
  await (await getDb()).delete('photos', id);
  emitChange();
}

export async function removePhoto(id: string) {
  const r = await getPhoto(id);
  if (!r) return;
  if (r.state === 'synced') { await setState(r, 'delete_pending'); kick(); return; }
  if (r.state === 'uploading') throw new Error('Sedang diunggah. Coba lagi sebentar lagi.');
  await deleteBlob(id, r.loc);
  await (await getDb()).delete('photos', id);
  emitChange();
}

export async function downloadFull(r: PhotoRec): Promise<Blob | null> {
  const local = await getBlob(r.id, r.loc);
  if (local) return local;
  if (r.state !== 'synced') return null;
  const blob = await api.fetchContent(r.id);
  const loc = await putBlob(r.id, blob);
  const cur = await getPhoto(r.id);
  if (cur && cur.state === 'synced') await putPhoto({ ...cur, loc });
  return blob;
}

// ---- Ekspor frame video → foto ----

export async function exportVideoFrame(src: PhotoRec, atTime: number, videoEl?: HTMLVideoElement | null): Promise<PhotoRec> {
  let ownUrl: string | null = null;
  try {
    let v: HTMLVideoElement;
    if (videoEl && videoEl.readyState >= 2) {
      v = videoEl;
    } else {
      const local = await getBlob(src.id, src.loc).catch(() => null);
      const full = local ?? (src.state === 'synced' ? await api.fetchContent(src.id) : null);
      if (!full) throw new Error('Video tidak tersedia. Periksa koneksi lalu coba lagi.');
      const el = document.createElement('video');
      ownUrl = URL.createObjectURL(full);
      el.src = ownUrl; el.muted = true; el.playsInline = true; el.preload = 'auto';
      await new Promise<void>((res, rej) => {
        const to = setTimeout(() => rej(new Error('Video terlalu lama dibaca.')), 30_000);
        el.onloadeddata = () => { clearTimeout(to); res(); };
        el.onerror = () => { clearTimeout(to); rej(new Error('Video tidak dapat dibaca.')); };
      });
      v = el;
    }
    const dur = v.duration;
    const t = Number.isFinite(dur) ? Math.max(0, Math.min(atTime || 0, Math.max(0, dur - 0.05))) : Math.max(0, atTime || 0);
    if (t > 0 && Math.abs(v.currentTime - t) > 0.01) {
      await new Promise<void>((res) => {
        let done = false;
        const fin = () => { if (done) return; done = true; v.removeEventListener('seeked', fin); res(); };
        v.addEventListener('seeked', fin);
        v.currentTime = t;
        setTimeout(fin, 1500);
      });
    }
    if (!v.videoWidth || !v.videoHeight) throw new Error('Frame video tidak dapat dibaca.');
    const c = document.createElement('canvas');
    c.width = v.videoWidth; c.height = v.videoHeight;
    c.getContext('2d')!.drawImage(v, 0, 0);
    const jpeg = await new Promise<Blob | null>((res) => c.toBlob(res, 'image/jpeg', tierSpec().jpegQ));
    if (!jpeg) throw new Error('Gagal mengubah frame menjadi gambar.');

    const id = crypto.randomUUID();
    const loc = await putBlob(id, jpeg);
    const taken = (await listPhotos(src.accountId)).map((p) => p.filename);
    const filename = buildFrameFilename({
      capturedAt: src.capturedAt,
      offsetMin: new Date(src.capturedAt).getTimezoneOffset(),
      childName: src.childName || src.activityName || 'Dokumentasi',
      className: src.className,
    }, taken);
    const rec: PhotoRec = {
      id, accountId: src.accountId, kind: 'photo',
      childName: src.childName, className: src.className, activityName: src.activityName, note: src.note ?? '',
      capturedAt: src.capturedAt, savedAt: Date.now(),
      mime: 'image/jpeg', size: jpeg.size, filename,
      deviceId: src.deviceId, deviceLabel: src.deviceLabel,
      state: 'ready_to_upload', loc, attempts: 0, nextRetryAt: 0,
    };
    try { await putPhoto(rec); } catch (e) { await deleteBlob(id, loc); throw e; }
    const th = await makeThumb(jpeg);
    if (th) await putThumb(id, th).catch(() => {});
    kick();
    return rec;
  } finally {
    if (ownUrl) setTimeout(() => URL.revokeObjectURL(ownUrl!), 5000);
  }
}

// ---- Thumbnail ----
const inflight = new Map<string, Promise<Blob | null>>();
let active = 0;
const waiters: Array<() => void> = [];
async function slot() { if (active >= 4) await new Promise<void>((r) => waiters.push(r)); active++; }
function free() { active--; waiters.shift()?.(); }
export function ensureThumb(id: string, allowFull = false): Promise<Blob | null> {
  let p = inflight.get(id);
  if (!p) {
    p = (async () => {
      const have = await getThumb(id);
      if (have) { touchThumbUse(id).catch(() => {}); return have; }
      const rec = await getPhoto(id).catch(() => null);
      // Rilis 20: hanya FOTO yang digurat jadi thumbnail — video pakai poster, audio tidak punya.
      if (rec && rec.loc !== 'none' && rec.kind === 'photo') {
        const fb = await getBlob(rec.id, rec.loc).catch(() => null);
        const t2 = fb ? await makeThumb(fb) : null;
        if (t2) { await putThumb(id, t2).catch(() => {}); touchThumbUse(id).catch(() => {}); return t2; }
      }
      if (!navigator.onLine) return null;
      await slot();
      try {
        let b = await api.fetchThumb(id);
        if (!b && allowFull && rec && rec.kind === 'photo') {
          const full = await api.fetchContent(id).catch(() => null);
          b = full ? await makeThumb(full) : null;
          if (b) api.putThumb(id, b).catch(() => {});
        }
        if (b) { await putThumb(id, b).catch(() => {}); touchThumbUse(id).catch(() => {}); }
        return b;
      } finally { free(); }
    })().finally(() => inflight.delete(id));
    inflight.set(id, p);
  }
  return p;
}

// ---- Tembolok URL mini di RAM (R119: galeri tak berkedip saat gulir) ----
// Akar masalah: kisi virtual melepas sel di luar jendela lalu MEMASANG
// ULANG saat terlihat lagi; sel itu dulunya menunggu baca IndexedDB
// (ensureThumb → getThumb) sebelum mengecat → kosong → isi → kosong → isi…
// ("muncul hilang muncul hilang... kaya lazy load gitu" — laporan pengguna
// 2026-12-10). Kini URL gambar mini diberi TEMBOLOK RAM ber-objekURL: sel
// yang dipasang ulang MENGECAT SINKRON lewat peekThumbUrl() — tanpa baca
// IDB, tanpa kedip. LRU: sel yang terlihat menyegarkan 'at', yang termenung
// dilepas (revokeObjectURL) saat melewati batas — mini ±10-40KB, 1400 entri
// aman untuk HP (jauh melebihi jumlah sel yang pernah tampak sekaligus).
const urlCache = new Map<string, { url: string; at: number }>();
const URL_CACHE_MAX = 1400;
function urlCacheEvict() {
  if (urlCache.size <= URL_CACHE_MAX) return;
  const buang = urlCache.size - URL_CACHE_MAX;
  const urut = [...urlCache.entries()].sort((a, b) => a[1].at - b[1].at).slice(0, buang);
  for (const [k, v] of urut) { try { URL.revokeObjectURL(v.url); } catch { /* */ } urlCache.delete(k); }
}
/** R119: URL mini dari tembolok RAM — SINKRON, null bila belum ada. */
export function peekThumbUrl(id: string): string | null {
  const e = urlCache.get(id);
  if (!e) return null;
  e.at = Date.now(); // LRU: yang dipakai bertahan
  return e.url;
}
/** R119: pastikan mini ada lalu balikan URL-nya (tembolok RAM dulu, lalu
 *  jalur lama ensureThumb — IDB/komunikasi jaringan — lalu simpan URL-nya). */
export async function ensureThumbUrl(id: string, allowFull = false): Promise<string | null> {
  const ada = peekThumbUrl(id);
  if (ada) return ada;
  const b = await ensureThumb(id, allowFull);
  if (!b) return null;
  const url = URL.createObjectURL(b);
  urlCache.set(id, { url, at: Date.now() });
  urlCacheEvict();
  return url;
}

// ---- Tembolok ekspor (RAM, 10 menit) ----
// Supaya tombol Bagikan yang ditekan ulang tidak menunggu unduhan lagi:
// browser hanya memberi ±5 detik sejak klik sampai panel berbagi terbuka.
const exportCache = new Map<string, { blob: Blob; at: number }>();
const EXPORT_TTL = 10 * 60_000;
const EXPORT_MAX_BYTES = 150_000_000;
function cacheGet(id: string): Blob | null {
  const e = exportCache.get(id);
  if (!e) return null;
  if (Date.now() - e.at > EXPORT_TTL) { exportCache.delete(id); return null; }
  return e.blob;
}
function cachePut(id: string, blob: Blob) {
  exportCache.set(id, { blob, at: Date.now() });
  let total = 0;
  for (const e of exportCache.values()) total += e.blob.size;
  while (total > EXPORT_MAX_BYTES && exportCache.size > 1) {
    const oldest = [...exportCache.entries()].sort((a, b) => a[1].at - b[1].at)[0];
    if (!oldest) break;
    total -= oldest[1].blob.size;
    exportCache.delete(oldest[0]);
  }
}

export async function blobForExport(r: PhotoRec): Promise<Blob | null> { // R93: diekspor — Quick Look galeri memuat ASLI agar pratinjau tajam
  const c = cacheGet(r.id);
  if (c) return c;
  const local = await getBlob(r.id, r.loc);
  if (local) { cachePut(r.id, local); return local; }
  if (r.state === 'synced') {
    const b = await api.fetchContent(r.id).catch(() => null);
    if (b) cachePut(r.id, b);
    return b;
  }
  return null;
}

/** Siapkan berkas di latar belakang (dipanggil saat detail dibuka) — agar menekan
 *  "Bagikan" terjadi seketika dan izin 5 detik browser tidak hangus.
 *  Berkas besar (>25 MB, video) sengaja tidak di-prefetch demi RAM HP. */
export function prefetchExportBlob(r: PhotoRec) {
  if (r.size > 25_000_000) return;
  void blobForExport(r).catch(() => {});
}

export async function exportPhoto(r: PhotoRec): Promise<boolean> {
  const blob = await blobForExport(r).catch(() => null);
  if (!blob) return false;
  const url = URL.createObjectURL(blob);
  const a = document.createElement('a');
  a.href = url; a.download = r.filename || `draft_${r.id}.webm`;
  document.body.appendChild(a); a.click(); a.remove();
  setTimeout(() => URL.revokeObjectURL(url), 10_000);
  return true;
}

// ---- Bagikan (Web Share → WhatsApp dsb.) ----

const extFor = (r: PhotoRec) => (r.mime === 'video/webm' ? 'webm' : r.mime === 'video/mp4' ? 'mp4' : r.mime === 'image/png' ? 'png'
  : r.mime === 'audio/wav' || r.mime === 'audio/x-wav' ? 'wav' : r.mime === 'audio/webm' ? 'webm' : r.mime === 'audio/mp4' ? 'm4a'
    : r.mime === 'audio/mpeg' || r.mime === 'audio/mp3' ? 'mp3' : r.mime === 'audio/ogg' || r.mime === 'audio/x-ogg' ? 'ogg' : 'jpg');

/** Bagikan SATU foto/video (berkas asli + label MIME dari catatan kita) ke aplikasi lain. */
export async function sharePhoto(r: PhotoRec): Promise<ShareOutcome> {
  const blob = await blobForExport(r).catch(() => null);
  if (!blob) return { result: 'failed', error: 'no-blob' };
  const file = blobToFile(blob, r.filename || `media_${r.id}.${extFor(r)}`, r.mime);
  return shareFiles([file]);
}

/** Bagikan banyak foto/video sekaligus (maks 10 berkas). */
export async function shareSelected(recs: PhotoRec[]): Promise<{ ok: number; failed: number; outcome: ShareOutcome }> {
  const list = recs.slice(0, 10);
  const files: File[] = [];
  let failed = 0;
  for (const r of list) {
    const blob = await blobForExport(r).catch(() => null);
    if (blob) files.push(blobToFile(blob, r.filename || `media_${r.id}.${extFor(r)}`, r.mime));
    else failed++;
  }
  if (!files.length) return { ok: 0, failed, outcome: { result: 'failed', error: 'no-blob' } };
  const outcome = await shareFiles(files);
  if (outcome.result !== 'shared') return { ok: 0, failed: failed + files.length, outcome };
  return { ok: files.length, failed, outcome };
}

export async function clearSyncedLocal(accountId: string): Promise<number> {
  let n = 0;
  for (const p of await listPhotos(accountId)) {
    if (p.state !== 'synced' || p.loc === 'none' || p.metaDirty) continue;
    await deleteBlob(p.id, p.loc, true);
    await putPhoto({ ...p, loc: 'none' });
    n++;
  }
  return n;
}

function saveBlob(blob: Blob, name: string) {
  const url = URL.createObjectURL(blob);
  const a = document.createElement('a');
  a.href = url; a.download = name;
  document.body.appendChild(a); a.click(); a.remove();
  setTimeout(() => URL.revokeObjectURL(url), 30_000);
}

// ---- CSV manifest ----
function csvField(v: string | number): string {
  const s = String(v ?? '');
  return /[",\n;]/.test(s) ? '"' + s.replace(/"/g, '""') + '"' : s;
}
function manifestCsv(items: PhotoRec[]): Blob {
  const head = ['nama_file', 'jenis', 'nama_anak', 'kelas', 'project', 'catatan', 'waktu_ambil', 'perangkat', 'status', 'ukuran_bytes'];
  const lines = [head.join(',')];
  for (const p of items) {
    lines.push([p.filename, p.kind, p.childName, p.className, p.activityName, p.note ?? '', new Date(p.capturedAt).toLocaleString('id-ID'),
      p.deviceLabel || p.deviceId.slice(0, 8), p.state, p.size].map(csvField).join(','));
  }
  return new Blob(['\uFEFF' + lines.join('\r\n')], { type: 'text/csv;charset=utf-8' });
}

export interface ExportOpts {
  project?: string;
  folders?: boolean;
  where?: (p: PhotoRec) => boolean;
  /** 'share' = kirim ZIP lewat panel berbagi (WhatsApp dsb.); 'download' (bawaan) = unduh berkas. */
  deliver?: 'download' | 'share';
}

/** Ekspor sebagai ZIP + CSV manifest, 40 item per berkas. Termasuk yang hanya ada di cloud.
 *  deliver:'share' — ZIP yang terkumpul (maks 4 berkas / 200 MB) dibagikan sekali;
 *  sisanya otomatis diunduh sebagai cadangan. */
export async function exportAllZip(accountId: string, onProgress: (done: number, total: number) => void, opts: ExportOpts = {}): Promise<{ ok: number; failed: number; share?: ShareResult }> {
  let list = (await listPhotos(accountId)).filter((p) => p.state !== 'delete_pending' && p.filename);
  if (opts.project !== undefined) list = list.filter((p) => p.activityName === opts.project);
  if (opts.where) list = list.filter(opts.where);
  list = list.reverse();
  const stamp = new Date().toISOString().slice(0, 10).replace(/-/g, '');
  const base = opts.project === undefined
    ? `sekolah-lens_${stamp}`
    : `sekolah-lens_${sanitizeSegment(opts.project || 'tanpa-project', 40)}_${stamp}`;
  const BATCH = 40;
  const wantShare = opts.deliver === 'share';
  const zips: File[] = [];
  let zipBytes = 0;
  let ok = 0, failed = 0;
  for (let i = 0; i < list.length; i += BATCH) {
    const part = list.slice(i, i + BATCH);
    const entries: ZipEntry[] = [];
    for (const p of part) {
      const blob = await blobForExport(p).catch(() => null);
      if (blob) {
        const folder = opts.folders ? `${sanitizeSegment(p.className || 'Tanpa_Kelas', 12, 'Tanpa_Kelas')}/` : '';
        entries.push({ name: `${folder}${p.filename}`, data: blob, mtime: p.capturedAt });
        ok++;
      } else failed++;
      onProgress(ok + failed, list.length);
    }
    if (entries.length) {
      const zipBlob = await buildZip([...entries, { name: 'daftar-foto.csv', data: manifestCsv(part), mtime: Date.now() }]);
      const zipName = `${base}_bagian${Math.floor(i / BATCH) + 1}.zip`;
      if (wantShare && zips.length < 4 && zipBytes + zipBlob.size <= 200_000_000) {
        zips.push(blobToFile(zipBlob, zipName, 'application/zip'));
        zipBytes += zipBlob.size;
      } else {
        saveBlob(zipBlob, zipName);
      }
      await new Promise((r) => setTimeout(r, 800));
    }
  }
  if (zips.length) {
    const out = await shareFiles(zips);
    if (out.result !== 'shared' && out.result !== 'cancelled') {
      for (const f of zips) saveBlob(f, f.name); // gagal/tak didukung → unduh agar data tetap sampai
    }
    return { ok, failed, share: out.result };
  }
  return { ok, failed };
}

// ==== R117 — UNDUH BANYAK TANPA ZIP (permintaan staf 2026-12-09) ==============
// Staf ingin memakai foto/video/audio di editor PIHAK KETIGA (CapCut, VN,
// InShot, dsb.): berkas harus ADA di galeri perangkat SATU PER SATU — ZIP
// justru menambah langkah ekstrak. Dua jalur, keduanya tanpa ZIP:
//   1) File System Access API (Chrome/Edge/Android): staf memilih SATU folder
//      → semua berkas ditulis langsung TANPA prompt berulang (izin sekali).
//   2) Fallback universal: unduhan anchor beruntun — peramban meminta izin
//      "izinkan situs mengunduh beberapa berkas" SEKALI (edukasi ditampilkan
//      di lembar pilih cara sebelum tombol ditekan, persis permintaan staf).

/** Apakah peramban mendukung pemilih folder (File System Access)? */
export function bulkSaveSupported(): boolean {
  return typeof (window as unknown as { showDirectoryPicker?: unknown }).showDirectoryPicker === 'function';
}

/** Nama unik: bila sudah terpakai → akhiran _2, _3, … sebelum ekstensi. */
export function uniqueExportName(used: Set<string>, name: string): string {
  if (!used.has(name.toLowerCase())) { used.add(name.toLowerCase()); return name; }
  const dot = name.lastIndexOf('.');
  const ext = dot > 0 ? name.slice(dot) : '';
  const base = dot > 0 ? name.slice(0, dot) : name;
  for (let i = 2; ; i++) {
    const c = `${base}_${i}${ext}`;
    if (!used.has(c.toLowerCase())) { used.add(c.toLowerCase()); return c; }
  }
}

/** Handle folder minimal (tanpa menggantung tipe DOM yang belum seragam). */
export interface ExportDirHandle {
  getFileHandle(name: string, opts?: { create?: boolean }): Promise<{
    createWritable(): Promise<{ write(b: Blob): Promise<void>; close(): Promise<void> }>;
  }>;
}

/** Minta staf memilih folder tujuan — null bila dibatalkan / tak didukung. */
export async function pickExportDir(): Promise<ExportDirHandle | null> {
  const w = window as unknown as { showDirectoryPicker?: (o?: { id?: string; mode?: string }) => Promise<ExportDirHandle> };
  if (typeof w.showDirectoryPicker !== 'function') return null;
  try { return await w.showDirectoryPicker({ id: 'ocami-export', mode: 'readwrite' }); }
  catch { return null; } // staf menekan batal — bukan error
}

/** Unduh daftar media SATU PER SATU (tanpa ZIP).
 *  dirHandle diberikan → tulis langsung ke folder pilihan (satu izin semua
 *  berkas). Tanpa dirHandle → unduhan anchor beruntun (jarak 350 ms supaya
 *  peramban sempat mengantre & meminta izin multi-unduhannya). */
export async function exportSelectedFiles(
  recs: PhotoRec[],
  onProgress: (done: number, total: number) => void,
  opts: { dirHandle?: ExportDirHandle | null } = {},
): Promise<{ ok: number; failed: number; mode: 'folder' | 'unduhan' }> {
  const used = new Set<string>();
  let ok = 0, failed = 0;
  for (let i = 0; i < recs.length; i++) {
    const r = recs[i];
    try {
      const blob = await blobForExport(r);
      if (!blob) throw new Error('blob');
      const name = uniqueExportName(used, r.filename || `media_${r.id}.jpg`);
      if (opts.dirHandle) {
        const fh = await opts.dirHandle.getFileHandle(name, { create: true });
        const wr = await fh.createWritable();
        await wr.write(blob);
        await wr.close();
      } else {
        saveBlob(blob, name);
        await new Promise<void>((res) => setTimeout(res, 350)); // beri napas peramban mengantre unduhan
      }
      ok++;
    } catch { failed++; }
    onProgress(i + 1, recs.length);
  }
  return { ok, failed, mode: opts.dirHandle ? 'folder' : 'unduhan' };
}

/** Impor berkas dari luar (WhatsApp/galeri) → diproses seperti hasil kamera:
 *  foto dikompres di perangkat sesuai tingkat workspace (EXIF hilang), video opsional dikompres ulang,
 *  audio disimpan apa adanya (Rilis 20 — tanpa kompresi, mime dinormalisasi). */
export async function importMediaFile(
  accountId: string, file: File, activityName: string,
  opts: { compressVideo: boolean; onProgress?: (pct: number, label: string) => void },
): Promise<{ rec: PhotoRec; notes: string[] }> {
  const notes: string[] = [];
  const isImage = file.type.startsWith('image/');
  const isVideo = file.type.startsWith('video/');
  const isAudio = file.type.startsWith('audio/');
  if (!isImage && !isVideo && !isAudio) throw new Error('Hanya foto, video, dan audio yang dapat diimpor.');
  if (isImage && file.size > 40_000_000) throw new Error('Foto terlalu besar (maks 40 MB sebelum diproses).');
  if (isVideo && file.size > MAX_VIDEO_BYTES) throw new Error(`Video terlalu besar (maks ${Math.floor(MAX_VIDEO_BYTES / 1e6)} MB).`);
  if (isAudio) {
    const mime = normalizeAudioMime(file.type);
    if (!IMPORT_AUDIO_MIMES.includes(mime)) {
      throw new Error(`Format audio "${mime || 'tidak dikenal'}" belum didukung — gunakan WAV, MP3, M4A/MP4, OGG, atau WebM.`);
    }
    if (file.size > MAX_AUDIO_IMPORT_BYTES) throw new Error(`Audio terlalu besar (maks ${Math.floor(MAX_AUDIO_IMPORT_BYTES / 1e6)} MB).`);
    opts.onProgress?.(60, 'menyimpan audio');
    const blob = new Blob([file], { type: mime }); // normalisasi mime agar cocok dengan server
    notes.push('Audio disimpan tanpa kompresi.');
    opts.onProgress?.(95, 'menyimpan');
    const rec = await saveDraft(accountId, blob, activityName, 'audio');
    return { rec, notes };
  }
  if (isImage) {
    let img: Blob = file;
    // R52: HEIC (iPhone) tidak terbaca createImageBitmap di Android/Chrome —
    // ubah dulu jadi JPEG di perangkat (dekode natif bila bisa, kalau tidak
    // pengubah WASM self-hosted /heic/libheif-bundle.mjs ±1,5 MB sekali muat).
    if (await isHeicFile(file)) {
      opts.onProgress?.(8, 'mengubah HEIC');
      try {
        img = await heicToJpeg(file, 0.95, (s) => opts.onProgress?.(8, s));
        notes.push('Foto HEIC iPhone diubah otomatis menjadi JPEG di perangkat ini (pengubah diunduh sekali, foto tidak dikirim ke mana pun).');
      } catch (e: any) {
        throw new Error(`Gagal membaca foto HEIC: ${e?.message ?? 'tidak diketahui'} — coba ubah ke JPG di aplikasi Kamera/iPhone, atau kirim lewat WhatsApp (otomatis jadi JPEG).`);
      }
    }
    opts.onProgress?.(20, 'memproses foto');
    const blob = await compressImage(img);
    if (blob.size > MAX_PHOTO_BYTES) throw new Error('Foto tetap lebih dari 25 MB setelah diproses — gunakan berkas lebih kecil.');
    opts.onProgress?.(80, 'menyimpan');
    const rec = await saveDraft(accountId, blob, activityName);
    return { rec, notes };
  }
  let blob: Blob = file;
  if (opts.compressVideo) {
    const r = await compressVideo(file, (p) => opts.onProgress?.(p, `mengompres video ${p}%`));
    blob = r.blob;
    if (!r.audioKept) notes.push('Audio tidak dapat ikut dikompres (kebijakan browser) — video tersimpan tanpa suara.');
  } else {
    notes.push('Video disimpan tanpa kompresi.');
  }
  if (blob.size > MAX_VIDEO_BYTES) throw new Error(`Video tetap lebih dari ${Math.floor(MAX_VIDEO_BYTES / 1e6)} MB setelah diproses.`);
  const poster = await firstFrameBlob(blob);
  opts.onProgress?.(95, 'menyimpan');
  const rec = await saveDraft(accountId, blob, activityName, 'video', poster ?? undefined);
  return { rec, notes };
}
