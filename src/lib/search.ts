import { editDistance } from '../../shared/validation';
import type { PhotoRec } from './types';

export const norm = (s: string) => s.toLowerCase().replace(/\s+/g, ' ').trim();

/** Penanda khusus filter "tanpa project" (karakter yang tak mungkin diketik pengguna). */
export const NOPROJ = '\u0000';

export function tokenize(q: string): string[] {
  return norm(q).split(' ').filter(Boolean);
}

export interface Filters {
  tokens: string[];
  className: string;   // '' = semua
  project: string;     // '' = semua; NOPROJ = tanpa project
  device: string;      // deviceId; '' = semua
  from: number | null; // inklusif (ms)
  to: number | null;   // eksklusif (ms)
}

function fields(p: PhotoRec): string[] {
  return [p.childName, ...(p.extraNames ?? []), p.className, p.activityName, p.note ?? '', p.deviceLabel, p.filename].map(norm).filter(Boolean); // R47: nama tambahan ikut dicari
}

function tokenInField(t: string, f: string): boolean {
  if (f.includes(t)) return true;
  if (t.length < 3) return false;
  const maxd = t.length >= 5 ? 2 : 1; // toleransi salah ketik: 1–2 huruf
  for (const w of f.split(' ')) {
    if (w.length < 3 || Math.abs(w.length - t.length) > maxd) continue;
    // R78: DP berpita + berhenti dini — keputusan d <= maxd tetap identik,
    // biaya turun dari O(len²) ke O(len × maxd) per kata.
    if (editDistance(w, t, maxd) <= maxd) return true;
  }
  return false;
}

export function photoMatches(p: PhotoRec, f: Filters, ocrTexts?: Map<string, string>, index?: SearchIndex): boolean {
  if (f.className && p.className !== f.className) return false;
  if (f.project === NOPROJ) { if (p.activityName) return false; }
  else if (f.project && p.activityName !== f.project) return false;
  if (f.device && p.deviceId !== f.device) return false;
  if (f.from != null && p.capturedAt < f.from) return false;
  if (f.to != null && p.capturedAt >= f.to) return false;
  return tokensMatch(p, f.tokens, ocrTexts?.get(p.id), index?.get(p.id));
}

/** R78: entri indeks pencarian per foto — blob teks gabungan (field + OCR)
 *  untuk uji substring murah, dan himpunan kata untuk uji fuzzy murah. */
export interface SearchEntry { blob: string; words: Set<string> }
export type SearchIndex = Map<string, SearchEntry>;

/** R78: bangun indeks pencarian SEKALI per daftar foto (bukan per ketukan).
 *  Keanggotaan kata juga mengisi univers kata global — dasar perhitungan
 *  fuzzy per token yang di-cache (lihat fuzzyWords). */
export function buildSearchIndex(photos: PhotoRec[], ocrTexts?: Map<string, string>): SearchIndex {
  const idx: SearchIndex = new Map();
  for (const p of photos) {
    const blob = searchText(p, ocrTexts?.get(p.id));
    const words = new Set<string>();
    for (const w of blob.split(' ')) {
      if (w) words.add(w);
      if (w.length >= 3) UNIVERSE.add(w); // kata <3 huruf tak pernah bisa fuzzy
    }
    idx.set(p.id, { blob, words });
  }
  if (UNIVERSE.size > 50_000) { UNIVERSE.clear(); FUZZY_CACHE.clear(); } // jaga memori
  return idx;
}

/** Univers kata indeks terakhir (modul-level: kata fuzzy dihitung sekali per
 *  token dan di-cache; daftar foto berubah jarang dibanding ketikan pengguna). */
const UNIVERSE = new Set<string>();
const FUZZY_CACHE = new Map<string, Set<string>>();

/** Semua kata univers yang berjarak edit <= maxd dari token (dengan penjaga
 *  yang PERSIS sama seperti tokenInField: token >= 3, kata >= 3, beda panjang
 *  <= maxd). Hasil di-cache — dihitung sekali per token per daftar kata. */
