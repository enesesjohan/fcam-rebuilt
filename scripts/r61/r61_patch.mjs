#!/usr/bin/env node
// ============================================================================
// R61 PATCHER — BATCH 6a: RASA NATIVE + ZOOM GESTURAL MEDIA DI DETAIL
// FITUR (2 permintaan user, analisa & konsep disetujui):
//   (1) PINCH BROWSER DIMATIKAN di level UI/UX — aplikasi terasa native:
//       meta viewport maximum-scale=1 + CSS html/body touch-action pan-x/pan-y
//       (gulir tetap jalan; cubitan & ketuk-dua-kali browser MATI, iOS 13+ patuh)
//       + sabuk pengaman event gesturestart/gesturechange Safari (iOS mode
//       browser) + ctrl/cmd-roda desktop (src/lib/nativefeel.ts, dipasang
//       sekali di main.tsx) + overscroll-behavior contain (matikan efek
//       karet & pull-to-refresh).
//   (2) ZOOM MEDIA DI DETAIL: cubitan 2 jari (pinch), geser 1 jari SAAT zoom,
//       ketuk-dua-kali 1x<->2,5x, roda mouse/trackpad di PC, tombol +/− dan
//       indikator "2,4x" (klik = kembali 1x). Berlaku utk FOTO & VIDEO (video
//       tetap jalan saat di-zoom); audio tidak perlu zoom.
//   ARBITRASI GESTURE (anti-bentrok fitur lama): saat belum zoom (1x) mesin
//       TIDAK menyentuh gesture 1 jari -> usap antar-item (R57) & panah tetap
//       jalan; saat zoom aktif, usap 1 jari = GESER media (pindah item ditahan);
//       ganti item -> otomatis kembali 1x. Quick Look R59 (tahan kartu) tidak
//       tersentuh (ada di kisi, bukan di Detail).
// BERKAS: 9 (5 modify + 4 create; create = pinchzoom.ts + nativefeel.ts +
//   2 berkas test). WORKER: TIDAK ADA perubahan — murni fitur klien.
//   TANPA migrasi D1 (nol risiko 7403).
// Basis : produksi kini = v2.58 (R60). GUARD 51 = GUARD R60 50 utuh
//   − main.tsx (kini dimodif R61) + 2 final-R60 (dualpane + dualpane.test).
// POST  : build akhir HARUS byte-identik dgn build sandbox R61
//         (main-CC3iDX_C.js dkk) sebelum deploy.
// URUTAN: PASANG -> VITEST(219) -> BUILD(+VERIFY) -> DEPLOY -> ASAP (10 titik).
// Env   : R61_SKIP_TESTS=1 · R61_SKIP_BUILD=1 · R61_SKIP_DEPLOY=1 ·
//         R61_SKIP_ASAP=1 · R61_ASAP=1 · R61_BASE=<url>.
// CATATAN R57a: ROOT ROBUST — naik dari lokasi skrip DAN cwd sampai ketemu
//         package.json bernama sekolah-lens-v2, jadi lokasi ekstraksi bebas.
// ============================================================================

