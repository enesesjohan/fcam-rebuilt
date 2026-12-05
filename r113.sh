#!/usr/bin/env bash
# =============================================================================
# R113 — PERBAIKAN CI EDITOR-DIST (R112) + PASANG DIST EDITOR + DEPLOY
#
# R112 macet di langkah 6: CI "Editor Video Build (OpenReel)" membangun dist
# editor dengan SUKSES (install + wasm + vite + pasca-proses hijau semua)
# tapi langkah TERAKHIR "Dorong ke cabang editor-dist" MERAH -> cabang
# editor-dist tidak pernah terbentuk -> r112.sh menunggu lalu berhenti;
# diulang = picu CI lagi = gagal lagi. Tiga akar masalah:
#   (a) scripts/editor/build-openreel.sh mengemas tarball dengan
#       'tar -czf ../../editor-dist.tar.gz' dari apps/web/dist — '../../'
#       hanya mencapai <openreel>/apps/ (harusnya 3 tingkat) -> tarball
#       NYASER ke apps/. Bukti: artefak CI "editor-dist" hanya 185 byte
#       (isinya cuma editor-dist.sha; upload-artifact hanya MEMPERINGATKAN
#       bila sebagian path tiada — langkah itu tetap hijau).
#   (b) workflow langkah push: 'cp ../../editor-dist.sha .' dari
#       apps/web/dist -> <openreel>/apps/editor-dist.sha yang TIDAK ADA ->
#       cp gagal -> job merah (inilah yang bikin CI gagal terus).
#   (c) langkah push R112 meng-commit POHON dist (git add -A di DALAM
#       dist), padahal kontrak r112.sh langkah 6 membaca FILE
#       editor-dist.tar.gz + editor-dist.sha di AKAR cabang
#       (git show FETCH_HEAD:editor-dist.tar.gz) — salah rancang.
#
# R113 menulis ulang KEDUA berkas (isi penuh, idempoten):
#   - tarball dikemas dengan path ABSOLUT ke akar <openreel> + pagar
#     '[ -s ]' (tarball kosong = gagal keras, bukan diam-diam)
#   - cabang editor-dist berisi editor-dist.tar.gz + editor-dist.sha +
#     dist-file-count.txt di AKAR — persis kontrak unduhan
# Lalu: uji kabelan -> push sumber -> picu CI -> tunggu cabang (kini dengan
# deteksi run GAGAL: berhenti cepat + URL run, bukan menunggu diam-diam) ->
# ekstrak ke public/editor/ -> uji dist -> deploy.
# Tidak ada perubahan TS/ujian aplikasi (suite 666 hijau saat R112) — versi
# tetap paket 2.96.0 / APP 3.05 / SW v36 (deploy R112 yang sempat tertunda).
#
# SYARAT: sumber R112 sudah terpasang — pagar langkah 0 memeriksa.
#         Idempoten: boleh dijalankan ulang kapan saja.
# GATE: bash -n + kunci berkas + uji r112-editor-wiring merah -> push DIBATALKAN.
# =============================================================================
set -u
cd /opt/fcam-rebuilt 2>/dev/null || cd "$(dirname "$0")" 2>/dev/null || exit 1

DIE(){ echo "   [STOP] $1 — deploy DIBATALKAN"; exit 1; }

echo "== 0. pagar: sumber R112 harus terpasang lebih dulu =="
[ -f tests/r112-editor-dist.test.ts ] || DIE "R112 belum terpasang — jalankan dulu: bash r112.sh, lalu skrip ini."
[ -f .github/workflows/editor-build.yml ] || DIE "R112 belum terpasang (workflow editor tiada) — jalankan dulu: bash r112.sh."
[ -f scripts/editor/build-openreel.sh ] || DIE "R112 belum terpasang (resep build tiada) — jalankan dulu: bash r112.sh."
[ -f editor-dist.sha ] || DIE "editor-dist.sha tiada — jalankan dulu: bash r112.sh."
grep -q '"version": "2.96.0"' package.json 2>/dev/null || DIE "Versi paket bukan 2.96.0 (R112) — jalankan dulu: bash r112.sh."
grep -q "const VERSION = 'v36'" public/sw.js 2>/dev/null || DIE "SW bukan v36 (R112) — jalankan dulu: bash r112.sh."
echo "   [OK] sumber R112 terpasang"

