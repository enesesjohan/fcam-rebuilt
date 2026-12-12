#!/usr/bin/env bash
# =====================================================================
#  r100-up.sh — UNGGAH SOURCE KE LAYANAN FILE (pixeldrain) sebagai TEKS
#  Asisten mengambil sendiri lewat URL — tanpa paste manual lagi.
#  - Hanya file kode terpilih; file >650 baris dipecah per bagian.
#  - Pindai pola rahasia dulu; berhenti bila ketemu (YAKIN=1 utk paksa).
#  - Unggah: pixeldrain (utama) -> envs.sh -> 0x0.st (cadangan).
#  Jalankan:  bash r100-up.sh   lalu kirim isi /tmp/r100-url.txt.
# =====================================================================
set -u
command -v curl >/dev/null || { echo "FATAL: curl tidak ada"; exit 1; }
cd /opt/fcam-rebuilt || { echo "FATAL: repo /opt/fcam-rebuilt tidak ada"; exit 1; }
STAGE=$(mktemp -d /tmp/r100up.XXXXXX) || exit 1
trap 'rm -rf "$STAGE"' EXIT
HASIL=/tmp/r100-url.txt
: > "$HASIL"

n=0
urut() { n=$((n+1)); printf '%02d' "$n"; }

unggah() { # $1=file -> cetak URL di stdout
  local f="$1" b r id
  b=$(basename "$f")
  r=$(curl -sf --connect-timeout 20 --max-time 600 -T "$f" "https://pixeldrain.com/api/file/$b" 2>/dev/null || true)
  id=$(printf '%s' "$r" | grep -oE '"id"[[:space:]]*:[[:space:]]*"[^"]*"' | head -1 | cut -d'"' -f4)
  if [ -n "$id" ]; then echo "https://pixeldrain.com/api/file/$id"; return 0; fi
  r=$(curl -sf --connect-timeout 20 --max-time 600 -F "file=@$f" https://envs.sh 2>/dev/null || true)
  case "$r" in https://*) echo "$r"; return 0 ;; esac
  r=$(curl -sf --connect-timeout 20 --max-time 600 -F "file=@$f" https://0x0.st 2>/dev/null || true)
  case "$r" in https://*) echo "$r"; return 0 ;; esac
  return 1
}

st_file() { # $1=path sumber, $2=nama tampil (opsional)
  local src="$1" nama="${2:-$(basename "$1")}" p total a b dst
  [ -f "$src" ] || { echo "  [LEWATI] $src (tidak ada)"; return 1; }
  total=$(( ($(wc -l < "$src") + 649) / 650 )); [ "$total" -lt 1 ] && total=1
  p=1
  while [ "$p" -le "$total" ]; do
    a=$(( (p-1)*650 + 1 )); b=$(( p*650 ))
    dst="$STAGE/$(urut)-${nama//\//_}$([ "$total" -gt 1 ] && printf -- '-b%s-%s' "$p" "$total").txt"
    if [ "$total" -gt 1 ]; then
      { echo "FILE $src BAGIAN $p/$total baris $a+"; sed -n "${a},${b}p" "$src"; } > "$dst"
    else
      { echo "FILE $src"; cat "$src"; } > "$dst"
    fi
    p=$((p+1))
  done
  return 0
}

st_kutipan() { # $1=path $2=nama $3=dari-baris $4=sampai-baris
  local src="$1" nama="$2" a="$3" b="$4" dst
  [ -f "$src" ] || { echo "  [LEWATI] $src (tidak ada)"; return 1; }
  dst="$STAGE/$(urut)-${nama//\//_}-L${a}-${b}.txt"
  { echo "FILE $src KUTIPAN baris $a-$b"; sed -n "${a},${b}p" "$src"; } > "$dst"
}

st_peta() { # $1=path $2=nama $3=pola (regex)
  local src="$1" nama="$2" pola="$3" dst
  [ -f "$src" ] || { echo "  [LEWATI] $src (tidak ada)"; return 1; }
  dst="$STAGE/$(urut)-${nama//\//_}-peta.txt"
  { echo "PETA $src pola: $pola"; grep -n -E "$pola" "$src" || echo "(tidak ada yang cocok)"; } > "$dst"
}

st_sekitar() { # $1=path $2=pola $3=nama $4=baris-sebelum $5=baris-sesudah
  local src="$1" pola="$2" nama="$3" pre="$4" post="$5" ln a b dst
  [ -f "$src" ] || { echo "  [LEWATI] $src (tidak ada)"; return 1; }
  ln=$(grep -n -E -m1 "$pola" "$src" | cut -d: -f1)
  [ -z "$ln" ] && { echo "  [TIDAK KETEMU] '$pola' di $src"; return 1; }
  a=$(( ln > pre ? ln - pre : 1 )); b=$(( ln + post ))
  dst="$STAGE/$(urut)-${nama//\//_}-sekitar-L$ln.txt"
  { echo "FILE $src SEKITAR BARIS $ln (pola: $pola) rentang $a-$b"; sed -n "${a},${b}p" "$src"; } > "$dst"
}

echo "===== 1. SUSUN FILE TEKS ====="
P="$STAGE/00-peta-repo.txt"
{
  echo "PETA REPO /opt/fcam-rebuilt — $(date)"
  echo "-- file + jumlah baris (tanpa cadangan) --"
  find src worker public tests scripts \
    -type d \( -name patch-backups -o -name node_modules -o -name backup \) -prune -o \
    -type f \( -name '*.ts' -o -name '*.tsx' -o -name '*.js' -o -name '*.mjs' -o -name '*.css' -o -name '*.html' \) -print 2>/dev/null | sort |
  while IFS= read -r f; do printf '%6d  %s\n' "$(wc -l < "$f")" "$f"; done
  echo "-- file akar --"
  ls -1 index.html admin.html package.json tsconfig*.json vite.config.ts vitest.config.ts wrangler.toml wrangler.jsonc capacitor.config.ts 2>/dev/null || true
} > "$P"
echo "  [siap] peta repo"

# [3] tombol back + [4][5] keyboard
st_file src/App.tsx
st_file src/lib/kbd.ts
st_file src/components/PreCapForm.tsx
st_file src/components/Dialog.tsx
st_file src/components/BottomNav.tsx
st_file src/components/Sidebar.tsx
st_file tests/kbd.test.ts
# [1] share target (tambah audio)
st_file src/lib/shareinbox.ts
st_file tests/share.test.ts
st_file tests/r95-lapangan.test.ts
st_peta public/sw.js swjs 'share|POST|cache|VERSION|install|activate'
st_sekitar public/sw.js 'share-inbox' swjs-share-inbox 90 120
for f in $(grep -rln 'share_target' worker 2>/dev/null | head -3); do
  st_file "$f" "worker-$(basename "$f")"
done
# [2] workspace
st_file src/lib/workspaces.ts
st_kutipan src/screens/SettingsScreen.tsx sets-kepala 1 40
st_peta src/screens/SettingsScreen.tsx sets 'orkspace|indah'
st_sekitar src/screens/SettingsScreen.tsx 'Ganti workspace cepat' sets-ganti 20 200
# jalur impor file share di galeri
st_peta src/screens/GalleryScreen.tsx galscr 'importFiles|onUpload|share'
st_sekitar src/screens/GalleryScreen.tsx 'importFiles' galscr-importFiles 60 140
# pendukung keyboard
st_kutipan src/lib/settings.ts settings-kepala 1 60
st_peta src/styles/app.css css 'kbd|eyboard|papan'
st_sekitar src/styles/app.css '\.kbd' css-kbd 10 70
st_file index.html
echo "  total file teks disiapkan: $(ls "$STAGE"/*.txt 2>/dev/null | wc -l)"

echo "===== 2. PINDAI POLA RAHASIA ====="
HIT=$(grep -rEn "(api[_-]?key|apisecret|secret|passphrase|password)[\"']?[[:space:]]*[:=][[:space:]]*[\"'][A-Za-z0-9+/_.-]{16,}[\"']" "$STAGE" 2>/dev/null | head -10 || true)
if [ -n "$HIT" ]; then
  echo "  [PERINGATAN] kemungkinan rahasia (lokasi saja, isi tidak ditampilkan):"
  printf '%s\n' "$HIT" | cut -d: -f1-2 | sed 's/^/    /'
  if [ "${YAKIN:-0}" != "1" ]; then
    echo "  Berhenti. Periksa lokasi di atas; bila yakin aman jalankan: YAKIN=1 bash r100-up.sh"
    exit 1
  fi
  echo "  YAKIN=1 -> lanjut."
else
  echo "  [OK] tidak ada pola rahasia."
fi

echo "===== 3. UNGGAH ====="
sukses=0; gagal=0
for f in "$STAGE"/*.txt; do
  [ -e "$f" ] || continue
  u=$(unggah "$f") || { echo "  [GAGAL] $(basename "$f")"; gagal=$((gagal+1)); continue; }
  echo "  $(basename "$f" .txt) -> $u"
  echo "$(basename "$f" .txt) -> $u" >> "$HASIL"
  sukses=$((sukses+1))
done

echo
echo "===== KIRIM SEMUA BARIS INI KE ASISTEN ====="
cat "$HASIL"
echo "=============================================="
echo "Terunggah: $sukses; gagal: $gagal"
[ "$gagal" -eq 0 ] || echo "Ada kegagalan — jalankan ulang: bash r100-up.sh"
echo "Catatan: siapa pun yang punya URL bisa membaca; biarkan kedaluwarsa setelah selesai."