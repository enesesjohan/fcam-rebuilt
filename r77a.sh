# ============================================================================
# BLOK-R77A (BACA-SAJI - tidak mengubah sumber apa pun):
#  Forensik kegagalan "tempelan python rusak (checksum beda)" + pengambilan
#  basis sumber ESYER untuk perbaikan 3 bug kamera APK #4 (R77).
#  [A] forensik blok1.sh / blok2.sh + tempelan python yang rusak
#  [B] denah pohon + git + berkas yang berubah 24 jam terakhir
#  [C] inventaris sidik jari sha16 seluruh src/tests/worker/shared/public
#  [D] dump utuh berkas sasaran perbaikan (useCamera, CameraScreen, dst.)
#  [E] kemas tarball basis + forensik, unggah mirror (uguu x2 + filebin
#      utk tarball, paste.rs utk laporan) + verifikasi roundtrip sha256.
#  Bila SEMUA unggahan gagal: kirim seluruh output terminal ke chat.
#  Aman dijalankan berulang (idempoten, hanya membaca).
# ============================================================================
mkdir -p /opt/fcam-rebuilt/scripts/r77

W="/opt/fcam-rebuilt"
TD="/tmp/r77a"
TGZ="$TD/r77a-basis.tgz"
BODY="$TD/body.txt"
RP="$W/scripts/r77/r77a-report.txt"

# bersihkan area kerja SEBELUM pipeline tee membuka body.txt
rm -rf "$TD"; mkdir -p "$TD" "$TD/forensik"

