// R95: KOTAK MASUK "BAGIKAN KE OCAMI" (Android share target — permintaan staf
// lapangan 2026-11-23: "dari galeri hp mereka pilih foto lalu share ke OCAMI,
// pilih workspace, done"). Alur: galeri Android → Bagikan → Ocami →
// manifest share_target POST /share-inbox → sw.js menyimpan berkas ke cache
// 'sl-share-inbox' (maks 30) lalu mengarahkan jendela ke '/' → App melihat
// ada berkas menunggu → membuka Galeri → diimpor lewat jalur impor lama
// (HEIC, kompresi video, review penamaan — semua tetap berlaku). Butuh PWA
// terpasang (Web Share Target) — gerbang perangkat R63 sudah mewajibkannya,
// jadi semua perangkat staf otomatis memenuhi syarat.
const CACHE = 'sl-share-inbox';

export const SHARE_INBOX_MAX = 30;

/** Kunci cache seragam & terurut leksikografis (share-000..share-029). */
export function shareKey(i: number): string { return 'share-' + String(Math.max(0, Math.min(i, 999))).padStart(3, '0'); }

/** Nama berkas asli disandikan di header x-sl-name (header wajib ASCII). */
export function decodeShareName(h: string | null): string {
  if (!h) return '';
  try { return decodeURIComponent(h); } catch { return h; }
}

export async function readShareInbox(): Promise<File[]> {
  try {
    if (typeof caches === 'undefined') return [];
    const c = await caches.open(CACHE);
    const keys = (await c.keys()).map((r) => new URL(r.url).pathname).filter((p) => p.startsWith('/share-')).sort();
    const out: File[] = [];
    for (const k of keys.slice(0, SHARE_INBOX_MAX)) {
      const r = await c.match(k);
      if (!r) continue;
      const blob = await r.blob();
      const name = decodeShareName(r.headers.get('x-sl-name')) || 'bagikan';
      out.push(new File([blob], name, { type: blob.type || 'application/octet-stream' }));
    }
    return out;
  } catch { return []; }
}

export async function shareInboxCount(): Promise<number> {
  try {
    if (typeof caches === 'undefined') return 0;
    const c = await caches.open(CACHE);
    return (await c.keys()).filter((r) => new URL(r.url).pathname.startsWith('/share-')).length;
  } catch { return 0; }
}

export async function clearShareInbox(): Promise<void> {
  try {
    if (typeof caches === 'undefined') return;
    const c = await caches.open(CACHE);
    for (const k of await c.keys()) await c.delete(k);
  } catch { /* */ }
}
