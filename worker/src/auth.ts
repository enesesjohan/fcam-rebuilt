import type { Env } from './env';
import { Ctx, HttpError, audit, fromHex, json, now, randomHex, readJson, route, safeEqual, sha256Hex, toHex, uuid } from './util';
import { GATE_MS, assertWriteAllowed, resolveGate, sessionGate } from './gate'; // R63: gerbang perangkat (murni — bebas siklus)
import { NATIVE_ORIGINS } from './cors'; // R74: asal shell native utk SameSite

const COOKIE = 'sl_session';
const SESSION_TTL = 30 * 24 * 3600 * 1000;
const ITER = 100_000; // batas PBKDF2 di runtime Workers
const WINDOW = 15 * 60_000;
const MAX_PER_KEY = 5;
const MAX_PER_IP = 20;
const CODE_ALPHABET = 'ABCDEFGHJKMNPQRSTUVWXYZ23456789';

export interface Auth { id: string; code: string; name: string; sid: string; compression: string; videoProfile: string; deviceId: string; gateOk: boolean; gateDeadline: number } // R40: batas atas profil video; R44: id perangkat; R63: gerbang perangkat

export const normCode = (s: unknown) => (typeof s === 'string' ? s.toUpperCase().replace(/[^A-Z0-9]/g, '') : '');
export const normDevice = (s: unknown) => (typeof s === 'string' ? s.replace(/\s+/g, ' ').trim().slice(0, 60) : ''); // R42: label perangkat utk daftar perangkat admin
export const normDevId = (s: unknown) => (typeof s === 'string' ? s.replace(/[^0-9a-zA-Z-]/g, '').slice(0, 64) : ''); // R44: id perangkat (UUID localStorage) utk penetapan project per perangkat

export async function hashPin(pin: string, saltHex: string, iter: number, pepper: string): Promise<string> {
  const key = await crypto.subtle.importKey('raw', new TextEncoder().encode(`${pin}:${pepper}`), 'PBKDF2', false, ['deriveBits']);
  const bits = await crypto.subtle.deriveBits({ name: 'PBKDF2', hash: 'SHA-256', salt: fromHex(saltHex), iterations: iter }, key, 256);
  return toHex(new Uint8Array(bits));
}

export function assertSameOrigin(c: Ctx) {
  if (c.req.method === 'GET' || c.req.method === 'HEAD') return;
  const origin = c.req.headers.get('origin');
  // R74b: shell native (APK Capacitor — origin https://localhost dkk) memang
  // lintas-situs terhadap worker -> dikecualikan dari cek same-origin ini.
  // (Akar bug APK #2: login ditolak "Permintaan ditolak." 403 bad_origin —
  // lapisan CORS R74 sudah benar, lapisan CSRF ini terlupa disesuaikan.)
  // Keamanan tetap utuh: (a) worker/src/cors.ts hanya mengizinkan PERSIS
  // origin ini (ACAO eksplisit, bukan *); (b) cookie utk origin native
  // dibuat SameSite=None hanya lewat jalur ini; (c) semua situs web lain
  // TETAP ditolak bad_origin di bawah — permukaan CSRF web tak melebar.
  if (origin && NATIVE_ORIGINS.has(origin)) return;
  const allowed = new Set([c.url.host, ...(c.env.ALLOWED_HOSTS ?? '').split(',').map((s) => s.trim()).filter(Boolean)]);
  let host = '';
  try { host = origin ? new URL(origin).host : ''; } catch { /* origin rusak */ }
  if (!host || !allowed.has(host)) throw new HttpError(403, 'bad_origin', 'Permintaan ditolak.');
}

export function parseCookie(h: string | null): Record<string, string> {
  const out: Record<string, string> = {};
  for (const part of (h ?? '').split(';')) {
    const i = part.indexOf('=');
    if (i > 0) out[part.slice(0, i).trim()] = part.slice(i + 1).trim();
  }
  return out;
}

