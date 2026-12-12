import type { Env } from './env';
import { HttpError } from './util';

/** Lapisan gudang media: worker membaca/menulis berkas di VPS lewat terowongan,
 *  dengan fallback darurat ke R2 bila VPS sedang perawatan. */

const EMERG_PREFIX = 'emerg:';

export function mediaConfigured(env: Env): boolean {
  return !!(env.MEDIA_BASE_URL && env.MEDIA_TOKEN);
}

function authed(env: Env, key: string, init: RequestInit = {}): Request {
  const headers = new Headers(init.headers);
  headers.set('x-media-token', env.MEDIA_TOKEN!);
  return new Request(`${(env.MEDIA_BASE_URL ?? '').replace(/\/+$/, '')}/media/${key}`, { ...init, headers });
}

// ---- Kesehatan gudang (di-cache ±15 detik agar hemat permintaan) ----
let healthCache: { ok: boolean; at: number } = { ok: true, at: 0 };

export async function mediaHealthy(env: Env, force = false): Promise<boolean> {
  const now = Date.now();
  if (!force && now - healthCache.at < 15_000) return healthCache.ok;
  if (!mediaConfigured(env)) return false;
  try {
    const res = await fetch(authed(env, 'photos/.healthcheck', { method: 'HEAD', signal: AbortSignal.timeout(8000) }));
    // 404 dari gudang yang HIDUP = respons normal (berkas uji memang tak ada).
    healthCache = { ok: res.status === 404 || res.status === 200, at: now };
  } catch {
    healthCache = { ok: false, at: now };
  }
  return healthCache.ok;
}

export function markMediaHealth(ok: boolean) { healthCache = { ok, at: Date.now() }; }

// ---- Fungsi dasar (VPS via terowongan) ----

export async function mediaPut(env: Env, key: string, body: ArrayBuffer | ReadableStream, contentType: string): Promise<void> {
  const res = await fetch(authed(env, key, { method: 'PUT', body, headers: { 'content-type': contentType } }));
  if (!res.ok) throw new HttpError(502, 'storage_error', 'Gudang media (server lembaga) tidak menerima berkas. Coba lagi.');
}

export async function mediaGet(env: Env, key: string, req: Request, extra: Record<string, string> = {}): Promise<Response> {
  const headers: Record<string, string> = {};
  const range = req.headers.get('range');
  if (range) headers.range = range;
  const res = await fetch(authed(env, key, { method: 'GET', headers }));
  const h = new Headers(res.headers);
  for (const [k, v] of Object.entries(extra)) h.set(k, v);
  return new Response(res.body, { status: res.status, headers: h });
}

export async function mediaHead(env: Env, key: string): Promise<{ ok: boolean; size: number }> {
  try {
    const res = await fetch(authed(env, key, { method: 'HEAD', signal: AbortSignal.timeout(30_000) }));
    if (!res.ok) return { ok: false, size: 0 };
    return { ok: true, size: Number(res.headers.get('x-size') ?? res.headers.get('content-length') ?? 0) };
  } catch { return { ok: false, size: 0 }; }
}

export async function mediaDelete(env: Env, key: string): Promise<boolean> {
  try {
    const res = await fetch(authed(env, key, { method: 'DELETE', signal: AbortSignal.timeout(30_000) }));
    return res.ok || res.status === 404;
  } catch { return false; }
}

export async function mediaBytes(env: Env, key: string): Promise<ArrayBuffer | null> {
  try {
    const res = await fetch(authed(env, key, { method: 'GET', signal: AbortSignal.timeout(30_000) }));
    if (!res.ok) return null;
    return await res.arrayBuffer();
  } catch { return null; }
}

// ---- R81: JALUR BONGKAH (dest tetap) ----------------------------------------
// Unggahan berkelah MEMILIH tujuan SEKALI (di bongkah pertama: gudang VPS bila
// sehat, selain itu R2 darurat) lalu KONSISTEN memakainya sampai selesai.
// Dulu (mediaPutSmart per bongkah): gudang tumbang di tengah unggahan membuat
// bongkah tersebar di dua tempat — perakitan jadi tidak bisa andal.

export type MediaDest = 'vps' | 'emerg';

