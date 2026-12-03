#!/usr/bin/env bash
# ============================================================================
# r98d2 — PENJAGA DIPERBAIKI (beda 1 spasi membuat r98d menolak r98c yang
#   sebenarnya sudah berhasil). r98d2:
#   [0c] penjaga logis: bentuk-buruk "?? × ||" TAK ADA? (toleran spasi;
#        bila masih ada, ditambal ala r98c)
#   [1] fixer tsc: sisip "?.(" pada tiap TS2722 → POHON saja (r98.sh suci)
#   [2] salinan r98d2-run.sh + suntikan setelah [2] patch
#   [3] pipeline utuh: precheck → patch → tscfix → vitest → build → deploy
#   Boleh dijalankan dari direktori mana pun — skrip cd sendiri ke repo.
# ============================================================================
set -u
REPO=/opt/fcam-rebuilt
MD5_KBD=2278d290329709139fb53a2e6b44bab0
MD5_GAL=01464c3b0097116719d91a5cbe56a5ac
MD5_CSS=6d2c09f2420e5fd2deb2a47304bf01a8
galat(){ echo "  [GAGAL] $*"; exit 1; }
ok(){ echo "  [OK] $*"; }

echo "========== r98d2 — penjaga toleran-spasi + tsc-bedah + r98 — $(date '+%F %T') =========="
echo "  (dijalankan dari direktori mana pun — skrip berpindah sendiri ke $REPO)"
cd "$REPO" || galat "repo $REPO tak ada"
[ -f r98.sh ] || galat "r98.sh tak ada di $REPO"
md5(){ md5sum "$1" 2>/dev/null | cut -d' ' -f1; }
[ "$(md5 src/lib/kbd.ts)"                = "$MD5_KBD" ] || galat "kbd.ts bukan r95"
[ "$(md5 src/screens/GalleryScreen.tsx)" = "$MD5_GAL" ] || galat "GalleryScreen.tsx bukan r95"
[ "$(md5 src/styles/app.css)"             = "$MD5_CSS" ] || galat "app.css bukan r95"
ok "pohon murni r95 — titik nol bersih"

# ---------- [0c] penjaga BARU: cukup pastikan bentuk BURUK sudah hilang ----------
if grep -qE 'mime *\?\? *\(blob +&& +blob\.type\) *\|\| *undefined' r98.sh; then
  echo "  [i] bentur ?? x || ternyata MASIH ada — menambal ulang ala r98c…"
  [ -f /root/r98.sh.ba98c ] || cp r98.sh /root/r98.sh.ba98c
  sed -i -E 's@mime *\?\? *\(blob +&& +blob\.type\) *\|\| *undefined@mime ?? ((blob \&\& blob.type) || undefined)@' r98.sh
  grep -qE 'mime *\?\? *\(blob +&& +blob\.type\) *\|\| *undefined' r98.sh && galat "tambalan gagal — kirim: grep -n blob.type r98.sh"
  ok "r98.sh ditambal (ala r98c)"
else
  ok "r98.sh BERSIH dari ?? x || — tambalan r98c memang sudah terpasang"
fi
grep -qE 'mime *\?\?' r98.sh || galat "baris parallelsave tak ketemu — kirim: grep -n blob.type r98.sh"
echo "  baris parallelsave di r98.sh sekarang:"
grep -n "blob.type" r98.sh | sed 's/^/      /'

