import { json, safeEqual } from './util';
import type { Env } from './env';

const MAX_PUT = 100_000_000; // 100 MB

function bad(status: number, msg: string) { return new Response(msg, { status }); }

/**
 * Gudang media: endpoint internal untuk Worker Cloudflare (lewat terowongan) membaca/menulis
 * berkas di penyimpanan VPS. Hanya hidup bila MEDIA_TOKEN ADA dan MEDIA_SERVER=1 (VPS).
 * Di worker Cloudflare MEDIA_SERVER tidak dipasang → /media/* tampak seperti tidak ada.
 */
export async function handleMedia(req: Request, env: Env, url: URL): Promise<Response> {
  const token = env.MEDIA_TOKEN;
  if (!token || env.MEDIA_SERVER !== '1') return bad(404, 'Not Found');
  if (!safeEqual(req.headers.get('x-media-token') ?? '', token)) return bad(403, 'Forbidden');

  const key = decodeURIComponent(url.pathname.replace(/^\/media\//, ''));
  if (!key || key.startsWith('/') || key.includes('..')) return bad(400, 'Bad Key');
  if (!/^(photos|thumbs|branding)\/[A-Za-z0-9._\-/]+$/.test(key)) return bad(400, 'Bad Key');

  if (req.method === 'PUT') {
    // content-length 0 = kiriman mengalir (stream dari worker); ukuran diverifikasi saat finalize.
    const len = Number(req.headers.get('content-length') ?? '0');
    if (!Number.isFinite(len) || len < 0 || len > MAX_PUT) return bad(413, 'Payload Too Large');
    if (!req.body) return bad(400, 'Empty Body');
    const ct = (req.headers.get('content-type') ?? '').split(';')[0].trim() || 'application/octet-stream';
    await env.PHOTOS.put(key, req.body, { httpMetadata: { contentType: ct } });
    return json({ ok: true });
  }

  if (req.method === 'HEAD') {
    const h = await env.PHOTOS.head(key);
    if (!h) return bad(404, 'Not Found');
    return new Response(null, { status: 200, headers: { 'x-size': String(h.size), 'content-type': h.httpMetadata?.contentType ?? 'application/octet-stream', 'accept-ranges': 'bytes' } });
  }

  if (req.method === 'GET') {
    const head = await env.PHOTOS.head(key);
    if (!head) return bad(404, 'Not Found');
    const total = head.size;
    const base: Record<string, string> = {
      'content-type': head.httpMetadata?.contentType ?? 'application/octet-stream',
      'accept-ranges': 'bytes',
      'x-size': String(total),
      'cache-control': 'private, max-age=300',
    };
    const range = req.headers.get('range');
    if (range) {
      const m = /^bytes=(\d*)-(\d*)$/.exec(range.trim());
      if (m && (m[1] !== '' || m[2] !== '')) {
        let start: number, end: number;
        if (m[1] === '') { const suf = Math.max(1, parseInt(m[2], 10)); start = Math.max(0, total - suf); end = total - 1; }
        else { start = parseInt(m[1], 10); end = m[2] === '' ? total - 1 : Math.min(parseInt(m[2], 10), total - 1); }
        if (Number.isNaN(start) || Number.isNaN(end) || start > end || start >= total) {
          return new Response(null, { status: 416, headers: { 'content-range': `bytes */${total}` } });
        }
        const obj = await env.PHOTOS.get(key, { range: { offset: start, length: end - start + 1 } });
        if (!obj) return bad(404, 'Not Found');
        return new Response(obj.body, { status: 206, headers: { ...base, 'content-range': `bytes ${start}-${end}/${total}` } });
      }
    }
    const obj = await env.PHOTOS.get(key);
    if (!obj) return bad(404, 'Not Found');
    return new Response(obj.body, { status: 200, headers: base });
  }

  if (req.method === 'DELETE') { await env.PHOTOS.delete(key); return json({ ok: true }); }
  return bad(405, 'Method Not Allowed');
}