(
set -u
cd "$W" || { echo "FATAL: cd $W gagal"; exit 1; }

echo "== R77A: forensik tempelan gagal + basis sumber ESYER =="
echo "== $(date -u +%Y-%m-%dT%H:%M:%SZ) host=$(hostname) =="

# ---------- [A] forensik blok gagal ----------
echo ""
echo "== A1. blok1.sh / blok2.sh =="
for f in blok1.sh blok2.sh; do
  if [ -f "$f" ]; then
    echo "-- $f: $(stat -c%s "$f") byte, $(wc -l < "$f") baris"
    echo "   sha256: $(sha256sum "$f" | cut -d' ' -f1)"
  else
    echo "-- $f: TIDAK ADA"
  fi
done
echo ""
echo "---- blok1.sh UTUH ----"
if [ -f blok1.sh ]; then cat -n blok1.sh; else echo "(tidak ada)"; fi
echo ""
echo "---- blok2.sh UTUH ----"
if [ -f blok2.sh ]; then cat -n blok2.sh; else echo "(tidak ada)"; fi

echo ""
echo "== A2. berkas berubah 24 jam terakhir (di luar node_modules/dll) =="
find . -maxdepth 3 -type f -mmin -1440 \
  -not -path './node_modules/*' -not -path './.git/*' \
  -not -path './.wrangler/*' -not -path './dist/*' \
  -not -path './scripts/r77/*' -not -path './tmp/*' 2>/dev/null | sort | head -40

echo ""
echo "== A3. tempelan python / berkas r77* baru (forensik + diselamatkan) =="
PLIST=$(find . /tmp -maxdepth 3 -type f \( -name '*.py' -o -name 'r77*' \) \
  -mmin -1440 -not -path './node_modules/*' -not -path './scripts/r77/*' \
  -not -path '/tmp/r77a/*' 2>/dev/null | head -10)
if [ -n "$PLIST" ]; then
  for f in $PLIST; do
    echo "-- $f"
    echo "   ukuran: $(stat -c%s "$f") byte / $(wc -l < "$f") baris"
    echo "   mtime : $(stat -c%y "$f")"
    echo "   sha256: $(sha256sum "$f" | cut -d' ' -f1)"
    echo "   CR: $(tr -cd '\r' < "$f" | wc -c) byte / TAB: $(tr -cd '\t' < "$f" | wc -c)"
    echo "   panjang-baris-maks: $(awk '{if(length($0)>m)m=length($0)}END{print m+0}' "$f")"
    echo "   --- 3 baris awal ---"
    head -3 "$f" | cut -c1-160
    echo "   --- 3 baris akhir ---"
    tail -3 "$f" | cut -c1-160
    cp "$f" "$TD/forensik/$(basename "$f")" 2>/dev/null
  done
else
  echo "(tidak ada berkas .py / r77* baru dalam 24 jam)"
fi

# ---------- [B] denah pohon ----------
echo ""
echo "== B1. isi /opt =="
ls /opt 2>/dev/null
echo ""
echo "== B2. akar proyek =="
ls -la . | head -40
echo ""
echo "== B3. subdirektori kunci =="
DIRS="src src/camera src/components src/lib src/screens src/styles"
DIRS="$DIRS tests shared worker/src worker/migrations"
for d in $DIRS; do
  echo "-- $d:"
  ls "$d" 2>/dev/null | head -60
done
echo ""
echo "== B4. pohon android di Esyer? =="
if [ -d android ]; then
  find android -name '*.java' 2>/dev/null | head -20
else
  echo "(tidak ada direktori android/ - berkas Java ada di AFTEK)"
fi
echo ""
echo "== B5. git =="
if [ -d .git ]; then
  git log -1 --format='komit-terakhir: %h %ad %s' --date=iso 2>/dev/null
  echo "-- status (20 pertama):"
  git status --short 2>/dev/null | head -20
else
  echo "(bukan repo git)"
fi

# ---------- [C] inventaris sidik jari ----------
echo ""
echo "== C. inventaris sha16 + ukuran (src/tests/worker/shared/public) =="
find src tests worker/src worker/migrations shared public -type f 2>/dev/null | sort |
while read -r f; do
  printf '%s %8d %s\n' "$(sha256sum "$f" 2>/dev/null | cut -c1-16)" \
    "$(stat -c%s "$f" 2>/dev/null)" "$f"
done

# ---------- [D] dump utuh berkas sasaran ----------
echo ""
echo "== D. dump utuh berkas sasaran =="
dump() {
  echo ""
  echo "== DUMP $1 =="
  if [ -f "$1" ]; then
    echo "sha256: $(sha256sum "$1" | cut -d' ' -f1)"
    awk '{ printf "%6d  %s\n", NR, $0 }' "$1"
  else
    echo "(tidak ada)"
  fi
}
dump src/camera/useCamera.ts
dump src/screens/CameraScreen.tsx
dump src/lib/nativecam.ts
dump src/lib/settings.ts
dump src/lib/native.ts
dump src/lib/orient.ts
dump src/lib/compression.ts
dump src/styles/app.css
dump package.json
dump wrangler.jsonc
echo ""
echo "== D2. komponen perekam suara =="
for f in $(ls src/components 2>/dev/null | grep -i audio); do
  dump "src/components/$f"
done
echo ""
echo "== D3. test terkait kamera/native/audio/rekam =="
TLIST=$(find tests -type f -name '*.test.ts' 2>/dev/null \
  | grep -iE 'cam|native|audio|rec' | head -6)
for f in $TLIST; do dump "$f"; done

# ---------- [E] kemas tarball basis + forensik ----------
echo ""
echo "== E. kemas tarball basis (tanpa node_modules/.git/.wrangler/scripts/rahasia) =="
tar czf "$TGZ" \
  --exclude=node_modules --exclude=.git --exclude=.wrangler \
  --exclude=scripts --exclude=tmp --exclude='*.log' \
  --exclude=.env --exclude='.env.*' --exclude=.dev.vars --exclude='.dev.vars.*' \
  --exclude='*.pem' --exclude='*.key' \
  . -C "$TD" forensik 2>"$TD/tar.err" \
  || { echo "FATAL: tar gagal"; cat "$TD/tar.err"; exit 1; }
cek_tar() {
  tar tzf "$TGZ" | grep -qxF -e "./$1" -e "$1" \
    || { echo "FATAL: berkas kunci $1 tak ada di tar"; exit 1; }
}
cek_tar src/camera/useCamera.ts
cek_tar src/screens/CameraScreen.tsx
cek_tar src/lib/nativecam.ts
cek_tar src/lib/settings.ts
cek_tar src/styles/app.css
cek_tar package.json
cek_tar worker/src/index.ts
echo "tarball basis OK (berkas kunci lengkap)"
) 2>&1 | tee "$BODY"

if grep -q '^FATAL' "$BODY"; then
  echo ""
  echo "BLOK-R77A BERHENTI (baca-saji - tidak ada yang berubah)."
  echo "Kirim seluruh output di atas ke chat."
  exit 1
fi

TSZ=$(stat -c%s "$TGZ" 2>/dev/null || echo 0); TSH=$(sha256sum "$TGZ" 2>/dev/null | cut -d' ' -f1)
BSZ=$(stat -c%s "$BODY" 2>/dev/null || echo 0); BSH=$(sha256sum "$BODY" 2>/dev/null | cut -d' ' -f1)

