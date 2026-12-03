#!/bin/bash
# R72 RESEND — unduh ulang payload R72 bila mirror uguu sudah kedaluwarsa.
# (Mirror uguu berumur ±3 jam; blok instalasi menyimpan salinan lokal di
#  scripts/r72/r72-payload.tgz, jadi skrip ini hanya dibutuhkan bila blok
#  dihapus sebelum dipakai.)
set -e
D="$(cd "$(dirname "$0")" && pwd)"
cd "$D"
echo "== R72 resend: pasang ulang dari cadangan ganda =="
if [ ! -f r72-payload.tgz ]; then
  echo "[BERHENTI JUJUR] r72-payload.tgz tidak ada di $D — minta pengirim membangun ulang."
  exit 1
fi
sha256sum r72-payload.tgz
U="$(curl -fsSL -X POST -F "files[]=@r72-payload.tgz" https://uguu.se/upload.php | sed -n 's/.*"url":[[:space:]]*"\([^"]*\)".*/\1/p' | head -1 | tr -d '\\')"
if [ -z "$U" ]; then echo "[BERHENTI JUJUR] unggah uguu gagal — coba beberapa saat lagi."; exit 1; fi
echo "URL BARU : $U"
echo "SHA256   : $(sha256sum r72-payload.tgz | cut -d' ' -f1)"
echo "Kirim URL itu ke pengirim utk ditukarkan di blok instalasi R72."
