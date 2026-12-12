#!/usr/bin/env bash
# ============================================================================
# R20 — SUARA & AUDIO — BLOK 6 KLIEN (CSS + build + deploy + uji asap)
# ============================================================================
# Pra-syarat (sudah terpenuhi di VPS):
#   - BLOK 4 (c.sh) + BLOK 5a (d.sh) + BLOK 5b (e.sh) SUKSES
#     -> 10 berkas klien R20 terpasang terverifikasi hash
#   - Migrasi D1 0008 + patcher worker v2 OK (sisi server R20 selesai)
# Isi     : [1-3] gerbang jujur; [4] tambah blok CSS "R20: Suara & audio"
#           ke src/styles/app.css (idempoten, cadangan .r20klien keep-first,
#           verifikasi byte: ukuran + hash blok + hash dasar tak berubah);
#           [5] npm run build (gagal -> rollback CSS, berhenti jujur);
#           [6] deploy (npm run deploy / npx wrangler deploy);
#           [7] uji asap 3 titik; [8] verifikasi akhir + verdict.
# Opsi env : R20_BASE=https://... (URL uji asap; default dari proyek)
#           R20_SKIP_DEPLOY=1  (lewati deploy + uji asap)
#           R20_SKIP_ASAP=1    (lewati hanya uji asap)
# Cara pakai : cd /opt/fcam-rebuilt && bash f.sh
# Sifat      : idempoten — boleh dijalankan ulang (blok CSS yang sudah ada
#              dilewati; build+deploy tetap dijalankan).
# Laporan    : scripts/r20/r20-blok6-report.txt — kirim isinya ke saya.
# ============================================================================
set -uo pipefail

TS="$(date -u +%Y-%m-%dT%H:%M:%SZ)"
REPORT="scripts/r20/r20-blok6-report.txt"
BUILDLOG="scripts/r20/r20-blok6-build.log"
DEPLOYLOG="scripts/r20/r20-blok6-deploy.log"

mkdir -p scripts/r20 2>/dev/null
: > "$REPORT" 2>/dev/null || { echo "BERHENTI: tidak bisa menulis $REPORT"; exit 1; }

LOG() { printf '%s\n' "$*" | tee -a "$REPORT"; }
DIE() {
  LOG ""
  LOG "BERHENTI: $*"
  LOG ""
  LOG "VERDICT: GAGAL — kirim isi laporan ini ($REPORT) ke saya."
  exit 1
}
taillog() { # $1=berkas $2=jumlah-baris
  LOG "  --- ekor $1 ---"
  tail -n "$2" "$1" 2>/dev/null | sed 's/^/  /' | tee -a "$REPORT"
}

LOG "========================================================================"
LOG "R20 - SUARA & AUDIO - BLOK 6 KLIEN ($TS)"
LOG "Akar proyek : $(pwd)"
LOG "========================================================================"

# ---- Hash R20 BLOK 4 + 5a + 5b (gerbang 1 & verifikasi akhir) ----------------
H20_FILENAME="70e2a41b1c4c3334a4d762c22b6f0371988646d1cd693a0959fea5358aec462e"
H20_TYPES="16c810eed0ab78384b0e6f34b2671ff5a08707bb2d4b416162081c3cff30f5f3"
H20_SETTINGS="956cf641b206c86ccc863ebb26b70fde3d1815ea77913b38c24a88b701542111"
H20_API="8bc69dad9955ac75a1d2e46c78bea3c15635313874815bbcdd9defe078f2040a"
H20_ALBUMS="7ed1dec7932a84de8d51ce5941fa94ac51302a25ab1f4aaf9643b0a6b34f81d8"
H20_AUDIOSTUDIO="3cb262dcdf7ccab5c6c22e39f6eecc20a48d4d62b8412a85013f68b0709985f4"
H20_RECORDER="32846a8cc2790a3eee0fb06b6c0b34a32f4ed6a40dd319fbf9266766e2323ea9"
H20_PHOTOS="68a7e3f3fed3a7a05f69c2683ea34c36418880c8119423a1681aad5b4ecd87e3"
H20_REVIEW="052a61c14c4e8d3444add6e90d6ac42bc43285c2167c0f89cc716e8ef0bfae08"
H20_GALLERY="e2d37e89af97eccdfaab510f6461962aa84982157bfac74a793c17e50d7e7ad0"
# ---- Konstanta blok CSS R20 -------------------------------------------------
CSSFILE="src/styles/app.css"
CSS_MARKER="R20: Suara & audio"
CSS_BYTES=1456
CSS_HASH="3902a5336d528eab7642281c8ddc3e3659e9e78ea3cbd4f332255548e6f06e7b"

