// R31: indeks pHash — "sidik jari visual" foto untuk menandai foto kembar
// (duplikat persis maupun nyaris sama: retake, dobel unggah, salinan
// terkompres ulang). Penyimpanan: IndexedDB TERPISAH 'sekolah-lens-phash'
// (store 'hashes', keyPath 'id' = id foto) supaya basis data utama
// ('sekolah-lens' v3) tidak perlu migrasi versi dan rollback R31 bersih
// tanpa jejak. Janji privasi sama seperti R26/R30: hash dihitung DI
// PERANGKAT dan TIDAK diunggah — murni lokal per perangkat (tidak ikut
// sinkron D1, tidak ikut ekspor, tidak terlihat di perangkat lain).
import { openDB, type DBSchema, type IDBPDatabase } from 'idb';
import type { PhotoRec } from './types';

export interface PhEntry {
  id: string;        // = PhotoRec.id
  accountId: string; // pemilik entri — pembersihan yatim dibatasi akun ini
  hash: string;      // pHash 64-bit dalam 16 heksadesimal kecil
  at: number;        // waktu hitung (ms)
}

interface PhSchema extends DBSchema { hashes: { key: string; value: PhEntry } }

let phDb: Promise<IDBPDatabase<PhSchema>> | null = null;
const getPhDb = () => (phDb ??= openDB<PhSchema>('sekolah-lens-phash', 1, {
  upgrade(db) { db.createObjectStore('hashes', { keyPath: 'id' }); },
}));

// ---- bus perubahan (pola db.ts / ocrcorpus.ts: komponen memuat ulang saat berubah) ----
const bus = new EventTarget();
const emitPhChange = () => bus.dispatchEvent(new Event('change'));
export function onPhChange(fn: () => void) {
  bus.addEventListener('change', fn);
  return () => bus.removeEventListener('change', fn);
}

// ============ fungsi murni (ada unit test) ============

export const PH_DUP_MAX = 6;    // jarak hamming <= 6 dianggap kembar
export const PH_BULK_MAX = 200; // maks foto per putaran "indeks kembar"
export const PH_HEX_LEN = 16;   // 64 bit = 16 hex

/** Popcount per-nibble untuk hamming cepat pada string hex. */
const NIB: number[] = [0, 1, 1, 2, 1, 2, 2, 3, 1, 2, 2, 3, 2, 3, 3, 4];

/** Jarak hamming dua hash hex 64-bit. Panjang beda / bukan hex kecil = 65
 *  (pasti "jauh" — tak mungkin dianggap kembar). */
export function hammingHex(a: string, b: string): number {
  if (a.length !== PH_HEX_LEN || b.length !== PH_HEX_LEN) return 65;
  let d = 0;
  for (let i = 0; i < PH_HEX_LEN; i++) {
    const x = a.charCodeAt(i), y = b.charCodeAt(i);
    const xa = x >= 48 && x <= 57 ? x - 48 : x >= 97 && x <= 102 ? x - 87 : -1;
    const ya = y >= 48 && y <= 57 ? y - 48 : y >= 97 && y <= 102 ? y - 87 : -1;
    if (xa < 0 || ya < 0) return 65;
    d += NIB[xa ^ ya];
  }
  return d;
}

// ---- DCT-II separable 32x32 -> ambil blok kiri-atas 8x8 (frekuensi rendah) ----
const S = 32, B = 8;
const COS = (() => {
  const t = new Float64Array(S * S);
  for (let x = 0; x < S; x++) for (let u = 0; u < S; u++) t[x * S + u] = Math.cos(((2 * x + 1) * u * Math.PI) / (2 * S));
  return t;
})();

/** pHash dari deret intensitas abu-abu 32x32 (urut baris). Murni — unit test
 *  memakai ini langsung tanpa kanvas. Alur: DCT-II baris+lajur -> blok 8x8
 *  frekuensi rendah -> median 64 koefisien -> bit (koef > median) -> 16 hex. */
export function phashFromGray(gray: ArrayLike<number>): string {
  if (!gray || gray.length !== S * S) return '';
  // DCT baris: tmp[y][u] = sum_x gray[y][x] * COS[x][u]
  const tmp = new Float64Array(S * S);
  for (let y = 0; y < S; y++) {
    const row = y * S;
    for (let u = 0; u < S; u++) {
      let s = 0;
      for (let x = 0; x < S; x++) s += gray[row + x] * COS[x * S + u];
      tmp[row + u] = s;
    }
  }
  // DCT lajur (cukup v < 8): dct[v][u] = sum_y tmp[y][u] * COS[y][v]
  const dct = new Float64Array(B * B);
  for (let v = 0; v < B; v++) for (let u = 0; u < B; u++) {
    let s = 0;
    for (let y = 0; y < S; y++) s += tmp[y * S + u] * COS[y * S + v];
    dct[v * B + u] = s;
  }
  // median 64 koefisien (rata-rata dua nilai tengah)
  const sorted = Array.from(dct).sort((a, b) => a - b);
  const med = (sorted[31] + sorted[32]) / 2;
  // bit -> hex (MSB dulu)
  let hex = '';
  for (let i = 0; i < B * B; i += 4) {
    let n = 0;
    for (let j = 0; j < 4; j++) n = (n << 1) | (dct[i + j] > med ? 1 : 0);
    hex += n.toString(16);
  }
  return hex;
}

