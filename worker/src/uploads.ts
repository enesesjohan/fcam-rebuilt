import { requireWriteAuth } from './auth'; // R63: semua rute di berkas ini kini digerbang (tulisan)
import { assertProjectAllowed, assertCaptureAllowed } from './data'; // R44: pembatasan project; R49: delegasi capture
import { HttpError, audit, json, now, readJson, route, toHex, uuid } from './util';
import { detectMediaMime, isAllowedMime, isAllowedVideoMime, isSafeFilename, isUuid, isValidSize, validateActivity, validateClass, validateExtraNames, validateNameOrEmpty, validateNote, MAX_PHOTO_BYTES, MAX_VIDEO_BYTES, MAX_SINGLE_PUT_BYTES, MAX_CHUNK_BYTES, MAX_VIDEO_PARTS, isAllowedAudioMime, MAX_AUDIO_BYTES } from '../../shared/validation';
import { mediaConfigured, mediaPutSmart, mediaHeadSmart, mediaDeleteSmart, mediaPutDest, mediaDeleteDest, mediaBytesSmart, mediaAssembleSmart, mediaHealthy, type MediaDest } from './mediastore';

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
  chunked?: boolean; // R81: video besar diunggah berkelah
}
interface Reservation { id: string; photo_id: string; r2_key: string; reserved_size: number; status: string; meta_json: string }

// ---- R81: status unggahan berkelah (objek kecil di penyimpanan, bukan DB —
// tanpa migrasi). Kunci: {r2_key}.cst, bongkah: {r2_key}.c{n} (n mulai 0). ----
interface ChunkState { n: number; off: number; dest: MediaDest }

export function parseChunkState(b: Uint8Array | null): ChunkState | null {
  if (!b) return null;
  try {
    const j = JSON.parse(new TextDecoder().decode(b)) as { n?: unknown; off?: unknown; dest?: unknown };
    if (typeof j.n !== 'number' || !Number.isInteger(j.n) || j.n < 0) return null;
    if (typeof j.off !== 'number' || !Number.isInteger(j.off) || j.off < 0) return null;
    if (j.dest !== 'vps' && j.dest !== 'emerg') return null;
    return { n: j.n, off: j.off, dest: j.dest };
  } catch { return null; }
}

export const stateKeyOf = (r2Key: string) => `${r2Key}.cst`;
export const partKeyOf = (r2Key: string, n: number) => `${r2Key}.c${n}`;

