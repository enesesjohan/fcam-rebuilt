#!/usr/bin/env node
// ============================================================================
// R53 PATCHER — Live View (remote viewfinder) BACKEND
// Tambahan: bus sinyal WebRTC (live_signals), fallback snapshot (live_state),
// precap jepretan remote, rute /api/live/*, perawatan cron.
// Basis  : pasca-R52 (v2.51) — basis tarball sha256
//          e2a2a125a975c289605d96e232ab130caa86f66d921fb36b157c8025f2cf6cdd
// Model  : 1 workspace = 1 sesi live (ikut pola Remote shutter R14, tanpa pairing).
//
// Keadaan file (tiga-keadaan, warisan R52):
//   - basis : hash == basis v2.51 → jalur normal (backup .r53 lalu timpa)
//   - r53   : hash == versi R53   → SKIP (idempoten, aman dijalankan ulang)
//   - asing : isi tak dikenal     → modify: backup forensik asing-* lalu timpa
//                                   create: STOP JUJUR (tidak menimpa tak dikenal)
//   - hilang: file absen          → pasang (modify: WARNING, tak ada yg bisa dibackup)
//
// Urutan: PASANG → TYPECHECK → MIGRATE (D1 remote) → DEPLOY.
// Migrasi selalu SEBELUM deploy (protokol; skema aditif — worker lama aman).
// Env: R53_SKIP_BUILD=1 (lompat typecheck) · R53_SKIP_MIGRATE=1 ·
//      R53_SKIP_DEPLOY=1 · R53_ASAP=1 (tanpa jeda).
// ============================================================================

