#!/usr/bin/env node
// ============================================================================
// R63 PATCHER — BATCH 6c: GERBANG PERANGKAT (FITUR 3/5)
// FITUR (permintaan user; 6 jawaban desain final terserap):
//   Perangkat BARU wajib selesai diatur — nama perangkat sah (aturan panjang
//   DIRAHASIAKAN: hidup hanya di worker/src/gate.ts, tak pernah muncul di
//   respons/UI) + aplikasi (PWA) terpasang — sebelum boleh MENULIS
//   (unggah/ubah/hapus/PIN/folder/shutter/live). Selama belum: MODE TERBATAS =
//   galeri thumbnail KABUR + semua rute tulis 403 device_gate (worker-side)
//   + sesi tamu berbatas 3 MENIT (jawaban #2) — lewat waktu = 401
//   gate_expired & dikeluarkan otomatis. Berlaku SEMUA perangkat (jawaban #1:
//   bukan hanya layar sentuh — laptop/PC juga). Perangkat LAMA dikecualikan
//   permanen (jawaban #4: backfill 'legacy' dari sesi yang ada saat migrasi).
// SERVER (jawaban #3 "setuju semua" — semua aksi tulis digerbang):
//   - D1 0018: tabel device_gate (state legacy|ok|pending, name_ok, pwa_ok
//     lengket, label audit) + sessions.gate_ok (default 1 = sesi lama aman) +
//     sessions.gate_deadline (0 = tanpa batas = perilaku lama).
//   - requireWriteAuth dipasang di 16 rute POST/PUT/PATCH/DELETE staf:
//     children×2, activities×2, projects×2, photos PATCH/DELETE, uploads×4,
//     folders×4, thumb PUT, copy POST, shutter×2, live×4 + change-pin +
//     GET /api/photos/:id/content (media asli tertutup utk tamu).
//   - login/aktivasi membawa deviceName (nama PILIHAN staf; label UA hanya
//     tampilan admin) + pwaInstalled (standalone); rute baru GET/POST
//     /api/device/gate (status & lapor kemajuan; lolos => semua sesi
//     perangkat itu dibuka).
// KLIEN: devicegate.ts (store pola devicelock) + banner .gban di atas layar
//   (dua langkah + hitung mundur + Periksa ulang; teks tanpa angka aturan),
//   galeri .gated (blur CSS), kunci buka Detail, Simpan nama => lapor server,
//   auto-lapor saat berjalan terpasang, retryAll saat gerbang baru lolos,
//   sync: 403 device_gate => antrean aman lokal (upload_failed) & berhenti.
// BERKAS: 20 (16 modify + 4 create; create = gate.ts + 0018.sql +
//   devicegate.ts + gate.test.ts).
// Basis : produksi kini = v2.60 (R62). GUARD 51 = GUARD R62 57 − 9 (kini
//   dimodif R63) + 3 final-R62 (kbd.ts + kbd.test.ts + main.tsx).
// POST  : build akhir HARUS byte-identik dgn build sandbox R63
//   (main-378GyxXk.js dkk) sebelum migrasi & deploy.
// URUTAN: PASANG -> VITEST(269) -> BUILD(+VERIFY) -> MIGRASI D1 0018
//   (SEBELUM deploy — worker baru membaca kolom gate_ok/gate_deadline;
//   gagal migrasi = berhenti SEBELUM deploy, worker lama tetap hidup,
//   nol downtime) -> DEPLOY -> ASAP (13 titik).
// Env   : R63_SKIP_TESTS=1 · R63_SKIP_BUILD=1 · R63_SKIP_MIGRASI=1 ·
//         R63_SKIP_DEPLOY=1 · R63_SKIP_ASAP=1 · R63_ASAP=1 · R63_BASE=<url>.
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
const REPORT_PATH = join(HERE, 'r63-patch-report.txt');
const REPORT = [];

const sha256 = (buf) => createHash('sha256').update(buf).digest('hex');
const log = (line) => { console.log(line); REPORT.push(line); };
const env = (k) => process.env[k] === '1';
const sleep = (ms) => Atomics.wait(new Int32Array(new SharedArrayBuffer(4)), 0, 0, ms);

