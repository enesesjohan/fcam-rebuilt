import { requireAuth, requireWriteAuth } from './auth'; // R63: + requireWriteAuth (gerbang perangkat)
import { HttpError, json, route } from './util';
import { detectMime, isAllowedMime, parseExtraNames } from '../../shared/validation';
import { mediaConfigured, mediaBytes } from './mediastore';

const MAX_THUMB = 300_000;
export const thumbKey = (accountId: string, photoId: string) => `thumbs/${accountId}/${photoId}`;

interface Row { id: string; seq: number; filename: string | null; child_name: string; class_name: string; activity_name: string; note: string; extra_names: string; starred: number; archived: number; captured_at: number; saved_at: number; mime: string; size_bytes: number; version: number; device_id: string; device_label: string; kind: string; folder_id: string | null; media_dest: string } // R22; R47: extra_names; R50: starred; R90: archived; R103: media_dest (lokasi blob — ikon status galeri)

// PENTING: route ini terdaftar SEBELUM GET /api/photos/:id agar "changes" tidak dianggap ID.
export const syncRoutes = [
  route('GET', '/api/photos/changes', async (c) => {
    const a = await requireAuth(c);
    const since = Math.max(0, Math.floor(Number(c.url.searchParams.get('since')) || 0));
    const limit = Math.min(500, Math.max(1, Math.floor(Number(c.url.searchParams.get('limit')) || 100)));
    const headRow = await c.env.DB.prepare('SELECT MAX(seq) AS h FROM photo_changes WHERE account_id=?1').bind(a.id).first<{ h: number | null }>();
    const head = headRow?.h ?? 0;
    const rows = await c.env.DB.prepare(
      `SELECT g.id AS id, g.seq AS seq, p.filename AS filename, p.child_name AS child_name, p.class_name AS class_name,
              p.activity_name AS activity_name, p.note AS note, p.extra_names AS extra_names, p.starred AS starred, p.archived AS archived, p.captured_at AS captured_at, p.saved_at AS saved_at, p.mime AS mime,
              p.size_bytes AS size_bytes, p.version AS version, p.device_id AS device_id, p.device_label AS device_label, p.kind AS kind, p.folder_id AS folder_id, p.media_dest AS media_dest
       FROM (SELECT photo_id AS id, MAX(seq) AS seq FROM photo_changes WHERE account_id=?1 AND seq>?2 GROUP BY photo_id ORDER BY MAX(seq) LIMIT ?3) g
       LEFT JOIN photos p ON p.account_id=?1 AND p.id=g.id ORDER BY g.seq`,
    ).bind(a.id, since, limit).all<Row>();
    const list = rows.results;
    const more = list.length === limit;
    const last = list.length ? list[list.length - 1].seq : since;
    return json({
      changes: list.map((r) => r.filename === null
        ? { id: r.id, seq: r.seq, deleted: true }
        : { id: r.id, seq: r.seq, deleted: false, photo: { filename: r.filename, childName: r.child_name, className: r.class_name, activityName: r.activity_name, note: r.note, extraNames: parseExtraNames(r.extra_names), starred: r.starred ? 1 : 0, archived: r.archived ? 1 : 0, capturedAt: r.captured_at, savedAt: r.saved_at, mime: r.mime, size: r.size_bytes, version: r.version, deviceId: r.device_id, deviceLabel: r.device_label, kind: r.kind, folderId: r.folder_id, mediaDest: r.media_dest === 'emerg' ? 'emerg' : 'vps' } }), // R22; R47: extraNames; R50: starred; R90: archived; R103: mediaDest (lokasi blob)
      cursor: more ? last : Math.max(head, last),
      more,
      head,
    });
  }),

  route('PUT', '/api/photos/:id/thumb', async (c) => {
    const a = await requireWriteAuth(c); // R63: gerbang perangkat
    const exists = await c.env.DB.prepare('SELECT 1 AS x FROM photos WHERE account_id=?1 AND id=?2').bind(a.id, c.params.id).first();
    if (!exists) throw new HttpError(404, 'not_found', 'Foto tidak ditemukan.');
    const buf = await c.req.arrayBuffer();
    if (buf.byteLength === 0 || buf.byteLength > MAX_THUMB) throw new HttpError(413, 'file_too_large', 'Ukuran thumbnail tidak valid.');
    const mime = detectMime(new Uint8Array(buf, 0, Math.min(16, buf.byteLength)));
    if (!mime || !isAllowedMime(mime)) throw new HttpError(415, 'unsupported_media', 'Thumbnail bukan gambar yang valid.');
    await c.env.PHOTOS.put(thumbKey(a.id, c.params.id), buf, { httpMetadata: { contentType: mime } });
    return json({ ok: true });
  }),

  route('GET', '/api/photos/:id/thumb', async (c) => {
    const a = await requireAuth(c);
    const exists = await c.env.DB.prepare('SELECT 1 AS x FROM photos WHERE account_id=?1 AND id=?2').bind(a.id, c.params.id).first();
    if (!exists) throw new HttpError(404, 'not_found', 'Foto tidak ditemukan.');
    const obj = await c.env.PHOTOS.get(thumbKey(a.id, c.params.id));
    if (obj) {
      return new Response(obj.body, { headers: { 'content-type': obj.httpMetadata?.contentType ?? 'image/jpeg', 'cache-control': 'private, no-store', 'x-content-type-options': 'nosniff' } });
    }
    // R2 belum punya? Ambil dari gudang media (migrasi malas) lalu simpan ke R2 untuk selamanya.
    if (mediaConfigured(c.env)) {
      const buf = await mediaBytes(c.env, thumbKey(a.id, c.params.id));
      if (buf) {
        const mime = detectMime(new Uint8Array(buf, 0, Math.min(16, buf.byteLength))) ?? 'image/jpeg';
        await c.env.PHOTOS.put(thumbKey(a.id, c.params.id), buf, { httpMetadata: { contentType: mime } }).catch(() => {});
        return new Response(buf, { headers: { 'content-type': mime, 'cache-control': 'private, no-store', 'x-content-type-options': 'nosniff' } });
      }
    }
    return new Response(null, { status: 204, headers: { 'cache-control': 'no-store' } });
  }),
];
