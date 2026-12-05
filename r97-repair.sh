#!/usr/bin/env bash
# =====================================================================
#  r97-repair.sh — REPARASI POHON SUMBER + DIAGNOSTIK (TANPA DEPLOY)
#
#  Keadaan: precheck r97.sh GAGAL karena 4 berkas di pohon sumber sudah
#  tidak sama dengan dasar r95 (kbd.ts, GalleryScreen.tsx, app.css,
#  settings.ts) — sisa pasca-kegagalan r96. r97.sh juga sudah
#  menghapus 2 orfan r96 sebelum berhenti. Patch r97 lama TIDAK BOLEH
#  dijalankan lagi (dasar r95-nya sudah tidak cocok).
#
#  Skrip ini:
#   [0] preflight (node + 6 berkas inti ada)
#   [1] cadangkan pohon kini (tar penuh + keep-first per-berkas)
#   [2] baca kondisi kini (md5 + versi settings)
#   [3] pulihkan 4 berkas terdrift ke r95 TERVERIFIKASI md5, sumber:
#         scripts/patch-backups/*.r96 (keep-first) -> /root/r96-backup...
#         -> kandidat lain di /root (dicari otomatis)
#   [4] bereskan orfan / sisa parsial (radialmenu, quicklook, dst.)
#   [5] vitest + build — WAJIB HIJAU (merah = AUTO-RESTORE pohon)
#   [6] diagnostik penuh -> /root/r97-diag.txt + DIGEST di stdout
#
#  Live https://ocami.alfurqon.or.id TETAP 2.92 — tidak ada deploy.
# =====================================================================

REPO="${REPO:-/opt/fcam-rebuilt}"
BASE_URL="${BASE_URL:-https://ocami.alfurqon.or.id}"
R96BAK="${R96BAK:-/root/r96-backup-20261124-073409}"
STAMP="$(date +%Y%m%d-%H%M%S)"
BAK="${BAK:-/root/r97-repair-backup-$STAMP}"
DUMP="${DUMP:-/root/r97-diag.txt}"
PBDIR="$REPO/scripts/patch-backups"
FINDROOT="${FINDROOT:-/root}"

# --- rujukan md5 dasar r95 (tabel precheck r97.sh) ---
R95_KBD="2278d290329709139fb53a2e6b44bab0"
R95_GAL="01464c3b0097116719d91a5cbe56a5ac"
R95_CSS="6d2c09f2420e5fd2deb2a47304bf01a8"

md5(){ md5sum "$1" 2>/dev/null | awk '{print $1}'; }
ok(){  echo "  [OK] $*"; }
bad(){ echo "  -- [GAGAL] $*"; }
inf(){ echo "  ..  $*"; }
hr(){  echo "  ----------------------------------------------------------------"; }

echo "========== r97-repair — REPARASI POHON + DIAGNOSTIK — $(date '+%F %T') =========="
echo "  repo   : $REPO"
echo "  base   : $BASE_URL  (TIDAK disentuh — tanpa deploy)"
echo "  backup : $BAK"
echo "  mode   : PULIHKAN r95 -> UJI HIJAU -> DIAGNOSTIK untuk r98"
echo

cd "$REPO" || { bad "repo $REPO tidak ditemukan"; exit 1; }

# ---------- [0] preflight ----------
command -v node >/dev/null 2>&1 || { bad "node tidak tersedia"; exit 1; }
for f in src/lib/kbd.ts src/screens/GalleryScreen.tsx src/styles/app.css src/lib/photos.ts src/screens/SettingsScreen.tsx src/lib/settings.ts; do
  [ -f "$f" ] || { bad "berkas inti hilang: $f"; exit 1; }
done
[ -d node_modules/.bin ] && inf "node_modules siap" || bad "node_modules tidak ada — jalankan dulu: npm install"
if [ -d "$R96BAK" ]; then inf "backup r96 ditemukan: $R96BAK"; else inf "backup r96 tidak ada di path default — kandidat lain akan dicari di $FINDROOT"; fi
ok "[0] preflight · node $(node -v) · 6 berkas inti ada"