/** Hitung pHash dari Blob foto: kecilkan ke 32x32 abu-abu (luma rec.601)
 *  lalu phashFromGray. Gagal decode (berkas rusak / bukan gambar) -> ''
 *  (pemanggil menghitungnya sebagai gagal, bukan kembar). */
export async function computePhash(blob: Blob): Promise<string> {
  try {
    const bmp = await createImageBitmap(blob);
    try {
      const c = document.createElement('canvas');
      c.width = S; c.height = S;
      const ctx = c.getContext('2d', { willReadFrequently: true });
      if (!ctx) return '';
      ctx.drawImage(bmp, 0, 0, S, S);
      const d = ctx.getImageData(0, 0, S, S).data;
      const gray = new Array<number>(S * S);
      for (let i = 0; i < S * S; i++) gray[i] = 0.299 * d[i * 4] + 0.587 * d[i * 4 + 1] + 0.114 * d[i * 4 + 2];
      return phashFromGray(gray);
    } finally { bmp.close(); }
  } catch { return ''; }
}

/** Rencana simpan (validasi murni). */
export interface PhSavePlan { ok: boolean; reason?: string; entry?: PhEntry }
export function planPhSave(id: string, accountId: string, hash: string, now = Date.now()): PhSavePlan {
  if (!id || !accountId) return { ok: false, reason: 'Foto tidak dikenal — buka ulang fotonya lalu coba lagi.' };
  if (!/^[0-9a-f]{16}$/.test(hash)) return { ok: false, reason: 'Sidik jari foto tidak valid.' };
  return { ok: true, entry: { id, accountId, hash, at: now } };
}

/** Pilih target putaran "indeks kembar": hanya foto (bukan video/audio),
 *  belum terindeks, belum terhapus. Urut mengikuti daftar (terbaru dulu).
 *  cloud = foto yang tinggal di cloud (perlu unduhan sementara).
 *  (Pola pickOcrTargets R30.) */
export interface PhTargets { targets: PhotoRec[]; local: number; cloud: number; capped: boolean }
export function pickPhTargets(photos: PhotoRec[], indexed: Set<string>, cap = PH_BULK_MAX): PhTargets {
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

/** Grup foto kembar dari peta id->hash: union-find atas pasangan berjarak
 *  hamming <= maxDist. Hasil: id -> array anggota grupnya (TERMASUK diri
 *  sendiri), HANYA untuk grup beranggota >= 2; foto tanpa kembar tidak
 *  dimasukkan. Semua anggota satu grup memetakan ke array yang sama —
 *  hemat memori dan gampang dipakai untuk badge "xN" + daftar kembar. */
export function twinGroups(hashes: Map<string, string>, maxDist = PH_DUP_MAX): Map<string, string[]> {
  const ids = [...hashes.keys()];
  const parent = new Map<string, string>(ids.map((id) => [id, id]));
  const find = (x: string): string => {
    let r = x;
    while (parent.get(r) !== r) r = parent.get(r)!;
    let c = x;
    while (c !== r) { const n = parent.get(c)!; parent.set(c, r); c = n; }
    return r;
  };
  for (let i = 0; i < ids.length; i++) {
    const hi = hashes.get(ids[i])!;
    for (let j = i + 1; j < ids.length; j++) {
      if (find(ids[i]) === find(ids[j])) continue;
      if (hammingHex(hi, hashes.get(ids[j])!) <= maxDist) {
        const a = find(ids[i]), b = find(ids[j]);
        if (a !== b) parent.set(a, b);
      }
    }
  }
  const groups = new Map<string, string[]>();
  for (const id of ids) {
    const r = find(id);
    let g = groups.get(r);
    if (!g) { g = []; groups.set(r, g); }
    g.push(id);
  }
  const out = new Map<string, string[]>();
  for (const g of groups.values()) if (g.length >= 2) for (const id of g) out.set(id, g);
  return out;
}

// ============ IndexedDB (semua kegagalan ditelan: indeks opsional) ============

export async function phAll(): Promise<PhEntry[]> {
  try { return await (await getPhDb()).getAll('hashes'); } catch { return []; }
}
export async function phSave(entry: PhEntry): Promise<void> {
  await (await getPhDb()).put('hashes', entry);
  emitPhChange();
}
export async function phDelete(id: string): Promise<void> {
  await (await getPhDb()).delete('hashes', id);
  emitPhChange();
}
/** Buang entri akun ini yang fotonya sudah tidak ada (aman lintas akun —
 *  entri akun lain tidak disentuh). Emit hanya bila ada yang dibuang
 *  supaya tidak memicu ulang memuat tanpa henti. (Pola ocrPrune R30.) */
export async function phPrune(accountId: string, validIds: Set<string>): Promise<number> {
  try {
    const db = await getPhDb();
    const all: PhEntry[] = await db.getAll('hashes');
    const dead = all.filter((e) => e.accountId === accountId && !validIds.has(e.id));
    for (const e of dead) await db.delete('hashes', e.id);
    if (dead.length) emitPhChange();
    return dead.length;
  } catch { return 0; }
}
