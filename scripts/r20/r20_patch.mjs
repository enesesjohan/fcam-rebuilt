#!/usr/bin/env node
// ============================================================================
// R20 — SUARA & AUDIO — PATCHER OTOMATIS (worker side) v2
// ============================================================================
// v2 = jangkar disesuaikan ke bentuk KODE NYATA VPS (hasil R20-DIAG
// 2026-10-18): uploads.ts memakai detectMediaMime/isAllowedVideoMime + cek
// ukuran inline + kind di meta; validation.ts memisahkan VIDEO_MIME.
//
//   1. Baca tata letak proyek (wrangler.toml ATAU wrangler.jsonc/json)
//   2. Temukan berkas target: shared/validation.ts (dari jalur impor) +
//      berkas rute unggah (yang memuat '/api/uploads/reserve')
//   3. Cadangan -> *.r20bak (cadangan PERTAMA dipertahankan). Gerbang
//      divergensi: bila berkas yang perlu dipatch berbeda dari cadangan
//      yang sudah ada -> berhenti jujur (kirim laporan).
//   4. GERBANG JANGKAR bentuk kode nyata: kindOk x3, detected!==declared x3,
//      kind/max/mimeOk di reserve, kind rmeta, kind INSERT finalize, label
//      audit. Bentuk asli ATAU bentuk sudah-terpatch keduanya diterima
//      (idempoten); bentuk setengah jalan -> berhenti jujur.
//   5. GERBANG SKEMA LIVE D1: kolom photos.kind wajib ada & TANPA CHECK pada
//      kind/mime (bila ada CHECK tanpa 'audio' -> berhenti jujur). Scan juga
//      CHECK whitelist aksi audit: bila ada CHECK berisi photo_upload/
//      video_upload tanpa audio_upload -> label audit TIDAK diubah (tetap
//      photo_upload untuk audio), dilaporkan jujur — unggahan tetap jalan.
//   6. PATCH additif + idempoten:
//        validation.ts: +AUDIO_MIME, +MAX_AUDIO_BYTES (50 MB), +detectAudioMime
//          (WAV RIFF/WAVE + MP3 ID3/frame-sync), +isAllowedAudioMime,
//          detectMediaMime += ?? detectAudioMime
//        uploads.ts  : impor +isAllowedAudioMime +MAX_AUDIO_BYTES, pembantu
//          r20MimeOk (keluarga kontainer webm/mp4) + r20AudioDetOk, kind/max/
//          mimeOk reserve jadi 3-cabang, kind rmeta 3-cabang, kindOk x3,
//          pembandingan mime x3 -> r20MimeOk, kind INSERT finalize 3-cabang,
//          label audit audio_upload
//   7. Uji keras: tsc worker + npm run build — gagal -> cadangan dipulihkan
//   8. Deploy worker + uji asap (aplikasi hidup, share ping R17 tetap 200,
//      endpoint unggah menjawab 401 tanpa login)
//   9. Laporan lengkap -> scripts/r20/r20-report.txt + perintah rollback
//
// Lingkungan:
//   R20_BASE        URL aplikasi (default focas.alfurqon.or.id, atau dari
//                   "routes" di config wrangler)
//   R20_SKIP_REMOTE=1   lewati gerbang D1 live + deploy + uji asap
//   R20_SKIP_BUILD=1    lewati npm run build
//   R20_DDL_FILE        (khusus pengujian) baca DDL dari berkas, bukan wrangler
// ============================================================================
import fs from 'node:fs';
import path from 'node:path';
import { execSync } from 'node:child_process';
import { fileURLToPath } from 'node:url';

const HERE = path.dirname(fileURLToPath(import.meta.url));
const STAGE = HERE;                                    // scripts/r20
const ROOT = path.resolve(STAGE, '..', '..');          // akar proyek
const SKIP_REMOTE = process.env.R20_SKIP_REMOTE === '1';
const SKIP_BUILD = process.env.R20_SKIP_BUILD === '1';
const DDL_FILE = process.env.R20_DDL_FILE || '';
const TOKEN_FILE = '/root/.cf-api-token';

