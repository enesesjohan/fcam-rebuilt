// r89b_patch.mjs — koreksi cek bundel di r89-blok.sh (artefak QA R89).
// Alarm ASAP R89 = PALSU: penanda 'selama durasi video' (mesin realtime R89)
// hidup di chunk lazy VideoEditor-*.js, BUKAN di bundel utama (Vite memecah
// kode editor jadi chunk lazy). Patch mengganti blok cek bundel supaya
// memeriksa chunk itu. Idempoten: penanda R89b sudah ada -> keluar 0.
import { readFileSync, writeFileSync, copyFileSync, mkdirSync } from 'node:fs';

const MARK = "R89b: penanda mesin realtime hidup di chunk lazy VideoEditor";
const BLOK = process.argv[2] || 'r89-blok.sh';

// Blok cek bundel LAMA (14 baris — persis seperti yang dikirim di R89):
const OLD = [
"BUNDLE=$(grep -oE 'assets/main-[A-Za-z0-9_-]+\\.js' /tmp/r89-idx.html | head -1)",
"if [ -n \"$BUNDLE\" ]; then",
"  code=$(curl -s -o /tmp/r89-main.js -w '%{http_code}' \"$BASE/$BUNDLE\")",
"  IM=$(curl -sI \"$BASE/$BUNDLE\" | grep -i 'cache-control' | grep -c 'immutable')",
"  V286=$(grep -c '2\\.86' /tmp/r89-main.js)",
"  RT=$(grep -c 'selama durasi video' /tmp/r89-main.js)",
"  if [ \"$code\" = \"200\" ] && [ \"$IM\" -ge 1 ] && [ \"$V286\" -ge 1 ] && [ \"$RT\" -ge 1 ]; then",
"    echo \"  [OK] GET /$BUNDLE + immutable + penanda 2.86 + penanda mesin realtime\"",
"  else",
"    echo \"  [GAGAL] bundel ($code, immutable=$IM, 2.86=$V286, realtime=$RT)\"; GAGAL=1",
"  fi",
"else",
"  echo \"  [GAGAL] bundel entri tidak ditemukan di halaman\"; GAGAL=1",
"fi"
].join('\n');

// Blok cek bundel BARU (R89b — cek chunk VideoEditor + fallback live):
const NEW = [
"BUNDLE=$(grep -oE 'assets/main-[A-Za-z0-9_-]+\\.js' /tmp/r89-idx.html | head -1)",
"if [ -n \"$BUNDLE\" ]; then",
"  code=$(curl -s -o /tmp/r89-main.js -w '%{http_code}' \"$BASE/$BUNDLE\")",
"  IM=$(curl -sI \"$BASE/$BUNDLE\" | grep -i 'cache-control' | grep -c 'immutable')",
"  V286=$(grep -c '2\\.86' /tmp/r89-main.js)",
"  # R89b: penanda mesin realtime hidup di chunk lazy VideoEditor-*.js (kode",
"  # editor terpisah oleh Vite — BUKAN lagi di bundel utama; alarm R89 pertama",
"  # palsu). Nama chunk dari dist lokal (barusan dibangun & dideploy); bila",
"  # tak ada, telusuri live: main -> GalleryScreen -> VideoEditor.",
"  VECHUNK=$(ls \"$BASIS/dist/assets/\"VideoEditor-*.js 2>/dev/null | head -1)",
"  VECHUNK=${VECHUNK##*/}",
"  if [ -z \"$VECHUNK\" ]; then",
"    GAL=$(grep -oE 'GalleryScreen-[A-Za-z0-9_-]+\\.js' /tmp/r89-main.js | head -1)",
"    if [ -n \"$GAL\" ]; then",
"      curl -s -o /tmp/r89-gal.js \"$BASE/assets/$GAL\"",
"      VECHUNK=$(grep -oE 'VideoEditor-[A-Za-z0-9_-]+\\.js' /tmp/r89-gal.js | head -1)",
"    fi",
"  fi",
"  RT=0; VECODE=\"-\"; VEIM=0",
"  if [ -n \"$VECHUNK\" ]; then",
"    VECODE=$(curl -s -o /tmp/r89-ve.js -w '%{http_code}' \"$BASE/assets/$VECHUNK\")",
"    VEIM=$(curl -sI \"$BASE/assets/$VECHUNK\" | grep -i 'cache-control' | grep -c 'immutable')",
"    RT=$(grep -c 'selama durasi video' /tmp/r89-ve.js)",
"  fi",
"  if [ \"$code\" = \"200\" ] && [ \"$IM\" -ge 1 ] && [ \"$V286\" -ge 1 ] && [ \"$VECODE\" = \"200\" ] && [ \"$VEIM\" -ge 1 ] && [ \"$RT\" -ge 1 ]; then",
"    echo \"  [OK] GET /$BUNDLE + immutable + 2.86 · chunk $VECHUNK 200 + immutable + penanda mesin realtime (R89b)\"",
"  else",
"    echo \"  [GAGAL] bundel (main=$code im=$IM 2.86=$V286 · VideoEditor=${VECHUNK:-tidak ketemu} $VECODE im=$VEIM realtime=$RT)\"; GAGAL=1",
"  fi",
"else",
"  echo \"  [GAGAL] bundel entri tidak ditemukan di halaman\"; GAGAL=1",
"fi"
].join('\n');

let src;
try { src = readFileSync(BLOK, 'utf8'); }
catch { console.log(`  STOP: ${BLOK} tidak bisa dibaca`); process.exit(1); }

if (src.includes(MARK)) {
  console.log('  r89-blok.sh: koreksi R89b SUDAH DIPASANG — berkas tidak diubah');
  process.exit(0);
}
const hits = src.split(OLD).length - 1;
if (hits !== 1) {
  console.log(`  STOP jujur: blok cek lama ditemukan ${hits}x (harus tepat 1x) — ${BLOK} berbeda dari salinan yang dikirim; berkas TIDAK diubah`);
  process.exit(1);
}
mkdirSync('scripts/patch-backups', { recursive: true });
copyFileSync(BLOK, 'scripts/patch-backups/r89-blok.sh.r89b');
writeFileSync(BLOK, src.replace(OLD, NEW));
const now = readFileSync(BLOK, 'utf8');
if (!now.includes(MARK) || now.includes(OLD)) {
  copyFileSync('scripts/patch-backups/r89-blok.sh.r89b', BLOK);
  console.log('  VERIFIKASI PASCA-TULIS GAGAL — dipulihkan dari cadangan; tidak ada perubahan');
  process.exit(1);
}
console.log('  r89-blok.sh DIPATCH: cek bundel kini memeriksa chunk VideoEditor-*.js (R89b)');
console.log('  cadangan pra-patch : scripts/patch-backups/r89-blok.sh.r89b');
