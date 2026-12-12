import { requireWriteAuth } from './auth'; // R63: semua rute di berkas ini kini digerbang (tulisan)
import { assertProjectAllowed, assertCaptureAllowed } from './data'; // R44: pembatasan project; R49: delegasi capture
import { HttpError, audit, json, now, readJson, route, toHex, uuid } from './util';
import { detectMediaMime, isAllowedMime, isAllowedVideoMime, isSafeFilename, isUuid, isValidSize, validateActivity, validateClass, validateExtraNames, validateNameOrEmpty, validateNote, MAX_PHOTO_BYTES, MAX_VIDEO_BYTES, isAllowedAudioMime, MAX_AUDIO_BYTES } from '../../shared/validation';
import { mediaConfigured, mediaPutSmart, mediaHeadSmart, mediaDeleteSmart } from './mediastore';

// R20: audio — audio/webm & audio/mp4 hidup di kontainer yang sama dengan video
// (magic bytes tidak bisa membedakan treknya), jadi deteksi kontainer diterima untuk
// deklarasi audio; WAV/MP3 punya tanda tangan unik (deteksi persis).
function r20MimeOk(detected: string | null, declared: string): boolean {
  if (detected === declared) return true;
  return (detected === 'video/webm' && declared === 'audio/webm')
    || (detected === 'video/mp4' && declared === 'audio/mp4');
}
function r20AudioDetOk(detected: string | null): boolean {
  return isAllowedAudioMime(detected) || detected === 'video/webm' || detected === 'video/mp4';
}

const RESERVATION_TTL = 15 * 60_000;

interface ReserveBody {
  photoId?: string; size?: number; mime?: string; filename?: string;
  childName?: string; className?: string; activityName?: string; note?: string;
  extraNames?: string[]; // R47: foto bersama
  capturedAt?: number; savedAt?: number; sha256?: string;
  deviceId?: string; deviceLabel?: string; kind?: string;
}
interface Reservation { id: string; photo_id: string; r2_key: string; reserved_size: number; status: string; meta_json: string }

async function sha256HexBuf(buf: ArrayBuffer): Promise<string> {
  return toHex(new Uint8Array(await crypto.subtle.digest('SHA-256', buf)));
}