up_uguu() {
  local rsp url
  rsp=$(curl -sSf --max-time 300 -F "files[]=@$TGZ" https://uguu.se/upload 2>"$TD/up.err") \
    || { echo GAGAL; return 1; }
  url=$(printf '%s' "$rsp" | sed 's|\\/|/|g' \
    | grep -oE 'https://[a-zA-Z0-9.-]*uguu\.se/[^" ]+' | head -1)
  if [ -z "$url" ]; then echo GAGAL-URL; return 1; fi
  printf '%s' "$url"
}
up_fbin() {
  curl -sSf --max-time 300 -X POST -H "Content-Type: application/octet-stream" \
    --data-binary "@$TGZ" "https://filebin.net/r77abasis/r77a-basis.tgz" \
    > "$TD/fb.json" 2>"$TD/fb.err" || return 1
  printf '%s' "https://filebin.net/r77abasis/r77a-basis.tgz"
}
up_prs() {
  local url
  url=$(curl -sSf --max-time 300 --data-binary "@$BODY" https://paste.rs 2>"$TD/prs.err") \
    || { echo GAGAL; return 1; }
  case "$url" in
    https://paste.rs/*) printf '%s' "$url" ;;
    *) echo GAGAL-URL; return 1 ;;
  esac
}
verif() {
  local url="$1" wsz="$2" wsh="$3" rs rsh
  rm -f "$TD/rt.bin"
  curl -sSLf --max-time 300 -o "$TD/rt.bin" "$url" 2>"$TD/dl.err" || return 1
  rs=$(stat -c%s "$TD/rt.bin" 2>/dev/null || echo 0)
  rsh=$(sha256sum "$TD/rt.bin" 2>/dev/null | cut -d' ' -f1)
  [ "$rs" = "$wsz" ] && [ "$rsh" = "$wsh" ]
}

echo ""
echo "== R77A: unggah mirror (uguu x2 + filebin = tarball; paste.rs = laporan) =="
URL1=""; URL2=""; URL3=""; URL4=""
V1=GAGAL; V2=GAGAL; V3=GAGAL; V4=GAGAL
u=$(up_uguu) && URL1="$u"
if [ -n "$URL1" ]; then
  echo "  URL-1 uguu   : $URL1"
  if verif "$URL1" "$TSZ" "$TSH"; then V1=OK; fi
  echo "  roundtrip URL-1: $V1"
else
  echo "  URL-1 uguu   : $u"
fi
u=$(up_uguu) && URL2="$u"
if [ -n "$URL2" ]; then
  echo "  URL-2 uguu   : $URL2"
  if verif "$URL2" "$TSZ" "$TSH"; then V2=OK; fi
  echo "  roundtrip URL-2: $V2"
else
  echo "  URL-2 uguu   : $u"
fi
u=$(up_fbin) && URL3="$u"
if [ -n "$URL3" ]; then
  echo "  URL-3 filebin: $URL3"
  if verif "$URL3" "$TSZ" "$TSH"; then V3=OK; fi
  echo "  roundtrip URL-3: $V3"
else
  echo "  URL-3 filebin: $u"
fi
u=$(up_prs) && URL4="$u"
if [ -n "$URL4" ]; then
  echo "  URL-4 paste.rs: $URL4"
  if verif "$URL4" "$BSZ" "$BSH"; then V4=OK; fi
  echo "  roundtrip URL-4: $V4"
else
  echo "  URL-4 paste.rs: $u"
fi

{
  cat "$BODY"
  echo ""
  echo "== RINGKASAN BLOK-R77A (salin blok ini ke chat) =="
  echo "TARBALL : $TSZ byte"
  echo "SHA256  : $TSH"
  echo "URL-1   : ${URL1:-gagal} (roundtrip $V1)"
  echo "URL-2   : ${URL2:-gagal} (roundtrip $V2)"
  echo "URL-3   : ${URL3:-gagal} (roundtrip $V3)"
  echo "LAPORAN : $BSZ byte / sha256 $BSH"
  echo "URL-4   : ${URL4:-gagal} (roundtrip $V4)"
  if [ -z "$URL1$URL2$URL3" ]; then
    echo "STATUS  : SEMUA unggahan tarball GAGAL - salin SELURUH output terminal"
    echo "          di atas ke chat (atau: cat $RP)."
  else
    echo "STATUS  : OK - cukup kirim ringkasan ini ke chat."
  fi
} > "$RP" 2>&1

echo ""
echo "== RINGKASAN BLOK-R77A (salin blok ini ke chat) =="
echo "TARBALL : $TSZ byte"
echo "SHA256  : $TSH"
echo "URL-1   : ${URL1:-gagal} (roundtrip $V1)"
echo "URL-2   : ${URL2:-gagal} (roundtrip $V2)"
echo "URL-3   : ${URL3:-gagal} (roundtrip $V3)"
echo "LAPORAN : $BSZ byte / sha256 $BSH"
echo "URL-4   : ${URL4:-gagal} (roundtrip $V4)"
if [ -z "$URL1$URL2$URL3" ]; then
  echo "STATUS  : SEMUA unggahan tarball GAGAL - salin SELURUH output terminal"
  echo "          di atas ke chat (atau: cat $RP)."
else
  echo "STATUS  : OK - cukup kirim ringkasan ini ke chat."
fi
echo ""
echo "Laporan lengkap tersimpan: $RP"
