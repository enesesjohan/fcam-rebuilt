#!/usr/bin/env bash
# =====================================================================
#  r98-intel2.sh — INTEL RINGAN untuk r98 (BACA-SAJA, teks polos)
#  Pohon: r95 murni = 2.92. Live TIDAK disentuh.
#  Pemakaian: bash r98-intel2.sh        → bangun potongan (SEKALI)
#             bash r98-intel2.sh N      → cetak potongan N (kirim utuh per pesan)
#             bash r98-intel2.sh cek    → ringkasan
# =====================================================================
REPO="${REPO:-/opt/fcam-rebuilt}"
WORK="${WORK:-/root/r98-intel2}"
OLDDIR="${OLDDIR:-/root/r98-intel/intel}"
SZ="${SZ:-24000}"

md5(){ md5sum "$1" 2>/dev/null | awk '{print $1}'; }
S(){ echo; echo "########## $* ##########"; }
cap(){ head -n "${1:-300}"; }

ranges(){ # $1=berkas $2=pola $3=pad → rentang "a-b" ter-merge
  grep -nE "$2" "$1" 2>/dev/null | cut -d: -f1 | \
  awk -v pad="$3" -v max="$(wc -l < "$1")" '
    { a[NR]=$1; n=NR } END { if(n==0) exit;
      for(i=1;i<=n;i++){ s=a[i]-pad; if(s<1)s=1; e=a[i]+pad; if(e>max)e=max; S[i]=s; E[i]=e }
      cs=S[1]; ce=E[1];
      for(i=2;i<=n;i++){ if(S[i]<=ce+1){ if(E[i]>ce) ce=E[i] } else { print cs"-"ce; cs=S[i]; ce=E[i] } }
      print cs"-"ce }'
}

pr(){ # $1=berkas $2=pola $3=pad $4=cap-baris — cetak rentang dgn nomor baris
  ranges "$1" "$2" "${3:-14}" | head -40 | while IFS= read -r rg; do
    [ -n "$rg" ] || continue
    echo "--- $1 baris $rg ---"
    awk -v a="${rg%%-*}" -v b="${rg##*-}" 'NR>=a&&NR<=b{printf "%5d| %s\n", NR, $0}' "$1"
  done | head -n "${4:-260}"
}