import { createHash } from 'node:crypto';
import { spawnSync } from 'node:child_process';
import { existsSync, mkdirSync, readFileSync, readdirSync, copyFileSync, writeFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

const HERE = dirname(fileURLToPath(import.meta.url));

/** ROOT ROBUST (pelajaran R57a): naik maksimal 8 tingkat dari (1) lokasi skrip
 *  lalu (2) cwd, cari package.json bernama sekolah-lens-v2. Tanpa tebakan. */
function findRoot() {
  const seen = new Set();
  for (const start of [HERE, process.cwd()]) {
    let d = start;
    for (let i = 0; i < 8; i++) {
      if (!seen.has(d)) {
        seen.add(d);
        const pj = join(d, 'package.json');
        if (existsSync(pj)) {
          try {
            if (JSON.parse(readFileSync(pj, 'utf8')).name === 'sekolah-lens-v2') {
              return { root: d, via: start === HERE ? 'lokasi skrip (' + HERE + ')' : 'cwd (' + process.cwd() + ')' };
            }
          } catch { /* package.json rusak — lanjut naik */ }
        }
      }
      const up = dirname(d);
      if (up === d) break;
      d = up;
    }
  }
  return { root: null, via: 'tidak ditemukan dari lokasi skrip (' + HERE + ') maupun cwd (' + process.cwd() + ')' };
}
const FOUND = findRoot();
const ROOT = FOUND.root ?? '/';
const PAYLOAD = join(HERE, 'payload');
const ASING_DIR = join(HERE, 'asing');
const REPORT_PATH = join(HERE, 'r61-patch-report.txt');
const REPORT = [];

const sha256 = (buf) => createHash('sha256').update(buf).digest('hex');
const log = (line) => { console.log(line); REPORT.push(line); };
const env = (k) => process.env[k] === '1';
const sleep = (ms) => Atomics.wait(new Int32Array(new SharedArrayBuffer(4)), 0, 0, ms);

const FILES = [
  {
    "path": "src/lib/pinchzoom.ts",
    "type": "create",
    "sha256": "fe03e276e7377d667157559457408bee4445349f66e25dff6ba925ca31c48db3",
    "size": 11656,
    "desc": "BARU — mesin zoom: fungsi murni (zoomAt poros-tetap, clampPan, pinchUpdate 2 jari, doubleTap 1x<->2,5x, settle karet-gelang, wheelFactor) + kelas PinchZoom (pointer events multi-jari, jangkar ulang pinch->pan, disambiguasi tap 260ms)"
  },
  {
    "path": "src/lib/nativefeel.ts",
    "type": "create",
    "sha256": "2c18429a6cd3935f370aea93433d652e89307fc53d1f8ea4320f857cec6cc147",
    "size": 2409,
    "desc": "BARU — blok gesture zoom halaman browser: gesturestart/gesturechange Safari + ctrl/cmd-roda desktop (non-passive, idempoten per dokumen)"
  },
  {
    "path": "src/main.tsx",
    "type": "modify",
    "sha256": "469bede2cea49c3d16abea780bc1932240a8334a7f2555e845aab505579e71c0",
    "size": 1049,
    "desc": "MODIF — pasang installNativeFeel() sekali saat bootstrap (rasa native)",
    "basis": "045406757fc21dc866dfcddb09837748f8212e65b21c89d5945bafa43d5def1d",
    "basisSize": 885
  },
  {
    "path": "index.html",
    "type": "modify",
    "sha256": "034ed75983a4932f37467e31fddf806ab99ec44dfdf840e8406f0f1435b10894",
    "size": 1186,
    "desc": "MODIF — meta viewport + maximum-scale=1, user-scalable=no (lapis 1 matikan pinch browser)",
    "basis": "3d52b31aa8da45dd816792ad1bb1c3a4a9740b469a4c09a6a4c15a4c8bc8b02e",
    "basisSize": 1151
  },
  {
    "path": "src/screens/GalleryScreen.tsx",
    "type": "modify",
    "sha256": "e20be20d4a22eca34e446535355f77804aed840e2342111e119e91b37d3076a3",
    "size": 187234,
    "desc": "MODIF — Detail: media foto/video dibungkus .dzvp/.dzst + mesin PinchZoom (efek pasang per jenis media, hardReset saat ganti item), tombol +/− + indikator zoom, usap antar-item R57 digerbang saat zoom aktif",
    "basis": "778efd22a6830aa9b6db7bc02afabdb7c43012834933c5f47b231192982d6ea4",
    "basisSize": 184715
  },
  {
    "path": "src/lib/settings.ts",
    "type": "modify",
    "sha256": "7abcfd58418945710a27aa68a0f73f24a8aa8f6d7e8a2d5090ed5e54aee4f9b1",
    "size": 12700,
    "desc": "MODIF — APP_VERSION 2.58 -> 2.59",
    "basis": "ff9b091328720bf15a80920642433d64dcdd77edc10b8d9604d76b3d14e9bb9e",
    "basisSize": 12439
  },
  {
    "path": "src/styles/app.css",
    "type": "modify",
    "sha256": "024bf8b6a8d91e0c9819892733b15ecd79d1c43ea592758de9284a356f2d9ecf",
    "size": 76158,
    "desc": "MODIF — blok R61: html/body touch-action pan-x/pan-y + overscroll contain (lapis 2), .dzvp touch-action none (domain mesin zoom), .dzst origin 0 0, tombol .dzctl/.dzb/.dzlab",
    "basis": "09bc3f141626c748efabe5b7a74c54d9b1eb5bd53c56acc48cdbcaf8b5f9ea95",
    "basisSize": 74747
  },
  {
    "path": "tests/pinchzoom.test.ts",
    "type": "create",
    "sha256": "da3bd04b95e5ec2d7fd2eaf19ca23bf83747b5e364640725a1d194e7eea0d8ce",
    "size": 5430,
    "desc": "BARU — 19 uji fungsi murni mesin zoom (poros, klem, karet gelang, pinch 2 jari, pan, double-tap, wheel, settle)"
  },
  {
    "path": "tests/nativefeel.test.ts",
    "type": "create",
    "sha256": "924502bf79d28807c346710711a125d5216a9b6fa865ebcc486dfb1466589982",
    "size": 3467,
    "desc": "BARU — 7 uji pemblokir gesture (pasang non-passive, gesture dicegah, ctrl-roda dicegah & gulir dibiarkan, idempoten, bongkar)"
  }
];

// GUARD 51: berkas produksi R60 yang tak boleh tersentuh R61
// (GUARD R60 50 utuh − main.tsx yang kini dimodif + 2 final-R60: dualpane.ts
//  + dualpane.test.ts).
const GUARD = [
  {
    "path": "worker/src/live.ts",
    "sha256": "3c3420cd50c1386ef9ab41c837d3d8bfcd1c55fca12dbc739ef05cb8e7396593"
  },
  {
    "path": "worker/src/shutter.ts",
    "sha256": "48846bd3cc1c4d847f7a58f29f3cabd999867fa661071f8984ae2169103b9c3d"
  },
  {
    "path": "worker/src/index.ts",
    "sha256": "51db438043fcff607eea8e770f20d7092a25348290ae5bd745aa8e20d774e7ec"
  },
  {
    "path": "worker/migrations/0016_live_signaling.sql",
    "sha256": "40f2f4626da1a4340fa544856ce8f53e2a42fd08fbee47935e6dc79f8dc3c8e0"
  },
  {
    "path": "src/lib/livecast.ts",
    "sha256": "33aefabbcb62b20f09f4a619e41836fb6d867a4f3fa4d61e4a911b78f1d323bc"
  },
  {
    "path": "tests/livecast.test.ts",
    "sha256": "620255007516d058999aaee57044607319f9030c487e45d550922e604ae107d8"
  },
  {
    "path": "tests/compression.test.ts",
    "sha256": "53d61046d77105110c4edc9f588ad0e96b840e97fe2d801766a6867065b1e499"
  },
  {
    "path": "src/lib/livewatch.ts",
    "sha256": "757567c3f855ef3ffe7eb38c6dabc3ab4d23de3e913c9e97c534b0568baa890a"
  },
  {
    "path": "src/screens/ControlRoomScreen.tsx",
    "sha256": "fef7a1ed4beff8351f883d2790d2bac3d33c84d23bb42300514675e106c729c0"
  },
  {
    "path": "tests/livewatch.test.ts",
    "sha256": "cfd6c22487b92eb8ca34d2ad8f3dc116b455ace4c17f660ba89485c70b349ae2"
  },
  {
    "path": "src/App.tsx",
    "sha256": "2beaa0f723e6c5794c6c41d0238b5d8f37138cb8f61f7669144b3295494822af"
  },
  {
    "path": "src/components/Sidebar.tsx",
    "sha256": "94888de0a69c7eb84240ac755ede40aac2c3c17e0bae373315d0a584654bc229"
  },
  {
    "path": "src/components/BottomNav.tsx",
    "sha256": "e1c6fe92ca8848b2313050fb4c216c36c46ec6b66e3c4d3f133ecfd4b498116c"
  },
  {
    "path": "src/screens/SettingsScreen.tsx",
    "sha256": "baa185c69817c16a98c3b63b767b35aacf4c0a35b1ba255c6eb09b38d83ffcaa"
  },
  {
    "path": "src/screens/ReviewScreen.tsx",
    "sha256": "5efdd77ad5447976b780fbca662484fa29f8cbd7c5108b0f6eb449a3d8f9adb0"
  },
  {
    "path": "src/screens/AuthScreen.tsx",
    "sha256": "7569b05fca5f1a62eb5a8b0f9f5667f7c2978ff55acf83d869a566d53305fb76"
  },
  {
    "path": "src/screens/ListsScreen.tsx",
    "sha256": "e8a83974874e015c0dc9a0a61aa5823d3a098d6e9740c3801bee9805a7357b04"
  },
  {
    "path": "src/components/PreCapForm.tsx",
    "sha256": "7c2aad513adf0c9edaaa6cf13e8d5c147fdb426f449f7c46d4defc8440a69488"
  },
  {
    "path": "src/camera/recorder.ts",
    "sha256": "158fadafe3a6bc50fa224c71bc90a4e1eb81187cf9ae3e80703aba6da0981a39"
  },
  {
    "path": "src/camera/promode.ts",
    "sha256": "ee14db668f5f443802ab0a2d68a19c7460044825ab6d64452052bb8a7e20b314"
  },
  {
    "path": "src/camera/useCamera.ts",
    "sha256": "f7c4fd54581462d4572b348f11c9b74b1e10118775d53f3a908adb9b8f595dda"
  },
  {
    "path": "src/components/AudioRecorder.tsx",
    "sha256": "9e8fda8dc6f7001690f7c6a0f2fc23f95af372d50ba3b3481fa91713b9d04f0d"
  },
  {
    "path": "src/lib/photos.ts",
    "sha256": "332a50a51253c4e8cfd74f4207ad7bdbe95f3353a28506f354a477b6e5f0637f"
  },
  {
    "path": "src/lib/sync.ts",
    "sha256": "7d3801dfc0a6836b758680a2e374cf2bf4dae9aea90848d26135035260d5d848"
  },
  {
    "path": "src/lib/db.ts",
    "sha256": "8417200994e3cf723b3857d2f0f61342434672d8a9558188f3c8f2b06f45f2b8"
  },
  {
    "path": "src/lib/toast.ts",
    "sha256": "576baf5f9c0c81afccd709578946dcc6b10a84324b40ae081eb980d2393e5084"
  },
  {
    "path": "src/lib/hooks.ts",
    "sha256": "bcd642a5bd28d6bdb6c3751f9e35e1471bb9e47197cdfe8aa868611c6b323b67"
  },
  {
    "path": "src/styles/tokens.css",
    "sha256": "19b787c1b25318881cba8e369d4e67ff96ad54c92773c122da2fd6e937931678"
  },
  {
    "path": "src/admin/admin.css",
    "sha256": "d031f2a779c14c1555705d520e98ce4c5e3f1699f7a24936814b850244b25274"
  },
  {
    "path": "vite.config.ts",
    "sha256": "ae97389e9dcadc1521efdff7f44526a5fdfd2bab60bc05ffc4163154895812d8"
  },
  {
    "path": "wrangler.jsonc",
    "sha256": "e8a34548e0b6a4072032e838098456849c5cb10ea59163911236928eda719a5f"
  },
  {
    "path": "package.json",
    "sha256": "97e1c84b121509f4aaae224ac7f387c24aca974f608611453236f5e5b7711b88"
  },
  {
    "path": "tsconfig.json",
    "sha256": "07b9024b9cd60ad548f09f461073fb36be1939b6e4dcd8e41481f05267730811"
  },
  {
    "path": "src/lib/waveform.ts",
    "sha256": "3e243d348b88ff97f87fc4d81ada553301da6a3aa5e9892f30b90c3684459daf"
  },
  {
    "path": "tests/waveform.test.ts",
    "sha256": "be20d5cf19d3d8e4d582d6ae4075ec098eb7bd5802df5a6d6a0947b640f9d455"
  },
  {
    "path": "src/components/PhotoEditor.tsx",
    "sha256": "d64d9e05e0e4f070984f76f8df306dd132c2db12866c52f09e4cab6da5f0fe1b"
  },
  {
    "path": "src/components/VideoEditor.tsx",
    "sha256": "4bbd3bb286e29be1768861400c7db76abada797d316fa02eb74e3dccd86180c0"
  },
  {
    "path": "src/screens/CameraScreen.tsx",
    "sha256": "e3c902af24f365458af8f10bd76e0d711eadf00ac4bc52cfe20fc8c26ecf2b3b"
  },
  {
    "path": "src/lib/videoeditor.ts",
    "sha256": "96b6641d32b2379895c7e38f7e4d3cfecd19ad8609f069ec6129bf071416c978"
  },
  {
    "path": "tests/webm2mp4.test.ts",
    "sha256": "697fb483d8bfb248a674d51701f47a9012508264e5014eaddd6f84400acf8a5c"
  },
  {
    "path": "src/lib/quicklook.ts",
    "sha256": "9a0fa1cdf581949f6d16044c9875372b79503f822368b350fab8220abef4aa97"
  },
  {
    "path": "src/lib/folders.ts",
    "sha256": "5bbc96ba7e4025ddba52fe1fb648468632f3bad404476297d2620203d7059654"
  },
  {
    "path": "src/lib/types.ts",
    "sha256": "dcd790432414997d047506ab41f3158682df020a9d15be00427695cda9dbd02f"
  },
  {
    "path": "src/lib/api.ts",
    "sha256": "600f86e44e2220bc8c3e6158dbcb6379a524971991d3275ad2a40da5b7f94824"
  },
  {
    "path": "src/admin/AdminApp.tsx",
    "sha256": "1d1d6acc78884585488f1304a65e611690ba46d533d6fcef46107ab6da4aea32"
  },
  {
    "path": "tests/quicklook.test.ts",
    "sha256": "11ca5ee021340c33b707ee45585a846c49c9a5e687aebc02fb89ae42e79c22b5"
  },
  {
    "path": "tests/foldernote.test.ts",
    "sha256": "21740eebcfd74d25a7eaa7db122724faa07b9272403a1606ffdc1d84051912c3"
  },
  {
    "path": "worker/src/folders.ts",
    "sha256": "4e4df2a623194265c3e645f50cb5e635024e03d6a0b9c1e066b36a1313b320c8"
  },
  {
    "path": "worker/migrations/0017_folder_notes.sql",
    "sha256": "313adeec78d3468f7e02afb36e1b23c7d60214af9f5cb4239f6513f1b05a36c2"
  },
  {
    "path": "src/lib/dualpane.ts",
    "sha256": "84bab2d6b56bf522cd92b83a3096d014efaf8f6d20bd2424bf355874ff36646b"
  },
  {
    "path": "tests/dualpane.test.ts",
    "sha256": "b146c5928f3b10e052e6add25b41cb9b60b75d4d89eead30f4ecb1e471bc903a"
  }
];

// Bundel R61 (pasca-pasang) — build akhir HARUS menghasilkan ini byte-exact.
const POST_DIST = {
  "main-CC3iDX_C.js": "852499b2bb033707aea6bf7e5949a62145891eab751802f61aeac431244377cb",
  "app-Behs0sVR.css": "ca6bae9bef4834b12d8870719200fade834f940d584aede25d6767520b5acd2b",
  "app-CT5-J7mL.js": "0985a084a09d1911fdf1eee239a4b262105cbb385270b8009aab3159b0a808b4",
  "admin-BLIwpIT3.js": "4ad9d9d6f9dfcdf1ef59d889a112db16092622d1ffee7a6f5fca880e426dec37",
  "admin-C9aB4Zwa.css": "96cfd1ddd770a38c131cc474a65c03b9eb3993b10c38ad768e3a36dd969346ac"
};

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

const cekDist = (tag, EXPECT) => {
  let ok = true;
  for (const [nama, hash] of Object.entries(EXPECT)) {
    const p = join(ROOT, 'dist', 'assets', nama);
    if (!existsSync(p)) { log('  [BEDA] ' + nama + ' tidak ada di dist/assets'); ok = false; continue; }
    const h = sha256(readFileSync(p));
    if (h !== hash) { log('  [BEDA] ' + nama + ' (' + h.slice(0, 16) + ' != ' + hash.slice(0, 16) + ')'); ok = false; }
  }
  return ok;
};

const daftarDist = () => {
  try {
    const A = join(ROOT, 'dist', 'assets');
    return readdirSync(A).filter((f) => /^(main|app|admin)-[\w-]+\.(js|css)$/.test(f)).sort();
  } catch { return []; }
};

const selesai = (kode) => {
  REPORT.push('\nSelesai: ' + new Date().toISOString() + ' (exit ' + kode + ')');
  try { writeFileSync(REPORT_PATH, REPORT.join('\n') + '\n'); } catch { /* best effort */ }
  process.exit(kode);
};

const main = async () => {
  log('== R61 PATCHER — batch 6a: rasa native + zoom gestural media di Detail ==');
  log('Root: ' + ROOT + (FOUND.root ? ' (deteksi ROBUST via ' + FOUND.via + ')' : ''));

  // ---- GERBANG 0: sanitas root ----
  log('\n== GERBANG 0: sanitas root ==');
  if (!FOUND.root) {
    log('[STOP] pohon sekolah-lens-v2 tidak ditemukan — ' + FOUND.via + '.');
    log('  Ekstrak r61-payload.tgz DI DALAM pohon: mkdir -p scripts/r61 && tar -xzf r61-payload.tgz -C scripts/r61');
    log('  lalu jalankan: node scripts/r61/r61_patch.mjs');
    selesai(1);
  }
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
  if (!guardOk) { log('[STOP] GUARD gagal — pohon bukan basis v2.58 (R60) yang diharapkan. Pasang/jalankan R60 dulu bila belum.'); selesai(1); }
  log('[OK] GUARD lolos (' + GUARD.length + ' berkas basis utuh)');

  // ---- GERBANG 2b: precheck tiga-keadaan ----
  log('\n== GERBANG 2b: precheck tiga-keadaan ==');
  const rencana = [];
  let sudahR61 = 0, belum = 0;
  for (const f of FILES) {
    const p = join(ROOT, f.path);
    if (!existsSync(p)) {
      if (f.type === 'create') { log('  ' + f.path + ' -> belum ada (create) -> pasang'); rencana.push({ f, aksi: 'pasang' }); belum++; }
      else { log('  ' + f.path + ' -> HILANG -> pasang (WARNING: basis absen — R60 harusnya terpasang)'); rencana.push({ f, aksi: 'pasang' }); belum++; }
      continue;
    }
    const h = sha256(readFileSync(p));
    if (h === f.sha256) {
      log('  ' + f.path + ' -> R61 TERPASANG -> skip (idempoten)');
      rencana.push({ f, aksi: 'skip' }); sudahR61++;
    } else if (f.type === 'modify' && h === f.basis) {
      log('  ' + f.path + ' -> BASIS R60 (' + h.slice(0, 16) + ') -> backup .r61 lalu timpa');
      rencana.push({ f, aksi: 'timpa' }); belum++;
    } else if (f.type === 'modify') {
      log('  ' + f.path + ' -> ASING (' + h.slice(0, 16) + ', ' + readFileSync(p).length + 'B) -> backup forensik asing-* lalu timpa');
      rencana.push({ f, aksi: 'timpa-asing' }); belum++;
    } else {
      log('  ' + f.path + ' -> ASING (' + h.slice(0, 16) + ') -> STOP JUJUR (create tidak menimpa isi tak dikenal)');
      selesai(1);
    }
  }
  if (sudahR61 > 0 && sudahR61 < FILES.length) {
    log('[STOP] keadaan SETENGAH TERPASANG (' + sudahR61 + '/' + FILES.length + ' versi R61) — pulihkan dulu (lihat .r61) lalu jalankan ulang.');
    selesai(1);
  }

  if (!env('R61_ASAP')) { log('\nJeda 3 detik (R61_ASAP=1 untuk tanpa jeda)...'); sleep(3000); }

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
        log('  [ASING] ' + f.path + ' disalin -> scripts/r61/asing/' + nama);
      }
      const bak = p + '.r61';
      if (!existsSync(bak)) { copyFileSync(p, bak); log('  [BACKUP] ' + f.path + ' -> .r61 (keep-first)'); }
      else log('  [BACKUP] .r61 sudah ada — dipertahankan (keep-first)');
    }
    mkdirSync(dirname(p), { recursive: true });
    writeFileSync(p, readFileSync(side));
    const h = sha256(readFileSync(p));
    if (h !== f.sha256) { log('  [STOP] verifikasi pasang gagal: ' + f.path); selesai(1); }
    log('  [PASANG] ' + f.path + ' (' + f.size + 'B, sha16 ' + h.slice(0, 16) + ') — ' + f.desc);
    pasang++;
  }

  // ---- LANGKAH 4: vitest ----
  if (env('R61_SKIP_TESTS')) log('\n== LANGKAH 4: VITEST DILEWATI (R61_SKIP_TESTS=1) ==');
  else if (!run('LANGKAH 4: vitest (219 uji, dir tests/)', 'npx', ['vitest', 'run', '--dir', 'tests'])) selesai(1);

  // ---- LANGKAH 5: build + VERIFIKASI bundel ----
  if (env('R61_SKIP_BUILD')) log('\n== LANGKAH 5: BUILD DILEWATI (R61_SKIP_BUILD=1) ==');
  else {
    if (!run('LANGKAH 5: npm run build', 'npm', ['run', 'build'])) selesai(1);
    log('\n== LANGKAH 5b: verifikasi bundel (byte-identik dgn build sandbox R61) ==');
    if (!cekDist('pasca-pasang', POST_DIST)) {
      log('[STOP] bundel pasca-build TIDAK sama dgn referensi R61 (main-CC3iDX_C.js dkk).');
      log('  Ada perbedaan semantik di luar payload (berkas lain berubah?). TIDAK lanjut deploy.');
      log('  dist/assets kini: ' + daftarDist().join(', '));
      selesai(1);
    }
    log('[OK] bundel pasca-build byte-identik dgn referensi R61 — deterministik terbukti.');
  }

  // ---- LANGKAH 6: deploy worker + SPA baru ----
  // (R61 murni klien — TANPA migrasi D1, langsung deploy.)
  if (env('R61_SKIP_DEPLOY')) log('\n== LANGKAH 6: DEPLOY DILEWATI (R61_SKIP_DEPLOY=1) ==');
  else if (!run('LANGKAH 6: deploy (wrangler deploy)', 'npx', ['wrangler', 'deploy'], { input: 'y\n' })) selesai(1);

  // ---- LANGKAH 7: asap (bukan fatal — catatan jujur) ----
  let asapCatatan = 0;
  if (env('R61_SKIP_ASAP')) log('\n== LANGKAH 7: ASAP DILEWATI (R61_SKIP_ASAP=1) ==');
  else {
    log('\n== LANGKAH 7: asap produksi ==');
    const BASE = (process.env.R61_BASE || 'https://sekolah-lens-v2.lazismualfurqonlampung.workers.dev').replace(/\/+$/, '');
    log('Base: ' + BASE);
    const cek = async (nama, path, okFn, init) => {
      try {
        const res = await fetch(BASE + path, { ...init, signal: AbortSignal.timeout(20_000) });
        if (okFn(res.status)) log('  [OK] ' + nama + ' (status ' + res.status + ')');
        else { log('  [CATATAN] ' + nama + ' tak sesuai (status ' + res.status + ')'); asapCatatan++; }
      } catch (e) { log('  [CATATAN] ' + nama + ' gagal diakses: ' + e.message); asapCatatan++; }
    };
    const cekIsi = async (nama, path, jarum) => {
      try {
        const res = await fetch(BASE + path, { signal: AbortSignal.timeout(20_000) });
        const t = await res.text();
        if (res.status === 200 && t.includes(jarum)) log('  [OK] ' + nama);
        else { log('  [CATATAN] ' + nama + ' (status ' + res.status + ', jarum ' + (t.includes(jarum) ? 'ada' : 'TIDAK ada') + ')'); asapCatatan++; }
      } catch (e) { log('  [CATATAN] ' + nama + ' gagal: ' + e.message); asapCatatan++; }
    };
    await cekIsi('GET / memuat meta maximum-scale=1 (fitur 1: pinch browser mati)', '/', 'maximum-scale=1');
    let bundle = '', cssBundle = '';
    try {
      const html = readFileSync(join(ROOT, 'dist', 'index.html'), 'utf8');
      bundle = (html.match(/assets\/main-[\w-]+\.js/) || [])[0] || '';
      cssBundle = (html.match(/assets\/app-[\w-]+\.css/) || [])[0] || '';
    } catch { /* dist tak terbaca */ }
    if (bundle) {
      await cek('GET /' + bundle + ' (bundel baru)', '/' + bundle, (s) => s === 200);
      await cekIsi('bundel baru memuat versi 2.59', '/' + bundle, '2.59');
    } else { log('  [CATATAN] nama bundel tak terbaca dari dist/index.html'); asapCatatan++; }
    if (cssBundle) await cekIsi('CSS baru memuat pan-x pan-y (touch-action global)', '/' + cssBundle, 'pan-x pan-y');
    else { log('  [CATATAN] nama bundel CSS tak terbaca'); asapCatatan++; }
    await cek('GET /api/system/status', '/api/system/status', (s) => s === 200);
    await cek('GET /api/folders tanpa sesi (401) — regresi R22+R59', '/api/folders', (s) => s === 401);
    await cek('POST /api/uploads/reserve tanpa sesi (401/403)', '/api/uploads/reserve', (s) => s === 401 || s === 403, { method: 'POST', headers: { origin: BASE, 'content-type': 'application/json' }, body: '{}' });
    await cek('GET /api/live/signal tanpa sesi (401) — regresi R53', '/api/live/signal?role=pc', (s) => s === 401);
    await cek('GET /api/live/snapshot tanpa sesi (401) — regresi R55', '/api/live/snapshot', (s) => s === 401);
    if (asapCatatan === 0) log('[OK] asap 10 titik lolos');
    else log('[CATATAN] asap: ' + asapCatatan + ' titik tak sesuai (deploy tetap exit 0 — cek R61_BASE bila salah alamat; cache edge bisa menunda /).');
  }

  // ---- ringkasan ----
  log('\n== RINGKASAN R61 ==');
  log('Terpasang : ' + pasang + ' file');
  log('Skip      : ' + skip + ' file (sudah versi R61)');
  log('Migrasi   : TIDAK ADA (R61 murni klien — nol perubahan skema/server)');
  const intiOk = pasang + skip === FILES.length;
  log(intiOk ? 'STATUS: ' + (asapCatatan ? 'SUKSES (DENGAN CATATAN) — rasa native + zoom gestural terpasang.' : 'SUKSES — rasa native + zoom gestural terpasang & terdeploy.') : 'STATUS: BERMASALAH — periksa laporan.');
  log('\nUji manual R61 (HP sentuh + PC):');
  log('  1. FITUR 1 (rasa native): di aplikasi (tab browser ANDA), cubit layar');
  log('     dengan 2 jari di BERBAGAI halaman (galeri, kamera, pengaturan) ->');
  log('     halaman TIDAK boleh ikut membesar. Ketuk-dua-kali cepat -> tidak');
  log('     boleh zoom. Gulir atas-bawah tetap normal. (Di PWA terpasang ini');
  log('     memang sudah default; yang diuji = mode tab browser.)');
  log('  2. FITUR 2 (zoom media): buka Detail sebuah FOTO -> cubit 2 jari di');
  log('     foto -> membesar mengikuti titik cubitan; geser 1 jari saat zoom ->');
  log('     foto bergeser (bukan pindah item); ketuk-dua-kali -> toggle 1x <->');
  log('     2,5x; lepas di bawah 1x -> kembali 1x. Indikator "2,4x" pojok kanan-');
  log('     atas; klik angka = reset; tombol +/− juga bisa.');
  log('  3. VIDEO: buka Detail video -> cubit -> video membesar DAN TETAP JALAN;');
  log('     kontrol pemutar tetap bisa diketuk. Tombol +/− bekerja juga.');
  log('  4. ARBITRASI: saat BELUM zoom, usap kiri/kanan di media tetap PINDAH');
  log('     ITEM (R57) dan panah ‹ › tetap jalan; pindah item -> zoom otomatis');
  log('     kembali 1x. Tekan-tahan kartu di kisi (Quick Look R59) tetap normal.');
  log('  5. PC: roda mouse di atas foto/video Detail = zoom (ctrl tidak perlu);');
  log('     ctrl+roda di LUAR area media TIDAK zoom halaman (fitur 1).');
  log('  6. AUDIO: tidak ada tombol zoom (memutar suara) — memang disengaja.');
  log('  7. Regresi: dual pane R60 (klik kartu lain di kiri = panel berganti),');
  log('     editor foto/video, catatan folder, WebM->MP4, Ruang Kendali, admin');
  log('     memuat versi 2.59.');
  selesai(intiOk ? 0 : 1);
};

let pasang = 0, skip = 0;
main();