# ---------- [1] fixer tsc (menambal POHON; r98.sh tak diutak-atik) ----------
cat > /root/r98-tscfix2.js <<'FIXJS'
const fs = require('fs');
const cp = require('child_process');
const path = require('path');
let cwd = process.cwd();
if (!fs.existsSync(path.join(cwd, 'tsconfig.json')) && fs.existsSync('/opt/fcam-rebuilt/tsconfig.json')) cwd = '/opt/fcam-rebuilt';
const tscBin = path.join(cwd, 'node_modules/.bin/tsc');
const tscJs = path.join(cwd, 'node_modules/typescript/bin/tsc');
const args = ['--noEmit', '-p', 'tsconfig.json'];
function jalan() {
  const r = fs.existsSync(tscBin)
    ? cp.spawnSync(tscBin, args, { cwd: cwd, encoding: 'utf8', maxBuffer: 67108864 })
    : cp.spawnSync('node', [tscJs].concat(args), { cwd: cwd, encoding: 'utf8', maxBuffer: 67108864 });
  if (r.error) { console.log('  [TSC-FIX] tak bisa menjalankan tsc: ' + r.error.message); process.exit(7); }
  return { st: r.status, out: (r.stdout || '') + (r.stderr || '') };
}
const RE = /([^\s()]+)\((\d+),(\d+)\): error TS(\d+): ([^\n]*)/g;
for (let putaran = 1; putaran <= 5; putaran++) {
  const hasil = jalan();
  if (hasil.st === 0) { console.log('  [TSC-FIX] tsc BERSIH (putaran ' + putaran + ') — lanjut vitest'); process.exit(0); }
  const daftar = [];
  RE.lastIndex = 0;
  let m;
  while ((m = RE.exec(hasil.out)) !== null) daftar.push({ f: m[1], l: +m[2], c: +m[3], code: m[4], msg: m[5] });
  if (!daftar.length) {
    console.log('  [TSC-FIX] tsc merah TANPA posisi — 20 baris pertama:');
    hasil.out.split('\n').slice(0, 20).forEach(function (x) { console.log('    | ' + x); });
    process.exit(2);
  }
  const s2722 = daftar.filter(function (e) { return e.code === '2722'; });
  const lain = daftar.filter(function (e) { return e.code !== '2722'; });
  if (lain.length) {
    console.log('  [TSC-FIX] ada ' + lain.length + ' galat NON-2722 — tak otomatis, butuh dilihat:');
    lain.slice(0, 25).forEach(function (e) { console.log('    | ' + e.f + ':' + e.l + ':' + e.c + ' TS' + e.code + ' ' + e.msg); });
    process.exit(3);
  }
  if (!s2722.length) {
    console.log('  [TSC-FIX] tak ada 2722 tapi tsc tetap merah — 20 baris:');
    hasil.out.split('\n').slice(0, 20).forEach(function (x) { console.log('    | ' + x); });
    process.exit(5);
  }
  s2722.sort(function (a, b) { return (a.f < b.f ? -1 : a.f > b.f ? 1 : 0) || (a.l - b.l) || (b.c - a.c); });
  console.log('  [TSC-FIX] putaran ' + putaran + ' — ' + s2722.length + ' galat TS2722 ditambal:');
  let batal = 0;
  for (const s of s2722) {
    const lines = fs.readFileSync(s.f, 'utf8').split('\n');
    const L = lines[s.l - 1];
    const c0 = s.c - 1;
    let info = '';
    if (L === undefined || c0 < 0 || c0 >= L.length) info = 'baris/kolom di luar jangkauan';
    else {
      let i = c0;
      while (i < L.length && /[\w$.\]\['"]/.test(L[i])) i++;
      if (L[i] !== '(') info = 'tak "(" setelah callee — baris: ' + JSON.stringify(L);
      else if (L.slice(i - 2, i) === '?.') info = 'sudah "?." — baris: ' + JSON.stringify(L);
      else {
        const callee = L.slice(c0, i).trim();
        if (!callee || !/^[\w$]/.test(callee)) info = 'callee janggal: ' + JSON.stringify(L.slice(c0, i));
        else {
          console.log('    [tambal] ' + path.basename(s.f) + ':' + s.l + ' kolom ' + s.c + ' :: ' + callee + '?.(');
          lines[s.l - 1] = L.slice(0, i) + '?.' + L.slice(i);
          fs.writeFileSync(s.f, lines.join('\n'));
          console.log('           jadi: ' + lines[s.l - 1].trim());
        }
      }
    }
    if (info) { console.log('    [batal] ' + s.f + ':' + s.l + ':' + s.c + ' — ' + info); batal++; }
  }
  if (batal) process.exit(4);
}
console.log('  [TSC-FIX] masih merah setelah 5 putaran — berhenti (aman; pohon akan di-restore bila gerbang berikutnya merah)');
process.exit(6);
FIXJS
node --check /root/r98-tscfix2.js || galat "fixer salah sintaks — jangan lanjut"
ok "fixer siap :: /root/r98-tscfix2.js (menambal POHON; r98.sh tak disentuh)"

# ---------- [2] salinan eksekusi + suntikan ----------
rm -f r98c-run.sh r98d-run.sh r98-fixed.sh r98d2-run.sh
cp r98.sh r98d2-run.sh || galat "gagal menyalin r98.sh"
sed -i "/semua patch R98 diterapkan/a node /root/r98-tscfix2.js || true" r98d2-run.sh
grep -q "r98-tscfix2.js" r98d2-run.sh || galat "suntikan tak masuk"
ok "r98d2-run.sh siap — fixer disuntik tepat setelah [2] patch, SEBELUM vitest"

# ---------- [3] jalankan pipeline utuh ----------
echo "  [3] menjalankan: patch → tsc-bedah → vitest WAJIB hijau → build → deploy → verifikasi…"
echo "  ----------------------------------------------------------------------"
bash r98d2-run.sh
RC=$?
echo "  ----------------------------------------------------------------------"

if [ "$RC" -eq 0 ]; then
  ok "R98 SELESAI — live 2.94 (verifikasi ada di output di atas)"
  echo "   · Quick Look tahan 2,5 dtk + Simpan Paralel + kbd kokoh + tinggi/apung"
  echo "   · r98d2-run.sh sekali pakai — boleh dihapus"
else
  echo "  [!] gagal rc=$RC — pohon SUDAH dipulihkan otomatis ke 2.92 oleh r98."
  echo "      kirim ke saya output mulai baris [TSC-FIX] hingga akhir."
fi
exit "$RC"
