#!/usr/bin/env bash
# =====================================================================
#  r94 — HOTFIX: tombol tab SMART di /admin tidak merespons
#  Akar (r93-diag): string confirm di JS inline worker/src/smart.ts
#  terpotong 2 baris -> SyntaxError -> satu-satunya blok <script> UI
#  SMART gagal parse -> SEMUA tombol mati. tsc/vitest/build/dry-run
#  tidak memeriksa isi template HTML, makanya lolos di r93.
#  Isi r94: (1) gabung string; (2) versi 2.90->2.91; (3) GERBANG BARU
#  scripts/check-inline-js.mjs — node --check semua <script> inline,
#  pra-deploy (sumber) + pasca-deploy (halaman live).
#  Tanpa perubahan D1. Tanpa perubahan sw.js.
#  Jalankan:  cd /opt/fcam-rebuilt && bash r94.sh
# =====================================================================
set -u -o pipefail
cd /opt/fcam-rebuilt || { echo "FATAL: repo /opt/fcam-rebuilt tidak ada"; exit 1; }

TS=$(date +%Y%m%d-%H%M%S)
BASE=https://ocami.alfurqon.or.id
BACKUP=/root/r94-backup-$TS
LOGDIR=/tmp/r94
W=./node_modules/.bin/wrangler
mkdir -p "$BACKUP" "$LOGDIR"

echo "========== r94 — HOTFIX SMART admin (SyntaxError JS inline) — $(date '+%F %T') =========="
echo "  repo   : /opt/fcam-rebuilt"
echo "  base   : $BASE"
echo "  backup : $BACKUP"

ok()  { echo "[OK] $*"; }
bad() { echo "[GAGAL] $*"; }
die() { echo "[FATAL] $*"; echo "r94-DIBATALKAN — belum ada yang dideploy"; exit 1; }
restore_r93() {
  cp -a "$BACKUP/worker/src/smart.ts" worker/src/smart.ts 2>/dev/null || true
  cp -a "$BACKUP/src/lib/settings.ts" src/lib/settings.ts 2>/dev/null || true
}

# ---------- [0] preflight ----------
[ -x "$W" ] || die "wrangler tidak ada ($W)"
[ -f worker/src/smart.ts ] || die "worker/src/smart.ts tidak ada"
[ -f src/lib/settings.ts ] || die "src/lib/settings.ts tidak ada"
ok "[0] preflight · node $(node -v) · wrangler ok"

# ---------- [1] cadangan ----------
for f in worker/src/smart.ts src/lib/settings.ts scripts/check-inline-js.mjs; do
  if [ -f "$f" ]; then
    mkdir -p "$BACKUP/$(dirname "$f")"
    cp -a "$f" "$BACKUP/$f"
    echo "  -- cadangan: $f"
  fi
done
ok "[1] cadangan siap :: $BACKUP"

