#!/usr/bin/env node
// ============================================================================
// R62 PATCHER — BATCH 6b: KEYBOARD DALAM APLIKASI (FITUR 5/5)
// FITUR (permintaan user, analisa & konsep disetujui):
//   Keyboard bawaan Android menyusutkan viewport saat muncul -> seluruh UI
//   bergeser/loncat saat mengetik. Solusi: semua kolom isian diberi
//   inputmode="none" (keyboard OS tidak muncul) + papan tombol sendiri yang
//   MELAYANG DI ATAS layar (position:fixed, z 90) -> viewport NOL perubahan;
//   UI diam sempurna selama mengetik — rasa aplikasi terpasang.
// LINGKUP & KEPUTUSAN:
//   - Hanya perangkat sentuh (pointer: coarse = HP/tablet). PC/laptop tetap
//     keyboard fisik — nol perubahan di desktop (ketikan bluetooth di HP
//     tetap jalan; inputmode=none tak memblokir keyboard perangkat keras).
//   - Dua papan: TEKS (QWERTY + 123 angka + #+= simbol dasar + shift
//     sekali/kunci-kaps ⇪) dan PIN (papan angka besar utk kolom PIN/kuota;
//     huruf tak bisa masuk). Kode workspace (autoCapitalize characters)
//     langsai mulai terkunci huruf besar.
//   - Pemasangan TERPUSAT di main.tsx (installKbd) — NOL sentuhan layar:
//     sapuan DOM + MutationObserver menandai semua input/textarea; fokus
//     masuk -> papan muncul; fokus pindah/keluar -> papan sembunyi; kolom
//     di balik papan otomatis digulir ke tengah.
//   - Nilai tetap di elemen asli: tiap ketukan menulis lewat setter ASLI
//     prototype .value + event 'input' -> React onChange tetap menyala;
//     caret diletakkan di posisi sisip; maxLength dihormati.
//   - ↵ = Enter (dialog OK / tambah anak / buat proyek tetap jalan; textarea
//     = baris baru); "Selesai" = tutup papan + lepas fokus; ⌫ ditahan =
//     hapus berulang; getar halus 8ms tiap ketukan (bila didukung).
//   - Admin (admin.html) TIDAK dipasangi — sengaja (PC-first); bisa ditambah
//     kelak bila diminta.
// ARBITRASI FITUR LAMA: tombol papan memakai preventDefault pointerdown +
//   touch-action:manipulation -> tidak mencuri fokus kolom & tak bentrok
//   dengan larangan pinch halaman R61 (pan-x/pan-y global tetap utuh).
// BERKAS: 5 (3 modify + 2 create; create = src/lib/kbd.ts + tests/kbd.test.ts).
//   WORKER: TIDAK ADA perubahan — murni fitur klien. TANPA migrasi D1
//   (nol risiko 7403).
// Basis : produksi kini = v2.59 (R61). GUARD 58? tidak — GUARD 57 = GUARD R61
//   51 utuh (tak satu pun tersentuh R62) + 6 final-R61 (pinchzoom.ts +
//   nativefeel.ts + 2 berkas test + index.html + GalleryScreen.tsx).
// POST  : build akhir HARUS byte-identik dgn build sandbox R62
//   (main-CXoTe78Y.js dkk) sebelum deploy. Catatan menarik: chunk app-*.js
//   BYTE-IDENTIK dgn R61 (0985a084 — keyboard masuk chunk main, chunk lazy
//   tak tersentuh) dan admin-*.css juga identik (96cfd1dd); admin-*.js
//   berubah HANYA karena string APP_VERSION 2.59 -> 2.60.
// URUTAN: PASANG -> VITEST(246) -> BUILD(+VERIFY) -> DEPLOY -> ASAP (10 titik).
// Env   : R62_SKIP_TESTS=1 · R62_SKIP_BUILD=1 · R62_SKIP_DEPLOY=1 ·
//         R62_SKIP_ASAP=1 · R62_ASAP=1 · R62_BASE=<url>.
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
const REPORT_PATH = join(HERE, 'r62-patch-report.txt');
const REPORT = [];

