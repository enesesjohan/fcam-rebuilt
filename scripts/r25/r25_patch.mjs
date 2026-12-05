#!/usr/bin/env node
// ============================================================================
// R25 PATCHER - Bersihkan suara (peredam derau DeepFilterNet3, AI di perangkat)
//   [0] Tata letak + gerbang hash 4 side file (payload = sumber kebenaran)
//   [1] Gerbang pra-state:
//         - GUARD worker: index.ts pasca-R24-B1 (d9075cbd) + photocopy R23
//         - GUARD klien : api.ts + copyclip.ts pasca-R23, audiostudio.ts +
//           types.ts (basis R20-R22 — denoise mengimpor keduanya),
//           app.css pasca-R24-B2 + cutout.ts pasca-R24-B2 (bukti B2 utuh)
//         - worker/src/models.ts  : basis B2 (262dd5dd) / sudah R25 / asing STOP
//         - settings/GalleryScreen : basis R24-B2 / sudah R25 / asing STOP
//         - src/lib/denoise.ts    : hilang / sudah / asing STOP
//   [2] Unduh SEBELUM menambal (gagal = VPS tak tersentuh):
//         - df_bg.wasm 16,4 MB (mesin DeepFilterNet3; CDN mezon v3)
//         - DeepFilterNet3_onnx.tar.gz 8,0 MB (model; CDN mezon v3 + mirror
//           GitHub upstream Rikorose — keduanya terverifikasi sha identik)
//         - lewati unduh bila berkas lokal sha OK atau rute R2 sudah benar
//   [3] Pasang 4 berkas (backup .r25 keep-first; verify_write sha; rollback
//       bila gagal; denoise.ts berkas baru tanpa cadangan). app.css TIDAK
//       disentuh (panel R25 memakai kelas yang sudah ada).
//   [4] npm run build (gagal -> rollback berkas run ini + hapus denoise.ts)
//   [5] npx wrangler deploy (gagal -> berkas TETAP R25, jalankan ulang)
//   [6] Unggah 2 berkas ke R2 prefix models/ (bucket dari wrangler.jsonc
//       r2_buckets[0]): verifikasi lewat rute (PENUH sha — keduanya < 20 MB);
//       sudah benar = lewati; else wrangler r2 object put (tanpa flag, lalu
//       adaptif --remote).
//   [7] Uji asap 10 titik: GET /, ping r17.x, reserve 401/403,
//       folders 401/403 (R22), photos/copy 401/403 (R23),
//       dfn3-bg.wasm Range 1 MB + MIME wasm, dfn3-model.tar.gz PENUH sha,
//       modnet-fp16 Range 1 MB (regresi R24), ort.min.mjs PENUH + MIME js
//       (regresi R24), model ngawur 404.
//   [8] Verdict + laporan scripts/r25/r25-patch-report.txt
// Env: R25_BASE (default https://focas.alfurqon.or.id)
//      R25_SKIP_BUILD=1 / R25_SKIP_DEPLOY=1 / R25_SKIP_ASAP=1
//      R25_SKIP_DL=1 (lewati unduh; berkas lokal harus siap)
//      R25_SKIP_R2=1 (lewati unggah R2; hanya untuk pengujian)
// Idempoten: berkas yang sudah R25 dilewati; unduh/unggah dilewati bila
//            verifikasi sha lolos; aman dijalankan ulang.
// ============================================================================
import fs from 'node:fs';
import path from 'node:path';
import crypto from 'node:crypto';
import { spawnSync } from 'node:child_process';
import { fileURLToPath } from 'node:url';

const HERE = path.dirname(fileURLToPath(import.meta.url));   // scripts/r25
const ROOT = path.resolve(HERE, '..', '..');                 // akar proyek
const SKIP_BUILD = process.env.R25_SKIP_BUILD === '1';
const SKIP_DEPLOY = process.env.R25_SKIP_DEPLOY === '1';
const SKIP_ASAP = process.env.R25_SKIP_ASAP === '1';
const SKIP_DL = process.env.R25_SKIP_DL === '1';
const SKIP_R2 = process.env.R25_SKIP_R2 === '1';