export const uploadRoutes = [
  route('POST', '/api/uploads/reserve', async (c) => {
    const a = await requireWriteAuth(c); // R63: gerbang perangkat
    const b = await readJson<ReserveBody>(c.req);
    if (!isUuid(b.photoId)) throw new HttpError(400, 'invalid_photo_id', 'ID foto tidak valid.');
    const kind = b.kind === 'video' ? 'video' : b.kind === 'audio' ? 'audio' : 'photo'; // R20: audio
    const max = kind === 'video' ? MAX_VIDEO_BYTES : kind === 'audio' ? MAX_AUDIO_BYTES : MAX_PHOTO_BYTES; // R20: audio
    if (typeof b.size !== 'number' || !Number.isInteger(b.size) || b.size <= 0 || b.size > max) {
      throw new HttpError(400, 'invalid_size', `Ukuran berkas tidak valid (maks ${Math.floor(max / 1e6)} MB).`);
    }
    const mime = typeof b.mime === 'string' ? b.mime.split(';')[0] : '';
    const mimeOk = kind === 'video' ? isAllowedVideoMime(mime) : kind === 'audio' ? isAllowedAudioMime(mime) : isAllowedMime(mime); // R20: audio
    if (!mimeOk) throw new HttpError(400, 'invalid_mime', 'Jenis berkas tidak didukung.');
    if (!isSafeFilename(b.filename)) throw new HttpError(400, 'invalid_filename', 'Nama file tidak valid.');
    const n = validateNameOrEmpty(b.childName); if (!n.ok) throw new HttpError(400, 'invalid_name', n.error);
    const k = validateClass(b.className); if (!k.ok) throw new HttpError(400, 'invalid_class', k.error);
    const t = validateActivity(b.activityName); if (!t.ok) throw new HttpError(400, 'invalid_activity', t.error);
    await assertProjectAllowed(c.env, a.id, a.deviceId, t.value); // R44: project di luar penetapan admin -> 403 (foto tetap aman di perangkat)
    await assertCaptureAllowed(c.env, a.id, a.deviceId, kind); // R49: delegasi capture per perangkat -> 403 (foto tetap aman di perangkat)
    const nt = validateNote(b.note); if (!nt.ok) throw new HttpError(400, 'invalid_note', nt.error);
    const ex = validateExtraNames(b.extraNames, n.value); if (!ex.ok) throw new HttpError(400, 'invalid_extra_names', ex.error); // R47: foto bersama
    const ts = (v: unknown) => (typeof v === 'number' && Number.isFinite(v) && v > 0 && v < 4102444800000 ? Math.floor(v) : now());
    const deviceId = typeof b.deviceId === 'string' ? b.deviceId.slice(0, 64) : '';
    const deviceLabel = typeof b.deviceLabel === 'string' ? b.deviceLabel.slice(0, 40) : '';
    const t0 = now();

    const exp = await c.env.DB.prepare(
      "SELECT COALESCE(SUM(reserved_size),0) AS s FROM upload_reservations WHERE account_id=?1 AND status IN ('pending','uploaded') AND expires_at < ?2",
    ).bind(a.id, t0).first<{ s: number }>();
    if (exp && exp.s > 0) {
      await c.env.DB.batch([
        c.env.DB.prepare('UPDATE accounts SET reserved_bytes = MAX(0, reserved_bytes - ?1) WHERE id = ?2').bind(exp.s, a.id),
        c.env.DB.prepare("UPDATE upload_reservations SET status='expired' WHERE account_id=?1 AND status IN ('pending','uploaded') AND expires_at < ?2").bind(a.id, t0),
      ]);
    }

    const existing = await c.env.DB.prepare('SELECT 1 AS x FROM photos WHERE account_id=?1 AND id=?2').bind(a.id, b.photoId).first();
    if (existing) return json({ status: 'already_synced' });

    const active = await c.env.DB.prepare(
      "SELECT id FROM upload_reservations WHERE account_id=?1 AND photo_id=?2 AND status IN ('pending','uploaded')",
    ).bind(a.id, b.photoId).first<{ id: string }>();
    if (active) return json({ status: 'reserved', uploadId: active.id });

    const r = await c.env.DB.prepare(
      'UPDATE accounts SET reserved_bytes = reserved_bytes + ?1 WHERE id = ?2 AND used_bytes + reserved_bytes + ?1 <= quota_bytes',
    ).bind(b.size, a.id).run();
    if (!r.meta.changes) throw new HttpError(413, 'quota_exceeded', 'Kuota cloud workspace penuh. Hapus foto lama atau hubungi admin.');

    const id = uuid();
    const meta = {
      filename: b.filename, childName: n.value, className: k.value, activityName: t.value, note: nt.value,
      extraNames: ex.value, // R47: foto bersama
      capturedAt: ts(b.capturedAt), savedAt: ts(b.savedAt), mime,
      sha256: typeof b.sha256 === 'string' && b.sha256.length === 64 ? b.sha256 : null,
      deviceId, deviceLabel, kind,
    };
    await c.env.DB.prepare(
      "INSERT INTO upload_reservations(id,account_id,photo_id,r2_key,reserved_size,status,meta_json,created_at,expires_at) VALUES(?1,?2,?3,?4,?5,'pending',?6,?7,?8)",
    ).bind(id, a.id, b.photoId, `photos/${a.id}/${b.photoId}`, b.size, JSON.stringify(meta), t0, t0 + RESERVATION_TTL).run();
    return json({ status: 'reserved', uploadId: id }, 201);
  }),

  route('PUT', '/api/uploads/:id/content', async (c) => {
    const a = await requireWriteAuth(c); // R63: gerbang perangkat
    const rsv = await c.env.DB.prepare('SELECT id,r2_key,reserved_size,status,meta_json FROM upload_reservations WHERE id=?1 AND account_id=?2')
      .bind(c.params.id, a.id).first<Reservation>();
    if (!rsv) throw new HttpError(404, 'not_found', 'Reservasi tidak ditemukan.');
    if (rsv.status !== 'pending') throw new HttpError(409, 'invalid_state', 'Reservasi sudah tidak aktif.');
    let rmeta: { kind?: string; sha256?: string | null } = {};
    try { rmeta = JSON.parse(rsv.meta_json) ?? {}; } catch { /* abaikan */ }
    const kind = rmeta.kind === 'video' ? 'video' : rmeta.kind === 'audio' ? 'audio' : 'photo'; // R20: audio
    const declared = (c.req.headers.get('content-type') ?? '').split(';')[0].trim();

    if (!mediaConfigured(c.env)) {
      // ===== JALUR LAMA (aplikasi VPS) =====
      const buf = await c.req.arrayBuffer();
      const size = buf.byteLength;
      if (size <= 0 || size > rsv.reserved_size) throw new HttpError(413, 'file_too_large', 'Ukuran berkas melebihi reservasi.');
      const detected = detectMediaMime(new Uint8Array(buf, 0, Math.min(16, size)));
      if (!detected) throw new HttpError(415, 'unsupported_media', 'Berkas bukan gambar/video yang valid.');
      const kindOk = kind === 'video' ? isAllowedVideoMime(detected) : kind === 'audio' ? r20AudioDetOk(detected) : isAllowedMime(detected); // R20: audio
      if (!kindOk || !r20MimeOk(detected, declared)) throw new HttpError(415, 'unsupported_media', 'Jenis berkas tidak cocok dengan yang dipesan.');
      if (rmeta.sha256) {
        const got = await sha256HexBuf(buf);
        if (got !== rmeta.sha256.toLowerCase()) throw new HttpError(400, 'checksum_mismatch', 'Berkas rusak saat pengiriman. Akan dicoba lagi.');
      }
      await c.env.PHOTOS.put(rsv.r2_key, buf, { httpMetadata: { contentType: detected } });
      await c.env.DB.prepare("UPDATE upload_reservations SET status='uploaded', actual_size=?1 WHERE id=?2 AND status='pending'").bind(size, rsv.id).run();
      return json({ ok: true });
    }

    // ===== JALUR WORKER (gudang VPS atau R2 darurat — otomatis) =====
    const len = Number(c.req.headers.get('content-length') ?? '0');
    if (!Number.isFinite(len) || len <= 0) throw new HttpError(411, 'length_required', 'Ukuran berkas wajib disertakan.');
    if (len > rsv.reserved_size) throw new HttpError(413, 'file_too_large', 'Ukuran berkas melebihi reservasi.');

    if (len <= MAX_PHOTO_BYTES) {
      const buf = await c.req.arrayBuffer();
      if (buf.byteLength > rsv.reserved_size) throw new HttpError(413, 'file_too_large', 'Ukuran berkas melebihi reservasi.');
      const detected = detectMediaMime(new Uint8Array(buf, 0, Math.min(16, buf.byteLength)));
      if (!detected) throw new HttpError(415, 'unsupported_media', 'Berkas bukan gambar/video yang valid.');
      const kindOk = kind === 'video' ? isAllowedVideoMime(detected) : kind === 'audio' ? r20AudioDetOk(detected) : isAllowedMime(detected); // R20: audio
      if (!kindOk || !r20MimeOk(detected, declared)) throw new HttpError(415, 'unsupported_media', 'Jenis berkas tidak cocok dengan yang dipesan.');
      if (rmeta.sha256) {
        const got = await sha256HexBuf(buf);
        if (got !== rmeta.sha256.toLowerCase()) throw new HttpError(400, 'checksum_mismatch', 'Berkas rusak saat pengiriman. Akan dicoba lagi.');
      }
      // FIX BUG #1: mediaPutSmart kini jatuh ke R2 darurat bila VPS gagal — TIDAK melempar error.
      await mediaPutSmart(c.env, rsv.r2_key, buf, detected);
      await c.env.DB.prepare("UPDATE upload_reservations SET status='uploaded', actual_size=?1 WHERE id=?2 AND status='pending'").bind(buf.byteLength, rsv.id).run();
      return json({ ok: true });
    }

    // Video (besar): alirkan langsung — memori worker tetap kecil.
    if (!c.req.body) throw new HttpError(400, 'bad_request', 'Berkas kosong.');
    const [toWarehouse, peek] = c.req.body.tee();
    const reader = peek.getReader();
    const first = await reader.read();
    await reader.cancel();
    const head16 = first.value ? new Uint8Array(first.value.slice(0, 16)) : new Uint8Array(0);
    const detected = detectMediaMime(head16);
    if (!detected) { await toWarehouse.cancel(); throw new HttpError(415, 'unsupported_media', 'Berkas bukan gambar/video yang valid.'); }
    const kindOk = kind === 'video' ? isAllowedVideoMime(detected) : kind === 'audio' ? r20AudioDetOk(detected) : isAllowedMime(detected); // R20: audio
    if (!kindOk || !r20MimeOk(detected, declared)) { await toWarehouse.cancel(); throw new HttpError(415, 'unsupported_media', 'Jenis berkas tidak cocok dengan yang dipesan.'); }
    await mediaPutSmart(c.env, rsv.r2_key, toWarehouse, detected);
    await c.env.DB.prepare("UPDATE upload_reservations SET status='uploaded', actual_size=?1 WHERE id=?2 AND status='pending'").bind(len, rsv.id).run();
    return json({ ok: true });
  }),

  // 3) FINALIZE — FIX BUG #2: ukuran dibaca dari gudang ATAU R2 darurat (yang mana saja yang punya berkasnya).
  route('POST', '/api/uploads/:id/finalize', async (c) => {
    const a = await requireWriteAuth(c); // R63: gerbang perangkat
    const rsv = await c.env.DB.prepare('SELECT id,photo_id,r2_key,reserved_size,status,meta_json FROM upload_reservations WHERE id=?1 AND account_id=?2')
      .bind(c.params.id, a.id).first<Reservation>();
    if (!rsv) throw new HttpError(404, 'not_found', 'Reservasi tidak ditemukan.');
    if (rsv.status === 'committed') return json({ status: 'synced' });
    if (rsv.status !== 'uploaded') throw new HttpError(409, 'invalid_state', 'Reservasi belum mengunggah berkas.');

    let actualSize = 0;
    if (mediaConfigured(c.env)) {
      const h = await mediaHeadSmart(c.env, rsv.r2_key); // ← FIX: cek VPS atau R2 darurat
      if (!h.ok) throw new HttpError(409, 'object_missing', 'Berkas belum ada di penyimpanan.');
      actualSize = h.size;
    } else {
      const head = await c.env.PHOTOS.head(rsv.r2_key);
      if (!head) throw new HttpError(409, 'object_missing', 'Berkas belum ada di penyimpanan.');
      actualSize = head.size;
    }
    if (actualSize > rsv.reserved_size) {
      await mediaDeleteSmart(c.env, rsv.r2_key);
      await c.env.DB.batch([
        c.env.DB.prepare('UPDATE accounts SET reserved_bytes = MAX(0, reserved_bytes - ?1) WHERE id = ?2').bind(rsv.reserved_size, a.id),
        c.env.DB.prepare("UPDATE upload_reservations SET status='released' WHERE id=?1").bind(rsv.id),
      ]);
      throw new HttpError(413, 'file_too_large', 'Ukuran berkas melebihi reservasi.');
    }

    const meta = JSON.parse(rsv.meta_json) as {
      filename: string; childName: string; className: string; activityName: string; note: string;
      extraNames?: string[]; // R47: foto bersama
      capturedAt: number; savedAt: number; mime: string; sha256: string | null;
      deviceId: string; deviceLabel: string; kind: string;
    };
    const already = await c.env.DB.prepare('SELECT 1 AS x FROM photos WHERE account_id=?1 AND id=?2').bind(a.id, rsv.photo_id).first();
    const t = now();
    if (!already) {
      await c.env.DB.batch([
        c.env.DB.prepare(
          'INSERT INTO photos(account_id,id,kind,filename,child_name,class_name,activity_name,note,extra_names,captured_at,saved_at,mime,size_bytes,sha256,device_id,device_label,r2_key,created_at,updated_at,version) VALUES(?1,?2,?3,?4,?5,?6,?7,?8,?18,?9,?10,?11,?12,?13,?14,?15,?16,?17,?17,1)',
        ).bind(a.id, rsv.photo_id, meta.kind === 'video' ? 'video' : meta.kind === 'audio' ? 'audio' : 'photo', meta.filename, meta.childName, meta.className, meta.activityName, meta.note, meta.capturedAt, meta.savedAt, meta.mime, actualSize, meta.sha256, meta.deviceId, meta.deviceLabel, rsv.r2_key, t, JSON.stringify(meta.extraNames ?? [])), // R47: extra_names (param ?18)
        c.env.DB.prepare('UPDATE accounts SET used_bytes = used_bytes + ?1, reserved_bytes = MAX(0, reserved_bytes - ?2) WHERE id = ?3').bind(actualSize, rsv.reserved_size, a.id),
        c.env.DB.prepare("UPDATE upload_reservations SET status='committed', actual_size=?1 WHERE id=?2 AND status='uploaded'").bind(actualSize, rsv.id),
      ]);
    } else {
      await c.env.DB.batch([
        c.env.DB.prepare('UPDATE accounts SET reserved_bytes = MAX(0, reserved_bytes - ?1) WHERE id = ?2').bind(rsv.reserved_size, a.id),
        c.env.DB.prepare("UPDATE upload_reservations SET status='committed', actual_size=?1 WHERE id=?2 AND status='uploaded'").bind(actualSize, rsv.id),
      ]);
    }
    await audit(c.env, a.id, meta.kind === 'video' ? 'video_upload' : meta.kind === 'audio' ? 'audio_upload' : 'photo_upload');
    return json({ status: 'synced' });
  }),

  route('POST', '/api/uploads/:id/cancel', async (c) => {
    const a = await requireWriteAuth(c); // R63: gerbang perangkat
    const rsv = await c.env.DB.prepare('SELECT id,r2_key,reserved_size,status FROM upload_reservations WHERE id=?1 AND account_id=?2')
      .bind(c.params.id, a.id).first<{ id: string; r2_key: string; reserved_size: number; status: string }>();
    if (!rsv) throw new HttpError(404, 'not_found', 'Reservasi tidak ditemukan.');
    if (rsv.status === 'pending' || rsv.status === 'uploaded') {
      if (rsv.status === 'uploaded') await mediaDeleteSmart(c.env, rsv.r2_key);
      await c.env.DB.batch([
        c.env.DB.prepare('UPDATE accounts SET reserved_bytes = MAX(0, reserved_bytes - ?1) WHERE id = ?2').bind(rsv.reserved_size, a.id),
        c.env.DB.prepare("UPDATE upload_reservations SET status='released' WHERE id=?1").bind(rsv.id),
      ]);
    }
    return json({ ok: true });
  }),
];