export async function getAuth(c: Ctx): Promise<Auth | null> {
  const token = parseCookie(c.req.headers.get('cookie'))[COOKIE];
  if (!token || token.length < 20) return null;
  const sid = await sha256Hex(token);
  const row = await c.env.DB.prepare(
    "SELECT a.id AS id, a.code AS code, a.name AS name, a.compression_level AS compression, a.video_profile AS videoProfile, s.last_seen AS lastSeen, s.device_id AS deviceId, s.gate_ok AS gateOk, s.gate_deadline AS gateDeadline FROM sessions s JOIN accounts a ON a.id = s.account_id WHERE s.id = ?1 AND s.expires_at > ?2 AND a.status = 'active'",
  ).bind(sid, now()).first<{ id: string; code: string; name: string; compression: string | null; videoProfile: string | null; lastSeen: number | null; deviceId: string | null; gateOk: number | null; gateDeadline: number | null }>();
  if (!row) return null;
  const t = now();
  const gateDeadline = row.gateDeadline || 0;
  // R63: sesi mode terbatas yang sudah lewat batas 3 menit = tamu dikeluarkan
  // (dipaksa masuk lagi — login berikutnya membuka jendela baru bila perlu).
  if (gateDeadline > 0 && t > gateDeadline) {
    throw new HttpError(401, 'gate_expired', 'Waktu pengaturan perangkat habis. Silakan masuk kembali dan lengkapi pengaturannya.');
  }
  if (t - (row.lastSeen || 0) > 600_000) { // R42: aktivitas terakhir utk daftar perangkat admin (hemat tulis: maks 1x per 10 menit)
    await c.env.DB.prepare('UPDATE sessions SET last_seen=?2 WHERE id=?1').bind(sid, t).run();
  }
  return { ...row, compression: row.compression || 'medium', videoProfile: row.videoProfile || 'a', deviceId: row.deviceId || '', gateOk: (row.gateOk ?? 1) === 1, gateDeadline, sid }; // R44: deviceId; R63: gerbang
}

export async function requireAuth(c: Ctx): Promise<Auth> {
  assertSameOrigin(c);
  const a = await getAuth(c);
  if (!a) throw new HttpError(401, 'unauthorized', 'Sesi berakhir. Silakan masuk kembali.');
  return a;
}

/** R63: gerbang perangkat — SEMUA rute tulis staf wajib lolos gerbang
 *  (nama perangkat sah + PWA terpasang; perangkat lama dikecualikan).
 *  Dipakai oleh data/uploads/folders/sync/photocopy/shutter/live. */
export async function requireWriteAuth(c: Ctx): Promise<Auth> {
  const a = await requireAuth(c);
  assertWriteAllowed(a);
  return a;
}

async function createSession(c: Ctx, accountId: string, device: string, deviceId: string, gateOk: boolean): Promise<{ cookie: string; gateDeadline: number }> { // R42: + device; R44: + deviceId; R63: + gateOk
  const token = randomHex(32);
  const t = now();
  const gateDeadline = gateOk ? 0 : t + GATE_MS; // R63: mode terbatas = jendela 3 menit utk melengkapi pengaturan
  await c.env.DB.prepare('INSERT INTO sessions(id,account_id,device,device_id,last_seen,created_at,expires_at,gate_ok,gate_deadline) VALUES(?1,?2,?3,?4,?5,?6,?7,?8,?9)')
    .bind(await sha256Hex(token), accountId, device, deviceId, t, t, t + SESSION_TTL, gateOk ? 1 : 0, gateDeadline).run(); // R42: device + last_seen (0010); R44: device_id (0011); R63: gerbang (0018)
  await c.env.DB.prepare('DELETE FROM sessions WHERE expires_at < ?1').bind(t).run();
  const secure = c.url.protocol === 'https:' ? '; Secure' : '';
  // R74: dari shell native (APK, origin https://localhost) cookie sesi harus
  // lintas-situs -> SameSite=None (selalu bersama Secure). Browser/PWA tetap
  // Strict persis seperti sebelumnya — nol perubahan di sana.
  const samesite = NATIVE_ORIGINS.has(c.req.headers.get('origin') ?? '') ? 'None' : 'Strict';
  return { cookie: `${COOKIE}=${token}; Path=/; HttpOnly; SameSite=${samesite}; Max-Age=${SESSION_TTL / 1000}${secure}`, gateDeadline };
}

export const clientIp = (c: Ctx) => c.req.headers.get('cf-connecting-ip') ?? c.req.headers.get('x-forwarded-for')?.split(',')[0]?.trim() ?? 'local';

// ---- R51 #3: blokir perangkat total + catat percobaan masuk ----
/** Cek apakah perangkat diblokir total (lintas workspace). deviceId kosong tidak pernah diblokir (perangkat lama). */
export async function isDeviceBanned(env: Env, deviceId: string): Promise<boolean> {
  if (!deviceId) return false;
  const r = await env.DB.prepare('SELECT 1 AS x FROM device_bans WHERE device_id = ?1').bind(deviceId).first();
  return !!r;
}

