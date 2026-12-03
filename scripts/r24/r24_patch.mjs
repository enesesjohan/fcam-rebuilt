#!/usr/bin/env node
// ============================================================================
// R24 PATCHER - Hosting model cutout (sisi worker) + unggah model ke R2
//   [0] Tata letak + gerbang hash side file (models-r24.ts)
//   [1] Gerbang pra-state worker/src/index.ts (jangkar baris utuh, basis R23):
//         - baris impor copyRoutes (basis R23, tempat sisip impor modelRoutes)
//         - baris daftar routes (R23 -> R24)
//       plus worker/src/models.ts (berkas BARU dari side file; hash gate) dan
//       guard worker/src/photocopy.ts (HARUS persis R23 - bukti basis R23 utuh).
//   [2] Unduh 2 model dari HuggingFace + gerbang sha256 & ukuran
//       (SEBELUM menambal apa pun; gagal = VPS tak tersentuh).
//       Lewati bila berkas lokal sudah benar (idempoten).
//   [3] Patch berkas (hitung & verifikasi SEMUA dulu, tulis belakangan,
//       cadangan .r24bak keep-first, rollback bila verify_write gagal,
//       gerbang akhir hash index.ts pasca-tambal)
//   [4] npm run build (gagal -> rollback berkas run ini)
//   [5] npx wrangler deploy (gagal -> berkas TETAP R24, jalankan ulang)
//   [6] Unggah model ke R2 (bucket dari wrangler.jsonc r2_buckets[0]):
//       cek dulu lewat rute (Range 1 MB + sha) - sudah benar = lewati;
//       else npx wrangler r2 object put (tanpa flag, lalu --remote bila perlu)
//       lalu verifikasi ulang lewat rute.
//   [7] Uji asap: GET /, ping r17.x, POST reserve 401/403,
//       GET /api/folders 401/403 (regresi R22),
//       POST /api/photos/copy 401/403 (regresi R23),
//       GET /api/models/modnet-q8.onnx PENUH (sha256),
//       GET /api/models/birefnet-1024-fp16.onnx Range 1 MB (sha256),
//       GET /api/models/<ngawur> -> 404.
//   [8] Verdict + laporan scripts/r24/r24-patch-report.txt
//
// Env:
//   R24_BASE         URL aplikasi (default https://focas.alfurqon.or.id)
//   R24_SKIP_BUILD=1 / R24_SKIP_DEPLOY=1 / R24_SKIP_ASAP=1
//   R24_SKIP_DL=1    (lewati unduh model; berkas harus sudah ada)
//   R24_SKIP_R2=1    (lewati unggah R2; hanya untuk pengujian)
// Idempoten: berkas yang sudah R24 dilewati; unduh/unggah dilewati bila
//            verifikasi sha lolos; aman dijalankan ulang.
// ============================================================================
import fs from 'node:fs';
import path from 'node:path';
import crypto from 'node:crypto';
import { spawnSync } from 'node:child_process';
import { fileURLToPath } from 'node:url';

const HERE = path.dirname(fileURLToPath(import.meta.url));   // scripts/r24
const ROOT = path.resolve(HERE, '..', '..');                 // akar proyek
const SKIP_BUILD = process.env.R24_SKIP_BUILD === '1';
const SKIP_DEPLOY = process.env.R24_SKIP_DEPLOY === '1';
const SKIP_ASAP = process.env.R24_SKIP_ASAP === '1';
const SKIP_DL = process.env.R24_SKIP_DL === '1';
const SKIP_R2 = process.env.R24_SKIP_R2 === '1';

// ---- hash side file + hash pasca-tambal ----------------------------------------
const H = {
  models: 'c3de35fc65eaa3a5a7259b900ace939f564a3f02c543046ad7e21fa16016f000',                                                              // models-r24.ts
  indexPost: 'd9075cbd52dca94fbca044473ac9ecc9eedf68faad45a77d1e9e6bac0b824f6b',                                                       // index.ts pasca R24
  photocopy: '13141a06258904417ad8c83f97fd4e695386ab1b7de4f34d02771d148f507e71',            // guard R23
};

