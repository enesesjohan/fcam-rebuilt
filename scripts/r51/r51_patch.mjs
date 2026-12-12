#!/usr/bin/env node
// ============================================================================
// R51 PATCHER - Dasbor admin + ekspor CSV + blokir perangkat total + laporan
// percobaan masuk + peringatan kuota 80/95% (permintaan mase; target v2.49)
//   [0] Tata letak + gerbang hash 8 side file + migrasi 0015 (payload = sumber kebenaran)
//   [1] Gerbang pra-state:
//         - GUARD 63 berkas yang TIDAK disentuh R51: 53 warisan + 10 karya R51
//           (types/photos/api/merge/sync klien+worker/PreCapForm/GalleryScreen/
//            precaphist/migrasi 0014)
//         - tri-state 6 berkas diganti: pasca-R51 (v2.48) / sudah R51 / asing
//           (asing TIDAK menggagalkan gerbang - salinan asing disimpan ke
//            scripts/r51/asing-* utk forensik + diff settings vs side R51
//            dicetak + LANJUT; berkas tetap DITIMPA versi R51. Pola R47b.)
//         - berkas BARU (csv.ts + migrasi 0015): hilang = pasang;
//           sudah = idempoten; ADA tapi hash asing = STOP keras (migrasi
//           tidak boleh ditimpa buta).
//   [2] Pasang 8 berkas (backup .r51 keep-first; verify_write sha; rollback
//       bila gagal). 6 GANTI + 2 BARU (csv.ts + migrasi 0015).
//   [3] npm run build (gagal -> rollback berkas run ini)
//   [4] MIGRASI D1: npx wrangler d1 migrations apply sekolah-lens-v2 --remote
//       (CI=true, idempoten via tabel d1_migrations; 0015 = tabel device_bans
//       + login_log) - gagal -> VERDICT GAGAL, belum deploy.
//   [5] npx wrangler deploy (gagal -> berkas tetap R51, jalankan ulang)
//   [6] Uji asap: dasar (/ + /sw.js + html memuat /assets/ baru, ping,
//       reserve 401/403, folders 401, copy 403, session 401, projects 401,
//       /s 200 html, aset regresi R24-R28 + whitelist 404 + rute admin baru
//       terlindungi 401).
//   [7] VERDICT + daftar uji manual (admin di laptop + staf di HP).
// DESAIN R51: (a) DASBOR - kartu ringkas seluruh lembaga (workspace aktif,
//   foto + favorit, penyimpanan + meter, perangkat aktif 24 jam, percobaan
//   masuk 24 jam) di puncak halaman admin; (b) EKSPOR CSV - laporan workspace
//   & percobaan masuk jadi berkas CSV (pemisah ; + desimal koma + BOM UTF-8 -
//   langsung terbuka rapi di Excel Indonesia; semua sel di-escape); (c) BLOKIR
//   PERANGKAT TOTAL - device_bans lintas workspace: tombol "Ban total" di
//   panel perangkat mengakhiri SEMUA sesi perangkat itu & menolak
//   login/aktivasi berikutnya SETELAH rate-limit TAPI sebelum kredensial
//   diperiksa (tidak membakar bucket & tidak bocor benar/salah); alasan +
//   label snapshot tercatat; buka blokir kapan saja; (d) LAPORAN PERCOBAAN
//   MASUK - login_log mencatat SEMUA percobaan (staf + admin, berhasil &
//   gagal + alasan + IP + perangkat), otomatis dipangkas 2000 baris, filter
//   "hanya gagal" + kursor + CSV; (e) PERINGATAN KUOTA - banner admin 80%
//   kuning / 95% merah + meter tabel berwarna + toast staf SEKALI per hari
//   per perangkat mulai 80% (merah di 95%); (f) kolom bintang favorit di
//   tabel workspace (lanjutan migrasi R51 photos.starred).
// ============================================================================
import { spawnSync } from 'node:child_process';
import crypto from 'node:crypto';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const HERE = path.dirname(fileURLToPath(import.meta.url));   // scripts/r51
const ROOT = path.resolve(HERE, '..', '..');                 // akar proyek
const SKIP_BUILD = process.env.R51_SKIP_BUILD === '1';
const SKIP_DEPLOY = process.env.R51_SKIP_DEPLOY === '1';
const SKIP_ASAP = process.env.R51_SKIP_ASAP === '1';
const SKIP_MIGRATE = process.env.R51_SKIP_MIGRATE === '1';

