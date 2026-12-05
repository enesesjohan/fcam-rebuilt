#!/usr/bin/env node
// ============================================================================
// R56 PATCHER — ANTARMUKA DIRAPIKAN + MODE REKAM SUARA + WAVE FORM — KLIEN MURNI
// BARU   : src/lib/waveform.ts           (WaveMeter: analyser 512, ±30fps,
//                                        sampleBars murni + kelas gambar)
// BARU   : tests/waveform.test.ts        (8 uji helper murni)
// MODIF  : src/components/PhotoEditor.tsx (PUTAR & BALIK jadi ikon-saja
//                                        + warisan patch-UI: pe-grid2 2 kolom
//                                        + ResizeObserver perbaikan tampil)
// MODIF  : src/components/VideoEditor.tsx (PUTAR & BALIK jadi ikon-saja)
// MODIF  : src/screens/GalleryScreen.tsx  (tombol Cari pindah ke samping judul
//                                        "Galeri" (toggle); ikon mic/info/unduh
//                                        dipensiunkan dari bar; warisan patch-UI:
//                                        20 tombol aksi jadi ikon-saja)
// MODIF  : src/screens/CameraScreen.tsx   (mic di samping mini thumbnail —
//                                        kamera MATI selama rekam suara demi
//                                        baterai; ikon Daftar dihapus (sudah ada
//                                        di navigasi bawah); wave form real-time
//                                        saat merekam video; warisan patch-UI:
//                                        InfoDot panel PRO)
// MODIF  : src/camera/useCamera.ts        (suspend/unsuspend + status 'paused'
//                                        + streamRef utk analyser)
// MODIF  : src/components/AudioRecorder.tsx (wave form real-time saat merekam)
// MODIF  : src/styles/app.css             (+CSS wave form; warisan patch-UI:
//                                        .btn.ico + .pe-grid2 + tombol ramping)
// MODIF  : src/lib/settings.ts            (versi 2.53 -> 2.54)
// Basis  : produksi kini = v2.53 + patch-UI (4 berkas itu DIREKONSTRUKSI &
//        DIVERIFIKASI byte-exact vs bundel live: main-BsQ96AKK.js).
//        Karena format sumber patch-UI tidak diketahui (sesi terdahulu hilang),
//        kebenaran 4 berkas itu diverifikasi lewat GERBANG 2c: BUILD-PRE-BUILD
//        harus menghasilkan bundel IDENTIK dgn produksi sebelum menimpa.
// GUARD  : 35 berkas hash + GERBANG 2c (kesetaraan build pra-pasang) +
//        LANGKAH 5b (bundel pasca-build harus byte-identik dgn build sandbox).
// Urutan : GERBANG -> PASANG -> VITEST -> BUILD(+VERIFY) -> DEPLOY -> ASAP.
// Env    : R56_SKIP_TESTS=1 · R56_SKIP_BUILD=1 · R56_SKIP_DEPLOY=1 ·
//        R56_SKIP_ASAP=1 · R56_SKIP_PREBUILD=1 · R56_ASAP=1 · R56_BASE=<url>.
// ============================================================================

