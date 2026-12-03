# ============================================================================
# BLOK-R82-FETCH: ambil source code TERBARU di VPS (pasca perubahan
# LLM-PCMED: R78 code-splitting, R79 galeri/review, R81 chunked upload,
# branding dinamis) -> kemas TANPA rahasia -> unggah multi-layanan
# (uguu.se -> tmpfiles.org -> paste.rs -> litterbox, fallback otomatis
# sampai 2 mirror terverifikasi roundtrip sha256) -> URL dikirim ke chat.
#  - RAHASIA TIDAK IKUT: .dev-vars*, .env*, *.pem, *.key, *.p12, *.pfx,
#    .ssh, .git, .wrangler, node_modules, scripts/, tmp/ dikecualikan;
#    daftar isi tar dipindai anti-rahasia sebelum unggah.
#  - .git TIDAK dikirim utuh; hanya ringkasan forensik (log/status/diff
#    --stat, remote di-redaksi) dalam SALINAN.txt di akar tarball.
#  - Idempoten: boleh dijalankan ulang; hanya menulis ke /tmp + unggah.
#  - Uji lokal: R82_BASE=<dir> R82_NOUPLOAD=1 bash r82-fetch-blok.sh
# ============================================================================
(
set -u
TD="/tmp/r82src"; rm -rf "$TD"; mkdir -p "$TD"
fatal() {
  echo ""
  echo "FATAL: $1"
  echo "BLOK-R82-FETCH BERHENTI - tidak ada yang berubah (sesi SSH tetap hidup)"
  exit 1
}

echo "== R82-FETCH: kemas source terbaru pasca-LLM-PCMED =="

# ---------- [1] TEMUKAN BASIS PROYEK ----------
BASE="${R82_BASE:-}"
if [ -z "$BASE" ]; then
  if [ -f /opt/fcam-rebuilt/package.json ] && [ -f /opt/fcam-rebuilt/worker/src/index.ts ]; then
    BASE=/opt/fcam-rebuilt
  else
    echo "  /opt/fcam-rebuilt tidak ditemukan - memindai kandidat..."
    CAND=$(find ${R82_ROOTS:-/opt /srv /home /root} -maxdepth 4 -name wrangler.jsonc \
      -not -path '*/node_modules/*' 2>/dev/null | while read -r w; do
        d=$(dirname "$w")
        if [ -f "$d/package.json" ] && [ -f "$d/worker/src/index.ts" ]; then printf '%s\n' "$d"; fi
      done | head -5)
    [ -n "$CAND" ] || fatal "kandidat proyek tidak ditemukan (butuh wrangler.jsonc + package.json + worker/src/index.ts). Jalankan ulang dengan: R82_BASE=/path/ke/proyek bash r82-fetch-blok.sh"
    if [ "$(printf '%s\n' "$CAND" | wc -l)" -gt 1 ]; then
      echo "  kandidat ditemukan:"; printf '%s\n' "$CAND" | sed 's/^/    /'
      fatal "lebih dari satu kandidat - jalankan ulang dengan: R82_BASE=<kandidat yang benar>"
    fi
    BASE=$(printf '%s\n' "$CAND" | head -1)
  fi
fi
[ -f "$BASE/package.json" ] || fatal "$BASE tidak punya package.json"
{ [ -f "$BASE/wrangler.jsonc" ] || [ -f "$BASE/wrangler.toml" ]; } || fatal "$BASE tidak punya wrangler.jsonc/toml"
cd "$BASE" || fatal "cd $BASE gagal"
echo "  BASIS: $BASE"
WN=$(grep -oE '"name"[[:space:]]*:[[:space:]]*"[^"]+"' wrangler.jsonc wrangler.toml 2>/dev/null | head -1 | sed 's/.*: *//')
echo "  worker: ${WN:-?}"
case "$WN" in *sekolah-lens*) echo "  (cocok dengan worker produksi)" ;; *) echo "  PERINGATAN: nama worker tak menyebut sekolah-lens - pastikan BASIS benar" ;; esac

