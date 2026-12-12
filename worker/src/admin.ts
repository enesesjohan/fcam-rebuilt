import { assertSameOrigin, checkRate, clientIp, hashPin, logLogin, newCode, parseCookie, recordFail } from './auth';
import { HttpError, audit, json, now, randomHex, readJson, route, safeEqual, sha256Hex, uuid, type Ctx } from './util';
import { isUuid } from '../../shared/validation'; // R44: validasi id perangkat & id project
import { isSuper } from './supercopy'; // R64: bendera super admin (media lintas workspace)

const COOKIE = 'sl_admin';
const TTL = 8 * 3600 * 1000;
const ITER = 100_000;
const PIN_RE = /^\d{6}$/;
const MIN_QUOTA = 100_000_000;
const MAX_QUOTA = 10_000_000_000_000;
const COMPRESSION_TIERS = ['original', 'low', 'medium', 'high', 'extreme'];
const VIDEO_PROFILES_W = ['a', 'b', 'c']; // R40: batas atas profil kompresi video per workspace

const pepper = (c: Ctx) => c.env.PIN_PEPPER ?? '';
const hashAdmin = (pw: string, salt: string, p: string) => hashPin(`admin:${pw}`, salt, ITER, p);

export async function getAdmin(c: Ctx): Promise<{ id: string; username: string; super: number; sid: string } | null> { // R64: +super
  const token = parseCookie(c.req.headers.get('cookie'))[COOKIE];
  if (!token || token.length < 20) return null;
  const sid = await sha256Hex(token);
  const row = await c.env.DB.prepare(
    'SELECT a.id AS id, a.username AS username, a.super AS super FROM admin_sessions s JOIN admins a ON a.id = s.admin_id WHERE s.id = ?1 AND s.expires_at > ?2',
  ).bind(sid, now()).first<{ id: string; username: string; super: number }>();
  return row ? { ...row, sid } : null;
}

export async function requireAdmin(c: Ctx) {
  assertSameOrigin(c);
  const a = await getAdmin(c);
  if (!a) throw new HttpError(401, 'unauthorized', 'Sesi admin berakhir. Muat ulang halaman dan masuk lagi.');
  return a;
}

// R64: rute khusus SATU akun super admin (admins.super = 1) — melihat media
// semua workspace + salin lintas workspace. Admin biasa ditolak (403).
export async function requireSuper(c: Ctx) {
  const a = await requireAdmin(c);
  if (!isSuper(a)) throw new HttpError(403, 'super_required', 'Aksi ini hanya untuk akun super admin.');
  return a;
}

async function adminCookie(c: Ctx, adminId: string): Promise<string> {
  const token = randomHex(32);
  const t = now();
  await c.env.DB.prepare('INSERT INTO admin_sessions(id,admin_id,created_at,expires_at) VALUES(?1,?2,?3,?4)')
    .bind(await sha256Hex(token), adminId, t, t + TTL).run();
  await c.env.DB.prepare('DELETE FROM admin_sessions WHERE expires_at < ?1').bind(t).run();
  const secure = c.url.protocol === 'https:' ? '; Secure' : '';
  return `${COOKIE}=${token}; Path=/; HttpOnly; SameSite=Strict; Max-Age=${TTL / 1000}${secure}`;
}

function chunk<T>(arr: T[], size = 100): T[][] {
  const out: T[][] = [];
  for (let i = 0; i < arr.length; i += size) out.push(arr.slice(i, i + size));
  return out;
}

