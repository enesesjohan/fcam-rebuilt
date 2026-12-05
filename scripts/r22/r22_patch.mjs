#!/usr/bin/env node
// ============================================================================
// R22 PATCHER — Folder galeri (sisi worker)
//   [0] Tata letak + gerbang hash side file (folders-r22.ts, r22-folders-create.sql)
//   [1] Gerbang pra-state 3 berkas worker (anchor baris utuh, ala R21 share.ts):
//         worker/src/index.ts : daftarkan folderRoutes
//         worker/src/sync.ts  : feed /api/photos/changes mengirim folderId
//         worker/src/data.ts  : GET /api/photos & /api/photos/:id mengirim folderId
//       plus worker/src/folders.ts (berkas BARU dari side file; hash gate).
//   [2] D1 (npx wrangler d1 execute --remote, idempoten, urutan PENTING):
//         tabel folders -> kolom photos.folder_id -> indeks idx_photos_folder
//       lalu verifikasi baca-ulang sqlite_master. Migrasi DULU patch berkas:
//       kode R22 tanpa kolom folder_id akan merusak sinkronisasi foto,
//       maka kegagalan D1 = berhenti sebelum menulis satu byte pun.
//   [3] Patch berkas (hitung & verifikasi SEMUA dulu, tulis belakangan,
//       cadangan .r22bak keep-first, rollback bila verify_write gagal)
//   [4] npm run build (gagal -> rollback berkas run ini)
//   [5] npx wrangler deploy (gagal -> berkas TETAP R22, jalankan ulang)
//   [6] Uji asap: GET /, ping r17.3, POST reserve 401/403,
//       GET /api/folders & POST /api/folders/move-photos WAJIB 401/403
//       (bukti rute folder hidup + terlindungi)
//   [7] Verdict + laporan scripts/r22/r22-patch-report.txt
//
// Env:
//   R22_BASE         URL aplikasi (default https://focas.alfurqon.or.id)
//   R22_SKIP_BUILD=1 / R22_SKIP_DEPLOY=1 / R22_SKIP_ASAP=1
// Idempoten: berkas/D1 yang sudah R22 dilewati; aman dijalankan ulang.
// ============================================================================
import fs from 'node:fs';
import path from 'node:path';
import crypto from 'node:crypto';
import { spawnSync } from 'node:child_process';
import { fileURLToPath } from 'node:url';

const HERE = path.dirname(fileURLToPath(import.meta.url));   // scripts/r22
const ROOT = path.resolve(HERE, '..', '..');                 // akar proyek
const SKIP_BUILD = process.env.R22_SKIP_BUILD === '1';
const SKIP_DEPLOY = process.env.R22_SKIP_DEPLOY === '1';
const SKIP_ASAP = process.env.R22_SKIP_ASAP === '1';

// ---- hash jangkar side file ---------------------------------------------------
const H = {
  folders: 'fa1c3a3114a2fd3669ac30714389e6efbc14c5b304d765b3fa10766b96502c77',     // diisi gen-blok1.py
  sqlCreate: 'b63a38ce890e6cf87f5fa2f75e910d631ad072d0da6b03e064c6008a50d4ee07',       // diisi gen-blok1.py
};

// ---- jangkar baris utuh (pra -> pasca) ----------------------------------------
const L = (s) => s + '\n';
const SP14 = ' '.repeat(14);
const SP8 = ' '.repeat(8);
const SP6 = ' '.repeat(6);