const FILES = [
  {
    "path": "worker/src/gate.ts",
    "type": "create",
    "sha256": "e7cd77bf7a7132d2257b2046168cff9fe289453d535445093135e963d21d513d",
    "size": 6065,
    "desc": "BARU — logika gerbang MURNI (bebas siklus): GATE_MS 3 mnt, nameOkOf (aturan panjang dirahasiakan — konstanta tak pernah dikirim ke klien), resolveGate (insert/legacy/pending/naik-turun status; pwa_ok lengket), sessionGate (pass ikut sesi + hint dua langkah), assertWriteAllowed (403 device_gate)"
  },
  {
    "path": "worker/migrations/0018_device_gate.sql",
    "type": "create",
    "sha256": "8b90edc42e54f019158bca1e6b5fbc0cefa95467ea2a512443ee3e2d17eda4d0",
    "size": 2189,
    "desc": "BARU — tabel device_gate (state legacy|ok|pending) + backfill LEGACY semua perangkat yang sudah punya sesi (jawaban #4) + sessions.gate_ok default 1 (sesi lama aman) + sessions.gate_deadline"
  },
  {
    "path": "src/lib/devicegate.ts",
    "type": "create",
    "sha256": "02c546987b1adf208acf78aca7a2b203bf7311e7ebdce7ae21b37c6f56a3aba4",
    "size": 3119,
    "desc": "BARU — store status gerbang klien (pola devicelock): setGate/clearGate/refreshGate/reportGate + gateHints (teks langkah TANPA angka aturan)"
  },
  {
    "path": "tests/gate.test.ts",
    "type": "create",
    "sha256": "6fc1c8a23c297721278b09ede6121dec4534c83ac5c0d89cf4cf4e161ca96084",
    "size": 8782,
    "desc": "BARU — 23 uji: konstanta & nama, transisi resolveGate (legacy/naik/turun/lengket), sessionGate (fail-closed), assertWriteAllowed 403 + ANTI-BOCOR (pesan tanpa digit), toko klien & hint"
  },
  {
    "path": "worker/src/auth.ts",
    "type": "modify",
    "sha256": "893a8fa51713b1bb9c7b85166f29426cc4335cb944ecfd711f7c9c09320e18c3",
    "size": 18022,
    "basis": "a65cbdf71d4818ffcae43f48ef4c209ee86c4521c2c0929be58c592834fd851e",
    "basisSize": 0,
    "from": "tar R60",
    "desc": "MODIF — getAuth +gate_ok/gate_deadline (lewat batas => 401 gate_expired), createSession +gateOk (deadline 3 mnt), login/aktivasi +deviceName/pwaInstalled & respons gate, rute GET/POST /api/device/gate (lolos => semua sesi device dibuka), change-pin digerbang, logout tahan gate_expired, requireWriteAuth baru"
  },
  {
    "path": "worker/src/data.ts",
    "type": "modify",
    "sha256": "5c2ce6742fbd871a97dd1a13070eefd770ddee8cc933f7618994ed386b325f65",
    "size": 20035,
    "basis": "8cd9e5c4788c07bec3eca0ba27cc3284c81d329f20f396a664fc271a0fbd248d",
    "basisSize": 0,
    "from": "tar R60",
    "desc": "MODIF — requireWriteAuth di 8 rute tulis (children/activities/projects ×2 + PATCH/DELETE photos) + GET /content media asli ditutup utk tamu (assertWriteAllowed)"
  },
  {
    "path": "worker/src/uploads.ts",
    "type": "modify",
    "sha256": "366a028b8befd69d843691d08e8835eef13d1de8ea78ed915952c9a56f1ed6eb",
    "size": 16264,
    "basis": "1931f4d70cd9fa99f12589e44cf01eea762959bc83b25289854a9a52fc496a62",
    "basisSize": 0,
    "from": "tar R60",
    "desc": "MODIF — requireWriteAuth di 4 rute (reserve/content/finalize/cancel) — jepretan perangkat terbatas ditolak server, data aman lokal"
  },
  {
    "path": "worker/src/folders.ts",
    "type": "modify",
    "sha256": "be94897bd4a7ab683f76d379ece97ed78fb2648ae13aaa7ea7f89d14ffac5ff2",
    "size": 11827,
    "basis": "4e4df2a623194265c3e645f50cb5e635024e03d6a0b9c1e066b36a1313b320c8",
    "basisSize": 0,
    "from": "GUARD R62",
    "desc": "MODIF — requireWriteAuth di 4 rute (buat/ubah/hapus folder + pindah foto)"
  },
  {
    "path": "worker/src/sync.ts",
    "type": "modify",
    "sha256": "42151c5e8456243256f47f6d109638cc9005b88f5d7e22946e1d36e4ac30d777",
    "size": 5173,
    "basis": "f9d8cafb54fd4d511529ddb1b2c1dd0204be67f1f2b1792563fa57923b79dd4d",
    "basisSize": 0,
    "from": "tar R60",
    "desc": "MODIF — PUT thumbnail digerbang (requireWriteAuth)"
  },
  {
    "path": "worker/src/photocopy.ts",
    "type": "modify",
    "sha256": "2508d82b4c43245b809b95ed257edd0f7c2d1d18f8b47746ea0c3dd9ef25064c",
    "size": 8159,
    "basis": "8aa86c6082421ec3bca513e8d42921585acf9050f52049b2db5fc7afa8e1535f",
    "basisSize": 0,
    "from": "tar R60",
    "desc": "MODIF — POST salin fisik digerbang (requireWriteAuth)"
  },
  {
    "path": "worker/src/shutter.ts",
    "type": "modify",
    "sha256": "62cea0a3aa97364b2cfe572b484709785979ba72e1aed1a10557c3f73749c480",
    "size": 4133,
    "basis": "48846bd3cc1c4d847f7a58f29f3cabd999867fa661071f8984ae2169103b9c3d",
    "basisSize": 0,
    "from": "GUARD R62",
    "desc": "MODIF — POST perintah jepret + POST pratinjau digerbang"
  },
  {
    "path": "worker/src/live.ts",
    "type": "modify",
    "sha256": "32c460c93622ccfba6dd64c9b8bca7f4507d45c32f7bc62a9618a3f68ec56a10",
    "size": 8573,
    "basis": "3c3420cd50c1386ef9ab41c837d3d8bfcd1c55fca12dbc739ef05cb8e7396593",
    "basisSize": 0,
    "from": "GUARD R62",
    "desc": "MODIF — POST hello/signal/snapshot/bye digerbang (mode terbatas tidak bersiar)"
  },
  {
    "path": "src/lib/api.ts",
    "type": "modify",
    "sha256": "7091df92fb4c7bb37022484dcb81bb1604b7fb2414a6e3c33337b2ce40b0cea5",
    "size": 10144,
    "basis": "600f86e44e2220bc8c3e6158dbcb6379a524971991d3275ad2a40da5b7f94824",
    "basisSize": 0,
    "from": "GUARD R62",
    "desc": "MODIF — GateInfo + login/aktivasi bawa deviceName/pwaInstalled & respons gate + deviceGate()/deviceGateReport()"
  },
  {
    "path": "src/App.tsx",
    "type": "modify",
    "sha256": "c33ff8940f287bd94953ac0fa9b2214f462c81e50f8ec4ca39b07a03440199e5",
    "size": 14220,
    "basis": "2beaa0f723e6c5794c6c41d0238b5d8f37138cb8f61f7669144b3295494822af",
    "basisSize": 0,
    "from": "GUARD R62",
    "desc": "MODIF — langganan gerbang: banner GateBanner di atas layar (dua langkah + hitung mundur + Periksa ulang), hitung mundur => keluar otomatis + toast, auto-lapor saat berjalan terpasang, retryAll saat gerangan baru lolos, clearGate saat keluar"
  },
  {
    "path": "src/screens/AuthScreen.tsx",
    "type": "modify",
    "sha256": "b83a13c4b91c66cfbd1e458011e5c5b02e6198319696f301971eccf7f57a12fa",
    "size": 6673,
    "basis": "7569b05fca5f1a62eb5a8b0f9f5667f7c2978ff55acf83d869a566d53305fb76",
    "basisSize": 0,
    "from": "GUARD R62",
    "desc": "MODIF — login/aktivasi mengirim deviceName (nama pilihan staf) + pwaInstalled (standalone); setGate sebelum masuk"
  },
  {
    "path": "src/screens/SettingsScreen.tsx",
    "type": "modify",
    "sha256": "bbd7d180dec8c9cd0df0fbc71d5d3e3f9fb1f5cebef3bd3ff2b54a9d3a6d5d7d",
    "size": 47548,
    "basis": "baa185c69817c16a98c3b63b767b35aacf4c0a35b1ba255c6eb09b38d83ffcaa",
    "basisSize": 0,
    "from": "GUARD R62",
    "desc": "MODIF — Simpan nama perangkat kini MELAPOR ke server (hasil gerbang langsung); panel status mode terbatas + tombol Periksa ulang; catatan pengecualian utk perangkat lama"
  },
  {
    "path": "src/screens/GalleryScreen.tsx",
    "type": "modify",
    "sha256": "1d8f60de814a71d04f72c7a07ac9fafe8461c6f9089c2c2c2c7538b0890beb74",
    "size": 187975,
    "basis": "e20be20d4a22eca34e446535355f77804aed840e2342111e119e91b37d3076a3",
    "basisSize": 0,
    "from": "GUARD R62",
    "desc": "MODIF — akar layar kelas .gated (CSS blur thumbnail) + openDetail intersepsi (toast mode terbatas); semua jalur buka Detail & Quick Look konsisten"
  },
  {
    "path": "src/lib/sync.ts",
    "type": "modify",
    "sha256": "3bb0ab27535f3f96a7d07e9711dae080859f601fae9e9573f13bf01628d255d0",
    "size": 16436,
    "basis": "7d3801dfc0a6836b758680a2e374cf2bf4dae9aea90848d26135035260d5d848",
    "basisSize": 0,
    "from": "GUARD R62",
    "desc": "MODIF — 403 device_gate saat reserve => foto aman lokal (upload_failed + pesan) & hentikan putaran antrean (bukan spam 403)"
  },
  {
    "path": "src/styles/app.css",
    "type": "modify",
    "sha256": "20572244841b65fb80ba41307da722696789db8c0c04a91ffc9b0bfe4138e135",
    "size": 80284,
    "basis": "2ec770ee5e5c151fbd0be97b2c716b57949d76ab00e22a307b32dbdfc7cbdfb7",
    "basisSize": 0,
    "from": "payload R62",
    "desc": "MODIF — blok R63: .gated blur 14px (cell + img), banner .gban (kuning, kolom layar, tanpa menutupi), panel .gpanel Pengaturan"
  },
  {
    "path": "src/lib/settings.ts",
    "type": "modify",
    "sha256": "9002a0fb35b2078f623af719019a389c2bfdc3906a20f7ed0d69c59c3d19c4bf",
    "size": 13232,
    "basis": "cd27f7d83fc7606774f6df5238983694ba786a5bdfb91fd28bb8c660b29b826e",
    "basisSize": 0,
    "from": "payload R62",
    "desc": "MODIF — APP_VERSION 2.60 -> 2.61"
  }
];