echo "== 1. tulis ulang 2 berkas yang diperbaiki (isi penuh — idempoten) =="
mkdir -p .github/workflows scripts/editor

cat > .github/workflows/editor-build.yml <<'R113EOF'
# R112/R113 — EDITOR VIDEO (OpenReel): bangun dist editor dan simpan ke cabang
# `editor-dist` (satu commit, tanpa history — repo tetap ramping).
# R113 memperbaiki langkah push R112 yang merah: (a) editor-dist.tar.gz dibuat
# oleh build-openreel.sh di AKAR openreel (R112 nyaser ke openreel/apps/),
# (b) cabang harus berisi FILE tar.gz + sha di akar (kontrak r112.sh/r113.sh:
# git show FETCH_HEAD:editor-dist.tar.gz), BUKAN pohon dist; cp R112 juga
# salah hitung tingkat direktori (../../ dari apps/web/dist = apps/).
#
# Kenapa di GitHub Actions, bukan di VPS: build openreel-video (±130 ribu
# baris + three.js + transformers) butuh > 4 GB RAM — sudah dicoba di mesin
# 4 GB dan GAGAL (OOM di fase transform). Runner Actions (publik, 16 GB)
# melewatkannya dengan mudah; repo ini publik jadi menitnya gratis.
#
# Pemicu:
#   * workflow_dispatch — dipanggil dari VPS oleh r112.sh (gh workflow run)
#     dengan input openreel_sha (commit openreel-video yang dipaku).
#   * push ke cabang test-editor-build — dipakai untuk memverifikasi resep
#     build ini dari cabang uji (hasilnya tetap disimpan ke editor-dist).
#
# Hasil: cabang `editor-dist` berisi editor-dist.tar.gz (dist siap ekstrak
# ke public/editor/) + editor-dist.sha (commit openreel yang dibangun —
# kunci pencocokan di r112.sh) + dist-file-count.txt (bukti jumlah file).
name: Editor Video Build (OpenReel)

on:
  workflow_dispatch:
    inputs:
      openreel_sha:
        description: 'Commit SHA Augani/openreel-video yang dibangun'
        required: true
        type: string
  push:
    branches: [test-editor-build]

concurrency:
  group: editor-dist-build
  cancel-in-progress: true

permissions:
  contents: write

jobs:
  build:
    name: Bangun dist editor
    runs-on: ubuntu-latest
    timeout-minutes: 40
    env:
      # Commit yang dipaku (default = versi terverifikasi R112)
      OPENREEL_SHA: ${{ inputs.openreel_sha || 'b8f00fd2f1aa3b40baaf5730eb34ca7ca1cd396f' }}
    steps:
      - name: Checkout repo galeri (resep build)
        uses: actions/checkout@v4

      - name: Checkout Augani/openreel-video pada commit terpaku
        uses: actions/checkout@v4
        with:
          repository: Augani/openreel-video
          ref: ${{ env.OPENREEL_SHA }}
          path: openreel

      - name: Pasang pnpm
        uses: pnpm/action-setup@v4
        with:
          version: 11.7.0

      - name: Pasang Node.js
        uses: actions/setup-node@v4
        with:
          node-version: '22'
          cache: 'pnpm'
          cache-dependency-path: openreel/pnpm-lock.yaml

      - name: Bangun dist editor (install + wasm + tambalan + vite + pasca-proses)
        run: bash scripts/editor/build-openreel.sh "$OPENREEL_SHA" openreel

      - name: Simpan artefak (cadangan 90 hari)
        uses: actions/upload-artifact@v4
        with:
          name: editor-dist
          path: |
            openreel/editor-dist.tar.gz
            openreel/editor-dist.sha
          retention-days: 90
          if-no-files-found: error

      - name: Dorong ke cabang editor-dist (history tunggal — repo tetap ramping)
        run: |
          set -euo pipefail
          cd openreel
          test -s editor-dist.tar.gz
          test "$(cat editor-dist.sha)" = "$OPENREEL_SHA"
          tar -tzf editor-dist.tar.gz | grep -c . > dist-file-count.txt
          STAGE="$(mktemp -d)"
          git -C "$STAGE" init -q -b editor-dist
          git -C "$STAGE" config user.name "fcam-ci"
          git -C "$STAGE" config user.email "fcam-ci@users.noreply.github.com"
          mv editor-dist.tar.gz editor-dist.sha dist-file-count.txt "$STAGE/"
          git -C "$STAGE" add -A
          git -C "$STAGE" commit -q -m "editor-dist: built from openreel ${OPENREEL_SHA}"
          git -C "$STAGE" remote add origin "https://x-access-token:${GITHUB_TOKEN}@github.com/${GITHUB_REPOSITORY}.git"
          git -C "$STAGE" push -f origin editor-dist
        env:
          GITHUB_TOKEN: ${{ secrets.GITHUB_TOKEN }}
          OPENREEL_SHA: ${{ env.OPENREEL_SHA }}
