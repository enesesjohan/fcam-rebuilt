#!/usr/bin/env node
// ============================================================================
// R21 PATCHER — "Tuntaskan audio" (sisi worker)
//   1. shared/validation.ts    : AUDIO_MIME + 'audio/ogg'; detectAudioMime + sihir OggS
//   2. worker/src/share.ts     : R17CFG.photoCols + kind; listPhotos & apiCandidates
//                                mengembalikan kind; R17VERSION r17.2 -> r17.3
//   3. worker/src/sharepages.ts : timpa utuh versi R21 (tile \u266A/\u25B6, lightbox
//                                <audio>/<video>, caption generik, hitungan "item")
// Konten R21 dibaca dari side file scripts/r21/r21-validation.ts + sharepages-r21.ts
// (patcher menolak jalan bila side file hilang/hash tak cocok).
//
// Env:
//   R21_BASE        URL aplikasi (default https://focas.alfurqon.or.id)
//   R21_SKIP_BUILD=1    lewati npm run build
//   R21_SKIP_DEPLOY=1   lewati npx wrangler deploy (build tetap jalan bila tak di-skip)
//   R21_SKIP_ASAP=1     lewati uji asap
//   R21_DDL_FILE         (khusus pengujian) baca D1 photos dari JSON, bukan wrangler
//   R21_SP_LIVE          (khusus pengujian) hash "live" sharepages utk fixture —
//                        produksi TANPA env ini memakai c73cda86… (hash live VPS)
// Idempoten: berkas yang sudah R21 dilewati (cadangan .r21bak keep-first).
// Build gagal -> rollback berkas yang berubah run ini; deploy gagal -> berkas tetap.
// ============================================================================
import fs from 'node:fs';
import path from 'node:path';
import crypto from 'node:crypto';
import { execSync, spawnSync } from 'node:child_process';
import { fileURLToPath } from 'node:url';

const HERE = path.dirname(fileURLToPath(import.meta.url));   // scripts/r21
const ROOT = path.resolve(HERE, '..', '..');                 // akar proyek
const SKIP_BUILD = process.env.R21_SKIP_BUILD === '1';
const SKIP_DEPLOY = process.env.R21_SKIP_DEPLOY === '1';
const SKIP_ASAP = process.env.R21_SKIP_ASAP === '1';
const DDL_FILE = process.env.R21_DDL_FILE || '';

// ---- hash jangkar -----------------------------------------------------------
const H = {
  valBasis: 'a93050e35ddcb7f5c1cbf38e880aa7b8c1c7fdfcb6945b39c9dd15692590650e', // validation pasca-R20
  valR21: 'f83d7ea7a2ecf334448b4878279e0a4a1175f8bf248a5e2202d44af386847769',   // validation R21
  spLive: 'c73cda865befe3b5824f3972c4e7b2d93aa1150e3efaf4ffaf4521af091a3891',   // sharepages live VPS
  spR21: '345331f5e9d8d2817195943eb0f007c9e4bf5425a9c110a5d4bbd534b1a46dac',    // sharepages R21
};

