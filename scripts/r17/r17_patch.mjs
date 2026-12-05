#!/usr/bin/env node
// ============================================================================
// R17 - Album Berbagi: patcher otomatis untuk FOCAS (Sekolah Lens v2) — v2
// ----------------------------------------------------------------------------
// Perubahan v2 (menyesuaikan temuan skema nyata proyek):
//   * Mendukung wrangler.toml DAN wrangler.jsonc/wrangler.json (deteksi otomatis)
//   * Deteksi skema berbasis account (account_id, PK komposit, sessions.id =
//     sha256hex(token), kolom kunci media r2_key) di samping skema workspace
//   * Kolom kunci media dibaca dari situs panggilan `Fn(c.env, row.X, ...)`
//   * tsc worker (--noEmit -p worker/tsconfig.json) diuji sebelum & sesudah pasang
//   * Migrasi/deploy: token /root/.cf-api-token opsional (fallback autentikasi
//     wrangler yang sudah tersedia)
//
// Script ini TIDAK mengubah berkas lama proyek. Ia:
//   1. Membaca struktur proyek (config wrangler, migrasi D1, kode worker, sw.js)
//   2. Mendeteksi sendiri: nama tabel/kolom foto & sesi, nama cookie, env pepper,
//      cara worker mengambil byte media, binding D1/R2
//   3. Memasang berkas BARU: worker/src/share.ts, sharepages.ts, main.ts (wrapper),
//      migrasi D1 berikutnya, dan mengarahkan config wrangler ke wrapper
//   4. Uji: build + test SEBELUM dan SESUDAH dipasang (gagal -> dibatalkan, aman)
//   5. Terapkan migrasi --remote, deploy, lalu uji asap (smoke test)
//   6. Menulis laporan lengkap ke scripts/r17/r17-report.txt
//
// Jalankan dari mana saja di dalam proyek:  node scripts/r17/r17_patch.mjs
// Ulangi saja bila perlu (idempoten). Rollback dicetak di akhir laporan.
// Env khusus: R17_SKIP_REMOTE=1 (lewati migrasi/deploy/smoke), R17_BASE=<url>.
// ============================================================================

import fs from 'node:fs';
import path from 'node:path';
import { execSync } from 'node:child_process';
import { fileURLToPath } from 'node:url';

const HERE = path.dirname(fileURLToPath(import.meta.url));
const STAGE = HERE;                                    // scripts/r17
const ROOT = path.resolve(STAGE, '..', '..');          // akar proyek
const SKIP_REMOTE = process.env.R17_SKIP_REMOTE === '1';
const BASE = process.env.R17_BASE || 'https://focas.alfurqon.or.id';
const ACCOUNT_ID = 'd4e877bacdbc8cf14e718c7d52ff420f';
const TOKEN_FILE = '/root/.cf-api-token';

const report = [];
function log(s) { console.log(s); report.push(s); }
function logk(s) { console.log('  ' + s); report.push('  ' + s); }
function line() { log('='.repeat(72)); }

function fail(msg) {
  line();
  log('BERHENTI (aman - belum ada perubahan yang dipasang): ' + msg);
  log('Kirim berkas scripts/r17/r17-report.txt ke saya untuk penyesuaian.');
  finish(1);
}
function finish(code) {
  const out = path.join(STAGE, 'r17-report.txt');
  fs.writeFileSync(out, report.join('\n') + '\n', 'utf8');
  console.log('\nLaporan lengkap : ' + out);
  process.exit(code);
}
function run(cmd, opts = {}) {
  log('$ ' + cmd + (opts.cwd ? '   [cwd: ' + path.relative(ROOT, opts.cwd) + ']' : ''));
  execSync(cmd, {
    stdio: 'inherit',
    cwd: opts.cwd || ROOT,
    timeout: opts.timeout || 420000,
    shell: '/bin/bash',
    env: { ...process.env, ...(opts.env || {}) },
  });
}
function tryRun(cmd, opts = {}) { try { run(cmd, opts); return true; } catch { return false; } }

line();
log('R17 - ALBUM BERBAGI - PATCHER OTOMATIS v2 (' + new Date().toISOString() + ')');
log('Akar proyek : ' + ROOT);
line();

// ---------------------------------------------------------------------------
// 0) PARSE JSONC (komentar // /* */ di luar string + koma buntut) -> objek JSON
// ---------------------------------------------------------------------------
function parseWranglerJson(text) {
  let out = '';
  let i = 0;
  const n = text.length;
  while (i < n) {
    const c = text[i];
    const d = i + 1 < n ? text[i + 1] : '';
    if (c === '"') {
      out += c;
      i++;
      while (i < n) {
        const ch = text[i];
        if (ch === '\\' && i + 1 < n) { out += ch + text[i + 1]; i += 2; continue; }
        out += ch;
        i++;
        if (ch === '"') break;
      }
      continue;
    }
    if (c === '/' && d === '/') { while (i < n && text[i] !== '\n') i++; continue; }
    if (c === '/' && d === '*') { i += 2; while (i < n && !(text[i] === '*' && text[i + 1] === '/')) i++; i += 2; continue; }
    if (c === ',') {
      let j = i + 1;
      while (j < n) {
        const cj = text[j];
        const dj = j + 1 < n ? text[j + 1] : '';
        if (/\s/.test(cj)) { j++; continue; }
        if (cj === '/' && dj === '/') { while (j < n && text[j] !== '\n') j++; continue; }
        if (cj === '/' && dj === '*') { j += 2; while (j < n && !(text[j] === '*' && text[j + 1] === '/')) j++; j += 2; continue; }
        break;
      }
      if (j < n && (text[j] === '}' || text[j] === ']')) { i++; continue; } // koma buntut -> buang
    }
    out += c;
    i++;
  }
  return JSON.parse(out);
}

// ---------------------------------------------------------------------------
// 1) TATA LETAK (wrangler.toml ATAU wrangler.jsonc/json)
// ---------------------------------------------------------------------------
log('[1] Membaca tata letak proyek...');
let cfgPath = null;
let cfgIsJson = false;
for (const cand of [
  { p: path.join(ROOT, 'wrangler.toml'), json: false },
  { p: path.join(ROOT, 'worker', 'wrangler.toml'), json: false },
  { p: path.join(ROOT, 'wrangler.json'), json: true },
  { p: path.join(ROOT, 'worker', 'wrangler.json'), json: true },
  { p: path.join(ROOT, 'wrangler.jsonc'), json: true },
  { p: path.join(ROOT, 'worker', 'wrangler.jsonc'), json: true },
]) {
  if (fs.existsSync(cand.p)) { cfgPath = cand.p; cfgIsJson = cand.json; break; }
}
if (!cfgPath) fail('wrangler.toml / wrangler.jsonc tidak ditemukan (dicari di ./ dan ./worker/).');
const tomlDir = path.dirname(cfgPath);
const cfgRaw = fs.readFileSync(cfgPath, 'utf8');

