// R32: label pintar — saran label otomatis per foto (mis. upacara,
// menggambar, dokumen) dari teks yang tersedia: nama anak | kelas | project
// | catatan | nama berkas (passageText R27) + korpus teks OCR R30 bila ada.
// Kemiripan makna dihitung mesin E5 R27 DI PERANGKAT ini; label TIDAK
// diunggah — penyimpanan IndexedDB TERPISAH 'sekolah-lens-slabels' (store
// 'labels', keyPath 'id' = id foto) supaya basis data utama tidak migrasi
// dan rollback R32 bersih tanpa jejak. Tanpa unduhan blob/foto: label bekerja
// murni dari teks yang sudah ada di perangkat.
import { openDB, type DBSchema, type IDBPDatabase } from 'idb';
import type { PhotoRec } from './types';
import { cosine, passageText, textHash } from './semantic';

export interface SlEntry {
  id: string;        // = PhotoRec.id
  accountId: string; // pemilik entri — pembersihan yatim dibatasi akun ini
  labels: string[];  // label terpilih (anggota SL_VOCAB; kosong = dianalisis, tak ada yang cocok)
  h: string;         // textHash teks sumber — penanda "teks berubah, label kedaluwarsa"
  at: number;        // waktu simpan (ms)
}

interface SlSchema extends DBSchema { labels: { key: string; value: SlEntry } }

let slDb: Promise<IDBPDatabase<SlSchema>> | null = null;
const getSlDb = () => (slDb ??= openDB<SlSchema>('sekolah-lens-slabels', 1, {
  upgrade(db) { db.createObjectStore('labels', { keyPath: 'id' }); },
}));

// ---- bus perubahan (pola db.ts: komponen memuat ulang saat berubah) ----
const bus = new EventTarget();
const emitSlChange = () => bus.dispatchEvent(new Event('change'));
export function onSlChange(fn: () => void) {
  bus.addEventListener('change', fn);
  return () => bus.removeEventListener('change', fn);
}

// ============ fungsi murni (ada unit test) ============

/** Kosakata label tetap (alfabetis) — saran selalu dari daftar ini. */
export const SL_VOCAB: readonly string[] = [
  'belajar', 'berdoa', 'bermain', 'buku', 'dokumen', 'eksperimen', 'kelas',
  'kostum', 'lapangan', 'mainan', 'makan', 'membaca', 'menari', 'menggambar',
  'menulis', 'menyanyi', 'mewarnai', 'minum', 'papan tulis', 'pengumuman',
  'pentas', 'praktik', 'rapor', 'senam', 'seragam', 'sertifikat',
  'spanduk', 'tidur siang', 'tugas', 'ujian', 'upacara',
];
const SL_SET = new Set<string>(SL_VOCAB);

export const SL_MIN_SIM = 0.55;  // ambang kemiripan (sama dgn SEM_MIN_SIM R27)
export const SL_TOP = 4;         // maks label per foto
export const SL_BULK_MAX = 200;  // maks foto per putaran "label pintar"
export const SL_OCR_USE = 1200;  // potongan teks OCR yang dipakai (hindari input super panjang ke model)

/** Teks sumber label: metadata foto + potongan teks OCR (bila ada). */
export function slText(p: Pick<PhotoRec, 'childName' | 'className' | 'activityName' | 'note' | 'filename'>, ocrText: string): string {
  const meta = passageText(p);
  const ocr = (ocrText ?? '').trim().slice(0, SL_OCR_USE);
  if (meta && ocr) return meta + ' | ' + ocr;
  return ocr || meta;
}

export interface SlSuggestion { label: string; sim: number }
/** Saran label: kosinus vektor foto vs tiap vektor label, ambang minSim,
 *  terurut mirip -> kurang lalu alfabetis, dipotong `top`. Murni. */