// ---- hash side file + hash pasca + hash basis ----------------------------
const H = {
  modelsSide: '5bbf4c8d8358bd70039de95c2b555c83f068c8a719e7c7dd2a4e7c8022e805fa',        // models-r25.ts (side worker)
  denoiseSide: 'd3e236a95390dd2bc4f1cbd5240cf465834fadc2489cb525d3d65433a8e13d3b',
  settingsPost: '60212aa0ebd3322ab8994e3d3304698eda34924cf723929e9ae49b56e779f43b',
  gsPost: '0138b74e5a6f4b3ad818928ad738a63085b80f5bf5df6333980cc9657777e649',
  // basis (keadaan VPS pasca-R24-B2)
  indexR24: 'd9075cbd52dca94fbca044473ac9ecc9eedf68faad45a77d1e9e6bac0b824f6b',
  photocopy: '13141a06258904417ad8c83f97fd4e695386ab1b7de4f34d02771d148f507e71',
  apiR23: '83f380040eb737fc85f4e486b90f8adf5fcb66e569e76af5985e4354429c5f4d',
  copyclipR23: 'cafa78302710be262872735a07fb20ce28d67a3d3cba22f25f4989fdc63933a3',
  audiostudio: 'bda8c6d190b945d092deab6e82be407d3055cff994e88cd2b722a7e248559123',
  typesR22: '7a29692ec449db2291f599dabc8d6dafacbb62bb0237c358c19dcb995c32a6f7',
  cssB2: '118975dda2661102f54e42cabc80adea1831957215f4b11e1507f9ebb602ace0',
  cutoutB2: 'a58becbb2b99eec41735413289ee448fe3711d5f32a4038a307370fc3eebfb52',
  modelsB2: '262dd5ddb6e019f37a43577cc852af0f0f20790370d0feffc89c7a1541ca78c7',
  settingsBasis: 'cd73cc182cdfe369680eecb03f6f627087ce670756370ea328811c41b476b96b',
  gsBasis: 'bc74cdcb0c767b1e52b5425a0c9362d8059aaa4f09f9a2615efe1f415965f60e',
};

// ---- berkas R2: mesin + model DeepFilterNet3 (prefix models/) -------------
const HEAD_BYTES = 1048576; // 1 MB pertama utk verifikasi murah berkas besar
const MEZON = 'https://cdn.mezon.ai/AI/models/datas/noise_suppression/deepfilternet3';
const R2FILES = [
  { name: 'dfn3-bg.wasm', size: 16418651, mime: 'application/wasm',
    sha: '440b5d12b6ea7d95008736f844221d7874ee15de5cb10d3015002470fdba0432',
    head: 'cfd8b2135b367e853337c99523cf4c909715d3e3177d6332f694151077016980',
    urls: [MEZON + '/v3/pkg/df_bg.wasm'], maxTime: 1800 },
  { name: 'dfn3-model.tar.gz', size: 7983136, mime: 'application/octet-stream',
    sha: 'c94d91f70911001c946e0fabb4aa9adc37045f45a03b56008cb0c8244cb63616',
    head: '58fcde762de8846487d70fc6571eb1abcc2d653157e4f773f9425a948aa9909c',
    urls: [
      MEZON + '/v3/models/DeepFilterNet3_onnx.tar.gz',
      'https://github.com/Rikorose/DeepFilterNet/raw/main/models/DeepFilterNet3_onnx.tar.gz',
    ], maxTime: 900 },
];

// ---- util ------------------------------------------------------------------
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
const RP = (p) => path.relative(ROOT, p);
function finish(code) {
  const out = path.join(HERE, 'r25-patch-report.txt');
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
  let b = process.env.R25_BASE || 'https://focas.alfurqon.or.id';
  if (b.endsWith('/')) b = b.slice(0, -1);
  return b;
}

