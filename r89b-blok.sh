#!/usr/bin/env bash
# ============================================================================
# BLOK-R89b — "ASAP R89: ALARM PALSU" (koreksi cek bundel — TANPA deploy)
# Pemilik & penerbit kode PWA: Z.ai · pelengkap blok R89 (copy-paste)
#
#   KEJADIAN: deploy R89 SUKSES (Current Version 1a16d91f…, aplikasi 2.86
#   live), tapi titik "bundel" di [7] asap produksi GAGAL: "realtime=0".
#   Itu ALARM PALSU — cek mencari penanda 'selama durasi video' (mesin
#   realtime R89) di BUNDEL UTAMA, padahal Vite memecah kode editor video
#   jadi chunk lazy VideoEditor-*.js (dimuat galeri saat dipakai).
#   Bukti di VPS: 'realtime' di main = 0 · di chunk VideoEditor = 6.
#   Produksi TIDAK rusak — tidak ada yang perlu dideploy ulang.
#
#   (1) KOREKSI ARTEFAK: r89-blok.sh dipatch supaya cek bundel menunjuk
#       chunk VideoEditor (nama chunk dari dist lokal yang barusan
#       dibangun+dideploy; bila tak ada, telusuri live:
#       main -> GalleryScreen -> VideoEditor). Idempoten + bercadangan.
#   (2) ASAP TERKOREKSI 10 TITIK dijalankan ulang — bukti hijau produksi.
#       Hanya membaca (GET + probe 401/403) — TANPA deploy, TANPA ubah
#       aplikasi; versi tetap 2.86.
#
#   Basis: /opt/fcam-rebuilt (kait pengujian: R89B_BASIS / ASAP_DIST bisa
#   menimpa — di VPS tidak perlu disentuh).
# ============================================================================
set -u
BASIS="${R89B_BASIS:-/opt/fcam-rebuilt}"
ASAP_DIST="${ASAP_DIST:-$BASIS/dist}"
echo "BLOK-R89b · basis: $BASIS"
echo "== R89b KOREKSI ASAP: penanda realtime pindah ke chunk lazy VideoEditor == $(date -u +%Y-%m-%dT%H:%M:%S).000Z =="
echo

echo "== [1] gerbang =="
if [ ! -d "$BASIS" ]; then echo "  gerbang GAGAL: basis tidak ada"; exit 1; fi
cd "$BASIS" || { echo "  gerbang GAGAL: tidak bisa cd"; exit 1; }
command -v node >/dev/null 2>&1 || { echo "  gerbang GAGAL: node tidak ada"; exit 1; }
command -v curl >/dev/null 2>&1 || { echo "  gerbang GAGAL: curl tidak ada"; exit 1; }
[ -f r89-blok.sh ] || { echo "  gerbang GAGAL: r89-blok.sh tidak ada di basis"; exit 1; }
VELOCAL=$(ls "$ASAP_DIST/assets/"VideoEditor-*.js 2>/dev/null | head -1)
if [ -n "$VELOCAL" ]; then
  echo "  dist lokal: $(basename "$VELOCAL") — build R89 (sumber deploy 1a16d91f) masih ada"
else
  echo "  dist lokal: chunk VideoEditor tak ketemu — cek bundel akan menelusuri live (fallback)"
fi
grep -q "APP_VERSION = '2.86'" src/lib/settings.ts 2>/dev/null \
  && echo "  settings.ts 2.86: R89 terpasang (konsisten dgn live)" \
  || echo "  [CATATAN] settings.ts bukan 2.86 — aneh, tapi blok ini TIDAK menyentuh aplikasi"
echo "  gerbang OK · node $(node -v)"
echo