/** Pemetaan Meta+R81 untuk pemeriksaan cepat (chunked?). */
function metaQuick(rsv: Reservation): { kind?: string; chunked?: boolean; sha256?: string | null } {
  try { return JSON.parse(rsv.meta_json) ?? {}; } catch { return {}; }
}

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
    // R81: jalur tunggal (PUT content) praktis dibatasi batas body request
    // Cloudflare (~100 MB) — video di atas itu WAJIB berkelah (rute /chunk).
    const chunked = b.chunked === true; // R81: video besar; R86: dibuka utk semua jenis (foto pelan selama kamera terbuka — klien yang memutuskan)
    if (kind === 'video' && b.size > MAX_SINGLE_PUT_BYTES && !chunked) {
      throw new HttpError(413, 'use_chunks', `Video > ${Math.floor(MAX_SINGLE_PUT_BYTES / 1e6)} MB wajib diunggah berkelah.`, { chunked: true });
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
      chunked, // R81
    };
    await c.env.DB.prepare(
      "INSERT INTO upload_reservations(id,account_id,photo_id,r2_key,reserved_size,status,meta_json,created_at,expires_at) VALUES(?1,?2,?3,?4,?5,'pending',?6,?7,?8)",
    ).bind(id, a.id, b.photoId, `photos/${a.id}/${b.photoId}`, b.size, JSON.stringify(meta), t0, t0 + (chunked ? 60 : 15) * 60_000).run(); // R81: berkelah butuh waktu lebih (60 menit)
    return json({ status: 'reserved', uploadId: id }, 201);
  }),

  route('PUT', '/api/uploads/:id/content', async (c) => {
    const a = await requireWriteAuth(c); // R63: gerbang perangkat
    const rsv = await c.env.DB.prepare('SELECT id,r2_key,reserved_size,status,meta_json FROM upload_reservations WHERE id=?1 AND account_id=?2')
      .bind(c.params.id, a.id).first<Reservation>();
    if (!rsv) throw new HttpError(404, 'not_found', 'Reservasi tidak ditemukan.');
    if (rsv.status !== 'pending') throw new HttpError(409, 'invalid_state', 'Reservasi sudah tidak aktif.');
    const rmeta = metaQuick(rsv); // R81: + chunked
    if (rmeta.chunked === true) throw new HttpError(409, 'chunk_mode', 'Reservasi berkelah — gunakan rute /api/uploads/:id/chunk.');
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

  // R81: UNGGAH BERKELAH — satu bongkah ≤ 10 MB per permintaan (melewati batas
  // body request Cloudflare). Berurutan ketat: part n hanya diterima pada
  // offset yang tepat; bila tidak cocok, server menjawab chunk_out_of_order
  // DENGAN expectPart/expectOff sehingga klien bisa lanjut tanpa mengulang.
  // Status kemajuan disimpan sebagai objek kecil di penyimpanan ({r2_key}.cst)
  // — tanpa migrasi DB. Tujuan gudang dipilih SEKALI di bongkah 0 lalu konsisten.
  route('PUT', '/api/uploads/:id/chunk', async (c) => {
    const a = await requireWriteAuth(c); // R63: gerbang perangkat
    const rsv = await c.env.DB.prepare('SELECT id,r2_key,reserved_size,status,meta_json FROM upload_reservations WHERE id=?1 AND account_id=?2')
      .bind(c.params.id, a.id).first<Reservation>();
    if (!rsv) throw new HttpError(404, 'not_found', 'Reservasi tidak ditemukan.');
    if (rsv.status !== 'pending') throw new HttpError(409, 'invalid_state', 'Reservasi sudah tidak aktif.');
    const rmeta = metaQuick(rsv);
    if (rmeta.chunked !== true) throw new HttpError(409, 'chunk_not_allowed', 'Reservasi ini bukan unggahan berkelah.');
    const kind = rmeta.kind === 'video' ? 'video' : rmeta.kind === 'audio' ? 'audio' : 'photo';

    const n = Number(c.url.searchParams.get('part'));
    const off = Number(c.url.searchParams.get('offset'));
    if (!Number.isInteger(n) || n < 0 || n >= MAX_VIDEO_PARTS) throw new HttpError(400, 'bad_part', 'Nomor bongkah tidak valid.');
    if (!Number.isInteger(off) || off < 0 || off > rsv.reserved_size) throw new HttpError(400, 'bad_offset', 'Offset bongkah tidak valid.');
    const len = Number(c.req.headers.get('content-length') ?? '0');
    if (!Number.isFinite(len) || len <= 0 || len > MAX_CHUNK_BYTES) throw new HttpError(413, 'chunk_too_large', 'Bongkah maksimal 10 MB.');
    if (off + len > rsv.reserved_size) throw new HttpError(413, 'file_too_large', 'Total melebihi reservasi.');

    const stateKey = stateKeyOf(rsv.r2_key);
    const st = parseChunkState(await mediaBytesSmart(c.env, stateKey));
    if (st) {
      // Duplikat jujur: klien mengirim ulang bongkah yang sudah tercatat
      // (mis. jawaban hilang karena jaringan) → ack tanpa menulis ulang.
      if (st.n === n + 1 && st.off === off + len) return json({ ok: true, off: st.off });
      if (st.n !== n || st.off !== off) {
        throw new HttpError(409, 'chunk_out_of_order',
          `Bongkah tidak berurutan (server menunggu #${st.n} pada offset ${st.off}).`,
          { expectPart: st.n, expectOff: st.off });
      }
    } else if (n !== 0 || off !== 0) {
      throw new HttpError(409, 'chunk_out_of_order', 'Bongkah pertama harus #0 pada offset 0.', { expectPart: 0, expectOff: 0 });
    }

    const buf = await c.req.arrayBuffer();
    const size = buf.byteLength;
    if (size !== len) throw new HttpError(400, 'bad_length', 'Ukuran isi tidak cocok dengan header.');
    const declared = (c.req.headers.get('content-type') ?? '').split(';')[0].trim();

    // Tujuan gudang dipilih SEKALI (bongkah 0) lalu konsisten sampai selesai —
    // gudang tumbang di tengah jalan tidak boleh memecah bongkah ke dua tempat.
    const dest: MediaDest = st?.dest ?? ((mediaConfigured(c.env) && await mediaHealthy(c.env)) ? 'vps' : 'emerg');

    let ct = 'application/octet-stream';
    if (n === 0) {
      const head16 = new Uint8Array(buf, 0, Math.min(16, size));
      const detected = detectMediaMime(head16);
      if (!detected) throw new HttpError(415, 'unsupported_media', 'Berkas bukan gambar/video yang valid.');
      const kindOk = kind === 'video' ? isAllowedVideoMime(detected) : kind === 'audio' ? r20AudioDetOk(detected) : isAllowedMime(detected); // R20: audio
      if (!kindOk || !r20MimeOk(detected, declared)) throw new HttpError(415, 'unsupported_media', 'Jenis berkas tidak cocok dengan yang dipesan.');
      ct = detected; // content-type final diambil dari sini saat perakitan
    }

    await mediaPutDest(c.env, dest, partKeyOf(rsv.r2_key, n), buf, ct);
    await mediaPutDest(c.env, dest, stateKey,
      new TextEncoder().encode(JSON.stringify({ n: n + 1, off: off + size, dest })).buffer as ArrayBuffer,
      'application/json');
    return json({ ok: true, off: off + size });
  }),

  // 3) FINALIZE — FIX BUG #2: ukuran dibaca dari gudang ATAU R2 darurat (yang mana saja yang punya berkasnya).
  route('POST', '/api/uploads/:id/finalize', async (c) => {
    const a = await requireWriteAuth(c); // R63: gerbang perangkat
    const rsv = await c.env.DB.prepare('SELECT id,photo_id,r2_key,reserved_size,status,meta_json FROM upload_reservations WHERE id=?1 AND account_id=?2')
      .bind(c.params.id, a.id).first<Reservation>();
    if (!rsv) throw new HttpError(404, 'not_found', 'Reservasi tidak ditemukan.');
    if (rsv.status === 'committed') return json({ status: 'synced' });
    if (rsv.status !== 'uploaded') throw new HttpError(409, 'invalid_state', 'Reservasi belum mengunggah berkas.');
    let mediaDest: MediaDest = 'vps'; // R103: lokasi blob final — dicatat ke photos.media_dest (ikon status galeri)

    // R81: unggahan berkelah — rakit bongkah menjadi berkas final dulu.
    const cm = metaQuick(rsv);
    if (cm.chunked === true) {
      const stateKey = stateKeyOf(rsv.r2_key);
      const st = parseChunkState(await mediaBytesSmart(c.env, stateKey));
      if (!st || st.n <= 0 || st.off <= 0) throw new HttpError(409, 'no_chunks', 'Bongkah belum diunggah.');
      if (st.n > MAX_VIDEO_PARTS) throw new HttpError(413, 'too_many_parts', 'Terlalu banyak bongkah.');
      const parts: string[] = [];
      for (let i = 0; i < st.n; i++) parts.push(partKeyOf(rsv.r2_key, i));
      await mediaAssembleSmart(c.env, st.dest, rsv.r2_key, parts);
      await mediaDeleteDest(c.env, st.dest, stateKey); // berkas status tak lagi diperlukan
      mediaDest = st.dest; // R103: tujuan dipilih sekali di bongkah 0 — inilah lokasi blob
    }

    let actualSize = 0;
    if (mediaConfigured(c.env)) {
      const h = await mediaHeadSmart(c.env, rsv.r2_key); // ← FIX: cek VPS atau R2 darurat
      if (!h.ok) throw new HttpError(409, 'object_missing', 'Berkas belum ada di penyimpanan.');
      actualSize = h.size;
      if (h.where === 'emerg') mediaDest = 'emerg'; // R103: hanya ada di R2 darurat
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
    // R81: bongkah — ukuran rakitan HARUS sama persis dengan reservasi
    // (klien memesan blob.size; tidak ada alasan hasil rakitan berbeda).
    if (cm.chunked === true && actualSize !== rsv.reserved_size) {
      await mediaDeleteSmart(c.env, rsv.r2_key);
      await c.env.DB.batch([
        c.env.DB.prepare('UPDATE accounts SET reserved_bytes = MAX(0, reserved_bytes - ?1) WHERE id = ?2').bind(rsv.reserved_size, a.id),
        c.env.DB.prepare("UPDATE upload_reservations SET status='released' WHERE id=?1").bind(rsv.id),
      ]);
      throw new HttpError(413, 'size_mismatch', 'Hasil rakitan bongkah tidak sama dengan yang dipesan — unggah diulang.');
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
          'INSERT INTO photos(account_id,id,kind,filename,child_name,class_name,activity_name,note,extra_names,captured_at,saved_at,mime,size_bytes,sha256,device_id,device_label,r2_key,created_at,updated_at,version,media_dest) VALUES(?1,?2,?3,?4,?5,?6,?7,?8,?18,?9,?10,?11,?12,?13,?14,?15,?16,?17,?17,1,?19)',
        ).bind(a.id, rsv.photo_id, meta.kind === 'video' ? 'video' : meta.kind === 'audio' ? 'audio' : 'photo', meta.filename, meta.childName, meta.className, meta.activityName, meta.note, meta.capturedAt, meta.savedAt, meta.mime, actualSize, meta.sha256, meta.deviceId, meta.deviceLabel, rsv.r2_key, t, JSON.stringify(meta.extraNames ?? []), mediaDest), // R47: extra_names (param ?18); R103: media_dest (param ?19)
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
    return json({ status: 'synced', dest: mediaDest }); // R103: klien mencatat lokasi blob utk ikon status
  }),

  route('POST', '/api/uploads/:id/cancel', async (c) => {
    const a = await requireWriteAuth(c); // R63: gerbang perangkat
    const rsv = await c.env.DB.prepare('SELECT id,r2_key,reserved_size,status FROM upload_reservations WHERE id=?1 AND account_id=?2')
      .bind(c.params.id, a.id).first<{ id: string; r2_key: string; reserved_size: number; status: string }>();
    if (!rsv) throw new HttpError(404, 'not_found', 'Reservasi tidak ditemukan.');
    if (rsv.status === 'pending' || rsv.status === 'uploaded') {
      if (rsv.status === 'uploaded') await mediaDeleteSmart(c.env, rsv.r2_key);
      // R81: bersihkan sisa bongkah + berkas status (bila unggahan berkelah).
      try {
        const st = parseChunkState(await mediaBytesSmart(c.env, stateKeyOf(rsv.r2_key)));
        if (st && st.n > 0) {
          for (let i = 0; i < Math.min(st.n, MAX_VIDEO_PARTS); i++) {
            await mediaDeleteDest(c.env, st.dest, partKeyOf(rsv.r2_key, i));
          }
          await mediaDeleteDest(c.env, st.dest, stateKeyOf(rsv.r2_key));
        }
      } catch { /* pembersihan terbaik — jangan menolak cancel */ }
      await c.env.DB.batch([
        c.env.DB.prepare('UPDATE accounts SET reserved_bytes = MAX(0, reserved_bytes - ?1) WHERE id = ?2').bind(rsv.reserved_size, a.id),
        c.env.DB.prepare("UPDATE upload_reservations SET status='released' WHERE id=?1").bind(rsv.id),
      ]);
    }
    return json({ ok: true });
  }),
];