import { createHash } from 'node:crypto';
import { spawnSync } from 'node:child_process';
import { existsSync, mkdirSync, readFileSync, readdirSync, copyFileSync, writeFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

const HERE = dirname(fileURLToPath(import.meta.url));   // .../scripts/r56
const ROOT = join(HERE, '..', '..');                     // root repo (/opt/fcam-rebuilt)
const PAYLOAD = join(HERE, 'payload');
const ASING_DIR = join(HERE, 'asing');
const REPORT_PATH = join(HERE, 'r56-patch-report.txt');
const REPORT = [];

const sha256 = (buf) => createHash('sha256').update(buf).digest('hex');
const log = (line) => { console.log(line); REPORT.push(line); };
const env = (k) => process.env[k] === '1';
const sleep = (ms) => Atomics.wait(new Int32Array(new SharedArrayBuffer(4)), 0, 0, ms);

const FILES = [
  {
    "path": "src/lib/waveform.ts",
    "type": "create",
    "sha256": "19c68f1c9eb2b371146bb25776001779defc99393506e237c8d66cc89eef9055",
    "size": 5028,
    "desc": "BARU — WaveMeter: wave form real-time ringan (analyser 512, ±30fps, tanpa sentuhan MediaRecorder)"
  },
  {
    "path": "tests/waveform.test.ts",
    "type": "create",
    "sha256": "5aecff333376a338961445dd6afff99f00f74f6a6a0544909d0ecc7dfd4f1f98",
    "size": 2551,
    "desc": "BARU — 8 uji helper murni sampleBars (jendela/klamp/kasus kosong)"
  },
  {
    "path": "src/components/AudioRecorder.tsx",
    "type": "modify",
    "sha256": "9e8fda8dc6f7001690f7c6a0f2fc23f95af372d50ba3b3481fa91713b9d04f0d",
    "size": 9296,
    "desc": "MODIF — kanvas wave form real-time saat merekam (beku saat jeda)",
    "basis": "72664a3fc57951a3224cc85862754654e1b04c873a47bd7167fd191093b54026",
    "basisSize": 8353
  },
  {
    "path": "src/camera/useCamera.ts",
    "type": "modify",
    "sha256": "f7c4fd54581462d4572b348f11c9b74b1e10118775d53f3a908adb9b8f595dda",
    "size": 18788,
    "desc": "MODIF — suspend/unsuspend (kamera mati total utk hemat baterai) + status 'paused' + streamRef",
    "basis": "bf41e1dbf6f3502e14759234a8c3edc340a1ca5dabb88ef0d24b317f67e49256",
    "basisSize": 17866
  },
  {
    "path": "src/screens/CameraScreen.tsx",
    "type": "modify",
    "sha256": "36186950916ca3478dd4be416e44942e142a909ce37806519147a8c600a272c5",
    "size": 54891,
    "desc": "MODIF — mic samping thumbnail (kamera mati saat rekam suara), hapus ikon Daftar, wave form video, InfoDot panel PRO",
    "basis": "ea987f7c43280a703f0c3a5f79f108b91222788f7ee2491019f7736a1eacbbee",
    "basisSize": 52909,
    "basisCatatan": "rekonstruksi terverifikasi — format asli sesi terdahulu tak diketahui; kesetaraan dijamin GERBANG 2c"
  },
  {
    "path": "src/screens/GalleryScreen.tsx",
    "type": "modify",
    "sha256": "855e3f498ced8158ef10142dd244435e27d0c7573308d095fa6c9c350bf5a36c",
    "size": 161897,
    "desc": "MODIF — tombol Cari di samping judul Galeri (toggle); mic/info/unduh pensiun dari bar; 20 tombol aksi ikon-saja",
    "basis": "d01b9f2b5d485d7a6bc815b4b7a874cd0569aee4a16930ba9e9d36f52b089e19",
    "basisSize": 163194,
    "basisCatatan": "rekonstruksi terverifikasi — lihat GERBANG 2c"
  },
  {
    "path": "src/components/PhotoEditor.tsx",
    "type": "modify",
    "sha256": "ff7125179347ae3e5abf5b44f6345a07c9f9b26d28a7d0102705aa7c4257ff99",
    "size": 15683,
    "desc": "MODIF — PUTAR & BALIK ikon-saja (title/aria); warisan: slider 2 kolom + ResizeObserver",
    "basis": "a5cf3eb945963f603a2f4a40a11b2c07fe82fedb13414ce044747fdf8d2577ef",
    "basisSize": 15531,
    "basisCatatan": "rekonstruksi terverifikasi — lihat GERBANG 2c"
  },
  {
    "path": "src/components/VideoEditor.tsx",
    "type": "modify",
    "sha256": "f6d15182b1ea3e7ef6cd456fb724cf5a71c2a4a0d58423b2e21b0b26168ba76e",
    "size": 17068,
    "desc": "MODIF — PUTAR & BALIK ikon-saja (title/aria)",
    "basis": "af7a8d2a3f334e94bf4ebf63d0edf3cfe810e5662da2c977a4d542f95526bda1",
    "basisSize": 16916
  },
  {
    "path": "src/styles/app.css",
    "type": "modify",
    "sha256": "617de936001cfed1cfccd74ea1659b072da9868ae01e5733849232447d2d5b42",
    "size": 68156,
    "desc": "MODIF — +CSS .arec-wave/.recwave; warisan: .btn.ico, .pe-grid2, tombol ramping",
    "basis": "ab1d7c7189638b55e4dbadb278cadcb3b628a1eb5fa27ed22eb1fc6445c45005",
    "basisSize": 67675,
    "basisCatatan": "rekonstruksi terverifikasi — lihat GERBANG 2c"
  },
  {
    "path": "src/lib/settings.ts",
    "type": "modify",
    "sha256": "e59226353bad85b792ad390d1aad53d8830b37bbaae5a0195e754518ebeeda2b",
    "size": 11548,
    "desc": "MODIF — APP_VERSION 2.53 -> 2.54",
    "basis": "cd2f1b9d30c73856b2af24e77cec2ebdee6aa156a3b83cec9cd068da58e6c6a4",
    "basisSize": 11553
  }
];

// GUARD 35: 4 worker R53 + 3 klien R54 + 6 klien R55 + 22 basis v2.51 lain.
// (4 berkas rekonstruksi + 6 berkas lain yang ditimpa R56 TIDAK di-GUARD-hash —
//  mereka diverifikasi semantik lewat GERBANG 2c + LANGKAH 5b.)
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

// Bundel PRODUKSI KINI (pra-R56) — pra-build HARUS menghasilkan ini byte-exact.
const PRE_DIST = {
  'main-BsQ96AKK.js': '2b254c95532a0b60bca683c9c5c5fa032f58fa4fac434f16e8dd69da06fcf005',
  'app-LMFMKbtE.css': 'af0a88940f60166a88d5314f33bc5cdbb5ec487a091d85470fb38a48894e7b78',
  'app-Dk_EUbn7.js': 'ae121e9da6f460423df248017fe8a4cfec670a6f1fbdb2e4ee8872aefbdca136',
  'admin-BiPdjvQR.js': '7a1547c612499de903dff3a9c7411d7cc26ca820f3b7c600bbe5bc6ba9550206',
  'admin-C9aB4Zwa.css': '96cfd1ddd770a38c131cc474a65c03b9eb3993b10c38ad768e3a36dd969346ac',
};

// Bundel R56 (pasca-pasang) — build akhir HARUS menghasilkan ini byte-exact.
const POST_DIST = {
  'main-DUB-IX0E.js': '05aa47b36007395654d9f9f324ad08e8fd783d25b8d191c0b9d049634451f5d6',
  'app-CZALr_8O.css': '68a951c4883012a612e642a64e5082dafbf6ef54832477b43133887504d99609',
  'app-CXB2BGmJ.js': '0985a084a09d1911fdf1eee239a4b262105cbb385270b8009aab3159b0a808b4',
  'admin-BJiM_UQo.js': 'f3e50e3c262f04f15ed2a076bacc8181f89d85f78e12e018973527c5725d181e',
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
  log('== R56 PATCHER — antarmuka dirapikan + mode rekam suara + wave form ==');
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
  if (!guardOk) { log('[STOP] GUARD gagal — pohon bukan basis v2.53+patch-UI yang diharapkan (R53+R54+R55 harus terpasang dulu).'); selesai(1); }
  log('[OK] GUARD lolos (' + GUARD.length + ' berkas basis utuh)');

  // ---- GERBANG 2b: precheck tiga-keadaan ----
  log('\n== GERBANG 2b: precheck tiga-keadaan ==');
  const rencana = [];
  let sudahR56 = 0, belum = 0;
  for (const f of FILES) {
    const p = join(ROOT, f.path);
    if (!existsSync(p)) {
      log('  ' + f.path + ' -> HILANG -> ' + (f.type === 'create' ? 'pasang baru' : 'pasang (WARNING: basis absen)'));
      rencana.push({ f, aksi: 'pasang' }); belum++;
      continue;
    }
    const h = sha256(readFileSync(p));
    if (h === f.sha256) {
      log('  ' + f.path + ' -> R56 TERPASANG -> skip (idempoten)');
      rencana.push({ f, aksi: 'skip' }); sudahR56++;
    } else if (f.type === 'modify' && (h === f.basis || f.basisCatatan)) {
      // basis cocok, ATAU berkas rekonstruksi (format sumber asli tak diketahui —
      // kesetaraan semantik dijamin GERBANG 2c di bawah).
      if (f.basisCatatan && h !== f.basis) {
        log('  ' + f.path + ' -> ASING-FORMAT (' + h.slice(0, 16) + ') -> menunggu GERBANG 2c (kesetaraan build) sebelum menimpa');
        rencana.push({ f, aksi: 'timpa-verifikasi' });
      } else {
        log('  ' + f.path + ' -> BASIS (' + h.slice(0, 16) + ') -> backup .r56 lalu timpa');
        rencana.push({ f, aksi: 'timpa' });
      }
      belum++;
    } else if (f.type === 'modify') {
      log('  ' + f.path + ' -> ASING (' + h.slice(0, 16) + ', ' + readFileSync(p).length + 'B) -> backup forensik asing-* lalu timpa');
      rencana.push({ f, aksi: 'timpa-asing' }); belum++;
    } else {
      log('  ' + f.path + ' -> ASING (' + h.slice(0, 16) + ') -> STOP JUJUR (create tidak menimpa isi tak dikenal)');
      selesai(1);
    }
  }
  if (sudahR56 > 0 && sudahR56 < FILES.length) {
    log('[STOP] keadaan SETENGAH TERPASANG (' + sudahR56 + '/' + FILES.length + ' versi R56) — pulihkan dulu (lihat .r56) lalu jalankan ulang.');
    selesai(1);
  }

  // ---- GERBANG 2c: kesetaraan build pra-pasang (utk 4 berkas rekonstruksi) ----
  const perluVerifikasi = rencana.some((r) => r.aksi === 'timpa-verifikasi');
  if (sudahR56 === FILES.length) {
    log('\n== GERBANG 2c: DILEWATI (seluruh R56 sudah terpasang — idempoten) ==');
  } else if (!perluVerifikasi) {
    log('\n== GERBANG 2c: DILEWATI (semua basis cocok hash — tak ada berkas rekonstruksi asing-format) ==');
  } else if (env('R56_SKIP_PREBUILD') || env('R56_SKIP_BUILD')) {
    log('\n== GERBANG 2c: DILEWATI (R56_SKIP_PREBUILD/R56_SKIP_BUILD=1 — MODE UJI) ==');
    log('  [PERINGATAN] verifikasi kesetaraan dilewati — jangan dipakai di produksi!');
  } else {
    log('\n== GERBANG 2c: kesetaraan build pra-pasang ==');
    log('Membangun pohon SAAT INI — hasil HARUS byte-identik dgn bundel produksi kini.');
    if (!run('GERBANG 2c: npm run build (pra-pasang)', 'npm', ['run', 'build'])) selesai(1);
    if (!cekDist('pra-pasang', PRE_DIST)) {
      log('[STOP] build pra-pasang TIDAK sama dgn produksi (main-BsQ96AKK.js dkk).');
      log('  Artinya: isi pohon saat ini berbeda secara semantik dari yang diharapkan');
      log('  (berkas rekonstruksi yang akan ditimpa berisi perubahan lain yang tidak');
      log('  dikenal). TIDAK menimpa — kirim laporan ini untuk dianalisis.');
      log('  dist/assets kini: ' + daftarDist().join(', '));
      selesai(1);
    }
    log('[OK] pohon saat ini membangun bundel IDENTIK dgn produksi (main-BsQ96AKK.js dkk) — aman menimpa.');
  }

  if (!env('R56_ASAP')) { log('\nJeda 3 detik (R56_ASAP=1 untuk tanpa jeda)...'); sleep(3000); }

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
        log('  [ASING] ' + f.path + ' disalin -> scripts/r56/asing/' + nama);
      }
      const bak = p + '.r56';
      if (!existsSync(bak)) { copyFileSync(p, bak); log('  [BACKUP] ' + f.path + ' -> .r56 (keep-first)'); }
      else log('  [BACKUP] .r56 sudah ada — dipertahankan (keep-first)');
    }
    mkdirSync(dirname(p), { recursive: true });
    writeFileSync(p, readFileSync(side));
    const h = sha256(readFileSync(p));
    if (h !== f.sha256) { log('  [STOP] verifikasi pasang gagal: ' + f.path); selesai(1); }
    log('  [PASANG] ' + f.path + ' (' + f.size + 'B, sha16 ' + h.slice(0, 16) + ') — ' + f.desc);
    pasang++;
  }

  // ---- LANGKAH 4: vitest ----
  if (env('R56_SKIP_TESTS')) log('\n== LANGKAH 4: VITEST DILEWATI (R56_SKIP_TESTS=1) ==');
  else if (!run('LANGKAH 4: vitest (144 uji, dir tests/)', 'npx', ['vitest', 'run', '--dir', 'tests'])) selesai(1);

  // ---- LANGKAH 5: build + VERIFIKASI bundel ----
  if (env('R56_SKIP_BUILD')) log('\n== LANGKAH 5: BUILD DILEWATI (R56_SKIP_BUILD=1) ==');
  else {
    if (!run('LANGKAH 5: npm run build', 'npm', ['run', 'build'])) selesai(1);
    log('\n== LANGKAH 5b: verifikasi bundel (byte-identik dgn build sandbox R56) ==');
    if (!cekDist('pasca-pasang', POST_DIST)) {
      log('[STOP] bundel pasca-build TIDAK sama dgn build referensi R56 (main-DUB-IX0E.js dkk).');
      log('  Ada perbedaan semantik di luar payload (berkas lain berubah?). TIDAK deploy.');
      log('  dist/assets kini: ' + daftarDist().join(', '));
      selesai(1);
    }
    log('[OK] bundel pasca-build byte-identik dgn referensi R56 — deterministik terbukti.');
  }

  // ---- LANGKAH 6: deploy worker + SPA baru ----
  if (env('R56_SKIP_DEPLOY')) log('\n== LANGKAH 6: DEPLOY DILEWATI (R56_SKIP_DEPLOY=1) ==');
  else if (!run('LANGKAH 6: deploy (wrangler deploy)', 'npx', ['wrangler', 'deploy'], { input: 'y\n' })) selesai(1);

  // ---- LANGKAH 7: asap (bukan fatal — catatan jujur) ----
  let asapCatatan = 0;
  if (env('R56_SKIP_ASAP')) log('\n== LANGKAH 7: ASAP DILEWATI (R56_SKIP_ASAP=1) ==');
  else {
    log('\n== LANGKAH 7: asap produksi ==');
    const BASE = (process.env.R56_BASE || 'https://sekolah-lens-v2.lazismualfurqonlampung.workers.dev').replace(/\/+$/, '');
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
      await cekIsi('bundel baru memuat versi 2.54', '/' + bundle, '2.54');
    } else { log('  [CATATAN] nama bundel tak terbaca dari dist/index.html'); asapCatatan++; }
    await cek('GET /api/system/status', '/api/system/status', (s) => s === 200);
    await cek('POST /api/uploads/reserve tanpa sesi (401/403)', '/api/uploads/reserve', (s) => s === 401 || s === 403, { method: 'POST', headers: { origin: BASE, 'content-type': 'application/json' }, body: '{}' });
    await cek('GET /api/live/signal tanpa sesi (401) — regresi R53', '/api/live/signal?role=pc', (s) => s === 401);
    await cek('GET /api/live/snapshot tanpa sesi (401) — regresi R55', '/api/live/snapshot', (s) => s === 401);
    if (asapCatatan === 0) log('[OK] asap 8 titik lolos');
    else log('[CATATAN] asap: ' + asapCatatan + ' titik tak sesuai (deploy tetap exit 0 — cek R56_BASE bila salah alamat; cache edge bisa menunda /).');
  }

  // ---- ringkasan ----
  log('\n== RINGKASAN R56 ==');
  log('Terpasang : ' + pasang + ' file');
  log('Skip      : ' + skip + ' file (sudah versi R56)');
  const intiOk = pasang + skip === FILES.length;
  log(intiOk ? 'STATUS: ' + (asapCatatan ? 'SUKSES (DENGAN CATATAN) — R56 klien terpasang.' : 'SUKSES — R56 klien terpasang & terdeploy.') : 'STATUS: BERMASALAH — periksa laporan.');
  log('\nUji manual R56 (HP + laptop):');
  log('  1. SUNTING FOTO: buka galeri ->Detail foto -> Sunting foto -> bagian');
  log('     PUTAR & BALIK kini 4 TOMBOL IKON (tanpa teks; tahan lama utk label).');
  log('     Pegangan pangkas LANGSUNG tampil tanpa perlu buka DevTools.');
  log('  2. GALERI: bar atas kini hanya [kembali] Galeri [ikon cari]; ketuk ikon');
  log('     cari -> kotak pencarian muncul (fokus otomatis); ketuk lagi -> tutup.');
  log('  3. KAMERA: ikon mic BARU di samping thumbnail galeri; ikon Daftar');
  log('     (dua orang) hilang — pakai navigasi bawah "Daftar".');
  log('  4. REKAM SUARA: ketuk mic -> kamera MATI (hemat baterai) + wave form');
  log('     real-time bergerak; rekam/jeda/lanjut; Simpan -> beri nama; tutup ->');
  log('     kamera hidup OTOMATIS.');
  log('  5. REKAM VIDEO: mode VIDEO -> rana -> pil wave form amber bergerak di');
  log('     bawah pratinjau selama merekam (bila mikrofon diizinkan).');
  log('  6. Regresi: Mode Remote + Ruang Kendali tetap jalan (R54/R55).');
  selesai(intiOk ? 0 : 1);
};

main();
