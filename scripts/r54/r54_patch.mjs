#!/usr/bin/env node
// ============================================================================
// R54 PATCHER — Live View: SISI HP (mode siar) — KLIEN MURNI
// BARU   : src/lib/livecast.ts            (WebRTC answerer + fallback snapshot
//                                         + tangga kualitas adaptif + wake lock)
// BARU   : tests/livecast.test.ts         (uji helper murni livecast)
// MODIF  : src/lib/api.ts                 (+6 endpoint live & precap,
//                                         shutterPending bawa id+form)
// MODIF  : src/screens/CameraScreen.tsx   (integrasi mode siar: pill status,
//                                         form remote satu-jepretan, precap)
// MODIF  : src/lib/settings.ts            (versi 2.51 -> 2.52)
// MODIF  : tests/compression.test.ts      (PERBAIKAN test usang sejak R40:
//                                         videoBps pindah ke profil video A/B/C)
// Basis  : v2.51 klien (SPA) + worker pasca-R53 — TANPA migrasi, TANPA ubah
//          worker (GUARD 29 berkas, termasuk 4 berkas R53).
// Urutan : PASANG -> VITEST -> BUILD (npm run build) -> DEPLOY -> ASAP.
// Env    : R54_SKIP_TESTS=1 · R54_SKIP_BUILD=1 · R54_SKIP_DEPLOY=1 ·
//          R54_SKIP_ASAP=1 · R54_ASAP=1 · R54_BASE=<url> (asap, default
//          workers.dev). Semua opsional.
// ============================================================================

