#!/usr/bin/env node
// ============================================================================
// R64 PATCHER — BATCH 6d: SUPER ADMIN LINTAS WORKSPACE (FITUR 4/5 — TERAKHIR)
// FITUR (permintaan user; jawaban desain #5 copy scope EVERYTHING + #6 SATU
//   akun super admin):
//   SATU akun super admin (kolom admins.super, D1 0019, dipromosikan lewat
//   scripts/make-super-admin.mjs BARU — akun lain otomatis jadi admin biasa)
//   dapat: (a) MEMBUKA tab Media di /admin — melihat daftar media SEMUA
//   workspace (grid thumbnail + filter folder + penampil media asli:
//   foto/video dgn Range/audio), dan (b) MENYALIN berkas LINTAS WORKSPACE
//   scope EVERYTHING — semua jenis (foto/video/audio) + seluruh metadata
//   (anak/kelas/project/catatan/nama bersama/nama file/waktu ambil) ikut;
//   berkas FISIK BARU di tujuan (id & r2_key baru, version 1, thumbnail ikut
//   disalin); kuota TUJUAN yang dibebani (bukan sumber); folder tujuan
//   opsional; sumber tidak tersentuh. Maks 10 berkas / 250 MB per permintaan
//   (sama dgn salin staf). Setiap penyalinan TERCATAT di log aktivitas
//   (admin_cross_copy, tergabung ke workspace tujuan).
// ADMIN BIASA TETAP TERKUNCI: requireSuper → 403 super_required; footer
//   privasi lama dipertahankan utk admin biasa ("tidak dapat melihat foto
//   anak") — hanya dilonggarkan utk SATU akun super. Gerbang perangkat R63
//   tidak berlaku di rute admin (konsol admin = halaman web PC lembaga).
// SERVER: D1 0019 (ALTER admins +super DEFAULT 0 = semua admin lama jadi
//   admin biasa — zero behavior change sampai dipromosikan), supercopy.ts
//   (MURNI bebas siklus, teruji), adminmedia.ts (5 rute super), admin.ts
//   (getAdmin +super, requireSuper, respons login/session +super),
//   index.ts (+adminMediaRoutes), photocopy.ts (export copyMedia/copyThumb
//   lintas-akun).
// KLIEN: AdminApp tab 'media' (super-only): pemilih ws sumber + filter
//   folder, grid thumbnail centang + Muat lagi, panel salin (ws + folder
//   tujuan + konfirmasi), penampil media + buka tab baru; superadmin.ts
//   (pembantu murni teruji); admin.css (.amedia); settings.ts 2.61 -> 2.62.
// BERKAS: 12 (6 modify + 6 create).
// Basis : produksi kini = v2.61 (R63). GUARD 66 = GUARD R63 51 − 3 (kini
//   dimodif R64: index.ts, admin.css, AdminApp.tsx) + 18 final-R63.
//   CATATAN: worker/src/admin.ts TIDAK ada di GUARD manapun (celah historis
//   sejak R51 — isi tak pernah berubah sejak itu; hash basis dihitung segar
//   & terverifikasi silang 2 sumber independen).
// POST  : build akhir HARUS byte-identik dgn build sandbox R64
//   (main-C3Uekrzi.js dkk; app-DIDuDv14.js & app-CZFsTFfe.css TETAP SAMA
//   dgn R63 — bukti nol sentuhan aplikasi staf).
// URUTAN: PASANG -> VITEST(292) -> BUILD(+VERIFY) -> MIGRASI D1 0019
//   (SEBELUM deploy; gagal = AUTO-RETRY 1× setelah 8 dtk — pelajaran 7403
//   transient di R63 — lalu STOP pra-deploy, worker lama tetap hidup,
//   nol downtime) -> DEPLOY -> ASAP (22 titik).
// Env   : R64_SKIP_TESTS=1 · R64_SKIP_BUILD=1 · R64_SKIP_MIGRASI=1 ·
//         R64_SKIP_DEPLOY=1 · R64_SKIP_ASAP=1 · R64_ASAP=1 · R64_BASE=<url>.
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
const REPORT_PATH = join(HERE, 'r64-patch-report.txt');
const REPORT = [];

