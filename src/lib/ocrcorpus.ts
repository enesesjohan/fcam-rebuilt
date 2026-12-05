// R30: korpus teks OCR — hasil "Baca teks di foto" (R26) bisa DISIMPAN agar
// teksnya ikut dicari oleh kotak pencarian galeri. Penyimpanan: IndexedDB
// TERPISAH 'sekolah-lens-ocr' (store 'corpus', keyPath 'id' = id foto)
// supaya basis data utama ('sekolah-lens' v3) tidak perlu migrasi versi dan
// rollback R30 bersih tanpa jejak. Janji R26 tetap berlaku: teks TIDAK
// diunggah — murni lokal per perangkat (tidak ikut sinkron D1, tidak ikut
// ekspor, tidak terlihat di perangkat lain).
import { openDB, type DBSchema, type IDBPDatabase } from 'idb';
import type { PhotoRec } from './types';

export interface OcrEntry {
  id: string;        // = PhotoRec.id
  accountId: string; // pemilik entri — pembersungan yatim dibatasi akun ini
  text: string;      // teks OCR (maks OCR_TEXT_MAX karakter)
  words: number;     // jumlah kata (label jujur di UI)
  at: number;        // waktu simpan (ms)
}

interface OcrSchema extends DBSchema { corpus: { key: string; value: OcrEntry } }

let ocrDb: Promise<IDBPDatabase<OcrSchema>> | null = null;
const getOcrDb = () => (ocrDb ??= openDB<OcrSchema>('sekolah-lens-ocr', 1, {
  upgrade(db) { db.createObjectStore('corpus', { keyPath: 'id' }); },
}));

// ---- bus perubahan (pola db.ts: komponen memuat ulang saat berubah) ----
const bus = new EventTarget();
const emitOcrChange = () => bus.dispatchEvent(new Event('change'));
export function onOcrChange(fn: () => void) {
  bus.addEventListener('change', fn);
  return () => bus.removeEventListener('change', fn);
}

// ============ fungsi murni (ada unit test) ============

export const OCR_TEXT_MAX = 8000;  // batas teks per foto
export const OCR_BULK_MAX = 200;   // maks foto per putaran "bangun indeks"

export interface OcrSummary { words: number; chars: number; lines: number }
export function ocrSummary(text: string): OcrSummary {
  const t = text.trim();
  return { words: t ? t.split(/\s+/).length : 0, chars: t.length, lines: t ? t.split('\n').length : 0 };
}

export interface OcrSavePlan { ok: boolean; reason?: string; entry?: OcrEntry }
export function planOcrSave(id: string, accountId: string, text: string, now = Date.now()): OcrSavePlan {
  if (!id || !accountId) return { ok: false, reason: 'Foto tidak dikenal — buka ulang fotonya lalu coba lagi.' };
  const t = text.trim();
  if (!t) return { ok: false, reason: 'Teksnya kosong — tidak ada yang bisa disimpan.' };
  if (t.length > OCR_TEXT_MAX) return { ok: false, reason: 'Teks terlalu panjang (maks ' + OCR_TEXT_MAX + ' karakter).' };
  return { ok: true, entry: { id, accountId, text: t, words: ocrSummary(t).words, at: now } };
}

/** Pilih target putaran "bangun indeks": hanya foto (bukan video/audio),
 *  belum terindeks, belum terhapus. Urut mengikuti daftar (terbaru dulu).
 *  cloud = foto yang tinggal di cloud (perlu unduhan sementara). */
export interface OcrTargets { targets: PhotoRec[]; local: number; cloud: number; capped: boolean }
export function pickOcrTargets(photos: PhotoRec[], indexed: Set<string>, cap = OCR_BULK_MAX): OcrTargets {
  const cand = photos.filter((p) => p.kind === 'photo' && p.state !== 'delete_pending' && !indexed.has(p.id));
  const targets = cand.slice(0, cap);
  let local = 0;
  let cloud = 0;
  for (const p of targets) {
    if (p.state === 'synced' && p.loc === 'none') cloud++;
    else local++;
  }
  return { targets, local, cloud, capped: cand.length > cap };
}

// ============ IndexedDB (semua kegagalan ditelan: korpus opsional) ============

export async function ocrAll(): Promise<OcrEntry[]> {
  try { return await (await getOcrDb()).getAll('corpus'); } catch { return []; }
}
export async function ocrSave(entry: OcrEntry): Promise<void> {
  await (await getOcrDb()).put('corpus', entry);
  emitOcrChange();
}
export async function ocrDelete(id: string): Promise<void> {
  await (await getOcrDb()).delete('corpus', id);
  emitOcrChange();
}
/** Buang entri akun ini yang fotonya sudah tidak ada (aman lintas akun —
 *  entri akun lain tidak disentuh). Meng-emit perubahan hanya bila ada
 *  yang dibuang supaya tidak memicu ulang memuat tanpa henti. */
export async function ocrPrune(accountId: string, validIds: Set<string>): Promise<number> {
  try {
    const db = await getOcrDb();
    const all: OcrEntry[] = await db.getAll('corpus');
    const dead = all.filter((e) => e.accountId === accountId && !validIds.has(e.id));
    for (const e of dead) await db.delete('corpus', e.id);
    if (dead.length) emitOcrChange();
    return dead.length;
  } catch { return 0; }
}
