#!/usr/bin/env bash
# =====================================================================
#  r100-up2.sh — KIRIM SOURCE VIA WORKER SEMENTARA DI CLOUDFLARE SENDIRI
#  (jalur yang terbukti: wrangler deploy + workers.dev; tanpa pihak ketiga)
#  - Worker BARU terpisah, nama acak + token acak (tanpa token = 404).
#  - Produksi sekolah-lens-v2 TIDAK disentuh (tanpa route/domain/binding).
#  - Jalankan:  bash r100-up2.sh
#  - Pembersihan: r100-up-clean.sh — JALANKAN SETELAH asisten selesai.
# =====================================================================
set -u
REPO=/opt/fcam-rebuilt
WRANGLER="$REPO/node_modules/.bin/wrangler"
[ -x "$WRANGLER" ] || { echo "FATAL: wrangler tidak ada di $WRANGLER"; exit 1; }
command -v node >/dev/null 2>&1 || { echo "FATAL: node tidak ada"; exit 1; }
command -v curl >/dev/null 2>&1 || { echo "FATAL: curl tidak ada"; exit 1; }
cd "$REPO" || { echo "FATAL: repo tidak ada"; exit 1; }

STAGE=$(mktemp -d /tmp/r100up2.XXXXXX) || exit 1
trap 'rm -rf "$STAGE"' EXIT
TDIR=/tmp/r100-worker-deploy
rm -rf "$TDIR"; mkdir -p "$TDIR"

st_file() { # $1=path, $2=nama (opsional)
  local src="$1" nama="${2:-$(basename "$1")}" p total a b dst
  [ -f "$src" ] || { echo "  [LEWATI] $src (tidak ada)"; return 1; }
  total=$(( ($(wc -l < "$src") + 649) / 650 )); [ "$total" -lt 1 ] && total=1
  p=1
  while [ "$p" -le "$total" ]; do
    a=$(( (p-1)*650 + 1 )); b=$(( p*650 ))
    dst="$STAGE/${nama//\//_}$([ "$total" -gt 1 ] && printf -- '-b%s-%s' "$p" "$total").txt"
    if [ "$total" -gt 1 ]; then
      { echo "FILE $src BAGIAN $p/$total baris $a+"; sed -n "${a},${b}p" "$src"; } > "$dst"
    else
      { echo "FILE $src"; cat "$src"; } > "$dst"
    fi
    p=$((p+1))
  done
  return 0
}
st_kutipan() { # $1=path $2=nama $3=dari $4=sampai
  local src="$1" nama="$2" a="$3" b="$4"
  [ -f "$src" ] || { echo "  [LEWATI] $src (tidak ada)"; return 1; }
  { echo "FILE $src KUTIPAN baris $a-$b"; sed -n "${a},${b}p" "$src"; } > "$STAGE/${nama//\//_}-L${a}-${b}.txt"
}
st_peta() { # $1=path $2=nama $3=pola
  local src="$1" nama="$2" pola="$3"
  [ -f "$src" ] || { echo "  [LEWATI] $src (tidak ada)"; return 1; }
  { echo "PETA $src pola: $pola"; grep -n -E "$pola" "$src" || echo "(tidak ada yang cocok)"; } > "$STAGE/${nama//\//_}-peta.txt"
}
st_sekitar() { # $1=path $2=pola $3=nama $4=sebelum $5=sesudah
  local src="$1" pola="$2" nama="$3" pre="$4" post="$5" ln a b
  [ -f "$src" ] || { echo "  [LEWATI] $src (tidak ada)"; return 1; }
  ln=$(grep -n -E -m1 "$pola" "$src" | cut -d: -f1)
  [ -z "$ln" ] && { echo "  [TIDAK KETEMU] '$pola' di $src"; return 1; }
  a=$(( ln > pre ? ln - pre : 1 )); b=$(( ln + post ))
  { echo "FILE $src SEKITAR BARIS $ln (pola: $pola) rentang $a-$b"; sed -n "${a},${b}p" "$src"; } > "$STAGE/${nama//\//_}-sekitar-L$ln.txt"
}