build(){
  cd "$REPO" || exit 1
  mkdir -p "$WORK"; rm -f "$WORK"/p*.txt "$WORK"/.parts "$WORK/all.txt"
  {
    S "A. WC SASARAN"
    wc -l src/lib/quicklook.ts src/components/ContextMenu.tsx src/lib/kbd.ts \
      tests/kbd.test.ts tests/quicklook.test.ts src/screens/GalleryScreen.tsx \
      src/lib/settings.ts src/screens/SettingsScreen.tsx src/lib/photos.ts \
      src/styles/app.css src/screens/CameraScreen.tsx src/camera/useCamera.ts \
      src/components/AudioRecorder.tsx 2>&1
    S "B. src/lib/quicklook.ts — PENUH"; [ -f src/lib/quicklook.ts ] && cat src/lib/quicklook.ts | cap 500 || echo "(tidak ada)"
    S "C. src/components/ContextMenu.tsx — PENUH"; [ -f src/components/ContextMenu.tsx ] && cat src/components/ContextMenu.tsx | cap 400 || echo "(tidak ada)"
    S "D. src/lib/kbd.ts — PENUH (445 baris)"; cat src/lib/kbd.ts
    S "E. tests/kbd.test.ts — PENUH"; [ -f tests/kbd.test.ts ] && cat tests/kbd.test.ts | cap 400 || echo "(tidak ada)"
    S "F. tests/quicklook.test.ts — PENUH"; [ -f tests/quicklook.test.ts ] && cat tests/quicklook.test.ts | cap 400 || echo "(tidak ada)"
    S "G. GalleryScreen.tsx — irisan 150-400 (kartu/tahan/qlk)"; sed -n '150,400p' src/screens/GalleryScreen.tsx
    S "H. GalleryScreen.tsx — rentang ctx/qlk/hold (±22)"
    pr src/screens/GalleryScreen.tsx 'onCtx|CtxItem|ctxMenu|setCtx|qlk|QuickLook|quicklook|longFired|clearHold|holdRef|press|Menu' 22 400
    S "I. settings.ts — irisan 77-300 (antarmuka Settings)"; sed -n '77,300p' src/lib/settings.ts
    S "J. settings.ts — load/save/localStorage (±12)"; pr src/lib/settings.ts 'loadSettings|saveSettings|localStorage|DEFAULTS|APP_VERSION' 12 240
    S "K. SettingsScreen.tsx — 1-60 (impor/props)"; sed -n '1,60p' src/screens/SettingsScreen.tsx
    S "L. SettingsScreen.tsx — contoh seksi pengaturan (±20)"
    pr src/screens/SettingsScreen.tsx '<section|<h[1-4]|sl-toggle|switch|checkbox|<label' 20 260
    S "M. photos.ts — saveDraft (irisan 30-70)"; sed -n '30,70p' src/lib/photos.ts
    S "N. photos.ts — downloadFull/blobForExport/prefetch (irisan 250-290 & 390-435)"
    sed -n '250,290p' src/lib/photos.ts; echo "  ····"; sed -n '390,435p' src/lib/photos.ts
    S "O. photos.ts — importMediaFile (±20)"; pr src/lib/photos.ts 'importMediaFile' 20 160
    S "P. PEMANGGIL saveDraft — semua berkas (±14)"
    grep -rl "saveDraft" src --include='*.ts' --include='*.tsx' 2>/dev/null | while IFS= read -r f; do
      echo; echo ">> berkas: $f"; pr "$f" 'saveDraft' 14 220
    done
    S "Q. AudioRecorder.tsx — region rekam/stop (±12)"
    pr src/components/AudioRecorder.tsx 'MediaRecorder|onstop|stopRec|\.stop\(' 12 200
    S "R. app.css — region kbd/qlk/ctx/key (dari r98-intel bila ada)"
    if [ -f "$OLDDIR/cssregions.txt" ]; then cat "$OLDDIR/cssregions.txt" | cap 420
    else pr src/styles/app.css '\.kbd|\.qlk|\.ctx|\.key|\.keys|\.pin|hold|ring|papan' 12 420; fi
    S "S. PETA grep (dari r98-intel bila ada)"
    if [ -f "$OLDDIR/maps.txt" ]; then cat "$OLDDIR/maps.txt" | cap 320
    else
      grep -rn "installKbd\|textRows\|pinRows" src --include='*.tsx' --include='*.ts' | grep -v '^src/lib/kbd.ts' || true
      grep -rnE "getUserMedia|MediaRecorder|toBlob|showSaveFilePicker" src | head -30 || true
      grep -rn "quicklook" src --include='*.tsx' --include='*.ts' || true
    fi
  } > "$WORK/all.txt" 2>&1

  awk -v SZ="$SZ" -v DIR="$WORK" 'BEGIN{n=1;c=0}
    { L=length($0)+1; if(c>0 && c+L>SZ){n++;c=0} c+=L; print > sprintf("%s/p%02d.txt",DIR,n) }
    END{ print n > sprintf("%s/.parts",DIR) }' "$WORK/all.txt"
  TOTAL=$(cat "$WORK/.parts" 2>/dev/null || echo 1)
  echo "  [OK] intel teks polos :: $WORK/all.txt ($(wc -c < "$WORK/all.txt") byte)"
  echo "  [OK] potongan: $TOTAL berkas (p01.txt …) — masing-masing ≤${SZ} karakter"
  echo
  echo "  Untuk tiap N = 1..$TOTAL :"
  echo "    bash r98-intel2.sh N    → salin SELURUH output, kirim sebagai SATU pesan"
}

print_part(){
  TOTAL=$(cat "$WORK/.parts" 2>/dev/null || echo 0)
  [ "$TOTAL" -eq 0 ] && { echo "belum dibangun — jalankan: bash r98-intel2.sh"; exit 1; }
  n="$1"
  [ "$n" -lt 1 ] || [ "$n" -gt "$TOTAL" ] && { echo "nomor potongan hanya 1..$TOTAL"; exit 1; }
  f="$WORK/p$(printf '%02d' "$n").txt"
  echo "===== AWAL POTONGAN $n/$TOTAL · md5 $(md5 "$f") · kirim UTUH, satu pesan ====="
  cat "$f"
  echo "===== AKHIR POTONGAN $n/$TOTAL ====="
  if [ "$n" -eq "$TOTAL" ]; then echo "SELESAI — semua potongan terkirim. r98.sh menyusul dari asisten."
  else echo "Berikutnya: bash r98-intel2.sh $((n+1))"; fi
}

cd "$REPO" 2>/dev/null || { echo "repo $REPO tidak ditemukan"; exit 1; }
if [ -z "${1:-}" ]; then build
elif [ "$1" = "cek" ]; then echo "dir: $WORK"; ls -l "$WORK" 2>/dev/null | head -12
elif [[ "$1" =~ ^[0-9]+$ ]]; then print_part "$1"
else echo "pemakaian: bash r98-intel2.sh [N | cek]"; fi
