// R64: Super admin lintas workspace — rute /api/admin/* KHUSUS bendera super
// (admins.super, D1 0019). Super admin (SATU akun, dipromosikan lewat
// scripts/make-super-admin.mjs) dapat:
//   - LIHAT daftar media + thumbnail + media asli (Range utk video) SEMUA
//     workspace (paginasi + filter folder);
//   - SALIN berkas lintas workspace scope EVERYTHING: semua jenis (foto/video/
//     audio) + seluruh metadata ikut; berkas FISIK baru di tujuan (id & r2_key
//     baru, version 1, thumbnail ikut); kuota TUJUAN yang dibebani; folder
//     tujuan opsional; sumber tidak tersentuh.
// Admin BIASA tetap TIDAK bisa (requireSuper → 403) — invarian privasi lama
// ("admin tidak dapat melihat foto anak") hanya dilonggarkan untuk super admin.
// Gerbang perangkat R63 tidak berlaku di sini: konsol admin adalah halaman web
// PC lembaga, bukan perangkat staf.
import { requireSuper } from './admin';
import { checkRate } from './auth';
import { copyMedia, copyThumb } from './photocopy';
import { thumbKey } from './sync';
import { mediaConfigured, mediaGetSmart, mediaBytes, mediaDeleteSmart } from './mediastore';
import { HttpError, audit, json, now, readJson, route, uuid, type Ctx } from './util';
import { detectMime, isUuid, parseExtraNames } from '../../shared/validation';
import { buildCopiedRow, crossCopyTotal, parseCrossCopyBody, type CrossSrc } from './supercopy';

interface Ws { id: string; name: string; code: string }

async function requireWs(c: Ctx): Promise<Ws> {
  const w = await c.env.DB.prepare('SELECT id,name,code FROM accounts WHERE id=?1').bind(c.params.id).first<Ws>();
  if (!w) throw new HttpError(404, 'not_found', 'Workspace tidak ditemukan.');
  return w;
}