echo "== [2] koreksi artefak r89-blok.sh (idempoten · bercadangan) =="
mkdir -p scripts/r89b
cat > scripts/r89b/r89b_patch.mjs <<'R89B_PATCH_EOF'
// r89b_patch.mjs — koreksi cek bundel di r89-blok.sh (artefak QA R89).
// Alarm ASAP R89 = PALSU: penanda 'selama durasi video' (mesin realtime R89)
// hidup di chunk lazy VideoEditor-*.js, BUKAN di bundel utama (Vite memecah
// kode editor jadi chunk lazy). Patch mengganti blok cek bundel supaya
// memeriksa chunk itu. Idempoten: penanda R89b sudah ada -> keluar 0.
import { readFileSync, writeFileSync, copyFileSync, mkdirSync } from 'node:fs';

const MARK = "R89b: penanda mesin realtime hidup di chunk lazy VideoEditor";
const BLOK = process.argv[2] || 'r89-blok.sh';

// Blok cek bundel LAMA (14 baris — persis seperti yang dikirim di R89):
const OLD = [
"BUNDLE=$(grep -oE 'assets/main-[A-Za-z0-9_-]+\\.js' /tmp/r89-idx.html | head -1)",
"if [ -n \"$BUNDLE\" ]; then",
"  code=$(curl -s -o /tmp/r89-main.js -w '%{http_code}' \"$BASE/$BUNDLE\")",
"  IM=$(curl -sI \"$BASE/$BUNDLE\" | grep -i 'cache-control' | grep -c 'immutable')",
"  V286=$(grep -c '2\\.86' /tmp/r89-main.js)",
"  RT=$(grep -c 'selama durasi video' /tmp/r89-main.js)",
"  if [ \"$code\" = \"200\" ] && [ \"$IM\" -ge 1 ] && [ \"$V286\" -ge 1 ] && [ \"$RT\" -ge 1 ]; then",
"    echo \"  [OK] GET /$BUNDLE + immutable + penanda 2.86 + penanda mesin realtime\"",
"  else",
"    echo \"  [GAGAL] bundel ($code, immutable=$IM, 2.86=$V286, realtime=$RT)\"; GAGAL=1",
"  fi",
"else",
"  echo \"  [GAGAL] bundel entri tidak ditemukan di halaman\"; GAGAL=1",
"fi"
].join('\n');

// Blok cek bundel BARU (R89b — cek chunk VideoEditor + fallback live):
const NEW = [
"BUNDLE=$(grep -oE 'assets/main-[A-Za-z0-9_-]+\\.js' /tmp/r89-idx.html | head -1)",
"if [ -n \"$BUNDLE\" ]; then",
"  code=$(curl -s -o /tmp/r89-main.js -w '%{http_code}' \"$BASE/$BUNDLE\")",
"  IM=$(curl -sI \"$BASE/$BUNDLE\" | grep -i 'cache-control' | grep -c 'immutable')",
"  V286=$(grep -c '2\\.86' /tmp/r89-main.js)",
"  # R89b: penanda mesin realtime hidup di chunk lazy VideoEditor-*.js (kode",
"  # editor terpisah oleh Vite — BUKAN lagi di bundel utama; alarm R89 pertama",
"  # palsu). Nama chunk dari dist lokal (barusan dibangun & dideploy); bila",
"  # tak ada, telusuri live: main -> GalleryScreen -> VideoEditor.",
"  VECHUNK=$(ls \"$BASIS/dist/assets/\"VideoEditor-*.js 2>/dev/null | head -1)",
"  VECHUNK=${VECHUNK##*/}",
"  if [ -z \"$VECHUNK\" ]; then",
"    GAL=$(grep -oE 'GalleryScreen-[A-Za-z0-9_-]+\\.js' /tmp/r89-main.js | head -1)",
"    if [ -n \"$GAL\" ]; then",
"      curl -s -o /tmp/r89-gal.js \"$BASE/assets/$GAL\"",
"      VECHUNK=$(grep -oE 'VideoEditor-[A-Za-z0-9_-]+\\.js' /tmp/r89-gal.js | head -1)",
"    fi",
"  fi",
"  RT=0; VECODE=\"-\"; VEIM=0",
"  if [ -n \"$VECHUNK\" ]; then",
"    VECODE=$(curl -s -o /tmp/r89-ve.js -w '%{http_code}' \"$BASE/assets/$VECHUNK\")",
"    VEIM=$(curl -sI \"$BASE/assets/$VECHUNK\" | grep -i 'cache-control' | grep -c 'immutable')",
"    RT=$(grep -c 'selama durasi video' /tmp/r89-ve.js)",
"  fi",
"  if [ \"$code\" = \"200\" ] && [ \"$IM\" -ge 1 ] && [ \"$V286\" -ge 1 ] && [ \"$VECODE\" = \"200\" ] && [ \"$VEIM\" -ge 1 ] && [ \"$RT\" -ge 1 ]; then",
"    echo \"  [OK] GET /$BUNDLE + immutable + 2.86 · chunk $VECHUNK 200 + immutable + penanda mesin realtime (R89b)\"",
"  else",
"    echo \"  [GAGAL] bundel (main=$code im=$IM 2.86=$V286 · VideoEditor=${VECHUNK:-tidak ketemu} $VECODE im=$VEIM realtime=$RT)\"; GAGAL=1",
"  fi",
"else",
"  echo \"  [GAGAL] bundel entri tidak ditemukan di halaman\"; GAGAL=1",
"fi"
].join('\n');