export async function mediaPutDest(env: Env, dest: MediaDest, key: string, body: ArrayBuffer, contentType: string): Promise<void> {
  if (dest === 'vps') {
    if (!mediaConfigured(env)) throw new HttpError(502, 'storage_error', 'Gudang media tidak terpasang.');
    await mediaPut(env, key, body, contentType);
    return;
  }
  await env.PHOTOS.put(EMERG_PREFIX + key, body, { httpMetadata: { contentType } });
}

export async function mediaDeleteDest(env: Env, dest: MediaDest, key: string): Promise<void> {
  if (dest === 'vps') {
    if (mediaConfigured(env)) await mediaDelete(env, key);
    return;
  }
  try { await env.PHOTOS.delete(EMERG_PREFIX + key); } catch { /* */ }
}

/** Baca objek KECIL (berkas status bongkah) — gudang dulu, lalu R2 darurat. */
export async function mediaBytesSmart(env: Env, key: string): Promise<Uint8Array | null> {
  if (mediaConfigured(env) && await mediaHealthy(env)) {
    const b = await mediaBytes(env, key);
    if (b) return new Uint8Array(b);
  }
  try {
    const obj = await env.PHOTOS.get(EMERG_PREFIX + key);
    if (obj) return new Uint8Array(await obj.arrayBuffer());
  } catch { /* */ }
  return null;
}

/** R81: rakit bongkah menjadi berkas final. Jalur VPS: POST /media/assemble —
 *  perakitan LOKAL di gudang (bongkah tidak lewat terowongan dua kali).
 *  Jalur darurat: worker menyambung aliran tiap bongkah dari R2. */
export async function mediaAssembleSmart(env: Env, dest: MediaDest, key: string, parts: string[]): Promise<void> {
  if (dest === 'vps') {
    if (!mediaConfigured(env)) throw new HttpError(502, 'storage_error', 'Gudang media tidak terpasang.');
    const res = await fetch(authed(env, key, {
      method: 'POST',
      headers: { 'content-type': 'application/json' },
      body: JSON.stringify({ parts }),
      signal: AbortSignal.timeout(120_000),
    }));
    if (res.ok) return;
    let msg = 'Gudang gagal merakit berkas.';
    try { const j = await res.json() as { error?: string }; if (j?.error) msg = j.error; } catch { /* */ }
    throw new HttpError(502, 'storage_error', msg);
  }
  // Darurat: rakit di worker (aliran beruntun — memori tetap kecil).
  // R2.put menuntut panjang pasti → total dihitung lewat HEAD tiap bongkah.
  let total = 0;
  for (const p of parts) {
    const h = await env.PHOTOS.head(EMERG_PREFIX + p).catch(() => null);
    if (!h) throw new HttpError(409, 'part_missing', 'Bongkah tidak ditemukan di penyimpanan darurat.');
    total += h.size;
  }
  const fixed = new FixedLengthStream(total);
  const done = (async () => {
    try {
      for (const p of parts) {
        const obj = await env.PHOTOS.get(EMERG_PREFIX + p).catch(() => null);
        if (!obj) throw new Error('bongkah hilang: ' + p);
        await obj.body.pipeTo(fixed.writable, { preventClose: true, preventAbort: true });
      }
      await fixed.writable.close();
    } catch (e) {
      try { await fixed.writable.abort(e); } catch { /* */ }
    }
  })();
  const p0 = await env.PHOTOS.head(EMERG_PREFIX + parts[0]).catch(() => null);
  const ct = p0?.httpMetadata?.contentType ?? 'application/octet-stream';
  try {
    await env.PHOTOS.put(EMERG_PREFIX + key, fixed.readable, { httpMetadata: { contentType: ct } });
    await done;
  } catch {
    throw new HttpError(502, 'storage_error', 'Perakitan bongkah gagal.');
  }
}


// ---- JALUR PINTAR (fallback darurat R2 otomatis) ----

/** Simpan berkas: ke gudang VPS bila sehat; bila tidak / gagal → R2 darurat.
 *  VIDEO (stream): bila gudang gagal di tengah jalan, stream sudah setengah terpakai
 *  dan TIDAK bisa dipakai ulang — kami lempar error agar klien mencoba ulang;
 *  percobaan berikutnya langsung ke R2 darurat (kesehatan sudah dicap tidak sehat).
 *  FOTO (buffer): aman dipakai ulang → langsung jatuh ke R2 darurat. */
