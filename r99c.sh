#!/usr/bin/env bash
# =====================================================================
#  r99c — perbaiki kegagalan uji "palsu" (salinan cadangan file uji
#         di folder backup/ ikut terbaca vitest), lalu lanjutkan:
#         uji ulang -> build -> deploy -> verifikasi versi live 2.95
#  Jalankan: bash r99c.sh  (boleh dari folder mana saja)
# =====================================================================
set -u
REPO=/opt/fcam-rebuilt
cd "$REPO" || { echo "FATAL: repo $REPO tidak ditemukan."; exit 1; }
URL=https://ocami.alfurqon.or.id

B()   { printf '\n\033[1;36m===== %s =====\033[0m\n' "$*"; }
OK()  { printf '  \033[1;32m[OK]\033[0m %s\n' "$*"; }
ERR() { printf '  \033[1;31m[GAGAL]\033[0m %s\n' "$*"; }

ada_skrip() { node -p "Object.keys(require('./package.json').scripts||{}).includes('$1')" 2>/dev/null | grep -q true; }

B "0. DIAGNOSA"
ls -d backup/*/ 2>/dev/null || echo "  (tidak ada folder backup)"
echo "  File uji aktif di dalam backup (biang masalah kemarin):"
ditemukan=$(find backup -type f \( -name '*.test.*' -o -name '*.spec.*' \) ! -name '*.bak' 2>/dev/null)
if [ -n "$ditemukan" ]; then printf '%s\n' "$ditemukan" | sed 's/^/    /'; else echo "    (tidak ada)"; fi

B "1. NONAKTIFKAN FILE UJI CADANGAN (rename -> .bak)"
n=0
while IFS= read -r f; do
  mv "$f" "$f.bak" && echo "    + $f.bak" && n=$((n+1))
done < <(find backup -type f \( -name '*.test.*' -o -name '*.spec.*' \) ! -name '*.bak' 2>/dev/null)
if [ "$n" -gt 0 ]; then OK "$n file uji cadangan dinonaktifkan (isi cadangan tetap utuh)"; else OK "tidak ada file uji aktif di backup"; fi
sisa=$(find backup -type f \( -name '*.test.*' -o -name '*.spec.*' \) ! -name '*.bak' 2>/dev/null | wc -l)
if [ "$sisa" -ne 0 ]; then ERR "masih ada $sisa file uji aktif di backup"; exit 1; fi
OK "folder backup kini bebas file uji aktif"

B "2. UJI ULANG (sekitar 90 detik)"
if [ -x ./node_modules/.bin/vitest ]; then UJI="./node_modules/.bin/vitest run"; else UJI="npx vitest run"; fi
echo "  perintah: $UJI"
if $UJI > /tmp/r99c-uji.log 2>&1; then
  OK "SEMUA UJI LULUS"
  grep -E "Test Files|Tests" /tmp/r99c-uji.log | tail -n 4 | sed 's/^/    /'
else
  ERR "masih ada uji gagal — 25 baris terakhir (log lengkap: /tmp/r99c-uji.log):"
  tail -n 25 /tmp/r99c-uji.log | sed 's/^/    /'
  exit 1
fi

B "3. BUILD PRODUKSI"
if ada_skrip build; then BUILD="npm run build"; else BUILD="npx vite build"; fi
echo "  perintah: $BUILD"
if $BUILD > /tmp/r99c-build.log 2>&1; then
  OK "build sukses"
  tail -n 5 /tmp/r99c-build.log | sed 's/^/    /'
else
  ERR "build gagal — 25 baris terakhir (log: /tmp/r99c-build.log):"
  tail -n 25 /tmp/r99c-build.log | sed 's/^/    /'
  exit 1
fi

B "4. DEPLOY KE CLOUDFLARE"
if ada_skrip deploy; then DEPLOY="npm run deploy"; else DEPLOY="./node_modules/.bin/wrangler deploy"; fi
echo "  perintah: $DEPLOY"
if $DEPLOY > /tmp/r99c-deploy.log 2>&1; then
  OK "deploy sukses"
  tail -n 12 /tmp/r99c-deploy.log | sed 's/^/    /'
else
  ERR "deploy gagal — 25 baris terakhir (log: /tmp/r99c-deploy.log):"
  tail -n 25 /tmp/r99c-deploy.log | sed 's/^/    /'
  exit 1
fi

B "5. VERIFIKASI VERSI LIVE"
echo "  tunggu 15 detik agar cache menyebar..."; sleep 15
html=$(curl -s --max-time 25 "$URL/")
vh=$(printf '%s' "$html" | grep -oE '2\.9[0-9]' | sort -u | tr '\n' ' ')
[ -n "$vh" ] && echo "  versi di HTML : $vh"
for js in $(printf '%s' "$html" | grep -oE '/assets/[A-Za-z0-9._-]+\.js' | sort -u | head -6); do
  v=$(curl -s --max-time 25 "$URL$js" | grep -oE '2\.9[0-9]' | sort -u | tr '\n' ' ')
  [ -n "$v" ] && echo "  versi di $js : $v"
done
vsw=$(curl -s --max-time 25 "$URL/sw.js" | grep -oE '2\.9[0-9]' | sort -u | tr '\n' ' ')
[ -n "$vsw" ] && echo "  versi di /sw.js : $vsw"

printf '\n'
B "SELESAI — target 2.95"
echo "  Cek di HP (tutup total PWA lalu buka lagi bila masih tampil versi lama):"
echo "   1. Galeri: chip 'Gagal' berupa teks; lencana gagal = ikon seru MERAH;"
echo "      antre = ikon antre KUNING; tersinkron = awan bercentang."
echo "   2. Tombol 'ada pembaruan' tidak lagi menyala terus setelah versi baru."
