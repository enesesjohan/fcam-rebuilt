#!/usr/bin/env node
// ============================================================================
// R57 PATCHER — UI RINGKAS MASUKAN STAF + METER PUNCAK + GELOMBANG TIMELINE
// SEMUA berkas type "modify" (tidak ada berkas baru — R57 di atas R56):
// MODIF: src/screens/GalleryScreen.tsx  (kartu folder MENDATAR: nama+jumlah
//       item di kanan ikon, elipsis, label "item"; tombol folder (baru/
//       bagikan/ubah/hapus) jadi IKON-SAJA; modal Detail diringkas: nama file
//       paling atas + tombol info (i) utk rincian; editor+unduh 2 kolom utk
//       foto; alat video (tag/potong/sunting/suara/bersihkan) jadi STRIP IKON
//       akordeon; panah ‹› + USAP kiri/kanan antar item; menu Sunting video
//       disembunyikan bila perangkat tak sanggup H.264)
// MODIF: src/screens/CameraScreen.tsx  (rekam video: wave form pil diganti
//       METER PUNCAK L/R hijau→kuning→merah semi-transparan pojok kiri bawah)
// MODIF: src/lib/waveform.ts           (WaveMeter jadi gelombang TIMELINE
//       kanan→kiri; +Kelas PeakMeter; helper murni timeDomainLevel/peakLevel/
//       pushLevel/segColor)
// MODIF: src/lib/videoeditor.ts        (+h264EncodeSupported — probe async
//       ter-cache; gerbang menu tanpa pesan error)
// MODIF: src/components/PhotoEditor.tsx (baris simpan IKON-SAJA: Save/lihat
//       asli/setel ulang — title+aria lengkap)
// MODIF: src/components/VideoEditor.tsx (baris simpan IKON-SAJA — selaras)
// MODIF: src/styles/app.css            (fcard mendatar + .ftxt; .dhead/.dnav/
//       .dmedia/.dtwo/.dtools/.dinfo; .peakmet; daftar folder bisa digulir di
//       layar <=560px; .recwave dipensiunkan)
// MODIF: src/lib/settings.ts           (2.54 -> 2.55)
// MODIF: tests/waveform.test.ts        (14 uji helper baru R57)
// Basis : produksi kini = v2.54 (R56) — semua basis hash PASTI (payload R56
//        asli), jadi tidak perlu gerbang kesetaraan build pra-pasang.
// GUARD : 37 berkas (35 warisan R56 + useCamera + AudioRecorder di state R56).
// POST  : build akhir HARUS byte-identik dgn build sandbox R57
//        (main-BFfebciI.js dkk) sebelum deploy.
// Urutan: GERBANG -> PASANG -> VITEST -> BUILD(+VERIFY) -> DEPLOY -> ASAP.
// Env   : R57_SKIP_TESTS=1 · R57_SKIP_BUILD=1 · R57_SKIP_DEPLOY=1 ·
//        R57_SKIP_ASAP=1 · R57_ASAP=1 · R57_BASE=<url>.
// ============================================================================

