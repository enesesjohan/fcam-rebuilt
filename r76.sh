#!/usr/bin/env bash
set -u
URL1="https://d.uguu.se/zoWYkXqP.tgz"
URL2="https://h.uguu.se/QHHhBHul.tgz"
SHA="dc7084bb60cb1411b12e440f660efffaf54b274c1b4fcded5a13ddc6bf29ec5c"
D=/opt/fcam-rebuilt/scripts/r76
fail() { echo; echo "BLOK-R76 BERHENTI JUJUR: $*"; echo "Kirim SELURUH output ini ke pengirim."; exit 1; }
[ "$(id -u)" = "0" ] || fail "jalankan sebagai root di VPS."
[ -d /opt/fcam-rebuilt ] || fail "/opt/fcam-rebuilt tidak ada — blok ini utk VPS web, bukan aftek."
mkdir -p "$D" && cd "$D" || fail "cd $D gagal."
echo "== S0: unduh payload R76 (±1,9 MB, mirror ganda) =="
OKD=0
if [ -f r76-payload.tgz ] && echo "$SHA  r76-payload.tgz" | sha256sum -c - >/dev/null 2>&1; then
  echo "[LEWATI] payload lokal sudah ada & sha cocok."; OKD=1
else
  for U in "$URL1" "$URL2"; do
    echo "  -- $U"
    curl -fSL --retry 2 -m 600 "$U" -o r76-payload.tgz 2>/dev/null || { echo "     mirror gagal — coba berikutnya."; continue; }
    if echo "$SHA  r76-payload.tgz" | sha256sum -c - >/dev/null 2>&1; then OKD=1; break; fi
    echo "     sha tidak cocok — coba mirror berikutnya."
  done
fi
[ "$OKD" = "1" ] || fail "kedua mirror gagal / sha tidak cocok — minta unggah ulang."
echo "[OK] payload utuh: sha256 ${SHA:0:16}…"
echo "== S1: ekstrak + jalankan patcher (pasang -> vitest 400 -> build -> deploy -> asap 11) =="
tar xzf r76-payload.tgz || fail "ekstrak payload gagal."
node r76_patch.mjs || fail "patcher berhenti — kirim SEMUA output."
echo
echo "BLOK-R76 SELESAI. Kirim output patcher (STATUS + asap 11 titik) untuk VERDICT R76-web."
echo "PASCA-HIJAU: jalankan BLOK-R76-APK di root@aftek -> APK #4 (kamera native)."
