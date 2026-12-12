#!/usr/bin/env node
// ============================================================================
// R71 PATCHER — DUAL PANE LUAS (OPSI B, permintaan pengguna)
// PERMINTAAN: "cara ngaktifkan dual pane di mobile dan di PC" → dijawab
// (dual pane R60 sudah ada & otomatis di PC ≥960px), pengguna memilih OPSI B:
// HP besar dipaksa dual pane saat mendatar.
// PERUBAHAN (7 berkas, klien murni, TANPA ubah worker/migrasi):
//   MODIF src/lib/dualpane.ts  — ambang 960 -> 800px (satu sumber dgn app.css);
//   MODIF src/lib/orient.ts    — fungsi murni BARU landBlockActive: kunci
//        lanskap R67 kini tahu lebar — Galeri dibebaskan bila layak dual pane;
//   MODIF src/App.tsx          — landBlocked memakai landBlockActive +
//        useDualPane (real-time, tanpa reload);
//   MODIF src/styles/app.css   — blok dual pane @media 960 -> 800px
//        (breakpoint sidebar/bnav 960px TIDAK ikut pindah);
//   MODIF src/lib/settings.ts  — APP_VERSION 2.68 -> 2.69;
//   MODIF tests/dualpane.test.ts — ambang 800 + HP kecil lanskap tetap satu
//        panel + tablet besar tegak (bonus);
//   MODIF tests/orient.test.ts — suite BARU landBlockActive (6 uji).
// EFEK: HP besar saat mendatar (812-844px) & tablet besar tegak (810-834px)
//   kini dapat panel Detail menempel di Galeri; HP kecil lanskap (<800px)
//   tetap kartu "putar tegak" (R67 tak berubah); layar daftar/pengaturan/
//   ulas/kendali & PC tak tersentuh sama sekali.
// BUKTI LAB (dualpanelab.mjs, Chromium headless, dist R71 + mock API):
//   14/14 lolos — panel kanan 340px menempel di 844x390 (tinggi penuh 390px),
//   .landlock tetap tampil di 740x360, .modal.dp aktif di 810x1080 & PC.
// SYARAT: pohon HARUS pasca-R70 (v2.68) — GERBANG 2c memverifikasi;
//   pra-R70 = STOP jujur (pasang R70 dulu, baru R71).
// Urutan : PASANG -> VITEST (343 uji, +7 baru) -> BUILD -> DEPLOY -> ASAP
//   (backup .r71 otomatis; idempoten; asing-modify = forensik + timpa;
//    GUARD 48 berkas beda = STOP).
// Env    : R71_SKIP_TESTS=1 · R71_SKIP_BUILD=1 · R71_SKIP_DEPLOY=1 ·
//          R71_SKIP_ASAP=1 · R71_ASAP=1 · R71_BASE=<url> (asap, default
//          workers.dev). Semua opsional.
// CATATAN PASCA-PASANG: buka aplikasi ONLINE satu kali per perangkat supaya
//   SW v17 (R70) menyegarkan shell ke build R71; lalu uji manual di bawah.
// ============================================================================