# ---------- [2] FORENSIK SALINAN.txt ----------
S="$TD/SALINAN.txt"
{
  echo "SALINAN SOURCE - $(date -u '+%Y-%m-%d %H:%M UTC')"
  echo "HOST: $(hostname)   BASIS: $BASE   node: $(node --version 2>/dev/null) npm: $(npm --version 2>/dev/null)"
  echo
  echo "== package.json =="
  grep -E '"(name|version)"' package.json | head -4
  echo
  if [ -d .git ] && command -v git >/dev/null 2>&1; then
    echo "== GIT =="
    echo "branch : $(git rev-parse --abbrev-ref HEAD 2>/dev/null || echo '?')"
    echo "HEAD   : $(git rev-parse --short HEAD 2>/dev/null || echo '?')"
    echo "remote : $(git remote -v 2>/dev/null | sed -E 's#(https?://)[^@/ ]+@#\1REDACTED@#g; s#([?&](token|key|access_token)=)[^& ]+#\1REDACTED#g' | head -4)"
    echo "-- log -30 --"
    git log --oneline -30 2>/dev/null || echo "(git log gagal)"
    echo "-- status --"
    git status --porcelain 2>/dev/null | head -200
    echo "-- stash --"
    git stash list 2>/dev/null | head -5
    echo "-- diff --stat HEAD (belum dikomit, 80 baris terakhir) --"
    git diff --stat HEAD 2>/dev/null | tail -80
  else
    echo "== GIT: tidak ada (.git hilang / bukan repo) =="
  fi
  echo
  echo "== 40 berkas terbaru (mtime) =="
  find . -type f -not -path './node_modules/*' -not -path './.git/*' \
    -not -path './.wrangler/*' -printf '%TY-%Tm-%Td %TH:%TM %p\n' 2>/dev/null | sort -r | head -40
  echo
  echo "== isi root =="
  ls -la | head -40
} > "$S" 2>&1 || true
echo "  forensik: $(wc -l < "$S") baris -> SALINAN.txt"

# ---------- [3] KEMAS TAR ----------
TGZ="$TD/fcam-latest-r82.tgz"
tar czf "$TGZ" -C "$TD" SALINAN.txt -C "$BASE" \
  --exclude=node_modules --exclude=.git --exclude=.wrangler \
  --exclude=scripts --exclude=tmp --exclude='*.log' \
  --exclude=.env --exclude='.env.*' --exclude=.dev.vars --exclude='.dev.vars.*' \
  --exclude='*.pem' --exclude='*.key' --exclude='*.p12' --exclude='*.pfx' \
  --exclude=.ssh --exclude=.DS_Store \
  . || fatal "tar gagal"
NFILE=$(tar tzf "$TGZ" | grep -vc '/$' || true)

# pindai anti-rahasia pada daftar isi
BAD=$(tar tzf "$TGZ" | grep -Ei '(^|/)(\.dev\.vars|\.env)(\.|$)|\.(pem|key|p12|pfx)$' | head -5 || true)
if [ -n "$BAD" ]; then
  echo "  TERDETEKSI diduga rahasia di dalam tar:"; printf '%s\n' "$BAD" | sed 's/^/    /'
  fatal "unggah dibatalkan - rahasia tidak boleh ikut"
fi

# sanity: struktur proyek harus ada
cek_tar() { tar tzf "$TGZ" | grep -qxF -e "./$1" -e "$1"; }
cek_tar package.json || fatal "package.json tak ada di tar (BASIS salah?)"
{ cek_tar wrangler.jsonc || cek_tar wrangler.toml; } || { tar tzf "$TGZ" | head -20; fatal "wrangler config tak ada di tar"; }
cek_tar worker/src/index.ts || { tar tzf "$TGZ" | head -20; fatal "worker/src/index.ts tak ada di tar"; }
NSRC=$(tar tzf "$TGZ" | grep -c '^\./src/' || true)
[ "${NSRC:-0}" -ge 10 ] || fatal "isi src/ cuma ${NSRC:-0} entri - mencurigakan (BASIS salah?)"

SZ=$(stat -c%s "$TGZ")
SH=$(sha256sum "$TGZ" | cut -d' ' -f1)
[ "$SZ" -ge 400000 ] || fatal "tarball mencurigakan kecil ($SZ byte)"
[ "$SZ" -le 80000000 ] || echo "  PERINGATAN: tarball besar ($SZ byte) - unggah bisa lambat"
echo "  tarball: $SZ byte, $NFILE berkas, sha256 $SH"

