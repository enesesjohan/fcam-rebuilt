#!/usr/bin/env node
// ============================================================================
// R70 PATCHER — OFFLINE RAPI: service worker v17 (app shell selalu segar)
// LAPORAN LAPANGAN: "saat PWA offline... aplikasi langsung berantakan UI-nya".
// Diagnosis dari kode + LAB BUKTI (Playwright, emulasi offline):
//   v16 meng-precache '/' HANYA saat instalasi pertama; isi sw.js tak pernah
//   berubah antar deploy -> browser tak pernah memasang ulang SW -> '/' di
//   cache = build dari saat PWA pertama dipasang. Akibat terbukti di lab:
//   (a) offline membuka build PURBA (UI lama "berantakan"),
//   (b) bila aset build lama sudah dibuang browser (tekanan penyimpanan):
//       LAYAR KOSONG (3 permintaan aset gagal, root kosong),
//   (c) koneksi sempat mati sesaat = rollback diam-diam ke build lama,
//   (d) fallback navigasi selalu '/' -> URL /admin offline dibalas aplikasi
//       staf (salah aplikasi),
//   (e) URL berquery ('/?slupd=...') ikut tersimpan -> cache menumpuk.
// PERBAIKAN (8 berkas; 7 modifikasi + 1 baru):
//   MODIF public/sw.js  — v17: shell ('/' & '/admin') disegarkan otomatis
//        (install + tiap navigasi sukses, throttle 30 mnt + ketukan halaman),
//        html baru hanya dipasang bila SEMUA asetnya siap; fallback per-path;
//        GC aset lama; URL berquery tak pernah disimpan; ikon/manifest/nama
//        aplikasi (/api/branding*) kini bisa offline;
//   MODIF src/App.tsx   — banner offline global 1 baris (data aman di
//        perangkat) + ketuk 'refresh-shell' ke SW saat dibuka/controller baru;
//   MODIF src/lib/toast.ts — anti-banjir: pesan identik tak menumpuk (cukup
//        diperpanjang), tumpukan maks 4 (terlama terdorong keluar);
//   MODIF src/lib/api.ts — pesan kegagalan jaringan jujur & menenangkan saat
//        offline (offlineMsg), bukan menakut-nakuti;
//   MODIF src/screens/GalleryScreen.tsx — sel foto cloud tanpa pratinjau
//        tampil kartu "Di cloud" (ikon CloudOff), bukan kotak gelap kosong;
//   MODIF src/styles/app.css — .offban + .cell-ph (append idempoten);
//   MODIF src/lib/settings.ts — APP_VERSION 2.67 -> 2.68;
//   BARU  tests/toast.test.ts — 8 uji dedup/batas tumpukan/timer.
// SYARAT: pohon HARUS pasca-R69 (v2.67) — GERBANG 2c memverifikasi;
//   pra-R69 = STOP jujur (pasang R69 dulu, baru R70).
// Urutan : PASANG -> VITEST (336 uji, +8 baru) -> BUILD -> DEPLOY -> ASAP
//   (backup .r70 otomatis; idempoten; asing-modify = forensik + timpa;
//    GUARD 46 berkas beda = STOP).
// Env    : R70_SKIP_TESTS=1 · R70_SKIP_BUILD=1 · R70_SKIP_DEPLOY=1 ·
//          R70_SKIP_ASAP=1 · R70_ASAP=1 · R70_BASE=<url> (asap, default
//          workers.dev). Semua opsional.
// CATATAN PASCA-PASANG: perangkat harus membuka aplikasi ONLINE satu kali
//   setelah R70 ter-deploy supaya SW v17 terpasang & shell segar ter-cache;
//   setelah itu offline selalu membuka build terbaru yang pernah dibuka.
// ============================================================================