// ---- [0] tata letak + gerbang side file --------------------------------------
line();
log('R25 PATCHER - Bersihkan suara (peredam derau DeepFilterNet3 di perangkat)');
line();
const P = {
  sideModels: path.join(HERE, 'models-r25.ts'),
  sideDenoise: path.join(HERE, 'denoise-r25.ts'),
  sideSettings: path.join(HERE, 'settings-r25.ts'),
  sideGS: path.join(HERE, 'galleryscreen-r25.tsx'),
  wmodels: path.join(ROOT, 'worker/src/models.ts'),
  windex: path.join(ROOT, 'worker/src/index.ts'),
  wphotocopy: path.join(ROOT, 'worker/src/photocopy.ts'),
  cApi: path.join(ROOT, 'src/lib/api.ts'),
  cCopyclip: path.join(ROOT, 'src/lib/copyclip.ts'),
  cAudiostudio: path.join(ROOT, 'src/lib/audiostudio.ts'),
  cTypes: path.join(ROOT, 'src/lib/types.ts'),
  cCss: path.join(ROOT, 'src/styles/app.css'),
  cCutout: path.join(ROOT, 'src/lib/cutout.ts'),
  cSettings: path.join(ROOT, 'src/lib/settings.ts'),
  cGS: path.join(ROOT, 'src/screens/GalleryScreen.tsx'),
  cDenoise: path.join(ROOT, 'src/lib/denoise.ts'),
  assetsDir: path.join(HERE, 'assets-r25'),
};
for (const k of ['sideModels', 'sideDenoise', 'sideSettings', 'sideGS', 'windex', 'wphotocopy', 'cApi', 'cCopyclip', 'cAudiostudio', 'cTypes', 'cCss', 'cCutout']) {
  if (!fs.existsSync(P[k])) fail('berkas tidak ada: ' + RP(P[k]));
}
logk('ROOT            : ' + ROOT);
logk('side models     : ' + sha(P.sideModels).slice(0, 8));
logk('side denoise    : ' + sha(P.sideDenoise).slice(0, 8));
logk('side settings   : ' + sha(P.sideSettings).slice(0, 8));
logk('side gallery    : ' + sha(P.sideGS).slice(0, 8));
if (sha(P.sideModels) !== H.modelsSide) fail('models-r25.ts bukan versi R25 (hash ' + sha(P.sideModels).slice(0, 8) + ')');
if (sha(P.sideDenoise) !== H.denoiseSide) fail('denoise-r25.ts rusak (hash ' + sha(P.sideDenoise).slice(0, 8) + ')');
if (sha(P.sideSettings) !== H.settingsPost) fail('settings-r25.ts rusak (hash ' + sha(P.sideSettings).slice(0, 8) + ')');
if (sha(P.sideGS) !== H.gsPost) fail('galleryscreen-r25.tsx rusak (hash ' + sha(P.sideGS).slice(0, 8) + ')');
log('Gerbang side file LOLOS (4 berkas payload utuh)');

// ---- [1] gerbang pra-state ---------------------------------------------------
line();
log('[1] GERBANG PRA-STATE');
const gi = sha(P.windex);
if (gi !== H.indexR24) {
  logk('worker/src/index.ts = ' + gi.slice(0, 8) + ' (harap pasca-R24-B1 ' + H.indexR24.slice(0, 8) + ')');
  fail('index.ts bukan hasil R24 BLOK 1 - jalankan R24 dulu, atau kirim laporan ini');
}
logk('GUARD index.ts pasca-R24-B1 OK (' + gi.slice(0, 8) + ')');
const gp = sha(P.wphotocopy);
if (gp !== H.photocopy) fail('photocopy.ts bukan versi R23 (' + gp.slice(0, 8) + ') - kirim laporan ini');
logk('GUARD photocopy.ts R23 OK');
const ga = sha(P.cApi);
if (ga !== H.apiR23) fail('src/lib/api.ts bukan pasca-R23 (' + ga.slice(0, 8) + ') - kirim laporan ini');
logk('GUARD api.ts pasca-R23 OK');
const gc = sha(P.cCopyclip);
if (gc !== H.copyclipR23) fail('src/lib/copyclip.ts bukan pasca-R23 (' + gc.slice(0, 8) + ') - kirim laporan ini');
logk('GUARD copyclip.ts pasca-R23 OK');
const gau = sha(P.cAudiostudio);
if (gau !== H.audiostudio) fail('src/lib/audiostudio.ts tak dikenal (' + gau.slice(0, 8) + ', harap ' + H.audiostudio.slice(0, 8) + ' basis R20-R22) - denoise mengimpornya; kirim laporan ini');
logk('GUARD audiostudio.ts basis OK (' + gau.slice(0, 8) + ')');
const gt = sha(P.cTypes);
if (gt !== H.typesR22) fail('src/lib/types.ts tak dikenal (' + gt.slice(0, 8) + ', harap ' + H.typesR22.slice(0, 8) + ') - kirim laporan ini');
logk('GUARD types.ts basis OK (' + gt.slice(0, 8) + ')');
const gcs = sha(P.cCss);
if (gcs !== H.cssB2) fail('src/styles/app.css bukan pasca-R24-B2 (' + gcs.slice(0, 8) + ') - R25 tidak menambal css; kirim laporan ini');
logk('GUARD app.css pasca-R24-B2 OK (R25 TIDAK menyentuh css)');
const gco = sha(P.cCutout);
if (gco !== H.cutoutB2) fail('src/lib/cutout.ts bukan pasca-R24-B2 (' + gco.slice(0, 8) + ') - kirim laporan ini');
logk('GUARD cutout.ts pasca-R24-B2 OK');

