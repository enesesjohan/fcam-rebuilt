#!/usr/bin/env node
// ============================================================================
// R24 BLOK 2 PATCHER - Potong latar (klien + perluasan hosting worker)
//   [0] Tata letak + gerbang hash 5 side file (payload = sumber kebenaran)
//   [1] Gerbang pra-state:
//         - GUARD worker: index.ts pasca-R24-B1 (d9075cbd) + photocopy R23
//         - GUARD klien : api.ts + copyclip.ts pasca-R23 (bukti basis utuh)
//         - worker/src/models.ts  : basis B1 (c3de35fc) / sudah B2 / asing STOP
//         - settings/GalleryScreen/app.css : basis R23 / sudah R24 / asing STOP
//         - src/lib/cutout.ts     : hilang / sudah / asing STOP
//   [2] Unduh SEBELUM menambal (gagal = VPS tak tersentuh):
//         - tarball onnxruntime-web 1.30.0 dari registry npm (sha digerbang)
//           -> ekstrak 5 berkas mesin ort
//         - modnet-fp16.onnx dari HuggingFace (sha+ukuran digerbang)
//         - birefnet: cek rute dulu; unduh HANYA bila belum ada di R2
//   [3] Pasang 5 berkas (backup .r24b2 keep-first; verify_write sha;
//       rollback bila gagal; cutout.ts berkas baru tanpa cadangan)
//   [4] npm run build (gagal -> rollback berkas run ini)
//   [5] npx wrangler deploy (gagal -> berkas TETAP R24, jalankan ulang)
//   [6] Unggah 7 berkas ke R2 prefix models/ (bucket dari wrangler.jsonc
//       r2_buckets[0]): verifikasi murah lewat rute dulu (sha penuh bila
//       <= 16 MB, prefix 1 MB bila besar) - sudah benar = lewati; else
//       wrangler r2 object put (tanpa flag, lalu adaptif --remote).
//   [7] Uji asap 10 titik: GET /, ping r17.x, reserve 401/403,
//       folders 401/403 (R22), photos/copy 401/403 (R23),
//       modnet-fp16 PENUH sha, ort.min.mjs PENUH sha + MIME js,
//       threaded.wasm prefix, jsep.wasm prefix, model ngawur 404.
//   [8] Verdict + laporan scripts/r24/r24b2-patch-report.txt
//
// Env: R24_BASE (default https://focas.alfurqon.or.id)
//      R24_SKIP_BUILD=1 / R24_SKIP_DEPLOY=1 / R24_SKIP_ASAP=1
//      R24_SKIP_DL=1 (lewati unduh; berkas lokal harus siap)
//      R24_SKIP_R2=1 (lewati unggah R2; hanya untuk pengujian)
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

// ---- hash side file + hash pasca + hash basis ----------------------------
const H = {
  models2: '262dd5ddb6e019f37a43577cc852af0f0f20790370d0feffc89c7a1541ca78c7',        // models-r24b2.ts (side worker)
  cutoutSide: 'a58becbb2b99eec41735413289ee448fe3711d5f32a4038a307370fc3eebfb52',
  settingsPost: 'cd73cc182cdfe369680eecb03f6f627087ce670756370ea328811c41b476b96b',
  gsPost: 'bc74cdcb0c767b1e52b5425a0c9362d8059aaa4f09f9a2615efe1f415965f60e',
  cssPost: '118975dda2661102f54e42cabc80adea1831957215f4b11e1507f9ebb602ace0',
  // basis (keadaan VPS pra-BLOK-2)
  indexR24: 'd9075cbd52dca94fbca044473ac9ecc9eedf68faad45a77d1e9e6bac0b824f6b',
  photocopy: '13141a06258904417ad8c83f97fd4e695386ab1b7de4f34d02771d148f507e71',
  modelsB1: 'c3de35fc65eaa3a5a7259b900ace939f564a3f02c543046ad7e21fa16016f000',
  apiR23: '83f380040eb737fc85f4e486b90f8adf5fcb66e569e76af5985e4354429c5f4d',
  copyclipR23: 'cafa78302710be262872735a07fb20ce28d67a3d3cba22f25f4989fdc63933a3',
  settingsBasis: 'd5322deb660f6153105d41ad0f09915c71a56985d05dda65e95893f44b6504d0',
  gsBasis: 'b4b7349d555bd3f0a8961b020d6b4c6c4235ee3efb2d122001990a5b90643e29',
  cssBasis: '7cb7bd10590f7175c796b03868685b92c977860e7bac59715d97ac03886ff841',
};

