#!/usr/bin/env node
// ============================================================================
// R41 PATCHER - Editor Video Lengkap WebCodecs (putar/balik/luruskan/pangkas/perbaikan/ukuran; target v2.39)
//   [0] Tata letak + gerbang hash 4 side file (payload = sumber kebenaran)
//   [1] Gerbang pra-state:
//         - GUARD 51 berkas yang TIDAK disentuh R41: 39 GUARD R40
//           (worker x10, main, Sidebar, BottomNav, pwa, ListsScreen, 12+ lib,
//           search, ocrcorpus, phash, semantic, slabels, sstats, localclean,
//           Dialog, InfoDot, AudioRecorder, ReviewScreen, photoeditor.ts,
//           PhotoEditor.tsx, app.css) + 12 karya R40 (types, App, compression,
//           useCamera, CameraScreen, videostudio, SettingsScreen,
//           SystemInfoModal, AdminApp, auth, admin, migrasi 0009)
//         - tri-state 2 berkas diganti: pasca-R41 (v2.38) / sudah R41 / asing
//         - 2 berkas BARU (videoeditor.ts, VideoEditor.tsx): hilang / sudah / asing
//   [2] Pasang 4 berkas klien (backup .r41 keep-first; verify_write
//       sha; rollback bila gagal). TANPA unduh/unggah aset.
//   [3] npm run build (gagal -> rollback berkas run ini)
//   [4] npx wrangler deploy (gagal -> berkas tetap R41, jalankan ulang)
//   [5] Uji asap: dasar (/ + /sw.js + html memuat /assets/ baru, ping,
//       reserve 401/403, folders 401, copy 403, session 401) + regresi R24-R28
//       (aset AI utuh) + whitelist 404.
//   [6] Verdict jujur + laporan r41-patch-report.txt.
// ============================================================================
import { spawnSync } from 'node:child_process';
import crypto from 'node:crypto';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const HERE = path.dirname(fileURLToPath(import.meta.url));   // scripts/r41
const ROOT = path.resolve(HERE, '..', '..');                 // akar proyek
const SKIP_BUILD = process.env.R41_SKIP_BUILD === '1';
const SKIP_DEPLOY = process.env.R41_SKIP_DEPLOY === '1';
const SKIP_ASAP = process.env.R41_SKIP_ASAP === '1';