function triState(p, basisHash, postHash, label) {
  if (!fs.existsSync(p)) return 'hilang';
  const h = sha(p);
  if (h === basisHash) return 'basis';
  if (h === postHash) return 'sudah';
  logk(label + ' sha = ' + h.slice(0, 16) + ' (tak dikenal)');
  return 'asing';
}
const st = {
  wmodels: triState(P.wmodels, H.modelsB2, H.modelsSide, 'worker/src/models.ts'),
  settings: triState(P.cSettings, H.settingsBasis, H.settingsPost, 'src/lib/settings.ts'),
  gs: triState(P.cGS, H.gsBasis, H.gsPost, 'src/screens/GalleryScreen.tsx'),
};
st.denoise = !fs.existsSync(P.cDenoise) ? 'hilang' : sha(P.cDenoise) === H.denoiseSide ? 'sudah' : 'asing';
logk('worker/src/models.ts        : ' + st.wmodels);
logk('src/lib/settings.ts         : ' + st.settings);
logk('src/screens/GalleryScreen   : ' + st.gs);
logk('src/lib/denoise.ts          : ' + st.denoise);
if (st.wmodels === 'asing') fail('worker/src/models.ts tak dikenal - kirim laporan ini');
if (st.settings === 'asing') fail('src/lib/settings.ts tak dikenal - kirim laporan ini');
if (st.gs === 'asing') fail('src/screens/GalleryScreen.tsx tak dikenal - kirim laporan ini');
if (st.denoise === 'asing') fail('src/lib/denoise.ts sudah ada tapi bukan versi R25 - kirim laporan ini');
log('Pra-state LOLOS (models ' + st.wmodels + ' / settings ' + st.settings + ' / gs ' + st.gs + ' / denoise ' + st.denoise + ')');

// ---- [2] unduh SEBELUM menambal (gagal = VPS tak tersentuh) ------------------
line();
log('[2] UNDUH MESIN & MODEL DFN3' + (SKIP_DL ? ' (dilewati R25_SKIP_DL=1)' : ''));
if (!SKIP_DL) {
  const df = run('df', ['-Pk', ROOT]);
  const ls = String(df.stdout || '').trim().split('\n');
  const freeKb = ls.length >= 2 ? Number(ls[ls.length - 1].split(/\s+/)[3]) : -1;
  if (freeKb > 0) {
    logk('disk bebas: ' + Math.round(freeKb / 1024) + ' MB');
    if (freeKb < 400 * 1024) fail('ruang disk kurang dari 400 MB - kosongkan dulu lalu jalankan ulang');
  } else logk('disk bebas: tidak terbaca (dilewati)');
}
function routeHeadOk(f) {
  const probe = path.join(P.assetsDir, '.probe-' + f.name);
  fs.rmSync(probe, { force: true });
  const r = run('curl', ['-s', '--fail', '-r', '0-' + (HEAD_BYTES - 1), '--max-time', '60',
    '-o', probe, baseUrl() + '/api/models/' + f.name], { timeout: 90000 });
  if (r.status !== 0) { fs.rmSync(probe, { force: true }); return false; }
  const got = fs.existsSync(probe) ? fs.statSync(probe).size : 0;
  const h = shaHead(probe, HEAD_BYTES + 1);
  const ok = got === HEAD_BYTES && h === f.head;
  fs.rmSync(probe, { force: true });
  return ok;
}
fs.mkdirSync(P.assetsDir, { recursive: true });
const dlReady = {};
for (const f of R2FILES) {
  const dst = path.join(P.assetsDir, f.name);
  if (fs.existsSync(dst) && sha(dst) === f.sha) {
    logk(f.name + ': sudah ada lokal, sha OK - lewati unduh');
    dlReady[f.name] = true;
    continue;
  }
  if (routeHeadOk(f)) {
    logk(f.name + ': sudah terverifikasi di R2 (prefix 1 MB OK) - tak perlu unduh');
    dlReady[f.name] = true;
    continue;
  }
  if (SKIP_DL) {
    logk(f.name + ': R25_SKIP_DL=1 tapi berkas tidak siap - lanjut (unggah R2 akan gagal jujur)');
    dlReady[f.name] = false;
    continue;
  }
  let ok = false;
  for (let round = 1; round <= 2 && !ok; round++) {
    for (const url of f.urls) {
      logk(f.name + ': percobaan unduh r' + round + ' dari ' + url.split('/').slice(2, 3)[0] + '...');
      const part = dst + '.part';
      fs.rmSync(part, { force: true });
      const r = run('curl', ['-fL', '-A', 'riset-fcam/1.0', '--retry', '1', '--connect-timeout', '15',
        '--max-time', String(f.maxTime), '-o', part, url], { timeout: (f.maxTime + 120) * 1000 });
      if (r.status === 0) {
        const got = fs.existsSync(part) ? fs.statSync(part).size : 0;
        const h = sha(part);
        if (h === f.sha && got === f.size) {
          fs.renameSync(part, dst);
          logk(f.name + ' OK: ' + got + ' byte, sha ' + h.slice(0, 8));
          ok = true;
          break;
        }
        logk(f.name + ' GAGAL gerbang: size=' + got + ' (harap ' + f.size + ') sha=' + h.slice(0, 8));
        fs.rmSync(part, { force: true });
      } else logk(f.name + ': curl exit ' + r.status);
      sleep(2000);
    }
  }
  if (!ok) fail('unduh ' + f.name + ' gagal dari semua mirror - VPS belum tersentuh, coba lagi nanti');
  dlReady[f.name] = true;
}

