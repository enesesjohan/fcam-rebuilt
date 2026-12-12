#!/usr/bin/env bash
# ============================================================================
# r99-intel — KUMPULKAN PETA KODE UNTUK 7 ISU UI/UX (r99)
#   isu1+2: badge unggahan (Di Cloud / Checklist / Gagal / Antre) → icon saja
#   isu3  : Share-to-Ocami (bukti: belum ada / ada)
#   isu4  : pertukaran workspace (langkah terlalu banyak)
#   isu5  : modul AI yang dihapus dari UI (OCR, pencarian pintar, kembar,
#           label pintar) — sisakan Potong latar & Bersihkan suara
#   isu6  : banner "Pembaharuan tersedia" salah muncul
#   isu7  : zoom kamera tiba-tiba di beberapa HP & tak pulih
#   Output: teks polos, tiap potongan dipangkas < 23.000 byte (anti-terpotong)
# ============================================================================
set -u
REPO=/opt/fcam-rebuilt
cd "$REPO" || { echo "[GAGAL] repo tak ada di $REPO"; exit 1; }
KEL=/root/r99-intel
rm -rf "$KEL"; mkdir -p "$KEL"

BENDA(){ # BENDA <nama>  (isi lewat stdin; dipangkas <23K)
  local F="$KEL/$1"
  cat > "$F"
  local SZ; SZ=$(wc -c < "$F")
  if [ "$SZ" -gt 23000 ]; then
    head -c 22500 "$F" | head -n -1 > "$F.tmp" && mv "$F.tmp" "$F"
    echo "" >> "$F"; echo "...[DIPANGKAS dari $SZ byte]" >> "$F"
  fi
}
JENDELA(){ # JENDELA <berkas> <regex-E> <sebelum> <sesudah> <maks-kecocokan>
  local F="$1" RE="$2" A="${3:-12}" B="${4:-22}" MK="${5:-8}" L AW AK
  [ -f "$F" ] || { echo "(berkas tak ada: $F)"; return 0; }
  for L in $(grep -nE "$RE" "$F" 2>/dev/null | cut -d: -f1 | head -n "$MK"); do
    AW=$((L-A)); [ "$AW" -lt 1 ] && AW=1
    AK=$((L+B))
    echo "  ---- $F baris $AW..$AK (puncak $L) ----"
    sed -n "${AW},${AK}p" "$F" | nl -ba -v "$AW" -w4 -s' '
  done
}