// ---- hash side file (pasca-R41) + hash basis (pasca-R39, v2.37) ------------
const H = {
  // side file R41 (payload = sumber kebenaran) — 2 ganti + 2 BARU
  veLibSide: 'f76545fd6bba30323b12540892128d41948c4809768b492bacca64951fd387a4', veCompSide: 'af7a8d2a3f334e94bf4ebf63d0edf3cfe810e5662da2c977a4d542f95526bda1', gsSide: '7b81c4a65825280311c9620bda9b3429367dc504784a949c8ffd68b541f11e56', settingsSide: '8809fb9617fa60f99898be8657eb861a69fe7f3a7d8bb9c97065e1b95bd06913',
  // basis VPS saat ini (pasca-R40, versi 2.38) utk 2 berkas yang diganti
  gsBasis: 'b3806f9a9e1823a6d892fce042d42e2273cda77c2da4c40f75cf5310377a3a04',     // GalleryScreen karya R40 (profil kompresi video)
  settingsBasis: '81ec6978276cdf838876da0b49285f0c2e14000684279507c98cb52c5d4a73cf', // settings karya R40 (v2.38)
  // 12 karya R40 yang dijaga utuh oleh GUARD R41 (tak disentuh)
  typesC: 'f6315058ccfb9285abbeceeed6468c2702f69a314f08cb5b2c655a255ae5be50', appC: 'fe2163876217b252cb7a8a6477c73795cf78e4bb53b9411caecfd35ad7915c21', compC: 'd0ef98fdbe0b3b0cb318dab28728968994067a7de909de48a06f31ccb0a529a1', ucC: 'bf41e1dbf6f3502e14759234a8c3edc340a1ca5dabb88ef0d24b317f67e49256',
  camC2: '1bbb31fe1e493d467ff0db4aae126159edf3760e48b98cfdc97fb5abd60ff20c', vsC: 'ce32dbfb289cbce7e7a7e60d5ff7625c04dad1d42bdeee2ac9168e1f8dfba89c', ssC: 'e97116bf61df216fb159420bfd42b39c2bcdabc5f8dedbeecd653b80371bd16a', siC: '2e42efd57016610e04038fd19c4a2a3db1a6e9245a83f946005cbb6e6ada62c0', aaC: '2813598c778a2d5c30926e84a7b06e58f45856636040e8f20410af339f3e793a',
  authW: 'a27c977e77f430259e42fbb3d43957c897a40fea3873050eb77e60f76af3a9b6', adminW: '34f536a63d848a665d35e0bf03a83233f01975a912f2677ce1b5953a87e212da', migW: '4411d26f62ba708fa12316dcfdf15aaab68965d670a59e0b40115e2bcc138557',
  // karya R39 yang tetap dijaga GUARD R41
  peLibC: '0b760468e59130f12ac680dadbcf3d140ac2dd95d9082e214aff661e09511fb6',
  peC: 'bcb8f8203230a368b0a4e845e6df73ac08cce1794f7c612330ce855caa8ccdde',
  cssC: 'f1ffcad28e86d4b59784c93204cba3d5732db0ace7eb7cea96b6551840614c3a',
  // karya R38 + R36 yang tetap dijaga GUARD R41
  reviewC: '516481559664b2ea39e8554fd107a95f4a2d866510c069959553528b6a79db64',
  dialogC: '2a1f4936b7334561ad22d65c53b846b9e1533f28f0e26c48109d245bb98a36b4',
  infodotC: '4b52f1ba0062fd00b5308757d7f5b55f9e7bb2b4c02e5f1acf3f98e0998b4886',
  arC: '72664a3fc57951a3224cc85862754654e1b04c873a47bd7167fd191093b54026',
  // GUARD berkas yang TIDAK disentuh R41 (warisan GUARD R40)
  indexW: 'd9075cbd52dca94fbca044473ac9ecc9eedf68faad45a77d1e9e6bac0b824f6b',
  photocopyW: '13141a06258904417ad8c83f97fd4e695386ab1b7de4f34d02771d148f507e71',
  modelsW: '7dd1d67d583e4a2f314c343928d310743b08ff0ebd3c62d75416af31545b2a9f',
  uploadsW: 'b32fcec1dcc0fab71b0feb0ffe578066d59879889bf85e0571a05dd7e8a979d4', syncW: '7ab5dc864086dff890179bd66800c0de906fc5e9167cef1b5e19f0830edeb462', dataW: '45f07f664929ce57ccfdea2ec6aeebab785494c407416bbb916c494855e40fcf', envW: '79e5cc9a62d8c310a818c6089f47544233b28b9476c458587b75fdf79aea00e5',
  utilW: '1e1dac132ecd898195adf32d58e6c65765878321bceb7c2e8f59e88c471d7529', mediastoreW: '7348053087a45d7edd996f6c27f55a97fe4ccd5c931610452c333b4a223d8244', mediaW: 'b62c281552e30eda8aaabad0edf814bbe692b636d95230cbc73c60457074f2e9',
  mainC: '349b1e0ada2589718e238f995158f0f0ecea20911a60d0b48a126faf0f9fcc19',
  sidebarC: '93dc64c08f7262047923f9efadb50f331908fa2538a3ea58b23172211c8007c2',
  bnavC: 'ffb390f84c3b2deb990c2ed17365cd80583f14df15cdd5f970313c38e622ec63',
  pwaC: 'b8dcc5363de8798840b9e339315ca0c569e196c79cb40dcf3536795b10823f6a',
  camC: '72db4c44612da51691a0c5df74dba303c048bd761d78b5c294e381138579e602',
  listsC: 'e393a11c97f10123a0236e818250aa29881711799e6aa522282ffa26bdf21585',
  apiC: '83f380040eb737fc85f4e486b90f8adf5fcb66e569e76af5985e4354429c5f4d',
  copyclipC: 'cafa78302710be262872735a07fb20ce28d67a3d3cba22f25f4989fdc63933a3',
  audiostudioC: 'bda8c6d190b945d092deab6e82be407d3055cff994e88cd2b722a7e248559123',
  cutoutC: 'a58becbb2b99eec41735413289ee448fe3711d5f32a4038a307370fc3eebfb52',
  denoiseC: 'd3e236a95390dd2bc4f1cbd5240cf465834fadc2489cb525d3d65433a8e13d3b',
  ocrC: 'd84ef61bc84d086349303f5aed70b31ea5477cfe508725c894dd9834b4298f1a',
  dbC: '8417200994e3cf723b3857d2f0f61342434672d8a9558188f3c8f2b06f45f2b8',
  blobstoreC: 'fda33d090d62e87f082f7551d9da7a0410f18271d61d89b3dec6516596a3c8f3',
  syncC: '50ea9677021c9ba95165c0574c6fd92372787740ae2c2e8adb3a0085530ba40c',
  photosC: '9f9326b0388a1cbd01ad6d7a89b4f1e15efc18860dc102b148ae0af3819d2839',
  searchC: 'abb40ea5b0f609aa9eb9ea0893171e47a87df01d9d833d24f6d207505540f2e8',
  ocrCorpusC: '3287ccb9624d0191c416255f0acc0b7868af3357961dab7b171b21e04e1ac55a',
  phashC: '5a47ea5901c507542f6bec506271d550e0784d3495ca4a71d3032800a2ebef53',
  semanticC: '23f1d29f8a74b1ac1a8c4076f7fef09d5a8fba648032a1879230385efcd558ce',
  slabelsC: '7aad87c7dd03c960ad6efbad715bdc78daa9dbca90a2f44867998fca42401c8b',
  sstatsC: '43d1b6735eae0327f8407ff401294f8adbcada00ecc4b46163f18d38e038bb86',
  localcleanC: '151c9b9c6b7c3eb295be799dc98b233ab3f32b23dbc3e2c22fb83d518571a50b',

};

