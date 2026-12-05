#!/usr/bin/env node
// ============================================================================
// R66 PATCHER — LANSKAP KAMERA RAPI (HP/tablet mendatar <960px) — KLIEN MURNI
// TAMBAH BUG R37 DITAMBAL: rail kanan (lampu/grid/ganti kamera) mewarisi
//   left dari rule rail kiri lalu MELEBAR penuh — tombol melayang di tengah
//   bidangan & kotaknya menelan ketukan pratinjau. Sekarang: jangkar
//   bawah-kanan dekat rana.
// MODIF : src/styles/app.css  (blok R66 di akhir file, idempoten)
//   - kolom kiri tunggal: PRO -> histogram (lebih ringkas) -> rail
//     galeri/mic/remote — tak lagi bertabrakan di layar pendek
//   - meter puncak (rekam video) sejajar histogram
//   - banner pra-jepret langsing + menghindari kolom kiri
//   - tombol "Frame" dipadatkan; rana digesur dari tepi kanan
//   - layar lanskap <=348px otomatis ringkas (histogram dilepas)
// MODIF : src/lib/settings.ts (versi 2.63 -> 2.64)
// Basis : v2.63 live (pasca-R65 kunci orientasi galeri) — TANPA migrasi,
//   TANPA ubah worker. Potret & layar >=960px TIDAK disentuh.
// Urutan : PASANG -> VITEST -> BUILD (npm run build) -> DEPLOY -> ASAP.
// Env    : R66_SKIP_TESTS=1 · R66_SKIP_BUILD=1 · R66_SKIP_DEPLOY=1 ·
//          R66_SKIP_ASAP=1 · R66_ASAP=1 · R66_BASE=<url> (asap, default
//          workers.dev). Semua opsional.
// ============================================================================

