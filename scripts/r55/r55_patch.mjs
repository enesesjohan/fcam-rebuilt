#!/usr/bin/env node
// ============================================================================
// R55 PATCHER — RUANG KENDALI LAPTOP + PERAPIAN UI (satu paket) — KLIEN MURNI
// BARU   : src/lib/livewatch.ts           (WebRTC offerer + fallback snapshot
//                                         + retry P2P + helper strip precap)
// BARU   : src/screens/ControlRoomScreen.tsx (tile CCTV + form anak/kelas/
//                                         kegiatan + tombol JEPRET + strip
//                                         pratinjau precap)
// BARU   : tests/livewatch.test.ts        (24 uji helper murni)
// MODIF  : src/lib/api.ts                 (shutter bawa form + id;
//                                         +liveSnapshotGet +shutterPrecapGet)
// MODIF  : src/App.tsx                    (layar 'kendali' di navigasi)
// MODIF  : src/components/Sidebar.tsx     (item "Ruang Kendali" grup kerja)
// MODIF  : src/lib/settings.ts            (versi 2.52 -> 2.53)
// MODIF  : src/styles/app.css             (+CSS Ruang Kendali + perapian UI:
//                                         .btn dipadatkan 38px, .seg 36px,
//                                         .btn.ico, .pe-grid2, prorow rapat)
// MODIF  : src/screens/GalleryScreen.tsx  (R55-UI: aksi foto & batch icon-only
//                                         dgn title/aria-label; ikon baru
//                                         CheckCheck/FolderKanban/Users/StarOff)
// MODIF  : src/screens/CameraScreen.tsx   (R55-UI: 10 penjelasan Mode PRO
//                                         dipindah ke tombol info (i) InfoDot)
// MODIF  : src/components/PhotoEditor.tsx (R55-UI: FIX pegangan pangkas tak
//                                         muncul — ukur ulang saat foto siap
//                                         + ResizeObserver; slider 2 kolom)
// Basis  : v2.52 klien (pasca-R54) + worker pasca-R53 — TANPA migrasi, TANPA
//          ubah worker (GUARD 30 berkas: 4 worker R53 + 3 klien R54 + basis).
// Urutan : PASANG -> VITEST -> BUILD (npm run build) -> DEPLOY -> ASAP.
// Env    : R55_SKIP_TESTS=1 · R55_SKIP_BUILD=1 · R55_SKIP_DEPLOY=1 ·
//          R55_SKIP_ASAP=1 · R55_ASAP=1 · R55_BASE=<url> (asap, default
//          workers.dev). Semua opsional.
// ============================================================================