const report = [];
function log(s) { console.log(s); report.push(s); }
function logk(s) { console.log('  ' + s); report.push('  ' + s); }
function line() { log('='.repeat(72)); }
function fail(msg) {
  line();
  log('BERHENTI: ' + msg);
  log('Tidak ada perubahan yang diterapkan.');
  log('Kirim berkas scripts/r20/r20-report.txt ke saya untuk penyesuaian.');
  finish(1);
}
function finish(code) {
  const out = path.join(STAGE, 'r20-report.txt');
  fs.writeFileSync(out, report.join('\n') + '\n', 'utf8');
  console.log('\nLaporan lengkap: ' + out);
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
const countOf = (s, lit) => s.split(lit).length - 1;

line();
log('R20 - SUARA & AUDIO - PATCHER WORKER v2 (' + new Date().toISOString() + ')');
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
      if (j < n && (text[j] === '}' || text[j] === ']')) { i++; continue; }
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
const cfgDir = path.dirname(cfgPath);
const cfgRaw = fs.readFileSync(cfgPath, 'utf8');

let cfgObj = null;
const tomlEntries = [];
if (cfgIsJson) {
  try { cfgObj = parseWranglerJson(cfgRaw); }
  catch (e) { fail(path.basename(cfgPath) + ' tidak bisa diparse: ' + (e && e.message)); }
} else {
  let curSection = '';
  for (const rawLine of cfgRaw.split('\n')) {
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

const mainFromCfg = cfgObj
  ? (typeof cfgObj.main === 'string' ? cfgObj.main : null)
  : (stripQ(tomlGet('main')) || stripQ(tomlGet('main', 'build')));
if (!mainFromCfg) fail('Tidak menemukan "main" (entry worker) di config wrangler.');
const entry = path.resolve(cfgDir, mainFromCfg);
if (!fs.existsSync(entry)) fail('Entry worker tidak ditemukan: ' + entry);
const wsrc = path.dirname(entry); // worker/src

const migDirRaw = cfgObj
  ? (jD1 && jD1.migrations_dir ? String(jD1.migrations_dir) : null)
  : (stripQ(tomlGet('migrations_dir', 'd1_databases')) || stripQ(tomlGet('migrations_dir')));
let migrationsDir = migDirRaw ? path.resolve(cfgDir, migDirRaw) : path.join(cfgDir, 'migrations');
if (!fs.existsSync(migrationsDir)) fail('Folder migrasi tidak ditemukan: ' + migrationsDir);

const d1Binding = cfgObj
  ? (jD1 ? String(jD1.binding || '') : '')
  : (stripQ(tomlGet('binding', 'd1_databases')) || '');
const d1Name = cfgObj ? (jD1 ? (jD1.database_name || null) : null) : stripQ(tomlGet('database_name', 'd1_databases'));

let workerTsconfig = null;
for (const c of [path.join(wsrc, '..', 'tsconfig.json'), path.join(wsrc, 'tsconfig.json')]) {
  if (fs.existsSync(c)) { workerTsconfig = c; break; }
}

logk('config wrangler: ' + path.relative(ROOT, cfgPath) + (cfgIsJson ? ' (JSON)' : ' (TOML)'));
logk('entry worker  : ' + path.relative(ROOT, entry));
logk('folder src    : ' + path.relative(ROOT, wsrc));
logk('migrasi       : ' + path.relative(ROOT, migrationsDir) + ' (' + fs.readdirSync(migrationsDir).filter(f => f.endsWith('.sql')).length + ' berkas)');
logk('D1            : binding=' + d1Binding + ' db=' + d1Name);
logk('tsconfig worker: ' + (workerTsconfig ? path.relative(ROOT, workerTsconfig) : '-'));

// URL aplikasi untuk uji asap: R20_BASE > routes di config > default
let BASE = process.env.R20_BASE || '';
if (!BASE && cfgObj) {
  let pat = null;
  const routes = cfgObj.routes;
  if (typeof routes === 'string') pat = routes;
  else if (Array.isArray(routes) && routes.length) {
    const first = routes[0];
    if (typeof first === 'string') pat = first;
    else if (first && typeof first.pattern === 'string') pat = first.pattern;
  } else if (typeof cfgObj.route === 'string') pat = cfgObj.route;
  if (pat && !pat.startsWith('*.')) {
    const host = pat.split('/')[0];
    if (host.includes('.')) BASE = 'https://' + host;
  }
}
if (!BASE) BASE = 'https://focas.alfurqon.or.id';
logk('URL uji asap : ' + BASE + (process.env.R20_BASE ? ' (dari R20_BASE)' : ''));

// ---------------------------------------------------------------------------
// 2) BERKAS TARGET: rute unggah + shared/validation (dari jalur impor nyata)
// ---------------------------------------------------------------------------
log('[2] Mencari berkas target...');
let uploadPath = null;
for (const f of fs.readdirSync(wsrc).filter(f => f.endsWith('.ts')).sort()) {
  const p = path.join(wsrc, f);
  if (/\/api\/uploads\/reserve/.test(fs.readFileSync(p, 'utf8'))) { uploadPath = p; break; }
}
if (!uploadPath) fail('Tidak menemukan berkas worker yang menangani /api/uploads/reserve di ' + wsrc);
logk('rute unggah   : ' + path.relative(ROOT, uploadPath));

const upSrc0 = fs.readFileSync(uploadPath, 'utf8');
const vImport = upSrc0.match(/from\s+'([^']+validation)'/);
let validationPath = null;
if (vImport) {
  const cand = path.resolve(path.dirname(uploadPath), vImport[1] + '.ts');
  if (fs.existsSync(cand)) validationPath = cand;
}
if (!validationPath) {
  for (const c of [
    path.join(ROOT, 'shared', 'validation.ts'),
    path.join(cfgDir, 'shared', 'validation.ts'),
    path.join(wsrc, '..', '..', 'shared', 'validation.ts'),
  ]) if (fs.existsSync(c)) { validationPath = c; break; }
}
if (!validationPath) fail('Tidak menemukan shared/validation.ts (dari impor: ' + (vImport ? vImport[1] : '-') + ').');
logk('validation    : ' + path.relative(ROOT, validationPath));

let valSrc = fs.readFileSync(validationPath, 'utf8');
let upSrc = upSrc0;

// ---------------------------------------------------------------------------
// 3) CADANGAN + gerbang divergensi
// ---------------------------------------------------------------------------
const valBak = validationPath + '.r20bak';
const upBak = uploadPath + '.r20bak';
log('[3] Cadangan (.r20bak — cadangan pertama dipertahankan)...');
if (!fs.existsSync(valBak)) { fs.copyFileSync(validationPath, valBak); logk('cadangan baru: ' + path.relative(ROOT, valBak)); }
else logk('cadangan ada : ' + path.relative(ROOT, valBak) + (fs.readFileSync(valBak, 'utf8') === valSrc ? ' (identik dengan berkas kini — bersih)' : ' (BEDA dari berkas kini!)'));
if (!fs.existsSync(upBak)) { fs.copyFileSync(uploadPath, upBak); logk('cadangan baru: ' + path.relative(ROOT, upBak)); }
else logk('cadangan ada : ' + path.relative(ROOT, upBak) + (fs.readFileSync(upBak, 'utf8') === upSrc ? ' (identik dengan berkas kini — bersih)' : ' (BEDA dari berkas kini!)'));

// Apakah masing-masing berkas perlu dipatch?
const needVal = !(countOf(valSrc, 'AUDIO_MIME') >= 1 && /detectAudioMime/.test(valSrc));
const needUp = !(countOf(upSrc, 'function r20MimeOk') === 1 && /rmeta\.kind === 'audio'/.test(upSrc));
logk('perlu patch   : validation=' + (needVal ? 'YA' : 'tidak (sudah R20)') + ' , rute unggah=' + (needUp ? 'YA' : 'tidak (sudah R20)'));

if (needVal && fs.existsSync(valBak) && fs.readFileSync(valBak, 'utf8') !== valSrc)
  fail('shared/validation.ts berbeda dari cadangan .r20bak yang ada, tetapi belum terpatch R20 — kondisi tak dikenal. Jangan dilanjutkan.');
if (needUp && fs.existsSync(upBak) && fs.readFileSync(upBak, 'utf8') !== upSrc)
  fail('Berkas rute unggah berbeda dari cadangan .r20bak yang ada, tetapi belum terpatch R20 — kondisi tak dikenal. Jangan dilanjutkan.');

// ---------------------------------------------------------------------------
// 4) GERBANG JANGKAR — bentuk kode nyata (ASLI atau SUDAH-TERPATCH, bukan campuran)
// ---------------------------------------------------------------------------
log('[4] Gerbang jangkar (bentuk kode nyata)...');

// --- validation.ts ---
const amArr = valSrc.match(/ALLOWED_MIME[^\]=]*=\s*\[([^\]]*)\]/);
if (!amArr) fail('ALLOWED_MIME tidak ditemukan / bukan array literal di validation.ts.');
logk('ALLOWED_MIME  : array (' + amArr[1].split(',').length + ' entri gambar)');

