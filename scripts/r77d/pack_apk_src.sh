#!/bin/bash
# ============================================================================
# R77D — kemas sumber APK#5 dari Esyer: dist/ (R77c, baru dibangun) +
#        scripts/r76/android/NativeCamPlugin.java (R77a).
# Jalankan di Esyer:  bash scripts/r77d/pack_apk_src.sh
# Keluaran: /tmp/r77d-apk-src.tgz + salinan scripts/r77d-apk-src.tgz +
#           URL uguu (±3 jam) utk diunduh AFTEK.
# Gerbang: dist segar (< 2 jam) + penanda versi 2.75 + Java R77a byte-exact.
# ============================================================================
set -euo pipefail

ROOT=/opt/fcam-rebuilt
JAVA_REL=scripts/r76/android/NativeCamPlugin.java
JAVA_SHA_HARAP=be69d58efef5bbec9898565a7d1110975851de1a2ece78add01791504a148bb4

fatal() { echo; echo "FATAL: $1"; echo "R77D-PACK BERHENTI."; exit 1; }

cd "$ROOT"
echo "== R77D: kemas sumber APK#5 (dist R77c + plugin Java R77a) =="

# gerbang 1: dist ada & segar (baru dibangun < 2 jam)
[ -f dist/index.html ] || fatal "dist/index.html tidak ada — jalankan dulu: npm run build"
UMUR=$(( $(date +%s) - $(stat -c %Y dist/index.html) ))
[ "$UMUR" -le 7200 ] || fatal "dist berumur $((UMUR/60)) menit (>120 mnt) — jalankan ulang: npm run build"
NDIST=$(find dist -type f | wc -l)
[ "$NDIST" -ge 5 ] || fatal "dist hanya $NDIST berkas — tidak wajar, build ulang"
echo "  dist: $NDIST berkas, dibangun ${UMUR}s lalu — segar"

# gerbang 2: penanda versi 2.75 ada di bundel utama (string literal selamat
# dari minifikasi; R76 = 2.74 → dist lama akan tertolak di sini)
MAIN_JS=$(ls dist/assets/main-*.js 2>/dev/null | head -1 || true)
[ -n "$MAIN_JS" ] || fatal "dist/assets/main-*.js tidak ditemukan — dist tak lengkap"
grep -q '2\.75' "$MAIN_JS" || fatal "penanda versi 2.75 tak ada di $(basename "$MAIN_JS") — dist bukan build R77; jalankan: npm run build"
echo "  penanda versi 2.75 ada di $(basename "$MAIN_JS") ($(stat -c%s "$MAIN_JS") byte)"

# gerbang 3: plugin Java = R77a byte-exact
GOT=$(sha256sum "$JAVA_REL" | cut -d' ' -f1)
[ "$GOT" = "$JAVA_SHA_HARAP" ] || fatal "$JAVA_REL bukan R77a (sha256 $GOT) — pohon tak konsisten; kirim laporan ini"
echo "  plugin Java R77a utuh (be69d58e…) — OK"

# kemas ke staging: r77d-apk/payload/{dist/**, scripts/r76/android/NativeCamPlugin.java}
#                  + r77d-apk/CHECKSUMS.txt (sha256 semua berkas payload)
STAGE=$(mktemp -d)
trap 'rm -rf "$STAGE"' EXIT
mkdir -p "$STAGE/r77d-apk/payload/scripts/r76/android"
cp -a dist "$STAGE/r77d-apk/payload/dist"
cp "$JAVA_REL" "$STAGE/r77d-apk/payload/scripts/r76/android/NativeCamPlugin.java"
( cd "$STAGE/r77d-apk/payload" && find dist scripts -type f | sort | xargs sha256sum > ../CHECKSUMS.txt )

TAR=/tmp/r77d-apk-src.tgz
tar czf "$TAR" -C "$STAGE" r77d-apk
SHA=$(sha256sum "$TAR" | cut -d' ' -f1)
SZ=$(stat -c%s "$TAR")
cp "$TAR" scripts/r77d-apk-src.tgz
echo "  tarball : $TAR  (salinan: scripts/r77d-apk-src.tgz)"
echo "  ukuran  : $SZ byte"
echo "  sha256  : $SHA"

# unggah ke uguu (kanal terbukti R53-R55/R77) — URL ±3 jam
echo "  mengunggah ke uguu.se ..."
curl -sS -m 300 -F "files[]=@$TAR" https://uguu.se/upload
echo
echo "== SELESAI =="
echo "Salin ke chat: URL dari jawaban JSON di atas + sha256 berikut:"
echo "  sha256: $SHA"