// ---- [3] pasang berkas --------------------------------------------------------
line();
log('[3] PASANG BERKAS (R25 tidak menyentuh D1, tidak menyentuh app.css)');
const BA = '.r25';
function backup(p) {
  if (!fs.existsSync(p)) return false;
  const b = p + BA;
  if (!fs.existsSync(b)) fs.copyFileSync(p, b);
  return true;
}
function restore(p) {
  const b = p + BA;
  if (fs.existsSync(b)) { fs.copyFileSync(b, p); logk('  pulih ' + RP(p) + ' -> ' + sha(p).slice(0, 8)); }
  else { fs.rmSync(p, { force: true }); logk('  hapus ' + RP(p) + ' (berkas baru R25, tak ada versi lama)'); }
}
const installs = [
  { dst: P.wmodels, src: P.sideModels, want: H.modelsSide, tag: 'worker/src/models.ts', state: st.wmodels },
  { dst: P.cSettings, src: P.sideSettings, want: H.settingsPost, tag: 'src/lib/settings.ts', state: st.settings },
  { dst: P.cGS, src: P.sideGS, want: H.gsPost, tag: 'src/screens/GalleryScreen.tsx', state: st.gs },
  { dst: P.cDenoise, src: P.sideDenoise, want: H.denoiseSide, tag: 'src/lib/denoise.ts', state: st.denoise },
];
const changed = [];
for (const it of installs) {
  if (it.state === 'sudah') { logk(it.tag + ' sudah R25 - dilewati'); continue; }
  backup(it.dst);
  fs.copyFileSync(it.src, it.dst);
  changed.push(it);
  logk(it.tag + ' -> R25' + (it.state === 'hilang' ? ' (berkas baru)' : ' (cadangan ' + BA + ')'));
}
if (changed.length) {
  let bad = null;
  for (const it of changed) {
    if (sha(it.dst) !== it.want) { bad = it.tag; break; }
  }
  if (bad) {
    logk('verify_write gagal utk ' + bad + ' - pulihkan SEMUA:');
    for (const it of changed) restore(it.dst);
    fail('verify_write gagal - semua berkas dipulihkan');
  }
  for (const it of changed) logk(it.tag + ' terpasang: hash OK (' + sha(it.dst).slice(0, 8) + ')');
} else logk('tidak ada yang perlu ditulis (run ulang idempoten)');

// ---- [4] build ------------------------------------------------------------------
line();
log('[4] BUILD' + (SKIP_BUILD ? ' (dilewati R25_SKIP_BUILD=1)' : ''));
let buildOk = true;
if (!SKIP_BUILD) {
  const logp = path.join(HERE, 'r25-build.log');
  try {
    const r = run('npm', ['run', 'build']);
    fs.writeFileSync(logp, (r.stdout || '') + (r.stderr || ''), 'utf8');
    if (r.status !== 0) throw new Error('exit ' + r.status);
    logk('npm run build OK (log r25-build.log)');
  } catch (e) {
    buildOk = false;
    logk('npm run build GAGAL: ' + String(e && e.message ? e.message : e).slice(0, 200) + ' (log r25-build.log)');
    if (changed.length) {
      logk('rollback ' + changed.length + ' berkas dari cadangan ' + BA + ':');
      for (const it of changed) restore(it.dst);
    } else logk('tidak ada berkas run ini yang perlu di-rollback');
  }
}
if (!buildOk) fail('build gagal - berkas sudah di-rollback, jalankan ulang setelah kendala beres');