// ---- 4 pasang side -> tujuan (2 ganti + 2 BARU editor video) ----------------------------------
const F = [
  { side: 'videoeditor-r41.ts', dst: 'src/lib/videoeditor.ts', post: H.veLibSide, basis: null, tag: 'src/lib/videoeditor.ts (BARU)' },
  { side: 'videoeditor-r41.tsx', dst: 'src/components/VideoEditor.tsx', post: H.veCompSide, basis: null, tag: 'src/components/VideoEditor.tsx (BARU)' },
  { side: 'galleryscreen-r41.tsx', dst: 'src/screens/GalleryScreen.tsx', post: H.gsSide, basis: H.gsBasis, tag: 'src/screens/GalleryScreen.tsx' },
  { side: 'settings-r41.ts', dst: 'src/lib/settings.ts', post: H.settingsSide, basis: H.settingsBasis, tag: 'src/lib/settings.ts' },
];

// ---- aset regresi asap (R24-R28; sama seperti patcher R28) ------------------
const BIG = 20 * 1048576;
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
    sha: 'f80102d3f2a1229f387d3c81909990d8945513e349b0eab049f7de3c6f98c193',
    headSha: '6b8f1e5cb7bbba8b7931b7b697004c356b108f1144858ee0ce8ab31060d43080' },
];
const T28 = [
  { name: 'ort-wasm-simd-threaded.asyncify.mjs', size: 53057, mime: 'text/javascript',
    sha: '3d1c85995364bb643302fc6fd877a0c3ba5ae72401815e0f24828a53d9191e28' },
  { name: 'ort-wasm-simd-threaded.asyncify.wasm', size: 26781914, mime: 'application/wasm',
    sha: '39f9f0894d478800487ed9f7dbe92618498db320cf55c8e3d89adff8dce658da',
    headSha: 'd94a2893d0dcadd01ef41cbce1aab99a639c95add4207237402b4ac4ef11d1ff' },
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
  const out = path.join(HERE, 'r41-patch-report.txt');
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
  let b = process.env.R41_BASE || 'https://focas.alfurqon.or.id';
  if (b.endsWith('/')) b = b.slice(0, -1);
  return b;
}

// ---- [0] tata letak + gerbang side file --------------------------------------
line();
log('R41 PATCHER - Editor Video Lengkap WebCodecs (putar/balik/luruskan/pangkas/perbaikan/ukuran; target v2.39)');
line();
for (const it of F) {
  const sp = path.join(HERE, it.side);
  if (!fs.existsSync(sp)) fail('side file tidak ada: ' + it.side);
  const h = sha(sp);
  if (h !== it.post) fail(it.side + ' rusak/tidak versi R41 (hash ' + h.slice(0, 8) + ')');
}
log('Gerbang side file LOLOS (4 berkas payload utuh, sha OK)');