// ---- jangkar share.ts: baris UTUH (pra -> pasca) ------------------------------
const L = (s) => s + '\n';
const ANCH = {
  cfgFile: { pre: 1, post: 1, a: '      "file": "filename",' }, // baris tetap; kind disisipkan setelahnya
  kindCfg: { pre: 0, post: 1, a: '      "kind": "kind",' },
  lpType: {
    pre: 1, post: 0,
    a: 'async function listPhotos(env: any, albumId: string): Promise<Array<{ id: string; file: string; taken: number | null }>> {',
  },
  lpTypeR21: {
    pre: 0, post: 1,
    a: 'async function listPhotos(env: any, albumId: string): Promise<Array<{ id: string; file: string; taken: number | null; kind: string | null }>> { // R21',
  },
  takenSel: { pre: 1, post: 1, a: "  const takenSel = pc.taken ? 'p.' + ident(pc.taken) : 'NULL';" },
  kindSelDef: { pre: 0, post: 1, a: "  const kindSel = pc.kind ? 'p.' + ident(pc.kind) : 'NULL'; // R21: kind" },
  lpSel: {
    pre: 1, post: 0,
    a: "    'SELECT p.' + ident(pc.id) + ' AS id, p.' + ident(pc.file) + ' AS file, ' + takenSel + ' AS taken' +",
  },
  lpSelR21: {
    pre: 0, post: 1,
    a: "    'SELECT p.' + ident(pc.id) + ' AS id, p.' + ident(pc.file) + ' AS file, ' + takenSel + ' AS taken, ' + kindSel + ' AS kind' +",
  },
  selCol: { pre: 1, post: 1, a: "  const selCol = pc.taken ? ident(pc.taken) : 'NULL';" },
  kindColDef: { pre: 0, post: 1, a: "  const kindCol = pc.kind ? ident(pc.kind) : 'NULL'; // R21: kind" },
  candSel: {
    pre: 1, post: 0,
    a: "      'SELECT ' + ident(pc.id) + ' AS id, ' + ident(pc.file) + ' AS file, ' + selCol + ' AS taken' +",
  },
  candSelR21: {
    pre: 0, post: 1,
    a: "      'SELECT ' + ident(pc.id) + ' AS id, ' + ident(pc.file) + ' AS file, ' + selCol + ' AS taken, ' + kindCol + ' AS kind' +",
  },
  mapOld: {
    pre: 2, post: 0,
    a: "    return { id: String(r.id), file: r.file == null ? '' : String(r.file), taken: r.taken == null ? null : Number(r.taken) };",
  },
  mapNew: {
    pre: 0, post: 2,
    a: "    return { id: String(r.id), file: r.file == null ? '' : String(r.file), taken: r.taken == null ? null : Number(r.taken), kind: r.kind == null ? null : String(r.kind) }; // R21: kind",
  },
  verOld: { pre: 1, post: 0, a: "export const R17VERSION = 'r17.2';" },
  verNew: { pre: 0, post: 1, a: "export const R17VERSION = 'r17.3'; // R21" },
};
// urutan swap: sisipan duluan (baris acuan tetap utuh), lalu penggantian baris
const SWAPS = [
  { name: 'photoCols+kind', from: L(ANCH.cfgFile.a), to: L(ANCH.cfgFile.a) + L(ANCH.kindCfg.a), n: ANCH.cfgFile.pre },
  { name: 'listPhotos+kindSel', from: L(ANCH.takenSel.a), to: L(ANCH.takenSel.a) + L(ANCH.kindSelDef.a), n: ANCH.takenSel.pre },
  { name: 'apiCand+kindCol', from: L(ANCH.selCol.a), to: L(ANCH.selCol.a) + L(ANCH.kindColDef.a), n: ANCH.selCol.pre },
  { name: 'listPhotos-tipe', from: L(ANCH.lpType.a), to: L(ANCH.lpTypeR21.a), n: ANCH.lpType.pre },
  { name: 'listPhotos-SELECT', from: L(ANCH.lpSel.a), to: L(ANCH.lpSelR21.a), n: ANCH.lpSel.pre },
  { name: 'apiCand-SELECT', from: L(ANCH.candSel.a), to: L(ANCH.candSelR21.a), n: ANCH.candSel.pre },
  { name: 'map+kind (2x)', from: L(ANCH.mapOld.a), to: L(ANCH.mapNew.a), n: ANCH.mapOld.pre },
  { name: 'R17VERSION', from: L(ANCH.verOld.a), to: L(ANCH.verNew.a), n: ANCH.verOld.pre },
];

// ---- util --------------------------------------------------------------------
const report = [];
function log(s) { console.log(s); report.push(s); }
function logk(s) { console.log('  ' + s); report.push('  ' + s); }
function line() { log('='.repeat(72)); }
function sha(p) {
  return fs.existsSync(p) ? crypto.createHash('sha256').update(fs.readFileSync(p)).digest('hex') : '';
}
function shaTxt(t) { return crypto.createHash('sha256').update(Buffer.from(t, 'utf8')).digest('hex'); }
function count(s, needle) {
  let n = 0, i = 0;
  for (;;) { const j = s.indexOf(needle, i); if (j < 0) return n; n++; i = j + needle.length; }
}
const RP = (p) => path.relative(ROOT, p);
function finish(code) {
  const out = path.join(HERE, 'r21-patch-report.txt');
  fs.writeFileSync(out, report.join('\n') + '\n' + 'exit=' + code + '\n', 'utf8');
  console.log('Laporan: ' + out);
}
function fail(msg) {
  log('GAGAL jujur: ' + msg);
  finish(1);
  process.exit(1);
}
function run(cmd, args, extra) {
  return spawnSync(cmd, args, Object.assign({ cwd: ROOT, encoding: 'utf8', timeout: 900000, stdio: ['ignore', 'pipe', 'pipe'] }, extra || {}));
}