// ---- hash side file R51 (payload = sumber kebenaran) + basis (pasca-R49, v2.47) ----
const H = {
  authR51Side: 'a65cbdf71d4818ffcae43f48ef4c209ee86c4521c2c0929be58c592834fd851e', // side R51: worker/src/auth.ts (ganti)
  adminR51Side: 'f5b6a0e7afd46c53063095d5ee62019eb3d6945a3519024eb5798c22248d503a', // side R51: worker/src/admin.ts (ganti)
  adminappR51Side: '22fd336bc96a48e39dfb32d1e8eac1a82c58647a16406340a8bd30ab2226e1c0', // side R51: src/admin/AdminApp.tsx (ganti)
  appR51Side: 'd47ce1335850cbae3ffa08d8059f418bf369df817931f5668ae091111c667130', // side R51: src/App.tsx (ganti)
  settingsR51Side: '9cf85636772b28bf09c7a7c461edede244ee10295f4511c3df6bae07e49cfc75', // side R51: src/lib/settings.ts (ganti)
  appcssR51Side: 'bc9bf00f6aa6531384bb15a779b226d9646bda6892fd80f7235144a3297bfffe', // side R51: src/styles/app.css (ganti)
  csvR51: 'c76523217fcf2d4ee7de3af29e17f911f1e09eb05297a66e35d7d5179dd192fd', // berkas BARU R51: src/lib/csv.ts
  mig15W: '0c76678ae2e13ab578780e5115a759949152d26274a5a20b844e40a6f15e43a9', // migrasi BARU R51: worker/migrations/0015_device_ban_login_log.sql
  g00: 'd9075cbd52dca94fbca044473ac9ecc9eedf68faad45a77d1e9e6bac0b824f6b', // GUARD warisan
  g01: '7dd1d67d583e4a2f314c343928d310743b08ff0ebd3c62d75416af31545b2a9f', // GUARD warisan
  g02: '79e5cc9a62d8c310a818c6089f47544233b28b9476c458587b75fdf79aea00e5', // GUARD warisan
  g03: '1e1dac132ecd898195adf32d58e6c65765878321bceb7c2e8f59e88c471d7529', // GUARD warisan
  g04: '7348053087a45d7edd996f6c27f55a97fe4ccd5c931610452c333b4a223d8244', // GUARD warisan
  g05: 'b62c281552e30eda8aaabad0edf814bbe692b636d95230cbc73c60457074f2e9', // GUARD warisan
  g06: 'b8dcc5363de8798840b9e339315ca0c569e196c79cb40dcf3536795b10823f6a', // GUARD warisan
  g07: '0b760468e59130f12ac680dadbcf3d140ac2dd95d9082e214aff661e09511fb6', // GUARD warisan
  g08: 'bcb8f8203230a368b0a4e845e6df73ac08cce1794f7c612330ce855caa8ccdde', // GUARD warisan
  g09: 'cafa78302710be262872735a07fb20ce28d67a3d3cba22f25f4989fdc63933a3', // GUARD warisan
  g10: 'bda8c6d190b945d092deab6e82be407d3055cff994e88cd2b722a7e248559123', // GUARD warisan
  g11: 'a58becbb2b99eec41735413289ee448fe3711d5f32a4038a307370fc3eebfb52', // GUARD warisan
  g12: 'd3e236a95390dd2bc4f1cbd5240cf465834fadc2489cb525d3d65433a8e13d3b', // GUARD warisan
  g13: 'd84ef61bc84d086349303f5aed70b31ea5477cfe508725c894dd9834b4298f1a', // GUARD warisan
  g14: '8417200994e3cf723b3857d2f0f61342434672d8a9558188f3c8f2b06f45f2b8', // GUARD warisan
  g15: 'fda33d090d62e87f082f7551d9da7a0410f18271d61d89b3dec6516596a3c8f3', // GUARD warisan
  g16: '3287ccb9624d0191c416255f0acc0b7868af3357961dab7b171b21e04e1ac55a', // GUARD warisan
  g17: '5a47ea5901c507542f6bec506271d550e0784d3495ca4a71d3032800a2ebef53', // GUARD warisan
  g18: '23f1d29f8a74b1ac1a8c4076f7fef09d5a8fba648032a1879230385efcd558ce', // GUARD warisan
  g19: '7aad87c7dd03c960ad6efbad715bdc78daa9dbca90a2f44867998fca42401c8b', // GUARD warisan
  g20: '43d1b6735eae0327f8407ff401294f8adbcada00ecc4b46163f18d38e038bb86', // GUARD warisan
  g21: '151c9b9c6b7c3eb295be799dc98b233ab3f32b23dbc3e2c22fb83d518571a50b', // GUARD warisan
  g22: '2a1f4936b7334561ad22d65c53b846b9e1533f28f0e26c48109d245bb98a36b4', // GUARD warisan
  g23: '4b52f1ba0062fd00b5308757d7f5b55f9e7bb2b4c02e5f1acf3f98e0998b4886', // GUARD warisan
  g24: '72664a3fc57951a3224cc85862754654e1b04c873a47bd7167fd191093b54026', // GUARD warisan
  g25: 'd0ef98fdbe0b3b0cb318dab28728968994067a7de909de48a06f31ccb0a529a1', // GUARD warisan
  g26: 'bf41e1dbf6f3502e14759234a8c3edc340a1ca5dabb88ef0d24b317f67e49256', // GUARD warisan
  g27: 'ce32dbfb289cbce7e7a7e60d5ff7625c04dad1d42bdeee2ac9168e1f8dfba89c', // GUARD warisan
  g28: '2e42efd57016610e04038fd19c4a2a3db1a6e9245a83f946005cbb6e6ada62c0', // GUARD warisan
  g29: '4411d26f62ba708fa12316dcfdf15aaab68965d670a59e0b40115e2bcc138557', // GUARD warisan
  g30: 'f76545fd6bba30323b12540892128d41948c4809768b492bacca64951fd387a4', // GUARD warisan
  g31: 'af7a8d2a3f334e94bf4ebf63d0edf3cfe810e5662da2c977a4d542f95526bda1', // GUARD warisan
  g32: 'ba2d3c1d5af0b05dd4bf159c9786f1152853acaae52caf8c83a404b3c810dee6', // GUARD warisan
  g33: 'b414d994d99338ec19b1a390bb0982fd85550d1a1ed52b95d2e86a4137314c2b', // GUARD warisan
  g34: '34c969f9de2b5cff7f192d4faa601133436890a212e5844c2b0962ef3aa947fb', // BASIS utk F R51 (karya R44/R49/R48)
  g35: '6ae1a0a732e45d56859716a7d1f22aab4237d65bafe513e7fc495556a886a590', // GUARD warisan
  g36: '7569b05fca5f1a62eb5a8b0f9f5667f7c2978ff55acf83d869a566d53305fb76', // GUARD warisan
  g37: 'e8a83974874e015c0dc9a0a61aa5823d3a098d6e9740c3801bee9805a7357b04', // GUARD warisan
  g38: 'cdaeec97c59b23ba4a6620166ad3300894ac1e1d81d42da01914c55318e5b5b4', // GUARD warisan
  g39: '3bf601ecb3fd98d243dab6664aa0cfae3fdf35b34f9bc24885924a8c3f9ce67a', // GUARD warisan
  g40: '6b40cdce1b4cfb34a60bc54729487fcd223780f97b1029c2daa315b953a0463b', // GUARD warisan
  g41: 'e639207edf7022448267946277e2d8b178e5fdf9cde096bd6c873fbecf8eb51a', // GUARD warisan
  g42: '784a68cd68b61a717f520e683a99f856ea9b89f2fd5e9095639bf5f8bdd94f64', // GUARD warisan
  g43: '5efdd77ad5447976b780fbca662484fa29f8cbd7c5108b0f6eb449a3d8f9adb0', // GUARD warisan
  g44: '8aa86c6082421ec3bca513e8d42921585acf9050f52049b2db5fc7afa8e1535f', // GUARD warisan
  g45: '688fba07893f1824937af29316eb3ef1c9466885c7ddbff5500381cf1b98feae', // GUARD warisan
  g46: '19b787c1b25318881cba8e369d4e67ff96ad54c92773c122da2fd6e937931678', // GUARD warisan
  g47: '045406757fc21dc866dfcddb09837748f8212e65b21c89d5945bafa43d5def1d', // GUARD warisan
  g48: '740b1bf99569e3e3c7a395e8855100511055e1c9b899c713eef5f785d9c797e5', // BASIS utk F R51 (karya R44/R49/R48)
  g49: '9ff0da85afa452d730dd56fb0251be2556bfb5eee694b971f1ebef52f05a54b9', // GUARD warisan
  g50: 'd553cd06b321dbcab152d4e8bddd88f356fe58707c65df5d44396da27e49f67c', // GUARD warisan
  g51: '6a5b7f655771b7bc28cf653ce496d0cf2fe077cf4078f307afcdf047bf205019', // GUARD warisan
  k00: '3e83b8fd561b0a982aaef702390098587fd915d1c155783e02b9f945a51c2747', // GUARD warisan
  k01: '7dd6b475ee029d018167051c0bb160dbd329b2fd7c03df74709eb739eed95280', // BASIS utk F R51 (karya R44/R49/R48)
  k02: '1931f4d70cd9fa99f12589e44cf01eea762959bc83b25289854a9a52fc496a62', // GUARD warisan
  k03: 'eb16eaaf005a5620ee1712a64d4c20b490d795ed22ed13e9583c27d7033e5cce', // BASIS utk F R51 (karya R44/R49/R48)
  k04: '4b43a5e0502f436497788ab0cfd6baad15f0e6a8be9207ff9ad2dda5af6b6095', // GUARD warisan
  settingsR51Basis: '65a491739f86e6a2466a3dc5aa84c8381516e2160fdbe6097b98f5e98e827304', // basis pasca-R50 (v2.48): src/lib/settings.ts
  appcssR51Basis: 'cae52005697a3da806a80b1c76e119c3347922b68ef65390bf013709a4707bd6', // basis pasca-R50 (v2.48): src/styles/app.css
  r50Types: '5f64b170064d2938dfa063eeac4d3b3460e5d3d2a65585cbc74750b9462b9375', // GUARD karya R50: src/lib/types.ts
  r50Photos: '24ade53a535c8a343c9936f3b16379280e4b24c9d1a38e8974662b03edb61729', // GUARD karya R50: src/lib/photos.ts
  r50Api: 'eb72fb0ae71e411b58f0d19b8ada5e185b18061ba54d9f4bb2907ea939f4a117', // GUARD karya R50: src/lib/api.ts
  r50Merge: 'e62cd437c749bc827906b60bf33790e31db0a8c761d5f20ecdf505b35cb02c90', // GUARD karya R50: src/lib/merge.ts
  r50Sync: '7d3801dfc0a6836b758680a2e374cf2bf4dae9aea90848d26135035260d5d848', // GUARD karya R50: src/lib/sync.ts
  r50WSync: 'f9d8cafb54fd4d511529ddb1b2c1dd0204be67f1f2b1792563fa57923b79dd4d', // GUARD karya R50: worker/src/sync.ts
  r50PreCap: '7c2aad513adf0c9edaaa6cf13e8d5c147fdb426f449f7c46d4defc8440a69488', // GUARD karya R50: src/components/PreCapForm.tsx
  r50Gallery: 'c0832574e294bfcc90075ff77efe0d863c7d6a0f38ceaf7c77bdc699463e264e', // GUARD karya R50: src/screens/GalleryScreen.tsx
  r50PrecapHist: '7d9908bd22191a0fed8fc30a89380f5fd318e0c94073841df793fc9e37554a38', // GUARD karya R50 (BARU di R50): src/lib/precaphist.ts
  r50Mig14: '332fc950d7f8685c830980bd6b680d3274cb9fa3245feb9165744e27446e3113', // GUARD karya R50: worker/migrations/0014_photo_starred.sql (SUDAH diterapkan)
};