echo "===== 1. SUSUN FILE TEKS ====="
P="$STAGE/00-peta-repo.txt"
{
  echo "PETA REPO /opt/fcam-rebuilt — $(date)"
  echo "-- file + jumlah baris (tanpa cadangan) --"
  find src worker public tests scripts \
    -type d \( -name patch-backups -o -name node_modules -o -name backup \) -prune -o \
    -type f \( -name '*.ts' -o -name '*.tsx' -o -name '*.js' -o -name '*.mjs' -o -name '*.css' -o -name '*.html' \) -print 2>/dev/null | sort |
  while IFS= read -r f; do printf '%6d  %s\n' "$(wc -l < "$f")" "$f"; done
  echo "-- file akar --"
  ls -1 index.html admin.html package.json tsconfig*.json vite.config.ts vitest.config.ts wrangler.toml wrangler.jsonc capacitor.config.ts 2>/dev/null || true
} > "$P"
echo "  [siap] peta repo"

st_file src/App.tsx
st_file src/lib/kbd.ts
st_file src/components/PreCapForm.tsx
st_file src/components/Dialog.tsx
st_file src/components/BottomNav.tsx
st_file src/components/Sidebar.tsx
st_file tests/kbd.test.ts
st_file src/lib/shareinbox.ts
st_file tests/share.test.ts
st_file tests/r95-lapangan.test.ts
st_peta public/sw.js swjs 'share|POST|cache|VERSION|install|activate'
st_sekitar public/sw.js 'share-inbox' swjs-share-inbox 90 120
for f in $(grep -rln 'share_target\|branding' worker 2>/dev/null | head -4); do
  st_file "$f" "worker-$(basename "$f")"
