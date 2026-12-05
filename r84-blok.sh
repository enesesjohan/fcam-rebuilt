#!/usr/bin/env bash
# ============================================================================
# BLOK-R84: HIGIEN PWA (Z.ai — pemilik kode PWA; LLM-PCMED hanya build APK)
#  1. vitest.config.ts BARU — lingkup uji permanen (akar bug R83-B: vitest
#     memindai salinan payload lama di scripts/** -> 10 berkas gagal load).
#  2. Versi 2.80 -> 2.81 (settings.ts + package.json).
#  3. KONSOLIDASI 369 berkas & 7 direktori cadangan (.rNN/.bak/.ui1/.tNpre)
#     -> scripts/patch-backups/ + MANIFEST-R84.txt. Cadangan TETAP ada di
#     VPS (rollback aman) — hanya pindah alamat; pohon src/ jadi bersih.
#  4. Uji (vitest POLOS — config yg bekerja) -> build -> deploy -> asap 11 titik.
#  TANPA ubah worker, migrasi, manifest, ikon, SW, scope. (SW tetap v18.)
#  Idempoten: boleh diulang. Skip: R84_SKIP_TESTS/BUILD/DEPLOY/ASAP=1.
#  Override: R84_BASE=<dir> R84_URL=<url>. Log /tmp/r84-*.log.
# ============================================================================
W=""
for c in "${R84_BASE:-}" /opt/fcam-rebuilt /root/fcam-rebuilt /srv/fcam-rebuilt; do
  [ -n "$c" ] || continue
  if [ -f "$c/package.json" ] && [ -f "$c/wrangler.jsonc" ]; then W="$c"; break; fi
done
if [ -z "$W" ]; then
  echo "FATAL: basis proyek tidak ditemukan (dicari: \$R84_BASE, /opt/fcam-rebuilt,"
  echo "       /root/fcam-rebuilt, /srv/fcam-rebuilt). Jalankan: R84_BASE=/path bash r84-blok.sh"
  exit 1
fi
mkdir -p "$W/scripts/r84"
cat > "$W/scripts/r84/r84_patch.mjs" <<'R84_PATCH_MJS_EOF'
#!/usr/bin/env node
// ============================================================================
// R84 PATCHER — HIGIEN PWA (klien + dev-tooling, TANPA ubah worker & migrasi)
//  1. PASANG vitest.config.ts (BARU) — lingkup uji permanen: "vitest run"
//     dari akar repo tak lagi memindai scripts/** (akar bug R83-B: 10 berkas
//     uji gagal load dari salinan payload lama, padahal 658 uji asli lulus).
//  2. settings.ts 2.80 -> 2.81 (prefix swap terverifikasi byte-exact).
//  3. package.json version 2.80.0 -> 2.81.0.
//  4. KONSOLIDASI cadangan: 360 berkas .rNN/.bak + 9 .ui1 di pohon source
//     + 9 berkas & 7 direktori cadangan di akar -> scripts/patch-backups/
//     (pohon src/ bersih; grep/forensik tak lagi tercemar; cadangan TETAP
//     ada di VPS utk rollback — hanya pindah alamat).
//  5. vitest (polos — membuktikan config yg bekerja) -> build -> deploy -> asap.
//
// Cadangan patcher INI ditulis langsung ke scripts/patch-backups/ (konvensi
// baru: cadangan TIDAK pernah lagi menempel di pohon src/).
//
// GUARD (tri-state, jujur):
//   vitest.config.ts : tak ada -> pasang · hash R84 -> skip · lainnya -> STOP
//   src/lib/settings.ts  : hash R83 -> pasang · hash R84 -> skip · lain -> STOP
//   package.json         : hash R83 -> pasang · hash R84 -> skip · lain -> STOP
//
// Env: R84_BASE=<dir> · R84_URL=<url> · R84_SKIP_TESTS=1 · R84_SKIP_BUILD=1
//      R84_SKIP_DEPLOY=1 · R84_SKIP_ASAP=1
// Log: /tmp/r84-test.log /tmp/r84-build.log /tmp/r84-deploy.log
// ============================================================================
import { createHash } from 'node:crypto';
import { existsSync, mkdirSync, readFileSync, readdirSync, renameSync, rmSync, writeFileSync } from 'node:fs';
import { join, dirname } from 'node:path';
import { spawnSync } from 'node:child_process';