{
  const dmStart = valSrc.search(/export\s+function\s+detectMime\b/);
  const dvStart = valSrc.search(/export\s+function\s+detectVideoMime\b/);
  if (dmStart < 0 || dvStart < 0 || dvStart <= dmStart || !/return\s+null/.test(valSrc.slice(dmStart, dvStart)))
    fail('Fungsi detectMime (deteksi gambar) tidak dikenali di validation.ts.');
}
logk('detectMime    : ada (deteksi gambar — TIDAK disentuh)');

const vmArr = valSrc.match(/export\s+const\s+VIDEO_MIME[^\]=]*=\s*\[([^\]]*)\]/);
if (!vmArr) fail('VIDEO_MIME (array literal) tidak ditemukan di validation.ts — bentuk kode tidak dikenal.');
logk('VIDEO_MIME    : array (' + vmArr[1].split(',').length + ' entri)');

if (!/MAX_VIDEO_BYTES/.test(valSrc)) fail('MAX_VIDEO_BYTES tidak ditemukan di validation.ts.');
logk('MAX_VIDEO_BYTES: ada');

{
  const oldChain = countOf(valSrc, 'return detectMime(b) ?? detectVideoMime(b);');
  const newChain = countOf(valSrc, '?? detectAudioMime(b)');
  if (oldChain === 1) logk('detectMediaMime: rantai asli (gambar ?? video) — siap diperluas');
  else if (newChain === 1) logk('detectMediaMime: sudah sadar-audio (idempoten)');
  else fail('Bentuk detectMediaMime tidak dikenali (rantai asli=' + oldChain + ', audio=' + newChain + ').');
}

// --- uploads.ts ---
if (!/import\s*\{[^}]*detectMediaMime[^}]*\}\s*from\s*'[^']*validation'/.test(upSrc) || !/import\s*\{[^}]*isAllowedVideoMime[^}]*\}\s*from\s*'[^']*validation'/.test(upSrc))
  fail('Impor validation di rute unggah tidak memuat detectMediaMime/isAllowedVideoMime — bentuk tidak dikenal.');
logk('impor validation: bentuk kini (detectMediaMime + isAllowedVideoMime) ✓');

