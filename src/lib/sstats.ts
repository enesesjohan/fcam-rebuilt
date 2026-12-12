// R33: dasbor penyimpanan — rincian ke mana ruang perangkat dipakai
// (foto penuh OPFS/IDB, thumbnail, metadata, mesin AI di Cache Storage, teks
// OCR, indeks kembar/label/vektor, localStorage) + komposisi cloud dari data
// foto. MURNI BACA: tidak menulis/menghapus apa pun, tidak menyinggung
// worker/D1/R2. Angka PERKIRAAN (dilabel "±" di UI) karena browser tidak
// membocorkan ukuran internal persis; sumber terdekat dipakai:
// Blob.size untuk OPFS/IDB-blob, panjang JSON untuk record, byteLength untuk
// vektor, header content-length untuk Cache Storage (tanpa membaca body),
// cache HTTP (tesseract, unduhan sementara) TIDAK terpetakan browser mana
// pun -> dilaporkan jujur sebagai "tak terpetakan".
import { getDb } from './db';
import { ocrAll } from './ocrcorpus';
import { phAll } from './phash';
import { slAll } from './slabels';
import type { PhotoRec } from './types';

// ============ tipe ============
export interface SdBucket { key: string; label: string; n: number; bytes: number }
export interface SdCloud {
  synced: { n: number; bytes: number };    // tersinkron penuh di cloud
  pending: { n: number; bytes: number };   // menunggu/gagal unggah
  deletePending: number;                   // menunggu penghapusan
  cloudOnly: number;                       // tersinkron tapi tak ada salinan di perangkat
  localCopy: { n: number; bytes: number }; // punya salinan di perangkat ini
}
export interface SdReport {
  buckets: SdBucket[];  // terurut besar -> kecil
  mapped: number;       // total terpetakan
  est: { usage?: number; quota?: number };
  other: number;        // terpakai browser - terpetakan (cache HTTP, indeks internal, dll.)
  cloud: SdCloud;
  at: number;
}

// ============ fungsi murni (ada unit test) ============
export const TU_BYTES = 24;          // perkiraan 1 entri thumbUse (kunci + angka + struktur)
export const EMB_KEY_OVERHEAD = 80;  // kunci IDB ±40 karakter (UTF-16 = 2 byte/karakter)
export const EMB_H_OVERHEAD = 128;   // textHash 64 hex (UTF-16)

export function jsonApprox(v: unknown): number {
  try { return new Blob([JSON.stringify(v)]).size; } catch { return 0; }
}
export function blobApprox(b: { size?: number } | null | undefined): number {
  return b && typeof b.size === 'number' ? b.size : 0;
}
export function embApprox(e: { h?: string; v?: { byteLength?: number } } | null | undefined): number {
  if (!e) return 0;
  return (e.v && typeof e.v.byteLength === 'number' ? e.v.byteLength : 0)
    + (e.h ? EMB_H_OVERHEAD : 0) + EMB_KEY_OVERHEAD;
}
export function thumbUseApprox(n: number): number { return n * TU_BYTES; }

export function sdCacheLabel(name: string): string {
  if (name.startsWith('sl-static-')) return 'Aplikasi PWA (mode offline)';
  if (name === 'r24-cutout-models-v1') return 'Model AI potong latar (R24)';
  if (name === 'r25-denoise-models-v1') return 'Model AI peredam derau (R25)';
  if (name === 'transformers-cache') return 'Model AI mesin pintar E5 (R27)';
  return 'Cache: ' + name;
}

const PENDING: ReadonlySet<string> = new Set(['ready_to_upload', 'uploading', 'upload_failed', 'quota_blocked']);
export function cloudStats(photos: PhotoRec[]): SdCloud {
  const synced = { n: 0, bytes: 0 };
  const pending = { n: 0, bytes: 0 };
  let deletePending = 0, cloudOnly = 0;
  const localCopy = { n: 0, bytes: 0 };
  for (const p of photos) {
    if (p.state === 'delete_pending') { deletePending++; continue; }
    if (p.state === 'synced') { synced.n++; synced.bytes += p.size; if (p.loc === 'none') cloudOnly++; }
    else if (PENDING.has(p.state)) { pending.n++; pending.bytes += p.size; }
    if (p.loc !== 'none') { localCopy.n++; localCopy.bytes += p.size; }
  }
  return { synced, pending, deletePending, cloudOnly, localCopy };
}

