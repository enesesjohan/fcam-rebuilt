// R23: Salin/tempel fisik - menyalin foto/video/audio ke folder tujuan sebagai
// berkas BARU: objek media baru (gudang VPS, jatuh ke R2 darurat bila perlu) +
// baris photos baru (version 1) + kuota terpakai baru. Sumber tetap utuh.
// Berbeda dengan "pindah" (R22: hanya mengubah folder_id lewat
// /api/folders/move-photos), salinan bersifat fisik dan ikut tersinkron ke
// semua perangkat lewat trigger photo_changes (INSERT menyalakan trigger).
// R64: copyMedia & copyThumb diekspor + copyThumb kini LINTAS-AKUN (sumber &
// tujuan boleh beda workspace) — dipakai adminmedia.ts (salin lintas workspace
// oleh super admin). Pemakaian salin-staf tidak berubah.
import { requireWriteAuth } from './auth'; // R63: semua rute di berkas ini kini digerbang (tulisan)
import { thumbKey } from './sync';
import { HttpError, audit, json, now, readJson, route, uuid } from './util';
import type { Env } from './env';
import { isUuid } from '../../shared/validation';
import { mediaConfigured, mediaHealthy, mediaGet, mediaPut, mediaPutSmart, mediaDeleteSmart, mediaBytes } from './mediastore';

const MAX_COPY = 10; // item per permintaan (hemat subrequest worker: 2-3 fetch per item)
const MAX_TOTAL_BYTES = 250_000_000; // total per permintaan (stream besar memakan waktu)
const EMERG = 'emerg:'; // HARUS sama dengan prefiks darurat di mediastore.ts

interface SrcRow {
  id: string; kind: string; filename: string; child_name: string; class_name: string;
  activity_name: string; note: string; extra_names: string; captured_at: number; mime: string; size_bytes: number; // R47: extra_names ikut tersalin
  sha256: string | null; device_id: string; device_label: string; r2_key: string;
}

/** Salin isi berkas media. Jalur: gudang -> gudang (stream, tanpa buffer besar).
 *  Bila sumber hanya ada di R2 darurat (unggahan dari zaman gudang mati), baca
 *  dari R2 lalu tulis lewat mediaPutSmart (mendarat kembali di gudang bila sehat).
 *  Bila gudang sedang tidak sehat: R2 darurat -> R2 darurat (tetap bisa jalan).
 *  R64: kini diekspor — dipakai juga oleh adminmedia.ts (salin lintas workspace).
 *  R103: mengembalikan LOKASI salinan hasil ('vps' | 'emerg') — dicatat ke
 *  photos.media_dest (ikon status galeri). */
export async function copyMedia(env: Env, srcKey: string, dstKey: string, mime: string): Promise<'vps' | 'emerg'> {
  if (mediaConfigured(env) && await mediaHealthy(env)) {
    let streamed = false;
    try {
      const res = await mediaGet(env, srcKey, new Request('https://media.internal/fetch'), {});
      if (res.status === 200 && res.body) {
        await mediaPut(env, dstKey, res.body, mime);
        streamed = true;
      }
      // status lain (mis. 404) = sumber kemungkinan hanya di R2 darurat -> lanjut
    } catch { /* gudang terganggu di tengah jalan -> coba R2 darurat */ }
    if (streamed) return 'vps';
  }
  const obj = await env.PHOTOS.get(EMERG + srcKey).catch(() => null);
  if (!obj || !obj.body) throw new HttpError(404, 'object_missing', 'Berkas sumber tidak ditemukan di penyimpanan.');
  const r = await mediaPutSmart(env, dstKey, obj.body, mime); // R103: 'vps' | 'emergency'
  return r === 'emergency' ? 'emerg' : 'vps';
}

/** Salin thumbnail (kecil, hidup langsung di R2) — R64: LINTAS-AKUN: sumber dari
 *  thumbs/<srcAccountId>/<srcId>, tujuan thumbs/<dstAccountId>/<dstId> (akun
 *  sumber & tujuan boleh beda workspace — salin lintas workspace super admin).
 *  Kegagalan TIDAK fatal - perangkat lain tetap bisa meminta ulang / mengunggah
 *  thumbnail nanti. */
export async function copyThumb(env: Env, srcAccountId: string, srcId: string, dstAccountId: string, dstId: string): Promise<void> {
  try {
    const src = await env.PHOTOS.get(thumbKey(srcAccountId, srcId)).catch(() => null);
    if (src) {
      await env.PHOTOS.put(thumbKey(dstAccountId, dstId), await src.arrayBuffer(), {
        httpMetadata: { contentType: src.httpMetadata?.contentType ?? 'image/jpeg' },
      });
      return;
    }
    // thumbnail lama kadang masih di gudang (migrasi malas, ala sync.ts)
    if (mediaConfigured(env)) {
      const buf = await mediaBytes(env, thumbKey(srcAccountId, srcId));
      if (buf) await env.PHOTOS.put(thumbKey(dstAccountId, dstId), buf, { httpMetadata: { contentType: 'image/jpeg' } });
    }
  } catch { /* thumbnail opsional - jangan gagalkan salinan */ }
}