{
  const a = countOf(upSrc, "const kind = b.kind === 'video' ? 'video' : 'photo';");
  const b = countOf(upSrc, "b.kind === 'audio' ? 'audio'");
  if (a === 1) logk('kind reserve  : bentuk asli (2-cabang)');
  else if (b === 1) logk('kind reserve  : sudah 3-cabang audio (idempoten)');
  else if (a + b === 0) fail('Baris kind di reserve tidak ditemukan.');
  else fail('Baris kind di reserve setengah terpatch (asli=' + a + ', audio=' + b + ').');
}
{
  const a = countOf(upSrc, "const max = kind === 'video' ? MAX_VIDEO_BYTES : MAX_PHOTO_BYTES;");
  const b = countOf(upSrc, "kind === 'audio' ? MAX_AUDIO_BYTES");
  if (a === 1) logk('maks ukuran   : bentuk asli (video/foto)');
  else if (b === 1) logk('maks ukuran   : sudah sadar-audio (idempoten)');
  else fail('Baris maks ukuran di reserve tidak dikenali (asli=' + a + ', audio=' + b + ').');
}
{
  const a = countOf(upSrc, "const mimeOk = kind === 'video' ? isAllowedVideoMime(mime) : isAllowedMime(mime);");
  const b = countOf(upSrc, "kind === 'audio' ? isAllowedAudioMime(mime)");
  if (a === 1) logk('mimeOk reserve: bentuk asli');
  else if (b === 1) logk('mimeOk reserve: sudah sadar-audio (idempoten)');
  else fail('Baris mimeOk di reserve tidak dikenali (asli=' + a + ', audio=' + b + ').');
}
{
  const a = countOf(upSrc, "const kind = rmeta.kind === 'video' ? 'video' : 'photo';");
  const b = countOf(upSrc, "rmeta.kind === 'audio' ? 'audio'");
  if (a === 1) logk('kind rmeta    : bentuk asli');
  else if (b === 1) logk('kind rmeta    : sudah 3-cabang audio (idempoten)');
  else fail('Baris kind rmeta tidak dikenali (asli=' + a + ', audio=' + b + ').');
}
{
  const a = countOf(upSrc, "const kindOk = kind === 'video' ? isAllowedVideoMime(detected) : isAllowedMime(detected);");
  const b = countOf(upSrc, "kind === 'audio' ? r20AudioDetOk(detected)");
  if (a === 3) logk('kindOk        : x3 bentuk asli (3 jalur unggah)');
  else if (b === 3) logk('kindOk        : x3 sudah sadar-audio (idempoten)');
  else fail('kindOk harus tepat 3 (asli=' + a + ', audio=' + b + ').');
}
{
  const a = countOf(upSrc, '!kindOk || detected !== declared');
  const b = countOf(upSrc, '!kindOk || !r20MimeOk(detected, declared)');
  if (a === 3) logk('pembanding mime: x3 bentuk asli');
  else if (b === 3) logk('pembanding mime: x3 sudah r20MimeOk (idempoten)');
  else fail('Pembandingan mime harus tepat 3 (asli=' + a + ', r20MimeOk=' + b + ').');
}
{
  const a = countOf(upSrc, "rsv.photo_id, meta.kind === 'video' ? 'video' : 'photo', meta.filename");
  const b = countOf(upSrc, "rsv.photo_id, meta.kind === 'video' ? 'video' : meta.kind === 'audio' ? 'audio' : 'photo', meta.filename");
  if (a === 1) logk('kind finalize : bentuk asli');
  else if (b === 1) logk('kind finalize : sudah 3-cabang audio (idempoten)');
  else fail('Ekspresi kind di INSERT finalize tidak dikenali (asli=' + a + ', audio=' + b + ').');
}
{
  const a = countOf(upSrc, "audit(c.env, a.id, meta.kind === 'video' ? 'video_upload' : 'photo_upload')");
  const b = countOf(upSrc, "meta.kind === 'audio' ? 'audio_upload' : 'photo_upload'");
  if (a === 1) logk('label audit   : bentuk asli');
  else if (b === 1) logk('label audit   : sudah sadar-audio (idempoten)');
  else fail('Ekspresi label audit tidak dikenali (asli=' + a + ', audio=' + b + ').');
}

// ---------------------------------------------------------------------------
// 5) GERBANG SKEMA LIVE (D1) — photos.kind wajib; scan CHECK kind/mime/audit
// ---------------------------------------------------------------------------
let auditFallback = false;
const TOKEN = fs.existsSync(TOKEN_FILE) ? fs.readFileSync(TOKEN_FILE, 'utf8').trim() : (process.env.CLOUDFLARE_API_TOKEN || '');
function wranglerEnv() { return TOKEN ? { CLOUDFLARE_API_TOKEN: TOKEN } : {}; }

function analyzeDdl(tables) {
  const photos = tables.find(t => (t.name || '').toLowerCase() === 'photos');
  if (!photos || !photos.sql) fail('Tabel photos tidak terbaca dari skema D1.');
  logk('photos DDL terbaca (' + String(photos.sql).length + ' karakter)');
  const flat = String(photos.sql).replace(/\n/g, ' ');
  const hasKindCol = /(^|[,(\s])kind(\s|,)/.test(flat);
  if (!hasKindCol) fail('Kolom photos.kind TIDAK ADA di skema live — tidak cocok dengan asumsi R20 (data.ts membaca kind). Kirim laporan ini.');
  const kindCheck = flat.match(/CHECK\s*\([^)]*kind[^)]*\)/i);
  if (kindCheck && !/audio/i.test(kindCheck[0]))
    fail('Tabel photos punya CHECK pada kolom kind: ' + kindCheck[0].trim() + '\n  SQLite tidak bisa menghapus CHECK tanpa membangun ulang tabel — butuh keputusan manual.');
  const mimeCheck = flat.match(/CHECK\s*\([^)]*mime[^)]*\)/i);
  if (mimeCheck && !/audio/i.test(mimeCheck[0]))
    fail('Tabel photos punya CHECK pada kolom mime: ' + mimeCheck[0].trim() + '\n  Butuh keputusan manual. Kirim laporan ini.');
  logk('photos: kolom kind ada, tanpa CHECK pembatas kind/mime -> aman untuk audio');
  for (const t of tables) {
    const sql = String(t.sql || '');
    const m = sql.match(/CHECK\s*\([^)]*(?:photo_upload|video_upload)[^)]*\)/i);
    if (m && !/audio_upload/i.test(m[0])) {
      auditFallback = true;
      logk('PERHATIAN: tabel ' + t.name + ' punya CHECK whitelist aksi: ' + m[0].trim().slice(0, 90));
      logk('  -> label audit TIDAK diubah (audio dicatat sebagai photo_upload);');
      logk('     unggahan audio tetap jalan normal, hanya label log yang tidak spesifik.');
    }
  }
}

