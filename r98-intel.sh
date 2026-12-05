#!/usr/bin/env bash
# =====================================================================
#  r98-intel.sh — PENGUMPUL SUMBER UNTUK r98 (BACA-SAJA; tanpa patch, tanpa deploy)
#  Pohon saat ini: r95 murni = 2.92 (pasca r97-repair; 546/546 tes hijau).
#
#  Pemakaian:
#    bash r98-intel.sh      → bangun bundel (jalankan SEKALI)
#    bash r98-intel.sh N     → cetak potongan N → salin UTUH, kirim ke asisten
#    bash r98-intel.sh cek   → ringkasan bundel
#
#  Dikumpulkan (agar r98.sh presisi — anchor + md5 dasar):
#    FULL  : GalleryScreen, CameraScreen, SettingsScreen, quicklook.ts, kbd.ts,
#            settings.ts, photos.ts, ContextMenu, Bar, AudioRecorder,
#            useCamera, App.tsx, tokens.css, 3 berkas uji, package.json,
#            tsconfig.json, vitest.config.ts
#    REGION app.css: blok kbd/qlk/ctx/key/hold + kepala + ekor
#    PETA grep: papan keyboard dirender di mana; kaitan tangkapan/simpan;
#            wiring Quick Look; pemanggil saveDraft
#    MANIFEST md5 semua berkas target (dasar precheck r98)
#  Bundel = tar.gz → base64 (lipat 76 kolom) → potongan ±28.000 byte.
# =====================================================================

REPO="${REPO:-/opt/fcam-rebuilt}"
WORK="${WORK:-/root/r98-intel}"
CHUNK="${CHUNK:-28000}"

FULL_F=(
  src/screens/GalleryScreen.tsx src/screens/CameraScreen.tsx
  src/screens/SettingsScreen.tsx src/lib/quicklook.ts src/lib/kbd.ts
  src/lib/settings.ts src/lib/photos.ts src/components/ContextMenu.tsx
  src/components/Bar.tsx src/components/AudioRecorder.tsx
  src/camera/useCamera.ts src/App.tsx src/styles/tokens.css
  tests/kbd.test.ts tests/quicklook.test.ts tests/r95-lapangan.test.ts
)
FULL_C=(package.json tsconfig.json vitest.config.ts)

md5(){ md5sum "$1" 2>/dev/null | awk '{print $1}'; }

ranges(){ # $1=berkas $2=pola $3=pad → rentang "a-b" ter-merge
  grep -nE "$2" "$1" 2>/dev/null | cut -d: -f1 | \
  awk -v pad="$3" -v max="$(wc -l < "$1")" '
    { a[NR]=$1; n=NR }
    END {
      if (n==0) exit;
      for (i=1;i<=n;i++){ s=a[i]-pad; if(s<1)s=1; e=a[i]+pad; if(e>max)e=max; S[i]=s; E[i]=e }
      cs=S[1]; ce=E[1];
      for (i=2;i<=n;i++){ if (S[i]<=ce+1){ if(E[i]>ce) ce=E[i] } else { print cs"-"ce; cs=S[i]; ce=E[i] } }
      print cs"-"ce
    }'
}