export function summarizeBuckets(buckets: SdBucket[]): { sorted: SdBucket[]; mapped: number } {
  const sorted = [...buckets].sort((a, b) => b.bytes - a.bytes || a.label.localeCompare(b.label));
  let mapped = 0;
  for (const b of sorted) mapped += b.bytes;
  return { sorted, mapped };
}
export function otherBytes(usage: number | undefined, mapped: number): number {
  if (typeof usage !== 'number' || !isFinite(usage)) return 0;
  return Math.max(0, usage - mapped);
}

// ============ pengumpul async (kegagalan ditelan: dasbor opsional) ============

/** Foto penuh di OPFS (penyimpanan utama perangkat). BACA SAHA — create:false
 *  supaya pengukuran tak pernah membuat direktori; ukuran dari metadata
 *  getFile(), isi tidak dibaca. */
export async function sdOpfsPhotos(): Promise<{ n: number; bytes: number }> {
  try {
    const nav = navigator as any;
    if (!nav.storage?.getDirectory) return { n: 0, bytes: 0 };
    const root = await nav.storage.getDirectory();
    const dir = await root.getDirectoryHandle('photos', { create: false });
    let n = 0, bytes = 0;
    const it = (dir as any).entries?.();
    if (!it) return { n: 0, bytes: 0 };
    for await (const entry of it) {
      const h = entry && entry[1];
      if (!h || h.kind !== 'file') continue;
      const f = await h.getFile(); // ukuran dari metadata saja
      bytes += typeof f.size === 'number' ? f.size : 0;
      n++;
    }
    return { n, bytes };
  } catch { return { n: 0, bytes: 0 }; } // tak ada direktori / OPFS tak didukung
}

/** Basis data utama 'sekolah-lens' v3 — per store. */
export async function sdMainDb(): Promise<SdBucket[]> {
  try {
    const db = await getDb();
    const out: SdBucket[] = [];
    const blobs = await db.getAll('blobs');
    out.push({ key: 'idb-blobs', label: 'Foto penuh — cadangan IDB (bila OPFS gagal)', n: blobs.length,
      bytes: blobs.reduce((s: number, b) => s + blobApprox(b as { size?: number } | null), 0) });
    const thumbs = await db.getAll('thumbs');
    out.push({ key: 'thumbs', label: 'Cache thumbnail', n: thumbs.length,
      bytes: thumbs.reduce((s: number, b) => s + blobApprox(b as { size?: number } | null), 0) });
    const photos = await db.getAll('photos');
    out.push({ key: 'photos', label: 'Metadata foto (data)', n: photos.length,
      bytes: photos.reduce((s: number, r) => s + jsonApprox(r), 0) });
    const children = await db.getAll('children');
    const acts = await db.getAll('activities');
    const projs = await db.getAll('projects');
    out.push({ key: 'lain', label: 'Data anak/kegiatan/proyek',
      n: children.length + acts.length + projs.length,
      bytes: children.reduce((s: number, r) => s + jsonApprox(r), 0)
        + acts.reduce((s: number, r) => s + jsonApprox(r), 0)
        + projs.reduce((s: number, r) => s + jsonApprox(r), 0) });
    const tu = await db.getAllKeys('thumbUse');
    out.push({ key: 'thumbUse', label: 'Catatan usia thumbnail (LRU)', n: tu.length, bytes: thumbUseApprox(tu.length) });
    return out;
  } catch { return []; }
}

/** Basis data sampingan (R30/R31/R32) — pakai fungsi siap yang menelan error. */
export async function sdSideDbs(): Promise<SdBucket[]> {
  const out: SdBucket[] = [];
  const ocr = await ocrAll();
  out.push({ key: 'ocr', label: 'Korpus teks OCR (R30)', n: ocr.length,
    bytes: ocr.reduce((s: number, e) => s + jsonApprox(e), 0) });
  const ph = await phAll();
  out.push({ key: 'phash', label: 'Indeks foto kembar (R31)', n: ph.length,
    bytes: ph.reduce((s: number, e) => s + jsonApprox(e), 0) });
  const sl = await slAll();
  out.push({ key: 'slabels', label: 'Label pintar (R32)', n: sl.length,
    bytes: sl.reduce((s: number, e) => s + jsonApprox(e), 0) });
  return out;
}

