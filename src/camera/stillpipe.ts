// R101: JEMBATAN WORKER PASCA-JEPRET (thread utama) — satu worker untuk
// seluruh sesi: NCC WYSIWYG + encode JPEG berjalan di luar thread utama
// supaya UI (freeze-shot, chip proses, form ulas) tetap responsif di HP
// lambat. Biaya start worker dipanaskan lebih awal (prewarmWorker dari
// layar kamera), bukan di momen rana ditekan.
//
// Kejujuran fallback — prinsip R88 tetap berlaku (hasil TIDAK PERNAH lebih
// sempit dari pratinjau):
//  - worker tak tersedia (WebView tua / tanpa createImageBitmap) →
//    'unavailable' → useCamera memakai jalur NCC thread-utama lama;
//  - worker menjawab "tidak sanggup" (err) → 'unavailable' juga;
//  - worker MACET (lewat 2 dtk) → 'timeout' → pemanggil memakai base
//    (aman) dan worker DITANDAI tidak dipercaya utk sisa sesi — tanpa
//    penalti menunggu berulang di tiap jepretan.
export type MatchReply = {
  ok: boolean; score: number; rot: 0 | 1 | 2 | 3;
  x: number; y: number; w: number; h: number; // ruang abu-abu still (keluaran matchViewfinder)
  gw: number; gh: number;                     // dimensi abu-abu still utk skala ke ruang penuh
};
export type MatchOut = MatchReply | 'unavailable' | 'timeout';

let worker: Worker | null | undefined; // undefined = belum dicoba; null = mustahil dibuat
let distrust = false;                  // sekali macet → sisa sesi tanpa worker
let seq = 0;
const pending = new Map<number, { res: (d: any) => void; timer: number }>();
const TIMEOUT_MS = 2000;

function ensureWorker(): Worker | null {
  if (worker !== undefined) return worker;
  worker = null;
  try {
    if (typeof Worker === 'undefined' || typeof createImageBitmap === 'undefined') return null;
    const w = new Worker(new URL('./stillworker.ts', import.meta.url), { type: 'module' });
    w.onmessage = (ev: MessageEvent) => {
      const d = ev.data as { id: number };
      const p = pending.get(d.id);
      if (!p) return;
      pending.delete(d.id);
      window.clearTimeout(p.timer);
      p.res(d);
    };
    w.onerror = () => { /* galat skrip worker → pemanggil kena timeout/fallback */ };
    worker = w;
  } catch { worker = null; }
  return worker;
}

/** Kirim satu permintaan dgn id unik; balasan pertama utk id itu yang menang,
 *  lewat batas waktu → null (dan worker ditandai tidak dipercaya). */
function call(payload: Record<string, unknown>, transfer: Transferable[], ms: number): Promise<any> {
  const w = ensureWorker();
  if (!w || distrust) return Promise.resolve(null);
  const id = ++seq;
  return new Promise((res) => {
    const timer = window.setTimeout(() => {
      pending.delete(id);
      distrust = true; // R101: tanpa penalti berulang di jepretan berikutnya
      res(null);
    }, ms);
    pending.set(id, { res, timer });
    try { w.postMessage({ ...payload, id }, transfer); }
    catch { pending.delete(id); window.clearTimeout(timer); res(null); }
  });
}

/** Kanvas kecil hasil pengecilan — rumus k SAMA dgn canvasGray lama supaya
 *  dimensi abu-abu (gw/gh) identik dgn jalur thread-utama. Tanpa getImageData
 *  di thread utama (itulah biaya yang ingin dipindah ke worker). */
function scaleSmall(c: HTMLCanvasElement, maxDim: number): HTMLCanvasElement | null {
  try {
    if (!c.width || !c.height) return null;
    const k = Math.min(1, maxDim / Math.max(c.width, c.height));
    const w = Math.max(1, Math.round(c.width * k));
    const h = Math.max(1, Math.round(c.height * k));
    const t = document.createElement('canvas');
    t.width = w; t.height = h;
    t.getContext('2d')!.drawImage(c, 0, 0, w, h);
    return t;
  } catch { return null; }
}

/** NCC WYSIWYG di worker: thread utama hanya mengecilkan kanvas lalu
 *  MENGTRANSFER bitmap kecil (zero-copy) — piksel dibaca di worker. */
export async function workerStillMatch(baseC: HTMLCanvasElement, stillC: HTMLCanvasElement): Promise<MatchOut> {
  const w = ensureWorker();
  if (!w || distrust) return 'unavailable';
  try {
    const bB = scaleSmall(baseC, 128);
    const bS = scaleSmall(stillC, 512);
    if (!bB || !bS) return 'unavailable';
    const [ib, is] = await Promise.all([createImageBitmap(bB), createImageBitmap(bS)]);
    const d = await call({ kind: 'match', base: ib, still: is }, [ib, is], TIMEOUT_MS);
    if (!d) return 'timeout';
    if (d.err) return 'unavailable';
    const m = d as { ok: boolean; score: number; rot: 0 | 1 | 2 | 3; x: number; y: number; w: number; h: number; gw: number; gh: number };
    if (typeof m.gw !== 'number' || !(m.gw > 0) || typeof m.gh !== 'number' || !(m.gh > 0)) return 'unavailable';
    return m;
  } catch { return 'unavailable'; }
}

/** Encode JPEG di worker (OffscreenCanvas.convertToBlob) — bitmap penuh
 *  DITRANSFER (zero-copy). null → pemanggil memakai canvasBlob (toBlob)
 *  seperti dulu; foto tidak pernah hilang karena worker. */
export async function workerEncodeBlob(c: HTMLCanvasElement, q: number): Promise<Blob | null> {
  const w = ensureWorker();
  if (!w || distrust) return null;
  try {
    const bmp = await createImageBitmap(c);
    const d = await call({ kind: 'encode', bmp, q }, [bmp], TIMEOUT_MS);
    if (!d || d.err || !(d.blob instanceof Blob)) return null;
    return d.blob as Blob;
  } catch { return null; }
}

/** Panaskan worker saat layar kamera dibuka — start ~puluhan ms tak kena
 *  di momen rana ditekan. */
export function prewarmWorker(): void { ensureWorker(); }