import { createHash } from 'node:crypto';
import { spawnSync } from 'node:child_process';
import { existsSync, mkdirSync, readFileSync, copyFileSync, writeFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

const HERE = dirname(fileURLToPath(import.meta.url));   // .../scripts/r54
const ROOT = join(HERE, '..', '..');                     // root repo (/opt/fcam-rebuilt)
const PAYLOAD = join(HERE, 'payload');
const ASING_DIR = join(HERE, 'asing');
const REPORT_PATH = join(HERE, 'r54-patch-report.txt');
const REPORT = [];

const sha256 = (buf) => createHash('sha256').update(buf).digest('hex');
const log = (line) => { console.log(line); REPORT.push(line); };
const env = (k) => process.env[k] === '1';
const sleep = (ms) => Atomics.wait(new Int32Array(new SharedArrayBuffer(4)), 0, 0, ms);

const FILES = [
  {
    "path": "src/lib/livecast.ts",
    "type": "create",
    "sha256": "33aefabbcb62b20f09f4a619e41836fb6d867a4f3fa4d61e4a911b78f1d323bc",
    "size": 14667,
    "desc": "BARU — WebRTC answerer + fallback snapshot + tangga kualitas + wake lock"
  },
  {
    "path": "tests/livecast.test.ts",
    "type": "create",
    "sha256": "620255007516d058999aaee57044607319f9030c487e45d550922e604ae107d8",
    "size": 3363,
    "desc": "BARU — uji helper murni (clampRateMs/shouldStepDown/LADDER/castLabel)"
  },
  {
    "path": "src/lib/api.ts",
    "type": "modify",
    "sha256": "643409866987c4fbf76d10f005dc738ef19c82e3fc5cae7a109f3fcaf936c0eb",
    "size": 8592,
    "desc": "MODIF — +6 endpoint live & precap; shutterPending bawa id+form R53",
    "basis": "eb72fb0ae71e411b58f0d19b8ada5e185b18061ba54d9f4bb2907ea939f4a117",
    "basisSize": 7473
  },
  {
    "path": "src/screens/CameraScreen.tsx",
    "type": "modify",
    "sha256": "271bb44f3b2fd0e3f85f3fff53d70713ca649abce35280bf94f6b8ccf0d46363",
    "size": 52962,
    "desc": "MODIF — integrasi mode siar: LiveCast, pill status, form remote, precap",
    "basis": "3e83b8fd561b0a982aaef702390098587fd915d1c155783e02b9f945a51c2747",
    "basisSize": 49538
  },
  {
    "path": "src/lib/settings.ts",
    "type": "modify",
    "sha256": "5aa1da42dacc707c06d61553a673d0821a331c0d9078702af167063ac61176f1",
    "size": 11468,
    "desc": "MODIF — APP_VERSION 2.51 -> 2.52",
    "basis": "2252056af601f7f48b2bc4b3aafe5a28f76532b93d126fd6e8c92a1752b5a158",
    "basisSize": 11446
  },
  {
    "path": "tests/compression.test.ts",
    "type": "modify",
    "sha256": "53d61046d77105110c4edc9f588ad0e96b840e97fe2d801766a6867065b1e499",
    "size": 2634,
    "desc": "MODIF — perbaikan test usang sejak R40 (videoBps -> profil video A/B/C)",
    "basis": "4999b6ccda919e05a17a6d022043e0ec491f94b3234509fdcf04eb52d8d9646b",
    "basisSize": 2075
  }
];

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
    "path": "src/App.tsx",
    "sha256": "9b77d8b7f3bc5bccb068eb149289c21f14e60c557f146b5de06ffd88e406d888"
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
    "path": "src/screens/GalleryScreen.tsx",
    "sha256": "f421987e176b889adb3175b45308470f8c59d47a56af48dd78c47c13abc7e038"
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
    "path": "src/camera/useCamera.ts",
    "sha256": "bf41e1dbf6f3502e14759234a8c3edc340a1ca5dabb88ef0d24b317f67e49256"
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
    "path": "src/lib/photos.ts",
    "sha256": "332a50a51253c4e8cfd74f4207ad7bdbe95f3353a28506f354a477b6e5f0637f"
  },
  {
    "path": "src/lib/sync.ts",
    "sha256": "7d3801dfc0a6836b758680a2e374cf2bf4dae9aea90848d26135035260d5d848"
  },
  {
    "path": "src/lib/types.ts",
    "sha256": "5f64b170064d2938dfa063eeac4d3b3460e5d3d2a65585cbc74750b9462b9375"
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
    "path": "src/styles/app.css",
    "sha256": "c30592d7e7405bd933634dacbb1b28b9776007953aa199c328c798d664287f52"
  },
  {
    "path": "src/styles/tokens.css",
    "sha256": "19b787c1b25318881cba8e369d4e67ff96ad54c92773c122da2fd6e937931678"
  },
  {
    "path": "src/admin/AdminApp.tsx",
    "sha256": "1ebc96f3ec26906744e36815e1888f0fdaca5465f9fb9f7440277610d74fdc73"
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
  }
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
  log('== R54 PATCHER — live view sisi HP (mode siar) ==');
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
  if (!guardOk) { log('[STOP] GUARD gagal — pohon bukan basis v2.51+R53 yang diharapkan. Perbaiki/rollback dulu (lihat r53-patch-report / .r53).'); selesai(1); }
  log('[OK] GUARD lolos (' + GUARD.length + ' berkas basis utuh)');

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
      log('  ' + f.path + ' -> R54 TERPASANG -> skip (idempoten)');
      rencana.push({ f, aksi: 'skip' });
    } else if (f.type === 'modify' && h === f.basis) {
      log('  ' + f.path + ' -> BASIS v2.51 (' + h.slice(0, 16) + ') -> backup .r54 lalu timpa');
      rencana.push({ f, aksi: 'timpa' });
    } else if (f.type === 'modify') {
      log('  ' + f.path + ' -> ASING (' + h.slice(0, 16) + ', ' + readFileSync(p).length + 'B) -> backup forensik asing-* lalu timpa');
      rencana.push({ f, aksi: 'timpa-asing' });
    } else {
      log('  ' + f.path + ' -> ASING (' + h.slice(0, 16) + ', ' + readFileSync(p).length + 'B) -> STOP JUJUR (create tidak menimpa isi tak dikenal)');
      selesai(1);
    }
  }

  if (!env('R54_ASAP')) { log('\nJeda 3 detik (R54_ASAP=1 untuk tanpa jeda)...'); sleep(3000); }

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
        log('  [ASING] ' + f.path + ' disalin -> scripts/r54/asing/' + nama);
      }
      const bak = p + '.r54';
      if (!existsSync(bak)) { copyFileSync(p, bak); log('  [BACKUP] ' + f.path + ' -> .r54 (keep-first)'); }
      else log('  [BACKUP] .r54 sudah ada — dipertahankan (keep-first)');
    }
    mkdirSync(dirname(p), { recursive: true });
    writeFileSync(p, readFileSync(side));
    const h = sha256(readFileSync(p));
    if (h !== f.sha256) { log('  [STOP] verifikasi pasang gagal: ' + f.path); selesai(1); }
    log('  [PASANG] ' + f.path + ' (' + f.size + 'B, sha16 ' + h.slice(0, 16) + ') — ' + f.desc);
    pasang++;
  }

  // ---- LANGKAH 4: vitest (hanya direktori tests/ — payload di scripts/ tak ikut discan) ----
  if (env('R54_SKIP_TESTS')) log('\n== LANGKAH 4: VITEST DILEWATI (R54_SKIP_TESTS=1) ==');
  else if (!run('LANGKAH 4: vitest (112 uji, dir tests/)', 'npx', ['vitest', 'run', '--dir', 'tests'])) selesai(1);

  // ---- LANGKAH 5: build SPA (icons + tsc klien & worker + vite) ----
  if (env('R54_SKIP_BUILD')) log('\n== LANGKAH 5: BUILD DILEWATI (R54_SKIP_BUILD=1) ==');
  else if (!run('LANGKAH 5: npm run build', 'npm', ['run', 'build'])) selesai(1);

  // ---- LANGKAH 6: deploy worker + SPA baru ----
  if (env('R54_SKIP_DEPLOY')) log('\n== LANGKAH 6: DEPLOY DILEWATI (R54_SKIP_DEPLOY=1) ==');
  else if (!run('LANGKAH 6: deploy (wrangler deploy)', 'npx', ['wrangler', 'deploy'], { input: 'y\n' })) selesai(1);

  // ---- LANGKAH 7: asap (bukan fatal — catatan jujur) ----
  let asapCatatan = 0;
  if (env('R54_SKIP_ASAP')) log('\n== LANGKAH 7: ASAP DILEWATI (R54_SKIP_ASAP=1) ==');
  else {
    log('\n== LANGKAH 7: asap produksi ==');
    const BASE = (process.env.R54_BASE || 'https://sekolah-lens-v2.lazismualfurqonlampung.workers.dev').replace(/\/+$/, '');
    log('Base: ' + BASE);
    const cek = async (nama, path, okFn, init) => {
      try {
        const res = await fetch(BASE + path, { ...init, signal: AbortSignal.timeout(20_000) });
        const body = init?.method === 'POST' ? '' : await res.text().catch(() => '');
        if (okFn(res.status, body)) log('  [OK] ' + nama + ' (status ' + res.status + ')');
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
    await cek('GET /api/live/signal tanpa sesi (401) — regresi R53', '/api/live/signal?role=hp', (s) => s === 401);
    if (asapCatatan === 0) log('[OK] asap 6 titik lolos');
    else log('[CATATAN] asap: ' + asapCatatan + ' titik tak sesuai (deploy tetap exit 0 — cek R54_BASE bila salah alamat; cache edge bisa menunda /).');
  }

  // ---- ringkasan ----
  log('\n== RINGKASAN R54 ==');
  log('Terpasang : ' + pasang + ' file');
  log('Skip      : ' + skip + ' file (sudah versi R54)');
  const intiOk = pasang + skip === FILES.length;
  log(intiOk ? 'STATUS: ' + (asapCatatan ? 'SUKSES (DENGAN CATATAN) — R54 klien terpasang.' : 'STATUS: SUKSES — R54 klien terpasang & terdeploy.') : 'STATUS: BERMASALAH — periksa laporan.');
  log('\nUji manual R54 (yang bisa TANPA Ruang Kendali):');
  log('  1. HP: layar kamera -> tombol Radio (mode Remote) AKTIF -> pill "REMOTE AKTIF";');
  log('     layar HP tak mati saat idle (wake lock siar).');
  log('  2. Laptop (browser desktop, workspace SAMA): layar kamera punya tombol');
  log('     "Jepret Remote" (kanan-bawah) -> HP memotret + getar; precap terkirim');
  log('     (bukti: jalankan ulang e2e R53 — uji precap tetap hijau).');
  log('  3. HP matikan mode Remote -> sesi live bersih (e2e T19/T20 hijau = bukti bye).');
  log('  4. Jalur lama tetap utuh: jepret tanpa form = preset HP tak tersentuh (T17b).');
  log('  5. Uji PENUH siaran (pill "SIAR P2P"/"SIAR SNAPSHOT", form anak, thumbnail)');
  log('     menunggu R55 — Ruang Kendali laptop (tile CCTV + form + tombol JEPRET).');
  log('     (Pengetesan dini WebRTC bisa lewat potongan konsol di BLOK-R54.)');
  log('\nCatatan: bila butuh sisi laptop penuh, itu R55 (menyusul).');
  selesai(intiOk ? 0 : 1);
};

main();
