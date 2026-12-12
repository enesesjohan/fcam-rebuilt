#!/usr/bin/env node
// ============================================================================
// R28 PATCHER - Perbaikan mesin Pencarian Pintar (R27 rusak di perangkat nyata)
//   [0] Tata letak + gerbang hash 3 side file (payload = sumber kebenaran)
//   [1] Gerbang pra-state:
//         - GUARD worker: index.ts pasca-R24-B1 + photocopy R23
//         - GUARD klien : api.ts + copyclip.ts pasca-R23, audiostudio.ts +
//           types.ts (basis R20-R22), app.css pasca-R24-B2, cutout.ts
//           pasca-R24-B2, denoise.ts pasca-R25, GalleryScreen.tsx
//           pasca-R27 (implisit R26+R27 terpasang — R28 TIDAK menyentuh GS;
//           ocr.ts tidak digerbang terpisah: artefak R26 tak dipegang
//           sandbox dan GS pasca-R27 mengimpor ocr.ts -> transitif)
//         - worker/src/models.ts : basis R27 (26a43802) / sudah R28 / asing
//         - settings.ts          : basis R27 2.25 / sudah R28 2.26 / asing
//         - src/lib/semantic.ts  : basis R27 (1da517c3) / sudah R28 / asing
//   [2] Unduh 2 aset SEBELUM menambal (gagal = VPS tak tersentuh):
//         - ort-wasm-simd-threaded.asyncify.mjs  53 KB (perekat modul ORT)
//         - ort-wasm-simd-threaded.asyncify.wasm 26,8 MB (binary wasm ORT)
//         Keduanya dari onnxruntime-web 1.30.0 (SAMA dgn versi ORT yang
//         ter-embed di transformers.js 4.3.1). Mirror: jsdelivr + unpkg +
//         tarball npm registry. Lewati bila berkas lokal sha OK atau rute
//         R2 sudah terverifikasi (wasm > 20 MB diverifikasi Range 1 MB).
//   [3] Pasang 3 berkas (backup .r28 keep-first; verify_write sha; rollback
//       bila gagal). GalleryScreen/app.css/index.ts TIDAK disentuh.
//   [4] npm run build (gagal -> rollback berkas run ini)
//   [5] npx wrangler deploy (gagal -> berkas tetap R28, jalankan ulang)
//   [6] Unggah 2 aset ke R2 (put adaptif --remote; verifikasi via rute;
//       putih di atas: nama datar models/<nama> sesuai daftar putih)
//   [7] Uji asap: dasar (ping/reserve/folders/copy) + regresi R24 (modnet
//       Range, ort.min.mjs penuh) + R25 (dfn3 Range + model penuh) + R26
//       (4 aset tesseract penuh) + R27 (transformers + 4 aset e5) + R28
//       (asyncify.mjs penuh + asyncify.wasm Range 1 MB; whitelist 404).
//   [8] Verdict jujur + laporan r28-patch-report.txt.
// ============================================================================
import { spawnSync } from 'node:child_process';
import crypto from 'node:crypto';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const HERE = path.dirname(fileURLToPath(import.meta.url));   // scripts/r28
const ROOT = path.resolve(HERE, '..', '..');                 // akar proyek
const SKIP_BUILD = process.env.R28_SKIP_BUILD === '1';
const SKIP_DEPLOY = process.env.R28_SKIP_DEPLOY === '1';
const SKIP_ASAP = process.env.R28_SKIP_ASAP === '1';
const SKIP_DL = process.env.R28_SKIP_DL === '1';
const SKIP_R2 = process.env.R28_SKIP_R2 === '1';

// ---- hash side file + hash pasca + hash basis ----------------------------
const H = {
  modelsSide: '7dd1d67d583e4a2f314c343928d310743b08ff0ebd3c62d75416af31545b2a9f',        // models-r28.ts (side worker)
  semanticSide: 'bbe85f0fe79f386073044f2d03e57c6f6eec011ce59fc345eb367d76f623b5d9',      // semantic-r28.ts (side klien)
  settingsPost: '12675ae3c31d5839d669a83bedc8a6d52ec4f59bcf3e76a0f79e81f5e2a3d8ea',      // settings-r28.ts (2.26)
  // basis (keadaan VPS pasca-R27)
  modelsBasis: '26a4380291f384c17a1a02859936c05915f5fec66a432ae7e7b87a96e1581d87',       // models-r27.ts (deployed R27)
  semanticBasis: '1da517c3d1788949d7f23025a307ce843d5a39f49022c4822f06f2f4f2b68087',     // semantic-r27.ts (deployed R27)
  settingsBasis: '7991803562fa47ad00b6762ce80a5023b1827cf69757710b9422b994c1f691d7',     // settings R27 (2.25)
  // GUARD berkas yang TIDAK disentuh R28
  indexR24: 'd9075cbd52dca94fbca044473ac9ecc9eedf68faad45a77d1e9e6bac0b824f6b',
  photocopy: '13141a06258904417ad8c83f97fd4e695386ab1b7de4f34d02771d148f507e71',
  apiR23: '83f380040eb737fc85f4e486b90f8adf5fcb66e569e76af5985e4354429c5f4d',
  copyclipR23: 'cafa78302710be262872735a07fb20ce28d67a3d3cba22f25f4989fdc63933a3',
  audiostudio: 'bda8c6d190b945d092deab6e82be407d3055cff994e88cd2b722a7e248559123',
  typesR22: '7a29692ec449db2291f599dabc8d6dafacbb62bb0237c358c19dcb995c32a6f7',
  cssB2: '118975dda2661102f54e42cabc80adea1831957215f4b11e1507f9ebb602ace0',
  cutoutB2: 'a58becbb2b99eec41735413289ee448fe3711d5f32a4038a307370fc3eebfb52',
  denoiseR25: 'd3e236a95390dd2bc4f1cbd5240cf465834fadc2489cb525d3d65433a8e13d3b',
  gsR27: 'fa1c2cd9ed19154dec3115d20eb02f240f68687f17e8e12652120e7884f39530',
};