/** Catat satu percobaan masuk (staf & admin) ke login_log + pangkas riwayat ke 2000 baris terakhir (bounded). */
export async function logLogin(env: Env, e: { code: string; ok: boolean; reason?: string; ip: string; device: string; deviceId?: string; accountId?: string | null }): Promise<void> {
  await env.DB.batch([
    env.DB.prepare('INSERT INTO login_log(at,code,account_id,ok,reason,ip,device,device_id) VALUES(?1,?2,?3,?4,?5,?6,?7,?8)')
      .bind(now(), String(e.code ?? '').slice(0, 16), e.accountId ?? null, e.ok ? 1 : 0, String(e.reason ?? '').slice(0, 60), String(e.ip ?? '').slice(0, 64), String(e.device ?? '').slice(0, 60), String(e.deviceId ?? '').slice(0, 64)),
    env.DB.prepare('DELETE FROM login_log WHERE id <= (SELECT id FROM login_log ORDER BY id DESC LIMIT 1 OFFSET 2000)'),
  ]);
}

export async function checkRate(c: Ctx, keys: Array<[string, number]>) {
  const since = now() - WINDOW;
  for (const [key, max] of keys) {
    const r = await c.env.DB.prepare('SELECT COUNT(*) AS n, MIN(at) AS oldest FROM login_attempts WHERE key = ?1 AND at > ?2')
      .bind(key, since).first<{ n: number; oldest: number | null }>();
    if ((r?.n ?? 0) >= max) {
      const retry = Math.max(1, Math.ceil(((r?.oldest ?? now()) + WINDOW - now()) / 1000));
      throw new HttpError(429, 'rate_limited', 'Terlalu banyak percobaan. Coba lagi nanti.', { retryAfter: retry }, { 'retry-after': String(retry) });
    }
  }
}
export async function recordFail(c: Ctx, keys: string[]) {
  const t = now();
  await c.env.DB.batch([
    ...keys.map((k) => c.env.DB.prepare('INSERT INTO login_attempts(key,at) VALUES(?1,?2)').bind(k, t)),
    c.env.DB.prepare('DELETE FROM login_attempts WHERE at < ?1').bind(t - WINDOW),
  ]);
}

const pepper = (env: Env) => env.PIN_PEPPER ?? '';
const PIN_RE = /^\d{6}$/;
const BAD_CRED = () => new HttpError(401, 'invalid_credentials', 'Kode workspace atau PIN salah.');

export function newCode(): string {
  const b = crypto.getRandomValues(new Uint8Array(8));
  return Array.from(b, (x) => CODE_ALPHABET[x % CODE_ALPHABET.length]).join('');
}

