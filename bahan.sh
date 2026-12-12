
cat > /root/r90-bahan.sh <<'R90EOF'
#!/usr/bin/env bash
# r90-bahan.sh - KOLEKTOR BAHAN PATCH r90 (100% READ-ONLY)
# Sekolah-Lens / Ocami v2.86 (R89)
# Tidak menulis apa pun ke /opt/fcam-rebuilt. D1 hanya SELECT.
set -uo pipefail

APP="/opt/fcam-rebuilt"
OUT="/tmp/r90-bahan"
TARBALL="/tmp/r90-bahan.tar.gz"
DB="sekolah-lens-v2"

C_INFO=$'\033[1;36m'; C_OK=$'\033[1;32m'; C_ERR=$'\033[1;31m'; C_RST=$'\033[0m'
say() { printf '\n%s== r90-bahan | %s ==%s\n' "$C_INFO" "$*" "$C_RST"; }
ok()  { printf '%s[OK]%s %s\n' "$C_OK" "$C_RST" "$*"; }
err() { printf '%s[!!]%s %s\n' "$C_ERR" "$C_RST" "$*"; }

fmap() {
  local f="$1"
  echo; echo "===== FUNCTION MAP: $f ====="
  if [ -f "$f" ]; then
    echo "($(wc -l < "$f") baris)"
    grep -nE "^(export )?(default )?(async )?function [A-Za-z_]+|^(export )?(const|let) [A-Za-z_]+ *= *(async *)?\(|(router|app)\.(get|post|put|patch|delete)\(" "$f" | head -150
  else
    echo "(file tidak ditemukan)"
  fi
}

say "0) Pra-cek"
[ -d "$APP" ] || { err "$APP tidak ditemukan - jalankan di server esyer"; exit 1; }
cd "$APP" || exit 1
if command -v wrangler >/dev/null 2>&1; then WR="wrangler"
elif [ -x node_modules/.bin/wrangler ]; then WR="./node_modules/.bin/wrangler"
else WR="npx wrangler"; fi
ok "kode    : $APP"
ok "wrangler: $WR ($($WR --version 2>/dev/null | head -1))"
rm -rf "$OUT"; mkdir -p "$OUT"

say "A) Bukti XLSX"
{
  echo "### A1. grep xlsx/sheetjs di src/"
  grep -rniE "xlsx|sheetjs|aoa_to_sheet|json_to_sheet|book_new|sheet_add_aoa" src/ 2>/dev/null | head -100
  echo; echo "### A2. dependency excel di package.json"
  grep -nE '"(xlsx|exceljs|sheetjs|write-excel-file)"' package.json 2>/dev/null || echo "(tidak ada)"
  echo; echo "### A3. file bernama *export*/*xlsx*/*report*/*excel*"
  find src -type f \( -iname "*export*" -o -iname "*xlsx*" -o -iname "*report*" -o -iname "*excel*" \) 2>/dev/null | sort
  echo; echo "### A4. kata excel di UI (mungkin cuma label)"
  grep -rni "excel" src/ 2>/dev/null | head -40 || echo "(tidak ada)"
} > "$OUT/A-xlsx.txt" 2>&1
ok "A -> A-xlsx.txt"