# ---------------------------------------------------------------- [0] layout
LOG ""
LOG "[0] Tata letak proyek..."
{ [ -f wrangler.jsonc ] || [ -f wrangler.toml ]; } || DIE "wrangler.jsonc/toml tidak ada di $(pwd) — jalankan dari akar proyek (cd /opt/fcam-rebuilt)"
[ -d src ]    || DIE "direktori src/ tidak ditemukan di $(pwd)"
[ -d shared ] || DIE "direktori shared/ tidak ditemukan di $(pwd)"
[ -d worker ] || DIE "direktori worker/ tidak ditemukan di $(pwd)"
LOG "  tata letak OK (src/ shared/ worker/ ada)"

# ------------------------------------ [1] gerbang: BLOK 4 + 5a + 5b = 10 R20
LOG ""
LOG "[1] Gerbang 1 — BLOK 4+5a+5b terpasang (10 berkas klien harus persis R20):"
G1=OK
cek_r20() {
  local h="-"; [ -f "$1" ] && h="$(sha256sum "$1" 2>/dev/null | cut -d' ' -f1)"
  if [ "$h" = "$2" ]; then
    LOG "  R20-OK   $1"
  else
    G1=GAGAL
    LOG "  BEDA     $1 ($h) — jalankan ulang blok sebelumnya (c.sh / d.sh / e.sh)"
  fi
}
cek_r20 shared/filename.ts               "$H20_FILENAME"
cek_r20 src/lib/types.ts                 "$H20_TYPES"
cek_r20 src/lib/settings.ts              "$H20_SETTINGS"
cek_r20 src/lib/api.ts                   "$H20_API"
cek_r20 src/lib/albums.ts                "$H20_ALBUMS"
cek_r20 src/lib/audiostudio.ts           "$H20_AUDIOSTUDIO"
cek_r20 src/components/AudioRecorder.tsx "$H20_RECORDER"
cek_r20 src/lib/photos.ts                "$H20_PHOTOS"
cek_r20 src/screens/ReviewScreen.tsx     "$H20_REVIEW"
cek_r20 src/screens/GalleryScreen.tsx    "$H20_GALLERY"

# ------------------------------------------------ [2] gerbang: prasyarat build
LOG ""
LOG "[2] Gerbang 2 — prasyarat CSS + build:"
G2=OK
if [ -f "$CSSFILE" ]; then
  LOG "  ok      $CSSFILE ($(wc -c < "$CSSFILE") byte)"
else
  G2=GAGAL
  LOG "  HILANG  $CSSFILE — tidak bisa menambah blok tanpa berkas dasar"
fi
if [ -f package.json ]; then
  if grep -q '"build"' package.json 2>/dev/null; then
    LOG "  ok      package.json : script \"build\" ADA"
  else
    G2=GAGAL
    LOG "  HILANG  package.json : script \"build\" TIDAK ADA — build tidak bisa dijalankan"
  fi
  if grep -q '"deploy"' package.json 2>/dev/null; then
    DEPLOY_MODE="npm run deploy"
    LOG "  ok      package.json : script \"deploy\" ADA -> deploy memakai: npm run deploy"
  else
    DEPLOY_MODE="npx wrangler deploy"
    LOG "  info    package.json : script \"deploy\" TIDAK ADA -> deploy memakai: npx wrangler deploy"
  fi
else
  G2=GAGAL
  LOG "  HILANG  package.json tidak ditemukan"
fi
if command -v npm >/dev/null 2>&1; then
  LOG "  ok      npm siap ($(npm --version 2>/dev/null || echo '?'))  |  node: $(node --version 2>/dev/null || echo '-')"
else
  G2=GAGAL
  LOG "  HILANG  npm tidak ditemukan di PATH"
fi

# ------------------------------------------- [3] status blok R20 di app.css
LOG ""
LOG "[3] Status blok CSS R20 di $CSSFILE (idempoten):"
if grep -q "$CSS_MARKER" "$CSSFILE" 2>/dev/null; then
  CSS_ST=SUDAH
  LOG "  SUDAH         memuat \"$CSS_MARKER\" — penambahan akan dilewati"