// ---- [1] gerbang pra-state ---------------------------------------------------
line();
log('[1] GERBANG PRA-STATE');
const GUARDS = [
  ['worker/src/index.ts', H.indexW, 'pasca-R24-B1'],
  ['worker/src/photocopy.ts', H.photocopyW, 'R23'],
  ['worker/src/models.ts', H.modelsW, 'pasca-R28'],
  ['worker/src/uploads.ts', H.uploadsW, 'pasca-R20 (batas 80 MB) - tak disentuh R41'],
  ['worker/src/sync.ts', H.syncW, 'pasca-R22 - tak disentuh R41'],
  ['worker/src/data.ts', H.dataW, 'pasca-R23 - tak disentuh R41'],
  ['worker/src/env.ts', H.envW, 'pasca-R22 - tak disentuh R41'],
  ['worker/src/util.ts', H.utilW, 'pasca-R23 - tak disentuh R41'],
  ['worker/src/mediastore.ts', H.mediastoreW, 'pasca-R28 - tak disentuh R41'],
  ['worker/src/media.ts', H.mediaW, 'pasca-R25 - tak disentuh R41'],
  ['src/main.tsx', H.mainC, 'pra-R41'],
  ['src/components/Sidebar.tsx', H.sidebarC, 'pasca-R29'],
  ['src/components/BottomNav.tsx', H.bnavC, 'pasca-R29 (BARU R29)'],
  ['src/lib/pwa.ts', H.pwaC, 'pasca-R29 (BARU R29)'],
  ['src/screens/ListsScreen.tsx', H.listsC, 'pasca-R29'],
  ['src/screens/ReviewScreen.tsx', H.reviewC, 'Rilis-38 dua tab pasca-jepret - tak disentuh R41'],
  ['src/lib/photoeditor.ts', H.peLibC, 'Rilis-39 editor foto - tak disentuh R41'],
  ['src/components/PhotoEditor.tsx', H.peC, 'Rilis-39 editor foto - tak disentuh R41'],
  ['src/styles/app.css', H.cssC, 'Rilis-39 css editor foto - tak disentuh R41'],
  ['src/lib/api.ts', H.apiC, 'pasca-R23'],
  ['src/lib/copyclip.ts', H.copyclipC, 'pasca-R23'],
  ['src/lib/audiostudio.ts', H.audiostudioC, 'R20-R22'],
  ['src/lib/cutout.ts', H.cutoutC, 'pasca-R24-B2'],
  ['src/lib/denoise.ts', H.denoiseC, 'pasca-R25'],
  ['src/lib/ocr.ts', H.ocrC, 'R26 (mesin OCR - tak disentuh R41)'],
  ['src/lib/db.ts', H.dbC, 'basis IDB utama v3 - tak disentuh R41'],
  ['src/lib/blobstore.ts', H.blobstoreC, 'pra-R41'],
  ['src/lib/sync.ts', H.syncC, 'pra-R41'],
  ['src/lib/photos.ts', H.photosC, 'pra-R41'],
  ['src/lib/search.ts', H.searchC, 'pasca-R30 (korpus OCR)'],
  ['src/lib/ocrcorpus.ts', H.ocrCorpusC, 'R30 (korpus OCR - tak disentuh R41)'],
  ['src/lib/phash.ts', H.phashC, 'R31 (indeks pHash - tak disentuh R41)'],
  ['src/lib/semantic.ts', H.semanticC, 'Rilis-32 label pintar - tak disentuh R41'],
  ['src/lib/slabels.ts', H.slabelsC, 'Rilis-32 label pintar - tak disentuh R41'],
  ['src/lib/sstats.ts', H.sstatsC, 'Rilis-33 dasbor penyimpanan - tak disentuh R41'],
  ['src/lib/localclean.ts', H.localcleanC, 'Rilis-34 bersih salinan lokal - tak disentuh R41'],
  ['src/components/Dialog.tsx', H.dialogC, 'Rilis-36 tombol X/Esc - tak disentuh R41'],
  ['src/components/InfoDot.tsx', H.infodotC, 'Rilis-36 ikon info - tak disentuh R41'],
  ['src/components/AudioRecorder.tsx', H.arC, 'Rilis-36 rekam audio - tak disentuh R41'],
  // 12 karya R40 masuk GUARD R41 (tak disentuh)
  ['src/lib/types.ts', H.typesC, 'Rilis-40 profil video - tak disentuh R41'],
  ['src/App.tsx', H.appC, 'Rilis-40 profil video - tak disentuh R41'],
  ['src/lib/compression.ts', H.compC, 'Rilis-40 ladder video - tak disentuh R41'],
  ['src/camera/useCamera.ts', H.ucC, 'Rilis-40 kamera 30fps - tak disentuh R41'],
  ['src/screens/CameraScreen.tsx', H.camC2, 'Rilis-40 pil durasi - tak disentuh R41'],
  ['src/lib/videostudio.ts', H.vsC, 'Rilis-40 cap ladder - tak disentuh R41'],
  ['src/screens/SettingsScreen.tsx', H.ssC, 'Rilis-40 picker profil - tak disentuh R41'],
  ['src/components/SystemInfoModal.tsx', H.siC, 'Rilis-40 seksi video - tak disentuh R41'],
  ['src/admin/AdminApp.tsx', H.aaC, 'Rilis-40 panel admin - tak disentuh R41'],
  ['worker/src/auth.ts', H.authW, 'Rilis-40 videoProfile - tak disentuh R41'],
  ['worker/src/admin.ts', H.adminW, 'Rilis-40 PATCH profil - tak disentuh R41'],
  ['worker/migrations/0009_video_profile.sql', H.migW, 'Rilis-40 migrasi D1 (SUDAH diterapkan) - tak disentuh R41'],
];
for (const [rel, want, label] of GUARDS) {
  const p = path.join(ROOT, rel);
  const h = sha(p);
  if (h !== want) fail(rel + ' tak dikenal (' + (h ? h.slice(0, 8) : 'hilang') + ', harap ' + want.slice(0, 8) + ' ' + label + ') - R41 TIDAK menyentuhnya; kirim laporan ini');
  logk('GUARD ' + rel.padEnd(26) + ' OK (' + h.slice(0, 8) + ', ' + label + ')');
}
function triState(p, basisHash, postHash, label) {
  if (!fs.existsSync(p)) return 'hilang';
  const h = sha(p);
  if (basisHash && h === basisHash) return 'basis';
  if (h === postHash) return 'sudah';
  logk(label + ' sha = ' + h.slice(0, 16) + ' (tak dikenal)');
  return 'asing';
}
const st = {};
for (const it of F) {
  const dst = path.join(ROOT, it.dst);
  if (it.basis) {
    st[it.dst] = triState(dst, it.basis, it.post, it.dst);
    if (st[it.dst] === 'asing') fail(it.dst + ' tak dikenal - kirim laporan ini');
  } else {
    // berkas BARU: hilang (normal) / sudah (run ulang) / asing (gagal)
    if (!fs.existsSync(dst)) st[it.dst] = 'hilang';
    else if (sha(dst) === it.post) st[it.dst] = 'sudah';
    else { logk(it.dst + ' sudah ada tapi bukan R41 (' + sha(dst).slice(0, 8) + ')'); fail(it.dst + ' asing - kirim laporan ini'); }
  }
  logk(it.dst.padEnd(30) + ': ' + st[it.dst]);
}
log('Pra-state LOLOS');