const sha256 = (p) => createHash('sha256').update(readFileSync(p)).digest('hex');
const log = (s = '') => process.stdout.write(s + '\n');
const fatal = (msg) => { log('\nFATAL: ' + msg); log('BLOK-R84 BERHENTI JUJUR — tidak ada deploy yang berjalan. Kirim laporan ini ke Z.ai.'); process.exit(1); };

// ---- konstanta GUARD (basis = R83 live, hasil = build tervalidasi sandbox) ----
const SETTINGS = 'src/lib/settings.ts';
const PKG = 'package.json';
const VITEST_CFG = 'vitest.config.ts';
const H_R83_SETTINGS = '2312003d0ce1faa6ec833912edc78d4dff7e90b41386596af2174d6bed3fcd54';
const H_R84_SETTINGS = 'c7085e920aae952b30d8be826bf0db65f825d7c95b7972631a75669b8878d17e';
const H_R83_PKG = '89035eee4bebd48e947f66ef9c2ed223059105b233962e2815dbf35ab6ce830f';
const H_R84_PKG = '58c25fbfaa56deeadd1bcc772fecb21df4334d7bfbde3dd1548929016fc7c2d6';
const H_R84_VITEST = '1a20e348ca2e9a706c52828c9015d39936ef88bebecf1c39d3642fefd371655a';
const PREFIX_LAMA = "export const APP_VERSION = '2.80'; // R83";
const PREFIX_BARU = "export const APP_VERSION = '2.81'; // R84: higien PWA — lingkup uji permanen (vitest.config.ts, akar bug R83-B) + 369 berkas & 7 direktori cadangan .rNN/.bak/.ui1 dipindah ke scripts/patch-backups/ (pohon src/ bersih). R83";
const VER_LAMA = '"version": "2.80.0"';
const VER_BARU = '"version": "2.81.0"';
const VITEST_ISI = `// R84: LINGKUP UJI PERMANEN.
// Akar masalah R83-B: "vitest run" dari akar repo memindai seluruh pohon
// termasuk salinan payload lama di scripts/** (10 berkas uji gagal load,
// padahal 658 uji asli semuanya lulus). R83-C mengatasinya lewat flag CLI
// --exclude scripts/** — config ini membuatnya PERMANEN utk perintah apa
// pun: npm test, npx vitest run, maupun pemanggilan dari patcher blok.
// configDefaults.exclude bawaan (node_modules, dist, dll) dipertahankan.
import { defineConfig, configDefaults } from 'vitest/config';
import react from '@vitejs/plugin-react';

export default defineConfig({
  plugins: [react()],
  test: {
    exclude: [...configDefaults.exclude, 'scripts/**'],
  },
});
`;
const DIR_CADANGAN_AKAR = ['.r18bak', '.r18bbak', '.r19bak', '.r81pre', '.t9pre', '.t10pre', '.t11pre'];
const POHON_CADANGAN = ['src', 'worker', 'shared', 'tests', 'public'];
const POLA_CADANGAN = (n) => /\.r\d/.test(n) || /\.bak$/.test(n) || /\.bak-/.test(n) || /\.ui\d$/.test(n);

// ---- [0] temukan BASIS ----
let ROOT = process.env.R84_BASE || '';
if (!ROOT || !existsSync(join(ROOT, 'package.json'))) {
  const kandidat = [process.env.R84_BASE, '/opt/fcam-rebuilt', '/root/fcam-rebuilt', '/srv/fcam-rebuilt'].filter(Boolean);
  ROOT = kandidat.find((c) => existsSync(join(c, 'package.json')) && existsSync(join(c, 'wrangler.jsonc'))) || '';
}
if (!ROOT) { log('FATAL: basis proyek tak ditemukan (R84_BASE, /opt/fcam-rebuilt, /root/fcam-rebuilt, /srv/fcam-rebuilt)'); process.exit(1); }
log('== R84 PATCHER: higien PWA == ' + new Date().toISOString() + ' ==');
log('BASIS: ' + ROOT);

const BK = join(ROOT, 'scripts', 'patch-backups');
mkdirSync(join(ROOT, 'scripts', 'r84'), { recursive: true });
mkdirSync(BK, { recursive: true });

