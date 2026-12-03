#!/usr/bin/env bash
# r96-diag - usulan staf: keyboard internal + menu radial tekan-tahan
# HANYA MEMBACA. Tidak mengubah apa pun.
cd /opt/fcam-rebuilt || { echo "[GAGAL] /opt/fcam-rebuilt tidak ditemukan"; exit 1; }
echo "===== r96-diag :: $(date '+%F %T') ====="

echo; echo "===== [0] STATUS R95 (otomatis) ====="
grep -n "APP_VERSION" src/lib/settings.ts | head -2
C=$(grep -c 'importFiles' src/screens/GalleryScreen.tsx 2>/dev/null); echo "-- importFiles di GalleryScreen : ${C:-0} kemunculan"
echo "-- berkas baru r95:"
ls -1 src/lib/syncspeed.ts src/lib/workspaces.ts src/lib/shareinbox.ts tests/r95-lapangan.test.ts 2>&1 | sed 's/^/     /'
C=$(grep -c 'share-inbox' public/sw.js 2>/dev/null); echo "-- sw.js share-inbox : ${C:-0} kemunculan"
grep -n "const VERSION" public/sw.js | head -1
grep -n -i "pindah workspace" src/screens/SettingsScreen.tsx | head -2

echo; echo "===== [1] BERKAS KEYBOARD INTERNAL ====="
grep -rniEl "keyboard|numpad|pinpad|papan ketik|papanKetik" src/ 2>/dev/null | head -12
echo "-- isi src/components:"
ls -1 src/components/ | head -40

echo; echo "===== [2] STRUKTUR KOMPONEN KEYBOARD ====="
for f in $(grep -rniEl "keyboard|numpad|pinpad" src/components src/lib 2>/dev/null | head -5); do
  echo "----- $f -----"
  grep -nE "export |function [A-Za-z]|const [A-Za-z]+ *(=|:)|height|tinggi|show|hide|open|close|setTimeout|transition|position|fixed|bottom|inputMode|readOnly|CustomEvent|dispatch" "$f" | head -32
done

echo; echo "===== [3] PEMICU & PEMAKAIAN KEYBOARD ====="
grep -rn -E "Keyboard|Numpad|Pinpad|PinPad" src/screens/*.tsx src/App.tsx 2>/dev/null | head -35
echo "-- lazy di App.tsx / AuthScreen:"
grep -n "lazy(" src/App.tsx src/screens/AuthScreen.tsx 2>/dev/null | head -8
echo "-- atribut input:"
grep -rn -E "inputMode=|inputmode=|readOnly=|readonly=" src/ 2>/dev/null | head -20

echo; echo "===== [4] CELL GALERI: TEKAN-TAHAN & MENU ====="
echo "----- Cell (baris 145-232) -----"
sed -n '145,232p' src/screens/GalleryScreen.tsx
echo "----- QuickLook (baris 305-348) -----"
sed -n '305,348p' src/screens/GalleryScreen.tsx
echo "----- baris berlabel aksi -----"
grep -n -E "Buka|Ubah nama|Ganti nama|Bagikan|Salin|Bintang|Hapus|Arsip" src/screens/GalleryScreen.tsx | head -40
L=$(grep -n "Salin" src/screens/GalleryScreen.tsx | tail -1 | cut -d: -f1)
if [ -n "$L" ]; then
  A=$((L>50 ? L-50 : 1)); B=$((L+50))
  echo "----- sekitar menu konteks (baris $A-$B) -----"
  sed -n "${A},${B}p" src/screens/GalleryScreen.tsx
fi

echo; echo "===== [5] CSS KEYBOARD ====="
grep -n -iE "keyboard|kb-|\.kb|numpad|pinpad" src/styles/app.css | head -25

echo; echo "===== [6] CAPACITOR / ANDROID ====="
ls capacitor.config.* 2>/dev/null || echo "-- tidak ada capacitor.config (kemungkinan PWA murni)"
head -30 capacitor.config.* 2>/dev/null
ls -d android ios 2>/dev/null || echo "-- tidak ada folder android/ios"

echo; echo "===== [7] JANGKA SettingsScreen (untuk bagian Keyboard baru) ====="
grep -nE "function [A-Za-z]|<section|<h2|<h3|<h4|localStorage" src/screens/SettingsScreen.tsx | head -50

echo; echo "===== selesai r96-diag - kirim seluruh output ini ke asisten ====="