// ---- [5] deploy --------------------------------------------------------------------
line();
log('[5] DEPLOY' + (SKIP_DEPLOY ? ' (dilewati R25_SKIP_DEPLOY=1)' : ''));
let deployOk = true;
if (!SKIP_DEPLOY) {
  const logp = path.join(HERE, 'r25-deploy.log');
  try {
    const r = run('npx', ['wrangler', 'deploy']);
    fs.writeFileSync(logp, (r.stdout || '') + (r.stderr || ''), 'utf8');
    if (r.status !== 0) throw new Error('exit ' + r.status);
    logk('npx wrangler deploy OK (log r25-deploy.log)');
  } catch (e) {
    deployOk = false;
    logk('npx wrangler deploy GAGAL: ' + String(e && e.message ? e.message : e).slice(0, 200) + ' (log r25-deploy.log)');
    logk('berkas TETAP R25 (kode sudah lolos build) - jalankan ulang patcher (idempoten) setelah kendala beres');
  }
}
if (!deployOk) {
  log('VERDICT: GAGAL (deploy) - berkas TETAP R25, jalankan ulang patcher (idempoten).');
  finish(1);
  process.exit(1);
}

// ---- [6] unggah mesin & model ke R2 ---------------------------------------------
line();
log('[6] UNGGAH MESIN & MODEL DFN3 KE R2' + (SKIP_R2 ? ' (dilewati R25_SKIP_R2=1)' : ''));
function routeFullOk(f) {
  const probe = path.join(P.assetsDir, '.full-' + f.name);
  fs.rmSync(probe, { force: true });
  const r = run('curl', ['-s', '--fail', '--max-time', f.size > 20 * 1048576 ? '120' : '180',
    '-o', probe, baseUrl() + '/api/models/' + f.name], { timeout: 200000 });
  if (r.status !== 0) { fs.rmSync(probe, { force: true }); return false; }
  const got = fs.existsSync(probe) ? fs.statSync(probe).size : 0;
  const h = sha(probe);
  fs.rmSync(probe, { force: true });
  return got === f.size && h === f.sha;
}
function r2put(bucket, f, remoteFlag) {
  const args = ['wrangler', 'r2', 'object', 'put', bucket + '/models/' + f.name,
    '--file', path.join(P.assetsDir, f.name), '--content-type', f.mime];
  if (remoteFlag) args.push('--remote');
  const r = run('npx', args, { timeout: 1800000 });
  const logp = path.join(HERE, 'r25-r2-' + f.name + '.log');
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
  for (const f of R2FILES) {
    if (routeFullOk(f)) {
      logk(f.name + ': sudah terverifikasi lewat rute - lewati');
      r2Done[f.name] = true;
      continue;
    }
    if (!fs.existsSync(path.join(P.assetsDir, f.name)) || sha(path.join(P.assetsDir, f.name)) !== f.sha) {
      logk(f.name + ': belum ada di rute DAN berkas lokal tak siap - tidak bisa unggah');
      r2Done[f.name] = false;
      r2Ok = false;
      continue;
    }
    logk(f.name + ': belum terverifikasi - unggah via wrangler...');
    let putOk = r2put(bucket, f, false);
    let verified = putOk && routeFullOk(f);
    if (!verified && putOk) {
      logk(f.name + ': terunggah tapi rute belum terverifikasi - coba lagi dengan --remote');
      putOk = r2put(bucket, f, true);
      verified = putOk && routeFullOk(f);
    }
    if (!verified) {
      for (let i = 0; i < 3 && !verified; i++) {
        sleep(3000);
        verified = routeFullOk(f);
        if (!verified) logk(f.name + ': tunggu propagasi, coba ulang (' + (i + 2) + '/4)...');
      }
    }
    if (!verified) {
      logk(f.name + ': UNGGAH GAGAL atau verifikasi rute gagal (log r25-r2-' + f.name + '.log)');
      r2Ok = false;
      r2Done[f.name] = false;
    } else {
      logk(f.name + ': terunggah & terverifikasi lewat rute');
      r2Done[f.name] = true;
    }
  }
} else {
  for (const f of R2FILES) r2Done[f.name] = null;
}