// GUARD 51: berkas produksi R62 yang tak boleh tersentuh R63
// (GUARD R62 57 − 9 yang kini dimodif + 3 final-R62: kbd.ts, kbd.test.ts, main.tsx).
const GUARD = [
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
    "path": "src/components/Sidebar.tsx",
    "sha256": "94888de0a69c7eb84240ac755ede40aac2c3c17e0bae373315d0a584654bc229"
  },
  {
    "path": "src/components/BottomNav.tsx",
    "sha256": "e1c6fe92ca8848b2313050fb4c216c36c46ec6b66e3c4d3f133ecfd4b498116c"
  },
  {
    "path": "src/screens/ReviewScreen.tsx",
    "sha256": "5efdd77ad5447976b780fbca662484fa29f8cbd7c5108b0f6eb449a3d8f9adb0"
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
    "path": "src/lib/kbd.ts",
    "sha256": "c047541abb7c3591d6c2b52d0bf012718a08ae5a793a3090f64eafecb14a7db2"
  },
  {
    "path": "tests/kbd.test.ts",
    "sha256": "3e37dfd161b2633116fa09288b2e405e23c27b358c36ddec5a1b260779245777"
  },
  {
    "path": "src/main.tsx",
    "sha256": "ca7703dc03e0bce88380fdfadb4c81f0685c31d758e64d8498d86f4f04563136"
  }
];