function fuzzyWords(t: string, maxd: number): Set<string> {
  const hit = FUZZY_CACHE.get(t);
  if (hit) return hit;
  const out = new Set<string>();
  if (t.length >= 3) {
    for (const w of UNIVERSE) {
      if (w.length < 3 || Math.abs(w.length - t.length) > maxd) continue;
      if (editDistance(w, t, maxd) <= maxd) out.add(w);
    }
  }
  if (FUZZY_CACHE.size > 500) FUZZY_CACHE.clear(); // jaga memori antar sesi cari
  FUZZY_CACHE.set(t, out);
  return out;
}

/** R78: blob teks gabungan satu foto (field + OCR) untuk jalur cepat pencarian.
 *  Dibangun SEKALI per foto per daftar (dipakai berulang tiap ketukan kata),
 *  bukan berulang kali seperti pemanggilan fields() di tokensMatch lama. */
export function searchText(p: PhotoRec, ocrText?: string): string {
  const fs = fields(p);
  if (ocrText) fs.push(norm(ocrText));
  return fs.join(' ');
}

/**
 * R78: pencocokan token BERJALUR CEPAT — keputusan PERSIS sama dengan jalur
 * lama (fields + edit distance per foto), urutan evaluasinya saja yang cerdas:
 *   1. Uji substring (includes) di blob gabungan — jauh lebih murah.
 *   2. Fuzzy dihitung SEKALI PER TOKEN di atas univers kata (di-cache), lalu
 *      tiap foto cukup cek keanggotaan himpunan kata miliknya.
 * Hasil identik: fuzzy hanya MENAMBAH kecocokan; substring persis selalu benar.
 */
export function tokensMatch(p: PhotoRec, tokens: string[], ocrText?: string, entry?: SearchEntry): boolean {
  if (!tokens.length) return true;
  if (entry) {
    // Jalur cepat = keputusan PENUH yang setara dgn jalur lambat:
    //  - substring: token tanpa spasi tak bisa melewati batas field, jadi
    //    includes di blob gabungan ≡ includes di tiap field.
    //  - fuzzy: tokenInField menguji kata-kata tiap field; gabungan kata semua
    //    field (+OCR) = entry.words, dan hasil fuzzy per kata dihitung sekali
    //    per token (fuzzyWords, cache) — bukan per foto.
    for (const t of tokens) {
      if (entry.blob.includes(t)) continue;
      const maxd = t.length >= 5 ? 2 : 1; // toleransi salah ketik: 1–2 huruf
      const wset = fuzzyWords(t, maxd);
      let ok = false;
      for (const w of entry.words) if (wset.has(w)) { ok = true; break; }
      if (!ok) return false;
    }
    return true;
  }
  // Tanpa indeks (pemanggil lama/tes): jalur lambat semula.
  const fs = fields(p);
  if (ocrText) fs.push(norm(ocrText)); // R30: teks OCR foto ikut dicari
  return tokens.every((t) => fs.some((f) => tokenInField(t, f)));
}

const STATUS_RANK: Record<PhotoRec['state'], number> = {
  upload_failed: 0, quota_blocked: 1, needs_review: 2, ready_to_upload: 3, uploading: 4, synced: 5, delete_pending: 6,
};

export type SortKey = 'captured' | 'name' | 'class' | 'size' | 'device' | 'status';
export type SortDir = 'asc' | 'desc';

const cmpStr = (a: string, b: string) => a.localeCompare(b, 'id');

export function sortPhotos(list: PhotoRec[], key: SortKey, dir: SortDir): PhotoRec[] {
  const mul = dir === 'asc' ? 1 : -1;
  return [...list].sort((a, b) => {
    let r = 0;
    switch (key) {
      case 'captured': r = a.capturedAt - b.capturedAt; break;
      case 'name': r = cmpStr(a.childName || a.activityName || '~~', b.childName || b.activityName || '~~'); break;
      case 'class': r = cmpStr(a.className, b.className) || cmpStr(a.childName, b.childName); break;
      case 'size': r = a.size - b.size; break;
      case 'device': r = cmpStr(a.deviceLabel || a.deviceId, b.deviceLabel || b.deviceId); break;
      case 'status': r = STATUS_RANK[a.state] - STATUS_RANK[b.state]; break;
    }
    if (r === 0) r = a.capturedAt - b.capturedAt; // pemecah seri yang stabil
    return r * mul;
  });
}