export const authRoutes = [
  route('POST', '/api/auth/activate', async (c) => {
    assertSameOrigin(c);
    const ip = clientIp(c);
    await checkRate(c, [[`act:${ip}`, MAX_PER_KEY]]);
    const b = await readJson<{ name?: string; bootstrapPin?: string; newPin?: string; device?: string; deviceId?: string; deviceName?: string; pwaInstalled?: boolean }>(c.req); // R42: + device; R44: + deviceId; R63: + deviceName/pwaInstalled (gerbang)
    const name = typeof b.name === 'string' ? b.name.replace(/\s+/g, ' ').trim() : '';
    if (name.length < 2 || name.length > 60) throw new HttpError(400, 'invalid_name', 'Nama workspace 2–60 karakter.');
    if (!PIN_RE.test(b.newPin ?? '')) throw new HttpError(400, 'invalid_pin', 'PIN baru harus 6 digit angka.');
    const bootstrap = c.env.BOOTSTRAP_PIN;
    if (!bootstrap) throw new HttpError(403, 'activation_disabled', 'Aktivasi dinonaktifkan pada server ini.');
    // R51 #3: perangkat ter-ban total tidak boleh mengaktifkan workspace baru (HP hilang/dicuri)
    const devId = normDevId(b.deviceId); // R63: dipakai ban-check & gerbang
    if (await isDeviceBanned(c.env, devId)) {
      await audit(c.env, null, 'activate_banned');
      throw new HttpError(403, 'device_banned', 'Perangkat ini diblokir total oleh admin. Hubungi admin sekolah.');
    }
    if (!safeEqual(String(b.bootstrapPin ?? ''), bootstrap)) {
      await recordFail(c, [`act:${ip}`]);
      await audit(c.env, null, 'activate_fail');
      throw new HttpError(401, 'invalid_bootstrap', 'PIN aktivasi salah.');
    }
    if (safeEqual(b.newPin!, bootstrap)) throw new HttpError(400, 'pin_same_as_bootstrap', 'PIN baru tidak boleh sama dengan PIN aktivasi.');

    const id = uuid();
    const salt = randomHex(16);
    const hash = await hashPin(b.newPin!, salt, ITER, pepper(c.env));
    let code = newCode();
    for (let i = 0; ; i++) {
      try {
        await c.env.DB.prepare('INSERT INTO accounts(id,code,name,pin_hash,pin_salt,pin_iterations,created_at) VALUES(?1,?2,?3,?4,?5,?6,?7)')
          .bind(id, code, name, hash, salt, ITER, now()).run();
        break;
      } catch (e) {
        if (i > 5) throw e;
        code = newCode();
      }
    }
    await audit(c.env, id, 'activate');
    // R63: gerbang perangkat — deviceName = nama yang DIPILIH staf (bisa kosong;
    // label otomatis UA hanya utk tampilan admin, tidak dihitung sebagai nama sah)
    const gate = await resolveGate(c.env.DB, devId, normDevice(b.device), typeof b.deviceName === 'string' ? b.deviceName : '', b.pwaInstalled === true);
    const { cookie, gateDeadline } = await createSession(c, id, normDevice(b.device), devId, gate.pass); // R42: + device; R44: + deviceId
    return json({ account: { id, code, name, compression: 'medium' }, gate: { ...gate, deadline: gate.pass ? 0 : gateDeadline } }, 201, { 'set-cookie': cookie });
  }),

  route('POST', '/api/auth/login', async (c) => {
    assertSameOrigin(c);
    const ip = clientIp(c);
    const b = await readJson<{ code?: string; pin?: string; device?: string; deviceId?: string; deviceName?: string; pwaInstalled?: boolean }>(c.req); // R42: + device; R44: + deviceId; R63: + deviceName/pwaInstalled (gerbang)
    const code = normCode(b.code);
    const pin = typeof b.pin === 'string' ? b.pin : '';
    const device = normDevice(b.device); // R51: utk login_log
    const deviceId = normDevId(b.deviceId);
    await checkRate(c, [[`code:${code}`, MAX_PER_KEY], [`ip:${ip}`, MAX_PER_IP]]);
    // R51 #3: perangkat ter-ban total ditolak SETELAH rate-limit (spam tetap terbatas)
    // tapi SEBELUM kredensial diperiksa (tidak membakar bucket & tidak bocor benar/salah)
    if (deviceId && await isDeviceBanned(c.env, deviceId)) {
      await logLogin(c.env, { code, ok: false, reason: 'perangkat diblokir', ip, device, deviceId });
      await audit(c.env, null, 'login_banned');
      throw new HttpError(403, 'device_banned', 'Perangkat ini diblokir total oleh admin. Hubungi admin sekolah.');
    }

    const acc = code ? await c.env.DB.prepare('SELECT id,code,name,pin_hash,pin_salt,pin_iterations,status,compression_level AS compression,video_profile AS videoProfile FROM accounts WHERE code = ?1').bind(code)
      .first<{ id: string; code: string; name: string; pin_hash: string; pin_salt: string; pin_iterations: number; status: string; compression: string | null; videoProfile: string | null }>() : null;
    const calc = await hashPin(PIN_RE.test(pin) ? pin : '000000', acc?.pin_salt ?? '00'.repeat(16), acc?.pin_iterations ?? ITER, pepper(c.env));
    if (!acc || !PIN_RE.test(pin) || !safeEqual(calc, acc.pin_hash)) {
      await recordFail(c, [`code:${code}`, `ip:${ip}`]);
      await audit(c.env, acc?.id ?? null, 'login_fail');
      await logLogin(c.env, { code, ok: false, reason: 'kode/PIN salah', ip, device, deviceId, accountId: acc?.id ?? null }); // R51 #3
      throw BAD_CRED();
    }
    if (acc.status !== 'active') {
      await logLogin(c.env, { code, ok: false, reason: 'workspace dikunci', ip, device, deviceId, accountId: acc.id }); // R51 #3
      throw new HttpError(403, 'account_locked', 'Workspace dinonaktifkan. Hubungi admin.');
    }
    await c.env.DB.prepare('DELETE FROM login_attempts WHERE key = ?1').bind(`code:${code}`).run();
    await audit(c.env, acc.id, 'login');
    await logLogin(c.env, { code, ok: true, ip, device, deviceId, accountId: acc.id }); // R51 #3
    // R63: gerbang perangkat — hitung SETELAH kredensial sah (hanya login berhasil
    // yang boleh membuat baris device_gate; spam/rate-limit tidak menulis apa pun)
    const gate = await resolveGate(c.env.DB, deviceId, device, typeof b.deviceName === 'string' ? b.deviceName : '', b.pwaInstalled === true);
    const { cookie, gateDeadline } = await createSession(c, acc.id, device, deviceId, gate.pass); // R42: + device; R44: + deviceId
    return json({ account: { id: acc.id, code: acc.code, name: acc.name, compression: acc.compression || 'medium', videoProfile: acc.videoProfile || 'a' }, gate: { ...gate, deadline: gate.pass ? 0 : gateDeadline } }, 200, { 'set-cookie': cookie });
  }),

  route('POST', '/api/auth/logout', async (c) => {
    assertSameOrigin(c);
    // R63: sesi yang kedaluwarsa gerbang (401 gate_expired) TETAP boleh keluar.
    let a: Auth | null = null;
    try { a = await getAuth(c); } catch { a = null; }
    if (a) await c.env.DB.prepare('DELETE FROM sessions WHERE id = ?1').bind(a.sid).run();
    const secure = c.url.protocol === 'https:' ? '; Secure' : '';
    return json({ ok: true }, 200, { 'set-cookie': `${COOKIE}=; Path=/; HttpOnly; SameSite=Strict; Max-Age=0${secure}` });
  }),

  route('GET', '/api/auth/session', async (c) => {
    const a = await getAuth(c);
    if (!a) throw new HttpError(401, 'unauthorized', 'Belum masuk.');
    return json({ account: { id: a.id, code: a.code, name: a.name, compression: a.compression, videoProfile: a.videoProfile }, gate: await sessionGate(c.env.DB, a) }); // R63: + status gerbang
  }),

  // R63: gerbang perangkat — status sesi ini (utk banner/App) ...
  route('GET', '/api/device/gate', async (c) => {
    const a = await requireAuth(c);
    return json({ gate: await sessionGate(c.env.DB, a) });
  }),
  // ... dan lapor kemajuan: nama perangkat baru (Pengaturan) / PWA terpasang.
  // Lolos => SEMUA sesi perangkat ini dibuka (gate_ok=1, deadline=0).
  route('POST', '/api/device/gate', async (c) => {
    const a = await requireAuth(c);
    const b = await readJson<{ deviceName?: string; pwaInstalled?: boolean }>(c.req);
    const gate = await resolveGate(c.env.DB, a.deviceId, normDevice(b.deviceName ?? ''), typeof b.deviceName === 'string' ? b.deviceName : '', b.pwaInstalled === true);
    if (gate.pass) {
      if (a.deviceId) await c.env.DB.prepare('UPDATE sessions SET gate_ok=1, gate_deadline=0 WHERE device_id=?1').bind(a.deviceId).run();
      await audit(c.env, a.id, 'gate_open');
      return json({ gate: { ...gate, deadline: 0 } });
    }
    return json({ gate: { ...gate, deadline: a.gateDeadline } });
  }),

  route('POST', '/api/auth/change-pin', async (c) => {
    const a = await requireAuth(c);
    assertWriteAllowed(a); // R63: perangkat mode terbatas tidak boleh mengubah PIN workspace
    await checkRate(c, [[`pin:${a.id}`, MAX_PER_KEY]]);
    const b = await readJson<{ currentPin?: string; newPin?: string }>(c.req);
    if (!PIN_RE.test(b.newPin ?? '') || !PIN_RE.test(b.currentPin ?? '')) throw new HttpError(400, 'invalid_pin', 'PIN harus 6 digit angka.');
    const acc = await c.env.DB.prepare('SELECT pin_hash,pin_salt,pin_iterations FROM accounts WHERE id = ?1').bind(a.id)
      .first<{ pin_hash: string; pin_salt: string; pin_iterations: number }>();
    if (!acc || !safeEqual(await hashPin(b.currentPin!, acc.pin_salt, acc.pin_iterations, pepper(c.env)), acc.pin_hash)) {
      await recordFail(c, [`pin:${a.id}`]);
      throw new HttpError(401, 'invalid_credentials', 'PIN saat ini salah.');
    }
    if (c.env.BOOTSTRAP_PIN && safeEqual(b.newPin!, c.env.BOOTSTRAP_PIN)) throw new HttpError(400, 'pin_same_as_bootstrap', 'PIN baru tidak boleh sama dengan PIN aktivasi.');
    const salt = randomHex(16);
    const hash = await hashPin(b.newPin!, salt, ITER, pepper(c.env));
    await c.env.DB.batch([
      c.env.DB.prepare('UPDATE accounts SET pin_hash=?1,pin_salt=?2,pin_iterations=?3 WHERE id=?4').bind(hash, salt, ITER, a.id),
      c.env.DB.prepare('DELETE FROM sessions WHERE account_id=?1 AND id<>?2').bind(a.id, a.sid),
    ]);
    await audit(c.env, a.id, 'change_pin');
    return json({ ok: true });
  }),
];