// Bundel R63 (pasca-pasang) — build akhir HARUS menghasilkan ini byte-exact.
const POST_DIST = {
  "main-378GyxXk.js": "bb0d42e3bbf907f9fadbf758bc88cf9850c36bed90d94863eff4f1efec521f68",
  "app-CZFsTFfe.css": "bdbb36b005a8a444823f4be975b759450734ee72977a4323dba27bd1ab9097b7",
  "app-DIDuDv14.js": "0985a084a09d1911fdf1eee239a4b262105cbb385270b8009aab3159b0a808b4",
  "admin-DUKwI6a2.js": "6eee61a9d9b84208552ea8a39bebe8651236a58b53f9dbc3dfe6ef91a6fcbd23",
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
  log('== R63 PATCHER — batch 6c: gerbang perangkat (nama sah + PWA sebelum boleh menulis) ==');
  log('Root: ' + ROOT + (FOUND.root ? ' (deteksi ROBUST via ' + FOUND.via + ')' : ''));

  // ---- GERBANG 0: sanitas root ----
  log('\n== GERBANG 0: sanitas root ==');
  if (!FOUND.root) {
    log('[STOP] pohon sekolah-lens-v2 tidak ditemukan — ' + FOUND.via + '.');
    log('  Ekstrak r63-payload.tgz DI DALAM pohon: mkdir -p scripts/r63 && tar -xzf r63-payload.tgz -C scripts/r63');
    log('  lalu jalankan: node scripts/r63/r63_patch.mjs');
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
  if (!guardOk) { log('[STOP] GUARD gagal — pohon bukan basis v2.60 (R62) yang diharapkan. Pasang/jalankan R62 dulu bila belum.'); selesai(1); }
  log('[OK] GUARD lolos (' + GUARD.length + ' berkas basis utuh)');

  // ---- GERBANG 2b: precheck tiga-keadaan ----
  log('\n== GERBANG 2b: precheck tiga-keadaan ==');
  const rencana = [];
  let sudahR63 = 0, belum = 0;
  for (const f of FILES) {
    const p = join(ROOT, f.path);
    if (!existsSync(p)) {
      if (f.type === 'create') { log('  ' + f.path + ' -> belum ada (create) -> pasang'); rencana.push({ f, aksi: 'pasang' }); belum++; }
      else { log('  ' + f.path + ' -> HILANG -> pasang (WARNING: basis absen — R62 harusnya terpasang)'); rencana.push({ f, aksi: 'pasang' }); belum++; }
      continue;
    }
    const h = sha256(readFileSync(p));
    if (h === f.sha256) {
      log('  ' + f.path + ' -> R63 TERPASANG -> skip (idempoten)');
      rencana.push({ f, aksi: 'skip' }); sudahR63++;
    } else if (f.type === 'modify' && h === f.basis) {
      log('  ' + f.path + ' -> BASIS R62 (' + h.slice(0, 16) + ') -> backup .r63 lalu timpa');
      rencana.push({ f, aksi: 'timpa' }); belum++;
    } else if (f.type === 'modify') {
      log('  ' + f.path + ' -> ASING (' + h.slice(0, 16) + ', ' + readFileSync(p).length + 'B) -> backup forensik asing-* lalu timpa');
      rencana.push({ f, aksi: 'timpa-asing' }); belum++;
    } else {
      log('  ' + f.path + ' -> ASING (' + h.slice(0, 16) + ') -> STOP JUJUR (create tidak menimpa isi tak dikenal)');
      selesai(1);
    }
  }
  if (sudahR63 > 0 && sudahR63 < FILES.length) {
    log('[STOP] keadaan SETENGAH TERPASANG (' + sudahR63 + '/' + FILES.length + ' versi R63) — pulihkan dulu (lihat .r63) lalu jalankan ulang.');
    selesai(1);
  }

  if (!env('R63_ASAP')) { log('\nJeda 3 detik (R63_ASAP=1 untuk tanpa jeda)...'); sleep(3000); }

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
        log('  [ASING] ' + f.path + ' disalin -> scripts/r63/asing/' + nama);
      }
      const bak = p + '.r63';
      if (!existsSync(bak)) { copyFileSync(p, bak); log('  [BACKUP] ' + f.path + ' -> .r63 (keep-first)'); }
      else log('  [BACKUP] .r63 sudah ada — dipertahankan (keep-first)');
    }
    mkdirSync(dirname(p), { recursive: true });
    writeFileSync(p, readFileSync(side));
    const h = sha256(readFileSync(p));
    if (h !== f.sha256) { log('  [STOP] verifikasi pasang gagal: ' + f.path); selesai(1); }
    log('  [PASANG] ' + f.path + ' (' + f.size + 'B, sha16 ' + h.slice(0, 16) + ') — ' + f.desc);
    pasang++;
  }

  // ---- LANGKAH 4: vitest ----
  if (env('R63_SKIP_TESTS')) log('\n== LANGKAH 4: VITEST DILEWATI (R63_SKIP_TESTS=1) ==');
  else if (!run('LANGKAH 4: vitest (269 uji, dir tests/)', 'npx', ['vitest', 'run', '--dir', 'tests'])) selesai(1);

  // ---- LANGKAH 5: build + VERIFIKASI bundel ----
  if (env('R63_SKIP_BUILD')) log('\n== LANGKAH 5: BUILD DILEWATI (R63_SKIP_BUILD=1) ==');
  else {
    if (!run('LANGKAH 5: npm run build', 'npm', ['run', 'build'])) selesai(1);
    log('\n== LANGKAH 5b: verifikasi bundel (byte-identik dgn build sandbox R63) ==');
    if (!cekDist('pasca-pasang', POST_DIST)) {
      log('[STOP] bundel pasca-build TIDAK sama dgn referensi R63 (main-378GyxXk.js dkk).');
      log('  Ada perbedaan semantik di luar payload (berkas lain berubah?). TIDAK lanjut migrasi/deploy.');
      log('  dist/assets kini: ' + daftarDist().join(', '));
      selesai(1);
    }
    log('[OK] bundel pasca-build byte-identik dgn referensi R63 — deterministik terbukti.');
  }

  // ---- LANGKAH 6: migrasi D1 0018 (SEBELUM deploy) ----
  // 0018 = CREATE device_gate + backfill legacy + ALTER sessions (+gate_ok
  // default 1 = SEMUA sesi lama dianggap lolos) + gate_deadline. wrangler
  // melacak berkas migrasi -> apply hanya menjalankan 0018; re-run = no-op.
  // Gagal migrasi = berhenti SEBELUM deploy (worker lama tetap hidup, nol
  // downtime, nol risiko kolom hilang).
  if (env('R63_SKIP_MIGRASI')) log('\n== LANGKAH 6: MIGRASI D1 DILEWATI (R63_SKIP_MIGRASI=1) ==');
  else if (!run('LANGKAH 6: migrasi D1 (0018 gerbang perangkat — SEBELUM deploy)', 'npx', ['wrangler', 'd1', 'migrations', 'apply', 'sekolah-lens-v2', '--remote'], { input: 'y\n' })) {
    log('[STOP] migrasi D1 gagal — deploy DIBATALKAN (worker lama tetap hidup, nol downtime).');
    selesai(1);
  }

  // ---- LANGKAH 7: deploy worker + SPA baru ----
  if (env('R63_SKIP_DEPLOY')) log('\n== LANGKAH 7: DEPLOY DILEWATI (R63_SKIP_DEPLOY=1) ==');
  else if (!run('LANGKAH 7: deploy (wrangler deploy)', 'npx', ['wrangler', 'deploy'], { input: 'y\n' })) selesai(1);

  // ---- LANGKAH 8: asap (bukan fatal — catatan jujur) ----
  let asapCatatan = 0;
  if (env('R63_SKIP_ASAP')) log('\n== LANGKAH 8: ASAP DILEWATI (R63_SKIP_ASAP=1) ==');
  else {
    log('\n== LANGKAH 8: asap produksi ==');
    const BASE = (process.env.R63_BASE || 'https://sekolah-lens-v2.lazismualfurqonlampung.workers.dev').replace(/\/+$/, '');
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
      await cekIsi('bundel baru memuat versi 2.61', '/' + bundle, '2.61');
      await cekIsi('bundel baru memuat gerbang perangkat (device_gate)', '/' + bundle, 'device_gate');
      await cekIsi('bundel baru memuat mode terbatas (banner)', '/' + bundle, 'Mode terbatas');
      await cekIsi('bundel baru memuat gerbang keyboard sentuh (pointer: coarse — regresi R62)', '/' + bundle, 'pointer: coarse');
    } else { log('  [CATATAN] nama bundel tak terbaca dari dist/index.html'); asapCatatan++; }
    if (cssBundle) {
      await cekIsi('CSS baru memuat banner gerbang (.gban)', '/' + cssBundle, 'gban');
      await cekIsi('CSS baru memuat gaya keyboard (.kbdk — regresi R62)', '/' + cssBundle, 'kbdk');
    } else { log('  [CATATAN] nama bundel CSS tak terbaca'); asapCatatan++; }
    await cek('GET /api/system/status', '/api/system/status', (s) => s === 200);
    await cek('GET /api/device/gate tanpa sesi (401) — gerbang R63', '/api/device/gate', (s) => s === 401);
    await cek('GET /api/folders tanpa sesi (401) — regresi R22+R59', '/api/folders', (s) => s === 401);
    await cek('POST /api/uploads/reserve tanpa sesi (401/403)', '/api/uploads/reserve', (s) => s === 401 || s === 403, { method: 'POST', headers: { origin: BASE, 'content-type': 'application/json' }, body: '{}' });
    await cek('GET /api/live/signal tanpa sesi (401) — regresi R53', '/api/live/signal?role=pc', (s) => s === 401);
    await cek('GET /api/live/snapshot tanpa sesi (401) — regresi R55', '/api/live/snapshot', (s) => s === 401);
    if (asapCatatan === 0) log('[OK] asap 13 titik lolos');
    else log('[CATATAN] asap: ' + asapCatatan + ' titik tak sesuai (deploy tetap exit 0 — cek R63_BASE bila salah alamat; cache edge bisa menunda /).');
  }

  // ---- ringkasan ----
  log('\n== RINGKASAN R63 ==');
  log('Terpasang : ' + pasang + ' file');
  log('Skip      : ' + skip + ' file (sudah versi R63)');
  log('Migrasi   : 0018_device_gate.sql (device_gate + sessions.gate_ok/gate_deadline; sesi & perangkat lama otomatis dikecualikan)');
  const intiOk = pasang + skip === FILES.length;
  log(intiOk ? 'STATUS: ' + (asapCatatan ? 'SUKSES (DENGAN CATATAN) — gerbang perangkat terpasang.' : 'SUKSES — gerbang perangkat terpasang & terdeploy.') : 'STATUS: BERMASALAH — periksa laporan.');
  log('\nUji manual R63 (HP Android BARU/dua-duanya + PC):');
  log('  PENTING: perangkat yang SUDAH dipakai (punya sesi sebelum deploy)');
  log('  otomatis DIKECUALIKAN — semua uji mode terbatas butuh perangkat baru');
  log('  (atau: hapus data situs / Incognito utk membuat device_id baru).');
  log('  1. MODE TERBATAS: Incognito + login (kode+PIN) tanpa nama perangkat');
  log('     => banner kuning "Mode terbatas" muncul di atas layar + hitung');
  log('     mundur 3:00; galeri KABUR (thumbnail samar); klik kartu => info');
  log('     "media hanya tampilan kabur".');
  log('  2. TULIS DIBLOKIR SERVER: jepret foto di mode terbatas => foto AMAN');
  log('     di perangkat (status gagal unggah dgn pesan gerbang), TIDAK naik');
  log('     ke cloud; hapus/ubah nama foto & folder juga ditolak.');
  log('  3. LANGKAH 1 — NAMA: Pengaturan > Identitas perangkat > tulis nama');
  log('     jelas (cth "HP Ustaz Ahmad - SMP") > Simpan => banner: langkah');
  log('     nama jadi CENTANG. (Pesan TIDAK pernah menyebut panjang minimum.)');
  log('  4. LANGKAH 2 — PASANG: menu browser > Pasang aplikasi / Tambahkan');
  log('     ke layar utama > buka aplikasi terpasang > "Periksa ulang" =>');
  log('     banner HILANG, galeri jelas, unggahan tertahan otomatis naik.');
  log('  5. TIMER: biarkan mode terbatas lewat 3 menit => otomatis KELUAR +');
  log('     pesan "Waktu pengaturan perangkat habis"; login lagi => jendela');
  log('     3 menit baru terbuka.');
  log('  6. PERANGKAT LAMA: HP/PC yang sudah dipakai sebelumnya => TIDAK ADA');
  log('     perubahan apa pun (banner tak muncul, tulis langsung jalan).');
  log('  7. PC/LAPTOP: sama seperti HP (jawaban #1) — Chrome/Edge: pasang via');
  log('     menu browser; Safari macOS: File > Tambah ke Dock. Firefox desktop');
  log('     TIDAK BISA memasang PWA => selalu mode terbatas (gunakan Chrome/Edge).');
  log('  8. Regresi: keyboard dalam aplikasi R62 (ketik nama perangkat => papan');
  log('     aplikasi muncul, viewport diam), pinch R61, dual pane R60, admin');
  log('     memuat versi 2.61.');
  selesai(intiOk ? 0 : 1);
};

let pasang = 0, skip = 0;
main();