R113EOF
echo "   [OK] .github/workflows/editor-build.yml"

cat > scripts/editor/build-openreel.sh <<'R113EOF'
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
R113EOF
echo "   [OK] scripts/editor/build-openreel.sh"
chmod +x scripts/editor/build-openreel.sh 2>/dev/null || true

echo "== 2. pintu cepat: bash -n + kunci berkas + path lama tak boleh ada =="
bash -n scripts/editor/build-openreel.sh || DIE "build-openreel.sh tak valid (bash -n)"
grep -q 'Augani/openreel-video' .github/workflows/editor-build.yml || DIE "workflow kehilangan repo Augani/openreel-video"
grep -q 'editor-dist.tar.gz' .github/workflows/editor-build.yml || DIE "workflow tak menyebut editor-dist.tar.gz"
grep -q 'push -f origin editor-dist' .github/workflows/editor-build.yml || DIE "workflow tak mendorong cabang editor-dist"
grep -q 'ROOT/editor-dist.tar.gz' scripts/editor/build-openreel.sh || DIE "resep build masih pakai path tarball lama"
if grep -q '\.\./\.\./editor-dist' .github/workflows/editor-build.yml scripts/editor/build-openreel.sh; then
  DIE "path lama '../../editor-dist' masih ada — penukaran berkas gagal"
fi
echo "   [OK] berkas valid"

echo "== 3. uji kabelan editor (satu-satunya uji yang menyentuh 2 berkas ini) =="
npx vitest run tests/r112-editor-wiring.test.ts > .r113-uji.log 2>&1
UJI=$?
tail -5 .r113-uji.log
[ $UJI -eq 0 ] || DIE "uji kabelan merah — lihat .r113-uji.log"
echo "   [OK] uji kabelan hijau"

echo "== 4. push sumber ke GitHub (workflow versi BENAR harus ada di GitHub dulu) =="
echo "    (jawab 'y' saat konfirmasi scan rahasia — JANGAN 'n': workflow CI harus ada di GitHub)"
bash up-gh.sh || DIE "push GitHub gagal — cek koneksi lalu ulangi skrip ini (aman diulang)"