const ANCH = {
  // index.ts
  impData: { pre: 1, post: 1, a: "import { dataRoutes } from './data';" },
  impFolders: { pre: 0, post: 1, a: "import { folderRoutes } from './folders'; // R22: folder galeri" },
  routesOld: { pre: 1, post: 0, a: 'const routes: Route[] = [...authRoutes, ...adminRoutes, ...adminSystemRoutes, ...brandingRoutes, ...shutterRoutes, ...syncRoutes, ...dataRoutes, ...uploadRoutes];' },
  routesNew: { pre: 0, post: 1, a: 'const routes: Route[] = [...authRoutes, ...adminRoutes, ...adminSystemRoutes, ...brandingRoutes, ...shutterRoutes, ...syncRoutes, ...dataRoutes, ...folderRoutes, ...uploadRoutes]; // R22' },
  // sync.ts (jangkar = ground truth VPS e448a331, diambil via DIAG-R22A; bukan rekonstruksi)
  rowOld: { pre: 1, post: 0, a: 'interface Row { id: string; seq: number; filename: string | null; child_name: string; class_name: string; activity_name: string; note: string; captured_at: number; saved_at: number; mime: string; size_bytes: number; version: number; device_id: string; device_label: string; kind: string }' },
  rowNew: { pre: 0, post: 1, a: 'interface Row { id: string; seq: number; filename: string | null; child_name: string; class_name: string; activity_name: string; note: string; captured_at: number; saved_at: number; mime: string; size_bytes: number; version: number; device_id: string; device_label: string; kind: string; folder_id: string | null } // R22' },
  selOld: { pre: 1, post: 0, a: SP14 + 'p.size_bytes AS size_bytes, p.version AS version, p.device_id AS device_id, p.device_label AS device_label, p.kind AS kind' },
  selNew: { pre: 0, post: 1, a: SP14 + 'p.size_bytes AS size_bytes, p.version AS version, p.device_id AS device_id, p.device_label AS device_label, p.kind AS kind, p.folder_id AS folder_id' },
  mapOld: { pre: 1, post: 0, a: SP8 + ": { id: r.id, seq: r.seq, deleted: false, photo: { filename: r.filename, childName: r.child_name, className: r.class_name, activityName: r.activity_name, note: r.note, capturedAt: r.captured_at, savedAt: r.saved_at, mime: r.mime, size: r.size_bytes, version: r.version, deviceId: r.device_id, deviceLabel: r.device_label, kind: r.kind } })," },
  mapNew: { pre: 0, post: 1, a: SP8 + ": { id: r.id, seq: r.seq, deleted: false, photo: { filename: r.filename, childName: r.child_name, className: r.class_name, activityName: r.activity_name, note: r.note, capturedAt: r.captured_at, savedAt: r.saved_at, mime: r.mime, size: r.size_bytes, version: r.version, deviceId: r.device_id, deviceLabel: r.device_label, kind: r.kind, folderId: r.folder_id } }), // R22" },
  // data.ts
  listOld: { pre: 1, post: 0, a: SP6 + "'SELECT id,kind,filename,child_name AS childName,class_name AS className,activity_name AS activityName,note,captured_at AS capturedAt,mime,size_bytes AS size,version,device_id AS deviceId,device_label AS deviceLabel FROM photos WHERE account_id=?1 ORDER BY captured_at DESC LIMIT ?2 OFFSET ?3'," },
  listNew: { pre: 0, post: 1, a: SP6 + "'SELECT id,kind,filename,child_name AS childName,class_name AS className,activity_name AS activityName,note,captured_at AS capturedAt,mime,size_bytes AS size,version,folder_id AS folderId,device_id AS deviceId,device_label AS deviceLabel FROM photos WHERE account_id=?1 ORDER BY captured_at DESC LIMIT ?2 OFFSET ?3'," },
  oneOld: { pre: 1, post: 0, a: SP6 + "'SELECT id,kind,filename,child_name AS childName,class_name AS className,activity_name AS activityName,note,captured_at AS capturedAt,mime,size_bytes AS size,version,device_id AS deviceId,device_label AS deviceLabel FROM photos WHERE account_id=?1 AND id=?2'," },
  oneNew: { pre: 0, post: 1, a: SP6 + "'SELECT id,kind,filename,child_name AS childName,class_name AS className,activity_name AS activityName,note,captured_at AS capturedAt,mime,size_bytes AS size,version,folder_id AS folderId,device_id AS deviceId,device_label AS deviceLabel FROM photos WHERE account_id=?1 AND id=?2'," },
};

