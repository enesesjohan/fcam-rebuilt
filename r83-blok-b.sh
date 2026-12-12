#!/bin/bash
# ============================================================================
# BLOK-R83-B — UJI + DEPLOY R83  (bagian 2 dari 2; jalankan SETELAH R83-A OK)
# Gerbang: [1] vitest semua hijau  [2] build (ikonas+tsc x2+vite)  [3] sanity
# dist (_headers ada, sw.js v18, tak ada berkas mati)  [4] wrangler deploy
# [5] verifikasi live ringan.
# Bila ada gerbang gagal: JANGAN paksa lanjut — kirim log (/tmp/r83-*.log) ke Z.ai.
# ============================================================================
set -u
W="${R83_BASE:-/opt/fcam-rebuilt}"
cd "$W" 2>/dev/null || { echo "FATAL: basis $W tidak ditemukan"; exit 1; }
L="https://sekolah-lens-v2.lazismualfurqonlampung.workers.dev"

echo "== R83-B: uji + deploy == $(date -u +%Y-%m-%dT%H:%M:%SZ) =="

# ---- [1] UJI ----
echo; echo "-- [1] vitest --"
npm test > /tmp/r83-test.log 2>&1
RC=$?
tail -12 /tmp/r83-test.log
[ $RC -ne 0 ] && { echo; echo "FATAL: ada uji yang gagal. JANGAN deploy. Kirim /tmp/r83-test.log ke Z.ai."; exit 1; }
echo "UJI HIJAU."

# ---- [2] BUILD ----
echo; echo "-- [2] build --"
npm run build > /tmp/r83-build.log 2>&1
RC=$?
tail -6 /tmp/r83-build.log
[ $RC -ne 0 ] && { echo; echo "FATAL: build gagal. Kirim /tmp/r83-build.log ke Z.ai."; exit 1; }
echo "BUILD OK."

# ---- [3] SANITY DIST ----
echo; echo "-- [3] sanity dist --"
V=0
[ -f dist/_headers ] && grep -q 'immutable' dist/_headers && echo "OK  dist/_headers immutable" || { echo "GAGAL: dist/_headers tidak ada/tidak berisi"; V=1; }
grep -q "VERSION = 'v18'" dist/sw.js && echo "OK  dist/sw.js v18" || { echo "GAGAL: dist/sw.js bukan v18"; V=1; }
[ ! -e dist/manifest.webmanifest ] && [ ! -e dist/sw.js.r70 ] && [ -z "$(ls dist/ 2>/dev/null | grep -E '\.(r83bak|r70|bak)$')" ] && echo "OK  dist bersih (tanpa berkas mati/backup)" || { echo "GAGAL: berkas mati/backup masih ikut ke dist"; ls dist/ | grep -E '\.(r83bak|r70|bak)$'; V=1; }
grep -q 'maskable-512.png' dist/sw.js && echo "OK  dist/sw.js pre-cache maskable" || { echo "GAGAL: sw.js tanpa maskable"; V=1; }
[ $V -ne 0 ] && { echo; echo "FATAL: sanity dist gagal — JANGAN deploy."; exit 1; }

# ---- [4] DEPLOY ----
echo; echo "-- [4] wrangler deploy --"
npx wrangler deploy > /tmp/r83-deploy.log 2>&1
RC=$?
tail -8 /tmp/r83-deploy.log
[ $RC -ne 0 ] && { echo; echo "FATAL: deploy gagal. Kirim /tmp/r83-deploy.log ke Z.ai."; exit 1; }
echo "DEPLOY OK."

# ---- [5] VERIFIKASI LIVE ----
echo; echo "-- [5] verifikasi live (tunggu 8 dtk penyebaran tepi) --"
sleep 8
echo "-- manifest dinamis --"
curl -s --max-time 20 "$L/api/branding/manifest"; echo
A=$(curl -s --max-time 20 "$L/" | grep -o '/assets/main-[^"]*\.js' | head -1)
echo "-- cache-control aset $A --"
curl -sI --max-time 20 "$L$A" | grep -i 'cache-control'
echo "-- sw.js baris pertama --"
curl -s --max-time 20 "$L/sw.js" | head -1
echo "-- /manifest.webmanifest (harus 404) --"
curl -s -o /dev/null -w '%{http_code}\n' --max-time 20 "$L/manifest.webmanifest"

echo
echo "SELESAI. Uji sungguhan album publik: buat album uji dari aplikasi staf"
echo "(pilih 2-3 foto), salin tautan /s/... lalu buka dari HP/jaringan lain —"
echo "foto HARUS tampil (sebelum R83: 'Foto tidak tersedia')."
