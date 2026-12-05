// ============================================================================
// R17 - Album Berbagi untuk FOCAS (Sekolah Lens v2)
// ----------------------------------------------------------------------------
// Modul worker MANDIRI: tidak mengimpor modul proyek lain kecuali satu baris
// [R17-CFG-IMPORT] di bawah, yang disesuaikan otomatis oleh scripts/r17/r17_patch.mjs.
//
// Halaman : {pagePrefix}        -> pusat album (khusus staf, cookie sesi aplikasi)
//           {pagePrefix}/<id>   -> album publik untuk wali murid
// API staf: GET  {api}/list                     daftar album workspace
//           POST {api}/create                   buat album
//           POST {api}/revoke                   cabut tautan
//           POST {api}/extend                   perpanjang (maks 30 hari dari sekarang)
//           POST {api}/delete                   hapus album (foto asli tetap aman)
//           GET  {api}/candidates               metadata foto untuk pemilih
//           GET  {api}/candidates/<pid>/img     byte foto untuk pemilih
//           GET  {api}/debug                    ringkasan konfigurasi R17 (staf)
// Publik  : GET  {api}/ping                     penanda hidup
//           GET  {api}/album/<id>               meta album
//           POST {api}/album/<id>/unlock        {pin} -> {token, photos}
//           GET  {api}/album/<id>/photos?t=     daftar foto
//           GET  {api}/album/<id>/photo/<pid>?t=&dl=1   byte foto
//
// Aturan durasi: 1 menit s.d. 43200 menit (30 hari), ATAU tanpa batas waktu
// yang WAJIB memakai PIN 6 digit. Foto tidak pernah dipindah/dihapus dari arsip:
// album hanya mereferensikan foto. Jika gudang media offline, byte foto gagal
// diambil dan halaman publik menampilkan tile "tidak tersedia".
// ============================================================================

import * as R17Media from './mediastore'; // [R17-CFG-IMPORT]
import { renderAlbumPage, renderStaffPage } from './sharepages';

export const R17CFG = {
  "apiPrefix": "/api/share",
  "pagePrefix": "/s",
  "d1Binding": "DB",
  "r2Binding": "PHOTOS",
  "pepperEnv": "PIN_PEPPER",
  "cookieNames": [
    "medium",
    "sl_admin",
    "sl_session",
    "focas_session",
    "session",
    "focas_token"
  ],
  "tables": {
    "photos": "photos",
    "photoCols": {
      "id": "id",
      "ws": "account_id",
      "file": "filename",
      "kind": "kind",
      "key": "r2_key",   // R83: kunci gudang = photos/<ws>/<id> (bukan filename) — memperbaiki album publik + kandidat staf
      "taken": "captured_at",
      "status": null,
      "deleted": null
    },
    "sessions": "sessions",
    "sessCols": {
      "token": null,
      "tokenHash": "id",
      "expires": "expires_at",
      "ws": "account_id",
      "user": "account_id",
      "role": null,
      "revoked": null
    },
    "users": "accounts",
    "userCols": {
      "id": "id",
      "ws": null
    },
    "workspaces": "accounts",
    "wsCols": {
      "name": "name"
    }
  },
  "media": {
    "strategy": "import",
    "module": "./mediastore",
    "fn": "mediaGet",
    "rawUrlEnv": "MEDIA_BASE_URL",
    "rawTokenEnv": "MEDIA_TOKEN",
    "rawHeader": "x-media-token",
    "rawAuth": "raw",
    "emergPrefix": "emerg:"
  }
};
// [R17-CFG] Blok R17CFG di atas ditimpa otomatis oleh scripts/r17/r17_patch.mjs. Jangan edit manual.

export const R17VERSION = 'r17.3'; // R21

// ---------------------------------------------------------------------------
// tipe struktural (tanpa tergantung @cloudflare/workers-types)
// ---------------------------------------------------------------------------
interface AnyStmt {
  first<T>(): Promise<T | null>;
  all<T>(): Promise<{ results: T[] }>;
  run(): Promise<unknown>;
  bind(...params: unknown[]): AnyStmt;
}
interface AnyDb {
  prepare(query: string): AnyStmt;
  batch(statements: AnyStmt[]): Promise<unknown>;
}
interface AlbumRow {
  id: string;
  title: string;
  workspace_id: string;
  pin_hash: string | null;
  pin_attempts: number;
  pin_locked_until: number | null;
  expires_at: number | null;
  created_by: string;
  created_at: number;
  revoked: number;
}
interface StaffSession {
  workspaceId: string | null;
  role: string | null;
}

// ---------------------------------------------------------------------------
// util
// ---------------------------------------------------------------------------
const enc = new TextEncoder();

