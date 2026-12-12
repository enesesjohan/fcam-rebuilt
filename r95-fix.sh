#!/usr/bin/env bash
# r95-fix — bug 1 baris di r95.sh: precheck menolak kondisi server yang benar.
# preq = helper cek POSITIF (string wajib ADA). Baris
#   preq 'GS: belum dipatch R95' ... && true
# memakainya untuk cek NEGATIF (string harus TIDAK ada), sehingga saat server
# benar (belum dipatch r95) preq justru meng-set PRE_FAIL dan precheck selalu
# GAGAL. Cek negatif yang benar sudah ada di baris grep tepat di bawahnya,
# jadi baris tersebut cukup dinonaktifkan.
set -u
cd /opt/fcam-rebuilt || { echo '[GAGAL] tidak bisa masuk /opt/fcam-rebuilt'; exit 1; }
TS=$(date +%Y%m%d-%H%M%S)
echo "===== r95-fix :: $TS ====="

# [1] cadangkan r95.sh
cp -a r95.sh "r95.sh.bak-fix-$TS" || { echo '[GAGAL] gagal membuat cadangan r95.sh'; exit 1; }
echo "[OK] [1] cadangan :: r95.sh.bak-fix-$TS"

# [2] parse SELURUH r95.sh tanpa eksekusi (bash -n). Bagian bawah r95.sh
#     (heredoc patch dkk.) belum pernah diverifikasi karena precheck berhenti
#     di atas. Di sini diperiksa semua dulu.
if bash -n r95.sh 2>/tmp/r95fix-n.log; then
  echo "[OK] [2] sintaks r95.sh utuh (bash -n lolos)"
else
  echo "[GAGAL] [2] r95.sh rusak sintaksnya (kemungkinan spasi/newline hilang saat paste):"
  head -5 /tmp/r95fix-n.log
  echo ">>> JANGAN jalankan r95.sh. Kirim blok ini ke asisten (perlu r95.sh baru)."
  exit 1
fi

# [3] nonaktifkan baris bug (hanya di 200 baris pertama = area precheck,
#     jauh di atas heredoc patch)
N=$(sed -n '1,200p' r95.sh | grep -c '^[[:space:]]*preq .*&& true')
if [ "$N" -gt 0 ]; then
  sed -i '1,200s|^\([[:space:]]*preq .*&& true\)|# [r95fix-dinonaktifkan] \1|' r95.sh
  echo "[OK] [3] $N baris bug dinonaktifkan:"
  grep -n 'r95fix-dinonaktifkan' r95.sh
else
  echo "[info] [3] baris bug tidak ketemu (sudah pernah diperbaiki?)"
fi

# [4] validasi ulang setelah edit
if ! bash -n r95.sh 2>>/tmp/r95fix-n.log; then
  echo '[GAGAL] [4] sintaks rusak setelah edit - mengembalikan cadangan'
  cp -a "r95.sh.bak-fix-$TS" r95.sh
  exit 1
fi
if sed -n '1,200p' r95.sh | grep -q '^[[:space:]]*preq .*&& true'; then
  echo '[GAGAL] [4] masih ada baris bug aktif - JANGAN jalankan r95.sh'
  exit 1
fi
echo "[OK] [4] sintaks tetap valid, baris bug bersih"

# [5] jalankan r95.sh sampai selesai - semua gerbangnya tetap berlaku
#     (cadangan -> patch -> build -> gerbang inline-JS -> deploy ->
#     verifikasi live -> auto-restore bila gagal)
echo
echo "===== menjalankan ulang r95.sh ====="
bash r95.sh 2>&1 | tee /tmp/r95fix-run.log
RC=${PIPESTATUS[0]}
echo
echo "===== r95-fix selesai (r95.sh keluar kode $RC) - log: /tmp/r95fix-run.log ====="
echo "Kirim seluruh output di atas ke asisten."