import { createHash } from 'node:crypto';
import { spawnSync } from 'node:child_process';
import { existsSync, mkdirSync, readFileSync, copyFileSync, writeFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

const HERE = dirname(fileURLToPath(import.meta.url));   // .../scripts/r53
const ROOT = join(HERE, '..', '..');                     // root repo (/opt/fcam-rebuilt)
const PAYLOAD = join(HERE, 'payload');
const ASING_DIR = join(HERE, 'asing');
const REPORT_PATH = join(HERE, 'r53-patch-report.txt');
const REPORT = [];

const sha256 = (buf) => createHash('sha256').update(buf).digest('hex');
const log = (line) => { console.log(line); REPORT.push(line); };
const env = (k) => process.env[k] === '1';
const sleep = (ms) => Atomics.wait(new Int32Array(new SharedArrayBuffer(4)), 0, 0, ms);

// ---- manifest R53 -----------------------------------------------------------
const FILES = [
  { path: 'worker/src/live.ts', type: 'create', sha256: '3c3420cd50c1386ef9ab41c837d3d8bfcd1c55fca12dbc739ef05cb8e7396593', size: 8384,
    desc: 'BARU — endpoint /api/live/* (hello, signal, snapshot, bye)' },
  { path: 'worker/migrations/0016_live_signaling.sql', type: 'create', sha256: '40f2f4626da1a4340fa544856ce8f53e2a42fd08fbee47935e6dc79f8dc3c8e0', size: 2379,
    desc: 'BARU — migrasi D1: live_state + live_signals + kolom precap & form' },
  { path: 'worker/src/shutter.ts', type: 'modify', basis: 'b0050c64561e2d30ba63edeab82c3ad1fa612747898bbcb6af57db2dda5b6316', sha256: '48846bd3cc1c4d847f7a58f29f3cabd999867fa661071f8984ae2169103b9c3d', size: 4006,
    desc: 'MODIF — id perintah + form Ruang Kendali + 2 endpoint precap' },
  { path: 'worker/src/index.ts', type: 'modify', basis: 'd9075cbd52dca94fbca044473ac9ecc9eedf68faad45a77d1e9e6bac0b824f6b', sha256: '51db438043fcff607eea8e770f20d7092a25348290ae5bd745aa8e20d774e7ec', size: 5138,
    desc: 'MODIF — daftarkan liveRoutes + perawatan cron live & shutter' },
];

const run = (title, cmd, args, opts = {}) => {
  log(`\n== ${title} ==`);
  log(`$ ${cmd} ${args.join(' ')}`);
  const r = spawnSync(cmd, args, {
    cwd: ROOT, stdio: ['pipe', 'inherit', 'inherit'],
    input: opts.input ?? '', maxBuffer: 32 * 1024 * 1024,
    env: { ...process.env, WRANGLER_SEND_METRICS: 'false', CI: '1' },
  });
  const ok = r.status === 0;
  log(ok ? `[OK] ${title} sukses` : `[GAGAL] ${title} gagal (exit ${r.status})`);
  return ok;
};

const selesai = (kode) => {
  REPORT.push(`\nSelesai: ${new Date().toISOString()} (exit ${kode})`);
  try { writeFileSync(REPORT_PATH, REPORT.join('\n') + '\n'); } catch { /* best effort */ }
  process.exit(kode);
};

const main = () => {
  log('== R53 PATCHER — live view backend ==');
  log(`Root: ${ROOT}`);
  let gagal = 0, pasang = 0, skip = 0;

  // ---- GERBANG 0: sanitas root ----
  log('\n== GERBANG 0: sanitas root ==');
  try {
    const pkg = JSON.parse(readFileSync(join(ROOT, 'package.json'), 'utf8'));
    if (pkg.name !== 'sekolah-lens-v2') throw new Error(`nama package tak cocok: ${pkg.name}`);
    if (!existsSync(join(ROOT, 'wrangler.jsonc'))) throw new Error('wrangler.jsonc tidak ada');
    log('[OK] root adalah pohon sekolah-lens-v2');
  } catch (e) { log(`[STOP] root tidak valid: ${e.message}`); selesai(1); }

  // ---- GERBANG 1: integritas payload ----
  log('\n== GERBANG 1: integritas payload (side file) ==');
  for (const f of FILES) {
    const p = join(PAYLOAD, f.path);
    if (!existsSync(p)) { log(`[STOP] side file absen: payload/${f.path}`); selesai(1); }
    const buf = readFileSync(p);
    const h = sha256(buf);
    if (h !== f.sha256 || buf.length !== f.size) {
      log(`[STOP] side file rusak: payload/${f.path} (sha256 ${h.slice(0, 16)}, ${buf.length}B — diharapkan ${f.sha256.slice(0, 16)}, ${f.size}B)`);
      selesai(1);
    }
  }
  log(`[OK] ${FILES.length} side file utuh (hash & ukuran cocok)`);

  // ---- GERBANG 2: precheck tiga-keadaan ----
  log('\n== GERBANG 2: precheck tiga-keadaan ==');
  const rencana = [];
  for (const f of FILES) {
    const p = join(ROOT, f.path);
    if (!existsSync(p)) {
      log(`  ${f.path} → HILANG → ${f.type === 'create' ? 'pasang baru' : 'pasang (WARNING: basis absen)'}`);
      rencana.push({ f, aksi: 'pasang' });
      continue;
    }
    const h = sha256(readFileSync(p));
    if (h === f.sha256) {
      log(`  ${f.path} → R53 TERPASANG → skip (idempoten)`);
      rencana.push({ f, aksi: 'skip' });
    } else if (f.type === 'modify' && h === f.basis) {
      log(`  ${f.path} → BASIS v2.51 (${h.slice(0, 16)}) → backup .r53 lalu timpa`);
      rencana.push({ f, aksi: 'timpa' });
    } else if (f.type === 'modify') {
      log(`  ${f.path} → ASING (${h.slice(0, 16)}, ${readFileSync(p).length}B) → backup forensik asing-* lalu timpa`);
      rencana.push({ f, aksi: 'timpa-asing' });
    } else {
      log(`  ${f.path} → ASING (${h.slice(0, 16)}, ${readFileSync(p).length}B) → STOP JUJUR (create tidak menimpa isi tak dikenal)`);
      selesai(1);
    }
  }

  if (!env('R53_ASAP')) { log('\nJeda 3 detik (R53_ASAP=1 untuk tanpa jeda)...'); sleep(3000); }

  // ---- LANGKAH 3: pasang ----
  log('\n== LANGKAH 3: pasang ==');
  mkdirSync(ASING_DIR, { recursive: true });
  for (const { f, aksi } of rencana) {
    const p = join(ROOT, f.path);
    const side = join(PAYLOAD, f.path);
    if (aksi === 'skip') { skip++; continue; }
    if (aksi.startsWith('timpa')) {
      if (aksi === 'timpa-asing') {
        const nama = `${f.path.replaceAll('/', '_')}.${sha256(readFileSync(p)).slice(0, 8)}.asing`;
        copyFileSync(p, join(ASING_DIR, nama));
        log(`  [ASING] ${f.path} disalin → scripts/r53/asing/${nama}`);
      }
      const bak = `${p}.r53`;
      if (!existsSync(bak)) { copyFileSync(p, bak); log(`  [BACKUP] ${f.path} → .r53 (keep-first)`); }
      else log('  [BACKUP] .r53 sudah ada — dipertahankan (keep-first)');
    }
    mkdirSync(dirname(p), { recursive: true });
    writeFileSync(p, readFileSync(side));
    const h = sha256(readFileSync(p));
    if (h !== f.sha256) { log(`  [STOP] verifikasi pasang gagal: ${f.path}`); selesai(1); }
    log(`  [PASANG] ${f.path} (${f.size}B, sha16 ${h.slice(0, 16)}) — ${f.desc}`);
    pasang++;
  }

  // ---- LANGKAH 4: typecheck worker ----
  if (env('R53_SKIP_BUILD')) log('\n== LANGKAH 4: TYPECHECK DILEWATI (R53_SKIP_BUILD=1) ==');
  else if (!run('LANGKAH 4: typecheck worker', 'npx', ['tsc', '--noEmit', '-p', 'worker/tsconfig.json'])) selesai(1);

  // ---- LANGKAH 5: migrasi D1 (SEBELUM deploy) ----
  if (env('R53_SKIP_MIGRATE')) log('\n== LANGKAH 5: MIGRASI DILEWATI (R53_SKIP_MIGRATE=1) ==');
  else if (!run('LANGKAH 5: migrasi D1 remote (0016_live_signaling)', 'npx',
    ['wrangler', 'd1', 'migrations', 'apply', 'sekolah-lens-v2', '--remote'], { input: 'y\n' })) selesai(1);

  // ---- LANGKAH 6: deploy worker ----
  if (env('R53_SKIP_DEPLOY')) log('\n== LANGKAH 6: DEPLOY DILEWATI (R53_SKIP_DEPLOY=1) ==');
  else if (!run('LANGKAH 6: deploy worker (wrangler deploy)', 'npx', ['wrangler', 'deploy'], { input: 'y\n' })) selesai(1);

  // ---- ringkasan ----
  log('\n== RINGKASAN R53 ==');
  log(`Terpasang : ${pasang} file`);
  log(`Skip      : ${skip} file (sudah versi R53)`);
  log(pasang + skip === FILES.length
    ? 'STATUS: SUKSES — backend live view terpasang.'
    : 'STATUS: BERMASALAH — periksa laporan.');
  log('\nUji end-to-end (setelah deploy):');
  log('  node scripts/r53/r53_e2e.mjs https://ALAMAT-APLIKASI login KODE_WORKSPACE PIN');
  log('(ALAMAT = URL dari keluaran wrangler deploy di atas / domain kustom sekolah.)');
  selesai(pasang + skip === FILES.length ? 0 : 1);
};

main();
