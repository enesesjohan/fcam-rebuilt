// R101: WORKER PASCA-JEPRET — pencocokan isi WYSIWYG (NCC) dan encode JPEG
// pindah ke luar thread utama. Akar keluhan lapangan: setelah rana ditekan,
// pratinjau "zoom sendiri" ±2 dtk lalu form baru muncul — rekonfigurasi sensor
// (bump/takePhoto) + pencocokan isi + encode JPEG berat semuanya di thread
// utama. Kini: thread utama segera menampilkan frame beku (freeze-shot R101),
// worker menghitung NCC + JPEG, form muncul lebih cepat, UI tak tersendat.
//
// Protokol (jembatan di stillpipe.ts):
//   IN  { id, kind:'match',  base:ImageBitmap, still:ImageBitmap } — bitmap
//       KECIL hasil pengecilan di thread utama (≤128/≤512px, rumus k sama
//       dengan canvasGray lama). Piksel dibaca DI SINI (getImageData worker),
//       lalu matchViewfinder (modul murni, uji penuh r88).
//   IN  { id, kind:'encode', bmp:ImageBitmap, q:number } — JPEG via
//       OffscreenCanvas.convertToBlob.
//   OUT { id, ...hasil } atau { id, err } — pemanggil selalu punya jalur
//       fallback di thread utama; kegagalan dilaporkan jujur, tak pernah
//       membisukan hasil.
// Bitmap yang diterima DITUTUP (close) setelah dipakai agar memori bebas;
// bitmap balasan tak perlu — hasil match berupa rect angka saja.
import { grayFromRgba, matchViewfinder, type GrayImg } from './wysiwyg';

type Req =
  | { id: number; kind: 'match'; base: ImageBitmap; still: ImageBitmap }
  | { id: number; kind: 'encode'; bmp: ImageBitmap; q: number };

const ctx = self as unknown as {
  onmessage: ((ev: MessageEvent<Req>) => void) | null;
  postMessage: (m: unknown) => void;
};

/** Bitmap kecil → citra abu-abu (rumus SAMA dgn canvasGray thread utama —
 *  lihat grayFromRgba di wysiwyg.ts). null bila lingkungan tak sanggup. */
function toGray(bmp: ImageBitmap, maxDim: number): GrayImg | null {
  try {
    const k = Math.min(1, maxDim / Math.max(bmp.width, bmp.height));
    const w = Math.max(1, Math.round(bmp.width * k));
    const h = Math.max(1, Math.round(bmp.height * k));
    const oc = new OffscreenCanvas(w, h);
    const g = oc.getContext('2d', { willReadFrequently: true }) as OffscreenCanvasRenderingContext2D | null;
    if (!g) return null;
    g.drawImage(bmp, 0, 0, w, h);
    const d = g.getImageData(0, 0, w, h).data;
    return { data: grayFromRgba(d, w, h), w, h };
  } catch { return null; }
}

ctx.onmessage = async (ev: MessageEvent<Req>) => {
  const msg = ev.data;
  try {
    if (msg.kind === 'match') {
      const gB = toGray(msg.base, 128);
      const gS = toGray(msg.still, 512);
      msg.base.close();
      msg.still.close();
      if (!gB || !gS) { ctx.postMessage({ id: msg.id, err: 'gray' }); return; }
      const m = matchViewfinder(gB, gS);
      ctx.postMessage({ id: msg.id, ok: m.ok, score: m.score, rot: m.rot, x: m.x, y: m.y, w: m.w, h: m.h, gw: gS.w, gh: gS.h });
      return;
    }
    if (msg.kind === 'encode') {
      const oc = new OffscreenCanvas(msg.bmp.width, msg.bmp.height);
      const g = oc.getContext('2d') as OffscreenCanvasRenderingContext2D | null;
      if (!g) { msg.bmp.close(); ctx.postMessage({ id: msg.id, err: 'ctx' }); return; }
      g.drawImage(msg.bmp, 0, 0);
      msg.bmp.close();
      const blob = await oc.convertToBlob({ type: 'image/jpeg', quality: Math.min(1, Math.max(0.05, msg.q)) });
      ctx.postMessage({ id: msg.id, blob });
      return;
    }
    ctx.postMessage({ id: (msg as { id: number }).id, err: 'kind' });
  } catch (e) {
    ctx.postMessage({ id: (msg as { id: number }).id, err: String((e as Error)?.message ?? e) });
  }
};