# ---------- [1] cadangan ----------
mkdir -p "$BAK" "$PBDIR"
tar czf "$BAK/tree.tgz" src tests package.json 2>/dev/null || tar czf "$BAK/tree.tgz" src package.json 2>/dev/null
[ -s "$BAK/tree.tgz" ] || { bad "cadangan gagal dibuat — berhenti (tidak ada yang diubah)"; exit 1; }
for f in src/lib/kbd.ts src/screens/GalleryScreen.tsx src/styles/app.css src/lib/settings.ts; do
  b="$(basename "$f")"
  if [ -f "$f" ] && [ ! -f "$PBDIR/$b.r97fix" ]; then cp "$f" "$PBDIR/$b.r97fix"; fi
done
ok "[1] cadangan siap :: $BAK/tree.tgz + scripts/patch-backups/*.r97fix (keep-first)"

# ---------- [2] kondisi kini ----------
KBD=$(md5 src/lib/kbd.ts); GAL=$(md5 src/screens/GalleryScreen.tsx); CSS=$(md5 src/styles/app.css)
VER=$(grep -oE "2\.9[0-9]" src/lib/settings.ts 2>/dev/null | head -1)
hr
echo "  KONDISI KINI (rujukan r95: kbd 2278d290.. gal 01464c3b.. css 6d2c09f2..):"
if [ "$KBD" = "$R95_KBD" ]; then echo "    kbd.ts            = r95 (cocok)"; else echo "    kbd.ts            ≠ r95 → TERDRIFT ($KBD)"; fi
if [ "$GAL" = "$R95_GAL" ]; then echo "    GalleryScreen.tsx = r95 (cocok)"; else echo "    GalleryScreen.tsx ≠ r95 → TERDRIFT ($GAL)"; fi
if [ "$CSS" = "$R95_CSS" ]; then echo "    app.css           = r95 (cocok)"; else echo "    app.css           ≠ r95 → TERDRIFT ($CSS)"; fi
echo "    settings.ts       → versi terbaca: ${VER:-?}"
echo "    photos.ts & SettingsScreen.tsx = r95 (precheck r97.sh tadi sudah cocok)"

# ---------- [3] pemulihan ke r95 ----------
PROV="$(mktemp)"; : > "$PROV"

cands_for(){ # $1 = path relatif repo → daftar kandidat sumber
  local f="$1" base p
  base="$(basename "$f")"
  [ -f "$PBDIR/$base.r96" ] && echo "$PBDIR/$base.r96"
  [ -f "$PBDIR/$base.r95" ] && echo "$PBDIR/$base.r95"
  [ -f "$R96BAK/$f" ] && echo "$R96BAK/$f"
  while IFS= read -r -d '' p; do echo "$p"; done < <(find "$FINDROOT" -maxdepth 5 -path "*/$f" -type f -print0 2>/dev/null | sort -z)
}

restore_md5(){ # $1 path, $2 md5 r95, $3 label
  local f="$1" want="$2" lab="$3" cur p m
  cur=$(md5 "$f")
  if [ "$cur" = "$want" ]; then echo "    $lab : sudah r95 — tidak diubah" >> "$PROV"; return 0; fi
  while IFS= read -r p; do
    [ -f "$p" ] || continue
    m=$(md5 "$p")
    if [ "$m" = "$want" ]; then
      cp "$p" "$f"
      if [ "$(md5 "$f")" = "$want" ]; then echo "    $lab : DIPULIHKAN ← $p" >> "$PROV"; return 0; fi
    fi
  done < <(cands_for "$f")
  echo "    $lab : tidak ada sumber r95 terverifikasi — kondisi kini dipertahankan" >> "$PROV"
  return 1
}

restore_ver(){ # settings.ts → versi 2.92
  local f="src/lib/settings.ts" p
  if grep -q "2\.92" "$f" && ! grep -qE "2\.9[3-9]" "$f"; then
    echo "    settings.ts : sudah 2.92 — tidak diubah" >> "$PROV"; return 0
  fi
  while IFS= read -r p; do
    [ -f "$p" ] || continue
    if grep -q "2\.92" "$p" && ! grep -qE "2\.9[3-9]" "$p"; then
      cp "$p" "$f"
      if grep -q "2\.92" "$f" && ! grep -qE "2\.9[3-9]" "$f"; then
        echo "    settings.ts : DIPULIHKAN ← $p (versi 2.92)" >> "$PROV"; return 0
      fi
    fi
  done < <(cands_for "$f")
  echo "    settings.ts : versi kini $(grep -oE '2\.9[0-9]' "$f" | head -1) dipertahankan (sumber 2.92 tak terverifikasi)" >> "$PROV"
  return 1
}

