import { requireAdmin } from './admin';
import { HttpError, audit, json, now, readJson, route, type Ctx } from './util';
import { detectMime, isAllowedMime, validateAppName } from '../../shared/validation';
import { mediaConfigured, mediaBytes } from './mediastore';

const DEFAULT_NAME = 'Sekolah Lens';
const iconKey = (size: string) => `branding/icon-${size}`;

interface BrandRow { app_name: string; updated_at: number }
async function brandRow(c: Ctx): Promise<{ appName: string; version: number }> {
  const r = await c.env.DB.prepare('SELECT app_name, updated_at FROM branding WHERE id=1').first<BrandRow>();
  const appName = (r?.app_name && r.app_name.trim()) || DEFAULT_NAME;
  return { appName, version: Math.max(1, r?.updated_at ?? 1) };
}

export const brandingRoutes = [
  route('GET', '/api/branding', async (c) => {
    const b = await brandRow(c);
    const icon = await c.env.PHOTOS.head(iconKey('512')).catch(() => null);
    return json({ appName: b.appName, version: b.version, hasIcon: !!icon });
  }),

  // Manifest PWA dinamis — orientasi BEBAS (portrait/landscape mengikuti perangkat).
  route('GET', '/api/branding/manifest', async (c) => {
    const b = await brandRow(c);
    const v = b.version;
    const custom = !!(await c.env.PHOTOS.head(iconKey('512')).catch(() => null)); // R83: ikon kustom terpasang?
    return json({
      name: b.appName,
      short_name: b.appName.length <= 12 ? b.appName : b.appName.slice(0, 12),
      description: 'Kamera dokumentasi sekolah: foto → beri nama anak → cadangan otomatis ke server lembaga.',
      id: '/', start_url: '/', scope: '/', display: 'standalone', orientation: 'any',
      background_color: '#000000', theme_color: '#000000', lang: 'id',
      // R95: BAGIKAN KE OCAMI — foto/video dari galeri Android bisa dibagikan
      // langsung ke aplikasi (Web Share Target; R100[1]: + audio/*;
// langsung ke aplikasi (Web Share Target; butuh PWA terpasang — gerbang
      // perangkat R63 sudah mewajibkannya, jadi semua perangkat staf memenuhi
      // syarat). sw.js menyimpan berkasnya ke cache kotak-masuk lalu jendela
      // dialihkan ke aplikasi; galeri mengimpornya lewat jalur impor biasa.
      share_target: {
        action: '/share-inbox', method: 'POST', enctype: 'multipart/form-data',
        params: { files: [{ name: 'media', accept: ['image/*'] }, { name: 'media', accept: ['video/*'] }, { name: 'media', accept: ['audio/*'] }] },
      },
      icons: custom
        ? [
          { src: `/api/branding/icon?size=192&v=${v}`, sizes: '192x192', type: 'image/png' },
          { src: `/api/branding/icon?size=512&v=${v}`, sizes: '512x512', type: 'image/png' },
          { src: `/api/branding/icon?size=512&v=${v}`, sizes: '512x512', type: 'image/png', purpose: 'maskable' },
        ]
        : [ // R83: tanpa ikon kustom -> ikon statis; maskable-512 punya zona aman adaptif yang benar
          { src: '/icons/icon-192.png', sizes: '192x192', type: 'image/png' },
          { src: '/icons/icon-512.png', sizes: '512x512', type: 'image/png' },
          { src: '/icons/maskable-512.png', sizes: '512x512', type: 'image/png', purpose: 'maskable' },
        ],
    }, 200, { 'content-type': 'application/manifest+json; charset=utf-8' });
  }),

  // Ikon: R2 dulu → gudang media (migrasi malas, lalu di-cache ke R2) → ikon bawaan.
  route('GET', '/api/branding/icon', async (c) => {
    const size = c.url.searchParams.get('size') === '192' ? '192' : '512';
    const obj = await c.env.PHOTOS.get(iconKey(size)).catch(() => null);
    if (obj) {
      return new Response(obj.body, {
        headers: { 'content-type': obj.httpMetadata?.contentType ?? 'image/png', 'cache-control': 'public, max-age=300', 'x-content-type-options': 'nosniff' },
      });
    }
    if (mediaConfigured(c.env)) {
      const buf = await mediaBytes(c.env, iconKey(size));
      if (buf) {
        const mime = detectMime(new Uint8Array(buf, 0, Math.min(16, buf.byteLength))) ?? 'image/png';
        await c.env.PHOTOS.put(iconKey(size), buf, { httpMetadata: { contentType: mime } }).catch(() => {});
        return new Response(buf, { headers: { 'content-type': mime, 'cache-control': 'public, max-age=300' } });
      }
    }
    return c.env.ASSETS.fetch(new Request(new URL(`/icons/icon-${size}.png`, c.url.origin)));
  }),

  // ---- Pengaturan (khusus admin) ----
  route('PUT', '/api/admin/branding', async (c) => {
    const adm = await requireAdmin(c);
    const b = await readJson<{ appName?: string }>(c.req);
    const n = validateAppName(b.appName);
    if (!n.ok) throw new HttpError(400, 'invalid_name', n.error);
    await c.env.DB.prepare('UPDATE branding SET app_name=?1, updated_at=?2 WHERE id=1').bind(n.value, now()).run();
    await audit(c.env, null, 'admin_branding_name', `${adm.username}:${n.value}`);
    return json({ ok: true });
  }),

  route('PUT', '/api/admin/branding/icon', async (c) => {
    const adm = await requireAdmin(c);
    const size = c.url.searchParams.get('size');
    if (size !== '192' && size !== '512') throw new HttpError(400, 'invalid_size', 'Ukuran ikon tidak valid.');
    const buf = await c.req.arrayBuffer();
    if (buf.byteLength <= 0 || buf.byteLength > 400_000) throw new HttpError(413, 'file_too_large', 'Berkas ikon terlalu besar (maks 400 KB).');
    const mime = detectMime(new Uint8Array(buf, 0, Math.min(16, buf.byteLength)));
    if (!mime || !isAllowedMime(mime)) throw new HttpError(415, 'unsupported_media', 'Ikon harus berupa gambar PNG/JPEG.');
    await c.env.PHOTOS.put(iconKey(size), buf, { httpMetadata: { contentType: mime } });
    await c.env.DB.prepare('UPDATE branding SET updated_at=?1 WHERE id=1').bind(now()).run();
    await audit(c.env, null, 'admin_branding_icon', adm.username);
    return json({ ok: true });
  }),
];
