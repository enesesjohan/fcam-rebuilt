#!/usr/bin/env bash
# ============================================================================
# BLOK-R83-C: uji LINGKUP-BENAR + build + deploy — melanjutkan R83-B yang
# FATAL sebelum deploy (gerbang "JANGAN deploy" bekerja sesuai rancangan).
#
# Akar masalah R83-B: "vitest run" dari akar repo memindai SEMUA *.test.ts
# termasuk salinan lama di scripts/r77b/payload/tests, scripts/r77c/payload/
# tests (snapshot pengiriman blok; pohon parsial; ./native tak ada di dalam
# snapshot itu) -> 10 file uji gagal LOAD, padahal 658 uji asli SEMUA LULUS.
# Bug pola sama pernah terjadi di R54; kini kambuh karena perintah uji
# kembali tanpa lingkup.
#
# Perbaikan di blok ini: uji menjalankan SELURUH POHON NYATA (tests/ + berkas
# uji di mana pun di luar scripts/) dengan --exclude scripts/** — cakupan
# TIDAK dipersempit, hanya kotoran delivery-artifact yang dibuang:
#   npx vitest run --exclude 'scripts/**' --exclude '**/node_modules/**' \
#                  --exclude '**/dist/**'
# (Terverifikasi di vitest 2.1.8: flag --exclude bisa diulang, salinan di
#  scripts/ terkecualikan, node_modules tetap terkecualikan, exit code tetap
#  1 bila ada kegagalan.)
#
# Blok ini BACA-SAJI terhadap source: TIDAK mengubah satu pun berkas proyek.
# (Perbaikan permanen di config vitest = rilis sumber berikutnya, setelah
#  salinan source terbaru saya terima.)
#
# Idempoten: boleh dijalankan ulang.
# Skip per langkah: R83C_SKIP_TESTS=1 / R83C_SKIP_BUILD=1 /
#                  R83C_SKIP_DEPLOY=1 / R83C_SKIP_ASAP=1
# Override: R83C_BASE=<dir basis>  R83C_URL=<url produksi>
# Log: /tmp/r83c-test.log /tmp/r83c-build.log /tmp/r83c-deploy.log
# ============================================================================

W=""
for c in "${R83C_BASE:-}" /opt/fcam-rebuilt /root/fcam-rebuilt /srv/fcam-rebuilt; do
  [ -n "$c" ] || continue
  if [ -f "$c/package.json" ] && [ -f "$c/wrangler.jsonc" ]; then W="$c"; break; fi
done
if [ -z "$W" ]; then
  echo "FATAL: basis proyek tidak ditemukan (dicari: \$R83C_BASE, /opt/fcam-rebuilt,"
  echo "       /root/fcam-rebuilt, /srv/fcam-rebuilt). Jalankan:"
  echo "       R83C_BASE=/path/ke/repo bash r83-blok-c.sh"
  exit 1
fi
mkdir -p "$W/scripts/r83"

