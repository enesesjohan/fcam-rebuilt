# ============================================================================
# BLOK-R65-REC: pemulihan insiden R65.
# Latar: link uguu payload R65 sudah kedaluwarsa saat diunduh, jadi file
#  /tmp/r65-payload.tgz di VPS = halaman error 404 uguu (HTML 1143 byte,
#  sha256 b3840167...7332ef), BUKAN payload. tar gagal "not in gzip format"
#  -> r65_patch.mjs tidak pernah terekstrak -> node MODULE_NOT_FOUND.
#  Bersamaan: sandbox pengembang ter-rollback (artefak tinggal sampai R55),
#  jadi payload R65 harus DIBANGUN ULANG dari basis VPS terkini.
# Tugas blok ini:
#  [0] Laporkan state VPS (versi + riwayat patch) untuk identifikasi state.
#  [1] Kemas basis VPS (tanpa node_modules/.git/.wrangler/scripts/tmp/log/
#      .env*/.dev.vars* - rahasia TIDAK ikut).
#  [2] Unggah uguu x2 (masing-masing +-3 jam) + verifikasi roundtrip sha256.
#  Idempoten: boleh dijalankan ulang (mirror lama terbiarkan kedaluwarsa
#  sendiri; tarball baru selalu dibuat segar).
# ============================================================================
mkdir -p /opt/fcam-rebuilt/scripts/r65rec
(
set -u
W="/opt/fcam-rebuilt"
TD="/tmp/r65rec"; rm -rf "$TD"; mkdir -p "$TD"
fatal() {
  echo ""
  echo "FATAL: $1"
  echo "BLOK-R65-REC BERHENTI - tidak ada yang berubah (sesi SSH tetap hidup)"
  exit 1
}

echo "== R65-REC: kemas ulang basis VPS pasca-insiden link mati =="

# ---------- [0] LAPORAN STATE VPS ----------
echo "-- versi aplikasi (src/lib/settings.ts):"
grep -m2 "APP_VERSION" "$W/src/lib/settings.ts" 2>/dev/null || echo "  (APP_VERSION tidak ditemukan - kirim laporan ini)"

echo "-- riwayat patch (isi scripts/):"
ls "$W/scripts/" 2>/dev/null || echo "  (scripts/ kosong)"

echo "-- sisa percobaan R65 (isi scripts/r65, seharusnya kosong):"
ls "$W/scripts/r65" 2>/dev/null || echo "  (tidak ada - bersih)"

echo "-- penanda backup .rXX di src/ dan worker/src:"
B=$( cd "$W" 2>/dev/null && ls src/lib src/components src/screens src/styles worker/src 2>/dev/null | grep -oE '\.r[0-9]+' | sort -u )
if [ -n "$B" ]; then printf '  %s\n' "$B"; else echo "  (tidak ada backup .rXX)"; fi

echo "-- laporan patch terakhir (3 terbaru):"
R=$(ls -t "$W"/scripts/*/r*report*.txt 2>/dev/null | head -3)
if [ -n "$R" ]; then printf '  %s\n' "$R"; else echo "  (tidak ada laporan patch)"; fi

# ---------- [1] KEMAS TAR (tanpa node_modules / scripts / rahasia) ----------
cd "$W" || fatal "cd $W gagal"
TGZ="$TD/fcam-basis-post-r64.tgz"
tar czf "$TGZ" \
  --exclude=node_modules --exclude=.git --exclude=.wrangler \
  --exclude=scripts --exclude=tmp --exclude='*.log' \
  --exclude=.env --exclude='.env.*' --exclude=.dev.vars --exclude='.dev.vars.*' \
  . || fatal "tar gagal"
SZ=$(stat -c%s "$TGZ")
SH=$(sha256sum "$TGZ" | cut -d' ' -f1)
echo "tarball: $SZ byte, sha256 $SH"
[ "$SZ" -ge 1500000 ] || fatal "tarball mencurigakan kecil ($SZ byte) - kirim laporan ini"

# sanity: berkas fundamental harus ada di dalam tar
cek_tar() {
  tar tzf "$TGZ" | grep -qxF -e "./$1" -e "$1" || fatal "berkas kunci $1 tak ada di tar - kirim laporan ini"
}
cek_tar src/lib/settings.ts
cek_tar package.json
echo "sanity isi tar OK (berkas fundamental ada)"

# ---------- [2] UNGGAH ke uguu x2 + verifikasi roundtrip ----------
up_uguu() {
  local rsp url
  rsp=$(curl -sS --max-time 600 -F "files[]=@$TGZ" https://uguu.se/upload 2>"$TD/up.err") || { echo GAGAL-UNGGAH; return 1; }
  url=$(printf '%s' "$rsp" | sed 's|\\/|/|g' | grep -oE 'https://[a-zA-Z0-9.-]*uguu\.se/[^" ]+' | head -1)
  if [ -z "$url" ]; then echo GAGAL-URL; return 1; fi
  printf '%s' "$url"
}
verif() {
  local url="$1" rs rsh
  rm -f "$TD/rt.tgz"
  curl -sSL --max-time 420 -o "$TD/rt.tgz" "$url" 2>"$TD/dl.err" || return 1
  rs=$(stat -c%s "$TD/rt.tgz" 2>/dev/null || echo 0)
  rsh=$(sha256sum "$TD/rt.tgz" 2>/dev/null | cut -d' ' -f1)
  [ "$rs" = "$SZ" ] && [ "$rsh" = "$SH" ]
}

echo "== unggah ke uguu x2 + verifikasi roundtrip ( +-1-2 menit ) =="
URL1=""; URL2=""; V1="GAGAL"; V2="GAGAL"
u=$(up_uguu) && URL1="$u"
if [ -n "$URL1" ]; then
  echo "  URL-1: $URL1"
  if verif "$URL1"; then V1="OK"; echo "  roundtrip URL-1 OK"; else echo "  roundtrip URL-1 GAGAL"; fi
else
  echo "  URL-1: $u"
fi
u=$(up_uguu) && URL2="$u"
if [ -n "$URL2" ]; then
  echo "  URL-2: $URL2"
  if verif "$URL2"; then V2="OK"; echo "  roundtrip URL-2 OK"; else echo "  roundtrip URL-2 GAGAL"; fi
else
  echo "  URL-2: $u"
fi
[ -n "$URL1" ] || [ -n "$URL2" ] || fatal "kedua unggahan gagal - kirim laporan ini"

# ---------- [3] RINGKASAN ----------
echo ""
echo "== RINGKASAN BLOK-R65-REC (salin semuanya ke chat) =="
echo "UKURAN       : $SZ byte"
echo "SHA256       : $SH"
echo "URL-1        : ${URL1:-gagal} (roundtrip $V1)"
echo "URL-2        : ${URL2:-gagal} (roundtrip $V2)"
echo "Tarball lokal: $TGZ (utk unggah ulang bila mirror mati - jalankan ulang blok ini)"
echo ""
echo "PENTING: selain ringkasan di atas, ceritakan ulang di chat APA yang"
echo "seharusnya dikerjakan R65 (fitur/perbaikan yang diminta di sesi"
echo "sebelumnya) - konteks itu hilang bersama rollback sandbox."
) 2>&1 | tee /opt/fcam-rebuilt/scripts/r65rec/r65rec-report.txt