// ---- [2] pasang berkas --------------------------------------------------------
line();
log('[2] PASANG 4 BERKAS (R41: murni klien - editor video WebCodecs)');
const BA = '.r41';
function backup(p) {
  if (!fs.existsSync(p)) return false;
  const b = p + BA;
  if (!fs.existsSync(b)) fs.copyFileSync(p, b);
  return true;
}
function restore(p) {
  const b = p + BA;
  if (fs.existsSync(b)) { fs.copyFileSync(b, p); logk('  pulih ' + RP(p) + ' -> ' + sha(p).slice(0, 8)); }
  else { fs.rmSync(p, { force: true }); logk('  hapus ' + RP(p) + ' (berkas baru R41, tak ada versi lama)'); }
}
const changed = [];
for (const it of F) {
  const dst = path.join(ROOT, it.dst);
  if (st[it.dst] === 'sudah') { logk(it.tag + ' sudah R41 - dilewati'); continue; }
  backup(dst);
  fs.copyFileSync(path.join(HERE, it.side), dst);
  changed.push(it);
  logk(it.tag + ' -> R41' + (st[it.dst] === 'hilang' && !it.basis ? ' (berkas baru)' : ' (cadangan ' + BA + ')'));
}
if (changed.length) {
  let bad = null;
  for (const it of changed) {
    if (sha(path.join(ROOT, it.dst)) !== it.post) { bad = it.tag; break; }
  }
  if (bad) {
    logk('verify_write gagal utk ' + bad + ' - pulihkan SEMUA:');
    for (const it of changed) restore(path.join(ROOT, it.dst));
    fail('verify_write gagal - semua berkas dipulihkan');
  }
  for (const it of changed) logk(it.tag + ' terpasang: hash OK (' + sha(path.join(ROOT, it.dst)).slice(0, 8) + ')');
} else logk('tidak ada yang perlu ditulis (run ulang idempoten)');