export async function mediaPutSmart(env: Env, key: string, body: ArrayBuffer | ReadableStream, contentType: string): Promise<'vps' | 'emergency'> {
  if (mediaConfigured(env) && await mediaHealthy(env)) {
    try {
      await mediaPut(env, key, body, contentType);
      return 'vps';
    } catch {
      markMediaHealth(false); // percepat: percobaan berikutnya langsung ke darurat
      if (typeof ReadableStream !== 'undefined' && body instanceof ReadableStream) {
        throw new HttpError(502, 'storage_error', 'Gudang media tidak terjangkau. Akan dicoba lagi.');
      }
      // buffer: jatuh ke R2 darurat di bawah
    }
  }
  await env.PHOTOS.put(EMERG_PREFIX + key, body, { httpMetadata: { contentType } });
  return 'emergency';
}

/** Ukuran berkas: gudang VPS dulu (bila sehat); bila tidak → R2 darurat.
 *  R103: `where` memberi tahu di mana berkas ditemukan ('vps' | 'emerg') —
 *  dipakai finalize untuk mencatat photos.media_dest (ikon status galeri). */
export async function mediaHeadSmart(env: Env, key: string): Promise<{ ok: boolean; size: number; where?: 'vps' | 'emerg' }> {
  if (mediaConfigured(env) && await mediaHealthy(env)) {
    const h = await mediaHead(env, key);
    if (h.ok) return { ok: true, size: h.size, where: 'vps' };
  }
  const obj = await env.PHOTOS.head(EMERG_PREFIX + key).catch(() => null);
  if (obj) return { ok: true, size: obj.size, where: 'emerg' };
  return { ok: false, size: 0 };
}

/** Baca berkas — Range didukung. Jalur: gudang → (gagal) → R2 darurat → 404. */
export async function mediaGetSmart(env: Env, key: string, req: Request, extra: Record<string, string> = {}): Promise<Response> {
  if (mediaConfigured(env) && await mediaHealthy(env)) {
    try { return await mediaGet(env, key, req, extra); } catch { /* jatuh ke darurat */ }
  }
  const ek = EMERG_PREFIX + key;
  const range = req.headers.get('range');
  if (range) {
    const m = /^bytes=(\d*)-(\d*)$/.exec(range.trim());
    if (m && (m[1] !== '' || m[2] !== '')) {
      const head = await env.PHOTOS.head(ek).catch(() => null);
      if (head) {
        const total = head.size;
        let start: number, end: number;
        if (m[1] === '') { const suf = Math.max(1, parseInt(m[2], 10)); start = Math.max(0, total - suf); end = total - 1; }
        else { start = parseInt(m[1], 10); end = m[2] === '' ? total - 1 : Math.min(parseInt(m[2], 10), total - 1); }
        if (start > end || start >= total) return new Response(null, { status: 416, headers: { 'content-range': `bytes */${total}` } });
        const obj = await env.PHOTOS.get(ek, { range: { offset: start, length: end - start + 1 } });
        if (obj) {
          const h = new Headers({
            'content-type': obj.httpMetadata?.contentType ?? 'application/octet-stream',
            'accept-ranges': 'bytes', 'x-emergency': '1',
            'content-range': `bytes ${start}-${end}/${total}`,
          });
          for (const [k, v] of Object.entries(extra)) h.set(k, v);
          return new Response(obj.body, { status: 206, headers: h });
        }
      }
    }
  }
  const obj = await env.PHOTOS.get(ek);
  if (obj) {
    const h = new Headers({
      'content-type': obj.httpMetadata?.contentType ?? 'application/octet-stream',
      'accept-ranges': 'bytes', 'x-emergency': '1',
    });
    for (const [k, v] of Object.entries(extra)) h.set(k, v);
    return new Response(obj.body, { status: 200, headers: h });
  }
  throw new HttpError(404, 'object_missing', 'Berkas tidak ditemukan di penyimpanan.');
}

/** Hapus berkas — dari gudang VPS DAN R2 darurat sekaligus. */
export async function mediaDeleteSmart(env: Env, key: string): Promise<boolean> {
  let vpsOk = true;
  if (mediaConfigured(env) && await mediaHealthy(env)) {
    vpsOk = await mediaDelete(env, key);
  }
  try { await env.PHOTOS.delete(EMERG_PREFIX + key); } catch { /* */ }
  return vpsOk;
}
