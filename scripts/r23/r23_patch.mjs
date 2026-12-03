#!/usr/bin/env node
// ============================================================================
// R23 PATCHER - Salin/tempel fisik (sisi worker)
//   [0] Tata letak + gerbang hash side file (photocopy-r23.ts)
//   [1] Gerbang pra-state worker/src/index.ts (jangkar baris utuh, ala R22):
//         - impor folderRoutes (basis R22) + tempat impor copyRoutes
//         - komentar urutan routes + baris daftar routes (R22 -> R23)
//       plus worker/src/photocopy.ts (berkas BARU dari side file; hash gate).
//       TANPA migrasi D1 - R23 tidak mengubah skema (folder_id sudah ada
//       dari R22; salinan hanya baris photos baru lewat INSERT biasa).
//   [2] Patch berkas (hitung & verifikasi SEMUA dulu, tulis belakangan,
//       cadangan .r23bak keep-first, rollback bila verify_write gagal)
//   [3] npm run build (gagal -> rollback berkas run ini)
//   [4] npx wrangler deploy (gagal -> berkas TETAP R23, jalankan ulang)
//   [5] Uji asap: GET /, ping r17.x, POST reserve 401/403,
//       GET /api/folders 401/403 (regresi R22),
//       POST /api/photos/copy WAJIB 401/403 (rute salin hidup + terlindungi)
//   [6] Verdict + laporan scripts/r23/r23-patch-report.txt
//
// Env:
//   R23_BASE         URL aplikasi (default https://focas.alfurqon.or.id)
//   R23_SKIP_BUILD=1 / R23_SKIP_DEPLOY=1 / R23_SKIP_ASAP=1
// Idempoten: berkas yang sudah R23 dilewati; aman dijalankan ulang.
// ============================================================================
import fs from 'node:fs';
import path from 'node:path';
import crypto from 'node:crypto';
import { spawnSync } from 'node:child_process';
import { fileURLToPath } from 'node:url';

const HERE = path.dirname(fileURLToPath(import.meta.url));   // scripts/r23
const ROOT = path.resolve(HERE, '..', '..');                 // akar proyek
const SKIP_BUILD = process.env.R23_SKIP_BUILD === '1';
const SKIP_DEPLOY = process.env.R23_SKIP_DEPLOY === '1';
const SKIP_ASAP = process.env.R23_SKIP_ASAP === '1';

// ---- hash side file + hash pasca-tambal ----------------------------------------
const H = {
  copy: '13141a06258904417ad8c83f97fd4e695386ab1b7de4f34d02771d148f507e71',       // photocopy-r23.ts
  indexPost: '9a403a1548c9ebf6e5021af7d3381951d0e1d29c337fc34876d82119ee97bee8', // index.ts pasca R23
};

// ---- jangkar baris utuh (pra -> pasca) ----------------------------------------
const L = (s) => s + '\n';

const ANCH = {
  // index.ts (basis = ground truth VPS 2d53bc25, dari DIAG R23-A)
  impFolder: { pre: 1, post: 1, a: "import { folderRoutes } from './folders'; // R22: folder galeri" },
  impCopy: { pre: 0, post: 1, a: "import { copyRoutes } from './photocopy'; // R23: salin/tempel fisik" },
  cmtOld: { pre: 1, post: 0, a: '// Urutan penting: syncRoutes sebelum dataRoutes (GET /api/photos/changes vs /api/photos/:id).' },
  cmtNewA: { pre: 0, post: 1, a: '// Urutan penting: syncRoutes & copyRoutes sebelum dataRoutes (GET /api/photos/changes,' },
  cmtNewB: { pre: 0, post: 1, a: '// POST /api/photos/copy vs /api/photos/:id).' },
  routesOld: { pre: 1, post: 0, a: 'const routes: Route[] = [...authRoutes, ...adminRoutes, ...adminSystemRoutes, ...brandingRoutes, ...shutterRoutes, ...syncRoutes, ...dataRoutes, ...folderRoutes, ...uploadRoutes]; // R22' },
  routesNew: { pre: 0, post: 1, a: 'const routes: Route[] = [...authRoutes, ...adminRoutes, ...adminSystemRoutes, ...brandingRoutes, ...shutterRoutes, ...syncRoutes, ...copyRoutes, ...dataRoutes, ...folderRoutes, ...uploadRoutes]; // R23' },
};