// ---- [7] uji asap ------------------------------------------------------------------
line();
log('[7] UJI ASAP' + (SKIP_ASAP ? ' (dilewati R25_SKIP_ASAP=1)' : ''));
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
  logk('GET  /                            -> ' + c1 + (ok1 ? '  OK' : '  GAGAL'));
  if (!ok1) asapNotes.push('GET / bukan 200');
  const pb = bodyOf(BASE + '/api/share/ping');
  const ok2 = pb.includes('"ok":true') && /r17\./i.test(pb);
  logk('GET  /api/share/ping              -> ' + (ok2 ? 'OK (' + (pb.match(/r17\.[0-9]+/) || ['?'])[0] + ')' : 'GAGAL: ' + pb.slice(0, 120)));
  if (!ok2) asapNotes.push('ping tak memuat r17.x');
  const c3 = codeOf(BASE + '/api/uploads/reserve', true);
  const ok3 = c3 === '401' || c3 === '403';
  logk('POST /api/uploads/reserve         -> ' + c3 + (ok3 ? '  OK (terlindungi)' : '  GAGAL'));
  if (!ok3) asapNotes.push('reserve bukan 401/403');
  let c4 = codeOf(BASE + '/api/folders', false);
  if (c4 !== '401' && c4 !== '403') { sleep(5000); c4 = codeOf(BASE + '/api/folders', false); }
  const ok4 = c4 === '401' || c4 === '403';
  logk('GET  /api/folders                 -> ' + c4 + (ok4 ? '  OK (regresi R22 aman)' : '  GAGAL'));
  if (!ok4) asapNotes.push('GET /api/folders bukan 401/403');
  let c5 = codeOf(BASE + '/api/photos/copy', true);
  if (c5 !== '401' && c5 !== '403') { sleep(5000); c5 = codeOf(BASE + '/api/photos/copy', true); }
  const ok5 = c5 === '401' || c5 === '403';
  logk('POST /api/photos/copy             -> ' + c5 + (ok5 ? '  OK (regresi R23 aman)' : '  GAGAL'));
  if (!ok5) asapNotes.push('POST /api/photos/copy bukan 401/403');
  // dfn3-bg.wasm: Range 1 MB + sha prefix + MIME wasm
  const wp = path.join(P.assetsDir, '.asap-dfn3wasm');
  fs.rmSync(wp, { force: true });
  const rm1 = run('curl', ['-s', '--fail', '-r', '0-' + (HEAD_BYTES - 1), '--max-time', '90', '-o', wp, BASE + '/api/models/dfn3-bg.wasm'], { timeout: 120000 });
  const wsz = fs.existsSync(wp) ? fs.statSync(wp).size : 0;
  const wsh = shaHead(wp, HEAD_BYTES + 1);
  const whdr = String((run('curl', ['-s', '-D', '-', '-o', '/dev/null', '-r', '0-1023', '--max-time', '30', BASE + '/api/models/dfn3-bg.wasm'], { timeout: 60000 }) || {}).stdout || '');
  const wmOk = /content-type:\s*application\/wasm/i.test(whdr);
  const ok6 = rm1.status === 0 && wsz === HEAD_BYTES && wsh === R2FILES[0].head && wmOk;
  logk('GET  /api/models/dfn3-bg.wasm R1MB-> ' + (ok6 ? 'OK (prefix sha ' + wsh.slice(0, 8) + ', MIME wasm)' : 'GAGAL (exit ' + rm1.status + ', size ' + wsz + ', mime ' + (wmOk ? 'OK' : 'SALAH') + ')'));
  fs.rmSync(wp, { force: true });
  if (!ok6) { asapNotes.push('dfn3-bg.wasm prefix/MIME tak sesuai'); modelOk = false; }
  // dfn3-model.tar.gz: PENUH (8 MB) sha utuh
  const mp = path.join(P.assetsDir, '.asap-dfn3model');
  fs.rmSync(mp, { force: true });
  const rm2 = run('curl', ['-s', '--fail', '--max-time', '180', '-o', mp, BASE + '/api/models/dfn3-model.tar.gz'], { timeout: 200000 });
  const m2sz = fs.existsSync(mp) ? fs.statSync(mp).size : 0;
  const m2h = sha(mp);
  const ok7 = rm2.status === 0 && m2sz === R2FILES[1].size && m2h === R2FILES[1].sha;
  logk('GET  /api/models/dfn3-model...    -> ' + (ok7 ? 'OK (penuh ' + m2sz + ' byte, sha ' + m2h.slice(0, 8) + ')' : 'GAGAL (exit ' + rm2.status + ', size ' + m2sz + ')'));
  fs.rmSync(mp, { force: true });
  if (!ok7) { asapNotes.push('dfn3-model.tar.gz tidak terunduh utuh via rute'); modelOk = false; }
  // regresi R24: modnet-fp16 prefix 1 MB
  const pp = path.join(P.assetsDir, '.asap-modnet');
  fs.rmSync(pp, { force: true });
  const rm3 = run('curl', ['-s', '--fail', '-r', '0-' + (HEAD_BYTES - 1), '--max-time', '60', '-o', pp, BASE + '/api/models/modnet-fp16.onnx'], { timeout: 90000 });
  const psz = fs.existsSync(pp) ? fs.statSync(pp).size : 0;
  const psh = shaHead(pp, HEAD_BYTES + 1);
  const ok8 = rm3.status === 0 && psz === HEAD_BYTES && psh === '7c75a1c9cd885d0e3a8a3a4382b4e728e5820ed7f5f0a0c01c02f05387eeceb6';
  logk('GET  modnet-fp16 Range 1 MB       -> ' + (ok8 ? 'OK (regresi R24 aman, prefix ' + psh.slice(0, 8) + ')' : 'GAGAL (exit ' + rm3.status + ', size ' + psz + ')'));
  fs.rmSync(pp, { force: true });
  if (!ok8) { asapNotes.push('modnet-fp16.onnx prefix tak sesuai (regresi R24)'); modelOk = false; }
  // regresi R24: ort.min.mjs PENUH + MIME javascript
  const op = path.join(P.assetsDir, '.asap-ort');
  fs.rmSync(op, { force: true });
  const rm4 = run('curl', ['-s', '--fail', '--max-time', '60', '-o', op, BASE + '/api/models/ort.min.mjs'], { timeout: 90000 });
  const o4sz = fs.existsSync(op) ? fs.statSync(op).size : 0;
  const o4h = sha(op);
  const ohdr = String((run('curl', ['-s', '-D', '-', '-o', '/dev/null', '--max-time', '30', BASE + '/api/models/ort.min.mjs'], { timeout: 60000 }) || {}).stdout || '');
  const omOk = /content-type:\s*text\/javascript/i.test(ohdr);
  const ok9 = rm4.status === 0 && o4sz === 367950 && o4h === '0ca19c223d563f244908feb26712f40333980b07576328c8b4a04d132bbf34ad' && omOk;
  logk('GET  /api/models/ort.min.mjs      -> ' + (ok9 ? 'OK (' + o4sz + ' byte, MIME js, regresi R24 aman)' : 'GAGAL (exit ' + rm4.status + ', size ' + o4sz + ', mime ' + (omOk ? 'OK' : 'SALAH') + ')'));
  fs.rmSync(op, { force: true });
  if (!ok9) { asapNotes.push('ort.min.mjs rusak / MIME salah (regresi R24)'); modelOk = false; }
  const c10 = codeOf(BASE + '/api/models/tidak-ada.onnx', false);
  const ok10 = c10 === '404';
  logk('GET  /api/models/tidak-ada.onnx   -> ' + c10 + (ok10 ? '  OK (daftar putih)' : '  GAGAL'));
  if (!ok10) asapNotes.push('model tak dikenal bukan 404');
}

