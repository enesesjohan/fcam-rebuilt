#!/bin/bash
# ============================================================================
# BLOK-R83-A — PATCH PWA: "Album Publik + Cache PWA"  (bagian 1 dari 2)
# Pemilik PWA: Z.ai | Eksekusi di VPS: /opt/fcam-rebuilt
#
# ISI (6 suntingan, semuanya kecil dan bedah-exak):
#  [F1 KRITIS] worker/src/share.ts  : photoCols.key "filename" -> "r2_key"
#             (album publik /s/... dan pemilih foto staf mengambil byte media
#              dari gudang memakai NAMA FILE sebagai kunci; kunci asli di
#              gudang = photos/<ws>/<photoId>. Akibatnya SEMUA foto album
#              publik gagal dimuat "Foto tidak tersedia / media_offline".)
#  [F2 PERF  ] public/_headers BARU : /assets/* -> cache-control immutable
#              setahun (nama berkas di-hash vite; run_worker_first berarti
#              worker TIDAK pernah menyentuh /assets/* — _headers satu2nya
#              jalur benar. Hemat round-trip 304 di jaringan sekolah.)
#  [F3 PWA   ] worker/src/branding.ts: manifest dinamis — bila BELUM ada ikon
#              kustom, maskable memakai /icons/maskable-512.png statis (zona
#              aman adaptif Android benar), bukan icon-512 full-bleed.
#  [F4 PWA   ] public/sw.js         : pre-cache + keep maskable-512.png;
#              penanda R83 / v18.
#  [F5 HIGIENI] public/manifest.webmanifest (mati, tak dirujuk HTML, nama
#              usang) dan public/sw.js.r70 (backup ikut ter-deploy!)
#              dikeluarkan dari public/ (backup disimpan di akar).
#  [F6 VERSI ] APP_VERSION 2.79 -> 2.80 (src/lib/settings.ts),
#              package.json 2.0.0 -> 2.80.0.
#
# AMAN: idempoten (marker unik per patch, boleh diulang), tiap pola di-assert
#       ditemukan PERSIS 1x, backup .r83bak otomatis, verifikasi berbasis
#       HITUNGAN EKSAK, TIDAK menyentuh dist/ (dibangun ulang di blok B).
# SETELAH INI: jalankan BLOK-R83-B (uji + deploy).
# ============================================================================
set -u
W="${R83_BASE:-/opt/fcam-rebuilt}"
cd "$W" 2>/dev/null || { echo "FATAL: basis $W tidak ditemukan (override: R83_BASE=/path bash ...)"; exit 1; }
[ -f wrangler.jsonc ] && [ -f package.json ] && [ -f worker/src/index.ts ] || { echo "FATAL: bukan direktori basis proyek"; exit 1; }

echo "== R83-A: patch sumber PWA == $(date -u +%Y-%m-%dT%H:%M:%SZ) =="

# ---------------------------------------------------------------- [1] BACKUP
# (public/sw.js di-backup ke AKAR — file di dalam public/ ikut tersalin ke
#  dist/ oleh vite dan akan ter-deploy, pola yang sama dengan bug sw.js.r70.)
for f in worker/src/share.ts worker/src/branding.ts src/lib/settings.ts package.json; do
  if [ -f "$f" ] && [ ! -f "$f.r83bak" ]; then cp -p "$f" "$f.r83bak"; echo "BACKUP : $f -> $f.r83bak"; fi
done
[ -f public/sw.js ] && [ ! -f sw.js.r83.bak ] && { cp -p public/sw.js sw.js.r83.bak; echo "BACKUP : public/sw.js -> ./sw.js.r83.bak (akar)"; }
[ -f public/manifest.webmanifest ] && [ ! -f manifest.webmanifest.r83bak ] && { cp -p public/manifest.webmanifest manifest.webmanifest.r83bak; echo "BACKUP : public/manifest.webmanifest -> ./manifest.webmanifest.r83bak"; }
[ -f public/sw.js.r70 ] && [ ! -f sw.js.r70.bak ] && { cp -p public/sw.js.r70 sw.js.r70.bak; echo "BACKUP : public/sw.js.r70 -> ./sw.js.r70.bak"; }

# ---------------------------------------------------------------- [2] PATCH
python3 << 'PYEOF'
import pathlib, sys