/** Cache vektor 'r27-smart' store 'emb' — dibuka langsung read-only.
 *  Bila DB belum ada, onupgradeneeded MENGABORTKAN transaksi supaya
 *  pengukuran tidak pernah membuat basis data baru. */
export function sdEmb(): Promise<{ n: number; bytes: number }> {
  return new Promise((res) => {
    let done = false;
    const finish = () => { if (!done) { done = true; res({ n: 0, bytes: 0 }); } };
    let n = 0, bytes = 0, ended = false;
    const ok = () => { if (!ended) { ended = true; res({ n, bytes }); } };
    try {
      const rq = indexedDB.open('r27-smart', 1);
      rq.onerror = () => finish();
      rq.onupgradeneeded = () => { try { rq.transaction?.abort(); } catch { /* */ } finish(); };
      rq.onsuccess = () => {
        const db = rq.result;
        try {
          const cur = db.transaction('emb', 'readonly').objectStore('emb').openCursor();
          cur.onsuccess = () => {
            const c: any = cur.result;
            if (!c) { ok(); return; }
            n++; bytes += embApprox(c.value);
            c.continue();
          };
          cur.onerror = () => finish();
        } catch { finish(); }
      };
    } catch { finish(); }
  });
}

/** Cache Storage (aplikasi PWA + model AI). Ukuran dari header
 *  content-length (cache.put menyimpan header respons); fallback membaca
 *  blob satu per satu bila header absen. */
export async function sdCaches(): Promise<SdBucket[]> {
  const out: SdBucket[] = [];
  try {
    if (typeof caches === 'undefined') return out;
    const names = await caches.keys();
    for (const name of names) {
      const c = await caches.open(name);
      const rs: ReadonlyArray<{ headers: { get(k: string): string | null }; blob(): Promise<{ size: number }> }>
        = await c.matchAll();
      let n = 0, bytes = 0;
      for (const r of rs) {
        const cl = Number(r.headers.get('content-length') || 0);
        if (cl > 0) bytes += cl;
        else { try { bytes += (await r.blob()).size; } catch { /* */ } }
        n++;
      }
      out.push({ key: 'cache:' + name, label: sdCacheLabel(name), n, bytes });
    }
  } catch { /* */ }
  return out;
}

/** localStorage (pengaturan, sesi, cache folder) — perangkat-lebar. */
export function sdLocalStorage(): { n: number; bytes: number } {
  try {
    let n = 0, bytes = 0;
    for (let i = 0; i < localStorage.length; i++) {
      const k = localStorage.key(i);
      if (k == null) continue;
      const v = localStorage.getItem(k) ?? '';
      bytes += new Blob([k + v]).size;
      n++;
    }
    return { n, bytes };
  } catch { return { n: 0, bytes: 0 }; }
}

/** Kumpulkan semuanya (paralel) + komposisi cloud dari data foto. */
export async function collectSd(photos: PhotoRec[]): Promise<SdReport> {
  const [opfs, main, side, emb, cacheB, est] = await Promise.all([
    sdOpfsPhotos(),
    sdMainDb(),
    sdSideDbs(),
    sdEmb(),
    sdCaches(),
    (async () => { try { return await (navigator as any).storage?.estimate?.(); } catch { return undefined; } })(),
  ]);
  const ls = sdLocalStorage();
  const buckets: SdBucket[] = [
    { key: 'opfs', label: 'Foto penuh di perangkat (OPFS)', n: opfs.n, bytes: opfs.bytes },
    ...main, ...side,
    { key: 'emb', label: 'Vektor mesin pencari pintar (R27)', n: emb.n, bytes: emb.bytes },
    ...cacheB,
    { key: 'ls', label: 'Pengaturan & sesi (localStorage)', n: ls.n, bytes: ls.bytes },
  ];
  const { sorted, mapped } = summarizeBuckets(buckets);
  const usage = typeof est?.usage === 'number' ? est.usage : undefined;
  const quota = typeof est?.quota === 'number' ? est.quota : undefined;
  return {
    buckets: sorted, mapped,
    est: { usage, quota },
    other: otherBytes(usage, mapped),
    cloud: cloudStats(photos),
    at: Date.now(),
  };
}
