// R27: pencarian pintar galeri (semantik) — AI bekerja DI PERANGKAT.
// Model multilingual-e5-small (kuantisasi q8, 118 MB) + kamus tokenizer
// (17 MB) + mesin transformers.js 4.3.1 (0,6 MB; ONNX Runtime 1.30
// ter-embed di dalamnya).
//
// R28 (PERBAIKAN RUT): R27 gagal memuat mesin di perangkat nyata dgn
// error "Cannot read properties of undefined (reading 'tokenizer_class')"
// — tiga akar masalah (semua TERVERIFIKASI end-to-end di sandbox browser
// dgn aset produksi yang sama persis):
//   1. transformers.js 4.3.1 MENOLAK URL relatif: env.remoteHost '' membuat
//      URL jadi '/api/models/e5/...' — pemeriksa keberadaan berkas v4
//      langsung anggap tak-ada TANPA request apa pun -> daftar berkas
//      kosong -> tokenizer_config undefined -> crash. FIX: remoteHost
//      WAJIB origin absolut (window.location.origin + '/').
//   2. Konfigurasi wasm di v4 ada di env.backends.onnx.wasm (TANPA .env
//      di tengah) — jalur R27 salah sehingga wasmPaths tak pernah
//      diterapkan.
//   3. transformers.js v4: keluaran tokenizer = Tensor (punya .data),
//      bukan array — Array.from(tensor) menghasilkan kosong. FIX: berkas
//      .mjs + .wasm ORT 1.30 varian ASYNCIFY di-host R2 (R28 menambah
//      2 entri daftar putih worker; total unduhan pertama jadi +-163 MB),
//      dan model() dipanggil dgn keluaran tokenizer LANGSUNG (cara resmi).
// Seluruh aset tetap di-host sendiri di R2 lewat rute publik /api/models/*
// (pola R24-R27): TANPA CDN pihak ketiga dan TANPA dependensi npm baru.
//
// Teks yang diindeks = nama anak + kelas + project + catatan + nama
// berkas (sama seperti pencarian biasa). Teks TIDAK diunggah: mengindeks
// & mencari terjadi di perangkat ini. Hasil indeks per item disimpan di
// IndexedDB (r27-smart) supaya pencarian berikutnya tak menghitung ulang.
//
// Rantai pemuatan (semuanya same-origin, cache HTTP immutable 1 thn):
//   1. /api/models/transformers.min.js          (0,6 MB) — API utas-utama,
//      di-import dinamis (pola cutout.ts / ocr.ts).
//   2. /api/models/e5/config.json + tokenizer_config.json (kecil)
//   3. /api/models/e5/tokenizer.json            (17 MB)
//   4. /api/models/e5/onnx/model_quantized.onnx (118 MB — tahap terlama)
//   5. /api/models/ort-wasm-simd-threaded.asyncify.mjs + .wasm (26,5 MB)
//      — R28: varian asyncify yang diminta transformers.js 4.3.1 (berbeda
//      dari varian R24 yang dipakai Potong latar).
// Pemakai pertama mengunduh +-163 MB — selanjutnya cepat (ter-cache).
import type { PhotoRec } from './types';

// ---- URL lewat konstanta string (bundler tak ikutkan) — pola cutout.ts ----
const TJS_URL = '/api/models/transformers.min.js';
const E5_ID = 'e5'; // from_pretrained('e5') -> /api/models/e5/<berkas>

export const SEM_FIRST_MB = 163; // R28: +26,5 MB wasm ORT asyncify (mesin pencari pintar)
/** Batas kemiripan kosinus (0..1) supaya item dianggap "cukup mirip". */
export const SEM_MIN_SIM = 0.55;
/** Dimensi vektor e5-small. */
export const E5_DIM = 384;
const DB_NAME = 'r27-smart';
const DB_STORE = 'emb';