const sha256 = (buf) => createHash('sha256').update(buf).digest('hex');
const log = (line) => { console.log(line); REPORT.push(line); };
const env = (k) => process.env[k] === '1';
const sleep = (ms) => Atomics.wait(new Int32Array(new SharedArrayBuffer(4)), 0, 0, ms);

const FILES = [
  {
    "path": "worker/src/supercopy.ts",
    "type": "create",
    "sha256": "2ef70303a2f94c315012a85179e0fcd1f4c388a4944d601c67dd35445cfacc53",
    "size": 5558,
    "desc": "BARU — logika super admin MURNI (bebas siklus, pola gate.ts): parseCrossCopyBody (validasi bentuk + uuid + dedupe + max 10), crossCopyTotal (batas 250 MB), buildCopiedRow (scope EVERYTHING: seluruh metadata ikut, perangkat jadi Salinan admin, version 1), isSuper"
  },
  {
    "path": "worker/src/adminmedia.ts",
    "type": "create",
    "sha256": "fdda45a8c3e85fc6f8db2050c55e07f8842fd76c849cd19776a82f520a783194",
    "size": 12767,
    "desc": "BARU — 5 rute super admin: GET photos (paginasi + filter folder), GET folders, GET thumb (R2/gudang malas), GET content (mediaGetSmart + Range utk video), POST /api/admin/cross-copy (kuota tujuan atomik + refund + checkRate + audit admin_cross_copy)"
  },
  {
    "path": "worker/migrations/0019_super_admin.sql",
    "type": "create",
    "sha256": "cb37ec0627a433a45d6a27a9b8e4d3294e6a55516705fe5a99638a0e0997c720",
    "size": 482,
    "desc": "BARU — ALTER admins +super INTEGER DEFAULT 0 (semua admin lama otomatis jadi admin biasa; zero behavior change pra-promote)"
  },
  {
    "path": "src/lib/superadmin.ts",
    "type": "create",
    "sha256": "0a00b78a29b5f04c47651535e0026d65479dd5dbb12e4daee3c1b4168e254e33",
    "size": 3316,
    "desc": "BARU — pembantu murni klien: adminThumbUrl/adminContentUrl, mediaKindLabel, parseSuperSession (toleran bentuk lama = false), crossCopySummary, selectedBytes, folderPathLabel (bertingkat + guard siklus)"
  },
  {
    "path": "tests/superadmin.test.ts",
    "type": "create",
    "sha256": "f6ae2b6bcbbc8b51e4f48f8e990f819182aab5c82a9c05d73ad2b3d23b8ba96d",
    "size": 10423,
    "desc": "BARU — 23 uji: parseCrossCopyBody (7), crossCopyTotal (2), buildCopiedRow (4), isSuper (1), klien label/URL (2), parseSuperSession (3), ringkasan & pilihan (4)"
  },
  {
    "path": "scripts/make-super-admin.mjs",
    "type": "create",
    "sha256": "107bf6af253d0e72601cc1cc1017936e5ad96ce53c97460dc0444725af5ce1ba",
    "size": 3587,
    "desc": "BARU — jadikan SATU akun super admin (upsert super=1 + demote lain super=0; hash PBKDF2 persis admin.ts; baca PIN_PEPPER .dev.vars; --remote utk Cloudflare)"
  },
  {
    "path": "worker/src/admin.ts",
    "type": "modify",
    "sha256": "66e15ffb52c2833890d7d05540d133af96bdc0a08f04295eaddf01c96e3f1bd5",
    "size": 29521,
    "desc": "MODIF — getAdmin +kolom super, requireSuper baru (403 super_required), login SELECT+respons super, session respons super (tab Media)",
    "basis": "f5b6a0e7afd46c53063095d5ee62019eb3d6945a3519024eb5798c22248d503a",
    "basisSize": 0,
    "from": "r63pristine/tar R60 (R51-final — tak tersentuh R52-R63)"
  },
  {
    "path": "worker/src/index.ts",
    "type": "modify",
    "sha256": "cbe463680ae52cedb57b00ba698f1e692877f87b7db1cc5aa95769fe25df02ce",
    "size": 5269,
    "desc": "MODIF — daftar adminMediaRoutes setelah adminSystemRoutes (nol konflik pola rute)",
    "basis": "51db438043fcff607eea8e770f20d7092a25348290ae5bd745aa8e20d774e7ec",
    "basisSize": 0,
    "from": "GUARD R63"
  },
  {
    "path": "worker/src/photocopy.ts",
    "type": "modify",
    "sha256": "8f1c001b33fd430b7518553751157860f0245883896de882d7af067a373b59aa",
    "size": 8773,
    "desc": "MODIF — export copyMedia (dipakai adminmedia) + copyThumb LINTAS-AKUN (srcAcc,srcId,dstAcc,dstId); pemakaian salin-staf tak berubah (akun sama dua kali)",
    "basis": "2508d82b4c43245b809b95ed257edd0f7c2d1d18f8b47746ea0c3dd9ef25064c",
    "basisSize": 0,
    "from": "payload R63"
  },
  {
    "path": "src/admin/AdminApp.tsx",
    "type": "modify",
    "sha256": "d996dee2e45cfc201f9599a9e08ef017ec5ce919f338d159468eb9b202a2c6a4",
    "size": 69544,
    "desc": "MODIF — tab Media super-only: pemilih ws + filter folder, grid thumbnail centang + Muat lagi, panel salin (ws+folder tujuan), penampil media (img/video/audio + metadata + buka tab baru), AUDIT_LABEL + admin_cross_copy, footer privasi diperbarui",
    "basis": "1d1d6acc78884585488f1304a65e611690ba46d533d6fcef46107ab6da4aea32",
    "basisSize": 0,
    "from": "GUARD R63"
  },
  {
    "path": "src/admin/admin.css",
    "type": "modify",
    "sha256": "1579910d047d6810fc70695129f9a38d9728a168eb0dd1cb59517f71138ad851",
    "size": 6259,
    "desc": "MODIF — blok R64: .amedia-grid (auto-fill 118px), .amedia-cell (+.sel, centang absolut), .amedia-name, .amedia-audio, .amedia-bar, .amedia-view (media maks 62vh)",
    "basis": "d031f2a779c14c1555705d520e98ce4c5e3f1699f7a24936814b850244b25274",
    "basisSize": 0,
    "from": "GUARD R63"
  },
  {
    "path": "src/lib/settings.ts",
    "type": "modify",
    "sha256": "4b43ecb06ec31a89d5812b982bc4310d9150b5b081ba6418a5e14866f5bf6ce4",
    "size": 13530,
    "desc": "MODIF — APP_VERSION 2.61 -> 2.62 + komentar R64",
    "basis": "9002a0fb35b2078f623af719019a389c2bfdc3906a20f7ed0d69c59c3d19c4bf",
    "basisSize": 0,
    "from": "payload R63"
  }
];