inf "memulihkan 4 berkas terdrift ke dasar r95 (md5 terverifikasi)…"
restore_md5 src/lib/kbd.ts               "$R95_KBD" "kbd.ts"
restore_md5 src/screens/GalleryScreen.tsx "$R95_GAL" "GalleryScreen.tsx"
restore_md5 src/styles/app.css            "$R95_CSS" "app.css"
restore_ver
echo "  [3] hasil pemulihan:"
cat "$PROV"

# ---------- [4] orfan & sisa parsial ----------
hr
REFRad=$(grep -rln "radialmenu" src 2>/dev/null | head -3 | tr '\n' ' ')
if [ -n "$REFRad" ]; then
  if [ -f src/lib/radialmenu.ts ]; then
    inf "radialmenu.ts ada & dipakai ($REFRad) — dibiarkan"
  elif [ -f "$PBDIR/radialmenu.ts.r96" ]; then
    cp "$PBDIR/radialmenu.ts.r96" src/lib/radialmenu.ts
    ok "radialmenu.ts dipulihkan dari keep-first (dipakai: $REFRad)"
  else
    bad "berkas memakai radialmenu.ts yang hilang: $REFRad — dilaporkan di diagnostik"
  fi
else
  if [ -f src/lib/radialmenu.ts ]; then rm -f src/lib/radialmenu.ts; inf "orfan src/lib/radialmenu.ts dihapus (tidak dipakai)"; fi
fi
if [ -f tests/r96-lapangan.test.ts ]; then rm -f tests/r96-lapangan.test.ts; inf "orfan tests/r96-lapangan.test.ts dihapus"; fi
for q in src/lib/quicklook.ts tests/quicklook.test.ts; do
  if [ -f "$q" ]; then
    R=$(grep -rln "quicklook" src 2>/dev/null | grep -v "^src/lib/quicklook.ts$" | head -1)
    if [ -n "$R" ]; then inf "$q ada & dirujuk ($R) — sisa parsial r97, dilaporkan"; else rm -f "$q"; inf "sisa parsial $q dihapus (tidak dirujuk)"; fi
  fi
done
echo "  [4] orfan & sisa parsial selesai dibersihkan"

# ---------- [5] uji pohon ----------
hr
echo "  [5] uji pohon — vitest:"
timeout 300 npm test > /tmp/r97-vitest.log 2>&1; TRC=$?
sed 's/\x1b\[[0-9;]*m//g' /tmp/r97-vitest.log | tail -10 | sed 's/^/    /'
TEST_TAIL="$(sed 's/\x1b\[[0-9;]*m//g' /tmp/r97-vitest.log | tail -18)"
BRC=0
if grep -q '"build"' package.json 2>/dev/null; then
  echo "  [5b] uji build:"
  timeout 420 npm run build > /tmp/r97-build.log 2>&1; BRC=$?
  sed 's/\x1b\[[0-9;]*m//g' /tmp/r97-build.log | tail -6 | sed 's/^/    /'
else
  inf "tidak ada script 'build' di package.json — dilewati"
fi
if [ "$TRC" -eq 0 ] && [ "$BRC" -eq 0 ]; then
  ok "vitest + build HIJAU — pohon bersih & konsisten"
else
  bad "uji MERAH (vitest rc=$TRC · build rc=$BRC) — AUTO-RESTORE dari $BAK"
  tar xzf "$BAK/tree.tgz" -C "$REPO" 2>/dev/null
  ok "pohon dikembalikan ke kondisi pra-skrip (orfan tetap bersih)"
  TEST_TAIL="$TEST_TAIL
  !! UJI MERAH pasca-reparasi — pohon di-auto-restore ke kondisi awal."
fi