if (!SKIP_REMOTE) {
  log('[5] Gerbang skema live (D1 remote)...');
  if (!d1Name) fail('Nama database D1 tidak ketemu di config (butuh untuk cek skema live).');
  let tables = null;
  if (DDL_FILE) {
    logk('(uji) DDL dibaca dari ' + DDL_FILE);
    const rawDdl = fs.readFileSync(DDL_FILE, 'utf8');
    let rows = null;
    try {
      const j = JSON.parse(rawDdl);
      if (Array.isArray(j) && j.length && Array.isArray(j[0] && j[0].results)) rows = j[0].results; // bentuk wrangler [{results:[...]}]
      else if (Array.isArray(j)) rows = j;                                                       // array polos [{name, sql}]
      else if (j && Array.isArray(j.results)) rows = j.results;                                  // {results:[...]}
    } catch { rows = null; }
    tables = Array.isArray(rows) && rows.length ? rows : [{ name: 'photos', sql: rawDdl }];
  } else {
    let raw = '';
    try {
      raw = execSync('npx wrangler d1 execute ' + d1Name + ' --remote --json --command "SELECT name, sql FROM sqlite_master WHERE type=\'table\'"', {
        cwd: cfgDir, timeout: 180000, shell: '/bin/bash', env: { ...process.env, ...wranglerEnv() },
        stdio: ['ignore', 'pipe', 'pipe'],
      }).toString();
    } catch (e) {
      fail('Tidak bisa membaca skema live D1: ' + ((e && e.stderr && e.stderr.toString().slice(0, 400)) || e.message));
    }
    try {
      const j = JSON.parse(raw);
      const rows = Array.isArray(j) ? (j[0] && j[0].results) : j.results;
      tables = rows && Array.isArray(rows) ? rows : null;
    } catch { tables = null; }
    if (!tables) {
      const m = raw.match(/CREATE TABLE[^"\\]*/i);
      tables = m ? [{ name: 'photos', sql: m[0] }] : null;
    }
  }
  if (!tables) fail('Skema D1 tidak terbaca. Kirim laporan ini.');
  analyzeDdl(tables);
} else {
  log('[5] R20_SKIP_REMOTE=1 -> gerbang skema live dilewati.');
}

// ---------------------------------------------------------------------------
// 6) PATCH shared/validation.ts (additif + idempoten, di memori dulu)
// ---------------------------------------------------------------------------
log('[6] Patch ' + path.relative(ROOT, validationPath) + '...');
if (!needVal) logk('sudah terpatch R20 — tidak ada perubahan');
else {
  // 6a. AUDIO_MIME + MAX_AUDIO_BYTES + detectAudioMime + isAllowedAudioMime (setelah VIDEO_MIME)
  {
    const anchor = valSrc.match(/export const VIDEO_MIME[^\n]*\n/);
    if (!anchor) fail('Baris VIDEO_MIME tidak bisa diancori.');
    const ins = anchor[0] +
      "export const AUDIO_MIME = ['audio/webm', 'audio/mp4', 'audio/wav', 'audio/mpeg'] as const; // R20: audio\n" +
      'export const MAX_AUDIO_BYTES = 50_000_000; // R20: audio — harus sama dengan cap klien (audiostudio)\n' +
      '/** Deteksi AUDIO: WAV (RIFF/WAVE) & MP3 (ID3v2 / frame-sync). Audio dalam kontainer\n' +
      ' *  WebM/MP4 tidak bisa dibedakan dari video lewat magic bytes — keluarga kontainer\n' +
      ' *  ditangani r20MimeOk di rute unggah. */\n' +
      'export function detectAudioMime(b: Uint8Array): string | null {\n' +
      "  if (b.length >= 12 && b[0] === 0x52 && b[1] === 0x49 && b[2] === 0x46 && b[3] === 0x46 &&\n" +
      "      b[8] === 0x57 && b[9] === 0x41 && b[10] === 0x56 && b[11] === 0x45) return 'audio/wav';\n" +
      "  if (b.length >= 3 && b[0] === 0x49 && b[1] === 0x44 && b[2] === 0x33) return 'audio/mpeg';\n" +
      "  if (b.length >= 2 && b[0] === 0xff && (b[1] & 0xe0) === 0xe0 && (b[1] & 0x06) !== 0) return 'audio/mpeg';\n" +
      '  return null;\n' +
      '}\n' +
      'export const isAllowedAudioMime = (m: unknown): m is (typeof AUDIO_MIME)[number] =>\n' +
      "  typeof m === 'string' && (AUDIO_MIME as readonly string[]).includes(m.split(';')[0]);\n";
    valSrc = valSrc.replace(anchor[0], ins);
    logk('+AUDIO_MIME (4 mime) +MAX_AUDIO_BYTES (50 MB) +detectAudioMime +isAllowedAudioMime');
  }
  // 6b. detectMediaMime += ?? detectAudioMime
  {
    const oldChain = 'return detectMime(b) ?? detectVideoMime(b);';
    const newChain = 'return detectMime(b) ?? detectVideoMime(b) ?? detectAudioMime(b); // R20: audio';
    if (countOf(valSrc, oldChain) === 1) { valSrc = valSrc.split(oldChain).join(newChain); logk('detectMediaMime += ?? detectAudioMime'); }
    else if (countOf(valSrc, '?? detectAudioMime(b)') === 1) logk('rantai detectMediaMime sudah audio (lewati)');
    else fail('Rantai detectMediaMime berubah di tengah proses — berhenti.');
  }
}

// ---------------------------------------------------------------------------
// 7) PATCH berkas rute unggah (additif + idempoten, di memori dulu)
// ---------------------------------------------------------------------------
log('[7] Patch ' + path.relative(ROOT, uploadPath) + '...');
if (!needUp) logk('sudah terpatch R20 — tidak ada perubahan');
else {
  // 7a. impor +isAllowedAudioMime +MAX_AUDIO_BYTES
  {
    const im = upSrc.match(/import\s*\{([^}]*)\}\s*from\s+'([^']*validation)';/);
    if (!im) fail('Impor validation di rute unggah tidak ditemukan.');
    const names = im[1].split(',').map(s => s.trim()).filter(Boolean);
    let added = [];
    if (!names.includes('isAllowedAudioMime')) { names.push('isAllowedAudioMime'); added.push('isAllowedAudioMime'); }
    if (!names.includes('MAX_AUDIO_BYTES')) { names.push('MAX_AUDIO_BYTES'); added.push('MAX_AUDIO_BYTES'); }
    if (added.length) {
      upSrc = upSrc.replace(im[0], "import { " + names.join(', ') + " } from '" + im[2] + "';");
      logk('impor += ' + added.join(', '));
    } else logk('impor sudah lengkap (lewati)');
  }

  // 7b. pembantu keluarga kontainer + deteksi audio — sebelum RESERVATION_TTL
  if (countOf(upSrc, 'function r20MimeOk') === 0) {
    const anchorLit = 'const RESERVATION_TTL = ';
    const at = upSrc.indexOf(anchorLit);
    if (at < 0) fail('Baris RESERVATION_TTL tidak ditemukan untuk penyisipan pembantu.');
    const helper =
      '// R20: audio — audio/webm & audio/mp4 hidup di kontainer yang sama dengan video\n' +
      '// (magic bytes tidak bisa membedakan treknya), jadi deteksi kontainer diterima untuk\n' +
      '// deklarasi audio; WAV/MP3 punya tanda tangan unik (deteksi persis).\n' +
      'function r20MimeOk(detected: string | null, declared: string): boolean {\n' +
      '  if (detected === declared) return true;\n' +
      "  return (detected === 'video/webm' && declared === 'audio/webm')\n" +
      "    || (detected === 'video/mp4' && declared === 'audio/mp4');\n" +
      '}\n' +
      'function r20AudioDetOk(detected: string | null): boolean {\n' +
      "  return isAllowedAudioMime(detected) || detected === 'video/webm' || detected === 'video/mp4';\n" +
      '}\n\n';
    upSrc = upSrc.slice(0, at) + helper + upSrc.slice(at);
    logk('+pembantu r20MimeOk + r20AudioDetOk');
  } else logk('pembantu r20MimeOk sudah ada (lewati)');

  // 7c-7i. penggantian literal (hitung dulu, gagal jujur bila tak cocok)
  function sub(name, oldLit, newLit, expected) {
    const a = countOf(upSrc, oldLit);
    const b = countOf(upSrc, newLit);
    if (a === expected) { upSrc = upSrc.split(oldLit).join(newLit); logk(name + ': diterapkan'); return; }
    if (b === expected) { logk(name + ': sudah terpatch (lewati)'); return; }
    fail(name + ': pola tidak dikenali (asli=' + a + ', baru=' + b + ', harap=' + expected + ').');
  }
  sub('kind reserve 3-cabang',
    "const kind = b.kind === 'video' ? 'video' : 'photo';",
    "const kind = b.kind === 'video' ? 'video' : b.kind === 'audio' ? 'audio' : 'photo'; // R20: audio",
    1);
  sub('maks ukuran reserve 3-cabang',
    "const max = kind === 'video' ? MAX_VIDEO_BYTES : MAX_PHOTO_BYTES;",
    "const max = kind === 'video' ? MAX_VIDEO_BYTES : kind === 'audio' ? MAX_AUDIO_BYTES : MAX_PHOTO_BYTES; // R20: audio",
    1);
  sub('mimeOk reserve 3-cabang',
    "const mimeOk = kind === 'video' ? isAllowedVideoMime(mime) : isAllowedMime(mime);",
    "const mimeOk = kind === 'video' ? isAllowedVideoMime(mime) : kind === 'audio' ? isAllowedAudioMime(mime) : isAllowedMime(mime); // R20: audio",
    1);
  sub('kind rmeta 3-cabang',
    "const kind = rmeta.kind === 'video' ? 'video' : 'photo';",
    "const kind = rmeta.kind === 'video' ? 'video' : rmeta.kind === 'audio' ? 'audio' : 'photo'; // R20: audio",
    1);
  sub('kindOk x3 sadar-audio',
    "const kindOk = kind === 'video' ? isAllowedVideoMime(detected) : isAllowedMime(detected);",
    "const kindOk = kind === 'video' ? isAllowedVideoMime(detected) : kind === 'audio' ? r20AudioDetOk(detected) : isAllowedMime(detected); // R20: audio",
    3);
  sub('pembanding mime x3 -> r20MimeOk',
    '!kindOk || detected !== declared',
    '!kindOk || !r20MimeOk(detected, declared)',
    3);
  sub('kind INSERT finalize 3-cabang',
    "rsv.photo_id, meta.kind === 'video' ? 'video' : 'photo', meta.filename",
    "rsv.photo_id, meta.kind === 'video' ? 'video' : meta.kind === 'audio' ? 'audio' : 'photo', meta.filename",
    1);
  if (auditFallback) {
    logk('label audit   : TIDAK diubah (tabel audit punya CHECK whitelist tanpa audio_upload) — audio dicatat photo_upload');
  } else {
    sub('label audit audio_upload',
      "audit(c.env, a.id, meta.kind === 'video' ? 'video_upload' : 'photo_upload')",
      "audit(c.env, a.id, meta.kind === 'video' ? 'video_upload' : meta.kind === 'audio' ? 'audio_upload' : 'photo_upload')",
      1);
  }
}