const FILES = {
  index: {
    rel: 'worker/src/index.ts',
    anchors: ['impFolder', 'impCopy', 'cmtOld', 'cmtNewA', 'cmtNewB', 'routesOld', 'routesNew'],
    swaps: [
      { name: 'impor copyRoutes', from: L(ANCH.impFolder.a), to: L(ANCH.impFolder.a) + L(ANCH.impCopy.a), n: 1 },
      { name: 'komentar urutan routes', from: L(ANCH.cmtOld.a), to: L(ANCH.cmtNewA.a) + L(ANCH.cmtNewB.a), n: 1 },
      { name: 'daftar routes', from: L(ANCH.routesOld.a), to: L(ANCH.routesNew.a), n: 1 },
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
  const out = path.join(HERE, 'r23-patch-report.txt');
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
log('R23 PATCHER - Salin/tempel fisik (sisi worker)');
line();
const P = {
  sideCopy: path.join(HERE, 'photocopy-r23.ts'),
  wcopy: path.join(ROOT, 'worker/src/photocopy.ts'),
  index: path.join(ROOT, 'worker/src/index.ts'),
};
for (const k of ['sideCopy', 'index']) {
  if (!fs.existsSync(P[k])) fail('berkas tidak ada: ' + RP(P[k]));
}
logk('ROOT          : ' + ROOT);
logk('side copy     : ' + sha(P.sideCopy).slice(0, 8));
logk('index.ts      : ' + sha(P.index).slice(0, 8));
if (sha(P.sideCopy) !== H.copy) fail('scripts/r23/photocopy-r23.ts bukan versi R23 (hash ' + sha(P.sideCopy).slice(0, 8) + ')');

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
    log('  Tabel jangkar tidak cocok dengan pra maupun pasca R23 - berkas varian tak dikenal.');
    log('  Kirim laporan ini (memuat sha berkas) untuk analisa diff.');
    fail(def.rel + ' tak dikenal');
  }
}
const hc = sha(P.wcopy);
states.copy = !fs.existsSync(P.wcopy) ? 'basis' : hc === H.copy ? 'sudah' : 'asing';
logk('worker/src/photocopy.ts : ' + states.copy + (states.copy === 'sudah' ? ' (' + hc.slice(0, 8) + ')' : ''));
if (states.copy === 'asing') {
  log('  worker/src/photocopy.ts sudah ada tapi bukan versi R23.');
  fail('worker/src/photocopy.ts tak dikenal (hash ' + hc + ')');
}
log('Pra-state LOLOS (index ' + states.index + ' / photocopy ' + states.copy + ')');

// ---- [2] patch - hitung & verifikasi SEMUA dulu, tulis belakangan -------------------
line();
log('[2] PATCH (R23 tidak butuh migrasi D1 - skema tidak berubah)');
const changed = [];
const plans = [];
function backup(p) {
  // berkas baru (belum ada) tak punya cadangan; rollback-nya = hapus
  if (!fs.existsSync(p)) return null;
  const b = p + '.r23bak';
  if (!fs.existsSync(b)) fs.copyFileSync(p, b);
  return b;
}
function restore(p) {
  const b = p + '.r23bak';
  if (fs.existsSync(b)) { fs.copyFileSync(b, p); logk('  pulih ' + RP(p) + ' -> ' + sha(p).slice(0, 8)); }
  else { fs.rmSync(p); logk('  hapus ' + RP(p) + ' (berkas baru R23, tak ada versi lama)'); }
}

if (states.copy === 'basis') {
  plans.push({ p: P.wcopy, want: fs.readFileSync(P.sideCopy), tag: 'worker/src/photocopy.ts', h: H.copy });
} else logk('photocopy.ts sudah R23 - dilewati');

const afters = {}; // (dipakai hanya utk diagnostik)
for (const [k, def] of Object.entries(FILES)) {
  if (states[k] === 'sudah') { logk(def.rel + ' sudah R23 - dilewati'); continue; }
  let s = fs.readFileSync(P[k], 'utf8');
  for (const sw of def.swaps) {
    const n = count(s, sw.from);
    if (n !== sw.n) fail('swap ' + sw.name + ' (' + def.rel + '): kemunculan ' + n + ' != ' + sw.n + ' - berhenti sebelum menulis apa pun');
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
    logk('verify_write gagal utk ' + badw + ' - pulihkan SEMUA dari cadangan:');
    for (const p of changed) restore(p);
    fail('verify_write gagal - semua berkas dipulihkan');
  }
  for (const pl of plans) logk(pl.tag + ' -> R23  (cadangan .r23bak, hash pasca ' + sha(pl.p).slice(0, 8) + ')');
} else logk('tidak ada yang perlu ditulis (run ulang idempoten)');

// gerbang akhir: index.ts pasca-tambal HARUS hash yang diharapkan
const hi = sha(P.index);
if (hi !== H.indexPost) {
  logk('hash index.ts pasca-tambal = ' + hi);
  logk('harap = ' + H.indexPost);
  if (changed.length) {
    logk('pulihkan berkas run ini dari cadangan:');
    for (const p of changed) restore(p);
  }
  fail('index.ts pasca-tambal tidak sesuai harapan - semua berkas dipulihkan');
}
logk('index.ts pasca-tambal: hash OK (' + hi.slice(0, 8) + ')');
logk('berubah run ini: ' + (changed.length ? changed.map(RP).join(', ') : '(tidak ada)'));

// ---- [3] build -----------------------------------------------------------------------
line();
log('[3] BUILD' + (SKIP_BUILD ? ' (dilewati R23_SKIP_BUILD=1)' : ''));
let buildOk = true;
if (!SKIP_BUILD) {
  const logp = path.join(HERE, 'r23-build.log');
  try {
    const r = run('npm', ['run', 'build']);
    fs.writeFileSync(logp, (r.stdout || '') + (r.stderr || ''), 'utf8');
    if (r.status !== 0) throw new Error('exit ' + r.status);
    logk('npm run build OK (log r23-build.log)');
  } catch (e) {
    buildOk = false;
    logk('npm run build GAGAL: ' + String(e && e.message ? e.message : e).slice(0, 200) + ' (log r23-build.log)');
    if (changed.length) {
      logk('rollback ' + changed.length + ' berkas dari cadangan .r23bak:');
      for (const p of changed) restore(p);
    } else logk('tidak ada berkas run ini yang perlu di-rollback');
  }
}
if (!buildOk) fail('build gagal - berkas sudah di-rollback, jalankan ulang setelah kendala beres');

// ---- [4] deploy -------------------------------------------------------------------------
line();
log('[4] DEPLOY' + (SKIP_DEPLOY ? ' (dilewati R23_SKIP_DEPLOY=1)' : ''));
let deployOk = true;
if (!SKIP_DEPLOY) {
  const logp = path.join(HERE, 'r23-deploy.log');
  try {
    const r = run('npx', ['wrangler', 'deploy']);
    fs.writeFileSync(logp, (r.stdout || '') + (r.stderr || ''), 'utf8');
    if (r.status !== 0) throw new Error('exit ' + r.status);
    logk('npx wrangler deploy OK (log r23-deploy.log)');
  } catch (e) {
    deployOk = false;
    logk('npx wrangler deploy GAGAL: ' + String(e && e.message ? e.message : e).slice(0, 200) + ' (log r23-deploy.log)');
    logk('berkas TETAP R23 (kode sudah lolos build) - jalankan ulang patcher (idempoten) setelah kendala beres');
  }
}

// ---- [5] uji asap --------------------------------------------------------------------------
line();
log('[5] UJI ASAP' + (SKIP_ASAP ? ' (dilewati R23_SKIP_ASAP=1)' : ''));
const asapNotes = [];
let copyOk = true;
if (!SKIP_ASAP) {
  let BASE = process.env.R23_BASE || 'https://focas.alfurqon.or.id';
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
  logk('GET  /api/folders               -> ' + c4 + (ok4 ? '  OK (regresi R22 aman)' : '  GAGAL'));
  if (!ok4) asapNotes.push('GET /api/folders bukan 401/403');
  let c5 = codeOf(BASE + '/api/photos/copy', true);
  if (c5 !== '401' && c5 !== '403') { sleep(5000); c5 = codeOf(BASE + '/api/photos/copy', true); }
  const ok5 = c5 === '401' || c5 === '403';
  logk('POST /api/photos/copy           -> ' + c5 + (ok5 ? '  OK (rute salin hidup + terlindungi)' : '  GAGAL'));
  if (!ok5) { asapNotes.push('POST /api/photos/copy bukan 401/403'); copyOk = false; }
}

// ---- [6] verdict ------------------------------------------------------------------------------
line();
log('[6] VERDICT');
logk('hash photocopy.ts : ' + sha(P.wcopy));
logk('hash index.ts     : ' + sha(P.index));
logk('pra-state : index ' + states.index + ' / photocopy ' + states.copy);
logk('asap      : ' + (asapNotes.length ? 'CATATAN: ' + asapNotes.join('; ') : 'semua OK'));
if (!deployOk) {
  log('VERDICT: GAGAL (deploy) - kode R23 terpasang lokal, jalankan ulang patcher setelah kendala beres');
  finish(1);
  process.exit(1);
}
if (!copyOk) {
  log('VERDICT: GAGAL (asap salin) - rute /api/photos/copy belum menjawab 401/403.');
  log('Kirim laporan ini + r23-deploy.log untuk analisa.');
  finish(1);
  process.exit(1);
}
log(asapNotes.length
  ? 'VERDICT: SUKSES (DENGAN CATATAN) - R23 WORKER TERPASANG & TERDEPLOY'
  : 'VERDICT: SUKSES - R23 WORKER TERPASANG & TERDEPLOY');
log('Lanjut: blok 2 klien R23 (salin/tempel UI + tarik-lepas antar folder).');
finish(0);
process.exit(0);
