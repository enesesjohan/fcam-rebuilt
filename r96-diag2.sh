#!/usr/bin/env bash
# r96-diag2 - pelengkap r96-diag: isi src/lib/kbd.ts + jangka r96.
# HANYA MEMBACA. Tidak mengubah apa pun.
cd /opt/fcam-rebuilt || { echo "[GAGAL] /opt/fcam-rebuilt tidak ditemukan"; exit 1; }
echo "===== r96-diag2 :: $(date '+%F %T') ====="

echo; echo "===== [1] src/lib/kbd.ts (utuh) ====="
wc -l src/lib/kbd.ts
awk 'NR<=520{printf "%4d| %s\n", NR, $0} NR>520{print "  ...(dipotong 520 baris)"; exit}' src/lib/kbd.ts

echo; echo "===== [2] titik pasang kbd (main/App) ====="
grep -n -i "kbd" src/main.tsx src/App.tsx

echo; echo "===== [3] blok CSS keyboard + animasi kbdIn ====="
sed -n '975,1020p' src/styles/app.css
grep -n -A4 "kbdIn" src/styles/app.css | head -14

echo; echo "===== [4] konstanta & gerbang peek ====="
grep -n -B1 -A3 "PEEK_MS\|PEEK_MENU_MS\|PEEK_MOVE_PX\|PEEK_DRIFT_PX\|function peekAllowed" src/screens/GalleryScreen.tsx | head -40

echo; echo "===== [5] pembangun menu konteks (aksi menu lingkar) ====="
sed -n '1866,1935p' src/screens/GalleryScreen.tsx

echo; echo "===== [6] definisi & render onCtx / peek ====="
grep -n "onCtx\|setPeek\|<ContextMenu\|<QuickLook" src/screens/GalleryScreen.tsx | head -25

echo; echo "===== [7] SettingsScreen: pola bagian + contoh rem sinkron r95 ====="
grep -n "fs-section\|em sinkron\|syncspeed\|autoFocus" src/screens/SettingsScreen.tsx | head -30
L=$(grep -n "em sinkron" src/screens/SettingsScreen.tsx | head -1 | cut -d: -f1)
[ -z "$L" ] && L=$(grep -n "syncspeed" src/screens/SettingsScreen.tsx | head -1 | cut -d: -f1)
if [ -n "$L" ]; then A=$((L>40 ? L-40 : 1)); B=$((L+45)); echo "----- sekitar baris $L (rentang $A-$B) -----"; sed -n "${A},${B}p" src/screens/SettingsScreen.tsx; else echo "(bagian rem sinkron tidak ketemu - kirim baris [7] pertama saja)"; fi

echo; echo "===== [8] semua autoFocus di aplikasi (pemicu race keyboard Android) ====="
grep -rn "autoFocus" src/ | head -25

echo; echo "===== selesai r96-diag2 - kirim seluruh output ke asisten ====="