// GUARD 66: berkas produksi R63 yang tak boleh tersentuh R64
// (GUARD R63 51 − 3 yang kini dimodif + 18 final-R63 dari payload R63).
const GUARD = [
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
  },
  {
    "path": "worker/src/gate.ts",
    "sha256": "e7cd77bf7a7132d2257b2046168cff9fe289453d535445093135e963d21d513d"
  },
  {
    "path": "worker/migrations/0018_device_gate.sql",
    "sha256": "8b90edc42e54f019158bca1e6b5fbc0cefa95467ea2a512443ee3e2d17eda4d0"
  },
  {
    "path": "src/lib/devicegate.ts",
    "sha256": "02c546987b1adf208acf78aca7a2b203bf7311e7ebdce7ae21b37c6f56a3aba4"
  },
  {
    "path": "tests/gate.test.ts",
    "sha256": "6fc1c8a23c297721278b09ede6121dec4534c83ac5c0d89cf4cf4e161ca96084"
  },
  {
    "path": "worker/src/auth.ts",
    "sha256": "893a8fa51713b1bb9c7b85166f29426cc4335cb944ecfd711f7c9c09320e18c3"
  },
  {
    "path": "worker/src/data.ts",
    "sha256": "5c2ce6742fbd871a97dd1a13070eefd770ddee8cc933f7618994ed386b325f65"
  },
  {
    "path": "worker/src/uploads.ts",
    "sha256": "366a028b8befd69d843691d08e8835eef13d1de8ea78ed915952c9a56f1ed6eb"
  },
  {
    "path": "worker/src/folders.ts",
    "sha256": "be94897bd4a7ab683f76d379ece97ed78fb2648ae13aaa7ea7f89d14ffac5ff2"
  },
  {
    "path": "worker/src/sync.ts",
    "sha256": "42151c5e8456243256f47f6d109638cc9005b88f5d7e22946e1d36e4ac30d777"
  },
  {
    "path": "worker/src/shutter.ts",
    "sha256": "62cea0a3aa97364b2cfe572b484709785979ba72e1aed1a10557c3f73749c480"
  },
  {
    "path": "worker/src/live.ts",
    "sha256": "32c460c93622ccfba6dd64c9b8bca7f4507d45c32f7bc62a9618a3f68ec56a10"
  },
  {
    "path": "src/lib/api.ts",
    "sha256": "7091df92fb4c7bb37022484dcb81bb1604b7fb2414a6e3c33337b2ce40b0cea5"
  },
  {
    "path": "src/App.tsx",
    "sha256": "c33ff8940f287bd94953ac0fa9b2214f462c81e50f8ec4ca39b07a03440199e5"
  },
  {
    "path": "src/screens/AuthScreen.tsx",
    "sha256": "b83a13c4b91c66cfbd1e458011e5c5b02e6198319696f301971eccf7f57a12fa"
  },
  {
    "path": "src/screens/SettingsScreen.tsx",
    "sha256": "bbd7d180dec8c9cd0df0fbc71d5d3e3f9fb1f5cebef3bd3ff2b54a9d3a6d5d7d"
  },
  {
    "path": "src/screens/GalleryScreen.tsx",
    "sha256": "1d8f60de814a71d04f72c7a07ac9fafe8461c6f9089c2c2c2c7538b0890beb74"
  },
  {
    "path": "src/lib/sync.ts",
    "sha256": "3bb0ab27535f3f96a7d07e9711dae080859f601fae9e9573f13bf01628d255d0"
  },
  {
    "path": "src/styles/app.css",
    "sha256": "20572244841b65fb80ba41307da722696789db8c0c04a91ffc9b0bfe4138e135"
  }
];