// Tulis hasil patch (hanya bila ada perubahan)
const valChanged = valSrc !== fs.readFileSync(validationPath, 'utf8');
const upChanged = upSrc !== fs.readFileSync(uploadPath, 'utf8');
if (valChanged) fs.writeFileSync(validationPath, valSrc, 'utf8');
if (upChanged) fs.writeFileSync(uploadPath, upSrc, 'utf8');
logk('ditulis      : ' + (valChanged ? path.relative(ROOT, validationPath) + ' ' : '') + (upChanged ? path.relative(ROOT, uploadPath) : '') + (valChanged || upChanged ? '' : '(tidak ada)'));

// ---------------------------------------------------------------------------
// 8) VERIFIKASI BACA-ULANG
// ---------------------------------------------------------------------------
log('[8] Verifikasi baca-ulang...');
const valCheck = fs.readFileSync(validationPath, 'utf8');
const upCheck = fs.readFileSync(uploadPath, 'utf8');
const checks = [
  ['AUDIO_MIME (4 mime audio)', /AUDIO_MIME[^\]]*'audio\/webm', 'audio\/mp4', 'audio\/wav', 'audio\/mpeg'/.test(valCheck) && countOf(valCheck, 'AUDIO_MIME') === 3],
  ['MAX_AUDIO_BYTES 50 MB (tepat sekali)', countOf(valCheck, 'MAX_AUDIO_BYTES = 50_000_000') === 1],
  ['detectAudioMime: wav + mp3 (ID3 & frame-sync)', /return 'audio\/wav'/.test(valCheck) && countOf(valCheck, "return 'audio/mpeg'") === 2],
  ['isAllowedAudioMime terdefinisi', /export const isAllowedAudioMime/.test(valCheck)],
  ['detectMediaMime += audio', /detectMime\(b\) \?\? detectVideoMime\(b\) \?\? detectAudioMime\(b\)/.test(valCheck)],
  ['REGRESI: detectMime gambar utuh (jpeg/png/webp)', /b\[1\] === 0xd8/.test(valCheck) && /image\/webp/.test(valCheck)],
  ['REGRESI: ALLOWED_MIME tetap 3 gambar (tanpa audio)', countOf(valCheck, "'image/jpeg', 'image/png', 'image/webp'") === 1 && !/ALLOWED_MIME[^\]]*audio/.test(valCheck)],
  ['impor isAllowedAudioMime + MAX_AUDIO_BYTES', /import \{[^}]*isAllowedAudioMime[^}]*MAX_AUDIO_BYTES[^}]*\} from '[^']*validation'/.test(upCheck)],
  ['r20MimeOk terdefinisi sekali + terpakai >= 3', countOf(upCheck, 'function r20MimeOk') === 1 && countOf(upCheck, '!r20MimeOk(detected, declared)') === 3],
  ['r20AudioDetOk terpakai x3', countOf(upCheck, 'r20AudioDetOk(detected)') === 3],
  ['kindOk baru x3 (video/foto asli tetap)', countOf(upCheck, "kind === 'audio' ? r20AudioDetOk(detected)") === 3 && countOf(upCheck, 'isAllowedVideoMime(detected)') === 3],
  ['tidak ada pembandingan mime lama tersisa', countOf(upCheck, '!kindOk || detected !== declared') === 0],
  ['kind reserve 3-cabang', countOf(upCheck, "b.kind === 'audio' ? 'audio'") === 1],
  ['kind rmeta 3-cabang', countOf(upCheck, "rmeta.kind === 'audio' ? 'audio'") === 1],
  ['kind INSERT finalize 3-cabang', countOf(upCheck, "rsv.photo_id, meta.kind === 'video' ? 'video' : meta.kind === 'audio' ? 'audio' : 'photo', meta.filename") === 1],
  ['label audit (audio_upload / fallback jujur)', auditFallback
    ? countOf(upCheck, "audit(c.env, a.id, meta.kind === 'video' ? 'video_upload' : 'photo_upload')") === 1
    : countOf(upCheck, "meta.kind === 'audio' ? 'audio_upload' : 'photo_upload'") === 1],
];
let allOk = true;
for (const [n, ok] of checks) { logk((ok ? 'OK   ' : 'GAGAL ') + n); if (!ok) allOk = false; }
if (!allOk) {
  if (valChanged) fs.copyFileSync(valBak, validationPath);
  if (upChanged) fs.copyFileSync(upBak, uploadPath);
  fail('Verifikasi baca-ulang gagal -> berkas yang diubah dipulihkan ke asli.');
}