W = pathlib.Path('.')

def patch(rel, old, new, label, marker):
    """Idempoten lewat MARKER unik di teks baru (bukan pola lama — pola lama
    bisa tetap ada di dalam teks baru, spt kasus penyisipan baris)."""
    s = (W / rel).read_text(encoding='utf-8')
    if marker in s:
        print(f'LEWATI : {label} (sudah dipatch)'); return
    n = s.count(old)
    if n != 1:
        print(f'FATAL  : {label}: pola lama ditemukan {n}x (harus 1x) — JANGAN lanjut, kirim output ini ke Z.ai')
        sys.exit(1)
    (W / rel).write_text(s.replace(old, new, 1), encoding='utf-8')
    print(f'OK     : {label}')

# [F1 KRITIS] album publik: kunci media gudang yang benar
patch('worker/src/share.ts',
      '      "key": "filename",',
      '      "key": "r2_key",   // R83: kunci gudang = photos/<ws>/<id> (bukan filename) — memperbaiki album publik + kandidat staf',
      'F1 share.ts r2_key',
      'R83: kunci gudang = photos/<ws>/<id>')

# [F3 PWA] manifest: maskable statis saat belum ada ikon kustom
patch('worker/src/branding.ts',
      "    const v = b.version;",
      "    const v = b.version;\n    const custom = !!(await c.env.PHOTOS.head(iconKey('512')).catch(() => null)); // R83: ikon kustom terpasang?",
      'F3a branding.ts deteksi ikon kustom',
      'R83: ikon kustom terpasang?')

patch('worker/src/branding.ts',
      """      icons: [
        { src: `/api/branding/icon?size=192&v=${v}`, sizes: '192x192', type: 'image/png' },
        { src: `/api/branding/icon?size=512&v=${v}`, sizes: '512x512', type: 'image/png' },
        { src: `/api/branding/icon?size=512&v=${v}`, sizes: '512x512', type: 'image/png', purpose: 'maskable' },
      ],""",
      """      icons: custom
        ? [
          { src: `/api/branding/icon?size=192&v=${v}`, sizes: '192x192', type: 'image/png' },
          { src: `/api/branding/icon?size=512&v=${v}`, sizes: '512x512', type: 'image/png' },
          { src: `/api/branding/icon?size=512&v=${v}`, sizes: '512x512', type: 'image/png', purpose: 'maskable' },
        ]
        : [ // R83: tanpa ikon kustom -> ikon statis; maskable-512 punya zona aman adaptif yang benar
          { src: '/icons/icon-192.png', sizes: '192x192', type: 'image/png' },
          { src: '/icons/icon-512.png', sizes: '512x512', type: 'image/png' },
          { src: '/icons/maskable-512.png', sizes: '512x512', type: 'image/png', purpose: 'maskable' },
        ],""",
      'F3b branding.ts ikon maskable statis',
      'R83: tanpa ikon kustom')

# [F4 PWA] service worker: penanda R83/v18 + pre-cache maskable
patch('public/sw.js',
      "// Service worker R70 (v17) \u2014 APP SHELL SELALU SEGAR + offline yang rapi.",
      "// Service worker R83 (v18) \u2014 APP SHELL SELALU SEGAR + offline yang rapi.",
      'F4a sw.js penanda versi (komentar)',
      'Service worker R83 (v18)')

patch('public/sw.js',
      "const VERSION = 'v17';",
      "const VERSION = 'v18';",
      'F4b sw.js penanda versi',
      "VERSION = 'v18'")

patch('public/sw.js',
      "for (const ic of ['/icons/icon-192.png', '/icons/icon-512.png']) {",
      "for (const ic of ['/icons/icon-192.png', '/icons/icon-512.png', '/icons/maskable-512.png']) {",
      'F4c sw.js pre-cache maskable',
      "'/icons/maskable-512.png']) {")

patch('public/sw.js',
      "const keep = new Set(['/icons/icon-192.png', '/icons/icon-512.png']);",
      "const keep = new Set(['/icons/icon-192.png', '/icons/icon-512.png', '/icons/maskable-512.png']);",
      'F4d sw.js keep-set maskable',
      "'/icons/maskable-512.png']);")