// ---- [1] GERBANG ----
log('\n== [1] gerbang ==');
for (const f of ['package.json', 'wrangler.jsonc', 'index.html', SETTINGS, 'public/sw.js']) {
  if (!existsSync(join(ROOT, f))) fatal('berkas ' + f + ' tak ada — bukan basis proyek yang benar');
}
if (!existsSync(join(ROOT, 'node_modules'))) log('  PERINGATAN: node_modules tak ada — npx akan mencoba mengunduh (lambat/bisa gagal)');
log('  gerbang OK · node ' + process.version);

// ---- [2] GUARD tri-state ----
log('\n== [2] GUARD (tri-state) ==');
const triState = (label, path, hLama, hBaru, bolehHilang) => {
  const p = join(ROOT, path);
  if (!existsSync(p)) {
    if (bolehHilang) { log('  ' + label + ': tak ada -> PASANG (berkas baru)'); return 'PASANG'; }
    fatal(label + ' TAK ADA — pohon bukan R83; kirim laporan ini ke Z.ai');
  }
  const h = sha256(p);
  if (h === hBaru) { log('  ' + label + ': sudah R84 -> SKIP (idempoten)'); return 'SKIP'; }
  if (h === hLama) { log('  ' + label + ': R83 dikenali -> PASANG'); return 'PASANG'; }
  fatal(label + ' ASING (sha256 ' + h.slice(0, 16) + '…) — pohon bukan R83 murni. JANGAN paksa. Kirim laporan ini.');
};
const stVitest = triState(VITEST_CFG, VITEST_CFG, '', H_R84_VITEST, true);
const stSettings = triState(SETTINGS, SETTINGS, H_R83_SETTINGS, H_R84_SETTINGS, false);
const stPkg = triState(PKG, PKG, H_R83_PKG, H_R84_PKG, false);

// ---- [3] PASANG ----
log('\n== [3] pasang ==');
const simpanCadangan = (relAsal) => {
  const tujuan = join(BK, relAsal + '.r84');
  mkdirSync(dirname(tujuan), { recursive: true });
  if (!existsSync(tujuan)) { renameSync(join(ROOT, relAsal), tujuan); return tujuan; }
  let i = 1; while (existsSync(tujuan + '.dup' + i)) i++;
  renameSync(join(ROOT, relAsal), tujuan + '.dup' + i);
  return tujuan + '.dup' + i;
};
const tulis = (rel, isi) => { const p = join(ROOT, rel); mkdirSync(dirname(p), { recursive: true }); writeFileSync(p, isi); };

if (stSettings === 'PASANG') {
  const asal = readFileSync(join(ROOT, SETTINGS), 'utf8');
  const nLama = asal.split(PREFIX_LAMA).length - 1;
  if (nLama !== 1 || !asal.startsWith(PREFIX_LAMA)) fatal('prefix 2.80 tak unik/di tempat salah (' + nLama + ' kemunculan) — STOP');
  const bkp = simpanCadangan(SETTINGS);
  tulis(SETTINGS, PREFIX_BARU + asal.slice(PREFIX_LAMA.length));
  const h = sha256(join(ROOT, SETTINGS));
  if (h !== H_R84_SETTINGS) fatal('hasil pasang settings tak cocok hash tervalidasi (' + h.slice(0, 16) + ') — kembalikan dari ' + bkp);
  log('  settings.ts 2.80 -> 2.81 OK (cadangan: ' + bkp.replace(ROOT + '/', '') + ')');
} else log('  settings.ts: dilewati');

if (stPkg === 'PASANG') {
  const asal = readFileSync(join(ROOT, PKG), 'utf8');
  if (asal.split(VER_LAMA).length - 1 !== 1) fatal('string versi package.json tak unik — STOP');
  const bkp = simpanCadangan(PKG);
  tulis(PKG, asal.replace(VER_LAMA, VER_BARU));
  const h = sha256(join(ROOT, PKG));
  if (h !== H_R84_PKG) fatal('hasil pasang package.json tak cocok hash tervalidasi — kembalikan dari ' + bkp);
  log('  package.json 2.80.0 -> 2.81.0 OK (cadangan: ' + bkp.replace(ROOT + '/', '') + ')');
} else log('  package.json: dilewati');

