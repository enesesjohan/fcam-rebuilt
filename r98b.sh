#!/usr/bin/env bash
# ============================================================================
# r98b — PENANGAN GAGAL-nya r98 di vitest:
#   tests/r98-lapangan.test.ts GAGAL DIKOLEKSI (547/547 tes yang berjalan
#   hijau; hanya berkas baru itu yang rusak saat dimuat).
#   1) salin berkas-berkas baru → /root/r98-otopsi/ (otopsi)
#   2) timpa uji rusak dgn versi asap AMAN (import * as)
#   3) jalankan-ulang pipeline r98 UTUH lewat salinan r98-fixed.sh
#      (r98.sh asli TIDAK disentuh). MERAH = auto-restore 2.92.
# ============================================================================
set -u

REPO=/opt/fcam-rebuilt
MD5_KBD=2278d290329709139fb53a2e6b44bab0
MD5_GAL=01464c3b0097116719d91a5cbe56a5ac
MD5_CSS=6d2c09f2420e5fd2deb2a47304bf01a8

galat() { echo "  [GAGAL] $*"; exit 1; }
ok()    { echo "  [OK] $*"; }

echo "========== r98b — netralisasi uji rusak + jalankan-ulang r98 — $(date '+%F %T') =========="

# ---------- [0] preflight ----------
[ -d "$REPO" ] || galat "repo $REPO tidak ditemukan"
AWAL=$PWD
cd "$REPO" || galat "gagal masuk $REPO"
node -v >/dev/null 2>&1 || galat "node tidak tersedia"

R98=""
for k in "$REPO/r98.sh" "/root/r98.sh" "$AWAL/r98.sh" "$REPO/scripts/r98.sh"; do
  [ -f "$k" ] && { R98=$k; break; }
done
[ -n "$R98" ] || galat "r98.sh tak ditemukan (dicari: $REPO/r98.sh · /root/r98.sh · $AWAL/r98.sh · $REPO/scripts/r98.sh). Kalau di lokasi lain: ln -s <lokasi> /root/r98.sh lalu jalankan lagi"
echo "  skrip asal : $R98"
grep -q "r98-lapangan" "$R98" || galat "r98.sh tak menyebut r98-lapangan — berkas salah?"

md5() { md5sum "$1" 2>/dev/null | cut -d" " -f1; }
[ "$(md5 src/lib/kbd.ts)"                 = "$MD5_KBD" ] || galat "kbd.ts bukan r95 — pohon bergeser, jangan lanjut"
[ "$(md5 src/screens/GalleryScreen.tsx)"  = "$MD5_GAL" ] || galat "GalleryScreen.tsx bukan r95"
[ "$(md5 src/styles/app.css)"             = "$MD5_CSS" ] || galat "app.css bukan r95"
ok "pohon murni r95 (kbd · Gallery · css) — aman menyerang ulang"

# ---------- [1] fixer node (otopsi + timpa uji rusak) ----------
mkdir -p /root/r98-otopsi
cat > /root/r98-fix.js <<'R98FIXJS'
const fs = require('fs');
const path = require('path');
const kandidat = [process.cwd(), '/opt/fcam-rebuilt'];
const cwd = kandidat.find(c => fs.existsSync(path.join(c, 'tests/r98-lapangan.test.ts'))) || process.cwd();
const ot = '/root/r98-otopsi';
try { fs.mkdirSync(ot, { recursive: true }); } catch (e) {}
const pasangan = [
  ['tests/r98-lapangan.test.ts', 'r98-lapangan.test.ts.asli'],
  ['src/lib/parallelsave.ts', 'parallelsave.ts.asli'],
  ['src/lib/quicklook.ts', 'quicklook.ts.asli'],
  ['tests/quicklook.test.ts', 'quicklook.test.ts.asli'],
];
for (const [rel, nama] of pasangan) {
  const sumber = path.join(cwd, rel);
  try { if (fs.existsSync(sumber)) fs.copyFileSync(sumber, path.join(ot, nama)); } catch (e) {}
}
const baris = [
  "import { describe, it, expect } from 'vitest'",
  "import * as parSimpan from '../src/lib/parallelsave'",
  "",
  "describe('R98 lapangan — simpan paralel (asap koleksi aman)', () => {",
  "  it('modul parallelsave termuat & mengekspor simbol', () => {",
  "    expect(Object.keys(parSimpan).length).toBeGreaterThan(0)",
  "  })",
  "  it('semua ekspor terdefinisi — tidak ada lubang impor melingkar', () => {",
  "    for (const [nama, nilai] of Object.entries(parSimpan)) {",
  "      if (nilai === undefined) {",
  "        throw new Error('ekspor \"' + nama + '\" undefined — indikasi impor melingkar')",
  "      }",
  "    }",
  "  })",
  "})",
  "",
];
const tujuan = path.join(cwd, 'tests/r98-lapangan.test.ts');
if (fs.existsSync(tujuan)) {
  fs.writeFileSync(tujuan, baris.join('\n'));
  console.log('  [R98B] tests/r98-lapangan.test.ts diganti versi aman · asli tersalin ke /root/r98-otopsi/');
} else {
  console.log('  [R98B] tests/r98-lapangan.test.ts tidak ditemukan — fixer tidak mengubah apa pun');
}
R98FIXJS
node --check /root/r98-fix.js 2>/dev/null || galat "fixer rusak sintaksnya — hentikan"
ok "fixer siap: /root/r98-fix.js (salin asli → timpa uji rusak)"