else
  CSS_ST=AKAN
  LOG "  AKAN-DITAMBAH belum memuat \"$CSS_MARKER\" — blok $CSS_BYTES byte akan ditambahkan"
fi

LOG ""
if [ "$G1" != OK ] || [ "$G2" != OK ]; then
  LOG "VONIS GERBANG: G1=$G1  G2=$G2"
  DIE "gerbang belum lolos — lihat rincian di atas."
fi
LOG "Semua gerbang lolos (G1=$G1 G2=$G2). Lanjut..."

# --------------------------------------------------- [4] tambah blok CSS R20
LOG ""
LOG "[4] Penambahan blok CSS (cadangan .r20klien dipertahankan yang pertama):"
N_TAMBAH=0; N_LEWAT=0; APPENDED=0
if [ "$CSS_ST" = "SUDAH" ]; then
  N_LEWAT=1
  LOG "- $CSSFILE : SUDAH ber-blok R20 — dilewati"
else
  LOG "- $CSSFILE : menambahkan blok R20..."
  if [ -f "$CSSFILE.r20klien" ]; then
    LOG "  cadangan lama dipertahankan : $CSSFILE.r20klien"
  else
    cp "$CSSFILE" "$CSSFILE.r20klien" || DIE "gagal membuat cadangan $CSSFILE.r20klien"
    LOG "  cadangan : $CSSFILE.r20klien"
  fi
  S0="$(wc -c < "$CSSFILE" | tr -d '[:space:]')"
  H0="$(sha256sum "$CSSFILE" | cut -d' ' -f1)"
  CSSTMP="$CSSFILE.r20tmp"
  cat "$CSSFILE" > "$CSSTMP" || DIE "gagal menyiapkan berkas sementara $CSSTMP"
  cat >> "$CSSTMP" << 'R20B6_CSS'

/* ===== R20: Suara & audio ===== */
/* (Blok idempoten — hanya ditambahkan sekali oleh blok kirim-an R20.) */

/* Kartu audio di kisi galeri (tanpa thumbnail — permukaan kalem + tanda nada) */
.cell.audcell { background: linear-gradient(160deg, var(--surface-2), var(--surface)); }
.audmark { position: absolute; left: 50%; top: 50%; transform: translate(-50%, -50%); font-size: 26px; line-height: 1; color: var(--text-2); pointer-events: none; opacity: .92; }

/* Pemutar audio di modal Detail */
.daud { width: 100%; margin: 6px 0 2px; }

/* Pemutar audio di layar Beri nama */
.rev-media audio { width: 100%; }

