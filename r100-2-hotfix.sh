#!/usr/bin/env bash
# r100-2-hotfix.sh — HOTFIX untuk 2 temuan run r100-1 terakhir (2026-11-29).
#
#  TEMUAN (A) — salah ketik 1 huruf: src/lib/backstack.ts:82 memanggil
#    'konsumiSenyap()' padahal yang dideklarasikan 'konsumsiSenyap'
#    (baris 54). Akibat: tsc menolak -> `npm run deploy` BATAL di tengah
#    jalan -> worker share-audio [1] belum aktif. Sumber salah ketik ada
#    di fragmen r100-1.sh (baris 493) — ikut dibereskan supaya kalau
#    r100-1.sh dijalankan ulang dari awal, bug tidak dilahirkan lagi.
#
#  TEMUAN (B) — 11 uji "merah" PALSU: semuanya dari folder .gh-pak (salinan
#    lama repo untuk push GitHub) yang ikut dipindai vitest. Uji kode asli
#    110 file hijau semua. Perbaikan: vitest.config.ts kini mengabaikan
#    .gh-pak secara permanen + salinan basi dihapus.
#
#  Alur script: koreksi -> tsc -> vitest -> deploy -> push GitHub (up-gh.sh).
#  Idempoten: aman dijalankan berulang (yang sudah benar otomatis SKIP).
set -uo pipefail
cd "$(dirname "$0")"

berhenti() { echo; echo "[GAGAL] $1"; echo "Deploy DIBATALKAN - tidak ada yang ter-deploy dari script ini."; exit 1; }

[ -f package.json ] || berhenti "jalankan dari dalam folder proyek (package.json tidak ditemukan)"

echo "== 1. koreksi salah ketik backstack.ts (akar deploy batal) =="
if [ ! -f src/lib/backstack.ts ]; then berhenti "src/lib/backstack.ts tidak ada"; fi
if grep -q 'konsumiSenyap' src/lib/backstack.ts; then
  sed -i 's/konsumiSenyap/konsumsiSenyap/g' src/lib/backstack.ts
  grep -q 'konsumiSenyap' src/lib/backstack.ts && berhenti "salah ketik masih tersisa"
  echo "   [OK] baris 82: konsumiSenyap -> konsumsiSenyap"
else
  grep -q 'konsumsiSenyap' src/lib/backstack.ts && echo "   [SKIP] sudah benar" || berhenti "pola tak dikenali - periksa manual"
fi

echo "== 2. bereskan sumbernya di r100-1.sh =="
if grep -q 'konsumiSenyap' r100-1.sh 2>/dev/null; then
  sed -i 's/konsumiSenyap/konsumsiSenyap/g' r100-1.sh
  echo "   [OK] fragmen r100-1.sh ikut dikoreksi (run ulang dari awal tak melahirkan bug lagi)"
else
  echo "   [SKIP] r100-1.sh bersih"
fi

echo "== 3. vitest permanen mengabaikan .gh-pak =="
node - <<'NODE' || berhenti "gagal menyunting vitest.config.ts"
const fs = require('fs');
const p = 'vitest.config.ts';
if (!fs.existsSync(p)) { console.error('   [GAGAL] vitest.config.ts tidak ada'); process.exit(1); }
let s = fs.readFileSync(p, 'utf8');
if (s.includes('.gh-pak')) { console.log('   [SKIP] sudah dikecualikan'); process.exit(0); }
if (!s.includes("'scripts/**'")) { console.error('   [GAGAL] pola exclude scripts/** tidak ditemukan - sunting manual'); process.exit(1); }
s = s.replace("'scripts/**'", "'scripts/**', '**/.gh-pak/**'");
fs.writeFileSync(p, s);
console.log("   [OK] '**/.gh-pak/**' ditambahkan ke exclude (salinan push tak mengotori uji lagi)");
NODE

echo "== 4. hapus salinan basi .gh-pak (sumber 11 uji merah palsu) =="
if [ -d .gh-pak ]; then
  rm -rf .gh-pak
  echo "   [OK] dihapus (up-gh.sh membuat yang baru saat push; vitest sudah tak memedulikannya)"
else
  echo "   [SKIP] tidak ada"
fi

echo "== 5. tsc (pintu cepat - sama dengan build) =="
npx tsc --noEmit -p tsconfig.json || berhenti "tsc web masih merah"
npx tsc --noEmit -p worker/tsconfig.json || berhenti "tsc worker masih merah"
echo "   [OK] tsc bersih"

echo "== 6. vitest seluruh suite (sekitar 3 menit) =="
if npx vitest run > .r100-2-uji.log 2>&1; then
  tail -6 .r100-2-uji.log
  echo "   [OK] uji hijau"
else
  tail -30 .r100-2-uji.log
  berhenti "masih ada uji merah - log lengkap: .r100-2-uji.log"
fi

echo "== 7. build + deploy =="
npm run deploy || berhenti "deploy gagal - baca pesan wrangler di atas"
echo "   [OK] deploy selesai - versi 2.96 + share audio + 5 fitur r100 AKTIF"

echo
echo "== 8. push snapshot bersih ke GitHub =="
echo "    (jawab 'y' saat konfirmasi scan rahasia)"
bash up-gh.sh || echo "[PERINGATAN] push tidak jalan - ulangi sendiri: bash up-gh.sh"

echo
echo "[SELESAI] r100 lengkap: [1] share audio  [2] switcher workspace  [3] back bertahap  [4] panel tak menutupi input  [5] 'Selesai' tak menembus"
echo "Sisa kerja manual: rm -rf .r100-frag .r100-2-uji.log  (opsional, hanya merapikan)"
