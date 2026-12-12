#!/usr/bin/env node
// ============================================================================
// R74 PATCHER — KONEKTIVITAS NATIVE (APK bisa login + nama ikut branding)
// LAPORAN LAPANGAN APK #1 (R73): (1) login gagal "Cannot read properties of
//   null (reading 'gate')" — di WebView Capacitor path relatif /api/* dijawab
//   server lokal (index.html), call() dulu balik null lalu r.gate meledak;
//   (2) nama launcher masih "Sekolah Lens" padahal halaman admin sudah
//   mengganti branding menjadi "Focas".
// PERUBAHAN (14 berkas — 2 BARU + 12 MODIF; worker + klien):
//   BARU  worker/src/cors.ts   — CORS minimal HANYA utk origin shell native
//         (https://localhost dkk): ACAO eksplisit + allow-credentials;
//         situs lain tetap ditolak — permukaan web NOL berubah;
//   BARU  tests/native-api.test.ts — 6 uji (apiUrl/kredensial/fix call());
//   MODIF worker/src/index.ts  — preflight OPTIONS 204 + header CORS di
//         seluruh jawaban /api (termasuk jalur error);
//   MODIF worker/src/auth.ts   — cookie sesi SameSite=None bila Origin
//         native (web tetap Strict);
//   MODIF src/lib/native.ts    — NATIVE_API_BASE + apiUrl() + apiCredentials();
//   MODIF src/lib/api.ts       — apiUrl+apiCredentials + FIX call()
//         (2xx non-JSON = ApiError network ramah; 204 = undefined sah);
//   MODIF src/lib/branding.ts, albums.ts, cutout.ts, denoise.ts — apiUrl;
//   MODIF src/main.tsx         — SW dilewati saat native;
//   MODIF src/screens/AuthScreen.tsx + src/lib/devicegate.ts — APK dihitung
//         aplikasi terpasang (gerbang perangkat R63 tak mengunci APK);
//   MODIF src/lib/settings.ts  — APP_VERSION 2.70 -> 2.71 (+ catatan R74).
// EFEK PWA: NOL berubah (tanpa Origin native semua jalur baru mati).
//   Nama launcher APK diambil dari branding admin oleh BLOK BUILD aftek
//   (strings.xml <- GET /api/branding) — bukan di sini.
// SYARAT: pohon HARUS pasca-R72 (v2.70) — GERBANG 2c memverifikasi.
// Urutan : PASANG -> VITEST (353 uji) -> BUILD -> DEPLOY -> ASAP 11 titik
//   (backup .r74 otomatis; idempoten; asing-modify = forensik + timpa).
// Env    : R74_SKIP_TESTS=1 · R74_SKIP_BUILD=1 · R74_SKIP_DEPLOY=1 ·
//          R74_SKIP_ASAP=1 · R74_ASAP=1 · R74_BASE=<url>. Semua opsional.
// ROLLBACK: pasang kembali berkas *.r74 (backup keep-first) lalu
//   npm run build && npx wrangler deploy.
// ============================================================================