(
set -u
cd "$W" || { echo "FATAL: cd $W gagal"; exit 1; }
fatal() {
  echo ""
  echo "FATAL: $1"
  echo "BLOK-R83-C BERHENTI - tidak ada yang berubah pada source (sesi SSH tetap hidup)"
  exit 1
}

echo "== R83-C: uji lingkup-benar + deploy == $(date -u +%Y-%m-%dT%H:%M:%SZ) =="

# ---------- [0] GERBANG ----------
echo ""
echo "== [0] gerbang =="
for f in package.json wrangler.jsonc index.html; do
  [ -f "$f" ] || fatal "berkas $f tak ada di $W - ini bukan basis proyek"
done
command -v node >/dev/null 2>&1 || fatal "node tak ditemukan"
command -v npm  >/dev/null 2>&1 || fatal "npm tak ditemukan"
command -v npx  >/dev/null 2>&1 || fatal "npx tak ditemukan"
command -v curl >/dev/null 2>&1 || fatal "curl tak ditemukan"
[ -d node_modules ] || echo "PERINGATAN: node_modules tak ada - npx akan mencoba mengunduh (lambat/bisa gagal)"
echo "gerbang OK: basis=$W node=$(node --version 2>/dev/null) npm=$(npm --version 2>/dev/null)"

# ---------- [1] SENSUS BERKAS UJI (baca-saji) ----------
echo ""
echo "== [1] sensus berkas uji (baca-saji) =="
N_TESTS=0; N_SCRIPTS=0
[ -d tests ]   && N_TESTS=$(find tests -name '*.test.ts' 2>/dev/null | wc -l | tr -d ' ')
[ -d scripts ] && N_SCRIPTS=$(find scripts -name '*.test.ts' 2>/dev/null | wc -l | tr -d ' ')
LAIN=$(find . \( -name node_modules -o -name .git -o -name .wrangler -o -name dist -o -path ./scripts -o -path ./tests \) -prune -o -name '*.test.ts' -print 2>/dev/null)
N_LAIN=$(printf '%s\n' "$LAIN" | grep -c . )
echo "  tests/                : $N_TESTS berkas uji (dijalankan)"
echo "  scripts/              : $N_SCRIPTS berkas uji (DIKECUALIKAN - salinan delivery lama)"
echo "  di luar keduanya      : $N_LAIN berkas uji (dijalankan)"
[ "$N_SCRIPTS" -gt 0 ] || echo "  CATATAN: tak ada berkas uji di scripts/ - pola diagnosis tak terkonfirmasi (lanjut tetap aman)"
if [ "$N_LAIN" -gt 0 ]; then
  echo "  berkas uji di luar tests/ dan scripts/ (12 pertama):"
  printf '%s\n' "$LAIN" | head -12 | sed 's/^/    /'
fi
if [ -f /tmp/r83-test.log ]; then
  echo "  -- baris FAIL dari log R83-B (/tmp/r83-test.log, 12 pertama) --"
  grep -E '^ *FAIL ' /tmp/r83-test.log 2>/dev/null | head -12 | sed 's/^/    /'
  echo "    (total baris FAIL: $(grep -cE '^ *FAIL ' /tmp/r83-test.log 2>/dev/null))"
fi

# ---------- [2] VITEST LINGKUP-BENAR ----------
echo ""
echo "== [2] vitest lingkup-benar: seluruh pohon nyata, scripts/ dibuang =="
echo "    npx vitest run --exclude 'scripts/**' --exclude '**/node_modules/**' --exclude '**/dist/**'"
TF=""; TT=""
if [ "${R83C_SKIP_TESTS:-}" = "1" ]; then
  echo "  DILEWATI (R83C_SKIP_TESTS=1)"
else
  npx vitest run --exclude 'scripts/**' --exclude '**/node_modules/**' --exclude '**/dist/**' 2>&1 | tee /tmp/r83c-test.log
  RC=${PIPESTATUS[0]}
  [ "$RC" -eq 0 ] || fatal "vitest masih gagal (exit $RC) - kirim /tmp/r83c-test.log ke Z.ai"
  TF=$(grep -E '^[[:space:]]*Test Files' /tmp/r83c-test.log | tail -1 | tr -s ' ')
  TT=$(grep -E '^[[:space:]]*Tests[[:space:]]' /tmp/r83c-test.log | tail -1 | tr -s ' ')
  if printf '%s\n%s\n' "$TF" "$TT" | grep -qE '[1-9][0-9]* failed'; then
    fatal "ringkasan vitest masih memuat kegagalan ($TF) - kirim /tmp/r83c-test.log ke Z.ai"
  fi
  echo "  UJI LULUS: ${TF:-?} | ${TT:-?}"
fi

# ---------- [3] BUILD ----------
echo ""
echo "== [3] build (npm run build) =="
if [ "${R83C_SKIP_BUILD:-}" = "1" ]; then
  echo "  DILEWATI (R83C_SKIP_BUILD=1)"
else
  npm run build 2>&1 | tee /tmp/r83c-build.log
  RC=${PIPESTATUS[0]}
  [ "$RC" -eq 0 ] || fatal "build gagal (exit $RC) - kirim /tmp/r83c-build.log ke Z.ai"
  echo "  BUILD OK"
fi
BUNDLE=$(grep -oE 'assets/main-[^"<]+\.js' dist/index.html 2>/dev/null | head -1)

# ---------- [4] DEPLOY ----------
echo ""
echo "== [4] deploy (wrangler deploy) =="
WVER=""
if [ "${R83C_SKIP_DEPLOY:-}" = "1" ]; then
  echo "  DILEWATI (R83C_SKIP_DEPLOY=1)"
else
  npx wrangler deploy < <(printf 'y\n') 2>&1 | tee /tmp/r83c-deploy.log
  RC=${PIPESTATUS[0]}
  [ "$RC" -eq 0 ] || fatal "deploy gagal (exit $RC) - kirim /tmp/r83c-deploy.log ke Z.ai"
  WVER=$(grep -iE 'Worker Version' /tmp/r83c-deploy.log | head -1 | tr -s ' ')
  echo "  DEPLOY OK: ${WVER:-(versi tak terbaca dari log)}"
  grep -iE 'Total Upload|uploaded' /tmp/r83c-deploy.log | head -2 | sed 's/^/    /'
fi

# ---------- [5] ASAP PRODUKSI (catatan, bukan fatal) ----------
CATATAN=0
if [ "${R83C_SKIP_ASAP:-}" = "1" ]; then
  echo ""
  echo "== [5] ASAP DILEWATI (R83C_SKIP_ASAP=1) =="
else
  echo ""
  echo "== [5] asap produksi =="
  sleep 3
  URL="${R83C_URL:-https://sekolah-lens-v2.lazismualfurqonlampung.workers.dev}"
  echo "  base: $URL"
  BF=/tmp/r83c-body.txt
  cek() {
    nama="$1"; jalur="$2"; ingin="$3"; metode="${4:-GET}"
    if [ "$metode" = "POST" ]; then
      C=$(curl -sS -o "$BF" -w '%{http_code}' --max-time 25 -X POST \
            -H "Origin: $URL" -H 'Content-Type: application/json' --data '{}' \
            "$URL$jalur" 2>/dev/null || echo ERR)
    else
      C=$(curl -sS -o "$BF" -w '%{http_code}' --max-time 25 "$URL$jalur" 2>/dev/null || echo ERR)
    fi
    case ",$ingin," in
      *",$C,"*) echo "  [OK] $nama (status $C)" ;;
      *) echo "  [CATATAN] $nama status $C (harap $ingin)"; CATATAN=$((CATATAN+1)) ;;
    esac
  }
  cek 'GET / (halaman utama)'                          '/'                        '200'
  if [ -n "$BUNDLE" ]; then
    cek "GET /$BUNDLE (bundel baru)"                   "/$BUNDLE"                 '200'
  else
    echo '  [CATATAN] nama bundel tak terbaca dari dist/index.html'; CATATAN=$((CATATAN+1))
  fi
  cek 'GET /api/system/status'                         '/api/system/status'       '200'
  cek 'GET /api/branding/manifest (manifest dinamis)'  '/api/branding/manifest'   '200'
  cek 'GET /api/branding/icon (ikon PNG)'              '/api/branding/icon'       '200'
  cek 'GET /service-worker.js'                         '/service-worker.js'       '200'
  cek 'GET /admin (halaman admin)'                     '/admin'                   '200'
  cek 'GET /api/live/signal?role=pc (401, regresi R53)' '/api/live/signal?role=pc' '401'
  cek 'POST /api/uploads/reserve (401/403, regresi R81)' '/api/uploads/reserve' '401,403' 'POST'
  SWL=$(curl -sS --max-time 25 "$URL/service-worker.js" 2>/dev/null | grep -m1 'const VERSION' | tr -s ' ')
  echo "  SW live: ${SWL:-(VERSION tak terbaca)}"
  if [ "$CATATAN" -eq 0 ]; then echo "  [OK] asap 9 titik lolos"
  else echo "  [CATATAN] asap: $CATATAN titik tak sesuai (deploy tetap exit 0 - cache edge bisa menunda / )"; fi