echo "== 5. picu build CI dan tunggu cabang editor-dist (maks ±30 menit) =="
SHA="$(cat editor-dist.sha)"
DGH="$(mktemp -d)"
git -C "$DGH" init -q
git -C "$DGH" remote add origin https://github.com/enesesjohan/fcam-rebuilt.git
MATCH=0
git -C "$DGH" fetch -q --depth=1 origin editor-dist 2>/dev/null || true
[ "$(git -C "$DGH" show FETCH_HEAD:editor-dist.sha 2>/dev/null)" = "$SHA" ] && MATCH=1
if [ $MATCH -ne 1 ]; then
  # catat run TERATAS sebelum picu — supaya run gagal LAMA tak salah dibaca
  LAMA="$(gh run list -R enesesjohan/fcam-rebuilt --workflow=editor-build.yml -L 1 --json databaseId --jq '.[0].databaseId' 2>/dev/null || true)"
  echo "    cabang editor-dist belum ada / SHA beda — picu build CI (openreel $SHA), ±5-10 menit"
  sleep 5  # beri GitHub waktu mendaftarkan workflow hasil push barusan
  gh workflow run "Editor Video Build (OpenReel)" -R enesesjohan/fcam-rebuilt --ref main -f openreel_sha="$SHA" \
    || DIE "gh CLI gagal (belum login?) — picu manual, lihat scripts/editor/README.md bagian 'Memperbarui versi OpenReel'"
  for i in $(seq 1 60); do
    sleep 30
    git -C "$DGH" fetch -q --depth=1 origin editor-dist 2>/dev/null || true
    [ "$(git -C "$DGH" show FETCH_HEAD:editor-dist.sha 2>/dev/null)" = "$SHA" ] && { MATCH=1; break; }
    # deteksi run GAGAL -> berhenti cepat dengan URL (tak menunggu diam-diam)
    TOP="$(gh run list -R enesesjohan/fcam-rebuilt --workflow=editor-build.yml -L 1 --json databaseId,status,conclusion --jq '.[0] | (.databaseId|tostring) + " " + .status + " " + (.conclusion // "-")' 2>/dev/null || true)"
    TID="${TOP%% *}"; TSISA="${TOP#* }"; TSTAT="${TSISA%% *}"; TCONC="${TSISA#* }"
    if [ -n "$TOP" ] && [ "$TID" != "$LAMA" ] && [ "$TSTAT" = "completed" ] && [ "$TCONC" != "success" ]; then
      rm -rf "$DGH"
      DIE "CI build editor berakhir ($TCONC) — lihat log: https://github.com/enesesjohan/fcam-rebuilt/actions/runs/$TID — perbaiki lalu ulangi skrip ini (aman diulang)"
    fi
    [ $((i % 2)) -eq 0 ] && echo "    ...menunggu CI membangun (±$((i / 2)) menit berlalu)"
  done
fi
[ $MATCH -eq 1 ] || { rm -rf "$DGH"; DIE "dist editor belum siap setelah ±30 menit — cek tab Actions di github.com/enesesjohan/fcam-rebuilt; setelah hijau ulangi skrip ini"; }
rm -rf public/editor && mkdir -p public/editor
git -C "$DGH" show FETCH_HEAD:editor-dist.tar.gz > "$DGH/e.tgz"
tar -xzf "$DGH/e.tgz" -C public/editor
rm -rf "$DGH"
echo "   [OK] dist editor terpasang: $(find public/editor -type f | wc -l) berkas (openreel $SHA) — tak ikut ter-push (artefak build)"

echo "== 6. uji dist editor (r112-editor-dist — hanya lulus dengan dist terpasang) =="
npx vitest run tests/r112-editor-dist.test.ts > .r113-dist-uji.log 2>&1
UJI=$?
tail -5 .r113-dist-uji.log
[ $UJI -eq 0 ] || DIE "uji dist editor merah — lihat .r113-dist-uji.log"
echo "   [OK] uji dist hijau"

echo "== 7. build + deploy =="
npm run deploy || DIE "deploy gagal — cek koneksi ke dash.cloudflare.com lalu ulangi skrip ini (aman diulang)."
echo "   [OK] deploy selesai — versi 2.96 + SW v36, R112 kini AKTIF PENUH"

echo ""
echo "[SELESAI] R113 terpasang — bug CI editor-dist diperbaiki, R112 lengkap:"
echo "  - Build CI kini benar: tarball ke akar openreel; cabang editor-dist = tar.gz + sha + hitungan file"
echo "  - Pil navigasi bawah: tombol Editor -> /editor/ (halaman penuh; kembali lewat tombol balik)"
echo "  - Alat video kartu Detail + menu konteks video -> Buka Editor video"
echo "  - Semua editing DI PERANGKAT (WebCodecs/WebGPU) — media tak pernah diunggah (UU PDP anak)"
echo "  - Pembaruan openreel berikutnya: lihat scripts/editor/README.md (ganti editor-dist.sha + picu CI)"
echo "  - SW v36: setelah pasang, restart aplikasi di HP 1-2x bila tampilan belum berganti"
echo "PENTING: jangan jalankan ulang r112.sh LAMA di VPS (memuat workflow rusak);"
echo "         untuk mengulang instalasi cukup r113.sh ini (idempoten)."
echo "Sisa kerja manual: rm -f .r113-uji.log .r113-dist-uji.log  (opsional, hanya merapikan)"