// berkas -> daftar jangkar yang diperiksa + swap (sisipan duluan)
const FILES = {
  index: {
    rel: 'worker/src/index.ts',
    anchors: ['impData', 'impFolders', 'routesOld', 'routesNew'],
    swaps: [
      { name: 'impor folderRoutes', from: L(ANCH.impData.a), to: L(ANCH.impData.a) + L(ANCH.impFolders.a), n: 1 },
      { name: 'daftar routes', from: L(ANCH.routesOld.a), to: L(ANCH.routesNew.a), n: 1 },
    ],
  },
  sync: {
    rel: 'worker/src/sync.ts',
    anchors: ['rowOld', 'rowNew', 'selOld', 'selNew', 'mapOld', 'mapNew'],
    swaps: [
      { name: 'SELECT + folder_id', from: L(ANCH.selOld.a), to: L(ANCH.selNew.a), n: 1 },
      { name: 'tipe Row + folder_id', from: L(ANCH.rowOld.a), to: L(ANCH.rowNew.a), n: 1 },
      { name: 'peta foto + folderId', from: L(ANCH.mapOld.a), to: L(ANCH.mapNew.a), n: 1 },
    ],
  },
  data: {
    rel: 'worker/src/data.ts',
    anchors: ['listOld', 'listNew', 'oneOld', 'oneNew'],
    swaps: [
      { name: 'SELECT daftar + folderId', from: L(ANCH.listOld.a), to: L(ANCH.listNew.a), n: 1 },
      { name: 'SELECT detail + folderId', from: L(ANCH.oneOld.a), to: L(ANCH.oneNew.a), n: 1 },
    ],
  },
};

// ---- util ----------------------------------------------------------------------
const report = [];
function log(s) { console.log(s); report.push(s); }
function logk(s) { console.log('  ' + s); report.push('  ' + s); }
function line() { log('='.repeat(72)); }
function sha(p) {
  return fs.existsSync(p) ? crypto.createHash('sha256').update(fs.readFileSync(p)).digest('hex') : '';
}
function count(s, needle) {
  let n = 0, i = 0;
  for (;;) { const j = s.indexOf(needle, i); if (j < 0) return n; n++; i = j + needle.length; }
}
const RP = (p) => path.relative(ROOT, p);
function finish(code) {
  const out = path.join(HERE, 'r22-patch-report.txt');
  fs.writeFileSync(out, report.join('\n') + '\n' + 'exit=' + code + '\n', 'utf8');
  console.log('Laporan: ' + out);
}
function fail(msg) {
  log('GAGAL jujur: ' + msg);
  finish(1);
  process.exit(1);
}
function run(cmd, args, extra) {
  return spawnSync(cmd, args, Object.assign({ cwd: ROOT, encoding: 'utf8', timeout: 900000, stdio: ['ignore', 'pipe', 'pipe'] }, extra || {}));
}
function sleep(ms) { Atomics.wait(new Int32Array(new SharedArrayBuffer(4)), 0, 0, ms); }

// ---- [0] tata letak ---------------------------------------------------------------
line();
log('R22 PATCHER — Folder galeri (sisi worker)');
line();
const P = {
  sideFolders: path.join(HERE, 'folders-r22.ts'),
  sideSql: path.join(HERE, 'r22-folders-create.sql'),
  wfolders: path.join(ROOT, 'worker/src/folders.ts'),
  index: path.join(ROOT, 'worker/src/index.ts'),
  sync: path.join(ROOT, 'worker/src/sync.ts'),
  data: path.join(ROOT, 'worker/src/data.ts'),
};
for (const k of ['sideFolders', 'sideSql', 'index', 'sync', 'data']) {
  if (!fs.existsSync(P[k])) fail('berkas tidak ada: ' + RP(P[k]));
}
logk('ROOT          : ' + ROOT);
logk('side folders  : ' + sha(P.sideFolders).slice(0, 8));
logk('side sql      : ' + sha(P.sideSql).slice(0, 8));
if (sha(P.sideFolders) !== H.folders) fail('scripts/r22/folders-r22.ts bukan versi R22 (hash ' + sha(P.sideFolders).slice(0, 8) + ')');
if (sha(P.sideSql) !== H.sqlCreate) fail('scripts/r22/r22-folders-create.sql bukan versi R22 (hash ' + sha(P.sideSql).slice(0, 8) + ')');

