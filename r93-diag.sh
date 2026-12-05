#!/usr/bin/env bash
# =============================================================
#  r93-diag.sh — Diagnosa tombol admin tidak respons setelah r93
#  Sifat: BACA-SAJA (read-only), aman dijalankan kapan pun.
#  Cara pakai:  cd /opt/fcam-rebuilt && bash r93-diag.sh 2>&1 | tee /tmp/r93-diag.log
#  Lalu kirim seluruh outputnya kembali.
# =============================================================
set -uo pipefail
cd /opt/fcam-rebuilt || { echo "FATAL: repo /opt/fcam-rebuilt tidak ada"; exit 1; }
D=/tmp/r93-diag; rm -rf "$D"; mkdir -p "$D"
sec(){ echo; echo "================= $* ================="; }

sec "[0] INFO DASAR"
echo "waktu : $(date '+%F %T')   node: $(node -v)"
grep -n "APP_VERSION" src/lib/settings.ts | head -2
grep -n '"main"' wrangler.jsonc | head -2
for f in worker/src/smart.ts worker/src/smart-entry.ts; do
  [ -f "$f" ] && echo "$f : $(wc -l < "$f") baris" || echo "$f : TIDAK ADA!"
done
echo "-- lokasi <script> di smart.ts:"
grep -n "<script" worker/src/smart.ts | head -10 || echo "(tidak ada)"

sec "[1] SERVICE WORKER (sw.js)"
SWS=$( (ls public/sw.js src/sw.js sw.js 2>/dev/null; find . -maxdepth 4 -name 'sw*.js' -not -path './node_modules/*' -not -path './dist/*' 2>/dev/null) | sort -u | head -6 )
[ -z "$SWS" ] && echo "sw.js tidak ditemukan di repo"
for f in $SWS; do
  echo "-- $f ($(wc -c < "$f") byte)"
  if node --check "$f" 2>"$D/sw.err"; then echo "   sintaks: OK"; else
    echo "   !!! SYNTAX ERROR:"; sed 's/^/     /' "$D/sw.err"
  fi
  echo "   -- fetch handler &intersepsi API:"
  grep -n -A 14 -E "addEventListener\(['\"]fetch" "$f" 2>/dev/null | head -36 | sed 's/^/     /'
  grep -n -E "/api|respondWith|caches\.match" "$f" 2>/dev/null | head -12 | sed 's/^/     /'
done