# ---------- [4] UNGGAH multi-layanan + verifikasi roundtrip ----------
up_uguu() {
  local rsp url
  rsp=$(curl -sS --max-time 120 -F "files[]=@$TGZ" https://uguu.se/upload 2>"$TD/up.err") || return 1
  url=$(printf '%s' "$rsp" | sed 's|\\/|/|g' | grep -oE 'https://[a-zA-Z0-9.-]*uguu\.se/[^" ]+' | head -1)
  [ -n "$url" ] || return 1
  printf '%s' "$url"
}
up_tmpfiles() {
  local rsp url dl
  rsp=$(curl -sS --max-time 300 -F "file=@$TGZ" https://tmpfiles.org/api/v1/upload 2>"$TD/up.err") || return 1
  url=$(printf '%s' "$rsp" | sed 's|\\/|/|g' | grep -oE 'https://tmpfiles\.org/[^" ]+' | head -1)
  [ -n "$url" ] || return 1
  curl -sSL --max-time 120 -o "$TD/tmpf.html" "$url" 2>/dev/null || return 1
  dl=$(grep -oE 'https://tmpfiles\.org/dl/[^" ]+' "$TD/tmpf.html" | head -1)
  [ -n "$dl" ] || return 1
  printf '%s' "$dl"
}
up_pasters() {
  curl -sS --max-time 300 --data-binary @"$TGZ" https://paste.rs 2>"$TD/up.err" | grep -oE 'https://paste\.rs/[^" ]+' | head -1
}
up_litterbox() {
  local url
  url=$(curl -sS --max-time 240 -A "Mozilla/5.0 (X11; Linux x86_64) Firefox/128.0" \
    -F "reqtype=fileupload" -F "time=12h" -F "fileToUpload=@$TGZ" \
    https://litterbox.catbox.moe/resources/internals/api.php 2>"$TD/up.err" \
    | grep -oE 'https://litterbox\.catbox\.moe/[^" ]+' | head -1)
  [ -n "$url" ] || return 1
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

URL1=""; URL2=""; S1=""; S2=""; V1="-"; V2="-"; R1="?"; R2="?"
if [ -n "${R82_NOUPLOAD:-}" ]; then
  echo "== LEWATI unggah (R82_NOUPLOAD aktif - mode uji) =="
else
  echo "== unggah multi-layanan + verifikasi roundtrip ( +-1-3 menit ) =="
  got=0
  for trip in "uguu.se|up_uguu|+-3 jam" "tmpfiles.org|up_tmpfiles|60 menit" "paste.rs|up_pasters|file kecil" "litterbox|up_litterbox|12 jam"; do
    svc="${trip%%|*}"; rest="${trip#*|}"
    fn="${rest%%|*}"; ret="${rest#*|}"
    [ "$got" -lt 2 ] || break
    echo "  coba $svc ..."
    u=$($fn) || u=""
    if [ -n "$u" ]; then
      if verif "$u"; then
        got=$((got+1))
        if [ "$got" = 1 ]; then URL1="$u"; S1="$svc"; V1="OK"; R1="$ret"; else URL2="$u"; S2="$svc"; V2="OK"; R2="$ret"; fi
        echo "    $u"
        echo "    roundtrip OK -> mirror-$got ($svc, hangus $ret)"
      else
        echo "    unggah OK tapi roundtrip GAGAL - layanan dilewati"
      fi
    else
      echo "    unggah gagal - layanan dilewati"
    fi
  done
  [ "$got" -ge 1 ] || fatal "semua layanan unggah gagal - kirim laporan ini"
  [ "$got" -ge 2 ] || echo "  PERINGATAN: hanya 1 mirror berhasil (tetap bisa dipakai)"
fi

# ---------- [5] RINGKASAN ----------
echo ""
echo "== RINGKASAN BLOK-R82-FETCH (salin semuanya ke chat) =="
echo "BASIS      : $BASE"
echo "UKURAN     : $SZ byte ($NFILE berkas)"
echo "SHA256     : $SH"
echo "URL-1      : ${URL1:-tidak ada} [$S1] (roundtrip $V1, hangus $R1)"
echo "URL-2      : ${URL2:-tidak ada} [$S2] (roundtrip $V2, hangus $R2)"
echo "Catatan    : kirim RINGKASAN ini ke chat SEGERA (tmpfiles hangus 60 menit)."
echo "Laporan    : /tmp/r82-fetch-report.txt   Tarball: $TGZ"
) 2>&1 | tee /tmp/r82-fetch-report.txt