import { createHash } from 'node:crypto';
import { spawnSync } from 'node:child_process';
import { existsSync, mkdirSync, readFileSync, copyFileSync, writeFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

const HERE = dirname(fileURLToPath(import.meta.url));   // .../scripts/r55
const ROOT = join(HERE, '..', '..');                     // root repo (/opt/fcam-rebuilt)
const PAYLOAD = join(HERE, 'payload');
const ASING_DIR = join(HERE, 'asing');
const REPORT_PATH = join(HERE, 'r55-patch-report.txt');
const REPORT = [];

const sha256 = (buf) => createHash('sha256').update(buf).digest('hex');
const log = (line) => { console.log(line); REPORT.push(line); };
const env = (k) => process.env[k] === '1';
const sleep = (ms) => Atomics.wait(new Int32Array(new SharedArrayBuffer(4)), 0, 0, ms);

const FILES = [
  {
    "path": "src/lib/livewatch.ts",
    "type": "create",
    "sha256": "757567c3f855ef3ffe7eb38c6dabc3ab4d23de3e913c9e97c534b0568baa890a",
    "size": 13557,
    "desc": "BARU — offerer WebRTC + fallback snapshot + retry P2P + helper murni"
  },
  {
    "path": "src/screens/ControlRoomScreen.tsx",
    "type": "create",
    "sha256": "fef7a1ed4beff8351f883d2790d2bac3d33c84d23bb42300514675e106c729c0",
    "size": 9699,
    "desc": "BARU — Ruang Kendali: tile CCTV + form anak + tombol JEPRET + strip precap"
  },
  {
    "path": "tests/livewatch.test.ts",
    "type": "create",
    "sha256": "cfd6c22487b92eb8ca34d2ad8f3dc116b455ace4c17f660ba89485c70b349ae2",
    "size": 5800,
    "desc": "BARU — 24 uji helper murni (label/fallback/retry/form/shot/kelas)"
  },
  {
    "path": "src/lib/api.ts",
    "type": "modify",
    "sha256": "52d3b68b4a09703e5c869c88c579fc324fdaebe0bcff588994549357ead10a7c",
    "size": 9182,
    "desc": "MODIF — shutter bawa form + balas id; +liveSnapshotGet; +shutterPrecapGet",
    "basis": "643409866987c4fbf76d10f005dc738ef19c82e3fc5cae7a109f3fcaf936c0eb",
    "basisSize": 8592
  },
  {
    "path": "src/App.tsx",
    "type": "modify",
    "sha256": "2beaa0f723e6c5794c6c41d0238b5d8f37138cb8f61f7669144b3295494822af",
    "size": 10775,
    "desc": "MODIF — layar 'kendali' di navigasi aplikasi staf",
    "basis": "9b77d8b7f3bc5bccb068eb149289c21f14e60c557f146b5de06ffd88e406d888",
    "basisSize": 10555
  },
  {
    "path": "src/components/Sidebar.tsx",
    "type": "modify",
    "sha256": "94888de0a69c7eb84240ac755ede40aac2c3c17e0bae373315d0a584654bc229",
    "size": 2650,
    "desc": "MODIF — item \"Ruang Kendali\" (ikon CCTV) di grup kerja sidebar PC",
    "basis": "a716d5abcf1e88e264639119e20ed5aa1412d49d10d4f6e124afe6c54591338b",
    "basisSize": 2548
  },
  {
    "path": "src/lib/settings.ts",
    "type": "modify",
    "sha256": "cd2f1b9d30c73856b2af24e77cec2ebdee6aa156a3b83cec9cd068da58e6c6a4",
    "size": 11553,
    "desc": "MODIF — APP_VERSION 2.52 -> 2.53",
    "basis": "5aa1da42dacc707c06d61553a673d0821a331c0d9078702af167063ac61176f1",
    "basisSize": 11468
  },
  {
    "path": "src/styles/app.css",
    "type": "modify",
    "sha256": "a8fb71b96d791ebb4013dc630c150b753d6c264990994775fd519765c0f5ac97",
    "size": 68005,
    "desc": "MODIF — append CSS Ruang Kendali + R55-UI (btn 38px/seg 36px/btn.ico/pe-grid2) idempoten",
    "basis": "c30592d7e7405bd933634dacbb1b28b9776007953aa199c328c798d664287f52",
    "basisSize": 64801
  },
  {
    "path": "src/screens/GalleryScreen.tsx",
    "type": "modify",
    "sha256": "071e938318c03c9f7a41b4444ed120d8e42ffe1549bfd2d6e2d70a27f3ac71f0",
    "size": 163649,
    "desc": "MODIF — R55-UI: aksi detail (Ubah/Favorit/Bagikan/Ekspor/Hapus salinan lokal/Hapus) & aksi batch Pilih jadi icon-only, nama di title/aria-label",
    "basis": "f421987e176b889adb3175b45308470f8c59d47a56af48dd78c47c13abc7e038",
    "basisSize": 162178
  },
  {
    "path": "src/screens/CameraScreen.tsx",
    "type": "modify",
    "sha256": "2ceffe5b33f31fca16020ece08a989ddb93c18b12fb577eeb2e383ae31ee8b03",
    "size": 52996,
    "desc": "MODIF — R55-UI: 10 penjelasan Mode PRO (kemampuan perangkat s.d. watermark) pindah ke tombol info (i)",
    "basis": "271bb44f3b2fd0e3f85f3fff53d70713ca649abce35280bf94f6b8ccf0d46363",
    "basisSize": 52962
  },
  {
    "path": "src/components/PhotoEditor.tsx",
    "type": "modify",
    "sha256": "3b87ce90c7eab8c852ea5e699026d650e317b5eb2aba547b608067527e8cbde9",
    "size": 16101,
    "desc": "MODIF — R55-UI: FIX pegangan pangkas/rotate tak muncul (ukur ulang saat foto siap + ResizeObserver); slider Luruskan/Cerah/Kontras/Warna jadi 2 kolom",
    "basis": "bcb8f8203230a368b0a4e845e6df73ac08cce1794f7c612330ce855caa8ccdde",
    "basisSize": 15373
  }
];

const GUARD = [
  { "path": "worker/src/live.ts", "sha256": "3c3420cd50c1386ef9ab41c837d3d8bfcd1c55fca12dbc739ef05cb8e7396593" },
  { "path": "worker/src/shutter.ts", "sha256": "48846bd3cc1c4d847f7a58f29f3cabd999867fa661071f8984ae2169103b9c3d" },
  { "path": "worker/src/index.ts", "sha256": "51db438043fcff607eea8e770f20d7092a25348290ae5bd745aa8e20d774e7ec" },
  { "path": "worker/migrations/0016_live_signaling.sql", "sha256": "40f2f4626da1a4340fa544856ce8f53e2a42fd08fbee47935e6dc79f8dc3c8e0" },
  { "path": "src/lib/livecast.ts", "sha256": "33aefabbcb62b20f09f4a619e41836fb6d867a4f3fa4d61e4a911b78f1d323bc" },
  { "path": "tests/livecast.test.ts", "sha256": "620255007516d058999aaee57044607319f9030c487e45d550922e604ae107d8" },
  { "path": "tests/compression.test.ts", "sha256": "53d61046d77105110c4edc9f588ad0e96b840e97fe2d801766a6867065b1e499" },
  { "path": "src/components/BottomNav.tsx", "sha256": "e1c6fe92ca8848b2313050fb4c216c36c46ec6b66e3c4d3f133ecfd4b498116c" },
  { "path": "src/main.tsx", "sha256": "045406757fc21dc866dfcddb09837748f8212e65b21c89d5945bafa43d5def1d" },
  { "path": "src/screens/SettingsScreen.tsx", "sha256": "baa185c69817c16a98c3b63b767b35aacf4c0a35b1ba255c6eb09b38d83ffcaa" },
  { "path": "src/screens/ReviewScreen.tsx", "sha256": "5efdd77ad5447976b780fbca662484fa29f8cbd7c5108b0f6eb449a3d8f9adb0" },
  { "path": "src/screens/AuthScreen.tsx", "sha256": "7569b05fca5f1a62eb5a8b0f9f5667f7c2978ff55acf83d869a566d53305fb76" },
  { "path": "src/screens/ListsScreen.tsx", "sha256": "e8a83974874e015c0dc9a0a61aa5823d3a098d6e9740c3801bee9805a7357b04" },
  { "path": "src/components/PreCapForm.tsx", "sha256": "7c2aad513adf0c9edaaa6cf13e8d5c147fdb426f449f7c46d4defc8440a69488" },
  { "path": "src/camera/useCamera.ts", "sha256": "bf41e1dbf6f3502e14759234a8c3edc340a1ca5dabb88ef0d24b317f67e49256" },
  { "path": "src/camera/recorder.ts", "sha256": "158fadafe3a6bc50fa224c71bc90a4e1eb81187cf9ae3e80703aba6da0981a39" },
  { "path": "src/camera/promode.ts", "sha256": "ee14db668f5f443802ab0a2d68a19c7460044825ab6d64452052bb8a7e20b314" },
  { "path": "src/lib/photos.ts", "sha256": "332a50a51253c4e8cfd74f4207ad7bdbe95f3353a28506f354a477b6e5f0637f" },
  { "path": "src/lib/sync.ts", "sha256": "7d3801dfc0a6836b758680a2e374cf2bf4dae9aea90848d26135035260d5d848" },
  { "path": "src/lib/types.ts", "sha256": "5f64b170064d2938dfa063eeac4d3b3460e5d3d2a65585cbc74750b9462b9375" },
  { "path": "src/lib/db.ts", "sha256": "8417200994e3cf723b3857d2f0f61342434672d8a9558188f3c8f2b06f45f2b8" },
  { "path": "src/lib/toast.ts", "sha256": "576baf5f9c0c81afccd709578946dcc6b10a84324b40ae081eb980d2393e5084" },
  { "path": "src/lib/hooks.ts", "sha256": "bcd642a5bd28d6bdb6c3751f9e35e1471bb9e47197cdfe8aa868611c6b323b67" },
  { "path": "src/styles/tokens.css", "sha256": "19b787c1b25318881cba8e369d4e67ff96ad54c92773c122da2fd6e937931678" },
  { "path": "src/admin/AdminApp.tsx", "sha256": "1ebc96f3ec26906744e36815e1888f0fdaca5465f9fb9f7440277610d74fdc73" },
  { "path": "src/admin/admin.css", "sha256": "d031f2a779c14c1555705d520e98ce4c5e3f1699f7a24936814b850244b25274" },
  { "path": "vite.config.ts", "sha256": "ae97389e9dcadc1521efdff7f44526a5fdfd2bab60bc05ffc4163154895812d8" },
  { "path": "wrangler.jsonc", "sha256": "e8a34548e0b6a4072032e838098456849c5cb10ea59163911236928eda719a5f" },
  { "path": "package.json", "sha256": "97e1c84b121509f4aaae224ac7f387c24aca974f608611453236f5e5b7711b88" },
  { "path": "tsconfig.json", "sha256": "07b9024b9cd60ad548f09f461073fb36be1939b6e4dcd8e41481f05267730811" }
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
  log('== R55 PATCHER — Ruang Kendali laptop (live view sisi pengendali) ==');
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
  if (!guardOk) { log('[STOP] GUARD gagal — pohon bukan basis v2.52+R54 yang diharapkan (worker R53 + klien R54 harus terpasang dulu). Lihat r54-patch-report / .r54.'); selesai(1); }
  log('[OK] GUARD lolos (' + GUARD.length + ' berkas basis utuh — worker R53 + klien R54)');

  // ---- GERBANG 2b: precheck tiga-keadaan ----
  log('\n== GERBANG 2b: precheck tiga-keadaan ==');
  const rencana = [];
  for (const f of FILES) {
    const p = join(ROOT, f.path);
    if (!existsSync(p)) {
      log('  ' + f.path + ' -> HILANG -> ' + (f.type === 'create' ? 'pasang baru' : 'pasang (WARNING: basis absen)'));
      rencana.push({ f, aksi: 'pasang' });
      continue;
    }
    const h = sha256(readFileSync(p));
    if (h === f.sha256) {
      log('  ' + f.path + ' -> R55 TERPASANG -> skip (idempoten)');
      rencana.push({ f, aksi: 'skip' });
    } else if (f.type === 'modify' && h === f.basis) {
      log('  ' + f.path + ' -> BASIS v2.52 (' + h.slice(0, 16) + ') -> backup .r55 lalu timpa');
      rencana.push({ f, aksi: 'timpa' });
    } else if (f.type === 'modify') {
      log('  ' + f.path + ' -> ASING (' + h.slice(0, 16) + ', ' + readFileSync(p).length + 'B) -> backup forensik asing-* lalu timpa');
      rencana.push({ f, aksi: 'timpa-asing' });
    } else {
      log('  ' + f.path + ' -> ASING (' + h.slice(0, 16) + ', ' + readFileSync(p).length + 'B) -> STOP JUJUR (create tidak menimpa isi tak dikenal)');
      selesai(1);
    }
  }

  if (!env('R55_ASAP')) { log('\nJeda 3 detik (R55_ASAP=1 untuk tanpa jeda)...'); sleep(3000); }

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
        log('  [ASING] ' + f.path + ' disalin -> scripts/r55/asing/' + nama);
      }
      const bak = p + '.r55';
      if (!existsSync(bak)) { copyFileSync(p, bak); log('  [BACKUP] ' + f.path + ' -> .r55 (keep-first)'); }
      else log('  [BACKUP] .r55 sudah ada — dipertahankan (keep-first)');
    }
    mkdirSync(dirname(p), { recursive: true });
    writeFileSync(p, readFileSync(side));
    const h = sha256(readFileSync(p));
    if (h !== f.sha256) { log('  [STOP] verifikasi pasang gagal: ' + f.path); selesai(1); }
    log('  [PASANG] ' + f.path + ' (' + f.size + 'B, sha16 ' + h.slice(0, 16) + ') — ' + f.desc);
    pasang++;
  }

  // ---- LANGKAH 4: vitest (hanya direktori tests/ — payload di scripts/ tak ikut discan) ----
  if (env('R55_SKIP_TESTS')) log('\n== LANGKAH 4: VITEST DILEWATI (R55_SKIP_TESTS=1) ==');
  else if (!run('LANGKAH 4: vitest (136 uji, dir tests/)', 'npx', ['vitest', 'run', '--dir', 'tests'])) selesai(1);

  // ---- LANGKAH 5: build SPA (icons + tsc klien & worker + vite) ----
  if (env('R55_SKIP_BUILD')) log('\n== LANGKAH 5: BUILD DILEWATI (R55_SKIP_BUILD=1) ==');
  else if (!run('LANGKAH 5: npm run build', 'npm', ['run', 'build'])) selesai(1);

  // ---- LANGKAH 6: deploy worker + SPA baru ----
  if (env('R55_SKIP_DEPLOY')) log('\n== LANGKAH 6: DEPLOY DILEWATI (R55_SKIP_DEPLOY=1) ==');
  else if (!run('LANGKAH 6: deploy (wrangler deploy)', 'npx', ['wrangler', 'deploy'], { input: 'y\n' })) selesai(1);

  // ---- LANGKAH 7: asap (bukan fatal — catatan jujur) ----
  let asapCatatan = 0;
  if (env('R55_SKIP_ASAP')) log('\n== LANGKAH 7: ASAP DILEWATI (R55_SKIP_ASAP=1) ==');
  else {
    log('\n== LANGKAH 7: asap produksi ==');
    const BASE = (process.env.R55_BASE || 'https://sekolah-lens-v2.lazismualfurqonlampung.workers.dev').replace(/\/+$/, '');
    log('Base: ' + BASE);
    const cek = async (nama, path, okFn, init) => {
      try {
        const res = await fetch(BASE + path, { ...init, signal: AbortSignal.timeout(20_000) });
        if (okFn(res.status)) log('  [OK] ' + nama + ' (status ' + res.status + ')');
        else { log('  [CATATAN] ' + nama + ' tak sesuai (status ' + res.status + ')'); asapCatatan++; }
      } catch (e) { log('  [CATATAN] ' + nama + ' gagal diakses: ' + e.message); asapCatatan++; }
    };
    await cek('GET / halaman', '/', (s) => s === 200);
    // bundel SPA baru harus hidup (nama dibaca dari dist/index.html lokal pasca-build)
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
    await cek('GET /api/live/snapshot tanpa sesi (401) — jalur fallback R55', '/api/live/snapshot', (s) => s === 401);
    await cek('GET /api/shutter/precap tanpa sesi (401) — jalur pratinjau R55', '/api/shutter/precap?id=uji', (s) => s === 401);
    if (asapCatatan === 0) log('[OK] asap 8 titik lolos');
    else log('[CATATAN] asap: ' + asapCatatan + ' titik tak sesuai (deploy tetap exit 0 — cek R55_BASE bila salah alamat; cache edge bisa menunda /).');
  }

  // ---- ringkasan ----
  log('\n== RINGKASAN R55 ==');
  log('Terpasang : ' + pasang + ' file');
  log('Skip      : ' + skip + ' file (sudah versi R55)');
  const intiOk = pasang + skip === FILES.length;
  log(intiOk ? 'STATUS: ' + (asapCatatan ? 'SUKSES (DENGAN CATATAN) — R55 klien terpasang.' : 'STATUS: SUKSES — R55 klien terpasang & terdeploy.') : 'STATUS: BERMASALAH — periksa laporan.');
  log('\nUji manual R55 (laptop + HP, workspace SAMA, login staf):');
  log('  1. Laptop: muat ulang aplikasi -> sidebar kiri ada item baru "Ruang Kendali"');
  log('     (ikon CCTV, di bawah Daftar) -> klik: layar Ruang Kendali terbuka,');
  log('     pill status "MENUNGGU HP".');
  log('  2. HP: layar Kamera -> aktifkan ikon Radio (Mode Remote) -> di laptop pill');
  log('     berubah "SIAP" lalu "SIAR P2P" (atau "SIAR SNAPSHOT" bila P2P diblokir');
  log('     NAT) dan tile CCTV menampilkan bidangan HP secara langsung.');
  log('  3. Laptop: isi form (nama anak muncul saran; kelas terisi otomatis) ->');
  log('     tekan tombol JEPRET besar -> HP memotret + getar -> pratinjau kecil');
  log('     muncul di strip "Hasil jepretan"; foto lengkap masuk Galeri via HP.');
  log('  4. Tutup tab/keluar layar Ruang Kendali -> HP menerima "Laptop menutup');
  log('     sesi live" dan mode Remote mati otomatis (hemat baterai).');
  log('  5. Regresi: jalur lama tetap jalan — tombol "Jepret Remote" di layar');
  log('     Kamera laptop tetap berfungsi; e2e R53 tetap hijau bila dijalankan ulang.');
  log('\nUji manual R55-UI (perapian antarmuka):');
  log('  6. Galeri -> buka 1 foto: baris aksi kini ICON SAJA (pensil/bintang/');
  log('     bagikan/unduh/harddisk/hapus-merah) — arahkan kursor utk nama; ukuran');
  log('     tombol lebih ramping. Mode Pilih: aksi batch juga icon-only.');
  log('  7. Sunting foto: pratinjau + KOTAK PANGKAS + pegangannya LANGSUNG muncul');
  log('     tanpa perlu buka devtools/resize (bug lama); slider Luruskan/Cerah/');
  log('     Kontras/Warna kini 2 kolom.');
  log('  8. Kamera -> panel Mode PRO: penjelasan panjang hilang dari tampilan,');
  log('     kini ikon (i) kecil di samping tiap pengaturan — ketuk utk membaca;');
  log('     panel jadi lebih ringkas, tombol segmen lebih kecil.');
  log('  9. Cek visual: tombol putih/kuning di seluruh app lebih ramping (38px)');
  log('     — termasuk tema FOCAS/Minimal/DSLR/Lumix dan opsi Mati/Nyala.');
  log('\nCatatan: bila P2P tak jadian (jaringan kantor ketat), tile otomatis pakai');
  log('mode snapshot — itu perilaku normal, bukan error.');
  selesai(intiOk ? 0 : 1);
};

main();