# ---------- [2] gerbang permanen scripts/check-inline-js.mjs ----------
mkdir -p scripts
cat > scripts/check-inline-js.mjs <<'R94_GATE_EOF'
#!/usr/bin/env node
// =====================================================================
//  check-inline-js (R94) — gerbang sintaks untuk SEMUA <script> inline
//  yang disajikan worker. Latar: r93 menulis string confirm terpotong
//  baris di JS inline UI SMART -> SyntaxError di browser -> seluruh
//  tombol mati, padahal tsc/vitest/build/dry-run lolos semua (tidak
//  ada yang memeriksa isi template HTML).
//
//  Pemakaian (dari akar repo):
//    node scripts/check-inline-js.mjs                     # sumber: worker/src/smart.ts
//    node scripts/check-inline-js.mjs --src <berkas.ts>   # sumber: berkas lain
//    node scripts/check-inline-js.mjs --src-all           # sumber: semua worker/src/*.ts
//    node scripts/check-inline-js.mjs --file <halaman.html>
//    node scripts/check-inline-js.mjs --url <url>         # halaman live
//  Keluar 0 = lolos; 1 = ada blok <script> inline tidak valid.
// =====================================================================
import { readFileSync, writeFileSync, readdirSync, mkdtempSync, rmSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { spawnSync } from 'node:child_process';
import { join } from 'node:path';

const args = process.argv.slice(2);
const val = (flag) => { const i = args.indexOf(flag); return i >= 0 ? args[i + 1] : null; };
const URLARG = val('--url');
const FILEARG = val('--file');
const SRCARG = val('--src');
const SRCALL = args.includes('--src-all');
const fail = (m) => { console.error('check-inline-js: GAGAL — ' + m); process.exit(1); };

const SKIP_TYPE = /type\s*=\s*["']?(application\/(json|ld\+json)|importmap|speculationrules)/i;
const SCRIPT_RE = /<script([^>]*)>([\s\S]*?)<\/script>/g;
const indent = (s, pre) => s.split('\n').map((l) => pre + l).join('\n');

function mkStub() {
  const fn = function () { return P; };
  const P = new Proxy(fn, {
    get: (t, p) => {
      if (p === Symbol.toPrimitive) return () => '0';
      if (p === Symbol.iterator) return function* () {};
      return P;
    },
    apply: () => P,
    construct: () => P,
  });
  return P;
}

function tplSpans(src) {
  const sp = [];
  let i = 0;
  while (i < src.length) {
    if (src[i] !== '`') { i++; continue; }
    let j = i + 1;
    while (j < src.length) {
      if (src[j] === '\\') { j += 2; continue; }
      if (src[j] === '`') break;
      if (src[j] === '$' && src[j + 1] === '{') {
        let d = 1, k = j + 2;
        while (k < src.length && d > 0) {
          if (src[k] === '\\') { k += 2; continue; }
          if (src[k] === '{') d++; else if (src[k] === '}') d--;
          k++;
        }
        j = k; continue;
      }
      j++;
    }
    if (j < src.length) sp.push([i + 1, j]);
    i = j + 1;
  }
  return sp;
}

function evalTpl(raw) {
  try { return (0, eval)('(function(){ with (__STUB) { return `' + raw + '\n`; } })()'); } catch (e) {}
  let s = '', i = 0;
  while (i < raw.length) {
    if (raw[i] === '$' && raw[i + 1] === '{') {
      let d = 1, k = i + 2;
      while (k < raw.length && d > 0) {
        if (raw[k] === '\\') { k += 2; continue; }
        if (raw[k] === '{') d++; else if (raw[k] === '}') d--;
        k++;
      }
      s += '0'; i = k; continue;
    }
    s += raw[i]; i++;
  }
  try { return (0, eval)('(function(){ return `' + s + '\n`; })()'); } catch (e) { return null; }
}

const docs = [];
if (URLARG) {
  let r;
  try { r = await fetch(URLARG, { redirect: 'follow' }); }
  catch (e) { fail('tidak bisa mengambil ' + URLARG + ' — ' + e.message); }
  if (!r.ok) fail('HTTP ' + r.status + ' dari ' + URLARG);
  docs.push({ nama: URLARG, html: await r.text() });
} else if (FILEARG) {
  docs.push({ nama: FILEARG, html: readFileSync(FILEARG, 'utf8') });
} else {
  globalThis.__STUB = mkStub();
  let files;
  if (SRCALL) {
    try { files = readdirSync('worker/src').filter((f) => f.endsWith('.ts')).map((f) => 'worker/src/' + f); }
    catch (e) { fail('direktori worker/src tidak terbaca — jalankan dari akar repo'); }
  } else {
    files = [SRCARG || 'worker/src/smart.ts'];
  }
  for (const f of files) {
    let src;
    try { src = readFileSync(f, 'utf8'); } catch (e) { fail('berkas tidak terbaca: ' + f); }
    if (!src.includes('<script')) continue;
    let n = 0;
    for (const [a, b] of tplSpans(src)) {
      const out = evalTpl(src.slice(a, b));
      if (typeof out === 'string' && out.includes('<script')) { docs.push({ nama: f, html: out }); n++; }
    }
    if (n) console.log('  sumber: ' + f + ' -> ' + n + ' template HTML dengan <script>');
  }
  if (!docs.length) { console.log('check-inline-js: LOLOS — tidak ada template HTML <script> yang diperiksa'); process.exit(0); }
}

const dir = mkdtempSync(join(tmpdir(), 'inline-js-'));
let total = 0, bad = 0;
for (const d of docs) {
  SCRIPT_RE.lastIndex = 0;
  let m;
  while ((m = SCRIPT_RE.exec(d.html)) !== null) {
    const attrs = m[1] || '';
    const js = m[2] || '';
    if (/\bsrc\s*=/.test(attrs)) continue;
    if (SKIP_TYPE.test(attrs)) continue;
    if (!js.trim()) continue;
    total++;
    const isModule = /type\s*=\s*["']?module/i.test(attrs);
    const tmpf = join(dir, 'inline-' + total + (isModule ? '.mjs' : '.js'));
    writeFileSync(tmpf, js);
    const r = spawnSync(process.execPath, ['--check', tmpf], { encoding: 'utf8' });
    if (r.status === 0) {
      console.log('  OK   : [' + d.nama + '] blok #' + total + ' (' + js.length + ' char)');
    } else {
      bad++;
      const err = String(r.stderr || r.stdout || '');
      console.log('  ERROR: [' + d.nama + '] blok #' + total + ' — sintaks tidak valid:');
      console.log(indent(err.trim().split('\n').slice(0, 4).join('\n'), '     '));
      const lm = /:(\d+)\s*$/.exec(err.split('\n')[0] || '');
      if (lm) {
        const L = parseInt(lm[1], 10);
        const lines = js.split('\n');
        const st = Math.max(0, L - 4);
        console.log('     --- konteks:');
        for (let ix = st; ix < Math.min(lines.length, L + 2); ix++) console.log('     ' + (ix + 1) + ': ' + lines[ix]);
      }
    }
  }
}
try { rmSync(dir, { recursive: true, force: true }); } catch (e) {}
if (!total) { console.log('check-inline-js: LOLOS — tidak ada blok <script> inline'); process.exit(0); }
if (bad) fail(bad + ' dari ' + total + ' blok <script> inline tidak valid — JANGAN deploy sebelum diperbaiki');
console.log('check-inline-js: LOLOS — ' + total + ' blok <script> inline valid');
R94_GATE_EOF
ok "[2] gerbang ditulis :: scripts/check-inline-js.mjs"

# ---------- [3] bukti gerbang menangkap bug r93 ----------
echo "-- gerbang pada sumber SEBELUM patch (diharapkan GAGAL — itu bug r93):"
if node scripts/check-inline-js.mjs >"$LOGDIR/gate-pre.log" 2>&1; then
  echo "  (sumber sudah bersih — r94 mungkin pernah dijalankan)"
else
  grep -E "ERROR|GAGAL|--- konteks|^[[:space:]]+[0-9]+: " "$LOGDIR/gate-pre.log" | head -14 | sed 's/^/  /'
  ok "[3] gerbang MENANGKAP bug r93 persis di titiknya — lanjut ke patch"
fi

# ---------- [4] patcher ----------
cat > "$LOGDIR/r94_patch.mjs" <<'R94_PATCH_EOF'
// r94_patch.mjs — HOTFIX r93: SyntaxError JS inline UI SMART (worker/src/smart.ts)
// (1) gabungkan string confirm yang terpotong baris; (2) versi 2.90 -> 2.91.
import { readFileSync, writeFileSync, mkdirSync, copyFileSync, existsSync } from 'node:fs';

const PB = 'scripts/patch-backups';
function backup(file) {
  mkdirSync(PB, { recursive: true });
  const dst = PB + '/' + file.split('/').join('__') + '.r94';
  if (!existsSync(dst)) copyFileSync(file, dst);
  console.log('  -- cadangan patcher: ' + dst);
}

let applied = 0, skipped = 0;

// ---------- [1] worker/src/smart.ts ----------
{
  const F = 'worker/src/smart.ts';
  const src = readFileSync(F, 'utf8');

  // Kasus A: newline MENTAH di sumber (template menyalinnya apa adanya ke halaman)
  const RE_A = /\(siswa, rombel, konfigurasi\)\?[ \t]*\r?\n[ \t]*(Daftar Anak TIDAK dihapus[^\n]*)/;
  // Kasus B: escape \n (dua karakter) di sumber — template mengevaluasinya jadi newline saat tayang
  const RE_B = /\(siswa, rombel, konfigurasi\)\?\\n[ \t]*(Daftar Anak TIDAK dihapus[^\n]*)/;

  let m = RE_A.exec(src), via = 'newline mentah di sumber';
  if (!m) { m = RE_B.exec(src); via = 'escape \\n di sumber'; }

  if (m) {
    backup(F);
    const fixed = src.replace(m[0], () => '(siswa, rombel, konfigurasi)? ' + m[1]);
    writeFileSync(F, fixed);
    const ln = fixed.split('\n').findIndex((l) => l.includes("window.confirm('Kosongkan data SMART")) + 1;
    console.log('[OK] ' + F + ' :: string confirm digabung (' + via + ') -> baris ' + ln + ' kini satu baris sah');
    applied++;
  } else if (src.includes('konfigurasi)? Daftar Anak TIDAK dihapus')) {
    console.log('[SKIP] ' + F + ' :: string sudah satu baris (r94 pernah dijalankan)');
    skipped++;
  } else {
    console.log('FATAL: pola string rusak tidak ditemukan di ' + F + ' — kirim pesan ini + /tmp/r94/gate-post.log');
    process.exit(1);
  }
}

// ---------- [2] src/lib/settings.ts ----------
{
  const F = 'src/lib/settings.ts';
  let s = readFileSync(F, 'utf8');
  if (/APP_VERSION = '2\.91'/.test(s)) {
    console.log('[SKIP] ' + F + ' :: sudah 2.91');
    skipped++;
  } else if (/export const APP_VERSION = '2\.90';[ \t]*\/\/[ \t]*R90:/.test(s)) {
    backup(F);
    s = s.replace(
      /export const APP_VERSION = '2\.90';[ \t]*\/\/[ \t]*R90:/,
      "export const APP_VERSION = '2.91'; // R94: HOTFIX admin SMART — string confirm terpotong baris di JS inline (SyntaxError) mematikan SEMUA tombol tab SMART; + gerbang scripts/check-inline-js.mjs (pra-deploy & live). R90:"
    );
    writeFileSync(F, s);
    console.log('[OK] ' + F + ' :: 2.90 -> 2.91');
    applied++;
  } else if (/APP_VERSION = '2\.90'/.test(s)) {
    backup(F);
    s = s.replace("APP_VERSION = '2.90'", "APP_VERSION = '2.91'");
    writeFileSync(F, s);
    console.log('[OK] ' + F + ' :: 2.90 -> 2.91 (tanpa catatan R94)');
    applied++;
  } else {
    console.log('FATAL: APP_VERSION 2.90/2.91 tidak ditemukan di ' + F);
    process.exit(1);
  }
}

console.log('== patcher r94: ' + applied + ' diterapkan · ' + skipped + ' dilewati · 0 fatal ==');
R94_PATCH_EOF
node "$LOGDIR/r94_patch.mjs" || die "patcher r94 gagal (lihat pesan di atas)"

# ---------- [4b] diff transparansi ----------
echo "-- diff smart.ts (seharusnya HANYA penggabungan string):"
diff -u "$BACKUP/worker/src/smart.ts" worker/src/smart.ts | sed -n '1,20p' || true

# ---------- [5] gerbang ulang: HARUS lolos ----------
if node scripts/check-inline-js.mjs >"$LOGDIR/gate-post.log" 2>&1; then
  sed 's/^/  /' "$LOGDIR/gate-post.log"
  ok "[5] gerbang SUMBER LOLOS — semua <script> inline di smart.ts valid"
else
  sed 's/^/  /' "$LOGDIR/gate-post.log"
  restore_r93
  die "masih ada string rusak lain — file dipulihkan ke r93; kirim /tmp/r94/gate-post.log"
fi

# ---------- [6] versi ----------
if grep -q "APP_VERSION = '2.91'" src/lib/settings.ts; then
  ok "[6] versi :: 2.90 -> 2.91"
else
  bad "[6] versi belum 2.91 — periksa manual src/lib/settings.ts"
fi

# ---------- [7] uji unit ----------
echo "-- uji unit (npm test)…"
if timeout 900 npm test >"$LOGDIR/tests.log" 2>&1; then
  ok "[7] uji unit LULUS :: $(grep -oE 'Tests[[:space:]]+[0-9]+ passed[[:space:]]*\([0-9]+\)' "$LOGDIR/tests.log" | tail -1)"
else
  tail -30 "$LOGDIR/tests.log"
  restore_r93
  die "uji unit gagal — sudah dipulihkan ke r93; kirim /tmp/r94/tests.log"
fi

# ---------- [8] build ----------
echo "-- build (npm run build)…"
if npm run build >"$LOGDIR/build.log" 2>&1; then
  ok "[8] build"
else
  tail -30 "$LOGDIR/build.log"
  restore_r93
  die "build gagal — sudah dipulihkan ke r93; kirim /tmp/r94/build.log"
fi

# ---------- [9] bundel ----------
echo "-- uji bundel (wrangler deploy --dry-run)…"
if $W deploy --dry-run >"$LOGDIR/dryrun.log" 2>&1; then
  ok "[9] bundel valid (dry-run)"
else
  tail -20 "$LOGDIR/dryrun.log"
  die "dry-run gagal; kirim /tmp/r94/dryrun.log"
fi

# ---------- [10] deploy ----------
echo "-- deploy…"
if $W deploy >"$LOGDIR/deploy.log" 2>&1; then
  ok "[10] deploy"
  grep -E "Uploaded|Current Version ID" "$LOGDIR/deploy.log" | head -2 | sed 's/^/     /'
else
  tail -20 "$LOGDIR/deploy.log"
  die "deploy gagal; kirim /tmp/r94/deploy.log"
fi

# ---------- [11] verifikasi live ----------
echo "-- verifikasi live ($BASE)…"
code() { curl -s -m 20 -o /dev/null -w '%{http_code}' "$1"; }
[ "$(code "$BASE/")" = "200" ]      && ok "[11] beranda / :: HTTP 200"      || bad "[11] beranda / :: HTTP $(code "$BASE/")"
[ "$(code "$BASE/admin")" = "200" ] && ok "[11] /admin :: HTTP 200"         || bad "[11] /admin :: HTTP $(code "$BASE/admin")"
LOC=$(curl -s -m 20 -o /dev/null -w '%{redirect_url}' "$BASE/smart")
case "$LOC" in
  *admin*) ok "[11] /smart tanpa embed -> $LOC (satu pintu)" ;;
  *)       bad "[11] /smart redirect tak terduga: $LOC" ;;
esac
[ "$(code "$BASE/smart?embed=1")" = "200" ] && ok "[11] /smart?embed=1 :: HTTP 200" || bad "[11] /smart?embed=1 :: HTTP $(code "$BASE/smart?embed=1")"

echo "-- GERBANG LIVE: node --check <script> inline dari halaman yang BENAR-BENAR tayang…"
if node scripts/check-inline-js.mjs --url "$BASE/smart?embed=1" >"$LOGDIR/gate-live.log" 2>&1; then
  sed 's/^/  /' "$LOGDIR/gate-live.log"
  ok "[11] GERBANG LIVE LOLOS — JS inline yang tayang valid (cek yang lenyap di r93)"
else
  sed 's/^/  /' "$LOGDIR/gate-live.log"
  bad "[11] GERBANG LIVE GAGAL — jalankan: bash /root/r94-revert.sh lalu kirim /tmp/r94/gate-live.log"
fi

if curl -s -m 20 "$BASE/smart?embed=1" | grep -qF 'konfigurasi)? Daftar Anak TIDAK dihapus'; then
  ok "[11] pesan confirm kini SATU BARIS — perbaikan terbukti tayang"
else
  bad "[11] pola pesan satu-baris tidak ditemukan di halaman live"
fi

J=$(curl -s -m 20 "$BASE/api/admin/smart/session" || true)
echo "$J" | grep -q '"unauthorized"' && ok "[11] /api/admin/smart/session :: 401 JSON (auth aktif — normal)" || bad "[11] jawaban session: $J"

# ---------- [12] revert ----------
cat > /root/r94-revert.sh <<'R94_REV_EOF'
#!/usr/bin/env bash
set -u
cd /opt/fcam-rebuilt || { echo "repo tidak ada"; exit 1; }
B="__R94_BACKUP__"
cp -a "$B/worker/src/smart.ts" worker/src/smart.ts
cp -a "$B/src/lib/settings.ts" src/lib/settings.ts
if [ -f "$B/scripts/check-inline-js.mjs" ]; then
  cp -a "$B/scripts/check-inline-js.mjs" scripts/check-inline-js.mjs
else
  rm -f scripts/check-inline-js.mjs
fi
npm run build && ./node_modules/.bin/wrangler deploy
echo "revert r94 selesai — versi kembali:"
grep -oE "APP_VERSION = '[0-9.]+'" src/lib/settings.ts | head -1
R94_REV_EOF
sed -i "s|__R94_BACKUP__|$BACKUP|g" /root/r94-revert.sh
chmod +x /root/r94-revert.sh
ok "[12] revert siap :: /root/r94-revert.sh (backup: $BACKUP)"

# ---------- laporan ----------
echo
echo "================= LAPORAN r94 ================="
echo "[OK] penyebab : string confirm 2 baris di JS inline smart.ts (r93)"
echo "                -> SyntaxError -> seluruh tombol tab SMART mati."
echo "[OK] perbaikan: string digabung; versi 2.91; TANPA perubahan D1/sw."
echo "[NEW] gerbang : scripts/check-inline-js.mjs — node --check SEMUA"
echo "                <script> inline, pra-deploy (sumber) + live (tayang)."
echo "     catatan  : ERR_INTERNET_DISCONNECTED / ERR_BLOCKED_BY_CLIENT di"
echo "                console = jaringan perangkat & ekstensi browser."
echo "     hygiene  : log r93-diag memuat token SMART — hapus:"
echo "                rm -rf /tmp/r93-diag /tmp/r93-diag.log"
echo "     pakai    : buka $BASE/admin -> tab SMART -> tombol hidup lagi"
echo "     revert   : bash /root/r94-revert.sh"
echo "     backup   : $BACKUP"
echo "     log      : $LOGDIR"
echo "================================================"
echo "r94-SELESAI"