export const adminMediaRoutes = [
  // ---- daftar media workspace (paginasi; filter folder opsional) ----
  route('GET', '/api/admin/workspaces/:id/photos', async (c) => {
    await requireSuper(c);
    const w = await requireWs(c);
    const limit = Math.min(200, Math.max(1, Math.floor(Number(c.url.searchParams.get('limit')) || 60)));
    const offset = Math.max(0, Math.floor(Number(c.url.searchParams.get('offset')) || 0));
    // Filter folder: '' = semua · 'root' = akar galeri (folder_id kosong) · uuid = folder itu.
    const folder = (c.url.searchParams.get('folder') ?? '').trim();
    if (folder && folder !== 'root' && !isUuid(folder))
      throw new HttpError(400, 'invalid_folder', 'Filter folder tidak valid.');
    let sql = 'SELECT id,kind,filename,child_name AS childName,class_name AS className,activity_name AS activityName,note,extra_names,captured_at AS capturedAt,mime,size_bytes AS size,folder_id AS folderId,starred,device_id AS deviceId,device_label AS deviceLabel FROM photos WHERE account_id=?1';
    const args: unknown[] = [w.id];
    if (folder === 'root') sql += " AND (folder_id IS NULL OR folder_id='')";
    else if (folder) { sql += ` AND folder_id=?${args.length + 1}`; args.push(folder); }
    sql += ` ORDER BY captured_at DESC LIMIT ?${args.length + 1} OFFSET ?${args.length + 2}`;
    args.push(limit, offset);
    const r = await c.env.DB.prepare(sql).bind(...args).all<Record<string, unknown>>();
    const photos = r.results.map((row) => {
      const { extra_names, ...rest } = row;
      return { ...(rest as object), extraNames: parseExtraNames(extra_names as string) };
    });
    return json({ workspace: { id: w.id, name: w.name }, photos, hasMore: photos.length === limit });
  }),

  // ---- daftar folder workspace (pemilih folder tujuan salin + filter) ----
  route('GET', '/api/admin/workspaces/:id/folders', async (c) => {
    await requireSuper(c);
    const w = await requireWs(c);
    const r = await c.env.DB.prepare('SELECT id,name,parent_id AS parentId,created_at AS createdAt FROM folders WHERE account_id=?1 ORDER BY created_at LIMIT 500')
      .bind(w.id).all<{ id: string; name: string; parentId: string | null; createdAt: number }>();
    return json({ workspace: { id: w.id, name: w.name }, folders: r.results });
  }),

  // ---- thumbnail (R2 dulu, lalu gudang — migrasi malas, cermin sync.ts) ----
  route('GET', '/api/admin/workspaces/:id/photos/:pid/thumb', async (c) => {
    await requireSuper(c);
    const w = await requireWs(c);
    const exists = await c.env.DB.prepare('SELECT 1 AS x FROM photos WHERE account_id=?1 AND id=?2').bind(w.id, c.params.pid).first();
    if (!exists) throw new HttpError(404, 'not_found', 'Foto tidak ditemukan.');
    const obj = await c.env.PHOTOS.get(thumbKey(w.id, c.params.pid));
    if (obj) {
      return new Response(obj.body, { headers: { 'content-type': obj.httpMetadata?.contentType ?? 'image/jpeg', 'cache-control': 'private, no-store', 'x-content-type-options': 'nosniff' } });
    }
    if (mediaConfigured(c.env)) {
      const buf = await mediaBytes(c.env, thumbKey(w.id, c.params.pid));
      if (buf) {
        const mime = detectMime(new Uint8Array(buf, 0, Math.min(16, buf.byteLength))) ?? 'image/jpeg';
        await c.env.PHOTOS.put(thumbKey(w.id, c.params.pid), buf, { httpMetadata: { contentType: mime } }).catch(() => {});
        return new Response(buf, { headers: { 'content-type': mime, 'cache-control': 'private, no-store', 'x-content-type-options': 'nosniff' } });
      }
    }
    return new Response(null, { status: 204, headers: { 'cache-control': 'no-store' } });
  }),

  // ---- media asli (Range didukung — video bisa diputar & digeser; cermin data.ts) ----
  route('GET', '/api/admin/workspaces/:id/photos/:pid/content', async (c) => {
    await requireSuper(c);
    const w = await requireWs(c);
    const row = await c.env.DB.prepare('SELECT r2_key,mime,filename FROM photos WHERE account_id=?1 AND id=?2').bind(w.id, c.params.pid)
      .first<{ r2_key: string; mime: string; filename: string }>();
    if (!row) throw new HttpError(404, 'not_found', 'Foto tidak ditemukan.');

    if (mediaConfigured(c.env)) {
      // Jalur worker: berkas di gudang VPS ATAU R2 darurat (otomatis) — proxy apa adanya.
      return mediaGetSmart(c.env, row.r2_key, c.req, {
        'content-disposition': `inline; filename="${row.filename.replace(/[^\w.-]/g, '_')}"`,
        'x-content-type-options': 'nosniff',
      });
    }

    // Jalur lama (aplikasi VPS).
    const head = await c.env.PHOTOS.head(row.r2_key);
    if (!head) throw new HttpError(404, 'object_missing', 'Berkas tidak ditemukan di penyimpanan.');
    const total = head.size;
    const base: Record<string, string> = {
      'content-type': row.mime, 'cache-control': 'private, no-store', 'x-content-type-options': 'nosniff',
      'content-disposition': `inline; filename="${row.filename.replace(/[^\w.-]/g, '_')}"`,
      'accept-ranges': 'bytes', 'content-length': String(total),
    };
    const range = c.req.headers.get('range');
    if (range) {
      const m = /^bytes=(\d*)-(\d*)$/.exec(range.trim());
      if (m && (m[1] !== '' || m[2] !== '')) {
        let start: number; let end: number;
        if (m[1] === '') { const suf = Math.max(1, parseInt(m[2], 10)); start = Math.max(0, total - suf); end = total - 1; }
        else { start = parseInt(m[1], 10); end = m[2] === '' ? total - 1 : Math.min(parseInt(m[2], 10), total - 1); }
        if (Number.isNaN(start) || Number.isNaN(end) || start > end || start >= total) {
          return new Response(null, { status: 416, headers: { 'content-range': `bytes */${total}` } });
        }
        const obj = await c.env.PHOTOS.get(row.r2_key, { range: { offset: start, length: end - start + 1 } });
        if (!obj) throw new HttpError(404, 'object_missing', 'Berkas tidak ditemukan di penyimpanan.');
        return new Response(obj.body, { status: 206, headers: { ...base, 'content-range': `bytes ${start}-${end}/${total}`, 'content-length': String(end - start + 1) } });
      }
    }
    const obj = await c.env.PHOTOS.get(row.r2_key);
    if (!obj) throw new HttpError(404, 'object_missing', 'Berkas tidak ditemukan di penyimpanan.');
    return new Response(obj.body, { status: 200, headers: base });
  }),

  // ---- salin lintas workspace (scope EVERYTHING) — super admin saja ----
  route('POST', '/api/admin/cross-copy', async (c) => {
    const adm = await requireSuper(c);
    await checkRate(c, [[`xcopy:${adm.username}`, 30]]); // ringan: 30 salin / jendela
    const parsed = parseCrossCopyBody(await readJson<unknown>(c.req));
    if (!parsed.ok) throw new HttpError(400, parsed.code, parsed.message);
    const req = parsed.req;

    const srcW = await c.env.DB.prepare('SELECT id,name,code FROM accounts WHERE id=?1').bind(req.sourceWorkspaceId).first<Ws>();
    if (!srcW) throw new HttpError(404, 'not_found', 'Workspace sumber tidak ditemukan.');
    const dstW = await c.env.DB.prepare('SELECT id,name,code FROM accounts WHERE id=?1').bind(req.targetWorkspaceId).first<Ws>();
    if (!dstW) throw new HttpError(404, 'not_found', 'Workspace tujuan tidak ditemukan.');

    // Folder tujuan harus milik workspace TUJUAN ('' / null = akar galeri).
    let target: string | null = null;
    if (req.targetFolderId) {
      const f = await c.env.DB.prepare('SELECT id FROM folders WHERE account_id=?1 AND id=?2').bind(dstW.id, req.targetFolderId).first();
      if (!f) throw new HttpError(404, 'folder_not_found', 'Folder tujuan tidak ditemukan di workspace tujuan.');
      target = req.targetFolderId;
    }

    // Baris sumber (per-item — yang hilang dilaporkan per-item, bukan gagal total).
    const srcs: CrossSrc[] = [];
    const missing: string[] = [];
    for (const id of req.photoIds) {
      const r = await c.env.DB.prepare(
        'SELECT id,kind,filename,child_name,class_name,activity_name,note,extra_names,captured_at,mime,size_bytes,sha256,device_id,device_label,r2_key FROM photos WHERE account_id=?1 AND id=?2',
      ).bind(srcW.id, id).first<CrossSrc>();
      if (r) srcs.push(r); else missing.push(id);
    }
    if (!srcs.length) throw new HttpError(404, 'not_found', 'Foto sumber tidak ditemukan.');

    const { total, tooLarge } = crossCopyTotal(srcs);
    if (tooLarge) throw new HttpError(413, 'too_large', 'Total ukuran salinan maksimal 250 MB per permintaan. Salin sedikit-sedikit.');

    // Kuota workspace TUJUAN naik atomik untuk seluruh batch; gagal di tengah di-refund.
    const q = await c.env.DB.prepare(
      'UPDATE accounts SET used_bytes = used_bytes + ?1 WHERE id = ?2 AND used_bytes + reserved_bytes + ?1 <= quota_bytes',
    ).bind(total, dstW.id).run();
    if (!q.meta.changes)
      throw new HttpError(413, 'quota_exceeded', `Kuota workspace "${dstW.name}" tidak cukup untuk ${srcs.length} berkas.`);

    const t = now();
    const created: string[] = [];
    const failed: Array<{ id: string; code: string; message: string }> =
      missing.map((id) => ({ id, code: 'not_found', message: 'Foto tidak ditemukan.' }));
    let refund = 0;
    for (const s of srcs) {
      const newId = uuid();
      const newKey = 'photos/' + dstW.id + '/' + newId;
      try {
        const mdest = await copyMedia(c.env, s.r2_key, newKey, s.mime); // R103: lokasi salinan (vps/emerg)
        try {
          const row = buildCopiedRow(s, { accountId: dstW.id, photoId: newId, r2Key: newKey, folderId: target, at: t });
          await c.env.DB.prepare(
            'INSERT INTO photos(account_id,id,kind,filename,child_name,class_name,activity_name,note,extra_names,captured_at,saved_at,mime,size_bytes,sha256,device_id,device_label,r2_key,created_at,updated_at,version,folder_id,media_dest) ' +
            'VALUES(?1,?2,?3,?4,?5,?6,?7,?8,?19,?9,?10,?11,?12,?13,?14,?15,?16,?17,?17,1,?18,?20)',
          ).bind(row.account_id, row.id, row.kind, row.filename, row.child_name, row.class_name, row.activity_name, row.note, row.captured_at, row.saved_at, row.mime, row.size_bytes, row.sha256, row.device_id, row.device_label, row.r2_key, row.created_at, row.folder_id, row.extra_names, mdest).run();
          await copyThumb(c.env, srcW.id, s.id, dstW.id, newId);
          created.push(newId);
        } catch (e) {
          // Baris gagal (sangat jarang) - bersihkan salinan media agar tak jadi sampah.
          await mediaDeleteSmart(c.env, newKey).catch(() => {});
          throw e;
        }
      } catch (e) {
        refund += s.size_bytes;
        const he = e instanceof HttpError ? e : null;
        failed.push({ id: s.id, code: he ? he.code : 'copy_failed', message: he ? he.message : 'Gagal menyalin berkas. Coba lagi.' });
      }
    }
    if (refund > 0) {
      await c.env.DB.prepare('UPDATE accounts SET used_bytes = MAX(0, used_bytes - ?1) WHERE id = ?2')
        .bind(refund, dstW.id).run();
    }
    await audit(c.env, dstW.id, 'admin_cross_copy', `${adm.username}:${srcW.code}->${dstW.code}${target ? ':' + target.slice(0, 8) : ''} ok=${created.length} gagal=${failed.length}`);
    return json({ ok: true, created, failed, totalBytes: total });
  }),
];
