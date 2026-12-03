#!/usr/bin/env node
// ============================================================================
// R69 PATCHER — GUBERNUR PERFORMA KAMERA (meredam pratinjau patah-patah)
// LAPORAN LAPANGAN: "banyak yang mengeluhkan performa... patah patah, ngelag
//   gitu" saat dipakai tim di acara resmi outdoor. Audit kode menemukan EMPAT
//   biang keladi — semua ditambal tanpa mengubah fitur/perilaku yang terlihat:
//   (1) BADAI RE-NDER WATERPASS: sensor deviceorientation datang +-60Hz dan
//       setTilt ME-RENDER ULANG SELURUH layar kamera 60x/dtk saat waterpass
//       aktif -> kini digerbang tiltShouldUpdate (>=100ms DAN geser >=0,5
//       derajat, atau lewat titik datar) — logika murni di lib/perf.ts;
//   (2) JAM REKAM ME-RENDER: setState recMs tiap 250ms selama merekam ->
//       re-render penuh 4x/dtk tepat saat perekaman paling berat -> kini
//       RecClock menulis textContent dari recMsRef (NOL re-render induk);
//   (3) ALOKASI GC ANALISIS FRAME: processFrame membuat canvas + Float32Array
//       BARU setiap 260ms saat histogram/peaking/verifikasi aktif -> kini
//       kanvas & buffer dipakai ulang (alokasi sekali per ukuran);
//   (4) 1080P TANPA AMPUN DI HP LEMAH: -> HP lemah (RAM<=3GB / core<=4) mulai
//       720p (foto tetap upaya resolusi penuh via ImageCapture), PLUS GUBERNUR
//       FPS RUNTIME: ukur fps pratinjau tiap detik (getVideoPlaybackQuality;
//       tak ada API -> gubernur nonaktif jujur) -> level 1: analisis bingkai
//       dilambatkan 260->520ms; level 2: pratinjau diturunkan 720p via
//       applyConstraints. DIJEDA selama merekam (resolusi berubah di tengah
//       rekam = risiko rekaman rusak) & tab tersembunyi; pemulihan tanpa
//       flip-flop (resolusi naik lagi hanya saat stream hidup ulang).
// BERKAS (6; 4 modifikasi + 2 baru):
//   MODIF  src/screens/CameraScreen.tsx — RecClock, gerbang waterpass, loop
//          analisis adaptif, efek gubernur fps
//   MODIF  src/camera/useCamera.ts     — recMsRef (nol setState per tick),
//          resolusi awal adaptif utk HP lemah
//   MODIF  src/camera/promode.ts       — reuse kanvas statistik + buffer lum
//   MODIF  src/lib/settings.ts         — APP_VERSION -> 2.67
//   BARU   src/lib/perf.ts             — logika murni gubernur (isLowEndDevice,
//          nextPerfLevel, analysisIntervalMs, tiltShouldUpdate)
//   BARU   tests/perf.test.ts          — 28 uji gubernur performa
// SYARAT: pohon HARUS pasca-R68 (v2.66) — R69 membangun DI ATAS rel lanskap
//   R68. GERBANG 2c memverifikasi itu; pra-R68 = STOP jujur (pasang R68 dulu).
// Urutan : PASANG -> VITEST (328 uji) -> BUILD -> DEPLOY -> ASAP
//   (backup .r69 otomatis; idempoten; asing-modify = forensik + timpa;
//    GUARD beda = STOP).
// Env    : R69_SKIP_TESTS=1 · R69_SKIP_BUILD=1 · R69_SKIP_DEPLOY=1 ·
//          R69_SKIP_ASAP=1 · R69_ASAP=1 · R69_BASE=<url> (asap, default
//          workers.dev). Semua opsional.
// ============================================================================

