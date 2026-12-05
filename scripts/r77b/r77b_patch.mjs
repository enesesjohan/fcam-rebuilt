#!/usr/bin/env node
// ============================================================================
// R77B — PERBAIKAN 3 BUG LAPANGAN APK#4 (rilis R77a, APP_VERSION 2.75)
//   Bug 1  UI TERTUTUP PRAATINJAU  : PreviewView pindah DI BELAKANG WebView
//                                   (indeks 0 + WebView transparan + jendela
//                                   DOM html.natcam; bringToFront dicabut).
//   Bug 2  VIDEO LANGSUNG BERHENTI/BUSY : (a) poller JS membunuh rekaman baru
//          sebelum event Start CameraX tiba → recTickDecision (grace 4 dtk +
//          seenStart); (b) open beruntun ditolak "busy" → ANTREAN dua sisi
//          (natSessionQ JS + openQueue Java); close-dobel basi dihapus;
//          (c) rekaman basi menggantung → dibersihkan di startRec & fallback
//          stopRec 4 dtk; (d) videoSupported dibaca jujur (videoOk, pil VIDEO
//          dilumpuhkan bila perangkat tak sanggup; Java: fallback FHD→HD).
//   Bug 3  MIKROFON : izin RECORD_AUDIO diminta saat open kamera + ensureMic
//          sebelum rekam suara; pesan izin ala APLIKASI (bukan pengaturan
//          Chrome); rekam video tanpa suara diberi tahu jujur.
//
// Pola R54/R55 (terbukti di lapangan): fail-closed, backup .r77b (keep-first),
// GUARD hash anti-drift, verifikasi byte pasca-tulis, lalu typecheck+vitest+build.
// Tidak ada deploy di blok ini (APK mem-bundle dist sendiri; web/PWA nol
// perubahan perilaku — semua gerbang isNativeApp/nativeCamOk).
//
// Jalankan dari /opt/fcam-rebuilt:  node scripts/r77b/r77b_patch.mjs
// Env: R77B_SKIP_TESTS=1 / R77B_SKIP_BUILD=1 / R77B_ROOT=<root lain utk dryrun>
// ============================================================================
import { createHash } from 'node:crypto';
import { execSync } from 'node:child_process';
import { readFileSync, writeFileSync, copyFileSync, existsSync, mkdirSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

const HERE = dirname(fileURLToPath(import.meta.url));
const W = process.env.R77B_ROOT || '/opt/fcam-rebuilt';
const PAYLOAD = join(HERE, 'payload');
const sha = (p) => { try { return createHash('sha256').update(readFileSync(p)).digest('hex'); } catch { return null; } };
const log = (...a) => console.log(...a);
const FATAL = (msg) => { log(''); log(`FATAL: ${msg}`); log('R77B BERHENTI — tidak ada yang berubah (pohon utuh).'); process.exit(1); };

log('== R77B: perbaikan 3 bug APK#4 (pratinjau di belakang WebView, antrean sesi kamera, izin mikrofon) ==');
log(`root: ${W}`);
if (!existsSync(join(W, 'package.json'))) FATAL(`root bukan pohon fcam (${W}) — jalankan di /opt/fcam-rebuilt`);

// ---- GERBANG 1: integritas payload (isi harus byte-exact dgn yang dihash) ----
log('');
log('== gerbang 1: integritas payload ==');

// [path, sha256Baru] — isi payload
const NEWHASH = {
  "scripts/r76/android/NativeCamPlugin.java": "be69d58efef5bbec9898565a7d1110975851de1a2ece78add01791504a148bb4",
  "src/lib/nativecam.ts": "1783ff570a316d6262b17d5c80b3a130f3ae614bd6e8321f63e308e18ab85ade",
  "src/camera/useCamera.ts": "cf4e8983c9a04b1a18d567c38499c93730b9595d951a21db399d85307fb58e64",
  "src/screens/CameraScreen.tsx": "260c23b459348dc55ace8d32f872b90f1365e0cab63784bcdc31fa4d39593bc5",
  "src/components/AudioRecorder.tsx": "0497b776812dc064ef2a05211497c05af7918d062935932ab1c7e75039167f8a",
  "src/styles/app.css": "582b25abce7430b23d30b321f78d651befd640ea38987acc139b363b2d44305f",
  "src/lib/settings.ts": "f2079ed827108870e08448ba2ce91e2b24cedccf3eb9a845a17ce96b9faaabca",
  "tests/native-cam.test.ts": "8560dbdba853b1c35f1eb1a9bc9f1fee4f332e9fc7df6fd0b43d4f59902103ec",
};
let nPayload = 0;
for (const [rel, h] of Object.entries(NEWHASH)) {
  const p = join(PAYLOAD, rel);
  const got = sha(p);
  if (got !== h) FATAL(`payload ${rel} rusak/berubah (sha beda) — unduh ulang payload utuh.`);
  nPayload++;
}
log(`  payload utuh: ${nPayload} berkas OK`);

// ---- GERBANG 2: GUARD — pohon HARUS persis v2.74-r76 (anti drift) ----
log('');
log('== gerbang 2: GUARD pohon v2.74-r76 ==');

// [path, sha256Dasar] — kondisi sekarang yang diharapkan
const BASE_GUARD = [
  ["scripts/r76/android/NativeCamPlugin.java", "ab40ba4a7968d9bdd2f0fb84cfab528a98243c5214e5502345b7774eac07c503", "be69d58efef5bbec9898565a7d1110975851de1a2ece78add01791504a148bb4"],
  ["src/lib/nativecam.ts", "f04b47963f3454518d5c10e17f5665bffe849c690e61241f3d3f18d8f0707a5c", "1783ff570a316d6262b17d5c80b3a130f3ae614bd6e8321f63e308e18ab85ade"],
  ["src/camera/useCamera.ts", "653c995f214fcbe29a05f0f254240b5b6b6a5d24df8e01f0a7b0af8c66022ae9", "cf4e8983c9a04b1a18d567c38499c93730b9595d951a21db399d85307fb58e64"],
  ["src/screens/CameraScreen.tsx", "67f656c4dcfbd1d1ba33b31f9d2d5413e5e437709147051bf10c24793f4acb36", "260c23b459348dc55ace8d32f872b90f1365e0cab63784bcdc31fa4d39593bc5"],
  ["src/components/AudioRecorder.tsx", "9e8fda8dc6f7001690f7c6a0f2fc23f95af372d50ba3b3481fa91713b9d04f0d", "0497b776812dc064ef2a05211497c05af7918d062935932ab1c7e75039167f8a"],
  ["src/styles/app.css", "2354342848cc44e308daaf46bdf0473153a27a1ea51eb73959cb9481e7dada23", "582b25abce7430b23d30b321f78d651befd640ea38987acc139b363b2d44305f"],
  ["src/lib/settings.ts", "1d60201b8a9f3684b2685f908f8b7944e35fd9505b4354630fc683116b42d285", "f2079ed827108870e08448ba2ce91e2b24cedccf3eb9a845a17ce96b9faaabca"],
  ["tests/native-cam.test.ts", "71412e2d2deff83b9211ea4cad6ebfd49a362022c46a7cabd6125bb948a94250", "8560dbdba853b1c35f1eb1a9bc9f1fee4f332e9fc7df6fd0b43d4f59902103ec"],
  ["capacitor.config.ts", "6a49a68fcb7fba547ce3860f6dfd98f108a5dd33dcb496409d1d2ddb9242bb76"],
  ["index.html", "034ed75983a4932f37467e31fddf806ab99ec44dfdf840e8406f0f1435b10894"],
  ["package.json", "97e1c84b121509f4aaae224ac7f387c24aca974f608611453236f5e5b7711b88"],
  ["src/App.tsx", "ffd2a82763eda0d5d6b92edb9d7850799c309f160ed2bf883d78befab754107b"],
  ["src/camera/promode.ts", "6d8fcc0ed7beba918c8d3312e63f0ae236525839b9d1b3538f6bf0e2d7df9ff1"],
  ["src/camera/recorder.ts", "158fadafe3a6bc50fa224c71bc90a4e1eb81187cf9ae3e80703aba6da0981a39"],
  ["src/lib/audiostudio.ts", "bda8c6d190b945d092deab6e82be407d3055cff994e88cd2b722a7e248559123"],
  ["src/lib/native.ts", "b0940fa6a2a0983499cb72f7701690b3341d062b794d9e825cf1a0d554bd85c7"],
  ["src/lib/nativefeel.ts", "2c18429a6cd3935f370aea93433d652e89307fc53d1f8ea4320f857cec6cc147"],
  ["src/lib/orient.ts", "aa85cf0f8fc965d78b591b3dc1b3cad55d53926174993ed8d69080a666da075b"],
  ["src/main.tsx", "aca57c6a018031a83e1e2a1d33777ef9806439f4d1a6eb539052bfbd3a67d420"],
  ["src/styles/tokens.css", "19b787c1b25318881cba8e369d4e67ff96ad54c92773c122da2fd6e937931678"],
  ["tests/camera-quality.test.ts", "02d84684da3af1a5b729c9d97405ad3be8ef60ef68bfdba868e567989f5cf816"],
  ["tests/native-api.test.ts", "d26650d02924943d13139143ab3e24334fadff8d1f26d00388b68d62ff2ebd1b"],
  ["tests/native-origin.test.ts", "9032bb9821d52014177b1d2e032b074599412c15cd39e10e479643ce69adcf34"],
  ["tests/native.test.ts", "73155c2add4fb67c9f5152df42cc49d8e08cf5d69919d9b93eac137819fb6c38"],
  ["tests/nativefeel.test.ts", "924502bf79d28807c346710711a125d5216a9b6fa865ebcc486dfb1466589982"],
  ["tests/orient.test.ts", "cbb3cbe0991d045c311b9fc9fd549dbf0de0113989d569b451783a2f97b66247"],
];
let bad = 0;
for (const [rel, h] of BASE_GUARD) {
  const p = join(W, rel);
  const got = sha(p);
  // tri-state: basis v2.74-r76 ATAU sudah terpasang R77a (re-run idempoten)
  if (got !== h && got !== NEWHASH[rel]) { log(`  BEDA: ${rel}`); log(`    pohon : ${got ?? 'HILANG'}`); log(`    harap : ${h}`); bad++; }
}
if (bad > 0) FATAL(`${bad} berkas GUARD tidak cocok — pohon bukan v2.74-r76 bersih (ada perubahan lain?). Salin laporan ini, JANGAN lanjut.`);
log(`  GUARD lolos: ${BASE_GUARD.length} berkas utuh`);

// ---- LANGKAH 3: pasang + backup .r77b (keep-first) + verifikasi byte ----
log('');
log('== langkah 3: pasang 8 berkas ==');
const FILES_APPLY = [
  ["scripts/r76/android/NativeCamPlugin.java", "ab40ba4a7968d9bdd2f0fb84cfab528a98243c5214e5502345b7774eac07c503", "be69d58efef5bbec9898565a7d1110975851de1a2ece78add01791504a148bb4"],
  ["src/lib/nativecam.ts", "f04b47963f3454518d5c10e17f5665bffe849c690e61241f3d3f18d8f0707a5c", "1783ff570a316d6262b17d5c80b3a130f3ae614bd6e8321f63e308e18ab85ade"],
  ["src/camera/useCamera.ts", "653c995f214fcbe29a05f0f254240b5b6b6a5d24df8e01f0a7b0af8c66022ae9", "cf4e8983c9a04b1a18d567c38499c93730b9595d951a21db399d85307fb58e64"],
  ["src/screens/CameraScreen.tsx", "67f656c4dcfbd1d1ba33b31f9d2d5413e5e437709147051bf10c24793f4acb36", "260c23b459348dc55ace8d32f872b90f1365e0cab63784bcdc31fa4d39593bc5"],
  ["src/components/AudioRecorder.tsx", "9e8fda8dc6f7001690f7c6a0f2fc23f95af372d50ba3b3481fa91713b9d04f0d", "0497b776812dc064ef2a05211497c05af7918d062935932ab1c7e75039167f8a"],
  ["src/styles/app.css", "2354342848cc44e308daaf46bdf0473153a27a1ea51eb73959cb9481e7dada23", "582b25abce7430b23d30b321f78d651befd640ea38987acc139b363b2d44305f"],
  ["src/lib/settings.ts", "1d60201b8a9f3684b2685f908f8b7944e35fd9505b4354630fc683116b42d285", "f2079ed827108870e08448ba2ce91e2b24cedccf3eb9a845a17ce96b9faaabca"],
  ["tests/native-cam.test.ts", "71412e2d2deff83b9211ea4cad6ebfd49a362022c46a7cabd6125bb948a94250", "8560dbdba853b1c35f1eb1a9bc9f1fee4f332e9fc7df6fd0b43d4f59902103ec"],
];
let pasang = 0, skip = 0;
for (const [rel, baseH, newH] of FILES_APPLY) {
  const p = join(W, rel);
  const cur = sha(p);
  if (cur === newH) { log(`  SKIP (sudah R77a): ${rel}`); skip++; continue; }
  if (cur !== baseH) FATAL(`${rel} berubah dari basis — pohon tidak konsisten; salin laporan ini.`);
  const bak = `${p}.r77b`;
  if (!existsSync(bak)) { copyFileSync(p, bak); }
  mkdirSync(dirname(p), { recursive: true });
  writeFileSync(p, readFileSync(join(PAYLOAD, rel)));
  const now = sha(p);
  if (now !== newH) FATAL(`verifikasi pasang gagal utk ${rel}`);
  log(`  PASANG: ${rel}`);
  pasang++;
}
log(`  hasil: ${pasang} pasang, ${skip} skip (idempoten)`);

// ---- LANGKAH 4: typecheck (klien + worker) ----
log('');
if (process.env.R77B_SKIP_TESTS === '1') log('== langkah 4: typecheck DILEWATI (R77B_SKIP_TESTS=1) ==');
else {
  log('== langkah 4: typecheck (tsc klien + worker) ==');
  try { execSync('npx tsc --noEmit -p tsconfig.json', { cwd: W, stdio: 'inherit' }); }
  catch { FATAL('typecheck klien GAGAL — jalankan rollback di bawah lalu kirim laporan ini.'); }
  try { execSync('npx tsc --noEmit -p worker/tsconfig.json', { cwd: W, stdio: 'inherit' }); }
  catch { FATAL('typecheck worker GAGAL — jalankan rollback di bawah lalu kirim laporan ini.'); }
  log('  typecheck OK');
}

// ---- LANGKAH 5: vitest ----
log('');
if (process.env.R77B_SKIP_TESTS === '1') log('== langkah 5: vitest DILEWATI ==');
else {
  log('== langkah 5: vitest (tests/) ==');
  try { execSync('npx vitest run --dir tests', { cwd: W, stdio: 'inherit' }); }
  catch { FATAL('vitest GAGAL — jalankan rollback di bawah lalu kirim laporan ini.'); }
}

// ---- LANGKAH 6: build produksi (dist ikut ke APK via cap sync) ----
log('');
if (process.env.R77B_SKIP_BUILD === '1') log('== langkah 6: build DILEWATI (R77B_SKIP_BUILD=1) ==');
else {
  log('== langkah 6: npm run build (dist untuk APK) ==');
  try { execSync('npm run build', { cwd: W, stdio: 'inherit' }); }
  catch { FATAL('build GAGAL — jalankan rollback di bawah lalu kirim laporan ini.'); }
}

// ---- RINGKASAN ----
log('');
log('================= RINGKASAN R77B =================');
log(`berkas   : ${pasang} pasang / ${skip} skip (dari ${FILES_APPLY.length})`);
log('versi    : 2.74 → 2.75 (R77a — perbaikan 3 bug APK#4)');
log('backup   : *.r77b di samping tiap berkas (keep-first)');
log('deploy  : TIDAK (APK mem-bundle dist; web/PWA nol ubah perilaku)');
log('');
log('Uji manual utama (di APK setelah dibangun ulang di server-build):');
log('  1. Pratinjau kamera TIDAK lagi menutupi tombol — pil FOTO/VIDEO, PRO,');
log('     grid, cincin fokus, banner, rana semua TERLIHAT di atas pratinjau.');
log('  2. Rekam video: tekan rekam → berjalan LEBIH DARI 5 DETIK (dulu berhenti');
log('     ±0,25 dtk), berhenti normal saat ditekan, hasil tersimpan + bersuara.');
log('  3. Pindah kamera depan↔belakang CEPAT 3-4× berturut-turut: tidak muncul');
log('     "Kamera sedang dipakai" (busy) lagi.');
log('  4. Rekam suara (ikon mic): pertama kali muncul dialog izin mikrofon');
log('     APLIKASI; setelah izinkan, rekaman suara jalan normal.');
log('  5. Video saat mikrofon belum diizinkan: rekaman jalan + muncul info');
log('     "Merekam TANPA suara…" (jujur, bukan bisu diam-diam).');
log('');
log('Rollback (bila perlu):');
FILES_APPLY.forEach(([rel]) => log(`  cp "${rel}.r77b" "${rel}"`));
log('  lalu: npm run build');
log('==================================================');