// ---- tipe minimal transformers.js (di-import dinamis; tanpa dependensi npm) ----
interface TjsTensor { data: Float32Array | ArrayLike<number>; dims: readonly number[] }
interface TjsModelOut { last_hidden_state: TjsTensor }
interface TjsModel { (feeds: unknown): Promise<TjsModelOut> } // R28: terima keluaran tokenizer langsung
interface TjsTensorLike { data: ArrayLike<bigint | number>; dims?: readonly number[] } // R28: keluaran v4 = Tensor (.data), bukan array
interface TjsTokenizerOut { input_ids: TjsTensorLike; attention_mask: TjsTensorLike }
interface TjsTokenizer { (text: string, opts?: unknown): Promise<TjsTokenizerOut> }
interface TjsProgress { status: string; file?: string; progress?: number; loaded?: number; total?: number }
interface TjsWasmEnv { wasmPaths?: string; numThreads?: number; proxy?: boolean }
interface TjsEnv {
  allowLocalModels?: boolean;
  remoteHost?: string;
  remotePathTemplate?: string;
  // R28: v4 menyimpan konfigurasi wasm di backends.onnx.wasm (jalur lama
  // backends.onnx.env.wasm dijaga utk compatibilitas versi lain).
  backends?: { onnx?: { wasm?: TjsWasmEnv; env?: { wasm?: TjsWasmEnv } } };
}
interface TjsModule {
  env: TjsEnv;
  AutoTokenizer: { from_pretrained(id: string, opts?: { progress_callback?: (p: TjsProgress) => void }): Promise<TjsTokenizer> };
  AutoModel: { from_pretrained(id: string, opts?: { dtype?: string; device?: string; progress_callback?: (p: TjsProgress) => void }): Promise<TjsModel> };
}
interface Engine { tokenizer: TjsTokenizer; model: TjsModel }

/** Perangkat sanggup pencarian pintar? (butuh WebAssembly + IndexedDB). */
export function smartSupported(): boolean {
  try {
    return typeof WebAssembly !== 'undefined'
      && typeof fetch !== 'undefined'
      && typeof indexedDB !== 'undefined';
  } catch { return false; }
}

// ============ fungsi murni (ada unit test) ============

/** Teks yang diindeks per item — urutan sama dengan "hay" pencarian biasa. */
export function passageText(p: Pick<PhotoRec, 'childName' | 'className' | 'activityName' | 'note' | 'filename'>): string {
  const parts = [p.childName, p.className, p.activityName, p.note, p.filename]
    .map((s) => (s ?? '').trim()).filter(Boolean);
  return parts.join(' | ');
}

/** Hash teks FNV-1a 32-bit dua lapis — penanda "teks berubah, indeks hangus". */
export function textHash(s: string): string {
  let lo = 0x811c9dc5 >>> 0, hi = 0x811c9dc5 >>> 0;
  for (let i = 0; i < s.length; i++) {
    const c = s.charCodeAt(i);
    lo = Math.imul(lo ^ (c & 0xffff), 0x01000193) >>> 0;
    hi = Math.imul(hi ^ ((c << 7 ^ i) & 0xffff), 0x01000193) >>> 0;
  }
  return hi.toString(16).padStart(8, '0') + lo.toString(16).padStart(8, '0');
}

/** Rata-rata token (attention mask dipatuhi) + normalisasi L2 — cara resmi e5. */
export function meanPool(hidden: { data: ArrayLike<number>; dims: readonly number[] }, mask: ArrayLike<number>): Float32Array {
  const dims = hidden.dims;
  const seq = dims[1] ?? dims[dims.length - 2] ?? 0;
  const dim = dims[2] ?? dims[dims.length - 1] ?? E5_DIM;
  const out = new Float32Array(dim);
  const data = hidden.data;
  let used = 0;
  for (let t = 0; t < seq; t++) {
    if (Number(mask[t] ?? 1) === 0) continue;
    used++;
    const off = t * dim;
    for (let d = 0; d < dim; d++) out[d] += Number(data[off + d] ?? 0);
  }
  const n = used || 1;
  let sq = 0;
  for (let d = 0; d < dim; d++) { out[d] /= n; sq += out[d] * out[d]; }
  const inv = sq > 0 ? 1 / Math.sqrt(sq) : 0;
  for (let d = 0; d < dim; d++) out[d] *= inv;
  return out;
}