// ---- [8] verdict ---------------------------------------------------------------------
line();
log('[8] VERDICT');
logk('hash models.ts (worker) : ' + sha(P.wmodels));
logk('hash denoise.ts (klien) : ' + sha(P.cDenoise));
logk('pra-state : models ' + st.wmodels + ' / settings ' + st.settings + ' / gs ' + st.gs + ' / denoise ' + st.denoise);
logk('r2        : ' + (SKIP_R2 ? 'dilewati' : R2FILES.map((f) => f.name + '=' + (r2Done[f.name] === true ? 'OK' : r2Done[f.name] === false ? 'GAGAL' : 'lewati')).join(', ')));
logk('asap      : ' + (asapNotes.length ? 'CATATAN: ' + asapNotes.join('; ') : 'semua OK'));
if (!SKIP_R2 && !r2Ok) {
  log('VERDICT: GAGAL (unggah R2) - kode & rute sudah R25 tapi sebagian berkas belum terverifikasi.');
  log('Kirim laporan ini + r25-r2-*.log. Kode TETAP R25 (aman) - cukup jalankan ulang patcher.');
  finish(1);
  process.exit(1);
}
if (!modelOk) {
  log('VERDICT: GAGAL (asap model/mesin) - rute belum menjawab sesuai harapan.');
  log('Kirim laporan ini + r25-deploy.log untuk analisa.');
  finish(1);
  process.exit(1);
}
log(asapNotes.length
  ? 'VERDICT: SUKSES (DENGAN CATATAN) - R25 (BERSIHKAN SUARA) TERPASANG & TERDEPLOY'
  : 'VERDICT: SUKSES - R25 (BERSIHKAN SUARA) TERPASANG & TERDEPLOY');
log('Lanjut: uji manual di HP/laptop (tutup-total app dulu): buka audio ATAU video -> Bersihkan suaranya -> pilih tingkat -> Mulai.');
log('Versi aplikasi kini 2.23 (Pengaturan -> Informasi sistem).');
finish(0);
process.exit(0);