// ---- 8 pasangan side -> tujuan (6 GANTI + 2 BARU csv.ts + migrasi 0015) ------
const F = [
  { side: 'auth-r51.ts', dst: 'worker/src/auth.ts', post: H.authR51Side, basis: H.g34, tag: 'worker/src/auth.ts' },
  { side: 'admin-r51.ts', dst: 'worker/src/admin.ts', post: H.adminR51Side, basis: H.k03, tag: 'worker/src/admin.ts' },
  { side: 'adminapp-r51.tsx', dst: 'src/admin/AdminApp.tsx', post: H.adminappR51Side, basis: H.k01, tag: 'src/admin/AdminApp.tsx' },
  { side: 'app-r51.tsx', dst: 'src/App.tsx', post: H.appR51Side, basis: H.g48, tag: 'src/App.tsx' },
  { side: 'settings-r51.ts', dst: 'src/lib/settings.ts', post: H.settingsR51Side, basis: H.settingsR51Basis, tag: 'src/lib/settings.ts' },
  { side: 'appcss-r51.css', dst: 'src/styles/app.css', post: H.appcssR51Side, basis: H.appcssR51Basis, tag: 'src/styles/app.css' },
  { side: 'csv-r51.ts', dst: 'src/lib/csv.ts', post: H.csvR51, basis: null, tag: 'src/lib/csv.ts', baru: true },
  { side: '0015_device_ban_login_log.sql', dst: 'worker/migrations/0015_device_ban_login_log.sql', post: H.mig15W, basis: null, tag: 'worker/migrations/0015_device_ban_login_log.sql', baru: true, mig: true },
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
  const out = path.join(HERE, 'r51-patch-report.txt');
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
  let b = process.env.R51_BASE || 'https://focas.alfurqon.or.id';
  if (b.endsWith('/')) b = b.slice(0, -1);
  return b;
}