if (stVitest === 'PASANG') {
  tulis(VITEST_CFG, VITEST_ISI);
  const h = sha256(join(ROOT, VITEST_CFG));
  if (h !== H_R84_VITEST) fatal('vitest.config.ts tak cocok hash tervalidasi (' + h.slice(0, 16) + ')');
  log('  vitest.config.ts BARU terpasang (lingkup uji permanen)');
} else log('  vitest.config.ts: dilewati');

// ---- [4] KONSOLIDASI CADANGAN ----
log('\n== [4] konsolidasi cadangan -> scripts/patch-backups/ ==');
const pindah = (rel) => {
  const asal = join(ROOT, rel), tujuan = join(BK, rel);
  mkdirSync(dirname(tujuan), { recursive: true });
  if (!existsSync(tujuan)) { renameSync(asal, tujuan); return 'pindah'; }
  const sa = readFileSync(asal), st = readFileSync(tujuan);
  if (sa.equals(st)) { rmSync(asal); return 'selesai'; } // gerakan tersisa dari run bercelah
  let i = 1; while (existsSync(tujuan + '.dup' + i)) i++;
  renameSync(asal, tujuan + '.dup' + i); return 'dup';
};
const kumpulkan = () => {
  const hasil = [];
  const rekursif = (dir, rel) => {
    for (const e of readdirSync(join(ROOT, dir), { withFileTypes: true })) {
      const relAnak = rel + '/' + e.name;
      if (e.isDirectory()) rekursif(relAnak, relAnak);
      else if (POLA_CADANGAN(e.name)) hasil.push(relAnak);
    }
  };
  for (const d of POHON_CADANGAN) if (existsSync(join(ROOT, d))) rekursif(d, d);
  for (const e of readdirSync(ROOT, { withFileTypes: true })) {
    if (e.isFile() && POLA_CADANGAN(e.name)) hasil.push(e.name);
  }
  return hasil;
};
const daftar = kumpulkan();
log('  ditemukan ' + daftar.length + ' berkas cadangan di pohon source + akar');
let nPindah = 0, nSelesai = 0, nDup = 0;
for (const rel of daftar) {
  const r = pindah(rel);
  if (r === 'pindah') nPindah++; else if (r === 'selesai') nSelesai++; else nDup++;
}
let dirDipindah = [], dirSudah = [];
for (const d of DIR_CADANGAN_AKAR) {
  const asal = join(ROOT, d), tujuan = join(BK, 'akar', d);
  if (!existsSync(asal)) continue;
  if (existsSync(tujuan)) { dirSudah.push(d); continue; }
  mkdirSync(dirname(tujuan), { recursive: true });
  renameSync(asal, tujuan); dirDipindah.push(d);
}
if (nDup > 0) log('  PERINGATAN: ' + nDup + ' berkas ditambah .dupN (destinasi sudah berisi lain)');
log('  berkas: ' + nPindah + ' dipindah · ' + nSelesai + ' gerakan tersisa diselesaikan · ' + nDup + ' dup');
log('  direktori akar: ' + (dirDipindah.length ? dirDipindah.join(', ') + ' dipindah' : 'tak ada yang perlu') + (dirSudah.length ? ' · sudah ada: ' + dirSudah.join(', ') : ''));
const sisa = kumpulkan();
if (sisa.length) log('  SISA di tempat (periksa!): ' + sisa.slice(0, 8).join(', ') + (sisa.length > 8 ? ' …' : ''));
else log('  pohon source + akar BERSIH dari berkas cadangan');
writeFileSync(join(BK, 'MANIFEST-R84.txt'),
  'MANIFEST KONSOLIDASI CADANGAN R84 — ' + new Date().toISOString() + '\n' +
  'Asal -> scripts/patch-backups/<jalur-relatif-sama> (rollback tetap mungkin dari VPS)\n' +
  'Berkas dipindah: ' + nPindah + ' · gerakan tersisa: ' + nSelesai + ' · dup: ' + nDup + '\n' +
  'Direktori akar dipindah: ' + (dirDipindah.join(', ') || '-') + '\n\n' +
  daftar.map((r) => '  ' + r).join('\n') + '\n');
log('  MANIFEST ditulis: scripts/patch-backups/MANIFEST-R84.txt');