/** Kemiripan kosinus 0..1 (vektor sudah L2 — cukup dot, tapi jaga umum). */
export function cosine(a: Float32Array, b: Float32Array): number {
  if (!a.length || a.length !== b.length) return 0;
  let dot = 0, na = 0, nb = 0;
  for (let i = 0; i < a.length; i++) {
    dot += a[i] * b[i];
    na += a[i] * a[i];
    nb += b[i] * b[i];
  }
  if (na <= 0 || nb <= 0) return 0;
  const v = dot / Math.sqrt(na * nb);
  return v > 1 ? 1 : v < -1 ? -1 : v;
}

/** Terapkan ambang kemiripan: kept = cukup mirip (urutan tak diubah). */
export function applySimCut<T>(ranked: { p: T; sim: number }[], minSim: number): { kept: { p: T; sim: number }[]; dropped: number } {
  const kept: { p: T; sim: number }[] = [];
  let dropped = 0;
  for (const r of ranked) {
    if (r.sim >= minSim) kept.push(r);
    else dropped++;
  }
  return { kept, dropped };
}

/** Label jujur per berkas saat mesin dimuat (transformers.js progress). */
export function mapSmartFile(file: string | undefined, p: TjsProgress): { label: string; pct: number | null } {
  const pct = typeof p.progress === 'number' && p.progress >= 0 ? Math.min(100, Math.round(p.progress)) : null;
  const totalMb = p.total ? Math.round(p.total / 1048576) : null;
  if (p.status === 'done') return { label: 'siap', pct: 100 };
  switch (file ?? '') {
    case 'tokenizer.json':
      return { label: 'memuat kamus token (17 MB)' + (totalMb ? ` — ${pct ?? '?'}%` : ''), pct };
    case 'onnx/model_quantized.onnx':
      return { label: 'memuat model e5 (118 MB — tahap terlama, bisa beberapa menit)' + (pct != null ? ` — ${pct}%` : ''), pct };
    case 'e5/config.json':
    case 'e5/tokenizer_config.json':
    case 'config.json':
      return { label: 'menyiapkan konfigurasi model', pct };
    default:
      return { label: 'memuat mesin pencarian pintar' + (pct != null ? ` — ${pct}%` : ''), pct };
  }
}

// ============ DOM: pemuatan mesin + pengindeksan ============

type SmartProgressFn = (label: string, pct: number | null) => void;

let enginePromise: Promise<Engine> | null = null;

function errText(e: unknown): string {
  return e instanceof Error ? e.message : String(e);
}

/** Muat mesin sekali per sesi (unduhan pertama +-136 MB — lewat wifi). */
function ensureEngine(onProgress?: SmartProgressFn): Promise<Engine> {
  if (!enginePromise) {
    enginePromise = (async () => {
      const cb = (p: TjsProgress) => {
        const m = mapSmartFile(p.file, p);
        onProgress?.(m.label, m.pct);
      };
      const mod = (await import(/* @vite-ignore */ TJS_URL)) as unknown as { default?: TjsModule } & TjsModule;
      const tjs: TjsModule = (mod as { default?: TjsModule }).default ?? (mod as TjsModule);
      if (!tjs || typeof tjs.AutoModel?.from_pretrained !== 'function' || typeof tjs.AutoTokenizer?.from_pretrained !== 'function') {
        throw new Error('bentuk modul transformers tak dikenal');
      }
      // Self-host: semua berkas model diambil dari rute R2 sendiri.
      tjs.env.allowLocalModels = false;
      // R28 FIX #1: remoteHost WAJIB absolut http(s) — transformers.js 4.3.1
      // menolak URL relatif (pemeriksa keberadaan berkasnya diam-diam
      // menganggap berkas tak ada tanpa permintaan jaringan apa pun).
      tjs.env.remoteHost = window.location.origin + '/';
      tjs.env.remotePathTemplate = 'api/models/{model}/'; // + /e5/<berkas>
      try {
        // R28 FIX #2: di v4 konfigurasi wasm ada di backends.onnx.wasm
        // (jalur R27 backends.onnx.env.wasm tak pernah cocok di v4).
        const w = tjs.env.backends?.onnx?.wasm ?? tjs.env.backends?.onnx?.env?.wasm;
        if (w) { // mesin wasm ORT 1.30 asyncify (R28) — tanpa COOP/COEP: satu utas.
          w.wasmPaths = '/api/models/';
          w.numThreads = 1;
          w.proxy = false;
        }
      } catch { /* konfigurasi ort bawaan saja */ }
      const tokenizer = await tjs.AutoTokenizer.from_pretrained(E5_ID, { progress_callback: cb });
      const model = await tjs.AutoModel.from_pretrained(E5_ID, { dtype: 'q8', device: 'wasm', progress_callback: cb });
      return { tokenizer, model };
    })().catch((e: unknown) => {
      enginePromise = null; // gagal -> sesi berikutnya coba lagi dari awal
      throw new Error('Mesin pencarian pintar gagal dimuat (' + errText(e) + '). Periksa koneksi; kalau kegagalan berulang, biasanya RAM perangkat kurang — matikan Pintar dan pakai pencarian biasa.');
    });
  }
  return enginePromise;
}