say "B) Daftar migrasi + 2 terakhir"
{
  echo "### B1. daftar (urut nama)"
  ls -1 migrations/ 2>/dev/null | sort
  echo; echo "### B2. total file migrasi"
  ls -1 migrations/ 2>/dev/null | wc -l
  echo; echo "### B3. isi 2 migrasi terakhir"
  for f in $(ls -1 migrations/*.sql 2>/dev/null | sort | tail -2); do
    echo "----- $f -----"; cat "$f"; echo
  done
} > "$OUT/B-migrasi.txt" 2>&1
ok "B -> B-migrasi.txt"

say "C) Skema PRODUKSI D1 (SELECT saja)"
{
  echo "### C1. semua trigger produksi"
  timeout 120 $WR d1 execute "$DB" --remote --json \
    --command "SELECT name, tbl_name, sql FROM sqlite_master WHERE type='trigger' ORDER BY name" 2>&1
  echo; echo "### C2. definisi tabel photos + index/trigger-nya"
  timeout 120 $WR d1 execute "$DB" --remote --json \
    --command "SELECT type, name, sql FROM sqlite_master WHERE tbl_name='photos' ORDER BY type, name" 2>&1
  echo; echo "### C3. jumlah foto per account (top 10)"
  timeout 120 $WR d1 execute "$DB" --remote --json \
    --command "SELECT account_id, COUNT(*) AS n FROM photos GROUP BY account_id ORDER BY n DESC LIMIT 10" 2>&1
} > "$OUT/C-d1-produksi.txt" 2>&1
grep -q '"results"' "$OUT/C-d1-produksi.txt" && ok "C -> C-d1-produksi.txt" || err "C gagal (auth?) - lanjut tanpa C"

say "D) Peta data.ts + admin.ts + util.ts + potongan kunci"
DATA_TS=$(find src -name "data.ts"  | head -1)
ADMIN_TS=$(find src -name "admin.ts" | head -1)
UTIL_TS=$(find src -name "util.ts"  | head -1)
{
  fmap "$DATA_TS"; fmap "$ADMIN_TS"; fmap "$UTIL_TS"
  echo; echo "### data.ts baris 180-240 (Range stream ~L203)"
  [ -f "$DATA_TS" ] && sed -n '180,240p' "$DATA_TS"
  echo; echo "### admin.ts baris 330-450 (login events ~L364,L422)"
  [ -f "$ADMIN_TS" ] && sed -n '330,450p' "$ADMIN_TS"
  echo; echo "### util.ts baris 30-90 (audit_events ~L59)"
  [ -f "$UTIL_TS" ] && sed -n '30,90p' "$UTIL_TS"
  echo; echo "### semua referensi login_log / audit_events"
  grep -rn "login_log\|audit_events" src/ 2>/dev/null | head -40
} > "$OUT/D-api-map.txt" 2>&1
ok "D -> D-api-map.txt"

say "E) index.ts (entry) + scheduled handler"
INDEX_TS=$(find src -maxdepth 2 -name "index.ts" | head -1)
{
  fmap "$INDEX_TS"
  echo; echo "### index.ts baris 40-140 (scheduled ~L86)"
  [ -f "$INDEX_TS" ] && sed -n '40,140p' "$INDEX_TS"
} > "$OUT/E-index.txt" 2>&1
ok "E -> E-index.txt"

say "F) main.ts + photos.ts + seluruh SQL tabel photos"
MAIN_TS=$(find src -name "main.ts"    | head -1)
PHOTO_TS=$(find src -name "photos.ts" | head -1)
{
  fmap "$MAIN_TS"; fmap "$PHOTO_TS"
  echo; echo "### SQL yang menyentuh tabel photos (seluruh src/)"
  grep -rnE "(INSERT (OR REPLACE |OR IGNORE )?INTO|UPDATE|DELETE FROM|FROM)[[:space:]]+photos" src/ 2>/dev/null | head -120
  echo; echo "### bukti soft-delete (harusnya kosong)"
  grep -rniE "archived|soft.?delete|deleted_at|is_deleted" src/ 2>/dev/null | head -20
  echo "(selesai cek soft-delete)"
} > "$OUT/F-photos-sql.txt" 2>&1
ok "F -> F-photos-sql.txt"

say "G) zip.ts isi lengkap"
ZIP_TS=$(find src -name "zip.ts" | head -1)
{
  if [ -f "$ZIP_TS" ]; then
    L=$(wc -l < "$ZIP_TS")
    echo "### $ZIP_TS ($L baris)"
    if [ "$L" -le 260 ]; then cat "$ZIP_TS"
    else head -260 "$ZIP_TS"; echo "...(dipotong, total $L baris)"; fi
  else echo "(zip.ts tidak ditemukan)"; fi
} > "$OUT/G-zip.txt" 2>&1
ok "G -> G-zip.txt"

say "H) settings.ts / sw.js / package.json"
SETTINGS_TS=$(find src -name "settings.ts" | head -1)
SW_JS=$(find . -maxdepth 3 -name "sw.js" -not -path "*/node_modules/*" -not -path "*/dist/*" -not -path "*/build/*" | head -1)
{
  echo "### APP_VERSION di settings.ts"
  grep -n -B2 -A2 "APP_VERSION" "$SETTINGS_TS" 2>/dev/null
  echo; echo "### sw.js ($SW_JS) - versi & nama cache"
  [ -f "$SW_JS" ] && grep -nE "VERSION|CACHE" "$SW_JS" | head -20
  echo; echo "### package.json"
  cat package.json 2>/dev/null
} > "$OUT/H-versi.txt" 2>&1
ok "H -> H-versi.txt"

say "I) Peta direktori"
{
  echo "### root"; ls -la "$APP" | head -40; echo
  for d in src src/lib src/api src/server src/screens src/components src/pages tests public migrations; do
    if [ -d "$d" ]; then echo "### $d/"; ls -la "$d" | head -60; echo; fi
  done
  echo "### total file di src/"; find src -type f | wc -l
} > "$OUT/I-directories.txt" 2>&1
ok "I -> I-directories.txt"

say "J) GalleryScreen - area aksi"
{
  for f in $(find src -iname "*gallery*" -type f | head -3); do
    fmap "$f"
    echo; echo "### baris delete/hapus/arsip/confirm di $f"
    grep -niE "delete|hapus|arsip|archive|trash|sampah|confirm" "$f" | head -60
    echo
  done
} > "$OUT/J-gallery.txt" 2>&1
ok "J -> J-gallery.txt"

say "K) wrangler.jsonc + konvensi r*-blok.sh"
{
  echo "### wrangler.jsonc / wrangler.toml (isi penuh)"
  cat wrangler.jsonc 2>/dev/null || cat wrangler.toml 2>/dev/null || echo "(tidak ada)"
  echo; echo "### .dev.vars - NAMA variabel saja (isi TIDAK dicetak)"
  [ -f .dev.vars ] && grep -oE '^[A-Za-z_]+=' .dev.vars | sed 's/=$//' || echo "(tidak ada)"
  echo; echo "### script patch/blok yang ada"
  ls -1 r[0-9]*.mjs r[0-9]*.sh 2>/dev/null | sort
  echo; echo "### isi r*-blok.sh TERAKHIR (konvensi deploy)"
  LASTBLOK=$(ls -1 r[0-9]*-blok.sh 2>/dev/null | sort | tail -1)
  if [ -n "${LASTBLOK:-}" ] && [ -f "$LASTBLOK" ]; then
    echo "----- $LASTBLOK -----"; cat "$LASTBLOK"
  else
    echo "(tidak ada di $APP - cek /root)"
    for b in /root/r[0-9]*-blok.sh; do [ -f "$b" ] && { echo "----- $b -----"; cat "$b"; }; done
  fi
} > "$OUT/K-config.txt" 2>&1
ok "K -> K-config.txt"

say "Packing"
cd /tmp
tar -czf "$TARBALL" r90-bahan
chmod 600 "$TARBALL" 2>/dev/null || true
SHA=$(sha256sum "$TARBALL" | cut -d' ' -f1)
ok "tarball: $TARBALL ($(du -h "$TARBALL" | cut -f1))"

say "Ringkasan isi paket"
for f in "$OUT"/*.txt; do printf '  %-24s %6s baris\n' "$(basename "$f")" "$(wc -l < "$f")"; done

say "Upload ke put.icu (7 hari)"
LINK=""
resp=$(curl -sS --max-time 150 -H "Linx-Expiry: 604800" -H "Linx-Randomize: true" \
       -F "file=@${TARBALL};filename=r90-bahan.tar.gz" https://put.icu/upload/ 2>&1) || true
LINK=$(printf '%s' "$resp" | grep -oE 'https://[A-Za-z0-9./_-]+' | head -1)
if [ -z "$LINK" ]; then
  resp=$(curl -sS --max-time 150 -H "Linx-Expiry: 604800" -H "Linx-Randomize: true" \
         --data-binary @"$TARBALL" https://put.icu/upload/ 2>&1) || true
  LINK=$(printf '%s' "$resp" | grep -oE 'https://[A-Za-z0-9./_-]+' | head -1)
fi

if [ -n "$LINK" ]; then
  ok "UPLOAD BERHASIL"
  echo
  echo "================= KIRIM INI KE SAYA ================="
  echo "  LINK   : $LINK"
  echo "  SHA256 : $SHA"
  echo "====================================================="
else
  err "Upload otomatis gagal"
  echo "  Tarbol manual : $TARBALL"
  echo "  Upload manual di https://put.icu (drag & drop) lalu kirim link-nya."
fi
R90EOF
bash /root/r90-bahan.sh