export const adminRoutes = [
  route('POST', '/api/admin/login', async (c) => {
    assertSameOrigin(c);
    const ip = clientIp(c);
    const b = await readJson<{ username?: string; password?: string }>(c.req);
    const username = typeof b.username === 'string' ? b.username.trim().toLowerCase().slice(0, 60) : '';
    const password = typeof b.password === 'string' ? b.password.slice(0, 200) : '';
    await checkRate(c, [[`admin:user:${username}`, 5], [`admin:ip:${ip}`, 10]]);
    const acc = username ? await c.env.DB.prepare('SELECT id,username,password_hash,salt,iterations,super FROM admins WHERE username=?1').bind(username)
      .first<{ id: string; username: string; password_hash: string; salt: string; iterations: number; super: number }>() : null; // R64: +super
    const calc = await hashAdmin(password, acc?.salt ?? '00'.repeat(16), pepper(c));
    if (!acc || password.length < 10 || !safeEqual(calc, acc.password_hash)) {
      await recordFail(c, [`admin:user:${username}`, `admin:ip:${ip}`]);
      await audit(c.env, null, 'admin_login_fail', username.slice(0, 60));
      await logLogin(c.env, { code: `(admin) ${username}`, ok: false, reason: 'sandi salah', ip, device: 'Admin (web)' }); // R51 #3
      throw new HttpError(401, 'invalid_credentials', 'Nama pengguna atau kata sandi admin salah.');
    }
    await c.env.DB.prepare('DELETE FROM login_attempts WHERE key = ?1').bind(`admin:user:${username}`).run();
    await audit(c.env, null, 'admin_login', username.slice(0, 60));
    await logLogin(c.env, { code: `(admin) ${username}`, ok: true, ip, device: 'Admin (web)' }); // R51 #3
    return json({ admin: { username: acc.username, super: isSuper(acc) } }, 200, { 'set-cookie': await adminCookie(c, acc.id) }); // R64: +super
  }),

  route('POST', '/api/admin/logout', async (c) => {
    assertSameOrigin(c);
    const a = await getAdmin(c);
    if (a) await c.env.DB.prepare('DELETE FROM admin_sessions WHERE id=?1').bind(a.sid).run();
    const secure = c.url.protocol === 'https:' ? '; Secure' : '';
    return json({ ok: true }, 200, { 'set-cookie': `${COOKIE}=; Path=/; HttpOnly; SameSite=Strict; Max-Age=0${secure}` });
  }),

  route('GET', '/api/admin/session', async (c) => {
    const a = await getAdmin(c);
    if (!a) throw new HttpError(401, 'unauthorized', 'Belum masuk.');
    return json({ admin: { username: a.username, super: isSuper(a) } }); // R64: +super (tab Media)
  }),

  route('GET', '/api/admin/workspaces', async (c) => {
    await requireAdmin(c);
    const r = await c.env.DB.prepare(
      `SELECT a.id AS id, a.code AS code, a.name AS name, a.status AS status, a.quota_bytes AS quota_bytes,
              a.used_bytes AS used_bytes, a.reserved_bytes AS reserved_bytes, a.created_at AS created_at,
              a.compression_level AS compression, a.video_profile AS videoProfile,
              (SELECT COUNT(*) FROM photos p WHERE p.account_id = a.id) AS photo_count,
              (SELECT COUNT(*) FROM photos p2 WHERE p2.account_id = a.id AND p2.starred = 1) AS starred_count
       FROM accounts a ORDER BY a.created_at DESC LIMIT 500`,
    ).all<{ id: string; code: string; name: string; status: string; quota_bytes: number; used_bytes: number; reserved_bytes: number; created_at: number; compression: string | null; videoProfile: string | null; photo_count: number; starred_count: number }>();
    return json({
      workspaces: r.results.map((w) => ({
        id: w.id, code: w.code, name: w.name, status: w.status === 'locked' ? 'locked' : 'active',
        quotaBytes: w.quota_bytes, usedBytes: w.used_bytes, reservedBytes: w.reserved_bytes,
        compression: w.compression || 'medium',
        videoProfile: VIDEO_PROFILES_W.includes(w.videoProfile || '') ? (w.videoProfile as string) : 'a', // R40
        photoCount: w.photo_count, starredCount: w.starred_count, createdAt: w.created_at, // R51 #2: favorit utk dasbor + CSV
      })),
    });
  }),

  route('POST', '/api/admin/workspaces', async (c) => {
    const adm = await requireAdmin(c);
    const b = await readJson<{ name?: string; pin?: string; quotaBytes?: number }>(c.req);
    const name = typeof b.name === 'string' ? b.name.replace(/\s+/g, ' ').trim() : '';
    if (name.length < 2 || name.length > 60) throw new HttpError(400, 'invalid_name', 'Nama workspace 2–60 karakter.');
    const pin = typeof b.pin === 'string' && PIN_RE.test(b.pin) ? b.pin : String(100000 + Math.floor(Math.random() * 900000));
    if (c.env.BOOTSTRAP_PIN && pin === c.env.BOOTSTRAP_PIN) throw new HttpError(400, 'pin_same_as_bootstrap', 'PIN tidak boleh sama dengan PIN aktivasi.');
    const quota = typeof b.quotaBytes === 'number' && Number.isInteger(b.quotaBytes) && b.quotaBytes >= MIN_QUOTA && b.quotaBytes <= MAX_QUOTA
      ? b.quotaBytes : 1_000_000_000;
    const id = uuid();
    const salt = randomHex(16);
    const hash = await hashPin(pin, salt, ITER, pepper(c));
    let code = newCode();
    for (let i = 0; ; i++) {
      try {
        await c.env.DB.prepare('INSERT INTO accounts(id,code,name,pin_hash,pin_salt,pin_iterations,quota_bytes,created_at) VALUES(?1,?2,?3,?4,?5,?6,?7,?8)')
          .bind(id, code, name, hash, salt, ITER, quota, now()).run();
        break;
      } catch (e) { if (i > 5) throw e; code = newCode(); }
    }
    await audit(c.env, null, 'admin_create_workspace', `${adm.username}:${name}`);
    return json({ workspace: { id, code, name, quotaBytes: quota, pin } }, 201);
  }),

  route('PATCH', '/api/admin/workspaces/:id', async (c) => {
    const adm = await requireAdmin(c);
    const b = await readJson<{ status?: string; quotaBytes?: number; compressionLevel?: string; videoProfile?: string }>(c.req);
    const acc = await c.env.DB.prepare('SELECT id,used_bytes,reserved_bytes FROM accounts WHERE id=?1').bind(c.params.id)
      .first<{ id: string; used_bytes: number; reserved_bytes: number }>();
    if (!acc) throw new HttpError(404, 'not_found', 'Workspace tidak ditemukan.');
    if (b.status !== undefined) {
      if (b.status !== 'active' && b.status !== 'locked') throw new HttpError(400, 'invalid_status', 'Status tidak valid.');
      await c.env.DB.batch([
        c.env.DB.prepare('UPDATE accounts SET status=?1 WHERE id=?2').bind(b.status, acc.id),
        c.env.DB.prepare('DELETE FROM sessions WHERE account_id=?1').bind(acc.id),
      ]);
      await audit(c.env, null, b.status === 'locked' ? 'admin_lock' : 'admin_unlock', `${adm.username}:${acc.id}`);
    }
    if (typeof b.quotaBytes === 'number') {
      if (!Number.isInteger(b.quotaBytes) || b.quotaBytes < acc.used_bytes + acc.reserved_bytes || b.quotaBytes > MAX_QUOTA) {
        throw new HttpError(400, 'invalid_quota', 'Kuota tidak valid (tidak boleh lebih kecil dari yang sudah terpakai).');
      }
      await c.env.DB.prepare('UPDATE accounts SET quota_bytes=?1 WHERE id=?2').bind(b.quotaBytes, acc.id).run();
      await audit(c.env, null, 'admin_quota', `${adm.username}:${acc.id}`);
    }
    if (b.compressionLevel !== undefined) {
      if (typeof b.compressionLevel !== 'string' || !COMPRESSION_TIERS.includes(b.compressionLevel)) {
        throw new HttpError(400, 'invalid_compression', 'Tingkat kompresi tidak valid.');
      }
      await c.env.DB.prepare('UPDATE accounts SET compression_level=?1 WHERE id=?2').bind(b.compressionLevel, acc.id).run();
      await audit(c.env, null, 'admin_compression', `${adm.username}:${acc.id}:${b.compressionLevel}`);
    }
    if (b.videoProfile !== undefined) { // R40: batas atas profil video A/B/C
      if (typeof b.videoProfile !== 'string' || !VIDEO_PROFILES_W.includes(b.videoProfile)) {
        throw new HttpError(400, 'invalid_video_profile', 'Profil video tidak valid (A, B, atau C).');
      }
      await c.env.DB.prepare('UPDATE accounts SET video_profile=?1 WHERE id=?2').bind(b.videoProfile, acc.id).run();
      await audit(c.env, null, 'admin_video_profile', `${adm.username}:${acc.id}:${b.videoProfile}`);
    }
    return json({ ok: true });
  }),

  route('POST', '/api/admin/workspaces/:id/reset-pin', async (c) => {
    const adm = await requireAdmin(c);
    const b = await readJson<{ newPin?: string }>(c.req);
    if (!PIN_RE.test(b.newPin ?? '')) throw new HttpError(400, 'invalid_pin', 'PIN harus 6 digit angka.');
    if (c.env.BOOTSTRAP_PIN && b.newPin === c.env.BOOTSTRAP_PIN) throw new HttpError(400, 'pin_same_as_bootstrap', 'PIN tidak boleh sama dengan PIN aktivasi.');
    const acc = await c.env.DB.prepare('SELECT id FROM accounts WHERE id=?1').bind(c.params.id).first<{ id: string }>();
    if (!acc) throw new HttpError(404, 'not_found', 'Workspace tidak ditemukan.');
    const salt = randomHex(16);
    const hash = await hashPin(b.newPin!, salt, ITER, pepper(c));
    await c.env.DB.batch([
      c.env.DB.prepare('UPDATE accounts SET pin_hash=?1,pin_salt=?2,pin_iterations=?3 WHERE id=?4').bind(hash, salt, ITER, acc.id),
      c.env.DB.prepare('DELETE FROM sessions WHERE account_id=?1').bind(acc.id),
    ]);
    await audit(c.env, null, 'admin_reset_pin', `${adm.username}:${acc.id}`);
    return json({ ok: true });
  }),

  // PEMELIHARAAN: reservasi kedaluwarsa + sapu berkas yatim.
  route('POST', '/api/admin/maintenance', async (c) => {
    const adm = await requireAdmin(c);
    const t = now();
    const cutoff = t - 3600_000;

    const rel = await c.env.DB.prepare(
      `UPDATE accounts SET reserved_bytes = MAX(0, reserved_bytes - (
         SELECT COALESCE(SUM(r.reserved_size),0) FROM upload_reservations r
         WHERE r.account_id = accounts.id AND r.status IN ('pending','uploaded') AND r.expires_at < ?1))
       WHERE EXISTS (SELECT 1 FROM upload_reservations x
         WHERE x.account_id = accounts.id AND x.status IN ('pending','uploaded') AND x.expires_at < ?1)`,
    ).bind(t).run();
    const rel2 = await c.env.DB.prepare(
      "UPDATE upload_reservations SET status='expired' WHERE status IN ('pending','uploaded') AND expires_at < ?1",
    ).bind(t).run();
    const releasedExpired = (rel.meta.changes ?? 0) > 0 || (rel2.meta.changes ?? 0) > 0;

    let photoObjects = 0, orphanPhotosDeleted = 0, pages = 0, more = false;
    let cursor: string | undefined;
    do {
      const page = await c.env.PHOTOS.list({ prefix: 'photos/', limit: 500, cursor });
      pages++;
      for (const part of chunk(page.objects)) {
        const keys = part.map((o) => o.key);
        const live = new Set<string>();
        const reserved = new Set<string>();
        const qs = keys.map(() => '?').join(',');
        const a = await c.env.DB.prepare(`SELECT r2_key AS k FROM photos WHERE r2_key IN (${qs})`).bind(...keys).all<{ k: string }>();
        for (const r of a.results) live.add(r.k);
        const b = await c.env.DB.prepare(`SELECT r2_key AS k FROM upload_reservations WHERE status IN ('pending','uploaded') AND r2_key IN (${qs})`).bind(...keys).all<{ k: string }>();
        for (const r of b.results) reserved.add(r.k);
        for (const o of part) {
          photoObjects++;
          const up = o.uploaded instanceof Date ? o.uploaded.getTime() : 0;
          if (!live.has(o.key) && !reserved.has(o.key) && up > 0 && up < cutoff) {
            await c.env.PHOTOS.delete(o.key).catch(() => {});
            orphanPhotosDeleted++;
          }
        }
      }
      more = page.truncated;
      cursor = page.truncated ? page.cursor : undefined;
    } while (cursor && pages < 20);

    let thumbObjects = 0, orphanThumbsDeleted = 0, tPages = 0;
    let tCursor: string | undefined;
    do {
      const page = await c.env.PHOTOS.list({ prefix: 'thumbs/', limit: 500, cursor: tCursor });
      tPages++;
      const ids = page.objects.map((o) => o.key.split('/')[2]).filter((x): x is string => !!x);
      const liveIds = new Set<string>();
      for (const seg of chunk(ids)) {
        const qs = seg.map(() => '?').join(',');
        const r = await c.env.DB.prepare(`SELECT id AS i FROM photos WHERE id IN (${qs})`).bind(...seg).all<{ i: string }>();
        for (const row of r.results) liveIds.add(row.i);
      }
      for (const o of page.objects) {
        thumbObjects++;
        const pid = o.key.split('/')[2];
        const up = o.uploaded instanceof Date ? o.uploaded.getTime() : 0;
        if (pid && !liveIds.has(pid) && up > 0 && up < cutoff) {
          await c.env.PHOTOS.delete(o.key).catch(() => {});
          orphanThumbsDeleted++;
        }
      }
      tCursor = page.truncated ? page.cursor : undefined;
    } while (tCursor && tPages < 20);

    await audit(c.env, null, 'admin_maintenance', `${adm.username}: fotoYatim=${orphanPhotosDeleted} thumbYatim=${orphanThumbsDeleted}`);
    return json({ ok: true, releasedExpired, photoObjects, orphanPhotosDeleted, thumbObjects, orphanThumbsDeleted, more: more || tCursor !== undefined });
  }),

  // ---- R42: proteksi perangkat - daftar perangkat (sesi aktif) satu workspace ----
  route('GET', '/api/admin/workspaces/:id/devices', async (c) => {
    await requireAdmin(c);
    const acc = await c.env.DB.prepare('SELECT id,name FROM accounts WHERE id=?1').bind(c.params.id).first<{ id: string; name: string }>();
    if (!acc) throw new HttpError(404, 'not_found', 'Workspace tidak ditemukan.');
    const r = await c.env.DB.prepare(
      `SELECT s.id AS id, s.device AS device, s.device_id AS deviceId, s.created_at AS created_at, s.last_seen AS last_seen, s.expires_at AS expires_at,
        CASE WHEN s.device_id = '' THEN -1 ELSE (SELECT COUNT(*) FROM device_projects dp WHERE dp.account_id = s.account_id AND dp.device_id = s.device_id) END AS limited,
        (SELECT dp.policy FROM device_capture_policy dp WHERE dp.account_id = s.account_id AND dp.device_id = s.device_id) AS policy
       FROM sessions s WHERE s.account_id = ?1 AND s.expires_at > ?2 ORDER BY max(s.last_seen, s.created_at) DESC LIMIT 100`,
    ).bind(acc.id, now()).all<{ id: string; device: string | null; deviceId: string | null; created_at: number; last_seen: number; expires_at: number; limited: number; policy: string | null }>();
    return json({
      workspace: { id: acc.id, name: acc.name },
      devices: r.results.map((s) => ({ sid: s.id, device: s.device || '', deviceId: s.deviceId || '', lastSeen: s.last_seen || s.created_at, createdAt: s.created_at, expiresAt: s.expires_at, limited: s.limited, policy: s.policy || '' })), // R42 + R44 + R49: policy delegasi capture ('' = bebas)
    });
  }),

  route('DELETE', '/api/admin/workspaces/:id/devices/:sid', async (c) => {
    const adm = await requireAdmin(c);
    const acc = await c.env.DB.prepare('SELECT id FROM accounts WHERE id=?1').bind(c.params.id).first<{ id: string }>();
    if (!acc) throw new HttpError(404, 'not_found', 'Workspace tidak ditemukan.');
    if (!/^[0-9a-f]{64}$/.test(c.params.sid ?? '')) throw new HttpError(400, 'invalid_sid', 'ID sesi tidak valid.'); // R42: sid = sha256 hex 64
    const r = await c.env.DB.prepare('DELETE FROM sessions WHERE id=?1 AND account_id=?2').bind(c.params.sid, acc.id).run();
    if ((r.meta.changes ?? 0) === 0) throw new HttpError(404, 'not_found', 'Sesi tidak ditemukan (perangkat mungkin sudah keluar sendiri).');
    await audit(c.env, null, 'admin_kick_device', `${adm.username}:${acc.id}:${c.params.sid.slice(0, 8)}`); // R42
    return json({ ok: true });
  }),

  route('DELETE', '/api/admin/workspaces/:id/devices', async (c) => {
    const adm = await requireAdmin(c);
    const acc = await c.env.DB.prepare('SELECT id FROM accounts WHERE id=?1').bind(c.params.id).first<{ id: string }>();
    if (!acc) throw new HttpError(404, 'not_found', 'Workspace tidak ditemukan.');
    const r = await c.env.DB.prepare('DELETE FROM sessions WHERE account_id=?1').bind(acc.id).run(); // R42: keluarkan semua (tanpa mengunci)
    await audit(c.env, null, 'admin_kick_all', `${adm.username}:${acc.id}:n=${r.meta.changes ?? 0}`);
    return json({ ok: true, kicked: r.meta.changes ?? 0 });
  }),

  // ---- R44: project per perangkat - daftar semua project workspace + penetapan perangkat ----
  route('GET', '/api/admin/workspaces/:id/device-projects/:dev', async (c) => {
    await requireAdmin(c);
    const acc = await c.env.DB.prepare('SELECT id,name FROM accounts WHERE id=?1').bind(c.params.id).first<{ id: string; name: string }>();
    if (!acc) throw new HttpError(404, 'not_found', 'Workspace tidak ditemukan.');
    if (!isUuid(c.params.dev)) throw new HttpError(400, 'invalid_device', 'ID perangkat tidak valid.');
    const projects = await c.env.DB.prepare('SELECT id,name,type,created_at AS createdAt FROM projects WHERE account_id=?1 ORDER BY created_at DESC LIMIT 1000').bind(acc.id).all();
    const asg = await c.env.DB.prepare('SELECT project_id AS pid FROM device_projects WHERE account_id=?1 AND device_id=?2 LIMIT 200').bind(acc.id, c.params.dev).all<{ pid: string }>();
    return json({ workspace: { id: acc.id, name: acc.name }, projects: projects.results, assigned: asg.results.map((x) => x.pid) }); // R44
  }),

  // ---- R44: simpan penetapan project per perangkat (ganti seluruh; kosong = hapus pembatasan) ----
  route('PUT', '/api/admin/workspaces/:id/device-projects/:dev', async (c) => {
    const adm = await requireAdmin(c);
    const acc = await c.env.DB.prepare('SELECT id FROM accounts WHERE id=?1').bind(c.params.id).first<{ id: string }>();
    if (!acc) throw new HttpError(404, 'not_found', 'Workspace tidak ditemukan.');
    if (!isUuid(c.params.dev)) throw new HttpError(400, 'invalid_device', 'ID perangkat tidak valid.');
    const b = await readJson<{ projectIds?: unknown }>(c.req);
    if (!Array.isArray(b.projectIds)) throw new HttpError(400, 'invalid_projects', 'Daftar project tidak valid.');
    const ids = [...new Set(b.projectIds.filter((x): x is string => isUuid(x)))];
    const stmts = [c.env.DB.prepare('DELETE FROM device_projects WHERE account_id=?1 AND device_id=?2').bind(acc.id, c.params.dev)]; // R44: ganti seluruh penetapan
    for (const pid of ids) {
      // INSERT..SELECT: hanya id project yang benar-benar milik workspace ini yang masuk (id asing otomatis dilewati).
      stmts.push(c.env.DB.prepare('INSERT INTO device_projects(device_id,account_id,project_id,created_at) SELECT ?1,?2,id,?3 FROM projects WHERE id=?4 AND account_id=?2').bind(c.params.dev, acc.id, now(), pid));
    }
    await c.env.DB.batch(stmts);
    await audit(c.env, null, 'admin_device_projects', `${adm.username}:${acc.id}:${c.params.dev.slice(0, 8)}:n=${ids.length}`); // R44
    return json({ ok: true, assigned: ids.length });
  }),

  // ---- R49: delegasi capture per perangkat ('' = bebas; foto / video / blokir) ----
  route('PUT', '/api/admin/workspaces/:id/device-policy/:dev', async (c) => {
    const adm = await requireAdmin(c);
    const acc = await c.env.DB.prepare('SELECT id FROM accounts WHERE id=?1').bind(c.params.id).first<{ id: string }>();
    if (!acc) throw new HttpError(404, 'not_found', 'Workspace tidak ditemukan.');
    if (!isUuid(c.params.dev)) throw new HttpError(400, 'invalid_device', 'ID perangkat tidak valid.');
    const b = await readJson<{ policy?: unknown }>(c.req);
    const p = typeof b.policy === 'string' && (b.policy === 'foto' || b.policy === 'video' || b.policy === 'blokir') ? b.policy : '';
    const stmts = [c.env.DB.prepare('DELETE FROM device_capture_policy WHERE account_id=?1 AND device_id=?2').bind(acc.id, c.params.dev)]; // R49: ganti tunggal (hapus dulu)
    if (p) stmts.push(c.env.DB.prepare('INSERT INTO device_capture_policy(device_id,account_id,policy,updated_at) VALUES(?1,?2,?3,?4)').bind(c.params.dev, acc.id, p, now()));
    await c.env.DB.batch(stmts);
    await audit(c.env, null, 'admin_capture_policy', `${adm.username}:${acc.id}:${c.params.dev.slice(0, 8)}:${p || 'bebas'}`); // R49
    return json({ ok: true, policy: p });
  }),

  // ---- R51 #2: dasbor lembaga - agregat ringkas utk kartu di halaman admin ----
  route('GET', '/api/admin/dashboard', async (c) => {
    await requireAdmin(c);
    const t = now();
    const a = await c.env.DB.prepare(
      "SELECT COUNT(*) AS n, COALESCE(SUM(status = 'active'), 0) AS active, COALESCE(SUM(status = 'locked'), 0) AS locked, COALESCE(SUM(quota_bytes), 0) AS quota, COALESCE(SUM(used_bytes), 0) AS used, COALESCE(SUM(reserved_bytes), 0) AS reserved FROM accounts",
    ).first<{ n: number; active: number; locked: number; quota: number; used: number; reserved: number }>();
    const p = await c.env.DB.prepare('SELECT COUNT(*) AS n, COALESCE(SUM(starred), 0) AS starred FROM photos')
      .first<{ n: number; starred: number }>();
    const d = await c.env.DB.prepare(
      "SELECT COUNT(DISTINCT device_id) AS n FROM sessions WHERE expires_at > ?1 AND device_id <> '' AND max(last_seen, created_at) > ?2",
    ).bind(t, t - 86_400_000).first<{ n: number }>();
    const lg = await c.env.DB.prepare(
      'SELECT COUNT(*) AS n, COALESCE(SUM(ok = 0), 0) AS fails FROM login_log WHERE at > ?1',
    ).bind(t - 86_400_000).first<{ n: number; fails: number }>();
    return json({
      workspaces: { total: a?.n ?? 0, active: a?.active ?? 0, locked: a?.locked ?? 0 },
      storage: { quotaBytes: a?.quota ?? 0, usedBytes: a?.used ?? 0, reservedBytes: a?.reserved ?? 0 },
      photos: { total: p?.n ?? 0, starred: p?.starred ?? 0 },
      devices24h: d?.n ?? 0,
      logins24h: { total: lg?.n ?? 0, failed: lg?.fails ?? 0 }, // R51 #3: staf + admin
    });
  }),

  // ---- R51 #3: pasang blokir perangkat TOTAL (lintas workspace; sesi langsung diakhiri) ----
  route('PUT', '/api/admin/device-bans/:dev', async (c) => {
    const adm = await requireAdmin(c);
    if (!isUuid(c.params.dev)) throw new HttpError(400, 'invalid_device', 'ID perangkat tidak valid.');
    const b = await readJson<{ reason?: unknown }>(c.req);
    const reason = typeof b.reason === 'string' ? b.reason.replace(/\s+/g, ' ').trim().slice(0, 120) : '';
    const lbl = await c.env.DB.prepare(
      "SELECT device AS d FROM sessions WHERE device_id = ?1 AND device <> '' ORDER BY max(last_seen, created_at) DESC LIMIT 1",
    ).bind(c.params.dev).first<{ d: string }>();
    const r = await c.env.DB.batch([
      // upsert: pasang ulang blokir memperbarui alasan; label lama dipertahankan bila sesi sudah bersih
      c.env.DB.prepare(
        'INSERT INTO device_bans(device_id, device, reason, created_at, banned_by) VALUES(?1,?2,?3,?4,?5) ' +
        'ON CONFLICT(device_id) DO UPDATE SET reason = excluded.reason, created_at = excluded.created_at, banned_by = excluded.banned_by, ' +
        "device = CASE WHEN excluded.device <> '' THEN excluded.device ELSE device_bans.device END",
      ).bind(c.params.dev, lbl?.d ?? '', reason, now(), adm.username),
      c.env.DB.prepare('DELETE FROM sessions WHERE device_id = ?1').bind(c.params.dev),
    ]);
    const kicked = (r[1] as D1Result)?.meta?.changes ?? 0;
    await audit(c.env, null, 'admin_ban_device', `${adm.username}:${c.params.dev.slice(0, 8)}:${reason || '-'}`);
    return json({ ok: true, kicked });
  }),

  // ---- R51 #3: buka blokir perangkat ----
  route('DELETE', '/api/admin/device-bans/:dev', async (c) => {
    const adm = await requireAdmin(c);
    if (!isUuid(c.params.dev)) throw new HttpError(400, 'invalid_device', 'ID perangkat tidak valid.');
    const r = await c.env.DB.prepare('DELETE FROM device_bans WHERE device_id = ?1').bind(c.params.dev).run();
    if ((r.meta.changes ?? 0) === 0) throw new HttpError(404, 'not_found', 'Perangkat ini tidak ada di daftar blokir.');
    await audit(c.env, null, 'admin_unban_device', `${adm.username}:${c.params.dev.slice(0, 8)}`);
    return json({ ok: true });
  }),

  // ---- R51 #3: daftar perangkat yang diblokir total ----
  route('GET', '/api/admin/device-bans', async (c) => {
    await requireAdmin(c);
    const r = await c.env.DB.prepare(
      'SELECT device_id AS deviceId, device AS device, reason AS reason, created_at AS createdAt, banned_by AS bannedBy FROM device_bans ORDER BY created_at DESC LIMIT 200',
    ).all<{ deviceId: string; device: string; reason: string; createdAt: number; bannedBy: string }>();
    return json({ bans: r.results });
  }),

  // ---- R51 #3: laporan percobaan masuk (staf + admin; kursor id, filter gagal) ----
  route('GET', '/api/admin/login-log', async (c) => {
    await requireAdmin(c);
    const before = Math.floor(Number(c.url.searchParams.get('before') ?? '0')) || 0;
    const failOnly = c.url.searchParams.get('fail') === '1';
    const SEL = 'SELECT id, at, code, ok, reason, ip, device, device_id AS deviceId FROM login_log';
    const sql = before > 0
      ? SEL + (failOnly ? ' WHERE ok = 0 AND id < ?1' : ' WHERE id < ?1') + ' ORDER BY id DESC LIMIT 101'
      : SEL + (failOnly ? ' WHERE ok = 0' : '') + ' ORDER BY id DESC LIMIT 101';
    const rows = before > 0
      ? (await c.env.DB.prepare(sql).bind(before).all<{ id: number; at: number; code: string; ok: number; reason: string; ip: string; device: string; deviceId: string }>()).results
      : (await c.env.DB.prepare(sql).all<{ id: number; at: number; code: string; ok: number; reason: string; ip: string; device: string; deviceId: string }>()).results;
    const t = now();
    const c24 = await c.env.DB.prepare('SELECT COUNT(*) AS n, COALESCE(SUM(ok = 0), 0) AS fails FROM login_log WHERE at > ?1')
      .bind(t - 86_400_000).first<{ n: number; fails: number }>();
    const logins = rows.slice(0, 100).map((x) => ({ id: x.id, at: x.at, code: x.code, ok: !!x.ok, reason: x.reason || '', ip: x.ip || '', device: x.device || '', deviceId: x.deviceId || '' }));
    return json({ logins, hasMore: rows.length > 100, nextBefore: logins.length ? logins[logins.length - 1].id : 0, last24h: { total: c24?.n ?? 0, failed: c24?.fails ?? 0 } });
  }),

  // ---- R42: penampil log aktivitas (audit) - terbaru dulu, kursor id ----
  route('GET', '/api/admin/audit', async (c) => {
    await requireAdmin(c);
    const before = Math.floor(Number(c.url.searchParams.get('before') ?? '0')) || 0;
    const SEL = 'SELECT e.id AS id, e.type AS type, e.at AS at, e.detail AS detail, a.code AS code, a.name AS name FROM audit_events e LEFT JOIN accounts a ON a.id = e.account_id';
    const rows = before > 0
      ? (await c.env.DB.prepare(SEL + ' WHERE e.id < ?1 ORDER BY e.id DESC LIMIT 101').bind(before)
        .all<{ id: number; type: string; at: number; detail: string | null; code: string | null; name: string | null }>()).results
      : (await c.env.DB.prepare(SEL + ' ORDER BY e.id DESC LIMIT 101')
        .all<{ id: number; type: string; at: number; detail: string | null; code: string | null; name: string | null }>()).results;
    const events = rows.slice(0, 100);
    return json({ events, hasMore: rows.length > 100, nextBefore: events.length ? events[events.length - 1].id : 0 }); // R42
  }),
];
