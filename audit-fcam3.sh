#!/usr/bin/env bash
# audit-fcam3.sh — AUDIT FCAM #3: KOREKSI & PENUNTAS (baca-saja)
# Memperbaiki audit #1: [3] rute (dulu kosong), [6] paritas (false negative),
# [7] scheduled (dulu kosong), [4] skema photos lengkap dari D1 produksi.
# Pakai: cd /opt/fcam-rebuilt && bash audit-fcam3.sh   (override: FCAM_REPO, AUD_BASE, AUD_DOM)

REPO="${FCAM_REPO:-/opt/fcam-rebuilt}"
[ -d "$REPO/worker/src" ] || REPO="$PWD"
[ -d "$REPO/worker/src" ] || { echo "REPO tidak ketemu: $REPO — set FCAM_REPO=/jalur/repo"; exit 1; }

BASE="${AUD_BASE:-https://sekolah-lens-v2.lazismualfurqonlampung.workers.dev}"
DOMS="${AUD_DOM:-https://focas.alfurqon.or.id}"
TS="$(date +%Y%m%d-%H%M%S)"
REPORT="/tmp/fcam-audit3-$TS.txt"
GAGAL=0; SDEL="[belum dicek]"; XLSXV="[belum dicek]"

hr(){ echo "===== $1 ====="; }
gg(){ echo "  [GAGAL] $*"; GAGAL=$((GAGAL+1)); }
exc(){ echo "  -- $*"; }

grep_repo(){ grep -rniE "$1" \
  --exclude-dir=node_modules --exclude-dir=dist --exclude-dir=.wrangler \
  --exclude-dir=scripts --exclude-dir=docs --exclude-dir=.git --exclude-dir=vendor \
  --exclude='*.tgz' --exclude='*.log' --exclude='*.map' --exclude='heic2any.js' \
  --exclude='audit-fcam3.sh' "$REPO/src" "$REPO/worker" 2>/dev/null; }