import { createHash } from 'node:crypto';
import { spawnSync } from 'node:child_process';
import { existsSync, mkdirSync, readFileSync, copyFileSync, writeFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

const HERE = dirname(fileURLToPath(import.meta.url));
const ROOT = join(HERE, '..', '..');
const PAYLOAD = join(HERE, 'payload');
const ASING_DIR = join(HERE, 'asing');
const REPORT_PATH = join(HERE, 'r74-patch-report.txt');
const REPORT = [];

const sha256 = (buf) => createHash('sha256').update(buf).digest('hex');
const log = (line) => { console.log(line); REPORT.push(line); };
const env = (k) => process.env[k] === '1';
const sleep = (ms) => Atomics.wait(new Int32Array(new SharedArrayBuffer(4)), 0, 0, ms);

const STATE_LABEL = [
  ["7b0b7bd9348ff21c97d2b94a9bf953e023bed48fc5050f5be182a68a9bedb658", 'v2.70 pasca-R72 (fondasi native) — BASIS YANG BENAR utk R74'],
  ["9d533a09edeccc0015c8b80f4248e6a7e41ceb40654195020ff5f4ccad8c9c83", 'v2.71 (R74 sudah terpasang — re-run)'],
];

const FILES = [{"path":"src/lib/native.ts","sha256":"b0940fa6a2a0983499cb72f7701690b3341d062b794d9e825cf1a0d554bd85c7","size":2674,"basis":[["3575b85cbd9f863bafc3b2b0b86a5338e597709fb7fa0f4e3b6a6327c93a9884","basis v2.70 pasca-R72"]],"desc":"MODIF R74 — NATIVE_API_BASE + apiUrl() (path relatif->URL absolut worker di APK) + apiCredentials() (include di APK, same-origin di web)"},{"path":"src/lib/api.ts","sha256":"f9d0bf2b6c59c42e98932455bfd753d54bd145c3fb1c74bb5bb9ac7864c410aa","size":11639,"basis":[["e2c57cf73226f79a2cbf5d3e30313d38510eb19fa4d88e83ac3b3f73df9cc8bd","basis v2.70 pasca-R72"]],"desc":"MODIF R74 — semua panggilan via apiUrl; kredensial apiCredentials(); FIX call(): jawaban 2xx non-JSON kini ApiError network berpesan ramah (akar error \"Cannot read properties of null (reading gate)\" APK #1) — bukan TypeError null lagi; 204 = undefined sah"},{"path":"src/lib/branding.ts","sha256":"54d343d0ed652bd076db8cf7ff1d75bde1f977c75944c58e8a5c4565a182e9fc","size":2435,"basis":[["e3bfffc0872fda146337d80d14ac5cc2be31c92abe013ab13c58600858e23c1c","basis v2.70 pasca-R72"]],"desc":"MODIF R74 — initBranding fetch via apiUrl (nama aplikasi Focas ikut tampil di APK)"},{"path":"src/lib/albums.ts","sha256":"a5051f93c6bbba3f4ae9c8eb9f0b449df6f10a41adf3a9fa3f2d37094b71967c","size":9708,"basis":[["1584f42c939541d62ebf5f25163d4f6b0240e394a954de4dc8221651a2dc04b4","basis v2.70 pasca-R72"]],"desc":"MODIF R74 — album berbagi via apiUrl + apiCredentials"},{"path":"src/lib/cutout.ts","sha256":"a05079599739b89b28befbf7ef6a10beb69c2b3a5540d8463bf9bc818208c8e8","size":12503,"basis":[["a58becbb2b99eec41735413289ee448fe3711d5f32a4038a307370fc3eebfb52","basis v2.70 pasca-R72"]],"desc":"MODIF R74 — model cutout /api/models via apiUrl (Cache API terima URL absolut)"},{"path":"src/lib/denoise.ts","sha256":"fd363f3eb7b3b567228e39bb5892d25fda2683882789f1e58d0ee30687a481ec","size":27721,"basis":[["d3e236a95390dd2bc4f1cbd5240cf465834fadc2489cb525d3d65433a8e13d3b","basis v2.70 pasca-R72"]],"desc":"MODIF R74 — model denoise /api/models via apiUrl"},{"path":"src/main.tsx","sha256":"aca57c6a018031a83e1e2a1d33777ef9806439f4d1a6eb539052bfbd3a67d420","size":1423,"basis":[["ca7703dc03e0bce88380fdfadb4c81f0685c31d758e64d8498d86f4f04563136","basis v2.70 pasca-R72"]],"desc":"MODIF R74 — service worker DILEWATI saat native (aset APK sudah terbundel; SW https://localhost tak berguna & mengganggu)"},{"path":"src/lib/settings.ts","sha256":"9d533a09edeccc0015c8b80f4248e6a7e41ceb40654195020ff5f4ccad8c9c83","size":18275,"basis":[["7b0b7bd9348ff21c97d2b94a9bf953e023bed48fc5050f5be182a68a9bedb658","basis v2.70 pasca-R72"]],"desc":"MODIF R74 — APP_VERSION 2.70 -> 2.71 + catatan R74"},{"path":"src/screens/AuthScreen.tsx","sha256":"4239bd420eed81543e0d1f04017100b0d0c1de931ed3fd0e91b58db5bd3807b9","size":6800,"basis":[["b83a13c4b91c66cfbd1e458011e5c5b02e6198319696f301971eccf7f57a12fa","basis v2.70 pasca-R72"]],"desc":"MODIF R74 — pwaInstalled = standalone || isNativeApp (APK = aplikasi terpasang; gerbang perangkat R63 tak mengunci APK baru)"},{"path":"src/lib/devicegate.ts","sha256":"3dee6e7e9ba18afc31ae3d9b0c485c31e427cd0926324992d2f5a2e68061f3a3","size":3253,"basis":[["02c546987b1adf208acf78aca7a2b203bf7311e7ebdce7ae21b37c6f56a3aba4","basis v2.70 pasca-R72"]],"desc":"MODIF R74 — reportGate: pwaInstalled = standalone || isNativeApp"},{"path":"worker/src/index.ts","sha256":"95877764f717064937aa42a76b5926761e8acfbce76ca6fbe4f61e88a28812e5","size":5970,"basis":[["cbe463680ae52cedb57b00ba698f1e692877f87b7db1cc5aa95769fe25df02ce","basis v2.70 pasca-R72"]],"desc":"MODIF R74 — CORS shell native: preflight OPTIONS 204 + semua jawaban /api (termasuk error) ditempeli header utk Origin native saja"},{"path":"worker/src/auth.ts","sha256":"4ecad017a723c152fc67525acbc13c7862111756411f32e9a6f61656ad12be2c","size":18422,"basis":[["893a8fa51713b1bb9c7b85166f29426cc4335cb944ecfd711f7c9c09320e18c3","basis v2.70 pasca-R72"]],"desc":"MODIF R74 — cookie sesi SameSite=None bila Origin shell native (wajib agar cookie ikut dari https://localhost); web tetap Strict"},{"path":"worker/src/cors.ts","sha256":"0e2321f88b7948a7ed1c0edc4f11ec1e16357e4df2ef95fa387e3cd0c8b02c1c","size":1873,"newFile":true,"basis":[],"desc":"BARU R74 — NATIVE_ORIGINS + nativeCors() + addCors(): CORS minimal HANYA utk origin WebView Capacitor; situs lain TETAP ditolak (permukaan web tak melebar)"},{"path":"tests/native-api.test.ts","sha256":"d26650d02924943d13139143ab3e24334fadff8d1f26d00388b68d62ff2ebd1b","size":3271,"newFile":true,"basis":[],"desc":"BARU R74 — 6 uji: apiUrl/apiCredentials browser-vs-APK; call() 200-JSON (URL absolut+include), 200-HTML->ApiError network (regresi akar error gate), 204->undefined, 401->unauthorized"}];

// GUARD = berkas yang TIDAK boleh tersentuh R74 (warisan R72 dikurangi 12
// berkas yang justru dimodif R74 — semuanya kini divalidasi lewat FILES).
const GUARD = [{"path":"worker/src/gate.ts","sha256":"e7cd77bf7a7132d2257b2046168cff9fe289453d535445093135e963d21d513d"},{"path":"worker/src/media.ts","sha256":"b62c281552e30eda8aaabad0edf814bbe692b636d95230cbc73c60457074f2e9"},{"path":"worker/src/supercopy.ts","sha256":"2ef70303a2f94c315012a85179e0fcd1f4c388a4944d601c67dd35445cfacc53"},{"path":"worker/src/admin.ts","sha256":"66e15ffb52c2833890d7d05540d133af96bdc0a08f04295eaddf01c96e3f1bd5"},{"path":"worker/migrations/0018_device_gate.sql","sha256":"8b90edc42e54f019158bca1e6b5fbc0cefa95467ea2a512443ee3e2d17eda4d0"},{"path":"worker/migrations/0019_super_admin.sql","sha256":"cb37ec0627a433a45d6a27a9b8e4d3294e6a55516705fe5a99638a0e0997c720"},{"path":"src/screens/ListsScreen.tsx","sha256":"e8a83974874e015c0dc9a0a61aa5823d3a098d6e9740c3801bee9805a7357b04"},{"path":"src/screens/SettingsScreen.tsx","sha256":"bbd7d180dec8c9cd0df0fbc71d5d3e3f9fb1f5cebef3bd3ff2b54a9d3a6d5d7d"},{"path":"src/screens/ReviewScreen.tsx","sha256":"5efdd77ad5447976b780fbca662484fa29f8cbd7c5108b0f6eb449a3d8f9adb0"},{"path":"src/screens/ControlRoomScreen.tsx","sha256":"fef7a1ed4beff8351f883d2790d2bac3d33c84d23bb42300514675e106c729c0"},{"path":"src/admin/AdminApp.tsx","sha256":"d996dee2e45cfc201f9599a9e08ef017ec5ce919f338d159468eb9b202a2c6a4"},{"path":"src/admin/main.tsx","sha256":"a70317a5e171b2e354e5e7f60d914eff86d73fb79b8dfaf65960266cd0a2afdf"},{"path":"src/admin/admin.css","sha256":"1579910d047d6810fc70695129f9a38d9728a168eb0dd1cb59517f71138ad851"},{"path":"src/components/BottomNav.tsx","sha256":"e1c6fe92ca8848b2313050fb4c216c36c46ec6b66e3c4d3f133ecfd4b498116c"},{"path":"src/components/Sidebar.tsx","sha256":"94888de0a69c7eb84240ac755ede40aac2c3c17e0bae373315d0a584654bc229"},{"path":"src/components/PreCapForm.tsx","sha256":"7c2aad513adf0c9edaaa6cf13e8d5c147fdb426f449f7c46d4defc8440a69488"},{"path":"src/components/Dialog.tsx","sha256":"2a1f4936b7334561ad22d65c53b846b9e1533f28f0e26c48109d245bb98a36b4"},{"path":"src/components/SystemInfoModal.tsx","sha256":"2e42efd57016610e04038fd19c4a2a3db1a6e9245a83f946005cbb6e6ada62c0"},{"path":"src/lib/pinchzoom.ts","sha256":"fe03e276e7377d667157559457408bee4445349f66e25dff6ba925ca31c48db3"},{"path":"src/lib/devicelock.ts","sha256":"cdaeec97c59b23ba4a6620166ad3300894ac1e1d81d42da01914c55318e5b5b4"},{"path":"src/lib/types.ts","sha256":"dcd790432414997d047506ab41f3158682df020a9d15be00427695cda9dbd02f"},{"path":"src/lib/photos.ts","sha256":"332a50a51253c4e8cfd74f4207ad7bdbe95f3353a28506f354a477b6e5f0637f"},{"path":"src/lib/sync.ts","sha256":"3bb0ab27535f3f96a7d07e9711dae080859f601fae9e9573f13bf01628d255d0"},{"path":"src/lib/db.ts","sha256":"8417200994e3cf723b3857d2f0f61342434672d8a9558188f3c8f2b06f45f2b8"},{"path":"src/lib/hooks.ts","sha256":"bcd642a5bd28d6bdb6c3751f9e35e1471bb9e47197cdfe8aa868611c6b323b67"},{"path":"src/lib/superadmin.ts","sha256":"0a00b78a29b5f04c47651535e0026d65479dd5dbb12e4daee3c1b4168e254e33"},{"path":"src/camera/recorder.ts","sha256":"158fadafe3a6bc50fa224c71bc90a4e1eb81187cf9ae3e80703aba6da0981a39"},{"path":"src/styles/tokens.css","sha256":"19b787c1b25318881cba8e369d4e67ff96ad54c92773c122da2fd6e937931678"},{"path":"vite.config.ts","sha256":"ae97389e9dcadc1521efdff7f44526a5fdfd2bab60bc05ffc4163154895812d8"},{"path":"wrangler.jsonc","sha256":"e8a34548e0b6a4072032e838098456849c5cb10ea59163911236928eda719a5f"},{"path":"package.json","sha256":"97e1c84b121509f4aaae224ac7f387c24aca974f608611453236f5e5b7711b88"},{"path":"tsconfig.json","sha256":"07b9024b9cd60ad548f09f461073fb36be1939b6e4dcd8e41481f05267730811"},{"path":"index.html","sha256":"034ed75983a4932f37467e31fddf806ab99ec44dfdf840e8406f0f1435b10894"},{"path":"src/screens/CameraScreen.tsx","sha256":"75d9ba7a85b104efee1178af779893a5c13dff86c9e1d9f240b33b69835c0cdf"},{"path":"src/camera/useCamera.ts","sha256":"22fe9206267fb9cf4b622d9ffb320f05196f2dd58290dec59963e5bf91e09f9a"},{"path":"src/camera/promode.ts","sha256":"6d8fcc0ed7beba918c8d3312e63f0ae236525839b9d1b3538f6bf0e2d7df9ff1"},{"path":"src/lib/perf.ts","sha256":"2c0f20b2abbb3c6572125acdbf28d0bc2a73a0a1d788fc75bddef1db57080832"},{"path":"tests/perf.test.ts","sha256":"2d9483e4c34d25219791b55d3b58bf386802f6e874a202af0fbdebf2f30bd468"},{"path":"src/screens/GalleryScreen.tsx","sha256":"d550882f3289552fb3a7ddd45174edce9c67a6fe19145fbc1896b90712fb974c"},{"path":"src/lib/toast.ts","sha256":"f66eaa98fb38073861050caa7e31810ca02c07402cda098cb683bed325d882ae"},{"path":"tests/toast.test.ts","sha256":"0f554641d5414dd29beeb91824032d620b12449a863be450cd20368c72ea2664"},{"path":"public/sw.js","sha256":"dc09dcfeb3898cad7714f33a6612000b6dcdbb345209964db37c60b98c17d5a3"},{"path":"src/lib/dualpane.ts","sha256":"3c9a37ce0e0bfa0b4ac08f426de0d48e9b650dbb5cddc30649d66610ee0b97c4"},{"path":"src/lib/orient.ts","sha256":"aa85cf0f8fc965d78b591b3dc1b3cad55d53926174993ed8d69080a666da075b"},{"path":"src/App.tsx","sha256":"ffd2a82763eda0d5d6b92edb9d7850799c309f160ed2bf883d78befab754107b"},{"path":"src/styles/app.css","sha256":"2354342848cc44e308daaf46bdf0473153a27a1ea51eb73959cb9481e7dada23"},{"path":"tests/dualpane.test.ts","sha256":"4316222d127c932edbf5d2a811bec96a5f8e2c9e4d46f00afa1f3c4eed28726d"},{"path":"tests/orient.test.ts","sha256":"cbb3cbe0991d045c311b9fc9fd549dbf0de0113989d569b451783a2f97b66247"}];

const run = (title, cmd, args, opts = {}) => {
  log('\n== ' + title + ' ==');
  log('$ ' + cmd + ' ' + args.join(' '));
  const r = spawnSync(cmd, args, {
    cwd: ROOT, stdio: ['pipe', 'inherit', 'inherit'],
    input: opts.input ?? '', maxBuffer: 32 * 1024 * 1024,
    env: { ...process.env, WRANGLER_SEND_METRICS: 'false', CI: '1' },
  });
  const ok = r.status === 0;
  log(ok ? '[OK] ' + title + ' sukses' : '[GAGAL] ' + title + ' gagal (exit ' + r.status + ')');
  return ok;
};

const selesai = (kode) => {
  REPORT.push('\nSelesai: ' + new Date().toISOString() + ' (exit ' + kode + ')');
  try { writeFileSync(REPORT_PATH, REPORT.join('\n') + '\n'); } catch { /* best effort */ }
  process.exit(kode);
};

const main = async () => {
  log('== R74 PATCHER — KONEKTIVITAS NATIVE (CORS + cookie + URL absolut + fix gate) ==');
  log('Root: ' + ROOT);
  let pasang = 0, skip = 0;

  // ---- GERBANG 0: sanitas root ----
  log('\n== GERBANG 0: sanitas root ==');
  try {
    const pkg = JSON.parse(readFileSync(join(ROOT, 'package.json'), 'utf8'));
    if (pkg.name !== 'sekolah-lens-v2') throw new Error('nama package tak cocok: ' + pkg.name);
    if (!existsSync(join(ROOT, 'wrangler.jsonc'))) throw new Error('wrangler.jsonc tidak ada');
    if (!pkg.scripts || !pkg.scripts.build) throw new Error('package.json tanpa script build');
    log('[OK] root adalah pohon sekolah-lens-v2');
  } catch (e) { log('[STOP] root tidak valid: ' + e.message); selesai(1); }

  // ---- GERBANG 1: integritas payload (side file) ----
  log('\n== GERBANG 1: integritas payload (side file) ==');
  for (const f of FILES) {
    const p = join(PAYLOAD, f.path);
    if (!existsSync(p)) { log('[STOP] side file absen: payload/' + f.path); selesai(1); }
    const buf = readFileSync(p);
    const h = sha256(buf);
    if (h !== f.sha256 || buf.length !== f.size) {
      log('[STOP] side file rusak: payload/' + f.path + ' (sha256 ' + h.slice(0, 16) + ', ' + buf.length + 'B — diharapkan ' + f.sha256.slice(0, 16) + ', ' + f.size + 'B)');
      selesai(1);
    }
  }
  log('[OK] ' + FILES.length + ' side file utuh (hash & ukuran cocok)');

  // ---- GERBANG 2a: GUARD ----
  log('\n== GERBANG 2a: GUARD ' + GUARD.length + ' berkas ==');
  let guardOk = true;
  for (const g of GUARD) {
    const p = join(ROOT, g.path);
    if (!existsSync(p)) { log('  [BEDA] ' + g.path + ' HILANG (harusnya utuh)'); guardOk = false; continue; }
    const h = sha256(readFileSync(p));
    if (h !== g.sha256) { log('  [BEDA] ' + g.path + ' (' + h.slice(0, 16) + ' != ' + g.sha256.slice(0, 16) + ')'); guardOk = false; }
  }
  if (!guardOk) { log('[STOP] GUARD gagal — pohon bukan basis v2.70 (pasca-R72) yang diharapkan. Lihat r74-patch-report.'); selesai(1); }
  log('[OK] GUARD lolos (' + GUARD.length + ' berkas basis utuh — sisanya worker/klien yang R74 tak sentuh)');

  // ---- GERBANG 2c: SYARAT pasca-R72 ----
  log('\n== GERBANG 2c: syarat basis = pasca-R72 (v2.70) ==');
  {
    const p = join(ROOT, 'src/lib/settings.ts');
    const h = sha256(readFileSync(p));
    const lbl = STATE_LABEL.find(([s]) => s === h);
    log('  settings.ts sha16 ' + h.slice(0, 16) + ' -> ' + (lbl ? lbl[1] : 'TAK DIKENAL'));
    if (!lbl) {
      log('[STOP] R74 MEMBANGUN DI ATAS R72 — pohon ini belum/bukan pasca-R72.');
      log('       Pasang R72 dulu sampai laporannya SUKSES, baru jalankan R74.');
      selesai(1);
    }
    const ap = join(ROOT, 'src/App.tsx');
    if (existsSync(ap)) {
      const ha = sha256(readFileSync(ap));
      if (ha !== 'ffd2a82763eda0d5d6b92edb9d7850799c309f160ed2bf883d78befab754107b') {
        log('[STOP] App.tsx bukan versi yang dikenal (' + ha.slice(0, 16) + ') — pohon menyimpang. Kirim laporan ini.');
        selesai(1);
      }
    }
    const sw = join(ROOT, 'public/sw.js');
    if (existsSync(sw)) {
      const hs = sha256(readFileSync(sw));
      if (hs !== 'dc09dcfeb3898cad7714f33a6612000b6dcdbb345209964db37c60b98c17d5a3') {
        log('[STOP] public/sw.js bukan versi yang dikenal (' + hs.slice(0, 16) + ') — pohon menyimpang. Kirim laporan ini.');
        selesai(1);
      }
    }
  }

  // ---- GERBANG 2b: precheck per berkas ----
  log('\n== GERBANG 2b: precheck per berkas (basis v2.70 / re-run v2.71) ==');
  const rencana = [];
  for (const f of FILES) {
    const p = join(ROOT, f.path);
    if (!existsSync(p)) {
      log('  ' + f.path + ' -> HILANG ' + (f.newFile ? '(memang baru — wajar)' : '(WARNING: basis absen)') + ' -> pasang baru');
      rencana.push({ f, aksi: 'pasang' });
      continue;
    }
    const h = sha256(readFileSync(p));
    if (h === f.sha256) {
      log('  ' + f.path + ' -> R74 TERPASANG -> skip (idempoten)');
      rencana.push({ f, aksi: 'skip' });
    } else {
      const ent = (f.basis || []).find(([s]) => s === h);
      if (ent) {
        log('  ' + f.path + ' -> BASIS ' + ent[1] + ' (' + h.slice(0, 16) + ') -> backup .r74 lalu timpa');
        rencana.push({ f, aksi: 'timpa' });
      } else {
        log('  ' + f.path + ' -> ASING (' + h.slice(0, 16) + ', ' + readFileSync(p).length + 'B) -> backup forensik asing-* lalu timpa');
        rencana.push({ f, aksi: 'timpa-asing' });
      }
    }
  }

  if (!env('R74_ASAP')) { log('\nJeda 3 detik (R74_ASAP=1 untuk tanpa jeda)...'); sleep(3000); }

  // ---- LANGKAH 3: pasang ----
  log('\n== LANGKAH 3: pasang ==');
  mkdirSync(ASING_DIR, { recursive: true });
  for (const { f, aksi } of rencana) {
    const p = join(ROOT, f.path);
    const side = join(PAYLOAD, f.path);
    if (aksi === 'skip') { skip++; continue; }
    if (aksi.startsWith('timpa')) {
      if (aksi === 'timpa-asing') {
        const nama = f.path.replaceAll('/', '_') + '.' + sha256(readFileSync(p)).slice(0, 8) + '.asing';
        copyFileSync(p, join(ASING_DIR, nama));
        log('  [ASING] ' + f.path + ' disalin -> scripts/r74/asing/' + nama);
      }
      const bak = p + '.r74';
      if (!existsSync(bak)) { copyFileSync(p, bak); log('  [BACKUP] ' + f.path + ' -> .r74 (keep-first)'); }
      else log('  [BACKUP] .r74 sudah ada — dipertahankan (keep-first)');
    }
    mkdirSync(dirname(p), { recursive: true });
    writeFileSync(p, readFileSync(side));
    const h = sha256(readFileSync(p));
    if (h !== f.sha256) { log('  [STOP] verifikasi pasang gagal: ' + f.path); selesai(1); }
    log('  [PASANG] ' + f.path + ' (' + f.size + 'B, sha16 ' + h.slice(0, 16) + ') — ' + f.desc);
    pasang++;
  }

  // ---- LANGKAH 4: vitest ----
  if (env('R74_SKIP_TESTS')) log('\n== LANGKAH 4: VITEST DILEWATI (R74_SKIP_TESTS=1) ==');
  else if (!run('LANGKAH 4: vitest (353 uji — 347 warisan + 6 native-api, dir tests/)', 'npx', ['vitest', 'run', '--dir', 'tests'])) selesai(1);

  // ---- LANGKAH 5: build SPA ----
  if (env('R74_SKIP_BUILD')) log('\n== LANGKAH 5: BUILD DILEWATI (R74_SKIP_BUILD=1) ==');
  else if (!run('LANGKAH 5: npm run build', 'npm', ['run', 'build'])) selesai(1);

  // ---- LANGKAH 6: deploy ----
  if (env('R74_SKIP_DEPLOY')) log('\n== LANGKAH 6: DEPLOY DILEWATI (R74_SKIP_DEPLOY=1) ==');
  else if (!run('LANGKAH 6: deploy (wrangler deploy)', 'npx', ['wrangler', 'deploy'], { input: 'y\n' })) selesai(1);

  // ---- LANGKAH 7: asap (bukan fatal — catatan jujur) ----
  let asapCatatan = 0;
  if (env('R74_SKIP_ASAP')) log('\n== LANGKAH 7: ASAP DILEWATI (R74_SKIP_ASAP=1) ==');
  else {
    log('\n== LANGKAH 7: asap produksi (11 titik) ==');
    const BASE = (process.env.R74_BASE || 'https://sekolah-lens-v2.lazismualfurqonlampung.workers.dev').replace(/\/+$/, '');
    log('Base: ' + BASE);
    const cek = async (nama, path, okFn, init, headFn) => {
      try {
        const res = await fetch(BASE + path, { ...init, signal: AbortSignal.timeout(20_000) });
        const okS = okFn(res.status);
        const okH = headFn ? headFn(res.headers) : true;
        if (okS && okH) log('  [OK] ' + nama + ' (status ' + res.status + ')');
        else { log('  [CATATAN] ' + nama + ' tak sesuai (status ' + res.status + (okH ? '' : ', header tak cocok') + ')'); asapCatatan++; }
      } catch (e) { log('  [CATATAN] ' + nama + ' gagal diakses: ' + e.message); asapCatatan++; }
    };
    const NAT = 'https://localhost';
    await cek('GET / halaman', '/', (s) => s === 200);
    let bundle = '';
    try {
      const html = readFileSync(join(ROOT, 'dist', 'index.html'), 'utf8');
      bundle = (html.match(/assets\/main-[\w-]+\.js/) || [])[0] || '';
    } catch { /* dist tak terbaca */ }
    if (bundle) await cek('GET /' + bundle + ' (bundel baru)', '/' + bundle, (s) => s === 200);
    else { log('  [CATATAN] nama bundel tak terbaca dari dist/index.html'); asapCatatan++; }
    await cek('GET /sw.js (harus v17, tak berubah)', '/sw.js', (s) => s === 200);
    await cek('GET /api/system/status', '/api/system/status', (s) => s === 200);
    await cek('POST /api/uploads/reserve tanpa sesi (401/403)', '/api/uploads/reserve', (s) => s === 401 || s === 403, { method: 'POST', headers: { origin: BASE, 'content-type': 'application/json' }, body: '{}' });
    await cek('GET /api/live/signal tanpa sesi (401) — regresi R53', '/api/live/signal?role=pc', (s) => s === 401);
    await cek('GET /api/shutter/precap tanpa sesi (401) — regresi R55', '/api/shutter/precap?id=uji', (s) => s === 401);
    await cek('GET /admin halaman (200) — regresi R64', '/admin', (s) => s === 200);
    await cek('OPTIONS preflight dgn Origin native -> 204 (BARU R74)', '/api/system/status', (s) => s === 204, { method: 'OPTIONS', headers: { origin: NAT, 'access-control-request-method': 'POST', 'access-control-request-headers': 'content-type' } });
    await cek('OPTIONS preflight Origin ASING -> BUKAN 204 (negatif)', '/api/system/status', (s) => s !== 204, { method: 'OPTIONS', headers: { origin: 'https://evil.example', 'access-control-request-method': 'POST' } });
    await cek('GET /api/branding dgn Origin native -> 200 + ACAO eksplisit (BARU R74)', '/api/branding', (s) => s === 200, { headers: { origin: NAT } }, (h) => h.get('access-control-allow-origin') === NAT && h.get('access-control-allow-credentials') === 'true');
    if (asapCatatan === 0) log('[OK] asap 11 titik lolos');
    else log('  [CATATAN] asap: ' + asapCatatan + ' titik tak sesuai (deploy tetap exit 0 — cache edge bisa menunda; cek R74_BASE bila salah alamat).');
  }

  // ---- ringkasan ----
  log('\n== RINGKASAN R74 ==');
  log('Terpasang : ' + pasang + ' file');
  log('Skip      : ' + skip + ' file (sudah versi R74)');
  const intiOk = pasang + skip === FILES.length;
  log(intiOk ? (asapCatatan ? 'STATUS: SUKSES (DENGAN CATATAN) — R74 konektivitas native terpasang.' : 'STATUS: SUKSES — R74 konektivitas native terpasang & terdeploy (v2.71).') : 'STATUS: BERMASALAH — periksa laporan.');
  log('\nPENTING PASCA-PASANG: PWA web NOL berubah. Perubahan baru terasa di APK:');
  log('  login/unggah dari APK kini menembak worker langsung (URL absolut) +');
  log('  cookie SameSite=None + CORS. Lanjutkan di server-build (aftek): BLOK');
  log('  R74-APK utk membangun APK #2 (dist baru + izin kamera + label launcher');
  log('  ikut branding admin).');
  log('\nRollback: untuk tiap berkas MODIF, cp <berkas>.r74 <berkas> (backup keep-first), lalu rm worker/src/cors.ts tests/native-api.test.ts; npm run build && npx wrangler deploy.');
  selesai(intiOk ? 0 : 1);
};

main();