done
st_file src/lib/workspaces.ts
st_kutipan src/screens/SettingsScreen.tsx sets-kepala 1 40
st_peta src/screens/SettingsScreen.tsx sets 'orkspace|indah'
st_sekitar src/screens/SettingsScreen.tsx 'Ganti workspace cepat' sets-ganti 20 200
st_peta src/screens/GalleryScreen.tsx galscr 'importFiles|onUpload|share'
st_sekitar src/screens/GalleryScreen.tsx 'importFiles' galscr-importFiles 60 140
st_kutipan src/lib/settings.ts settings-kepala 1 60
st_peta src/styles/app.css css 'kbd|eyboard|papan'
st_sekitar src/styles/app.css '\.kbd' css-kbd 10 70
st_file index.html
JML=$(ls "$STAGE"/*.txt 2>/dev/null | wc -l)
echo "  total file teks: $JML"
[ "$JML" -ge 15 ] || { echo "FATAL: file terlalu sedikit"; exit 1; }

echo "===== 2. BANGUN WORKER SEMENTARA ====="
rnd() { tr -dc 'a-z0-9' </dev/urandom 2>/dev/null | head -c "$1"; }
TOKEN=$(rnd 24); [ -z "$TOKEN" ] && TOKEN="t$RANDOM$RANDOM$RANDOM"
SUF=$(rnd 6);   [ -z "$SUF" ]   && SUF="$RANDOM"
WNAME="sl-src-tmp-$SUF"
echo "$WNAME" > /tmp/r100-worker.name

ACC=""
for CFG in "$REPO/wrangler.toml" "$REPO/wrangler.jsonc" "$REPO/wrangler.json"; do
  [ -f "$CFG" ] || continue
  L=$(grep -E 'account_id' "$CFG" 2>/dev/null | head -1)
  ACC=$(printf '%s' "$L" | grep -oE '[a-f0-9]{32}' | head -1)
  [ -n "$ACC" ] && break
done

cat > "$TDIR/gen.mjs" <<'EOF'
import { readFileSync, writeFileSync, readdirSync } from 'node:fs';
const [stage, out, token] = process.argv.slice(2);
const files = {};
for (const f of readdirSync(stage).sort()) {
  if (f.endsWith('.txt')) files[f] = readFileSync(stage + '/' + f, 'utf8');
}
const names = Object.keys(files);
if (!names.length) { console.error('tidak ada file .txt di ' + stage); process.exit(1); }
const worker = [
  '// WORKER SEMENTARA r100 — dibuat otomatis, hanya membaca.',
  'const TOKEN = ' + JSON.stringify(token) + ';',
  'const FILES = ' + JSON.stringify(files) + ';',
  'export default {',
  '  async fetch(req) {',
  '    const u = new URL(req.url);',
  '    const p = u.pathname.replace(/^\\/+|\\/+$/g, "");',
  '    if (p !== TOKEN) return new Response("not found", { status: 404 });',
  '    const f = u.searchParams.get("f") || "";',
  '    if (!f) return new Response(Object.keys(FILES).sort().join("\\n") + "\\n", { headers: { "content-type": "text/plain; charset=utf-8", "cache-control": "no-store" } });',
  '    const body = FILES[f];',
  '    if (body === undefined) return new Response("not found", { status: 404 });',
  '    return new Response(body, { headers: { "content-type": "text/plain; charset=utf-8", "cache-control": "no-store" } });',
  '  },',
  '};',
].join('\n');
writeFileSync(out, worker);
console.log('worker dibuat: ' + names.length + ' file, ' + (worker.length / 1024).toFixed(1) + ' KB');
EOF
node "$TDIR/gen.mjs" "$STAGE" "$TDIR/worker.js" "$TOKEN" || { echo "FATAL: gagal membuat worker"; exit 1; }

cat > "$TDIR/wrangler.toml" <<EOF
name = "$WNAME"
main = "worker.js"
compatibility_date = "2024-09-23"
EOF
[ -n "$ACC" ] && printf 'account_id = "%s"\n' "$ACC" >> "$TDIR/wrangler.toml"
echo "  worker: $WNAME (token ${#TOKEN} karakter)"

echo "===== 3. DEPLOY (worker terpisah — produksi tidak disentuh) ====="
( cd "$TDIR" && "$WRANGLER" deploy ) > /tmp/r100-deploy.log 2>&1 || {
  echo "  [GAGAL] deploy — 25 baris terakhir:"
  tail -n 25 /tmp/r100-deploy.log | sed 's/^/    /'
  exit 1
}
grep -E "Uploaded|Deployed|workers\.dev" /tmp/r100-deploy.log | sed 's/^/    /'
BASE=$(grep -oE 'https://[a-z0-9.-]+\.workers\.dev' /tmp/r100-deploy.log | head -1)
[ -z "$BASE" ] && BASE="https://$WNAME.lazismualfurqonlampung.workers.dev"
echo "$BASE/$TOKEN" > /tmp/r100-worker.url
echo "  [OK] worker live: $BASE"

echo "===== 4. UJI AMBIL ====="
UJI=$(curl -sf --max-time 20 "$BASE/$TOKEN?f=00-peta-repo.txt" 2>/dev/null | head -n 2)
if [ -n "$UJI" ]; then
  echo "  [OK] uji ambil sukses — 2 baris pertama peta:"
  printf '    %s\n' "$UJI"
else
  echo "  [!] uji ambil dari server ini gagal — coba buka di browser:"
  echo "      $BASE/$TOKEN?f=00-peta-repo.txt"
fi

echo
echo "===== KIRIM SEMUA BARIS INI KE ASISTEN ====="
echo "BASE: $BASE/$TOKEN"
for f in "$STAGE"/*.txt; do
  echo "  $BASE/$TOKEN?f=$(basename "$f")"
done
echo "============================================"
echo "Setelah asistente konfirmasi semua terambil, jalankan r100-up-clean.sh"