let cfgObj = null;              // bentuk objek (json/jsonc)
const tomlEntries = [];         // bentuk daftar datar (toml)
if (cfgIsJson) {
  try { cfgObj = parseWranglerJson(cfgRaw); }
  catch (e) { fail(path.basename(cfgPath) + ' tidak bisa diparse: ' + (e && e.message)); }
} else {
  let curSection = '';
  for (let rawLine of cfgRaw.split('\n')) {
    const l = rawLine.trim();
    const sm = l.match(/^\[\[?([^\]]+)\]?\]/);
    if (sm) { curSection = sm[1].trim(); continue; }
    if (!l || l.startsWith('#')) continue;
    const km = l.match(/^([A-Za-z0-9_]+)\s*=\s*(.*)$/);
    if (km) tomlEntries.push({ section: curSection, key: km[1], value: km[2].trim() });
  }
}
const tomlGet = (key, section = '') => {
  const e = tomlEntries.find(x => x.key === key && (section === '' ? x.section === '' : x.section === section));
  return e ? e.value : null;
};
const stripQ = (v) => (v == null ? null : v.replace(/^["']|["']$/g, ''));
const jD1 = cfgObj && Array.isArray(cfgObj.d1_databases) ? cfgObj.d1_databases[0] : null;
const jR2 = cfgObj && Array.isArray(cfgObj.r2_buckets) ? cfgObj.r2_buckets[0] : null;

let mainFromCfg = cfgObj ? (typeof cfgObj.main === 'string' ? cfgObj.main : null) : stripQ(tomlGet('main'));
if (!mainFromCfg) fail('config wrangler tidak punya kunci "main".');
let entry = path.resolve(tomlDir, mainFromCfg);

// rerun: bila main sudah menunjuk wrapper R17, ambil entry asli dari dalamnya
if (path.basename(entry) === 'main.ts' && fs.existsSync(entry)) {
  const prev = fs.readFileSync(entry, 'utf8');
  const pm = prev.match(/import orig from '([^']+)'/);
  if (pm) entry = path.resolve(path.dirname(entry), pm[1] + '.ts');
}
if (!fs.existsSync(entry)) fail('Entry worker tidak ditemukan: ' + entry);
const wsrc = path.dirname(entry); // worker/src
const entrySrc = fs.readFileSync(entry, 'utf8');
const hasScheduled = /scheduled/.test(entrySrc);

const migDirRaw = cfgObj
  ? (jD1 && jD1.migrations_dir ? String(jD1.migrations_dir) : null)
  : (stripQ(tomlGet('migrations_dir', 'd1_databases')) || stripQ(tomlGet('migrations_dir')));
let migrationsDir = migDirRaw ? path.resolve(tomlDir, migDirRaw) : path.join(tomlDir, 'migrations');
if (!fs.existsSync(migrationsDir)) fail('Folder migrasi tidak ditemukan: ' + migrationsDir);
const migrationFiles = fs.readdirSync(migrationsDir).filter(f => f.endsWith('.sql')).sort();
if (!migrationFiles.length) fail('Tidak ada berkas migrasi .sql di ' + migrationsDir);

const d1Binding = cfgObj
  ? (jD1 ? (jD1.binding || null) : null)
  : stripQ((tomlEntries.find(x => x.key === 'binding' && x.section === 'd1_databases') || {}).value);
const d1Name = cfgObj ? (jD1 ? (jD1.database_name || null) : null) : stripQ(tomlGet('database_name', 'd1_databases'));
const r2Binding = cfgObj
  ? (jR2 ? (jR2.binding || null) : null)
  : stripQ((tomlEntries.find(x => x.key === 'binding' && x.section === 'r2_buckets') || {}).value);

// tsconfig worker terdekat (worker/tsconfig.json atau <wsrc>/tsconfig.json)
let workerTsconfig = null;
for (const c of [path.join(wsrc, '..', 'tsconfig.json'), path.join(wsrc, 'tsconfig.json')]) {
  if (fs.existsSync(c)) { workerTsconfig = c; break; }
}

logk('config wrangler: ' + path.relative(ROOT, cfgPath) + (cfgIsJson ? ' (JSON)' : ' (TOML)'));
logk('entry worker  : ' + path.relative(ROOT, entry) + (hasScheduled ? ' (fetch+scheduled)' : ' (fetch)'));
logk('folder src    : ' + path.relative(ROOT, wsrc));
logk('migrasi       : ' + path.relative(ROOT, migrationsDir) + ' (' + migrationFiles.length + ' berkas)');
logk('D1            : binding=' + d1Binding + ' db=' + d1Name);
logk('R2            : binding=' + (r2Binding || '-') + (r2Binding ? ' (fallback emerg)' : ''));
logk('tsconfig worker: ' + (workerTsconfig ? path.relative(ROOT, workerTsconfig) : '-'));

// ---------------------------------------------------------------------------
// 2) SKEMA D1 DARI BERKAS MIGRASI
// ---------------------------------------------------------------------------
log('[2] Membaca skema dari berkas migrasi...');
const schema = {};
for (const f of migrationFiles) {
  const sql = fs.readFileSync(path.join(migrationsDir, f), 'utf8');
  const re = /CREATE\s+TABLE\s+(?:IF\s+NOT\s+EXISTS\s+)?["'`]?(\w+)["'`]?\s*\(([\s\S]*?)\)\s*;/gi;
  let m;
  while ((m = re.exec(sql))) {
    const name = m[1];
    // [v2] buang komentar baris (--) dan blok (/* */) SEBELUM memecah kolom:
    // koma sering berada SEBELUM komentar (kol,  -- catatan) sehingga komentar
    // menempel di depan kolom berikutnya dan menggagalkan ekstraksi.
    const body = m[2].replace(/--[^\n]*/g, ' ').replace(/\/\*[\s\S]*?\*\//g, ' ');
    const parts = [];
    let depth = 0, cur = '';
    for (const ch of body) {
      if (ch === '(') depth++;
      if (ch === ')') depth--;
      if (ch === ',' && depth === 0) { parts.push(cur); cur = ''; } else cur += ch;
    }
    if (cur.trim()) parts.push(cur);
    const cols = [];
    const pk = [];
    for (const p of parts) {
      const t = p.trim();
      if (/^(PRIMARY\s+KEY|UNIQUE|CHECK|FOREIGN\s+KEY|CONSTRAINT)\b/i.test(t)) {
        const pm = t.match(/PRIMARY\s+KEY\s*\(([^)]*)\)/i);
        if (pm) for (const c of pm[1].split(',')) pk.push(c.trim().replace(/["'`]/g, '').split(/\s+/)[0]);
        continue;
      }
      const cm = t.match(/^["'`]?(\w+)["'`]?/);
      if (!cm) continue;
      cols.push(cm[1]);
      if (/PRIMARY\s+KEY/i.test(t)) pk.push(cm[1]);
    }
    schema[name] = { cols, pk: pk.filter(Boolean), file: f };
  }
}
logk('Tabel terdeteksi: ' + Object.keys(schema).join(', '));

const findTable = (re) => Object.keys(schema).find(n => re.test(n)) || null;
const col = (tbl, exact, fuzzy) => {
  if (!tbl || !schema[tbl]) return null;
  for (const n of exact) if (schema[tbl].cols.includes(n)) return n;
  if (fuzzy) for (const c of schema[tbl].cols) if (fuzzy.test(c)) return c;
  return null;
};

const photosTable = findTable(/^(photos?|fotos?|images?)$/i) || findTable(/photo|foto|image/i);
const sessionsTable = findTable(/^(sessions?|staff_sessions?|login_sessions?)$/i) || findTable(/session/i);
const usersTable = findTable(/^(users?|staff|admins?|accounts?)$/i) || findTable(/^users?$|^staff$|^admins?$/i);
// [v2] workspace bisa berupa tabel workspaces/schools, ATAU tabel accounts
// (skema nyata proyek ini: 1 akun = 1 sekolah = 1 ruang kerja)
const workspacesTable =
  findTable(/^(workspaces?|schools?)$/i) || findTable(/workspace|school/i) || findTable(/^accounts?$/i);

const pc = {
  // [v2] kandidat kolom ruang-kerja: workspace_* ATAU account_id
  ws: col(photosTable, ['workspace_id', 'workspaceId', 'ws_id', 'workspace', 'account_id', 'accountId'], /workspace|account/i),
  file: col(photosTable, ['file_name', 'filename', 'file', 'nama_file'], /file|nama|nama_file|^name$/i),
  taken: col(photosTable, ['taken_at', 'taken', 'captured_at', 'shot_at', 'created_at', 'uploaded_at', 'added_at', 'timestamp'], /taken|captured|created|uploaded|added|timestamp/i),
  status: col(photosTable, ['status', 'state'], /^(status|state)$/),
  deleted: col(photosTable, ['deleted', 'hidden', 'archived', 'removed', 'is_deleted'], /deleted|hidden|archived|removed/),
};
// [v2] id foto: PK tunggal langsung; PK komposit (ws, id) -> ambil yang BUKAN kolom ws
let photoIdCol = null;
{
  const pkc = photosTable ? (schema[photosTable].pk || []) : [];
  if (pkc.length === 1) photoIdCol = pkc[0];
  else if (pkc.length > 1) photoIdCol = pkc.find(c => c !== pc.ws) || pkc[pkc.length - 1];
  if (!photoIdCol && photosTable && schema[photosTable].cols.includes('id')) photoIdCol = 'id';
  if (!photoIdCol) photoIdCol = pkc[0] || null;
}
pc.id = photoIdCol;

const sc = {
  token: col(sessionsTable, ['token', 'session_token'], /^token$|^session_token$/),
  tokenHash: col(sessionsTable, ['token_hash', 'hash'], /hash/),
  expires: col(sessionsTable, ['expires_at', 'expires', 'valid_until', 'expiry', 'expired_at'], /expir|valid|until/),
  ws: col(sessionsTable, ['workspace_id', 'workspaceId', 'ws_id', 'workspace', 'account_id', 'accountId'], /workspace|account/i),
  user: col(sessionsTable, ['user_id', 'staff_id', 'admin_id', 'account_id'], /user|staff|admin|account/),
  role: col(sessionsTable, ['role', 'type'], /^(role|type)$/),
  revoked: col(sessionsTable, ['revoked', 'disabled', 'invalid'], /revok|disabled|invalid/),
};
const uc = {
  id: usersTable ? (schema[usersTable].pk[0] || 'id') : null,
  ws: col(usersTable, ['workspace_id', 'workspaceId', 'ws_id', 'workspace', 'account_id', 'accountId'], /workspace|account/i),
};
const wsNameCol = col(workspacesTable, ['name', 'school_name', 'nama', 'title'], /name|nama|title/);

logk('tabel foto      : ' + photosTable + ' -> id=' + pc.id + ' ws=' + pc.ws + ' file=' + pc.file + ' taken=' + (pc.taken || '-') + ' status=' + (pc.status || '-') + ' deleted=' + (pc.deleted || '-'));
logk('tabel sesi      : ' + sessionsTable + ' -> token=' + (sc.token || '-') + ' tokenHash=' + (sc.tokenHash || '-') + ' expires=' + sc.expires + ' ws=' + (sc.ws || '-') + ' user=' + (sc.user || '-') + ' role=' + (sc.role || '-'));
logk('tabel pengguna  : ' + (usersTable || '-') + ' -> id=' + (uc.id || '-') + ' ws=' + (uc.ws || '-'));
logk('tabel workspace : ' + (workspacesTable || '-') + ' -> kolom nama=' + (wsNameCol || '-'));

// ---------------------------------------------------------------------------
// 3) GREP KODE WORKER: cookie, pepper, media, konflik rute, sesi berbasis hash
// ---------------------------------------------------------------------------
log('[3] Memeriksa kode worker (cookie sesi, pepper, modul media, konflik rute)...');
// berkas milik R17 sendiri dikecualikan supaya jalankan-ulang tidak salah deteksi
const MINE = new Set(['share.ts', 'sharepages.ts', 'main.ts']);
const srcFiles = fs.readdirSync(wsrc).filter(f => f.endsWith('.ts') && !MINE.has(f)).map(f => path.join(wsrc, f));
const srcAll = srcFiles.map(f => ({ f, s: fs.readFileSync(f, 'utf8') }));

// cookie
const cookieScore = new Map();
for (const { s } of srcAll) {
  const lines = s.split('\n');
  for (const ln of lines) {
    if (!/cookie/i.test(ln)) continue;
    const strong = /set-cookie|headers\.append|res\.headers\.set|cookies\.set/i.test(ln);
    for (const raw of ln.match(/["'`]([A-Za-z][A-Za-z0-9_-]{2,40})["'`]/g) || []) {
      const n = raw.slice(1, -1);
      if (/^(cookie|cookies|httponly|samesite|secure|path|max-age|expires|set-cookie|domain|strict|lax|true|false|null|undefined|text\/html)$/i.test(n)) continue;
      cookieScore.set(n, (cookieScore.get(n) || 0) + (strong ? 3 : 1));
    }
  }
}
let cookieNames = [...cookieScore.entries()].sort((a, b) => b[1] - a[1]).map(e => e[0]).slice(0, 8);
for (const extra of ['focas_session', 'sl_session', 'session', 'focas_token']) {
  if (cookieNames.length >= 8) break;
  if (!cookieNames.includes(extra)) cookieNames.push(extra);
}
logk('kandidat nama cookie sesi: ' + cookieNames.join(', '));

// env yang dipakai worker
const envUse = new Map();
for (const { s } of srcAll) {
  for (const m of s.matchAll(/env\.([A-Z][A-Z0-9_]{2,})/g)) {
    envUse.set(m[1], (envUse.get(m[1]) || 0) + 1);
  }
}
const pepperEnv =
  [...envUse.entries()].filter(e => /PEPPER/.test(e[0])).sort((a, b) => b[1] - a[1])[0]?.[0] ||
  [...envUse.entries()].filter(e => /SECRET/.test(e[0])).sort((a, b) => b[1] - a[1])[0]?.[0] ||
  null;
let pepperNote = '';
if (!pepperEnv) {
  // cari token PEPPER terurai di kode worker (tipe, string, komentar)
  const tokens = new Set();
  for (const { s } of srcAll) for (const m of s.matchAll(/\b([A-Z][A-Z0-9_]*PEPPER[A-Z0-9_]*)\b/g)) tokens.add(m[1]);
  // atau dari vars config
  if (cfgObj && cfgObj.vars && typeof cfgObj.vars === 'object') {
    for (const k of Object.keys(cfgObj.vars)) if (/PEPPER/i.test(k)) tokens.add(k);
  } else {
    for (const e of tomlEntries) if (e.section === 'vars' && /PEPPER/i.test(e.key)) tokens.add(e.key);
  }
  if (tokens.size) { pepperEnv = [...tokens][0]; pepperNote = ' (ditemukan sebagai token di kode)'; }
}
if (!pepperEnv) { pepperEnv = 'PIN_PEPPER'; pepperNote = ' (pakai default PIN_PEPPER - kalau salah, sesuaikan env worker)'; }
logk('env pepper/hmac : ' + pepperEnv + pepperNote + '   (env lain: ' + [...envUse.keys()].slice(0, 12).join(', ') + ')');

// [v2] sesi berbasis hash: bila tidak ada kolom token/token_hash, periksa cara
// worker MEMBUAT sesi — INSERT INTO sessions(kolom...) ... sha256Hex(token).
// Kolom pertama INSERT yang mendapat hash = kolom tokenHash.
if (!sc.token && !sc.tokenHash && sessionsTable) {
  const insRe = new RegExp('INSERT\\s+INTO\\s+["\'`]?(' + sessionsTable + ')["\'`]?\\s*\\(([^)]*)\\)', 'i');
  outer:
  for (const { f, s } of srcAll) {
    const lines = s.split('\n');
    for (let li = 0; li < lines.length; li++) {
      if (!insRe.test(lines[li])) continue;
      const cols = (lines[li].match(insRe)[2] || '').split(',').map(x => x.trim().split(/[\s(]+/)[0]).filter(c => /^[A-Za-z_]\w*$/.test(c));
      if (!cols.length) continue;
      const from = Math.max(0, li - 4);
      const to = Math.min(lines.length - 1, li + 12);
      const win = lines.slice(from, to + 1).join('\n');
      if (/sha.?256|digest|\bhash/i.test(win)) {
        sc.tokenHash = cols[0];
        logk('sesi berbasis hash: ' + sessionsTable + '.' + cols[0] + ' = sha256hex(token)  (terdeteksi dari ' + path.basename(f) + ')');
        break outer;
      }
    }
  }
}

// media: cari fungsi GetSmart-ish yang diekspor
let mediaCfg = null;
let keyCol = null;
{
  let best = null;
  for (const { f, s } of srcAll) {
    for (const m of s.matchAll(/export\s+(?:async\s+)?function\s+([A-Za-z_]\w*(?:Smart\w*|Get\w*))\s*\(([^)]*)\)/g)) {
      const fn = m[1];
      const params = m[2].split(',').map(x => x.trim().split(/[:\s=]/)[0]).filter(Boolean);
      const score = (fn === 'GetSmart' ? 100 : 0) + (fn.toLowerCase().includes('get') ? 10 : 0) + params.length;
      if (params.length >= 2 && (!best || score > best.score)) best = { f, fn, params, score };
    }
  }
  if (best && best.params[0] && /^env/i.test(best.params[0])) {
    mediaCfg = { strategy: 'import', module: './' + path.basename(best.f, '.ts'), fn: best.fn };
    logk('modul media     : ' + mediaCfg.module + ' -> ' + mediaCfg.fn + '(' + best.params.join(', ') + ')');
  }
  // [v2] kolom kunci media dari situs panggilan: NamaFn(env, X.yyy) ATAU NamaFn(c.env, X.yyy)
  if (best) {
    for (const { s } of srcAll) {
      for (const m of s.matchAll(new RegExp(best.fn + '\\s*\\(\\s*(?:[A-Za-z_$][\\w$]*\\.)?env\\s*,\\s*([A-Za-z_$][\\w$.]*)', 'g'))) {
        const cand = m[1].split('.').pop();
        if (photosTable && schema[photosTable].cols.includes(cand)) { keyCol = cand; break; }
      }
      if (keyCol) break;
    }
  }
  if (!mediaCfg) {
    const urlEnv = [...envUse.keys()].find(n => /(MEDIA|VPS|STORAGE)/.test(n) && /(URL|BASE|ORIGIN|HOST)/.test(n)) ||
      [...envUse.keys()].find(n => /(URL|BASE|ORIGIN)/.test(n) && /(MEDIA|VPS)/.test(n));
    const tokenEnv = [...envUse.keys()].find(n => /(MEDIA|VPS|STORAGE)/.test(n) && /(TOKEN|KEY|SECRET)/.test(n));
    let header = null;
    for (const { s } of srcAll) {
      if (!/fetch\(/.test(s)) continue;
      const hm = s.match(/['"](x-[a-z0-9-]+|authorization)['"]/i);
      if (hm) { header = hm[1].toLowerCase(); break; }
    }
    if (urlEnv && tokenEnv && header) {
      const rawAuth = header === 'authorization' ? 'bearer' : 'raw';
      mediaCfg = { strategy: 'raw', module: '-', fn: '-', rawUrlEnv: urlEnv, rawTokenEnv: tokenEnv, rawHeader: header, rawAuth };
      logk('modul media     : strategi raw -> ' + urlEnv + ' + ' + tokenEnv + ' (header ' + header + ')');
    }
  }
  if (mediaCfg && !mediaCfg.rawUrlEnv) {
    mediaCfg.rawUrlEnv = 'MEDIA_BASE_URL';
    mediaCfg.rawTokenEnv = 'MEDIA_TOKEN';
    mediaCfg.rawHeader = 'x-media-token';
    mediaCfg.rawAuth = 'raw';
  }
  const emerg = srcAll.some(({ s }) => /['"`]emerg:/i.test(s));
  if (mediaCfg) mediaCfg.emergPrefix = emerg ? 'emerg:' : (r2Binding ? 'emerg:' : null);
  logk('kolom kunci media: ' + (keyCol || pc.file || '-') + (emerg ? ' (fallback emerg: terdeteksi)' : ''));
}

// konflik rute
let apiPrefix = '/api/share';
for (const { s } of srcAll) {
  if (/["'`](\/api\/share)[\/"'`]/.test(s)) { apiPrefix = '/api/pubshare'; break; }
}
let pagePrefix = '/s';
{
  const spaDir = path.join(ROOT, 'src');
  let clash = false;
  const spots = [];
  if (fs.existsSync(spaDir)) {
    const walk = (d) => { for (const e of fs.readdirSync(d, { withFileTypes: true })) { const p = path.join(d, e.name); if (e.isDirectory()) walk(p); else if (/\.(tsx?|ts)$/.test(e.name)) spots.push(p); } };
    walk(spaDir);
  }
  for (const p of [...spots, ...srcFiles]) {
    const s = fs.readFileSync(p, 'utf8');
    if (/["'`]\/s[\/"'`]/.test(s)) { clash = true; break; }
  }
  if (clash) pagePrefix = '/bagikan';
}
logk('prefiks API     : ' + apiPrefix + '   prefiks halaman: ' + pagePrefix + (pagePrefix !== '/s' ? '  (nama /s bentrok, diganti)' : ''));

// info service worker
{
  const swp = path.join(ROOT, 'public', 'sw.js');
  if (fs.existsSync(swp)) {
    const s = fs.readFileSync(swp, 'utf8');
    const nav = /navigate/i.test(s);
    logk('public/sw.js    : ' + (nav ? 'menangani navigasi (dipantau)' : 'tidak menangani navigasi'));
  }
}
// info autentikasi SPA
{
  const ap = path.join(ROOT, 'src', 'lib', 'api.ts');
  if (fs.existsSync(ap)) {
    const s = fs.readFileSync(ap, 'utf8');
    const hdr = /authorization/i.test(s);
    const cred = /credentials/i.test(s);
    logk('src/lib/api.ts  : ' + (hdr ? 'ADA header Authorization' : 'tanpa Authorization') + ', ' + (cred ? 'memakai credentials (cookie)' : 'credentials tidak eksplisit'));
    if (hdr && !cred) logk('PERINGATAN: autentikasi tampaknya berbasis header, bukan cookie. Halaman /s mungkin tidak bisa membaca sesi.');
  }
}

// ---------------------------------------------------------------------------
// 4) GERBANG KEAMANAN DETEKSI
// ---------------------------------------------------------------------------
log('[4] Pemeriksaan gerbang (semua wajib lolos sebelum memasang apa pun)...');
const gates = [];
const need = (cond, msg) => { if (cond) { gates.push('OK   ' + msg); } else { gates.push('GAGAL ' + msg); } };
need(!!photosTable && !!pc.id && !!pc.ws && !!pc.file, 'tabel foto + kolom id/ruang-kerja/nama berkas (' + photosTable + ': id=' + pc.id + ', ws=' + pc.ws + ')');
need(!!sessionsTable && (!!sc.token || !!sc.tokenHash) && !!sc.expires, 'tabel sesi + kolom token/hash + kolom kedaluwarsa (' + sessionsTable + ')');
need(!!(sc.ws || (sc.user && usersTable && uc.ws)), 'resolusi ruang-kerja staf (langsung / lewat tabel pengguna)');
need(cookieNames.length > 0, 'nama kandidat cookie sesi');
need(!!pepperEnv, 'env pepper untuk HMAC token PIN');
need(!!mediaCfg, 'cara mengambil byte media (modul GetSmart / fetch mentah)');
need(!!d1Binding && !!d1Name, 'binding & nama database D1');
need(fs.existsSync(path.join(STAGE, 'share.ts.txt')) && fs.existsSync(path.join(STAGE, 'sharepages.ts.txt')), 'berkas tahap share.ts.txt + sharepages.ts.txt ada');
for (const g of gates) logk(g);
if (gates.some(g => g.startsWith('GAGAL'))) fail('ada gerbang yang tidak lolos (lihat di atas).');

if (!keyCol) keyCol = pc.file;
if (sc.ws) { /* langsung */ } else { logk('sesi -> ruang-kerja via tabel pengguna: ' + usersTable); }

// ---------------------------------------------------------------------------
// 5) BASELINE BUILD & TEST (sebelum menyentuh apa pun)
// ---------------------------------------------------------------------------
log('[5] Uji dasar proyek (sebelum perubahan)...');
const pkgPath = path.join(ROOT, 'package.json');
if (!fs.existsSync(pkgPath)) fail('package.json tidak ditemukan di akar proyek.');
const pkg = JSON.parse(fs.readFileSync(pkgPath, 'utf8'));
if (!fs.existsSync(path.join(ROOT, 'node_modules'))) fail('node_modules tidak ada. Jalankan "npm install" dulu di akar proyek.');
const buildScript = pkg.scripts && (pkg.scripts.build || pkg.scripts.check) || null;
const testScript = pkg.scripts && pkg.scripts.test || null;
const rootTsconfig = fs.existsSync(path.join(tomlDir, 'tsconfig.json'));

let baseBuildOk = true, baseTestOk = true, baseWtsOk = true, baseWorkerTsOk = true;
if (buildScript) { logk('npm ' + (pkg.scripts.build ? 'run build' : 'run check') + ' ...'); baseBuildOk = tryRun('npm ' + (pkg.scripts.build ? 'run build' : 'run check')); }
else logk('tidak ada script build - lewati');
if (!baseBuildOk) fail('build dasar GAGAL sebelum R17 dipasang. Selesaikan dulu (cek git status).');
if (testScript) { baseTestOk = tryRun('CI=true npm test', { timeout: 420000 }); }
else logk('tidak ada script test - lewati');
if (rootTsconfig) baseWtsOk = tryRun('npx tsc --noEmit', { cwd: tomlDir });
if (workerTsconfig) baseWorkerTsOk = tryRun('npx tsc --noEmit -p "' + path.relative(ROOT, workerTsconfig) + '"');
logk('dasar: build=' + (baseBuildOk ? 'OK' : '-') + ' test=' + (testScript ? (baseTestOk ? 'OK' : 'GAGAL (dipantau)') : '-') + ' tsc-config=' + (rootTsconfig ? (baseWtsOk ? 'OK' : 'GAGAL (dipantau)') : '-') + ' tsc-worker=' + (workerTsconfig ? (baseWorkerTsOk ? 'OK' : 'GAGAL (dipantau)') : '-'));

// ---------------------------------------------------------------------------
// 6) PASANG BERKAS
// ---------------------------------------------------------------------------
log('[6] Memasang berkas R17...');
const cfg = {
  apiPrefix,
  pagePrefix,
  d1Binding,
  r2Binding: r2Binding || null,
  pepperEnv,
  cookieNames,
  tables: {
    photos: photosTable,
    photoCols: { id: pc.id, ws: pc.ws, file: pc.file, key: keyCol, taken: pc.taken, status: pc.status, deleted: pc.deleted },
    sessions: sessionsTable,
    sessCols: { token: sc.token, tokenHash: sc.tokenHash, expires: sc.expires, ws: sc.ws, user: sc.user, role: sc.role, revoked: sc.revoked },
    users: usersTable,
    userCols: { id: uc.id, ws: uc.ws },
    workspaces: workspacesTable,
    wsCols: { name: wsNameCol },
  },
  media: mediaCfg,
};

// 6a. share.ts (dari tahap + timpa R17CFG + baris impor media)
let shareSrc = fs.readFileSync(path.join(STAGE, 'share.ts.txt'), 'utf8');
if (!/export const R17CFG = \{/.test(shareSrc)) fail('share.ts.txt rusak: blok R17CFG tidak ditemukan.');
shareSrc = shareSrc.replace(
  /export const R17CFG = \{[\s\S]*?\n\};/,
  'export const R17CFG = ' + JSON.stringify(cfg, null, 2) + ';'
);
if (cfg.media.strategy === 'raw') {
  shareSrc = shareSrc.replace(
    /^import \* as R17Media from '[^']+';[^\n]*$/m,
    "const R17Media: any = null; // [R17-CFG-IMPORT] (strategi raw)"
  );
} else {
  shareSrc = shareSrc.replace(
    /^import \* as R17Media from '[^']+';[^\n]*$/m,
    "import * as R17Media from '" + cfg.media.module + "'; // [R17-CFG-IMPORT]"
  );
}
fs.writeFileSync(path.join(wsrc, 'share.ts'), shareSrc, 'utf8');
logk('tulis ' + path.relative(ROOT, path.join(wsrc, 'share.ts')));

// 6b. sharepages.ts (verbatim)
fs.copyFileSync(path.join(STAGE, 'sharepages.ts.txt'), path.join(wsrc, 'sharepages.ts'));
logk('tulis ' + path.relative(ROOT, path.join(wsrc, 'sharepages.ts')));

// 6c. main.ts (wrapper entry)
const relEntry = './' + path.relative(wsrc, entry).replace(/\.ts$/, '').replace(/\\/g, '/');
const mainTs =
`// R17 - pembungkus entry worker (dibuat otomatis oleh scripts/r17/r17_patch.mjs)
import orig from '${relEntry}';
import { handleShareEntry, r17Wants } from './share';

export default {
  async fetch(req: Request, env: unknown, ctx: unknown): Promise<Response> {
    try {
      if (r17Wants(new URL(req.url).pathname)) {
        const r = await handleShareEntry(req, env as any, ctx);
        if (r) return r;
      }
    } catch (e) {
      return new Response('R17 wrapper error: ' + String((e as Error)?.message || e), { status: 500 });
    }
    return (orig as any).fetch(req, env, ctx);
  },${hasScheduled ? `
  async scheduled(controller: unknown, env: unknown, ctx: unknown): Promise<void> {
    return (orig as any).scheduled(controller, env, ctx);
  },` : ''}
} as any;
`;
fs.writeFileSync(path.join(wsrc, 'main.ts'), mainTs, 'utf8');
logk('tulis ' + path.relative(ROOT, path.join(wsrc, 'main.ts')) + '  (membungkus ' + relEntry + ')');

// 6d. migrasi D1 (nomor berikutnya; idempoten saat diulang)
let migName = null;
for (const f of migrationFiles) {
  const s = fs.readFileSync(path.join(migrationsDir, f), 'utf8');
  if (/CREATE TABLE IF NOT EXISTS share_albums/.test(s)) { migName = f; break; }
}
if (!migName) {
  const nums = migrationFiles.map(f => Number(path.basename(f).split('_')[0])).filter(n => Number.isFinite(n));
  const next = String((nums.length ? Math.max(...nums) : 0) + 1).padStart(4, '0');
  migName = next + '_r17_share_albums.sql';
  const migSql = `-- R17: Album Berbagi (tautan publik berdurasi / PIN untuk wali murid)
CREATE TABLE IF NOT EXISTS share_albums (
  id TEXT PRIMARY KEY,
  title TEXT NOT NULL,
  workspace_id TEXT NOT NULL,
  pin_hash TEXT,
  pin_attempts INTEGER NOT NULL DEFAULT 0,
  pin_locked_until INTEGER,
  expires_at INTEGER,
  created_by TEXT NOT NULL DEFAULT '',
  created_at INTEGER NOT NULL,
  revoked INTEGER NOT NULL DEFAULT 0
);
CREATE TABLE IF NOT EXISTS share_items (
  album_id TEXT NOT NULL,
  photo_id TEXT NOT NULL,
  pos INTEGER NOT NULL DEFAULT 0,
  added_at INTEGER NOT NULL,
  PRIMARY KEY (album_id, photo_id)
);
CREATE INDEX IF NOT EXISTS idx_share_albums_ws ON share_albums (workspace_id, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_share_items_album ON share_items (album_id, pos);
`;
  fs.writeFileSync(path.join(migrationsDir, migName), migSql, 'utf8');
}
logk('migrasi: ' + path.relative(ROOT, path.join(migrationsDir, migName)));

// 6e. config wrangler: main -> wrapper + run_worker_first -> tambah prefiks halaman
const bak = cfgPath + '.r17bak';
if (!fs.existsSync(bak)) { fs.copyFileSync(cfgPath, bak); logk('cadangan: ' + path.relative(ROOT, bak)); }
const newMain = path.relative(tomlDir, path.join(wsrc, 'main.ts')).replace(/\\/g, '/');
const pageGlob = pagePrefix + '/*';
if (cfgIsJson) {
  let t = fs.readFileSync(cfgPath, 'utf8');
  const mainRe = /("main"\s*:\s*")([^"]*)(")/;
  if (!mainRe.test(t)) { fs.copyFileSync(bak, cfgPath); fail('kunci "main" tidak ditemukan di ' + path.basename(cfgPath) + '.'); }
  t = t.replace(mainRe, '$1' + newMain + '$3');
  if (/"run_worker_first"\s*:\s*true/.test(t)) {
    logk('run_worker_first = true (semua lewat worker) - tidak diubah');
  } else {
    const rwfRe = /("run_worker_first"\s*:\s*\[)([\s\S]*?)(\])/;
    if (rwfRe.test(t)) {
      const inner = (t.match(rwfRe) || [])[2] || '';
      if (!inner.includes('"' + pageGlob + '"')) {
        t = t.replace(rwfRe, (mm, a, b, c) => a + b.replace(/\s+$/, '') + (b.trim() ? ', ' : '') + '"' + pageGlob + '"' + c);
      }
    } else {
      const assetsRe = /("assets"\s*:\s*\{)/;
      if (!assetsRe.test(t)) { fs.copyFileSync(bak, cfgPath); fail('objek "assets" tidak ditemukan di ' + path.basename(cfgPath) + ' - tidak bisa menyisipkan run_worker_first.'); }
      t = t.replace(assetsRe, '$1\n    "run_worker_first": ["/api/*", "' + pageGlob + '"],');
    }
  }
  fs.writeFileSync(cfgPath, t, 'utf8');
  // verifikasi baca-ulang (parse ulang penuh)
  let v;
  try { v = parseWranglerJson(fs.readFileSync(cfgPath, 'utf8')); }
  catch (e) { fs.copyFileSync(bak, cfgPath); fail(path.basename(cfgPath) + ' rusak setelah dipatch (dipulihkan): ' + (e && e.message)); }
  const vRwf = (v && v.assets && v.assets.run_worker_first !== undefined) ? v.assets.run_worker_first : (v ? v.run_worker_first : undefined);
  const rwfOk = vRwf === true || (Array.isArray(vRwf) && vRwf.includes(pageGlob));
  if (v.main !== newMain || !rwfOk) {
    fs.copyFileSync(bak, cfgPath);
    fail('patch ' + path.basename(cfgPath) + ' tidak terverifikasi - dikembalikan ke asli.');
  }
  logk(path.basename(cfgPath) + ': main="' + v.main + '"  run_worker_first=' + JSON.stringify(vRwf));
} else {
  let t = fs.readFileSync(cfgPath, 'utf8');
  t = t.replace(/^(\s*main\s*=\s*)(.*)$/m, `$1"${newMain}"`);
  const rwfRe = /^(\s*run_worker_first\s*=\s*)(.*)$/m;
  const rwf = t.match(rwfRe);
  if (rwf) {
    const val = rwf[2].trim();
    if (val === 'true') {
      logk('run_worker_first = true (semua lewat worker) - tidak diubah');
    } else {
      const items = val.replace(/[[\]]/g, '').split(',').map(x => x.trim().replace(/^["']|["']$/g, '')).filter(Boolean);
      if (!items.includes(pageGlob)) items.push(pageGlob);
      t = t.replace(rwfRe, `$1[${items.map(x => '"' + x + '"').join(', ')}]`);
    }
  } else {
    const lines = t.split('\n');
    const idx = lines.findIndex(l => /^\s*\[assets\]/.test(l));
    const ins = 'run_worker_first = ["/api/*", "' + pageGlob + '"]';
    if (idx >= 0) lines.splice(idx + 1, 0, ins);
    else lines.push('[assets]', ins);
    t = lines.join('\n');
  }
  fs.writeFileSync(cfgPath, t, 'utf8');
  // verifikasi
  const v = fs.readFileSync(cfgPath, 'utf8');
  const vMain = (v.match(/^\s*main\s*=\s*"([^"]+)"/m) || [])[1];
  const vRwf = (v.match(/^\s*run_worker_first\s*=\s*(.*)$/m) || [])[1] || '';
  if (vMain !== newMain || !(vRwf.includes(pageGlob) || vRwf.trim() === 'true')) {
    fs.copyFileSync(bak, cfgPath);
    fail('patch wrangler.toml tidak terverifikasi - dikembalikan ke asli.');
  }
  logk('wrangler.toml: main="' + vMain + '"  run_worker_first=' + vRwf);
}

// ---------------------------------------------------------------------------
// 7) UJI SETELAH DIPASANG
// ---------------------------------------------------------------------------
log('[7] Uji setelah dipasang...');
let postOk = true;
if (buildScript) postOk = tryRun('npm ' + (pkg.scripts.build ? 'run build' : 'run check')) && postOk;
if (testScript && baseTestOk) postOk = tryRun('CI=true npm test', { timeout: 420000 }) && postOk;
if (rootTsconfig && baseWtsOk) postOk = tryRun('npx tsc --noEmit', { cwd: tomlDir }) && postOk;
if (workerTsconfig && baseWorkerTsOk) postOk = tryRun('npx tsc --noEmit -p "' + path.relative(ROOT, workerTsconfig) + '"') && postOk;
if (!postOk) {
  fs.copyFileSync(bak, cfgPath);
  line();
  log('Uji setelah dipasang GAGAL -> config wrangler dikembalikan ke asli (tidak ada yang aktif).');
  log('Berkas R17 dibiarkan agar error bisa diperiksa. Kirim saya scripts/r17/r17-report.txt + pesan errornya.');
  finish(2);
}
logk('semua uji lolos');

// ---------------------------------------------------------------------------
// 8) MIGRASI + DEPLOY + SMOKE
// ---------------------------------------------------------------------------
const TOKEN = fs.existsSync(TOKEN_FILE) ? fs.readFileSync(TOKEN_FILE, 'utf8').trim() : (process.env.CLOUDFLARE_API_TOKEN || '');
function wrangler(args) {
  if (TOKEN) {
    run('npx wrangler ' + args, { cwd: tomlDir, env: { CLOUDFLARE_API_TOKEN: TOKEN, CLOUDFLARE_ACCOUNT_ID: ACCOUNT_ID } });
  } else {
    // [v2] tanpa berkas token -> pakai autentikasi wrangler yang sudah tersedia
    logk('(token ' + TOKEN_FILE + ' tidak ada -> memakai autentikasi wrangler yang tersedia)');
    run('npx wrangler ' + args, { cwd: tomlDir });
  }
}
if (!SKIP_REMOTE) {
  log('[8] Terapkan migrasi D1 remote...');
  try {
    wrangler('d1 migrations apply ' + d1Name + ' --remote');
  } catch (e) {
    log('Migrasi GAGAL: ' + (e && e.message));
    log('Perbaiki dulu lalu jalankan ulang script ini. Belum ada deploy yang terjadi.');
    finish(3);
  }
  log('[9] Deploy worker...');
  try {
    wrangler('deploy');
  } catch (e) {
    log('Deploy GAGAL: ' + (e && e.message));
    log('Worker lama masih aktif (tidak ada perubahan live). Perbaiki lalu jalankan ulang.');
    finish(4);
  }
  log('[10] Uji asap...');
  const smoke = async (name, url, check) => {
    try {
      const r = await fetch(url, { redirect: 'manual' });
      const body = r.status === 401 || r.status === 404 ? '' : await r.text();
      const ok = check(r.status, body);
      logk((ok ? 'OK   ' : 'GAGAL ') + name + ' -> ' + r.status);
      return ok;
    } catch (e) {
      logk('GAGAL ' + name + ' -> ' + (e && e.message));
      return false;
    }
  };
  const ok1 = await smoke('halaman staf  ' + BASE + pagePrefix, BASE + pagePrefix, (st, b) => st === 200 && b.includes('R17-STAFF'));
  const ok2 = await smoke('ping API      ' + BASE + apiPrefix + '/ping', BASE + apiPrefix + '/ping', (st, b) => st === 200 && b.includes('"r17"'));
  const ok3 = await smoke('list tanpa login (harus 401)', BASE + apiPrefix + '/list', st => st === 401);
  const ok4 = await smoke('album palsu (harus 404)', BASE + apiPrefix + '/album/AAAAAAAAAAAAAAAAAAAAAA', st => st === 404);
  const ok5 = await smoke('aplikasi utama masih hidup', BASE + '/', st => st === 200);
  if (!(ok1 && ok2 && ok3 && ok4 && ok5)) {
    line();
    log('Ada smoke test yang gagal - lihat r17-report.txt. Rollback tersedia di bawah.');
  }
} else {
  log('[8-10] R17_SKIP_REMOTE=1 -> migrasi/deploy/smoke dilewati.');
}

// ---------------------------------------------------------------------------
// 9) RINGKASAN + ROLLBACK
// ---------------------------------------------------------------------------
line();
log('SELESAI. R17 Album Berbagi terpasang.');
log('  Halaman staf : ' + BASE + pagePrefix + '   (login staf dulu di aplikasi, bookmark di HP)');
log('  Contoh publik: ' + BASE + pagePrefix + '/<kode-album>');
log('  Aturan durasi: 1 menit s.d. 30 hari, ATAU tanpa batas + PIN 6 digit (wajib).');
log('  Catatan PIN   : mode PIN butuh env ' + pepperEnv + ' terisi di worker (sama seperti PIN akun).');
line();
log('ROLLBACK (jalankan bila ingin membatalkan R17):');
const rb = [
  'cp ' + bak + ' ' + cfgPath,
  'rm -f ' + path.join(wsrc, 'share.ts') + ' ' + path.join(wsrc, 'sharepages.ts') + ' ' + path.join(wsrc, 'main.ts'),
  'rm -f ' + path.join(migrationsDir, migName),
  'cd ' + tomlDir + ' && npx wrangler deploy' + (TOKEN ? '' : '   # butuh token: lihat /root/.cf-api-token'),
  'cd ' + tomlDir + ' && npx wrangler d1 execute ' + d1Name + ' --remote --command "DROP TABLE IF EXISTS share_items; DROP TABLE IF EXISTS share_albums;"',
];
for (const c of rb) log('  ' + c);
line();
log('CHECKLIST UJI MANUAL (setelah deploy):');
log('  1. Aplikasi galeri -> ikon QR di Bar -> pesan merah "belum terpasang" HARUS HILANG');
log('  2. Pilih foto berstatus Cloud -> Album... -> buat album 1 jam -> QR + tautan muncul');
log('  3. Buka tautan di tab penyamaran / HP lain -> foto tampil + hitung mundur + unduh');
log('  4. Buat album "Tanpa batas" -> wajib PIN -> coba PIN salah 8x (terkunci 15 menit) -> PIN benar');
log('  5. Cabut album -> tautan berubah jadi "tidak tersedia"');
log('  6. Pastikan aplikasi utama tetap normal (login, galeri, ambil foto, unggah)');
finish(0);