import { createHash } from 'node:crypto';
import { spawnSync } from 'node:child_process';
import { existsSync, mkdirSync, readFileSync, readdirSync, copyFileSync, writeFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

const HERE = dirname(fileURLToPath(import.meta.url));   // .../scripts/r57
const ROOT = join(HERE, '..', '..');                     // root repo (/opt/fcam-rebuilt)
const PAYLOAD = join(HERE, 'payload');
const ASING_DIR = join(HERE, 'asing');
const REPORT_PATH = join(HERE, 'r57-patch-report.txt');
const REPORT = [];

const sha256 = (buf) => createHash('sha256').update(buf).digest('hex');
const log = (line) => { console.log(line); REPORT.push(line); };
const env = (k) => process.env[k] === '1';
const sleep = (ms) => Atomics.wait(new Int32Array(new SharedArrayBuffer(4)), 0, 0, ms);

const FILES = [
  {
    "path": "src/lib/waveform.ts",
    "type": "modify",
    "sha256": "3e243d348b88ff97f87fc4d81ada553301da6a3aa5e9892f30b90c3684459daf",
    "size": 12818,
    "desc": "MODIF — WaveMeter jadi gelombang TIMELINE kanan-kiri (riwayat bergulir, naik-turun ikut desibel) + kelas PeakMeter (meter puncak L/R hijau-kuning-merah + peak-hold + label MONO/L/R)",
    "basis": "19c68f1c9eb2b371146bb25776001779defc99393506e237c8d66cc89eef9055",
    "basisSize": 5028
  },
  {
    "path": "tests/waveform.test.ts",
    "type": "modify",
    "sha256": "be20d5cf19d3d8e4d582d6ae4075ec098eb7bd5802df5a6d6a0947b640f9d455",
    "size": 3649,
    "desc": "MODIF — 14 uji helper murni R57 (timeDomainLevel/peakLevel/pushLevel/segColor)",
    "basis": "5aecff333376a338961445dd6afff99f00f74f6a6a0544909d0ecc7dfd4f1f98",
    "basisSize": 2551
  },
  {
    "path": "src/lib/videoeditor.ts",
    "type": "modify",
    "sha256": "d6365ad4dd5337e139a4027e0997378dffae6f7bf48d516aa226bd17f4915092",
    "size": 27715,
    "desc": "MODIF — +h264EncodeSupported(): probe VideoEncoder.isConfigSupported (cache per sesi) — menu Sunting video disembunyikan di perangkat tanpa kemampuan H.264, tanpa pesan error",
    "basis": "f76545fd6bba30323b12540892128d41948c4809768b492bacca64951fd387a4",
    "basisSize": 26471
  },
  {
    "path": "src/components/PhotoEditor.tsx",
    "type": "modify",
    "sha256": "d64d9e05e0e4f070984f76f8df306dd132c2db12866c52f09e4cab6da5f0fe1b",
    "size": 15900,
    "desc": "MODIF — baris simpan IKON-SAJA: tombol utama berikon Save (permintaan staf), lihat-asli (Eye), setel ulang (Undo2); title + aria lengkap",
    "basis": "ff7125179347ae3e5abf5b44f6345a07c9f9b26d28a7d0102705aa7c4257ff99",
    "basisSize": 15683
  },
  {
    "path": "src/components/VideoEditor.tsx",
    "type": "modify",
    "sha256": "4bbd3bb286e29be1768861400c7db76abada797d316fa02eb74e3dccd86180c0",
    "size": 17242,
    "desc": "MODIF — baris simpan IKON-SAJA (Save/Eye/Undo2) — selaras dengan editor foto",
    "basis": "f6d15182b1ea3e7ef6cd456fb724cf5a71c2a4a0d58423b2e21b0b26168ba76e",
    "basisSize": 17068
  },
  {
    "path": "src/screens/CameraScreen.tsx",
    "type": "modify",
    "sha256": "e3c902af24f365458af8f10bd76e0d711eadf00ac4bc52cfe20fc8c26ecf2b3b",
    "size": 55032,
    "desc": "MODIF — rekam video: pil wave form (menutupi tombol Frame) diganti METER PUNCAK semi-transparan pojok kiri bawah — hijau-kuning-merah + peak-hold + label MONO atau L/R",
    "basis": "36186950916ca3478dd4be416e44942e142a909ce37806519147a8c600a272c5",
    "basisSize": 54891
  },
  {
    "path": "src/screens/GalleryScreen.tsx",
    "type": "modify",
    "sha256": "71a751471e0f347896807567edea0a0faf5c1ea938dcfc2eed3b103fde360cba",
    "size": 169837,
    "desc": "MODIF — kartu folder mendatar (nama+jumlah item di kanan ikon, elipsis); tombol folder ikon-saja; modal Detail: nama file paling atas + tombol (i); editor+unduh 2 kolom; alat video strip ikon akordeon; panah + usap antar item; gerbang H.264",
    "basis": "855e3f498ced8158ef10142dd244435e27d0c7573308d095fa6c9c350bf5a36c",
    "basisSize": 161897
  },
  {
    "path": "src/styles/app.css",
    "type": "modify",
    "sha256": "7db0e1f04a2b315cd7aa14cb4d35403197d8038e33f515b0c42f850f5508b902",
    "size": 70188,
    "desc": "MODIF — fcard mendatar + .ftxt + elipsis; .dhead/.dfname/.dnav/.dmedia/.dtwo/.dtools/.dinfo; .peakmet; daftar folder digulir sendiri di layar <=560px",
    "basis": "617de936001cfed1cfccd74ea1659b072da9868ae01e5733849232447d2d5b42",
    "basisSize": 68156
  },
  {
    "path": "src/lib/settings.ts",
    "type": "modify",
    "sha256": "91a16e9b2ef98ac2a0f4a05fd468906d72416365caf0b768747b45606309812d",
    "size": 11827,
    "desc": "MODIF — APP_VERSION 2.54 -> 2.55",
    "basis": "e59226353bad85b792ad390d1aad53d8830b37bbaae5a0195e754518ebeeda2b",
    "basisSize": 11548
  }
];

// GUARD 37: 35 warisan R56 + useCamera.ts & AudioRecorder.tsx (state R56).
const GUARD = [
  { "path": "worker/src/live.ts", "sha256": "3c3420cd50c1386ef9ab41c837d3d8bfcd1c55fca12dbc739ef05cb8e7396593" },
  { "path": "worker/src/shutter.ts", "sha256": "48846bd3cc1c4d847f7a58f29f3cabd999867fa661071f8984ae2169103b9c3d" },
  { "path": "worker/src/index.ts", "sha256": "51db438043fcff607eea8e770f20d7092a25348290ae5bd745aa8e20d774e7ec" },
  { "path": "worker/migrations/0016_live_signaling.sql", "sha256": "40f2f4626da1a4340fa544856ce8f53e2a42fd08fbee47935e6dc79f8dc3c8e0" },
  { "path": "src/lib/livecast.ts", "sha256": "33aefabbcb62b20f09f4a619e41836fb6d867a4f3fa4d61e4a911b78f1d323bc" },
  { "path": "tests/livecast.test.ts", "sha256": "620255007516d058999aaee57044607319f9030c487e45d550922e604ae107d8" },
  { "path": "tests/compression.test.ts", "sha256": "53d61046d77105110c4edc9f588ad0e96b840e97fe2d801766a6867065b1e499" },
  { "path": "src/lib/livewatch.ts", "sha256": "757567c3f855ef3ffe7eb38c6dabc3ab4d23de3e913c9e97c534b0568baa890a" },
  { "path": "src/screens/ControlRoomScreen.tsx", "sha256": "fef7a1ed4beff8351f883d2790d2bac3d33c84d23bb42300514675e106c729c0" },
  { "path": "tests/livewatch.test.ts", "sha256": "cfd6c22487b92eb8ca34d2ad8f3dc116b455ace4c17f660ba89485c70b349ae2" },
  { "path": "src/lib/api.ts", "sha256": "52d3b68b4a09703e5c869c88c579fc324fdaebe0bcff588994549357ead10a7c" },
  { "path": "src/App.tsx", "sha256": "2beaa0f723e6c5794c6c41d0238b5d8f37138cb8f61f7669144b3295494822af" },
  { "path": "src/components/Sidebar.tsx", "sha256": "94888de0a69c7eb84240ac755ede40aac2c3c17e0bae373315d0a584654bc229" },
  { "path": "src/components/BottomNav.tsx", "sha256": "e1c6fe92ca8848b2313050fb4c216c36c46ec6b66e3c4d3f133ecfd4b498116c" },
  { "path": "src/main.tsx", "sha256": "045406757fc21dc866dfcddb09837748f8212e65b21c89d5945bafa43d5def1d" },
  { "path": "src/screens/SettingsScreen.tsx", "sha256": "baa185c69817c16a98c3b63b767b35aacf4c0a35b1ba255c6eb09b38d83ffcaa" },
  { "path": "src/screens/ReviewScreen.tsx", "sha256": "5efdd77ad5447976b780fbca662484fa29f8cbd7c5108b0f6eb449a3d8f9adb0" },
  { "path": "src/screens/AuthScreen.tsx", "sha256": "7569b05fca5f1a62eb5a8b0f9f5667f7c2978ff55acf83d869a566d53305fb76" },
  { "path": "src/screens/ListsScreen.tsx", "sha256": "e8a83974874e015c0dc9a0a61aa5823d3a098d6e9740c3801bee9805a7357b04" },
  { "path": "src/components/PreCapForm.tsx", "sha256": "7c2aad513adf0c9edaaa6cf13e8d5c147fdb426f449f7c46d4defc8440a69488" },
  { "path": "src/camera/recorder.ts", "sha256": "158fadafe3a6bc50fa224c71bc90a4e1eb81187cf9ae3e80703aba6da0981a39" },
  { "path": "src/camera/promode.ts", "sha256": "ee14db668f5f443802ab0a2d68a19c7460044825ab6d64452052bb8a7e20b314" },
  { "path": "src/camera/useCamera.ts", "sha256": "f7c4fd54581462d4572b348f11c9b74b1e10118775d53f3a908adb9b8f595dda" },
  { "path": "src/components/AudioRecorder.tsx", "sha256": "9e8fda8dc6f7001690f7c6a0f2fc23f95af372d50ba3b3481fa91713b9d04f0d" },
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

// Bundel R57 (pasca-pasang) — build akhir HARUS menghasilkan ini byte-exact.
const POST_DIST = {
  'main-BFfebciI.js': '560cacebb3e7614edd5c096d1eb60951e131775269300ee3f7f9735dd3c7df02',
  'app-CshQySL2.css': 'ae3ee7bad887905589d409a32fd006b5876bf585f1a6156253bb935fec5923da',
  'app-DULrAOXl.js': '0985a084a09d1911fdf1eee239a4b262105cbb385270b8009aab3159b0a808b4',
  'admin-BXzxlTxp.js': '60500d4b23a212752b47a08d4526e6868ff71734d3ec2ebf315a5af3a696c243',
  'admin-C9aB4Zwa.css': '96cfd1ddd770a38c131cc474a65c03b9eb3993b10c38ad768e3a36dd969346ac',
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
  log('== R57 PATCHER — UI ringkas masukan staf + meter puncak + gelombang timeline ==');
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
  if (!guardOk) { log('[STOP] GUARD gagal — pohon bukan basis v2.54 (R56) yang diharapkan. Pasang/jalankan R56 dulu bila belum.'); selesai(1); }
  log('[OK] GUARD lolos (' + GUARD.length + ' berkas basis utuh)');

  // ---- GERBANG 2b: precheck tiga-keadaan ----
  log('\n== GERBANG 2b: precheck tiga-keadaan ==');
  const rencana = [];
  let sudahR57 = 0, belum = 0;
  for (const f of FILES) {
    const p = join(ROOT, f.path);
    if (!existsSync(p)) {
      log('  ' + f.path + ' -> HILANG -> pasang (WARNING: basis absen — R56 harusnya terpasang)');
      rencana.push({ f, aksi: 'pasang' }); belum++;
      continue;
    }
    const h = sha256(readFileSync(p));
    if (h === f.sha256) {
      log('  ' + f.path + ' -> R57 TERPASANG -> skip (idempoten)');
      rencana.push({ f, aksi: 'skip' }); sudahR57++;
    } else if (f.type === 'modify' && h === f.basis) {
      log('  ' + f.path + ' -> BASIS R56 (' + h.slice(0, 16) + ') -> backup .r57 lalu timpa');
      rencana.push({ f, aksi: 'timpa' }); belum++;
    } else if (f.type === 'modify') {
      log('  ' + f.path + ' -> ASING (' + h.slice(0, 16) + ', ' + readFileSync(p).length + 'B) -> backup forensik asing-* lalu timpa');
      rencana.push({ f, aksi: 'timpa-asing' }); belum++;
    } else {
      log('  ' + f.path + ' -> ASING (' + h.slice(0, 16) + ') -> STOP JUJUR (create tidak menimpa isi tak dikenal)');
      selesai(1);
    }
  }
  if (sudahR57 > 0 && sudahR57 < FILES.length) {
    log('[STOP] keadaan SETENGAH TERPASANG (' + sudahR57 + '/' + FILES.length + ' versi R57) — pulihkan dulu (lihat .r57) lalu jalankan ulang.');
    selesai(1);
  }

  if (!env('R57_ASAP')) { log('\nJeda 3 detik (R57_ASAP=1 untuk tanpa jeda)...'); sleep(3000); }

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
        log('  [ASING] ' + f.path + ' disalin -> scripts/r57/asing/' + nama);
      }
      const bak = p + '.r57';
      if (!existsSync(bak)) { copyFileSync(p, bak); log('  [BACKUP] ' + f.path + ' -> .r57 (keep-first)'); }
      else log('  [BACKUP] .r57 sudah ada — dipertahankan (keep-first)');
    }
    mkdirSync(dirname(p), { recursive: true });
    writeFileSync(p, readFileSync(side));
    const h = sha256(readFileSync(p));
    if (h !== f.sha256) { log('  [STOP] verifikasi pasang gagal: ' + f.path); selesai(1); }
    log('  [PASANG] ' + f.path + ' (' + f.size + 'B, sha16 ' + h.slice(0, 16) + ') — ' + f.desc);
    pasang++;
  }

  // ---- LANGKAH 4: vitest ----
  if (env('R57_SKIP_TESTS')) log('\n== LANGKAH 4: VITEST DILEWATI (R57_SKIP_TESTS=1) ==');
  else if (!run('LANGKAH 4: vitest (150 uji, dir tests/)', 'npx', ['vitest', 'run', '--dir', 'tests'])) selesai(1);

  // ---- LANGKAH 5: build + VERIFIKASI bundel ----
  if (env('R57_SKIP_BUILD')) log('\n== LANGKAH 5: BUILD DILEWATI (R57_SKIP_BUILD=1) ==');
  else {
    if (!run('LANGKAH 5: npm run build', 'npm', ['run', 'build'])) selesai(1);
    log('\n== LANGKAH 5b: verifikasi bundel (byte-identik dgn build sandbox R57) ==');
    if (!cekDist('pasca-pasang', POST_DIST)) {
      log('[STOP] bundel pasca-build TIDAK sama dgn referensi R57 (main-BFfebciI.js dkk).');
      log('  Ada perbedaan semantik di luar payload (berkas lain berubah?). TIDAK deploy.');
      log('  dist/assets kini: ' + daftarDist().join(', '));
      selesai(1);
    }
    log('[OK] bundel pasca-build byte-identik dgn referensi R57 — deterministik terbukti.');
  }

  // ---- LANGKAH 6: deploy worker + SPA baru ----
  if (env('R57_SKIP_DEPLOY')) log('\n== LANGKAH 6: DEPLOY DILEWATI (R57_SKIP_DEPLOY=1) ==');
  else if (!run('LANGKAH 6: deploy (wrangler deploy)', 'npx', ['wrangler', 'deploy'], { input: 'y\n' })) selesai(1);

  // ---- LANGKAH 7: asap (bukan fatal — catatan jujur) ----
  let asapCatatan = 0;
  if (env('R57_SKIP_ASAP')) log('\n== LANGKAH 7: ASAP DILEWATI (R57_SKIP_ASAP=1) ==');
  else {
    log('\n== LANGKAH 7: asap produksi ==');
    const BASE = (process.env.R57_BASE || 'https://sekolah-lens-v2.lazismualfurqonlampung.workers.dev').replace(/\/+$/, '');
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
      await cekIsi('bundel baru memuat versi 2.55', '/' + bundle, '2.55');
    } else { log('  [CATATAN] nama bundel tak terbaca dari dist/index.html'); asapCatatan++; }
    await cek('GET /api/system/status', '/api/system/status', (s) => s === 200);
    await cek('POST /api/uploads/reserve tanpa sesi (401/403)', '/api/uploads/reserve', (s) => s === 401 || s === 403, { method: 'POST', headers: { origin: BASE, 'content-type': 'application/json' }, body: '{}' });
    await cek('GET /api/live/signal tanpa sesi (401) — regresi R53', '/api/live/signal?role=pc', (s) => s === 401);
    await cek('GET /api/live/snapshot tanpa sesi (401) — regresi R55', '/api/live/snapshot', (s) => s === 401);
    if (asapCatatan === 0) log('[OK] asap 8 titik lolos');
    else log('[CATATAN] asap: ' + asapCatatan + ' titik tak sesuai (deploy tetap exit 0 — cek R57_BASE bila salah alamat; cache edge bisa menunda /).');
  }

  // ---- ringkasan ----
  log('\n== RINGKASAN R57 ==');
  log('Terpasang : ' + pasang + ' file');
  log('Skip      : ' + skip + ' file (sudah versi R57)');
  const intiOk = pasang + skip === FILES.length;
  log(intiOk ? 'STATUS: ' + (asapCatatan ? 'SUKSES (DENGAN CATATAN) — R57 klien terpasang.' : 'SUKSES — R57 klien terpasang & terdeploy.') : 'STATUS: BERMASALAH — periksa laporan.');
  log('\nUji manual R57 (HP + laptop):');
  log('  1. FOLDER: kartu folder kini MENDATAR — nama + jumlah item di kanan');
  log('     ikon; nama panjang jadi elipsis (….); layar kecil (<=560px): daftar');
  log('     folder bisa digulir sendiri. Tombol Folder baru/Bagikan/Ubah/Hapus');
  log('     jadi IKON (tahan lama utk keterangan).');
  log('  2. DETAIL FOTO: nama file paling ATAS + tombol (i) utk rincian;');
  log('     tombol Editor + Unduh berdampingan 2 KOLOM.');
  log('  3. DETAIL VIDEO: alat (tag/potong/sunting/suara/bersihkan) jadi STRIP');
  log('     IKON di bawah pemutar — ketuk satu utk membuka panelnya (akordeon).');
  log('  4. NAVIGASI: panah ‹ › di kepala + USAP kiri/kanan pada foto/video utk');
  log('     pindah item; di laptop tombol panah papan tombol juga bisa.');
  log('  5. REKAM VIDEO: meter puncak hijau-kuning-merah semi-transparan di');
  log('     POJOK KIRI BAWAH (tidak lagi menutupi tombol Frame); label MONO');
  log('     atau L R mengikuti mikrofon.');
  log('  6. REKAM SUARA (ikon mic di kamera): gelombang BERGULIR kanan->kiri');
  log('     ala perekam suara — naik-turun mengikuti suara.');
  log('  7. SUNTING VIDEO: di perangkat TANPA kemampuan H.264 (mis. iPhone),');
  log('     menu Sunting video TIDAK MUNCUL sama sekali (tanpa pesan error);');
  log('     Potong video tetap tersedia.');
  log('  8. SUNTING FOTO/VIDEO: baris simpan kini 3 IKON (Save / mata / ulang).');
  log('  9. Regresi: Mode Remote + Ruang Kendali + mic-matikan-kamera (R54-R56).');
  selesai(intiOk ? 0 : 1);
};

main();