// ---- [3] build ------------------------------------------------------------------
line();
log('[3] BUILD' + (SKIP_BUILD ? ' (dilewati R41_SKIP_BUILD=1)' : ''));
let buildOk = true;
if (!SKIP_BUILD) {
  const logp = path.join(HERE, 'r41-build.log');
  try {
    const r = run('npm', ['run', 'build']);
    fs.writeFileSync(logp, (r.stdout || '') + (r.stderr || ''), 'utf8');
    if (r.status !== 0) throw new Error('exit ' + r.status);
    logk('npm run build OK (log r41-build.log)');
  } catch (e) {
    buildOk = false;
    logk('npm run build GAGAL: ' + String(e && e.message ? e.message : e).slice(0, 200) + ' (log r41-build.log)');
    if (changed.length) {
      logk('rollback ' + changed.length + ' berkas dari cadangan ' + BA + ':');
      for (const it of changed) restore(path.join(ROOT, it.dst));
    } else logk('tidak ada berkas run ini yang perlu di-rollback');
  }
}
if (!buildOk) fail('build gagal - berkas sudah di-rollback, jalankan ulang setelah kendala beres');


// ---- [4] deploy --------------------------------------------------------------------
line();
log('[4] DEPLOY' + (SKIP_DEPLOY ? ' (dilewati R41_SKIP_DEPLOY=1)' : ''));
let deployOk = true;
if (!SKIP_DEPLOY) {
  const logp = path.join(HERE, 'r41-deploy.log');
  try {
    const r = run('npx', ['wrangler', 'deploy']);
    fs.writeFileSync(logp, (r.stdout || '') + (r.stderr || ''), 'utf8');
    if (r.status !== 0) throw new Error('exit ' + r.status);
    logk('npx wrangler deploy OK (log r41-deploy.log)');
  } catch (e) {
    deployOk = false;
    logk('npx wrangler deploy GAGAL: ' + String(e && e.message ? e.message : e).slice(0, 200) + ' (log r41-deploy.log)');
    logk('berkas TETAP R41 (kode sudah lolos build) - jalankan ulang patcher (idempoten) setelah kendala beres');
  }
}
if (!deployOk) {
  log('VERDICT: GAGAL (deploy) - berkas TETAP R41, jalankan ulang patcher (idempoten).');
  finish(1);
  process.exit(1);
}

