#!/usr/bin/env bash
# R21 DIAG-2 - melengkapi DIAG-1 (bagian depan laporan yang terpotong saat penempelan)
set -u
cd /opt/fcam-rebuilt

R=scripts/r21/r21-diag2-report.txt
BASIS_SP=ccb09f38017d22182f149cfb9099405f26c5f70642d7ca3d0ad8046048a58930
BASIS_VAL=a93050e35ddcb7f5c1cbf38e880aa7b8c1c7fdfcb6945b39c9dd15692590650e
BASIS_UP=b32fcec1dcc0fab71b0feb0ffe578066d59879889bf85e0571a05dd7e8a979d4

{
echo '========================================================'
echo ' R21 DIAG-2 - lengkapan DIAG-1'
echo '========================================================'

echo
echo '[A] share.ts LIVE - apiCandidates + apiCandImg (baris 545-612)'
awk 'NR>=545 && NR<=612{printf "%4d\t%s\n", NR, $0}' worker/src/share.ts

echo
echo '[B] sharepages.ts LIVE - baris 1-227 (hanya bila BEDA vs basis)'
HSP=$(sha256sum worker/src/sharepages.ts 2>/dev/null | cut -d' ' -f1)
if [ "$HSP" = "$BASIS_SP" ]; then
  echo 'SHAREPAGES == BASIS ccb09f38 (OK - tidak perlu dump)'
else
  echo "SHAREPAGES BEDA ($HSP) - dump baris 1-227:"
  awk 'NR<=227{printf "%4d\t%s\n", NR, $0}' worker/src/sharepages.ts
fi

echo
echo '[C] VERDIK HASH - dihitung ulang'
HV=$(sha256sum shared/validation.ts 2>/dev/null | cut -d' ' -f1)
HU=$(sha256sum worker/src/uploads.ts 2>/dev/null | cut -d' ' -f1)
if [ "$HV" = "$BASIS_VAL" ]; then echo 'validation.ts  = OK (a93050e3, 117 brs pasca-R20)'; else echo "validation.ts  = BEDA: $HV"; fi
if [ "$HU" = "$BASIS_UP" ]; then echo 'uploads.ts     = OK (b32fcec1, 225 brs pasca-R20)'; else echo "uploads.ts     = BEDA: $HU"; fi
if [ "$HSP" = "$BASIS_SP" ]; then echo 'sharepages.ts  = OK (ccb09f38)'; else echo 'sharepages.ts  = BEDA (dump ada di [B])'; fi
echo 'share.ts       = live tak terprakira (by design R17) - cek jangkar:'
N=$(grep -c 'taken: r.taken == null ? null : Number(r.taken) };' worker/src/share.ts 2>/dev/null || echo 0)
echo "  jumlah baris-map listPhotos+apiCandidates (harap 2): $N"
echo "  R17VERSION: $(grep -o 'r17\.[0-9]*' worker/src/share.ts | head -1)"

echo
echo 'SELESAI - kirim seluruh isi laporan ini kembali.'
} 2>&1 | tee "$R"

echo
echo "Laporan tersimpan: $R"
echo "Bila kepotong saat ditempel, kirim dari berkas dua bagian:"
echo "  sed -n '1,120p' $R   lalu   sed -n '121,\$p' $R"