const sha256 = (buf) => createHash('sha256').update(buf).digest('hex');
const log = (line) => { console.log(line); REPORT.push(line); };
const env = (k) => process.env[k] === '1';
const sleep = (ms) => Atomics.wait(new Int32Array(new SharedArrayBuffer(4)), 0, 0, ms);

const FILES = [
  {
    "path": "src/lib/kbd.ts",
    "type": "create",
    "sha256": "c047541abb7c3591d6c2b52d0bf012718a08ae5a793a3090f64eafecb14a7db2",
    "size": 18761,
    "desc": "BARU — keyboard dalam aplikasi: fungsi murni (papan QWERTY/123/#+= + papan PIN, sisip/hapus di caret, maxLength, saringan [0-9.], shift sekali/kunci) + installKbd terpusat (sapuan DOM + MutationObserver -> inputmode=none; fokus masuk/keluar; setter asli prototype + event input agar React onChange tetap jalan; ⌫ tahan berulang; gulir kolom ke tengah bila tertutup)"
  },
  {
    "path": "tests/kbd.test.ts",
    "type": "create",
    "sha256": "3e37dfd161b2633116fa09288b2e405e23c27b358c36ddec5a1b260779245777",
    "size": 13977,
    "desc": "BARU — 27 uji: mesin murni (jenis kolom, sisip/hapus, shift, layout, pin) + pasang/fokus pada dokumen palsu (inputmode=none, papan muncul/sembunyi, PIN 5 baris, kunci besar, readOnly tak dibuka papan, idempoten, bongkar)"
  },
  {
    "path": "src/main.tsx",
    "type": "modify",
    "sha256": "ca7703dc03e0bce88380fdfadb4c81f0685c31d758e64d8498d86f4f04563136",
    "size": 1268,
    "desc": "MODIF — pasang installKbd() saat bootstrap (setelah installNativeFeel R61)",
    "basis": "469bede2cea49c3d16abea780bc1932240a8334a7f2555e845aab505579e71c0",
    "basisSize": 1049
  },
  {
    "path": "src/lib/settings.ts",
    "type": "modify",
    "sha256": "cd27f7d83fc7606774f6df5238983694ba786a5bdfb91fd28bb8c660b29b826e",
    "size": 12951,
    "desc": "MODIF — APP_VERSION 2.59 -> 2.60",
    "basis": "7abcfd58418945710a27aa68a0f73f24a8aa8f6d7e8a2d5090ed5e54aee4f9b1",
    "basisSize": 12700
  },
  {
    "path": "src/styles/app.css",
    "type": "modify",
    "sha256": "2ec770ee5e5c151fbd0be97b2c716b57949d76ab00e22a307b32dbdfc7cbdfb7",
    "size": 78383,
    "desc": "MODIF — blok R62: .kbd overlay fixed z-90 (di atas modal 50 & Quick Look 80), .kbdr baris, .kbdk tombol (46px; :active aksen), .mod/.space/.go/.done varian, .pinr baris angka besar, animasi kbdIn, safe-area bawah",
    "basis": "024bf8b6a8d91e0c9819892733b15ecd79d1c43ea592758de9284a356f2d9ecf",
    "basisSize": 76158
  }
];

// GUARD 57: berkas produksi R61 yang tak boleh tersentuh R62
// (GUARD R61 51 utuh — tak satu pun dimodif R62 — + 6 final-R61:
//  pinchzoom.ts + nativefeel.ts + 2 test + index.html + GalleryScreen.tsx).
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
  },
  {
    "path": "src/lib/pinchzoom.ts",
    "sha256": "fe03e276e7377d667157559457408bee4445349f66e25dff6ba925ca31c48db3"
  },
  {
    "path": "src/lib/nativefeel.ts",
    "sha256": "2c18429a6cd3935f370aea93433d652e89307fc53d1f8ea4320f857cec6cc147"
  },
  {
    "path": "tests/pinchzoom.test.ts",
    "sha256": "da3bd04b95e5ec2d7fd2eaf19ca23bf83747b5e364640725a1d194e7eea0d8ce"
  },
  {
    "path": "tests/nativefeel.test.ts",
    "sha256": "924502bf79d28807c346710711a125d5216a9b6fa865ebcc486dfb1466589982"
  },
  {
    "path": "index.html",
    "sha256": "034ed75983a4932f37467e31fddf806ab99ec44dfdf840e8406f0f1435b10894"
  },
  {
    "path": "src/screens/GalleryScreen.tsx",
    "sha256": "e20be20d4a22eca34e446535355f77804aed840e2342111e119e91b37d3076a3"
  }
];