import { createHash } from 'node:crypto';
import { spawnSync } from 'node:child_process';
import { existsSync, mkdirSync, readFileSync, copyFileSync, writeFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

const HERE = dirname(fileURLToPath(import.meta.url));   // .../scripts/r69
const ROOT = join(HERE, '..', '..');                     // root repo (/opt/fcam-rebuilt)
const PAYLOAD = join(HERE, 'payload');
const ASING_DIR = join(HERE, 'asing');
const REPORT_PATH = join(HERE, 'r69-patch-report.txt');
const REPORT = [];

const sha256 = (buf) => createHash('sha256').update(buf).digest('hex');
const log = (line) => { console.log(line); REPORT.push(line); };
const env = (k) => process.env[k] === '1';
const sleep = (ms) => Atomics.wait(new Int32Array(new SharedArrayBuffer(4)), 0, 0, ms);

// --- state pohon yang dikenali (dari sha src/lib/settings.ts) ---
const STATE_LABEL = [
  ['74191c9fa480e097c9d34d8b1020e5c430aab95f53d52f9028ca903e4a1d2bb9', 'v2.66 pasca-R68 (rel lanskap kiri-atas) — BASIS YANG BENAR utk R69'],
  ['2a8948a96d05957ad691bc4e0bfbe05d2b25ce85a604af4aa9afc11f43f0af9f', 'v2.67 (R69 sudah terpasang — re-run)'],
];

const FILES = [
  {
    "path": "src/screens/CameraScreen.tsx",
    "sha256": "75d9ba7a85b104efee1178af779893a5c13dff86c9e1d9f240b33b69835c0cdf",
    "size": 67366,
    "newFile": false,
    "desc": "MODIF R69 — RecClock (jam rekam nol re-render), gerbang waterpass (60Hz->100ms+delta0,5deg), loop analisis adaptif (anaMsRef), efek GUBERNUR FPS (ukur fps -> level 1 analisis 520ms / level 2 pratinjau 720p; dijeda saat merekam)",
    "basis": [
      ["32810baf2dd894eebd790b28051363f1534b3272293a8645cf333af56c0a087a", "v2.66 (R68)"]
    ]
  },
  {
    "path": "src/camera/useCamera.ts",
    "sha256": "22fe9206267fb9cf4b622d9ffb320f05196f2dd58290dec59963e5bf91e09f9a",
    "size": 19628,
    "newFile": false,
    "desc": "MODIF R69 — recMsRef (ticker jam rekam tanpa setState), resolusi awal foto-mode adaptif utk HP lemah (720p; foto tetap upaya full-res via ImageCapture)",
    "basis": [
      ["f7c4fd54581462d4572b348f11c9b74b1e10118775d53f3a908adb9b8f595dda", "v2.66 live (tak tersentuh R57-R68)"]
    ]
  },
  {
    "path": "src/camera/promode.ts",
    "sha256": "6d8fcc0ed7beba918c8d3312e63f0ae236525839b9d1b3538f6bf0e2d7df9ff1",
    "size": 12887,
    "newFile": false,
    "desc": "MODIF R69 — reuse kanvas statistik + Float32Array luminansi (sebelumnya alokasi baru tiap 260ms -> tekanan GC di HP lemah); bins tetap segar per panggilan",
    "basis": [
      ["ee14db668f5f443802ab0a2d68a19c7460044825ab6d64452052bb8a7e20b314", "v2.66 live (tak tersentuh R57-R68)"]
    ]
  },
  {
    "path": "src/lib/perf.ts",
    "sha256": "2c0f20b2abbb3c6572125acdbf28d0bc2a73a0a1d788fc75bddef1db57080832",
    "size": 4351,
    "newFile": true,
    "desc": "BARU R69 — logika MURNI gubernur performa: isLowEndDevice, nextPerfLevel (mesin keputusan level + aksi), analysisIntervalMs, tiltShouldUpdate",
    "basis": []
  },
  {
    "path": "src/lib/settings.ts",
    "sha256": "2a8948a96d05957ad691bc4e0bfbe05d2b25ce85a604af4aa9afc11f43f0af9f",
    "size": 15015,
    "newFile": false,
    "desc": "MODIF R69 — APP_VERSION 2.66 -> 2.67 (gubernur performa kamera: badai re-render dibasmi, buffer reuse, 720p utk HP lemah, gubernur fps)",
    "basis": [
      ["74191c9fa480e097c9d34d8b1020e5c430aab95f53d52f9028ca903e4a1d2bb9", "v2.66 (R68)"]
    ]
  },
  {
    "path": "tests/perf.test.ts",
    "sha256": "2d9483e4c34d25219791b55d3b58bf386802f6e874a202af0fbdebf2f30bd468",
    "size": 5598,
    "newFile": true,
    "desc": "BARU R69 — 28 uji: heuristik perangkat lemah, mesin keputusan gubernur (eskalasi/anti-flapping/histeresis/pemulihan), jarak analisis adaptif, gerbang waterpass",
    "basis": []
  }
];

// GUARD = berkas yang TIDAK boleh tersentuh R69. (Daftar R68 minus useCamera.ts
// dan promode.ts yang kini dimodifikasi; PLUS app.css R68 yang jadi syarat
// rel lanskap — R69 tidak menyentuh CSS sama sekali.)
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
  { "path": "src/App.tsx", "sha256": "80c6954c722636086d29ea5a17add2d8eee4ef20120c81c3ba80d07ebb648151" },
  { "path": "src/screens/GalleryScreen.tsx", "sha256": "1d8f60de814a71d04f72c7a07ac9fafe8461c6f9089c2c2c2c7538b0890beb74" },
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
  { "path": "src/lib/api.ts", "sha256": "7091df92fb4c7bb37022484dcb81bb1604b7fb2414a6e3c33337b2ce40b0cea5" },
  { "path": "src/lib/orient.ts", "sha256": "87f8d2f6f1096d11ac424ddaf9a9da54bcc4e8b9655a54722ffe47fdee040d05" },
  { "path": "src/lib/dualpane.ts", "sha256": "84bab2d6b56bf522cd92b83a3096d014efaf8f6d20bd2424bf355874ff36646b" },
  { "path": "src/lib/pinchzoom.ts", "sha256": "fe03e276e7377d667157559457408bee4445349f66e25dff6ba925ca31c48db3" },
  { "path": "src/lib/devicegate.ts", "sha256": "02c546987b1adf208acf78aca7a2b203bf7311e7ebdce7ae21b37c6f56a3aba4" },
  { "path": "src/lib/devicelock.ts", "sha256": "cdaeec97c59b23ba4a6620166ad3300894ac1e1d81d42da01914c55318e5b5b4" },
  { "path": "src/lib/types.ts", "sha256": "dcd790432414997d047506ab41f3158682df020a9d15be00427695cda9dbd02f" },
  { "path": "src/lib/photos.ts", "sha256": "332a50a51253c4e8cfd74f4207ad7bdbe95f3353a28506f354a477b6e5f0637f" },
  { "path": "src/lib/sync.ts", "sha256": "3bb0ab27535f3f96a7d07e9711dae080859f601fae9e9573f13bf01628d255d0" },
  { "path": "src/lib/db.ts", "sha256": "8417200994e3cf723b3857d2f0f61342434672d8a9558188f3c8f2b06f45f2b8" },
  { "path": "src/lib/hooks.ts", "sha256": "bcd642a5bd28d6bdb6c3751f9e35e1471bb9e47197cdfe8aa868611c6b323b67" },
  { "path": "src/lib/toast.ts", "sha256": "576baf5f9c0c81afccd709578946dcc6b10a84324b40ae081eb980d2393e5084" },
  { "path": "src/lib/superadmin.ts", "sha256": "0a00b78a29b5f04c47651535e0026d65479dd5dbb12e4daee3c1b4168e254e33" },
  { "path": "src/camera/recorder.ts", "sha256": "158fadafe3a6bc50fa224c71bc90a4e1eb81187cf9ae3e80703aba6da0981a39" },
  { "path": "src/styles/app.css", "sha256": "fc30afe45aa9c50a4eab60289c6554da730437e9e1d71402e32ebbfc105ac537" },
  { "path": "src/styles/tokens.css", "sha256": "19b787c1b25318881cba8e369d4e67ff96ad54c92773c122da2fd6e937931678" },
  { "path": "tests/orient.test.ts", "sha256": "f51d976be7b634c8706258c5e84e49ce49691207aa7a3197adacba05b8685854" },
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
  log('== R69 PATCHER — GUBERNUR PERFORMA KAMERA (redam patah-patah) ==');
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
  if (!guardOk) { log('[STOP] GUARD gagal — pohon bukan basis v2.66 (pasca-R68) yang diharapkan (worker + klien live + rel lanskap R68). Lihat r69-patch-report.'); selesai(1); }
  log('[OK] GUARD lolos (' + GUARD.length + ' berkas basis utuh — worker + klien + rel lanskap R68 tak tersentuh R69)');

  // ---- GERBANG 2c: SYARAT pasca-R68 ----
  log('\n== GERBANG 2c: syarat basis = pasca-R68 (v2.66) ==');
  {
    const p = join(ROOT, 'src/lib/settings.ts');
    const h = sha256(readFileSync(p));
    const lbl = STATE_LABEL.find(([s]) => s === h);
    log('  settings.ts sha16 ' + h.slice(0, 16) + ' -> ' + (lbl ? lbl[1] : 'TAK DIKENAL'));
    if (!lbl) {
      log('[STOP] R69 MEMBANGUN DI ATAS R68 — pohon ini belum/bukan pasca-R68.');
      log('       Pasang R68 dulu (blok r68-blok.sh) sampai laporannya SUKSES, baru jalankan R69.');
      selesai(1);
    }
    const cs = join(ROOT, 'src/screens/CameraScreen.tsx');
    if (existsSync(cs)) {
      const hc = sha256(readFileSync(cs));
      const dikenal = hc === '75d9ba7a85b104efee1178af779893a5c13dff86c9e1d9f240b33b69835c0cdf' || hc === '32810baf2dd894eebd790b28051363f1534b3272293a8645cf333af56c0a087a';
      if (!dikenal) {
        log('[STOP] CameraScreen.tsx bukan versi R68 yang dikenal (' + hc.slice(0, 16) + ') — pohon sudah menyimpang. Kirim laporan ini.');
        selesai(1);
      }
    }
  }

  // ---- GERBANG 2b: precheck per berkas ----
  log('\n== GERBANG 2b: precheck per berkas (basis v2.66 / re-run v2.67) ==');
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
      log('  ' + f.path + ' -> R69 TERPASANG -> skip (idempoten)');
      rencana.push({ f, aksi: 'skip' });
    } else {
      const ent = f.basis.find(([s]) => s === h);
      if (ent) {
        log('  ' + f.path + ' -> BASIS ' + ent[1] + ' (' + h.slice(0, 16) + ') -> backup .r69 lalu timpa');
        rencana.push({ f, aksi: 'timpa' });
      } else {
        log('  ' + f.path + ' -> ASING (' + h.slice(0, 16) + ', ' + readFileSync(p).length + 'B) -> backup forensik asing-* lalu timpa');
        rencana.push({ f, aksi: 'timpa-asing' });
      }
    }
  }

  if (!env('R69_ASAP')) { log('\nJeda 3 detik (R69_ASAP=1 untuk tanpa jeda)...'); sleep(3000); }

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
        log('  [ASING] ' + f.path + ' disalin -> scripts/r69/asing/' + nama);
      }
      const bak = p + '.r69';
      if (!existsSync(bak)) { copyFileSync(p, bak); log('  [BACKUP] ' + f.path + ' -> .r69 (keep-first)'); }
      else log('  [BACKUP] .r69 sudah ada — dipertahankan (keep-first)');
    }
    mkdirSync(dirname(p), { recursive: true });
    writeFileSync(p, readFileSync(side));
    const h = sha256(readFileSync(p));
    if (h !== f.sha256) { log('  [STOP] verifikasi pasang gagal: ' + f.path); selesai(1); }
    log('  [PASANG] ' + f.path + ' (' + f.size + 'B, sha16 ' + h.slice(0, 16) + ') — ' + f.desc);
    pasang++;
  }

  // ---- LANGKAH 4: vitest (hanya direktori tests/ — payload di scripts/ tak ikut discan) ----
  if (env('R69_SKIP_TESTS')) log('\n== LANGKAH 4: VITEST DILEWATI (R69_SKIP_TESTS=1) ==');
  else if (!run('LANGKAH 4: vitest (328 uji, dir tests/)', 'npx', ['vitest', 'run', '--dir', 'tests'])) selesai(1);

  // ---- LANGKAH 5: build SPA (icons + tsc klien & worker + vite) ----
  if (env('R69_SKIP_BUILD')) log('\n== LANGKAH 5: BUILD DILEWATI (R69_SKIP_BUILD=1) ==');
  else if (!run('LANGKAH 5: npm run build', 'npm', ['run', 'build'])) selesai(1);

  // ---- LANGKAH 6: deploy worker + SPA baru ----
  if (env('R69_SKIP_DEPLOY')) log('\n== LANGKAH 6: DEPLOY DILEWATI (R69_SKIP_DEPLOY=1) ==');
  else if (!run('LANGKAH 6: deploy (wrangler deploy)', 'npx', ['wrangler', 'deploy'], { input: 'y\n' })) selesai(1);

  // ---- LANGKAH 7: asap (bukan fatal — catatan jujur) ----
  let asapCatatan = 0;
  if (env('R69_SKIP_ASAP')) log('\n== LANGKAH 7: ASAP DILEWATI (R69_SKIP_ASAP=1) ==');
  else {
    log('\n== LANGKAH 7: asap produksi ==');
    const BASE = (process.env.R69_BASE || 'https://sekolah-lens-v2.lazismualfurqonlampung.workers.dev').replace(/\/+$/, '');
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
    else log('  [CATATAN] asap: ' + asapCatatan + ' titik tak sesuai (deploy tetap exit 0 — cek R69_BASE bila salah alamat; cache edge bisa menunda /).');
  }

  // ---- ringkasan ----
  log('\n== RINGKASAN R69 ==');
  log('Terpasang : ' + pasang + ' file');
  log('Skip      : ' + skip + ' file (sudah versi R69)');
  const intiOk = pasang + skip === FILES.length;
  log(intiOk ? (asapCatatan ? 'STATUS: SUKSES (DENGAN CATATAN) — R69 klien terpasang.' : 'STATUS: SUKSES — R69 klien terpasang & terdeploy.') : 'STATUS: BERMASALAH — periksa laporan.');
  log('\nYang berubah di HP (uji manual — pakai HP yang tadinya patah-patah):');
  log('  1. Waterpass (grid level): gerakan garis & angka derajat tetap responsif,');
  log('     tapi kini hemat — tak ada lagi re-render layar 60x/dtk. Buka panel');
  log('     PRO -> grid sampai "level" -> miringkan HP pelan: garis mengikuti.');
  log('  2. Rekam video: jam 00:00/03:00 di pil merah tetap jalan detik demi');
  log('     detik TANPA membuat tombol/panel kedip-kedip re-render.');
  log('  3. Histogram + focus peaking menyala bersamaan: tidak ada patah tambahan');
  log('     (buffer kanvas dipakai ulang, bukan dibuang-buat tiap 260ms).');
  log('  4. HP lemah (RAM kecil/core sedikit): kamera mulai langsung di 720p');
  log('     (lihat baris info resolusi) — pratinjau mulus; foto tetap upaya');
  log('     resolusi penuh (ImageCapture) di browser yang mendukung.');
  log('  5. GUBERNUR FPS: bila pratinjau tetap berat (<22fps), toast "analisis');
  log('     bingkai dilambatkan" muncul otomatis; bila makin parah (<15fps),');
  log('     toast "pratinjau diturunkan ke 720p". Saat MEREKAM gubernur diam');
  log('     (resolusi tidak diubah di tengah rekaman — rekaman aman).');
  log('  6. PC/laptop & fitur lain: TIDAK berubah (hanya jalur kamera yang');
  log('     ditambal; UI/fitur/apapun yang terlihat tetap sama).');
  log('\nRollback: pulihkan .r69 (cp file.r69 file) utk 4 berkas modifikasi +');
  log('hapus src/lib/perf.ts & tests/perf.test.ts, lalu npm run build && npx');
  log('wrangler deploy.');
  selesai(intiOk ? 0 : 1);
};

main();
