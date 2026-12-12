#!/usr/bin/env bash
# R112 — BANGUN DIST EDITOR VIDEO (OpenReel) untuk aplikasi galeri sekolah.
#
# Dipakai oleh .github/workflows/editor-build.yml (runner Actions, RAM 16 GB).
# JANGAN dijalankan di VPS/HP — build butuh lebih dari 4 GB RAM (sudah dicoba
# di mesin 4 GB: gagal OOM di fase transform). Rebuild cukup dari Actions.
#
# Pemakaian:  bash scripts/editor/build-openreel.sh <openreel_sha> <dir_openreel>
# Hasil:
#   <dir_openreel>/apps/web/dist        — dist siap ekstrak ke public/editor/
#   <dir_openreel>/editor-dist.tar.gz   — dist terkemas (untuk cabang editor-dist)
#   <dir_openreel>/editor-dist.sha      — commit openreel yang dibangun
#
# R113: tarball dikemas dengan path ABSOLUT "$ROOT/editor-dist.tar.gz" — R112
#       pakai '../../' dari apps/web/dist yang hanya mencapai apps/ (harusnya
#       tiga tingkat) -> tarball nyaser ke <dir>/apps/, artefak CI jadi 185 B.
set -euo pipefail
SHA="${1:?pemakaian: build-openreel.sh <openreel_sha> <dir_openreel>}"
SRC="${2:?pemakaian: build-openreel.sh <openreel_sha> <dir_openreel>}"
RESEP="$(cd "$(dirname "$0")" && pwd)"
cd "$SRC"

echo "== 1. pasang dependensi (penuh — build:wasm butuh devDeps @openreel/core) =="
pnpm install --frozen-lockfile

echo "== 2. bangun modul wasm (fft/wav/beat — AssemblyScript) =="
pnpm --filter @openreel/core build:wasm

echo "== 3. terapkan tambalan integrasi (path index.html + matikan SW bawaan) =="
bash "$RESEP/patch-openreel.sh" .

echo "== 4. vite build (config OCAMI: base relatif + hemat RAM) =="
cp "$RESEP/vite.config.ocami.ts" apps/web/vite.config.ocami.ts
( cd apps/web && NODE_OPTIONS=--max-old-space-size=7000 pnpm exec vite build --config vite.config.ocami.ts )

echo "== 5. pasca-proses (buang SW/_headers/_redirects/manifest, kurasi font, judul, pagar ukuran) =="
node "$RESEP/postprocess-openreel.mjs" apps/web/dist

echo "== 6. kemas =="
# R113: path absolut — jangan percaya hitungan '../' relatif (bug R112)
ROOT="$(pwd)"   # = <dir_openreel> (cd "$SRC" di atas; subshell tak mengubahnya)
rm -f "$ROOT/editor-dist.tar.gz"
( cd apps/web/dist && tar -czf "$ROOT/editor-dist.tar.gz" . )
echo "$SHA" > "$ROOT/editor-dist.sha"
[ -s "$ROOT/editor-dist.tar.gz" ] || { echo "[STOP] editor-dist.tar.gz kosong/gagal — kemasan batal" >&2; exit 1; }
echo "dist: $(du -sh apps/web/dist | cut -f1), $(find apps/web/dist -type f | wc -l) file, tar: $(du -sh "$ROOT/editor-dist.tar.gz" | cut -f1)"
echo "[OK] dist editor siap — commit openreel: $SHA"