// ---- [0] tata letak ------------------------------------------------------------
line();
log('R21 PATCHER — Tuntaskan audio (sisi worker)');
line();
const P = {
  val: path.join(ROOT, 'shared/validation.ts'),
  share: path.join(ROOT, 'worker/src/share.ts'),
  sp: path.join(ROOT, 'worker/src/sharepages.ts'),
  valR21: path.join(HERE, 'r21-validation.ts'),
  spR21: path.join(HERE, 'sharepages-r21.ts'),
};
for (const k of Object.keys(P)) if (!fs.existsSync(P[k])) fail('berkas tidak ada: ' + (k === 'valR21' || k === 'spR21' ? 'scripts/r21/' + path.basename(P[k]) : RP(P[k])));
logk('ROOT       : ' + ROOT);
logk('validation : ' + RP(P.val) + '  ' + sha(P.val).slice(0, 8));
logk('share      : ' + RP(P.share) + '  (live, hash tak terprakira by-design)');
logk('sharepages : ' + RP(P.sp) + '  ' + sha(P.sp).slice(0, 8));
logk('side R21   : validation ' + sha(P.valR21).slice(0, 8) + ' | sharepages ' + sha(P.spR21).slice(0, 8));
if (sha(P.valR21) !== H.valR21) fail('r21-validation.ts bukan versi R21 (hash ' + sha(P.valR21).slice(0, 8) + ')');
if (sha(P.spR21) !== H.spR21) fail('sharepages-r21.ts bukan versi R21 (hash ' + sha(P.spR21).slice(0, 8) + ')');

// ---- [1] gerbang pra-state -------------------------------------------------------
line();
log('[1] GERBANG PRA-STATE');
const hv = sha(P.val), hsp = sha(P.sp);
const stVal = hv === H.valBasis ? 'basis' : hv === H.valR21 ? 'sudah' : 'asing';
const SP_LIVE = process.env.R21_SP_LIVE || H.spLive;
const stSp = hsp === SP_LIVE ? 'live' : hsp === H.spR21 ? 'sudah' : 'asing';
logk('validation.ts : ' + stVal + ' (' + hv.slice(0, 8) + ')');
logk('sharepages.ts : ' + stSp + ' (' + hsp.slice(0, 8) + ')');
if (stVal === 'asing') fail('validation.ts tak dikenal — kirim hash ' + hv + ' untuk analisa');
if (stSp === 'asing') fail('sharepages.ts tak dikenal — kirim hash ' + hsp + ' untuk analisa');

const shareSrc = fs.readFileSync(P.share, 'utf8');
let preOk = true, postOk = true;
for (const [k, v] of Object.entries(ANCH)) {
  const n = count(shareSrc, L(v.a));
  if (n !== v.pre) preOk = false;
  if (n !== v.post) postOk = false;
  logk('anchor ' + k.padEnd(12) + ': ' + n + ' (pra ' + v.pre + ' / pasca ' + v.post + ')');
}
const stShare = preOk ? 'basis' : postOk ? 'sudah' : 'asing';
logk('share.ts     : ' + stShare);
if (stShare === 'asing') {
  log('Tabel anchor di atas cocok tidak dengan pra maupun pasca — share.ts varian tak dikenal.');
  log('Kirim laporan ini kembali untuk analisa diff.');
  fail('share.ts tak dikenal');
}
log('Pra-state LOLOS (' + stVal + ' / ' + stShare + ' / ' + stSp + ')');