function json(obj: unknown, status?: number, headers?: Record<string, string>): Response {
  const h: Record<string, string> = {
    'content-type': 'application/json; charset=utf-8',
    'cache-control': 'no-store',
    'x-robots-tag': 'noindex, nofollow',
  };
  if (headers) for (const k of Object.keys(headers)) h[k] = headers[k];
  return new Response(JSON.stringify(obj), { status: status || 200, headers: h });
}
function bad(message: string, status?: number, code?: string): Response {
  return json({ error: code || 'bad_request', message: message }, status || 400);
}
function ident(n: string): string {
  if (!/^[A-Za-z_][A-Za-z0-9_]*$/.test(n)) throw new Error('R17 identifier tidak valid: ' + n);
  return n;
}
function hex(b: Uint8Array): string {
  let s = '';
  for (let i = 0; i < b.length; i++) s += b[i].toString(16).padStart(2, '0');
  return s;
}
function hexToBytes(s: string): Uint8Array {
  const r = new Uint8Array(Math.floor(s.length / 2));
  for (let i = 0; i < r.length; i++) r[i] = parseInt(s.slice(i * 2, i * 2 + 2), 16);
  return r;
}
function b64url(b: Uint8Array | ArrayBuffer): string {
  const u = b instanceof Uint8Array ? b : new Uint8Array(b);
  let s = '';
  for (let i = 0; i < u.length; i++) s += String.fromCharCode(u[i]);
  return btoa(s).replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '');
}
function eqConst(a: string, b: string): boolean {
  if (a.length !== b.length) return false;
  let r = 0;
  for (let i = 0; i < a.length; i++) r |= a.charCodeAt(i) ^ b.charCodeAt(i);
  return r === 0;
}
function newAlbumId(): string {
  return b64url(crypto.getRandomValues(new Uint8Array(16)));
}
function cleanName(name: string): string {
  const n = name.replace(/[\\/:*?"<>|\r\n]/g, '_').slice(0, 120).trim();
  return n || 'foto.jpg';
}
async function readJson(req: Request): Promise<any> {
  try {
    const len = Number(req.headers.get('content-length') || '0');
    if (len > 100000) return {};
    return (await req.json()) || {};
  } catch {
    return {};
  }
}
function originOk(req: Request): boolean {
  const o = req.headers.get('Origin');
  if (!o) return true;
  try {
    return new URL(o).host === new URL(req.url).host;
  } catch {
    return false;
  }
}
function db(env: any): AnyDb {
  const d = env ? env[R17CFG.d1Binding] : null;
  if (!d) throw new Error('R17: binding D1 "' + R17CFG.d1Binding + '" tidak ditemukan pada env');
  return d as AnyDb;
}

// ---------------------------------------------------------------------------
// sesi staf (pembacaan cookie + D1 langsung, tanpa tergantung modul auth)
// ---------------------------------------------------------------------------
function parseExpiry(v: unknown): number | null {
  if (v === null || v === undefined) return null;
  if (typeof v === 'number' && Number.isFinite(v)) return v > 1e12 ? v : v * 1000;
  const s = String(v).trim();
  if (/^\d+$/.test(s)) {
    const n = Number(s);
    return n > 1e12 ? n : n * 1000;
  }
  const t = Date.parse(s);
  return Number.isFinite(t) ? t : null;
}

async function getStaffSession(env: any, req: Request): Promise<StaffSession | null> {
  const t = R17CFG.tables;
  if (!t.sessions) return null;
  const sc = t.sessCols;
  if (!sc.expires) return null;
  const tokCols: string[] = [];
  if (sc.token) tokCols.push(ident(sc.token));
  if (sc.tokenHash) tokCols.push(ident(sc.tokenHash));
  if (!tokCols.length) return null;

  const header = req.headers.get('Cookie') || '';
  const jar = new Map<string, string>();
  for (const part of header.split(';')) {
    const i = part.indexOf('=');
    if (i > 0) {
      const k = part.slice(0, i).trim();
      let v = part.slice(i + 1).trim();
      try { v = decodeURIComponent(v); } catch { /* token mentah */ }
      if (!jar.has(k)) jar.set(k, v);
    }
  }
  const tokens: string[] = [];
  for (const n of R17CFG.cookieNames) {
    const v = jar.get(n);
    if (v) tokens.push(v);
  }
  if (!tokens.length) return null;

  const wsDirect = sc.ws ? 's.' + ident(sc.ws) : null;
  const viaUsers = !wsDirect && t.users && sc.user && t.userCols && t.userCols.ws ? true : false;
  if (!wsDirect && !viaUsers) return null;
  const wsExpr = wsDirect ? wsDirect : 'u.' + ident(t.userCols!.ws!);
  const join = viaUsers
    ? ' JOIN ' + ident(t.users!) + ' u ON u.' + ident(t.userCols!.id || 'id') + ' = s.' + ident(sc.user!)
    : '';
  const rev = sc.revoked
    ? " AND (s." + ident(sc.revoked) + " IS NULL OR s." + ident(sc.revoked) + " IN (0, '0', '', 'false'))"
    : '';
  const roleSel = sc.role ? ', s.' + ident(sc.role) + ' AS role' : '';
  const base =
    'SELECT ' + wsExpr + ' AS ws' + roleSel + ', s.' + ident(sc.expires) + ' AS exp FROM ' +
    ident(t.sessions) + ' s' + join + ' WHERE (';

  const database = db(env);
  for (const tok of tokens) {
    const hashes = [tok];
    try {
      hashes.push(hex(new Uint8Array(await crypto.subtle.digest('SHA-256', enc.encode(tok)))));
    } catch { /* digest gagal -> coba token mentah saja */ }
    const conds: string[] = [];
    const params: unknown[] = [];
    for (const c of tokCols) {
      for (const h of hashes) {
        conds.push('s.' + c + ' = ?');
        params.push(h);
      }
    }
    const q = base + conds.join(' OR ') + ')' + rev + ' LIMIT 5';
    const rows = await database.prepare(q).bind(...params).all<any>();
    for (const r of rows.results || []) {
      const exp = parseExpiry(r.exp);
      if (exp !== null && exp > Date.now()) {
        return { workspaceId: r.ws == null ? null : String(r.ws), role: r.role == null ? null : String(r.role) };
      }
    }
  }
  return null;
}

// ---------------------------------------------------------------------------
// PIN (PBKDF2-SHA256 100k, salt acak) + token akses HMAC
// ---------------------------------------------------------------------------
async function pbkdf2(pin: string, salt: Uint8Array): Promise<Uint8Array> {
  const key = await crypto.subtle.importKey('raw', enc.encode(pin), 'PBKDF2', false, ['deriveBits']);
  const bits = await crypto.subtle.deriveBits(
    { name: 'PBKDF2', hash: 'SHA-256', salt: salt as unknown as BufferSource, iterations: 100000 },
    key,
    256
  );
  return new Uint8Array(bits);
}
async function hashPin(pin: string): Promise<string> {
  const salt = crypto.getRandomValues(new Uint8Array(16));
  const h = await pbkdf2(pin, salt);
  return hex(salt) + ':' + hex(h);
}
async function verifyPin(pin: string, stored: string): Promise<boolean> {
  const i = stored.indexOf(':');
  if (i <= 0) return false;
  try {
    const h = await pbkdf2(pin, hexToBytes(stored.slice(0, i)));
    return eqConst(hex(h), stored.slice(i + 1));
  } catch {
    return false;
  }
}
async function pepper(env: any): Promise<string> {
  const v = env ? String(env[R17CFG.pepperEnv] || '') : '';
  if (!v) throw new Error('R17: env ' + R17CFG.pepperEnv + ' belum diset (diperlukan untuk mode PIN)');
  return v;
}
async function hmac(env: any, msg: string): Promise<string> {
  const k = await crypto.subtle.importKey('raw', enc.encode(await pepper(env)), { name: 'HMAC', hash: 'SHA-256' }, false, ['sign']);
  return b64url(await crypto.subtle.sign('HMAC', k, enc.encode(msg)));
}
async function makeToken(env: any, albumId: string, albumExp: number | null): Promise<string> {
  const exp = albumExp === null ? Date.now() + 12 * 3600 * 1000 : Math.min(albumExp, Date.now() + 12 * 3600 * 1000);
  return String(exp) + '.' + (await hmac(env, albumId + '.' + exp));
}
async function checkToken(env: any, req: Request, albumId: string): Promise<boolean> {
  const u = new URL(req.url);
  const t = u.searchParams.get('t') || req.headers.get('x-r17-token') || '';
  const dot = t.indexOf('.');
  if (dot <= 0) return false;
  const exp = Number(t.slice(0, dot));
  const sig = t.slice(dot + 1);
  if (!Number.isFinite(exp) || exp < Date.now()) return false;
  const expect = await hmac(env, albumId + '.' + exp);
  return eqConst(sig, expect);
}

// ---------------------------------------------------------------------------
// pengambilan byte foto (delegasi ke modul media proyek, atau fetch mentah)
// ---------------------------------------------------------------------------
async function normalizeBytes(r: any): Promise<Response> {
  if (!r) throw new Error('R17: respons media kosong');
  if (r instanceof Response) return r;
  if (r instanceof ArrayBuffer) return new Response(r);
  if (r instanceof Uint8Array) return new Response(r as unknown as BodyInit);
  if (typeof r.arrayBuffer === 'function') {
    const ab = await r.arrayBuffer();
    return new Response(ab);
  }
  if (r.body) return new Response(r.body as unknown as BodyInit);
  throw new Error('R17: bentuk respons media tidak dikenal (' + typeof r + ')');
}
async function fetchPhotoBytes(env: any, key: string, req?: Request): Promise<Response> {
  const m = R17CFG.media;
  if (m.strategy === 'import') {
    const fn = (R17Media as any) ? (R17Media as any)[m.fn] : null;
    if (typeof fn !== 'function') {
      throw new Error('R17: fungsi media ' + m.fn + ' tidak tersedia di ' + m.module);
    }
    // r17.2: fungsi media proyek punya tanda tangan (env, key, req, headers) — req dipakai
    // untuk dukungan Range (video) dan headers untuk header respons tambahan. Terlalu banyak
    // argumen tidak berbahaya bagi fungsi 2-param; terlalu sedikit bisa merusak yang 4-param.
    const r = await fn(
      env,
      key,
      req || new Request('https://r17-media.invalid/' + encodeURIComponent(key)),
      {}
    );
    return normalizeBytes(r);
  }
  const base = String((env && env[m.rawUrlEnv]) || '').replace(/\/+$/, '');
  const token = String((env && env[m.rawTokenEnv]) || '');
  if (base) {
    const path = key.split('/').map(encodeURIComponent).join('/');
    const headers: Record<string, string> = {};
    headers[m.rawHeader] = m.rawAuth === 'bearer' ? 'Bearer ' + token : token;
    const r = await fetch(base + '/media/' + path, { headers: headers });
    if (r.ok) return r;
  }
  if (R17CFG.r2Binding && m.emergPrefix && env && env[R17CFG.r2Binding]) {
    const obj = await env[R17CFG.r2Binding].get(m.emergPrefix + key);
    if (obj) return normalizeBytes(obj);
  }
  throw new Error('R17: gudang media tidak dapat diakses');
}

// ---------------------------------------------------------------------------
// helper album
// ---------------------------------------------------------------------------
function albumStatus(revoked: unknown, expiresAt: unknown, hasPin: boolean): 'active' | 'pin' | 'expired' | 'revoked' {
  if (Number(revoked) === 1) return 'revoked';
  const exp = expiresAt == null ? null : Number(expiresAt);
  if (exp !== null && Date.now() > exp) return 'expired';
  return hasPin ? 'pin' : 'active';
}
async function getAlbum(env: any, id: string): Promise<AlbumRow | null> {
  return await db(env).prepare('SELECT * FROM share_albums WHERE id = ?').bind(id).first<AlbumRow>();
}
async function countItems(env: any, albumId: string): Promise<number> {
  const r = await db(env).prepare('SELECT COUNT(*) AS n FROM share_items WHERE album_id = ?').bind(albumId).first<any>();
  return r ? Number(r.n) || 0 : 0;
}
async function listPhotos(env: any, albumId: string): Promise<Array<{ id: string; file: string; taken: number | null; kind: string | null }>> { // R21
  const t = R17CFG.tables;
  const pc = t.photoCols;
  const takenSel = pc.taken ? 'p.' + ident(pc.taken) : 'NULL';
  const kindSel = pc.kind ? 'p.' + ident(pc.kind) : 'NULL'; // R21: kind
  const q =
    'SELECT p.' + ident(pc.id) + ' AS id, p.' + ident(pc.file) + ' AS file, ' + takenSel + ' AS taken, ' + kindSel + ' AS kind' +
    ' FROM share_items i JOIN ' + ident(t.photos) + ' p ON p.' + ident(pc.id) + ' = i.photo_id' +
    ' WHERE i.album_id = ? ORDER BY i.pos ASC, i.added_at ASC LIMIT 1000';
  const rows = await db(env).prepare(q).bind(albumId).all<any>();
  return (rows.results || []).map(function (r) {
    return { id: String(r.id), file: r.file == null ? '' : String(r.file), taken: r.taken == null ? null : Number(r.taken), kind: r.kind == null ? null : String(r.kind) }; // R21: kind
  });
}
async function wsNameFor(env: any, wsId: string): Promise<string | null> {
  const t = R17CFG.tables;
  if (!t.workspaces || !t.wsCols || !t.wsCols.name) return null;
  try {
    const r = await db(env)
      .prepare('SELECT ' + ident(t.wsCols.name) + ' AS name FROM ' + ident(t.workspaces) + ' WHERE id = ? LIMIT 1')
      .bind(wsId)
      .first<any>();
    return r && r.name != null ? String(r.name) : null;
  } catch {
    return null;
  }
}

// ---------------------------------------------------------------------------
// API staf
// ---------------------------------------------------------------------------
async function apiList(env: any, sess: StaffSession): Promise<Response> {
  if (!sess.workspaceId) return bad('Sesi tidak terikat workspace', 403, 'forbidden');
  const rows = await db(env)
    .prepare(
      'SELECT a.id, a.title, a.pin_hash IS NOT NULL AS has_pin, a.expires_at, a.created_at, a.revoked, COUNT(i.photo_id) AS n' +
        ' FROM share_albums a LEFT JOIN share_items i ON i.album_id = a.id' +
        ' WHERE a.workspace_id = ? GROUP BY a.id ORDER BY a.created_at DESC LIMIT 200'
    )
    .bind(sess.workspaceId)
    .all<any>();
  const albums = (rows.results || []).map(function (r) {
    return {
      id: String(r.id),
      title: String(r.title),
      status: albumStatus(r.revoked, r.expires_at, Number(r.has_pin) === 1),
      count: Number(r.n) || 0,
      expires_at: r.expires_at == null ? null : Number(r.expires_at),
      created_at: Number(r.created_at),
      url: R17CFG.pagePrefix + '/' + r.id,
    };
  });
  return json({ ok: true, albums: albums });
}

async function apiCreate(req: Request, env: any, sess: StaffSession): Promise<Response> {
  if (!sess.workspaceId) return bad('Sesi tidak terikat workspace', 403, 'forbidden');
  const body = await readJson(req);
  const title = String(body.title || '').trim().slice(0, 80);
  if (!title) return bad('Judul album wajib diisi');

  let dur: number | null = null;
  if (body.durationMinutes !== null && body.durationMinutes !== undefined && body.durationMinutes !== '') {
    dur = Math.floor(Number(body.durationMinutes));
    if (!Number.isFinite(dur) || dur < 1 || dur > 43200) return bad('Durasi harus 1 menit s.d. 30 hari (43200 menit)');
  }
  let pin: string | null = null;
  if (body.pin !== null && body.pin !== undefined && body.pin !== '') {
    pin = String(body.pin);
    if (!/^\d{6}$/.test(pin)) return bad('PIN harus 6 digit angka');
  }
  if (dur === null && !pin) return bad('Album tanpa batas waktu wajib memakai PIN 6 digit');

  const rawIds: unknown[] = Array.isArray(body.photoIds) ? body.photoIds : [];
  const idSet = new Set<string>();
  for (const x of rawIds) idSet.add(String(x));
  const ids = Array.from(idSet);
  if (!ids.length) return bad('Pilih minimal 1 foto');
  if (ids.length > 500) return bad('Maksimal 500 foto per album');

  const t = R17CFG.tables;
  const pc = t.photoCols;
  const owned = await db(env)
    .prepare(
      'SELECT COUNT(*) AS n FROM ' + ident(t.photos) + ' WHERE ' + ident(pc.ws!) + ' = ?' +
        ' AND ' + ident(pc.id) + ' IN (SELECT value FROM json_each(?))'
    )
    .bind(sess.workspaceId, JSON.stringify(ids))
    .first<any>();
  if (!owned || Number(owned.n) !== ids.length) {
    return bad('Sebagian foto tidak ditemukan atau bukan milik workspace Anda', 404, 'not_found');
  }

  const cnt = await db(env).prepare('SELECT COUNT(*) AS n FROM share_albums WHERE workspace_id = ?').bind(sess.workspaceId).first<any>();
  if (cnt && Number(cnt.n) >= 300) return bad('Maksimal 300 album per workspace. Hapus album lama terlebih dahulu.');

  const id = newAlbumId();
  const now = Date.now();
  const exp = dur === null ? null : now + dur * 60000;
  const pinStored = pin ? await hashPin(pin) : null;
  const database = db(env);
  await database
    .prepare(
      'INSERT INTO share_albums (id, title, workspace_id, pin_hash, expires_at, created_by, created_at, revoked)' +
        ' VALUES (?, ?, ?, ?, ?, ?, ?, 0)'
    )
    .bind(id, title, sess.workspaceId, pinStored, exp, sess.role || 'staff', now)
    .run();
  const stmts = ids.map(function (pid: string, i: number) {
    return database
      .prepare('INSERT OR IGNORE INTO share_items (album_id, photo_id, pos, added_at) VALUES (?, ?, ?, ?)')
      .bind(id, pid, i, now);
  });
  for (let i = 0; i < stmts.length; i += 40) await database.batch(stmts.slice(i, i + 40));
  return json({ ok: true, id: id, url: R17CFG.pagePrefix + '/' + id });
}

async function ownAlbum(env: any, sess: StaffSession, id: string): Promise<AlbumRow | null> {
  const a = await getAlbum(env, id);
  if (!a || a.workspace_id !== sess.workspaceId) return null;
  return a;
}

async function apiRevoke(env: any, sess: StaffSession, id: string): Promise<Response> {
  const a = await ownAlbum(env, sess, id);
  if (!a) return bad('Album tidak ditemukan', 404, 'not_found');
  await db(env).prepare('UPDATE share_albums SET revoked = 1 WHERE id = ?').bind(id).run();
  return json({ ok: true });
}

async function apiExtend(env: any, sess: StaffSession, id: string, body: any): Promise<Response> {
  const a = await ownAlbum(env, sess, id);
  if (!a) return bad('Album tidak ditemukan', 404, 'not_found');
  if (a.expires_at === null || a.expires_at === undefined) return bad('Album tanpa batas waktu tidak dapat diperpanjang');
  const dur = Math.floor(Number(body.durationMinutes));
  if (!Number.isFinite(dur) || dur < 1 || dur > 43200) return bad('Tambahan waktu harus 1 menit s.d. 30 hari');
  const base = Math.max(Date.now(), Number(a.expires_at));
  const exp = Math.min(base + dur * 60000, Date.now() + 30 * 86400000);
  await db(env).prepare('UPDATE share_albums SET expires_at = ? WHERE id = ?').bind(exp, id).run();
  return json({ ok: true, expires_at: exp });
}

async function apiDelete(env: any, sess: StaffSession, id: string): Promise<Response> {
  const a = await ownAlbum(env, sess, id);
  if (!a) return bad('Album tidak ditemukan', 404, 'not_found');
  const database = db(env);
  await database.batch([
    database.prepare('DELETE FROM share_items WHERE album_id = ?').bind(id),
    database.prepare('DELETE FROM share_albums WHERE id = ?').bind(id),
  ]);
  return json({ ok: true });
}

async function apiCandidates(req: Request, env: any, sess: StaffSession): Promise<Response> {
  if (!sess.workspaceId) return bad('Sesi tidak terikat workspace', 403, 'forbidden');
  const t = R17CFG.tables;
  const pc = t.photoCols;
  const u = new URL(req.url);
  const q = (u.searchParams.get('q') || '').trim().slice(0, 100);
  let limit = Math.floor(Number(u.searchParams.get('limit') || '60'));
  if (!Number.isFinite(limit) || limit < 1) limit = 60;
  if (limit > 120) limit = 120;
  let offset = Math.floor(Number(u.searchParams.get('offset') || '0'));
  if (!Number.isFinite(offset) || offset < 0) offset = 0;
  if (offset > 100000) offset = 100000;

  let where = ident(pc.ws!) + ' = ?';
  const params: unknown[] = [sess.workspaceId];
  if (pc.deleted) where += ' AND (' + ident(pc.deleted) + ' IS NULL OR ' + ident(pc.deleted) + " IN (0, '0', '', 'false'))";
  if (q) {
    params.push('%' + q.replace(/[%_]/g, function (c) { return c === '%' ? '\\%' : '\\_'; }) + '%');
    where += ' AND ' + ident(pc.file) + " LIKE ? ESCAPE '\\'";
  }
  const orderCol = pc.taken ? ident(pc.taken) : 'rowid';
  const selCol = pc.taken ? ident(pc.taken) : 'NULL';
  const kindCol = pc.kind ? ident(pc.kind) : 'NULL'; // R21: kind
  const rows = await db(env)
    .prepare(
      'SELECT ' + ident(pc.id) + ' AS id, ' + ident(pc.file) + ' AS file, ' + selCol + ' AS taken, ' + kindCol + ' AS kind' +
        ' FROM ' + ident(t.photos) + ' WHERE ' + where +
        ' ORDER BY ' + orderCol + ' DESC LIMIT ? OFFSET ?'
    )
    .bind(...params, limit, offset)
    .all<any>();
  const total = await db(env)
    .prepare('SELECT COUNT(*) AS n FROM ' + ident(t.photos) + ' WHERE ' + where)
    .bind(...params)
    .first<any>();
  const items = (rows.results || []).map(function (r) {
    return { id: String(r.id), file: r.file == null ? '' : String(r.file), taken: r.taken == null ? null : Number(r.taken), kind: r.kind == null ? null : String(r.kind) }; // R21: kind
  });
  return json({ ok: true, items: items, total: total ? Number(total.n) || 0 : items.length });
}

async function apiCandImg(req: Request, env: any, sess: StaffSession, photoId: string): Promise<Response> {
  if (!sess.workspaceId) return bad('Sesi tidak terikat workspace', 403, 'forbidden');
  const t = R17CFG.tables;
  const pc = t.photoCols;
  const row = await db(env)
    .prepare(
      'SELECT ' + ident(pc.id) + ' AS id, ' + ident(pc.file) + ' AS file, ' + ident(pc.key || pc.file) + ' AS k' +
        ' FROM ' + ident(t.photos) + ' WHERE ' + ident(pc.id) + ' = ? AND ' + ident(pc.ws!) + ' = ? LIMIT 1'
    )
    .bind(photoId, sess.workspaceId)
    .first<any>();
  if (!row) return bad('Foto tidak ditemukan', 404, 'not_found');
  return servePhoto(req, env, String(row.k || ''), String(row.file || ''));
}

// ---------------------------------------------------------------------------
// API publik
// ---------------------------------------------------------------------------
async function apiMeta(env: any, id: string): Promise<Response> {
  const a = await getAlbum(env, id);
  if (!a) return bad('Album tidak ditemukan', 404, 'not_found');
  const status = albumStatus(a.revoked, a.expires_at, !!a.pin_hash);
  if (status === 'revoked') return json({ status: 'revoked' });
  if (status === 'expired') return json({ status: 'expired' });
  const count = await countItems(env, id);
  const school = await wsNameFor(env, a.workspace_id);
  return json({
    status: 'ok',
    album: {
      id: a.id,
      title: a.title,
      count: count,
      expires_at: a.expires_at == null ? null : Number(a.expires_at),
      requires_pin: !!a.pin_hash,
      school: school,
    },
  });
}

async function apiUnlock(req: Request, env: any, id: string): Promise<Response> {
  const a = await getAlbum(env, id);
  if (!a) return bad('Album tidak ditemukan', 404, 'not_found');
  const status = albumStatus(a.revoked, a.expires_at, !!a.pin_hash);
  if (status === 'revoked') return json({ status: 'revoked' });
  if (status === 'expired') return json({ status: 'expired' });
  if (!a.pin_hash) {
    return json({ ok: true, token: null, photos: await listPhotos(env, id) });
  }
  if (a.pin_locked_until && Number(a.pin_locked_until) > Date.now()) {
    return json({ error: 'locked', retry_after_ms: Number(a.pin_locked_until) - Date.now() }, 429);
  }
  const body = await readJson(req);
  const pin = String(body.pin || '');
  if (!/^\d{6}$/.test(pin)) return bad('PIN harus 6 digit angka', 400, 'bad_pin');
  const ok = await verifyPin(pin, a.pin_hash);
  if (!ok) {
    const att = Number(a.pin_attempts || 0) + 1;
    const lock = att >= 8 ? Date.now() + 15 * 60000 : null;
    await db(env)
      .prepare('UPDATE share_albums SET pin_attempts = ?, pin_locked_until = ? WHERE id = ?')
      .bind(lock ? 0 : att, lock, id)
      .run();
    if (lock) return json({ error: 'locked', retry_after_ms: 15 * 60000 }, 429);
    return bad('PIN salah', 403, 'bad_pin');
  }
  await db(env).prepare('UPDATE share_albums SET pin_attempts = 0, pin_locked_until = NULL WHERE id = ?').bind(id).run();
  const token = await makeToken(env, id, a.expires_at === undefined ? null : a.expires_at);
  return json({ ok: true, token: token, photos: await listPhotos(env, id) });
}

async function apiPhotosPublic(req: Request, env: any, id: string): Promise<Response> {
  const a = await getAlbum(env, id);
  if (!a) return bad('Album tidak ditemukan', 404, 'not_found');
  const status = albumStatus(a.revoked, a.expires_at, !!a.pin_hash);
  if (status === 'revoked' || status === 'expired') return json({ status: status }, 410);
  if (a.pin_hash && !(await checkToken(env, req, id))) return bad('Akses ditolak. Masukkan PIN terlebih dahulu.', 403, 'forbidden');
  return json({ ok: true, photos: await listPhotos(env, id) });
}

function servePhoto(req: Request, env: any, key: string, fileName: string): Promise<Response> {
  return fetchPhotoBytes(env, key, req)
    .then(function (res) {
      const u = new URL(req.url);
      const dl = u.searchParams.get('dl') === '1';
      const fname = cleanName(fileName || 'foto.jpg');
      const headers: Record<string, string> = {
        'content-type': (res.headers && res.headers.get('content-type')) || 'image/jpeg',
        'cache-control': 'private, max-age=3600',
        'x-robots-tag': 'noindex, nofollow',
        'content-disposition': (dl ? 'attachment' : 'inline') + '; filename="' + fname + '"',
      };
      return new Response(res.body, { status: 200, headers: headers });
    })
    .catch(function (e: any) {
      return bad('Foto tidak dapat diambil: ' + String((e && e.message) || e), 503, 'media_offline');
    });
}

async function apiPhoto(req: Request, env: any, id: string, photoId: string): Promise<Response> {
  const a = await getAlbum(env, id);
  if (!a) return bad('Album tidak ditemukan', 404, 'not_found');
  const status = albumStatus(a.revoked, a.expires_at, !!a.pin_hash);
  if (status === 'revoked' || status === 'expired') return json({ status: status }, 410);
  if (a.pin_hash && !(await checkToken(env, req, id))) return bad('Akses ditolak.', 403, 'forbidden');
  const item = await db(env)
    .prepare('SELECT 1 AS x FROM share_items WHERE album_id = ? AND photo_id = ?')
    .bind(id, photoId)
    .first();
  if (!item) return bad('Foto tidak termasuk dalam album ini', 404, 'not_found');
  const t = R17CFG.tables;
  const pc = t.photoCols;
  const row = await db(env)
    .prepare(
      'SELECT ' + ident(pc.file) + ' AS file, ' + ident(pc.key || pc.file) + ' AS k' +
        ' FROM ' + ident(t.photos) + ' WHERE ' + ident(pc.id) + ' = ? LIMIT 1'
    )
    .bind(photoId)
    .first<any>();
  if (!row) return bad('Foto sudah tidak tersedia di arsip', 404, 'gone');
  return servePhoto(req, env, String(row.k || ''), String(row.file || ''));
}

// ---------------------------------------------------------------------------
// halaman
// ---------------------------------------------------------------------------
function htmlPage(kind: 'staff' | 'album'): Response {
  const raw = kind === 'staff' ? renderStaffPage() : renderAlbumPage();
  const html = raw.replace(/__API_PREFIX__/g, R17CFG.apiPrefix);
  return new Response(html, {
    status: 200,
    headers: {
      'content-type': 'text/html; charset=utf-8',
      'cache-control': 'no-store',
      'x-robots-tag': 'noindex, nofollow',
      'referrer-policy': 'no-referrer',
    },
  });
}

// ---------------------------------------------------------------------------
// router
// ---------------------------------------------------------------------------
export function r17Wants(pathname: string): boolean {
  const p = R17CFG.pagePrefix;
  const a = R17CFG.apiPrefix;
  return pathname === p || pathname.startsWith(p + '/') || pathname.startsWith(a + '/');
}

const RE_ID = /^[A-Za-z0-9_-]{8,64}$/;

export async function handleShareEntry(req: Request, env: any, _ctx: unknown): Promise<Response | null> {
  try {
    const url = new URL(req.url);
    const path = url.pathname;
    const P = R17CFG.pagePrefix;
    const A = R17CFG.apiPrefix;

    // ---- halaman ----
    if (path === P || path === P + '/') return htmlPage('staff');
    if (path.startsWith(P + '/')) {
      const rest = path.slice(P.length + 1).replace(/\/+$/, '');
      if (rest === '') return htmlPage('staff');
      if (RE_ID.test(rest)) return htmlPage('album');
      return new Response('Not found', { status: 404 });
    }

    // ---- API ----
    if (!path.startsWith(A + '/')) return null;
    const seg = path.slice(A.length + 1).replace(/\/+$/, '');
    const method = req.method.toUpperCase();

    if (seg === 'ping') return json({ ok: true, r17: R17VERSION });

    if (seg === 'debug' && method === 'GET') {
      const s = await getStaffSession(env, req);
      if (!s) return bad('Silakan login sebagai staf terlebih dahulu', 401, 'unauthorized');
      return json({ ok: true, version: R17VERSION, cfg: R17CFG, session: s });
    }

    // staf
    if (seg === 'list' && method === 'GET') {
      const s = await getStaffSession(env, req);
      if (!s) return bad('Silakan login sebagai staf terlebih dahulu (buka aplikasi FOCAS, login, lalu kembali)', 401, 'unauthorized');
      return apiList(env, s);
    }
    if (seg === 'create' && method === 'POST') {
      const s = await getStaffSession(env, req);
      if (!s) return bad('Silakan login sebagai staf terlebih dahulu', 401, 'unauthorized');
      if (!originOk(req)) return bad('Origin tidak valid', 403, 'csrf');
      return apiCreate(req, env, s);
    }
    if (seg === 'revoke' && method === 'POST') {
      const s = await getStaffSession(env, req);
      if (!s) return bad('Silakan login sebagai staf terlebih dahulu', 401, 'unauthorized');
      if (!originOk(req)) return bad('Origin tidak valid', 403, 'csrf');
      const body = await readJson(req);
      return apiRevoke(env, s, String(body.id || ''));
    }
    if (seg === 'extend' && method === 'POST') {
      const s = await getStaffSession(env, req);
      if (!s) return bad('Silakan login sebagai staf terlebih dahulu', 401, 'unauthorized');
      if (!originOk(req)) return bad('Origin tidak valid', 403, 'csrf');
      const body = await readJson(req);
      return apiExtend(env, s, String(body.id || ''), body);
    }
    if (seg === 'delete' && method === 'POST') {
      const s = await getStaffSession(env, req);
      if (!s) return bad('Silakan login sebagai staf terlebih dahulu', 401, 'unauthorized');
      if (!originOk(req)) return bad('Origin tidak valid', 403, 'csrf');
      const body = await readJson(req);
      return apiDelete(env, s, String(body.id || ''));
    }
    if (seg === 'candidates' && method === 'GET') {
      const s = await getStaffSession(env, req);
      if (!s) return bad('Silakan login sebagai staf terlebih dahulu', 401, 'unauthorized');
      return apiCandidates(req, env, s);
    }
    const mCand = seg.match(/^candidates\/([A-Za-z0-9_.-]{1,120})\/img$/);
    if (mCand && method === 'GET') {
      const s = await getStaffSession(env, req);
      if (!s) return bad('Silakan login sebagai staf terlebih dahulu', 401, 'unauthorized');
      return apiCandImg(req, env, s, mCand[1]);
    }

    // publik
    const mMeta = seg.match(/^album\/([A-Za-z0-9_-]{8,64})$/);
    if (mMeta && method === 'GET') return apiMeta(env, mMeta[1]);
    const mUnlock = seg.match(/^album\/([A-Za-z0-9_-]{8,64})\/unlock$/);
    if (mUnlock && method === 'POST') return apiUnlock(req, env, mUnlock[1]);
    const mPhotos = seg.match(/^album\/([A-Za-z0-9_-]{8,64})\/photos$/);
    if (mPhotos && method === 'GET') return apiPhotosPublic(req, env, mPhotos[1]);
    const mPhoto = seg.match(/^album\/([A-Za-z0-9_-]{8,64})\/photo\/([A-Za-z0-9_.-]{1,120})$/);
    if (mPhoto && method === 'GET') return apiPhoto(req, env, mPhoto[1], mPhoto[2]);

    return bad('Endpoint R17 tidak dikenal: ' + seg, 404, 'not_found');
  } catch (e: any) {
    return json({ error: 'internal', message: 'R17 internal: ' + String((e && e.message) || e) }, 500);
  }
}