# ---------- [6] diagnostik ----------
hr
echo "  [6] diagnostik untuk r98:"
{
  echo "########## DIAGNOSTIK r97-repair — $STAMP ##########"
  echo "## A. STATE"
  echo "-- md5:"
  for f in src/lib/kbd.ts src/screens/GalleryScreen.tsx src/styles/app.css src/lib/photos.ts src/screens/SettingsScreen.tsx src/lib/settings.ts; do
    printf '%-34s %s\n' "$f" "$(md5 "$f")"
  done
  echo "-- versi settings.ts: $(grep -oE '2\.9[0-9]' src/lib/settings.ts | head -1)"
  echo "-- rujukan r95: kbd=$R95_KBD gal=$R95_GAL css=$R95_CSS"
  echo "-- hasil pemulihan:"; cat "$PROV"
  echo "-- vitest rc=$TRC build rc=$BRC"
  echo
  echo "## B. isi root repo:"; ls -1 | head -30
  echo "## C. inventori src+tests:"; find src tests -type f 2>/dev/null | sort
  echo "-- wc berkas kunci:"; wc -l src/lib/kbd.ts src/screens/GalleryScreen.tsx src/styles/app.css src/lib/photos.ts src/screens/SettingsScreen.tsx src/lib/settings.ts 2>/dev/null
  echo
  echo "## D. package.json:"; cat package.json
  echo
  echo "## E. settings.ts (penuh, maks 400 baris):"; head -400 src/lib/settings.ts
  echo
  echo "## F. kbd.ts (penuh, maks 750 baris):"; head -750 src/lib/kbd.ts
  echo
  echo "## G. GalleryScreen.tsx (penuh, maks 900 baris):"; head -900 src/screens/GalleryScreen.tsx
  echo
  echo "## H. photos.ts (penuh, maks 700 baris):"; head -700 src/lib/photos.ts
  echo
  echo "## I. SettingsScreen.tsx (maks 500 baris):"; head -500 src/screens/SettingsScreen.tsx
  echo
  echo "## J. entry & css:"
  echo "-- pengimpor app.css:"; grep -rn "app.css" src --include="*.tsx" --include="*.ts" | head -5
  echo "-- 40 baris akhir app.css:"; tail -40 src/styles/app.css
  echo
  echo "## K. kaitan tangkapan (untuk Simpan Paralel):"
  grep -rnE "getUserMedia|MediaRecorder|toBlob|toDataURL|createObjectURL|showSaveFilePicker|download" src | head -40
  echo
  echo "## L. kaitan menu/pointer (untuk Quick Look):"
  grep -rnE "contextmenu|ContextMenu|onContextMenu|pointerdown|pointerup|long-?press|touchstart|touchend" src | head -30
  echo
  echo "## M. tes:"
  for t in tests/*.test.ts tests/*.test.tsx; do [ -f "$t" ] && echo "$t : $(wc -l < "$t") baris"; done 2>/dev/null
  T1=$(find tests -name "*.test.*" 2>/dev/null | head -1)
  [ -n "$T1" ] && { echo "-- 25 baris pertama dari $T1:"; head -25 "$T1"; }
  echo
  echo "## N. tail vitest:"; echo "$TEST_TAIL"
  echo
  echo "## O. diff terdrift vs hasil kini (-=terdrift r96.5, +=kini):"
  for pair in "kbd.ts:src/lib/kbd.ts" "GalleryScreen.tsx:src/screens/GalleryScreen.tsx" "app.css:src/styles/app.css" "settings.ts:src/lib/settings.ts"; do
    b="${pair%%:*}"; f="${pair##*:}"
    if [ -f "$PBDIR/$b.r97fix" ]; then
      echo "--- diff $b :"
      diff -u "$PBDIR/$b.r97fix" "$f" 2>/dev/null | head -120
    fi
  done
} > "$DUMP" 2>&1
ok "diagnostik penuh tersimpan :: $DUMP ($(wc -l < "$DUMP") baris)"

echo
echo "  =================== DIGEST — KIRIM SELURUH BLOK INI KE ASISTEN ==================="
echo "  ## STATE"
printf '  kbd.ts             %s\n' "$(md5 src/lib/kbd.ts)"
printf '  GalleryScreen.tsx  %s\n' "$(md5 src/screens/GalleryScreen.tsx)"
printf '  app.css            %s\n' "$(md5 src/styles/app.css)"
printf '  settings.ts        versi=%s vitest-rc=%s build-rc=%s\n' "$(grep -oE '2\.9[0-9]' src/lib/settings.ts | head -1)" "$TRC" "$BRC"
echo "  ## INVENTORI"
find src tests -type f 2>/dev/null | sort | sed 's/^/  /'
echo "  ## refs radialmenu/quicklook:"
grep -rln "radialmenu\|quicklook" src 2>/dev/null | sed 's/^/  /'
echo "  ## package.json (skrip & deps inti):"
grep -E '"(dev|build|test|deploy|preview)"[[:space:]]*:|"react"|"react-dom"|"vitest"|"vite"|"typescript"|"wrangler"' package.json | sed 's/^/  /' | head -18
echo "  ## settings.ts — peta:"
grep -nE "^export|^const|^function|2\.9[0-9]" src/lib/settings.ts | head -22 | sed 's/^/  /'
echo "  ## kbd.ts — $(wc -l < src/lib/kbd.ts) baris; peta export:"
grep -nE "^export" src/lib/kbd.ts | head -30 | sed 's/^/  /'
echo "  ## kbd.ts — fokus/readonly/android:"
grep -nE "readOnly|readonly|inputMode|inputmode|\.focus\(|\.blur\(|preventDefault|Gboard|gboard|[Aa]ndroid" src/lib/kbd.ts | head -22 | sed 's/^/  /'
echo "  ## GalleryScreen.tsx — 28 baris pertama:"
head -28 src/screens/GalleryScreen.tsx | sed 's/^/  /'
echo "  ## GalleryScreen.tsx — kaitan menu/aksi/item:"
grep -nE "contextmenu|ContextMenu|onContextMenu|pointerdown|onPointer|Buka|Ubah|Bagikan|Salin|Hapus|Ganti|Unduh|rename|share|copy|delete" src/screens/GalleryScreen.tsx | head -40 | sed 's/^/  /'
echo "  ## photos.ts — $(wc -l < src/lib/photos.ts) baris; peta export:"
grep -nE "^export" src/lib/photos.ts | head -22 | sed 's/^/  /'
echo "  ## photos.ts — kaitan tangkapan/simpan:"
grep -nE "getUserMedia|MediaRecorder|toBlob|toDataURL|createObjectURL|Blob|download|audio|video|photo|save|simpan" src/lib/photos.ts | head -30 | sed 's/^/  /'
echo "  ## SettingsScreen.tsx — $(wc -l < src/screens/SettingsScreen.tsx) baris; peta:"
grep -nE "^export|<section|<h[1-4]|[Tt]oggle|switch|checkbox|<label|Pengaturan|[Ss]etting" src/screens/SettingsScreen.tsx | head -35 | sed 's/^/  /'
echo "  ## entry (pengimpor app.css):"
grep -rn "app.css" src --include="*.tsx" --include="*.ts" | head -3 | sed 's/^/  /'
echo "  ## kaitan tangkapan repo-wide (di luar photos.ts):"
grep -rnE "getUserMedia|MediaRecorder|toBlob|toDataURL" src | grep -v "^src/lib/photos.ts" | head -14 | sed 's/^/  /'
echo "  ## tail vitest:"
echo "$TEST_TAIL" | tail -5 | sed 's/^/  /'
echo "  =================== AKHIR DIGEST ==================="

# ---------- [7] final ----------
hr
R=$(grep -c "DIPULIHKAN" "$PROV" 2>/dev/null); R=${R:-0}
if [ "$TRC" -eq 0 ] && [ "$BRC" -eq 0 ]; then
  ok "REPARASI SELESAI — pohon sumber kini konsisten dan teruji"
  if [ "$R" -ge 4 ]; then
    echo "    pohon = r95 murni (2.92) — SAMA dengan yang live. Tanpa deploy."
  else
    echo "    $R/4 berkas dipulihkan ke r95 — lihat catatan pemulihan di atas."
  fi
  FINALRC=0
else
  bad "REPARASI BELUM BERSIH — pohon di-auto-restore ke kondisi awal"
  FINALRC=1
fi
echo
echo "LANGKAH BERIKUTNYA:"
echo "  1) KIRIM blok DIGEST di atas ke asisten (utuh, jangan dipotong)."
echo "     Bila butuh lebih detail: cat /root/r97-diag.txt lalu kirim isinya."
echo "  2) Asisten akan menulis r98.sh — fitur lengkap:"
echo "     • Quick Look: tahan foto/video → cincin 1–2,5 dtk; lepas <2,5 dtk →"
echo "       menu klik-kanan; tahan penuh → Quick Look + aksi cepat (Buka,"
echo "       Ubah nama/project, Bagikan, Salin ke papan, dst.)"
echo "     • Simpan Paralel: take foto/video/audio → tersimpan ke internal Ocami"
echo "       DAN/ATAU ter-unduh otomatis ke perangkat (pilihan di Pengaturan)."
echo "     • Keyboard internal kokoh — GBoard/keyboard Android mati total."
echo "     • Pengaturan tinggi keyboard + mode floating (juga keypad angka)."
echo "     • Target versi 2.94 — patch → vitest → build → deploy → verifikasi live."
echo "  3) JANGAN jalankan ulang r97.sh (dasarnya sudah tidak berlaku)."
echo
exit $FINALRC
