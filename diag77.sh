#!/bin/bash
# ============================================================================
# BLOK-DIAG-R77 — diagnosis blok1/blok2 + pengiriman sumber asli (uguu)
# (1) Mencari tahu penyebab nyata "checksum beda" milik blok2.
# (2) Mengemas file sumber yang diperlukan perbaikan 3 bug -> uguu x2.
# Sumber BACA-SAJI — tidak ada yang diubah. Idempoten, boleh diulang.
# Bila bash teriak SYNTAX ERROR: salin errornya ke chat, jangan dipaksakan.
# ============================================================================
set -u
W="/opt/fcam-rebuilt"
fatal(){ echo ""; echo "FATAL: $1"; exit 1; }
cd "$W" 2>/dev/null || fatal "direktori $W tidak ada — jalankan di ESYER"
mkdir -p "$W/scripts/r77"
TD="/tmp/r77diag"; rm -rf "$TD"; mkdir -p "$TD"

echo "== [1/3] file termodifikasi 48 jam terakhir (jejak blok1/blok2) =="
find "$W" -mmin -2880 -type f \
  -not -path '*/node_modules/*' -not -path '*/.git/*' -not -path '*/dist/*' \
  -not -path '*/.wrangler/*' -not -path '*/.gradle/*' -not -path '*/build/*' \
  2>/dev/null | head -80
echo "(akhir daftar)"

echo ""
echo "== [2/3] kondisi fisik blok1.sh / blok2.sh =="
for f in "$W/blok1.sh" "$W/blok2.sh"; do
  if [ -f "$f" ]; then
    echo "-- $f : $(stat -c%s "$f") bytes, sha16 $(sha256sum "$f" | cut -c1-16)"
    SYN=$(bash -n "$f" 2>&1) && SYN="OK (sintaks utuh)" || SYN="RUSAK -> $(printf '%s' "$SYN" | head -1)"
    echo "   bash -n : $SYN"
    echo "   2 baris awal :"; head -2 "$f" | sed 's/^/     | /'
    echo "   3 baris akhir:"; tail -3 "$f" | sed 's/^/     | /'
  else
    echo "-- $f : TIDAK ADA"
  fi
done
ls "$HOME"/blok*.sh 2>/dev/null | head -5 | sed 's/^/-- ada juga di HOME: /'

echo ""
echo "== [3/3] pengemasan sumber asli -> uguu =="
MAN="$TD/manifest.txt"; : > "$MAN"
addf(){ if [ -f "$W/$1" ]; then echo "$1" >> "$MAN"; else echo "  MISS: $1"; fi; }
addf src/lib/nativecam.ts
addf src/camera/useCamera.ts
addf src/camera/promode.ts
addf src/camera/recorder.ts
addf src/screens/CameraScreen.tsx
addf src/components/AudioRecorder.tsx
addf src/lib/settings.ts
addf src/lib/orient.ts
addf src/App.tsx
addf src/main.tsx
addf package.json
addf index.html
find "$W/src/styles" -name '*.css' 2>/dev/null | sed "s|^$W/||" >> "$MAN"
find "$W/src" "$W/tests" -type f \( -iname '*camera*' -o -iname '*audio*' -o -iname '*native*' -o -iname '*orient*' \) 2>/dev/null | sed "s|^$W/||" >> "$MAN"
find "$W" -name 'NativeCam*.java' -not -path '*/node_modules/*' -not -path '*/build/*' 2>/dev/null | sed "s|^$W/||" >> "$MAN"
find "$W" -name 'capacitor.config.*' -not -path '*/node_modules/*' 2>/dev/null | sed "s|^$W/||" >> "$MAN"
find "$W" -name 'AndroidManifest.xml' -not -path '*/build/*' 2>/dev/null | head -2 | sed "s|^$W/||" >> "$MAN"
sort -u "$MAN" -o "$MAN"
N=$(wc -l < "$MAN")
echo "manifest: $N file"
[ "$N" -ge 8 ] || fatal "manifest terlalu sedikit ($N file) — salin laporan ini ke chat"
TGZ="$TD/r77-src.tgz"
tar czf "$TGZ" -C "$W" -T "$MAN" 2>"$TD/tar.err" || fatal "tar gagal: $(head -2 "$TD/tar.err")"
SZ=$(stat -c%s "$TGZ"); SH=$(sha256sum "$TGZ" | cut -d' ' -f1)
echo "tarball: $SZ bytes, sha256 $SH"
echo "isi:"; tar tzf "$TGZ" | sed 's/^/  tar| /' | head -40

up_uguu(){
  local rsp url
  rsp=$(curl -sS --max-time 300 -F "files[]=@$TGZ" https://uguu.se/upload 2>"$TD/up.err") || { echo UNGGAH-GAGAL; return 1; }
  url=$(printf '%s' "$rsp" | sed 's|\\/|/|g' | grep -oE 'https://[a-zA-Z0-9.-]*uguu\.se/[^" ]+' | head -1)
  [ -n "$url" ] || { echo URL-GAGAL-DIPARSE; return 1; }
  printf '%s' "$url"
}
verif(){
  rm -f "$TD/rt.tgz"
  curl -sSL --max-time 240 -o "$TD/rt.tgz" "$1" 2>/dev/null || return 1
  [ "$(stat -c%s "$TD/rt.tgz" 2>/dev/null || echo 0)" = "$SZ" ] || return 1
  [ "$(sha256sum "$TD/rt.tgz" 2>/dev/null | cut -d' ' -f1)" = "$SH" ]
}
echo "== unggah ke uguu x2 + verifikasi roundtrip =="
URL1=""; URL2=""
u=$(up_uguu) && URL1="$u" || echo "  URL-1: $u"
u=$(up_uguu) && URL2="$u" || echo "  URL-2: $u"
V1="-"; V2="-"
[ -n "$URL1" ] && { verif "$URL1" && V1=OK || V1=GAGAL; }
[ -n "$URL2" ] && { verif "$URL2" && V2=OK || V2=GAGAL; }

echo ""
echo "================= RINGKASAN R77-DIAG (salin SEMUANYA ke chat) ================="
echo "tarball   : $SZ bytes  sha256=$SH"
echo "URL-1     : ${URL1:-gagal} (roundtrip $V1)"
echo "URL-2     : ${URL2:-gagal} (roundtrip $V2)"
echo "salinan tarball lokal: $TGZ"
[ -n "$URL1" ] || [ -n "$URL2" ] || echo "KEDUA unggahan gagal — salin laporan ini; tarball tetap tersimpan lokal."