// ---- [0] tata letak + gerbang side file --------------------------------------
line();
log('R51 PATCHER - Dasbor admin + ekspor CSV + blokir perangkat total + laporan masuk + peringatan kuota (target v2.49; worker + klien + migrasi D1 0015)');
line();
for (const it of F) {
  const sp = path.join(HERE, it.side);
  if (!fs.existsSync(sp)) fail('side file tidak ada: ' + it.side);
  const h = sha(sp);
  if (h !== it.post) fail(it.side + ' rusak/tidak versi R51 (hash ' + h.slice(0, 8) + ')');
}
log('Gerbang side file LOLOS (8 berkas payload utuh, sha OK)');

// ---- [1] gerbang pra-state ---------------------------------------------------
// ---- GUARD 63 berkas yang TIDAK disentuh R51 (53 warisan + 10 karya R50; hash pasca-R50) ----
const GUARDS = [
  ['worker/src/index.ts', H.g00, 'pasca-R24-B1'],
  ['worker/src/models.ts', H.g01, 'pasca-R28'],
  ['worker/src/env.ts', H.g02, 'pasca-R22'],
  ['worker/src/util.ts', H.g03, 'pasca-R23'],
  ['worker/src/mediastore.ts', H.g04, 'pasca-R28'],
  ['worker/src/media.ts', H.g05, 'pasca-R25'],
  ['src/lib/pwa.ts', H.g06, 'pasca-R29'],
  ['src/lib/photoeditor.ts', H.g07, 'Rilis-39 editor foto'],
  ['src/components/PhotoEditor.tsx', H.g08, 'Rilis-39 editor foto'],
  ['src/lib/copyclip.ts', H.g09, 'pasca-R23'],
  ['src/lib/audiostudio.ts', H.g10, 'R20-R22'],
  ['src/lib/cutout.ts', H.g11, 'pasca-R24-B2'],
  ['src/lib/denoise.ts', H.g12, 'pasca-R25'],
  ['src/lib/ocr.ts', H.g13, 'R26 mesin OCR'],
  ['src/lib/db.ts', H.g14, 'basis IDB utama v3'],
  ['src/lib/blobstore.ts', H.g15, 'pra-R47'],
  ['src/lib/ocrcorpus.ts', H.g16, 'R30 korpus OCR'],
  ['src/lib/phash.ts', H.g17, 'R31 indeks pHash'],
  ['src/lib/semantic.ts', H.g18, 'Rilis-32 label pintar'],
  ['src/lib/slabels.ts', H.g19, 'Rilis-32 label pintar'],
  ['src/lib/sstats.ts', H.g20, 'Rilis-33 dasbor'],
  ['src/lib/localclean.ts', H.g21, 'Rilis-34 bersih salinan'],
  ['src/components/Dialog.tsx', H.g22, 'Rilis-36 tombol X/Esc'],
  ['src/components/InfoDot.tsx', H.g23, 'Rilis-36 ikon info'],
  ['src/components/AudioRecorder.tsx', H.g24, 'Rilis-36 rekam audio'],
  ['src/lib/compression.ts', H.g25, 'Rilis-40 ladder video'],
  ['src/camera/useCamera.ts', H.g26, 'Rilis-40 kamera 30fps'],
  ['src/lib/videostudio.ts', H.g27, 'Rilis-40 cap ladder'],
  ['src/components/SystemInfoModal.tsx', H.g28, 'Rilis-40 seksi video'],
  ['worker/migrations/0009_video_profile.sql', H.g29, 'Rilis-40 migrasi (SUDAH diterapkan)'],
  ['src/lib/videoeditor.ts', H.g30, 'Rilis-41 editor video'],
  ['src/components/VideoEditor.tsx', H.g31, 'Rilis-41 editor video'],
  ['worker/migrations/0010_device_sessions.sql', H.g32, 'Rilis-42 migrasi (SUDAH diterapkan)'],
  ['src/components/LockScreen.tsx', H.g33, 'Rilis-43 kunci layar'],
  ['worker/migrations/0011_device_projects.sql', H.g35, 'Rilis-44 migrasi (SUDAH diterapkan)'],
  ['src/screens/AuthScreen.tsx', H.g36, 'Rilis-44 deviceId login'],
  ['src/screens/ListsScreen.tsx', H.g37, 'Rilis-44 project dibatasi'],
  ['src/lib/devicelock.ts', H.g38, 'Rilis-46 fix loop kunci layar'],
  ['src/lib/update.ts', H.g39, 'Rilis-46 cek pembaruan (BARU R46)'],
  ['src/lib/search.ts', H.g40, 'karya R47 terpasang'],
  ['shared/validation.ts', H.g41, 'karya R47 terpasang'],
  ['shared/filename.ts', H.g42, 'karya R47 terpasang'],
  ['src/screens/ReviewScreen.tsx', H.g43, 'karya R47 terpasang'],
  ['worker/src/photocopy.ts', H.g44, 'karya R47 terpasang'],
  ['worker/migrations/0012_photo_extra_names.sql', H.g45, 'karya R47 terpasang (migrasi SUDAH diterapkan)'],
  ['src/styles/tokens.css', H.g46, 'karya R48 terpasang'],
  ['src/main.tsx', H.g47, 'karya R48 terpasang'],
  ['src/screens/SettingsScreen.tsx', H.g49, 'karya R48 terpasang'],
  ['src/components/BottomNav.tsx', H.g50, 'karya R48 terpasang'],
  ['src/components/Sidebar.tsx', H.g51, 'karya R48 terpasang'],
  ['src/screens/CameraScreen.tsx', H.k00, 'karya R49 terpasang'],
  ['worker/src/uploads.ts', H.k02, 'karya R49 terpasang'],
  ['worker/migrations/0013_device_capture_policy.sql', H.k04, 'karya R49 terpasang (migrasi SUDAH diterapkan)'],
  ['src/lib/types.ts', H.r50Types, 'karya R50 terpasang'],
  ['src/lib/photos.ts', H.r50Photos, 'karya R50 terpasang'],
  ['src/lib/api.ts', H.r50Api, 'karya R50 terpasang'],
  ['src/lib/merge.ts', H.r50Merge, 'karya R50 terpasang'],
  ['src/lib/sync.ts', H.r50Sync, 'karya R50 terpasang'],
  ['worker/src/sync.ts', H.r50WSync, 'karya R50 terpasang'],
  ['src/components/PreCapForm.tsx', H.r50PreCap, 'karya R50 terpasang'],
  ['src/screens/GalleryScreen.tsx', H.r50Gallery, 'karya R50 terpasang'],
  ['src/lib/precaphist.ts', H.r50PrecapHist, 'karya R50 terpasang (BARU R50)'],
  ['worker/migrations/0014_photo_starred.sql', H.r50Mig14, 'karya R50 terpasang (migrasi SUDAH diterapkan)'],
];
for (const [rel, want, label] of GUARDS) {
  const p = path.join(ROOT, rel);
  const h = sha(p);
  if (h !== want) fail(rel + ' tak dikenal (' + (h ? h.slice(0, 8) : 'hilang') + ', harap ' + want.slice(0, 8) + ' ' + label + ') - R51 TIDAK menyentuhnya; kirim laporan ini');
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
const asing = [];
for (const it of F) {
  if (it.baru) {
    // Gerbang berkas BARU (csv.ts + migrasi 0015): hilang = pasang; sudah = idempoten;
    // ADA tapi hash tak dikenal = STOP keras (migrasi tidak boleh ditimpa buta).
    const dst = path.join(ROOT, it.dst);
    if (!fs.existsSync(dst)) { st[it.dst] = 'hilang'; }
    else if (sha(dst) === it.post) { st[it.dst] = 'sudah'; }
    else { fail(it.dst + ' sudah ada tapi hash tak dikenal (' + sha(dst).slice(0, 8) + ') - migrasi tidak boleh ditimpa buta; kirim laporan ini'); }
    logk(it.dst.padEnd(30) + ': ' + st[it.dst] + ' (berkas BARU R51)');
    continue;
  }
  const dst = path.join(ROOT, it.dst);
  st[it.dst] = triState(dst, it.basis, it.post, it.dst);
  if (st[it.dst] === 'asing') {
    // Pola R47b: simpan salinan asing utk forensik, lalu LANJUT - berkas akan
    // ditimpa side R51 (payload = sumber kebenaran; cadangan .r51 keep-first
    // juga memuat versi asing ini). GUARD 58 tetap gagal keras.
    const sv = path.join(HERE, 'asing-' + it.dst.replace(/\//g, '__'));
    let sz = -1;
    try { fs.copyFileSync(dst, sv); sz = fs.statSync(sv).size; } catch {}
    logk('PERHATIAN: ' + it.dst + ' berisi versi ASING (' + sha(dst).slice(0, 16) + (sz >= 0 ? ', ' + sz + ' byte' : '') + ') - salinan: scripts/r51/' + path.basename(sv));
    if (it.dst === 'src/lib/settings.ts') {
      const ref = path.join(ROOT, 'scripts', 'r50', 'settings-r50.ts');
      if (fs.existsSync(ref)) {
        const d = run('diff', ['-u', ref, dst], { timeout: 30000 });
        const dt = String((d && d.stdout) || '') + String((d && d.stderr) || '');
        logk('diff vs scripts/r50/settings-r50.ts (maks 60 baris pertama):');
        for (const ln of dt.split('\n').slice(0, 60)) logk('  | ' + ln);
      } else {
        logk('referensi diff scripts/r50/settings-r50.ts tidak ada - diff dilewati');
      }
    }
    asing.push(it.dst);
  }
  logk(it.dst.padEnd(30) + ': ' + st[it.dst]);
}
if (asing.length) log('CATATAN R51: ' + asing.length + ' berkas versi asing disimpan lalu AKAN DITIMPA versi R51: ' + asing.join(', '));
log('Pra-state LOLOS');

// ---- [2] pasang berkas --------------------------------------------------------
line();
log('[2] PASANG 8 BERKAS (R51: 6 ganti + 2 BARU csv.ts + migrasi 0015)');
const BA = '.r51';
function backup(p) {
  if (!fs.existsSync(p)) return false;
  const b = p + BA;
  if (!fs.existsSync(b)) fs.copyFileSync(p, b);
  return true;
}
function restore(p) {
  const b = p + BA;
  if (fs.existsSync(b)) { fs.copyFileSync(b, p); logk('  pulih ' + RP(p) + ' -> ' + sha(p).slice(0, 8)); }
  else { fs.rmSync(p, { force: true }); logk('  hapus ' + RP(p) + ' (tak ada versi lama)'); }
}
const changed = [];
for (const it of F) {
  const dst = path.join(ROOT, it.dst);
  if (st[it.dst] === 'sudah') { logk(it.tag + ' sudah R51 - dilewati'); continue; }
  backup(dst);
  fs.mkdirSync(path.dirname(dst), { recursive: true });
  fs.copyFileSync(path.join(HERE, it.side), dst);
  changed.push(it);
  logk(it.tag + ' -> R51 (' + (it.baru ? 'BERKAS BARU' : 'cadangan ' + BA) + ')');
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
log('[3] BUILD' + (SKIP_BUILD ? ' (dilewati R51_SKIP_BUILD=1)' : ''));
let buildOk = true;
if (!SKIP_BUILD) {
  const logp = path.join(HERE, 'r51-build.log');
  try {
    const r = run('npm', ['run', 'build']);
    fs.writeFileSync(logp, (r.stdout || '') + (r.stderr || ''), 'utf8');
    if (r.status !== 0) throw new Error('exit ' + r.status);
    logk('npm run build OK (log r51-build.log)');
  } catch (e) {
    buildOk = false;
    logk('npm run build GAGAL: ' + String(e && e.message ? e.message : e).slice(0, 200) + ' (log r51-build.log)');
    if (changed.length) {
      logk('rollback ' + changed.length + ' berkas dari cadangan ' + BA + ':');
      for (const it of changed) restore(path.join(ROOT, it.dst));
    } else logk('tidak ada berkas run ini yang perlu di-rollback');
  }
}
if (!buildOk) fail('build gagal - berkas sudah di-rollback, jalankan ulang setelah kendala beres');

// ---- [4] MIGRASI D1 (sebelum deploy; aditif & idempoten) ----------------------
line();
log('[4] MIGRASI D1' + (SKIP_MIGRATE ? ' (dilewati R51_SKIP_MIGRATE=1)' : ' (CI=true, idempoten via tabel d1_migrations)'));
let migOk = true;
if (!SKIP_MIGRATE) {
  const logp = path.join(HERE, 'r51-migrate.log');
  try {
    const r = run('npx', ['wrangler', 'd1', 'migrations', 'apply', 'sekolah-lens-v2', '--remote'], { env: Object.assign({}, process.env, { CI: 'true' }) });
    fs.writeFileSync(logp, (r.stdout || '') + (r.stderr || ''), 'utf8');
    if (r.status !== 0) throw new Error('exit ' + r.status);
    const out = (r.stdout || '') + (r.stderr || '');
    logk('npx wrangler d1 migrations apply OK (log r51-migrate.log)');
    if (/0014_photo_starred/.test(out)) logk('migrasi 0014 terdeteksi di output (kolom photos.starred siap)');
    else logk('catatan: 0014 tak muncul di output (kemungkinan sudah diterapkan sebelumnya - idempoten)');
  } catch (e) {
    migOk = false;
    logk('npx wrangler d1 migrations apply GAGAL: ' + String(e && e.message ? e.message : e).slice(0, 200) + ' (log r51-migrate.log)');
  }
}
if (!migOk) {
  log('VERDICT: GAGAL (migrasi D1) - berkas TETAP R51 tapi BELUM dideploy; jalankan ulang patcher (idempoten) setelah kendala beres.');
  finish(1);
  process.exit(1);
}

// ---- [5] deploy (SETELAH migrasi D1 sukses) -------------------------------------
line();
log('[5] DEPLOY' + (SKIP_DEPLOY ? ' (dilewati R51_SKIP_DEPLOY=1)' : ''));
let deployOk = true;
if (!SKIP_DEPLOY) {
  const logp = path.join(HERE, 'r51-deploy.log');
  try {
    const r = run('npx', ['wrangler', 'deploy']);
    fs.writeFileSync(logp, (r.stdout || '') + (r.stderr || ''), 'utf8');
    if (r.status !== 0) throw new Error('exit ' + r.status);
    logk('npx wrangler deploy OK (log r51-deploy.log)');
  } catch (e) {
    deployOk = false;
    logk('npx wrangler deploy GAGAL: ' + String(e && e.message ? e.message : e).slice(0, 200) + ' (log r51-deploy.log)');
    logk('berkas TETAP R51 (kode sudah lolos build) - jalankan ulang patcher (idempoten) setelah kendala beres');
  }
}
if (!deployOk) {
  log('VERDICT: GAGAL (deploy) - berkas TETAP R51, jalankan ulang patcher (idempoten).');
  finish(1);
  process.exit(1);
}

// ---- [6] uji asap ------------------------------------------------------------------
line();
log('[6] UJI ASAP' + (SKIP_ASAP ? ' (dilewati R51_SKIP_ASAP=1)' : ''));
const asapNotes = [];
let modelOk = true;
if (!SKIP_ASAP) {
  const BASE = baseUrl();
  logk('BASE: ' + BASE);
  const HEAD_BYTES = 1048576;
  const tmpd = path.join(HERE, '.asap-r51');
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
  logk('GET  /api/auth/session          -> ' + c5b + (ok5b ? '  OK (rute sesi hidup + terlindungi - R42)' : '  GAGAL'));
  // R51: rute admin baru wajib terlindungi (401 tanpa sesi admin)
  const c51a = codeOf(BASE + '/api/admin/dashboard', false);
  const ok51a = c51a === '401' || c51a === '403';
  logk('GET  /api/admin/dashboard          -> ' + c51a + (ok51a ? '  OK (terlindungi - R51)' : '  GAGAL'));
  if (!ok51a) asapNotes.push('/api/admin/dashboard bukan 401/403');
  const c51b = codeOf(BASE + '/api/admin/login-log', false);
  const ok51b = c51b === '401' || c51b === '403';
  logk('GET  /api/admin/login-log          -> ' + c51b + (ok51b ? '  OK (terlindungi - R51)' : '  GAGAL'));
  if (!ok51b) asapNotes.push('/api/admin/login-log bukan 401/403');
  const c51c = codeOf(BASE + '/api/admin/device-bans', false);
  const ok51c = c51c === '401' || c51c === '403';
  logk('GET  /api/admin/device-bans        -> ' + c51c + (ok51c ? '  OK (terlindungi - R51)' : '  GAGAL'));
  if (!ok51c) asapNotes.push('/api/admin/device-bans bukan 401/403');
  if (!ok5b) asapNotes.push('/api/auth/session bukan 401/403');
  const c5c = codeOf(BASE + '/api/projects', false);
  const ok5c = c5c === '401' || c5c === '403';
  logk('GET  /api/projects               -> ' + c5c + (ok5c ? '  OK (rute project+delegasi hidup + terlindungi - R44/R49)' : '  GAGAL'));
  if (!ok5c) asapNotes.push('/api/projects bukan 401/403');
  const c5d = codeOf(BASE + '/s', false);
  const m5d = mimeOf(BASE + '/s');
  const ok5d = c5d === '200' && m5d.includes('text/html');
  logk('GET  /s (halaman staf R17)        -> ' + c5d + ' ' + (m5d.split(';')[0] || '?') + (ok5d ? '  OK (mesin tautan tetap hidup - R47)' : '  GAGAL'));
  if (!ok5d) asapNotes.push('/s bukan 200 html (mesin R17)');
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

// ---- [7] verdict ---------------------------------------------------------------------
line();
log('[7] VERDICT');
for (const it of F) logk('hash ' + it.dst.padEnd(30) + ': ' + sha(path.join(ROOT, it.dst)).slice(0, 16));
logk('pra-state : ' + F.map((it) => it.dst.split('/').pop() + '=' + st[it.dst]).join(', '));
logk('asap      : ' + (asapNotes.length ? 'CATATAN: ' + asapNotes.join('; ') : 'semua OK'));
if (!modelOk) {
  log('VERDICT: GAGAL (asap model/mesin) - rute belum menjawab sesuai harapan.');
  log('Kirim laporan ini + r51-deploy.log untuk analisa. Kode TETAP R51 (aman).');
  finish(1);
  process.exit(1);
}
log(asapNotes.length
  ? 'VERDICT: SUKSES (DENGAN CATATAN) - R51 (DASBOR ADMIN + EKSPOR CSV + BLOKIR PERANGKAT TOTAL + LAPORAN MASUK + PERINGATAN KUOTA) TERPASANG & TERDEPLOY'
  : 'VERDICT: SUKSES - R51 (DASBOR ADMIN + EKSPOR CSV + BLOKIR PERANGKAT TOTAL + LAPORAN MASUK + PERINGATAN KUOTA) TERPASANG & TERDEPLOY');
log(' 1. Dasbor: buka halaman admin (laptop) -> panel "Dasbor lembaga" di puncak: kartu Workspace aktif X/Y (+chip dikunci), Foto tersimpan + favorit, Penyimpanan (meter + persen lembaga), Perangkat aktif (24 jam), Percobaan masuk (24 jam + chip merah jumlah gagal).');
log(' 2. Ekspor CSV workspace: tombol "Ekspor CSV" di kanan judul tabel Workspace -> berkas fcam-workspace-<tanggal>.csv terunduh; buka di Excel -> 12 kolom rapi tanpa dialog impor (pemisah ; + BOM UTF-8).');
log(' 3. Ekspor CSV masuk: panel "Laporan percobaan masuk" -> "Ekspor CSV" -> fcam-masuk-<tanggal>.csv berisi waktu;hasil;kode;perangkat;IP;alasan.');
log(' 4. Laporan masuk: dari HP staf, keluar lalu masuk dgn PIN SALAH 1x -> di admin muncul baris "Gagal | kode/PIN salah" berikut label perangkat + IP; centang "Hanya yang gagal" -> hanya baris gagal; masuk yang berhasil juga tercatat "Berhasil" (percobaan admin tampil sbg "(admin) <nama>").');
log(' 5. Ban total: admin -> Perangkat masuk -> tombol "Ban total..." di baris perangkat -> isi alasan -> SIMPAN: sesi HP itu langsung berakhir (kicked N).');
log(' 6. Ban ditolak: di HP yang diblokir, coba masuk dgn kode+PIN BENAR -> ditolak "Perangkat ini diblokir total oleh admin"; aktivasi workspace baru juga ditolak; panel "Perangkat diblokir total" memuat barisnya (label + alasan).');
log(' 7. Buka blokir: tombol "Buka blokir" -> HP yang sama bisa masuk lagi dgn kredensial sah.');
log(' 8. Banner kuota: ubah kuota satu workspace mendekati terpakai (mis. 85%) -> banner kuning "Perhatian" muncul di dasbor + meter tabel kunya; >= 95% -> banner merah "KRITIS" + meter merah.');
log(' 9. Toast staf: di workspace >= 80%, buka aplikasi staf -> toast sekali "Kuota workspace sudah N% terpakai - hubungi admin" (merah di >= 95%); tutup-buka lagi di hari yang sama -> TIDAK muncul lagi (sekali per hari per perangkat).');
log('10. Fitur lama tetap: R50 pakai lagi + favorit + anti-dobel, R49 delegasi capture + judul wajib, R48 skala tampilan, R47 pra-jepret, R46 kunci layar, R42-R45 perangkat & berbagi; /sw.js PWA tetap 200; versi 2.49.');
log('Setelah uji: lanjut R52 (A4 300 DPI + 1:1 collage + HEIC) sesuai antrean yang disepakati.');
finish(0);
process.exit(0);