// Bundel R64 (pasca-pasang) — build akhir HARUS menghasilkan ini byte-exact.
// app-DIDuDv14.js & app-CZFsTFfe.css TETAP IDENTIK dgn R63 (nol sentuhan
// aplikasi staf — bukti determinisme lintas ronde).
const POST_DIST = {
  "main-C3Uekrzi.js": "f97fcf5fdc61bd74d42496e68608b1b8a26c43d1ed9d8efbab53395798eeedca",
  "app-CZFsTFfe.css": "bdbb36b005a8a444823f4be975b759450734ee72977a4323dba27bd1ab9097b7",
  "app-DIDuDv14.js": "0985a084a09d1911fdf1eee239a4b262105cbb385270b8009aab3159b0a808b4",
  "admin-Dm-FQ8eQ.js": "cbbb709b0377fca0fca93057c98d692a07891f13a78d4c9bf0c3a44a7bcd88e3",
  "admin-tSQshaFy.css": "abfc01df28218e5053d2f85dbb3cbe87e39cd17ef2c9e3d08fbbee21ad680df0"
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
  log('== R64 PATCHER — batch 6d: super admin lintas workspace (lihat media semua workspace + salin EVERYTHING) ==');
  log('Root: ' + ROOT + (FOUND.root ? ' (deteksi ROBUST via ' + FOUND.via + ')' : ''));

  // ---- GERBANG 0: sanitas root ----
  log('\n== GERBANG 0: sanitas root ==');
  if (!FOUND.root) {
    log('[STOP] pohon sekolah-lens-v2 tidak ditemukan — ' + FOUND.via + '.');
    log('  Ekstrak r64-payload.tgz DI DALAM pohon: mkdir -p scripts/r64 && tar -xzf r64-payload.tgz -C scripts/r64');
    log('  lalu jalankan: node scripts/r64/r64_patch.mjs');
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
  if (!guardOk) { log('[STOP] GUARD gagal — pohon bukan basis v2.61 (R63) yang diharapkan. Pasang/jalankan R63 dulu bila belum.'); selesai(1); }
  log('[OK] GUARD lolos (' + GUARD.length + ' berkas basis utuh)');

  // ---- GERBANG 2b: precheck tiga-keadaan ----
  log('\n== GERBANG 2b: precheck tiga-keadaan ==');
  const rencana = [];
  let sudahR64 = 0, belum = 0;
  for (const f of FILES) {
    const p = join(ROOT, f.path);
    if (!existsSync(p)) {
      if (f.type === 'create') { log('  ' + f.path + ' -> belum ada (create) -> pasang'); rencana.push({ f, aksi: 'pasang' }); belum++; }
      else { log('  ' + f.path + ' -> HILANG -> pasang (WARNING: basis absen — R63 harusnya terpasang)'); rencana.push({ f, aksi: 'pasang' }); belum++; }
      continue;
    }
    const h = sha256(readFileSync(p));
    if (h === f.sha256) {
      log('  ' + f.path + ' -> R64 TERPASANG -> skip (idempoten)');
      rencana.push({ f, aksi: 'skip' }); sudahR64++;
    } else if (f.type === 'modify' && h === f.basis) {
      log('  ' + f.path + ' -> BASIS R63 (' + h.slice(0, 16) + ') -> backup .r64 lalu timpa');
      rencana.push({ f, aksi: 'timpa' }); belum++;
    } else if (f.type === 'modify') {
      log('  ' + f.path + ' -> ASING (' + h.slice(0, 16) + ', ' + readFileSync(p).length + 'B) -> backup forensik asing-* lalu timpa');
      rencana.push({ f, aksi: 'timpa-asing' }); belum++;
    } else {
      log('  ' + f.path + ' -> ASING (' + h.slice(0, 16) + ') -> STOP JUJUR (create tidak menimpa isi tak dikenal)');
      selesai(1);
    }
  }
  if (sudahR64 > 0 && sudahR64 < FILES.length) {
    log('[STOP] keadaan SETENGAH TERPASANG (' + sudahR64 + '/' + FILES.length + ' versi R64) — pulihkan dulu (lihat .r64) lalu jalankan ulang.');
    selesai(1);
  }

  if (!env('R64_ASAP')) { log('\nJeda 3 detik (R64_ASAP=1 untuk tanpa jeda)...'); sleep(3000); }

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
        log('  [ASING] ' + f.path + ' disalin -> scripts/r64/asing/' + nama);
      }
      const bak = p + '.r64';
      if (!existsSync(bak)) { copyFileSync(p, bak); log('  [BACKUP] ' + f.path + ' -> .r64 (keep-first)'); }
      else log('  [BACKUP] .r64 sudah ada — dipertahankan (keep-first)');
    }
    mkdirSync(dirname(p), { recursive: true });
    writeFileSync(p, readFileSync(side));
    const h = sha256(readFileSync(p));
    if (h !== f.sha256) { log('  [STOP] verifikasi pasang gagal: ' + f.path); selesai(1); }
    log('  [PASANG] ' + f.path + ' (' + f.size + 'B, sha16 ' + h.slice(0, 16) + ') — ' + f.desc);
    pasang++;
  }

  // ---- LANGKAH 4: vitest ----
  if (env('R64_SKIP_TESTS')) log('\n== LANGKAH 4: VITEST DILEWATI (R64_SKIP_TESTS=1) ==');
  else if (!run('LANGKAH 4: vitest (292 uji, dir tests/)', 'npx', ['vitest', 'run', '--dir', 'tests'])) selesai(1);

  // ---- LANGKAH 5: build + VERIFIKASI bundel ----
  if (env('R64_SKIP_BUILD')) log('\n== LANGKAH 5: BUILD DILEWATI (R64_SKIP_BUILD=1) ==');
  else {
    if (!run('LANGKAH 5: npm run build', 'npm', ['run', 'build'])) selesai(1);
    log('\n== LANGKAH 5b: verifikasi bundel (byte-identik dgn build sandbox R64) ==');
    if (!cekDist('pasca-pasang', POST_DIST)) {
      log('[STOP] bundel pasca-build TIDAK sama dgn referensi R64 (main-C3Uekrzi.js dkk).');
      log('  Ada perbedaan semantik di luar payload (berkas lain berubah?). TIDAK lanjut migrasi/deploy.');
      log('  dist/assets kini: ' + daftarDist().join(', '));
      selesai(1);
    }
    log('[OK] bundel pasca-build byte-identik dgn referensi R64 — deterministik terbukti.');
    log('     (app-DIDuDv14.js & app-CZFsTFfe.css identik dgn R63 = nol sentuhan aplikasi staf.)');
  }

  // ---- LANGKAH 6: migrasi D1 0019 (SEBELUM deploy + AUTO-RETRY pelajaran 7403) ----
  // 0019 = ALTER admins ADD super INTEGER NOT NULL DEFAULT 0. Semua admin lama
  // otomatis jadi admin biasa; zero behavior change sampai dipromosikan lewat
  // scripts/make-super-admin.mjs. wrangler melacak berkas migrasi -> apply
  // hanya menjalankan 0019; re-run = no-op. Gagal = AUTO-RETRY 1× (jeda 8 dtk
  // — pelajaran R63: error 7403 ternyata gangguan transient API Cloudflare),
  // lalu STOP pra-deploy (worker lama tetap hidup, nol downtime).
  if (env('R64_SKIP_MIGRASI')) log('\n== LANGKAH 6: MIGRASI D1 DILEWATI (R64_SKIP_MIGRASI=1) ==');
  else {
    let migOk = run('LANGKAH 6: migrasi D1 (0019 super admin — SEBELUM deploy)', 'npx', ['wrangler', 'd1', 'migrations', 'apply', 'sekolah-lens-v2', '--remote'], { input: 'y\n' });
    if (!migOk) {
      log('[CATATAN] migrasi gagal — pelajaran R63 (7403 = gangguan sesaat API Cloudflare): tunggu 8 dtk, COBA SEKALI LAGI...');
      sleep(8000);
      migOk = run('LANGKAH 6 (ulang): migrasi D1 (0019 super admin)', 'npx', ['wrangler', 'd1', 'migrations', 'apply', 'sekolah-lens-v2', '--remote'], { input: 'y\n' });
    }
    if (!migOk) {
      log('[STOP] migrasi D1 gagal 2x — deploy DIBATALKAN (worker lama tetap hidup, nol downtime).');
      log('  Diagnosis ala R63: npx wrangler whoami | npx wrangler d1 list | ulangi perintah migrasi manual.');
      selesai(1);
    }
  }

  // ---- LANGKAH 7: deploy worker + SPA baru ----
  if (env('R64_SKIP_DEPLOY')) log('\n== LANGKAH 7: DEPLOY DILEWATI (R64_SKIP_DEPLOY=1) ==');
  else if (!run('LANGKAH 7: deploy (wrangler deploy)', 'npx', ['wrangler', 'deploy'], { input: 'y\n' })) selesai(1);

  // ---- LANGKAH 8: asap (bukan fatal — catatan jujur) ----
  let asapCatatan = 0;
  if (env('R64_SKIP_ASAP')) log('\n== LANGKAH 8: ASAP DILEWATI (R64_SKIP_ASAP=1) ==');
  else {
    log('\n== LANGKAH 8: asap produksi ==');
    const BASE = (process.env.R64_BASE || 'https://sekolah-lens-v2.lazismualfurqonlampung.workers.dev').replace(/\/+$/, '');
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
    let bundle = '', cssBundle = '', admBundle = '', admCss = '';
    try {
      const html = readFileSync(join(ROOT, 'dist', 'index.html'), 'utf8');
      bundle = (html.match(/assets\/main-[\w-]+\.js/) || [])[0] || '';
      cssBundle = (html.match(/assets\/app-[\w-]+\.css/) || [])[0] || '';
      const adm = readFileSync(join(ROOT, 'dist', 'admin.html'), 'utf8');
      admBundle = (adm.match(/assets\/admin-[\w-]+\.js/) || [])[0] || '';
      admCss = (adm.match(/assets\/admin-[\w-]+\.css/) || [])[0] || '';
    } catch { /* dist tak terbaca */ }
    if (bundle) {
      await cek('GET /' + bundle + ' (bundel staf baru)', '/' + bundle, (s) => s === 200);
      await cekIsi('bundel staf memuat versi 2.62', '/' + bundle, '2.62');
      await cekIsi('bundel staf memuat gerbang perangkat (device_gate — regresi R63)', '/' + bundle, 'device_gate');
      await cekIsi('bundel staf memuat mode terbatas (banner — regresi R63)', '/' + bundle, 'Mode terbatas');
      await cekIsi('bundel staf memuat gerbang keyboard sentuh (pointer: coarse — regresi R62)', '/' + bundle, 'pointer: coarse');
    } else { log('  [CATATAN] nama bundel tak terbaca dari dist/index.html'); asapCatatan++; }
    if (cssBundle) {
      await cekIsi('CSS staf memuat banner gerbang (.gban — regresi R63)', '/' + cssBundle, 'gban');
      await cekIsi('CSS staf memuat gaya keyboard (.kbdk — regresi R62)', '/' + cssBundle, 'kbdk');
    } else { log('  [CATATAN] nama bundel CSS tak terbaca'); asapCatatan++; }
    if (admBundle) {
      await cek('GET /' + admBundle + ' (bundel admin baru)', '/' + admBundle, (s) => s === 200);
      await cekIsi('bundel admin memuat salin lintas workspace (cross-copy — R64)', '/' + admBundle, 'cross-copy');
      await cekIsi('bundel admin memuat tab Media (Media lintas workspace — R64)', '/' + admBundle, 'Media lintas workspace');
    } else { log('  [CATATAN] nama bundel admin tak terbaca dari dist/admin.html'); asapCatatan++; }
    if (admCss) {
      await cekIsi('CSS admin memuat grid media (.amedia — R64)', '/' + admCss, 'amedia');
    } else { log('  [CATATAN] nama CSS admin tak terbaca'); asapCatatan++; }
    await cek('GET /api/system/status', '/api/system/status', (s) => s === 200);
    await cek('GET /api/device/gate tanpa sesi (401) — regresi R63', '/api/device/gate', (s) => s === 401);
    await cek('GET /api/folders tanpa sesi (401) — regresi R22+R59', '/api/folders', (s) => s === 401);
    await cek('POST /api/uploads/reserve tanpa sesi (401/403)', '/api/uploads/reserve', (s) => s === 401 || s === 403, { method: 'POST', headers: { origin: BASE, 'content-type': 'application/json' }, body: '{}' });
    await cek('GET /api/live/signal tanpa sesi (401) — regresi R53', '/api/live/signal?role=pc', (s) => s === 401);
    await cek('GET /api/live/snapshot tanpa sesi (401) — regresi R55', '/api/live/snapshot', (s) => s === 401);
    // R64: rute super admin tertutup rapat tanpa sesi admin
    await cek('GET /api/admin/session tanpa sesi (401) — R64', '/api/admin/session', (s) => s === 401);
    await cek('GET /api/admin/workspaces/:id/photos tanpa sesi (401) — R64', '/api/admin/workspaces/00000000-0000-4000-8000-000000000000/photos', (s) => s === 401);
    await cek('GET /api/admin/workspaces/:id/folders tanpa sesi (401) — R64', '/api/admin/workspaces/00000000-0000-4000-8000-000000000000/folders', (s) => s === 401);
    await cek('POST /api/admin/cross-copy tanpa sesi (401) — R64', '/api/admin/cross-copy', (s) => s === 401, { method: 'POST', headers: { origin: BASE, 'content-type': 'application/json' }, body: '{}' });
    if (asapCatatan === 0) log('[OK] asap 22 titik lolos');
    else log('[CATATAN] asap: ' + asapCatatan + ' titik tak sesuai (deploy tetap exit 0 — cek R64_BASE bila salah alamat; cache edge bisa menunda /).');
  }

  // ---- ringkasan ----
  log('\n== RINGKASAN R64 ==');
  log('Terpasang : ' + pasang + ' file');
  log('Skip      : ' + skip + ' file (sudah versi R64)');
  log('Migrasi   : 0019_super_admin.sql (admins.super DEFAULT 0 — semua admin lama jadi admin biasa)');
  const intiOk = pasang + skip === FILES.length;
  log(intiOk ? 'STATUS: ' + (asapCatatan ? 'SUKSES (DENGAN CATATAN) — super admin lintas workspace terpasang.' : 'SUKSES — super admin lintas workspace terpasang & terdeploy.') : 'STATUS: BERMASALAH — periksa laporan.');
  log('\nLANGKAH PASCA-DEPLOY (sekali saja — jadikan SATU akun super admin):');
  log('  1. Di VPS: node scripts/make-super-admin.mjs admin SANDIBARU --remote');
  log('     (ganti SANDIBARU min 10 karakter; akun admin lain otomatis jadi biasa)');
  log('  2. Buka /admin -> masuk dgn akun itu -> tab "Media" muncul.');
  log('\nUji manual R64:');
  log('  1. TAB MEDIA: pilih workspace -> grid thumbnail tampil; klik gambar ->');
  log('     media asli terbuka (foto/video bisa diputar & digeser/audio).');
  log('  2. SALIN LINTAS: centang maks 10 berkas -> "Salin ke workspace lain..." ->');
  log('     pilih tujuan (+ folder opsional) -> Salin sekarang -> jumlah tersalin;');
  log('     cek di aplikasi staf workspace TUJUAN (foto baru muncul setelah sync).');
  log('  3. KUOTA: usedBytes workspace TUJUAN naik (tabel Workspace); sumber utuh.');
  log('  4. ADMIN BIASA: login dgn akun admin lain (make-admin.mjs) -> TIDAK ada');
  log('     tab Media; GET rute media admin => 403 super_required.');
  log('  5. LOG: tab Keamanan > log aktivitas -> "Salin lintas workspace (super');
  log('     admin)" tergabung ke workspace tujuan.');
  log('  6. BATAS: >10 berkas / >250 MB => ditolak dgn pesan; kuota tujuan');
  log('     kurang => 413 dgn nama workspace.');
  log('  7. Regresi: gerbang R63 (mode terbatas), keyboard R62, pinch R61,');
  log('     dual pane R60, admin memuat versi 2.62.');
  selesai(intiOk ? 0 : 1);
};

let pasang = 0, skip = 0;
main();