// Bundel R62 (pasca-pasang) — build akhir HARUS menghasilkan ini byte-exact.
const POST_DIST = {
  "main-CXoTe78Y.js": "c8ad46b62d48caafea7de48d8d65df0bdf1359308a99169145c357ddd9e31111",
  "app-DgIbfcP_.css": "68445e33112e3a9cd3194bfb2f2789b23c195efc7e5a1684ee3396ca7f6dd792",
  "app-kXFazE4i.js": "0985a084a09d1911fdf1eee239a4b262105cbb385270b8009aab3159b0a808b4",
  "admin-CAAtw_Yv.js": "841a726504725b6f8d5848ac5a51ea6dee579edc115c7b5cd297deae6d34f2ca",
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
  log('== R62 PATCHER — batch 6b: keyboard dalam aplikasi (viewport tak bergeser) ==');
  log('Root: ' + ROOT + (FOUND.root ? ' (deteksi ROBUST via ' + FOUND.via + ')' : ''));

  // ---- GERBANG 0: sanitas root ----
  log('\n== GERBANG 0: sanitas root ==');
  if (!FOUND.root) {
    log('[STOP] pohon sekolah-lens-v2 tidak ditemukan — ' + FOUND.via + '.');
    log('  Ekstrak r62-payload.tgz DI DALAM pohon: mkdir -p scripts/r62 && tar -xzf r62-payload.tgz -C scripts/r62');
    log('  lalu jalankan: node scripts/r62/r62_patch.mjs');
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
  if (!guardOk) { log('[STOP] GUARD gagal — pohon bukan basis v2.59 (R61) yang diharapkan. Pasang/jalankan R61 dulu bila belum.'); selesai(1); }
  log('[OK] GUARD lolos (' + GUARD.length + ' berkas basis utuh)');

  // ---- GERBANG 2b: precheck tiga-keadaan ----
  log('\n== GERBANG 2b: precheck tiga-keadaan ==');
  const rencana = [];
  let sudahR62 = 0, belum = 0;
  for (const f of FILES) {
    const p = join(ROOT, f.path);
    if (!existsSync(p)) {
      if (f.type === 'create') { log('  ' + f.path + ' -> belum ada (create) -> pasang'); rencana.push({ f, aksi: 'pasang' }); belum++; }
      else { log('  ' + f.path + ' -> HILANG -> pasang (WARNING: basis absen — R61 harusnya terpasang)'); rencana.push({ f, aksi: 'pasang' }); belum++; }
      continue;
    }
    const h = sha256(readFileSync(p));
    if (h === f.sha256) {
      log('  ' + f.path + ' -> R62 TERPASANG -> skip (idempoten)');
      rencana.push({ f, aksi: 'skip' }); sudahR62++;
    } else if (f.type === 'modify' && h === f.basis) {
      log('  ' + f.path + ' -> BASIS R61 (' + h.slice(0, 16) + ') -> backup .r62 lalu timpa');
      rencana.push({ f, aksi: 'timpa' }); belum++;
    } else if (f.type === 'modify') {
      log('  ' + f.path + ' -> ASING (' + h.slice(0, 16) + ', ' + readFileSync(p).length + 'B) -> backup forensik asing-* lalu timpa');
      rencana.push({ f, aksi: 'timpa-asing' }); belum++;
    } else {
      log('  ' + f.path + ' -> ASING (' + h.slice(0, 16) + ') -> STOP JUJUR (create tidak menimpa isi tak dikenal)');
      selesai(1);
    }
  }
  if (sudahR62 > 0 && sudahR62 < FILES.length) {
    log('[STOP] keadaan SETENGAH TERPASANG (' + sudahR62 + '/' + FILES.length + ' versi R62) — pulihkan dulu (lihat .r62) lalu jalankan ulang.');
    selesai(1);
  }

  if (!env('R62_ASAP')) { log('\nJeda 3 detik (R62_ASAP=1 untuk tanpa jeda)...'); sleep(3000); }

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
        log('  [ASING] ' + f.path + ' disalin -> scripts/r62/asing/' + nama);
      }
      const bak = p + '.r62';
      if (!existsSync(bak)) { copyFileSync(p, bak); log('  [BACKUP] ' + f.path + ' -> .r62 (keep-first)'); }
      else log('  [BACKUP] .r62 sudah ada — dipertahankan (keep-first)');
    }
    mkdirSync(dirname(p), { recursive: true });
    writeFileSync(p, readFileSync(side));
    const h = sha256(readFileSync(p));
    if (h !== f.sha256) { log('  [STOP] verifikasi pasang gagal: ' + f.path); selesai(1); }
    log('  [PASANG] ' + f.path + ' (' + f.size + 'B, sha16 ' + h.slice(0, 16) + ') — ' + f.desc);
    pasang++;
  }

  // ---- LANGKAH 4: vitest ----
  if (env('R62_SKIP_TESTS')) log('\n== LANGKAH 4: VITEST DILEWATI (R62_SKIP_TESTS=1) ==');
  else if (!run('LANGKAH 4: vitest (246 uji, dir tests/)', 'npx', ['vitest', 'run', '--dir', 'tests'])) selesai(1);

  // ---- LANGKAH 5: build + VERIFIKASI bundel ----
  if (env('R62_SKIP_BUILD')) log('\n== LANGKAH 5: BUILD DILEWATI (R62_SKIP_BUILD=1) ==');
  else {
    if (!run('LANGKAH 5: npm run build', 'npm', ['run', 'build'])) selesai(1);
    log('\n== LANGKAH 5b: verifikasi bundel (byte-identik dgn build sandbox R62) ==');
    if (!cekDist('pasca-pasang', POST_DIST)) {
      log('[STOP] bundel pasca-build TIDAK sama dgn referensi R62 (main-CXoTe78Y.js dkk).');
      log('  Ada perbedaan semantik di luar payload (berkas lain berubah?). TIDAK lanjut deploy.');
      log('  dist/assets kini: ' + daftarDist().join(', '));
      selesai(1);
    }
    log('[OK] bundel pasca-build byte-identik dgn referensi R62 — deterministik terbukti.');
  }

  // ---- LANGKAH 6: deploy worker + SPA baru ----
  // (R62 murni klien — TANPA migrasi D1, langsung deploy.)
  if (env('R62_SKIP_DEPLOY')) log('\n== LANGKAH 6: DEPLOY DILEWATI (R62_SKIP_DEPLOY=1) ==');
  else if (!run('LANGKAH 6: deploy (wrangler deploy)', 'npx', ['wrangler', 'deploy'], { input: 'y\n' })) selesai(1);

  // ---- LANGKAH 7: asap (bukan fatal — catatan jujur) ----
  let asapCatatan = 0;
  if (env('R62_SKIP_ASAP')) log('\n== LANGKAH 7: ASAP DILEWATI (R62_SKIP_ASAP=1) ==');
  else {
    log('\n== LANGKAH 7: asap produksi ==');
    const BASE = (process.env.R62_BASE || 'https://sekolah-lens-v2.lazismualfurqonlampung.workers.dev').replace(/\/+$/, '');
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
    await cekIsi('GET / memuat meta maximum-scale=1 (regresi R61: pinch browser mati)', '/', 'maximum-scale=1');
    let bundle = '', cssBundle = '';
    try {
      const html = readFileSync(join(ROOT, 'dist', 'index.html'), 'utf8');
      bundle = (html.match(/assets\/main-[\w-]+\.js/) || [])[0] || '';
      cssBundle = (html.match(/assets\/app-[\w-]+\.css/) || [])[0] || '';
    } catch { /* dist tak terbaca */ }
    if (bundle) {
      await cek('GET /' + bundle + ' (bundel baru)', '/' + bundle, (s) => s === 200);
      await cekIsi('bundel baru memuat versi 2.60', '/' + bundle, '2.60');
      await cekIsi('bundel baru memuat gerbang keyboard sentuh (pointer: coarse)', '/' + bundle, 'pointer: coarse');
    } else { log('  [CATATAN] nama bundel tak terbaca dari dist/index.html'); asapCatatan++; }
    if (cssBundle) await cekIsi('CSS baru memuat gaya keyboard (.kbdk)', '/' + cssBundle, 'kbdk');
    else { log('  [CATATAN] nama bundel CSS tak terbaca'); asapCatatan++; }
    await cek('GET /api/system/status', '/api/system/status', (s) => s === 200);
    await cek('GET /api/folders tanpa sesi (401) — regresi R22+R59', '/api/folders', (s) => s === 401);
    await cek('POST /api/uploads/reserve tanpa sesi (401/403)', '/api/uploads/reserve', (s) => s === 401 || s === 403, { method: 'POST', headers: { origin: BASE, 'content-type': 'application/json' }, body: '{}' });
    await cek('GET /api/live/signal tanpa sesi (401) — regresi R53', '/api/live/signal?role=pc', (s) => s === 401);
    await cek('GET /api/live/snapshot tanpa sesi (401) — regresi R55', '/api/live/snapshot', (s) => s === 401);
    if (asapCatatan === 0) log('[OK] asap 10 titik lolos');
    else log('[CATATAN] asap: ' + asapCatatan + ' titik tak sesuai (deploy tetap exit 0 — cek R62_BASE bila salah alamat; cache edge bisa menunda /).');
  }

  // ---- ringkasan ----
  log('\n== RINGKASAN R62 ==');
  log('Terpasang : ' + pasang + ' file');
  log('Skip      : ' + skip + ' file (sudah versi R62)');
  log('Migrasi   : TIDAK ADA (R62 murni klien — nol perubahan skema/server)');
  const intiOk = pasang + skip === FILES.length;
  log(intiOk ? 'STATUS: ' + (asapCatatan ? 'SUKSES (DENGAN CATATAN) — keyboard dalam aplikasi terpasang.' : 'SUKSES — keyboard dalam aplikasi terpasang & terdeploy.') : 'STATUS: BERMASALAH — periksa laporan.');
  log('\nUji manual R62 (HP Android + PC):');
  log('  1. INTI (viewport stabil): buka kolom teks apa pun (Pengaturan >');
  log('     nama perangkat, cari di galeri, dialog nama folder) -> yang muncul');
  log('     keyboard APLIKASI dari bawah; keyboard Android TIDAK muncul dan');
  log('     LAYAR TIDAK MENYUSUT/BERGESER sama sekali selama mengetik.');
  log('  2. PAPAN TEKS: ketik QWERTY; tombol ⇧ = 1 huruf besar lalu balik;');
  log('     tanda ⇪ (kunci) = semua besar; 123 / #+= / ABC ganti halaman;');
  log('     spasi; ⌫ sekali = hapus 1, TAHAN = hapus cepat.');
  log('  3. KODE WORKSPACE (login): papan langsung HURUF BESAR terkunci.');
  log('  4. PAPAN PIN (login PIN, PIN baru, PIN album, kuota): papan ANGKA');
  log('     besar; huruf tak bisa masuk; ↵ = Enter (login langsung jalan);');
  log('     Selesai = tutup papan.');
  log('  5. ↵ di kolom teks: dialog OK / tambah anak (Daftar) / buat proyek');
  log('     tetap JALAN; textarea (impor daftar, catatan folder, teks OCR)');
  log('     ↵ = baris baru.');
  log('  6. PINDAH KOLOM: papan tetap terbuka; kolom yang tertutup papan');
  log('     otomatis DIGULIR ke tengah. Tutup dialog -> papan ikut hilang.');
  log('  7. PC: keyboard fisik tetap normal, papan TIDAK muncul. Admin');
  log('     (Ruang Kendali) sengaja TIDAK dipasangi papan.');
  log('  8. Regresi: pinch halaman mati & zoom media Detail (R61), dual pane');
  log('     R60, Quick Look R59; admin memuat versi 2.60.');
  selesai(intiOk ? 0 : 1);
};

let pasang = 0, skip = 0;
main();
