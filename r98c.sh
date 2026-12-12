#!/usr/bin/env bash
# ============================================================================
# r98c — AKAR GALAT KETEMU: parallelsave.ts:59 "?? × ||" tanpa kurung.
#   r98c menambal r98.sh DI TEMPAT (cadangan /root/r98.sh.ba98c), lalu
#   menjalankan pipeline utuh lewat salinan r98c-run.sh + uji kilat.
#   Uji r98-lapangan ASLI dipertahankan (77 baris, isi bagus).
# ============================================================================
set -u

REPO=/opt/fcam-rebuilt
MD5_KBD=2278d290329709139fb53a2e6b44bab0
MD5_GAL=01464c3b0097116719d91a5cbe56a5ac
MD5_CSS=6d2c09f2420e5fd2deb2a47304bf01a8

galat(){ echo "  [GAGAL] $*"; exit 1; }
ok(){ echo "  [OK] $*"; }

echo "========== r98c — tambal ?? × || + jalankan r98 — $(date '+%F %T') =========="

cd "$REPO" || galat "repo $REPO tak ada"
[ -f r98.sh ] || galat "r98.sh tak ada di $REPO"

md5(){ md5sum "$1" 2>/dev/null | cut -d" " -f1; }
[ "$(md5 src/lib/kbd.ts)"                = "$MD5_KBD" ] || galat "kbd.ts bukan r95"
[ "$(md5 src/screens/GalleryScreen.tsx)" = "$MD5_GAL" ] || galat "GalleryScreen.tsx bukan r95"
[ "$(md5 src/styles/app.css)"            = "$MD5_CSS" ] || galat "app.css bukan r95"
ok "pohon murni r95 — auto-restore sukses, titik nol bersih"

# ---------- [1] tambal r98.sh di tempat ----------
BURUK='mime ?? (blob && blob.type) || undefined'
BAIK='mime ?? ((blob && blob.type) || undefined)'

if grep -qF "$BAIK" r98.sh && ! grep -qF "$BURUK" r98.sh; then
  ok "r98.sh sudah memuat bentuk benar — lompat ke eksekusi"
else
  N=$(grep -cF "$BURUK" r98.sh || true)
  [ "${N:-0}" -ge 1 ] || galat "pola galat tak ketemu — kirim: grep -n 'blob.type' r98.sh"
  [ -f /root/r98.sh.ba98c ] || cp r98.sh /root/r98.sh.ba98c
  sed -i 's/mime ?? (blob && blob.type) || undefined/mime ?? ((blob \&\& blob.type) || undefined)/' r98.sh
  grep -qF "$BURUK" r98.sh && galat "sisa galat masih ada — kirim: grep -n 'blob.type' r98.sh"
  grep -qF "$BAIK"  r98.sh || galat "bentuk benar tak terpasang"
  ok "r98.sh ditambal · cadangan pra-tambal: /root/r98.sh.ba98c"
fi
echo "      baris terkini di r98.sh:"
grep -n "blob.type" r98.sh | sed 's/^/        /'

# ---------- [2] salinan eksekusi + uji kilat ----------
cp r98.sh r98c-run.sh && chmod +x r98c-run.sh || galat "gagal menyalin"
grep -q "semua patch R98 diterapkan" r98c-run.sh || galat "titik suntik tak ketemu di r98.sh"

K0="echo '  [R98C] uji kilat — koleksi berkas baru (galat transform, bila ada, tercetak):'"
K1="./node_modules/.bin/vitest run tests/r98-lapangan.test.ts 2>&1 | tail -60 || true"
sed -i -e "/semua patch R98 diterapkan/a $K0" -e "/semua patch R98 diterapkan/a $K1" r98c-run.sh
ok "r98c-run.sh siap — uji asli r98-lapangan dipertahankan penuh"

# ---------- [3] jalankan pipeline utuh ----------
echo "  [3] menjalankan: patch → vitest WAJIB hijau → build → deploy → verifikasi…"
echo "  ----------------------------------------------------------------------"
bash r98c-run.sh
RC=$?
echo "  ----------------------------------------------------------------------"

if [ "$RC" -eq 0 ]; then
  ok "R98 SELESAI — verifikasi live 2.94 ada di output di atas"
  echo "   · r98.sh kini benar permanen (pra-tambal: /root/r98.sh.ba98c)"
  echo "   · sw.js mungkin tercetak '24 → 25' — itu cache-buster PWA, bukan galat"
else
  echo "  [!] gagal (rc=$RC) — pohon SUDAH dipulihkan otomatis ke 2.92 oleh r98."
  echo "      blok '[R98C] uji kilat' di atas memuat galat sebenarnya —"
  echo "      kirim ke saya mulai dari baris '[R98C]' sampai akhir output."
fi
exit "$RC"