import { createHash } from 'node:crypto';
import { spawnSync } from 'node:child_process';
import { existsSync, mkdirSync, readFileSync, copyFileSync, writeFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

const HERE = dirname(fileURLToPath(import.meta.url));   // .../scripts/r66
const ROOT = join(HERE, '..', '..');                     // root repo (/opt/fcam-rebuilt)
const PAYLOAD = join(HERE, 'payload');
const ASING_DIR = join(HERE, 'asing');
const REPORT_PATH = join(HERE, 'r66-patch-report.txt');
const REPORT = [];

const sha256 = (buf) => createHash('sha256').update(buf).digest('hex');
const log = (line) => { console.log(line); REPORT.push(line); };
const env = (k) => process.env[k] === '1';
const sleep = (ms) => Atomics.wait(new Int32Array(new SharedArrayBuffer(4)), 0, 0, ms);

const FILES = [
  {
    "path": "src/styles/app.css",
    "type": "modify",
    "sha256": "d3adafba061e257682e7897f48f74429af7433cc6641ac5380236d49123bf0a3",
    "size": 85241,
    "desc": "MODIF — blok R66: rail kanan jangkar bawah-kanan (tambal bug R37 melebar penuh), kolom kiri tunggal PRO->histogram->tombol, meter puncak sejajar histogram, banner langsing, Frame padat, rana digesur, guard layar <=348px",
    "basis": "4b344daa4e897dca7c51f782ece496f9624ae1102c5bad87faf2241836196c9b",
    "basisSize": 82212
  },
  {
    "path": "src/lib/settings.ts",
    "type": "modify",
    "sha256": "e72397c5299e53ad3ff2c3720807c5c4e3e4f82c871db74bdc621fcc5c374639",
    "size": 14293,
    "desc": "MODIF — APP_VERSION 2.63 -> 2.64",
    "basis": "34ba1a72c781f152122448aefd92d5aab4f8324e01db2de2b9776494fb71227f",
    "basisSize": 13824
  }
];

const GUARD = [
  { "path": "worker/src/index.ts", "sha256": "cbe463680ae52cedb57b00ba698f1e692877f87b7db1cc5aa95769fe25df02ce" },
  { "path": "worker/src/gate.ts", "sha256": "e7cd77bf7a7132d2257b2046168cff9fe289453d535445093135e963d21d513d" },
  { "path": "worker/src/media.ts", "sha256": "b62c281552e30eda8aaabad0edf814bbe692b636d95230cbc73c60457074f2e9" },
  { "path": "worker/src/supercopy.ts", "sha256": "2ef70303a2f94c315012a85179e0fcd1f4c388a4944d601c67dd35445cfacc53" },
  { "path": "worker/src/auth.ts", "sha256": "893a8fa51713b1bb9c7b85166f29426cc4335cb944ecfd711f7c9c09320e18c3" },
  { "path": "worker/src/admin.ts", "sha256": "66e15ffb52c2833890d7d05540d133af96bdc0a08f04295eaddf01c96e3f1bd5" },
  { "path": "worker/migrations/0018_device_gate.sql", "sha256": "8b90edc42e54f019158bca1e6b5fbc0cefa95467ea2a512443ee3e2d17eda4d0" },
  { "path": "worker/migrations/0019_super_admin.sql", "sha256": "cb37ec0627a433a45d6a27a9b8e4d3294e6a55516705fe5a99638a0e0997c720" },
  { "path": "src/App.tsx", "sha256": "c33ff8940f287bd94953ac0fa9b2214f462c81e50f8ec4ca39b07a03440199e5" },
  { "path": "src/main.tsx", "sha256": "ca7703dc03e0bce88380fdfadb4c81f0685c31d758e64d8498d86f4f04563136" },
  { "path": "src/screens/CameraScreen.tsx", "sha256": "e3c902af24f365458af8f10bd76e0d711eadf00ac4bc52cfe20fc8c26ecf2b3b" },
  { "path": "src/screens/GalleryScreen.tsx", "sha256": "ddbc18f96c9486811ec50f26530b95969ed3ba531fcbc158e06bfd6ff73f93a4" },
  { "path": "src/screens/ListsScreen.tsx", "sha256": "e8a83974874e015c0dc9a0a61aa5823d3a098d6e9740c3801bee9805a7357b04" },
  { "path": "src/screens/SettingsScreen.tsx", "sha256": "bbd7d180dec8c9cd0df0fbc71d5d3e3f9fb1f5cebef3bd3ff2b54a9d3a6d5d7d" },
  { "path": "src/screens/AuthScreen.tsx", "sha256": "b83a13c4b91c66cfbd1e458011e5c5b02e6198319696f301971eccf7f57a12fa" },
  { "path": "src/screens/ReviewScreen.tsx", "sha256": "5efdd77ad5447976b780fbca662484fa29f8cbd7c5108b0f6eb449a3d8f9adb0" },
  { "path": "src/screens/ControlRoomScreen.tsx", "sha256": "fef7a1ed4beff8351f883d2790d2bac3d33c84d23bb42300514675e106c729c0" },
  { "path": "src/admin/AdminApp.tsx", "sha256": "d996dee2e45cfc201f9599a9e08ef017ec5ce919f338d159468eb9b202a2c6a4" },
  { "path": "src/admin/main.tsx", "sha256": "a70317a5e171b2e354e5e7f60d914eff86d73fb79b8dfaf65960266cd0a2afdf" },
  { "path": "src/admin/admin.css", "sha256": "1579910d047d6810fc70695129f9a38d9728a168eb0dd1cb59517f71138ad851" },
  { "path": "src/lib/api.ts", "sha256": "7091df92fb4c7bb37022484dcb81bb1604b7fb2414a6e3c33337b2ce40b0cea5" },
  { "path": "src/lib/dualpane.ts", "sha256": "84bab2d6b56bf522cd92b83a3096d014efaf8f6d20bd2424bf355874ff36646b" },
  { "path": "src/lib/pinchzoom.ts", "sha256": "fe03e276e7377d667157559457408bee4445349f66e25dff6ba925ca31c48db3" },
  { "path": "src/lib/devicegate.ts", "sha256": "02c546987b1adf208acf78aca7a2b203bf7311e7ebdce7ae21b37c6f56a3aba4" },
  { "path": "src/lib/devicelock.ts", "sha256": "cdaeec97c59b23ba4a6620166ad3300894ac1e1d81d42da01914c55318e5b5b4" },
  { "path": "src/lib/orient.ts", "sha256": "da7099c88c31e48eb157220730b0927d66526237fd8a441112cb2cebcfcf2262" },
  { "path": "src/lib/types.ts", "sha256": "dcd790432414997d047506ab41f3158682df020a9d15be00427695cda9dbd02f" },
  { "path": "src/lib/photos.ts", "sha256": "332a50a51253c4e8cfd74f4207ad7bdbe95f3353a28506f354a477b6e5f0637f" },
  { "path": "src/lib/sync.ts", "sha256": "3bb0ab27535f3f96a7d07e9711dae080859f601fae9e9573f13bf01628d255d0" },
  { "path": "src/lib/db.ts", "sha256": "8417200994e3cf723b3857d2f0f61342434672d8a9558188f3c8f2b06f45f2b8" },
  { "path": "src/lib/hooks.ts", "sha256": "bcd642a5bd28d6bdb6c3751f9e35e1471bb9e47197cdfe8aa868611c6b323b67" },
  { "path": "src/lib/toast.ts", "sha256": "576baf5f9c0c81afccd709578946dcc6b10a84324b40ae081eb980d2393e5084" },
  { "path": "src/lib/superadmin.ts", "sha256": "0a00b78a29b5f04c47651535e0026d65479dd5dbb12e4daee3c1b4168e254e33" },
  { "path": "src/camera/useCamera.ts", "sha256": "f7c4fd54581462d4572b348f11c9b74b1e10118775d53f3a908adb9b8f595dda" },
  { "path": "src/camera/recorder.ts", "sha256": "158fadafe3a6bc50fa224c71bc90a4e1eb81187cf9ae3e80703aba6da0981a39" },
  { "path": "src/camera/promode.ts", "sha256": "ee14db668f5f443802ab0a2d68a19c7460044825ab6d64452052bb8a7e20b314" },
  { "path": "src/components/PreCapForm.tsx", "sha256": "7c2aad513adf0c9edaaa6cf13e8d5c147fdb426f449f7c46d4defc8440a69488" },
  { "path": "src/components/BottomNav.tsx", "sha256": "93a6380e4c26fdc39536155244f3c57c86324ac53bea97b977fde998597f6989" },
  { "path": "src/components/Sidebar.tsx", "sha256": "5973027ac0b282759f82a142110a787b6c9ddfbf5c01457d1776ebd11373d390" },
  { "path": "src/components/Dialog.tsx", "sha256": "2a1f4936b7334561ad22d65c53b846b9e1533f28f0e26c48109d245bb98a36b4" },
  { "path": "src/components/SystemInfoModal.tsx", "sha256": "2e42efd57016610e04038fd19c4a2a3db1a6e9245a83f946005cbb6e6ada62c0" },
  { "path": "src/styles/tokens.css", "sha256": "19b787c1b25318881cba8e369d4e67ff96ad54c92773c122da2fd6e937931678" },
  { "path": "tests/orient.test.ts", "sha256": "d317669797590681ff2b75d6657f934a1ef9e1d379dfd7344d8a88cae77bc522" },
  { "path": "vite.config.ts", "sha256": "ae97389e9dcadc1521efdff7f44526a5fdfd2bab60bc05ffc4163154895812d8" },
  { "path": "wrangler.jsonc", "sha256": "e8a34548e0b6a4072032e838098456849c5cb10ea59163911236928eda719a5f" },
  { "path": "package.json", "sha256": "97e1c84b121509f4aaae224ac7f387c24aca974f608611453236f5e5b7711b88" },
  { "path": "tsconfig.json", "sha256": "07b9024b9cd60ad548f09f461073fb36be1939b6e4dcd8e41481f05267730811" },
  { "path": "index.html", "sha256": "034ed75983a4932f37467e31fddf806ab99ec44dfdf840e8406f0f1435b10894" }
];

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
  log('== R66 PATCHER — lanskap kamera rapi (HP/tablet mendatar) ==');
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

  // ---- GERBANG 1: integritas payload ----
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

  // ---- GERBANG 2a: GUARD (berkas yang tak boleh tersentuh) ----
  log('\n== GERBANG 2a: GUARD ' + GUARD.length + ' berkas ==');
  let guardOk = true;
  for (const g of GUARD) {
    const p = join(ROOT, g.path);
    if (!existsSync(p)) { log('  [BEDA] ' + g.path + ' HILANG (harusnya utuh)'); guardOk = false; continue; }
    const h = sha256(readFileSync(p));
    if (h !== g.sha256) { log('  [BEDA] ' + g.path + ' (' + h.slice(0, 16) + ' != ' + g.sha256.slice(0, 16) + ')'); guardOk = false; }
  }
  if (!guardOk) { log('[STOP] GUARD gagal — pohon bukan basis v2.63 live yang diharapkan (R65 kunci orientasi galeri harus terpasang dulu). Lihat r66-patch-report / .r66.'); selesai(1); }
  log('[OK] GUARD lolos (' + GUARD.length + ' berkas basis utuh — worker + klien v2.63 live)');

  // ---- GERBANG 2b: precheck tiga-keadaan ----
  log('\n== GERBANG 2b: precheck tiga-keadaan ==');
  const rencana = [];
  for (const f of FILES) {
    const p = join(ROOT, f.path);
    if (!existsSync(p)) {
      log('  ' + f.path + ' -> HILANG -> pasang (WARNING: basis absen)');
      rencana.push({ f, aksi: 'pasang' });
      continue;
    }
    const h = sha256(readFileSync(p));
    if (h === f.sha256) {
      log('  ' + f.path + ' -> R66 TERPASANG -> skip (idempoten)');
      rencana.push({ f, aksi: 'skip' });
    } else if (f.type === 'modify' && h === f.basis) {
      log('  ' + f.path + ' -> BASIS v2.63 (' + h.slice(0, 16) + ') -> backup .r66 lalu timpa');
      rencana.push({ f, aksi: 'timpa' });
    } else if (f.type === 'modify') {
      log('  ' + f.path + ' -> ASING (' + h.slice(0, 16) + ', ' + readFileSync(p).length + 'B) -> backup forensik asing-* lalu timpa');
      rencana.push({ f, aksi: 'timpa-asing' });
    } else {
      log('  ' + f.path + ' -> ASING (' + h.slice(0, 16) + ', ' + readFileSync(p).length + 'B) -> STOP JUJUR (create tidak menimpa isi tak dikenal)');
      selesai(1);
    }
  }

  if (!env('R66_ASAP')) { log('\nJeda 3 detik (R66_ASAP=1 untuk tanpa jeda)...'); sleep(3000); }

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
        log('  [ASING] ' + f.path + ' disalin -> scripts/r66/asing/' + nama);
      }
      const bak = p + '.r66';
      if (!existsSync(bak)) { copyFileSync(p, bak); log('  [BACKUP] ' + f.path + ' -> .r66 (keep-first)'); }
      else log('  [BACKUP] .r66 sudah ada — dipertahankan (keep-first)');
    }
    mkdirSync(dirname(p), { recursive: true });
    writeFileSync(p, readFileSync(side));
    const h = sha256(readFileSync(p));
    if (h !== f.sha256) { log('  [STOP] verifikasi pasang gagal: ' + f.path); selesai(1); }
    log('  [PASANG] ' + f.path + ' (' + f.size + 'B, sha16 ' + h.slice(0, 16) + ') — ' + f.desc);
    pasang++;
  }

  // ---- LANGKAH 4: vitest (hanya direktori tests/ — payload di scripts/ tak ikut discan) ----
  if (env('R66_SKIP_TESTS')) log('\n== LANGKAH 4: VITEST DILEWATI (R66_SKIP_TESTS=1) ==');
  else if (!run('LANGKAH 4: vitest (300 uji, dir tests/)', 'npx', ['vitest', 'run', '--dir', 'tests'])) selesai(1);

  // ---- LANGKAH 5: build SPA (icons + tsc klien & worker + vite) ----
  if (env('R66_SKIP_BUILD')) log('\n== LANGKAH 5: BUILD DILEWATI (R66_SKIP_BUILD=1) ==');
  else if (!run('LANGKAH 5: npm run build', 'npm', ['run', 'build'])) selesai(1);

  // ---- LANGKAH 6: deploy worker + SPA baru ----
  if (env('R66_SKIP_DEPLOY')) log('\n== LANGKAH 6: DEPLOY DILEWATI (R66_SKIP_DEPLOY=1) ==');
  else if (!run('LANGKAH 6: deploy (wrangler deploy)', 'npx', ['wrangler', 'deploy'], { input: 'y\n' })) selesai(1);

  // ---- LANGKAH 7: asap (bukan fatal — catatan jujur) ----
  let asapCatatan = 0;
  if (env('R66_SKIP_ASAP')) log('\n== LANGKAH 7: ASAP DILEWATI (R66_SKIP_ASAP=1) ==');
  else {
    log('\n== LANGKAH 7: asap produksi ==');
    const BASE = (process.env.R66_BASE || 'https://sekolah-lens-v2.lazismualfurqonlampung.workers.dev').replace(/\/+$/, '');
    log('Base: ' + BASE);
    const cek = async (nama, path, okFn, init) => {
      try {
        const res = await fetch(BASE + path, { ...init, signal: AbortSignal.timeout(20_000) });
        if (okFn(res.status)) log('  [OK] ' + nama + ' (status ' + res.status + ')');
        else { log('  [CATATAN] ' + nama + ' tak sesuai (status ' + res.status + ')'); asapCatatan++; }
      } catch (e) { log('  [CATATAN] ' + nama + ' gagal diakses: ' + e.message); asapCatatan++; }
    };
    await cek('GET / halaman', '/', (s) => s === 200);
    let bundle = '';
    try {
      const html = readFileSync(join(ROOT, 'dist', 'index.html'), 'utf8');
      bundle = (html.match(/assets\/main-[\w-]+\.js/) || [])[0] || '';
    } catch { /* dist tak terbaca */ }
    if (bundle) await cek('GET /' + bundle + ' (bundel baru)', '/' + bundle, (s) => s === 200);
    else { log('  [CATATAN] nama bundel tak terbaca dari dist/index.html'); asapCatatan++; }
    await cek('GET /api/system/status', '/api/system/status', (s) => s === 200);
    await cek('POST /api/uploads/reserve tanpa sesi (401/403)', '/api/uploads/reserve', (s) => s === 401 || s === 403, { method: 'POST', headers: { origin: BASE, 'content-type': 'application/json' }, body: '{}' });
    await cek('GET /api/live/signal tanpa sesi (401) — regresi R53', '/api/live/signal?role=pc', (s) => s === 401);
    await cek('GET /api/shutter/precap tanpa sesi (401) — regresi R55', '/api/shutter/precap?id=uji', (s) => s === 401);
    await cek('GET /admin halaman (200) — regresi R64', '/admin', (s) => s === 200);
    if (asapCatatan === 0) log('[OK] asap 8 titik lolos');
    else log('[CATATAN] asap: ' + asapCatatan + ' titik tak sesuai (deploy tetap exit 0 — cek R66_BASE bila salah alamat; cache edge bisa menunda /).');
  }

  // ---- ringkasan ----
  log('\n== RINGKASAN R66 ==');
  log('Terpasang : ' + pasang + ' file');
  log('Skip      : ' + skip + ' file (sudah versi R66)');
  const intiOk = pasang + skip === FILES.length;
  log(intiOk ? (asapCatatan ? 'STATUS: SUKSES (DENGAN CATATAN) — R66 klien terpasang.' : 'STATUS: SUKSES — R66 klien terpasang & terdeploy.') : 'STATUS: BERMASALAH — periksa laporan.');
  log('\nUji manual R66 (HP/tablet — pakai perangkat yang tadi tampilannya berantakan):');
  log('  1. Putar HP/tablet ke MENDATAR di layar Kamera: tombol PRO, histogram,');
  log('     dan kolom thumbnail/mic/remote kini tertata rapi sebagai SATU');
  log('     kolom kiri (PRO paling atas, histogram di bawahnya, tombol di bawah');
  log('     lagi) — TIDAK ada yang bertumpuk.');
  log('  2. Tombol lampu/grid/ganti-kamera kini jadi kelompok pil di KANAN-');
  log('     BAWAH dekat tombol rana oranye (dulu melayang di tengah layar).');
  log('  3. Rekam video sebentar: tombol "Frame" ramping, meter puncak muncul');
  log('     sejajar histogram, tak menabrak apa pun.');
  log('  4. Tegakkan kembali: layar kamera potret TIDAK berubah sama sekali.');
  log('  5. PC/laptop (>=960px): layar kamera landscape tak disentuh (tetap');
  log('     seperti sebelumnya).');
  log('  6. Banner "Dokumentasi umum..." kini langsing satu baris.');
  log('\nRollback: pulihkan .r66 (cp file.r66 file) untuk app.css & settings.ts,');
  log('lalu npm run build && npx wrangler deploy.');
  selesai(intiOk ? 0 : 1);
};

main();