build_bundle(){
  cd "$REPO" || exit 1
  for f in "${FULL_F[@]}"; do
    [ -f "$f" ] || { echo "  -- [HILANG] $f — kirim nama ini ke asisten"; exit 1; }
  done
  mkdir -p "$WORK/intel"

  # ---------- peta grep ----------
  {
    echo "## PETA 1 — pemakai kbd.ts di luar kbd.ts (papan keyboard dirender di mana):"
    grep -rn "installKbd\|textRows\|pinRows\|layoutLabel\|shiftLabel\|PIN_CHARSET\|backspace\|insertText" src --include='*.tsx' --include='*.ts' | grep -v '^src/lib/kbd.ts' || true
    echo; echo "## PETA 2 — kaitan tangkapan & simpan berkas:"
    grep -rnE "getUserMedia|MediaRecorder|toBlob|toDataURL|createObjectURL|showSaveFilePicker|FileReader" src || true
    echo; echo "## PETA 3 — wiring Quick Look / menu konteks:"
    grep -rn "quicklook" src --include='*.tsx' --include='*.ts' || true
    grep -n "CtxItem\|onCtx\|setCtx\|ContextMenu" src/screens/GalleryScreen.tsx | head -50 || true
    echo; echo "## PETA 4 — logika TAHAN & timer (GalleryScreen):"
    grep -n "longFired\|clearHold\|hold\|Hold\|setTimeout\|clearTimeout\|Date.now\|onPointer" src/screens/GalleryScreen.tsx | head -60 || true
    echo; echo "## PETA 5 — pemanggil saveDraft (jalur Simpan Paralel):"
    grep -rn "saveDraft" src || true
    echo; echo "## PETA 6 — API toast/appConfirm:"
    grep -rn "export .*toast\|export .*appConfirm" src/lib src/components 2>/dev/null | head -12 || true
    echo; echo "## wc berkas target:"
    wc -l "${FULL_F[@]}" src/styles/app.css 2>/dev/null
  } > "$WORK/intel/maps.txt" 2>&1

  # ---------- region app.css ----------
  {
    echo "### app.css — 50 baris pertama:"; head -50 src/styles/app.css
    echo; echo "### app.css — 150 baris terakhir:"; tail -150 src/styles/app.css
    echo; echo "### app.css — temuan blok terkait:"
    grep -nE '\.kbd|\.qlk|\.ctx|\.key|\.keys|\.pin|hold|ring|papan' src/styles/app.css | head -90 || true
    echo; echo "### app.css — isi blok (±12 baris per temuan, ter-merge):"
    ranges src/styles/app.css '\.kbd|\.qlk|\.ctx|\.key|\.keys|\.pin|hold|ring|papan' 12 | while IFS= read -r rg; do
      [ -n "$rg" ] || continue
      echo "--- baris $rg ---"
      sed -n "$(printf '%s' "$rg" | tr '-' ',')p" src/styles/app.css
    done
  } > "$WORK/intel/cssregions.txt" 2>&1

  # ---------- manifest md5 (dasar precheck r98) ----------
  {
    echo "# manifest r98-intel — dasar r95 murni — $(date '+%F %T')"
    for f in "${FULL_F[@]}"; do printf '%s  %s\n' "$(md5 "$f")" "$f"; done
    for f in "${FULL_C[@]}"; do [ -f "$f" ] && printf '%s  %s\n' "$(md5 "$f")" "$f"; done
    printf '%s  %s\n' "$(md5 src/styles/app.css)" "src/styles/app.css"
  } > "$WORK/intel/manifest.txt"

  # ---------- bundel ----------
  rm -f "$WORK"/x*.b64 "$WORK/r98-intel.tgz" "$WORK/r98-intel.b64"
  TARARGS=("${FULL_F[@]}")
  for f in "${FULL_C[@]}"; do [ -f "$f" ] && TARARGS+=("$f"); done
  tar czf "$WORK/r98-intel.tgz" -C "$REPO" "${TARARGS[@]}" -C "$WORK" intel \
    || { echo "gagal membundel — kirim pesan ini ke asisten"; exit 1; }
  base64 "$WORK/r98-intel.tgz" | fold -w 76 > "$WORK/r98-intel.b64"
  ( cd "$WORK" && split -b "$CHUNK" -d --additional-suffix=.b64 r98-intel.b64 x )
  TOTAL=$(ls "$WORK"/x*.b64 2>/dev/null | wc -l)
  SZ=$(stat -c%s "$WORK/r98-intel.tgz" 2>/dev/null)

  echo "  [OK] bundel dibangun :: $WORK/r98-intel.tgz (${SZ} byte terkompres)"
  echo "  [OK] potongan: $TOTAL berkas (x00.b64 …) — masing-masing ±${CHUNK} byte base64"
  echo
  echo "  SEKARANG, untuk tiap N = 1..$TOTAL :"
  echo "    bash r98-intel.sh N      lalu salin SELURUH output (termasuk baris"
  echo "    AWAL/AKHIR) dan kirim ke asisten sebagai satu pesan."
  echo
  echo "  Isi potongan = base64 (tampak seperti teks acak) — itu NORMAL;"
  echo "  tempel apa adanya, jangan diedit/dipotong."
}

print_chunk(){
  local n="$1" TOTAL f m
  TOTAL=$(ls "$WORK"/x*.b64 2>/dev/null | wc -l)
  if [ "$TOTAL" -eq 0 ]; then echo "bundel belum dibangun — jalankan dulu: bash r98-intel.sh"; exit 1; fi
  if [ "$n" -lt 1 ] || [ "$n" -gt "$TOTAL" ]; then echo "nomor potongan hanya 1..$TOTAL"; exit 1; fi
  f="$WORK/x$(printf '%02d' $((n-1))).b64"
  m=$(md5 "$f")
  echo "===== AWAL POTONGAN $n/$TOTAL · md5 $m · kirim UTUH ke asisten ====="
  cat "$f"
  echo
  echo "===== AKHIR POTONGAN $n/$TOTAL ====="
  if [ "$n" -eq "$TOTAL" ]; then
    echo "SELESAI — semua potongan terkirim. Tunggu r98.sh dari asisten."
  else
    echo "Berikutnya: bash r98-intel.sh $((n+1))"
  fi
}

show_info(){
  echo "bundel : $WORK/r98-intel.tgz"
  echo "potongan:"; ls -l "$WORK"/x*.b64 2>/dev/null || echo "  (belum dibangun — jalankan: bash r98-intel.sh)"
  [ -f "$WORK/intel/manifest.txt" ] && { echo; echo "manifest:"; cat "$WORK/intel/manifest.txt"; }
}

cd "$REPO" 2>/dev/null || { echo "repo $REPO tidak ditemukan"; exit 1; }
if [ -z "${1:-}" ]; then build_bundle
elif [ "$1" = "cek" ]; then show_info
elif [[ "$1" =~ ^[0-9]+$ ]] && [ "$1" -ge 1 ]; then print_chunk "$1"
else echo "pemakaian: bash r98-intel.sh [N | cek]  (tanpa argumen = bangun bundel)"; fi