/* Modal perekam audio */
.arec { display: flex; flex-direction: column; align-items: center; gap: 12px; margin-top: 12px; }
.arec-time { display: flex; align-items: center; gap: 10px; font-size: 34px; font-weight: 700; font-variant-numeric: tabular-nums; letter-spacing: .04em; }
.arec-dot { width: 12px; height: 12px; border-radius: 50%; background: #e5484d; animation: arecblink 1.1s infinite; }
@keyframes arecblink { 50% { opacity: .25; } }
.arec-btn { width: 78px; height: 78px; border-radius: 50%; border: 0; background: var(--accent); color: var(--on-accent); display: inline-flex; align-items: center; justify-content: center; cursor: pointer; transition: transform .08s; }
.arec-btn:active { transform: scale(.94); }
.arec-btn.stop { width: 64px; height: 64px; background: #e5484d; color: #fff; }
.arec-prev { width: 100%; }
R20B6_CSS
  S1="$(wc -c < "$CSSTMP" 2>/dev/null | tr -d '[:space:]')"
  HT="$(tail -c "$CSS_BYTES" "$CSSTMP" 2>/dev/null | sha256sum | cut -d' ' -f1)"
  HD="$(head -c "$S0" "$CSSTMP" 2>/dev/null | sha256sum | cut -d' ' -f1)"
  if [ "$((S1 - S0))" -ne "$CSS_BYTES" ] || [ "$HT" != "$CSS_HASH" ] || [ "$HD" != "$H0" ]; then
    rm -f "$CSSTMP"
    LOG "  GAGAL: verifikasi byte tidak cocok (ukuran +$((S1 - S0)), blok=$HT, dasar=$HD) — berkas asli TIDAK tersentuh"
    DIE "penambahan blok CSS gagal diverifikasi (paste terpotong?)"
  fi
  mv "$CSSTMP" "$CSSFILE" || DIE "gagal memasang $CSSFILE dari berkas sementara"
  LOG "  verifikasi byte : OK (ukuran +$CSS_BYTES byte, hash blok & dasar cocok)"
  N_TAMBAH=1; APPENDED=1
fi

# ------------------------------------------------------------------ [5] build
LOG ""
LOG "[5] Build klien (npm run build)..."
run_timed() { # $@ = perintah
  if command -v timeout >/dev/null 2>&1; then timeout 900 "$@"; else "$@"; fi
}
if run_timed npm run build > "$BUILDLOG" 2>&1; then
  LOG "  build OK (log lengkap: $BUILDLOG)"
  taillog "$BUILDLOG" 6
else
  LOG "  build GAGAL (ekor log; lengkap di $BUILDLOG):"
  taillog "$BUILDLOG" 40
  if [ "$APPENDED" = "1" ]; then
    cp "$CSSFILE.r20klien" "$CSSFILE"
    LOG "  rollback : $CSSFILE dipulihkan dari cadangan (basis, tanpa blok R20)"
    DIE "npm run build gagal — blok CSS R20 sudah di-rollback; kirim laporan ini."
  else
    LOG "  catatan : $CSSFILE sudah ber-blok R20 sebelum eksekusi ini — TIDAK di-rollback (cadangan .r20klien tetap tersedia)"
    DIE "npm run build gagal — kirim laporan ini."
  fi
fi

# ----------------------------------------------------------------- [6] deploy
LOG ""
if [ "${R20_SKIP_DEPLOY:-0}" = "1" ]; then
  LOG "[6] Deploy dilewati (R20_SKIP_DEPLOY=1)."
else
  LOG "[6] Deploy ($DEPLOY_MODE)..."
  if run_timed $DEPLOY_MODE > "$DEPLOYLOG" 2>&1; then
    LOG "  deploy OK (log lengkap: $DEPLOYLOG)"
    taillog "$DEPLOYLOG" 8
  else
    LOG "  deploy GAGAL (ekor log; lengkap di $DEPLOYLOG):"
    taillog "$DEPLOYLOG" 40
    LOG "  catatan : blok CSS R20 tetap terpasang dan build sudah OK —"
    LOG "            setelah masalah deploy beres, jalankan ulang f.sh (idempoten)."
    DIE "deploy gagal — kirim laporan ini."
  fi
fi

# -------------------------------------------------------------- [7] uji asap
LOG ""
ASAP=LEWAT
if [ "${R20_SKIP_ASAP:-0}" = "1" ]; then
  LOG "[7] Uji asap dilewati (R20_SKIP_ASAP=1)."
elif [ "${R20_SKIP_DEPLOY:-0}" = "1" ]; then
  LOG "[7] Uji asap dilewati (deploy juga dilewati)."
elif ! command -v curl >/dev/null 2>&1; then
  LOG "[7] Uji asap: curl tidak ditemukan — dilewati; buka aplikasi di browser untuk cek manual."
else
  LOG "[7] Uji asap:"
  BASE="${R20_BASE:-https://focas.alfurqon.or.id}"
  LOG "  URL : $BASE${R20_BASE:+ (dari R20_BASE)}"
  ASAP=OK
  k1="$(curl -s -o /dev/null -w '%{http_code}' --max-time 30 "$BASE/" 2>/dev/null)"
  if [ "$k1" = "200" ]; then
    LOG "  OK   aplikasi utama hidup -> $k1"
  else
    ASAP=GAGAL; LOG "  GAGAL aplikasi utama hidup -> ${k1:-tanpa-jawaban} (harap 200)"
  fi
  out2="$(curl -s -w '\n%{http_code}' --max-time 30 "$BASE/api/share/ping" 2>/dev/null)"
  k2="$(printf '%s\n' "$out2" | tail -n 1)"
  b2="$(printf '%s\n' "$out2" | sed '$d')"
  if [ "$k2" = "200" ] && printf '%s' "$b2" | grep -qi 'r17'; then
    LOG "  OK   share ping R17 tetap 200 (r17) -> $k2"
  else
    ASAP=GAGAL; LOG "  GAGAL share ping R17 -> ${k2:-tanpa-jawaban} (harap 200 + r17)"
  fi
  k3="$(curl -s -o /dev/null -w '%{http_code}' --max-time 30 -X POST -H 'content-type: application/json' -d '{}' "$BASE/api/uploads/reserve" 2>/dev/null)"
  if [ "$k3" = "401" ]; then
    LOG "  OK   endpoint unggah menjawab (tanpa login -> 401) -> $k3"
  else
    ASAP=GAGAL; LOG "  GAGAL endpoint unggah -> ${k3:-tanpa-jawaban} (harap 401)"
  fi
  if [ "$ASAP" = "GAGAL" ]; then
    LOG "  catatan : URL bisa diganti bila salah -> R20_BASE=https://... bash f.sh"
  fi
fi

# ---------------------------------------------------- [8] verifikasi akhir
LOG ""
LOG "[8] Verifikasi akhir (R20 klien lengkap):"
V8=OK
cek_akhir() {
  local h="-"; [ -f "$1" ] && h="$(sha256sum "$1" 2>/dev/null | cut -d' ' -f1)"
  if [ "$h" = "$2" ]; then LOG "  OK   $1"; else V8=GAGAL; LOG "  BEDA  $1 ($h)"; fi
}
cek_akhir shared/filename.ts               "$H20_FILENAME"
cek_akhir src/lib/types.ts                 "$H20_TYPES"
cek_akhir src/lib/settings.ts              "$H20_SETTINGS"
cek_akhir src/lib/api.ts                   "$H20_API"
cek_akhir src/lib/albums.ts                "$H20_ALBUMS"
cek_akhir src/lib/audiostudio.ts           "$H20_AUDIOSTUDIO"
cek_akhir src/components/AudioRecorder.tsx "$H20_RECORDER"
cek_akhir src/lib/photos.ts                "$H20_PHOTOS"
cek_akhir src/screens/ReviewScreen.tsx     "$H20_REVIEW"
cek_akhir src/screens/GalleryScreen.tsx    "$H20_GALLERY"
if grep -q "$CSS_MARKER" "$CSSFILE" 2>/dev/null && \
   [ "$(tail -c "$CSS_BYTES" "$CSSFILE" 2>/dev/null | sha256sum | cut -d' ' -f1)" = "$CSS_HASH" ]; then
  LOG "  OK   $CSSFILE (blok R20 $CSS_BYTES byte di akhir, hash cocok)"
else
  V8=GAGAL
  LOG "  BEDA  $CSSFILE (blok R20 tidak terverifikasi)"
fi
[ "$V8" = OK ] || DIE "verifikasi akhir gagal — kirim laporan ini."

# ------------------------------------------------------------------- verdict
LOG ""
LOG "========================================================================"
if [ "${R20_SKIP_DEPLOY:-0}" = "1" ]; then
  LOG "VERDICT: SUKSES — blok CSS: $N_TAMBAH ditambah, $N_LEWAT dilewati; build OK; deploy DILEWATI (R20_SKIP_DEPLOY=1)."
elif [ "$ASAP" = "GAGAL" ]; then
  LOG "VERDICT: SUKSES (DENGAN CATATAN) — deploy OK, tetapi ada uji asap yang gagal (lihat [7]); blok CSS: $N_TAMBAH ditambah, $N_LEWAT dilewati."
else
  LOG "VERDICT: SUKSES — R20 KLIEN + SERVER LENGKAP (blok CSS: $N_TAMBAH ditambah, $N_LEWAT dilewati; build OK; deploy OK; uji asap: $ASAP)."
fi
LOG ""
LOG "R20 (SUARA & AUDIO) TUNTAS: 10 berkas klien + blok CSS + migrasi D1 + worker."
LOG ""
LOG "LANGKAH BERIKUTNYA:"
LOG "  1) Kirim isi laporan ini : cat $REPORT"
LOG "  2) Uji manual di browser (fitur suara R20):"
LOG "     - ikon mic di bilah galeri -> modal perekam audio (timer + tombol)"
LOG "     - rekam -> beri nama -> kartu audio + tanda nada muncul di kisi"
LOG "     - buka kartu audio -> Detail: pemutar audio + tombol unduh offline"
LOG "     - Impor di galeri menerima berkas audio (wav/mp3/m4a/webm/ogg)"
LOG "     - label jenis berkas \"Audio\" pada bilah info"
LOG "  3) Setelah semua OK -> diskusi fitur berikutnya (R21)."
LOG "========================================================================"
exit 0
