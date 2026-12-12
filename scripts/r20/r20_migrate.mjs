#!/usr/bin/env node
// ============================================================================
// R20 — SUARA & AUDIO — MIGRASI D1: photos.kind menerima 'audio'
// ============================================================================
// Patcher worker v2 berhenti jujur di gerbang 5: tabel photos punya
// CHECK (kind IN ('photo','video')) dan SQLite tidak bisa mengubah CHECK
// tanpa membangun ulang tabel. Skrip ini menuntaskan langkah itu dengan aman:
//
//   [1] Baca tata letak proyek (wrangler.jsonc/toml — sama seperti patcher v2)
//   [2] Baca skema LIVE D1 (sqlite_master): DDL photos, indeks, trigger,
//       tabel lain yang merujuk photos (FK)
//   [3] Gerbang: kolom kind wajib ada; CHECK kind harus tepat
//       ('photo','video'); CHECK mime (bila ada) harus berisi mime
//       gambar/video -> bentuk lain = berhenti jujur + lampiran DDL
//   [4] Tulis berkas migrasi NNNN_photos_kind_audio.sql:
//       buat photos_r20audio (CHECK + 'audio') -> salin data (kolom eksplisit)
//       -> DROP photos -> RENAME -> buat ulang indeks & trigger
//   [5] Backup seluruh database dulu (npx wrangler d1 export).
//       Lewati dengan R20_SKIP_EXPORT=1 (D1 Time Travel tetap jaring pengaman)
//   [6] Apply: 'd1 migrations apply' bila pelacak d1_migrations rapi,
//       selain itu 'd1 execute --file' (dilaporkan jujur)
//   [7] Verifikasi: CHECK memuat 'audio', jumlah baris tidak berkurang,
//       indeks & trigger utuh, tidak ada sisa photos_r20audio
//   [8] Jalankan ulang patcher worker R20 v2 (scripts/r20/r20_patch.mjs)
//       — lewati dengan R20_SKIP_PATCHER=1
//   [9] Laporan lengkap -> scripts/r20/r20-migrate-report.txt
//       (lampiran: skema D1 penuh + isi shared/filename.ts versi VPS
//        sebagai bahan gerbang 3 c.sh)
//
// Skrip TIDAK PERNAH memaksa: gerbang gagal -> berhenti jujur,
// tidak ada yang ditulis / di-apply di luar rencana. Idempoten: boleh
// dijalankan ulang (CHECK sudah 'audio' -> migrasi dilewati).
// ============================================================================
import fs from 'node:fs';
import path from 'node:path';
import { execSync } from 'node:child_process';
import { createHash } from 'node:crypto';
import { fileURLToPath } from 'node:url';

