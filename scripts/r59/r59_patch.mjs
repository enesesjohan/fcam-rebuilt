#!/usr/bin/env node
// ============================================================================
// R59 PATCHER — BATCH 4 STAF: QUICK LOOK + CATATAN FOLDER
// FITUR A: Quick Look — TAHAN kartu foto di kisi galeri ±0,4 dtk -> pratinjau
//   besar (nama + tanggal, lepas jari = tutup); tahan sampai ±1 dtk -> menu
//   konteks (kini bisa juga di iPhone, dulu hanya klik kanan PC/Android).
//   Mouse tak berubah (klik = Detail, klik kanan = menu). Mode seret &
//   pilih-banyak tak terganggu.
// FITUR B: Catatan folder — teks pengingat per folder (maks 280) tersimpan di
//   server (D1 kolom folders.note, migrasi 0017), tampil di galeri semua
//   perangkat: strip di bawah remah folder + tombol sticky-note + penanda di
//   kartu/baris folder + dialog sunting (Simpan/Hapus).
// BERKAS: 12 (8 modify + 4 create; create = quicklook.ts + 2 test + 0017.sql)
//   KLIEN : quicklook.ts BARU, folders/types/api/settings MODIF,
//           GalleryScreen MODIF, app.css MODIF, AdminApp MODIF (label audit),
//           2 berkas test BARU
//   WORKER: folders.ts MODIF (GET+PATCH note) + migrations/0017 BARU
// Basis : produksi kini = v2.56 (R58). GUARD 41 = R58 GUARD 42 - 3 (api/types/
//   AdminApp naik ke FILES) + 2 (videoeditor + webm2mp4 final R58).
// POST  : build akhir HARUS byte-identik dgn build sandbox R59
//         (main-BA25eSKF.js dkk) sebelum migrasi & deploy.
// URUTAN PENTING: PASANG -> VITEST(182) -> BUILD(+VERIFY) -> MIGRASI D1
//   (0017, SEBELUM deploy — worker baru membaca kolom folders.note) -> DEPLOY
//   -> ASAP (9 titik). Gagal migrasi = berhenti SEBELUM deploy (worker lama
//   tetap hidup, nol downtime).
// Env   : R59_SKIP_TESTS=1 · R59_SKIP_BUILD=1 · R59_SKIP_MIGRATE=1 ·
//         R59_SKIP_DEPLOY=1 · R59_SKIP_ASAP=1 · R59_ASAP=1 · R59_BASE=<url>.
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
const REPORT_PATH = join(HERE, 'r59-patch-report.txt');
const REPORT = [];

const sha256 = (buf) => createHash('sha256').update(buf).digest('hex');
const log = (line) => { console.log(line); REPORT.push(line); };
const env = (k) => process.env[k] === '1';
const sleep = (ms) => Atomics.wait(new Int32Array(new SharedArrayBuffer(4)), 0, 0, ms);