// ---- berkas R2: model + mesin ort (semua di prefix models/) ---------------
const HEAD_BYTES = 1048576; // 1 MB pertama utk verifikasi murah berkas besar
const ORT_TGZ = {
  url: 'https://registry.npmjs.org/onnxruntime-web/-/onnxruntime-web-1.30.0.tgz',
  sha: 'd2228df7e4616bc3348bf504ee888f3bec43789a273f0a63f3e68d203ce3bf71',
  size: 33106585,
};
const R2FILES = [
  { name: 'modnet-fp16.onnx', size: 12984781,
    sha: '25f165da9bfd30830a575f1f0490f1acd995975cb349bc02f3d79332e1fe5cf6',
    head: '7c75a1c9cd885d0e3a8a3a4382b4e728e5820ed7f5f0a0c01c02f05387eeceb6',
    full: true, src: 'hf',
    url: 'https://huggingface.co/Xenova/modnet/resolve/main/onnx/model_fp16.onnx', maxTime: 900 },
  { name: 'birefnet-1024-fp16.onnx', size: 114834127,
    sha: '4059896039dfccb0f15b9080ff06d11d90e499449bb045e797055eb8901cf5f4',
    head: 'b0f308aac790506245c7928e1a327453491c494af386f8d8d2397e066bab7638',
    full: false, src: 'hf',
    url: 'https://huggingface.co/jiabins0303/birefnet-lite-1024-webgpu/resolve/main/onnx/model_fp16.onnx', maxTime: 3600, lazy: true },
  { name: 'ort.min.mjs', size: 367950,
    sha: '0ca19c223d563f244908feb26712f40333980b07576328c8b4a04d132bbf34ad', full: true, src: 'tgz' },
  { name: 'ort-wasm-simd-threaded.mjs', size: 24381,
    sha: 'e13f7f94fc51b4ca72b12faeb1ee95f4ace6dfbc8939bc718aabdc0a27c4299b', full: true, src: 'tgz' },
  { name: 'ort-wasm-simd-threaded.jsep.mjs', size: 46851,
    sha: '709853412fd1ffc34247af1e73569227b5b79629c5ca3f59cc39cf7e500e4947', full: true, src: 'tgz' },
  { name: 'ort-wasm-simd-threaded.wasm', size: 14239897,
    sha: '3398c10d07d229bd91b364548e130e0e51a8e5704b88c7c083ebbeb78842dee2',
    head: 'f93204c5d72bdfbde62da33fd01b7817531e7a2b46e043e4624e9221acce0ab6',
    full: true, src: 'tgz' },
  { name: 'ort-wasm-simd-threaded.jsep.wasm', size: 28312028,
    sha: '3ad23231b5bd6d9dda55a7f84606315e0bf35b6750c28ee993c987c54cacab0f',
    head: '9ce5c888b66d800d8f8befb8ca8df6f1149092321bfbec84e12521c9ac45fe7a',
    full: false, src: 'tgz' },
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
  const out = path.join(HERE, 'r24b2-patch-report.txt');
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

// ---- [0] tata letak + gerbang side file --------------------------------------
line();
log('R24 BLOK 2 PATCHER - Potong latar: klien + perluasan hosting worker');
line();
const P = {
  sideModels2: path.join(HERE, 'models-r24b2.ts'),
  sideCutout: path.join(HERE, 'cutout-r24.ts'),
  sideSettings: path.join(HERE, 'settings-r24.ts'),
  sideGS: path.join(HERE, 'galleryscreen-r24.tsx'),
  sideCss: path.join(HERE, 'appcss-r24.css'),
  wmodels: path.join(ROOT, 'worker/src/models.ts'),
  windex: path.join(ROOT, 'worker/src/index.ts'),
  wphotocopy: path.join(ROOT, 'worker/src/photocopy.ts'),
  cApi: path.join(ROOT, 'src/lib/api.ts'),
  cCopyclip: path.join(ROOT, 'src/lib/copyclip.ts'),
  cSettings: path.join(ROOT, 'src/lib/settings.ts'),
  cGS: path.join(ROOT, 'src/screens/GalleryScreen.tsx'),
  cCss: path.join(ROOT, 'src/styles/app.css'),
  cCutout: path.join(ROOT, 'src/lib/cutout.ts'),
  ortTgzDir: path.join(HERE, 'ort-tgz'),
  ortDist: path.join(HERE, 'ort-dist'),
  modelsDir: path.join(HERE, 'models-r24'),
};
for (const k of ['sideModels2', 'sideCutout', 'sideSettings', 'sideGS', 'sideCss', 'windex', 'wphotocopy', 'cApi', 'cCopyclip']) {
  if (!fs.existsSync(P[k])) fail('berkas tidak ada: ' + RP(P[k]));
}
logk('ROOT            : ' + ROOT);
logk('side models2    : ' + sha(P.sideModels2).slice(0, 8));
logk('side cutout     : ' + sha(P.sideCutout).slice(0, 8));
logk('side settings   : ' + sha(P.sideSettings).slice(0, 8));
logk('side gallery    : ' + sha(P.sideGS).slice(0, 8));
logk('side css        : ' + sha(P.sideCss).slice(0, 8));
if (sha(P.sideModels2) !== H.models2) fail('models-r24b2.ts bukan versi R24 BLOK 2 (hash ' + sha(P.sideModels2).slice(0, 8) + ')');
if (sha(P.sideCutout) !== H.cutoutSide) fail('cutout-r24.ts rusak (hash ' + sha(P.sideCutout).slice(0, 8) + ')');
if (sha(P.sideSettings) !== H.settingsPost) fail('settings-r24.ts rusak (hash ' + sha(P.sideSettings).slice(0, 8) + ')');
if (sha(P.sideGS) !== H.gsPost) fail('galleryscreen-r24.tsx rusak (hash ' + sha(P.sideGS).slice(0, 8) + ')');
if (sha(P.sideCss) !== H.cssPost) fail('appcss-r24.css rusak (hash ' + sha(P.sideCss).slice(0, 8) + ')');
log('Gerbang side file LOLOS (5 berkas payload utuh)');

// ---- [1] gerbang pra-state ---------------------------------------------------
line();
log('[1] GERBANG PRA-STATE');
const gi = sha(P.windex);
if (gi !== H.indexR24) {
  logk('worker/src/index.ts = ' + gi.slice(0, 8) + ' (harap pasca-R24-B1 ' + H.indexR24.slice(0, 8) + ')');
  fail('index.ts bukan hasil R24 BLOK 1 - jalankan BLOK 1 dulu, atau kirim laporan ini');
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

function triState(p, basisHash, postHash, label) {
  if (!fs.existsSync(p)) return 'hilang';
  const h = sha(p);
  if (h === basisHash) return 'basis';
  if (h === postHash) return 'sudah';
  logk(label + ' sha = ' + h.slice(0, 16) + ' (tak dikenal)');
  return 'asing';
}
const st = {
  wmodels: triState(P.wmodels, H.modelsB1, H.models2, 'worker/src/models.ts'),
  settings: triState(P.cSettings, H.settingsBasis, H.settingsPost, 'src/lib/settings.ts'),
  gs: triState(P.cGS, H.gsBasis, H.gsPost, 'src/screens/GalleryScreen.tsx'),
  css: triState(P.cCss, H.cssBasis, H.cssPost, 'src/styles/app.css'),
};
st.cutout = !fs.existsSync(P.cCutout) ? 'hilang' : sha(P.cCutout) === H.cutoutSide ? 'sudah' : 'asing';
logk('worker/src/models.ts        : ' + st.wmodels);
logk('src/lib/settings.ts         : ' + st.settings);
logk('src/screens/GalleryScreen   : ' + st.gs);
logk('src/styles/app.css          : ' + st.css);
logk('src/lib/cutout.ts           : ' + st.cutout);
if (st.wmodels === 'asing') fail('worker/src/models.ts tak dikenal - kirim laporan ini');
if (st.settings === 'asing') fail('src/lib/settings.ts tak dikenal - kirim laporan ini');
if (st.gs === 'asing') fail('src/screens/GalleryScreen.tsx tak dikenal - kirim laporan ini');
if (st.css === 'asing') fail('src/styles/app.css tak dikenal - kirim laporan ini');
if (st.cutout === 'asing') fail('src/lib/cutout.ts sudah ada tapi bukan versi R24 - kirim laporan ini');
log('Pra-state LOLOS (models ' + st.wmodels + ' / settings ' + st.settings + ' / gs ' + st.gs + ' / css ' + st.css + ' / cutout ' + st.cutout + ')');

// ---- [2] unduh SEBELUM menambal (gagal = VPS tak tersentuh) ------------------
line();
log('[2] UNDUH MESIN & MODEL' + (SKIP_DL ? ' (dilewati R24_SKIP_DL=1)' : ''));
if (!SKIP_DL) {
  const df = run('df', ['-Pk', ROOT]);
  const ls = String(df.stdout || '').trim().split('\n');
  const freeKb = ls.length >= 2 ? Number(ls[ls.length - 1].split(/\s+/)[3]) : -1;
  if (freeKb > 0) {
    logk('disk bebas: ' + Math.round(freeKb / 1024) + ' MB');
    if (freeKb < 400 * 1024) fail('ruang disk kurang dari 400 MB - kosongkan dulu lalu jalankan ulang');
  } else logk('disk bebas: tidak terbaca (dilewati)');
}
// [2a] tarball ort dari registry npm -> ekstrak 5 berkas dist
fs.mkdirSync(P.ortTgzDir, { recursive: true });
fs.mkdirSync(P.ortDist, { recursive: true });
const ortFilesReady = R2FILES.filter((f) => f.src === 'tgz').every((f) => {
  const p = path.join(P.ortDist, f.name);
  return fs.existsSync(p) && sha(p) === f.sha;
});
if (ortFilesReady) {
  logk('5 berkas mesin ort sudah siap lokal (sha OK) - lewati unduh tarball');
} else if (SKIP_DL) {
  logk('R24_SKIP_DL=1 tapi berkas ort belum siap - unggah R2 akan gagal jujur');
} else {
  const tgzPath = path.join(P.ortTgzDir, 'ort.tgz');
  let ok = false;
  for (let i = 1; i <= 3 && !ok; i++) {
    logk('tarball ort: percobaan unduh ' + i + '...');
    const r = run('curl', ['-fL', '-A', 'riset-fcam/1.0', '--retry', '2', '--connect-timeout', '15',
      '--max-time', '600', '-o', tgzPath, ORT_TGZ.url], { timeout: 720000 });
    if (r.status === 0) {
      const got = fs.existsSync(tgzPath) ? fs.statSync(tgzPath).size : 0;
      const h = sha(tgzPath);
      if (h === ORT_TGZ.sha && got === ORT_TGZ.size) ok = true;
      else logk('tarball ort GAGAL gerbang: size=' + got + ' sha=' + h.slice(0, 8));
    } else logk('tarball ort: curl exit ' + r.status);
    if (!ok && i < 3) sleep(3000);
  }
  if (!ok) fail('unduh tarball ort gagal 3x - VPS belum tersentuh, coba lagi nanti');
  logk('tarball ort OK (sha ' + ORT_TGZ.sha.slice(0, 8) + ') - ekstrak dist...');
  const ex = run('tar', ['-xzf', tgzPath, '-C', P.ortTgzDir]);
  if (ex.status !== 0) fail('ekstrak tarball ort gagal - VPS belum tersentuh');
  for (const f of R2FILES.filter((x) => x.src === 'tgz')) {
    const src = path.join(P.ortTgzDir, 'package', 'dist', f.name);
    const dst = path.join(P.ortDist, f.name);
    if (!fs.existsSync(src)) fail('tarball ort tak memuat dist/' + f.name + ' - VPS belum tersentuh');
    fs.copyFileSync(src, dst);
    if (sha(dst) !== f.sha) fail('berkas ort ' + f.name + ' rusak pasca-ekstrak - VPS belum tersentuh');
    logk('mesin ort siap: ' + f.name + ' (' + f.size + ' byte)');
  }
}
// [2b] model dari HuggingFace (birefnet lazy: hanya bila belum di R2)
fs.mkdirSync(P.modelsDir, { recursive: true });
function routeHeadOk(f) {
  const probe = path.join(P.modelsDir, '.probe-' + f.name);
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
const dlReady = {};
for (const f of R2FILES) {
  if (f.src !== 'hf') continue;
  const dst = path.join(P.modelsDir, f.name);
  if (fs.existsSync(dst) && sha(dst) === f.sha) {
    logk(f.name + ': sudah ada lokal, sha OK - lewati unduh');
    dlReady[f.name] = true;
    continue;
  }
  if (f.lazy && routeHeadOk(f)) {
    logk(f.name + ': sudah terverifikasi di R2 (prefix 1 MB OK) - tak perlu unduh');
    dlReady[f.name] = true;
    continue;
  }
  if (SKIP_DL) {
    logk(f.name + ': R24_SKIP_DL=1 tapi berkas tidak siap - lanjut (unggah R2 akan gagal jujur)');
    dlReady[f.name] = false;
    continue;
  }
  let ok = false;
  for (let i = 1; i <= 3 && !ok; i++) {
    logk(f.name + ': percobaan unduh ' + i + '...');
    const part = dst + '.part';
    fs.rmSync(part, { force: true });
    const r = run('curl', ['-fL', '-A', 'riset-fcam/1.0', '--retry', '2', '--connect-timeout', '15',
      '--max-time', String(f.maxTime), '-o', part, f.url], { timeout: (f.maxTime + 120) * 1000 });
    if (r.status === 0) {
      const got = fs.existsSync(part) ? fs.statSync(part).size : 0;
      const h = sha(part);
      if (h === f.sha && got === f.size) {
        fs.renameSync(part, dst);
        logk(f.name + ' OK: ' + got + ' byte, sha ' + h.slice(0, 8));
        ok = true;
      } else {
        logk(f.name + ' GAGAL gerbang: size=' + got + ' (harap ' + f.size + ') sha=' + h.slice(0, 8));
        fs.rmSync(part, { force: true });
      }
    } else logk(f.name + ': curl exit ' + r.status);
    if (!ok && i < 3) sleep(3000);
  }
  if (!ok) fail('unduh ' + f.name + ' gagal 3x - VPS belum tersentuh, coba lagi nanti');
  dlReady[f.name] = true;
}

// ---- [3] pasang berkas --------------------------------------------------------
line();
log('[3] PASANG BERKAS (R24 BLOK 2 tidak menyentuh D1)');
const BA = '.r24b2';
function backup(p) {
  if (!fs.existsSync(p)) return false;
  const b = p + BA;
  if (!fs.existsSync(b)) fs.copyFileSync(p, b);
  return true;
}
function restore(p) {
  const b = p + BA;
  if (fs.existsSync(b)) { fs.copyFileSync(b, p); logk('  pulih ' + RP(p) + ' -> ' + sha(p).slice(0, 8)); }
  else { fs.rmSync(p, { force: true }); logk('  hapus ' + RP(p) + ' (berkas baru R24, tak ada versi lama)'); }
}
const installs = [
  { dst: P.wmodels, src: P.sideModels2, want: H.models2, tag: 'worker/src/models.ts', state: st.wmodels },
  { dst: P.cSettings, src: P.sideSettings, want: H.settingsPost, tag: 'src/lib/settings.ts', state: st.settings },
  { dst: P.cGS, src: P.sideGS, want: H.gsPost, tag: 'src/screens/GalleryScreen.tsx', state: st.gs },
  { dst: P.cCss, src: P.sideCss, want: H.cssPost, tag: 'src/styles/app.css', state: st.css },
  { dst: P.cCutout, src: P.sideCutout, want: H.cutoutSide, tag: 'src/lib/cutout.ts', state: st.cutout },
];
const changed = [];
for (const it of installs) {
  if (it.state === 'sudah') { logk(it.tag + ' sudah R24 - dilewati'); continue; }
  backup(it.dst);
  fs.copyFileSync(it.src, it.dst);
  changed.push(it);
  logk(it.tag + ' -> R24 (cadangan ' + BA + ')');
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
log('[4] BUILD' + (SKIP_BUILD ? ' (dilewati R24_SKIP_BUILD=1)' : ''));
let buildOk = true;
if (!SKIP_BUILD) {
  const logp = path.join(HERE, 'r24b2-build.log');
  try {
    const r = run('npm', ['run', 'build']);
    fs.writeFileSync(logp, (r.stdout || '') + (r.stderr || ''), 'utf8');
    if (r.status !== 0) throw new Error('exit ' + r.status);
    logk('npm run build OK (log r24b2-build.log)');
  } catch (e) {
    buildOk = false;
    logk('npm run build GAGAL: ' + String(e && e.message ? e.message : e).slice(0, 200) + ' (log r24b2-build.log)');
    if (changed.length) {
      logk('rollback ' + changed.length + ' berkas dari cadangan ' + BA + ':');
      for (const it of changed) restore(it.dst);
    } else logk('tidak ada berkas run ini yang perlu di-rollback');
  }
}
if (!buildOk) fail('build gagal - berkas sudah di-rollback, jalankan ulang setelah kendala beres');

// ---- [5] deploy --------------------------------------------------------------------
line();
log('[5] DEPLOY' + (SKIP_DEPLOY ? ' (dilewati R24_SKIP_DEPLOY=1)' : ''));
let deployOk = true;
if (!SKIP_DEPLOY) {
  const logp = path.join(HERE, 'r24b2-deploy.log');
  try {
    const r = run('npx', ['wrangler', 'deploy']);
    fs.writeFileSync(logp, (r.stdout || '') + (r.stderr || ''), 'utf8');
    if (r.status !== 0) throw new Error('exit ' + r.status);
    logk('npx wrangler deploy OK (log r24b2-deploy.log)');
  } catch (e) {
    deployOk = false;
    logk('npx wrangler deploy GAGAL: ' + String(e && e.message ? e.message : e).slice(0, 200) + ' (log r24b2-deploy.log)');
    logk('berkas TETAP R24 (kode sudah lolos build) - jalankan ulang patcher (idempoten) setelah kendala beres');
  }
}
if (!deployOk) {
  log('VERDICT: GAGAL (deploy) - berkas TETAP R24, jalankan ulang patcher (idempoten).');
  finish(1);
  process.exit(1);
}

// ---- [6] unggah model & mesin ke R2 ---------------------------------------------
line();
log('[6] UNGGAH MODEL & MESIN KE R2' + (SKIP_R2 ? ' (dilewati R24_SKIP_R2=1)' : ''));
function routeFullOk(f) {
  const probe = path.join(P.modelsDir, '.full-' + f.name);
  fs.rmSync(probe, { force: true });
  const r = run('curl', ['-s', '--fail', '--max-time', f.size > 20 * 1048576 ? '120' : '180',
    '-o', probe, baseUrl() + '/api/models/' + f.name], { timeout: 200000 });
  if (r.status !== 0) { fs.rmSync(probe, { force: true }); return false; }
  const got = fs.existsSync(probe) ? fs.statSync(probe).size : 0;
  const h = sha(probe);
  fs.rmSync(probe, { force: true });
  return got === f.size && h === f.sha;
}
function routeOk(f) { return f.full ? routeFullOk(f) : routeHeadOk(f); }
function localPath(f) {
  if (f.src === 'tgz') return path.join(P.ortDist, f.name);
  return path.join(P.modelsDir, f.name);
}
function r2put(bucket, f, remoteFlag) {
  const args = ['wrangler', 'r2', 'object', 'put', bucket + '/models/' + f.name,
    '--file', localPath(f), '--content-type', f.src === 'tgz'
      ? (f.name.endsWith('.wasm') ? 'application/wasm' : 'text/javascript')
      : 'application/octet-stream'];
  if (remoteFlag) args.push('--remote');
  const r = run('npx', args, { timeout: 1800000 });
  const logp = path.join(HERE, 'r24b2-r2-' + f.name + '.log');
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
    if (routeOk(f)) {
      logk(f.name + ': sudah terverifikasi lewat rute - lewati');
      r2Done[f.name] = true;
      continue;
    }
    if (!fs.existsSync(localPath(f)) || sha(localPath(f)) !== f.sha) {
      logk(f.name + ': belum ada di rute DAN berkas lokal tak siap - tidak bisa unggah');
      r2Done[f.name] = false;
      r2Ok = false;
      continue;
    }
    logk(f.name + ': belum terverifikasi - unggah via wrangler...');
    let putOk = r2put(bucket, f, false);
    let verified = putOk && routeOk(f);
    if (!verified && putOk) {
      logk(f.name + ': terunggah tapi rute belum terverifikasi - coba lagi dengan --remote');
      putOk = r2put(bucket, f, true);
      verified = putOk && routeOk(f);
    }
    if (!verified) {
      for (let i = 0; i < 3 && !verified; i++) {
        sleep(3000);
        verified = routeOk(f);
        if (!verified) logk(f.name + ': tunggu propagasi, coba ulang (' + (i + 2) + '/4)...');
      }
    }
    if (!verified) {
      logk(f.name + ': UNGGAH GAGAL atau verifikasi rute gagal (log r24b2-r2-' + f.name + '.log)');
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
  // model HP baru: modnet-fp16 PENUH (13 MB) - sha utuh
  const mn = R2FILES[0];
  const mp = path.join(P.modelsDir, '.asap-' + mn.name);
  fs.rmSync(mp, { force: true });
  const rm1 = run('curl', ['-s', '--fail', '--max-time', '180', '-o', mp, BASE + '/api/models/' + mn.name], { timeout: 200000 });
  const m1sz = fs.existsSync(mp) ? fs.statSync(mp).size : 0;
  const m1h = sha(mp);
  const ok6 = rm1.status === 0 && m1sz === mn.size && m1h === mn.sha;
  logk('GET  /api/models/modnet-fp16...   -> ' + (ok6 ? 'OK (penuh ' + m1sz + ' byte, sha ' + m1h.slice(0, 8) + ')' : 'GAGAL (exit ' + rm1.status + ', size ' + m1sz + ')'));
  fs.rmSync(mp, { force: true });
  if (!ok6) { asapNotes.push('modnet-fp16.onnx tidak terunduh utuh via rute'); modelOk = false; }
  // mesin ort: ort.min.mjs PENUH + header MIME javascript
  const om = R2FILES[2];
  const op = path.join(P.modelsDir, '.asap-' + om.name);
  fs.rmSync(op, { force: true });
  const rm2 = run('curl', ['-s', '--fail', '--max-time', '60', '-o', op, BASE + '/api/models/' + om.name], { timeout: 90000 });
  const o2sz = fs.existsSync(op) ? fs.statSync(op).size : 0;
  const o2h = sha(op);
  const hdr = String((run('curl', ['-s', '-D', '-', '-o', '/dev/null', '--max-time', '30', BASE + '/api/models/' + om.name], { timeout: 60000 }) || {}).stdout || '');
  const mimeOk = /content-type:\s*text\/javascript/i.test(hdr);
  const ok7 = rm2.status === 0 && o2sz === om.size && o2h === om.sha && mimeOk;
  logk('GET  /api/models/ort.min.mjs      -> ' + (ok7 ? 'OK (' + o2sz + ' byte, MIME js)' : 'GAGAL (exit ' + rm2.status + ', size ' + o2sz + ', mime ' + (mimeOk ? 'OK' : 'SALAH') + ')'));
  fs.rmSync(op, { force: true });
  if (!ok7) { asapNotes.push('ort.min.mjs rusak / MIME bukan text/javascript'); modelOk = false; }
  // wasm: prefix 1 MB (murah)
  const wp = path.join(P.modelsDir, '.asap-wasmcheck');
  fs.rmSync(wp, { force: true });
  const rm3 = run('curl', ['-s', '--fail', '-r', '0-' + (HEAD_BYTES - 1), '--max-time', '60', '-o', wp, BASE + '/api/models/ort-wasm-simd-threaded.wasm'], { timeout: 90000 });
  const wsz = fs.existsSync(wp) ? fs.statSync(wp).size : 0;
  const wsh = shaHead(wp, HEAD_BYTES + 1);
  const wspec = R2FILES[5];
  const ok8 = rm3.status === 0 && wsz === HEAD_BYTES && wsh === wspec.head;
  logk('GET  ort-wasm...wasm Range 1 MB    -> ' + (ok8 ? 'OK (prefix sha ' + wsh.slice(0, 8) + ')' : 'GAGAL (exit ' + rm3.status + ', size ' + wsz + ')'));
  fs.rmSync(wp, { force: true });
  if (!ok8) { asapNotes.push('ort-wasm-simd-threaded.wasm prefix tak sesuai'); modelOk = false; }
  const jp = path.join(P.modelsDir, '.asap-jsepcheck');
  fs.rmSync(jp, { force: true });
  const rm4 = run('curl', ['-s', '--fail', '-r', '0-' + (HEAD_BYTES - 1), '--max-time', '60', '-o', jp, BASE + '/api/models/ort-wasm-simd-threaded.jsep.wasm'], { timeout: 90000 });
  const jsz = fs.existsSync(jp) ? fs.statSync(jp).size : 0;
  const jsh = shaHead(jp, HEAD_BYTES + 1);
  const jspec = R2FILES[6];
  const ok9 = rm4.status === 0 && jsz === HEAD_BYTES && jsh === jspec.head;
  logk('GET  jsep.wasm Range 1 MB          -> ' + (ok9 ? 'OK (prefix sha ' + jsh.slice(0, 8) + ')' : 'GAGAL (exit ' + rm4.status + ', size ' + jsz + ')'));
  fs.rmSync(jp, { force: true });
  if (!ok9) { asapNotes.push('jsep.wasm prefix tak sesuai'); modelOk = false; }
  const c10 = codeOf(BASE + '/api/models/tidak-ada.onnx', false);
  const ok10 = c10 === '404';
  logk('GET  /api/models/tidak-ada.onnx   -> ' + c10 + (ok10 ? '  OK (daftar putih)' : '  GAGAL'));
  if (!ok10) asapNotes.push('model tak dikenal bukan 404');
}

// ---- [8] verdict ---------------------------------------------------------------------
line();
log('[8] VERDICT');
logk('hash models.ts (worker) : ' + sha(P.wmodels));
logk('hash cutout.ts (klien)  : ' + sha(P.cCutout));
logk('pra-state : models ' + st.wmodels + ' / settings ' + st.settings + ' / gs ' + st.gs + ' / css ' + st.css + ' / cutout ' + st.cutout);
logk('r2        : ' + (SKIP_R2 ? 'dilewati' : R2FILES.map((f) => f.name + '=' + (r2Done[f.name] === true ? 'OK' : r2Done[f.name] === false ? 'GAGAL' : 'lewati')).join(', ')));
logk('asap      : ' + (asapNotes.length ? 'CATATAN: ' + asapNotes.join('; ') : 'semua OK'));
if (!SKIP_R2 && !r2Ok) {
  log('VERDICT: GAGAL (unggah R2) - kode & rute sudah R24 tapi sebagian berkas belum terverifikasi.');
  log('Kirim laporan ini + r24b2-r2-*.log. Kode TETAP R24 (aman) - cukup jalankan ulang patcher.');
  finish(1);
  process.exit(1);
}
if (!modelOk) {
  log('VERDICT: GAGAL (asap model/mesin) - rute belum menjawab sesuai harapan.');
  log('Kirim laporan ini + r24b2-deploy.log untuk analisa.');
  finish(1);
  process.exit(1);
}
log(asapNotes.length
  ? 'VERDICT: SUKSES (DENGAN CATATAN) - R24 BLOK 2 (POTONG LATAR) TERPASANG & TERDEPLOY'
  : 'VERDICT: SUKSES - R24 BLOK 2 (POTONG LATAR) TERPASANG & TERDEPLOY');
log('Lanjut: uji manual di HP/laptop (tutup-total app dulu): pilih foto -> Potong latar -> Mulai.');
log('Versi aplikasi kini 2.22 (Pengaturan -> Informasi sistem).');
finish(0);
process.exit(0);