// ---- berkas R2 baru R28: wasm ORT 1.30 varian ASYNCIFY --------------------
// diminta transformers.js 4.3.1 saat memuat backend wasm — BERBEDA dari
// varian non-asyncify R24. Sumber: onnxruntime-web@1.30.0 (dist npm).
const ORTPKG = 'https://cdn.jsdelivr.net/npm/onnxruntime-web@1.30.0/dist/';
const ORTUNPKG = 'https://unpkg.com/onnxruntime-web@1.30.0/dist/';
const ORTTGZ = 'https://registry.npmjs.org/onnxruntime-web/-/onnxruntime-web-1.30.0.tgz';
const BIG = 20 * 1048576; // di atas ini: diverifikasi via Range, bukan GET penuh
const R2FILES = [
  { name: 'ort-wasm-simd-threaded.asyncify.mjs', size: 53057, mime: 'text/javascript',
    sha: '3d1c85995364bb643302fc6fd877a0c3ba5ae72401815e0f24828a53d9191e28',
    urls: [
      { url: ORTPKG + 'ort-wasm-simd-threaded.asyncify.mjs' },
      { url: ORTUNPKG + 'ort-wasm-simd-threaded.asyncify.mjs' },
      { url: ORTTGZ, inner: 'package/dist/ort-wasm-simd-threaded.asyncify.mjs' },
    ], maxTime: 300 },
  { name: 'ort-wasm-simd-threaded.asyncify.wasm', size: 26781914, mime: 'application/wasm',
    sha: '39f9f0894d478800487ed9f7dbe92618498db320cf55c8e3d89adff8dce658da',
    headSha: 'd94a2893d0dcadd01ef41cbce1aab99a639c95add4207237402b4ac4ef11d1ff', // sha 1 MB pertama
    urls: [
      { url: ORTPKG + 'ort-wasm-simd-threaded.asyncify.wasm' },
      { url: ORTUNPKG + 'ort-wasm-simd-threaded.asyncify.wasm' },
      { url: ORTTGZ, inner: 'package/dist/ort-wasm-simd-threaded.asyncify.wasm' },
    ], maxTime: 1800 },
];

// ---- aset R26 utk regresi asap (4 aset OCR, penuh + MIME) ------------------
const T26 = [
  { name: 'tesseract.esm.min.js', size: 63220, mime: 'text/javascript',
    sha: '64871d76c75609fd5413b88a8171e2ef40deedd77d5875ba23df104b2d05eb29' },
  { name: 'tesseract-worker.js', size: 111307, mime: 'text/javascript',
    sha: '576b7df7e3393e137e51849357c9adb53fe7ac1bb69bfa06cf3d61520f182c6d' },
  { name: 'tesseract-core-simd-lstm.wasm.js', size: 3899472, mime: 'text/javascript',
    sha: 'c58b46a4c796c0b8afccf77591d5b875b6896b45d402bbce8caa6f5362447b38' },
  { name: 'ind.traineddata.gz', size: 1194182, mime: 'application/gzip',
    sha: 'a8896d2f584a5baae73d658b86b765acc7b15b7ba05e014f62b1a2a23b699a91' },
];

// ---- aset R27 utk regresi asap (transformers + e5) -------------------------
const T27 = [
  { name: 'transformers.min.js', size: 586230, mime: 'text/javascript',
    sha: '8d6716d9086f57c30a4bf367dba61b887593573c770c454465e8019b2703e743' },
  { name: 'e5/config.json', size: 658, mime: 'application/json',
    sha: 'cb99455288675345e1a4f411438d5d0adbba5fbd3a67ea4fb03c015433b996c1' },
  { name: 'e5/tokenizer_config.json', size: 443, mime: 'application/json',
    sha: 'a1d6bc8734a6f635dc158508bef000f8e2e5a759c7d92f984b2c86e5ff53425b' },
  { name: 'e5/tokenizer.json', size: 17082730, mime: 'application/json',
    sha: '0b44a9d7b51c3c62626640cda0e2c2f70fdacdc25bbbd68038369d14ebdf4c39' },
  { name: 'e5/onnx/model_quantized.onnx', size: 118308185, mime: 'application/octet-stream',
    sha: 'f80102d3f2a1229f387d3c81909990d8945513e347b0eab049f7de3c6f98c193',
    headSha: '6b8f1e5cb7bbba8b7931b7b697004c356b108f1144858ee0ce8ab31060d43080' },
];

// ---- util ------------------------------------------------------------------
const report = [];
function log(s) { console.log(s); report.push(s); }
function logk(s) { console.log('  ' + s); report.push('  ' + s); }
function line() { log('='.repeat(72)); }
function sha(p) {
  return fs.existsSync(p) ? crypto.createHash('sha256').update(fs.readFileSync(p)).digest('hex') : '';
}
const RP = (p) => path.relative(ROOT, p);
function finish(code) {
  const out = path.join(HERE, 'r28-patch-report.txt');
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
  let b = process.env.R28_BASE || 'https://focas.alfurqon.or.id';
  if (b.endsWith('/')) b = b.slice(0, -1);
  return b;
}