export function labelSuggestions(vec: Float32Array, labelVecs: Float32Array[], vocab: readonly string[], minSim: number, top: number): SlSuggestion[] {
  const out: SlSuggestion[] = [];
  if (!vec || !vec.length) return out;
  const n = Math.min(vocab.length, labelVecs.length);
  for (let i = 0; i < n; i++) {
    const lv = labelVecs[i];
    if (!lv || !lv.length) continue;
    const sim = cosine(vec, lv);
    if (sim >= minSim) out.push({ label: vocab[i], sim });
  }
  out.sort((a, b) => (b.sim - a.sim) || a.label.localeCompare(b.label));
  return out.slice(0, Math.max(0, top));
}

export interface SlSavePlan { ok: boolean; reason?: string; entry?: SlEntry }
/** Rencana simpan: label HARUS anggota kosakata, dibersihkan & didedup,
 *  dipotong SL_TOP. labels kosong BOLEH (= sudah dianalisis, tak ada yang
 *  cocok — supaya tidak dihitung ulang tiap putaran). srcText wajib ada. */
export function planSlSave(id: string, accountId: string, labels: string[], srcText: string, now = Date.now()): SlSavePlan {
  if (!id || !accountId) return { ok: false, reason: 'Foto tidak dikenal — buka ulang fotonya lalu coba lagi.' };
  const txt = (srcText ?? '').trim();
  if (!txt) return { ok: false, reason: 'Tidak ada teks untuk dianalisis — isi catatan atau jalankan Indeks teks dulu.' };
  const uniq: string[] = [];
  for (const l of labels ?? []) {
    if (typeof l !== 'string') return { ok: false, reason: 'Label tidak valid.' };
    const t = l.trim();
    if (!t) continue;
    if (!SL_SET.has(t)) return { ok: false, reason: `Label "${t.slice(0, 24)}" tidak dikenal.` };
    if (!uniq.includes(t)) uniq.push(t);
  }
  if (uniq.length > SL_TOP) uniq.length = SL_TOP;
  return { ok: true, entry: { id, accountId, labels: uniq, h: textHash(txt), at: now } };
}

/** Pilih target putaran "label pintar": foto (bukan video/audio), belum
 *  dianalisis, belum terhapus, dan PUNYA teks sumber. Tidak ada kolom cloud —
 *  label dari teks, bukan blob (foto cloud pun tak perlu diunduh). */
export interface SlTargets { targets: PhotoRec[]; noText: number; capped: boolean }
export function pickSlTargets(photos: PhotoRec[], indexed: Set<string>, ocrTexts: Map<string, string>, cap = SL_BULK_MAX): SlTargets {
  let noText = 0;
  const cand: PhotoRec[] = [];
  for (const p of photos) {
    if (p.kind !== 'photo' || p.state === 'delete_pending' || indexed.has(p.id)) continue;
    if (!slText(p, ocrTexts.get(p.id) ?? '')) { noText++; continue; }
    cand.push(p);
  }
  return { targets: cand.slice(0, cap), noText, capped: cand.length > cap };
}

// ============ IndexedDB (semua kegagalan ditelan: label opsional) ============

export async function slAll(): Promise<SlEntry[]> {
  try { return await (await getSlDb()).getAll('labels'); } catch { return []; }
}
export async function slSave(entry: SlEntry): Promise<void> {
  await (await getSlDb()).put('labels', entry);
  emitSlChange();
}
export async function slDelete(id: string): Promise<void> {
  await (await getSlDb()).delete('labels', id);
  emitSlChange();
}
/** Buang entri akun ini yang fotonya sudah tidak ada (aman lintas akun).
 *  Meng-emit perubahan hanya bila ada yang dibuang. */
export async function slPrune(accountId: string, validIds: Set<string>): Promise<number> {
  try {
    const db = await getSlDb();
    const all: SlEntry[] = await db.getAll('labels');
    const dead = all.filter((e) => e.accountId === accountId && !validIds.has(e.id));
    for (const e of dead) await db.delete('labels', e.id);
    if (dead.length) emitSlChange();
    return dead.length;
  } catch { return 0; }
}
