#!/usr/bin/env bash
# R112 — TAMBALAN INTEGRASI atas pohon sumber Augani/openreel-video.
# Idempoten + gagal KERAS bila baris sasaran berubah di hulu (biar terlihat,
# bukan diam-diam tidak diterapkan).
#
# Pemakaian: bash patch-openreel.sh <akar openreel>
set -euo pipefail
ROOT="${1:?pemakaian: patch-openreel.sh <akar openreel>}"
cd "$ROOT"

# (1) index.html: rujukan path absolut root ("/favicon.svg" dst) dibuat
#     relatif — editor dilayani di bawah path /editor/, bukan di root domain.
#     (Trik yang sama dipakai build desktop mereka — desktopHtmlPlugin.)
sed -i 's|href="/favicon.svg"|href="./favicon.svg"|' apps/web/index.html
sed -i 's|href="/manifest.json"|href="./manifest.json"|' apps/web/index.html
sed -i 's|href="/icons/|href="./icons/|g' apps/web/index.html
sed -i 's|href="/fonts/google-fonts.css"|href="./fonts/google-fonts.css"|' apps/web/index.html

# (2) service worker bawaan DIMATIKAN: manajer SW mereka meregistrasi
#     "/sw.js" scope "/" = SW-nya aplikasi utama (FCAM). Kalau dibiarkan,
#     kode mereka bisa saja unregister/postMessage ke SW aplikasi — staf
#     bisa kehilangan PWA offline. SW /editor/ dikelola SW aplikasi utama
#     (public/sw.js v36); dist sw.js bawaan dibuang di postprocess.
sed -i 's|    return typeof navigator !== "undefined" \&\& "serviceWorker" in navigator;|    return false; // OCAMI: SW dikelola aplikasi utama (public/sw.js) — jangan disentuh|' apps/web/src/services/service-worker.ts

# Pagar: kedua tambalan HARUS benar-benar menempel (kalau tidak: hulu berubah).
grep -q 'href="./favicon.svg"' apps/web/index.html
grep -q 'return false; // OCAMI' apps/web/src/services/service-worker.ts
grep -q 'href="./fonts/google-fonts.css"' apps/web/index.html
echo "[OK] tambalan integrasi diterapkan (path relatif + SW bawaan mati)"