// ---- [0] tata letak + gerbang side file --------------------------------------
line();
log('R28 PATCHER - Perbaikan mesin Pencarian Pintar (semantik e5, R27 -> R28)');
line();
const P = {
  sideModels: path.join(HERE, 'models-r28.ts'),
  sideSemantic: path.join(HERE, 'semantic-r28.ts'),
  sideSettings: path.join(HERE, 'settings-r28.ts'),
  wmodels: path.join(ROOT, 'worker/src/models.ts'),
  windex: path.join(ROOT, 'worker/src/index.ts'),
  wphotocopy: path.join(ROOT, 'worker/src/photocopy.ts'),
  cApi: path.join(ROOT, 'src/lib/api.ts'),
  cCopyclip: path.join(ROOT, 'src/lib/copyclip.ts'),
  cAudiostudio: path.join(ROOT, 'src/lib/audiostudio.ts'),
  cTypes: path.join(ROOT, 'src/lib/types.ts'),
  cCss: path.join(ROOT, 'src/styles/app.css'),
  cCutout: path.join(ROOT, 'src/lib/cutout.ts'),
  cDenoise: path.join(ROOT, 'src/lib/denoise.ts'),
  cSettings: path.join(ROOT, 'src/lib/settings.ts'),
  cGS: path.join(ROOT, 'src/screens/GalleryScreen.tsx'),
  cSemantic: path.join(ROOT, 'src/lib/semantic.ts'),
  assetsDir: path.join(HERE, 'assets-r28'),
};
for (const k of ['sideModels', 'sideSemantic', 'sideSettings', 'windex', 'wphotocopy', 'cApi', 'cCopyclip', 'cAudiostudio', 'cTypes', 'cCss', 'cCutout', 'cDenoise', 'cGS']) {
  if (!fs.existsSync(P[k])) fail('berkas tidak ada: ' + RP(P[k]));
}
logk('ROOT            : ' + ROOT);
logk('side models     : ' + sha(P.sideModels).slice(0, 8));
logk('side semantic   : ' + sha(P.sideSemantic).slice(0, 8));
logk('side settings   : ' + sha(P.sideSettings).slice(0, 8));
if (sha(P.sideModels) !== H.modelsSide) fail('models-r28.ts bukan versi R28 (hash ' + sha(P.sideModels).slice(0, 8) + ')');
if (sha(P.sideSemantic) !== H.semanticSide) fail('semantic-r28.ts rusak (hash ' + sha(P.sideSemantic).slice(0, 8) + ')');
if (sha(P.sideSettings) !== H.settingsPost) fail('settings-r28.ts rusak (hash ' + sha(P.sideSettings).slice(0, 8) + ')');
log('Gerbang side file LOLOS (3 berkas payload utuh)');

// ---- [1] gerbang pra-state ---------------------------------------------------
line();
log('[1] GERBANG PRA-STATE');
const gi = sha(P.windex);
if (gi !== H.indexR24) {
  logk('worker/src/index.ts = ' + gi.slice(0, 8) + ' (harap pasca-R24-B1 ' + H.indexR24.slice(0, 8) + ')');
  fail('index.ts bukan hasil R24 BLOK 1 - jalankan R24 dulu, atau kirim laporan ini');
}
logk('GUARD index.ts pasca-R24-B1 OK (' + gi.slice(0, 8) + ') - R28 TIDAK menyentuh index.ts');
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
if (gau !== H.audiostudio) fail('src/lib/audiostudio.ts tak dikenal (' + gau.slice(0, 8) + ', harap ' + H.audiostudio.slice(0, 8) + ' basis R20-R22) - kirim laporan ini');
logk('GUARD audiostudio.ts basis OK (' + gau.slice(0, 8) + ')');
const gt = sha(P.cTypes);
if (gt !== H.typesR22) fail('src/lib/types.ts tak dikenal (' + gt.slice(0, 8) + ', harap ' + H.typesR22.slice(0, 8) + ') - kirim laporan ini');
logk('GUARD types.ts basis OK (' + gt.slice(0, 8) + ')');
const gcs = sha(P.cCss);
if (gcs !== H.cssB2) fail('src/styles/app.css bukan pasca-R24-B2 (' + gcs.slice(0, 8) + ') - R28 tidak menambal css; kirim laporan ini');
logk('GUARD app.css pasca-R24-B2 OK (R28 TIDAK menyentuh css)');
const gco = sha(P.cCutout);
if (gco !== H.cutoutB2) fail('src/lib/cutout.ts bukan pasca-R24-B2 (' + gco.slice(0, 8) + ') - kirim laporan ini');
logk('GUARD cutout.ts pasca-R24-B2 OK');
const gdn = sha(P.cDenoise);
if (gdn !== H.denoiseR25) fail('src/lib/denoise.ts bukan pasca-R25 (' + gdn.slice(0, 8) + ') - kirim laporan ini');
logk('GUARD denoise.ts pasca-R25 OK (' + gdn.slice(0, 8) + ')');
const ggs = sha(P.cGS);
if (ggs !== H.gsR27) fail('src/screens/GalleryScreen.tsx bukan pasca-R27 (' + ggs.slice(0, 8) + ', harap ' + H.gsR27.slice(0, 8) + ') - R28 TIDAK menyentuh GalleryScreen; kirim laporan ini');
logk('GUARD GalleryScreen.tsx pasca-R27 OK (' + ggs.slice(0, 8) + ') - R28 TIDAK menyentuh GS (API semantic.ts kompatibel)');

function triState(p, basisHash, postHash, label) {
  if (!fs.existsSync(p)) return 'hilang';
  const h = sha(p);
  if (h === basisHash) return 'basis';
  if (h === postHash) return 'sudah';
  logk(label + ' sha = ' + h.slice(0, 16) + ' (tak dikenal)');
  return 'asing';
}
const st = {
  wmodels: triState(P.wmodels, H.modelsBasis, H.modelsSide, 'worker/src/models.ts'),
  settings: triState(P.cSettings, H.settingsBasis, H.settingsPost, 'src/lib/settings.ts'),
  semantic: triState(P.cSemantic, H.semanticBasis, H.semanticSide, 'src/lib/semantic.ts'),
};
logk('worker/src/models.ts        : ' + st.wmodels);
logk('src/lib/settings.ts         : ' + st.settings);
logk('src/lib/semantic.ts         : ' + st.semantic);
if (st.wmodels === 'asing') fail('worker/src/models.ts tak dikenal - kirim laporan ini');
if (st.settings === 'asing') fail('src/lib/settings.ts tak dikenal - kirim laporan ini');
if (st.semantic === 'asing') fail('src/lib/semantic.ts tak dikenal - kirim laporan ini');
log('Pra-state LOLOS (models ' + st.wmodels + ' / settings ' + st.settings + ' / semantic ' + st.semantic + ')');

