#!/usr/bin/env bash
# =====================================================================
#  r100-0 — PENGINTIPAN KODE (READ-ONLY, tidak mengubah apa pun)
#  Data untuk 5 permintaan r100 (target versi 2.96):
#   [1] share foto/video/audio dari galeri Android -> PWA
#   [2] permudah ganti workspace
#   [3] tombol back bertahap (tidak langsung ke kamera)
#   [4] keyboard internal menutupi input "nama kegiatan"
#   [5] tombol "selesai" keyboard menekan menu di belakangnya
#  Jalankan:  bash r100-0.sh
# =====================================================================
set -u
cd /opt/fcam-rebuilt || { echo "FATAL: repo /opt/fcam-rebuilt tidak ada"; exit 1; }
B() { printf '\n===== %s =====\n' "$*"; }

B "A. STRUKTUR"
echo "-- src --"; ls src 2>/dev/null
echo "-- src/screens --"; ls src/screens 2>/dev/null
echo "-- src/components --"; ls src/components 2>/dev/null
echo "-- src/lib --"; ls src/lib 2>/dev/null
echo "-- public --"; ls public 2>/dev/null
echo "-- tests --"; ls tests 2>/dev/null

B "B. MANIFEST + VITE + SW  (untuk [1] share target)"
for f in public/manifest.json public/manifest.webmanifest; do
  [ -f "$f" ] && { echo "--- $f ---"; cat "$f"; }
done
for f in vite.config.ts vite.config.mts vite.config.js; do
  [ -f "$f" ] && { echo "--- $f ---"; cat "$f"; }
done
echo "--- file service worker ---"
find src public -maxdepth 2 \( -iname '*sw*' -o -iname '*worker*' \) 2>/dev/null | head -8
echo "--- registrasi SW & manifest di index.html ---"
grep -n "serviceWorker\|manifest" index.html 2>/dev/null | head -6
grep -rn "serviceWorker" src --include='*.ts' --include='*.tsx' 2>/dev/null | head -6
grep -rn "share_target\|shareTarget" src public index.html 2>/dev/null | head -4

B "C. NAVIGASI & HISTORY  (untuk [3] tombol back)"
grep -rn "react-router" package.json 2>/dev/null | head -3
grep -rn "popstate\|pushState\|replaceState" src --include='*.ts' --include='*.tsx' 2>/dev/null | head -15
for f in src/App.tsx src/main.tsx; do
  [ -f "$f" ] && { echo "--- $f (baris 1-110) ---"; sed -n '1,110p' "$f"; wc -l "$f"; }
done
[ -f src/App.tsx ] && { echo "--- penanda navigasi di App.tsx ---"; grep -n -i "nav\|screen\|route\|history\|back" src/App.tsx | head -40; }

B "D. KEYBOARD INTERNAL  (untuk [4] & [5])"
echo "-- file dengan nama *key* --"; find src -iname '*key*' | head -5
echo "-- file yang menyebut 'keyboard' --"; grep -rln -i "keyboard" src --include='*.tsx' --include='*.ts' | head -8
for f in $(find src -iname '*key*' | head -2); do
  echo "--- $f (maks 120 baris) ---"; sed -n '1,120p' "$f"; wc -l "$f"
  echo "--- penanda penting di $f ---"
  grep -n -i "selesai\|clos\|stopPropagation\|pointer\|readOnly\|inputMode\|blur\|focus\|height\|float" "$f" | head -35
done

B "E. WORKSPACE  (untuk [2])"
grep -rln -i "workspace" src --include='*.tsx' --include='*.ts' | head -10
for f in $(find src -iname '*workspace*' | head -2); do
  echo "--- $f (maks 70 baris) ---"; sed -n '1,70p' "$f"; wc -l "$f"
done
echo "-- alur ganti workspace (grep) --"
grep -rn -i "ganti\|pilih\|switch" src --include='*.tsx' | grep -i "workspace" | head -15

B "F. INPUT NAMA KEGIATAN  (untuk [4])"
grep -rn -i "kegiatan" src --include='*.tsx' --include='*.ts' | head -15
for f in $(grep -rl -i "nama kegiatan" src --include='*.tsx' 2>/dev/null | head -2); do
  echo "--- konteks input di $f ---"
  grep -n -B3 -A12 -i "nama kegiatan" "$f" | head -70
done

B "G. MEKANISMA ANTI-KEYBOARD-SISTEM  (pendukung [4])"
grep -rn "readOnly\|inputMode\|onFocus" src --include='*.tsx' | head -20

printf '\n===== SELESAI — kirim seluruh output ini ke saya =====\n'