# ---------- POTONGAN 01 : peta & dasar ----------
BENDA 01_peta.txt <<'EOF01'
EOF01
{
  echo "== cwd: $(pwd)"
  echo "== versi aplikasi:"
  grep -n "APP_VERSION" src/lib/settings.ts 2>/dev/null | head -5
  grep -n "VERSION" public/sw.js 2>/dev/null | head -5
  echo "== md5 berkas kunci (penanda dasar 2.92 / 2.94):"
  md5sum src/lib/kbd.ts src/screens/GalleryScreen.tsx src/styles/app.css src/lib/settings.ts src/camera/useCamera.ts src/screens/CameraScreen.tsx 2>/dev/null
  echo "== peta berkas:"
  ls -la src src/lib src/screens src/components src/camera public 2>/dev/null
  echo "== jumlah baris berkas kunci:"
  wc -l src/screens/*.tsx src/components/*.tsx src/camera/*.ts src/lib/photos.ts src/lib/settings.ts src/lib/kbd.ts 2>/dev/null
} | BENDA 01_peta.txt

# ---------- POTONGAN 02 : badge unggahan (isu 1 & 2) ----------
{
  echo "== semua kecocokan teks status unggahan:"
  RES=$(grep -rn "Di Cloud\|Gagal\|Antre\|antre" src --include='*.tsx' --include='*.ts' 2>/dev/null | head -30)
  [ -n "$RES" ] && echo "$RES" || echo "(tak ada kecocokan literal)"
  echo ""
  echo "== jendela di tiap berkas yang cocok:"
  for F in $(grep -rlE "Di Cloud|Gagal|Antre" src --include='*.tsx' --include='*.ts' 2>/dev/null | head -6); do
    JENDELA "$F" "Di Cloud|Gagal|Antre|unggah|Unggah" 16 26 10
  done
} | BENDA 02_badge.txt

# ---------- POTONGAN 03 : ContextMenu + Bar (isu 1,2,3,5) ----------
{
  for F in src/components/ContextMenu.tsx src/components/Bar.tsx; do
    [ -f "$F" ] && { echo "== $F ($(wc -l < "$F") baris) =="; cat -n "$F"; echo ""; }
  done
  ls src/components 2>/dev/null
} | BENDA 03_menu.txt

# ---------- POTONGAN 04 : Share-to-Ocami (isu 3) — BUKTI ----------
{
  echo "== BUKTI share_target:"
  RES=$(grep -rn "share_target\|shareTarget\|Share Target\|Bagikan ke Ocami\|share-to" src public index.html 2>/dev/null | head -10)
  [ -n "$RES" ] && echo "$RES" || echo "TIDAK ADA — fitur memang belum dibuat"
  echo ""
  echo "== isi manifest:"
  ls public | head -20
  for M in public/manifest.webmanifest public/manifest.json; do
    [ -f "$M" ] && { echo "--- $M ($(wc -c < "$M") byte)"; cat "$M"; echo ""; }
  done
  echo "== pendaftaran service worker:"
  RES=$(grep -rn "serviceWorker" src index.html 2>/dev/null | head -10)
  [ -n "$RES" ] && echo "$RES"
  for F in $(grep -rl "serviceWorker.register" src index.html 2>/dev/null | head -3); do
    JENDELA "$F" "serviceWorker" 8 25 3
  done
  echo ""
  echo "== sw.js: kepala + semua pendengar acara:"
  echo "sw.js = $(wc -l < public/sw.js) baris"
  sed -n "1,30p" public/sw.js | nl -ba
  grep -n "addEventListener" public/sw.js
  for L in $(grep -n "addEventListener" public/sw.js | cut -d: -f1 | head -8); do
    AW=$((L-2)); [ "$AW" -lt 1 ] && AW=1
    AK=$((L+45))
    sed -n "${AW},${AK}p" public/sw.js | nl -ba -v "$AW"
  done
  echo ""
  echo "== photos.ts: pintu masuk berkas (importMediaFile / saveDraft):"
  grep -n "importMediaFile\|saveDraft\|export" src/lib/photos.ts | head -25
  JENDELA src/lib/photos.ts "importMediaFile|saveDraft" 4 40 6
} | BENDA 04_sharetarget.txt

# ---------- POTONGAN 05 : workspace (isu 4) ----------
{
  echo "== kecocokan workspace:"
  grep -rni "workspace" src --include='*.ts' --include='*.tsx' 2>/dev/null | head -40
  echo ""
  echo "== jendela:"
  for F in $(grep -rli "workspace" src --include='*.ts' --include='*.tsx' 2>/dev/null | head -8); do
    JENDELA "$F" "[Ww]orkspace" 10 24 10
  done
} | BENDA 05_workspace.txt

# ---------- POTONGAN 06 : modul AI (isu 5) ----------
{
  echo "== kecocokan modul AI:"
  grep -rni "ocr\|baca teks\|pencarian pintar\|kembar\|label pintar\|potong latar\|bersihkan suara\|pintar\|latar\|denoise" src --include='*.ts' --include='*.tsx' 2>/dev/null | head -60
  echo ""
  echo "== jendela definisi & pemakaian:"
  for F in $(grep -rli "pintar\|ocr\|kembar\|latar\|denoise" src --include='*.ts' --include='*.tsx' 2>/dev/null | head -10); do
    JENDELA "$F" "[Pp]intar|OCR|ocr|kembar|latar|denoise|Suara|suara" 8 20 14
  done
} | BENDA 06_ai.txt

# ---------- POTONGAN 07 : banner pembaruan (isu 6) ----------
{
  echo "== kecocokan banner:"
  grep -rni "pembaharuan\|pembaruan\|tersedia\|mutakhir\|perbarui\|memuat ulang" src --include='*.ts' --include='*.tsx' 2>/dev/null | head -30
  echo ""
  echo "== jendela banner + siklus SW:"
  for F in $(grep -rli "tersedia\|pembaruan\|pembaharuan\|updatefound\|waiting" src --include='*.ts' --include='*.tsx' 2>/dev/null | head -6); do
    JENDELA "$F" "tersedia|pembaruan|pembaharuan|updatefound|waiting|controllerchange|reload" 10 26 10
  done
  echo ""
  echo "== sw.js: skipWaiting / activate / message:"
  JENDELA public/sw.js "skipWaiting|activate|message" 4 30 6
} | BENDA 07_update.txt

# ---------- POTONGAN 08 : zoom kamera (isu 7) ----------
{
  echo "== useCamera.ts — zoom:"
  grep -n -i "zoom" src/camera/useCamera.ts | head -20
  JENDELA src/camera/useCamera.ts "zoom|Zoom|constraint|Capabilities|focusMode" 8 24 12
  echo ""
  echo "== CameraScreen.tsx — zoom/pinch/tap:"
  grep -n -i "zoom\|pinch\|tap\|geser" src/screens/CameraScreen.tsx | head -30
  JENDELA src/screens/CameraScreen.tsx "[Zz]oom|pinch|Pinch|[Tt]ap|geser" 8 22 14
  echo ""
  echo "== app.css — transform/scale pratinjau:"
  grep -nE "transform|scale" src/styles/app.css | head -15
} | BENDA 08_zoom.txt

# ---------- POTONGAN 09 : settings.ts (versi + kunci) ----------
{
  echo "settings.ts = $(wc -l < src/lib/settings.ts) baris"
  echo "== semua ekspor:"
  grep -n "export" src/lib/settings.ts | head -40
  echo "== 260 baris pertama:"
  sed -n "1,260p" src/lib/settings.ts | nl -ba
} | BENDA 09_settings.txt

# ---------- POTONGAN 10 : GalleryScreen kepala + Cell + render daftar ----------
{
  echo "GalleryScreen.tsx = $(wc -l < src/screens/GalleryScreen.tsx) baris"
  echo "== 70 baris pertama (impor & state):"
  sed -n "1,70p" src/screens/GalleryScreen.tsx | nl -ba
  echo "== jendela Cell:"
  JENDELA src/screens/GalleryScreen.tsx "const Cell|function Cell" 4 90 3
  echo "== jendela render daftar (.map):"
  JENDELA src/screens/GalleryScreen.tsx "\.map\(" 8 30 4
} | BENDA 10_galeri.txt

# ---------- POTONGAN 11 : SettingsScreen inti ----------
{
  echo "SettingsScreen.tsx = $(wc -l < src/screens/SettingsScreen.tsx) baris"
  if [ "$(wc -l < src/screens/SettingsScreen.tsx)" -le 420 ]; then
    cat -n src/screens/SettingsScreen.tsx
  else
    sed -n "1,420p" src/screens/SettingsScreen.tsx | nl -ba
    echo "...[sisanya dipangkas]"
  fi
} | BENDA 11_pengaturan.txt

# ---------- POTONGAN 12 : siklus hidup kamera + index.html (isu 7 lanjutan) ----------
{
  echo "== CameraScreen — useEffect / pembersihan / visibilitas:"
  JENDELA src/screens/CameraScreen.tsx "useEffect|return \(\) =>|visibilitychange|unmount|bersih" 4 26 12
  echo ""
  echo "== useCamera.ts — hentikan/bersih:"
  JENDELA src/camera/useCamera.ts "hentikan|stop|cleanup|berhenti|bersih" 6 24 8
  echo ""
  echo "== index.html (60 baris pertama):"
  head -60 index.html | nl -ba
} | BENDA 12_lifecycle.txt

# ---------- LAPORAN ----------
OUT="$KEL/laporan.txt"
: > "$OUT"
for F in $(ls "$KEL" | grep -E '^[0-9]{2}_' | sort); do
  {
    echo "===== POTONGAN ${F%.txt} ($(wc -c < "$KEL/$F") byte) ====="
    cat "$KEL/$F"
    echo ""
  } >> "$OUT"
done
echo "===== R99-INTEL SELESAI — $(wc -c < "$OUT") byte total ====="
grep -n "^===== POTONGAN" "$OUT"
echo ""
echo "=== KIRIM ISI BERIKUT KE ASISTEN ==="
cat "$OUT"