// ---- [1] gerbang pra-state ----------------------------------------------------------
line();
log('[1] GERBANG PRA-STATE');
const states = {};
for (const [k, def] of Object.entries(FILES)) {
  const src = fs.readFileSync(P[k], 'utf8');
  let preOk = true, postOk = true;
  for (const an of def.anchors) {
    const v = ANCH[an];
    const n = count(src, L(v.a));
    if (n !== v.pre) preOk = false;
    if (n !== v.post) postOk = false;
  }
  states[k] = preOk ? 'basis' : postOk ? 'sudah' : 'asing';
  logk(def.rel + ' : ' + states[k]);
  if (states[k] === 'asing') {
    log('  Tabel jangkar tidak cocok dengan pra maupun pasca R22 — berkas varian tak dikenal.');
    log('  Kirim laporan ini (memuat sha berkas) untuk analisa diff.');
    fail(def.rel + ' tak dikenal');
  }
}
const hf = sha(P.wfolders);
states.folders = !fs.existsSync(P.wfolders) ? 'basis' : hf === H.folders ? 'sudah' : 'asing';
logk('worker/src/folders.ts : ' + states.folders + (states.folders === 'sudah' ? ' (' + hf.slice(0, 8) + ')' : ''));
if (states.folders === 'asing') {
  log('  worker/src/folders.ts sudah ada tapi bukan versi R22.');
  fail('worker/src/folders.ts tak dikenal (hash ' + hf + ')');
}
log('Pra-state LOLOS (' + states.index + ' / ' + states.sync + ' / ' + states.data + ' / folders ' + states.folders + ')');