# [F6 VERSI] naikkan versi tampilan
patch('src/lib/settings.ts',
      "APP_VERSION = '2.79'; // ",
      "APP_VERSION = '2.80'; // R83 (PWA): album publik r2_key + _headers immutable /assets/* + maskable statis + SW v18. ",
      'F6a settings.ts APP_VERSION 2.80',
      "APP_VERSION = '2.80'")

patch('package.json',
      '"version": "2.0.0",',
      '"version": "2.80.0",',
      'F6b package.json versi 2.80.0',
      '"version": "2.80.0"')

print('PATCH SELESAI')
PYEOF
RC=$?
[ $RC -ne 0 ] && { echo; echo "FATAL: patch gagal. JANGAN jalankan blok B. Kirim seluruh output ini ke Z.ai."; exit 1; }

# ---------------------------------------------------------------- [3] _headers baru
cat > public/_headers << 'HDREOF'
# R83 — aset build vite di-hash pada NAMA BERKASnya (main-aBc123.js):
# isi berubah = nama berubah, jadi aman & optimal di-cache setahun tanpa
# revalidasi. Rilis berikutnya cukup mengunduh chunk yang benar-benar berubah
# (vendor ~185 KB biasanya tetap, nol unduhan ulang). HTML & sw.js TETAP
# max-age=0 (harus selalu segar) — aturan ini khusus /assets/*.
/assets/*
  Cache-Control: public, max-age=31536000, immutable
HDREOF
echo "OK     : public/_headers dibuat"

# ---------------------------------------------------------------- [4] HIGIENE public/
rm -f public/manifest.webmanifest public/sw.js.r70
echo "OK     : public/ dibersihkan (manifest.webmanifest, sw.js.r70 — backup di akar)"

# ---------------------------------------------------------------- [5] VERIFIKASI (hitungan eksak)
echo
echo "== VERIFIKASI R83-A (semua harus OK) =="
V=0
chk() { # chk <label> <file> <pola> <jumlah_harus>
  local n; n=$(grep -cF -- "$3" "$2" 2>/dev/null || true)
  [ "$n" = "$4" ] && echo "OK  $1" || { echo "GAGAL $1 (ditemukan ${n}x, harus ${4}x)"; V=1; }
}
chk "F1  share.ts r2_key (1x, filename 0x)" worker/src/share.ts '"key": "r2_key"' 1
chk "F1  share.ts tanpa mapping lama"       worker/src/share.ts '"key": "filename"' 0
chk "F3a branding.ts ikon kustom (1x)"      worker/src/branding.ts 'R83: ikon kustom terpasang?' 1
chk "F3b branding.ts maskable statis (1x)"  worker/src/branding.ts "'/icons/maskable-512.png'" 1
chk "F4  sw.js VERSION v18 (1x)"             public/sw.js "VERSION = 'v18'" 1
chk "F4  sw.js tanpa VERSION v17 (0x)"       public/sw.js "VERSION = 'v17'" 0
chk "F4  sw.js maskable (2x)"               public/sw.js 'maskable-512.png' 2
chk "F2  _headers immutable (1x)"           public/_headers 'immutable' 1
chk "F6a settings 2.80 (1x)"                src/lib/settings.ts "APP_VERSION = '2.80'" 1
chk "F6a settings tanpa 2.79 (0x)"          src/lib/settings.ts "'2.79'" 0
chk "F6b package 2.80.0 (1x)"               package.json '"version": "2.80.0"' 1
[ ! -e public/manifest.webmanifest ] && [ ! -e public/sw.js.r70 ] && echo "OK  F5  public/ bersih" || { echo "GAGAL F5 public/ masih berisi berkas mati"; V=1; }
# peringatan patcher R17 lama (jangan dijalankan ulang tanpa sinkronisasi)
if grep -rq '"key": "filename"' scripts/r17/ 2>/dev/null; then
  echo "PERINGATAN: scripts/r17/ masih memuat mapping lama \"filename\"."
  echo "            JANGAN jalankan ulang patcher R17 — akan mengembalikan bug album. (Informasikan Z.ai bila diperlukan.)"
fi

echo
if [ $V -eq 0 ]; then
  echo "SEMUA VERIFIKASI OK. Lanjutkan: BLOK-R83-B (uji + deploy)."
else
  echo "ADA VERIFIKASI GAGAL — JANGAN deploy. Kirim output ini ke Z.ai."
  exit 1
fi