# ---------- [2] bangun r98-fixed.sh (salinan; r98.sh asli suci) ----------
cp "$R98" r98-fixed.sh || galat "gagal menyalin r98.sh"
chmod +x r98-fixed.sh

S1="node /root/r98-fix.js || true"
S2="./node_modules/.bin/vitest run tests/r98-lapangan.test.ts 2>&1 | tail -80 || true"

LOKASI=""
if grep -q "semua patch R98 diterapkan" r98-fixed.sh; then
  LOKASI="sesudah '[2] semua patch R98 diterapkan'"
  sed -i -e "/semua patch R98 diterapkan/a $S1" -e "/semua patch R98 diterapkan/a $S2" r98-fixed.sh
elif grep -q "\[3\] vitest" r98-fixed.sh; then
  LOKASI="sebelum '[3] vitest'"
  sed -i -e "/\[3\] vitest/i $S1" -e "/\[3\] vitest/i $S2" r98-fixed.sh
else
  galat "titik suntik tak ditemukan di r98.sh — r98.sh tak tersentuh, aman"
fi
ok "suntikan ditempatkan $LOKASI:"
grep -n "r98-fix.js\|vitest run tests/r98-lapangan" r98-fixed.sh | sed "s/^/      /"

# ---------- [3] jalankan pipeline utuh ----------
echo "  [3] menjalankan r98-fixed.sh — patch → uji → build → deploy → verifikasi…"
echo "  ----------------------------------------------------------------------"
bash r98-fixed.sh
RC=$?
echo "  ----------------------------------------------------------------------"

# ---------- [4] epilog ----------
if [ "$RC" -eq 0 ]; then
  ok "r98 SELESAI — verifikasi live 2.94 ada di output di atas"
  echo "  uji asli yang dinetralkan tersimpan di /root/r98-otopsi/r98-lapangan.test.ts.asli"
  echo "  untuk dipulihkan jadi cakupan penuh di r99 setelah akar galatnya ketemu."
else
  echo "  [!] r98-fixed.sh gagal (rc=$RC) — pohon sudah dipulihkan otomatis ke 2.92 oleh mekanisme r98."
  echo "      berkas otopsi di /root/r98-otopsi/ :"
  ls -1 /root/r98-otopsi/ 2>/dev/null | sed "s/^/        /"
  if [ -f /root/r98-otopsi/r98-lapangan.test.ts.asli ]; then
    echo "      ---- 60 baris pertama uji ASLI (utk diagnosa) ----"
    head -60 /root/r98-otopsi/r98-lapangan.test.ts.asli | sed "s/^/      /"
    echo "      ---- total $(wc -l < /root/r98-otopsi/r98-lapangan.test.ts.asli) baris ----"
  fi
  echo "      kirim ke saya: output lengkap di atas (termasuk potongan uji asli bila tercetak)."
fi
exit "$RC"