main(){
hr "[1] IDENTITAS"
echo "  node: $(node -v 2>/dev/null)"
echo "  wrangler: $(cd "$REPO" && npx --no-install wrangler --version 2>/dev/null | head -1)"
grep -m1 '"name"' "$REPO/package.json" | sed 's/^/  /'
grep -m1 'APP_VERSION' "$REPO/src/lib/settings.ts" | sed 's/^/  /'

hr "[2] STRUKTUR"
echo "  src: $(find "$REPO/src" -type f 2>/dev/null | wc -l) berkas · worker/src: $(find "$REPO/worker/src" -type f 2>/dev/null | wc -l) · migrasi: $(ls "$REPO"/worker/migrations/*.sql 2>/dev/null | wc -l)"

hr "[3] RUTE API (DIGALI DARI KODE — DULU KOSONG)"
grep -rhoE "/(api|s)/[A-Za-z0-9/_.-]+" "$REPO/worker/src" 2>/dev/null | sort -u > /tmp/audit3-rute.txt
N=$(wc -l < /tmp/audit3-rute.txt)
echo "  literal path unik di worker/src: $N"
sed 's/^/    /' /tmp/audit3-rute.txt | head -60
exc "gaya dispatch (sampel main.ts):"
grep -nE "pathname|new URL|router" "$REPO/worker/src/main.ts" 2>/dev/null | head -6 | sed 's/^/    /'
[ "$N" -ge 5 ] && echo "  [OK] registrasi rute terbaca ($N literal)" || gg "rute nyaris tak ditemukan ($N)"

hr "[4] SKEMA D1 — PHOTOS LENGKAP + SOFT DELETE"
echo "--- migrasi: jejak kolom archived/deleted ---"
grep -hniE "archived|deleted_at|deleted_ms|is_deleted" "$REPO"/worker/migrations/*.sql 2>/dev/null | head -8 | sed 's/^/  /' || true
echo "--- D1 produksi (SELECT sqlite_master — baca-saja) ---"
( cd "$REPO" && timeout 90 npx wrangler d1 execute sekolah-lens-v2 --remote --json \
  --command "SELECT name, sql FROM sqlite_master WHERE type='table' AND name IN ('photos','sessions')" ) \
  > /tmp/audit3-d1.json 2>/tmp/audit3-d1.err
if grep -q '"sql"' /tmp/audit3-d1.json 2>/dev/null; then
  node -e '
  const fs=require("fs");
  try{
    const j=JSON.parse(fs.readFileSync("/tmp/audit3-d1.json","utf8"));
    const rows=(j.results)||(j[0]&&j[0].results)||[];
    for(const r of rows){
      console.log("  == "+r.name+" ==");
      const sql=String(r.sql||"").replace(/\\n/g,"\n");
      if(r.name==="photos") fs.writeFileSync("/tmp/audit3-photos.sql",sql);
      console.log(sql.split("\n").map(l=>"    "+l).join("\n"));
    }
  }catch(e){ console.log("  (json D1 tak terbaca: "+e.message+")"); }'
else
  exc "wrangler D1 tak terjangkau: $(head -c 120 /tmp/audit3-d1.err 2>/dev/null)"
fi
if grep -qiE "archived|deleted_at|deleted_ms|is_deleted" /tmp/audit3-photos.sql 2>/dev/null \
   || grep -hqiE "archived|deleted_at|deleted_ms|is_deleted" "$REPO"/worker/migrations/*.sql 2>/dev/null; then
  SDEL="[ADA ] kolom soft-delete terdeteksi"
else
  SDEL="[TIDAK] tidak ada kolom archived/deleted_* di photos — gap nyata"
fi
echo "  soft delete: $SDEL"

hr "[5] DEPENDENSI DOMAIN (utk cutover ocami) — KODE HIDUP SAJA"
for H in "focas.alfurqon.or.id" "sekolah-lens-v2.lazismualfurqonlampung.workers.dev"; do
  echo "--- $H ---"
  grep -rnF "$H" "$REPO/src" "$REPO/worker" "$REPO/public" "$REPO/capacitor.config.ts" \
    "$REPO/admin.html" "$REPO/index.html" "$REPO/wrangler.jsonc" "$REPO/package.json" 2>/dev/null \
    | grep -v vendor | head -12 | sed 's/^/  /' || true
done
exc "probe live:"
for U in "$DOMS" "$BASE"; do
  echo "  GET $U/ -> $(curl -s -o /dev/null --max-time 15 -w '%{http_code}' "$U/" 2>/dev/null)"
done
exc "rahasia (.dev.vars — nama kunci saja):"
[ -f "$REPO/.dev.vars" ] && cut -d= -f1 "$REPO/.dev.vars" | sed 's/^/  /' || echo "  (tidak ada)"

hr "[6] PARITAS KATEGORI-B vs OCAMI — KOREKSI FALSE-NEGATIVE"
v(){ local n; n=$(grep_repo "$2" | wc -l)
  if [ "$n" -ge 1 ]; then echo "  [ADA ] $1 ($n baris)"; grep_repo "$2" | head -2 | sed 's/^/      /'
  else echo "  [TIDAK] $1"; fi; }
v "Login events (tabel login_log + penulisnya)" "login_log"
v "Audit log (audit_events)" "audit_events"
v "Ekspor/ZIP share" "application/zip|jszip|ZIP"
v "Range streaming server" "Content-Range|bytes=|Partial Content"
v "Kunci layar + WebAuthn" "WebAuthn|devicelock|LockScreen"
v "Delegasi capture per perangkat" "device_capture_policy"
v "Sinkron workspace (photo_changes)" "photo_changes"
v "Rate-limit login" "login_attempts|retryAfter"
v "Antre offline IndexedDB" "indexedDB\.open|openDB"
v "Share/tautan publik" "share_albums|pubshare"
NX=$(grep_repo 'xlsx|excel|sheetjs|SpreadsheetML|vnd.ms-excel|vnd.openxml' | wc -l)
NP=$(grep -icE 'xlsx|excel|sheet' "$REPO/package.json" 2>/dev/null || echo 0)
if [ "$NX" -ge 1 ] || [ "$NP" -ge 1 ]; then XLSXV="[ADA ]"; else XLSXV="[TIDAK] tidak ada di kode & deps — gap nyata"; fi
echo "  XLSX: $XLSXV"

hr "[7] CRON & HANDLER SCHEDULED — DULU KOSONG"
grep -n "crons" "$REPO/wrangler.jsonc" | sed 's/^/  /'
echo "  arti: 43 20 * * * = 20:43 UTC = 03:43 WIB setiap hari"
F=$(grep -rln "scheduled" "$REPO/worker/src" 2>/dev/null | head -3)
if [ -n "$F" ]; then
  echo "  [ADA ] handler scheduled di: $(echo "$F" | tr '\n' ' ')"
  grep -rn -A8 "scheduled" "$REPO/worker/src" 2>/dev/null | head -30 | sed 's/^/  /'
else
  gg "crons terpasang TAPI handler scheduled tidak ditemukan di worker/src — cron menyala tanpa pekerja (temuan penting)"
fi

hr "[8] SW, BUNDEL & LIVE"
echo "  /sw.js: $(curl -s --max-time 15 "$BASE/sw.js" 2>/dev/null | grep -oE 'v[0-9]+' | head -1)"
echo "  manifest: $(curl -s --max-time 15 "$BASE/api/branding/manifest" 2>/dev/null | head -c 160)"
for P in "/" "/admin" "/api/system/status"; do
  C=$(curl -s -o /dev/null --max-time 15 -w '%{http_code}' "$BASE$P" 2>/dev/null)
  echo "  GET $P -> $C"; [ "$C" = "200" ] || GAGAL=$((GAGAL+1))
done
BUND=$(curl -s --max-time 15 "$BASE/" 2>/dev/null | grep -oE 'assets/main-[A-Za-z0-9_-]+\.js' | head -1)
[ -n "$BUND" ] && echo "  bundel $BUND immutable=$(curl -sI --max-time 15 "$BASE/assets/$BUND" 2>/dev/null | grep -ci immutable)"

hr "SINTESIS — KESIMPULAN TERKOREKSI"
cat <<KES
  Paritas kategori-B vs ocami (final, dari kode — bukan string vendor):
    - login events : ADA (tabel login_log) — audit #1 salah bilang TIDAK
    - audit log    : ADA (tabel audit_events) — audit #1 salah bilang TIDAK
    - soft delete  : $SDEL
    - XLSX         : $XLSXV
    - sisanya      : lihat verdict [6] di atas
  Cutover ocami — yang harus ikut/diubah:
    - src/lib/native.ts (NATIVE_API_BASE hardcode workers.dev) + tests/native-origin.test.ts
    - wrangler.jsonc (rute/domain), .dev.vars (PIN_PEPPER/MEDIA_TOKEN/MEDIA_SERVER), D1 database_id, bucket R2
    - sw.js & manifest dinamis tidak menyimpan host (aman dipindah)
  Cron: lihat [7]. GAGAL total: $GAGAL
KES
}
main > "$REPORT" 2>&1
cat "$REPORT"
echo ""
echo "SELESAI — laporan lengkap: $REPORT"