let src;
try { src = readFileSync(BLOK, 'utf8'); }
catch { console.log(`  STOP: ${BLOK} tidak bisa dibaca`); process.exit(1); }

if (src.includes(MARK)) {
  console.log('  r89-blok.sh: koreksi R89b SUDAH DIPASANG — berkas tidak diubah');
  process.exit(0);
}
const hits = src.split(OLD).length - 1;
if (hits !== 1) {
  console.log(`  STOP jujur: blok cek lama ditemukan ${hits}x (harus tepat 1x) — ${BLOK} berbeda dari salinan yang dikirim; berkas TIDAK diubah`);
  process.exit(1);
}
mkdirSync('scripts/patch-backups', { recursive: true });
copyFileSync(BLOK, 'scripts/patch-backups/r89-blok.sh.r89b');
writeFileSync(BLOK, src.replace(OLD, NEW));
const now = readFileSync(BLOK, 'utf8');
if (!now.includes(MARK) || now.includes(OLD)) {
  copyFileSync('scripts/patch-backups/r89-blok.sh.r89b', BLOK);
  console.log('  VERIFIKASI PASCA-TULIS GAGAL — dipulihkan dari cadangan; tidak ada perubahan');
  process.exit(1);
}
console.log('  r89-blok.sh DIPATCH: cek bundel kini memeriksa chunk VideoEditor-*.js (R89b)');
console.log('  cadangan pra-patch : scripts/patch-backups/r89-blok.sh.r89b');
R89B_PATCH_EOF
node --check scripts/r89b/r89b_patch.mjs || { echo "  patcher rusak saat ditulis — STOP"; exit 1; }
PATCHOK=0
if node scripts/r89b/r89b_patch.mjs r89-blok.sh; then
  if bash -n r89-blok.sh 2>/dev/null; then
    echo "  OK: r89-blok.sh terkoreksi + lolos bash -n · cadangan: scripts/patch-backups/r89-blok.sh.r89b"
    PATCHOK=1
  else
    echo "  bash -n GAGAL — memulihkan cadangan…"
    if cp -p scripts/patch-backups/r89-blok.sh.r89b r89-blok.sh 2>/dev/null; then
      echo "  r89-blok.sh dipulihkan dari cadangan (utuh — tanpa perubahan)"
    else
      echo "  GAGAL memulihkan — pulihkan manual: cp scripts/patch-backups/r89-blok.sh.r89b r89-blok.sh"
    fi
  fi
else
  echo "  patch DILEWATI (r89-blok.sh berbeda dari salinan yang dikirim) — berkas TIDAK diubah; lanjut ke asap"
fi
echo