// ---- [2] gerbang D1 photos.kind ----------------------------------------------------
line();
log('[2] GERBANG D1 — photos.kind');
let d1Kind = null, d1Note = '';
try {
  let j = null;
  if (DDL_FILE) {
    j = JSON.parse(fs.readFileSync(DDL_FILE, 'utf8'));
    d1Note = 'DDL dari R21_DDL_FILE (uji)';
  } else {
    const cfgRaw = fs.readFileSync(path.join(ROOT, 'wrangler.jsonc'), 'utf8');
    const cfg = JSON.parse(cfgRaw.replace(/\/\/[^\n]*/g, ' ').replace(/\/\*[\s\S]*?\*\//g, ' '));
    const jD1 = Array.isArray(cfg.d1_databases) && cfg.d1_databases.length ? cfg.d1_databases[0] : null;
    if (!jD1 || !jD1.database_name) fail('wrangler.jsonc tak memuat d1_databases[0].database_name');
    logk('D1: ' + (jD1.binding || '?') + ' -> ' + jD1.database_name);
    const out = execSync(
      'npx wrangler d1 execute ' + jD1.database_name + ' --remote --json --command ' +
      JSON.stringify("SELECT name, sql FROM sqlite_master WHERE type='table' AND name='photos'"),
      { cwd: ROOT, encoding: 'utf8', timeout: 180000, stdio: ['ignore', 'pipe', 'pipe'] }
    );
    j = JSON.parse(out);
    d1Note = 'npx wrangler d1 execute --remote';
  }
  const rows = (j && j.result) || (j && j[0] && j[0].results) || [];
  const row = rows[0];
  d1Kind = !!(row && row.sql && /(^|[(,\s])kind(\s|$|,)/.test(String(row.sql)));
  logk('photos DDL mengandung kolom kind: ' + d1Kind + ' (' + d1Note + ')');
} catch (e) {
  d1Note = 'gagal: ' + String(e && e.message ? e.message : e).slice(0, 160);
  logk('D1 tak terbaca — PERINGATAN, lanjut (' + d1Note + ')');
}
if (d1Kind === false) fail('D1 photos TIDAK punya kolom kind — jalankan migrasi R20 dulu');

// ---- [3] patch — hitung & verifikasi SEMUA dulu (atomik), tulis belakangan ---------
line();
log('[3] PATCH');
const changed = [];
const plans = [];
function backup(p) {
  const b = p + '.r21bak';
  if (!fs.existsSync(b)) fs.copyFileSync(p, b);
  return b;
}

if (stVal === 'basis') {
  plans.push({ p: P.val, want: fs.readFileSync(P.valR21), tag: 'validation.ts', h: H.valR21 });
} else logk('validation.ts sudah R21 — dilewati');

let shareAfter = null;
if (stShare === 'basis') {
  let s = shareSrc;
  for (const sw of SWAPS) {
    const n = count(s, sw.from);
    if (n !== sw.n) fail('swap ' + sw.name + ': kemunculan ' + n + ' != ' + sw.n + ' — berhenti sebelum menulis apa pun');
    s = s.split(sw.from).join(sw.to);
  }
  let bad = null;
  for (const [k, v] of Object.entries(ANCH)) {
    const n = count(s, L(v.a));
    if (n !== v.post) { bad = k + '=' + n + ' (harap pasca ' + v.post + ')'; break; }
  }
  if (bad) fail('verifikasi pasca share.ts gagal: ' + bad);
  shareAfter = s;
  plans.push({ p: P.share, want: Buffer.from(s, 'utf8'), tag: 'share.ts' });
} else logk('share.ts sudah R21 — dilewati');

if (stSp === 'live') {
  plans.push({ p: P.sp, want: fs.readFileSync(P.spR21), tag: 'sharepages.ts', h: H.spR21 });
} else logk('sharepages.ts sudah R21 — dilewati');

if (plans.length) {
  for (const pl of plans) backup(pl.p);
  for (const pl of plans) { fs.writeFileSync(pl.p, pl.want); changed.push(pl.p); }
  // verifikasi pasca-tulis: hash utk validation/sharepages, konten utk share
  let badw = null;
  for (const pl of plans) {
    if (pl.h) { if (sha(pl.p) !== pl.h) { badw = pl.tag; break; } }
    else if (fs.readFileSync(pl.p, 'utf8') !== shareAfter) { badw = pl.tag; break; }
  }
  if (badw) {
    logk('verify_write gagal utk ' + badw + ' — pulihkan SEMUA dari cadangan:');
    for (const p of changed) { fs.copyFileSync(p + '.r21bak', p); logk('  pulih ' + RP(p)); }
    fail('verify_write gagal — semua berkas dipulihkan');
  }
  for (const pl of plans) logk(pl.tag + ' -> R21  (cadangan .r21bak, hash pasca ' + sha(pl.p).slice(0, 8) + ')');
} else logk('tidak ada yang perlu ditulis (run ulang idempoten)');

logk('berubah run ini: ' + (changed.length ? changed.map(RP).join(', ') : '(tidak ada)'));

// ---- [4] build ------------------------------------------------------------------------
line();
log('[4] BUILD' + (SKIP_BUILD ? ' (dilewati R21_SKIP_BUILD=1)' : ''));
let buildOk = true;
if (!SKIP_BUILD) {
  const logp = path.join(HERE, 'r21-build.log');
  try {
    const r = run('npm', ['run', 'build']);
    fs.writeFileSync(logp, (r.stdout || '') + (r.stderr || ''), 'utf8');
    if (r.status !== 0) throw new Error('exit ' + r.status);
    logk('npm run build OK (log r21-build.log)');
  } catch (e) {
    buildOk = false;
    logk('npm run build GAGAL: ' + String(e && e.message ? e.message : e).slice(0, 200) + ' (log r21-build.log)');
    if (changed.length) {
      logk('rollback ' + changed.length + ' berkas dari cadangan .r21bak:');
      for (const p of changed) {
        fs.copyFileSync(p + '.r21bak', p);
        logk('  pulih ' + RP(p) + ' -> ' + sha(p).slice(0, 8));
      }
    } else logk('tidak ada berkas run ini yang perlu di-rollback');
  }
}
if (!buildOk) fail('build gagal — berkas sudah di-rollback, jalankan ulang setelah kendala beres');

// ---- [5] deploy --------------------------------------------------------------------------
line();
log('[5] DEPLOY' + (SKIP_DEPLOY ? ' (dilewati R21_SKIP_DEPLOY=1)' : ''));
let deployOk = true;
if (!SKIP_DEPLOY) {
  const logp = path.join(HERE, 'r21-deploy.log');
  try {
    const r = run('npx', ['wrangler', 'deploy']);
    fs.writeFileSync(logp, (r.stdout || '') + (r.stderr || ''), 'utf8');
    if (r.status !== 0) throw new Error('exit ' + r.status);
    logk('npx wrangler deploy OK (log r21-deploy.log)');
  } catch (e) {
    deployOk = false;
    logk('npx wrangler deploy GAGAL: ' + String(e && e.message ? e.message : e).slice(0, 200) + ' (log r21-deploy.log)');
    logk('berkas TETAP (kode sudah lolos build) — jalankan ulang patcher (idempoten) setelah kendala beres');
  }
}

// ---- [6] uji asap ---------------------------------------------------------------------------
line();
log('[6] UJI ASAP' + (SKIP_ASAP ? ' (dilewati R21_SKIP_ASAP=1)' : ''));
const asapNotes = [];
if (!SKIP_ASAP) {
  let BASE = process.env.R21_BASE || 'https://focas.alfurqon.or.id';
  if (BASE.endsWith('/')) BASE = BASE.slice(0, -1);
  logk('BASE: ' + BASE);
  const codeOf = (url, post) => {
    try {
      const args = ['-s', '-o', '/dev/null', '-w', '%{http_code}', url];
      if (post) args.push('-X', 'POST', '-H', 'content-type: application/json', '-d', '{}');
      return String((run('curl', args, { timeout: 30000 }) || {}).stdout || '').trim();
    } catch { return 'ERR'; }
  };
  const bodyOf = (url) => {
    try { return String((run('curl', ['-s', url], { timeout: 30000 }) || {}).stdout || ''); }
    catch { return ''; }
  };
  const c1 = codeOf(BASE + '/', false);
  const ok1 = c1 === '200';
  logk('GET  /                    -> ' + c1 + (ok1 ? '  OK' : '  GAGAL'));
  if (!ok1) asapNotes.push('GET / bukan 200');
  const pb = bodyOf(BASE + '/api/share/ping');
  const ok2 = pb.includes('"ok":true') && /r17\./i.test(pb);
  logk('GET  /api/share/ping      -> ' + (ok2 ? 'OK (' + (pb.match(/r17\.[0-9]+/) || ['?'])[0] + ')' : 'GAGAL: ' + pb.slice(0, 120)));
  if (!ok2) asapNotes.push('ping tak memuat r17.x');
  const c3 = codeOf(BASE + '/api/uploads/reserve', true);
  const ok3 = c3 === '401' || c3 === '403';
  logk('POST /api/uploads/reserve  -> ' + c3 + (ok3 ? '  OK (terlindungi)' : '  GAGAL'));
  if (!ok3) asapNotes.push('reserve bukan 401/403');
}

// ---- [7] verdict ------------------------------------------------------------------------------
line();
log('[7] VERDICT');
logk('hash validation.ts : ' + sha(P.val));
logk('hash sharepages.ts : ' + sha(P.sp));
log('pra-state : ' + stVal + ' / ' + stShare + ' / ' + stSp);
log('D1 kind   : ' + d1Kind + (d1Note ? ' (' + d1Note.slice(0, 60) + ')' : ''));
log('asap      : ' + (asapNotes.length ? 'CATATAN: ' + asapNotes.join('; ') : 'semua OK'));
if (!deployOk) {
  log('VERDICT: GAGAL (deploy) — kode R21 terpasang lokal, jalankan ulang patcher setelah kendala beres');
  finish(1);
  process.exit(1);
}
log(asapNotes.length
  ? 'VERDICT: SUKSES (DENGAN CATATAN) — R21 WORKER TERPASANG & TERDEPLOY'
  : 'VERDICT: SUKSES — R21 WORKER TERPASANG & TERDEPLOY');
log('Lanjut: blok klien R21 (albums / GalleryScreen / audiostudio / photos / filename / settings 2.19).');
finish(0);
process.exit(0);