export const copyRoutes = [
  // PENTING: terdaftar SEBELUM dataRoutes agar POST /api/photos/copy tidak
  // tertelan pola /api/photos/:id (pelajaran rute "changes" di sync.ts).
  route('POST', '/api/photos/copy', async (c) => {
    const a = await requireWriteAuth(c); // R63: gerbang perangkat
    const b = await readJson<{ photoIds?: unknown; folderId?: unknown }>(c.req);
    if (!Array.isArray(b.photoIds) || b.photoIds.length === 0)
      throw new HttpError(400, 'invalid_photos', 'Pilih foto yang ingin disalin.');
    if (b.photoIds.length > MAX_COPY)
      throw new HttpError(400, 'too_many', 'Maksimal ' + MAX_COPY + ' berkas per salinan.');
    if (b.photoIds.some((x) => !isUuid(x)))
      throw new HttpError(400, 'invalid_photos', 'Ada ID foto yang tidak valid.');
    const ids = Array.from(new Set(b.photoIds as string[]));

    // Folder tujuan ('' / null = galeri akar)
    let target: string | null = null;
    if (b.folderId != null && b.folderId !== '') {
      if (!isUuid(b.folderId)) throw new HttpError(400, 'invalid_folder', 'Folder tujuan tidak valid.');
      const f = await c.env.DB.prepare('SELECT id FROM folders WHERE account_id=?1 AND id=?2')
        .bind(a.id, b.folderId).first();
      if (!f) throw new HttpError(404, 'folder_not_found', 'Folder tujuan tidak ditemukan.');
      target = b.folderId;
    }

    // Ambil baris sumber (foto yang tak ada dilaporkan per-item, bukan gagal total)
    const srcs: SrcRow[] = [];
    const missing: string[] = [];
    for (const id of ids) {
      const r = await c.env.DB.prepare(
        'SELECT id,kind,filename,child_name,class_name,activity_name,note,extra_names,captured_at,mime,size_bytes,sha256,device_id,device_label,r2_key FROM photos WHERE account_id=?1 AND id=?2',
      ).bind(a.id, id).first<SrcRow>();
      if (r) srcs.push(r); else missing.push(id);
    }
    if (!srcs.length) throw new HttpError(404, 'not_found', 'Foto sumber tidak ditemukan.');

    const total = srcs.reduce((s, r) => s + r.size_bytes, 0);
    if (total > MAX_TOTAL_BYTES)
      throw new HttpError(413, 'too_large', 'Total ukuran salinan maksimal 250 MB per permintaan. Salin sedikit-sedikit.');

    // Kuota: naikkan atomik untuk seluruh batch; yang gagal di tengah di-refund.
    const q = await c.env.DB.prepare(
      'UPDATE accounts SET used_bytes = used_bytes + ?1 WHERE id = ?2 AND used_bytes + reserved_bytes + ?1 <= quota_bytes',
    ).bind(total, a.id).run();
    if (!q.meta.changes)
      throw new HttpError(413, 'quota_exceeded', 'Kuota cloud tidak cukup untuk menyalin ' + srcs.length + ' berkas.');

    const t = now();
    const created: string[] = [];
    const failed: Array<{ id: string; code: string; message: string }> =
      missing.map((id) => ({ id, code: 'not_found', message: 'Foto tidak ditemukan.' }));
    let refund = 0;
    for (const src of srcs) {
      const newId = uuid();
      const newKey = 'photos/' + a.id + '/' + newId;
      try {
        const mdest = await copyMedia(c.env, src.r2_key, newKey, src.mime); // R103: lokasi salinan (vps/emerg)
        try {
          await c.env.DB.prepare(
            'INSERT INTO photos(account_id,id,kind,filename,child_name,class_name,activity_name,note,extra_names,captured_at,saved_at,mime,size_bytes,sha256,device_id,device_label,r2_key,created_at,updated_at,version,folder_id,media_dest) ' +
            'VALUES(?1,?2,?3,?4,?5,?6,?7,?8,?19,?9,?10,?11,?12,?13,?14,?15,?16,?17,?17,1,?18,?20)',
          ).bind(a.id, newId, src.kind, src.filename, src.child_name, src.class_name, src.activity_name, src.note, src.captured_at, t, src.mime, src.size_bytes, src.sha256, src.device_id, src.device_label, newKey, t, target, src.extra_names, mdest).run(); // R47: extra_names (param ?19); R103: media_dest (param ?20)
          await copyThumb(c.env, a.id, src.id, a.id, newId); // R64: tanda tangan lintas-akun (salin-staf: akun sama)
          created.push(newId);
        } catch (e) {
          // Baris gagal (sangat jarang) - bersihkan salinan media agar tak jadi sampah.
          await mediaDeleteSmart(c.env, newKey).catch(() => {});
          throw e;
        }
      } catch (e) {
        refund += src.size_bytes;
        const he = e instanceof HttpError ? e : null;
        failed.push({ id: src.id, code: he ? he.code : 'copy_failed', message: he ? he.message : 'Gagal menyalin berkas. Coba lagi.' });
      }
    }
    if (refund > 0) {
      await c.env.DB.prepare('UPDATE accounts SET used_bytes = MAX(0, used_bytes - ?1) WHERE id = ?2')
        .bind(refund, a.id).run();
    }
    await audit(c.env, a.id, 'photos_copy', (target === null ? 'akar' : target) + ' ok=' + created.length + ' gagal=' + failed.length);
    return json({ ok: true, created, failed });
  }),
];