/** Vektor satu teks (prefix e5: 'query: ' utk kotak cari, 'passage: ' utk item). */
async function embedText(e: Engine, prefix: string, text: string): Promise<Float32Array> {
  const enc = await e.tokenizer(prefix + text);
  // R28 FIX #3: keluaran tokenizer transformers.js v4 = Tensor (punya .data);
  // model() menerima keluaran tokenizer LANGSUNG (cara resmi — array polos
  // ditolak v4). attention_mask dibaca dari .data utk meanPool.
  const out = await e.model(enc);
  const hidden = out?.last_hidden_state;
  if (!hidden || !hidden.dims) throw new Error('keluaran model tak dikenal');
  const mT = enc.attention_mask;
  // mask kosong (= tokenizer tanpa mask) -> meanPool memperlakukan semua token terpakai.
  const mask = mT && mT.data ? Array.from(mT.data, (x) => Number(x)) : [];
  return meanPool(hidden, mask);
}

// ---- cache indeks per item (IndexedDB r27-smart) ----

interface EmbRec { h: string; v: Float32Array }
let dbPromise: Promise<IDBDatabase> | null = null;

function openDb(): Promise<IDBDatabase> {
  if (dbPromise) return dbPromise;
  const p = new Promise<IDBDatabase>((res, rej) => {
    const rq = indexedDB.open(DB_NAME, 1);
    rq.onupgradeneeded = () => { if (!rq.result.objectStoreNames.contains(DB_STORE)) rq.result.createObjectStore(DB_STORE); };
    rq.onsuccess = () => res(rq.result);
    rq.onerror = () => rej(rq.error ?? new Error('IndexedDB tak bisa dibuka'));
  });
  p.catch(() => { dbPromise = null; }); // gagal -> sesi berikutnya coba lagi (penolakan asli tetap sampai pemanggil)
  dbPromise = p;
  return p;
}

async function getEmb(id: string): Promise<EmbRec | null> {
  try {
    const db = await openDb();
    return await new Promise<EmbRec | null>((res, rej) => {
      const tx = db.transaction(DB_STORE, 'readonly');
      const rq = tx.objectStore(DB_STORE).get(id);
      rq.onsuccess = () => res((rq.result as EmbRec | undefined) ?? null);
      rq.onerror = () => rej(rq.error);
    });
  } catch { return null; } // cache tak terbaca -> hitung ulang (bukan fatal)
}

async function putEmbBatch(items: { id: string; h: string; v: Float32Array }[]): Promise<void> {
  if (!items.length) return;
  try {
    const db = await openDb();
    await new Promise<void>((res, rej) => {
      const tx = db.transaction(DB_STORE, 'readwrite');
      const st = tx.objectStore(DB_STORE);
      for (const it of items) st.put({ h: it.h, v: it.v }, it.id);
      tx.oncomplete = () => res();
      tx.onerror = () => rej(tx.error);
      tx.onabort = () => rej(tx.error ?? new Error('transaksi dibatalkan'));
    });
  } catch { /* cache tak bisa ditulis -> indeks tak tersimpan (bukan fatal) */ }
}

export interface SmartResult {
  ranked: { p: PhotoRec; sim: number }[]; // terurut mirip -> kurang, TANPA ambang
  noText: number;   // item tanpa teks apa pun (tak bisa diindeks)
  embedded: number; // dihitung baru kali ini
  cacheHit: number; // dipakai dari indeks lama (teks tak berubah)
}