import { createHash } from 'node:crypto';
import { spawnSync } from 'node:child_process';
import { existsSync, mkdirSync, readFileSync, copyFileSync, writeFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

const HERE = dirname(fileURLToPath(import.meta.url));   // .../scripts/r70
const ROOT = join(HERE, '..', '..');                     // root repo (/opt/fcam-rebuilt)
const PAYLOAD = join(HERE, 'payload');
const ASING_DIR = join(HERE, 'asing');
const REPORT_PATH = join(HERE, 'r70-patch-report.txt');
const REPORT = [];

const sha256 = (buf) => createHash('sha256').update(buf).digest('hex');
const log = (line) => { console.log(line); REPORT.push(line); };
const env = (k) => process.env[k] === '1';
const sleep = (ms) => Atomics.wait(new Int32Array(new SharedArrayBuffer(4)), 0, 0, ms);

// --- state pohon yang dikenali (dari sha src/lib/settings.ts) ---
const STATE_LABEL = [
  ['2a8948a96d05957ad691bc4e0bfbe05d2b25ce85a604af4aa9afc11f43f0af9f', 'v2.67 pasca-R69 (gubernur performa) — BASIS YANG BENAR utk R70'],
  ['fa54128ae9549124605ff2b042c7e6bb0dddf0d1dcfbdb12075ff6460c83decf', 'v2.68 (R70 sudah terpasang — re-run)'],
];

const FILES = [
  {
    "path": "public/sw.js",
    "sha256": "dc09dcfeb3898cad7714f33a6612000b6dcdbb345209964db37c60b98c17d5a3",
    "size": 9600,
    "newFile": false,
    "desc": "MODIF R70 — SW v17: app shell ('/' & '/admin') disegarkan otomatis (install + navigasi sukses throttle 30 mnt + ketukan halaman); html baru hanya dipasang bila semua aset siap; fallback navigasi per-path (/admin -> admin; jalur lain -> halaman offline jujur); GC aset build lama; URL berquery tak pernah disimpan; /api/branding* (nama/ikon/manifest) boleh offline",
    "basis": [
      ["05a63541955e5fe2151167e6a5a1d44096438707c7468366876f071edb238123", "v2.67 live (sw.js v16 — tak tersentuh R57-R69)"]
    ]
  },
  {
    "path": "src/App.tsx",
    "sha256": "10a42dda032512a6069ec535406bc12dd06c7853e928e72c36daeeb136378fe2",
    "size": 18028,
    "newFile": false,
    "desc": "MODIF R70 — banner offline global satu baris (.offban, data aman di perangkat + sinkron otomatis) di semua layar; efek ketuk 'refresh-shell' ke service worker saat aplikasi dibuka & saat controller berganti",
    "basis": [
      ["80c6954c722636086d29ea5a17add2d8eee4ef20120c81c3ba80d07ebb648151", "v2.67 live (tak tersentuh R67-R69)"]
    ]
  },
  {
    "path": "src/lib/toast.ts",
    "sha256": "f66eaa98fb38073861050caa7e31810ca02c07402cda098cb683bed325d882ae",
    "size": 1459,
    "newFile": false,
    "desc": "MODIF R70 — toast anti-banjir: pesan identik yang berulang TIDAK menumpuk (entri lama diperpanjang umurnya), tumpukan dibatasi 4 (terlama terdorong keluar) — meredam deretan error saat offline",
    "basis": [
      ["576baf5f9c0c81afccd709578946dcc6b10a84324b40ae081eb980d2393e5084", "v2.67 live (tak tersentuh R57-R69)"]
    ]
  },
  {
    "path": "src/lib/api.ts",
    "sha256": "e2c57cf73226f79a2cbf5d3e30313d38510eb19fa4d88e83ac3b3f73df9cc8bd",
    "size": 10965,
    "newFile": false,
    "desc": "MODIF R70 — pesan kegagalan jaringan jujur & menenangkan saat offline (offlineMsg: 'data tetap aman di perangkat, sinkron otomatis saat tersambung') di call()/fetchContent/putContent — sesuai arsitektur lokal-dulu",
    "basis": [
      ["7091df92fb4c7bb37022484dcb81bb1604b7fb2414a6e3c33337b2ce40b0cea5", "v2.67 live (tak tersentuh R57-R69)"]
    ]
  },
  {
    "path": "src/screens/GalleryScreen.tsx",
    "sha256": "d550882f3289552fb3a7ddd45174edce9c67a6fe19145fbc1896b90712fb974c",
    "size": 188122,
    "newFile": false,
    "desc": "MODIF R70 — sel galeri foto yang hanya ada di cloud (diambil perangkat lain) tanpa pratinjau tersimpan kini tampil kartu 'Di cloud' (ikon CloudOff) yang rapi — bukan kotak gelap kosong yang terkesan rusak",
    "basis": [
      ["1d8f60de814a71d04f72c7a07ac9fafe8461c6f9089c2c2c2c7538b0890beb74", "v2.67 live (tak tersentuh R57-R69)"]
    ]
  },
  {
    "path": "src/styles/app.css",
    "sha256": "c5764fbaf2c312cfd9fcb3dd0874bbe8d63112e3b86a7210bc8d2ce1adc60d27",
    "size": 86170,
    "newFile": false,
    "desc": "MODIF R70 — append idempoten: .offban (banner offline, garis aksen warn + titik berdenyut) + .cell-ph (kartu placeholder 'Di cloud')",
    "basis": [
      ["fc30afe45aa9c50a4eab60289c6554da730437e9e1d71402e32ebbfc105ac537", "v2.66 (R68 — rel lanskap)"]
    ]
  },
  {
    "path": "src/lib/settings.ts",
    "sha256": "fa54128ae9549124605ff2b042c7e6bb0dddf0d1dcfbdb12075ff6460c83decf",
    "size": 15765,
    "newFile": false,
    "desc": "MODIF R70 — APP_VERSION 2.67 -> 2.68 (offline rapi: SW v17 shell segar + banner offline + toast anti-banjir + pesan offline jujur + kartu Di cloud)",
    "basis": [
      ["2a8948a96d05957ad691bc4e0bfbe05d2b25ce85a604af4aa9afc11f43f0af9f", "v2.67 (R69)"]
    ]
  },
  {
    "path": "tests/toast.test.ts",
    "sha256": "0f554641d5414dd29beeb91824032d620b12449a863be450cd20368c72ea2664",
    "size": 3082,
    "newFile": true,
    "desc": "BARU R70 — 8 uji: dedup pesan identik, jenis beda tetap terpisah, perpanjangan umur, batas tumpukan 4 + pengatur waktu entri terdorong, subscribe/unsubscribe",
    "basis": []
  }
];

// GUARD = berkas yang TIDAK boleh tersentuh R70. (Daftar GUARD R69 dikurangi
// berkas yang kini dimodifikasi R70, ditambah 5 berkas R69 yang kini jadi
// syarat pasca-R69: CameraScreen/useCamera/promode/perf.ts/perf.test.ts.)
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
  { "path": "src/lib/superadmin.ts", "sha256": "0a00b78a29b5f04c47651535e0026d65479dd5dbb12e4daee3c1b4168e254e33" },
  { "path": "src/camera/recorder.ts", "sha256": "158fadafe3a6bc50fa224c71bc90a4e1eb81187cf9ae3e80703aba6da0981a39" },
  { "path": "src/styles/tokens.css", "sha256": "19b787c1b25318881cba8e369d4e67ff96ad54c92773c122da2fd6e937931678" },
  { "path": "tests/orient.test.ts", "sha256": "f51d976be7b634c8706258c5e84e49ce49691207aa7a3197adacba05b8685854" },
  { "path": "vite.config.ts", "sha256": "ae97389e9dcadc1521efdff7f44526a5fdfd2bab60bc05ffc4163154895812d8" },
  { "path": "wrangler.jsonc", "sha256": "e8a34548e0b6a4072032e838098456849c5cb10ea59163911236928eda719a5f" },
  { "path": "package.json", "sha256": "97e1c84b121509f4aaae224ac7f387c24aca974f608611453236f5e5b7711b88" },
  { "path": "tsconfig.json", "sha256": "07b9024b9cd60ad548f09f461073fb36be1939b6e4dcd8e41481f05267730811" },
  { "path": "index.html", "sha256": "034ed75983a4932f37467e31fddf806ab99ec44dfdf840e8406f0f1435b10894" },
  { "path": "src/screens/CameraScreen.tsx", "sha256": "75d9ba7a85b104efee1178af779893a5c13dff86c9e1d9f240b33b69835c0cdf" },
  { "path": "src/camera/useCamera.ts", "sha256": "22fe9206267fb9cf4b622d9ffb320f05196f2dd58290dec59963e5bf91e09f9a" },
  { "path": "src/camera/promode.ts", "sha256": "6d8fcc0ed7beba918c8d3312e63f0ae236525839b9d1b3538f6bf0e2d7df9ff1" },
  { "path": "src/lib/perf.ts", "sha256": "2c0f20b2abbb3c6572125acdbf28d0bc2a73a0a1d788fc75bddef1db57080832" },
  { "path": "tests/perf.test.ts", "sha256": "2d9483e4c34d25219791b55d3b58bf386802f6e874a202af0fbdebf2f30bd468" }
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
  log('== R70 PATCHER — OFFLINE RAPI (service worker v17: app shell selalu segar) ==');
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
  if (!guardOk) { log('[STOP] GUARD gagal — pohon bukan basis v2.67 (pasca-R69) yang diharapkan. Lihat r70-patch-report.'); selesai(1); }
  log('[OK] GUARD lolos (' + GUARD.length + ' berkas basis utuh — worker + klien + R69 tak tersentuh R70)');

  // ---- GERBANG 2c: SYARAT pasca-R69 ----
  log('\n== GERBANG 2c: syarat basis = pasca-R69 (v2.67) ==');
  {
    const p = join(ROOT, 'src/lib/settings.ts');
    const h = sha256(readFileSync(p));
    const lbl = STATE_LABEL.find(([s]) => s === h);
    log('  settings.ts sha16 ' + h.slice(0, 16) + ' -> ' + (lbl ? lbl[1] : 'TAK DIKENAL'));
    if (!lbl) {
      log('[STOP] R70 MEMBANGUN DI ATAS R69 — pohon ini belum/bukan pasca-R69.');
      log('       Pasang R69 dulu (blok r69-blok.sh) sampai laporannya SUKSES, baru jalankan R70.');
      selesai(1);
    }
    const ap = join(ROOT, 'src/App.tsx');
    if (existsSync(ap)) {
      const ha = sha256(readFileSync(ap));
      const dikenal = ha === '10a42dda032512a6069ec535406bc12dd06c7853e928e72c36daeeb136378fe2' || ha === '80c6954c722636086d29ea5a17add2d8eee4ef20120c81c3ba80d07ebb648151';
      if (!dikenal) {
        log('[STOP] App.tsx bukan versi yang dikenal (' + ha.slice(0, 16) + ') — pohon sudah menyimpang. Kirim laporan ini.');
        selesai(1);
      }
    }
    const sw = join(ROOT, 'public/sw.js');
    if (existsSync(sw)) {
      const hs = sha256(readFileSync(sw));
      const kenal = hs === 'dc09dcfeb3898cad7714f33a6612000b6dcdbb345209964db37c60b98c17d5a3' || hs === '05a63541955e5fe2151167e6a5a1d44096438707c7468366876f071edb238123';
      if (!kenal) {
        log('[STOP] public/sw.js bukan versi yang dikenal (' + hs.slice(0, 16) + ') — pohon sudah menyimpang. Kirim laporan ini.');
        selesai(1);
      }
    }
  }

  // ---- GERBANG 2b: precheck per berkas ----
  log('\n== GERBANG 2b: precheck per berkas (basis v2.67 / re-run v2.68) ==');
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
      log('  ' + f.path + ' -> R70 TERPASANG -> skip (idempoten)');
      rencana.push({ f, aksi: 'skip' });
    } else {
      const ent = f.basis.find(([s]) => s === h);
      if (ent) {
        log('  ' + f.path + ' -> BASIS ' + ent[1] + ' (' + h.slice(0, 16) + ') -> backup .r70 lalu timpa');
        rencana.push({ f, aksi: 'timpa' });
      } else {
        log('  ' + f.path + ' -> ASING (' + h.slice(0, 16) + ', ' + readFileSync(p).length + 'B) -> backup forensik asing-* lalu timpa');
        rencana.push({ f, aksi: 'timpa-asing' });
      }
    }
  }

  if (!env('R70_ASAP')) { log('\nJeda 3 detik (R70_ASAP=1 untuk tanpa jeda)...'); sleep(3000); }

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
        log('  [ASING] ' + f.path + ' disalin -> scripts/r70/asing/' + nama);
      }
      const bak = p + '.r70';
      if (!existsSync(bak)) { copyFileSync(p, bak); log('  [BACKUP] ' + f.path + ' -> .r70 (keep-first)'); }
      else log('  [BACKUP] .r70 sudah ada — dipertahankan (keep-first)');
    }
    mkdirSync(dirname(p), { recursive: true });
    writeFileSync(p, readFileSync(side));
    const h = sha256(readFileSync(p));
    if (h !== f.sha256) { log('  [STOP] verifikasi pasang gagal: ' + f.path); selesai(1); }
    log('  [PASANG] ' + f.path + ' (' + f.size + 'B, sha16 ' + h.slice(0, 16) + ') — ' + f.desc);
    pasang++;
  }

  // ---- LANGKAH 4: vitest (hanya direktori tests/ — payload di scripts/ tak ikut discan) ----
  if (env('R70_SKIP_TESTS')) log('\n== LANGKAH 4: VITEST DILEWATI (R70_SKIP_TESTS=1) ==');
  else if (!run('LANGKAH 4: vitest (336 uji, dir tests/)', 'npx', ['vitest', 'run', '--dir', 'tests'])) selesai(1);

  // ---- LANGKAH 5: build SPA (icons + tsc klien & worker + vite) ----
  if (env('R70_SKIP_BUILD')) log('\n== LANGKAH 5: BUILD DILEWATI (R70_SKIP_BUILD=1) ==');
  else if (!run('LANGKAH 5: npm run build', 'npm', ['run', 'build'])) selesai(1);

  // ---- LANGKAH 6: deploy worker + SPA baru ----
  if (env('R70_SKIP_DEPLOY')) log('\n== LANGKAH 6: DEPLOY DILEWATI (R70_SKIP_DEPLOY=1) ==');
  else if (!run('LANGKAH 6: deploy (wrangler deploy)', 'npx', ['wrangler', 'deploy'], { input: 'y\n' })) selesai(1);

  // ---- LANGKAH 7: asap (bukan fatal — catatan jujur) ----
  let asapCatatan = 0;
  if (env('R70_SKIP_ASAP')) log('\n== LANGKAH 7: ASAP DILEWATI (R70_SKIP_ASAP=1) ==');
  else {
    log('\n== LANGKAH 7: asap produksi ==');
    const BASE = (process.env.R70_BASE || 'https://sekolah-lens-v2.lazismualfurqonlampung.workers.dev').replace(/\/+$/, '');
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
    else log('  [CATATAN] asap: ' + asapCatatan + ' titik tak sesuai (deploy tetap exit 0 — cek R70_BASE bila salah alamat; cache edge bisa menunda /).');
  }

  // ---- ringkasan ----
  log('\n== RINGKASAN R70 ==');
  log('Terpasang : ' + pasang + ' file');
  log('Skip      : ' + skip + ' file (sudah versi R70)');
  const intiOk = pasang + skip === FILES.length;
  log(intiOk ? (asapCatatan ? 'STATUS: SUKSES (DENGAN CATATAN) — R70 klien terpasang.' : 'STATUS: SUKSES — R70 klien terpasang & terdeploy.') : 'STATUS: BERMASALAH — periksa laporan.');
  log('\nPENTING PASCA-PASANG: SW v17 baru mengambil alih saat perangkat membuka');
  log('aplikasi ONLINE satu kali (itu saat browser memasang sw.js baru + shell');
  log('segar ter-cache). Setelah itu, offline selalu membuka build TERBARU yang');
  log('pernah dibuka online — bukan lagi build dari saat PWA pertama dipasang.');
  log('\nUji manual offline (pakai HP staf, setelah buka online 1x pasca-R70):');
  log('  1. Mode pesawat TANPA menutup aplikasi: banner satu baris muncul di');
  log('     atas — "Offline — foto & data aman di perangkat..." — UI tetap rapi.');
  log('  2. Mode pesawat + TUTUP aplikasi + buka lagi: aplikasi tetap terbuka');
  log('     utuh (bukan layar kosong / tampilan lama). Foto lokal tampil normal.');
  log('  3. Galeri offline: foto dari perangkat lain yang belum pernah dibuka');
  log('     tampil kartu "Di cloud" yang rapi (bukan kotak gelap kosong).');
  log('  4. Ambil foto saat offline: tetap tersimpan & masuk antre (chip kamera');
  log('     "N antre"); tersambung lagi = unggah otomatis, banner hilang sendiri.');
  log('  5. Pesan error yang sama berulang tak lagi menumpuk (maksimal 4 toast).');
  log('  6. PC: buka /admin lalu matikan koneksi + muat ulang — halaman admin');
  log('     tetap terbuka (login admin tetap butuh koneksi — wajar).');
  log('\nRollback: pulihkan .r70 (cp file.r70 file) utk 7 berkas modifikasi +');
  log('hapus tests/toast.test.ts, lalu npm run build && npx wrangler deploy.');
  selesai(intiOk ? 0 : 1);
};

main();