// ---------------------------------------------------------------------------
// 9) UJI KERAS (tsc worker + build klien)
// ---------------------------------------------------------------------------
log('[9] Uji keras (tsc worker' + (SKIP_BUILD ? '' : ' + build klien') + ')...');
let postOk = true;
if (workerTsconfig) postOk = tryRun('npx tsc --noEmit -p "' + path.relative(ROOT, workerTsconfig) + '"', { cwd: ROOT }) && postOk;
else logk('(tsconfig worker tidak ditemukan — tsc worker dilewati)');
if (!SKIP_BUILD) postOk = tryRun('npm run build', { cwd: ROOT, timeout: 600000 }) && postOk;
else logk('R20_SKIP_BUILD=1 -> build klien dilewati');
if (!postOk) {
  if (valChanged) fs.copyFileSync(valBak, validationPath);
  if (upChanged) fs.copyFileSync(upBak, uploadPath);
  line();
  log('Uji setelah patch GAGAL -> berkas yang diubah dipulihkan ke asli (tidak ada yang berubah).');
  log('Kirim scripts/r20/r20-report.txt + pesan errornya.');
  finish(2);
}
logk('semua uji lolos');

// ---------------------------------------------------------------------------
// 10) DEPLOY + UJI ASAP
// ---------------------------------------------------------------------------
function wrangler(args) {
  if (TOKEN) run('npx wrangler ' + args, { cwd: cfgDir, env: { CLOUDFLARE_API_TOKEN: TOKEN } });
  else run('npx wrangler ' + args, { cwd: cfgDir });
}
if (!SKIP_REMOTE) {
  log('[10] Deploy worker...');
  try { wrangler('deploy'); }
  catch (e) {
    if (valChanged) fs.copyFileSync(valBak, validationPath);
    if (upChanged) fs.copyFileSync(upBak, uploadPath);
    log('Deploy GAGAL: ' + (e && e.message));
    log('Berkas yang diubah dipulihkan ke asli. Worker lama masih aktif.');
    finish(4);
  }
  log('[11] Uji asap...');
  const smoke = async (name, url, check) => {
    try {
      const r = await fetch(url, { redirect: 'manual' });
      const body = r.status === 401 || r.status === 404 || r.status === 405 ? '' : await r.text();
      const ok = check(r.status, body);
      logk((ok ? 'OK   ' : 'GAGAL ') + name + ' -> ' + r.status);
      return ok;
    } catch (e) {
      logk('GAGAL ' + name + ' -> ' + (e && e.message));
      return false;
    }
  };
  const ok1 = await smoke('aplikasi utama hidup', BASE + '/', (st) => st === 200);
  const ok2 = await smoke('R17 share ping tetap 200', BASE + '/api/share/ping', (st, b) => st === 200 && /r17/i.test(b));
  let ok3 = true;
  try {
    const r = await fetch(BASE + '/api/uploads/reserve', { method: 'POST', headers: { 'content-type': 'application/json' }, body: '{}' });
    ok3 = r.status === 401;
    logk((ok3 ? 'OK   ' : 'GAGAL ') + 'endpoint unggah menjawab (tanpa login -> 401) -> ' + r.status);
  } catch (e) { ok3 = false; logk('GAGAL endpoint unggah -> ' + e.message); }
  if (!(ok1 && ok2 && ok3)) {
    line();
    log('Ada uji asap yang gagal (mungkin R20_BASE belum sesuai?) — lihat r20-report.txt.');
    log('Rollback tersedia di bawah bila ingin membatalkan.');
  }
} else {
  log('[10-11] R20_SKIP_REMOTE=1 -> deploy & uji asap dilewati.');
}