/**
 * Cari berdasar makna: kembalikan semua item terurut kemiripan kosinus
 * terhadap `query` (tanpa ambang — pemanggil memakai applySimCut).
 * onProgress dipanggil dengan label jujur + persen (null = tanpa persen).
 */
export async function rankByMeaning(items: PhotoRec[], query: string, onProgress?: SmartProgressFn): Promise<SmartResult> {
  const q = (query ?? '').trim();
  if (!q) return { ranked: [], noText: 0, embedded: 0, cacheHit: 0 };
  onProgress?.('menyiapkan mesin pencarian pintar (sekali di awal — bisa lama)', null);
  const eng = await ensureEngine(onProgress);
  onProgress?.('menghitung vektor pencarian…', null);
  const qv = await embedText(eng, 'query: ', q);

  const withText: { p: PhotoRec; text: string; h: string }[] = [];
  let noText = 0;
  for (const p of items) {
    if (p.state === 'delete_pending') continue;
    const t = passageText(p);
    if (!t) { noText++; continue; }
    withText.push({ p, text: t, h: textHash(t) });
  }

  const ranked: { p: PhotoRec; sim: number }[] = [];
  let embedded = 0, cacheHit = 0;
  const fresh: { id: string; h: string; v: Float32Array }[] = [];
  for (let i = 0; i < withText.length; i++) {
    const it = withText[i];
    if (withText.length > 1) {
      onProgress?.(`menyiapkan indeks pintar ${i + 1}/${withText.length} (pertama kali saja — selanjutnya dari cache)`, Math.round(((i + 1) / withText.length) * 100));
    }
    let v: Float32Array | null = null;
    const c = await getEmb(it.p.id);
    if (c && c.h === it.h && c.v && c.v.length) { v = c.v; cacheHit++; }
    if (!v) {
      v = await embedText(eng, 'passage: ', it.text);
      embedded++;
      fresh.push({ id: it.p.id, h: it.h, v });
    }
    ranked.push({ p: it.p, sim: cosine(qv, v) });
  }
  if (fresh.length) await putEmbBatch(fresh);
  ranked.sort((a, b) => (b.sim - a.sim) || a.p.id.localeCompare(b.p.id));
  return { ranked, noText, embedded, cacheHit };
}

// ============ R32: label pintar — pembungkus publik mesin E5 ============
// Murni aditif: fungsi R27/R28 di atas tidak disentuh sama sekali. Dua fungsi
// ini membuka akses minim (teks -> vektor) untuk modul slabels.ts, tanpa
// membocorkan bentuk Engine ke luar.

/** R32: vektor teks foto (prefix 'passage: ') — dasar saran label pintar.
 *  onProgress menerima label jujur + persen saat mesin dimuat pertama kali
 *  (pemakai pertama mengunduh ±163 MB — selanjutnya tersimpan di perangkat).
 *  Teks kosong -> vektor kosong (pemanggil memperlakukan sebagai "tak bisa"). */
export async function embedForLabels(text: string, onProgress?: (label: string, pct: number | null) => void): Promise<Float32Array> {
  const t = (text ?? '').trim();
  if (!t) return new Float32Array(0);
  const eng = await ensureEngine(onProgress);
  return embedText(eng, 'passage: ', t);
}

/** R32: vektor tiap label kosakata (prefix 'query: ') — dihitung SEKALI per
 *  sesi lalu dipakai ulang untuk semua foto (pemanggil meng-cache hasilnya).
 *  Urutan keluaran = urutan masukan (kosakata). Entri kosong -> vektor kosong. */
export async function embedLabelQueries(texts: readonly string[], onProgress?: (label: string, pct: number | null) => void): Promise<Float32Array[]> {
  const eng = await ensureEngine(onProgress);
  const out: Float32Array[] = [];
  for (let i = 0; i < texts.length; i++) {
    const t = (texts[i] ?? '').trim();
    if (!t) { out.push(new Float32Array(0)); continue; }
    onProgress?.(`menghitung vektor label ${i + 1}/${texts.length}`, null);
    out.push(await embedText(eng, 'query: ', t));
  }
  return out;
}