echo "== [3] asap produksi TERKOREKSI (10 titik · hanya-baca · tanpa deploy) =="
BASE="https://sekolah-lens-v2.lazismualfurqonlampung.workers.dev"
echo "  base: $BASE"
GAGAL=0; CATATAN=0
code=$(curl -s --max-time 20 -o /tmp/r89b-idx.html -w '%{http_code}' "$BASE/")
[ "$code" = "200" ] && echo "  [OK] GET / (halaman)" || { echo "  [GAGAL] GET / ($code)"; GAGAL=1; }
BUNDLE=$(grep -oE 'assets/main-[A-Za-z0-9_-]+\.js' /tmp/r89b-idx.html | head -1)
if [ -n "$BUNDLE" ]; then
  code=$(curl -s --max-time 20 -o /tmp/r89b-main.js -w '%{http_code}' "$BASE/$BUNDLE")
  IM=$(curl -sI "$BASE/$BUNDLE" | grep -i 'cache-control' | grep -c 'immutable')
  V286=$(grep -c '2\.86' /tmp/r89b-main.js)
  # R89b: penanda mesin realtime hidup di chunk lazy VideoEditor-*.js (kode
  # editor terpisah oleh Vite — BUKAN lagi di bundel utama; alarm R89 pertama
  # palsu). Nama chunk dari dist lokal (barusan dibangun & dideploy); bila
  # tak ada, telusuri live: main -> GalleryScreen -> VideoEditor.
  VECHUNK=$(ls "$ASAP_DIST/assets/"VideoEditor-*.js 2>/dev/null | head -1)
  VECHUNK=${VECHUNK##*/}
  if [ -z "$VECHUNK" ]; then
    GAL=$(grep -oE 'GalleryScreen-[A-Za-z0-9_-]+\.js' /tmp/r89b-main.js | head -1)
    if [ -n "$GAL" ]; then
      curl -s --max-time 20 -o /tmp/r89b-gal.js "$BASE/assets/$GAL"
      VECHUNK=$(grep -oE 'VideoEditor-[A-Za-z0-9_-]+\.js' /tmp/r89b-gal.js | head -1)
    fi
  fi
  RT=0; VECODE="-"; VEIM=0
  if [ -n "$VECHUNK" ]; then
    VECODE=$(curl -s --max-time 20 -o /tmp/r89b-ve.js -w '%{http_code}' "$BASE/assets/$VECHUNK")
    VEIM=$(curl -sI "$BASE/assets/$VECHUNK" | grep -i 'cache-control' | grep -c 'immutable')
    RT=$(grep -c 'selama durasi video' /tmp/r89b-ve.js)
  fi
  if [ "$code" = "200" ] && [ "$IM" -ge 1 ] && [ "$V286" -ge 1 ] && [ "$VECODE" = "200" ] && [ "$VEIM" -ge 1 ] && [ "$RT" -ge 1 ]; then
    echo "  [OK] GET /$BUNDLE + immutable + 2.86 · chunk $VECHUNK 200 + immutable + penanda mesin realtime (R89b)"
  else
    echo "  [GAGAL] bundel (main=$code im=$IM 2.86=$V286 · VideoEditor=${VECHUNK:-tidak ketemu} $VECODE im=$VEIM realtime=$RT)"; GAGAL=1
  fi
else
  echo "  [GAGAL] bundel entri tidak ditemukan di halaman"; GAGAL=1
fi
code=$(curl -s --max-time 20 -o /tmp/r89b-sw.js -w '%{http_code}' "$BASE/sw.js")
SWV=$(grep -oE "v1[0-9]+" /tmp/r89b-sw.js | head -1)
{ [ "$code" = "200" ] && [ -n "$SWV" ]; } && echo "  [OK] GET /sw.js ($SWV — tak berubah)" || { echo "  [GAGAL] /sw.js ($code)"; GAGAL=1; }
code=$(curl -s --max-time 20 -o /tmp/r89b-man.json -w '%{http_code}' "$BASE/api/branding/manifest")
MASK=$(grep -c 'maskable' /tmp/r89b-man.json)
{ [ "$code" = "200" ] && [ "$MASK" -ge 1 ]; } && echo "  [OK] GET /api/branding/manifest (dinamis + maskable)" || { echo "  [GAGAL] manifest dinamis ($code)"; GAGAL=1; }
code=$(curl -s --max-time 20 -o /tmp/r89b-ico.png -w '%{http_code}' "$BASE/api/branding/icon")
{ [ "$code" = "200" ] && [ -s /tmp/r89b-ico.png ]; } && echo "  [OK] GET /api/branding/icon (PNG)" || { echo "  [GAGAL] ikon branding ($code)"; GAGAL=1; }
code=$(curl -s --max-time 20 -o /dev/null -w '%{http_code}' "$BASE/admin")
[ "$code" = "200" ] && echo "  [OK] GET /admin" || { echo "  [GAGAL] /admin ($code)"; GAGAL=1; }
code=$(curl -s --max-time 20 -o /dev/null -w '%{http_code}' "$BASE/api/system/status")
[ "$code" = "200" ] && echo "  [OK] GET /api/system/status" || { echo "  [GAGAL] /api/system/status ($code)"; GAGAL=1; }
code=$(curl -s --max-time 20 -o /dev/null -w '%{http_code}' "$BASE/api/live/signal")
[ "$code" = "401" ] && echo "  [OK] GET /api/live/signal 401 (regresi R53)" || { echo "  [CATATAN] /api/live/signal = $code (harapan 401)"; CATATAN=1; }
code=$(curl -s --max-time 20 -o /dev/null -w '%{http_code}' -X POST "$BASE/api/uploads/reserve" -H 'Content-Type: application/json' -d '{}')
{ [ "$code" = "401" ] || [ "$code" = "403" ]; } && echo "  [OK] POST /api/uploads/reserve $code (regresi R81/R86)" || { echo "  [CATATAN] /api/uploads/reserve = $code (harapan 401/403)"; CATATAN=1; }
code=$(curl -s --max-time 20 -o /dev/null -w '%{http_code}' "$BASE/manifest.webmanifest")
[ "$code" = "404" ] && echo "  [OK] manifest statis tetap hilang (404)" || { echo "  [CATATAN] manifest statis = $code (harapan 404)"; CATATAN=1; }
if [ "$GAGAL" = "1" ]; then echo "  ASAP: ADA TITIK GAGAL — periksa manual!"; else echo "  ASAP: LOLOS SEMUA (0 gagal · $CATATAN catatan)"; fi
echo

echo "================ RINGKASAN BLOK-R89b (salin semuanya ke chat) ================"
echo "BASIS      : $BASIS"
echo "KOREKSI    : r89-blok.sh $([ "$PATCHOK" = "1" ] && echo 'TERKOREKSI — cek bundel kini memeriksa chunk VideoEditor-*.js (cadangan: scripts/patch-backups/r89-blok.sh.r89b)' || echo 'TIDAK DIPATCH — dilewati jujur, lihat log [2]')"
echo "ASAP       : $([ "$GAGAL" = "1" ] && echo 'ADA TITIK GAGAL' || echo "LOLOS SEMUA · $CATATAN catatan") — 10 titik, cek bundel kini memeriksa chunk VideoEditor"
echo "PRODUKSI   : TIDAK DIUBAH (R89b tanpa deploy — aplikasi tetap 2.86 hasil deploy R89)"
echo "PENJELASAN : alarm R89 'realtime=0' = PALSU — penanda mesin realtime hidup di chunk"
echo "             lazy VideoEditor-*.js (kode terpisah Vite), bukan di bundel utama."
echo "CATATAN LLM-PCMED: TIDAK ada yang perlu dinotifikasikan — murni koreksi script QA"
echo "  (r89-blok.sh); aplikasi/manifest/ikon/SW/scope/worker tidak tersentuh."
echo "LOG        : /tmp/r89b-* (sementara) · patcher: scripts/r89b/r89b_patch.mjs"
echo "============================================================================"
if [ "$GAGAL" = "1" ]; then exit 1; fi
exit 0