// ---------------------------------------------------------------------------
// 11) RINGKASAN + ROLLBACK
// ---------------------------------------------------------------------------
line();
log('SELESAI. Worker kini menerima media audio (webm/mp4/wav/mpeg, maks 50 MB).');
log('  Foto & video: perilaku TIDAK berubah (cabang asli tetap, patch hanya additif).');
log('  Lanjutkan / ulangi blok klien R20 (audiostudio, AudioRecorder, galeri, dst.).');
line();
log('ROLLBACK (jalankan bila ingin membatalkan patch worker R20):');
for (const c of [
  'cp ' + valBak + ' ' + validationPath,
  'cp ' + upBak + ' ' + uploadPath,
  'cd ' + ROOT + ' && npm run build',
  'cd ' + cfgDir + ' && npx wrangler deploy',
]) log('  ' + c);
line();
log('CATATAN JUJUR:');
log('  - Audio <= 25 MB lewat jalur buffer; 25-50 MB lewat jalur streaming (keduanya');
log('    sudah tervalidasi keluarga kontainer webm/mp4 + tanda tangan WAV/MP3).');
log('  - Rekam (maks 10 mnt, +-10 MB) dan ekstrak WAV (maks 5 mnt, +-19 MB) selalu aman.');
if (auditFallback) log('  - Label audit: audio tercatat "photo_upload" (tabel audit punya CHECK whitelist).');
log('  - Album berbagi (R17) tetap hanya menampilkan foto/video — audio tidak bisa');
log('    dimasukkan ke album (sisi klien sudah menyaringnya).');
log('  - Thumbnail: audio tidak mengunggah thumbnail (jaminan detectMime gambar tetap).');
finish(0);