// ---- [5] VITEST (polos — config yg bekerja) ----
let TF = '', TT = '';
log('\n== [5] vitest (POLOS — npx vitest run, tanpa flag; lingkup dari config) ==');
if (process.env.R84_SKIP_TESTS === '1') log('  DILEWATI (R84_SKIP_TESTS=1)');
else {
  const r = spawnSync('npx', ['vitest', 'run'], { cwd: ROOT, encoding: 'utf8', maxBuffer: 64 * 1024 * 1024 });
  writeFileSync('/tmp/r84-test.log', r.stdout + '\n' + (r.stderr || ''));
  process.stdout.write(r.stdout || '');
  if (r.status !== 0) fatal('vitest gagal (exit ' + r.status + ') — kirim /tmp/r84-test.log');
  const tf = (r.stdout || '').split('\n').filter((l) => /^\s*Test Files/.test(l)).pop() || '';
  const tt = (r.stdout || '').split('\n').filter((l) => /^\s*Tests\s/.test(l)).pop() || '';
  if (/ [1-9][0-9]* failed/.test(tf + ' ' + tt)) fatal('ringkasan vitest memuat kegagalan: ' + tf);
  const jejak = (r.stdout || '').split('\n').filter((l) => /^\s*[✓×✗]|FAIL/.test(l) && /scripts\//.test(l));
  if (jejak.length) fatal('masih ada berkas uji dari scripts/ yang dipindai (' + jejak.length + ' baris) — config tak bekerja?!');
  TF = tf.trim(); TT = tt.trim();
  log('  UJI LULUS: ' + TF + ' | ' + TT);
}

// ---- [6] BUILD ----
log('\n== [6] build (npm run build) ==');
if (process.env.R84_SKIP_BUILD === '1') log('  DILEWATI (R84_SKIP_BUILD=1)');
else {
  const r = spawnSync('npm', ['run', 'build'], { cwd: ROOT, encoding: 'utf8', maxBuffer: 64 * 1024 * 1024 });
  writeFileSync('/tmp/r84-build.log', r.stdout + '\n' + (r.stderr || ''));
  process.stdout.write((r.stdout || '').split('\n').filter((l) => /built in|error|modules transformed/.test(l)).slice(0, 6).join('\n') + '\n');
  if (r.status !== 0) fatal('build gagal (exit ' + r.status + ') — kirim /tmp/r84-build.log');
  log('  BUILD OK');
}
let BUNDLE = '';
try { BUNDLE = (readFileSync(join(ROOT, 'dist', 'index.html'), 'utf8').match(/assets\/main-[\w-]+\.js/) || [])[0] || ''; } catch {}

// ---- [7] DEPLOY ----
let WVER = '';
log('\n== [7] deploy (wrangler deploy) ==');
if (process.env.R84_SKIP_DEPLOY === '1') log('  DILEWATI (R84_SKIP_DEPLOY=1)');
else {
  const r = spawnSync('npx', ['wrangler', 'deploy'], { cwd: ROOT, encoding: 'utf8', input: 'y\n', maxBuffer: 64 * 1024 * 1024 });
  writeFileSync('/tmp/r84-deploy.log', r.stdout + '\n' + (r.stderr || ''));
  process.stdout.write((r.stdout || '').split('\n').filter((l) => /Uploaded sekolah|Deployed sekolah|Version ID|Total Upload|workers\.dev|schedule/i.test(l)).slice(0, 8).join('\n') + '\n');
  if (r.status !== 0) fatal('deploy gagal (exit ' + r.status + ') — kirim /tmp/r84-deploy.log');
  WVER = ((r.stdout || '').match(/(?:Worker Version|Current Version ID)[:\s]+([0-9a-f-]{8,})/i) || [])[1] || '(tak terbaca)';
  log('  DEPLOY OK: ' + WVER);
}

// ---- [8] ASAP (catatan, bukan fatal) ----
let catatan = 0;
log('\n== [8] asap produksi ==');
if (process.env.R84_SKIP_ASAP === '1') log('  DILEWATI (R84_SKIP_ASAP=1)');
else {
  const BASE = (process.env.R84_URL || 'https://sekolah-lens-v2.lazismualfurqonlampung.workers.dev').replace(/\/+$/, '');
  log('  base: ' + BASE);
  const cek = async (nama, path, uji, init) => {
    try {
      const res = await fetch(BASE + path, { ...init, signal: AbortSignal.timeout(25_000) });
      const ok = await uji(res);
      if (ok) log('  [OK] ' + nama);
      else { log('  [CATATAN] ' + nama + ' tak sesuai (status ' + res.status + ')'); catatan++; }
    } catch (e) { log('  [CATATAN] ' + nama + ' gagal diakses: ' + e.message); catatan++; }
  };
  const teks = async (res) => (await res.text());
  await cek('GET / (halaman)', '/', (r) => r.status === 200);
  if (BUNDLE) {
    await cek('GET /' + BUNDLE + ' + immutable', '/' + BUNDLE,
      async (r) => r.status === 200 && /immutable/i.test(r.headers.get('cache-control') || ''));
  } else { log('  [CATATAN] nama bundel baru tak terbaca dari dist/index.html'); catatan++; }
  await cek('GET bundel LAMA main-B-wlj0FB.js (sejarah immutable utuh)', '/assets/main-B-wlj0FB.js',
    async (r) => r.status === 200 && /immutable/i.test(r.headers.get('cache-control') || ''));
  await cek('GET /sw.js (v18)', '/sw.js', async (r) => r.status === 200 && (await teks(r)).includes("const VERSION = 'v18'"));
  await cek('GET /api/branding/manifest (dinamis + maskable)', '/api/branding/manifest',
    async (r) => r.status === 200 && (await teks(r)).includes('maskable'));
  await cek('GET /api/branding/icon (PNG)', '/api/branding/icon',
    async (r) => r.status === 200 && /image\/png/i.test(r.headers.get('content-type') || ''));
  await cek('GET /admin', '/admin', (r) => r.status === 200);
  await cek('GET /api/system/status', '/api/system/status', (r) => r.status === 200);
  await cek('GET /api/live/signal 401 (regresi R53)', '/api/live/signal?role=pc', (r) => r.status === 401);
  await cek('POST /api/uploads/reserve 401/403 (regresi R81)', '/api/uploads/reserve',
    (r) => r.status === 401 || r.status === 403,
    { method: 'POST', headers: { origin: BASE, 'content-type': 'application/json' }, body: '{}' });
  await cek('manifest statis tetap hilang (404)', '/manifest.webmanifest', (r) => r.status === 404);
  log(catatan === 0 ? '  [OK] asap 11 titik lolos' : '  [CATATAN] asap: ' + catatan + ' titik tak sesuai (deploy tetap exit 0)');
}

// ---- [9] RINGKASAN ----
log('\n================ RINGKASAN BLOK-R84 (salin semuanya ke chat) ================');
log('BASIS      : ' + ROOT);
log('PASANG     : vitest.config.ts=' + (stVitest === 'PASANG' ? 'BARU' : stVitest) + ' · settings.ts=' + stSettings + ' · package.json=' + stPkg);
log('KONSOLIDASI: ' + nPindah + ' berkas dipindah · ' + nSelesai + ' diselesaikan · ' + nDup + ' dup · direktori akar: ' + (dirDipindah.join(',') || '-') + ' (-> scripts/patch-backups/, lihat MANIFEST-R84.txt)');
log('UJI        : ' + (TF || '(dilewati)') + (TT ? ' | ' + TT : ''));
log('BUILD      : ' + (process.env.R84_SKIP_BUILD === '1' ? '(dilewati)' : 'OK'));
log('DEPLOY     : ' + (WVER || '(dilewati)'));
log('BUNDLE     : ' + (BUNDLE || '?') + ' (versi 2.81)');
log('ASAP       : ' + catatan + ' catatan (0 = semuanya lolos)');
log('CATATAN LLM-PCMED: cadangan .rNN/.tNpre kini di scripts/patch-backups/ — jalur rollback lama (.r81pre/.t9pre/…) BERUBAH ALAMAT. Tidak ada perubahan manifest/ikon/SW/scope.');
log('LOG        : /tmp/r84-test.log · /tmp/r84-build.log · /tmp/r84-deploy.log');
log('============================================================================');
R84_PATCH_MJS_EOF
node --check "$W/scripts/r84/r84_patch.mjs" || { echo "FATAL: patcher rusak saat ditulis — jangan lanjut"; exit 1; }
echo "BLOK-R84 · basis: $W · patcher: scripts/r84/r84_patch.mjs"
node "$W/scripts/r84/r84_patch.mjs" 2>&1 | tee "$W/scripts/r84/r84-report.txt"
exit "${PIPESTATUS[0]}"