const FILES = [
  {
    "path": "src/lib/quicklook.ts",
    "type": "create",
    "sha256": "9a0fa1cdf581949f6d16044c9875372b79503f822368b350fab8220abef4aa97",
    "size": 887,
    "desc": "BARU — ambang Quick Look (PEEK_MS 400 / PEEK_MENU_MS 1000 / PEEK_MOVE_PX 12) + peekAllowed (hanya foto + sentuhan/pen, bukan mode pilih, bukan mouse)"
  },
  {
    "path": "src/lib/folders.ts",
    "type": "modify",
    "sha256": "5bbc96ba7e4025ddba52fe1fb648468632f3bad404476297d2620203d7059654",
    "size": 3793,
    "desc": "MODIF — +MAX_FOLDER_NOTE 280 + sanitizeFolderNote (cermin klien validasi server: NFC, buang kendali kecuali baris-baru, trim, potong 280)",
    "basis": "bf6c3f17425e8dde0f64fd08474d5fc9a13fd2082063169af02bff55a984bd2f",
    "basisSize": 3223
  },
  {
    "path": "src/lib/types.ts",
    "type": "modify",
    "sha256": "dcd790432414997d047506ab41f3158682df020a9d15be00427695cda9dbd02f",
    "size": 2312,
    "desc": "MODIF — FolderRec + note?: string (catatan folder R59)",
    "basis": "5f64b170064d2938dfa063eeac4d3b3460e5d3d2a65585cbc74750b9462b9375",
    "basisSize": 2208
  },
  {
    "path": "src/lib/api.ts",
    "type": "modify",
    "sha256": "600f86e44e2220bc8c3e6158dbcb6379a524971991d3275ad2a40da5b7f94824",
    "size": 9348,
    "desc": "MODIF — +setFolderNote (PATCH /api/folders/:id {note})",
    "basis": "52d3b68b4a09703e5c869c88c579fc324fdaebe0bcff588994549357ead10a7c",
    "basisSize": 9182
  },
  {
    "path": "src/lib/settings.ts",
    "type": "modify",
    "sha256": "ea49765a8671c32d8508f9f799b785f7294d6533cbe292407ff723a99b7ede19",
    "size": 12193,
    "desc": "MODIF — APP_VERSION 2.56 -> 2.57",
    "basis": "9ea39bddeb146f850552779bfd01e3648ff45addbfe461139927601fa73f79f2",
    "basisSize": 12015
  },
  {
    "path": "src/screens/GalleryScreen.tsx",
    "type": "modify",
    "sha256": "53aae62702e5b5c75d535265111fef5d4e7dc1640590333256debcb4e8df272d",
    "size": 183338,
    "desc": "MODIF — QuickLook overlay (.qlk) + Cell tahan-lama 0,4dtk/1dtk (klik sisa ditelan, menu asli Android diredam saat pratinjau, mode seret tetap 320ms tak terganggu) + catatan folder: tombol sticky-note di bar alat, strip .fnote di bawah remah (ketuk=sunting), penanda di kartu/baris folder, dialog sunting (textarea 280 + Simpan/Hapus), saveFolderNote via api.setFolderNote + refreshFolders",
    "basis": "23cdc49aac7951dba75b4fdb47ddabd6de9abe1a81dba0af7942065f97777ab7",
    "basisSize": 175234
  },
  {
    "path": "src/styles/app.css",
    "type": "modify",
    "sha256": "22d836d5d73b50259060244052758e7f1d79573019ea7225d4687bbdd3ea2bac",
    "size": 73102,
    "desc": "MODIF — .qlk* pratinjau Quick Look (layar penuh gelap, fade-in, aman area bawah) + .fnote strip catatan + .fnote-ic penanda + textarea.input",
    "basis": "c5e415e014227ee7d1e4b2863650516f05273d957f60e347e693f105d089b166",
    "basisSize": 71315
  },
  {
    "path": "src/admin/AdminApp.tsx",
    "type": "modify",
    "sha256": "1d1d6acc78884585488f1304a65e611690ba46d533d6fcef46107ab6da4aea32",
    "size": 57538,
    "desc": "MODIF — AUDIT_LABEL +folder_rename +folder_note (log aktivitas lembaga memperlihatkan perubahan catatan folder)",
    "basis": "1ebc96f3ec26906744e36815e1888f0fdaca5465f9fb9f7440277610d74fdc73",
    "basisSize": 57402
  },
  {
    "path": "tests/quicklook.test.ts",
    "type": "create",
    "sha256": "11ca5ee021340c33b707ee45585a846c49c9a5e687aebc02fb89ae42e79c22b5",
    "size": 1566,
    "desc": "BARU — 9 uji: peekAllowed 6 keadaan (foto sentuh/pen, video, audio, mode pilih, mouse) + ambang waktu 3"
  },
  {
    "path": "tests/foldernote.test.ts",
    "type": "create",
    "sha256": "21740eebcfd74d25a7eaa7db122724faa07b9272403a1606ffdc1d84051912c3",
    "size": 1442,
    "desc": "BARU — 8 uji: sanitizeFolderNote (biasa, trim, baris-baru tengah, kendali dibuang \n selamat, NFC, potong 280, kosong, batas 280)"
  },
  {
    "path": "worker/src/folders.ts",
    "type": "modify",
    "sha256": "4e4df2a623194265c3e645f50cb5e635024e03d6a0b9c1e066b36a1313b320c8",
    "size": 11638,
    "desc": "MODIF — +MAX_NOTE +validateFolderNote; GET /api/folders sertakan f.note; PATCH terima note (''=hapus, maks 280, hasNote gate empty_update) + UPDATE SET note + audit folder_note/folder_rename",
    "basis": "fa1c3a3114a2fd3669ac30714389e6efbc14c5b304d765b3fa10766b96502c77",
    "basisSize": 10293
  },
  {
    "path": "worker/migrations/0017_folder_notes.sql",
    "type": "create",
    "sha256": "313adeec78d3468f7e02afb36e1b23c7d60214af9f5cb4239f6513f1b05a36c2",
    "size": 434,
    "desc": "BARU — ALTER TABLE folders ADD COLUMN note TEXT NOT NULL DEFAULT '' (additif; folder lama tak berubah perilaku)"
  }
];