// ---- model yang dihosting (daftar putih sama dengan models-r24.ts) -------------
const MODELS = [
  {
    name: 'modnet-q8.onnx',
    url: 'https://huggingface.co/Xenova/modnet/resolve/main/onnx/model_quantized.onnx',
    sha: '92e49898c3e05a6d7a944fc67a8cb87c4aad754ffb6ebd949528c7d1105fee3a',
    size: 6632188,
    headSha: 'e02a2bbc4d661ea19709c0d455a97b464f7de4c2d49248a61fc33e2f92439f7b',
    maxTime: 600,
  },
  {
    name: 'birefnet-1024-fp16.onnx',
    url: 'https://huggingface.co/jiabins0303/birefnet-lite-1024-webgpu/resolve/main/onnx/model_fp16.onnx',
    sha: '4059896039dfccb0f15b9080ff06d11d90e499449bb045e797055eb8901cf5f4',
    size: 114834127,
    headSha: 'b0f308aac790506245c7928e1a327453491c494af386f8d8d2397e066bab7638',
    maxTime: 3600,
  },
];
const HEAD_BYTES = 1048576; // 1 MB pertama utk verifikasi murah lewat rute Range

// ---- jangkar baris utuh (pra -> pasca) ----------------------------------------
const L = (s) => s + '\n';

const ANCH = {
  // index.ts (basis = ground truth VPS pasca-R23 9a403a15)
  impCopy: { pre: 1, post: 1, a: "import { copyRoutes } from './photocopy'; // R23: salin/tempel fisik" },
  impModel: { pre: 0, post: 1, a: "import { modelRoutes } from './models'; // R24: hosting model cutout" },
  routesOld: { pre: 1, post: 0, a: 'const routes: Route[] = [...authRoutes, ...adminRoutes, ...adminSystemRoutes, ...brandingRoutes, ...shutterRoutes, ...syncRoutes, ...copyRoutes, ...dataRoutes, ...folderRoutes, ...uploadRoutes]; // R23' },
  routesNew: { pre: 0, post: 1, a: 'const routes: Route[] = [...authRoutes, ...adminRoutes, ...adminSystemRoutes, ...brandingRoutes, ...shutterRoutes, ...syncRoutes, ...copyRoutes, ...dataRoutes, ...folderRoutes, ...modelRoutes, ...uploadRoutes]; // R24' },
};

