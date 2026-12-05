import { requireAuth, requireWriteAuth } from './auth'; // R63: requireWriteAuth = gerbang perangkat utk rute tulis
import { assertWriteAllowed } from './gate'; // R63: gerbang konten media asli
import { thumbKey } from './sync';
import { HttpError, audit, json, now, readJson, route, uuid } from './util';
import type { Env } from './env';
import { isProjectType, isSafeFilename, isUuid, nameKey, validateActivity, validateClass, validateName, validateNameOrEmpty, validateNote, validateExtraNames, parseExtraNames } from '../../shared/validation';
import { mediaConfigured, mediaGetSmart, mediaDeleteSmart } from './mediastore';

export async function getStorage(env: Env, accountId: string) {
  const r = await env.DB.prepare('SELECT quota_bytes q, used_bytes u, reserved_bytes r FROM accounts WHERE id=?1').bind(accountId)
    .first<{ q: number; u: number; r: number }>();
  if (!r) throw new HttpError(404, 'not_found', 'Akun tidak ditemukan.');
  return { quotaBytes: r.q, usedBytes: r.u, reservedBytes: r.r, availableBytes: Math.max(0, r.q - r.u - r.r) };
}

// ---- R44: project per perangkat (diatur admin) ---------------------------------
/** null = perangkat TIDAK dibatasi (tanpa baris penetapan / sesi lama tanpa id
 *  perangkat); selain itu = daftar id project hasil penetapan admin (selalu >= 1). */
export async function deviceProjectIds(env: Env, accountId: string, deviceId: string): Promise<string[] | null> {
  if (!deviceId) return null; // sesi pra-R44 atau klien tak mengirim id perangkat -> bebas (perilaku lama)
  const raw = await env.DB.prepare('SELECT project_id AS pid FROM device_projects WHERE account_id=?1 AND device_id=?2 LIMIT 200').bind(accountId, deviceId).all<{ pid: string }>();
  return raw.results.length ? raw.results.map((x) => x.pid) : null;
}
/** null = tidak dibatasi; selain itu = name_key project yang diizinkan utk perangkat
 *  ini (BISA KOSONG = dibatasi ketat, mis. project penetapan sudah dihapus — gagal-tutup). */
export async function deviceProjectNames(env: Env, accountId: string, deviceId: string): Promise<string[] | null> {
  const ids = await deviceProjectIds(env, accountId, deviceId);
  if (ids === null) return null;
  const qs = ids.map(() => '?').join(',');
  const r = await env.DB.prepare(`SELECT name_key AS k FROM projects WHERE account_id=?1 AND id IN (${qs})`).bind(accountId, ...ids).all<{ k: string }>();
  return r.results.map((x) => x.k); // project terhapus tak ikut -> daftar menyusut, tetap dibatasi
}
/** R44: tolak bila perangkat dibatasi & project yang dipakai bukan penetapan admin. */
export async function assertProjectAllowed(env: Env, accountId: string, deviceId: string, activityName: string): Promise<void> {
  const lim = await deviceProjectNames(env, accountId, deviceId);
  if (lim && activityName && !lim.includes(nameKey(activityName))) {
    throw new HttpError(403, 'restricted_device', 'Project tidak diizinkan untuk perangkat ini.');
  }
}

// ---- R49: delegasi capture per perangkat (diatur admin) ------------------------
/** '' = bebas (tanpa baris / sesi lama tanpa id perangkat / nilai tak dikenal). */
export async function deviceCapturePolicy(env: Env, accountId: string, deviceId: string): Promise<'' | 'foto' | 'video' | 'blokir'> {
  if (!deviceId) return ''; // sesi pra-R44 atau klien tak mengirim id perangkat -> bebas
  const row = await env.DB.prepare('SELECT policy FROM device_capture_policy WHERE account_id=?1 AND device_id=?2')
    .bind(accountId, deviceId).first<{ policy: string }>();
  const p = row?.policy ?? '';
  return p === 'foto' || p === 'video' || p === 'blokir' ? p : '';
}
/** R49: tolak bila delegasi perangkat melarang jenis hasil kamera ini.
 *  Audio (R20 — hasil studio, bukan kamera) tidak tersentuh kebijakan. */