import { createHash } from 'node:crypto';
import { spawnSync } from 'node:child_process';
import { existsSync, mkdirSync, readFileSync, copyFileSync, writeFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

const HERE = dirname(fileURLToPath(import.meta.url));   // .../scripts/r71
const ROOT = join(HERE, '..', '..');                     // root repo (/opt/fcam-rebuilt)
const PAYLOAD = join(HERE, 'payload');
const ASING_DIR = join(HERE, 'asing');
const REPORT_PATH = join(HERE, 'r71-patch-report.txt');
const REPORT = [];

const sha256 = (buf) => createHash('sha256').update(buf).digest('hex');
const log = (line) => { console.log(line); REPORT.push(line); };
const env = (k) => process.env[k] === '1';
const sleep = (ms) => Atomics.wait(new Int32Array(new SharedArrayBuffer(4)), 0, 0, ms);

// --- state pohon yang dikenali (dari sha src/lib/settings.ts) ---
const STATE_LABEL = [
  ['fa54128ae9549124605ff2b042c7e6bb0dddf0d1dcfbdb12075ff6460c83decf', 'v2.68 pasca-R70 (offline rapi) — BASIS YANG BENAR utk R71'],
  ['8be1715bf7531676f294490b57d0393c4dce8a0088446ce2cc41b223f7a7e207', 'v2.69 (R71 sudah terpasang — re-run)'],
];

const FILES = [
  {
    "path": "src/lib/dualpane.ts",
    "sha256": "3c9a37ce0e0bfa0b4ac08f426de0d48e9b650dbb5cddc30649d66610ee0b97c4",
    "size": 2160,
    "newFile": false,
    "desc": "MODIF R71 — DUAL_PANE_MIN_PX 960 -> 800: zona dual pane galeri dilebarkan (HP besar lanskap 812-844px & tablet besar tegak 810-834px); breakpoint sidebar/bnav PC tetap 960px — tak ikut pindah; selaras dgn @media app.css (satu angka, dua tempat, satu sumber)",
    "basis": [
      ["84bab2d6b56bf522cd92b83a3096d014efaf8f6d20bd2424bf355874ff36646b", "v2.68 live (dualpane.ts R60 — tak tersentuh R61-R70)"]
    ]
  },
  {
    "path": "src/lib/orient.ts",
    "sha256": "aa85cf0f8fc965d78b591b3dc1b3cad55d53926174993ed8d69080a666da075b",
    "size": 3819,
    "newFile": false,
    "desc": "MODIF R71 — fungsi murni BARU landBlockActive(screen, landscape, wide): kunci lanskap R67 kini tahu lebar layar — Galeri dibebaskan dari kartu 'putar tegak' BILA layak dual pane (>=800px); layar lain & HP kecil lanskap tetap R67 seperti sediakala (diuji tests/orient.test.ts)",
    "basis": [
      ["87f8d2f6f1096d11ac424ddaf9a9da54bcc4e8b9655a54722ffe47fdee040d05", "v2.68 live (orient.ts R67 — tak tersentuh R68-R70)"]
    ]
  },
  {
    "path": "src/App.tsx",
    "sha256": "ffd2a82763eda0d5d6b92edb9d7850799c309f160ed2bf883d78befab754107b",
    "size": 18442,
    "newFile": false,
    "desc": "MODIF R71 — landBlocked kini memakai landBlockActive (orient.ts) + useDualPane (real-time matchMedia, tanpa reload): Galeri lanskap lebar tetap hidup; basis = hasil R70 (banner offline)",
    "basis": [
      ["10a42dda032512a6069ec535406bc12dd06c7853e928e72c36daeeb136378fe2", "v2.68 live (App.tsx R70 — banner offline)"]
    ]
  },
  {
    "path": "src/styles/app.css",
    "sha256": "2354342848cc44e308daaf46bdf0473153a27a1ea51eb73959cb9481e7dada23",
    "size": 86553,
    "newFile": false,
    "desc": "MODIF R71 — blok dual pane R60: @media (min-width: 960px) -> 800px (hanya zona dual pane; breakpoint sidebar/bnav 960px tak tersentuh); .sheet tetap overflow-y:auto = panel aman digulir di layar pendek",
    "basis": [
      ["c5764fbaf2c312cfd9fcb3dd0874bbe8d63112e3b86a7210bc8d2ce1adc60d27", "v2.68 live (app.css R70)"]
    ]
  },
  {
    "path": "src/lib/settings.ts",
    "sha256": "8be1715bf7531676f294490b57d0393c4dce8a0088446ce2cc41b223f7a7e207",
    "size": 16353,
    "newFile": false,
    "desc": "MODIF R71 — APP_VERSION 2.68 -> 2.69 (dual pane luas: ambang 800px + kunci lanskap galeri dilepas bila lebar)",
    "basis": [
      ["fa54128ae9549124605ff2b042c7e6bb0dddf0d1dcfbdb12075ff6460c83decf", "v2.68 (R70)"]
    ]
  },
  {
    "path": "tests/dualpane.test.ts",
    "sha256": "4316222d127c932edbf5d2a811bec96a5f8e2c9e4d46f00afa1f3c4eed28726d",
    "size": 2506,
    "newFile": false,
    "desc": "MODIF R71 — ambang 800: HP kecil lanskap (667/740/768) tetap satu panel; HP besar lanskap (812/844) = dual pane (sasaran); tablet besar tegak (810/834) = bonus; query '(min-width: 800px)' selaras app.css",
    "basis": [
      ["b146c5928f3b10e052e6add25b41cb9b60b75d4d89eead30f4ecb1e471bc903a", "v2.68 live (dualpane.test.ts R60 — tak tersentuh R61-R70)"]
    ]
  },
  {
    "path": "tests/orient.test.ts",
    "sha256": "cbb3cbe0991d045c311b9fc9fd549dbf0de0113989d569b451783a2f97b66247",
    "size": 3477,
    "newFile": false,
    "desc": "MODIF R71 — suite BARU landBlockActive (6 uji): galeri lanskap lebar dibebaskan, HP kecil lanskap tetap kartu, layar lain tetap dikunci walau lebar, kamera tak pernah dikunci, tegak/PC bebas; suite R67 lama dipertahankan",
    "basis": [
      ["f51d976be7b634c8706258c5e84e49ce49691207aa7a3197adacba05b8685854", "v2.68 live (orient.test.ts R67 — tak tersentuh R68-R70)"]
    ]
  }
];

// GUARD = berkas yang TIDAK boleh tersentuh R71. (GUARD 46 R70 dikurangi
// orient.ts/dualpane.ts/tests-orient yang kini dimodifikasi R71, ditambah
// 5 berkas hasil R70 yang kini jadi syarat pasca-R70.)
const GUARD = [
  { "path": "worker/src/index.ts", "sha256": "cbe463680ae52cedb57b00ba698f1e692877f87b7db1cc5aa95769fe25df02ce" },
  { "path": "worker/src/gate.ts", "sha256": "e7cd77bf7a7132d2257b2046168cff9fe289453d535445093135e963d21d513d" },
  { "path": "worker/src/media.ts", "sha256": "b62c281552e30eda8aaabad0edf814bbe692b636d95230cbc73c60457074f2e9" },
  { "path": "worker/src/supercopy.ts", "sha256": "2ef70303a2f94c315012a85179e0fcd1f4c388a4944d601c67dd35445cfacc53" },
  { "path": "worker/src/auth.ts", "sha256": "893a8fa51713b1bb9c7b85166f29426cc4335cb944ecfd711f7c9c09320e18c3" },
  { "path": "worker/src/admin.ts", "sha256": "66e15ffb52c2833890d7d05540d133af96bdc0a08f04295eaddf01c96e3f1bd5" },
  { "path": "worker/migrations/0018_device_gate.sql", "sha256": "8b90edc42e54f019158bca1e6b5fbc0cefa95467ea2a512443ee3e2d17eda4d0" },
  { "path": "worker/migrations/0019_super_admin.sql", "sha256": "cb37ec0627a433a45d6a27a9b8e4d3294e6a55516705fe5a99638a0e0997c720" },
  { "path": "src/main.tsx", "sha256": "ca7703dc03e0bce88380fdfadb4c81f0685c31d758e64d8498d86f4f04563136" },
  { "path": "src/screens/ListsScreen.tsx", "sha256": "e8a83974874e015c0dc9a0a61aa5823d3a098d6e9740c3801bee9805a7357b04" },
  { "path": "src/screens/SettingsScreen.tsx", "sha256": "bbd7d180dec8c9cd0df0fbc71d5d3e3f9fb1f5cebef3bd3ff2b54a9d3a6d5d7d" },
  { "path": "src/screens/AuthScreen.tsx", "sha256": "b83a13c4b91c66cfbd1e458011e5c5b02e6198319696f301971eccf7f57a12fa" },
  { "path": "src/screens/ReviewScreen.tsx", "sha256": "5efdd77ad5447976b780fbca662484fa29f8cbd7c5108b0f6eb449a3d8f9adb0" },
  { "path": "src/screens/ControlRoomScreen.tsx", "sha256": "fef7a1ed4beff8351f883d2790d2bac3d33c84d23bb42300514675e106c729c0" },
  { "path": "src/admin/AdminApp.tsx", "sha256": "d996dee2e45cfc201f9599a9e08ef017ec5ce919f338d159468eb9b202a2c6a4" },
  { "path": "src/admin/main.tsx", "sha256": "a70317a5e171b2e354e5e7f60d914eff86d73fb79b8dfaf65960266cd0a2afdf" },
  { "path": "src/admin/admin.css", "sha256": "1579910d047d6810fc70695129f9a38d9728a168eb0dd1cb59517f71138ad851" },
  { "path": "src/components/BottomNav.tsx", "sha256": "e1c6fe92ca8848b2313050fb4c216c36c46ec6b66e3c4d3f133ecfd4b498116c" },
  { "path": "src/components/Sidebar.tsx", "sha256": "94888de0a69c7eb84240ac755ede40aac2c3c17e0bae373315d0a584654bc229" },
  { "path": "src/components/PreCapForm.tsx", "sha256": "7c2aad513adf0c9edaaa6cf13e8d5c147fdb426f449f7c46d4defc8440a69488" },
  { "path": "src/components/Dialog.tsx", "sha256": "2a1f4936b7334561ad22d65c53b846b9e1533f28f0e26c48109d245bb98a36b4" },
  { "path": "src/components/SystemInfoModal.tsx", "sha256": "2e42efd57016610e04038fd19c4a2a3db1a6e9245a83f946005cbb6e6ada62c0" },
  { "path": "src/lib/pinchzoom.ts", "sha256": "fe03e276e7377d667157559457408bee4445349f66e25dff6ba925ca31c48db3" },
  { "path": "src/lib/devicegate.ts", "sha256": "02c546987b1adf208acf78aca7a2b203bf7311e7ebdce7ae21b37c6f56a3aba4" },
  { "path": "src/lib/devicelock.ts", "sha256": "cdaeec97c59b23ba4a6620166ad3300894ac1e1d81d42da01914c55318e5b5b4" },
  { "path": "src/lib/types.ts", "sha256": "dcd790432414997d047506ab41f3158682df020a9d15be00427695cda9dbd02f" },
  { "path": "src/lib/photos.ts", "sha256": "332a50a51253c4e8cfd74f4207ad7bdbe95f3353a28506f354a477b6e5f0637f" },
  { "path": "src/lib/sync.ts", "sha256": "3bb0ab27535f3f96a7d07e9711dae080859f601fae9e9573f13bf01628d255d0" },
  { "path": "src/lib/db.ts", "sha256": "8417200994e3cf723b3857d2f0f61342434672d8a9558188f3c8f2b06f45f2b8" },
  { "path": "src/lib/hooks.ts", "sha256": "bcd642a5bd28d6bdb6c3751f9e35e1471bb9e47197cdfe8aa868611c6b323b67" },
  { "path": "src/lib/superadmin.ts", "sha256": "0a00b78a29b5f04c47651535e0026d65479dd5dbb12e4daee3c1b4168e254e33" },
  { "path": "src/camera/recorder.ts", "sha256": "158fadafe3a6bc50fa224c71bc90a4e1eb81187cf9ae3e80703aba6da0981a39" },
  { "path": "src/styles/tokens.css", "sha256": "19b787c1b25318881cba8e369d4e67ff96ad54c92773c122da2fd6e937931678" },
  { "path": "vite.config.ts", "sha256": "ae97389e9dcadc1521efdff7f44526a5fdfd2bab60bc05ffc4163154895812d8" },
  { "path": "wrangler.jsonc", "sha256": "e8a34548e0b6a4072032e838098456849c5cb10ea59163911236928eda719a5f" },
  { "path": "package.json", "sha256": "97e1c84b121509f4aaae224ac7f387c24aca974f608611453236f5e5b7711b88" },
  { "path": "tsconfig.json", "sha256": "07b9024b9cd60ad548f09f461073fb36be1939b6e4dcd8e41481f05267730811" },
  { "path": "index.html", "sha256": "034ed75983a4932f37467e31fddf806ab99ec44dfdf840e8406f0f1435b10894" },
  { "path": "src/screens/CameraScreen.tsx", "sha256": "75d9ba7a85b104efee1178af779893a5c13dff86c9e1d9f240b33b69835c0cdf" },
  { "path": "src/camera/useCamera.ts", "sha256": "22fe9206267fb9cf4b622d9ffb320f05196f2dd58290dec59963e5bf91e09f9a" },
  { "path": "src/camera/promode.ts", "sha256": "6d8fcc0ed7beba918c8d3312e63f0ae236525839b9d1b3538f6bf0e2d7df9ff1" },
  { "path": "src/lib/perf.ts", "sha256": "2c0f20b2abbb3c6572125acdbf28d0bc2a73a0a1d788fc75bddef1db57080832" },
  { "path": "tests/perf.test.ts", "sha256": "2d9483e4c34d25219791b55d3b58bf386802f6e874a202af0fbdebf2f30bd468" },
  { "path": "src/screens/GalleryScreen.tsx", "sha256": "d550882f3289552fb3a7ddd45174edce9c67a6fe19145fbc1896b90712fb974c" },
  { "path": "src/lib/toast.ts", "sha256": "f66eaa98fb38073861050caa7e31810ca02c07402cda098cb683bed325d882ae" },
  { "path": "src/lib/api.ts", "sha256": "e2c57cf73226f79a2cbf5d3e30313d38510eb19fa4d88e83ac3b3f73df9cc8bd" },
  { "path": "tests/toast.test.ts", "sha256": "0f554641d5414dd29beeb91824032d620b12449a863be450cd20368c72ea2664" },
  { "path": "public/sw.js", "sha256": "dc09dcfeb3898cad7714f33a6612000b6dcdbb345209964db37c60b98c17d5a3" }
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
  log('== R71 PATCHER — DUAL PANE LUAS (OPSI B: ambang 800px + galeri lanskap dibebaskan) ==');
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
  if (!guardOk) { log('[STOP] GUARD gagal — pohon bukan basis v2.68 (pasca-R70) yang diharapkan. Lihat r71-patch-report.'); selesai(1); }
  log('[OK] GUARD lolos (' + GUARD.length + ' berkas basis utuh — worker + klien + hasil R70 tak tersentuh R71)');

  // ---- GERBANG 2c: SYARAT pasca-R70 ----
  log('\n== GERBANG 2c: syarat basis = pasca-R70 (v2.68) ==');
  {
    const p = join(ROOT, 'src/lib/settings.ts');
    const h = sha256(readFileSync(p));
    const lbl = STATE_LABEL.find(([s]) => s === h);
    log('  settings.ts sha16 ' + h.slice(0, 16) + ' -> ' + (lbl ? lbl[1] : 'TAK DIKENAL'));
    if (!lbl) {
      log('[STOP] R71 MEMBANGUN DI ATAS R70 — pohon ini belum/bukan pasca-R70.');
      log('       Pasang R70 dulu (blok r70-blok.sh) sampai laporannya SUKSES, baru jalankan R71.');
      selesai(1);
    }
    const ap = join(ROOT, 'src/App.tsx');
    if (existsSync(ap)) {
      const ha = sha256(readFileSync(ap));
      const dikenal = ha === '10a42dda032512a6069ec535406bc12dd06c7853e928e72c36daeeb136378fe2' || ha === 'ffd2a82763eda0d5d6b92edb9d7850799c309f160ed2bf883d78befab754107b';
      if (!dikenal) {
        log('[STOP] App.tsx bukan versi yang dikenal (' + ha.slice(0, 16) + ') — pohon sudah menyimpang. Kirim laporan ini.');
        selesai(1);
      }
    }
    const sw = join(ROOT, 'public/sw.js');
    if (existsSync(sw)) {
      const hs = sha256(readFileSync(sw));
      if (hs !== 'dc09dcfeb3898cad7714f33a6612000b6dcdbb345209964db37c60b98c17d5a3') {
        log('[STOP] public/sw.js bukan versi yang dikenal (' + hs.slice(0, 16) + ') — pohon sudah menyimpang. Kirim laporan ini.');
        selesai(1);
      }
    }
  }

  // ---- GERBANG 2b: precheck per berkas ----
  log('\n== GERBANG 2b: precheck per berkas (basis v2.68 / re-run v2.69) ==');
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
      log('  ' + f.path + ' -> R71 TERPASANG -> skip (idempoten)');
      rencana.push({ f, aksi: 'skip' });
    } else {
      const ent = f.basis.find(([s]) => s === h);
      if (ent) {
        log('  ' + f.path + ' -> BASIS ' + ent[1] + ' (' + h.slice(0, 16) + ') -> backup .r71 lalu timpa');
        rencana.push({ f, aksi: 'timpa' });
      } else {
        log('  ' + f.path + ' -> ASING (' + h.slice(0, 16) + ', ' + readFileSync(p).length + 'B) -> backup forensik asing-* lalu timpa');
        rencana.push({ f, aksi: 'timpa-asing' });
      }
    }
  }

  if (!env('R71_ASAP')) { log('\nJeda 3 detik (R71_ASAP=1 untuk tanpa jeda)...'); sleep(3000); }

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
        log('  [ASING] ' + f.path + ' disalin -> scripts/r71/asing/' + nama);
      }
      const bak = p + '.r71';
      if (!existsSync(bak)) { copyFileSync(p, bak); log('  [BACKUP] ' + f.path + ' -> .r71 (keep-first)'); }
      else log('  [BACKUP] .r71 sudah ada — dipertahankan (keep-first)');
    }
    mkdirSync(dirname(p), { recursive: true });
    writeFileSync(p, readFileSync(side));
    const h = sha256(readFileSync(p));
    if (h !== f.sha256) { log('  [STOP] verifikasi pasang gagal: ' + f.path); selesai(1); }
    log('  [PASANG] ' + f.path + ' (' + f.size + 'B, sha16 ' + h.slice(0, 16) + ') — ' + f.desc);
    pasang++;
  }

  // ---- LANGKAH 4: vitest (hanya direktori tests/ — payload di scripts/ tak ikut discan) ----
  if (env('R71_SKIP_TESTS')) log('\n== LANGKAH 4: VITEST DILEWATI (R71_SKIP_TESTS=1) ==');
  else if (!run('LANGKAH 4: vitest (343 uji, dir tests/)', 'npx', ['vitest', 'run', '--dir', 'tests'])) selesai(1);

  // ---- LANGKAH 5: build SPA (icons + tsc klien & worker + vite) ----
  if (env('R71_SKIP_BUILD')) log('\n== LANGKAH 5: BUILD DILEWATI (R71_SKIP_BUILD=1) ==');
  else if (!run('LANGKAH 5: npm run build', 'npm', ['run', 'build'])) selesai(1);

  // ---- LANGKAH 6: deploy worker + SPA baru ----
  if (env('R71_SKIP_DEPLOY')) log('\n== LANGKAH 6: DEPLOY DILEWATI (R71_SKIP_DEPLOY=1) ==');
  else if (!run('LANGKAH 6: deploy (wrangler deploy)', 'npx', ['wrangler', 'deploy'], { input: 'y\n' })) selesai(1);

  // ---- LANGKAH 7: asap (bukan fatal — catatan jujur) ----
  let asapCatatan = 0;
  if (env('R71_SKIP_ASAP')) log('\n== LANGKAH 7: ASAP DILEWATI (R71_SKIP_ASAP=1) ==');
  else {
    log('\n== LANGKAH 7: asap produksi ==');
    const BASE = (process.env.R71_BASE || 'https://sekolah-lens-v2.lazismualfurqonlampung.workers.dev').replace(/\/+$/, '');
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
    await cek('GET /sw.js (harus v17)', '/sw.js', (s) => s === 200);
    await cek('GET /api/system/status', '/api/system/status', (s) => s === 200);
    await cek('POST /api/uploads/reserve tanpa sesi (401/403)', '/api/uploads/reserve', (s) => s === 401 || s === 403, { method: 'POST', headers: { origin: BASE, 'content-type': 'application/json' }, body: '{}' });
    await cek('GET /api/live/signal tanpa sesi (401) — regresi R53', '/api/live/signal?role=pc', (s) => s === 401);
    await cek('GET /api/shutter/precap tanpa sesi (401) — regresi R55', '/api/shutter/precap?id=uji', (s) => s === 401);
    await cek('GET /admin halaman (200) — regresi R64', '/admin', (s) => s === 200);
    if (asapCatatan === 0) log('[OK] asap 9 titik lolos');
    else log('  [CATATAN] asap: ' + asapCatatan + ' titik tak sesuai (deploy tetap exit 0 — cek R71_BASE bila salah alamat; cache edge bisa menunda /).');
  }

  // ---- ringkasan ----
  log('\n== RINGKASAN R71 ==');
  log('Terpasang : ' + pasang + ' file');
  log('Skip      : ' + skip + ' file (sudah versi R71)');
  const intiOk = pasang + skip === FILES.length;
  log(intiOk ? (asapCatatan ? 'STATUS: SUKSES (DENGAN CATATAN) — R71 klien terpasang.' : 'STATUS: SUKSES — R71 klien terpasang & terdeploy.') : 'STATUS: BERMASALAH — periksa laporan.');
  log('\nPENTING PASCA-PASANG: buka aplikasi ONLINE satu kali per perangkat supaya');
  log('SW v17 (R70) menyegarkan shell ke build R71. Setelah itu dual pane baru aktif.');
  log('\nUji manual (HP staf / PC, setelah buka online 1x pasca-R71):');
  log('  1. PC: buka Galeri (jendela maximize) -> klik foto: panel Detail menempel');
  log('     di kanan, kisi tetap hidup di kiri (klik kartu lain = foto berganti).');
  log('  2. HP BESAR: buka Galeri sambil tegak -> PUTAR mendatar: galeri TETAP');
  log('     hidup (bukan kartu "putar tegak") + klik foto = panel kanan dual pane.');
  log('     (Panel di layar pendek memang lebih rapat — bagian bawah bisa digulir.)');
  log('  3. HP KECIL saat mendatar: tetap kartu "Putar HP ke posisi tegak" (R67');
  log('     tak berubah — <800px memang tak muat dua panel yang berarti).');
  log('  4. Tablet besar tegak (>=810px): bonus — klik foto = dual pane juga.');
  log('  5. Layar Daftar/Pengaturan/Ulas/Ruang Kendali saat mendatar: tetap kartu');
  log('     R67 seperti sediakala (hanya Galeri yang dibebaskan R71).');
  log('  6. PC lanskap sempit 800-959px (jendela tak maximize): dual pane ikut');
  log('     aktif lebih dini — panel muncul begitu lebar >=800px.');
  log('\nRollback: pulihkan .r71 (cp file.r71 file) utk 7 berkas, lalu');
  log('npm run build && npx wrangler deploy.');
  selesai(intiOk ? 0 : 1);
};

main();