const FILES = {
  index: {
    rel: 'worker/src/index.ts',
    anchors: ['impCopy', 'impModel', 'routesOld', 'routesNew'],
    swaps: [
      { name: 'impor modelRoutes', from: L(ANCH.impCopy.a), to: L(ANCH.impCopy.a) + L(ANCH.impModel.a), n: 1 },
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
function shaHead(p, n) {
  if (!fs.existsSync(p)) return '';
  const fh = fs.openSync(p, 'r');
  try {
    const buf = Buffer.alloc(n);
    const got = fs.readSync(fh, buf, 0, n, 0);
    return crypto.createHash('sha256').update(buf.subarray(0, got)).digest('hex');
  } finally { fs.closeSync(fh); }
}
function count(s, needle) {
  let n = 0, i = 0;
  for (;;) { const j = s.indexOf(needle, i); if (j < 0) return n; n++; i = j + needle.length; }
}
const RP = (p) => path.relative(ROOT, p);
function finish(code) {
  const out = path.join(HERE, 'r24-patch-report.txt');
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
function baseUrl() {
  let b = process.env.R24_BASE || 'https://focas.alfurqon.or.id';
  if (b.endsWith('/')) b = b.slice(0, -1);
  return b;
}

// ---- [0] tata letak ---------------------------------------------------------------
line();
log('R24 PATCHER - Hosting model cutout (sisi worker) + unggah R2');
line();
const P = {
  sideModels: path.join(HERE, 'models-r24.ts'),
  wmodels: path.join(ROOT, 'worker/src/models.ts'),
  index: path.join(ROOT, 'worker/src/index.ts'),
  photocopy: path.join(ROOT, 'worker/src/photocopy.ts'),
  modelsDir: path.join(HERE, 'models'),
};
for (const k of ['sideModels', 'index', 'photocopy']) {
  if (!fs.existsSync(P[k])) fail('berkas tidak ada: ' + RP(P[k]));
}
logk('ROOT          : ' + ROOT);
logk('side models   : ' + sha(P.sideModels).slice(0, 8));
logk('index.ts      : ' + sha(P.index).slice(0, 8));
logk('photocopy.ts  : ' + sha(P.photocopy).slice(0, 8));
if (sha(P.sideModels) !== H.models) fail('scripts/r24/models-r24.ts bukan versi R24 (hash ' + sha(P.sideModels).slice(0, 8) + ')');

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
    log('  Tabel jangkar tidak cocok dengan pra maupun pasca R24 - berkas varian tak dikenal.');
    log('  Kirim laporan ini (memuat sha berkas) untuk analisa diff.');
    fail(def.rel + ' tak dikenal');
  }
}
const hm = sha(P.wmodels);
states.models = !fs.existsSync(P.wmodels) ? 'basis' : hm === H.models ? 'sudah' : 'asing';
logk('worker/src/models.ts : ' + states.models + (states.models === 'sudah' ? ' (' + hm.slice(0, 8) + ')' : ''));
if (states.models === 'asing') {
  log('  worker/src/models.ts sudah ada tapi bukan versi R24.');
  fail('worker/src/models.ts tak dikenal (hash ' + hm + ')');
}
const hp = sha(P.photocopy);
if (hp !== H.photocopy) {
  log('  worker/src/photocopy.ts = ' + hp.slice(0, 8) + ' (harap ' + H.photocopy.slice(0, 8) + ')');
  fail('photocopy.ts bukan versi R23 - basis R23 tidak utuh, kirim laporan ini');
}
log('Pra-state LOLOS (index ' + states.index + ' / models ' + states.models + ' / photocopy R23 OK)');

// ---- [2] unduh model (sebelum menambal; gagal = VPS tak tersentuh) ------------------
line();
log('[2] UNDUH MODEL' + (SKIP_DL ? ' (dilewati R24_SKIP_DL=1)' : ''));
fs.mkdirSync(P.modelsDir, { recursive: true });
if (!SKIP_DL) {
  // gerbang ruang disk: butuh ~250 MB bebas utk 121 MB model + build
  const df = run('df', ['-Pk', ROOT]);
  const freeKb = (() => {
    const ls = String(df.stdout || '').trim().split('\n');
    if (ls.length < 2) return -1;
    return Number(ls[ls.length - 1].split(/\s+/)[3]);
  })();
  if (freeKb > 0) {
    logk('disk bebas: ' + Math.round(freeKb / 1024) + ' MB');
    if (freeKb < 250 * 1024) fail('ruang disk kurang dari 250 MB - kosongkan dulu lalu jalankan ulang');
  } else logk('disk bebas: tidak terbaca (dilewati)');
}
const dlReady = {};
for (const m of MODELS) {
  const dst = path.join(P.modelsDir, m.name);
  if (fs.existsSync(dst) && sha(dst) === m.sha) {
    logk(m.name + ': sudah ada, sha OK (' + m.sha.slice(0, 8) + ') - lewati unduh');
    dlReady[m.name] = true;
    continue;
  }
  if (SKIP_DL) {
    logk(m.name + ': R24_SKIP_DL=1 tapi berkas tidak siap - lanjut tanpa unduh (unggah R2 akan gagal jujur)');
    dlReady[m.name] = false;
    continue;
  }
  let ok = false;
  for (let i = 1; i <= 3 && !ok; i++) {
    logk(m.name + ': percobaan unduh ' + i + '...');
    const part = dst + '.part';
    fs.rmSync(part, { force: true });
    const r = run('curl', ['-fL', '-A', 'riset-fcam/1.0', '--retry', '2', '--connect-timeout', '15',
      '--max-time', String(m.maxTime), '-o', part, m.url], { timeout: (m.maxTime + 120) * 1000 });
    if (r.status === 0) {
      const got = fs.existsSync(part) ? fs.statSync(part).size : 0;
      const h = sha(part);
      if (h === m.sha && got === m.size) {
        fs.renameSync(part, dst);
        logk(m.name + ' OK: ' + got + ' byte, sha ' + h.slice(0, 8));
        ok = true;
      } else {
        logk(m.name + ' GAGAL gerbang: size=' + got + ' (harap ' + m.size + ') sha=' + h.slice(0, 8));
        fs.rmSync(part, { force: true });
      }
    } else logk(m.name + ': curl exit ' + r.status);
    if (!ok && i < 3) sleep(3000);
  }
  if (!ok) fail('unduh ' + m.name + ' gagal setelah 3 percobaan - VPS belum tersentuh, coba lagi nanti');
  dlReady[m.name] = true;
}

// ---- [3] patch - hitung & verifikasi SEMUA dulu, tulis belakangan -------------------
line();
log('[3] PATCH (R24 tidak butuh migrasi D1 - hanya rute baca-saja)');
const changed = [];
const plans = [];
function backup(p) {
  if (!fs.existsSync(p)) return null;
  const b = p + '.r24bak';
  if (!fs.existsSync(b)) fs.copyFileSync(p, b);
  return b;
}
function restore(p) {
  const b = p + '.r24bak';
  if (fs.existsSync(b)) { fs.copyFileSync(b, p); logk('  pulih ' + RP(p) + ' -> ' + sha(p).slice(0, 8)); }
  else { fs.rmSync(p); logk('  hapus ' + RP(p) + ' (berkas baru R24, tak ada versi lama)'); }
}

if (states.models === 'basis') {
  plans.push({ p: P.wmodels, want: fs.readFileSync(P.sideModels), tag: 'worker/src/models.ts', h: H.models });
} else logk('models.ts sudah R24 - dilewati');

for (const [k, def] of Object.entries(FILES)) {
  if (states[k] === 'sudah') { logk(def.rel + ' sudah R24 - dilewati'); continue; }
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
  for (const pl of plans) logk(pl.tag + ' -> R24  (cadangan .r24bak, hash pasca ' + sha(pl.p).slice(0, 8) + ')');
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

// ---- [4] build -----------------------------------------------------------------------
line();
log('[4] BUILD' + (SKIP_BUILD ? ' (dilewati R24_SKIP_BUILD=1)' : ''));
let buildOk = true;
if (!SKIP_BUILD) {
  const logp = path.join(HERE, 'r24-build.log');
  try {
    const r = run('npm', ['run', 'build']);
    fs.writeFileSync(logp, (r.stdout || '') + (r.stderr || ''), 'utf8');
    if (r.status !== 0) throw new Error('exit ' + r.status);
    logk('npm run build OK (log r24-build.log)');
  } catch (e) {
    buildOk = false;
    logk('npm run build GAGAL: ' + String(e && e.message ? e.message : e).slice(0, 200) + ' (log r24-build.log)');
    if (changed.length) {
      logk('rollback ' + changed.length + ' berkas dari cadangan .r24bak:');
      for (const p of changed) restore(p);
    } else logk('tidak ada berkas run ini yang perlu di-rollback');
  }
}
if (!buildOk) fail('build gagal - berkas sudah di-rollback, jalankan ulang setelah kendala beres');

// ---- [5] deploy -------------------------------------------------------------------------
line();
log('[5] DEPLOY' + (SKIP_DEPLOY ? ' (dilewati R24_SKIP_DEPLOY=1)' : ''));
let deployOk = true;
if (!SKIP_DEPLOY) {
  const logp = path.join(HERE, 'r24-deploy.log');
  try {
    const r = run('npx', ['wrangler', 'deploy']);
    fs.writeFileSync(logp, (r.stdout || '') + (r.stderr || ''), 'utf8');
    if (r.status !== 0) throw new Error('exit ' + r.status);
    logk('npx wrangler deploy OK (log r24-deploy.log)');
  } catch (e) {
    deployOk = false;
    logk('npx wrangler deploy GAGAL: ' + String(e && e.message ? e.message : e).slice(0, 200) + ' (log r24-deploy.log)');
    logk('berkas TETAP R24 (kode sudah lolos build) - jalankan ulang patcher (idempoten) setelah kendala beres');
  }
}

// ---- [6] unggah model ke R2 ---------------------------------------------------------------
line();
log('[6] UNGGAH MODEL KE R2' + (SKIP_R2 ? ' (dilewati R24_SKIP_R2=1)' : ''));
// verifikasi murah lewat rute: Range 1 MB pertama + sha prefix
function routeHeadOk(m) {
  const probe = path.join(P.modelsDir, '.probe-' + m.name);
  fs.rmSync(probe, { force: true });
  const r = run('curl', ['-s', '--fail', '-r', '0-' + (HEAD_BYTES - 1), '--max-time', '60',
    '-o', probe, baseUrl() + '/api/models/' + m.name], { timeout: 90000 });
  if (r.status !== 0) { fs.rmSync(probe, { force: true }); return false; }
  const got = fs.existsSync(probe) ? fs.statSync(probe).size : 0;
  const h = shaHead(probe, HEAD_BYTES + 1); // baca 1 byte lebih utk deteksi kelebihan
  const ok = got === HEAD_BYTES && h === m.headSha;
  fs.rmSync(probe, { force: true });
  return ok;
}
function r2put(bucket, m, remoteFlag) {
  const args = ['wrangler', 'r2', 'object', 'put', bucket + '/models/' + m.name,
    '--file', path.join(P.modelsDir, m.name), '--content-type', 'application/octet-stream'];
  if (remoteFlag) args.push('--remote');
  const r = run('npx', args, { timeout: 1800000 });
  const logp = path.join(HERE, 'r24-r2-' + m.name + '.log');
  fs.writeFileSync(logp, (r.stdout || '') + (r.stderr || ''), 'utf8');
  return r.status === 0;
}
let r2Ok = true;
const r2Done = {};
if (!SKIP_R2) {
  let bucket = null;
  try {
    const cfgRaw = fs.readFileSync(path.join(ROOT, 'wrangler.jsonc'), 'utf8');
    const cfg = JSON.parse(cfgRaw.replace(/\/\/[^\n]*/g, ' ').replace(/\/\*[\s\S]*?\*\//g, ' '));
    const jR2 = Array.isArray(cfg.r2_buckets) && cfg.r2_buckets.length ? cfg.r2_buckets[0] : null;
    if (!jR2 || !jR2.bucket_name) fail('wrangler.jsonc tak memuat r2_buckets[0].bucket_name');
    bucket = jR2.bucket_name;
  } catch (e) {
    if (e && e.message && e.message.startsWith('wrangler.jsonc')) fail(e.message);
    fail('gagal baca wrangler.jsonc: ' + String(e && e.message ? e.message : e).slice(0, 160));
  }
  logk('bucket R2: ' + bucket);
  for (const m of MODELS) {
    if (routeHeadOk(m)) {
      logk(m.name + ': sudah terunggah & terverifikasi (1 MB prefix sha OK) - lewati');
      r2Done[m.name] = true;
      continue;
    }
    if (!dlReady[m.name]) {
      logk(m.name + ': belum ada di rute DAN berkas lokal tidak siap - tidak bisa unggah');
      r2Done[m.name] = false;
      r2Ok = false;
      continue;
    }
    logk(m.name + ': belum ada di rute - unggah via wrangler...');
    let putOk = r2put(bucket, m, false);
    let verified = putOk && routeHeadOk(m);
    if (!verified && putOk) {
      // beberapa versi wrangler memerlukan --remote eksplisit
      logk(m.name + ': terunggah tapi rute belum terverifikasi - coba lagi dengan --remote');
      putOk = r2put(bucket, m, true);
      verified = putOk && routeHeadOk(m);
    }
    if (!verified) {
      for (let i = 0; i < 3 && !verified; i++) {
        sleep(3000);
        verified = routeHeadOk(m);
        if (!verified) logk(m.name + ': tunggu propagasi, coba ulang (' + (i + 2) + '/4)...');
      }
    }
    if (!verified) {
      logk(m.name + ': UNGGAH GAGAL atau verifikasi rute gagal (log r24-r2-' + m.name + '.log)');
      r2Ok = false;
      r2Done[m.name] = false;
    } else {
      logk(m.name + ': terunggah & terverifikasi lewat rute (Range 1 MB sha OK)');
      r2Done[m.name] = true;
    }
  }
} else {
  for (const m of MODELS) r2Done[m.name] = null; // dilewati
}

// ---- [7] uji asap --------------------------------------------------------------------------
line();
log('[7] UJI ASAP' + (SKIP_ASAP ? ' (dilewati R24_SKIP_ASAP=1)' : ''));
const asapNotes = [];
let modelOk = true;
if (!SKIP_ASAP) {
  const BASE = baseUrl();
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
  logk('POST /api/photos/copy           -> ' + c5 + (ok5 ? '  OK (regresi R23 aman)' : '  GAGAL'));
  if (!ok5) asapNotes.push('POST /api/photos/copy bukan 401/403');
  // model 1: modnet PENUH (6,6 MB) - sha utuh
  const mn = MODELS[0];
  const mp = path.join(P.modelsDir, '.asap-' + mn.name);
  fs.rmSync(mp, { force: true });
  const rm1 = run('curl', ['-s', '--fail', '--max-time', '120', '-o', mp, BASE + '/api/models/' + mn.name], { timeout: 150000 });
  const m1sz = fs.existsSync(mp) ? fs.statSync(mp).size : 0;
  const m1h = sha(mp);
  const ok6 = rm1.status === 0 && m1sz === mn.size && m1h === mn.sha;
  logk('GET  /api/models/modnet-q8.onnx -> ' + (ok6 ? 'OK (penuh ' + m1sz + ' byte, sha ' + m1h.slice(0, 8) + ')' : 'GAGAL (exit ' + rm1.status + ', size ' + m1sz + ', sha ' + m1h.slice(0, 8) + ')'));
  fs.rmSync(mp, { force: true });
  if (!ok6) { asapNotes.push('modnet-q8.onnx tidak terunduh utuh via rute'); modelOk = false; }
  // model 2: birefnet 1 MB pertama (Range) - sha prefix
  const bn = MODELS[1];
  const bp = path.join(P.modelsDir, '.asap-' + bn.name);
  fs.rmSync(bp, { force: true });
  const rm2 = run('curl', ['-s', '--fail', '-r', '0-' + (HEAD_BYTES - 1), '--max-time', '60', '-o', bp, BASE + '/api/models/' + bn.name], { timeout: 90000 });
  const m2sz = fs.existsSync(bp) ? fs.statSync(bp).size : 0;
  const m2h = shaHead(bp, HEAD_BYTES + 1);
  const ok7 = rm2.status === 0 && m2sz === HEAD_BYTES && m2h === bn.headSha;
  logk('GET  /api/models/birefnet...Range-> ' + (ok7 ? 'OK (1 MB prefix sha ' + m2h.slice(0, 8) + ')' : 'GAGAL (exit ' + rm2.status + ', size ' + m2sz + ')'));
  fs.rmSync(bp, { force: true });
  if (!ok7) { asapNotes.push('birefnet Range 1 MB tidak sesuai'); modelOk = false; }
  const c8 = codeOf(BASE + '/api/models/tidak-ada.onnx', false);
  const ok8 = c8 === '404';
  logk('GET  /api/models/tidak-ada.onnx -> ' + c8 + (ok8 ? '  OK (daftar putih)' : '  GAGAL'));
  if (!ok8) asapNotes.push('model tak dikenal bukan 404');
}

// ---- [8] verdict ------------------------------------------------------------------------------
line();
log('[8] VERDICT');
logk('hash models.ts  : ' + sha(P.wmodels));
logk('hash index.ts   : ' + sha(P.index));
logk('pra-state : index ' + states.index + ' / models ' + states.models);
logk('r2        : ' + (SKIP_R2 ? 'dilewati' : MODELS.map((m) => m.name + '=' + (r2Done[m.name] === true ? 'OK' : r2Done[m.name] === false ? 'GAGAL' : 'lewati')).join(', ')));
logk('asap      : ' + (asapNotes.length ? 'CATATAN: ' + asapNotes.join('; ') : 'semua OK'));
if (!deployOk) {
  log('VERDICT: GAGAL (deploy) - kode R24 terpasang lokal, jalankan ulang patcher setelah kendala beres');
  finish(1);
  process.exit(1);
}
if (!SKIP_R2 && !r2Ok) {
  log('VERDICT: GAGAL (unggah R2) - rute worker sudah hidup tapi model belum terverifikasi.');
  log('Kirim laporan ini + r24-r2-*.log. Kode & rute TETAP R24 (aman) - cukup jalankan ulang patcher.');
  finish(1);
  process.exit(1);
}
if (!modelOk) {
  log('VERDICT: GAGAL (asap model) - rute model belum menjawab sesuai harapan.');
  log('Kirim laporan ini + r24-deploy.log untuk analisa.');
  finish(1);
  process.exit(1);
}
log(asapNotes.length
  ? 'VERDICT: SUKSES (DENGAN CATATAN) - R24 WORKER (HOSTING MODEL) TERPASANG & TERDEPLOY'
  : 'VERDICT: SUKSES - R24 WORKER (HOSTING MODEL) TERPASANG & TERDEPLOY');
log('Lanjut: blok 2 klien R24 (UI potong latar: MODNet HP + pilihan BiRefNet laptop).');
finish(0);
process.exit(0);