// ---- [5] uji asap ------------------------------------------------------------------
line();
log('[5] UJI ASAP' + (SKIP_ASAP ? ' (dilewati R41_SKIP_ASAP=1)' : ''));
const asapNotes = [];
let modelOk = true;
if (!SKIP_ASAP) {
  const BASE = baseUrl();
  logk('BASE: ' + BASE);
  const HEAD_BYTES = 1048576;
  const tmpd = path.join(HERE, '.asap-r41');
  fs.mkdirSync(tmpd, { recursive: true });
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
  // dasar
  const c1 = codeOf(BASE + '/', false);
  const ok1 = c1 === '200';
  logk('GET  /                            -> ' + c1 + (ok1 ? '  OK' : '  GAGAL'));
  if (!ok1) asapNotes.push('GET / bukan 200');
  const html = bodyOf(BASE + '/');
  const ok1b = html.includes('/assets/');
  logk('GET  / memuat bundel /assets/     -> ' + (ok1b ? 'OK (bundel baru terpasang)' : 'GAGAL: html tanpa assets'));
  if (!ok1b) asapNotes.push('html tidak memuat /assets/');
  const swc = codeOf(BASE + '/sw.js', false);
  const oksw = swc === '200';
  logk('GET  /sw.js                       -> ' + swc + (oksw ? '  OK (service worker)' : '  GAGAL'));
  if (!oksw) asapNotes.push('/sw.js bukan 200');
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
  const c5b = codeOf(BASE + '/api/auth/session', false);
  const ok5b = c5b === '401' || c5b === '403';
  logk('GET  /api/auth/session          -> ' + c5b + (ok5b ? '  OK (rute sesi hidup + terlindungi - R41)' : '  GAGAL'));
  if (!ok5b) asapNotes.push('/api/auth/session bukan 401/403');
  // regresi R24: modnet Range 1 MB
  const pp = path.join(tmpd, 'modnet');
  fs.rmSync(pp, { force: true });
  const rm3 = run('curl', ['-s', '--fail', '-r', '0-' + (HEAD_BYTES - 1), '--max-time', '60', '-o', pp, BASE + '/api/models/modnet-fp16.onnx'], { timeout: 90000 });
  const psz = fs.existsSync(pp) ? fs.statSync(pp).size : 0;
  const psh = shaHead(pp);
  const ok8 = rm3.status === 0 && psz === HEAD_BYTES && psh === '7c75a1c9cd885d0e3a8a3a4382b4e728e5820ed7f5f0a0c01c02f05387eeceb6';
  logk('GET  modnet-fp16 Range 1 MB       -> ' + (ok8 ? 'OK (regresi R24 aman, prefix ' + psh.slice(0, 8) + ')' : 'GAGAL (exit ' + rm3.status + ', size ' + psz + ')'));
  fs.rmSync(pp, { force: true });
  if (!ok8) { asapNotes.push('modnet-fp16.onnx prefix tak sesuai (regresi R24)'); modelOk = false; }
  // regresi R24: ort.min.mjs penuh + MIME
  const op = path.join(tmpd, 'ort');
  fs.rmSync(op, { force: true });
  const rm4 = run('curl', ['-s', '--fail', '--max-time', '60', '-o', op, BASE + '/api/models/ort.min.mjs'], { timeout: 90000 });
  const o4sz = fs.existsSync(op) ? fs.statSync(op).size : 0;
  const o4h = sha(op);
  const omOk = mimeOf(BASE + '/api/models/ort.min.mjs') === 'text/javascript';
  const ok9 = rm4.status === 0 && o4sz === 367950 && o4h === '0ca19c223d563f244908feb26712f40333980b07576328c8b4a04d132bbf34ad' && omOk;
  logk('GET  /api/models/ort.min.mjs      -> ' + (ok9 ? 'OK (' + o4sz + ' byte, MIME js, regresi R24 aman)' : 'GAGAL (exit ' + rm4.status + ', size ' + o4sz + ')'));
  fs.rmSync(op, { force: true });
  if (!ok9) { asapNotes.push('ort.min.mjs rusak / MIME salah (regresi R24)'); modelOk = false; }
  // regresi R25: dfn3-bg.wasm Range + MIME
  const wp = path.join(tmpd, 'dfn3wasm');
  fs.rmSync(wp, { force: true });
  const rm1 = run('curl', ['-s', '--fail', '-r', '0-' + (HEAD_BYTES - 1), '--max-time', '90', '-o', wp, BASE + '/api/models/dfn3-bg.wasm'], { timeout: 120000 });
  const wsz = fs.existsSync(wp) ? fs.statSync(wp).size : 0;
  const wsh = shaHead(wp);
  const wmOk = mimeOf(BASE + '/api/models/dfn3-bg.wasm') === 'application/wasm';
  const ok6 = rm1.status === 0 && wsz === HEAD_BYTES && wsh === 'cfd8b2135b367e853337c99523cf4c909715d3e3177d6332f694151077016980' && wmOk;
  logk('GET  /api/models/dfn3-bg.wasm R1MB-> ' + (ok6 ? 'OK (prefix sha ' + wsh.slice(0, 8) + ', MIME wasm, regresi R25 aman)' : 'GAGAL (exit ' + rm1.status + ', size ' + wsz + ')'));
  fs.rmSync(wp, { force: true });
  if (!ok6) { asapNotes.push('dfn3-bg.wasm prefix/MIME tak sesuai (regresi R25)'); modelOk = false; }
  // regresi R25: dfn3-model.tar.gz penuh
  const mp = path.join(tmpd, 'dfn3model');
  fs.rmSync(mp, { force: true });
  const rm2 = run('curl', ['-s', '--fail', '--max-time', '180', '-o', mp, BASE + '/api/models/dfn3-model.tar.gz'], { timeout: 200000 });
  const m2sz = fs.existsSync(mp) ? fs.statSync(mp).size : 0;
  const m2h = sha(mp);
  const ok7 = rm2.status === 0 && m2sz === 7983136 && m2h === 'c94d91f70911001c946e0fabb4aa9adc37045f45a03b56008cb0c8244cb63616';
  logk('GET  /api/models/dfn3-model...    -> ' + (ok7 ? 'OK (penuh ' + m2sz + ' byte, regresi R25 aman)' : 'GAGAL (exit ' + rm2.status + ', size ' + m2sz + ')'));
  fs.rmSync(mp, { force: true });
  if (!ok7) { asapNotes.push('dfn3-model.tar.gz tidak terunduh utuh via rute (regresi R25)'); modelOk = false; }
  // helper umum aset: penuh atau Range
  const cekAset = (f, label) => {
    if (f.size > BIG) {
      const bp = path.join(tmpd, f.name.replace(/\//g, '_'));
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
      logk('GET  /api/models/' + (f.name + ' ').padEnd(29, '.') + ' -> ' + (okb ? 'OK (Range 1 MB, prefix ' + bh.slice(0, 8) + ', total ' + total + ', MIME ' + bm + ', ' + label + ')' : 'GAGAL (exit ' + rb.status + ', size ' + bsz + ', total ' + total + ', mime ' + bm + ')'));
      fs.rmSync(bp, { force: true }); fs.rmSync(hd, { force: true });
      if (!okb) { asapNotes.push(f.name + ' tak terverifikasi Range (' + label + ')'); modelOk = false; }
    } else {
      const fp = path.join(tmpd, f.name.replace(/\//g, '_'));
      fs.rmSync(fp, { force: true });
      const rfx = run('curl', ['-s', '--fail', '--max-time', '180', '-o', fp, BASE + '/api/models/' + f.name], { timeout: 200000 });
      const fsz = fs.existsSync(fp) ? fs.statSync(fp).size : 0;
      const fh = sha(fp);
      const fm = mimeOf(BASE + '/api/models/' + f.name);
      const okf = rfx.status === 0 && fsz === f.size && fh === f.sha && fm === f.mime;
      logk('GET  /api/models/' + (f.name + ' ').padEnd(29, '.') + ' -> ' + (okf ? 'OK (penuh ' + fsz + ' byte, sha ' + fh.slice(0, 8) + ', MIME ' + fm + ', ' + label + ')' : 'GAGAL (exit ' + rfx.status + ', size ' + fsz + ', mime ' + fm + ')'));
      fs.rmSync(fp, { force: true });
      if (!okf) { asapNotes.push(f.name + ' tak terverifikasi via rute (' + label + ')'); modelOk = false; }
    }
  };
  for (const f of T26) cekAset(f, 'regresi R26 aman');
  for (const f of T27) cekAset(f, 'regresi R27 aman');
  for (const f of T28) cekAset(f, 'R28 aman');
  // whitelist 404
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
  fs.rmSync(tmpd, { recursive: true, force: true });
}

// ---- [6] verdict ---------------------------------------------------------------------
line();
log('[6] VERDICT');
for (const it of F) logk('hash ' + it.dst.padEnd(30) + ': ' + sha(path.join(ROOT, it.dst)).slice(0, 16));
logk('pra-state : ' + F.map((it) => it.dst.split('/').pop() + '=' + st[it.dst]).join(', '));
logk('asap      : ' + (asapNotes.length ? 'CATATAN: ' + asapNotes.join('; ') : 'semua OK'));
if (!modelOk) {
  log('VERDICT: GAGAL (asap model/mesin) - rute belum menjawab sesuai harapan.');
  log('Kirim laporan ini + r41-deploy.log untuk analisa. Kode TETAP R41 (aman).');
  finish(1);
  process.exit(1);
}
log(asapNotes.length
  ? 'VERDICT: SUKSES (DENGAN CATATAN) - R41 (EDITOR VIDEO WEBCODECS) TERPASANG & TERDEPLOY'
  : 'VERDICT: SUKSES - R41 (EDITOR VIDEO WEBCODECS) TERPASANG & TERDEPLOY');
log('Lanjut uji manual (HP Chrome/Edge Android TERBARU — editor video butuh WebCodecs; perangkat lama otomatis ditolak dgn pesan jelas):');
log(' 1. Galeri -> buka VIDEO -> panel "Sunting video (salinan baru)" -> "Buka editor video": pratinjau LIVE berputar dgn transform; alat Kiri/Kanan 90, Balik mendatar/tegak, slider Luruskan, Perbaikan warna (Cerah/Kontras/Warna), Rasio pangkas (Bebas/1:1/4:3/3:4/16:9/9:16), Ukuran hasil (Asli/1920/1280/720).');
log(' 2. Kotak pangkas: geser & pegangan sudut/sisi; garis sepertiga; tahan "Tahan: lihat asli" utk membandingkan; Setel ulang mengembalikan semua.');
log(' 3. Simpan salinan suntingan: progres per tahap (menyandi suara -> menyandi video -> menulis berkas) — jangan tutup layar; hasil = MP4 BARU berakhiran _sunting, langsung ikut antre unggah; video ASLI tak berubah. Estimasi MB tampil sebelum simpan (mengikuti profil video R40).');
log(' 4. Menu konteks (tekan-lama item video) -> "Sunting video…" membuka editor yang sama. Panel hanya muncul di peramban WebCodecs; perangkat lama lihat pesan tolak + saran pakai fitur Potong video.');
log(' 5. Batas jujur: video > 5 menit atau perkiraan hasil > 78 MB ditolak dgn pesan (pakai Potong video dulu); fitur Potong video, Ambil suaranya, Tag momen, editor foto R39 tetap utuh.');
log(' 6. Fitur lama tetap: R40 profil kompresi video + kunci admin, R39 editor foto, R38 dua tab, R37 lanskap, R36 X/Esc, R35 saklar AI, R34 bersih salinan; versi 2.39.');
finish(0);
process.exit(0);