const STAGE = path.dirname(fileURLToPath(import.meta.url)); // scripts/r20
const ROOT = path.resolve(STAGE, '..', '..');                // akar proyek
const REPORT = path.join(STAGE, 'r20-migrate-report.txt');
const TOKEN_FILE = '/root/.cf-api-token';
const NEW_TABLE = 'photos_r20audio';
const sha256 = (b) => createHash('sha256').update(b).digest('hex');
const shq = (s) => "'" + String(s).replace(/'/g, "'\\''") + "'";

const report = [];
function log(s) { console.log(s); report.push(s); }
function logk(s) { console.log('  ' + s); report.push('  ' + s); }
function line(c = '=') { log(c.repeat(72)); }
function finish(code) {
  fs.writeFileSync(REPORT, report.join('\n') + '\n', 'utf8');
  console.log('\nLaporan lengkap: ' + REPORT);
  process.exit(code);
}
function fail(msg) {
  line('!');
  log('BERHENTI: ' + msg);
  log('Tidak ada perubahan yang diterapkan.');
  log('Kirim berkas scripts/r20/r20-migrate-report.txt ke saya untuk penyesuaian.');
  finish(1);
}
function dumpDdl(ddl) {
  log('  --- DDL photos (lengkap) ---');
  for (const l of String(ddl).split('\n')) log('  | ' + l);
}

const TOKEN = fs.existsSync(TOKEN_FILE) ? fs.readFileSync(TOKEN_FILE, 'utf8').trim() : (process.env.CLOUDFLARE_API_TOKEN || '');
const wranglerEnv = () => (TOKEN ? { CLOUDFLARE_API_TOKEN: TOKEN } : {});
function runInherit(cmd, timeoutMs = 900000, cwd) {
  log('$ ' + cmd);
  try {
    execSync(cmd, { cwd: cwd || ROOT, timeout: timeoutMs, shell: '/bin/bash', env: { ...process.env, ...wranglerEnv() }, stdio: 'inherit' });
    return true;
  } catch { return false; }
}

// ---------------------------------------------------------------------------
// PARSE JSONC (komentar // /* */ di luar string + koma buntut) — sama dgn v2
// ---------------------------------------------------------------------------
function parseWranglerJson(text) {
  let out = '';
  let i = 0;
  const n = text.length;
  while (i < n) {
    const c = text[i];
    const d = i + 1 < n ? text[i + 1] : '';
    if (c === '"') {
      out += c; i++;
      while (i < n) {
        const ch = text[i];
        if (ch === '\\' && i + 1 < n) { out += ch + text[i + 1]; i += 2; continue; }
        out += ch; i++;
        if (ch === '"') break;
      }
      continue;
    }
    if (c === '/' && d === '/') { while (i < n && text[i] !== '\n') i++; continue; }
    if (c === '/' && d === '*') { i += 2; while (i < n && !(text[i] === '*' && text[i + 1] === '/')) i++; i += 2; continue; }
    if (c === ',') {
      let j = i + 1;
      while (j < n) {
        const cj = text[j];
        const dj = j + 1 < n ? text[j + 1] : '';
        if (/\s/.test(cj)) { j++; continue; }
        if (cj === '/' && dj === '/') { while (j < n && text[j] !== '\n') j++; continue; }
        if (cj === '/' && dj === '*') { j += 2; while (j < n && !(text[j] === '*' && text[j + 1] === '/')) j++; j += 2; continue; }
        break;
      }
      if (j < n && (text[j] === '}' || text[j] === ']')) { i++; continue; }
    }
    out += c; i++;
  }
  return JSON.parse(out);
}

line();
log('R20 - SUARA & AUDIO - MIGRASI D1 photos.kind (' + new Date().toISOString() + ')');
log('Akar proyek : ' + ROOT);
line();

try {
  // -------------------------------------------------------------------------
  // [1] TATA LETAK
  // -------------------------------------------------------------------------
  log('[1] Membaca tata letak proyek...');
  let cfgPath = null, cfgIsJson = false;
  for (const cand of [
    { p: path.join(ROOT, 'wrangler.toml'), json: false },
    { p: path.join(ROOT, 'worker', 'wrangler.toml'), json: false },
    { p: path.join(ROOT, 'wrangler.json'), json: true },
    { p: path.join(ROOT, 'worker', 'wrangler.json'), json: true },
    { p: path.join(ROOT, 'wrangler.jsonc'), json: true },
    { p: path.join(ROOT, 'worker', 'wrangler.jsonc'), json: true },
  ]) if (fs.existsSync(cand.p)) { cfgPath = cand.p; cfgIsJson = cand.json; break; }
  if (!cfgPath) fail('wrangler.toml / wrangler.jsonc tidak ditemukan.');
  const cfgDir = path.dirname(cfgPath);
  if (!cfgIsJson) fail('Config wrangler.toml tidak didukung skrip ini (proyek memakai wrangler.jsonc).');
  let cfg = null;
  try { cfg = parseWranglerJson(fs.readFileSync(cfgPath, 'utf8')); }
  catch (e) { fail(path.basename(cfgPath) + ' tidak bisa diparse: ' + (e && e.message)); }
  const jD1 = Array.isArray(cfg.d1_databases) && cfg.d1_databases.length ? cfg.d1_databases[0] : null;
  if (!jD1) fail('wrangler.jsonc tidak memuat d1_databases.');
  const d1Name = jD1.database_name;
  if (!d1Name) fail('d1_databases[0].database_name tidak terbaca.');
  let migrationsDir = jD1.migrations_dir ? path.resolve(cfgDir, String(jD1.migrations_dir)) : null;
  const cfgHasMigDir = !!migrationsDir;
  if (!migrationsDir) {
    for (const c of ['worker/migrations', 'migrations']) {
      const p = path.join(ROOT, c);
      if (fs.existsSync(p)) { migrationsDir = p; break; }
    }
  }
  if (!migrationsDir || !fs.existsSync(migrationsDir)) fail('Folder migrasi tidak ditemukan.');
  const migFiles = fs.readdirSync(migrationsDir).filter(f => /^\d+.*\.sql$/i.test(f)).sort();
  logk('config wrangler: ' + path.relative(ROOT, cfgPath) + ' (JSON)');
  logk('D1            : binding=' + (jD1.binding || '?') + ' db=' + d1Name);
  logk('migrasi       : ' + path.relative(ROOT, migrationsDir) + ' (' + migFiles.length + ' berkas)' + (cfgHasMigDir ? '' : ' [deteksi otomatis — TIDAK tertulis di config]'));

  // -------------------------------------------------------------------------
  // [2] SKEMA LIVE
  // -------------------------------------------------------------------------
  function d1Query(sql, timeoutMs = 180000) {
    const cmd = 'npx wrangler d1 execute ' + d1Name + ' --remote --json --command ' + shq(sql);
    let raw = '';
    try {
      raw = execSync(cmd, {
        cwd: cfgDir, timeout: timeoutMs, shell: '/bin/bash',
        env: { ...process.env, ...wranglerEnv() },
        stdio: ['ignore', 'pipe', 'pipe'], maxBuffer: 64 * 1024 * 1024,
      }).toString();
    } catch (e) {
      const err = String((e && e.stderr && e.stderr.toString()) || (e && e.message) || e);
      throw new Error('wrangler d1 execute gagal: ' + err.slice(0, 500) + '\n  SQL: ' + sql.slice(0, 160));
    }
    let j = null;
    try { j = JSON.parse(raw); } catch {
      const a = raw.indexOf('['), b = raw.indexOf('{');
      const st = (a >= 0 && (b < 0 || a < b)) ? a : b;
      const en = Math.max(raw.lastIndexOf(']'), raw.lastIndexOf('}'));
      if (st >= 0 && en > st) { try { j = JSON.parse(raw.slice(st, en + 1)); } catch { j = null; } }
    }
    if (!j) throw new Error('Keluaran wrangler bukan JSON. Awal: ' + raw.slice(0, 200));
    const first = Array.isArray(j) ? j[0] : j;
    if (!first || first.success === false) throw new Error('D1 melaporkan gagal: ' + JSON.stringify(first).slice(0, 400));
    return Array.isArray(first.results) ? first.results : [];
  }

  log('[2] Membaca skema live D1 (sqlite_master)...');
  const sm = d1Query('SELECT type, name, tbl_name, sql FROM sqlite_master WHERE sql IS NOT NULL');
  const photosRow = sm.find(r => r.type === 'table' && String(r.name).toLowerCase() === 'photos');
  if (!photosRow) fail('Tabel photos tidak ditemukan di D1 remote.');
  const ddl = String(photosRow.sql || '');
  logk('photos DDL terbaca (' + ddl.length + ' karakter)');
  const idxRows = sm.filter(r => r.type === 'index' && r.tbl_name === 'photos');
  const trgRows = sm.filter(r => r.type === 'trigger' && r.tbl_name === 'photos');
  logk('indeks pada photos : ' + (idxRows.length ? idxRows.map(r => r.name).join(', ') : '(tidak ada)'));
  logk('trigger pada photos: ' + (trgRows.length ? trgRows.map(r => r.name).join(', ') : '(tidak ada)'));
  if (sm.some(r => String(r.name).toLowerCase() === NEW_TABLE))
    fail('Tabel sementara ' + NEW_TABLE + ' sudah ada di D1 (sisa percobaan lama?). Kirim laporan ini dulu.');
  const fkOut = /REFERENCES\s+"?photos"?\b/i.test(ddl);
  const refTables = sm.filter(r => r.type === 'table' && r.name !== 'photos' && r.sql && /REFERENCES\s+"?photos"?\b/i.test(String(r.sql)));
  logk('photos merujuk tabel lain (FK keluar): ' + (fkOut ? 'ADA' : 'tidak ada'));
  logk('tabel lain merujuk photos (FK masuk)  : ' + (refTables.length ? refTables.map(r => r.name).join(', ') : 'tidak ada'));
  for (const t of sm) {
    const m = String(t.sql || '').match(/CHECK\s*\([^)]*(?:photo_upload|video_upload)[^)]*\)/i);
    if (m && !/audio_upload/i.test(m[0]))
      logk('CATATAN: tabel ' + t.name + ' punya CHECK whitelist aksi -> patcher v2 nanti memakai fallback jujur (audio dicatat photo_upload).');
  }

  // -------------------------------------------------------------------------
  // [3] GERBANG CHECK kind / mime
  // -------------------------------------------------------------------------
  log('[3] Gerbang CHECK kolom kind/mime...');
  const flat = ddl.replace(/\n/g, ' ');
  if (!/(^|[,(\s])kind(\s|,)/.test(flat)) fail('Kolom photos.kind TIDAK ADA di skema live. Kirim laporan ini.');
  const kindCheck = flat.match(/CHECK\s*\([^)]*\bkind\b[^)]*\)/i);
  const mimeCheck = flat.match(/CHECK\s*\([^)]*\bmime\b[^)]*\)/i);
  const kindNeeds = !!(kindCheck && !/audio/i.test(kindCheck[0]));
  const mimeNeeds = !!(mimeCheck && !/audio/i.test(mimeCheck[0]));
  if (kindCheck) logk('CHECK kind: ' + kindCheck[0].trim().slice(0, 100));
  else logk('CHECK kind: (tidak ada)');
  if (mimeCheck) logk('CHECK mime: ' + mimeCheck[0].trim().slice(0, 100));
  else logk('CHECK mime: (tidak ada)');

  function extendInList(src, colName, makeNew) {
    const re = new RegExp('(\\b' + colName + '\\s+IN\\s*\\()([^)]*)(\\))', 'gi');
    let n = 0, bad = null;
    const out = src.replace(re, (whole, pre, list, post) => {
      const vals = list.split(',').map(s => s.trim()).filter(Boolean);
      const unq = vals.map(v => {
        const m = v.match(/^'(.*)'$/s) || v.match(/^"(.*)"$/s);
        return m ? m[1].toLowerCase() : null;
      });
      if (unq.some(v => v === null)) { bad = list; return whole; }
      const made = makeNew(vals, unq);
      if (made === null) { bad = list; return whole; }
      if (made === undefined) return whole; // sudah memuat semua
      n++;
      return pre + made + post;
    });
    return { out, n, bad };
  }

  let needMigrate = kindNeeds || mimeNeeds;
  let newDdl = ddl;
  let backupPath = null;
  if (!needMigrate) {
    logk(kindCheck || mimeCheck ? "CHECK sudah memuat 'audio' — migrasi TIDAK diperlukan (idempoten)." : 'photos tanpa CHECK kind/mime — migrasi TIDAK diperlukan.');
  } else {
    if (kindNeeds) {
      const r = extendInList(ddl, 'kind', (vals, unq) => {
        if (unq.includes('audio')) return undefined;
        if (unq.length === 2 && unq.includes('photo') && unq.includes('video')) return "'photo','video','audio'";
        return null;
      });
      if (r.bad || r.n === 0) { dumpDdl(ddl); fail('CHECK kind ada tetapi bukan bentuk IN (\'photo\',\'video\'): ' + (r.bad || '?') + ' — butuh penyesuaian manual.'); }
      newDdl = r.out;
      logk("CHECK kind -> ('photo','video','audio')");
    }
    if (mimeNeeds) {
      const AUDIO = ['audio/webm', 'audio/mp4', 'audio/wav', 'audio/mpeg'];
      const r = extendInList(newDdl, 'mime', (vals, unq) => {
        const missing = AUDIO.filter(x => !unq.includes(x));
        if (!missing.length) return undefined;
        if (!unq.every(v => /^(image|video)\//.test(v))) return null;
        return vals.join(',') + ',' + missing.map(m => "'" + m + "'").join(',');
      });
      if (r.bad || r.n === 0) { dumpDdl(ddl); fail('CHECK mime ada tetapi bentuknya tidak dikenali: ' + (r.bad || '?') + ' — butuh penyesuaian manual.'); }
      newDdl = r.out;
      logk('CHECK mime -> + 4 mime audio');
    }

    // -------------------------------------------------------------------------
    // [4] BANGUN MIGRASI (rebuild tabel)
    // -------------------------------------------------------------------------
    log('[4] Menyusun berkas migrasi rebuild tabel...');
    const head = newDdl.match(/^(.*?CREATE\s+(?:TEMP\s+|TEMPORARY\s+)?TABLE\s+(?:IF\s+NOT\s+EXISTS\s+)?)(["`\[]?)(photos)\2(\s*\()/i);
    if (!head) { dumpDdl(ddl); fail('Bentuk CREATE TABLE photos tidak dikenali.'); }
    newDdl = newDdl.replace(head[0], head[1] + head[2] + NEW_TABLE + head[2] + head[4]);
    if (!newDdl.includes(NEW_TABLE)) { dumpDdl(ddl); fail('Gagal mengganti nama tabel pada DDL.'); }

    // kolom untuk INSERT (kolom GENERATED selalu dilewati)
    function extractInner(s) {
      const open = s.indexOf('(');
      if (open < 0) return null;
      let depth = 0, str = null;
      for (let i = open; i < s.length; i++) {
        const c = s[i];
        if (str) { if (c === '\\') { i++; continue; } if (c === str) str = null; continue; }
        if (c === "'" || c === '"') { str = c; continue; }
        if (c === '(') depth++;
        else if (c === ')') { depth--; if (depth === 0) return s.slice(open + 1, i); }
      }
      return null;
    }
    function splitTop(s) {
      const parts = []; let cur = '', depth = 0, str = null;
      for (let i = 0; i < s.length; i++) {
        const c = s[i];
        if (str) { cur += c; if (c === '\\') { cur += s[++i] || ''; continue; } if (c === str) str = null; continue; }
        if (c === "'" || c === '"') { str = c; cur += c; continue; }
        if (c === '(') { depth++; cur += c; continue; }
        if (c === ')') { depth--; cur += c; continue; }
        if (c === ',' && depth === 0) { parts.push(cur.trim()); cur = ''; continue; }
        cur += c;
      }
      if (cur.trim()) parts.push(cur.trim());
      return parts;
    }
    const inner = extractInner(ddl);
    const colTokens = [];
    if (inner) for (const def of splitTop(inner)) {
      if (/^(PRIMARY\s+KEY|UNIQUE|CHECK|FOREIGN\s+KEY|CONSTRAINT)\b/i.test(def)) continue;
      const m = def.match(/^("(?:[^"]|"")+"|\[[^\]]+\]|`[^`]+`|[A-Za-z_][A-Za-z0-9_$]*)/);
      if (!m) { dumpDdl(ddl); fail('Definisi kolom tidak terbaca: ' + def.slice(0, 80)); }
      const generated = /GENERATED\s+ALWAYS/i.test(def) || /(^|\s)AS\s*\(/i.test(def);
      colTokens.push({ token: m[0], generated });
      if (generated) logk('kolom GENERATED dilewati saat salin data: ' + m[0]);
    }
    if (!colTokens.length) { dumpDdl(ddl); fail('Daftar kolom photos tidak terbaca dari DDL.'); }
    const colList = colTokens.filter(c => !c.generated).map(c => c.token).join(', ');

    // nomor migrasi berikutnya (idempoten bila berkas dengan nama sama sudah ada)
    const others = migFiles.filter(f => !/_photos_kind_audio\.sql$/.test(f));
    const nums = others.map(f => parseInt(f.match(/^(\d+)/)[1], 10)).filter(x => !isNaN(x));
    const width = others.length && others[0].match(/^(\d+)_/) ? others[0].match(/^(\d+)_/)[1].length : 4;
    const mine = migFiles.filter(f => /_photos_kind_audio\.sql$/.test(f));
    const newName = mine.length ? mine[mine.length - 1] : String((nums.length ? Math.max(...nums) : 0) + 1).padStart(width, '0') + '_photos_kind_audio.sql';
    const newMigPath = path.join(migrationsDir, newName);

    // AUTOINCREMENT: pertahankan nomor urut tertinggi yang pernah tercatat
    let seqLine = '';
    if (/\bAUTOINCREMENT\b/i.test(ddl)) {
      let seq = 0, maxId = 0;
      try { const rs = d1Query("SELECT seq FROM sqlite_sequence WHERE name='photos'", 60000); if (rs.length) seq = Number(rs[0].seq) || 0; } catch {}
      try { const rs = d1Query('SELECT MAX(rowid) AS m FROM photos', 60000); if (rs.length && rs[0].m != null) maxId = Number(rs[0].m) || 0; } catch {}
      const want = Math.max(seq, maxId);
      if (want > 0) {
        seqLine = '\n-- pertahankan nomor urut AUTOINCREMENT tertinggi\nINSERT OR REPLACE INTO sqlite_sequence (name, seq) VALUES (\'photos\', ' + want + ');';
        logk('AUTOINCREMENT terdeteksi — urutan dipertahankan sampai ' + want);
      }
    }

    const needDefer = fkOut || refTables.length > 0;
    const migSql = [
      '-- ====================================================================',
      '-- R20 SUARA & AUDIO — ' + newName,
      "-- Perluas CHECK kolom kind pada tabel photos agar menerima 'audio'",
      '-- (SQLite tidak bisa mengubah CHECK lama -> tabel dibangun ulang:',
      '--  salinan struktur+data -> DROP -> RENAME; indeks/trigger dibuat ulang).',
      '-- Dibuat otomatis oleh scripts/r20/r20_migrate.mjs pada ' + new Date().toISOString(),
      '-- ====================================================================',
      '',
      needDefer ? 'PRAGMA defer_foreign_keys = true;' : '-- (tidak ada FK yang melibatkan photos — pragma defer tidak diperlukan)',
      '',
      newDdl.replace(/\s+$/, '') + ';',
      '',
      '-- salin seluruh data (kolom eksplisit, urutan aman)',
      'INSERT INTO ' + NEW_TABLE + ' (' + colList + ')',
      'SELECT ' + colList + ' FROM photos;',
      '',
      '-- hapus tabel lama, lalu ambil alih namanya',
      'DROP TABLE photos;',
      'ALTER TABLE ' + NEW_TABLE + ' RENAME TO photos;' + seqLine,
      ...(idxRows.length ? ['', '-- indeks asli dibuat ulang (ikut terhapus bersama tabel lama)'] : []),
      ...idxRows.map(i => String(i.sql).trim().replace(/;?\s*$/, '') + ';'),
      ...(trgRows.length ? ['', '-- trigger asli dibuat ulang'] : []),
      ...trgRows.map(t => String(t.sql).trim().replace(/;?\s*$/, '') + ';'),
      '',
    ].join('\n');
    fs.writeFileSync(newMigPath, migSql, 'utf8');
    logk('berkas migrasi ditulis: ' + path.relative(ROOT, newMigPath));
    log('  --- ISI MIGRASI ---');
    for (const l of migSql.split('\n')) log('  ' + l);

    // -------------------------------------------------------------------------
    // [5] HITUNG BARIS + BACKUP
    // -------------------------------------------------------------------------
    log('[5] Hitung baris + backup database SEBELUM apply...');
    const countBefore = Number(d1Query('SELECT COUNT(*) AS n FROM photos')[0].n);
    logk('jumlah baris photos sekarang: ' + countBefore);
    if (process.env.R20_SKIP_EXPORT === '1') {
      logk('R20_SKIP_EXPORT=1 -> backup export DILEWATI (atas tanggung jawab Anda).');
    } else {
      const ts = new Date().toISOString().replace(/[:.]/g, '-').slice(0, 19);
      backupPath = path.join(STAGE, 'r20-backup-' + d1Name + '-' + ts + '.sql');
      logk('menjalankan backup export (bisa makan waktu beberapa menit)...');
      const okb = runInherit('npx wrangler d1 export ' + d1Name + ' --remote --output ' + shq(backupPath), 900000, cfgDir);
      if (!okb || !fs.existsSync(backupPath) || fs.statSync(backupPath).size === 0)
        fail('Backup export GAGAL — TIDAK melanjutkan apply.\n' +
             '  Opsi: (a) lihat pesan error di atas, perbaiki lalu jalankan ulang;\n' +
             '  (b) jalankan ulang dengan:  R20_SKIP_EXPORT=1 node scripts/r20/r20_migrate.mjs\n' +
             '      (lanjut tanpa berkas backup — D1 Time Travel tetap tersedia sebagai jaring pengaman).');
      logk('backup OK -> ' + path.relative(ROOT, backupPath) + ' (' + fs.statSync(backupPath).size + ' byte)');
    }

    // -------------------------------------------------------------------------
    // [6] APPLY
    // -------------------------------------------------------------------------
    log('[6] Menerapkan migrasi ke D1 remote...');
    let appliedNames = null;
    try { appliedNames = d1Query('SELECT name FROM d1_migrations', 60000).map(r => String(r.name)); }
    catch { appliedNames = null; }
    let applyMode = 'execute-file';
    if (Array.isArray(appliedNames)) {
      const applied = new Set(appliedNames);
      const unapplied = others.filter(f => !applied.has(f));
      const ghost = appliedNames.filter(n => !migFiles.includes(n));
      logk('pelacak d1_migrations: ' + applied.size + ' tercatat' + (ghost.length ? ' | entri tanpa berkas lokal: ' + ghost.join(', ') : ''));
      if (unapplied.length === 0 && cfgHasMigDir) applyMode = 'migrations-apply';
      else if (unapplied.length > 0) logk('berkas lokal belum tercatat di pelacak: ' + unapplied.join(', ') + ' -> JANGAN pakai migrations apply');
      else if (!cfgHasMigDir) logk('config tanpa migrations_dir -> JANGAN pakai migrations apply (agar tidak salah folder)');
    } else logk('tabel d1_migrations tidak terbaca -> pakai execute --file (pelacak tidak dipakai proyek ini)');
    logk('jalur apply: ' + (applyMode === 'migrations-apply' ? 'npx wrangler d1 migrations apply (tercatat di pelacak)' : 'npx wrangler d1 execute --file (TIDAK tercatat di pelacak — dilaporkan jujur)'));
    const okApply = applyMode === 'migrations-apply'
      ? runInherit('npx wrangler d1 migrations apply ' + d1Name + ' --remote', 900000, cfgDir)
      : runInherit('npx wrangler d1 execute ' + d1Name + ' --remote --file ' + shq(newMigPath), 900000, cfgDir);
    if (!okApply)
      fail('Apply migrasi GAGAL (lihat pesan di atas). Kemungkinan besar TIDAK ada perubahan yang terjadi (D1 menjalankan migrasi secara atomik).\n' +
           '  Kirim laporan ini + pesan errornya. Rollback darurat: D1 Time Travel / berkas backup di scripts/r20/.');

    // -------------------------------------------------------------------------
    // [7] VERIFIKASI
    // -------------------------------------------------------------------------
    log('[7] Verifikasi pasca-apply...');
    const sm2 = d1Query("SELECT type, name, tbl_name, sql FROM sqlite_master WHERE tbl_name='photos' OR name='" + NEW_TABLE + "'");
    const t2 = sm2.find(r => r.type === 'table' && r.name === 'photos');
    if (!t2) fail('VERIFIKASI GAGAL: tabel photos tidak ditemukan setelah migrasi! Kirim laporan ini SEGERA.');
    const flat2 = String(t2.sql).replace(/\n/g, ' ');
    const kc2 = flat2.match(/CHECK\s*\([^)]*\bkind\b[^)]*\)/i);
    if (!kc2 || !/audio/i.test(kc2[0]))
      fail("VERIFIKASI GAGAL: CHECK kind belum memuat 'audio'. DDL kini: " + flat2.slice(0, 400));
    logk("CHECK kind kini: " + kc2[0].trim().slice(0, 100));
    if (/\bmime\b[^)]*CHECK|CHECK\s*\([^)]*\bmime\b/i.test(flat2) && mimeNeeds) {
      const mc2 = flat2.match(/CHECK\s*\([^)]*\bmime\b[^)]*\)/i);
      if (mc2 && !/audio/i.test(mc2[0])) fail('VERIFIKASI GAGAL: CHECK mime belum memuat audio. DDL kini: ' + flat2.slice(0, 400));
    }
    let countAfter = null;
    try { countAfter = Number(d1Query('SELECT COUNT(*) AS n FROM photos')[0].n); } catch {}
    if (countAfter == null) logk('PERHATIAN: jumlah baris pasca-apply tidak terbaca.');
    else if (countAfter < countBefore)
      fail('VERIFIKASI GAGAL: jumlah baris BERKURANG (sebelum=' + countBefore + ', sesudah=' + countAfter + ').\n' +
           '  Jangan panik — kirim laporan ini; backup tersedia di scripts/r20/ + D1 Time Travel.');
    else if (countAfter > countBefore) logk('jumlah baris naik ' + countBefore + ' -> ' + countAfter + ' (unggahan baru selama migrasi — wajar di aplikasi hidup)');
    else logk('jumlah baris sama: ' + countBefore);
    const idx2 = sm2.filter(r => r.type === 'index' && r.tbl_name === 'photos' && r.name && !/^sqlite_autoindex/.test(String(r.name))).map(r => r.name).sort();
    const idx1 = idxRows.map(r => r.name).sort();
    if (JSON.stringify(idx2) !== JSON.stringify(idx1))
      fail('VERIFIKASI GAGAL: daftar indeks berubah.\n  sebelum: ' + idx1.join(', ') + '\n  sesudah: ' + idx2.join(', '));
    const trg2 = sm2.filter(r => r.type === 'trigger' && r.tbl_name === 'photos').map(r => r.name).sort();
    const trg1 = trgRows.map(r => r.name).sort();
    if (JSON.stringify(trg2) !== JSON.stringify(trg1))
      fail('VERIFIKASI GAGAL: daftar trigger berubah.\n  sebelum: ' + trg1.join(', ') + '\n  sesudah: ' + trg2.join(', '));
    if (sm2.some(r => String(r.name).toLowerCase() === NEW_TABLE))
      fail('VERIFIKASI GAGAL: tabel sementara ' + NEW_TABLE + ' masih ada (RENAME tidak jalan?). Kirim laporan ini.');
    logk('semua verifikasi lolos');
  }

  // -------------------------------------------------------------------------
  // [8] PATCHER WORKER R20 v2
  // -------------------------------------------------------------------------
  log('[8] Patcher worker R20 v2...');
  if (process.env.R20_SKIP_PATCHER === '1') {
    logk('R20_SKIP_PATCHER=1 -> dilewati. Jalankan manual: node scripts/r20/r20_patch.mjs');
  } else {
    const p = path.join(STAGE, 'r20_patch.mjs');
    let patcherTxt = '';
    try { patcherTxt = fs.readFileSync(p, 'utf8'); } catch {}
    if (fs.existsSync(p) && /PATCHER WORKER v2/.test(patcherTxt)) {
      logk('menjalankan ulang patcher v2 (gerbangnya sendiri berlaku; tsc + build + deploy + asap ikut berjalan)...');
      log('-'.repeat(72));
      const okp = runInherit('node ' + shq(p), 1800000, ROOT);
      log('-'.repeat(72));
      logk(okp ? 'patcher v2 SELESAI OK (lihat scripts/r20/r20-report.txt)' : 'patcher v2 BERHENTI/GAGAL — kirim scripts/r20/r20-report.txt');
    } else {
      logk('scripts/r20/r20_patch.mjs (v2) tidak ditemukan/dikenali — jalankan manual seperti biasa.');
    }
  }

  // -------------------------------------------------------------------------
  // [9] VERDICT + LAMPIRAN
  // -------------------------------------------------------------------------
  line();
  log('VERDICT: ' + (needMigrate ? 'SUKSES — photos.kind kini menerima ' + "'audio'" : 'TIDAK PERLU MIGRASI (skema sudah sesuai)'));
  if (needMigrate && backupPath) log('Backup pra-apply : ' + path.relative(ROOT, backupPath));
  log('ROLLBACK MIGRASI (hanya bila benar-benar diperlukan — hubungi saya dulu):');
  log('  - D1 Time Travel: npx wrangler d1 time-travel ' + d1Name + ' --timestamp "<waktu sebelum apply>"');
  if (backupPath) log('  - Berkas backup : scripts/r20/' + path.basename(backupPath));
  line();

  log('');
  line();
  log('LAMPIRAN 1: skema D1 live (semua objek) — bahan analisa');
  line();
  for (const r of sm) {
    log('[' + r.type + '] ' + r.name + (r.tbl_name && r.tbl_name !== r.name ? ' (pada ' + r.tbl_name + ')' : ''));
    log('  ' + String(r.sql || '').replace(/\n/g, '\n  '));
  }

  log('');
  line();
  log('LAMPIRAN 2: shared/filename.ts versi VPS (bahan gerbang 3 c.sh)');
  line();
  const fnPath = path.join(ROOT, 'shared', 'filename.ts');
  if (fs.existsSync(fnPath)) {
    const buf = fs.readFileSync(fnPath);
    const txt = buf.toString('utf8');
    log('ukuran : ' + buf.length + ' byte | sha256: ' + sha256(buf));
    log('baris  : ' + txt.split('\n').length + ' | diakhiri baris-baru: ' + (txt.endsWith('\n') ? 'ya' : 'TIDAK') + ' | CRLF: ' + (txt.includes('\r') ? 'ADA' : 'tidak'));
    log('---- MULAI ISI BERKAS ----');
    for (const l of txt.split('\n')) log('|' + l);
    log('---- AKHIR ISI BERKAS ----');
  } else log('(tidak ditemukan: ' + fnPath + ')');

  log('');
  line();
  log('LANGKAH BERIKUTNYA:');
  log(' 1) Kirim isi berkas ini (scripts/r20/r20-migrate-report.txt) ke saya.');
  log(' 2) Bila patcher v2 berhenti di gerbangnya: kirim juga scripts/r20/r20-report.txt.');
  log(" 3) Gerbang 3 (shared/filename.ts) akan saya sesuaikan dari LAMPIRAN 2, lalu saya");
  log('    kirim ulang BLOK 4 klien R20 (c.sh) yang sudah diperbarui.');
  line();
  finish(0);
} catch (e) {
  line('!');
  log('ERROR TAK TERDUGA: ' + ((e && e.message) || String(e)));
  if (e && e.stderr) log('stderr: ' + String(e.stderr).slice(0, 1500));
  log('Tidak ada perubahan yang diterapkan. Kirim scripts/r20/r20-migrate-report.txt ke saya.');
  finish(1);
}