sec "[2] INLINE JS UI SMART (worker/src/smart.ts)"
cat > "$D/extract.mjs" <<'NODEEOF'
import { readFileSync, writeFileSync } from 'node:fs';
const D = '/tmp/r93-diag';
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
globalThis.__STUB = mkStub();
let src = '';
try { src = readFileSync('worker/src/smart.ts', 'utf8'); }
catch (e) { console.log('GAGAL baca smart.ts: ' + e.message); process.exit(0); }
const spans = [];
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
  if (j < src.length) spans.push([i + 1, j]);
  i = j + 1;
}
console.log('template literal di smart.ts: ' + spans.length);
function evalTpl(raw) {
  try { return (0, eval)('(function(){ with (__STUB) { return `' + raw + '\n`; } })()'); }
  catch (e) {
    let s = '', i = 0;
    while (i < raw.length) {
      if (raw[i] === '$' && raw[i + 1] === '{' && raw[i - 1] !== '\\') {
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
    try { return (0, eval)('(function(){ return `' + s + '\n`; })()'); }
    catch (e2) { return null; }
  }
}
let nHtml = 0;
for (const [a, b] of spans) {
  const out = evalTpl(src.slice(a, b));
  if (typeof out !== 'string' || out.indexOf('<script') < 0) continue;
  nHtml++;
  const re = /<script(?![^>]*\bsrc=)[^>]*>([\s\S]*?)<\/script>/g;
  let m, k = 0;
  while ((m = re.exec(out))) {
    k++;
    writeFileSync(D + '/smart-inline-' + nHtml + '-' + k + '.js', m[1]);
    console.log('  diekstrak: smart-inline-' + nHtml + '-' + k + '.js (' + m[1].length + ' char)');
  }
}
if (nHtml === 0) {
  console.log('PERINGATAN: tidak ada template HTML <script> yang berhasil dievaluasi.');
  const idx = src.indexOf('<script');
  if (idx >= 0) {
    console.log('--- cuplikan sumber sekitar <script pertama:');
    console.log(src.slice(Math.max(0, idx - 300), idx + 500));
  }
} else { console.log('selesai: ' + nHtml + ' template HTML diproses'); }
NODEEOF
node "$D/extract.mjs" || echo "extractor error (lihat pesan di atas)"
FAIL2=0
for f in "$D"/smart-inline-*.js; do
  [ -f "$f" ] || continue
  if node --check "$f" 2>"$D/e.err"; then echo "OK   : $(basename "$f")"
  else
    FAIL2=1
    echo "!!!! : $(basename "$f") — SYNTAX ERROR:"
    sed 's/^/     /' "$D/e.err"
    LN=$(head -n1 "$D/e.err" | sed -n 's/.*:\([0-9][0-9]*\)$/\1/p')
    if [ -n "$LN" ] && [ "$LN" -gt 0 ] 2>/dev/null; then
      ST=$(( LN>3 ? LN-3 : 1 ))
      echo "     --- konteks baris $ST..$((LN+3)):"
      sed -n "${ST},$((LN+3))p" "$f" | nl -ba -v "$ST" | sed 's/^/     /'
    fi
  fi
done
[ "$FAIL2" = "0" ] && echo ">> SEMUA inline JS di smart.ts: sintaks OK"

sec "[3] BUNDLE FRONTEND (dist/) — sintaks + pemakaian /api/admin/system"
if [ -d dist ]; then
  N=0
  for f in $(find dist -name '*.js' 2>/dev/null | sort); do
    N=$((N+1)); cp "$f" "$D/bundle-$N.mjs"
    if node --check "$D/bundle-$N.mjs" 2>"$D/b.err"; then echo "OK   : $f"
    else echo "!!!! : $f — SYNTAX ERROR:"; sed 's/^/     /' "$D/b.err" | head -8; fi
  done
  [ "$N" = "0" ] && echo "dist/ kosong"
  echo "-- cuplikan kode pemanggil /api/admin/system:"
  for f in $(grep -rl "api/admin/system" dist --include='*.js' 2>/dev/null | head -2); do
    echo "   ($f)"
    grep -o ".\{0,90\}api/admin/system.\{0,140\}" "$f" 2>/dev/null | head -4 | sed 's/^/     /'
  done
else
  echo "dist/ tidak ada"
fi

sec "[4] LIVE — status endpoint"
B=https://ocami.alfurqon.or.id
for p in "/" "/admin" "/smart?embed=1" "/api/admin/system" "/api/admin/smart/session"; do
  echo "$p -> $(curl -s -m 15 -o /dev/null -w 'HTTP %{http_code} · %{content_type}' "$B$p" 2>&1)"
done
echo "-- body /api/admin/system (tanpa login):"
curl -s -m 15 "$B/api/admin/system" | head -c 200; echo

sec "[5] D1 — kondisi tabel SMART (baca-saja, token disembunyikan)"
W=./node_modules/.bin/wrangler
run_sql(){ $W d1 execute sekolah-lens-v2 --remote --json --command "$1" 2>&1 \
  | sed -E 's/("(token|secret|password|api_key|key)"[[:space:]]*:")[^"]*(")/\1***\3/gI' | head -50; }
echo "-- tabel smart%:"; run_sql "SELECT name FROM sqlite_master WHERE type='table' AND name LIKE 'smart%'"
echo "-- smart_config:"; run_sql "SELECT * FROM smart_config LIMIT 5"
echo "-- jumlah baris:"; run_sql "SELECT (SELECT COUNT(*) FROM smart_rombel) rombel, (SELECT COUNT(*) FROM smart_siswa) siswa, (SELECT COUNT(*) FROM smart_ws_children) pemetaan, (SELECT COUNT(*) FROM smart_sync_log) log"
echo "-- 3 log sync terakhir:"; run_sql "SELECT * FROM smart_sync_log ORDER BY rowid DESC LIMIT 3"

sec "[6] RINGKASAN"
echo 'Baris "!!!! SYNTAX ERROR" = sumber bug -> itu target perbaikan r94.'
echo 'Jika semua OK -> kemungkinan besar masalahnya koneksi perangkat saat test.'
echo 'Kirim seluruh output ini kembali.'
echo
echo "r93-diag SELESAI"