// ---- verifikasi rute --------------------------------------------------------
// > 20 MB  : Range 1 MB + prefix sha + content-range total + MIME (murah)
// <= 20 MB : GET penuh + sha (utk berkas kecil, teliti)
const HEAD_BYTES = 1048576;
function routeFullOk(f) {
  const probe = path.join(P.assetsDir, '.full-' + f.name.replace(/\//g, '_'));
  fs.rmSync(probe, { force: true });
  const r = run('curl', ['-s', '--fail', '--max-time', '180',
    '-o', probe, baseUrl() + '/api/models/' + f.name], { timeout: 240000 });
  if (r.status !== 0) { fs.rmSync(probe, { force: true }); return false; }
  const got = fs.existsSync(probe) ? fs.statSync(probe).size : 0;
  const h = sha(probe);
  fs.rmSync(probe, { force: true });
  return got === f.size && h === f.sha;
}
function routeHeadOk(f) {
  const body = path.join(P.assetsDir, '.head-' + f.name.replace(/\//g, '_'));
  const hdr = body + '.hdr';
  fs.rmSync(body, { force: true }); fs.rmSync(hdr, { force: true });
  const r = run('curl', ['-s', '--fail', '-r', '0-' + (HEAD_BYTES - 1), '-D', hdr,
    '--max-time', '240', '-o', body, baseUrl() + '/api/models/' + f.name], { timeout: 300000 });
  if (r.status !== 0) { fs.rmSync(body, { force: true }); fs.rmSync(hdr, { force: true }); return false; }
  const got = fs.existsSync(body) ? fs.statSync(body).size : 0;
  const h = sha(body);
  const hd = fs.existsSync(hdr) ? fs.readFileSync(hdr, 'utf8') : '';
  const cr = /content-range:\s*bytes\s+(\d+)-(\d+)\/(\d+)/i.exec(hd) || [];
  const total = cr.length ? Number(cr[3]) : -1;
  const mm = /content-type:\s*([^\r\n;]+)/i.exec(hd);
  const mime = mm ? mm[1].trim().toLowerCase() : '';
  fs.rmSync(body, { force: true }); fs.rmSync(hdr, { force: true });
  return got === HEAD_BYTES && h === f.headSha && total === f.size && mime === f.mime;
}
function routeOk(f) { return f.size > BIG ? routeHeadOk(f) : routeFullOk(f); }

// ---- [2] unduh aset SEBELUM menambal (gagal = VPS tak tersentuh) ------------
line();
log('[2] UNDUH 2 ASET R28 (wasm ORT 1.30 asyncify utk transformers.js)' + (SKIP_DL ? ' (dilewati R28_SKIP_DL=1)' : ''));
if (!SKIP_DL) {
  const df = run('df', ['-Pk', ROOT]);
  const ls = String(df.stdout || '').trim().split('\n');
  const freeKb = ls.length >= 2 ? Number(ls[ls.length - 1].split(/\s+/)[3]) : -1;
  if (freeKb > 0) {
    logk('disk bebas: ' + Math.round(freeKb / 1024) + ' MB');
    if (freeKb < 200 * 1024) fail('ruang disk kurang dari 200 MB - kosongkan dulu lalu jalankan ulang');
  } else logk('disk bebas: tidak terbaca (dilewati)');
}
fs.mkdirSync(P.assetsDir, { recursive: true });
const dlReady = {};
for (const f of R2FILES) {
  const dst = path.join(P.assetsDir, f.name);
  fs.mkdirSync(path.dirname(dst), { recursive: true });
  if (fs.existsSync(dst) && sha(dst) === f.sha) {
    logk(f.name + ': sudah ada lokal, sha OK - lewati unduh');
    dlReady[f.name] = true;
    continue;
  }
  if (routeOk(f)) {
    logk(f.name + ': sudah terverifikasi di R2 - tak perlu unduh');
    dlReady[f.name] = true;
    continue;
  }
  if (SKIP_DL) {
    logk(f.name + ': R28_SKIP_DL=1 tapi berkas tidak siap - lanjut (unggah R2 akan gagal jujur)');
    dlReady[f.name] = false;
    continue;
  }
  let ok = false;
  for (let round = 1; round <= 2 && !ok; round++) {
    for (const cand of f.urls) {
      const host = cand.url.split('/')[2];
      const via = cand.inner ? 'tarball npm (' + cand.inner + ')' : 'langsung';
      logk(f.name + ': percobaan r' + round + ' dari ' + host + ' ' + via + '...');
      const part = dst + '.part';
      fs.rmSync(part, { force: true });
      const r = run('curl', ['-fL', '-A', 'riset-fcam/1.0', '--retry', '1', '--connect-timeout', '15',
        '--max-time', String(f.maxTime), '-o', part, cand.url], { timeout: (f.maxTime + 120) * 1000 });
      if (r.status !== 0) { logk(f.name + ': curl exit ' + r.status); sleep(2000); continue; }
      let kandidat = part;
      if (cand.inner) {
        // tarball: ekstrak lalu ambil berkas di dalamnya
        const xdir = dst + '.x';
        fs.rmSync(xdir, { recursive: true, force: true });
        fs.mkdirSync(xdir, { recursive: true });
        const tx = run('tar', ['-xzf', part, '-C', xdir]);
        if (tx.status !== 0) {
          logk(f.name + ': tar gagal exit ' + tx.status + ' - mirror dilewati');
          fs.rmSync(xdir, { recursive: true, force: true }); fs.rmSync(part, { force: true });
          sleep(2000); continue;
        }
        const innerPath = path.join(xdir, ...cand.inner.split('/'));
        if (!fs.existsSync(innerPath)) {
          logk(f.name + ': ' + cand.inner + ' tak ada dalam tarball - mirror dilewati');
          fs.rmSync(xdir, { recursive: true, force: true }); fs.rmSync(part, { force: true });
          sleep(2000); continue;
        }
        fs.copyFileSync(innerPath, dst + '.inner');
        fs.rmSync(xdir, { recursive: true, force: true });
        fs.rmSync(part, { force: true });
        kandidat = dst + '.inner';
      }
      const got = fs.existsSync(kandidat) ? fs.statSync(kandidat).size : 0;
      const h = sha(kandidat);
      if (h === f.sha && got === f.size) {
        fs.renameSync(kandidat, dst);
        logk(f.name + ' OK: ' + got + ' byte, sha ' + h.slice(0, 8));
        ok = true;
        break;
      }
      logk(f.name + ' GAGAL gerbang: size=' + got + ' (harap ' + f.size + ') sha=' + h.slice(0, 8));
      fs.rmSync(kandidat, { force: true });
      sleep(2000);
    }
  }
  if (!ok) fail('unduh ' + f.name + ' gagal dari semua mirror - VPS belum tersentuh, coba lagi nanti');
  dlReady[f.name] = true;
}

// ---- [3] pasang berkas --------------------------------------------------------
line();
log('[3] PASANG BERKAS (R28 tidak menyentuh D1, css, index.ts, GalleryScreen)');
const BA = '.r28';
function backup(p) {
  if (!fs.existsSync(p)) return false;
  const b = p + BA;
  if (!fs.existsSync(b)) fs.copyFileSync(p, b);
  return true;
}
function restore(p) {
  const b = p + BA;
  if (fs.existsSync(b)) { fs.copyFileSync(b, p); logk('  pulih ' + RP(p) + ' -> ' + sha(p).slice(0, 8)); }
  else { fs.rmSync(p, { force: true }); logk('  hapus ' + RP(p) + ' (berkas baru R28, tak ada versi lama)'); }
}
const installs = [
  { dst: P.wmodels, src: P.sideModels, want: H.modelsSide, tag: 'worker/src/models.ts', state: st.wmodels },
  { dst: P.cSettings, src: P.sideSettings, want: H.settingsPost, tag: 'src/lib/settings.ts', state: st.settings },
  { dst: P.cSemantic, src: P.sideSemantic, want: H.semanticSide, tag: 'src/lib/semantic.ts', state: st.semantic },
];
const changed = [];
for (const it of installs) {
  if (it.state === 'sudah') { logk(it.tag + ' sudah R28 - dilewati'); continue; }
  backup(it.dst);
  fs.copyFileSync(it.src, it.dst);
  changed.push(it);
  logk(it.tag + ' -> R28' + (it.state === 'hilang' ? ' (berkas baru)' : ' (cadangan ' + BA + ')'));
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
log('[4] BUILD' + (SKIP_BUILD ? ' (dilewati R28_SKIP_BUILD=1)' : ''));
let buildOk = true;
if (!SKIP_BUILD) {
  const logp = path.join(HERE, 'r28-build.log');
  try {
    const r = run('npm', ['run', 'build']);
    fs.writeFileSync(logp, (r.stdout || '') + (r.stderr || ''), 'utf8');
    if (r.status !== 0) throw new Error('exit ' + r.status);
    logk('npm run build OK (log r28-build.log)');
  } catch (e) {
    buildOk = false;
    logk('npm run build GAGAL: ' + String(e && e.message ? e.message : e).slice(0, 200) + ' (log r28-build.log)');
    if (changed.length) {
      logk('rollback ' + changed.length + ' berkas dari cadangan ' + BA + ':');
      for (const it of changed) restore(it.dst);
    } else logk('tidak ada berkas run ini yang perlu di-rollback');
  }
}
if (!buildOk) fail('build gagal - berkas sudah di-rollback, jalankan ulang setelah kendala beres');

// ---- [5] deploy --------------------------------------------------------------------
line();
log('[5] DEPLOY' + (SKIP_DEPLOY ? ' (dilewati R28_SKIP_DEPLOY=1)' : ''));
let deployOk = true;
if (!SKIP_DEPLOY) {
  const logp = path.join(HERE, 'r28-deploy.log');
  try {
    const r = run('npx', ['wrangler', 'deploy']);
    fs.writeFileSync(logp, (r.stdout || '') + (r.stderr || ''), 'utf8');
    if (r.status !== 0) throw new Error('exit ' + r.status);
    logk('npx wrangler deploy OK (log r28-deploy.log)');
  } catch (e) {
    deployOk = false;
    logk('npx wrangler deploy GAGAL: ' + String(e && e.message ? e.message : e).slice(0, 200) + ' (log r28-deploy.log)');
    logk('berkas TETAP R28 (kode sudah lolos build) - jalankan ulang patcher (idempoten) setelah kendala beres');
  }
}
if (!deployOk) {
  log('VERDICT: GAGAL (deploy) - berkas TETAP R28, jalankan ulang patcher (idempoten).');
  finish(1);
  process.exit(1);
}

// ---- [6] unggah aset ke R2 -----------------------------------------------------
line();
log('[6] UNGGAH 2 ASET R28 KE R2' + (SKIP_R2 ? ' (dilewati R28_SKIP_R2=1)' : ''));
function r2put(bucket, f, remoteFlag) {
  const args = ['wrangler', 'r2', 'object', 'put', bucket + '/models/' + f.name,
    '--file', path.join(P.assetsDir, f.name), '--content-type', f.mime];
  if (remoteFlag) args.push('--remote');
  const r = run('npx', args, { timeout: 1800000 });
  const logp = path.join(HERE, 'r28-r2-' + f.name.replace(/\//g, '_') + '.log');
  fs.writeFileSync(logp, (r.stdout || '') + (r.stderr || ''), 'utf8');
  return r.status === 0 ? true : 'exit ' + r.status;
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
    if (!fs.existsSync(path.join(P.assetsDir, f.name)) || sha(path.join(P.assetsDir, f.name)) !== f.sha) {
      logk(f.name + ': belum ada di rute DAN berkas lokal tak siap - tidak bisa unggah');
      r2Done[f.name] = false;
      r2Ok = false;
      continue;
    }
    logk(f.name + ': belum terverifikasi - unggah via wrangler...');
    let putRes = r2put(bucket, f, false);
    let verified = putRes === true && routeOk(f);
    if (!verified) {
      const alasan = putRes === true
        ? 'put OK tapi VERIFIKASI RUTE gagal (objek mungkin tak sampai R2 nyata)'
        : 'PUT GAGAL (' + putRes + ')';
      logk(f.name + ': ' + alasan + ' - coba ulang dengan --remote');
      putRes = r2put(bucket, f, true);
      verified = putRes === true && routeOk(f);
    }
    if (!verified) {
      for (let i = 0; i < 3 && !verified; i++) {
        sleep(3000);
        verified = routeOk(f);
        if (!verified) logk(f.name + ': tunggu propagasi, coba ulang (' + (i + 2) + '/4)...');
      }
    }
    if (!verified) {
      const alasan = putRes === true
        ? 'terunggah (put OK) tapi VERIFIKASI RUTE tetap gagal'
        : 'PUT GAGAL (' + putRes + ')';
      logk(f.name + ': UNGGAH GAGAL - ' + alasan + ' (log r28-r2-*.log)');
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
log('[7] UJI ASAP' + (SKIP_ASAP ? ' (dilewati R28_SKIP_ASAP=1)' : ''));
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
  const mimeOf = (url) => {
    const hd = String((run('curl', ['-s', '-D', '-', '-o', '/dev/null', '--max-time', '30', url], { timeout: 60000 }) || {}).stdout || '');
    const m = /content-type:\s*([^\r\n;]+)/i.exec(hd);
    return m ? m[1].trim().toLowerCase() : '';
  };
  const shaHead = (p) => {
    if (!fs.existsSync(p)) return '';
    const fh = fs.openSync(p, 'r');
    try {
      const buf = Buffer.alloc(HEAD_BYTES + 1);
      const got = fs.readSync(fh, buf, 0, HEAD_BYTES + 1, 0);
      return crypto.createHash('sha256').update(buf.subarray(0, got)).digest('hex');
    } finally { fs.closeSync(fh); }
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
  // regresi R24: modnet-fp16 prefix 1 MB
  const pp = path.join(P.assetsDir, '.asap-modnet');
  fs.rmSync(pp, { force: true });
  const rm3 = run('curl', ['-s', '--fail', '-r', '0-' + (HEAD_BYTES - 1), '--max-time', '60', '-o', pp, BASE + '/api/models/modnet-fp16.onnx'], { timeout: 90000 });
  const psz = fs.existsSync(pp) ? fs.statSync(pp).size : 0;
  const psh = shaHead(pp);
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
  const omOk = mimeOf(BASE + '/api/models/ort.min.mjs') === 'text/javascript';
  const ok9 = rm4.status === 0 && o4sz === 367950 && o4h === '0ca19c223d563f244908feb26712f40333980b07576328c8b4a04d132bbf34ad' && omOk;
  logk('GET  /api/models/ort.min.mjs      -> ' + (ok9 ? 'OK (' + o4sz + ' byte, MIME js, regresi R24 aman)' : 'GAGAL (exit ' + rm4.status + ', size ' + o4sz + ')'));
  fs.rmSync(op, { force: true });
  if (!ok9) { asapNotes.push('ort.min.mjs rusak / MIME salah (regresi R24)'); modelOk = false; }
  // regresi R25: dfn3-bg.wasm Range 1 MB + MIME wasm
  const wp = path.join(P.assetsDir, '.asap-dfn3wasm');
  fs.rmSync(wp, { force: true });
  const rm1 = run('curl', ['-s', '--fail', '-r', '0-' + (HEAD_BYTES - 1), '--max-time', '90', '-o', wp, BASE + '/api/models/dfn3-bg.wasm'], { timeout: 120000 });
  const wsz = fs.existsSync(wp) ? fs.statSync(wp).size : 0;
  const wsh = shaHead(wp);
  const wmOk = mimeOf(BASE + '/api/models/dfn3-bg.wasm') === 'application/wasm';
  const ok6 = rm1.status === 0 && wsz === HEAD_BYTES && wsh === 'cfd8b2135b367e853337c99523cf4c909715d3e3177d6332f694151077016980' && wmOk;
  logk('GET  /api/models/dfn3-bg.wasm R1MB-> ' + (ok6 ? 'OK (prefix sha ' + wsh.slice(0, 8) + ', MIME wasm, regresi R25 aman)' : 'GAGAL (exit ' + rm1.status + ', size ' + wsz + ')'));
  fs.rmSync(wp, { force: true });
  if (!ok6) { asapNotes.push('dfn3-bg.wasm prefix/MIME tak sesuai (regresi R25)'); modelOk = false; }
  // regresi R25: dfn3-model.tar.gz PENUH (8 MB) sha utuh
  const mp = path.join(P.assetsDir, '.asap-dfn3model');
  fs.rmSync(mp, { force: true });
  const rm2 = run('curl', ['-s', '--fail', '--max-time', '180', '-o', mp, BASE + '/api/models/dfn3-model.tar.gz'], { timeout: 200000 });
  const m2sz = fs.existsSync(mp) ? fs.statSync(mp).size : 0;
  const m2h = sha(mp);
  const ok7 = rm2.status === 0 && m2sz === 7983136 && m2h === 'c94d91f70911001c946e0fabb4aa9adc37045f45a03b56008cb0c8244cb63616';
  logk('GET  /api/models/dfn3-model...    -> ' + (ok7 ? 'OK (penuh ' + m2sz + ' byte, regresi R25 aman)' : 'GAGAL (exit ' + rm2.status + ', size ' + m2sz + ')'));
  fs.rmSync(mp, { force: true });
  if (!ok7) { asapNotes.push('dfn3-model.tar.gz tidak terunduh utuh via rute (regresi R25)'); modelOk = false; }
  // regresi R26: 4 aset OCR PENUH + MIME
  for (const f of T26) {
    const fp = path.join(P.assetsDir, '.asap-' + f.name.replace(/\//g, '_'));
    fs.rmSync(fp, { force: true });
    const rfx = run('curl', ['-s', '--fail', '--max-time', '180', '-o', fp, BASE + '/api/models/' + f.name], { timeout: 200000 });
    const fsz = fs.existsSync(fp) ? fs.statSync(fp).size : 0;
    const fh = sha(fp);
    const fm = mimeOf(BASE + '/api/models/' + f.name);
    const okf = rfx.status === 0 && fsz === f.size && fh === f.sha && fm === f.mime;
    logk('GET  /api/models/' + (f.name + ' ').padEnd(29, '.') + ' -> ' + (okf ? 'OK (penuh ' + fsz + ' byte, sha ' + fh.slice(0, 8) + ', MIME ' + fm + ')' : 'GAGAL (exit ' + rfx.status + ', size ' + fsz + ', mime ' + fm + ')'));
    fs.rmSync(fp, { force: true });
    if (!okf) { asapNotes.push(f.name + ' tak terverifikasi via rute (regresi R26)'); modelOk = false; }
  }
  // regresi R27: transformers.min.js + 4 aset e5 (3 kecil penuh + onnx Range)
  for (const f of T27) {
    if (f.size > BIG) {
      const bp = path.join(P.assetsDir, '.asap-' + f.name.replace(/\//g, '_'));
      const hd = bp + '.hdr';
      fs.rmSync(bp, { force: true }); fs.rmSync(hd, { force: true });
      const rb = run('curl', ['-s', '--fail', '-r', '0-' + (HEAD_BYTES - 1), '-D', hd, '--max-time', '240', '-o', bp, BASE + '/api/models/' + f.name], { timeout: 300000 });
      const bsz = fs.existsSync(bp) ? fs.statSync(bp).size : 0;
      const bh = shaHead(bp);
      const htxt = fs.existsSync(hd) ? fs.readFileSync(hd, 'utf8') : '';
      const cr = /content-range:\s*bytes\s+(\d+)-(\d+)\/(\d+)/i.exec(htxt) || [];
      const total = cr.length ? Number(cr[3]) : -1;
      const bm = mimeOf(BASE + '/api/models/' + f.name);
      const okb = rb.status === 0 && bsz === HEAD_BYTES && bh === f.headSha && total === f.size && bm === f.mime;
      logk('GET  /api/models/' + (f.name + ' ').padEnd(29, '.') + ' -> ' + (okb ? 'OK (Range 1 MB, prefix ' + bh.slice(0, 8) + ', total ' + total + ', MIME ' + bm + ', regresi R27 aman)' : 'GAGAL (exit ' + rb.status + ', size ' + bsz + ', total ' + total + ', mime ' + bm + ')'));
      fs.rmSync(bp, { force: true }); fs.rmSync(hd, { force: true });
      if (!okb) { asapNotes.push(f.name + ' tak terverifikasi Range (regresi R27)'); modelOk = false; }
    } else {
      const fp = path.join(P.assetsDir, '.asap-' + f.name.replace(/\//g, '_'));
      fs.rmSync(fp, { force: true });
      const rfx = run('curl', ['-s', '--fail', '--max-time', '180', '-o', fp, BASE + '/api/models/' + f.name], { timeout: 200000 });
      const fsz = fs.existsSync(fp) ? fs.statSync(fp).size : 0;
      const fh = sha(fp);
      const fm = mimeOf(BASE + '/api/models/' + f.name);
      const okf = rfx.status === 0 && fsz === f.size && fh === f.sha && fm === f.mime;
      logk('GET  /api/models/' + (f.name + ' ').padEnd(29, '.') + ' -> ' + (okf ? 'OK (penuh ' + fsz + ' byte, sha ' + fh.slice(0, 8) + ', MIME ' + fm + ', regresi R27 aman)' : 'GAGAL (exit ' + rfx.status + ', size ' + fsz + ', mime ' + fm + ')'));
      fs.rmSync(fp, { force: true });
      if (!okf) { asapNotes.push(f.name + ' tak terverifikasi via rute (regresi R27)'); modelOk = false; }
    }
  }
  // R28: asyncify.mjs PENUH + asyncify.wasm Range 1 MB
  for (const f of R2FILES) {
    if (f.size > BIG) {
      const bp = path.join(P.assetsDir, '.asap-' + f.name.replace(/\//g, '_'));
      const hd = bp + '.hdr';
      fs.rmSync(bp, { force: true }); fs.rmSync(hd, { force: true });
      const rb = run('curl', ['-s', '--fail', '-r', '0-' + (HEAD_BYTES - 1), '-D', hd, '--max-time', '240', '-o', bp, BASE + '/api/models/' + f.name], { timeout: 300000 });
      const bsz = fs.existsSync(bp) ? fs.statSync(bp).size : 0;
      const bh = shaHead(bp);
      const htxt = fs.existsSync(hd) ? fs.readFileSync(hd, 'utf8') : '';
      const cr = /content-range:\s*bytes\s+(\d+)-(\d+)\/(\d+)/i.exec(htxt) || [];
      const total = cr.length ? Number(cr[3]) : -1;
      const bm = mimeOf(BASE + '/api/models/' + f.name);
      const okb = rb.status === 0 && bsz === HEAD_BYTES && bh === f.headSha && total === f.size && bm === f.mime;
      logk('GET  /api/models/' + (f.name + ' ').padEnd(29, '.') + ' -> ' + (okb ? 'OK (Range 1 MB, prefix ' + bh.slice(0, 8) + ', total ' + total + ', MIME ' + bm + ')' : 'GAGAL (exit ' + rb.status + ', size ' + bsz + ', total ' + total + ', mime ' + bm + ')'));
      fs.rmSync(bp, { force: true }); fs.rmSync(hd, { force: true });
      if (!okb) { asapNotes.push(f.name + ' tak terverifikasi Range (R28)'); modelOk = false; }
    } else {
      const fp = path.join(P.assetsDir, '.asap-' + f.name.replace(/\//g, '_'));
      fs.rmSync(fp, { force: true });
      const rfx = run('curl', ['-s', '--fail', '--max-time', '180', '-o', fp, BASE + '/api/models/' + f.name], { timeout: 200000 });
      const fsz = fs.existsSync(fp) ? fs.statSync(fp).size : 0;
      const fh = sha(fp);
      const fm = mimeOf(BASE + '/api/models/' + f.name);
      const okf = rfx.status === 0 && fsz === f.size && fh === f.sha && fm === f.mime;
      logk('GET  /api/models/' + (f.name + ' ').padEnd(29, '.') + ' -> ' + (okf ? 'OK (penuh ' + fsz + ' byte, sha ' + fh.slice(0, 8) + ', MIME ' + fm + ')' : 'GAGAL (exit ' + rfx.status + ', size ' + fsz + ', mime ' + fm + ')'));
      fs.rmSync(fp, { force: true });
      if (!okf) { asapNotes.push(f.name + ' tak terverifikasi via rute (R28)'); modelOk = false; }
    }
  }
  // whitelist: nama datar 'e5' (tanpa berkas) + berkas e5 asing + model ngawur
  const ce5 = codeOf(BASE + '/api/models/e5', false);
  const oke5 = ce5 === '404';
  logk('GET  /api/models/e5 (datar)       -> ' + ce5 + (oke5 ? '  OK (bukan nama datar)' : '  GAGAL'));
  if (!oke5) asapNotes.push('/api/models/e5 bukan 404');
  const ce5f = codeOf(BASE + '/api/models/e5/bukan-list.json', false);
  const oke5f = ce5f === '404';
  logk('GET  /api/models/e5/bukan-list.js -> ' + ce5f + (oke5f ? '  OK (daftar putih e5)' : '  GAGAL'));
  if (!oke5f) asapNotes.push('/api/models/e5/bukan-list.json bukan 404');
  const c10 = codeOf(BASE + '/api/models/tidak-ada.onnx', false);
  const ok10 = c10 === '404';
  logk('GET  /api/models/tidak-ada.onnx   -> ' + c10 + (ok10 ? '  OK (daftar putih)' : '  GAGAL'));
  if (!ok10) asapNotes.push('model tak dikenal bukan 404');
}

// ---- [8] verdict ---------------------------------------------------------------------
line();
log('[8] VERDICT');
logk('hash models.ts (worker)  : ' + sha(P.wmodels));
logk('hash semantic.ts (klien) : ' + sha(P.cSemantic));
logk('hash settings.ts (klien) : ' + sha(P.cSettings));
logk('pra-state : models ' + st.wmodels + ' / settings ' + st.settings + ' / semantic ' + st.semantic);
logk('r2        : ' + (SKIP_R2 ? 'dilewati' : R2FILES.map((f) => f.name + '=' + (r2Done[f.name] === true ? 'OK' : r2Done[f.name] === false ? 'GAGAL' : 'lewati')).join(', ')));
logk('asap      : ' + (asapNotes.length ? 'CATATAN: ' + asapNotes.join('; ') : 'semua OK'));
if (!SKIP_R2 && !r2Ok) {
  log('VERDICT: GAGAL (unggah R2) - kode & rute sudah R28 tapi sebagian berkas belum terverifikasi.');
  log('Kirim laporan ini + r28-r2-*.log. Kode TETAP R28 (aman) - cukup jalankan ulang patcher.');
  finish(1);
  process.exit(1);
}
if (!modelOk) {
  log('VERDICT: GAGAL (asap model/mesin) - rute belum menjawab sesuai harapan.');
  log('Kirim laporan ini + r28-deploy.log untuk analisa.');
  finish(1);
  process.exit(1);
}
log(asapNotes.length
  ? 'VERDICT: SUKSES (DENGAN CATATAN) - R28 (PERBAIKAN PENCARIAN PINTAR) TERPASANG & TERDEPLOY'
  : 'VERDICT: SUKSES - R28 (PERBAIKAN PENCARIAN PINTAR) TERPASANG & TERDEPLOY');
log('Lanjut: uji manual di HP/laptop (tutup-total app dulu): Galeri -> chip "Pintar" -> Aktifkan -> ketik frasa (mis. "upacara bendera") -> Enter -> tunggu -> hasil terurut kemiripan makna. Aktivasi pertama mengunduh +-163 MB (Wi-Fi).');
log('Versi aplikasi kini 2.26 (Pengaturan -> Informasi sistem).');
finish(0);
process.exit(0);