// ---- [2] D1: tabel folders + kolom photos.folder_id + indeks --------------------------
line();
log('[2] D1 — folder galeri (tabel + kolom + indeks)');
let d1Name = null;
try {
  const cfgRaw = fs.readFileSync(path.join(ROOT, 'wrangler.jsonc'), 'utf8');
  const cfg = JSON.parse(cfgRaw.replace(/\/\/[^\n]*/g, ' ').replace(/\/\*[\s\S]*?\*\//g, ' '));
  const jD1 = Array.isArray(cfg.d1_databases) && cfg.d1_databases.length ? cfg.d1_databases[0] : null;
  if (!jD1 || !jD1.database_name) fail('wrangler.jsonc tak memuat d1_databases[0].database_name');
  d1Name = jD1.database_name;
} catch (e) {
  if (!d1Name) fail('gagal baca wrangler.jsonc: ' + String(e && e.message ? e.message : e).slice(0, 160));
}
logk('D1: ' + d1Name);

const SCHEMA_SQL = "SELECT type, name, tbl_name, sql FROM sqlite_master WHERE (type='table' AND name IN ('photos','folders')) OR (type='index' AND name='idx_photos_folder')";
function readSchema() {
  const r = run('npx', ['wrangler', 'd1', 'execute', d1Name, '--remote', '--json', '--command', SCHEMA_SQL]);
  if (r.status !== 0) throw new Error('exit ' + r.status + (r.stderr ? ' — ' + String(r.stderr).slice(0, 200) : ''));
  let j = null;
  try { j = JSON.parse(r.stdout); } catch { throw new Error('keluaran bukan JSON: ' + String(r.stdout).slice(0, 120)); }
  return (j && j.result) || (j && j[0] && j[0].results) || [];
}
const colIn = (ddl, col) => new RegExp('[(,\\s]' + col + '(\\s|$|,)').test(String(ddl || ''));

let rows;
try { rows = readSchema(); } catch (e) { fail('baca skema D1 gagal: ' + String(e && e.message ? e.message : e)); }
const tPhotos = rows.find(x => x && x.type === 'table' && x.name === 'photos');
const tFolders = rows.find(x => x && x.type === 'table' && x.name === 'folders');
const tIdx = rows.find(x => x && x.type === 'index' && x.name === 'idx_photos_folder');
if (!tPhotos) fail('tabel photos tidak terbaca dari D1 — kirim laporan ini');
const hasFid = colIn(tPhotos.sql, 'folder_id');
logk('photos punya kind      : ' + colIn(tPhotos.sql, 'kind') + ' (basis R20/R21)');
logk('photos punya folder_id : ' + hasFid);
logk('tabel folders          : ' + !!tFolders);
logk('indeks idx_photos_folder : ' + !!tIdx);

function d1Run(args, tag) {
  logk(tag + ' ...');
  const r = run('npx', ['wrangler', 'd1', 'execute', d1Name, '--remote'].concat(args));
  if (r.status !== 0) {
    logk(tag + ' GAGAL: exit ' + r.status + ' — ' + String(r.stderr || r.stdout || '').slice(0, 240));
    return false;
  }
  logk(tag + ' OK');
  return true;
}
if (!tFolders) {
  if (!d1Run(['--file', 'scripts/r22/r22-folders-create.sql'], 'D1 buat tabel folders')) fail('tabel folders gagal dibuat — tidak ada berkas yang diubah');
} else logk('tabel folders sudah ada — dilewati');
if (!hasFid) {
  if (!d1Run(['--command', 'ALTER TABLE photos ADD COLUMN folder_id TEXT'], 'D1 tambah kolom photos.folder_id')) fail('kolom photos.folder_id gagal ditambahkan — tidak ada berkas yang diubah');
} else logk('kolom photos.folder_id sudah ada — dilewati');
if (!tIdx) {
  if (!d1Run(['--command', 'CREATE INDEX IF NOT EXISTS idx_photos_folder ON photos(account_id, folder_id)'], 'D1 buat indeks idx_photos_folder')) fail('indeks idx_photos_folder gagal dibuat — tidak ada berkas yang diubah');
} else logk('indeks sudah ada — dilewati');

let vrows;
try { vrows = readSchema(); } catch (e) { fail('verifikasi D1 (baca ulang) gagal: ' + String(e && e.message ? e.message : e)); }
const vPhotos = vrows.find(x => x && x.type === 'table' && x.name === 'photos');
const vFolders = vrows.find(x => x && x.type === 'table' && x.name === 'folders');
const vIdx = vrows.find(x => x && x.type === 'index' && x.name === 'idx_photos_folder');
if (!vFolders || !vPhotos || !colIn(vPhotos.sql, 'folder_id') || !vIdx) {
  fail('verifikasi D1 gagal: folders=' + !!vFolders + ' folder_id=' + (vPhotos ? colIn(vPhotos.sql, 'folder_id') : '?') + ' indeks=' + !!vIdx);
}
log('D1 folder galeri OK (tabel folders + photos.folder_id + indeks)');

// ---- [3] patch — hitung & verifikasi SEMUA dulu, tulis belakangan ----------------------
line();
log('[3] PATCH');
const changed = [];
const plans = [];
function backup(p) {
  // berkas baru (belum ada) tak punya cadangan; rollback-nya = hapus
  if (!fs.existsSync(p)) return null;
  const b = p + '.r22bak';
  if (!fs.existsSync(b)) fs.copyFileSync(p, b);
  return b;
}
function restore(p) {
  const b = p + '.r22bak';
  if (fs.existsSync(b)) { fs.copyFileSync(b, p); logk('  pulih ' + RP(p) + ' -> ' + sha(p).slice(0, 8)); }
  else { fs.rmSync(p); logk('  hapus ' + RP(p) + ' (berkas baru R22, tak ada versi lama)'); }
}

if (states.folders === 'basis') {
  plans.push({ p: P.wfolders, want: fs.readFileSync(P.sideFolders), tag: 'worker/src/folders.ts', h: H.folders });
} else logk('folders.ts sudah R22 — dilewati');

const afters = {}; // (dipakai hanya utk diagnostik)
for (const [k, def] of Object.entries(FILES)) {
  if (states[k] === 'sudah') { logk(def.rel + ' sudah R22 — dilewati'); continue; }
  let s = fs.readFileSync(P[k], 'utf8');
  for (const sw of def.swaps) {
    const n = count(s, sw.from);
    if (n !== sw.n) fail('swap ' + sw.name + ' (' + def.rel + '): kemunculan ' + n + ' != ' + sw.n + ' — berhenti sebelum menulis apa pun');
    s = s.split(sw.from).join(sw.to);
  }
  let bad = null;
  for (const an of def.anchors) {
    const v = ANCH[an];
    const n = count(s, L(v.a));
    if (n !== v.post) { bad = an + '=' + n + ' (harap pasca ' + v.post + ')'; break; }
  }
  if (bad) fail('verifikasi pasca ' + def.rel + ' gagal: ' + bad);
  afters[k] = s;
  plans.push({ p: P[k], want: Buffer.from(s, 'utf8'), tag: def.rel, text: s });
}

if (plans.length) {
  for (const pl of plans) backup(pl.p);
  for (const pl of plans) { fs.writeFileSync(pl.p, pl.want); changed.push(pl.p); }
  let badw = null;
  for (const pl of plans) {
    if (pl.h) { if (sha(pl.p) !== pl.h) { badw = pl.tag; break; } }
    else if (fs.readFileSync(pl.p, 'utf8') !== pl.text) { badw = pl.tag; break; }
  }
  if (badw) {
    logk('verify_write gagal utk ' + badw + ' — pulihkan SEMUA dari cadangan:');
    for (const p of changed) restore(p);
    fail('verify_write gagal — semua berkas dipulihkan');
  }
  for (const pl of plans) logk(pl.tag + ' -> R22  (cadangan .r22bak, hash pasca ' + sha(pl.p).slice(0, 8) + ')');
} else logk('tidak ada yang perlu ditulis (run ulang idempoten)');

logk('berubah run ini: ' + (changed.length ? changed.map(RP).join(', ') : '(tidak ada)'));

// ---- [4] build -----------------------------------------------------------------------
line();
log('[4] BUILD' + (SKIP_BUILD ? ' (dilewati R22_SKIP_BUILD=1)' : ''));
let buildOk = true;
if (!SKIP_BUILD) {
  const logp = path.join(HERE, 'r22-build.log');
  try {
    const r = run('npm', ['run', 'build']);
    fs.writeFileSync(logp, (r.stdout || '') + (r.stderr || ''), 'utf8');
    if (r.status !== 0) throw new Error('exit ' + r.status);
    logk('npm run build OK (log r22-build.log)');
  } catch (e) {
    buildOk = false;
    logk('npm run build GAGAL: ' + String(e && e.message ? e.message : e).slice(0, 200) + ' (log r22-build.log)');
    if (changed.length) {
      logk('rollback ' + changed.length + ' berkas dari cadangan .r22bak:');
      for (const p of changed) restore(p);
    } else logk('tidak ada berkas run ini yang perlu di-rollback');
  }
}
if (!buildOk) fail('build gagal — berkas sudah di-rollback, jalankan ulang setelah kendala beres');

// ---- [5] deploy -------------------------------------------------------------------------
line();
log('[5] DEPLOY' + (SKIP_DEPLOY ? ' (dilewati R22_SKIP_DEPLOY=1)' : ''));
let deployOk = true;
if (!SKIP_DEPLOY) {
  const logp = path.join(HERE, 'r22-deploy.log');
  try {
    const r = run('npx', ['wrangler', 'deploy']);
    fs.writeFileSync(logp, (r.stdout || '') + (r.stderr || ''), 'utf8');
    if (r.status !== 0) throw new Error('exit ' + r.status);
    logk('npx wrangler deploy OK (log r22-deploy.log)');
  } catch (e) {
    deployOk = false;
    logk('npx wrangler deploy GAGAL: ' + String(e && e.message ? e.message : e).slice(0, 200) + ' (log r22-deploy.log)');
    logk('berkas TETAP R22 (kode sudah lolos build) — jalankan ulang patcher (idempoten) setelah kendala beres');
  }
}

// ---- [6] uji asap --------------------------------------------------------------------------
line();
log('[6] UJI ASAP' + (SKIP_ASAP ? ' (dilewati R22_SKIP_ASAP=1)' : ''));
const asapNotes = [];
let folderOk = true;
if (!SKIP_ASAP) {
  let BASE = process.env.R22_BASE || 'https://focas.alfurqon.or.id';
  if (BASE.endsWith('/')) BASE = BASE.slice(0, -1);
  logk('BASE: ' + BASE);
  const codeOf = (url, post) => {
    try {
      const args = ['-s', '-o', '/dev/null', '-w', '%{http_code}', '--max-time', '20', url];
      if (post) args.push('-X', 'POST', '-H', 'content-type: application/json', '-d', '{}');
      return String((run('curl', args, { timeout: 30000 }) || {}).stdout || '').trim();
    } catch { return 'ERR'; }
  };
  const bodyOf = (url) => {
    try { return String((run('curl', ['-s', '--max-time', '20', url], { timeout: 30000 }) || {}).stdout || ''); }
    catch { return ''; }
  };
  const c1 = codeOf(BASE + '/', false);
  const ok1 = c1 === '200';
  logk('GET  /                          -> ' + c1 + (ok1 ? '  OK' : '  GAGAL'));
  if (!ok1) asapNotes.push('GET / bukan 200');
  const pb = bodyOf(BASE + '/api/share/ping');
  const ok2 = pb.includes('"ok":true') && /r17\./i.test(pb);
  logk('GET  /api/share/ping            -> ' + (ok2 ? 'OK (' + (pb.match(/r17\.[0-9]+/) || ['?'])[0] + ')' : 'GAGAL: ' + pb.slice(0, 120)));
  if (!ok2) asapNotes.push('ping tak memuat r17.x');
  const c3 = codeOf(BASE + '/api/uploads/reserve', true);
  const ok3 = c3 === '401' || c3 === '403';
  logk('POST /api/uploads/reserve        -> ' + c3 + (ok3 ? '  OK (terlindungi)' : '  GAGAL'));
  if (!ok3) asapNotes.push('reserve bukan 401/403');
  let c4 = codeOf(BASE + '/api/folders', false);
  if (c4 !== '401' && c4 !== '403') { sleep(5000); c4 = codeOf(BASE + '/api/folders', false); }
  const ok4 = c4 === '401' || c4 === '403';
  logk('GET  /api/folders               -> ' + c4 + (ok4 ? '  OK (rute folder hidup + terlindungi)' : '  GAGAL'));
  if (!ok4) { asapNotes.push('GET /api/folders bukan 401/403'); folderOk = false; }
  let c5 = codeOf(BASE + '/api/folders/move-photos', true);
  if (c5 !== '401' && c5 !== '403') { sleep(5000); c5 = codeOf(BASE + '/api/folders/move-photos', true); }
  const ok5 = c5 === '401' || c5 === '403';
  logk('POST /api/folders/move-photos   -> ' + c5 + (ok5 ? '  OK (terlindungi)' : '  GAGAL'));
  if (!ok5) { asapNotes.push('POST move-photos bukan 401/403'); folderOk = false; }
}

// ---- [7] verdict ------------------------------------------------------------------------------
line();
log('[7] VERDICT');
logk('hash folders.ts : ' + sha(P.wfolders));
logk('pra-state : ' + states.index + ' / ' + states.sync + ' / ' + states.data + ' / folders ' + states.folders);
logk('asap      : ' + (asapNotes.length ? 'CATATAN: ' + asapNotes.join('; ') : 'semua OK'));
if (!deployOk) {
  log('VERDICT: GAGAL (deploy) — kode R22 terpasang lokal, jalankan ulang patcher setelah kendala beres');
  finish(1);
  process.exit(1);
}
if (!folderOk) {
  log('VERDICT: GAGAL (asap folder) — rute /api/folders belum menjawab 401/403.');
  log('Kirim laporan ini + r22-deploy.log untuk analisa.');
  finish(1);
  process.exit(1);
}
log(asapNotes.length
  ? 'VERDICT: SUKSES (DENGAN CATATAN) — R22 WORKER TERPASANG & TERDEPLOY'
  : 'VERDICT: SUKSES — R22 WORKER TERPASANG & TERDEPLOY');
log('Lanjut: blok 2 klien R22 (galeri folder: view Folder + breadcrumb + kepadatan grid).');
finish(0);
process.exit(0);