// GUARD 41: berkas produksi R58 yang tak boleh tersentuh R59
// (R58 GUARD 42 - api/types/AdminApp [naik ke FILES] + videoeditor/webm2mp4 final R58).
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
    "path": "src/main.tsx",
    "sha256": "045406757fc21dc866dfcddb09837748f8212e65b21c89d5945bafa43d5def1d"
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
  }
];

// Bundel R59 (pasca-pasang) — build akhir HARUS menghasilkan ini byte-exact.
const POST_DIST = {
  "main-BA25eSKF.js": "2160370b662d6e119623b6681004816708145a5f015b40cee34e4e23a6786848",
  "app-Cf6X-VX9.css": "35d5e77404a383e8bc57cb229315d350c1d283b7e2d13b9ff3076552cf351799",
  "app-D4SpgdVa.js": "0985a084a09d1911fdf1eee239a4b262105cbb385270b8009aab3159b0a808b4",
  "admin-BIp6pnl4.js": "0fad98001d2b2656c4533540a2f210227f1ad2e931cf63e13aa5413b62a1aa6c",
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
  log('== R59 PATCHER — batch 4 staf: Quick Look + catatan folder ==');
  log('Root: ' + ROOT + (FOUND.root ? ' (deteksi ROBUST via ' + FOUND.via + ')' : ''));

  // ---- GERBANG 0: sanitas root ----
  log('\n== GERBANG 0: sanitas root ==');
  if (!FOUND.root) {
    log('[STOP] pohon sekolah-lens-v2 tidak ditemukan — ' + FOUND.via + '.');
    log('  Ekstrak r59-payload.tgz DI DALAM pohon: mkdir -p scripts/r59 && tar -xzf r59-payload.tgz -C scripts/r59');
    log('  lalu jalankan: node scripts/r59/r59_patch.mjs');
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
  if (!guardOk) { log('[STOP] GUARD gagal — pohon bukan basis v2.56 (R58) yang diharapkan. Pasang/jalankan R58 dulu bila belum.'); selesai(1); }
  log('[OK] GUARD lolos (' + GUARD.length + ' berkas basis utuh)');

  // ---- GERBANG 2b: precheck tiga-keadaan ----
  log('\n== GERBANG 2b: precheck tiga-keadaan ==');
  const rencana = [];
  let sudahR59 = 0, belum = 0;
  for (const f of FILES) {
    const p = join(ROOT, f.path);
    if (!existsSync(p)) {
      if (f.type === 'create') { log('  ' + f.path + ' -> belum ada (create) -> pasang'); rencana.push({ f, aksi: 'pasang' }); belum++; }
      else { log('  ' + f.path + ' -> HILANG -> pasang (WARNING: basis absen — R58 harusnya terpasang)'); rencana.push({ f, aksi: 'pasang' }); belum++; }
      continue;
    }
    const h = sha256(readFileSync(p));
    if (h === f.sha256) {
      log('  ' + f.path + ' -> R59 TERPASANG -> skip (idempoten)');
      rencana.push({ f, aksi: 'skip' }); sudahR59++;
    } else if (f.type === 'modify' && h === f.basis) {
      log('  ' + f.path + ' -> BASIS R58 (' + h.slice(0, 16) + ') -> backup .r59 lalu timpa');
      rencana.push({ f, aksi: 'timpa' }); belum++;
    } else if (f.type === 'modify') {
      log('  ' + f.path + ' -> ASING (' + h.slice(0, 16) + ', ' + readFileSync(p).length + 'B) -> backup forensik asing-* lalu timpa');
      rencana.push({ f, aksi: 'timpa-asing' }); belum++;
    } else {
      log('  ' + f.path + ' -> ASING (' + h.slice(0, 16) + ') -> STOP JUJUR (create tidak menimpa isi tak dikenal)');
      selesai(1);
    }
  }
  if (sudahR59 > 0 && sudahR59 < FILES.length) {
    log('[STOP] keadaan SETENGAH TERPASANG (' + sudahR59 + '/' + FILES.length + ' versi R59) — pulihkan dulu (lihat .r59) lalu jalankan ulang.');
    selesai(1);
  }

  if (!env('R59_ASAP')) { log('\nJeda 3 detik (R59_ASAP=1 untuk tanpa jeda)...'); sleep(3000); }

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
        log('  [ASING] ' + f.path + ' disalin -> scripts/r59/asing/' + nama);
      }
      const bak = p + '.r59';
      if (!existsSync(bak)) { copyFileSync(p, bak); log('  [BACKUP] ' + f.path + ' -> .r59 (keep-first)'); }
      else log('  [BACKUP] .r59 sudah ada — dipertahankan (keep-first)');
    }
    mkdirSync(dirname(p), { recursive: true });
    writeFileSync(p, readFileSync(side));
    const h = sha256(readFileSync(p));
    if (h !== f.sha256) { log('  [STOP] verifikasi pasang gagal: ' + f.path); selesai(1); }
    log('  [PASANG] ' + f.path + ' (' + f.size + 'B, sha16 ' + h.slice(0, 16) + ') — ' + f.desc);
    pasang++;
  }

  // ---- LANGKAH 4: vitest ----
  if (env('R59_SKIP_TESTS')) log('\n== LANGKAH 4: VITEST DILEWATI (R59_SKIP_TESTS=1) ==');
  else if (!run('LANGKAH 4: vitest (182 uji, dir tests/)', 'npx', ['vitest', 'run', '--dir', 'tests'])) selesai(1);

  // ---- LANGKAH 5: build + VERIFIKASI bundel ----
  if (env('R59_SKIP_BUILD')) log('\n== LANGKAH 5: BUILD DILEWATI (R59_SKIP_BUILD=1) ==');
  else {
    if (!run('LANGKAH 5: npm run build', 'npm', ['run', 'build'])) selesai(1);
    log('\n== LANGKAH 5b: verifikasi bundel (byte-identik dgn build sandbox R59) ==');
    if (!cekDist('pasca-pasang', POST_DIST)) {
      log('[STOP] bundel pasca-build TIDAK sama dgn referensi R59 (main-BA25eSKF.js dkk).');
      log('  Ada perbedaan semantik di luar payload (berkas lain berubah?). TIDAK lanjut migrasi/deploy.');
      log('  dist/assets kini: ' + daftarDist().join(', '));
      selesai(1);
    }
    log('[OK] bundel pasca-build byte-identik dgn referensi R59 — deterministik terbukti.');
  }

  // ---- LANGKAH 6: MIGRASI D1 (SEBELUM deploy — worker baru membaca folders.note) ----
  // 0017_folder_notes.sql = ALTER TABLE folders ADD COLUMN note TEXT NOT NULL DEFAULT ''.
  // Idempoten: pelacak d1_migrations sudah memuat 0001-0016 (terbukti saat R53),
  // jadi apply hanya menjalankan 0017; re-run = "No migrations to apply".
  if (env('R59_SKIP_MIGRATE')) log('\n== LANGKAH 6: MIGRASI D1 DILEWATI (R59_SKIP_MIGRATE=1) ==');
  else if (!run('LANGKAH 6: migrasi D1 (0017 catatan folder — SEBELUM deploy)', 'npx', ['wrangler', 'd1', 'migrations', 'apply', 'sekolah-lens-v2', '--remote'], { input: 'y\n' })) {
    log('[STOP] migrasi D1 gagal — deploy DIBATALKAN (worker lama tetap hidup, nol downtime).');
    log('  Bila transien (7403 pernah terjadi saat R53): tunggu 10-15 menit lalu jalankan ulang');
    log('  (idempoten: berkas terpasang -> skip, langsung ke langkah ini).');
    selesai(1);
  }

  // ---- LANGKAH 7: deploy worker + SPA baru ----
  if (env('R59_SKIP_DEPLOY')) log('\n== LANGKAH 7: DEPLOY DILEWATI (R59_SKIP_DEPLOY=1) ==');
  else if (!run('LANGKAH 7: deploy (wrangler deploy)', 'npx', ['wrangler', 'deploy'], { input: 'y\n' })) selesai(1);

  // ---- LANGKAH 8: asap (bukan fatal — catatan jujur) ----
  let asapCatatan = 0;
  if (env('R59_SKIP_ASAP')) log('\n== LANGKAH 8: ASAP DILEWATI (R59_SKIP_ASAP=1) ==');
  else {
    log('\n== LANGKAH 8: asap produksi ==');
    const BASE = (process.env.R59_BASE || 'https://sekolah-lens-v2.lazismualfurqonlampung.workers.dev').replace(/\/+$/, '');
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
    await cek('GET / halaman', '/', (s) => s === 200);
    let bundle = '';
    try {
      const html = readFileSync(join(ROOT, 'dist', 'index.html'), 'utf8');
      bundle = (html.match(/assets\/main-[\w-]+\.js/) || [])[0] || '';
    } catch { /* dist tak terbaca */ }
    if (bundle) {
      await cek('GET /' + bundle + ' (bundel baru)', '/' + bundle, (s) => s === 200);
      await cekIsi('bundel baru memuat versi 2.57', '/' + bundle, '2.57');
    } else { log('  [CATATAN] nama bundel tak terbaca dari dist/index.html'); asapCatatan++; }
    await cek('GET /api/system/status', '/api/system/status', (s) => s === 200);
    await cek('GET /api/folders tanpa sesi (401) — rute folder R22+R59', '/api/folders', (s) => s === 401);
    await cek('POST /api/uploads/reserve tanpa sesi (401/403)', '/api/uploads/reserve', (s) => s === 401 || s === 403, { method: 'POST', headers: { origin: BASE, 'content-type': 'application/json' }, body: '{}' });
    await cek('GET /api/live/signal tanpa sesi (401) — regresi R53', '/api/live/signal?role=pc', (s) => s === 401);
    await cek('GET /api/live/snapshot tanpa sesi (401) — regresi R55', '/api/live/snapshot', (s) => s === 401);
    if (asapCatatan === 0) log('[OK] asap 9 titik lolos');
    else log('[CATATAN] asap: ' + asapCatatan + ' titik tak sesuai (deploy tetap exit 0 — cek R59_BASE bila salah alamat; cache edge bisa menunda /).');
  }

  // ---- ringkasan ----
  log('\n== RINGKASAN R59 ==');
  log('Terpasang : ' + pasang + ' file');
  log('Skip      : ' + skip + ' file (sudah versi R59)');
  log('Migrasi   : 0017_folder_notes.sql (kolom folders.note) — diterapkan SEBELUM deploy');
  const intiOk = pasang + skip === FILES.length;
  log(intiOk ? 'STATUS: ' + (asapCatatan ? 'SUKSES (DENGAN CATATAN) — R59 klien + catatan folder terpasang.' : 'SUKSES — R59 klien + catatan folder terpasang & terdeploy.') : 'STATUS: BERMASALAH — periksa laporan.');
  log('\nUji manual R59 (HP + laptop):');
  log('  1. QUICK LOOK: di kisi galeri (tampilan kisi), TAHAN jari di kartu');
  log('     FOTO ±0,4 dtk -> pratinjau besar muncul (nama anak + tanggal +');
  log('     petunjuk). LEPAS jari -> pratinjau tutup, TANPA membuka Detail.');
  log('  2. MENU via tahan: TAHAN TERUS sampai ±1 dtk -> menu konteks muncul');
  log('     (Buka/Bagikan/Salin/Pindah/Hapus dkk) — kini JUGA bisa di iPhone');
  log('     (dulu hanya klik kanan PC / tekan-lama Android).');
  log('  3. BATASAN wajar: tahan di VIDEO/AUDIO tidak membuka pratinjau (hanya');
  log('     foto); ketukan cepat tetap membuka Detail seperti biasa; klik kanan');
  log('     PC tetap buka menu; mode pilih-banyak & mode seret tidak berubah.');
  log('  4. CATATAN FOLDER: mode Folder -> masuk sebuah folder -> ikon');
  log('     sticky-note di bar alat -> tulis catatan (mis. "kelas 6A pakai');
  log('     seragam pramuka — foto formal dulu") -> Simpan -> strip catatan');
  log('     muncul di bawah remah folder. Ketuk strip utk menyunting; tombol');
  log('     Hapus utk membersihkan. Kartu/baris folder bersi catatan memakai');
  log('     penanda kecil sticky-note.');
  log('  5. SYNC: catatan tersimpan di server — buka galeri di perangkat lain');
  log('     (laptop/HP kedua) -> catatan sama muncul (muat ulang halaman bila');
  log('     perlu). Log aktivitas lembaga (admin) mencatat "Ubah catatan folder".');
  log('  6. Regresi: buat/ubah nama/hapus folder, pindah foto (pilih + Folder...),');
  log('     seret-tarik ke folder, bagikan folder, R58 (lencana WebM + Konversi');
  log('     MP4), Detail foto/video, Ruang Kendali + Mode Remote.');
  selesai(intiOk ? 0 : 1);
};

let pasang = 0, skip = 0;
main();