export async function assertCaptureAllowed(env: Env, accountId: string, deviceId: string, kind: 'photo' | 'video' | 'audio'): Promise<void> {
  if (kind === 'audio' || !deviceId) return;
  const p = await deviceCapturePolicy(env, accountId, deviceId);
  if (p === 'blokir') throw new HttpError(403, 'capture_blocked', 'Perangkat ini tidak didelegasikan untuk capture — diatur admin.');
  if (p === 'foto' && kind === 'video') throw new HttpError(403, 'capture_blocked', 'Perangkat Anda didelegasikan Untuk Foto — perekaman video dimatikan admin.');
  if (p === 'video' && kind === 'photo') throw new HttpError(403, 'capture_blocked', 'Perangkat Anda didelegasikan Untuk Video — jepret foto dimatikan admin.');
}

export const dataRoutes = [
  route('GET', '/api/health', async () => json({ ok: true })),

  route('GET', '/api/account', async (c) => {
    const a = await requireAuth(c);
    return json({ account: { id: a.id, code: a.code, name: a.name } });
  }),
  route('GET', '/api/account/storage', async (c) => json(await getStorage(c.env, (await requireAuth(c)).id))),
  route('GET', '/api/sync/status', async (c) => {
    const a = await requireAuth(c);
    const n = await c.env.DB.prepare('SELECT COUNT(*) n FROM photos WHERE account_id=?1').bind(a.id).first<{ n: number }>();
    const p = await c.env.DB.prepare("SELECT COUNT(*) n FROM upload_reservations WHERE account_id=?1 AND status IN ('pending','uploaded')").bind(a.id).first<{ n: number }>();
    return json({ storage: await getStorage(c.env, a.id), photoCount: n?.n ?? 0, pendingUploads: p?.n ?? 0 });
  }),

  // ---- anak ----
  route('GET', '/api/children', async (c) => {
    const a = await requireAuth(c);
    const r = await c.env.DB.prepare('SELECT id,name,class_name AS className FROM children WHERE account_id=?1 ORDER BY name LIMIT 5000').bind(a.id).all();
    return json({ children: r.results });
  }),
  route('POST', '/api/children', async (c) => {
    const a = await requireWriteAuth(c); // R63: gerbang perangkat
    const b = await readJson<{ id?: string; name?: string; className?: string }>(c.req);
    const n = validateName(b.name); const k = validateClass(b.className);
    if (!n.ok) throw new HttpError(400, 'invalid_name', n.error);
    if (!k.ok) throw new HttpError(400, 'invalid_class', k.error);
    const id = isUuid(b.id) ? b.id : uuid();
    await c.env.DB.prepare(
      "INSERT INTO children(id,account_id,name,name_key,class_name,created_at) VALUES(?1,?2,?3,?4,?5,?6) ON CONFLICT(account_id,name_key) DO UPDATE SET class_name=CASE WHEN excluded.class_name<>'' THEN excluded.class_name ELSE children.class_name END",
    ).bind(id, a.id, n.value, nameKey(n.value), k.value, now()).run();
    const row = await c.env.DB.prepare('SELECT id,name,class_name AS className FROM children WHERE account_id=?1 AND name_key=?2').bind(a.id, nameKey(n.value)).first();
    return json({ child: row }, 201);
  }),
  route('DELETE', '/api/children/:id', async (c) => {
    const a = await requireWriteAuth(c); // R63: gerbang perangkat
    await c.env.DB.prepare('DELETE FROM children WHERE id=?1 AND account_id=?2').bind(c.params.id, a.id).run();
    return json({ ok: true });
  }),

  // ---- kegiatan (warisan — versi aplikasi lama masih memakainya) ----
  route('GET', '/api/activities', async (c) => {
    const a = await requireAuth(c);
    const r = await c.env.DB.prepare('SELECT id,name FROM activities WHERE account_id=?1 ORDER BY name LIMIT 1000').bind(a.id).all();
    return json({ activities: r.results });
  }),
  route('POST', '/api/activities', async (c) => {
    const a = await requireWriteAuth(c); // R63: gerbang perangkat
    const b = await readJson<{ id?: string; name?: string }>(c.req);
    const n = validateActivity(b.name);
    if (!n.ok || !n.value) throw new HttpError(400, 'invalid_name', n.ok ? 'Nama kegiatan wajib diisi.' : n.error);
    const id = isUuid(b.id) ? b.id : uuid();
    await c.env.DB.prepare('INSERT INTO activities(id,account_id,name,name_key,created_at) VALUES(?1,?2,?3,?4,?5) ON CONFLICT(account_id,name_key) DO NOTHING')
      .bind(id, a.id, n.value, nameKey(n.value), now()).run();
    const row = await c.env.DB.prepare('SELECT id,name FROM activities WHERE account_id=?1 AND name_key=?2').bind(a.id, nameKey(n.value)).first();
    return json({ activity: row }, 201);
  }),
  route('DELETE', '/api/activities/:id', async (c) => {
    const a = await requireWriteAuth(c); // R63: gerbang perangkat
    await c.env.DB.prepare('DELETE FROM activities WHERE id=?1 AND account_id=?2').bind(c.params.id, a.id).run();
    return json({ ok: true });
  }),

  // ---- project ----
  route('GET', '/api/projects', async (c) => {
    const a = await requireAuth(c);
    const ids = await deviceProjectIds(c.env, a.id, a.deviceId); // R44: pembatasan project per perangkat
    const cap = await deviceCapturePolicy(c.env, a.id, a.deviceId); // R49: delegasi capture per perangkat
    if (ids === null) {
      const r = await c.env.DB.prepare('SELECT id,name,type,created_at AS createdAt FROM projects WHERE account_id=?1 ORDER BY created_at DESC LIMIT 1000').bind(a.id).all();
      return json({ projects: r.results, capturePolicy: cap });
    }
    const qs = ids.map(() => '?').join(',');
    const r = await c.env.DB.prepare(`SELECT id,name,type,created_at AS createdAt FROM projects WHERE account_id=?1 AND id IN (${qs}) ORDER BY created_at DESC LIMIT 1000`).bind(a.id, ...ids).all();
    return json({ projects: r.results, deviceRestricted: true, capturePolicy: cap }); // R44: hanya penetapan admin; R49: + delegasi capture
  }),
  route('POST', '/api/projects', async (c) => {
    const a = await requireWriteAuth(c); // R63: gerbang perangkat
    if ((await deviceProjectIds(c.env, a.id, a.deviceId)) !== null) throw new HttpError(403, 'restricted_device', 'Project dikunci admin untuk perangkat ini.'); // R44: perangkat dibatasi tak boleh membuat project
    const b = await readJson<{ id?: string; name?: string; type?: string }>(c.req);
    const n = validateActivity(b.name);
    if (!n.ok || !n.value) throw new HttpError(400, 'invalid_name', n.ok ? 'Nama project wajib diisi.' : n.error);
    if (!isProjectType(b.type)) throw new HttpError(400, 'invalid_type', 'Jenis project tidak valid.');
    const id = isUuid(b.id) ? b.id : uuid();
    await c.env.DB.prepare('INSERT INTO projects(id,account_id,name,name_key,type,created_at) VALUES(?1,?2,?3,?4,?5,?6) ON CONFLICT(account_id,name_key) DO NOTHING')
      .bind(id, a.id, n.value, nameKey(n.value), b.type, now()).run();
    const row = await c.env.DB.prepare('SELECT id,name,type FROM projects WHERE account_id=?1 AND name_key=?2').bind(a.id, nameKey(n.value)).first();
    return json({ project: row }, 201);
  }),
  route('DELETE', '/api/projects/:id', async (c) => {
    const a = await requireWriteAuth(c); // R63: gerbang perangkat
    if ((await deviceProjectIds(c.env, a.id, a.deviceId)) !== null) throw new HttpError(403, 'restricted_device', 'Project dikunci admin untuk perangkat ini.'); // R44: perangkat dibatasi tak boleh menghapus project
    await c.env.DB.prepare('DELETE FROM projects WHERE id=?1 AND account_id=?2').bind(c.params.id, a.id).run();
    return json({ ok: true });
  }),

  // ---- foto/video (cloud) ----
  route('GET', '/api/photos', async (c) => {
    const a = await requireAuth(c);
    const limit = Math.min(200, Math.max(1, Number(c.url.searchParams.get('limit')) || 50));
    const offset = Math.max(0, Number(c.url.searchParams.get('offset')) || 0);
    // R90: sampah — default hanya item AKTIF (archived=0); ?archived=1 membalik
    // (hanya item di sampah) — dipakai tampilan Sampah di galeri klien.
    const archived = c.url.searchParams.get('archived') === '1' ? 1 : 0;
    const r = await c.env.DB.prepare(
      'SELECT id,kind,filename,child_name AS childName,class_name AS className,activity_name AS activityName,note,extra_names,captured_at AS capturedAt,mime,size_bytes AS size,version,folder_id AS folderId,device_id AS deviceId,device_label AS deviceLabel,archived FROM photos WHERE account_id=?1 AND archived=?4 ORDER BY captured_at DESC LIMIT ?2 OFFSET ?3',
    ).bind(a.id, limit, offset, archived).all();
    return json({ photos: r.results.map((row) => { const { extra_names, ...rest } = row as Record<string, unknown>; return { ...rest, extraNames: parseExtraNames(extra_names) }; }) }); // R47: foto bersama
  }),
  route('GET', '/api/photos/:id', async (c) => {
    const a = await requireAuth(c);
    const row = await c.env.DB.prepare(
      'SELECT id,kind,filename,child_name AS childName,class_name AS className,activity_name AS activityName,note,extra_names,captured_at AS capturedAt,mime,size_bytes AS size,version,folder_id AS folderId,device_id AS deviceId,device_label AS deviceLabel,archived FROM photos WHERE account_id=?1 AND id=?2',
    ).bind(a.id, c.params.id).first();
    if (!row) throw new HttpError(404, 'not_found', 'Foto tidak ditemukan.');
    const { extra_names, ...rest } = row as Record<string, unknown>;
    return json({ photo: { ...rest, extraNames: parseExtraNames(extra_names) } }); // R47: foto bersama
  }),

  // Konten — Range didukung agar video bisa diputar & digeser mulus.
  route('GET', '/api/photos/:id/content', async (c) => {
    const a = await requireAuth(c);
    assertWriteAllowed(a, 'Mode terbatas: media asli tidak dapat dibuka. Selesaikan pengaturan perangkat terlebih dahulu — galeri hanya tampilan kabur.'); // R63: gerbang — tamu hanya thumbnail kabur
    const row = await c.env.DB.prepare('SELECT r2_key,mime,filename FROM photos WHERE account_id=?1 AND id=?2').bind(a.id, c.params.id)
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

  route('PATCH', '/api/photos/:id', async (c) => {
    const a = await requireWriteAuth(c); // R63: gerbang perangkat
    const b = await readJson<{ childName?: string; className?: string; activityName?: string; filename?: string; note?: string; extraNames?: string[]; starred?: 0 | 1; archived?: 0 | 1 }>(c.req); // R47: + extraNames; R50: + starred (favorit); R90: + archived (sampah)
    const n = validateNameOrEmpty(b.childName); const k = validateClass(b.className); const t = validateActivity(b.activityName);
    if (!n.ok) throw new HttpError(400, 'invalid_name', n.error);
    if (!k.ok) throw new HttpError(400, 'invalid_class', k.error);
    if (!t.ok) throw new HttpError(400, 'invalid_activity', t.error);
    if (!isSafeFilename(b.filename)) throw new HttpError(400, 'invalid_filename', 'Nama file tidak valid.');
    // R44: bila perangkat dibatasi & project foto DIUBAH ke nama di luar penetapan admin -> tolak.
    // (Nama yang sama seperti tersimpan tetap boleh — edit kolom lain foto lama tidak terhalang.)
    if (a.deviceId && t.value) {
      const cur = await c.env.DB.prepare('SELECT activity_name AS act FROM photos WHERE account_id=?1 AND id=?2').bind(a.id, c.params.id).first<{ act: string | null }>();
      if (cur && nameKey(t.value) !== nameKey(cur.act ?? '')) await assertProjectAllowed(c.env, a.id, a.deviceId, t.value);
    }
    const hasNote = Object.prototype.hasOwnProperty.call(b, 'note');
    let nt: { ok: true; value: string } | { ok: false; error: string } = { ok: true, value: '' };
    if (hasNote) {
      nt = validateNote(b.note);
      if (!nt.ok) throw new HttpError(400, 'invalid_note', nt.error);
    }
    // R47: extraNames opsional (klien lama tak mengirim -> kolom tak tersentuh).
    const hasExtra = Object.prototype.hasOwnProperty.call(b, 'extraNames');
    let ex: { ok: true; value: string[] } | { ok: false; error: string } = { ok: true, value: [] };
    if (hasExtra) {
      ex = validateExtraNames(b.extraNames, n.value);
      if (!ex.ok) throw new HttpError(400, 'invalid_extra_names', ex.error);
    }
    // R50: bintang favorit opsional (klien lama tak mengirim -> kolom tak tersentuh).
    const hasStar = Object.prototype.hasOwnProperty.call(b, 'starred');
    if (hasStar && b.starred !== 0 && b.starred !== 1) throw new HttpError(400, 'invalid_starred', 'Nilai favorit tidak valid.');
    // R90: sampah opsional (klien lama tak mengirim -> kolom tak tersentuh).
    const hasArchived = Object.prototype.hasOwnProperty.call(b, 'archived');
    if (hasArchived && b.archived !== 0 && b.archived !== 1) throw new HttpError(400, 'invalid_archived', 'Nilai sampah tidak valid.');
    // SET dibangun dinamis dari field yang hadir (bagian SQL seluruhnya internal — aman).
    const sets: string[] = ['child_name=?1', 'class_name=?2', 'activity_name=?3', 'filename=?4'];
    const args: unknown[] = [n.value, k.value, t.value, b.filename];
    if (hasNote) { sets.push(`note=?${args.length + 1}`); args.push(nt.ok ? nt.value : ''); }
    if (hasExtra) { sets.push(`extra_names=?${args.length + 1}`); args.push(JSON.stringify(ex.ok ? ex.value : [])); }
    if (hasStar) { sets.push(`starred=?${args.length + 1}`); args.push(b.starred ?? 0); } // R50: favorit (trigger photos_upd otomatis menulis photo_changes -> feed)
    if (hasArchived) { sets.push(`archived=?${args.length + 1}`); args.push(b.archived ?? 0); } // R90: sampah (trigger photos_upd menulis feed -> semua perangkat menyembunyikan/memulihkan bersamaan)
    sets.push(`updated_at=?${args.length + 1}`); args.push(now());
    const r = await c.env.DB.prepare(
      `UPDATE photos SET ${sets.join(', ')}, version=version+1 WHERE account_id=?${args.length + 1} AND id=?${args.length + 2}`,
    ).bind(...args, a.id, c.params.id).run();
    if (!r.meta.changes) throw new HttpError(404, 'not_found', 'Foto tidak ditemukan.');
    return json({ ok: true });
  }),
  route('DELETE', '/api/photos/:id', async (c) => {
    const a = await requireWriteAuth(c); // R63: gerbang perangkat
    const row = await c.env.DB.prepare('SELECT r2_key,size_bytes FROM photos WHERE account_id=?1 AND id=?2').bind(a.id, c.params.id)
      .first<{ r2_key: string; size_bytes: number }>();
    if (!row) return json({ ok: true, alreadyDeleted: true });
    let delOk = false;
    if (mediaConfigured(c.env)) delOk = await mediaDeleteSmart(c.env, row.r2_key); // gudang VPS + R2 darurat sekaligus
    else { try { await c.env.PHOTOS.delete(row.r2_key); delOk = true; } catch { delOk = false; } }
    if (!delOk) throw new HttpError(502, 'storage_error', 'Foto cloud belum bisa dihapus. Coba lagi.');
    await c.env.DB.batch([
      c.env.DB.prepare('UPDATE accounts SET used_bytes=MAX(0,used_bytes-?1) WHERE id=?2 AND EXISTS(SELECT 1 FROM photos WHERE account_id=?2 AND id=?3)').bind(row.size_bytes, a.id, c.params.id),
      c.env.DB.prepare('DELETE FROM photos WHERE account_id=?1 AND id=?2').bind(a.id, c.params.id),
    ]);
    try { await c.env.PHOTOS.delete(thumbKey(a.id, c.params.id)); } catch { /* thumbnail yatim tidak berbahaya */ }
    await audit(c.env, a.id, 'photo_delete');
    return json({ ok: true });
  }),
];