fi

# ---------- [6] INVENTARIS (baca-saji, utk verifikasi Z.ai) ----------
echo ""
echo "== [6] inventaris (baca-saji) =="
SV=$(grep -Rhm1 "APP_VERSION" src/ 2>/dev/null | head -1 | cut -c1-220)
echo "  APP_VERSION : ${SV:-(tak ditemukan di src/)}"
SWV=$(grep -m1 "const VERSION" public/sw.js 2>/dev/null | tr -s ' ' | cut -c1-120)
echo "  SW lokal    : ${SWV:-(public/sw.js tak terbaca)}"
echo "  manifest    : $(grep -m1 'rel="manifest"' index.html 2>/dev/null || echo '(index.html tanpa link manifest)')"
if [ -f public/manifest.webmanifest ]; then echo "  public/manifest.webmanifest: MASIH ADA (statis)"; else echo "  public/manifest.webmanifest: tidak ada"; fi
echo "  git HEAD    : $(git rev-parse --short HEAD 2>/dev/null || echo '(tanpa git)')"
git log --oneline -3 2>/dev/null | sed 's/^/    /'
if git rev-parse --git-dir >/dev/null 2>&1; then
  echo "  git status (15 pertama):"; git status --porcelain 2>/dev/null | head -15 | sed 's/^/    /'
fi
echo "  dist/assets : $(ls dist/assets 2>/dev/null | wc -l | tr -d ' ') berkas; contoh:"
  ls dist/assets 2>/dev/null | head -8 | sed 's/^/    /'

# ---------- [7] RINGKASAN ----------
echo ""
echo "================ RINGKASAN BLOK-R83-C (salin semuanya ke chat) ================"
echo "BASIS     : $W"
echo "SENSUS    : tests/=$N_TESTS · scripts/=$N_SCRIPTS (dikecualikan) · luar-keduanya=$N_LAIN"
echo "UJI       : ${TF:-"(dilewati)"} | ${TT:-""}"
echo "BUILD     : OK (npm run build)"
echo "DEPLOY    : ${WVER:-"(dilewati)"}"
echo "BUNDLE    : ${BUNDLE:-?}"
echo "ASAP      : $CATATAN catatan (0 = semuanya lolos)"
echo "INVENTARIS: APP_VERSION=${SV:+TERBACA} · SW=${SWV:+TERBACA} · git=$(git rev-parse --short HEAD 2>/dev/null || echo tanpa-git)"
echo "LOG       : /tmp/r83c-test.log · /tmp/r83c-build.log · /tmp/r83c-deploy.log"
echo "LAPORAN   : $W/scripts/r83/r83c-report.txt"
echo "================================================================================"
) 2>&1 | tee "$W/scripts/r83/r83c-report.txt"
exit "${PIPESTATUS[0]}"
