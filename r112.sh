#!/usr/bin/env bash
# =============================================================================
# R112 — EDITOR VIDEO = OPENREEL  (github.com/Augani/openreel-video, MIT)
#        Keputusan pengguna: "dah pakai openreel saja... ini loh sudah ada
#        project githubnya malah kamu buat yang aneh aneh." Editor video
#        BUILT-IN R109/R110/R111 ("Studio video") DIPENSIUNKAN; diganti
#        aplikasi editor SUNGGUHAN OpenReel (linimasa multi-jalur, teks,
#        transisi, efek, keyframe, musik, ekspor MP4 — 100% di perangkat
#        pemakai via WebCodecs/WebGPU, media tak pernah diunggah — sesuai
#        UU PDP anak) yang dilayani sebagai dist statis di /editor/ dan
#        dibuka sebagai HALAMAN PENUH.
#
#   (1) CABUT editor lama: VideoEditor/VeditStudio/vedit-client/
#       vedit-render/vedit-overlay + 2 ujinya (7 berkas). YANG TETAP:
#       konversi WebM->MP4 (videoeditor.ts), FrameStrip tinjauan,
#       filmstrip/fmtDur (videostudio.ts), dan SELURUH jalur fase 2 —
#       shared/vedit.ts (kontrak timeline JSON v1) + worker/src/vedit.ts
#       (antrean render + node heartbeat) TAK TERSENTUH.
#   (2) KABELAN UI: pil navigasi bawah dapat tombol Editor (ikon
#       clapperboard; redup bila perangkat tanpa WebCodecs), alat video
#       kartu Detail + menu konteks video membuka /editor/ (lib/editorlink,
#       gerbang WebCodecs + toast jujur di perangkat tua).
#   (3) DIST EDITOR DIBANGUN CI, BUKAN DI VPS: build openreel butuh >4 GB
#       RAM (VPS 4 GB OOM teruji) -> workflow GitHub Actions
#       (.github/workflows/editor-build.yml, runner 16 GB) membangun dari
#       commit TERPAKU (editor-dist.sha) lalu menyimpan hasil ke cabang
#       'editor-dist'. Skrip ini mengunduh cabang itu, mencocokkan SHA,
#       mengekstrak ke public/editor/ -> ikut ter-deploy di /editor/.
#       Resep: scripts/editor/* (build, tambalan path+SW bawaan, config
#       vite hemat RAM base relatif, pasca-proses font/kabar/judul/pagar).
#   (4) SW v36: cabang /editor/ SEBELUM cabang navigasi umum — html editor
#       jaringan-dulu (dist segar dari CI tiap buka; offline = salinan
#       cache terakhir), aset dist di-hash cache-dulu (wasm AI ~21 MB
#       unduh sekali per generasi). _headers: COOP+COEP /editor/* (wasm
#       multi-thread butuh cross-origin isolation — sama seperti deployment
#       resmi OpenReel) + immutable /editor/assets/*.
#   (5) Kenaikan versi: paket 2.95->2.96, APP 3.04->3.05, SW v35->v36,
#       kunci versi uji-uji ronde lama ikut dinaikkan. Tanpa migrasi D1
#       (skema tak berubah).
#
# URUTAN BARU: push GitHub DULU (langkah 5) supaya workflow CI ada di
# GitHub, baru unduh dist (langkah 6) — uji logika tetap di depan push
# (tsc + vitest minus uji dist), uji dist setelah ekstrak, deploy PALING
# AKHIR. public/editor/ TIDAK ikut ter-push (artefak build, bukan sumber).
#
# SYARAT: R111 sudah terpasang — pagar langkah 0 memeriksa. Semua berkas
#         ditulis ISI PENUH — idempoten (boleh dijalankan ulang).
# GATE: tsc + vitest merah -> deploy DIBATALKAN otomatis.
# =============================================================================
set -u
cd /opt/fcam-rebuilt 2>/dev/null || cd "$(dirname "$0")" 2>/dev/null || exit 1

DIE(){ echo "   [STOP] $1 — deploy DIBATALKAN"; exit 1; }

echo "== 0. pagar: R111 harus terpasang lebih dulu =="
[ -f tests/r111-capcutfeel.test.ts ] || DIE "R111 belum terpasang — jalankan dulu: bash r111.sh, tunggu selesai, lalu ulangi skrip ini."
[ -f src/components/VeditStudio.tsx ] || DIE "R111 belum terpasang (VeditStudio tak ditemukan) — jalankan dulu: bash r111.sh."
grep -q '"version": "2.95.0"' package.json 2>/dev/null || DIE "Versi paket bukan 2.95.0 (R111) — ini naik-turun berbahaya. Pasang R111 dulu: bash r111.sh."
grep -q "const VERSION = 'v35'" public/sw.js 2>/dev/null || DIE "SW bukan v35 (R111) — pasang R111 dulu: bash r111.sh."
echo "   [OK] R111 terpasang"

echo "== 1. cabut editor built-in lama R109/R110/R111 (7 berkas) =="
rm -f src/components/VideoEditor.tsx src/components/VeditStudio.tsx \
      src/lib/vedit-client.ts src/lib/vedit-render.ts src/lib/vedit-overlay.ts \
      tests/r110-vedit-timeline.test.ts tests/r111-capcutfeel.test.ts
echo "   [OK] editor lama dicabut — jalur fase 2 TETAP (shared/vedit.ts + worker/src/vedit.ts tak tersentuh)"

echo "== 2. tulis ulang berkas R112 (isi penuh — idempoten) =="
mkdir -p src/lib src/components src/screens src/styles public tests .github/workflows scripts/editor

cat > package.json <<'R112EOF'
{
  "name": "sekolah-lens-v2",
  "private": true,
  "version": "2.96.0",
  "type": "module",
  "scripts": {
    "icons": "node scripts/make-icons.mjs",
    "build": "node scripts/make-icons.mjs && tsc --noEmit -p tsconfig.json && tsc --noEmit -p worker/tsconfig.json && vite build",
    "typecheck": "tsc --noEmit -p tsconfig.json && tsc --noEmit -p worker/tsconfig.json",
    "db:migrate": "wrangler d1 migrations apply sekolah-lens-v2 --local",
    "start": "npm run db:migrate && wrangler dev --port 8099 --ip 0.0.0.0",
    "test": "vitest run",
    "deploy": "npm run build && wrangler deploy"
  },
  "dependencies": {
    "idb": "^8.0.0",
    "lucide-react": "^0.460.0",
    "react": "^18.3.1",
    "react-dom": "^18.3.1"
  },
  "devDependencies": {
    "@cloudflare/workers-types": "^4.20250109.0",
    "@types/react": "^18.3.12",
    "@types/react-dom": "^18.3.1",
    "@vitejs/plugin-react": "^4.3.4",
    "typescript": "^5.6.3",
    "vite": "^6.0.0",
    "vitest": "^2.1.8",
    "wrangler": "4.86.0"
  }
}
R112EOF
echo "   [OK] package.json"

cat > .gitignore <<'R112EOF'
node_modules/
dist/
.wrangler/
.dev.vars
.env
*.env
backup/
*.tgz
*.log
.DS_Store

# R112: dist editor OpenReel = artefak build CI (cabang editor-dist), bukan sumber
public/editor/
R112EOF
echo "   [OK] .gitignore"

cat > up-gh.sh <<'R112EOF'
#!/usr/bin/env bash
# up-gh.sh — kemas isi /opt/fcam-rebuilt dan push ke GitHub (tanpa history lama).
# Semua kerja di dalam /opt/fcam-rebuilt saja. Berhenti otomatis kalau ada langkah gagal.
set -euo pipefail

REPO="/opt/fcam-rebuilt"
PACK="$REPO/.gh-pak"

echo "== 1. bersihkan paket lama (kalau ada) =="
rm -rf "$PACK"
mkdir -p "$PACK"

echo "== 2. salin isi repo TANPA history, node_modules, .env, model onnx, kunci pem =="
tar -C "$REPO" -cf - --exclude='./.git' --exclude='*/.git' --exclude='./.gh-pak' --exclude='./node_modules' --exclude='*/node_modules' --exclude='./.env' --exclude='*/.env' --exclude='./.env.*' --exclude='*/.env.*' --exclude='*.onnx' --exclude='*.pem' --exclude='./public/editor' . | tar -C "$PACK" -xf -

echo "== 3. buang file > 20 MB yang lolos, lalu verifikasi =="
find "$PACK" -type f -size +20M -delete
left="$(find "$PACK" -type f -size +50M | wc -l)"
[ "$left" -eq 0 ] || { echo "[GAGAL] masih ada file besar:"; find "$PACK" -type f -size +50M; exit 1; }
echo "    isi paket: $(find "$PACK" -type f | wc -l) file, $(du -sh "$PACK" | cut -f1)"

echo "== 4. scan rahasia — PERIKSA DAFTAR INI DULU DENGAN MATA =="
grep -rniE '(api[_-]?key|secret|token|password|authorization)' --include='*.ts' --include='*.tsx' --include='*.js' --include='*.json' --include='*.toml' --include='*.sql' --include='*.html' "$PACK" | head -30 || true
echo ""
read -rp "Tidak ada rahasia yang berbahaya? Lanjut push? (y/n) " ans
[ "$ans" = "y" ] || { echo "dibatalkan"; exit 0; }

echo "== 5. repo git baru di dalam paket + push =="
git -C "$PACK" init -q -b main
git -C "$PACK" add -A
git -C "$PACK" -c user.name="enesesjohan" -c user.email="enesesjohan@users.noreply.github.com" commit -q -m "source fcam-rebuilt (tanpa history, tanpa aset besar)"
git -C "$PACK" remote add origin git@github.com:enesesjohan/fcam-rebuilt.git
git -C "$PACK" push -f origin main

echo "== 6. jadikan publik agar asisten bisa membaca =="
gh repo edit enesesjohan/fcam-rebuilt --visibility public --accept-visibility-change-consequences

echo ""
echo "[SELESAI] https://github.com/enesesjohan/fcam-rebuilt"
echo "Paket sementara: $PACK (hapus setelah asisten konfirmasi: rm -rf $PACK)"
R112EOF
echo "   [OK] up-gh.sh"

cat > public/sw.js <<'R112EOF'
// Service worker R83 (v18) — APP SHELL SELALU SEGAR + offline yang rapi.
// Latar (laporan lapangan: "PWA offline — UI-nya langsung berantakan"):
//   v16 hanya meng-precache '/' SAAT INSTALASI PERTAMA, dan karena isi sw.js
//   tak pernah berubah antar deploy, browser tak pernah memasang ulang —
//   '/' di cache adalah build dari saat PWA pertama kali dipasang. Akibatnya
//   offline membuka build PURBA (tampilan lama), dan bila aset build lama
//   sudah dibuang browser karena tekanan penyimpanan: LAYAR KOSONG. Fallback
//   navigasi juga selalu '/' (URL /admin offline dibalas aplikasi staf —
//   salah aplikasi) dan respons navigasi sukses tak pernah disimpan, plus
//   URL berquery ('/?slupd=...') ikut menumpuk di cache.
// Cara v17 (prinsip: html baru hanya dipasang bila SEMUA asetnya siap):
//   - shell ('/' dan '/admin') disegarkan: saat install, tiap navigasi sukses
//     (di-throttle 30 menit), dan ketika halaman mengetuk 'refresh-shell';
//   - aset build lama yang tak lagi dirujuk dipangkas (GC), URL berquery
//     tak pernah disimpan;
//   - fallback navigasi PER-PATH: '/admin' -> admin, '/' -> staf, jalur lain
//     (mis. tautan berbagi /s/...) -> halaman offline kecil yang jujur;
//   - hanya /api/branding* (nama/ikon/manifest) yang boleh ter-cache supaya
//     ikon & judul aplikasi tetap benar saat offline. API data tidak pernah.
const VERSION = 'v36'; // R112: EDITOR VIDEO = OPENREEL — aplikasi editor terpisah ala CapCut (github.com/Augani/openreel-video, dist dibangun CI dari commit terpaku) dilayani di /editor/; SW kini menangani /editor/ secara TERPISAH dari shell galeri (html editor jaringan-dulu + aset dist di-hash cache-dulu); editor built-in R109-R111 (Studio video) dipensiunkan. (v35: R111: CENGKERAMAN CAPCUT PASS 2 — Studio video: filmstrip bingkai asli di klip video (decoder kedua terpisah dari pratinjau), tombol PUTAR bulat + tombol TAMBAH (+ lembar Tambah apa?) di kolom kiri linimasa, CUBIT-ZOOM linimasa 24..240 px/dtk dengan titik cubit tetap di waktu yang sama, chip waktu di atas pratinjau, tombol alat bulat, klip teks/takarir jadi PIL ber-ikon, layar hitam pekat — MESIN & KONTRAK timeline JSON v1 TAK BERUBAH. (v34: R110: STUDIO VIDEO JADI TAMPILAN ALA CAPCUT — editor video LAYAR PENUH dengan LINIMASA VISUAL yang bisa diseret (penggaris detik + garis tunjuk merah, jalur VIDEO dengan pegangan potong, jalur TEKS/TAKARIR blok seret-tempeh, jalur BLUR privasi & MUSIK, tempelan-snap ke tepi klip lain, tombol urungkan, lembar Ekspor) — MESIN & KONTRAK TAK BERUBAH: timeline JSON v1, render di HP (mesin realtime) & antrean render server + node heartbeat tetap. (v33: R109: STUDIO VIDEO FASE 1 — editor video tingkat lanjut BUILT-IN (teks/takarir/blur privasi/musik/tanda air, pratinjau WYSIWYG), render di HP staff (mesin realtime) + ANTREAN RENDER SERVER & heartbeat node (jalur fase 2: timeline JSON v1 kontrak bersama, node ThinkPad/ThinkCentre/PC media menarik job lewat koneksi keluar). (v32: R108: kartu Detail DI DEPAN kartu pil kepala galeri (pil z 60->45, di bawah modal z 50 — kaca pil tak lagi menutupi tombol tutup) + tombol tutup kartu Detail pindah ke KANAN tombol panah (Berikutnya) & dibuat MERAH. (v31: R107: fokus Quick Look (kain .ql-scrim + blur isi) + kepala galeri jadi SATU kartu pil melayang berkaca (isi lewat di bawahnya) + cincin menu mengikuti elemen asal (tak yatim) + menu titik-tiga tak menutup kartu + tutup Detail di samping panah kanan & usap-ke-bawah + kepadatan kisi via cubit + meter audio video align tengah. (v30: R106: layer layar tak lagi terjebak di bawah pil (fill backwards) + kartu pilih di depan pil + alat galeri naik ke bar atas + menu klik-kanan ber-cincin & panah penanda item asal
const STATIC = 'sl-static';   // tetap, tanpa versi — disegarkan di tempat, bukan dibuang-buat
const BRAND = 'sl-brand';     // nama/ikon/manifest aplikasi (boleh offline)
const META = 'sl-meta';       // penanda waktu throttle refresh shell
const SHELL_MS = 30 * 60 * 1000;
const SHELLS = ['/', '/admin'];

const assetsOf = (html) => [...html.matchAll(/(?:src|href)="(\/assets\/[^"?]+)"/g)].map((m) => m[1]);
const plain = (u) => new URL(u).pathname; // buang query

async function readMeta(k) { try { const c = await caches.open(META); const r = await c.match(k); return r ? await r.text() : ''; } catch { return ''; } }
async function writeMeta(k, v) { try { const c = await caches.open(META); await c.put(k, new Response(String(v))); } catch { /* */ } }

/** Cari html shell: cache generasi sekarang dulu, lalu generasi lama
 *  (transisi dari v16: bila shell baru belum sempat siap, yang lama tetap
 *  bisa menyelamatkan offline). */
async function matchShell(path) {
  try { const hit = await caches.match(new Request(path), { cacheName: STATIC }); if (hit) return hit; } catch { /* */ }
  for (const k of await caches.keys()) {
    if (!k.startsWith('sl-static')) continue;
    try { const hit = await caches.match(new Request(path), { cacheName: k }); if (hit) return hit; } catch { /* */ }
  }
  return null;
}

/** Segarkan shell: ambil html segar, cache semua asetnya, barulah pasang
 *  html-nya; lalu pangkas aset yatim & URL berquery. Aman dipanggil kapan
 *  pun (best-effort; kegagalan jaringan tidak menghapus apa pun). */
async function refreshShell(force) {
  try {
    const last = Number(await readMeta('shell-at')) || 0;
    if (!force && last && Date.now() - last < SHELL_MS) return;
    const cache = await caches.open(STATIC);
    let gotAny = false;
    for (const path of SHELLS) {
      try {
        const res = await fetch(path, { cache: 'reload' });
        if (!res.ok) continue;
        const clone = res.clone();
        const html = await res.text();
        const urls = assetsOf(html);
        let lengkap = true;
        for (const u of urls) {
          try {
            if (await cache.match(u)) continue;
            const a = await fetch(u, { cache: 'reload' });
            if (a.ok) await cache.put(u, a); else lengkap = false;
          } catch { lengkap = false; }
        }
        // html baru dipasang bila asetnya lengkap; kecuali memang belum ada
        // html sama sekali (shell kosong lebih buruk daripada tak lengkap).
        if (lengkap || !(await cache.match(path))) await cache.put(path, clone);
        if (lengkap) gotAny = true;
      } catch { /* path tak terjangkau saat ini */ }
    }
    // Ikon PWA kecil & stabil — pastikan ter-cache (dipakai manifest/launcher;
    // 404 di server berarti memang tak ada — dilewati diam-diam).
    for (const ic of ['/icons/icon-192.png', '/icons/icon-512.png', '/icons/maskable-512.png']) {
      try {
        if (await cache.match(ic)) continue;
        const r = await fetch(ic, { cache: 'reload' });
        if (r.ok) await cache.put(ic, r);
      } catch { /* */ }
    }
    // Pangkas: aset yang tak dirujuk html mana pun yang ter-cache, plus semua
    // URL berquery. Html lama yang masih ter-cache menjaga asetnya tetap hidup;
    // begitu diganti html baru, aset build lama pensiun di siklus berikutnya.
    const keep = new Set(['/icons/icon-192.png', '/icons/icon-512.png', '/icons/maskable-512.png']);
    for (const path of SHELLS) {
      const h = await cache.match(path);
      if (!h) continue;
      try { for (const u of assetsOf(await h.clone().text())) keep.add(u); } catch { /* */ }
    }
    for (const req of await cache.keys()) {
      const u = new URL(req.url);
      if (u.search) { await cache.delete(req); continue; }
      if (u.pathname.startsWith('/assets/') && !keep.has(u.pathname)) await cache.delete(req);
    }
    if (gotAny) {
      await writeMeta('shell-at', Date.now());
      for (const k of await caches.keys()) if (k.startsWith('sl-static-')) await caches.delete(k); // generasi v16 dkk.
    }
  } catch { /* best effort */ }
}

self.addEventListener('install', (e) => {
  e.waitUntil(refreshShell(true).catch(() => {}).then(() => self.skipWaiting()));
});

self.addEventListener('activate', (e) => {
  e.waitUntil((async () => {
    // Cache generasi lama hanya dibuang BILA shell baru sudah siap — kalau
    // tidak (pasang tepat saat sinyal buruk), cache lama tetap menjadi
    // penyelamat offline sampai refresh berikutnya berhasil.
    if (await caches.match(new Request('/'), { cacheName: STATIC })) {
      for (const k of await caches.keys()) if (k.startsWith('sl-static-')) await caches.delete(k);
    }
    await self.clients.claim();
  })());
});

self.addEventListener('message', (e) => {
  if (e.data && e.data.type === 'refresh-shell') void refreshShell(!!e.data.force);
});

const OFFLINE_PAGE = '<!doctype html><html lang="id"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>Sedang offline</title><style>body{background:#000;color:#F5F5F5;font-family:system-ui,sans-serif;display:grid;place-items:center;min-height:100dvh;margin:0;text-align:center;padding:24px}p{color:#A0A0A0;max-width:30ch}button{margin-top:16px;padding:10px 18px;border-radius:12px;border:1px solid #2A2A2A;background:#141414;color:#F5F5F5;font-size:15px}</style></head><body><div><h2>Tidak dapat memuat halaman ini</h2><p>Halaman ini membutuhkan koneksi internet. Periksa sambungan lalu coba lagi.</p><button onclick="location.reload()">Coba lagi</button></div></body></html>';

self.addEventListener('fetch', (e) => {
  /* r90: jangan intersep halaman & API integrasi SMART */
  try { const __u = new URL(e.request.url); if (__u.pathname === '/smart' || __u.pathname.indexOf('/api/admin/smart') === 0) return; } catch (e) {}

  const req = e.request;
  const url = new URL(req.url);
  // R95: BAGIKAN KE APLIKASI (Android share target) — POST /share-inbox dari
  // galeri Android. Berkas disimpan ke cache kotak-masuk (maks 30), lalu
  // jendela dialihkan ke aplikasi; App membuka galeri dan mengimpornya lewat
  // jalur impor biasa (src/lib/shareinbox.ts). Cache ini BUKAN sl-static-
  // sehingga tak pernah terpangkas oleh activate/GC.
  if (req.method === 'POST' && url.pathname === '/share-inbox') {
    e.respondWith((async () => {
      try {
        const fd = await req.formData();
        const files = [...fd.getAll('media'), ...fd.getAll('file'), ...fd.getAll('files')]
          .filter((f) => f && typeof f === 'object' && f.size > 0).slice(0, 30);
        const c = await caches.open('sl-share-inbox');
        for (const k of await c.keys()) await c.delete(k); // kotak masuk selalu diganti terbaru
        let i = 0;
        for (const f of files) {
          try {
            await c.put('share-' + String(i).padStart(3, '0'), new Response(f, { headers: {
              'content-type': f.type || 'application/octet-stream',
              'x-sl-name': encodeURIComponent(f.name || 'bagikan-' + (i + 1)),
            } }));
            i++;
          } catch (e2) { /* satu berkas gagal (mis. terlalu besar utk cache) — lanjut sisanya */ }
        }
      } catch (e3) { /* tetap buka aplikasi */ }
      return Response.redirect(new URL('/', location.origin).href, 303);
    })());
    return;
  }

  if (req.method !== 'GET' || url.origin !== location.origin) return;

  // /api/*: hanya branding (nama/ikon/manifest) yang boleh offline.
  if (url.pathname.startsWith('/api/')) {
    const isBrand = url.pathname === '/api/branding' || url.pathname === '/api/branding/manifest' || url.pathname === '/api/branding/icon';
    if (!isBrand) return; // API data: selalu jaringan, tak pernah di-cache SW
    e.respondWith((async () => {
      try {
        const ctl = new AbortController();
        const t = setTimeout(() => ctl.abort(), 4000);
        const res = await fetch(req, { signal: ctl.signal });
        clearTimeout(t);
        if (res.ok) { try { const c = await caches.open(BRAND); await c.put(new Request(plain(req.url)), res.clone()); } catch { /* */ } }
        return res;
      } catch {
        try { const hit = await caches.match(new Request(plain(req.url)), { cacheName: BRAND }); if (hit) return hit; } catch { /* */ }
        return Response.error();
      }
    })());
    return;
  }

  // R112: EDITOR VIDEO (OpenReel) di /editor/ — aplikasi TERPISAH dari shell
  // galeri, siklus perbaruiannya sendiri (dist dibangun CI, bukan lewat
  // siklus shell). Cabang ini WAJIB sebelum cabang navigasi umum — kalau
  // tidak, html editor akan tersimpan sebagai shell galeri (salah siklus).
  if (url.pathname === '/editor' || url.pathname.startsWith('/editor/')) {
    e.respondWith((async () => {
      // html editor: jaringan-dulu (tiap buka dapat dist terbaru dari CI);
      // bila offline: salinan cache terakhir — editor tetap bisa dipakai
      // setelah kunjungan pertama. '/editor' & '/editor/' sama-sama kunci
      // '/editor/index.html' (bentuk kanonis yang dilayani hosting).
      const path = url.pathname === '/editor' || url.pathname === '/editor/' ? '/editor/index.html' : url.pathname;
      if (req.mode === 'navigate') {
        try {
          const ctl = new AbortController();
          const t = setTimeout(() => ctl.abort(), 6000);
          const res = await fetch(path, { signal: ctl.signal });
          clearTimeout(t);
          if (res.ok && !url.search) { try { const c = await caches.open(STATIC); await c.put(new Request(path), res.clone()); } catch { /* */ } }
          return res;
        } catch {
          const hit = await matchShell(path);
          if (hit) return hit;
          return new Response(OFFLINE_PAGE, { headers: { 'content-type': 'text/html; charset=utf-8' } });
        }
      }
      // aset editor (wasm AI ~21 MB, chunk di-hash namanya, immutable):
      // cache-dulu — unduh SEKALI per generasi dist, bukan tiap buka.
      const hit = await caches.match(new Request(path));
      if (hit) return hit;
      const res = await fetch(path);
      if (res.ok && !url.search) { try { const c = await caches.open(STATIC); await c.put(new Request(path), res.clone()); } catch { /* */ } }
      return res;
    })());
    return;
  }

  if (req.mode === 'navigate') {
    e.respondWith((async () => {
      try {
        const ctl = new AbortController();
        const t = setTimeout(() => ctl.abort(), 4000);
        const res = await fetch(req, { signal: ctl.signal });
        clearTimeout(t);
        // Simpan salinan html segar (per-path, tanpa query) — supaya fallback
        // offline selalu build yang BARU-BARU INI dibuka, bukan build purba.
        if (res.ok && !url.search && (url.pathname === '/' || url.pathname === '/admin')) {
          try { const c = await caches.open(STATIC); await c.put(new Request(url.pathname), res.clone()); } catch { /* */ }
        }
        void refreshShell(false); // di-throttle di dalam; tak menahan respons
        return res;
      } catch {
        const key = url.pathname === '/admin' ? '/admin' : '/';
        const hit = await matchShell(key);
        if (hit) return hit;
        if (url.pathname === '/') return Response.error();
        return new Response(OFFLINE_PAGE, { headers: { 'content-type': 'text/html; charset=utf-8' } });
      }
    })());
    return;
  }

  // Aset & berkas sama-origin lain: cache-first, isi cache saat online.
  // URL berquery TIDAK PERNAH disimpan (mencegah tumpukan '/?slupd=...').
  e.respondWith((async () => {
    const hit = await caches.match(req);
    if (hit) return hit;
    const res = await fetch(req);
    if (res.ok && !url.search) { try { const c = await caches.open(STATIC); await c.put(new Request(url.pathname), res.clone()); } catch { /* */ } }
    return res;
  })());
});
R112EOF
echo "   [OK] public/sw.js"

cat > public/_headers <<'R112EOF'
# R83 — aset build vite di-hash pada NAMA BERKASnya (main-aBc123.js):
# isi berubah = nama berubah, jadi aman & optimal di-cache setahun tanpa
# revalidasi. Rilis berikutnya cukup mengunduh chunk yang benar-benar berubah
# (vendor ~185 KB biasanya tetap, nol unduhan ulang). HTML & sw.js TETAP
# max-age=0 (harus selalu segar) — aturan ini khusus /assets/*.
/assets/*
  Cache-Control: public, max-age=31536000, immutable

# R112 — editor video (OpenReel) di /editor/: aplikasi WebCodecs/WebGPU butuh
# cross-origin isolation (wasm AI multi-thread pakai SharedArrayBuffer) →
# COOP+COEP, sama seperti deployment resmi OpenReel. Aset dist editor di-hash
# namanya (immutable setahun, seperti /assets/* utama); html editor tetap
# max-age=0 supaya tiap buka dapat dist terbaru dari CI.
/editor/*
  Cross-Origin-Opener-Policy: same-origin
  Cross-Origin-Embedder-Policy: require-corp
  Cross-Origin-Resource-Policy: same-origin

/editor/assets/*
  Cache-Control: public, max-age=31536000, immutable
R112EOF
echo "   [OK] public/_headers"

cat > src/lib/editorlink.ts <<'R112EOF'
// R112 — EDITOR VIDEO OPENREEL: aplikasi editor terpisah (dist dibangun oleh
// workflow GitHub Actions `.github/workflows/editor-build.yml` dari repo
// Augani/openreel-video pada commit terpaku — lihat `editor-dist.sha`) yang
// dilayani di bawah path `/editor/` dan dibuka sebagai HALAMAN PENUH dari
// galeri (alat video, menu konteks) maupun dari pil navigasi bawah.
//
// Kenapa aplikasi terpisah, bukan komponen dalam galeri: OpenReel adalah editor
// utuh (linimasa multi-jalur, transisi, efek, keyframe, ekspor MP4/WebM) yang
// memproses SEMUANYA DI PERANGKAT pemakai lewat WebCodecs/WebGPU — tidak ada
// media yang pernah diunggah untuk diedit (sesuai UU PDP anak). Asetnya
// dibangun sekali oleh CI dan di-cache SW perangkat setelah kunjungan pertama.
//
// Syarat minimum perangkat: WebCodecs (Chrome/Edge 94+, Firefox 130+,
// Safari 16.4+). HP staf yang lebih tua tetap bisa memakai galeri biasa.

/** Apakah perangkat ini sanggup menjalankan OpenReel (butuh WebCodecs)? */
export function openreelSupported(): boolean {
  return typeof window !== 'undefined'
    && typeof (window as unknown as Record<string, unknown>).VideoEncoder !== 'undefined'
    && typeof (window as unknown as Record<string, unknown>).VideoFrame !== 'undefined';
}

/**
 * Buka editor video (halaman penuh `/editor/`). Mengembalikan false bila
 * perangkat belum didukung — pemanggil bertugas memberi tahu pemakainya
 * dengan pesan yang jujur (pemanggil menyiapkan toast).
 */
export function openVideoEditor(): boolean {
  if (!openreelSupported()) return false;
  window.location.href = '/editor/';
  return true;
}
R112EOF
echo "   [OK] src/lib/editorlink.ts"

cat > src/lib/settings.ts <<'R112EOF'
// R98: QUICK LOOK TAHAN 2,5 DTK (cincin progres 1→2,5 dtk; lepas dini = menu klik-kanan; tahan penuh = pratinjau + aksi cepat yang sama dengan menu) + SIMPAN PARALEL (internal Ocami + unduh otomatis ke perangkat — BARU src/lib/parallelsave.ts, kait di saveDraft, pilihan seksi baru Pengaturan) + KEYBOARD KOKOH (inputmode=none dipaksa ulang lewat MutationObserver-atribut + netralisasi pra-fokus pointerdown; type date/time kini non-teks; contenteditable ikut dinetralkan) + TINGGI KEYBOARD & MODE APUNG (localStorage sl.kbdpref; berlaku juga papan angka/PIN; seksi baru Pengaturan). tests/quicklook.test.ts ditulis ulang + BARU tests/r98-lapangan.test.ts. Versi 2.92 → 2.94.
export const APP_VERSION = '3.05'; // R112: EDITOR VIDEO = OPENREEL (github.com/Augani/openreel-video) — aplikasi editor terpisah ala CapCut di /editor/ (dist dibangun CI dari commit terpaku), editor built-in R109-R111 dipensiunkan; jalur fase 2 (timeline JSON v1 + /api/vedit/* + node heartbeat) TETAP disiapkan. n 3.04 -> 3.05. // R111: CENGKERAMAN CAPCUT PASS 2 — Studio video: FILMSTRIP bingkai asli di klip video (decoder kedua terpisah, strip terjangkar ke waktu sumber), tombol PUTAR bulat + tombol TAMBAH (+) di kolom kiri linimasa (lembar Tambah apa? — teks/takarir/musik/blur/tanda air), CUBIT-ZOOM linimasa 24..240 px/dtk dengan titik cubit tetap di waktu yang sama, chip waktu di pratinjau, tombol alat BULAT ala CapCut, klip teks/takarir jadi PIL ber-ikon, layar hitam pekat — MESIN & KONTRAK TAK BERUBAH (timeline JSON v1, drawVeditFrame, renderVeditOnDevice, enqueueVeditRender). n 3.03 -> 3.04. // R110: STUDIO VIDEO TAMPILAN ALA CAPCUT — editor video jadi LAYAR PENUH dengan LINIMASA VISUAL seret-tempeh (penggaris detik, garis tunjuk merah bisa diseret, jalur VIDEO dengan pegangan potong, blok TEKS/TAKARIR geser & ubah panjang, jalur BLUR privasi + MUSIK, tempelan-snap ke tepi klip lain, urungkan 40 langkah, lembar Ekspor pilih render HP/antrean server) — MESIN & KONTRAK fase 1/2 TAK BERUBAH (drawVeditFrame pratinjau=hasil, timeline JSON v1, renderVeditOnDevice + enqueueVeditRender utuh). n 3.02 -> 3.03. // R109: STUDIO VIDEO FASE 1 — editor video tingkat lanjut BUILT-IN (potong + teks + takarir + blur privasi + musik latar + tanda air; pratinjau WYSIWYG memakai mesin lukis yang sama dengan hasil akhir), RENDER DI PERANGKAT staff (mesin realtime universal), + JALUR FASE 2 disiapkan: timeline JSON v1 = kontrak bersama renderer-HP & renderer-server; antrean job render + daftar node + heartbeat (badge online/offline) + claim/result agen node. "Satu editor, satu timeline, dua tempat render." APP_VERSION 3.01 -> 3.02. // R108: DUA PERMINTAAN STAF 2026-12-02 — (1) KARTU PIL KEPALA GALERI SEND-TO-BACK SAAT KARTU DETAIL TERBUKA: z-index .ghead turun 60 -> 45, kini DI BAWAH .modal (z 50) — kaca pil tak lagi MENUTUPI tombol tutup kartu Detail; tetap DI ATAS isi galeri, pil navigasi (z 10) & bilah pilih (z 11); Quick Look (kain .ql-scrim z 70, kartu .qlk z 80), keyboard (z 90) & menu konteks (z 9999) tetap DI ATAS kartu pil. (2) TOMBOL TUTUP KARTU DETAIL pindah ke KANAN tombol panah (Berikutnya) + dibuat MERAH (.dnav.dclose, #e5484d) — dulu di kiri panah & kerap salah ketuk; merah = jelas itu tombol tutup, bukan tombol pindah item. APP_VERSION 3.00 -> 3.01. // R107: DELAPAN PERMINTAAN STAF 2026-12-02 — (1) CINCIN MENU TAK YATIM: cincin+panah penanda menu klik-kanan kini MENGIKUTI elemen asal tiap bingkai (lib/ctxarrow.ts rectsEqual); elemen asal lepas dari DOM (kartu Quick Look ditutup, sel digulir keluar) -> menu + cincin ikut menutup — akar keluhan "shape quicklook ada, tapi isinya sudah nggak ada". (2) MENU VIA TITIK-TIGA TIDAK LAGI MENUTUP KARTU QUICK LOOK — dulu kartu ditutup lebih dulu sehingga cincin NYASAR ke kartu lain di bawah titik tiga ("shapenya masih ada" di tempat yang salah); kini cincin mengelilingi kartu Quick Look itu sendiri. (3) FOKUS QUICK LOOK: saat kartu terbuka seluruh isi galeri di belakangnya di-blur + digelapkan kain .ql-scrim (CSS data-ql di .gal-wrap); gestur tahan-lama tertutup kain -> menu klik-kanan tidak bisa muncul, kartu tak terganggu apa pun. (4) KEPALA GALERI = SATU KARTU PIL MELAYANG BERKACA (pola pil navigasi): baris galeri + baris project/nama project + baris jumlah item + kepadatan kisi sampai pilihan tampilan Rincian digabung jadi SATU kartu yang melayang DI DEPAN isi — konten digulir LEWAT DI BAWAH kacanya (VirtualGrid topPad, padding .tscroll/.dscroll, thead melekat var --thead-top; ukur gheadRef ResizeObserver). (5) METER AUDIO REKAMAN VIDEO: align TENGAH + tinggi/kelangsingan sama dengan tombol Frame (40px). (6) KARTU DETAIL: tombol tutup pindah ke SAMPING KIRI tombol panah kanan ("biar rapi dan tidak berantakan"). (7) KARTU DETAIL: USAP KE BAWAH -> kartu mengikuti jari lalu menutup (dorongan jauh / sentakan cepat — lib/swipeclose.ts teruji). (8) KEPADATAN KISI VIA CUBIT 2 JARI di area grid: dibuka lebar = kolom BERKURANG, disempitkan = kolom BERTAMBAH (lib/gridpinch.ts; VirtualGrid onPinchCols; tekan-lama kartu dibatalkan saat cubit). APP_VERSION 2.99 -> 3.00. // R106: EMPAT PERMINTAAN STAF 2026-12-02 — (1) PIL NAVIGASI TIDAK MENUTUPI PANEL LAGI (akar masalah sebenarnya ditemukan): animasi masuk layar .scr-enter memakai fill-mode `both` dgn keyframe transform sehingga pembungkus layar MEMPERTAHANKAN stacking context permanen — semua layer fixed di dalam layar (modal Saring/Urutkan/Detail z 50, Quick Look z 80, menu konteks z 9999) terjebak DI BAWAH pil navigasi (z 10, saudara .screen); fill diganti `backwards` — visual masuk sama persis, konteks lepas setelah 0,22 dtk, semua layer naik sesuai z-index masing-masing. (2) KARTU PILIH-BANYAK ("N dipilih" + strip aksi) BRING TO FRONT: .selbar diberi z-index di atas pil — selama mode pilih, kartu menutupi pil (bukan sebaliknya). (3) SARING, URUTKAN, PILIH & IMPOR pindah ke BAR ATAS di samping tombol Cari (baris alat .fbar pertama dihapus; panel Saring/Urutkan otomatis di depan pil berkat fix (1); dalam mode pilih: Saring & Urutkan tetap tampil). (4) MENU KLIK-KANAN BER-IDENTITAS: cincin aksen mengelilingi kartu/baris ASAL menu (.ctx-anchor) + panah kecil di tepi menu menunjuk item asalnya (.ctx-arrow; BARU lib/ctxarrow.ts teruji) — menu menempel di tepi item asal bukan di titik jari, jadi "punya siapa" selalu kelihatan. APP_VERSION 2.98 -> 2.99. // R104: LIMA PERMINTAAN PENGGUNA 2026-12-01 — (1) LAYER HITAM DI BAWAH NAV PILL DIHAPUS: .bnav-space keluar dari DOM (dulu selalu terlihat sebagai pita gelap karena berada DI LUAR kontainer gulir); konten kini mengalir sampai tepi bawah layar & TERLIHAT di balik pil transparan, jarak mentok diberikan padding-bottom kontainer gulir (@media <960px) sehingga area gelap baru muncul saat gulir paling bawah. (2) TAB LAYAR PROJECT DIURUTKAN ULANG: Project paling kiri (tab awal), lalu Nama anak, lalu Checklist. (3) QUICK LOOK 1 DETIK: cincin 0,35 dtk, tahan 1 dtk = Quick Look TERBUKA TANPA menu konteks; kartu QL TETAP TERBUKA setelah jari dilepas dan membawa tombol TITIK TIGA (poi .qlk-more) pembuka menu klik-kanan; lepas 0,25-1 dtk = menu klik-kanan langsung (PEEK_TAP_MS); ketukan <0,25 dtk tetap buka Detail; menu konteks ditambah item PILIH (masuk mode pilih-banyak, item ikut terpilih) dan diubah jadi STRIP MENDATAR geser kiri-kanan ikon+label (layar kecil). (4) BARIS AKSI MODAL DETAIL jadi strip geser ikon+label (.dacts pola .selstrip R103). (5) ZOOM TITIK JARI: PinchZoom R104 mengukur ukuran media asli + offset layout (Geom) — koordinat jari dikonversi ke ruang lokal media sehingga pinch/double-tap/roda zoom TEPAT di titik jari (hidung dst), pan-when-zoomed diklem akurat (tepi media tak lepas dari viewport) + ResizeObserver mengukur ulang saat media termuat. tests/quicklook.test.ts & r98-lapangan & pinchzoom.test.ts diperbarui. APP_VERSION 2.97 -> 2.98. // R103: NAV PILL 5 TOMBOL (Galeri-Project-Kamera-Pengaturan-WorkSpace, default Galeri) + IKON STATUS SIMPAN ala WhatsApp (✓✓ perangkat+cloud / awan R2 / server gudang / panah unggah) + kartu Pengaturan dirapikan + strip aksi galeri bergeser + indikator offline pulsing di samping PRO. Sebelumnya R95: "GANTI WORKSPACE + REM SINKRON + BAGIKAN KE OCAMI" (3 permintaan staf lapangan 2026-11-23, tanpa perubahan D1): (A) GANTI WORKSPACE TANPA KELUAR (Pengaturan->Akun): BARU src/lib/workspaces.ts — daftar workspace per HP (localStorage sl.wslist; kode+nama saja, PIN TIDAK PERNAH disimpan); pindah = login senyap workspace tujuan (PIN tujuan ditanya sekali) lalu sesi baru + gerbang perangkat TETAP lolos (registrasi R63 melekat device_id, bukan akun); pengaman anti-bocor: uploadOne menolak draf accountId<>sesi aktif + tombol Pindah menunggu unggahan berjalan selesai; draf lama aman (IndexedDB per-account). (B) REM SINKRONISASI (Pengaturan->Jaringan; localStorage sl.syncspeed): BARU src/lib/syncspeed.ts — Penuh/Sedang (plus-minus 96 KB/s, bongkah 384 KB + jeda antar-item 1,5 dtk)/Lambat (plus-minus 24 KB/s, bongkah 128 KB + jeda 8 dtk)/Berhenti (nol trafik — kick/run berhenti total, antrean aman, banner global ala offline R70); applySpeedCap murni memperketat uploadPlan R81/R86; putChunked stopCheck -> SyncPausedError -> item kembali ke antrean UTUH; setSpeedKick -> rem dilepas langsung lanjut. (C) BAGIKAN KE OCAMI (Android share target): manifest /api/branding/manifest + share_target (POST /share-inbox multipart, media image/*+video/*); sw.js v+1 menangkap POST -> simpan cache sl-share-inbox (maks 30, kunci share-000.., nama di header x-sl-name) -> redirect 303 ke '/'; BARU src/lib/shareinbox.ts; App.tsx deteksi kotak masuk -> buka Galeri; GalleryScreen onUpload direfaktor jadi importFiles (dipakai 2 pintu) -> jalur impor lama utuh (HEIC R52, kompresi video R40, review penamaan). Versi 2.91 -> 2.92. SW naik versi (share handler). BARU tests/r95-lapangan.test.ts. // R94: HOTFIX admin SMART — string confirm terpotong baris di JS inline (SyntaxError) mematikan SEMUA tombol tab SMART; + gerbang scripts/check-inline-js.mjs (pra-deploy & live). R90: "SAMPAH FOTO + EKSPOR XLSX" (paritas ocami — audit #3 2026-11-20: dua fitur kategori-B yang benar-benar hilang; verdict "login_events/audit log TIDAK" ternyata false negative — tabel login_log & audit_events sudah ada & terpakai). (A) SAMPAH (soft delete): D1 0020 photos.archived 0|1 (additif, DEFAULT 0 — tak ada foto lama yang berubah); PATCH /api/photos/:id menerima archived (pola starred R50); trigger photos_upd otomatis menulis photo_changes sehingga SEMUA perangkat menyembunyikan/memulihkan bersamaan (feed membawa archived); GET /api/photos ?archived=1 untuk tampilan Sampah; klien: PhotoRec.archived + mergeRemote hasArchived (pola hasStarred R50) + setArchived/bulkArchive (pola toggleStar/bulkStar R50) + galeri: chip Saring → Sampah, banner Sampah, menu konteks (Masukkan ke Sampah / Pulihkan / Hapus permanen), tombol arsip di Detail, tombol massal di mode Pilih; item sampah tetap tersimpan (berkas + kuota utuh), dikecualikan dari kolase/potong latar/hitungan folder/tautan folder. (B) EKSPOR XLSX: BARU src/lib/xlsx.ts — pembangun .xlsx SUNGGUHAN tanpa dependensi baru (wadah ZIP dipakai ulang dari zip.ts; inline string + angka + kepala tebal via styles.xml + lebar kolom) — dipasang di dasbor admin (laporan workspace + percobaan masuk) berdampingan dengan CSV R51. BARU tests/r90-sampah.test.ts + tests/r90-xlsx.test.ts. Versi 2.86 → 2.87. Tanpa perubahan manifest/ikon/SW/scope. R89: "SUNTING VIDEO DI SEMUA PERANGKAT" (permintaan 2026-11-18: "kasih fitur edit video seperti rotate/cropping seperti foto editor" — fitur R41 TERNYATA sudah ada lengkap: putar/balik/luruskan/pangkas rasio/warna/ukuran, tapi menu R57 disembunyikan TOTAL bila probe H.264 WebCodecs format 'avc' gagal; banyak enkoder hardware Android hanya menerima 'annexb' → pengguna tak pernah melihat fiturnya). FIX 3 LAPIS: (1) probe 'avc'→'annexb' + konversi murni Annex-B→AVCC (splitAnnexbNalus/annexbSampleToAvcc/buildAvcC/avccFromAnnexbSamples — avcC dirakit dari SPS/PPS in-band keyframe) sehingga jalur cepat WebCodecs terbuka di lebih banyak perangkat; (2) BARU encodeVideoEditRealtime — mesin MediaRecorder: canvas.captureStream(30) + suara via MediaElementSource→MediaStreamDestination (tak terdengar keras), mime dinegosiasi MP4→WebM, proses ± selama durasi video, DIBATALKAN lewat AbortSignal — editor jalan di perangkat TANPA WebCodecs sekalipun; (3) menu Sunting video (strip ikon + menu konteks + panel) tampil bila ada salah satu mesin — penyembunyian total R57 dicabut; konversi WebM→MP4 digerbangkan recorderMp4Supported; tombol BATAL tampil saat menyandi (kedua mesin); saveEditedVideo sadar-mime (ekstensi .webm + PhotoRec.mime untuk badge R58). BARU tests/r89-videoedit.test.ts (25 uji). Tanpa perubahan manifest/ikon/SW/scope. R88: "WYSIWYG TERJAMIN — hasil = pratinjau, PASTI" (lapangan 2026-11-18, keluhan KE-3: "pas moto tiba-tiba zoom sendiri, padahal preview wide/luas" — R86+R87 terpasang & tetap salah di perangkat itu). AKAR SEBENARNYA: still resolusi-tinggi (ImageCapture.takePhoto / bump R75) TIDAK selalu memuat bidangan pratinjau sebagai potongan-tengah — HAL sebagian perangkat memberi crop/FOV LEBIH SEMPIT ke jalur still; dimensi tak bisa membuktikan FOV, R86/R87 memotong still TANPA verifikasi isi. FIX: (1) BASE DULU — konten bidangan digrab dari frame pratinjau SEBELUM still (momen tombol rana; geometri terjamin by construction); (2) VERIFIKASI ISI — BARU src/camera/wysiwyg.ts (murni, 11 uji): pencocokan template NCC tahan rotasi 90/180/270 + skala + perubahan terang, 4 tahap (kasar per rotasi×skala → halus → presisi → verifikasi sel 3×3 + kekhasan puncak) mencari ISI bidangan di dalam still — TERBUKTI → still dipotong lewat rect terverifikasi (resolusi tinggi + geometri pratinjau PERSIS); TIDAK terbukti (FOV still lebih sempit dsb.) → BASE yang disimpan — hasil TIDAK PERNAH lebih sempit dari pratinjau lagi; (3) createImageBitmap eksplisit imageOrientation:'from-image' (EXIF); jalan dua-tahap R87 hanya bila still = frame stream itu sendiri (dimensi identik). ~360ms per jepretan di ukuran produksi. BARU tests/r88-wysiwyg-match.test.ts (11 uji). Tanpa perubahan manifest/ikon/SW/scope. R87: "HASIL MENYEMPIT PADAHAL PRATINJAU LUAS" (lapangan 2026-11-18: viewfinder 6 anak, hasil 4 = potongan tengah ~60%; AKAR = rasio PRO 4:3 tersimpan — satu cerita dgn keluhan "landscape" kemarin: pra-R86 still melintang + crop 4:3 = no-op → hasil landscape; R86 hasil tegak benar tapi crop 3:4 memotong 38% lebar; masalah sesungguhnya pratinjau tak pernah menunjukkan batas rasio). FIX: (1) PANDUAN RASIO aspectGuideRect — area luar bingkai digelapkan + bingkai putih, sadar-orientasi, tampil juga lanskap; (2) CHIP RASIO aspectchip di kolom rana — ketuk ganti Bebas/4:3/16:9/1:1 tanpa buka PRO; (3) WYSIWYG DUA-TAHAP wysiwygCropRect — still dipotong ke aspek STREAM dulu baru aspek bidangan (still 4:3 + stream 16:9 dsb. kini potongan pratinjau PERSIS, dulu lebih luas); (4) PENJAGA ORIENTASI bumpFlippedOrientation — perangkat yang membalik frame potret↔melintang saat resolusi tinggi: bump dibatalkan + tunggu pemulihan + frame pratinjau (still tak pernah terputar). BARU tests/r87-wysiwyg.test.ts (11 uji). Tanpa perubahan manifest/ikon/SW/scope. R86: 4 MASUKAN LAPANGAN: (A) pil FOTO & VIDEO DIPISAH jadi dua pil terpisah KIRI-KANAN baris bawah pratinjau (coretan merah pengguna: "rawan salah pencet"), lanskap tetap terpisah renggang di atas-tengah, semua tema; (B) BUG "foto posisi tegak hasilnya melintang": capture/grabFrame kini WYSIWYG — kanvas still dipotong ke bidangan pratinjau object-fit:cover (coverCrop+coverRect), cropRect SADAR-ORIENTASI (kanvas tegak + 4:3 = 3:4 tegak, bukan potongan melintang), jalur native tak disentuh; (C) meter puncak video jadi PIL RAMPING 112×40 senada tombol Frame (peakLayout 12 segmen, label kecil); (D) "sendat setelah memfoto": unggah otomatis DITUNDA 12 dtk pasca-jepret (noteCapture di saveDraft) lalu DIBATASI ±200 KB/s selama layar kamera terbuka (uploadPlan bongkah 512 KB + jeda; rute berkelah R81 dibuka utk semua jenis di worker; tarik metadata diberi jeda) — kamera tertutup/tersembunyi = kecepatan penuh. BARU tests/r86-lapangan.test.ts (20 uji). Tanpa perubahan manifest/ikon/SW/scope. R85: ROMBAK UI KAMERA (4 keluhan lapangan): (A) pil zoom 1×/2× pindah ke DALAM pratinjau di atas modepill — dulu menumpuk di kolom rana & menimpa toggle FOTO/VIDEO; (B) sudut kiri-atas jadi kolom tunggal: prochip 12px → histchip 52px → banner project 56/110px → draf 108/162px, tombol ⓘ .preinfo turun ke 52px (dulu SEJAJAR prochip → info project tertutup); (C) panel PRO portrait dirombak: sheet besar → DOCK IKON 4×4 kompak (.prodock/.pdico) — ketuk = langsung ganti nilai, EV/ISO/WB/fokus/preset/watermark/kemampuan buka modal kecil (.prosub), pola .landpro; pil zoom sadar-rentang persen (quickZoomSteps/zoomStepActive); (D) BUG "kamera zoom sendiri setelah foto di project autosave & tak bisa balik": photoBumpTarget kini MENJAGA RASIO pratinjau (curH) — crop pemulihan perangkat tak menggeser bidangan; restoreAfterBump verifikasi lebar trek (bumpRestoreStuck) + penyelamatan buka-ulang sesi rate-limit 10 dtk (setNonce — persis "buka Galeri lalu balik") + fallback ukuran dari elemen video bila getSettings kosong. BARU tests/r85-procam.test.ts (16 uji). Tanpa perubahan manifest/ikon/SW/scope. R84: higien PWA — lingkup uji permanen (vitest.config.ts, akar bug R83-B) + 369 berkas & 7 direktori cadangan .rNN/.bak/.ui1 dipindah ke scripts/patch-backups/ (pohon src/ bersih). R83 (PWA): album publik r2_key + _headers immutable /assets/* + maskable statis + SW v18. R82-apk Tahap 11: KETERANGAN PROJECT TIDAK MENIMPA LAGI — keluhan pengguna: next-banner "Pilih data anak & judul kegiatan…" (dulu bawah pratinjau) menimpa FOTO/VIDEO (modepill) & pil zoom 1×/2×. PERBAIKAN: next-banner pindah ke ATAS pratinjau (top 12px; hist aktif → top 66px di bawah chip hist), draft-banner ditumpuk di bawahnya (74px/128px), TOMBOL SEMBUNYIKAN (chevron) di ujung banner → banner hilang digantikan tombol INFO transparan (.preinfo, kiri-atas, ikon ⓘ) untuk memunculkan lagi; status hide persist localStorage 'ncam.preCapHide' per perangkat; mode camfull (Tahap 10) → banner berhenti sebelum gear ⚙ (right 62px+safe-area). APP_VERSION 2.78→2.79. R82-apk Tahap 10: TAB KAMERA FULLSCREEN (immersif) di PWA & APK — kelas .camfull di root .app saat nav.screen==='camera' (BUKAN position:fixed — rapuh thd transform animasi .scr-enter): sembunyikan sidebar, nav bawah (.bnav), banner pasang PWA, bar atas & infobar kamera; padding-top app = 0 sehingga pratinjau mengisi seluruh layar sampai bawah; satu-satunya jalan ke Pengaturan = gear melayang (.cam-gear, kanan-atas, safe-area-top, latar gelap transparan) di kedua render portrait (native-full sheet & kamera pratinjau; tidak di lanskap). CSS @media ≤959.98px (ambang .bnav). APP_VERSION 2.77→2.78. R82-apk Tahap 9: UI KAMERA ONE UI di web & native (screenshot Samsung dari pengguna): WEB — modepill jadi teks polos terang/redup (tanpa pil gelap) pindah ke bawah pratinjau ala "Photo | More", rana jadi ring putih ala kamera bawaan (video/rekam tetap merah), pil zoom cepat 1×/2× di atas rana (tampil bila zoomRange.max ≥ 2, sinkron dgn cubit, applyZoom) portrait & lanskap; banner draf kembali ke atas. NATIVE — layar kamera full native dirancang ulang: bar atas hanya ✕ (lampu & ganti kamera pindah bawah), baris pil zoom 1×/2× tengah (observer ZoomState menyorot pil & menyembunyikan 2× bila lensa tak sanggup; setZoomTo mengisi userZoom agar resetAfterCapture konsisten), mode teks FOTO|VIDEO dgn switchKind() — ganti mode langsung di layar native + rebind use-case (ditolak saat merekam; inti rana merah/mengecil saat video/rekam via updateShutterLook), thumbnail jepretan terakhir kiri-bawah (SharedPreferences 'ncam.lastPhoto', decode 128px, bulat), bukaFull ikut r.kind (mode pilihan di layar native menang atas kind tombol pembuka). APP_VERSION 2.76→2.77. R78: OPTIMASI PERFORMA PWA — code splitting per layar (Gallery/Lists/Review/Settings/ControlRoom/ControlRoom lazy, Camera+Auth tetap eager), vendor manualChunks (react dsb cacheable terpisah), fast path pencarian (indeks teks per pool + cache fuzzy per token + editDistance banded di shared/validation.ts) — startup JS 755→382 KB, ketikan pencarian 10.000 foto 290→27 ms. R77i: HOTFIX LAPANGAN APK#5 vc5 ("viewfinder abu-abu, hasil foto ada" + "rekaman kosong", kamera depan & belakang sama — GALAXY NOTE20 ULTRA): akar = BALAPAN open() vs ResizeObserver — rect pratinjau pertama tiba di setFrame() SEBELUM PreviewView dibuat Java (dibuang), open() selesai dgn frame=null → PreviewView GONE 0×0 selamanya → permukaan tak pernah terpasang → sesi CameraX tak mengalir penuh (lubang transparan DOM memperlihatkan latar WebView = abu-abu; event Start perekam tak pernah datang → stopRec dijawab none → "Rekaman kosong"; foto tetap jalan krn ImageCapture tak butuh permukaan preview). FIX JAVA NativeCamPlugin: (1) PreviewView VISIBLE berukuran batas-WebView SEJAK diciptakan — permukaan terpasang saat bind, tak bergantung setFrame (WebView tetap pekat sampai frame tiba, tanpa kilat); (2) hideOverlay cukup pulihkan WebView pekat (GONE+0×0 dulu membunuh permukaan + rekonfigurasi sesi); (3) fallback otomatis: streamState masih IDLE 3 dtk setelah frame dipasang → PreviewView dipindah KE DEPAN WebView (setFrame menjawab above=true, sekali per sesi hidup plugin — kamera tetap terlihat di perangkat yang tak merender TextureView di belakang WebView transparan); (4) stopRec: rekaman ADA (walau Start belum tiba) dihentikan & tunggu Finalize — dulu dijawab none mentah (akar langsung "Rekaman kosong"); (5) startRec gagal dgn audio → retry sekali TANPA audio (HAL pemilih kombow); (6) generation counter event rekaman (Finalize basi tak menabrak take baru) + penanda build utk verifikasi dex. FIX WEB: CameraScreen kirim ulang rect saat status 'live' (menutup race), tangani jawaban above (lepas kelas natcam), toast "Rekaman kosong" kini menyebut ALASAN (perekam tidak pernah aktif / galat / 0 byte — diagnosa lapangan berdata); useCamera simpan hasil stopRec utk toast itu; app.css: html.natcam ikut transparan (latar kanvas dulu mewarisi body). Browser/PWA: NOL perubahan perilaku (semua di balik gerbang nativeCamOk()). R77a: PERBAIKAN 3 BUG LAPANGAN APK#4 (v2.74-r76): (1) UI TERTUTUP PRAATINJAU — PreviewView kini DI BELAKANG WebView (addView indeks 0 + WebView transparan + jendela DOM html.natcam; bringToFront dicabut) — semua kontrol web terlihat & tersentuh DI ATAS pratinjau; (2) VIDEO LANGSUNG BERHENTI/BUSY — tiga akar: poller JS mematikan rekaman baru sebelum event Start CameraX tiba (kini recTickDecision dgn grace 4 dtk + seenStart), open beruntun ditolak busy (kini ANTREAN dua sisi: natSessionQ JS + openQueue Java — pindah kamera cepat / keluar-masuk layar / jeda rekam suara aman; close-dobel basi dihapus — dulu membunuh sesi pengganti), rekaman basi menggantung aktifRecording (kini dibersihkan di startRec & fallback 4 dtk stopRec) + videoSupported kini dibaca JUJUR (videoOk — pil VIDEO dilumpuhkan dgn pesan jelas; Java: tangga fallback FHD→HD sebelum nyerah); (3) MIKROFON — izin RECORD_AUDIO kini diminta saat open kamera + metode ensureMic sebelum rekam suara (dialog Android di momen tepat), pesan izin-ditolak ala APLIKASI (bukan pengaturan Chrome), rekam video tanpa-suara diberi tahu jujur saat merekam. R76: KAMERA FULL NATIVE (permintaan pengguna: "malah nggak bisa record video sama foto" di APK — jalur WebView tak andal): BARU plugin Android NativeCam (Java/CameraX, dipasang blok R76-APK) + BARU src/lib/nativecam.ts (jembatan tanpa dependensi @capacitor/*, pola global Capacitor R72) + MODIF useCamera (backend native dgn API publik sama: open/close per facing/nonce, jepret still sensor cap 4096x3072 via readChunk per-bongkah, rekam MP4 H.264+AAC bitrate ladder profil A/B/C + watchdog 78MB/3mnt DUA LAPIS native+JS + auto-SIMPAN take yang berhenti otomatis — jalur web lama membuangnya diam-diam, web tak diubah), CameraScreen (overlay pratinjau native mengikuti rect <video> via ResizeObserver + ketukan tembus ke WebView, await startRec, fokus titik ketuk, pesan izin-ditolak ala aplikasi, LiveCast native = snapshot CCTV dari PreviewView — P2P WebRTC memang mustahil tanpa MediaStream, laptop otomatis fallback), livecast (param grab utk snapshot jalur native). Browser/PWA: NOL perubahan perilaku (jalur getUserMedia R75 utuh; semua gerbang nativeCamOk()). R75: KUALITAS KAMERA (opsi A — analisis pengguna: "resolusi kamera/video tidak se asli native padahal sudah APK"): FOTO — capture() kini lewat stillCanvas() 3 jalur KUALITAS KAMERA (opsi A — analisis pengguna: "resolusi kamera/video tidak se asli native padahal sudah APK"): FOTO — capture() kini lewat stillCanvas() 3 jalur: (a) ImageCapture hanya bila kemampuan foto >=3200px (still sensor penuh — dulu diterima apa adanya walau hasil sekecil pratinjau), (b) BARU: bump momen-jepret — trek dinaikkan sesaat ke resolusi foto maksimum perangkat (photoBumpTarget, cap 4096x3072) -> tunggu frame berukuran baru (maks 900ms) -> ambil -> pulihkan pratinjau+torch+zoom (restoreAfterBump) — jalur utama di WebView Capacitor tempat ImageCapture sering tak tersedia (akar foto 1080p di APK), (c) fallback frame pratinjau (perilaku lama); VIDEO — mode video kini 1080p utk perangkat kuat + tier "Asli" (videoStartSize; dulu SELALU 720p — akar video tampak jauh di bawah native), bitrate tier Asli naik: profil A 4->6 Mbps, B 5->8 (C & tier kompresi tak disentuh — tuas penyimpanan admin); gubernur performa R69 dijeda saat bump (capBusyRef — CameraScreen tak mensampel frame beku). R74b: HOTFIX LOGIN APK — lapisan kedua origin: assertSameOrigin (cek CSRF worker) kini mengizinkan PERSIS origin shell native (https://localhost dkk) utk permintaan tulis — akar bug APK #2 "Permintaan ditolak." (403 bad_origin) saat login; lapisan CORS R74 sudah benar tapi lapisan ini terlupa disesuaikan; situs web lain tetap ditolak; web/PWA nol perubahan perilaku (hanya nomor versi). APK #2 (aset v2.71) TIDAK perlu dibangun ulang — perbaikan murni sisi server. BARU tests/native-origin.test.ts (9 uji: origin native lolos, asing/tanpa-origin/rusak ditolak, GET tetap bebas, ALLOWED_HOSTS dihormati). R74: KONEKTIVITAS NATIVE — APK kini bisa login (laporan lapangan APK #1: login gagal "Cannot read properties of null (reading 'gate')" karena path relatif di WebView Capacitor dijawab server lokal, bukan API; nama launcher juga masih 'Sekolah Lens' padahal branding admin sudah diganti): BARU worker/src/cors.ts (CORS minimal HANYA utk origin shell native https://localhost — ACAO eksplisit + allow-credentials + preflight OPTIONS 204; browser/PWA nol berubah), MODIF worker/src/index.ts (CORS dipasang di seluruh /api termasuk jalur error), MODIF worker/src/auth.ts (cookie sesi SameSite=None bila Origin native — Strict utk web), MODIF src/lib/native.ts (NATIVE_API_BASE + apiUrl() + apiCredentials()), MODIF src/lib/api.ts (semua panggilan via apiUrl; kredensial include di APK; FIX call(): jawaban 2xx non-JSON kini ApiError 'network' berpesan ramah — bukan TypeError null lagi; 204 = undefined sah), MODIF src/lib/branding.ts + albums.ts + cutout.ts + denoise.ts (apiUrl), MODIF src/main.tsx (service worker dilewati saat native), MODIF src/screens/AuthScreen.tsx + src/lib/devicegate.ts (pwaInstalled = standalone || isNativeApp — APK dihitung aplikasi terpasang oleh gerbang perangkat R63), BARU tests/native-api.test.ts (6 uji). Nama launcher APK diambil dari branding admin saat build (blok build aftek). R72: FONDASI HYBRID NATIVE (tahap H, jalur disetujui pengguna: R72 fondasi -> R73 toolchain Android di server-build 8GB -> R74 konektivitas native -> APK): BARU src/lib/native.ts (isNativeApp() — satu-satunya deteksi APK via globalThis.Capacitor suntikan runtime; browser/PWA selalu false; nol dependensi, BELUM dipanggil siapa pun = perilaku PWA nol berubah), BARU capacitor.config.ts (data polos utk npx cap mulai R73 di server-build: appId id.lazismu.sekolahlens, appName 'Sekolah Lens', webDir dist, androidScheme https; tak diimpor, tsc tak memeriksanya), BARU tests/native.test.ts (4 uji). R71: DUAL PANE LUAS (OPSI B, permintaan pengguna): ambang dual pane galeri diturunkan 960->800px (dualpane.ts + blok @media app.css — satu sumber) sehingga HP besar saat mendatar (812-844px) & tablet besar tegak (810-834px) kini dapat panel Detail menempel di Galeri; kunci lanskap R67 dilepas HANYA utk Galeri bila lebar layar >=800px (keputusan murni landBlockActive di orient.ts, dipakai App.tsx via useDualPane; HP kecil lanskap <800px tetap kartu "putar tegak"; layar daftar/pengaturan/ulas/kendali & PC tak tersentuh sama sekali); panel .sheet tetap bisa digulir di layar pendek. R70: OFFLINE RAPI — service worker v17: app shell ('/' & '/admin') disegarkan otomatis (install + tiap navigasi sukses di-throttle 30 menit + ketukan halaman), html baru hanya dipasang bila semua asetnya siap (membasmi layar kosong & rollback diam-diam ke build purba saat offline), fallback navigasi per-path (/admin -> admin; jalur lain -> halaman offline jujur), aset build lama dipangkas + URL berquery tak pernah disimpan (cache tak lagi menumpuk), ikon/manifest/nama aplikasi kini bisa offline; banner offline global satu baris (data aman di perangkat, sinkron otomatis); toast anti-banjir (pesan identik tak menumpuk, maks 4); pesan error jaringan jujur saat offline; sel galeri foto cloud tanpa pratinjau tampil kartu 'Di cloud' yang rapi. R69: GUBERNUR PERFORMA kamera (laporan tim lapangan: pratinjau patah-patah/ngelag di HP menengah-bawah saat acara outdoor) — badai re-render dibasmi: waterpass digerbang 100ms+geser 0,5 derajat (dulu setTilt di laju sensor 60Hz me-render ulang seluruh layar), jam perekam jadi RecClock baca-ref (dulu setState 250ms selama merekam); buffer analisis bingkai (kanvas statistik + Float32Array) dipakai ulang tanpa alokasi baru tiap 260ms; HP lemah memulai pratinjau 720p (foto tetap upaya resolusi penuh via ImageCapture); gubernur fps otomatis: analisis dilambatkan 520ms lalu pratinjau diturunkan 720p bila tetap berat — dijeda selama merekam, pemulihan tanpa flip-flop. R68: rel alat kamera lanskap (lampu/grid/info/PRO) pindah ke POJOK KIRI ATAS; rana tetap kanan-bawah; menu PRO lanskap = IKON-SAJA 3×3 tanpa teks (nilai = lencana kecil; teks penuh menunggu tegak) — permintaan pengguna: biar enak dilihat & tak mengganggu UI lanskap yang kecil. R67: mode lanskap ringkas — lanskap HP/tablet sentuh HANYA untuk memotret: layar Kamera tampil dengan tombol penting saja (rana, pilihan Foto/Video, grid, lampu, tombol info + dialog penjelas), SEMUA layar lain (galeri/daftar/pengaturan/ulas/kendali) diganti kartu "putar HP ke posisi tegak" + tombol Buka Kamera; nav bawah & sidebar disembunyikan saat mendatar; PC/laptop & posisi tegak tak tersentuh; menggantikan R65 (kunci galeri + lencana gembok) dan R66 (perapian tata letak lanskap kamera) yang dicabut kembali ke basis. R64: super admin lintas workspace (tab Media di /admin: satu akun super [admins.super, D1 0019, dibuat via make-super-admin.mjs] dapat melihat media semua workspace + menyalin lintas workspace scope EVERYTHING — berkas fisik baru di tujuan, kuota tujuan; admin biasa tetap tak bisa lihat media). R63: gerbang perangkat (perangkat BARU wajib: nama perangkat sah + PWA terpasang sebelum boleh menulis; selama belum: galeri thumbnail kabur + semua rute tulis 403 + sesi tamu 3 menit; perangkat lama dikecualikan; worker-side D1 0018 device_gate + sessions.gate_ok/gate_deadline). R62: keyboard dalam aplikasi (QWERTY+angka+simbol dasar via inputmode=none + papan overlay — viewport tak bergeser saat mengetik di Android; kolom numerik jadi papan PIN; PC tetap keyboard fisik; ↵=Enter, Selesai=tutup, ⌫ tahan=hapus berulang). R61: rasa native (zoom halaman browser dimatikan: pan-x/pan-y + meta + blok gesture Safari/ctrl-roda) + zoom gestural media Detail (pinch 2 jari, geser saat zoom, ketuk-dua-kali 1x↔2,5x, roda mouse, tombol +/−); usap antar-item tetap jalan saat belum zoom. R60: dual pane galeri (layar lebar ≥960px): Detail foto jadi panel kanan menempel — kisi galeri di kiri tetap hidup (klik kartu lain = item berganti, panah ‹› tetap jalan), kartu/baris aktif disorot; HP & tablet tegak tak berubah. 2.57 = R59: Quick Look (tahan kartu foto 0,4 dtk = pratinjau besar, 1 dtk = menu konteks — kini bisa juga di iPhone) + catatan folder (server D1 0017, strip + dialog sunting, tampil di semua perangkat); 2.56 = R58: lencana format MP4/WebM (grid/tabel/Detail), catatan jujur WebM + tombol Konversi ke MP4 (salinan baru _mp4, WebCodecs, hanya di perangkat sanggup); 2.55 = R57: UI ringkas masukan staf (kartu folder mendatar + elipsis, tombol folder/simpan ikon-saja, nama file di kepala Detail + info (i), editor+unduh 2 kolom, alat video jadi strip ikon, panah ‹› + usap antar item, meter puncak L/R saat rekam video, gelombang timeline saat rekam suara, menu sunting video disembunyikan di perangkat tanpa H.264); 2.54 = R56: PUTAR & BALIK ikon, cari di samping judul, mic di kamera + kamera mati saat rekam suara; 2.53 = R55: Ruang Kendali laptop; 2.52 = R54: mode siar HP; 2.51 = R52: HEIC + kolase + A4
export type Theme = 'dark' | 'light' | 'auto';
export interface PendingChild { name: string; className: string }
/** R47: persenjataan pra-jepret — pilihan anak & kegiatan SEBELUM memotret.
 * names kosong = sah (project umum); null = tidak dipersenjatai (hasil masuk draf ulas seperti dulu). */
export interface PreCap { names: string[]; className: string; note: string }

// ---- Rilis 18: Mode PRO ----
export type GridOpt = 'off' | 'thirds' | 'golden' | 'center' | 'level';
export type AspectOpt = 'free' | '4:3' | '16:9' | '1:1';
export type TimerOpt = 0 | 3 | 10;

/** Nilai preset — hanya hal yang relevan per adegan (geo & watermark tidak ikut preset). */
export interface ProPresetValues {
  grid: GridOpt;
  timer: TimerOpt;
  aspect: AspectOpt;
  histogram: boolean;
  peaking: boolean;
  expo: boolean;
  ev: number | null;   // null = otomatis
  iso: number | null;  // null = otomatis
  wbK: number | null;  // null = otomatis
}

// ---- Rilis 19: tema tampilan kamera ----
export type CamTheme = 'focas' | 'minimal' | 'dslr' | 'lumix';
export const CAM_THEMES: CamTheme[] = ['focas', 'minimal', 'dslr', 'lumix'];
export const CAM_THEME_LABEL: Record<CamTheme, string> = { focas: 'FOCAS', minimal: 'Minimal', dslr: 'DSLR', lumix: 'Lumix' };

export interface ProSettings extends ProPresetValues {
  preset: string;                 // id preset aktif ('standar' | 'potret' | 'aksi' | 'malam' | 'kustom')
  custom: ProPresetValues | null; // preset kustom tersimpan pengguna
  geo: boolean;                   // tanda lokasi (butuh izin lokasi browser)
  wmOn: boolean;                  // watermark aktif
  watermark: string;              // teks watermark (maks 40 kar.)
  camTheme: CamTheme;             // tema tampilan layar kamera (kosmetik saja)
}

// ---- Rilis 48: skala tampilan (per perangkat) ----
/** Tingkat skala UI — memperbesar/memperkecil teks, tombol, dan jarak di SELURUH aplikasi.
 * Hanya preferensi perangkat ini (layar & mata tiap perangkat berbeda), tidak ikut workspace. */
export type UiScale = 'kecil' | 'normal' | 'besar' | 'xl';
export const UI_SCALES: UiScale[] = ['kecil', 'normal', 'besar', 'xl'];
/** Faktor skala + label utk layar Pengaturan. 1 = tampilan bawaan selama ini. */
export const UI_SCALE_META: Record<UiScale, { k: number; label: string }> = {
  kecil: { k: 0.9, label: 'Kecil' },
  normal: { k: 1, label: 'Normal' },
  besar: { k: 1.15, label: 'Besar' },
  xl: { k: 1.3, label: 'XL' },
};
export const uiScaleFactor = (s: UiScale): number => (UI_SCALE_META[s] ?? UI_SCALE_META.normal).k;

// ---- Rilis 35: saklar modul AI (per perangkat) ----
/** Kunci saklar modul AI — nama kunci stabil, tersimpan di localStorage per perangkat. */
export interface AiModules { cutout: boolean; denoise: boolean; ocr: boolean; smart: boolean; twins: boolean; labels: boolean }
export type AiKey = keyof AiModules;
const DEFAULT_AI: AiModules = { cutout: true, denoise: true, ocr: false, smart: false, twins: false, labels: false };
/** Daftar modul utk layar Pengaturan (urutan tampil); desc jujur soal titik pancang & biaya. */
export const AI_MODULE_META: { key: AiKey; label: string; desc: string }[] = [
  { key: 'cutout', label: 'Potong latar', desc: 'Salinan foto baru dengan latar transparan — menu tiap foto & pilihan massal di galeri.' },
  { key: 'denoise', label: 'Bersihkan suara', desc: 'Redam derau audio/video jadi salinan WAV bersih — panel Detail media.' },
];
/** Saklar lama/rusak dianggap AKTIF — hanya false eksplisit yang mematikan (perilaku lama terjaga). */
function sanitizeAi(v: unknown): AiModules {
  const a = (v && typeof v === 'object' ? v : {}) as Record<string, unknown>;
  return {
    cutout: a.cutout !== false, denoise: a.denoise !== false, ocr: a.ocr !== false,
    smart: a.smart !== false, twins: a.twins !== false, labels: a.labels !== false,
  };
}

export interface Settings {
  theme: Theme; facing: 'environment' | 'user'; grid: boolean;
  activityName: string; lastCode: string;
  pendingChild: PendingChild | null;
  preCap: PreCap | null; // R47: persenjataan pra-jepret (null = hasil masuk draf ulas)
  seq: boolean;
  pro: ProSettings;
  ai: AiModules; // R35: saklar modul AI (per perangkat)
  videoProfile: 'a' | 'b' | 'c'; // R40: profil kompresi video per perangkat (dibatasi admin workspace)
  photoWebp: boolean; // R52: format foto hemat WebP per perangkat (kompresi foto jadi .webp, ±12-30% lebih kecil; server menerima image/webp)
  uiScale: UiScale; // R48: skala tampilan teks/tombol (per perangkat)
  adminShortcut: boolean; // UI1: tampilkan pintasan "Halaman Admin" di menu Lainnya (HP) & sidebar (PC) — khusus perangkat admin, default nonaktif
}
const KEY = 'sl.settings';

const GRID_OPTS: GridOpt[] = ['off', 'thirds', 'golden', 'center', 'level'];
const ASPECT_OPTS: AspectOpt[] = ['free', '4:3', '16:9', '1:1'];

export const DEFAULT_PRO: ProSettings = {
  grid: 'off', timer: 0, aspect: 'free', histogram: false, peaking: false, expo: true,
  ev: null, iso: null, wbK: null, preset: 'standar', custom: null,
  geo: false, wmOn: false, watermark: '', camTheme: 'focas',
};

const DEFAULTS: Settings = { theme: 'dark', facing: 'environment', grid: false, activityName: '', lastCode: '', pendingChild: null, preCap: null, seq: true, pro: DEFAULT_PRO, ai: { ...DEFAULT_AI }, videoProfile: 'a', photoWebp: false, uiScale: 'normal', adminShortcut: false };

/** R47: bersihkan persenjataan pra-jepret dari localStorage lama/rusak agar selalu valid. */
function sanitizePreCap(v: unknown): PreCap | null {
  if (!v || typeof v !== 'object') return null;
  const p = v as Record<string, unknown>;
  const names = Array.isArray(p.names) ? p.names.filter((x): x is string => typeof x === 'string' && x.trim().length >= 2).slice(0, 12) : [];
  const className = typeof p.className === 'string' ? p.className.slice(0, 12) : '';
  const note = typeof p.note === 'string' ? p.note.slice(0, 200) : '';
  if (!names.length && !note && !className) return null;
  return { names, className, note };
}

/** R40: bersihkan profil video dari luar (localStorage lama / rusak) — A bawaan. */
function sanitizeVideoProfile(v: unknown): 'a' | 'b' | 'c' {
  return v === 'b' || v === 'c' ? v : 'a';
}

/** UI1: bersihkan saklar pintasan admin dari luar (localStorage lama / rusak) — nonaktif bawaan. */
function sanitizeAdminShortcut(v: unknown): boolean {
  return v === true;
}

/** R52: bersihkan saklar WebP dari luar (localStorage lama / rusak) — nonaktif bawaan. */
function sanitizePhotoWebp(v: unknown): boolean {
  return v === true;
}

/** R48: bersihkan skala tampilan dari luar (localStorage lama / rusak) — Normal bawaan. */
function sanitizeUiScale(v: unknown): UiScale {
  return UI_SCALES.includes(v as UiScale) ? (v as UiScale) : 'normal';
}

/** Bersihkan nilai pro dari luar (localStorage lama / rusak) agar selalu valid. */
function sanitizePro(v: unknown): ProSettings {
  const p = (v && typeof v === 'object' ? v : {}) as Record<string, unknown>;
  const num = (x: unknown): number | null => (typeof x === 'number' && Number.isFinite(x) ? x : null);
  const timer: TimerOpt = p.timer === 3 || p.timer === 10 ? p.timer : 0;
  return {
    grid: GRID_OPTS.includes(p.grid as GridOpt) ? (p.grid as GridOpt) : 'off',
    timer,
    aspect: ASPECT_OPTS.includes(p.aspect as AspectOpt) ? (p.aspect as AspectOpt) : 'free',
    histogram: p.histogram === true,
    peaking: p.peaking === true,
    expo: p.expo !== false, // verifikasi eksposur aktif secara bawaan
    ev: num(p.ev),
    iso: num(p.iso),
    wbK: num(p.wbK),
    preset: typeof p.preset === 'string' && p.preset ? p.preset.slice(0, 20) : 'standar',
    custom: p.custom && typeof p.custom === 'object' ? sanitizePresetValues(p.custom) : null,
    geo: p.geo === true,
    wmOn: p.wmOn === true,
    watermark: typeof p.watermark === 'string' ? p.watermark.slice(0, 40) : '',
    camTheme: CAM_THEMES.includes(p.camTheme as CamTheme) ? (p.camTheme as CamTheme) : 'focas',
  };
}

function sanitizePresetValues(v: unknown): ProPresetValues {
  const s = sanitizePro({ ...DEFAULT_PRO, ...(v as object) });
  return { grid: s.grid, timer: s.timer, aspect: s.aspect, histogram: s.histogram, peaking: s.peaking, expo: s.expo, ev: s.ev, iso: s.iso, wbK: s.wbK };
}

export function loadSettings(): Settings {
  try {
    const raw = __r99ai(JSON.parse(localStorage.getItem(KEY) || '{}'));
    return { ...DEFAULTS, ...raw, pro: sanitizePro(raw.pro), ai: sanitizeAi(raw.ai), videoProfile: sanitizeVideoProfile(raw.videoProfile), photoWebp: sanitizePhotoWebp(raw.photoWebp), preCap: sanitizePreCap(raw.preCap), uiScale: sanitizeUiScale(raw.uiScale), adminShortcut: sanitizeAdminShortcut(raw.adminShortcut) };
  } catch { return { ...DEFAULTS }; }
}
export function saveSettings(s: Settings) { try { localStorage.setItem(KEY, JSON.stringify(s)); } catch { /* */ } }

export const resolveTheme = (t: Theme, prefersLight: boolean): 'dark' | 'light' => (t === 'auto' ? (prefersLight ? 'light' : 'dark') : t);

export function applyTheme(t: Theme) {
  const mq = matchMedia('(prefers-color-scheme: light)');
  const apply = () => {
    const r = resolveTheme(t, mq.matches);
    document.documentElement.dataset.theme = r;
    document.querySelector('meta[name=theme-color]')?.setAttribute('content', r === 'dark' ? '#000000' : '#F8F9FA');
  };
  apply();
  if (t !== 'auto') return () => {};
  mq.addEventListener('change', apply);
  return () => mq.removeEventListener('change', apply);
}

const ACC = 'sl.account';
export interface CachedAccount { id: string; code: string; name: string; compression?: string; videoProfile?: string }
export const cacheAccount = (a: CachedAccount | null) => {
  try { a ? localStorage.setItem(ACC, JSON.stringify(a)) : localStorage.removeItem(ACC); } catch { /* */ }
};
export const loadCachedAccount = (): CachedAccount | null => {
  try { return __r99ai(JSON.parse(localStorage.getItem(ACC) || 'null')); } catch { return null; }
};

// ---- Identitas perangkat ----
export interface DeviceIdentity { id: string; label: string }
const DKEY = 'sl.device';
export function loadDevice(): DeviceIdentity {
  try {
    const d = __r99ai(JSON.parse(localStorage.getItem(DKEY) || 'null'));
    if (d && typeof d.id === 'string' && d.id) return { id: d.id, label: typeof d.label === 'string' ? d.label : '' };
  } catch { /* */ }
  const d = { id: crypto.randomUUID(), label: '' };
  try { localStorage.setItem(DKEY, JSON.stringify(d)); } catch { /* */ }
  return d;
}
export function saveDeviceLabel(label: string): DeviceIdentity {
  const d = loadDevice();
  const n = { id: d.id, label: label.trim().slice(0, 40) };
  try { localStorage.setItem(DKEY, JSON.stringify(n)); } catch { /* */ }
  return n;
}

// R99: modul AI dipensiunkan (Baca teks/OCR, pencarian pintar, foto kembar,
// label pintar) — paksa mati saat setelan lama perangkat masih menyimpan true.
function __r99ai<T>(v: T): T {
  try {
    const o: any = v;
    const a: any = o ? (o.aiModules ?? o.ai) : null;
    if (a && typeof a === 'object') {
      for (const k of Object.keys(a)) {
        if (!/cutout|potong|denoise|bersih|suara/i.test(k)) a[k] = false;
      }
    }
  } catch { /* setelan tidak biasa — biarkan */ }
  return v;
}
R112EOF
echo "   [OK] src/lib/settings.ts"

cat > src/components/BottomNav.tsx <<'R112EOF'
// R103: NAV PILL 5 TOMBOL (permintaan pengguna 2026-12-01): Galeri · Project
// (dulu "Daftar") · KAMERA (tengah, menonjol ke atas) · Pengaturan · WorkSpace.
// Menu "Lainnya" DIHAPUS — isinya pindah: Pengaturan & WorkSpace jadi tombol
// sendiri; "Periksa pembaruan" + "Buka Halaman Admin" pindah ke layar
// Pengaturan. Nav kini PILL MENGAMBANG (app.css .bnav).
// R104 (permintaan pengguna 2026-12-01): .bnav-space DIHAPUS — dulu ia jadi
// "layer kotak hitam" permanen di bawah pil. Kini konten layar mengalir sampai
// tepi bawah layar (foto TERLIHAT di balik pil transparan); jarak agar konten
// terakhir tak tertutup pil diberikan lewat padding-bottom pada kontainer gulir
// tiap layar (app.css @media HP) — area gelap itu baru TERLIHAT saat gulir
// paling bawah (mentok), persis seperti yang diminta.
// Default aplikasi = Galeri (bukan Kamera) — diatur di App.tsx.
// R105 (permintaan staf 2026-12-02): pil bisa DISEMBUNYIKAN lewat toko kecil
// lib/navhide.ts — selama kartu Detail foto/video/audio terbuka, pil (dan
// banner PWA) tidak dirender supaya tidak menutupi baris aksi kartu; begitu
// kartu ditutup, pil muncul kembali otomatis.
// Tombol WorkSpace membuka sheet pindah-workspace cepat (pola R100[2] WsQuick:
// PIN ditanya, login senyap via event 'sl-ws-switch' — PIN tidak pernah
// disimpan).
// R112: tombol EDITOR — aplikasi editor video OpenReel (ala CapCut) di /editor/:
// editor penuh dengan linimasa multi-jalur, teks, efek, musik, ekspor MP4 —
// semua diproses di perangkat (WebCodecs/WebGPU), media tidak pernah diunggah.
// Dist editor dibangun CI (.github/workflows/editor-build.yml) dan dilayani
// sebagai halaman penuh; tombol kembali Android mengembalikan ke galeri.
import { useState, useSyncExternalStore } from 'react';
import { Building2, Camera, Clapperboard, FolderKanban, Images, Settings, Smartphone, X } from 'lucide-react';
import type { Account } from '../lib/types';
import { listSavedWs, type SavedWs } from '../lib/workspaces';
import { useAppName } from '../lib/branding';
import { dismissPwa, getPwaState, installApp, isPwaDismissed, subscribePwa } from '../lib/pwa';
import { getNavHidden, subscribeNavHidden } from '../lib/navhide'; // R105
import { openVideoEditor, openreelSupported } from '../lib/editorlink'; // R112
import { toast } from '../lib/toast'; // R112
import { WsQuick } from './WsQuick';

type NScreen = 'camera' | 'gallery' | 'lists' | 'settings';

export function BottomNav({ active, go, account }: {
  active: string; go: (s: NScreen) => void; account: Account;
}) {
  const pwa = useSyncExternalStore(subscribePwa, getPwaState);
  const navHidden = useSyncExternalStore(subscribeNavHidden, getNavHidden); // R105: kartu Detail terbuka?
  const [wsOpen, setWsOpen] = useState(false);
  const [bannerOff, setBannerOff] = useState(() => isPwaDismissed());
  const appName = useAppName();
  const showBanner = !bannerOff && !wsOpen && !pwa.standalone && pwa.canInstall;
  const lain = listSavedWs().filter((w) => w.code !== account.code);
  return (
    <>
      {showBanner && !navHidden && (
        <div className="pwabanner" role="status">
          <Smartphone size={20} aria-hidden="true" />
          <span style={{ flex: 1, minWidth: 0 }}>
            <b>Pasang {appName} di layar utama</b>
            <span className="hint">Layar penuh, dibuka cepat, tetap bisa offline.</span>
          </span>
          <button className="btn primary" onClick={() => { void installApp(); }}>Pasang</button>
          <button className="icon-btn" aria-label="Tutup saran pasang" onClick={() => { dismissPwa(); setBannerOff(true); }}><X size={16} /></button>
        </div>
      )}
      {/* R104: penahan ruang .bnav-space DIHAPUS — konten mengalir ke tepi bawah
          layar (foto terlihat di balik pil); jarak mentok-bawah via padding
          kontainer gulir tiap layar (app.css). R105: pil TIDAK DIRENDER saat
          kartu Detail terbuka (navHidden) — tidak menutupi aksi dasar kartu. */}
      {!navHidden && (
        <nav className="bnav" aria-label="Navigasi utama">
        <button className={'bnav-item' + (active === 'gallery' ? ' sel' : '')} onClick={() => go('gallery')}
          aria-current={active === 'gallery' ? 'page' : undefined}>
          <span className="bnav-ic"><Images size={21} /></span>
          <span>Galeri</span>
        </button>
        <button className={'bnav-item' + (active === 'lists' ? ' sel' : '')} onClick={() => go('lists')}
          aria-current={active === 'lists' ? 'page' : undefined}>
          <span className="bnav-ic"><FolderKanban size={21} /></span>
          <span>Project</span>
        </button>
        <button className={'bnav-item cam' + (active === 'camera' ? ' sel' : '')} onClick={() => go('camera')}
          aria-current={active === 'camera' ? 'page' : undefined} aria-label="Kamera — ambil foto & rekam video">
          <span className="bnav-ic"><Camera size={24} /></span>
          <span>Kamera</span>
        </button>
        {/* R112: EDITOR VIDEO — OpenReel (/editor/). Bukan layar SPA: navigasi
            halaman penuh; kembali lewat tombol balik Android. */}
        <button className={'bnav-item' + (openreelSupported() ? '' : ' dim')} onClick={() => {
          if (!openVideoEditor()) toast('Perangkat ini belum mendukung Editor video (butuh WebCodecs — Chrome/Edge 94+, Safari 16.4+, Firefox 130+). Gunakan HP/PC lain untuk mengedit.', 'err', 6000);
        }} aria-label="Editor video — linimasa ala CapCut, semua diproses di perangkat ini" title="Editor video (ala CapCut)">
          <span className="bnav-ic"><Clapperboard size={21} /></span>
          <span>Editor</span>
        </button>
        <button className={'bnav-item' + (active === 'settings' ? ' sel' : '')} onClick={() => go('settings')}
          aria-current={active === 'settings' ? 'page' : undefined}>
          <span className="bnav-ic"><Settings size={21} /></span>
          <span>Pengaturan</span>
        </button>
        <button className={'bnav-item' + (wsOpen ? ' sel' : '')} onClick={() => setWsOpen(true)} aria-haspopup="dialog"
          aria-expanded={wsOpen} title={'Workspace: ' + account.name}>
          <span className="bnav-ic"><Building2 size={21} /></span>
          <span>WorkSpace</span>
        </button>
        </nav>
      )}
      {wsOpen && <WsSheet account={account} lain={lain} onClose={() => setWsOpen(false)} onSettings={() => { setWsOpen(false); go('settings'); }} />}
    </>
  );
}

/** R103: sheet pindah workspace — pintasan cepat dari pil navigasi.
 *  Daftar + PIN dari WsQuick (R100[2]); tombol "Kelola" membuka Pengaturan → Akun. */
function WsSheet({ account, lain, onClose, onSettings }: {
  account: Account; lain: SavedWs[]; onClose: () => void; onSettings: () => void;
}) {
  return (
    <div className="modal" onClick={onClose}>
      <div className="sheet" onClick={(e) => e.stopPropagation()}>
        <b>Pindah workspace</b>
        <div className="kv"><span>Sekarang</span><b>{account.name}</b></div>
        <div className="kv"><span>Kode</span><b>{account.code.slice(0, 4)}-{account.code.slice(4)}</b></div>
        <p className="fs-section">Workspace lain di perangkat ini</p>
        {lain.length > 0 ? (
          <WsQuick current={account.code} />
        ) : (
          <p className="hint">Belum ada workspace lain yang pernah dipakai di perangkat ini. Tambahkan lewat Pengaturan → Akun → Workspace lain.</p>
        )}
        <p className="hint">PIN workspace tujuan ditanya saat pindah dan tidak pernah disimpan. Foto workspace lama tetap aman di perangkat dan terunggah lagi setelah kembali.</p>
        <button className="btn block" style={{ marginTop: 8 }} onClick={onSettings}><Settings size={16} />Kelola daftar workspace</button>
        <button className="btn primary block" style={{ marginTop: 8 }} onClick={onClose}>Tutup</button>
      </div>
    </div>
  );
}
R112EOF
echo "   [OK] src/components/BottomNav.tsx"

cat > src/screens/GalleryScreen.tsx <<'R112EOF'
import { lazy, Suspense, useDeferredValue, useEffect, useLayoutEffect, useMemo, useRef, useState, useSyncExternalStore, type ReactNode } from 'react';
import { AlertTriangle, Archive, ArrowDownUp, Camera, CheckCheck, CheckSquare, ChevronLeft, ChevronRight, Clapperboard, ClipboardPaste, Cloud, CloudOff, Copy, Crop, Download, ExternalLink, Eye, FileText, FileVideo, Folder, FolderInput, FolderKanban, FolderPlus, Grip, HardDrive, Info, LayoutGrid, List, MapPin, MoreVertical, Music, Pencil, Printer, RefreshCw, Rows3, ScanText, Scissors, Search, Server, Share2, SlidersHorizontal, Sparkles, Star, StarOff, StickyNote, Tag, Tags, Trash2, Undo2, Upload, Users, X, ZoomIn, ZoomOut } from 'lucide-react';
import { Bar } from '../components/Bar';
import { ContextMenu, type CtxItem } from '../components/ContextMenu';
// R79: modal-editor berat di-lazy-kan — kode + lib eksklusifnya (photoeditor,
// kolase, a4export) hanya diunduh saat modal pertama dibuka, bukan saat galeri.
const PhotoEditor = lazy(() => import('../components/PhotoEditor').then((m) => ({ default: m.PhotoEditor })));
// R112: editor video kini APLIKASI TERPISAH OpenReel di /editor/ (dist dibangun CI) — komponen editor built-in (R109/R110/R111) dipensiunkan; lib videoeditor (konversi MP4) & FrameStrip (review) tetap dipakai.
const KolaseMaker = lazy(() => import('../components/KolaseMaker').then((m) => ({ default: m.KolaseMaker })));
const A4ExportDialog = lazy(() => import('../components/A4ExportDialog').then((m) => ({ default: m.A4ExportDialog })));
const FrameStrip = lazy(() => import('../components/FrameStrip').then((m) => ({ default: m.FrameStrip })));
/** R79: penampung Suspense — modal penuh tampil "Menyiapkan…" sesaat saat chunk diunduh. */
function EditorFallback() {
  return <div className="modal"><div className="sheet"><p className="muted">Menyiapkan…</p></div></div>;
}
function LazyModal({ children }: { children: ReactNode }) {
  return <Suspense fallback={<EditorFallback />}>{children}</Suspense>;
}
// R79: KolaseMaker & A4ExportDialog kini lazy (lihat const di atas)
import { VirtualGrid } from '../components/VirtualGrid';
import { validateClass } from '../../shared/validation';
import { getBlob } from '../lib/blobstore';
import { api } from '../lib/api';
import { listPhotos, listProjects, pruneThumbs } from '../lib/db';
import { useDb, useObjectUrl } from '../lib/hooks';
import { blobForExport, bulkArchive, bulkEditMeta, bulkRemove, bulkStar, downloadFull, ensureThumb, exportAllZip, exportPhoto, exportVideoFrame, importMediaFile, prefetchExportBlob, removePhoto, resolveDup, setArchived, sharePhoto, shareSelected, toggleStar, unskipUpload } from '../lib/photos';
import { clearShareInbox, readShareInbox } from '../lib/shareinbox'; // R95: berkas dari Bagikan Android (share target)
import { retryAll, getSyncStatus, subscribeSync } from '../lib/sync';
// R34: bersih salinan lokal — aksi per foto di Detail (hanya media tersinkron)
import { cleanLocalOne } from '../lib/localclean';
import { getWorkspaceCompression, effectiveVideoProfile, videoMbPerMin, videoSpec } from '../lib/compression';
import { NOPROJ, buildSearchIndex, photoMatches, sortPhotos, tokenize, type Filters, type SortDir, type SortKey } from '../lib/search';
import { toast } from '../lib/toast';
import { syncBadge, syncBadgeTitle } from '../lib/syncbadge'; // R103: ikon status simpan (logika murni, diuji) — dipakai kisi/tabel/rincian
import { photoNames, type Account, type FolderRec, type PhotoRec } from '../lib/types';
import type { AiModules, Settings } from '../lib/settings';
// R22: folder galeri
import { childFolders, fetchFolders, folderLabel, folderPath, MAX_FOLDER_NOTE, moveSelectedToFolder, readFolderCache, sanitizeFolderNote, writeFolderCache } from '../lib/folders';
// R60: dual pane galeri — di layar lebar (≥960px) Detail jadi panel kanan, kisi kiri tetap hidup
import { useDualPane } from '../lib/dualpane';
// R61: zoom gestural media Detail (pinch 2 jari / geser saat zoom / ketuk-dua-kali / roda / tombol)
import { PinchZoom } from '../lib/pinchzoom';
// R63: gerbang perangkat — mode terbatas (thumbnail kabur, media asli terkunci)
import { getGateSnap, subscribeGate } from '../lib/devicegate';
// R23: salin/tempel fisik + tarik-lepas antar folder
import { copyPhotosToFolder } from '../lib/copyclip';
// R24: potong latar (cutout AI di perangkat)
import { CUTOUT_MODELS, cutoutOne, pickDefaultModel, saveCutoutPhoto, type CutoutModel } from '../lib/cutout';
// R25: bersihkan suara (peredam derau AI di perangkat)
import { DENOISE_LEVELS, DEFAULT_DENOISE_LEVEL, denoiseToWav, denoiseSupported, planDenoise, saveDenoisedAudio, type DenoiseLevel } from '../lib/denoise';
// R26: baca teks di foto (OCR AI di perangkat)
import { countWords, ocrPhoto, ocrSupported } from '../lib/ocr';
// R27: pencarian pintar (semantik e5-small, AI di perangkat)
import { applySimCut, embedForLabels, embedLabelQueries, rankByMeaning, SEM_MIN_SIM, smartSupported } from '../lib/semantic';
import { formatBytes } from '../../shared/quota';
// Rilis 18b: mesin album berbagi R17 — R45: dipakai ulang untuk "Bagikan folder";
// pintu album lama (tombol QR + Album...) dipensiunkan lembut, tautan lama tetap hidup di /s.
import {
  DURATIONS, MAX_ALBUM_TITLE, albumShareText, albumUrlAbsolute,
  createAlbum, pickAlbumReady, validateAlbumPin, validateAlbumTitle,
} from '../lib/albums';
import { addMoment, fmtTs, getMoments, pruneMoments, removeMoment, type MomentTag } from '../lib/moments';
// Rilis 19: studio video — strip film + potong salinan
import { fmtDur } from '../lib/videostudio';
import { openVideoEditor } from '../lib/editorlink'; // R112: buka Editor video (OpenReel) di /editor/
import { qrMatrix } from '../lib/qr';
// Rilis 20: suara & audio — rekam, ekstrak suara video, pemutar
import { extractAudioWav, MAX_EXTRACT_SEC, planExtract, saveAudioCopy, wavBytesFor } from '../lib/audiostudio';
import { saveDraft } from '../lib/photos';
// R29: dialog aplikasi (pengganti confirm/alert/prompt browser)
import { appConfirm } from '../components/Dialog';
// R36: ikon info — penjelasan panjang (>=2 kalimat) dipindah ke dialog info
import { InfoDot } from '../components/InfoDot';
// R39: editor foto lengkap (putar/balik/luruskan/pangkas/perbaikan/ukuran)
// R112: videoeditor hanya untuk KONVERSI WebM→MP4 + pemeriksaan mesin —
// editing video pindah ke aplikasi OpenReel di /editor/ (lib/editorlink).
import { convertVideoToMp4, h264EncodeSupported, planVideoEdit, realtimeEngineSupported, recorderMp4Supported, saveEditedVideo, videoEditorSupported, videoFormatOf, webmHint } from '../lib/videoeditor';
// R59: Quick Look — tahan kartu foto utk pratinjau cepat
// R93: video ikut; pratinjau kecil tampil selama jari menahan + asli tajam.
import { PEEK_DRIFT_PX, PEEK_LOOK_MS, PEEK_MOVE_PX, PEEK_RING_MS, PEEK_TAP_MS, peekAllowed } from '../lib/quicklook'; // R104: cincin 0,35 dtk → Quick Look 1 dtk; lepas dini = menu
import { inGrace } from '../lib/closeguard'; // R105: masa rahia anti-kedip kartu & menu (peristiwa hantu iOS)
import { gridPinchActive } from '../lib/gridpinch'; // R107: cubit 2 jari di area grid → kepadatan kisi (bendera aktif)
import { swipeDownClose, SWIPE_DOMINANT, SWIPE_START_PX } from '../lib/swipeclose'; // R107: usap kartu Detail ke bawah = tutup
import { setNavHidden } from '../lib/navhide'; // R105: sembunyikan pil navigasi saat kartu Detail terbuka
// R30: korpus teks OCR — hasil baca teks tersimpan lokal & ikut dicari
import { OCR_BULK_MAX, ocrAll, ocrDelete, ocrPrune, ocrSave, onOcrChange, pickOcrTargets, planOcrSave, type OcrEntry } from '../lib/ocrcorpus';
import { PH_BULK_MAX, computePhash, onPhChange, phAll, phPrune, phSave, pickPhTargets, planPhSave, twinGroups, type PhEntry } from '../lib/phash';
import { labelSuggestions, onSlChange, pickSlTargets, planSlSave, slAll, slDelete, slPrune, slSave, slText, SL_BULK_MAX, SL_MIN_SIM, SL_TOP, SL_VOCAB, type SlEntry, type SlSuggestion } from '../lib/slabels';

type F = 'all' | 'review' | 'pending' | 'synced' | 'failed';
const FILTERS: [F, string][] = [['all', 'Semua'], ['review', 'Perlu nama'], ['pending', 'Menunggu'], ['synced', 'Tersinkron'], ['failed', 'Gagal']];
const matchS = (f: F, p: PhotoRec) => p.state !== 'delete_pending' && (
  f === 'all' || (f === 'review' && p.state === 'needs_review') || (f === 'pending' && (p.state === 'ready_to_upload' || p.state === 'uploading')) ||
  (f === 'synced' && p.state === 'synced') || (f === 'failed' && (p.state === 'upload_failed' || p.state === 'quota_blocked')));
// R103: IKON STATUS SIMPAN ala WhatsApp (permintaan pengguna) — logika murni di
// src/lib/syncbadge.ts (diuji tests/r103-uinav.test.ts), satu sumber untuk kisi
// (Cell), tabel (Row), dan rincian (DetailRow):
//   ✓✓ perangkat+cloud · awan hijau = R2 darurat · server = hanya gudang ·
//   panah naik = mengunggah (denyut pelan, .st-up di app.css).
const label = (p: PhotoRec) => {
  const b = syncBadge(p);
  if (b.kind === 'double') return <CheckCheck size={13} style={{ color: '#4ade80' }} aria-label="Tersimpan di perangkat + cloud" />;
  if (b.kind === 'cloud') return <Cloud size={13} style={{ color: '#4ade80' }} aria-label="Tersimpan di R2 (cadangan cloud)" />;
  if (b.kind === 'server') return <Server size={13} style={{ color: '#e2e8f0' }} aria-label="Hanya di gudang lembaga (cloud)" />;
  if (b.kind === 'up') return <Upload size={13} className="st-up" aria-label="Sedang mengunggah" />;
  if (b.kind === 'queue') return <IcQueue />;
  if (b.kind === 'warn') return <IcWarn />;
  return b.text ?? '';
};
const cls = (s: PhotoRec['state']) => (s === 'synced' ? 'synced' : s === 'upload_failed' || s === 'quota_blocked' ? 'failed' : 'pend');
/** Rilis 20: deteksi media audio — cek kind DAN mime (tahan terhadap data lama/remote). */
const isAudio = (p: PhotoRec) => p.kind === 'audio' || p.mime.startsWith('audio/');

type Preset = '' | 'today' | '7d' | '30d' | 'month';
const PRESETS: [Preset, string][] = [['', 'Semua waktu'], ['today', 'Hari ini'], ['7d', '7 hari'], ['30d', '30 hari'], ['month', 'Bulan ini']];

/** R30: status dialog "Indeks teks" (bangun korpus OCR massal). */
type OcrBulkState = { open: boolean; busy: boolean; done: number; total: number; ok: number; fail: number; skip: number; words: number; label: string; pct: number | null; err: string };
const OCR_BULK_IDLE: OcrBulkState = { open: false, busy: false, done: 0, total: 0, ok: 0, fail: 0, skip: 0, words: 0, label: '', pct: null, err: '' };
/** R31: status dialog "Cari kembar" (bangun indeks pHash massal). */
type PhBulkState = { open: boolean; busy: boolean; done: number; total: number; ok: number; fail: number; skip: number; label: string; err: string };
const PH_BULK_IDLE: PhBulkState = { open: false, busy: false, done: 0, total: 0, ok: 0, fail: 0, skip: 0, label: '', err: '' };
/** R32: status dialog "Label pintar" (saran label AI massal). */
type SlBulkState = { open: boolean; busy: boolean; done: number; total: number; ok: number; fail: number; skip: number; label: string; pct: number | null; err: string };
const SL_BULK_IDLE: SlBulkState = { open: false, busy: false, done: 0, total: 0, ok: 0, fail: 0, skip: 0, label: '', pct: null, err: '' };
function presetRange(p: Preset): { from: number | null; to: number | null } {
  const n = new Date();
  const day = new Date(n.getFullYear(), n.getMonth(), n.getDate()).getTime();
  if (p === 'today') return { from: day, to: null };
  if (p === '7d') return { from: day - 6 * 86400000, to: null };
  if (p === '30d') return { from: day - 29 * 86400000, to: null };
  if (p === 'month') return { from: new Date(n.getFullYear(), n.getMonth(), 1).getTime(), to: null };
  return { from: null, to: null };
}
const SORTS: [SortKey, string][] = [
  ['captured', 'Waktu ambil'], ['name', 'Nama anak'], ['class', 'Kelas'],
  ['size', 'Ukuran berkas'], ['device', 'Perangkat'], ['status', 'Status'],
];

function shareToast(o: { result: string; error?: string }, okMsg?: string) {
  if (o.result === 'shared') { toast(okMsg || 'Dibagikan', 'ok'); return; }
  if (o.result === 'cancelled') { toast('Berbagi dibatalkan', 'info'); return; }
  if (o.result === 'unsupported') { toast('Perangkat ini tidak mendukung berbagi berkas', 'info', 4000); return; }
  if (o.error === 'no-blob') { toast('Berkas belum tersedia — periksa koneksi lalu coba lagi', 'err', 4500); return; }
  if (o.error === 'NotAllowedError' || o.error === 'InvalidStateError' || o.error === 'SecurityError') {
    toast('Berkas sudah disiapkan — tekan Bagikan sekali lagi', 'info', 4500); return;
  }
  toast(`Gagal berbagi (${o.error ?? 'tanpa keterangan'}) — coba lagi`, 'err', 4500);
}

async function copyText(s: string): Promise<boolean> {
  try { await navigator.clipboard.writeText(s); return true; } catch { /* coba cara lama */ }
  try {
    const ta = document.createElement('textarea');
    ta.value = s;
    ta.style.position = 'fixed';
    ta.style.opacity = '0';
    document.body.appendChild(ta);
    ta.select();
    const ok = document.execCommand('copy');
    ta.remove();
    return ok;
  } catch { return false; }
}

// R99: ikon lencana pengganti teks status — SVG inline, tanpa dependensi baru.
const IcCloud = ({ s = 13 }: { s?: number }) => (
  <svg width={s} height={s} viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2.4" strokeLinecap="round" strokeLinejoin="round" role="img" aria-label="Di cloud"><path d="M17.5 19H9a7 7 0 1 1 6.71-9h1.79a4.5 4.5 0 1 1 0 9Z" /></svg>
);
// R99b: ikon antre (kuning) — pelengkap IcCloud/IcWarn. R103: lencana "tersinkron"
// lama (IcCloudCheck) diganti keluarga ikon syncbadge (✓✓ / awan / server / panah).
const IcQueue = ({ s = 13 }: { s?: number }) => (
  <svg width={s} height={s} viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2.4" strokeLinecap="round" strokeLinejoin="round" role="img" aria-label="Antre" style={{ color: '#eab308' }}><circle cx="4.5" cy="6" r="2" /><path d="M9.5 6h11" /><circle cx="4.5" cy="12" r="2" /><path d="M9.5 12h11" /><circle cx="4.5" cy="18" r="2" /><path d="M9.5 18h11" /></svg>
);
const IcWarn = ({ s = 13 }: { s?: number }) => (
  <svg width={s} height={s} viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2.4" strokeLinecap="round" strokeLinejoin="round" role="img" aria-label="Gagal" style={{ color: '#f87171' }}><path d="m21.73 18-8-14a2 2 0 0 0-3.46 0l-8 14A2 2 0 0 0 4 21h16a2 2 0 0 0 1.73-3Z" /><path d="M12 9v4" /><path d="M12 17h.01" /></svg>
);

function Cell({ p, onOpen, syncTick, selMode, selected, active, onToggle, onCtx, ocr, twin, onPeek, onPeekMenu }: {
  p: PhotoRec; onOpen: () => void; syncTick: number | null;
  selMode: boolean; selected: boolean; active?: boolean; onToggle: () => void; onCtx: (p: PhotoRec, x: number, y: number) => void; ocr?: boolean; twin?: string[];
  onPeek?: (p: PhotoRec, x: number, y: number) => void; onPeekMenu?: (p: PhotoRec, x: number, y: number) => void; // R59: Quick Look (tak diteruskan saat mode seret aktif) — R93: +posisi tekan
}) {
  const [t, setT] = useState<Blob | null>(null);
  useEffect(() => {
    if (t) return;
    let ok = true;
    ensureThumb(p.id, false).then((b) => ok && setT(b));
    return () => { ok = false; };
  }, [p.id, p.loc, syncTick, t]);
  const url = useObjectUrl(t);
  const aud = isAudio(p);
  // R59: Quick Look — R104 (spesifikasi staf 2026-12-01): TAHAN kartu sampai
  // ±1 dtk (cincin progres mengisi mulai ±0,35 dtk) → Quick Look terbuka TANPA
  // menu konteks; menu hanya lewat tombol TITIK TIGA di pojok kartu Quick Look.
  // LEPAS antara PEEK_TAP_MS (0,25 dtk) dan 1 dtk → menu klik-kanan biasa
  // ("bila dia tekan kurang dari satu detik ya yang muncul pop up menu
  // seperti biasa"). Ketukan < 0,25 dtk tetap ketukan biasa = buka Detail.
  // Mouse tak berubah: klik = buka Detail, klik kanan = menu. Mode seret
  // (dragOn) memakai tahan 320ms sendiri — induk tak meneruskan onPeek saat itu.
  const tPeek = useRef<number | null>(null);
  const tRing = useRef<number | null>(null);
  const startPos = useRef<{ x: number; y: number } | null>(null);
  const downAt = useRef(0);
  const longFired = useRef(false);
  // R104: cincin progres (muncul ±0,35 dtk, penuh 1 dtk) — lihat .peckring di app.css
  const ringHidup = useRef(false);
  const [ringTampil, setRingTampil] = useState(false);
  useEffect(() => () => {
    if (tPeek.current != null) clearTimeout(tPeek.current);
    if (tRing.current != null) clearTimeout(tRing.current);
  }, []);
  const clearHold = () => {
    if (tPeek.current != null) { clearTimeout(tPeek.current); tPeek.current = null; }
    if (tRing.current != null) { clearTimeout(tRing.current); tRing.current = null; }
  };
  // R60: kartu yang sedang terbuka di panel kanan — sorot + pastikan terlihat
  const ref = useRef<HTMLButtonElement | null>(null);
  useEffect(() => { if (active) ref.current?.scrollIntoView({ block: 'nearest', inline: 'nearest' }); }, [active]);
  return (
    <button ref={ref} className={`cell${aud ? ' audcell' : ''}${active ? ' dp-on' : ''}`} style={url ? { width: '100%', height: '100%', backgroundImage: `url(${url})` } : { width: '100%', height: '100%' }}
      onPointerDown={(e) => {
        longFired.current = false;
        ringHidup.current = false;
        if (gridPinchActive()) return; // R107: cubit 2 jari grid sedang berlangsung — bukan tekan-lama
        if (!onPeek || !onPeekMenu || !peekAllowed(p.kind, selMode, e.pointerType)) return;
        startPos.current = { x: e.clientX, y: e.clientY };
        downAt.current = Date.now();
        clearHold();
        tRing.current = window.setTimeout(() => { // R104: ±0,35 dtk — cincin muncul & mulai mengisi
          tRing.current = null;
          if (longFired.current || gridPinchActive()) return; // R107: jari ke-2 mendarat = cubit, bukan tekan-lama
          ringHidup.current = true;
          setRingTampil(true);
          try { navigator.vibrate?.(10); } catch { /* iPhone tak punya getar */ }
        }, PEEK_RING_MS);
        tPeek.current = window.setTimeout(() => { // R104: 1 dtk — Quick Look SAJA, tanpa menu
          tPeek.current = null;
          if (gridPinchActive()) { startPos.current = null; return; } // R107: cubit mengambil alih
          longFired.current = true;
          ringHidup.current = false;
          setRingTampil(false);
          const sp = startPos.current;
          onPeek(p, sp?.x ?? 0, sp?.y ?? 0);
        }, PEEK_LOOK_MS);
      }}
      onPointerMove={(e) => {
        if (gridPinchActive()) { clearHold(); startPos.current = null; setRingTampil(false); ringHidup.current = false; return; } // R107: cubit grid — batalkan tekan-lama
        if ((tPeek.current == null && tRing.current == null) || !startPos.current) return;
        const dx = e.clientX - startPos.current.x, dy = e.clientY - startPos.current.y;
        const jauh = dx * dx + dy * dy;
        if (!ringHidup.current && jauh > PEEK_MOVE_PX * PEEK_MOVE_PX) { clearHold(); startPos.current = null; } // bergeser = maksud menggulir
        else if (ringHidup.current && jauh > PEEK_DRIFT_PX * PEEK_DRIFT_PX) { clearHold(); startPos.current = null; setRingTampil(false); ringHidup.current = false; } // geser jauh saat cincin = batal
      }}
      onPointerUp={(e) => { // R104: lepas SEBELUM Quick Look (0,25–1 dtk) → menu klik-kanan biasa
        clearHold();
        setRingTampil(false);
        ringHidup.current = false;
        // startPos null = tahanan sudah batal (maksud menggulir) → jangan buka menu
        // R107: cubit grid sedang berlangsung → jangan buka menu juga
        if (!longFired.current && startPos.current !== null && !gridPinchActive() && Date.now() - downAt.current >= PEEK_TAP_MS) {
          longFired.current = true; // telan klik sisa tahan-lama
          onPeekMenu?.(p, e.clientX, e.clientY);
        }
        startPos.current = null;
      }}
      onPointerCancel={() => { clearHold(); startPos.current = null; setRingTampil(false); ringHidup.current = false; }}
      onClick={(e) => {
        if (longFired.current) { longFired.current = false; e.preventDefault(); return; } // klik sisa tahan-lama: telan
        if (selMode) onToggle(); else onOpen();
      }}
      onContextMenu={(e) => { e.preventDefault(); if (longFired.current) return; onCtx(p, e.clientX, e.clientY); }}
      aria-label={photoNames(p).join(', ') || 'Media'} aria-pressed={selMode ? selected : undefined}>
      {ringTampil && <svg className="peckring" viewBox="0 0 44 44" aria-hidden="true"><circle className="pr-bg" cx="22" cy="22" r="18" /><circle className="pr-fg" cx="22" cy="22" r="18" /></svg>}
      {selMode && <span className={`selcheck ${selected ? 'on' : ''}`}>{selected ? '✓' : ''}</span>}
      {p.kind === 'video' && <span className="vidmark">▶</span>}
      {p.kind === 'video' && videoFormatOf(p.mime, p.filename) === 'webm' && <span className="vfmt webm oncell" title="WebM — tidak dapat diputar di iPhone/iPad">WebM</span>}
      {aud && <span className="audmark" aria-hidden="true">♪</span>}
      {ocr && <span className="ocrmark" aria-hidden="true">Aa</span>}
      {!selMode && twin && twin.length >= 2 && <span className="twinmark" title={`Foto kembar — ${twin.length} foto mirip terdeteksi (indeks perangkat ini)`}>×{twin.length}</span>}
      {!selMode && !!p.starred && <span className="starmark" title="Favorit" aria-label="Favorit">★</span>}
      {!url && p.loc === 'none' && (
        <span className="cell-ph" aria-hidden="true"><CloudOff size={18} /><IcCloud /></span>
      )}
      <span className={`st ${cls(p.state)}`} title={syncBadgeTitle(p)}>{label(p)}</span>
    </button>
  );
}

function Row({ p, onOpen, syncTick, selMode, selected, active, onToggle, onCtx, ocr, twin }: {
  p: PhotoRec; onOpen: () => void; syncTick: number | null;
  selMode: boolean; selected: boolean; active?: boolean; onToggle: () => void; onCtx: (p: PhotoRec, x: number, y: number) => void; ocr?: boolean; twin?: string[];
}) {
  const [t, setT] = useState<Blob | null>(null);
  useEffect(() => {
    if (t) return;
    let ok = true;
    ensureThumb(p.id, false).then((b) => ok && setT(b));
    return () => { ok = false; };
  }, [p.id, p.loc, syncTick, t]);
  const url = useObjectUrl(t);
  // R60: baris yang sedang terbuka di panel kanan — sorot + pastikan terlihat
  const ref = useRef<HTMLTableRowElement | null>(null);
  useEffect(() => { if (active) ref.current?.scrollIntoView({ block: 'nearest', inline: 'nearest' }); }, [active]);
  return (
    <tr ref={ref} className={`${selected ? 'trsel' : ''}${active ? ' dp-on' : ''}`} onClick={selMode ? onToggle : onOpen}
      onContextMenu={(e) => { e.preventDefault(); onCtx(p, e.clientX, e.clientY); }}>
      {selMode && <td className="tchk"><input type="checkbox" checked={selected} readOnly aria-label={`Pilih ${photoNames(p).join(', ') || 'media'}`} /></td>}
      <td className="tthumb">{url ? <img src={url} alt="" /> : <span className="tthumb-ph" />}</td>
      <td className="tfile">{!!p.starred && <span className="tstar" title="Favorit">★ </span>}{twin && twin.length >= 2 && <span className="twin-ic" title={`Foto kembar — ${twin.length} foto mirip terdeteksi (R31)`}><Copy size={11} aria-hidden="true" /></span>}{ocr && <span className="ocr-ic" title="Punya teks OCR tersimpan (R30)"><FileText size={11} aria-hidden="true" /></span>}{p.kind === 'video' && <span className="tvid">▶ </span>}{p.kind === 'video' && videoFormatOf(p.mime, p.filename) === 'webm' && <span className="vfmt webm" title="WebM — tidak dapat diputar di iPhone/iPad">WebM</span>}{isAudio(p) && <span className="tvid">♪ </span>}{p.filename || '—'}</td>
      <td title={photoNames(p).join(', ')}>{photoNames(p).join(', ') || '—'}</td>
      <td>{p.className || '—'}</td>
      <td className="tfile">{p.activityName || '—'}</td>
      <td className="tnote">{p.note || ''}</td>
      <td>{p.deviceLabel || p.deviceId.slice(0, 8)}</td>
      <td className="twhen">{new Date(p.capturedAt).toLocaleDateString('id-ID')}</td>
      <td><span className={`tchip ${cls(p.state)}`} title={syncBadgeTitle(p)}>{label(p)}</span></td>
    </tr>
  );
}

/** R29: baris Rincian — thumbnail besar + info lengkap (mode tampilan Rincian). */
function DetailRow({ p, onOpen, syncTick, selMode, selected, active, onToggle, onCtx, ocrWords, twin, slLabels }: {
  p: PhotoRec; onOpen: () => void; syncTick: number | null;
  selMode: boolean; selected: boolean; active?: boolean; onToggle: () => void; onCtx: (p: PhotoRec, x: number, y: number) => void; ocrWords?: number | null; twin?: string[]; slLabels?: string[];
}) {
  const [t, setT] = useState<Blob | null>(null);
  useEffect(() => {
    if (t) return;
    let ok = true;
    ensureThumb(p.id, false).then((b) => ok && setT(b));
    return () => { ok = false; };
  }, [p.id, p.loc, syncTick, t]);
  const url = useObjectUrl(t);
  const aud = isAudio(p);
  // R60: baris yang sedang terbuka di panel kanan — sorot + pastikan terlihat
  const ref = useRef<HTMLButtonElement | null>(null);
  useEffect(() => { if (active) ref.current?.scrollIntoView({ block: 'nearest', inline: 'nearest' }); }, [active]);
  return (
    <button ref={ref} className={'drow' + (selected ? ' drow-sel' : '') + (active ? ' dp-on' : '')} onClick={selMode ? onToggle : onOpen}
      onContextMenu={(e) => { e.preventDefault(); onCtx(p, e.clientX, e.clientY); }}>
      {selMode && <span className={`selcheck ${selected ? 'on' : ''}`}>{selected ? '✓' : ''}</span>}
      {url
        ? <img src={url} alt="" className="drow-thumb" />
        : <span className="drow-thumb drow-ph" aria-hidden="true">{aud ? '♪' : p.kind === 'video' ? '▶' : '·'}</span>}
      <span className="drow-body">
        <b className="drow-name">{photoNames(p).join(', ') || p.filename || 'Draft belum diberi nama'}</b>
        <span className="drow-sub">{[p.className, p.activityName].filter(Boolean).join(' · ') || '—'}</span>
        <span className="drow-sub dim">{new Date(p.capturedAt).toLocaleString('id-ID')} · {formatBytes(p.size)}{p.deviceLabel ? ` · ${p.deviceLabel}` : ''}</span>
        {ocrWords != null && ocrWords > 0 && <span className="ocr-chip" title="Teks OCR tersimpan di perangkat ini — bisa dicari"><FileText size={11} aria-hidden="true" />{ocrWords} kata</span>}
        {twin && twin.length >= 2 && <span className="twin-chip" title="Ada foto kembar (nyaris sama) — indeks perangkat ini"><Copy size={11} aria-hidden="true" />kembar ×{twin.length}</span>}
        {!!p.starred && <span className="twin-chip" title="Favorit — terlihat di semua perangkat"><Star size={11} aria-hidden="true" />favorit</span>}
        {slLabels && slLabels.length > 0 && <span className="sl-chip" title="Label pintar (AI di perangkat ini) — bisa difilter"><Tags size={11} aria-hidden="true" />{slLabels.slice(0, 2).join(' · ')}{slLabels.length > 2 ? ` +${slLabels.length - 2}` : ''}</span>}
      </span>
      <span className={`tchip ${cls(p.state)}`} title={syncBadgeTitle(p)}>{label(p)}</span>
    </button>
  );
}

/** R104: Quick Look ala Finder — kartu KECIL (±⅓ layar) di sisi BERLAWANAN
 *  titik tekan, terbuka setelah menahan kartu galeri ±1 dtk (spesifikasi staf
 *  2026-12-01). TIDAK lagi menutup saat jari dilepas — kartu TETAP TERBUKA
 *  supaya tombol TITIK TIGA (⋮) di pojoknya bisa diketuk: itu yang membuka
 *  menu klik-kanan (menu konteks tidak lagi muncul bersama Quick Look).
 *  Tutup dengan: ketuk kartu / ketuk di luarnya / geser jauh (PEEK_DRIFT_PX) /
 *  Esc. Foto: mini dulu lalu ASLI otomatis dimuat (blobForExport — cache
 *  sesi) supaya tajam. Video: poster mini lalu diputar langsung (senyap,
 *  streaming bila hanya ada di cloud; berkas lokal bila ada).
 *  R107: selama kartu terbuka, SELURUH isi galeri di belakangnya di-blur +
 *  digelapkan (kain .ql-scrim + CSS data-ql, dipasang layar ini) supaya fokus;
 *  menu klik-kanan hanya lewat tombol titik-tiga di pojok kartu — gestur
 *  tahan-lama di kartu lain tertutup kain, kartu tak terganggu apa pun. */
function QuickLook({ p, px, py, onMenu, onClose }: { p: PhotoRec; px: number; py: number; onMenu: (x: number, y: number) => void; onClose: () => void }) {
  const isVid = p.kind === 'video';
  const rootRef = useRef<HTMLDivElement | null>(null);
  const [t, setT] = useState<Blob | null>(null); // mini (foto) / poster (video)
  const [full, setFull] = useState<Blob | null>(null); // R93: asli foto (tajam)
  const [vb, setVb] = useState<Blob | null>(null); // R93: berkas video lokal bila ada
  useEffect(() => {
    let ok = true;
    ensureThumb(p.id, false).then((b) => { if (ok) setT(b); });
    if (!isVid) blobForExport(p).then((b) => { if (ok && b) setFull(b); }).catch(() => {});
    else if (p.loc !== 'none') getBlob(p.id, p.loc).then((b) => { if (ok && b) setVb(b); }).catch(() => {});
    return () => { ok = false; };
  }, [p.id, p.loc, isVid]);
  const thumbUrl = useObjectUrl(t);
  const fullUrl = useObjectUrl(full);
  const vUrl = useObjectUrl(vb);
  const [openedAt] = useState(() => Date.now()); // R105: masa rahia anti-kedip
  useEffect(() => {
    // R104: kartu TETAP TERBUKA setelah jari dilepas. Tutup bila:
    //  - ketuk/ketuk-tahan DI LUAR kartu (pointerdown), atau
    //  - jari yang menahan bergeser jauh (maksud menggulir), atau
    //  - Esc.
    // R105: kartu terbuka SAAT JARI MASIH MENAHAN — peristiwa pointerdown hantu
    // dari pelepasan/retarget iOS dalam masa rahia diabaikan (dulu kartu
    // terkedip: muncul sepersekian detik lalu tertutup sendiri).
    // R107: menu klik-kanan (titik-tiga) adalah PENDAMPING kartu, bukan "luar" —
    // ketuk/geser DI DALAM menu tidak menutup kartu (dulu kartu selalu sudah
    // tertutup saat menu terbuka, jadi tak pernah tabrakan; kini keduanya hidup
    // bersama supaya cincin penanda menempel pada kartunya).
    const dalamMenu = (t: EventTarget | null) => t instanceof Element && !!t.closest('.ctxmenu');
    const down = (e: PointerEvent) => {
      if (inGrace(openedAt)) return;
      if (dalamMenu(e.target)) return; // R107: ketuk item menu = aksi menu, bukan tutup kartu
      if (rootRef.current && !rootRef.current.contains(e.target as Node)) onClose();
    };
    const key = (e: KeyboardEvent) => { if (e.key === 'Escape') onClose(); };
    let origin: { x: number; y: number } | null = null;
    const move = (e: PointerEvent) => { // bergeser jauh = tutup (maksud menggulir)
      if (!e.isPrimary) return;
      if (dalamMenu(e.target)) return; // R107: menggeser menu menyamping ≠ maksud menutup kartu
      if (!origin) origin = { x: e.clientX, y: e.clientY };
      const dx = e.clientX - origin.x, dy = e.clientY - origin.y;
      if (dx * dx + dy * dy > PEEK_DRIFT_PX * PEEK_DRIFT_PX) onClose();
    };
    window.addEventListener('pointerdown', down, true);
    window.addEventListener('pointermove', move);
    window.addEventListener('keydown', key);
    return () => {
      window.removeEventListener('pointerdown', down, true);
      window.removeEventListener('pointermove', move);
      window.removeEventListener('keydown', key);
    };
  }, [onClose, openedAt]);
  // tampil di sisi berlawanan titik tekan: tekan di paruh atas -> kartu di bawah
  const below = py > 0 && py < (typeof window !== 'undefined' ? window.innerHeight * 0.5 : 1e9);
  const nama = photoNames(p).join(', ') || p.filename || 'Draft belum diberi nama';
  // R104: tombol titik tiga — buka menu klik-kanan di dekat tombol
  const bukaMenu = (e: React.MouseEvent<HTMLButtonElement>) => {
    e.stopPropagation();
    const r = e.currentTarget.getBoundingClientRect();
    onMenu(Math.min(r.left, window.innerWidth - 24), r.bottom + 6);
  };
  return (
    <div ref={rootRef} className={`qlk${below ? ' bawah' : ''}`} role="dialog" aria-label="Pratinjau cepat media" onPointerDown={(e) => { e.stopPropagation(); if (!inGrace(openedAt)) onClose(); }}> {/* R105: ketuk kartu menutup — tapi jangan saat masa rahia (pointerdown hantu iOS menarget kartu sendiri) */}
      <button className="qlk-more" type="button" onClick={bukaMenu} onPointerDown={(e) => e.stopPropagation()}
        aria-label="Menu lainnya — buka, ubah nama, bagikan, unduh, hapus, dll." title="Menu lainnya">
        <MoreVertical size={17} />
      </button>
      {isVid
        ? <video className="qlk-img" src={vUrl || `/api/photos/${p.id}/content`} muted playsInline autoPlay loop preload="metadata" />
        : (fullUrl || thumbUrl)
          ? <img className="qlk-img" src={(fullUrl ?? thumbUrl) || ''} alt={nama} />
          : <div className="qlk-load"><Eye size={22} aria-hidden="true" />memuat…</div>}
      <div className="qlk-cap">
        <b className="qlk-name">{nama}</b>
        <span className="qlk-sub">{new Date(p.capturedAt).toLocaleString('id-ID')}</span>
        {!isVid && !fullUrl && thumbUrl && <span className="qlk-hint">memuat asli…</span>}
      </div>
    </div>
  );
}

/** R57: navigasi antar item di modal Detail — panah ‹ › + usap kiri/kanan.
 *  `prev`/`next` null = tidak ada tetangga di sisi itu (tombol disembunyikan). */
type DetailNav = { prev: (() => void) | null; next: (() => void) | null };

/** R112: buka Editor video — aplikasi terpisah OpenReel (ala CapCut) di /editor/.
 *  Semua editing (potong/teks/efek/musik/ekspor) diproses DI PERANGKAT pemakai;
 *  dipakai dari kartu Detail (alat video) maupun menu konteks galeri. */
function goEditor() {
  if (!openVideoEditor()) toast('Perangkat ini belum mendukung Editor video (butuh WebCodecs — Chrome/Edge 94+, Safari 16.4+, Firefox 130+). Gunakan HP/PC lain untuk mengedit.', 'err', 6000);
}

function Detail({ ai, p, nav, veEng, pane, onClose, onEdit, folderName, ocrEntry, onSaveOcr, onDeleteOcr, twinPeers = [], slEntry, onSuggestSl, onSaveSl, onDeleteSl }: { ai: AiModules; p: PhotoRec; nav?: DetailNav; veEng?: 'webcodecs' | 'realtime' | null; pane?: boolean; onClose: () => void; onEdit: () => void; folderName?: string; ocrEntry?: OcrEntry; onSaveOcr: (text: string) => Promise<void>; onDeleteOcr: () => Promise<void>; twinPeers?: { id: string; name: string; at: number }[]; slEntry?: SlEntry; onSuggestSl: (onProgress: (label: string, pct: number | null) => void) => Promise<SlSuggestion[]>; onSaveSl: (labels: string[]) => Promise<void>; onDeleteSl: () => Promise<void> }) {
  const [blob, setBlob] = useState<Blob | null>(null);
  const [thumb, setThumb] = useState<Blob | null>(null);
  const [dl, setDl] = useState(false);
  const [sh, setSh] = useState(false);
  // R105 (permintaan staf 2026-12-02): selama kartu Detail (foto/video/audio)
  // terbuka, PIL NAVIGASI DISEMBUNYIKAN — dulu pil menutupi baris aksi di dasar
  // kartu. Pil kembali otomatis saat kartu ditutup (mount/unmount).
  useEffect(() => {
    setNavHidden(true);
    return () => setNavHidden(false);
  }, []);
  const [loaded, setLoaded] = useState(false);
  const vidRef = useRef<HTMLVideoElement>(null);
  const [frameBusy, setFrameBusy] = useState(false);
  // R18b: tag momen video (lokal per perangkat)
  const [moments, setMoments] = useState<MomentTag[]>([]);
  const [momLabel, setMomLabel] = useState('');
  // R19: studio video — durasi dari FrameStrip + potong salinan
  const [vdur, setVdur] = useState<number | null>(null);
  // Rilis 20: ekstrak suara video → WAV
  const [extOpen, setExtOpen] = useState(false);
  const [extBusy, setExtBusy] = useState(false);
  const [extPct, setExtPct] = useState<number | null>(null);
  const [extLabel, setExtLabel] = useState('');
  const [extErr, setExtErr] = useState('');
  // R25: bersihkan suara (peredam derau) untuk audio & video
  const [dnOpen, setDnOpen] = useState(false);
  const [dnBusy, setDnBusy] = useState(false);
  const [dnPct, setDnPct] = useState<number | null>(null);
  const [dnLabel, setDnLabel] = useState('');
  const [dnErr, setDnErr] = useState('');
  const [dnLevel, setDnLevel] = useState<DenoiseLevel>(DEFAULT_DENOISE_LEVEL);
  const [adur, setAdur] = useState<number | null>(null);
  // R26: baca teks di foto (OCR) untuk foto
  const [ocrBusy, setOcrBusy] = useState(false);
  const [ocrPct, setOcrPct] = useState<number | null>(null);
  const [ocrLabel, setOcrLabel] = useState('');
  const [ocrErr, setOcrErr] = useState('');
  const [ocrText, setOcrText] = useState('');
  // R30: simpan teks OCR ke korpus pencarian (lokal per perangkat)
  const [ocrSaveBusy, setOcrSaveBusy] = useState(false);
  const [ocrSaveErr, setOcrSaveErr] = useState('');
  // R32: label pintar — saran label AI dari teks foto (lokal per perangkat)
  const [dslBusy, setDslBusy] = useState(false);
  const [dslPct, setDslPct] = useState<number | null>(null);
  const [dslLbl, setDslLbl] = useState('');
  const [dslErr, setDslErr] = useState('');
  const [dslSug, setDslSug] = useState<SlSuggestion[] | null>(null);
  const [dslPick, setDslPick] = useState<Set<string>>(new Set());
  // R34: bersih salinan lokal (per foto)
  const [lcl, setLcl] = useState(false);
  // R39: editor foto lengkap — modal sunting (hasil = salinan baru, asli tak berubah)
  const [peOpen, setPeOpen] = useState(false);
  // R57: kepala modal ringkas — nama file paling atas; rincian di balik tombol (i);
  // alat video (tag/potong/sunting/suara/bersihkan) jadi strip ikon akordeon.
  const [infoOpen, setInfoOpen] = useState(false);
  const [vtool, setVtool] = useState<null | 'tag' | 'sound' | 'clean' | 'convert' | 'editor'>(null); // R112: 'trim'/'edit'/'studio' dipensiunkan — satu editor: OpenReel
  // R58: konversi WebM -> MP4 (perbaikan video iPhone) — salinan baru, progres + jujur
  const [cvBusy, setCvBusy] = useState(false);
  const [cvPct, setCvPct] = useState<number | null>(null);
  const [cvLabel, setCvLabel] = useState('');
  const [cvErr, setCvErr] = useState('');
  const swipe = useRef<{ x: number; y: number } | null>(null);
  // R107 (permintaan staf 2026-12-02): USAP KE BAWAH pada kartu Detail →
  // kartu MENGIKUTI jari lalu menutup (dorongan jauh ATAU sentakan cepat —
  // keputusan di lib/swipeclose.ts, teruji unit). Hanya dari kepala kartu &
  // area media (bukan tombol/pemutar/panel yang punya gesture sendiri);
  // zoom aktif → jari memindah media (R61), bukan menutup kartu.
  const sheetRef = useRef<HTMLDivElement | null>(null);
  const [sdY, setSdY] = useState(0); // geser kartu mengikuti jari (px)
  const sdNow = useRef(0);
  useEffect(() => {
    const el = sheetRef.current;
    if (!el) return;
    let t0: { x: number; y: number; at: number } | null = null;
    let seret = false;
    const start = (e: TouchEvent) => {
      seret = false; t0 = null; sdNow.current = 0;
      if (e.touches.length !== 1) return;
      const tgt = e.target as HTMLElement | null;
      if (!tgt || !tgt.closest('.dhead, .dmedia')) return; // hanya kepala kartu & area media
      if (tgt.closest('button, input, textarea, select, video, audio, a, [role="toolbar"], .frstrip, .dzctl, .dacts, .dtools')) return;
      if (pzRef.current?.isZoomed) return; // R61: zoom aktif → usap = geser media
      t0 = { x: e.touches[0].clientX, y: e.touches[0].clientY, at: Date.now() };
    };
    const move = (e: TouchEvent) => {
      if (!t0 || e.touches.length !== 1) return;
      const t = e.touches[0];
      const dy = t.clientY - t0.y;
      if (!seret) {
        const dx = Math.abs(t.clientX - t0.x);
        if (dy < SWIPE_START_PX || dy <= dx * SWIPE_DOMINANT) return; // tunggu arah jelas: ke bawah
        seret = true;
      }
      if (dy > 0) { e.preventDefault(); sdNow.current = dy; setSdY(dy); }
    };
    const end = () => {
      if (!t0) return;
      const dur = Date.now() - t0.at;
      t0 = null;
      if (seret) {
        seret = false;
        const d = sdNow.current; sdNow.current = 0; setSdY(0);
        if (swipeDownClose(d, dur)) onClose(); // usap jauh / sentakan cepat → tutup kartu
      }
    };
    el.addEventListener('touchstart', start, { passive: true });
    el.addEventListener('touchmove', move, { passive: false });
    el.addEventListener('touchend', end, { passive: true });
    el.addEventListener('touchcancel', end, { passive: true });
    return () => {
      el.removeEventListener('touchstart', start);
      el.removeEventListener('touchmove', move);
      el.removeEventListener('touchend', end);
      el.removeEventListener('touchcancel', end);
    };
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, []);
  // R61: mesin zoom media Detail — pinch 2 jari, geser saat zoom, ketuk-dua-kali
  // (1x↔2,5x), roda mouse/trackpad, tombol +/−. ARBITRASI GESTURE: saat belum
  // zoom (1x) mesin TIDAK menyentuh gesture 1 jari → usap antar-item (R57) tetap
  // jalan; begitu zoom aktif, usap 1 jari = geser media (pindah item ditahan).
  const dzVpRef = useRef<HTMLDivElement>(null);
  const dzStRef = useRef<HTMLDivElement>(null);
  const pzRef = useRef<PinchZoom | null>(null);
  const [dzLabel, setDzLabel] = useState('1×');
  const isVideo = p.kind === 'video';
  // R58: lencana format video — WebM tak bisa diputar di iPhone/iPad (akar keluhan staf)
  const fmt = isVideo ? videoFormatOf(p.mime, p.filename) : null;
  const audio = isAudio(p);
  // R89: gerbang Sunting video = ADA MESIN — 'webcodecs' (cepat) ATAU
  // 'realtime' (MediaRecorder, ± selama durasi video). R57 dulu menyembunyikan
  // menu total di perangkat tanpa H.264 'avc' — akar "fiturnya tidak ada" di
  // lapangan; sekarang editor tampil bila salah satu mesin hidup.
  const engNow = veEng ?? (videoEditorSupported() ? 'webcodecs' : realtimeEngineSupported() ? 'realtime' : null);
  const veConv = engNow === 'webcodecs' || recorderMp4Supported(); // R89: konversi WebM→MP4 butuh mesin yang pasti menghasilkan MP4
  const hasPrev = !!nav?.prev;
  const hasNext = !!nav?.next;
  // R57: panah kiri/kanan di papan tombol (desktop) — usap tetap utama di HP.
  useEffect(() => {
    if (!nav) return;
    const onKey = (e: KeyboardEvent) => {
      if (e.key === 'ArrowLeft' && nav.prev) nav.prev();
      else if (e.key === 'ArrowRight' && nav.next) nav.next();
    };
    window.addEventListener('keydown', onKey);
    return () => window.removeEventListener('keydown', onKey);
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [nav?.prev, nav?.next]);
  useEffect(() => { setLoaded(false); setBlob(null); getBlob(p.id, p.loc).then((b) => { setBlob(b); setLoaded(true); }); }, [p.id, p.loc]);
  // R61: pasang mesin zoom pada viewport media (foto & video; audio tak perlu zoom).
  // Sekali per jenis media; ganti item = hardReset (lihat efek p.id di bawah).
  useEffect(() => {
    if (audio) return;
    const vp = dzVpRef.current, st = dzStRef.current;
    if (!vp || !st) return;
    const pz = new PinchZoom({
      onZoom: (z) => setDzLabel(z.s < 1.05 ? '1×' : `${z.s.toFixed(1).replace('.', ',')}×`),
    });
    pz.attach(vp, st);
    pzRef.current = pz;
    return () => { pz.detach(); pzRef.current = null; };
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [audio]);
  // R61: pindah item (usap/panah/klik kartu lain) → kembali 1x tanpa sisa transform
  useEffect(() => { pzRef.current?.hardReset(); setDzLabel('1×'); }, [p.id]);
  useEffect(() => { if (!blob && !isVideo && !audio) ensureThumb(p.id, true).then(setThumb); }, [p.id, blob, isVideo, audio]);
  useEffect(() => { prefetchExportBlob(p); }, [p.id, p.loc, p.size]);
  useEffect(() => { setMoments(getMoments(p.id)); setMomLabel(''); }, [p.id]);
  useEffect(() => { setVdur(null); setExtOpen(false); setExtErr(''); setExtBusy(false); setExtPct(null); setAdur(null); setDnOpen(false); setDnBusy(false); setDnPct(null); setDnErr(''); setDnLevel(DEFAULT_DENOISE_LEVEL); setOcrBusy(false); setOcrPct(null); setOcrErr(''); setOcrText(ocrEntry?.text ?? ''); setDslBusy(false); setDslPct(null); setDslLbl(''); setDslErr(''); setDslSug(null); setDslPick(new Set()); setCvBusy(false); setCvPct(null); setCvLabel(''); setCvErr(''); }, [p.id]);
  const url = useObjectUrl(isVideo ? blob : blob ?? thumb);
  const missingLocal = loaded && !blob && p.loc !== 'none';
  const remoteOnly = p.loc === 'none' || missingLocal;
  const when = new Date(p.capturedAt).toLocaleString('id-ID');

  async function grabFrame() {
    setFrameBusy(true);
    try {
      const r = await exportVideoFrame(p, vidRef.current?.currentTime ?? 0, vidRef.current);
      toast(`Frame tersimpan sebagai foto: ${r.filename}`, 'ok', 4500);
    } catch (e: any) { toast(e?.message ?? 'Gagal mengambil frame.', 'err', 4500); }
    finally { setFrameBusy(false); }
  }

  /** R58: konversi WebM → MP4 (salinan baru) — jalur perbaikan video iPhone.
   *  Pipeline = editor video tanpa edit (identitas): H.264 + AAC + muxer MP4;
   *  tombol hanya muncul di perangkat yang sanggup (gerbang veConv — mesin MP4). */
  async function runConvert() {
    setCvErr(''); setCvPct(0); setCvLabel('Menyiapkan…'); setCvBusy(true);
    try { vidRef.current?.pause(); } catch { /* */ }
    try {
      let src = blob;
      if (!src) {
        setCvLabel('Mengunduh video dari cloud…');
        src = await downloadFull(p);
      }
      if (!src) throw new Error('Video tidak tersedia. Periksa koneksi lalu coba lagi.');
      const r = await convertVideoToMp4(src, (pct, stage) => { setCvPct(pct); setCvLabel(stage); });
      setCvLabel('Menyimpan…');
      const saved = await saveEditedVideo(p, r.blob, '_mp4', r.mime);
      toast(`Konversi tersimpan: ${saved.filename}${r.audioKept ? '' : ' (tanpa suara — kebijakan browser)'}`, 'ok', 5000);
      setVtool(null);
    } catch (e: any) {
      setCvErr(e?.message ?? 'Gagal mengonversi video.');
    } finally {
      setCvBusy(false); setCvPct(null);
    }
  }
  // Rilis 20: ambil suara video → rekaman audio WAV baru (video asli utuh).
  async function runExtract() {
    setExtErr('');
    setExtBusy(true);
    setExtPct(null);
    setExtLabel('Menyiapkan…');
    try {
      vidRef.current?.pause();
    } catch { /* */ }
    try {
      let src = blob;
      if (!src) {
        setExtLabel('Mengunduh video dari cloud…');
        src = await downloadFull(p);
      }
      if (!src) throw new Error('Video tidak tersedia. Periksa koneksi lalu coba lagi.');
      const r = await extractAudioWav(src, (label, pct) => { setExtLabel(label); setExtPct(pct); });
      const saved = await saveAudioCopy(p, r.blob);
      toast(`Rekaman audio tersimpan: ${saved.filename}`, 'ok', 5000);
      setExtOpen(false);
    } catch (e: any) {
      setExtErr(e?.message ?? 'Gagal mengambil suara video.');
    } finally {
      setExtBusy(false);
      setExtPct(null);
    }
  }
  // R25: bersihkan suara (audio/video) → salinan WAV mono 32 kHz, derau diredam AI.
  async function runDenoise() {
    setDnErr('');
    setDnBusy(true);
    setDnPct(null);
    setDnLabel('Menyiapkan…');
    try {
      vidRef.current?.pause();
    } catch { /* */ }
    try {
      let src = blob;
      if (!src) {
        setDnLabel('Mengunduh media dari cloud…');
        src = await downloadFull(p);
      }
      if (!src) throw new Error('Media tidak tersedia. Periksa koneksi lalu coba lagi.');
      const r = await denoiseToWav(src, dnLevel, (label, pct) => { setDnLabel(label); setDnPct(typeof pct === 'number' ? pct : null); });
      setDnLabel('Menyimpan…');
      const saved = await saveDenoisedAudio(p, r.blob);
      toast(`Suara bersih tersimpan: ${saved.filename}`, 'ok', 5000);
      setDnOpen(false);
    } catch (e: any) {
      setDnErr(e?.message ?? 'Gagal membersihkan suara.');
    } finally {
      setDnBusy(false);
      setDnPct(null);
    }
  }
  // R26: baca teks di foto -> tampil + salin (foto asli tidak berubah).
  async function runOcr() {
    setOcrErr('');
    setOcrBusy(true);
    setOcrPct(null);
    setOcrText('');
    setOcrLabel('Menyiapkan…');
    try {
      let src = blob;
      if (!src) {
        setOcrLabel('Mengunduh foto dari cloud…');
        src = await downloadFull(p);
      }
      if (!src) throw new Error('Foto tidak tersedia. Periksa koneksi lalu coba lagi.');
      const text = await ocrPhoto(src, (label, pct) => { setOcrLabel(label); setOcrPct(typeof pct === 'number' ? pct : null); });
      setOcrText(text);
    } catch (e: any) {
      setOcrErr(e?.message ?? 'Gagal membaca teks.');
    } finally {
      setOcrBusy(false);
      setOcrPct(null);
    }
  }
  /** R30: simpan/perbarui teks foto ini ke korpus pencarian (lokal). */
  async function doSaveOcr() {
    setOcrSaveErr('');
    setOcrSaveBusy(true);
    try { await onSaveOcr(ocrText); }
    catch (e: any) { setOcrSaveErr(e?.message ?? 'Gagal menyimpan teks.'); }
    finally { setOcrSaveBusy(false); }
  }
  /** R32: minta saran label pintar untuk foto ini (mesin AI di perangkat). */
  async function runSlSuggest() {
    setDslErr(''); setDslBusy(true); setDslPct(null); setDslLbl('Menyiapkan mesin label…');
    try {
      const sug = await onSuggestSl((l, pct) => { setDslLbl(l); setDslPct(typeof pct === 'number' ? pct : null); });
      setDslSug(sug);
      setDslPick(new Set(sug.map((s) => s.label)));
    } catch (e: any) { setDslErr(e?.message ?? 'Gagal menghitung saran label.'); }
    finally { setDslBusy(false); setDslPct(null); }
  }
  /** R32: simpan label terpilih untuk foto ini. */
  async function doSaveSl() {
    setDslErr('');
    try {
      await onSaveSl([...dslPick]);
      setDslSug(null);
    } catch (e: any) { setDslErr(e?.message ?? 'Gagal menyimpan label.'); }
  }
  return (
    <div className={`modal${pane ? ' dp' : ''}`} onClick={onClose}>
      {/* R36: tombol tutup eksplisit — klik backdrop & Esc tetap bisa.
          R107: tombol tutup PINDAH ke kepala kartu (dulu ✕ melayang sendirian
          di pojok kanan atas) + usap kartu ke bawah juga menutup (efek .sheetRef
          di atas). R108 (permintaan staf): pindah LAGI ke KANAN tombol panah
          (Berikutnya) + dibuat MERAH — kerap salah ketuk saat mau pindah
          item; merah = jelas itu tombol tutup. Kartu pil kepala galeri kini
          send-to-back (z 45 < modal z 50) — tidak lagi menutupi tombol ini. */}
      <div ref={sheetRef} className="sheet" onClick={(e) => e.stopPropagation()}
        style={sdY > 0 ? { transform: `translateY(${sdY}px)`, transition: 'none' } : { transition: 'transform .22s cubic-bezier(.2,.9,.25,1)' }}>
        {/* R57: kepala modal ringkas — NAMA FILE paling atas (permintaan staf),
            rincian di balik tombol (i), panah ‹ › untuk pindah antar item. */}
        <div className="dhead">
          {(hasPrev || hasNext) && (
            <button className="dnav" onClick={() => nav?.prev?.()} disabled={!hasPrev} aria-label="Item sebelumnya" title="Sebelumnya (atau usap ke kanan)"><ChevronLeft size={20} /></button>
          )}
          <b className="dfname" title={p.filename || 'Draft belum diberi nama'}>{p.filename || 'Draft belum diberi nama'}</b>
          {fmt && <span className={`vfmt ${fmt}`} title={fmt === 'webm' ? 'Format WebM — tidak dapat diputar di iPhone/iPad' : 'Format MP4 — bisa diputar di semua perangkat'}>{fmt === 'webm' ? 'WebM' : 'MP4'}</span>}
          <button className={`icon-btn ${infoOpen ? 'on' : ''}`} onClick={() => setInfoOpen((v) => !v)} aria-pressed={infoOpen} aria-label="Info detail item" title="Info detail"><Info size={17} /></button>
          {(hasPrev || hasNext) && (
            <button className="dnav" onClick={() => nav?.next?.()} disabled={!hasNext} aria-label="Item berikutnya" title="Berikutnya (atau usap ke kiri)"><ChevronRight size={20} /></button>
          )}
          {/* R108 (permintaan staf): tombol tutup paling KANAN — di KANAN tombol
              panah (Berikutnya), dulu di kirinya & kerap salah ketuk; kini juga
              MERAH (.dclose) biar jelas itu tombol tutup, bukan tombol pindah. */}
          <button className="dnav dclose" onClick={onClose} aria-label="Tutup tampilan" title="Tutup (Esc atau usap kartu ke bawah)"><X size={18} /></button>
        </div>
        {/* R57: media — usap kiri/kanan untuk pindah item (panah & papan tombol juga bisa).
            R61: saat media sedang di-zoom, usap 1 jari = GESER media (bukan pindah item). */}
        <div className="dmedia"
          onTouchStart={(e) => { const t = e.touches[0]; swipe.current = { x: t.clientX, y: t.clientY }; }}
          onTouchEnd={(e) => {
            const t0 = swipe.current; swipe.current = null;
            if (!t0 || !nav || pzRef.current?.isZoomed) return; // R61: zoom aktif → usap jangan pindah item
            const t = e.changedTouches[0];
            const dx = t.clientX - t0.x, dy = t.clientY - t0.y;
            if (Math.abs(dx) > 56 && Math.abs(dx) > Math.abs(dy) * 1.4) { if (dx < 0) nav.next?.(); else nav.prev?.(); }
          }}>
          {audio ? (
            <audio className="daud" controls preload="metadata" src={blob ? (url ?? undefined) : `/api/photos/${p.id}/content`} onLoadedMetadata={(e) => setAdur(e.currentTarget.duration)} />
          ) : (
            <div className="dzvp" ref={dzVpRef}>
              <div className="dzst" ref={dzStRef}>
                {isVideo ? (
                  <video ref={vidRef} src={blob ? (url ?? undefined) : `/api/photos/${p.id}/content`} controls playsInline preload="metadata" />
                ) : url ? <img src={url} alt={photoNames(p).join(', ')} /> : <p className="empty">{remoteOnly ? 'Foto ada di cloud. Unduh untuk melihatnya.' : 'Berkas lokal tidak ditemukan.'}</p>}
              </div>
              {(isVideo || url) && (
                <div className="dzctl" role="toolbar" aria-label="Zoom media">
                  <button className="dzb" type="button" onClick={() => pzRef.current?.zoomBy(1 / 1.3)} aria-label="Perkecil" title="Perkecil"><ZoomOut size={15} /></button>
                  <button className={`dzb dzlab${dzLabel !== '1×' ? ' on' : ''}`} type="button" onClick={() => pzRef.current?.reset()} aria-label="Kembalikan ke ukuran penuh" title="Kembali 1×">{dzLabel}</button>
                  <button className="dzb" type="button" onClick={() => pzRef.current?.zoomBy(1.3)} aria-label="Perbesar" title="Perbesar"><ZoomIn size={15} /></button>
                </div>
              )}
            </div>
          )}
        </div>
        {/* R58: video WebM — catatan jujur di bawah media (badge + arah solusi).
            Di perangkat yang tak bisa konversi (iPhone), petunjuk mengarah ke Android/PC. */}
        {isVideo && fmt === 'webm' && (
          <p className="webm-note"><AlertTriangle size={15} aria-hidden="true" />{webmHint(fmt, veConv)}</p>
        )}
        {/* R57: foto — editor + unduh berdampingan 2 KOLOM (permintaan staf:
            ringkas); penjelasan lengkap ada di kepala modal editor itu sendiri. */}
        {!isVideo && !audio && (blob || p.state === 'synced') && (
          <div className="dtwo">
            <button className="btn" onClick={() => setPeOpen(true)} title="Buka editor foto — putar/pangkas/perbaiki; hasil = salinan baru" aria-label="Buka editor foto"><Crop size={17} />Editor</button>
            <button className="btn" disabled={dl} onClick={async () => {
              setDl(true);
              try {
                if (remoteOnly) { setBlob(await downloadFull(p)); toast('Foto asli tersimpan di perangkat ini.', 'ok'); }
                else { const okE = await exportPhoto(p); toast(okE ? 'Foto asli diunduh' : 'Gagal mengekspor', okE ? 'ok' : 'err'); }
              } catch (e: any) { toast(e?.status === 0 ? 'Tidak ada koneksi.' : e?.message || 'Gagal mengunduh foto.', 'err'); }
              finally { setDl(false); }
            }} title={remoteOnly ? 'Unduh foto asli ke perangkat ini' : 'Unduh / ekspor foto asli'} aria-label="Unduh foto asli"><Download size={17} />{dl ? 'Memuat…' : 'Unduh'}</button>
          </div>
        )}
        {isVideo && (blob
          ? <Suspense fallback={<div className="hint" style={{ marginTop: 8 }}>Menyiapkan strip video…</div>}>
              <FrameStrip blob={blob} playerRef={vidRef} onGrab={grabFrame} grabBusy={frameBusy}
                grabLabel="Jadikan foto di posisi ini (strip film)" onReady={setVdur} />
            </Suspense>
          : <button className="btn block" style={{ marginTop: 8 }} disabled={frameBusy} onClick={grabFrame}>
              <Camera size={16} />{frameBusy ? 'Mengambil frame… (video besar bisa lama)' : 'Jadikan foto frame saat ini (posisi pemutar)'}
            </button>
        )}
        {/* R57: alat video jadi STRIP IKON ringkas (permintaan staf: dulu 4 panel
            menumpuk & berantakan) — ketuk ikon untuk membuka panelnya, satu
            panel terbuka pada satu waktu. */}
        {isVideo && (
          <div className="dtools" role="toolbar" aria-label="Alat video">
            <button className={`btn ico${vtool === 'tag' ? ' primary' : ''}`} onClick={() => setVtool((v) => (v === 'tag' ? null : 'tag'))} aria-pressed={vtool === 'tag'} title="Tag momen — tandai detik penting, ketuk chip utk lompat" aria-label="Tag momen video"><Tag size={17} /></button>
            {isVideo && (
              <button className={`btn ico${vtool === 'editor' ? ' primary' : ''}`} onClick={() => setVtool((v) => (v === 'editor' ? null : 'editor'))} aria-pressed={vtool === 'editor'} title="Editor video (OpenReel) — ala CapCut: linimasa multi-jalur, teks, transisi, efek, musik, ekspor MP4; semua diproses di perangkat ini" aria-label="Editor video"><Clapperboard size={17} /></button>
            )}
            {veConv && fmt === 'webm' && (
              <button className={`btn ico${vtool === 'convert' ? ' primary' : ''}`} onClick={() => setVtool((v) => (v === 'convert' ? null : 'convert'))} aria-pressed={vtool === 'convert'} title="Konversi ke MP4 — salinan baru yang bisa diputar di iPhone/iPad" aria-label="Konversi ke MP4"><FileVideo size={17} /></button>
            )}
            <button className={`btn ico${vtool === 'sound' ? ' primary' : ''}`} onClick={() => setVtool((v) => (v === 'sound' ? null : 'sound'))} aria-pressed={vtool === 'sound'} title="Ambil suaranya — rekaman audio WAV baru dari video" aria-label="Ambil suaranya (WAV)"><Music size={17} /></button>
            {ai.denoise && denoiseSupported() && (
              <button className={`btn ico${vtool === 'clean' ? ' primary' : ''}`} onClick={() => setVtool((v) => (v === 'clean' ? null : 'clean'))} aria-pressed={vtool === 'clean'} title="Bersihkan suaranya — redam derau AI di perangkat" aria-label="Bersihkan suaranya"><Sparkles size={17} /></button>
            )}
          </div>
        )}
        {/* R57: audio — alat peredam derau juga jadi strip ikon. */}
        {audio && ai.denoise && denoiseSupported() && (blob || p.state === 'synced') && (
          <div className="dtools" role="toolbar" aria-label="Alat audio">
            <button className={`btn ico${vtool === 'clean' ? ' primary' : ''}`} onClick={() => setVtool((v) => (v === 'clean' ? null : 'clean'))} aria-pressed={vtool === 'clean'} title="Bersihkan suaranya — redam derau AI di perangkat" aria-label="Bersihkan suaranya"><Sparkles size={17} /></button>
          </div>
        )}
        {isVideo && vtool === 'tag' && (
          <div className="panel" style={{ marginTop: 10, marginBottom: 0 }}>
            <b><Tag size={15} /> Tag momen video<InfoDot title="Tag momen video" text={'Tandai detik penting (cth: sambutan, penampilan) — ketuk chip untuk melompat ke posisi itu. Tersimpan di perangkat ini, tidak diunggah.'} /></b>
            <div className="row" style={{ marginTop: 8 }}>
              <input className="input" style={{ flex: 1, minWidth: 0 }} maxLength={24} value={momLabel}
                onChange={(e) => setMomLabel(e.target.value)} placeholder="nama momen (opsional)" aria-label="Nama momen" />
              <button className="btn" onClick={() => {
                const t = vidRef.current?.currentTime ?? 0;
                const r = addMoment(p.id, t, momLabel);
                if (!r.ok) { toast(r.error, 'err'); return; }
                setMoments(r.tags); setMomLabel('');
                toast(`Tag ${fmtTs(t)} ditambahkan`, 'ok', 1600);
              }}><Tag size={16} />Tandai posisi pemutar</button>
            </div>
            {moments.length > 0 && (
              <div className="momchips" style={{ marginTop: 8 }}>
                {moments.map((m) => (
                  <span key={m.t} className="momchip">
                    <button className="momjump" title="Lompat ke posisi ini"
                      onClick={() => { const v = vidRef.current; if (v) { v.currentTime = m.t; v.play().catch(() => { }); } }}>
                      [{fmtTs(m.t)}]{m.label ? ` ${m.label}` : ''}
                    </button>
                    <button className="momdel" aria-label={`Hapus tag ${fmtTs(m.t)}`}
                      onClick={() => setMoments(removeMoment(p.id, m.t))}>×</button>
                  </span>
                ))}
              </div>
            )}
          </div>
        )}
        {/* R112: EDITOR VIDEO — OpenReel, aplikasi terpisah ala CapCut di /editor/
            (dist dibangun CI: .github/workflows/editor-build.yml). Semua editing
            (potong/teks/efek/musik/ekspor) diproses DI PERANGKAT ini — tidak ada
            media yang diunggah. R109/R110/R111 (studio built-in) dipensiunkan. */}
        {isVideo && (blob || p.state === 'synced') && vtool === 'editor' && (
          <div className="panel" style={{ marginTop: 10, marginBottom: 0 }}>
            <b><Clapperboard size={15} /> Editor video — ala CapCut, tanpa langganan</b>
            <p className="hint">Editor video lengkap yang berjalan di aplikasi ini: linimasa multi-jalur, teks &amp; takarir, transisi, efek, keyframe, musik, ekspor MP4 — semuanya diproses DI PERANGKAT ini, video tidak pernah diunggah. Impor video dari galeri HP (unduh dulu bila perlu), sunting, ekspor, lalu unggah hasilnya sebagai media baru. Video asli tidak pernah berubah.</p>
            <button className="btn primary" style={{ marginTop: 8 }} onClick={goEditor}><Clapperboard size={16} />Buka Editor video</button>
          </div>
        )}
        {/* R58: konversi WebM -> MP4 — perbaikan video iPhone (salinan baru _mp4). */}
        {isVideo && fmt === 'webm' && veConv && (blob || p.state === 'synced') && vtool === 'convert' && (
          <div className="panel" style={{ marginTop: 10, marginBottom: 0 }}>
            <b><FileVideo size={15} /> Konversi ke MP4 (salinan baru)<InfoDot title="Konversi ke MP4 (salinan baru)" text={'Video WebM tidak bisa diputar di iPhone/iPad. Konversi ini membuat SALINAN BARU berformat MP4 (nama berakhiran _mp4) yang bisa diputar di semua perangkat — video asli tidak berubah dan tetap tersimpan. Diproses di perangkat ini dengan WebCodecs: video digambar ulang mengikuti tingkat kompresi workspace, suara ikut bila browser mengizinkan, proses kira-kira selama durasi video (biarkan layar menyala).'} /></b>
            <p className="hint">Salinan MP4 langsung ikut antre unggah seperti media baru.</p>
            {(() => { const pl = vdur != null ? planVideoEdit(vdur, videoSpec()) : null; return pl
              ? (pl.ok
                ? <p className="hint">Video ini {fmtDur(vdur ?? 0)} — perkiraan hasil ±{(pl.estBytes / 1e6).toFixed(0)} MB. Layar harus tetap menyala selama proses.</p>
                : <p className="err-text" role="alert">{pl.error}</p>)
              : <p className="hint">Durasi belum terbaca — proses tetap bisa jalan; batas aman diperiksa ulang saat mulai.</p>; })()}
            {cvErr && <p className="err-text" role="alert">{cvErr}</p>}
            {cvBusy ? (
              <div style={{ marginTop: 10 }}>
                {cvPct != null ? (
                  <>
                    <div className="meter" role="progressbar" aria-valuenow={cvPct} aria-valuemin={0} aria-valuemax={100} aria-label="Progres konversi"><div style={{ width: `${cvPct}%` }} /></div>
                    <p className="hint">{cvLabel} {cvPct}% — jangan tutup layar ini.</p>
                  </>
                ) : <p className="hint">{cvLabel} — jangan tutup layar ini.</p>}
              </div>
            ) : (
              <div className="row" style={{ marginTop: 10 }}>
                <button className="btn primary" disabled={vdur != null && !planVideoEdit(vdur, videoSpec()).ok} onClick={runConvert}><FileVideo size={16} />Konversi &amp; simpan</button>
              </div>
            )}
          </div>
        )}
        {isVideo && (blob || p.state === 'synced') && vtool === 'sound' && (
          <div className="panel" style={{ marginTop: 10, marginBottom: 0 }}>
            <b><Music size={15} /> Ambil suaranya (WAV)<InfoDot title="Ambil suaranya (WAV)" text={'Membuat REKAMAN AUDIO BARU dari suara video — video asli tidak berubah. Hasil: WAV mono 32 kHz (±2 MB/menit), langsung ikut antre unggah seperti media lain.'} /></b>
            {!extOpen ? (
              <button className="btn" style={{ marginTop: 8 }} disabled={vdur == null || extBusy} onClick={() => { setExtErr(''); setExtOpen(true); }}>
                {vdur == null ? 'Durasi belum terbaca…' : `Ambil suara ${fmtDur(vdur)} → ±${(wavBytesFor(vdur) / 1e6).toFixed(1)} MB`}
              </button>
            ) : extBusy ? (
              <div style={{ marginTop: 10 }}>
                {extPct != null ? (
                  <>
                    <div className="meter" role="progressbar" aria-valuenow={extPct} aria-valuemin={0} aria-valuemax={100} aria-label="Progres ekstrak audio"><div style={{ width: `${extPct}%` }} /></div>
                    <p className="hint">{extLabel} {extPct}% — jangan tutup layar ini.</p>
                  </>
                ) : <p className="hint">{extLabel}</p>}
              </div>
            ) : (
              <>
                {(() => { const pl = planExtract(vdur ?? 0); return pl.ok
                  ? <p className="hint">Video ini {fmtDur(vdur ?? 0)} — perkiraan hasil ±{(pl.bytes / 1e6).toFixed(1)} MB (mono 32 kHz).</p>
                  : <p className="err-text" role="alert">{pl.error}</p>; })()}
                {extErr && <p className="err-text" role="alert">{extErr}</p>}
                <div className="row" style={{ marginTop: 10 }}>
                  <button className="btn primary" disabled={vdur == null || !planExtract(vdur ?? 0).ok} onClick={runExtract}><Music size={16} />Ekstrak &amp; simpan</button>
                  <button className="btn" onClick={() => setExtOpen(false)}>Batal</button>
                </div>
              </>
            )}
          </div>
        )}
        {(audio || isVideo) && ai.denoise && denoiseSupported() && (blob || p.state === 'synced') && vtool === 'clean' && (
          <div className="panel" style={{ marginTop: 10, marginBottom: 0 }}>
            <b><Sparkles size={15} /> Bersihkan suaranya (peredam derau)<InfoDot title="Bersihkan suaranya (peredam derau)" text={'Membuat SALINAN AUDIO BARU dengan derau latar diredam AI di perangkat ini — media asli tidak berubah. Dirancang untuk SUARA BICARA (pidato, sambutan, wawancara); musik atau bunyi non-bicara bisa ikut teredam. Hasil: WAV mono 32 kHz (±2 MB/menit), langsung ikut antre unggah. Pemakai pertama mengunduh ±24 MB (mesin + model) — selanjutnya tersimpan di perangkat.'} /></b>
            {!dnOpen ? (
              <button className="btn" style={{ marginTop: 8 }} disabled={dnBusy || (isVideo ? vdur : adur) == null} onClick={() => { setDnErr(''); setDnOpen(true); }}>
                {(isVideo ? vdur : adur) == null ? 'Durasi belum terbaca…' : `Bersihkan suara ${fmtDur((isVideo ? vdur : adur) ?? 0)}…`}
              </button>
            ) : dnBusy ? (
              <div style={{ marginTop: 10 }}>
                {dnPct != null ? (
                  <>
                    <div className="meter" role="progressbar" aria-valuenow={dnPct} aria-valuemin={0} aria-valuemax={100} aria-label="Progres bersihkan suara"><div style={{ width: `${dnPct}%` }} /></div>
                    <p className="hint">{dnLabel} {dnPct}% — jangan tutup layar ini.</p>
                  </>
                ) : <p className="hint">{dnLabel} — jangan tutup layar ini.</p>}
              </div>
            ) : (
              <>
                <p className="fs-section">Tingkat peredaman</p>
                <div className="row wrap">
                  {DENOISE_LEVELS.map((lv) => (
                    <button key={lv.id} className={`chip ${dnLevel === lv.id ? 'sel' : ''}`} disabled={dnBusy} onClick={() => setDnLevel(lv.id)}>{lv.label}</button>
                  ))}
                </div>
                <p className="hint">{DENOISE_LEVELS.find((x) => x.id === dnLevel)?.note}</p>
                {(() => { const pl = planDenoise((isVideo ? vdur : adur) ?? 0); return pl.ok
                  ? <p className="hint">Media ini {fmtDur((isVideo ? vdur : adur) ?? 0)} — perkiraan hasil ±{(pl.bytes / 1e6).toFixed(1)} MB (mono 32 kHz). Layar harus tetap menyala selama proses.</p>
                  : <p className="err-text" role="alert">{pl.error}</p>; })()}
                {dnErr && <p className="err-text" role="alert">{dnErr}</p>}
                <div className="row" style={{ marginTop: 10 }}>
                  <button className="btn primary" disabled={!planDenoise((isVideo ? vdur : adur) ?? 0).ok} onClick={runDenoise}><Sparkles size={16} />Bersihkan &amp; simpan</button>
                  <button className="btn" onClick={() => setDnOpen(false)}>Batal</button>
                </div>
              </>
            )}
          </div>
        )}
        {!isVideo && !audio && false && twinPeers && twinPeers.length > 0 && ( /* R99: cari kembar dipensiunkan */
          <div className="panel" style={{ marginTop: 10, marginBottom: 0 }}>
            <b><Copy size={15} /> Foto kembar terdeteksi<InfoDot title="Foto kembar terdeteksi" text={`${twinPeers.length} foto lain di galeri ini terindikasi nyaris sama (retake, dobel unggah, salinan) — berdasarkan sidik jari visual yang dihitung di perangkat ini. Periksa dan hapus yang tidak diperlukan lewat menu tiap foto; penanda ini hanya tersimpan di perangkat ini, foto asli tidak berubah.`} /></b>
            <div>
              {twinPeers.slice(0, 10).map((t) => <span key={t.id} className="twin-peer">{t.name} · {new Date(t.at).toLocaleDateString('id-ID')}</span>)}
              {twinPeers.length > 10 && <span className="twin-peer">+{twinPeers.length - 10} lagi</span>}
            </div>
          </div>
        )}
        {!isVideo && !audio && ai.labels && smartSupported() && (
          <div className="panel" style={{ marginTop: 10, marginBottom: 0 }}>
            <b><Tags size={15} /> Label pintar (AI)<InfoDot title="Label pintar (AI)" text={'Saran label otomatis (mis. upacara, menggambar, dokumen) dihitung dari teks foto — nama, kelas, catatan, dan hasil Baca teks bila ada — dengan mesin AI DI PERANGKAT ini. Label tersimpan hanya di perangkat ini (TIDAK diunggah) dan bisa difilter lewat baris chip di galeri. Pemakai pertama mengunduh ±163 MB (sekali saja — lewat wifi).'} /></b>
            {slEntry && slEntry.labels.length > 0 && (
              <div className="sl-row">{slEntry.labels.map((l) => <span key={l} className="sl-tag sel"><Tags size={11} aria-hidden="true" />{l}</span>)}</div>
            )}
            {slEntry && slEntry.labels.length === 0 && <p className="hint">Sudah dianalisis — belum ada label yang cocok (teks foto ini terlalu minim).</p>}
            {dslSug ? (
              <>
                <p className="fs-section">{dslSug.length ? `Saran (${dslSug.length}) — pilih yang cocok lalu simpan` : 'Tidak ada saran'}</p>
                {dslSug.length === 0 && <p className="hint">Tidak ada label yang cukup mirip — teks foto ini terlalu minim. Tambah catatan atau jalankan Indeks teks dulu.</p>}
                <div className="sl-row">
                  {dslSug.map((s) => (
                    <button key={s.label} className={`sl-tag${dslPick.has(s.label) ? ' sel' : ''}`} onClick={() => setDslPick((m) => { const n = new Set(m); if (n.has(s.label)) n.delete(s.label); else n.add(s.label); return n; })}
                      aria-pressed={dslPick.has(s.label)}>{s.label} <span className="sl-sim">{Math.round(s.sim * 100)}%</span></button>
                  ))}
                </div>
                <div className="row wrap" style={{ marginTop: 8 }}>
                  <button className="btn primary" disabled={!dslPick.size} onClick={() => void doSaveSl()}><Tags size={16} />Simpan {dslPick.size} label</button>
                  <button className="btn" disabled={dslBusy} onClick={() => { setDslSug(null); setDslErr(''); }}>Tutup saran</button>
                </div>
              </>
            ) : dslBusy ? (
              <div style={{ marginTop: 10 }}>
                {dslPct != null ? (
                  <>
                    <div className="meter" role="progressbar" aria-valuenow={dslPct} aria-valuemin={0} aria-valuemax={100} aria-label="Progres label pintar"><div style={{ width: `${dslPct}%` }} /></div>
                    <p className="hint">{dslLbl} {dslPct}% — jangan tutup layar ini.</p>
                  </>
                ) : <p className="hint">{dslLbl} — jangan tutup layar ini.</p>}
              </div>
            ) : (
              <div className="row wrap" style={{ marginTop: 10 }}>
                <button className="btn primary" onClick={runSlSuggest}><Tags size={16} />{slEntry ? 'Sarankan ulang' : 'Sarankan label'}</button>
                {slEntry && slEntry.labels.length > 0 && (
                  <button className="btn danger" onClick={async () => {
                    if (await appConfirm('Label tersimpan pada foto ini akan dihapus dari perangkat ini. Foto aslinya tidak berubah.', { title: 'Hapus label pintar?', okLabel: 'Hapus label', danger: true })) {
                      try { await onDeleteSl(); setDslSug(null); } catch { toast('Gagal menghapus label.', 'err'); }
                    }
                  }}><Trash2 size={16} />Hapus label</button>
                )}
              </div>
            )}
            {dslErr && <p className="err-text" role="alert">{dslErr}</p>}
          </div>
        )}
        {!isVideo && !audio && ai.ocr && ocrSupported() && (blob || p.state === 'synced') && (
          <div className="panel" style={{ marginTop: 10, marginBottom: 0 }}>
            <b><FileText size={15} /> Baca teks di foto (OCR)<InfoDot title="Baca teks di foto (OCR)" text={'Mengubah tulisan di foto (pengumuman, spanduk, dokumen, papan tulis) menjadi teks yang bisa disalin — foto asli tidak berubah dan hasilnya TIDAK diunggah: tersimpan hanya di perangkat ini supaya bisa dicari lewat kotak pencarian galeri. Pemakai pertama mengunduh ±5 MB (mesin + data bahasa Indonesia), selanjutnya tersimpan di perangkat. Paling akurat untuk teks cetak yang jelas dan terang; tulisan tangan hasilnya sering berantakan — sunting hasilnya sebelum disimpan bila perlu.'} /></b>
            {ocrEntry && (
              <p className="ocr-saved"><FileText size={13} /> Terindeks pencarian — {ocrEntry.words} kata · {new Date(ocrEntry.at).toLocaleDateString('id-ID')}</p>
            )}
            {ocrBusy ? (
              <div style={{ marginTop: 10 }}>
                {ocrPct != null ? (
                  <>
                    <div className="meter" role="progressbar" aria-valuenow={ocrPct} aria-valuemin={0} aria-valuemax={100} aria-label="Progres baca teks"><div style={{ width: `${ocrPct}%` }} /></div>
                    <p className="hint">{ocrLabel} {ocrPct}% — jangan tutup layar ini.</p>
                  </>
                ) : <p className="hint">{ocrLabel} — jangan tutup layar ini.</p>}
              </div>
            ) : ocrText ? (
              <>
                <p className="fs-section">{ocrEntry ? 'Teks tersimpan — sunting bila perlu lalu perbarui' : 'Hasil'} ({countWords(ocrText)} kata) — periksa dulu sebelum dipakai</p>
                <textarea className="input" value={ocrText} spellCheck={false} onChange={(e) => setOcrText(e.target.value)}
                  style={{ height: 'auto', minHeight: 120, resize: 'vertical', fontSize: 13, lineHeight: 1.45 }}
                  aria-label="Hasil baca teks — bisa disunting sebelum disimpan" />
                <div className="row wrap" style={{ marginTop: 8 }}>
                  <button className="btn primary" disabled={ocrSaveBusy || !ocrText.trim()} onClick={() => void doSaveOcr()}>
                    {ocrSaveBusy ? 'Menyimpan…' : ocrEntry ? 'Perbarui teks tersimpan' : 'Simpan ke pencarian'}
                  </button>
                  <button className="btn" disabled={ocrSaveBusy} onClick={async () => { const ok = await copyText(ocrText); toast(ok ? 'Teks tersalin ke papan klip' : 'Gagal menyalin — salin manual dari kotak hasil', ok ? 'ok' : 'err'); }}><Copy size={16} />Salin teks</button>
                  {ocrEntry ? (
                    <button className="btn danger" disabled={ocrSaveBusy} onClick={async () => {
                      if (await appConfirm(`Teks ${ocrEntry.words} kata pada foto ini akan dihapus dari perangkat ini. Foto aslinya tidak berubah.`, { title: 'Hapus teks dari pencarian?', okLabel: 'Hapus teks', danger: true })) {
                        try { await onDeleteOcr(); } catch { toast('Gagal menghapus teks.', 'err'); }
                      }
                    }}><Trash2 size={16} />Hapus dari pencarian</button>
                  ) : (
                    <button className="btn" disabled={ocrSaveBusy} onClick={() => setOcrText('')}>Hapus hasil</button>
                  )}
                  <button className="btn" disabled={ocrSaveBusy} onClick={runOcr}><RefreshCw size={16} />Baca ulang</button>
                </div>
                {ocrSaveErr && <p className="err-text" role="alert">{ocrSaveErr}</p>}
              </>
            ) : (
              <>
                {ocrErr && <p className="err-text" role="alert">{ocrErr}</p>}
                <div className="row wrap" style={{ marginTop: 10 }}>
                  <button className="btn primary" onClick={runOcr}><FileText size={16} />Baca teks di foto ini</button>
                </div>
                {ocrEntry && <p className="hint">Sudah ada teks tersimpan — baca ulang hanya mengisi kotak hasil; teks tersimpan baru berubah setelah ditekan Perbarui.</p>}
              </>
            )}
          </div>
        )}
        {audio && remoteOnly && (
          <button className="btn block" style={{ marginTop: 8 }} disabled={dl} onClick={async () => {
            setDl(true);
            try { setBlob(await downloadFull(p)); }
            catch (e: any) { toast(e?.status === 0 ? 'Tidak ada koneksi.' : e?.message || 'Gagal mengunduh audio.', 'err'); }
            finally { setDl(false); }
          }}><Download size={18} />{dl ? 'Mengunduh…' : 'Simpan salinan audio di perangkat ini (untuk offline)'}</button>
        )}
        {isVideo && !blob && (
          <button className="btn block" style={{ marginTop: 8 }} disabled={dl} onClick={async () => {
            setDl(true);
            try { setBlob(await downloadFull(p)); }
            catch (e: any) { toast(e?.status === 0 ? 'Tidak ada koneksi.' : e?.message || 'Gagal mengunduh video.', 'err'); }
            finally { setDl(false); }
          }}><Download size={18} />{dl ? 'Menyimpan…' : 'Simpan salinan di perangkat ini (untuk offline)'}</button>
        )}
        {/* R57: rincian item di balik tombol (i) di kepala — modal tetap ringkas. */}
        {infoOpen && (
          <div className="dinfo">
            <div className="kv"><span>Jenis</span><b>{audio ? 'Audio' : isVideo ? 'Video' : 'Foto'}</b></div>
            <div className="kv"><span>Nama</span><b>{photoNames(p).join(', ') || '—'}</b></div>
            <div className="kv"><span>Kelas / Project</span><b>{[p.className, p.activityName].filter(Boolean).join(' · ') || '—'}</b></div>
            {p.note && <div className="kv"><span>Catatan</span><b>{p.note}</b></div>}
            {folderName && <div className="kv"><span>Folder</span><b>{folderName}</b></div>}
            <div className="kv"><span>Diambil</span><b>{when}</b></div>
            <div className="kv"><span>Ukuran</span><b>{formatBytes(p.size)}</b></div>
            <div className="kv"><span>Perangkat</span><b>{p.deviceLabel || p.deviceId.slice(0, 8)}</b></div>
            {p.gps && <div className="kv"><span>Tanda lokasi</span><b><MapPin size={13} style={{ verticalAlign: -2 }} /> ±{Math.round(p.gps.acc)} m — {new Date(p.gps.at).toLocaleDateString('id-ID')} (perangkat ini)</b></div>}
            <div className="kv"><span>Status</span><b>{label(p)}</b></div>
            {p.dupHold && <p className="err-text" role="status">Menunggu keputusan: mirip foto yang sudah ada di galeri ini (anti-dobel R50).</p>}
            {p.uploadSkip && <p className="hint">Sengaja tidak diunggah ke cloud (mirip foto lain) — tersimpan hanya di perangkat ini.</p>}
            {p.lastError && <p className="err-text">{p.lastError}</p>}
          </div>
        )}
        {/* R104: baris aksi Detail jadi STRIP IKON + LABEL TEKS di bawahnya,
            bisa DIGESER ke kiri/kanan (scroll-snap, pola .selstrip R103) —
            permintaan pengguna: staf ber-HP tak lagi menebak fungsi tiap ikon
            dan layar kecil tetap muat (menu digeser menyamping). */}
        <div className="dacts" role="toolbar" aria-label="Aksi media — geser menyamping untuk aksi lainnya">
          <button className="dact" onClick={onEdit} title={p.state === 'needs_review' ? 'Beri nama' : 'Ubah'} aria-label={p.state === 'needs_review' ? 'Beri nama' : 'Ubah'}><span className="dact-ic"><Pencil size={18} /></span><span className="dact-t">{p.state === 'needs_review' ? 'Beri nama' : 'Ubah'}</span></button>
          <button className="dact" onClick={async () => { const n = await toggleStar(p.id); if (n) toast(n.starred ? 'Ditandai favorit — ikut sinkron ke semua perangkat.' : 'Bintang favorit dilepas.', 'ok'); }} title={p.starred ? 'Batal favorit' : 'Favorit'} aria-label={p.starred ? 'Batal favorit' : 'Favorit'}><span className="dact-ic"><Star size={18} /></span><span className="dact-t">{p.starred ? 'Lepas ★' : 'Favorit'}</span></button>
          {p.state === 'synced' && ( // R90: sampah — tombol arsip/pulihkan di panel Detail
            <button className="dact" onClick={async () => { const n = await setArchived(p.id, !(p.archived ?? 0)); if (n) toast(n.archived ? 'Dipindahkan ke Sampah — bisa dipulihkan kapan saja lewat Saring → Sampah.' : 'Item dipulihkan ke galeri utama di semua perangkat.', 'ok'); }} title={p.archived ? 'Pulihkan dari sampah' : 'Masukkan ke Sampah'} aria-label={p.archived ? 'Pulihkan dari sampah' : 'Masukkan ke Sampah'}><span className="dact-ic">{!!p.archived ? <Undo2 size={18} /> : <Archive size={18} />}</span><span className="dact-t">{p.archived ? 'Pulihkan' : 'Sampah'}</span></button>
          )}
          {(p.state === 'upload_failed' || p.state === 'quota_blocked') && <button className="dact" onClick={() => { retryAll(); onClose(); }} title="Ulangi unggah ke cloud"><span className="dact-ic"><RefreshCw size={18} /></span><span className="dact-t">Coba lagi</span></button>}
          {p.dupHold && <button className="dact" onClick={async () => { await resolveDup(p.id, true); toast('Tetap dikirim — foto ikut antre unggah.', 'ok'); }} title="Tetap kirim ke cloud"><span className="dact-ic"><Upload size={18} /></span><span className="dact-t">Tetap kirim</span></button>}
          {p.dupHold && <button className="dact" onClick={async () => { await resolveDup(p.id, false); toast('Dilewati — foto tetap aman di perangkat ini dan tidak diunggah.', 'info', 5000); }} title="Lewati — simpan hanya di perangkat"><span className="dact-ic"><X size={18} /></span><span className="dact-t">Lewati</span></button>}
          {p.uploadSkip && <button className="dact" onClick={async () => { await unskipUpload(p.id); toast('Foto ikut antre dikirim ke cloud.', 'ok'); }} title="Kirim juga ke cloud"><span className="dact-ic"><Upload size={18} /></span><span className="dact-t">Kirim cloud</span></button>}
          <button className="dact" disabled={sh} onClick={async () => {
            setSh(true);
            try { shareToast(await sharePhoto(p)); }
            finally { setSh(false); }
          }} title={sh ? 'Menyiapkan…' : 'Bagikan'} aria-label={sh ? 'Menyiapkan…' : 'Bagikan'}><span className="dact-ic"><Share2 size={18} /></span><span className="dact-t">{sh ? 'Menyiapkan…' : 'Bagikan'}</span></button>
          <button className="dact" onClick={async () => { const ok = await exportPhoto(p); toast(ok ? 'Diunduh' : 'Gagal mengekspor', ok ? 'ok' : 'err'); }} title="Ekspor — unduh berkas asli ke perangkat ini" aria-label="Ekspor"><span className="dact-ic"><Download size={18} /></span><span className="dact-t">Unduh</span></button>
          {p.state === 'synced' && p.loc !== 'none' && (
            <button className="dact" disabled={lcl} onClick={async () => {
              const jenis = audio ? 'audio ini' : isVideo ? 'video ini' : 'foto ini';
              if (!(await appConfirm(`Hapus salinan lokal ${jenis} dari perangkat (±${formatBytes(p.size)})? Aman: tetap ada di cloud dan galeri tetap menampilkannya — dibuka lagi lewat unduhan cloud (perlu internet). Thumbnail kecil tetap tersimpan.`, { title: 'Hapus salinan lokal', danger: true, okLabel: 'Hapus salinan' }))) return;
              setLcl(true);
              try {
                const freed = await cleanLocalOne(p);
                toast(freed > 0 ? `Salinan lokal dihapus — ±${formatBytes(freed)} terbebaskan` : 'Sudah tidak ada salinan lokal di perangkat ini.', freed > 0 ? 'ok' : 'info');
              } catch { toast('Gagal menghapus salinan lokal. Coba lagi.', 'err'); }
              finally { setLcl(false); }
            }} title={lcl ? 'Menghapus…' : 'Hapus salinan lokal — aman, tetap ada di cloud'} aria-label="Hapus salinan lokal"><span className="dact-ic"><HardDrive size={18} /></span><span className="dact-t">{lcl ? 'Menghapus…' : 'Salinan lokal'}</span></button>
          )}
          <button className="dact danger" onClick={async () => {
            const msg = p.state === 'synced' ? 'Hapus item ini dari perangkat DAN dari cloud? Tindakan ini tidak dapat dibatalkan.' : 'Hapus item ini dari perangkat? Tindakan ini tidak dapat dibatalkan.';
            if (!(await appConfirm(msg, { title: 'Hapus item', danger: true, okLabel: 'Hapus' }))) return;
            try { await removePhoto(p.id); onClose(); } catch (e: any) { toast(e.message, 'err'); }
          }} title="Hapus" aria-label="Hapus"><span className="dact-ic"><Trash2 size={18} /></span><span className="dact-t">Hapus</span></button>
        </div>
      </div>
      {peOpen && <LazyModal><PhotoEditor p={p} onClose={() => setPeOpen(false)} onSaved={() => setPeOpen(false)} /></LazyModal>}
    </div>
  );
}

/** R50: gambar mini untuk modal tinjau kembar (pola Cell: ensureThumb + objectURL). */
function DupThumb({ p, syncTick }: { p: PhotoRec; syncTick: number | null }) {
  const [t, setT] = useState<Blob | null>(null);
  useEffect(() => {
    let ok = true;
    ensureThumb(p.id, false).then((b) => ok && setT(b));
    return () => { ok = false; };
  }, [p.id, syncTick]);
  const url = useObjectUrl(t);
  return url ? <img src={url} alt="" /> : <span className="dup-ph" aria-hidden="true">…</span>;
}

/** R50: modal tinjau foto yang ditahan anti-dobel — satu per satu dengan
 *  pembanding foto mirip yang sudah ada. Keputusan staf: "Tetap kirim" /
 *  "Lewati (simpan di perangkat)". Foto TIDAK PERNAH dihapus otomatis. */
function DupReview({ held, photos, syncTick, onClose }: { held: PhotoRec[]; photos: PhotoRec[]; syncTick: number | null; onClose: () => void }) {
  const [i, setI] = useState(0);
  const [busy, setBusy] = useState(false);
  const cur = held[Math.min(i, held.length - 1)];
  if (!cur) return null;
  const peers = (cur.dupOf ?? []).map((id) => photos.find((p) => p.id === id)).filter((p): p is PhotoRec => !!p).slice(0, 4);
  async function decide(send: boolean) {
    setBusy(true);
    try { await resolveDup(cur.id, send); }
    finally {
      setBusy(false);
      if (i + 1 < held.length) setI(i + 1); else onClose();
    }
  }
  return (
    <div className="modal" onClick={busy ? undefined : onClose}>
      <div className="sheet dup-modal" role="dialog" aria-label="Tinjau foto mirip" onClick={(e) => e.stopPropagation()}>
        <div className="row" style={{ alignItems: 'center', gap: 8 }}>
          <b style={{ flex: 1 }}>Foto mirip — {i + 1} dari {held.length}</b>
          <button className="btn" onClick={onClose} disabled={busy}><X size={16} />Tutup</button>
        </div>
        <p className="hint" style={{ margin: '6px 0 0' }}>Foto berikut terdeteksi mirip dengan foto yang sudah ada di galeri ini (sidik jari visual dihitung di perangkat; hash tidak diunggah). Periksa — kirim bila memang beda, lewati bila dobel.</p>
        <div className="dup-compare">
          <div className="dup-side">
            <DupThumb p={cur} syncTick={syncTick} />
            <b>Foto baru</b>
            <span className="hint">{photoNames(cur).join(', ') || cur.filename || 'Draft'} · {new Date(cur.capturedAt).toLocaleString('id-ID')}</span>
          </div>
          <div className="dup-side">
            <b>Mirip dengan</b>
            {peers.map((q) => (
              <div key={q.id} className="dup-peer">
                <DupThumb p={q} syncTick={syncTick} />
                <span className="hint">{photoNames(q).join(', ') || q.filename} · {q.state === 'synced' ? 'sudah di cloud' : 'ada di galeri'} · {new Date(q.capturedAt).toLocaleDateString('id-ID')}</span>
              </div>
            ))}
            {peers.length === 0 && <p className="hint">Foto pembanding sudah tidak ada di galeri.</p>}
          </div>
        </div>
        <div className="row" style={{ marginTop: 12 }}>
          <button className="btn primary" style={{ flex: 1 }} disabled={busy} onClick={() => decide(true)}><Upload size={16} />Tetap kirim</button>
          <button className="btn" style={{ flex: 1 }} disabled={busy} onClick={() => decide(false)}><X size={16} />Lewati (simpan di perangkat)</button>
        </div>
        <p className="hint" style={{ margin: '6px 0 0' }}>Foto yang dilewati tetap aman di perangkat ini — bisa dikirim nanti lewat Detail → "Kirim juga ke cloud".</p>
      </div>
    </div>
  );
}

/** Kartu QR (kanvas putih berpad 4 modul sunyi) untuk sebuah teks/URL. */
function QrCard({ text, size = 208 }: { text: string; size?: number }) {
  const ref = useRef<HTMLCanvasElement>(null);
  const [err, setErr] = useState('');
  useEffect(() => {
    const c = ref.current;
    if (!c) return;
    let m: boolean[][];
    try { m = qrMatrix(text, { ec: 'M' }); }
    catch (e: any) { setErr(e?.message ?? 'Gagal membuat QR'); return; }
    setErr('');
    const n = m.length;
    const quiet = 4;
    const dpr = window.devicePixelRatio || 1;
    const scale = Math.max(2, Math.floor((size * dpr) / (n + quiet * 2)));
    const px = (n + quiet * 2) * scale;
    c.width = px;
    c.height = px;
    c.style.width = `${size}px`;
    c.style.height = `${size}px`;
    const ctx = c.getContext('2d');
    if (!ctx) { setErr('Kanvas tidak tersedia'); return; }
    ctx.fillStyle = '#fff';
    ctx.fillRect(0, 0, px, px);
    ctx.fillStyle = '#000';
    for (let r = 0; r < n; r++) for (let col = 0; col < n; col++) if (m[r][col]) ctx.fillRect((col + quiet) * scale, (r + quiet) * scale, scale, scale);
  }, [text, size]);
  if (err) return <p className="err-text" style={{ textAlign: 'center' }}>{err}</p>;
  return <div className="albqrwrap"><canvas ref={ref} className="albqr" aria-label="Kode QR tautan" /></div>;
}

/** R45: modal "Bagikan folder" — tautan view-only dari isi folder saat ini (mesin album R17). */
function ShareLinkModal({ ready, skipped, audio, defaultTitle, onClose, onDone }: { ready: PhotoRec[]; skipped: number; audio: number; defaultTitle: string; onClose: () => void; onDone: () => void }) {
  const [title, setTitle] = useState(defaultTitle);
  const [dur, setDur] = useState<number | 'none'>(1440);
  const [custom, setCustom] = useState('');
  const [pin, setPin] = useState('');
  const [pin2, setPin2] = useState('');
  const [busy, setBusy] = useState(false);
  const [done, setDone] = useState<{ url: string; pin: string | null; label: string } | null>(null);

  const digits = (v: string) => v.replace(/\D/g, '').slice(0, 6);
  const customActive = custom.trim() !== '';
  const customMin = parseInt(custom.trim(), 10);
  const customValid = !customActive || (Number.isFinite(customMin) && customMin >= 1 && customMin <= 43200);
  const durVal: number | null = customActive ? customMin : dur === 'none' ? null : dur;
  const noExpiry = durVal === null;
  const titleCheck = validateAlbumTitle(title);
  const pinCheck = validateAlbumPin(pin);
  const pinErr = noExpiry && !pin ? 'Tautan tanpa batas waktu wajib memakai PIN.' : pin && !pinCheck.ok ? pinCheck.error : pin !== pin2 ? 'Konfirmasi PIN tidak sama.' : '';
  const canCreate = titleCheck.ok && customValid && !pinErr && !busy;
  const durLabel = customActive ? `${customMin} menit` : dur === 'none' ? 'tanpa batas waktu' : (DURATIONS.find(([m]) => m === dur)?.[1] ?? '');

  async function create() {
    if (!canCreate) return;
    setBusy(true);
    try {
      const r = await createAlbum({
        title,
        photoIds: ready.map((p) => p.id),
        durationMinutes: durVal,
        pin: pin || undefined,
      });
      setDone({ url: albumUrlAbsolute(r.url), pin: pin || null, label: durLabel });
    } catch (e: any) { toast(e?.message ?? 'Gagal membuat tautan.', 'err', 5000); }
    finally { setBusy(false); }
  }

  if (done) {
    return (
      <div className="modal" onClick={onDone}>
        <div className="sheet alb-sheet" onClick={(e) => e.stopPropagation()}>
          <b>Tautan siap dibagikan<InfoDot title="Tautan siap dibagikan" text={'Tautan berisi potret isi folder saat dibuat — item yang ditambahkan ke folder setelahnya tidak otomatis masuk. Item asli tetap utuh di arsip; penerima hanya bisa melihat &amp; mendengar (view-only), tidak bisa mengubah atau menghapus. Masa berlaku dihitung sejak tautan dibuat.'} /></b>
          <p className="hint">{ready.length} item{audio > 0 ? ` (termasuk ${audio} audio)` : ''} · {done.label} · potret isi folder saat ini</p>
          <QrCard text={done.url} />
          <div className="albcode">{done.url}</div>
          <div className="row wrap" style={{ marginTop: 10 }}>
            <button className="btn" onClick={async () => { toast(await copyText(done.url) ? 'Tautan disalin' : 'Gagal menyalin', 'ok'); }}><Copy size={16} />Salin tautan</button>
            <button className="btn" onClick={async () => {
              const text = albumShareText(titleCheck.ok ? titleCheck.v : defaultTitle, done.url, done.pin);
              try {
                if (navigator.share) { await navigator.share({ title: 'Tautan folder', text }); return; }
              } catch { return; }
              toast(await copyText(text) ? 'Teks disalin — tempel di WhatsApp' : 'Gagal menyalin', 'ok');
            }}><Share2 size={16} />Bagikan</button>
            <button className="btn" onClick={() => window.open(done.url, '_blank', 'noopener')}><ExternalLink size={16} />Buka</button>
          </div>
          {done.pin && <p className="hint" style={{ color: 'var(--warn)' }}>PIN tautan: <b>{done.pin}</b> — sampaikan PIN ini kepada penerima; tanpa PIN tautan tidak bisa dibuka.</p>}
          <button className="btn primary block" style={{ marginTop: 10 }} onClick={onDone}>Selesai</button>
        </div>
      </div>
    );
  }

  return (
    <div className="modal dlg-modal" onClick={onClose}>
      <div className="sheet alb-sheet dlg" onClick={(e) => e.stopPropagation()}>
        <b>Bagikan folder<InfoDot title="Bagikan folder" text={'Penerima tidak perlu login — cukup buka tautan (atau pindai QR). Item TIDAK disalin: tautan hanya menautkan foto/video/audio yang sudah ada di cloud. Isi tautan adalah potret folder ini saat dibuat (tanpa subfolder) — item yang ditambahkan nanti tidak otomatis masuk. Menghapus tautan tidak menghapus item asli.'} /></b>
        <p className="hint"><b>{ready.length} item siap</b> (sudah Cloud ✓){skipped > 0 ? ` · ${skipped} dilewati karena belum tersinkron ke cloud — tunggu unggahan selesai` : ''}{audio > 0 ? ` · termasuk ${audio} audio — diputar langsung di halaman publik` : ''}.</p>
        <div className="field" style={{ marginTop: 10 }}>
          <label htmlFor="albtitle">Judul tautan</label>
          <input id="albtitle" className="input" value={title} maxLength={MAX_ALBUM_TITLE}
            onChange={(e) => setTitle(e.target.value)} placeholder="cth: Dokumentasi Kelas 6A — Pramuka" />
          {!titleCheck.ok && title !== '' && <p className="err-text">{titleCheck.ok ? '' : titleCheck.error}</p>}
        </div>
        <div className="field">
          <label>Masa berlaku tautan</label>
          <div className="row wrap">
            {DURATIONS.map(([m, l]) => (
              <button key={m} className={`chip ${!customActive && dur === m ? 'sel' : ''}`} onClick={() => { setDur(m); setCustom(''); }}>{l}</button>
            ))}
            <button className={`chip ${!customActive && dur === 'none' ? 'sel' : ''}`} onClick={() => { setDur('none'); setCustom(''); }}>Tanpa batas (PIN)</button>
          </div>
          <input className="input" style={{ marginTop: 8 }} inputMode="numeric" value={custom}
            onChange={(e) => setCustom(e.target.value.replace(/\D/g, '').slice(0, 5))} placeholder="atau durasi khusus dalam menit (1–43200)" aria-label="Durasi khusus dalam menit" />
          {!customValid && <p className="err-text">Durasi harus 1 menit s.d. 30 hari (43200 menit).</p>}
          {customActive && customValid && <p className="hint">Memakai durasi khusus: {customMin} menit.</p>}
        </div>
        <div className="field">
          <label htmlFor="albpin">PIN 6 digit (opsional; wajib bila tanpa batas)</label>
          <input id="albpin" className="input pin" type="password" inputMode="numeric" autoComplete="new-password"
            value={pin} onChange={(e) => setPin(digits(e.target.value))} placeholder="——————" />
          <input className="input pin" style={{ marginTop: 6 }} type="password" inputMode="numeric" autoComplete="new-password"
            value={pin2} onChange={(e) => setPin2(digits(e.target.value))} placeholder="ulangi PIN" aria-label="Ulangi PIN" />
          {pinErr && <p className="err-text">{pinErr}</p>}
          {noExpiry && <p className="hint">Tanpa batas waktu hanya aman dengan PIN — siapa pun yang punya tautan akan bisa membukanya selamanya.</p>}
        </div>
        <div className="row">
          <button className="btn primary" style={{ flex: 1 }} disabled={!canCreate} onClick={create}>{busy ? 'Membuat…' : 'Buat tautan'}</button>
          <button className="btn" onClick={onClose}>Batal</button>
        </div>
      </div>
    </div>
  );
}

/** R22: kartu folder di mode Folder.
 *  R57: tata letak MENDATAR (permintaan staf iPhone SE) — nama & jumlah item
 *  di SAMPING KANAN ikon folder, satu baris + elipsis (….) bila kepanjangan;
 *  tombol sunting/hapus tetap di kaki kartu. */
function FolderCard({ f, nFoto, nSub, busy, dropHint, dropOver, onOpen, onRename, onDelete }: {
  f: FolderRec; nFoto: number; nSub: number; busy: boolean;
  dropHint?: boolean; dropOver?: boolean; // R23: sorot titik jatuh tarik-lepas
  onOpen: () => void; onRename: () => void; onDelete: () => void;
}) {
  return (
    <div className={'fcard' + (dropHint ? ' drop-hint' : '') + (dropOver ? ' drop-over' : '')} data-droptarget={f.id}>
      <button className="fcard-main" onClick={onOpen} aria-label={`Buka folder ${f.name} — ${nFoto} item`} title={f.name}>
        <Folder size={24} aria-hidden="true" />
        <span className="ftxt">
          <span className="fname">{f.name}</span>
          <span className="fmeta">{nFoto} item{nSub ? ` · ${nSub} subfolder` : ''}{!!f.note && <> · <span className="fnote-ic" title="Punya catatan" aria-label="Punya catatan"><StickyNote size={11} aria-hidden="true" /></span></>}</span>
        </span>
      </button>
      <div className="fbtns">
        <button className="icon-btn" onClick={onRename} disabled={busy} aria-label={`Ubah nama folder ${f.name}`} title="Ubah nama"><Pencil size={15} /></button>
        <button className="icon-btn" onClick={onDelete} disabled={busy} aria-label={`Hapus folder ${f.name}`} title="Hapus folder — isi naik ke induk"><Trash2 size={15} /></button>
      </div>
    </div>
  );
}

/** R23: posisi hantu seret — sedikit di atas kiri titik jari/kursor. */
const ghostPos = (d: { x: number; y: number }) => `translate(${d.x}px, ${d.y}px) translate(-50%, -150%)`;

/** R24: modal potong latar — salinan PNG latar transparan dibuat AI di perangkat. */
function CutoutModal({ list, onClose, onFinished }: { list: PhotoRec[]; onClose: () => void; onFinished: () => void }) {
  const [model, setModel] = useState<CutoutModel>(pickDefaultModel());
  const [busy, setBusy] = useState(false);
  const [stage, setStage] = useState<{ i: number; label: string } | null>(null);
  const [done, setDone] = useState<{ ok: number; fail: number; skipped: number } | null>(null);
  const gpu = typeof navigator !== 'undefined' && 'gpu' in navigator;
  const items = list.filter((p) => p.kind === 'photo' && p.state !== 'delete_pending' && !p.archived); // R90: item sampah tidak ditawarkan
  const skipped = list.length - items.length;

  async function run() {
    if (busy || !items.length) return;
    setBusy(true);
    const st = { ok: 0, fail: 0, skipped };
    let firstErr = '';
    try {
      for (let i = 0; i < items.length; i++) {
        const p = items[i];
        const set = (label: string) => setStage({ i: i + 1, label });
        try {
          set('mengambil berkas');
          let src = await getBlob(p.id, p.loc);
          if (!src) src = await downloadFull(p);
          if (!src) throw new Error('Berkas tidak tersedia — periksa koneksi lalu coba lagi.');
          const png = await cutoutOne(src, model, set);
          set('menyimpan hasil');
          await saveCutoutPhoto(p, png);
          st.ok++;
        } catch (e: any) {
          st.fail++;
          if (!firstErr) firstErr = `${photoNames(p).join(', ') || p.filename || 'foto'}: ${e?.message ?? 'gagal'}`;
        }
      }
    } finally {
      setBusy(false);
      setStage(null);
      setDone(st);
      if (firstErr) toast(firstErr, 'err', 6000);
    }
  }

  if (done) {
    return (
      <div className="modal" onClick={onFinished}>
        <div className="sheet" onClick={(e) => e.stopPropagation()}>
          <b>Potong latar selesai</b>
          <p className="hint">{done.ok} foto tersimpan sebagai salinan PNG latar transparan — muncul di galeri akar lalu ikut antre unggah.{done.fail ? ` ${done.fail} gagal (lihat pesan kesalahan).` : ''}{done.skipped ? ` ${done.skipped} dilewati (bukan foto).` : ''}</p>
          <button className="btn primary block" style={{ marginTop: 10 }} onClick={onFinished}>Selesai</button>
        </div>
      </div>
    );
  }

  return (
    <div className="modal" onClick={busy ? undefined : onClose}>
      <div className="sheet" onClick={(e) => e.stopPropagation()}>
        <b><Scissors size={16} /> Potong latar {items.length} foto<InfoDot title="Potong latar" text={'AI bekerja DI PERANGKAT ini — foto asli tidak berubah; hasilnya SALINAN BARU PNG dengan latar transparan, siap untuk ijazah/sertifikat/banner. Layar harus tetap menyala selama proses.'} /></b>
        <p className="fs-section">Pilih model</p>
        <div className="row wrap">
          <button className={`chip ${model === 'modnet' ? 'sel' : ''}`} disabled={busy} onClick={() => setModel('modnet')}>MODNet — cepat (13 MB)</button>
          <button className={`chip ${model === 'birefnet' ? 'sel' : ''}`} disabled={busy || !gpu}
            title={gpu ? undefined : 'Butuh laptop dengan WebGPU (Chrome/Edge terbaru)'}
            onClick={() => setModel('birefnet')}>BiRefNet — kualitas (115 MB){gpu ? '' : ' — butuh WebGPU'}</button>
        </div>
        <p className="hint">{CUTOUT_MODELS[model].note}</p>
        {stage && (
          <div style={{ marginTop: 10 }}>
            <div className="meter" role="progressbar" aria-valuenow={stage.i} aria-valuemin={0} aria-valuemax={items.length} aria-label="Progres potong latar">
              <div style={{ width: `${Math.round((stage.i / Math.max(1, items.length)) * 100)}%` }} />
            </div>
            <p className="hint">Foto {stage.i}/{items.length} — {stage.label}… jangan tutup layar ini.</p>
          </div>
        )}
        <div className="row" style={{ marginTop: 10 }}>
          <button className="btn primary" style={{ flex: 1 }} disabled={busy || !items.length} onClick={run}>{busy ? 'Memproses…' : `Mulai (${items.length})`}</button>
          <button className="btn" disabled={busy} onClick={onClose}>Batal</button>
        </div>
      </div>
    </div>
  );
}

// ===== GALERI UTAMA =====

export function GalleryScreen({ account, settings, back, go }: { account: Account; settings: Settings; back: () => void; go: (s: any, id?: string) => void }) {
  // R35: saklar modul AI (per perangkat — Pengaturan → Penyimpanan → Modul AI).
  // false menyembunyikan semua titik pancang fitur; data lama tetap tampil.
  const ai = settings.ai;
  // R99: penjaga pemakai — modul AI pensiun dipaksa mati walau setelan lama menyimpan true
  const __aiR99 = ai as unknown as Record<string, unknown> | null;
  if (__aiR99) for (const __k of Object.keys(__aiR99)) if (!/cutout|potong|denoise|bersih|suara/i.test(__k)) __aiR99[__k] = false;
  const [f, setF] = useState<F>('all');
  const [q, setQ] = useState('');
  const dq = useDeferredValue(q);
  const [proj, setProj] = useState('');
  const [clsF, setClsF] = useState('');
  const [dev, setDev] = useState('');
  const [gpsF, setGpsF] = useState<'' | 'with' | 'without'>(''); // R18b: filter tanda lokasi
  const [starF, setStarF] = useState<'' | 'star'>(''); // R50: filter bintang favorit
  const [trashF, setTrashF] = useState<'' | 'trash'>(''); // R90: tampilan Sampah — '' = galeri utama (item sampah disembunyikan), 'trash' = hanya item sampah
  const [dupOpen, setDupOpen] = useState(false); // R50: modal tinjau foto yang ditahan anti-dobel
  const [preset, setPreset] = useState<Preset>('');
  const [sortKey, setSortKey] = useState<SortKey>('captured');
  const [sortDir, setSortDir] = useState<SortDir>('desc');
  const [showFilters, setShowFilters] = useState(false);
  const [showSort, setShowSort] = useState(false);
  const [open, setOpen] = useState<string | null>(null);
  // R60: dual pane — layar lebar (≥960px) membuka Detail sebagai panel kanan
  const dp = useDualPane();
  const [peek, setPeek] = useState<{ p: PhotoRec; x: number; y: number } | null>(null); // R59+R93: Quick Look — kartu foto/video ditahan (posisi tekan disimpan)
  const [exp, setExp] = useState<string | null>(null);

  const [selMode, setSelMode] = useState(false);
  const [selIds, setSelIds] = useState<Set<string>>(new Set());
  const [bulkProject, setBulkProject] = useState(false);
  const [bulkClass, setBulkClass] = useState(false);
  const [bulkClassName, setBulkClassName] = useState('');
  const [bulkBusy, setBulkBusy] = useState(false);

  // R29: mode tampilan kisi / tabel / rincian — tersimpan di perangkat ini.
  const [view, setView] = useState<'grid' | 'tabel' | 'detail'>(() => {
    try { const v = localStorage.getItem('r29.view'); return v === 'tabel' || v === 'detail' ? v : 'grid'; } catch { return 'grid'; }
  });
  useEffect(() => { try { localStorage.setItem('r29.view', view); } catch { /* */ } }, [view]);
  const [rows, setRows] = useState(200);

  // impor manual (keluhan lapangan: foto dari guru/staf lain)
  const fileRef = useRef<HTMLInputElement>(null);
  const [upl, setUpl] = useState<string | null>(null);

  // klik kanan (PC) & kotak pencarian (R56: tombol cari pindah ke samping judul "Galeri")
  const [ctx, setCtx] = useState<{ p: PhotoRec; x: number; y: number } | null>(null);
  const [searchOpen, setSearchOpen] = useState(false);

  // R45: bagikan folder (mesin R17) — album lama dipensiunkan lembut, tautan lama tetap hidup di /s
  const [albumSel, setAlbumSel] = useState<{ ready: PhotoRec[]; skipped: number; audio: number; folderName: string } | null>(null);

  // R22: folder galeri — mode Folder, breadcrumb, kepadatan kisi, CRUD folder
  const [gmode, setGmode] = useState<'galeri' | 'folder'>(() => { try { return localStorage.getItem('r22.gmode') === 'folder' ? 'folder' : 'galeri'; } catch { return 'galeri'; } });
  const [curFolder, setCurFolder] = useState('');
  const [folders, setFolders] = useState<FolderRec[] | null>(null);
  const [folderBusy, setFolderBusy] = useState(false);
  const [newFolderOpen, setNewFolderOpen] = useState(false);
  const [newFolderName, setNewFolderName] = useState('');
  const [renFolder, setRenFolder] = useState<FolderRec | null>(null);
  const [renName, setRenName] = useState('');
  const [noteFolder, setNoteFolder] = useState<FolderRec | null>(null); // R59: dialog catatan folder
  const [noteText, setNoteText] = useState('');
  const [moveOpen, setMoveOpen] = useState(false);
  const [moveBusy, setMoveBusy] = useState(false);
  const [showDensity, setShowDensity] = useState(false);
  // R29: folder tampil sebagai baris ringkas ala Explorer/Finder (HP) atau kartu (PC).
  const [folderView, setFolderView] = useState<'kartu' | 'baris'>(() => {
    try {
      const v = localStorage.getItem('r29.folderview');
      if (v === 'kartu' || v === 'baris') return v;
    } catch { /* */ }
    return typeof matchMedia !== 'undefined' && matchMedia('(min-width: 960px)').matches ? 'kartu' : 'baris';
  });
  useEffect(() => { try { localStorage.setItem('r29.folderview', folderView); } catch { /* */ } }, [folderView]);
  const [colsSetting, setColsSetting] = useState<number>(() => { try { const v = parseInt(localStorage.getItem('r22.cols') ?? '0', 10); return v >= 3 && v <= 16 ? v : 0; } catch { return 0; } });
  // R23: salin/tempel fisik (papan salin) + tarik-lepas antar folder
  const [clip, setClip] = useState<string[] | null>(null);
  const [pasteBusy, setPasteBusy] = useState(false);
  const [drag, setDrag] = useState<{ count: number; over: string | null } | null>(null);
  const dragOn = gmode === 'folder' && view === 'grid';
  // R24: potong latar — modal cutout
  const [cutSel, setCutSel] = useState<PhotoRec[] | null>(null);
  const [editSel, setEditSel] = useState<PhotoRec | null>(null); // R39: editor foto (menu konteks)
  // R52: kolase 1:1 + ekspor A4 300 DPI — daftar foto terpilih (mode Pilih / menu konteks)
  const [kolaseSel, setKolaseSel] = useState<PhotoRec[] | null>(null);
  const [a4Sel, setA4Sel] = useState<PhotoRec[] | null>(null);

  // R27: pencarian pintar (semantik) — status, hasil, dan konfirmasi pertama
  const [smartOn, setSmartOn] = useState(() => { try { return localStorage.getItem('r27.smart') === '1'; } catch { return false; } });
  const [smartRank, setSmartRank] = useState<{ id: string; sim: number }[] | null>(null);
  const [smartNoText, setSmartNoText] = useState(0);
  const [smartStat, setSmartStat] = useState('');
  const [smartBusy, setSmartBusy] = useState(false);
  const [smartPct, setSmartPct] = useState<number | null>(null);
  const [smartLabel, setSmartLabel] = useState('');
  const [smartErr, setSmartErr] = useState('');
  const [smartAsk, setSmartAsk] = useState(false);
  const smartReady = useRef(false);


  const photos = useDb(() => listPhotos(account.id), [account.id], []);
  const projects = useDb(() => listProjects(account.id), [account.id], []);
  // R30: korpus teks OCR (lokal per perangkat — tidak diunggah). Peta id->teks
  // dipakai kotak pencarian; peta id->entri untuk penanda & panel Detail.
  const [ocrIdx, setOcrIdx] = useState<Map<string, OcrEntry>>(new Map());
  const ocrStop = useRef(false);
  const [ocrBulk, setOcrBulk] = useState<OcrBulkState>(OCR_BULK_IDLE);
  useEffect(() => {
    let alive = true;
    const load = () => { ocrAll().then((all) => { if (alive) setOcrIdx(new Map(all.map((e) => [e.id, e]))); }).catch(() => {}); };
    load();
    const off = onOcrChange(load);
    return () => { alive = false; off(); };
  }, []);
  const ocrTextMap = useMemo(() => { const m = new Map<string, string>(); ocrIdx.forEach((e, k) => m.set(k, e.text)); return m; }, [ocrIdx]);
  // R31: indeks pHash — "sidik jari visual" foto (lokal per perangkat, tidak
  // diunggah). twinCount: id -> array anggota grup kembar (>= 2 foto mirip).
  const [phIdx, setPhIdx] = useState<Map<string, PhEntry>>(new Map());
  const phStop = useRef(false);
  const [phBulk, setPhBulk] = useState<PhBulkState>(PH_BULK_IDLE);
  const [twinOnly, setTwinOnly] = useState(false);
  useEffect(() => {
    let alive = true;
    const load = () => { phAll().then((all) => { if (alive) setPhIdx(new Map(all.map((e) => [e.id, e]))); }).catch(() => {}); };
    load();
    const off = onPhChange(load);
    return () => { alive = false; off(); };
  }, []);
  const twinCount = useMemo(() => {
    const hm = new Map<string, string>();
    phIdx.forEach((e, k) => hm.set(k, e.hash));
    return twinGroups(hm);
  }, [phIdx]);
  // R32: label pintar — saran label AI per foto (lokal per perangkat, tidak
  // diunggah). slLabel = label filter aktif ('' = semua). slVecsRef = cache
  // vektor kosakata label per sesi (dihitung sekali lalu dipakai ulang).
  const [slIdx, setSlIdx] = useState<Map<string, SlEntry>>(new Map());
  const slStop = useRef(false);
  const [slBulk, setSlBulk] = useState<SlBulkState>(SL_BULK_IDLE);
  const [slLabel, setSlLabel] = useState('');
  const slVecsRef = useRef<Float32Array[] | null>(null);
  useEffect(() => {
    let alive = true;
    const load = () => { slAll().then((all) => { if (alive) setSlIdx(new Map(all.map((e) => [e.id, e]))); }).catch(() => {}); };
    load();
    const off = onSlChange(load);
    return () => { alive = false; off(); };
  }, []);
  const slLabelCounts = useMemo(() => {
    const m = new Map<string, number>();
    slIdx.forEach((e) => { for (const l of e.labels) m.set(l, (m.get(l) ?? 0) + 1); });
    return [...m.entries()].sort((a, b) => (b[1] - a[1]) || a[0].localeCompare(b[0]));
  }, [slIdx]);
  const slLabeled = useMemo(() => { let n = 0; slIdx.forEach((e) => { if (e.labels.length) n++; }); return n; }, [slIdx]);
  // R22: folder galeri — cache lokal dulu (supaya cepat/offline), lalu segarkan dari server
  useEffect(() => {
    const cached = readFolderCache(account.id);
    if (cached) setFolders(cached);
    let alive = true;
    fetchFolders().then((fs) => { if (!alive) return; setFolders(fs); writeFolderCache(account.id, fs); })
      .catch(() => { if (alive && !cached) setFolders([]); });
    return () => { alive = false; };
  }, [account.id]);

  const syncTick = useSyncExternalStore(subscribeSync, getSyncStatus).lastSyncAt;

  useEffect(() => { void pruneThumbs(3000); }, []);
  // R18b: buang tag momen untuk foto yang sudah tidak ada (murah — jalan saat jumlah berubah)
  useEffect(() => { if (photos.length) pruneMoments(photos.map((p) => p.id)); }, [photos.length]);
  // R30: buang entri korpus akun ini yang fotonya sudah tidak ada
  useEffect(() => { if (photos.length && ocrIdx.size) void ocrPrune(account.id, new Set(photos.map((p) => p.id))); }, [account.id, photos.length, ocrIdx.size]);
  const ocrPlan = useMemo(() => pickOcrTargets(photos, new Set(ocrIdx.keys())), [photos, ocrIdx]);
  // R31: buang hash akun ini yang fotonya sudah tidak ada + rencana putaran
  useEffect(() => { if (photos.length && phIdx.size) void phPrune(account.id, new Set(photos.map((p) => p.id))); }, [account.id, photos.length, phIdx.size]);
  const phPlan = useMemo(() => pickPhTargets(photos, new Set(phIdx.keys())), [photos, phIdx]);
  // R32: buang label akun ini yang fotonya sudah tidak ada + rencana putaran
  useEffect(() => { if (photos.length && slIdx.size) void slPrune(account.id, new Set(photos.map((p) => p.id))); }, [account.id, photos.length, slIdx.size]);
  const slPlan = useMemo(() => pickSlTargets(photos, new Set(slIdx.keys()), ocrTextMap), [photos, slIdx, ocrTextMap]);
  /** R31: bangun indeks kembar — hash foto satu per satu, tiap hasil langsung
   *  tersimpan (kemajuan tidak hangus bila dihentikan). 5 gagal beruntun =
   *  berhenti jujur. (Pola runOcrBulk R30.) */
  async function runPhBulk() {
    const targets = phPlan.targets;
    if (!targets.length || phBulk.busy) return;
    phStop.current = false;
    setPhBulk({ ...PH_BULK_IDLE, open: true, busy: true, total: targets.length, label: 'Menyiapkan…' });
    let ok = 0, fail = 0, skip = 0, consec = 0, stopped = false;
    for (let i = 0; i < targets.length; i++) {
      if (phStop.current) { stopped = true; break; }
      const t = targets[i];
      let bad = false;
      try {
        let src = await getBlob(t.id, t.loc);
        if (!src && t.state === 'synced') src = await downloadFull(t);
        if (!src) { skip++; bad = true; }
        else {
          const hash = await computePhash(src);
          const plan = planPhSave(t.id, account.id, hash);
          if (plan.ok && plan.entry) { await phSave(plan.entry); ok++; }
          else { skip++; bad = true; }
        }
      } catch { fail++; bad = true; }
      consec = bad ? consec + 1 : 0;
      setPhBulk((s) => ({ ...s, done: i + 1, ok, fail, skip, label: `${i + 1}/${targets.length}` }));
      if (consec >= 5) {
        setPhBulk((s) => ({ ...s, busy: false, err: 'Berhenti — 5 foto beruntun gagal (kemungkinan memori bermasalah). Muat ulang halaman lalu jalankan lagi; yang sudah tersimpan tidak diulang.' }));
        return;
      }
    }
    setPhBulk((s) => ({ ...s, busy: false, err: stopped ? 'Dihentikan — kemajuan yang sudah tersimpan tidak hilang. Jalankan lagi untuk melanjutkan sisa foto.' : s.err }));
    toast(`Indeks kembar${stopped ? ' dihentikan' : ' selesai'}: ${ok} dihitung, ${fail} gagal${skip ? `, ${skip} dilewati` : ''}.`, ok || stopped ? 'ok' : 'err');
  }
  /** R32: vektor kosakata label — dihitung sekali per sesi lalu di-cache. */
  async function ensureSlVecs(onProgress?: (label: string, pct: number | null) => void): Promise<Float32Array[]> {
    if (slVecsRef.current) return slVecsRef.current;
    const lv = await embedLabelQueries(SL_VOCAB, onProgress);
    slVecsRef.current = lv;
    return lv;
  }
  /** R32: saran label untuk satu foto (dipakai panel Detail). */
  async function slSuggest(ph: PhotoRec, onProgress?: (label: string, pct: number | null) => void): Promise<SlSuggestion[]> {
    const text = slText(ph, ocrTextMap.get(ph.id) ?? '');
    if (!text) throw new Error('Foto ini belum punya teks yang bisa dianalisis (nama, catatan, atau hasil Indeks teks).');
    const lv = await ensureSlVecs(onProgress);
    const v = await embedForLabels(text, onProgress);
    return labelSuggestions(v, lv, SL_VOCAB, SL_MIN_SIM, SL_TOP);
  }
  async function saveSlLabels(ph: PhotoRec, labels: string[]) {
    const text = slText(ph, ocrTextMap.get(ph.id) ?? '');
    const plan = planSlSave(ph.id, account.id, labels, text);
    if (!plan.ok || !plan.entry) throw new Error(plan.reason ?? 'Label tidak valid.');
    try { await slSave(plan.entry); } catch { throw new Error('Gagal menyimpan ke penyimpanan perangkat — coba lagi.'); }
    toast(`Label tersimpan (${plan.entry.labels.length}) — foto ini bisa difilter lewat baris chip label di galeri.`, 'ok');
  }
  async function deleteSlLabels(ph: PhotoRec) {
    await slDelete(ph.id);
    toast('Label dihapus dari perangkat ini (foto asli tidak berubah).', 'ok');
  }
  /** R32: labeli foto satu per satu — teks sudah ada di perangkat (metadata +
   *  korpus OCR), TANPA unduhan blob; tiap hasil langsung tersimpan. 5 gagal
   *  beruntun = berhenti jujur. (Pola runPhBulk R31.) */
  async function runSlBulk() {
    const targets = slPlan.targets;
    if (!targets.length || slBulk.busy) return;
    slStop.current = false;
    setSlBulk({ ...SL_BULK_IDLE, open: true, busy: true, total: targets.length, label: 'Menyiapkan mesin label…' });
    let lv: Float32Array[];
    try { lv = await ensureSlVecs((l, pct) => setSlBulk((s) => ({ ...s, label: l, pct: typeof pct === 'number' ? pct : null }))); }
    catch (e: any) {
      setSlBulk((s) => ({ ...s, busy: false, err: e?.message ?? 'Mesin label pintar gagal dimuat — periksa koneksi lalu coba lagi.' }));
      return;
    }
    let ok = 0, fail = 0, skip = 0, consec = 0, stopped = false;
    for (let i = 0; i < targets.length; i++) {
      if (slStop.current) { stopped = true; break; }
      const t = targets[i];
      let bad = false;
      try {
        const text = slText(t, ocrTextMap.get(t.id) ?? '');
        if (!text) { skip++; bad = true; }
        else {
          const v = await embedForLabels(text);
          const sug = labelSuggestions(v, lv, SL_VOCAB, SL_MIN_SIM, SL_TOP);
          const plan = planSlSave(t.id, account.id, sug.map((s) => s.label), text);
          if (plan.ok && plan.entry) { await slSave(plan.entry); ok++; }
          else { skip++; bad = true; }
        }
      } catch { fail++; bad = true; }
      consec = bad ? consec + 1 : 0;
      setSlBulk((s) => ({ ...s, done: i + 1, ok, fail, skip, label: `${i + 1}/${targets.length}`, pct: null }));
      if (consec >= 5) {
        setSlBulk((s) => ({ ...s, busy: false, err: 'Berhenti — 5 foto beruntun gagal (kemungkinan mesin/memori bermasalah). Muat ulang halaman lalu jalankan lagi; yang sudah tersimpan tidak diulang.' }));
        return;
      }
    }
    setSlBulk((s) => ({ ...s, busy: false, err: stopped ? 'Dihentikan — kemajuan yang sudah tersimpan tidak hilang. Jalankan lagi untuk melanjutkan sisa foto.' : s.err }));
    toast(`Label pintar${stopped ? ' dihentikan' : ' selesai'}: ${ok} foto dianalisis, ${fail} gagal${skip ? `, ${skip} dilewati` : ''}.`, ok || stopped ? 'ok' : 'err');
  }
  async function saveOcrText(ph: PhotoRec, text: string) {
    const plan = planOcrSave(ph.id, account.id, text);
    if (!plan.ok || !plan.entry) throw new Error(plan.reason ?? 'Teks tidak valid.');
    try { await ocrSave(plan.entry); } catch { throw new Error('Gagal menyimpan ke penyimpanan perangkat — coba lagi.'); }
    toast(`Teks ${plan.entry.words} kata tersimpan — foto ini kini bisa dicari lewat kotak pencarian.`, 'ok');
  }
  async function deleteOcrText(ph: PhotoRec) {
    await ocrDelete(ph.id);
    toast('Teks dihapus dari pencarian (foto asli tidak berubah).', 'ok');
  }
  /** R30: bangun korpus — baca teks foto satu per satu, tiap hasil langsung
   *  tersimpan (kemajuan tidak hangus bila dihentikan). 5 gagal beruntun =
   *  berhenti jujur (kemungkinan mesin/memori bermasalah). */
  async function runOcrBulk() {
    const targets = ocrPlan.targets;
    if (!targets.length || ocrBulk.busy) return;
    ocrStop.current = false;
    setOcrBulk({ ...OCR_BULK_IDLE, open: true, busy: true, total: targets.length, label: 'Menyiapkan…' });
    let ok = 0, fail = 0, skip = 0, words = 0, consec = 0, stopped = false;
    for (let i = 0; i < targets.length; i++) {
      if (ocrStop.current) { stopped = true; break; }
      const t = targets[i];
      let bad = false;
      try {
        let src = await getBlob(t.id, t.loc);
        if (!src && t.state === 'synced') src = await downloadFull(t);
        if (!src) { skip++; bad = true; }
        else {
          const text = await ocrPhoto(src, (label, pct) => { setOcrBulk((s) => ({ ...s, label: `${i + 1}/${targets.length} ${label}`, pct: typeof pct === 'number' ? pct : null })); });
          const plan = planOcrSave(t.id, account.id, text);
          if (plan.ok && plan.entry) { await ocrSave(plan.entry); ok++; words += plan.entry.words; }
          else { skip++; bad = true; }
        }
      } catch { fail++; bad = true; }
      consec = bad ? consec + 1 : 0;
      setOcrBulk((s) => ({ ...s, done: i + 1, ok, fail, skip, words, label: `${i + 1}/${targets.length}`, pct: null }));
      if (consec >= 5) {
        setOcrBulk((s) => ({ ...s, busy: false, err: 'Berhenti — 5 foto beruntun gagal (kemungkinan mesin/memori bermasalah). Muat ulang halaman lalu jalankan lagi; yang sudah tersimpan tidak diulang.' }));
        return;
      }
    }
    setOcrBulk((s) => ({ ...s, busy: false, pct: null, err: stopped ? 'Dihentikan — kemajuan yang sudah tersimpan tidak hilang. Jalankan lagi untuk melanjutkan sisa foto.' : s.err }));
    toast(`Indeks teks${stopped ? ' dihentikan' : ' selesai'}: ${ok} tersimpan (${words} kata), ${fail} gagal${skip ? `, ${skip} dilewati` : ''}.`, ok || stopped ? 'ok' : 'err');
  }
  useEffect(() => { setRows(200); }, [dq, f, proj, clsF, dev, gpsF, starF, trashF, preset, sortKey, sortDir, gmode, curFolder, twinOnly, slLabel]); // R22: reset juga saat pindah folder; R31: + filter kembar; R32: + filter label; R50: + favorit; R90: + sampah
  // R22: preferensi tampilan + himpunan folder (disimpan di perangkat ini)
  useEffect(() => { try { localStorage.setItem('r22.gmode', gmode); } catch { /* */ } }, [gmode]);
  useEffect(() => { try { localStorage.setItem('r22.cols', String(colsSetting)); } catch { /* */ } }, [colsSetting]);
  // R107: kartu kepala galeri MELAYANG di depan konten — tinggi kartu diukur
  // langsung (ResizeObserver) supaya isi galeri mulai DI BAWAH kartu, lalu
  // ketika digulir LEWAT DI BAWAH kacanya (jarak = padTop: dipakai VirtualGrid
  // topPad + padding .tscroll/.dscroll). Mode folder: kartu statis (.fm) —
  // tak perlu jarak. Ukuran berubah (pencarian dibuka, chip bertambah) →
  // terukur ulang otomatis.
  const gheadRef = useRef<HTMLDivElement | null>(null);
  const [gpad, setGpad] = useState(0);
  useLayoutEffect(() => {
    const el = gheadRef.current;
    if (!el) return;
    const ukur = () => {
      const perlu = Math.ceil(el.getBoundingClientRect().height) + 12; // kartu + celah bawahnya
      setGpad((v) => (Math.abs(v - perlu) < 2 ? v : perlu)); // tak mengguncang render
    };
    ukur();
    const ro = new ResizeObserver(ukur);
    ro.observe(el);
    return () => ro.disconnect();
  }, []);
  const padTop = gmode === 'folder' ? 0 : gpad;
  // R29: tombol +/− kepadatan kisi — dari "oto" mulai 4 (HP) / 8 (PC), jangkauan 3-16.
  function stepCols(d: number) {
    const base = colsSetting || (typeof matchMedia !== 'undefined' && matchMedia('(min-width: 960px)').matches ? 8 : 4);
    setColsSetting(Math.min(16, Math.max(3, base + d)));
  }
  // R27: preferensi Pintar tersimpan di perangkat ini; hasil pintar hangus
  // saat kata kunci / sumber foto berubah — ketik ulang lalu tekan Enter.
  useEffect(() => { try { localStorage.setItem('r27.smart', smartOn ? '1' : '0'); } catch { /* */ } }, [smartOn]);
  // R35: modul Pintar dimatikan di Pengaturan → pastikan Pintar ikut mati (preferensi lama diabaikan).
  useEffect(() => { if (!ai.smart && smartOn) setSmartOn(false); }, [ai.smart, smartOn]);
  useEffect(() => { setSmartRank(null); setSmartErr(''); setSmartStat(''); setSmartNoText(0); }, [dq, smartOn, gmode, curFolder]);
  const subs = useMemo(() => childFolders(folders, curFolder), [folders, curFolder]);
  const crumbs = useMemo(() => folderPath(folders ?? [], curFolder), [folders, curFolder]);
  const curFolderRec = useMemo(() => (curFolder === '' ? null : folders?.find((x) => x.id === curFolder) ?? null), [folders, curFolder]);
  const directCounts = useMemo(() => {
    const m = new Map<string, number>();
    for (const p of photos) { if (p.state === 'delete_pending' || p.archived || !p.folderId) continue; m.set(p.folderId, (m.get(p.folderId) ?? 0) + 1); } // R90: item sampah tidak dihitung
    return m;
  }, [photos]);
  const subCounts = useMemo(() => {
    const m = new Map<string, number>();
    for (const f of folders ?? []) m.set(f.id, 0);
    for (const f of folders ?? []) if (f.parentId) m.set(f.parentId, (m.get(f.parentId) ?? 0) + 1);
    return m;
  }, [folders]);


  const tokens = useMemo(() => tokenize(dq), [dq]);
  // R27: saat Pintar aktif + ada kata kunci, pencocokan kata persis dimatikan —
  // teks diarahkan lewat peringkat kemiripan makna (simMap) di hilir; saringan
  // lain (kelas/project/perangkat/waktu) tetap bekerja seperti biasa.
  const smartLive = smartOn && dq.trim().length > 0;
  const effTokens = smartLive ? [] : tokens;
  const range = useMemo(() => presetRange(preset), [preset]);
  const filters = useMemo<Filters>(() => ({ tokens: effTokens, className: clsF, project: proj, device: dev, from: range.from, to: range.to }), [effTokens, clsF, proj, dev, range.from, range.to]);

  // R22: di mode Folder, himpunan foto mengikuti lokasi (akar = foto lepas).
  // R90: item di sampah tidak ikut pool mode Folder (folder & tautan folder
  // hanya menampilkan item aktif; tampilan Sampah tidak tersedia di mode Folder).
  const pool = useMemo(
    () => (gmode === 'folder' ? photos.filter((p) => ((curFolder === '' ? !p.folderId : p.folderId === curFolder) && !(p.archived ?? 0))) : photos),
    [photos, gmode, curFolder],
  );
  // R78: indeks pencarian dibangun SEKALI per pool (bukan per ketukan) —
  // blob teks + himpunan kata; fuzzy dihitung sekali per token (cache).
  const index = useMemo(() => buildSearchIndex(pool, ocrTextMap), [pool, ocrTextMap]);
  const matched = useMemo(() => {
    const base = pool.filter((p) => photoMatches(p, filters, ocrTextMap, index));
    // R31: filter "Kembar" — hanya foto yang punya grup kembar (indeks pHash)
    const tw = twinOnly ? base.filter((p) => (twinCount.get(p.id)?.length ?? 0) >= 2) : base;
    // R32: filter label pintar — hanya foto berlabel terpilih
    return slLabel ? tw.filter((p) => (slIdx.get(p.id)?.labels ?? []).includes(slLabel)) : tw;
  }, [pool, filters, ocrTextMap, index, twinOnly, twinCount, slLabel, slIdx]);
  // R27: hasil pintar (id -> kemiripan) dari runSmart; null = carian biasa.
  const simMap = useMemo(() => (smartRank ? new Map(smartRank.map((r) => [r.id, r.sim])) : null), [smartRank]);

  const counts = useMemo(() => {
    const c = { all: 0, review: 0, pending: 0, synced: 0, failed: 0 } as Record<F, number>;
    for (const p of matched) {
      if (p.state === 'delete_pending') continue;
      c.all++;
      if (p.state === 'needs_review') c.review++;
      else if (p.state === 'ready_to_upload' || p.state === 'uploading') c.pending++;
      else if (p.state === 'synced') c.synced++;
      else c.failed++;
    }
    return c;
  }, [matched]);
  const filtered = useMemo(() => matched
    .filter((p) => matchS(f, p))
    .filter((p) => (trashF === 'trash' ? !!(p.archived ?? 0) : !(p.archived ?? 0))) // R90: galeri utama menyembunyikan item sampah; tampilan Sampah hanya menampilkannya
    .filter((p) => (gpsF === '' ? true : gpsF === 'with' ? !!p.gps : !p.gps))
    .filter((p) => (starF === '' ? true : !!p.starred)) // R50: bintang favorit
    .filter((p) => (simMap ? simMap.has(p.id) : true)), [matched, f, trashF, gpsF, starF, simMap]);
  // R50: foto yang ditahan anti-dobel (kembar terdeteksi saat mau diunggah;
  // menunggu keputusan staf "Tetap kirim" / "Lewati" lewat banner Tinjau).
  const dupHeld = useMemo(() => photos.filter((p) => p.dupHold), [photos]);
  // R90: jumlah item di sampah (untuk chip Saring → Sampah + banner Sampah).
  const trashCount = useMemo(() => photos.filter((p) => (p.archived ?? 0) === 1 && p.state !== 'delete_pending').length, [photos]);
  const sorted = useMemo(() => {
    if (simMap && smartLive) {
      // R27: urutan = kemiripan turun (terkemirip paling atas), seri fallback id.
      return [...filtered].sort((a, b) => (simMap.get(b.id) ?? 0) - (simMap.get(a.id) ?? 0) || a.id.localeCompare(b.id));
    }
    return sortPhotos(filtered, sortKey, sortDir);
  }, [filtered, sortKey, sortDir, simMap, smartLive]);

  const classes = useMemo(() => Array.from(new Set(photos.map((p) => p.className).filter(Boolean))).sort((a, b) => a.localeCompare(b)), [photos]);
  const devices = useMemo(() => {
    const m = new Map<string, string>();
    for (const p of photos) if (!m.has(p.deviceId)) m.set(p.deviceId, p.deviceLabel || p.deviceId.slice(0, 8));
    return [...m.entries()].map(([id, l]) => ({ id, label: l })).sort((a, b) => a.label.localeCompare(b.label));
  }, [photos]);
  const hasNoProject = photos.some((p) => !p.activityName && p.state !== 'delete_pending');
  const gpsCount = useMemo(() => photos.filter((p) => p.gps && p.state !== 'delete_pending').length, [photos]);

  const activeFilters = (clsF ? 1 : 0) + (proj ? 1 : 0) + (dev ? 1 : 0) + (gpsF ? 1 : 0) + (starF ? 1 : 0) + (trashF ? 1 : 0) + (preset ? 1 : 0) + (tokens.length ? 1 : 0); // R50: + favorit; R90: + sampah
  const sortLabel = SORTS.find(([k]) => k === sortKey)?.[1] ?? 'Waktu ambil';
  const sel = photos.find((p) => p.id === open);

  // R89: gerbang jadi PILIHAN MESIN — 'webcodecs' (cepat, probe H.264 async
  // di-cache per sesi, format 'avc'/'annexb' R89) → 'realtime' (MediaRecorder,
  // proses ± selama durasi video) → null. Editor & menu tampil bila ADA
  // salah satu mesin (penyembunyian total R57 dicabut); konversi MP4
  // digerbangkan terpisah (recorderMp4Supported / mesin webcodecs).
  const [veEng, setVeEng] = useState<'webcodecs' | 'realtime' | null>(() => (videoEditorSupported() ? 'webcodecs' : realtimeEngineSupported() ? 'realtime' : null));
  useEffect(() => {
    if (veEng !== 'webcodecs') return;
    let ok = true;
    h264EncodeSupported().then((v) => { if (ok && !v) setVeEng(realtimeEngineSupported() ? 'realtime' : null); });
    return () => { ok = false; };
  }, []);

  // R57: navigasi antar item di modal Detail (panah ‹ › + usap) — mengikuti
  // urutan daftar yang sedang tampil (saringan/urutan tetap dihormati).
  const openIdx = sel ? sorted.findIndex((q) => q.id === sel.id) : -1;
  const detailNav: DetailNav | undefined = sel && sorted.length > 1 && openIdx >= 0
    ? { prev: openIdx > 0 ? () => openDetail(sorted[openIdx - 1].id) : null, next: openIdx < sorted.length - 1 ? () => openDetail(sorted[openIdx + 1].id) : null }
    : undefined;

  function toggleSel(id: string) {
    setSelIds((prev) => { const n = new Set(prev); if (n.has(id)) n.delete(id); else n.add(id); return n; });
  }
  function exitSel() { setSelMode(false); setSelIds(new Set()); }

  // R63: gerbang perangkat — mode terbatas: media asli TIDAK bisa dibuka
  // (server juga menolak /content; ini antarmuka awalnya). Grid tetap hidup
  // sebagai thumbnail kabur (kelas .gated di akar layar).
  const gate = useSyncExternalStore(subscribeGate, getGateSnap);
  const gateBlocked = !!gate && !gate.pass;
  function openDetail(id: string) {
    if (gateBlocked) { toast('Mode terbatas: media hanya tampilan kabur sampai perangkat selesai diatur (nama perangkat + pasang aplikasi).', 'info', 6000); return; }
    setOpen(id);
  }

  const onCtx = (p: PhotoRec, x: number, y: number) => setCtx({ p, x, y });

  const ctxItems = (p: PhotoRec): CtxItem[] => [
    { label: 'Buka', icon: <Eye size={16} />, onClick: () => openDetail(p.id) },
    { // R104: masuk mode pilih-banyak langsung dari menu konteks (item ini ikut terpilih)
      label: 'Pilih', icon: <CheckSquare size={16} />,
      onClick: () => { setSelMode(true); setSelIds(new Set([p.id])); },
    },
    { label: p.state === 'needs_review' ? 'Beri nama…' : 'Ubah nama / project…', icon: <Pencil size={16} />, onClick: () => go('review', p.id) },
    { label: 'Bagikan', icon: <Share2 size={16} />, onClick: () => { void sharePhoto(p).then(shareToast); } },
    { label: 'Salin ke papan…', icon: <Copy size={16} />, onClick: () => { if (p.state !== 'synced') { toast('Item belum tersinkron (Cloud) — tidak bisa disalin.', 'info', 4000); return; } setClip([p.id]); toast('1 item tersalin ke papan — buka folder tujuan lalu tekan Tempel', 'ok', 4500); } },
    ...(p.kind === 'photo' ? [{ label: 'Sunting foto…', icon: <Crop size={16} />, onClick: () => setEditSel(p) }] : []),
    ...(p.kind === 'photo' ? [{ label: 'Ekspor A4 300 DPI…', icon: <Printer size={16} />, onClick: () => setA4Sel([p]) }] : []), // R52
    ...(p.kind === 'video' ? [{ label: 'Edit video…', icon: <Clapperboard size={16} />, onClick: () => goEditor() }] : []),
    ...(ai.cutout && p.kind === 'photo' ? [{ label: 'Potong latar…', icon: <Scissors size={16} />, onClick: () => setCutSel([p]) }] : []),
    { label: 'Ekspor (unduh)', icon: <Download size={16} />, onClick: () => { void exportPhoto(p).then((ok) => toast(ok ? 'Diunduh' : 'Gagal mengekspor', ok ? 'ok' : 'err')); } },
    // R90: sampah — tampilan Sampah: Pulihkan + Hapus permanen; galeri utama
    // (item tersinkron): Masukkan ke Sampah (soft delete, bisa dipulihkan).
    ...(trashF === 'trash' ? [
      {
        label: 'Pulihkan', icon: <Undo2 size={16} />, onClick: () => {
          void setArchived(p.id, false).then((n) => { if (n) toast('Item dipulihkan — muncul lagi di galeri utama di semua perangkat.', 'ok'); });
        },
      },
      {
        label: 'Hapus permanen', icon: <Trash2 size={16} />, danger: true,
        onClick: () => {
          void (async () => {
            if (!(await appConfirm('Hapus PERMANEN item ini dari cloud dan semua perangkat? Tindakan ini tidak dapat dibatalkan.', { title: 'Hapus permanen', danger: true, okLabel: 'Hapus permanen' }))) return;
            removePhoto(p.id).catch((e: any) => toast(e?.message ?? 'Gagal menghapus', 'err'));
          })();
        },
      },
    ] : [
      ...(p.state === 'synced' ? [{
        label: 'Masukkan ke Sampah', icon: <Archive size={16} />, onClick: () => {
          void setArchived(p.id, true).then((n) => { if (n) toast('Dipindahkan ke Sampah — bisa dipulihkan kapan saja lewat Saring → Sampah.', 'ok', 5000); });
        },
      }] : []),
      {
        label: 'Hapus', icon: <Trash2 size={16} />, danger: true,
        onClick: () => {
          void (async () => {
            const msg = p.state === 'synced' ? 'Hapus item ini dari perangkat DAN dari cloud? Tindakan ini tidak dapat dibatalkan.\n\nKiat: pilih "Masukkan ke Sampah" bila masih ragu — bisa dipulihkan kapan saja.' : 'Hapus item ini dari perangkat? Tindakan ini tidak dapat dibatalkan.';
            if (!(await appConfirm(msg, { title: 'Hapus item', danger: true, okLabel: 'Hapus' }))) return;
            removePhoto(p.id).catch((e: any) => toast(e?.message ?? 'Gagal menghapus', 'err'));
          })();
        },
      },
    ]),
  ];

  // R27: jalankan pencarian pintar untuk kata kunci saat ini (dipanggil oleh
  // Enter / tombol Pintar). Hasil: id -> kemiripan; saringan lain tetap di hilir.
  async function runSmart() {
    const query = dq.trim();
    if (!query || smartBusy || !ai.smart) return; // R35: pengaman — modul Pintar dimatikan
    setSmartErr(''); setSmartRank(null); setSmartNoText(0); setSmartStat('');
    setSmartBusy(true); setSmartLabel('Menyiapkan…'); setSmartPct(null);
    try {
      const res = await rankByMeaning(pool, query, (label, pct) => { setSmartLabel(label); setSmartPct(typeof pct === 'number' ? pct : null); });
      const cut = applySimCut(res.ranked, SEM_MIN_SIM);
      setSmartRank(cut.kept.map((r) => ({ id: r.p.id, sim: r.sim })));
      setSmartNoText(res.noText);
      const bits: string[] = [];
      if (res.embedded) bits.push(`indeks baru ${res.embedded} item (lainnya dari cache perangkat)`);
      if (res.cacheHit) bits.push(`${res.cacheHit} dari cache`);
      if (res.noText) bits.push(`${res.noText} item tanpa teks dilewati`);
      setSmartStat(bits.join(' · '));
      smartReady.current = true;
    } catch (e: any) {
      setSmartErr(e?.message ?? 'Pencarian pintar gagal.');
    } finally {
      setSmartBusy(false); setSmartPct(null);
    }
  }

  function toggleSmart() {
    if (smartOn) { setSmartOn(false); return; }
    if (!ai.smart) return; // R35: pengaman — modul dimatikan (tombol memang disembunyikan)
    if (!smartSupported()) { toast('Perangkat/browser ini tidak mendukung pencarian pintar (butuh WebAssembly + IndexedDB).', 'err', 5000); return; }
    let asked = false;
    try { asked = localStorage.getItem('r27.smart') !== null; } catch { /* */ }
    if (asked || smartReady.current) { setSmartOn(true); if (dq.trim()) void runSmart(); return; }
    setSmartAsk(true); // pertama kali: jelaskan biaya sebelum mengaktifkan
  }

  // R95: jalur impor dipisah agar bisa dipakai DUA pintu — tombol unggah di
  // galeri DAN berkas dari "Bagikan ke aplikasi" (Android share target).
  async function importFiles(files: File[]) {
    if (!files.length || upl !== null) return;
    const tier = getWorkspaceCompression();
    const videos = files.filter((x) => x.type.startsWith('video/'));
    let compressVideos = false;
    if (videos.length && tier !== 'original') {
      // R40: estimasi jujur di dialog impor — profil perangkat + tier workspace
      const est = videoMbPerMin(videoSpec(tier));
      compressVideos = await appConfirm(
        `Kompres ${videos.length} video sesuai pengaturan workspace?\n\n` +
        `Perkiraan hasil: ±${est.toFixed(1)} MB/menit video (profil ${effectiveVideoProfile().toUpperCase()} · tingkat ${tier}).\n` +
        'Video besar (cth: 4K) otomatis dikecilkan ke batas resolusi tingkat ini.\n\n' +
        'Proses berjalan SEBANDING DURASI VIDEO (video 2 menit ± perlu 2 menit) dan layar harus tetap menyala.\n\n' +
        'OK = kompres (hemat kuota) · Batal = simpan apa adanya.',
        { title: 'Kompres video?', okLabel: 'Kompres', cancelLabel: 'Tanpa kompresi' },
      );
    }
    let ok = 0;
    const errs: string[] = [];
    const notes: string[] = [];
    let first: PhotoRec | null = null;
    for (let i = 0; i < files.length; i++) {
      const file = files[i];
      const label = file.name || `berkas ${i + 1}`;
      try {
        setUpl(`${i + 1}/${files.length}`);
        const r = await importMediaFile(account.id, file, settings.activityName, {
          compressVideo: compressVideos,
          onProgress: (pct, msg) => setUpl(`${i + 1}/${files.length} · ${msg} ${pct}%`),
        });
        if (!first) first = r.rec;
        ok++;
        for (const n of r.notes) if (!notes.includes(n)) notes.push(n);
      } catch (err: any) {
        errs.push(`${label}: ${err?.message ?? 'gagal'}`);
      }
    }
    setUpl(null);
    if (ok) toast(`${ok} berkas diimpor — menunggu diberi nama${errs.length ? `, ${errs.length} gagal` : ''}`, errs.length ? 'info' : 'ok', 4500);
    if (notes.length) toast(notes[0], 'info', 5000);
    if (errs.length) toast(errs[0], 'err', 5000);
    if (first) go('review', first.id);
  }

  async function onUpload(e: React.ChangeEvent<HTMLInputElement>) {
    const files = Array.from(e.target.files ?? []);
    e.target.value = '';
    await importFiles(files);
  }

  // R95: BAGIKAN KE APLIKASI — Android share target menyimpan berkas di kotak
  // masuk SW (lihat sw.js & src/lib/shareinbox.ts); begitu galeri terbuka,
  // impor lewat jalur yang sama dengan tombol unggah — HEIC, kompresi video,
  // dan review penamaan tetap berlaku, workspace = yang sedang aktif.
  useEffect(() => {
    void (async () => {
      const files = await readShareInbox();
      if (!files.length) return;
      await clearShareInbox();
      await importFiles(files);
    })();
  }, []);

  // R56: ekspor "yang tampil" kini lewat mode Pilih (pilih semua → Ekspor) —
  // tombol unduh di bar galeri dipensiunkan (bar dirapikan: tinggal Cari).

  async function doExportSel() {
    if (exp !== null || selIds.size === 0) return;
    setExp('0');
    try {
      const ids = new Set(selIds);
      const r = await exportAllZip(account.id, (d, t) => setExp(`${d}/${t}`), { where: (p) => ids.has(p.id), folders: true });
      toast(r.failed ? `${r.ok} item masuk ZIP, ${r.failed} gagal` : `${r.ok} item terpilih diekspor (folder per kelas + CSV)`, r.failed ? 'err' : 'ok', 5000);
      exitSel();
    } catch { toast('Ekspor gagal. Coba lagi.', 'err'); }
    finally { setExp(null); }
  }

  async function doShareSel() {
    if (!selIds.size || bulkBusy) return;
    if (selIds.size > 10) { toast('Maksimal 10 berkas sekali berbagi — pilih lebih sedikit, atau pakai Ekspor ZIP.', 'info', 4500); return; }
    setBulkBusy(true);
    try {
      const list = [...selIds].map((id) => photos.find((p) => p.id === id)).filter((p): p is PhotoRec => !!p);
      const r = await shareSelected(list);
      shareToast(r.outcome, `${r.ok} berkas dibagikan`);
      if (r.outcome.result === 'shared') exitSel();
    } finally { setBulkBusy(false); }
  }

  async function applyBulkProject(project: string) {
    setBulkProject(false);
    setBulkBusy(true);
    try {
      const r = await bulkEditMeta(account.id, [...selIds], { project });
      toast(r.skipped ? `${r.changed} item dipindahkan, ${r.skipped} dilewati (sedang mengunggah)` : `${r.changed} item dipindahkan ke ${project || 'tanpa project'}`, 'ok', 4000);
      exitSel();
    } catch (e: any) { toast(e?.message ?? 'Gagal memindahkan.', 'err'); }
    finally { setBulkBusy(false); }
  }

  async function applyBulkClass() {
    const v = validateClass(bulkClassName);
    if (!v.ok) { toast(v.error, 'err'); return; }
    setBulkClass(false);
    setBulkBusy(true);
    try {
      const r = await bulkEditMeta(account.id, [...selIds], { className: v.value });
      toast(r.skipped ? `${r.changed} item diperbarui, ${r.skipped} dilewati (sedang mengunggah)` : `${r.changed} item diperbarui`, 'ok', 4000);
      exitSel();
    } catch (e: any) { toast(e?.message ?? 'Gagal memperbarui.', 'err'); }
    finally { setBulkBusy(false); }
  }

  async function doBulkRemove() {
    const list = [...selIds].map((id) => photos.find((p) => p.id === id)).filter((p): p is PhotoRec => !!p);
    if (!list.length) return;
    const nCloud = list.filter((p) => p.state === 'synced').length;
    const nLocal = list.length - nCloud;
    const msg = `Hapus ${trashF === 'trash' ? 'PERMANEN ' : ''}${list.length} item terpilih?\n` + // R90: di tampilan Sampah tombol ini berarti permanen
      (nCloud ? `${nCloud} di antaranya juga dihapus dari CLOUD (seluruh perangkat).\n` : '') +
      (nLocal ? `${nLocal} hanya ada di perangkat ini dan TIDAK bisa dikembalikan.` : 'Tindakan ini tidak dapat dibatalkan.');
    if (!(await appConfirm(msg, { title: trashF === 'trash' ? 'Hapus permanen terpilih' : 'Hapus terpilih', danger: true, okLabel: 'Hapus' }))) return;
    setBulkBusy(true);
    try {
      const r = await bulkRemove(account.id, [...selIds]);
      toast(`${r.removed} item dihapus${r.skipped ? `, ${r.skipped} dilewati (sedang mengunggah)` : ''}`, 'ok', 4000);
      exitSel();
    } finally { setBulkBusy(false); }
  }

  // R90: sampah — masukkan terpilih ke sampah (galeri utama) / pulihkan (tampilan Sampah).
  async function doBulkArchive() {
    if (!selIds.size) return;
    setBulkBusy(true);
    try {
      const n = await bulkArchive(account.id, [...selIds], true);
      toast(n > 0 ? `${n} item dipindahkan ke Sampah — bisa dipulihkan kapan saja (Saring → Sampah).` : 'Semua pilihan sudah di sampah.', n > 0 ? 'ok' : 'info', 5000);
      exitSel();
    } finally { setBulkBusy(false); }
  }
  async function doBulkRestore() {
    if (!selIds.size) return;
    setBulkBusy(true);
    try {
      const n = await bulkArchive(account.id, [...selIds], false);
      toast(n > 0 ? `${n} item dipulihkan ke galeri utama di semua perangkat.` : 'Tidak ada yang perlu dipulihkan.', n > 0 ? 'ok' : 'info');
      exitSel();
    } finally { setBulkBusy(false); }
  }

  // R45: bagikan folder — isi folder SAAT INI (langsung, tanpa subfolder) jadi tautan view-only.
  function openShareFolder() {
    if (!curFolderRec) return;
    const { ready, skipped, audio } = pickAlbumReady(pool);
    if (!ready.length) {
      toast('Folder ini belum punya item tersinkron (Cloud ✓) — tunggu unggahan selesai dulu, lalu coba lagi.', 'info', 5000);
      return;
    }
    setAlbumSel({ ready, skipped: skipped.length, audio: audio.length, folderName: curFolderRec.name });
  }
  // R22: folder — segarkan daftar, buat/ubah nama/hapus, pindah foto terpilih
  async function refreshFolders(silent = false) {
    try { const fs = await fetchFolders(); setFolders(fs); writeFolderCache(account.id, fs); }
    catch (e: any) { if (!silent) toast(e?.message ?? 'Gagal memuat folder.', 'err'); }
  }
  async function createFolderNow() {
    const name = newFolderName.trim();
    if (!name || folderBusy) return;
    setFolderBusy(true);
    try {
      const r = await api.createFolder({ name, parentId: curFolder });
      toast(`Folder "${r.folder.name}" dibuat`, 'ok');
      setNewFolderOpen(false); setNewFolderName('');
      await refreshFolders();
    } catch (e: any) { toast(e?.message ?? 'Gagal membuat folder.', 'err'); }
    finally { setFolderBusy(false); }
  }
  async function renameFolderNow() {
    const name = renName.trim();
    if (!name || !renFolder || folderBusy) return;
    setFolderBusy(true);
    try {
      await api.renameFolder(renFolder.id, name);
      toast('Nama folder diubah', 'ok');
      setRenFolder(null);
      await refreshFolders();
    } catch (e: any) { toast(e?.message ?? 'Gagal mengubah nama.', 'err'); }
    finally { setFolderBusy(false); }
  }
  /** R59: simpan / hapus catatan folder — tersimpan di server (D1), tampil
   *  di galeri semua perangkat staf. Teks dirapihkan klien dulu (cermin
   *  validasi server); string kosong = hapus catatan. */
  async function saveFolderNote(hapus = false) {
    const v = hapus ? '' : sanitizeFolderNote(noteText);
    if (!noteFolder || folderBusy) return;
    if (v === (noteFolder.note ?? '')) { setNoteFolder(null); return; } // tak ada perubahan
    setFolderBusy(true);
    try {
      await api.setFolderNote(noteFolder.id, v);
      toast(v ? 'Catatan folder tersimpan — tampil di semua perangkat.' : 'Catatan folder dihapus.', 'ok', v ? 4000 : 3000);
      setNoteFolder(null);
      await refreshFolders();
    } catch (e: any) { toast(e?.message ?? 'Gagal menyimpan catatan.', 'err'); }
    finally { setFolderBusy(false); }
  }
  async function deleteFolderAsk(f: FolderRec) {
    const n = directCounts.get(f.id) ?? 0;
    if (!(await appConfirm(`Hapus folder "${f.name}"?${n ? `\n${n} foto di dalamnya NAIK ke folder induk (foto tidak terhapus).` : ''} Subfolder juga ikut naik.`, { title: 'Hapus folder', danger: true, okLabel: 'Hapus' }))) return;
    setFolderBusy(true);
    try {
      const r = await api.deleteFolder(f.id);
      toast(`Folder dihapus${r.movedPhotos ? ` — ${r.movedPhotos} foto naik ke induk` : ''}`, 'ok', 4500);
      if (curFolder === f.id) setCurFolder(f.parentId);
      await refreshFolders();
    } catch (e: any) { toast(e?.message ?? 'Gagal menghapus folder.', 'err'); }
    finally { setFolderBusy(false); }
  }
  async function moveSel(target: string | null) {
    if (moveBusy) return;
    setMoveBusy(true);
    try {
      const r = await moveSelectedToFolder(photos, selIds, target);
      if (!r.moved) toast(r.skipped ? `Tidak ada yang dipindah — ${r.skipped} item belum tersinkron (Cloud).` : 'Tidak ada yang berubah.', 'info', 4500);
      else toast(r.skipped ? `${r.moved} item dipindahkan, ${r.skipped} dilewati (belum tersinkron)` : `${r.moved} item dipindahkan`, 'ok', 4000);
      setMoveOpen(false);
      exitSel();
    } catch (e: any) { toast(e?.message ?? 'Gagal memindahkan.', 'err'); }
    finally { setMoveBusy(false); }
  }
  // R23: salin/tempel fisik — papan salin (pilih -> Salin; folder tujuan -> Tempel)
  function salinSel() {
    if (!selIds.size) return;
    const ok = photos.filter((p) => selIds.has(p.id) && p.state === 'synced' && !p.metaDirty);
    if (!ok.length) { toast('Pilihan belum ada yang tersinkron (Cloud) — tunggu unggahan selesai.', 'info', 4500); return; }
    setClip(ok.map((p) => p.id));
    toast(`${ok.length} item tersalin ke papan — buka folder tujuan lalu tekan Tempel`, 'ok', 4500);
  }
  async function pasteClip() {
    if (!clip || !clip.length || pasteBusy) return;
    const target = gmode === 'folder' ? curFolder || null : null;
    setPasteBusy(true);
    try {
      const r = await copyPhotosToFolder(photos, clip, target);
      const tujuan = target === null ? 'galeri akar' : folderLabel(folders ?? [], target) || 'folder';
      if (r.copied) {
        toast(`${r.copied} item disalin ke ${tujuan} — salinan muncul setelah sinkron`, 'ok', 5000);
        setClip(r.remaining.length ? r.remaining : null);
      } else if (r.error) {
        toast(r.error, 'err', 5000);
        if (r.remaining.length) setClip(r.remaining);
      } else {
        toast(r.skipped ? `Tidak ada yang disalin — ${r.skipped} item belum tersinkron.` : 'Tidak ada yang disalin.', 'info', 4500);
        setClip(null);
      }
      if (r.failed) toast(`${r.failed} item ditolak server saat disalin.`, 'info', 5000);
    } finally { setPasteBusy(false); }
  }

  // R23: tarik-lepas antar folder — sentuh: tahan +-1/3 detik lalu geser; PC: tahan klik kiri.
  const dragRef = useRef<{ ids: string[]; x: number; y: number; over: string | null } | null>(null);
  const ghostRef = useRef<HTMLDivElement | null>(null);
  const dragCleanRef = useRef<(() => void) | null>(null);
  useEffect(() => () => { dragCleanRef.current?.(); }, []); // lepas semua pendengar bila layar ditutup
  function dragStart(e: React.PointerEvent, p: PhotoRec) {
    if (dragRef.current || dragCleanRef.current) return; // seretan lain sedang berjalan
    if (e.pointerType === 'mouse' && e.button !== 0) return;
    const wrapEl = e.currentTarget as HTMLDivElement;
    const pid = e.pointerId;
    const startX = e.clientX; const startY = e.clientY;
    const picked = selMode && selIds.has(p.id) ? [...selIds] : [p.id];
    let timer = 0;
    let done = false;
    const detachAll = () => {
      window.removeEventListener('pointermove', onMove);
      window.removeEventListener('pointerup', onUp);
      window.removeEventListener('pointercancel', onCancel);
      window.removeEventListener('touchmove', blockTouch);
      document.removeEventListener('contextmenu', blockCtx);
    };
    const finish = () => {
      if (done) return;
      done = true;
      if (timer) clearTimeout(timer);
      timer = 0;
      detachAll();
      dragRef.current = null;
      setDrag(null);
      document.body.classList.remove('r23-dragging');
      setTimeout(() => document.removeEventListener('click', blockClick, true), 0);
      dragCleanRef.current = null;
    };
    const blockClick = (ev: Event) => { ev.stopPropagation(); ev.preventDefault(); }; // seretan tidak boleh menjadi klik
    const blockTouch = (ev: TouchEvent) => { if (dragRef.current) ev.preventDefault(); }; // cegah gulir layar saat menyeret
    const blockCtx = (ev: Event) => { if (dragRef.current) ev.preventDefault(); };
    const onMove = (ev: PointerEvent) => {
      const d = dragRef.current;
      if (!d) { // belum aktif: bergeser jauh = sedang menggulir, bukan menyeret
        if (Math.hypot(ev.clientX - startX, ev.clientY - startY) > 10) finish();
        return;
      }
      d.x = ev.clientX; d.y = ev.clientY;
      if (ghostRef.current) ghostRef.current.style.transform = ghostPos(d);
      const el = document.elementFromPoint(d.x, d.y)?.closest('[data-droptarget]');
      const over = el ? el.getAttribute('data-droptarget') : null;
      if (over !== d.over) { d.over = over; setDrag({ count: d.ids.length, over }); }
    };
    const onUp = (ev: PointerEvent) => {
      const d = dragRef.current;
      if (!d) { finish(); return; } // ketukan biasa — klik dibiarkan lewat ke sel
      const x = ev.clientX; const y = ev.clientY;
      const ids = d.ids;
      finish();
      const el = document.elementFromPoint(x, y)?.closest('[data-droptarget]');
      if (!el) return; // dilepas bukan di atas folder — batal tanpa pesan
      const attr = el.getAttribute('data-droptarget');
      const target = attr === 'root' ? null : attr;
      const eff = ids.filter((id) => { const q = photos.find((z) => z.id === id); return !!q && (q.folderId ?? null) !== target; });
      if (!eff.length) { toast('Sudah berada di folder itu — tidak ada yang berubah.', 'info', 3500); return; }
      void (async () => {
        try {
          const r = await moveSelectedToFolder(photos, new Set(eff), target);
          if (!r.moved) toast(r.skipped ? `Tidak ada yang dipindah — ${r.skipped} item belum tersinkron (Cloud).` : 'Tidak ada yang berubah.', 'info', 4500);
          else toast(r.skipped ? `${r.moved} item dipindahkan, ${r.skipped} dilewati (belum tersinkron)` : `${r.moved} item dipindahkan`, 'ok', 4000);
        } catch (err: any) { toast(err?.message ?? 'Gagal memindahkan.', 'err'); }
      })();
    };
    const onCancel = () => finish();
    const activate = () => {
      timer = 0;
      const okIds = photos.filter((q) => picked.includes(q.id) && q.state === 'synced' && !q.metaDirty).map((q) => q.id);
      if (!okIds.length) { toast('Item belum tersinkron (Cloud) — tidak bisa dipindah.', 'info', 4000); finish(); return; }
      dragRef.current = { ids: okIds, x: startX, y: startY, over: null };
      setDrag({ count: okIds.length, over: null });
      document.body.classList.add('r23-dragging');
      try { wrapEl.setPointerCapture(pid); } catch { /* tak didukung — pendengar window sudah cukup */ }
      window.addEventListener('touchmove', blockTouch, { passive: false });
      document.addEventListener('contextmenu', blockCtx);
      document.addEventListener('click', blockClick, true);
    };
    window.addEventListener('pointermove', onMove);
    window.addEventListener('pointerup', onUp);
    window.addEventListener('pointercancel', onCancel);
    dragCleanRef.current = finish;
    timer = window.setTimeout(activate, 320);
  }


  return (
    <div className={`screen${dp && sel ? ' dp-open' : ''}${gateBlocked ? ' gated' : ''}`}>
      <Bar title="Galeri" onBack={back}
        right={(
          <>
            {/* R106 (permintaan staf 2026-12-02): SARING, URUTKAN, PILIH & IMPOR
                pindah ke BAR ATAS, di samping tombol Cari — dulu mereka baris
                alat tersendiri (.fbar) di bawah tab. Kotak pencarian tetap
                mengembang ke BAWAH saat diketuk, jadi aman. Dalam mode pilih
                banyak: Saring & Urutkan tetap ada (untuk pilih-semua hasil
                saringan), Cari/Pilih/Impor disembunyikan seperti sebelumnya. */}
            {!selMode && (
              <button className={`icon-btn ${searchOpen || q ? 'on' : ''}`} onClick={() => { if (searchOpen) { setSearchOpen(false); setQ(''); } else setSearchOpen(true); }}
                aria-label="Cari di galeri" aria-expanded={searchOpen || !!q} title="Cari: nama, kelas, project, catatan, teks foto…"><Search size={20} /></button>
            )}
            <button className="icon-btn" onClick={() => setShowFilters(true)} title={`Saring${activeFilters ? ` — ${activeFilters} aktif` : ''}`} aria-label={activeFilters ? `Saring (${activeFilters} saringan aktif)` : 'Saring'}>
              <SlidersHorizontal size={20} />{activeFilters ? <i className="fbdot" aria-hidden="true">{activeFilters}</i> : null}
            </button>
            <button className="icon-btn" data-dir={sortDir} onClick={() => setShowSort(true)} title={`Urutkan: ${sortLabel} (${sortDir === 'asc' ? 'menaik' : 'menurun'})`} aria-label="Urutkan">
              <ArrowDownUp size={20} />
            </button>
            {!selMode && (
              <button className="icon-btn" onClick={() => setSelMode(true)} disabled={sorted.length === 0} title="Pilih beberapa foto/video" aria-label="Pilih"><CheckSquare size={20} /></button>
            )}
            {!selMode && (
              <button className="icon-btn" onClick={() => fileRef.current?.click()} disabled={upl !== null} title="Impor foto/video dari perangkat" aria-label="Impor"><Upload size={20} /></button>
            )}
          </>
        )} />

      {/* R107 (permintaan staf 2026-12-02): baris galeri, baris project/nama
          project, baris jumlah item sampai pilihan tampilan Rincian — SEMUA
          dikelompokkan jadi SATU KARTU PIL MELAYANG BERKACA (pola pil
          navigasi: blur latar + tepi melengkung). Kartu DI DEPAN konten —
          isi galeri yang digulir LEWAT DI BAWAH kacanya (jarak atas diukur
          gheadRef → padTop). Saat Quick Look terbuka, isi di balik kartu
          di-blur (data-ql + kain .ql-scrim). Mode folder: kartu statis
          (kelas .fm) — alur folder tidak berubah. */}
      <div className={`gal-wrap${gmode === 'folder' ? ' fm' : ''}`} data-ql={peek ? '1' : undefined}>
      <div className="ghead" ref={gheadRef}>
        <div className="ghead-card">

      {(searchOpen || q) && (
        <div className="gsearch">
          <input className="input" autoFocus style={{ flex: 1, minWidth: 0 }} value={q} onChange={(e) => setQ(e.target.value)}
            placeholder="Cari: nama, kelas, project, catatan, teks foto…" enterKeyHint="search" aria-label="Pencarian"
            onKeyDown={(e) => { if (e.key === 'Enter' && smartOn && ai.smart && dq.trim()) void runSmart(); } } />
          {q && <button className="icon-btn" onClick={() => setQ('')} aria-label="Hapus pencarian">✕</button>}
          {ai.smart && (
            <button className={`chip ${smartOn ? 'sel' : ''}`} onClick={toggleSmart} aria-pressed={smartOn}
              title="Pintar — cari berdasar makna (bukan kata persis). Aktifkan lalu tekan Enter."><Sparkles size={14} />Pintar</button>
          )}
        </div>
      )}

      <div className="tabs">{FILTERS.map(([k, l]) => <button key={k} className={f === k ? 'sel' : ''} onClick={() => setF(k)}>{l} ({counts[k]})</button>)}</div>

      {(dupHeld.length > 0 || trashF === 'trash') && (
        <div className="dup-banner" role="status">
          {dupHeld.length > 0 && (<>
            <b>{dupHeld.length} foto mirip menunggu keputusan</b>
            <button className="btn" onClick={() => setDupOpen(true)}><Eye size={16} />Tinjau</button>
            <span className="hint">Pemeriksaan dobel sebelum kirim ke cloud — sidik jari visual di perangkat ini (hash tidak diunggah).</span>
          </>)}
          {trashF === 'trash' && (<>
            <b><Archive size={15} /> Sampah ({trashCount})</b>
            <span className="hint">Item di sampah disembunyikan dari galeri utama di semua perangkat, tapi tidak dihapus — berkas & kuota cloud tetap utuh. Pulihkan lewat menu tiap item / mode Pilih; tombol Hapus di tampilan ini berarti permanen.</span>
          </>)}
        </div>
      )}

      {projects.length > 0 && (
        <div className="chips-row">
          <button className={`chip ${proj === '' ? 'sel' : ''}`} onClick={() => setProj('')}>Semua project</button>
          {projects.map((p) => <button key={p.id} className={`chip ${proj === p.name ? 'sel' : ''}`} onClick={() => setProj(p.name)}>{p.name}</button>)}
          {hasNoProject && <button className={`chip ${proj === NOPROJ ? 'sel' : ''}`} onClick={() => setProj(NOPROJ)}>— tanpa project</button>}
        </div>
      )}

      {(twinCount.size > 0 || twinOnly) && (
        <div className="chips-row">
          <button className={`chip ${twinOnly ? 'sel' : ''}`} onClick={() => setTwinOnly((v) => !v)} aria-pressed={twinOnly}
            title="Tampilkan hanya foto yang punya kembar (nyaris sama) — perlu indeks kembar dulu"><Copy size={13} />Kembar ({twinCount.size})</button>
        </div>
      )}

      {slLabelCounts.length > 0 && (
        <div className="chips-row">
          {slLabelCounts.slice(0, 10).map(([lb, n]) => (
            <button key={lb} className={`chip ${slLabel === lb ? 'sel' : ''}`} onClick={() => setSlLabel((v) => (v === lb ? '' : lb))} aria-pressed={slLabel === lb}
              title={`Tampilkan hanya foto berlabel &quot;${lb}&quot; — saran AI di perangkat ini`}>{lb} ({n})</button>
          ))}
        </div>
      )}

      {/* R106: baris alat pertama (.fbar-ic: Saring/Urutkan/Pilih/Impor)
          DIHAPUS — keempatnya naik ke bar atas (lihat Bar right di atas).
          Alat AI massal ada di baris tersendiri di bawah. */}
      {((ai.ocr && ocrSupported()) || ai.twins || (ai.labels && smartSupported())) && (
        <div className="fbar fbar-ic">
          <span className="hint">Alat AI:</span>
          {ai.ocr && ocrSupported() && (
            <button className="btn" onClick={() => setOcrBulk((s) => ({ ...OCR_BULK_IDLE, open: true }))} disabled={ocrBulk.busy}
              title="Indeks teks foto (OCR) — simpan teks di perangkat supaya bisa dicari" aria-label="Indeks teks (OCR)"><ScanText size={16} /></button>
          )}
          {ai.twins && (
            <button className="btn" onClick={() => setPhBulk((s) => ({ ...PH_BULK_IDLE, open: true }))} disabled={phBulk.busy}
              title="Cari foto kembar (nyaris sama) — sidik jari visual" aria-label="Cari kembar"><Copy size={16} /></button>
          )}
          {ai.labels && smartSupported() && (
            <button className="btn" onClick={() => setSlBulk((s) => ({ ...SL_BULK_IDLE, open: true }))} disabled={slBulk.busy}
              title="Saran label otomatis dari teks foto (AI di perangkat)" aria-label="Label pintar"><Tags size={16} /></button>
          )}
        </div>
      )}
      <div className="fbar">
        <span className="hint">{sorted.length} item{smartLive && smartRank ? ' (diurutkan kemiripan makna)' : ''}</span>
        <span className="spacer" />
        <button className={`btn ${gmode === 'folder' ? 'primary' : ''}`} onClick={() => { setGmode(gmode === 'folder' ? 'galeri' : 'folder'); setCurFolder(''); }} aria-pressed={gmode === 'folder'} title="Mode folder — telusuri & tata folder" aria-label="Folder"><Folder size={16} /></button>
        {view === 'grid' && (
          <span className="colstep" role="group" aria-label="Kepadatan kisi">
            <button onClick={() => stepCols(-1)} aria-label="Kolom lebih sedikit" disabled={colsSetting === 0}>−</button>
            <button className="colstep-n" onClick={() => setShowDensity(true)} aria-label="Atur kepadatan kisi" title="Kepadatan kisi (jumlah kolom)">{colsSetting === 0 ? 'oto' : colsSetting}</button>
            <button onClick={() => stepCols(1)} aria-label="Kolom lebih banyak">+</button>
          </span>
        )}
        <button className={`btn ${view === 'grid' ? 'primary' : ''}`} onClick={() => setView('grid')} aria-label="Tampilan kisi" aria-pressed={view === 'grid'} title="Tampilan kisi"><LayoutGrid size={16} /></button>
        <button className={`btn ${view === 'tabel' ? 'primary' : ''}`} onClick={() => setView('tabel')} aria-label="Tampilan tabel" aria-pressed={view === 'tabel'} title="Tampilan tabel (ringkas)"><List size={16} /></button>
        <button className={`btn ${view === 'detail' ? 'primary' : ''}`} onClick={() => setView('detail')} aria-label="Tampilan rincian" aria-pressed={view === 'detail'} title="Tampilan rincian (thumbnail + info)"><Rows3 size={16} /></button>
      </div>

        </div>{/* .ghead-card */}
      </div>{/* .ghead */}
      {/* R107: baris status Pintar & unggahan berada DI BAWAH kartu melayang
          (jarak padTop) — bukan tertutup kacanya. Pembungkus hanya tampil
          bila ada isinya (tak menggeser konten saat kosong). */}
      {(smartBusy || (smartLive && !smartBusy && (smartErr || smartRank))) && (
        <div style={{ paddingTop: padTop }}>
      {smartBusy && (
        <div style={{ padding: '6px 12px' }}>
          {smartPct != null ? (
            <>
              <div className="meter" role="progressbar" aria-valuenow={smartPct} aria-valuemin={0} aria-valuemax={100} aria-label="Progres pencarian pintar"><div style={{ width: `${smartPct}%` }} /></div>
              <p className="hint">{smartLabel} {smartPct}% — jangan tutup layar ini.</p>
            </>
          ) : <p className="hint">{smartLabel} — jangan tutup layar ini.</p>}
        </div>
      )}
      {smartLive && !smartBusy && smartErr && (
        <p className="err-text" style={{ margin: '0 12px' }} role="alert">{smartErr} <button className="btn sm" style={{ marginLeft: 8 }} onClick={() => setSmartOn(false)}>Matikan Pintar</button></p>
      )}
      {smartLive && !smartBusy && !smartErr && smartRank && smartRank.length === 0 && (
        <p className="hint" style={{ margin: '0 12px' }}>Tidak ada yang cukup mirip dengan “{dq}” — coba frasa lain, atau matikan Pintar untuk pencarian kata persis.</p>
      )}
      {smartLive && !smartBusy && !smartErr && smartRank && smartRank.length > 0 && smartStat && (
        <p className="hint" style={{ margin: '0 12px' }}>Pintar: {smartStat}. Cth: frasa beda tetap ketemu asal maknanya mirip — kata persis tidak diwajibkan.</p>
      )}
        </div>
      )}
      {smartAsk && (
        <div className="modal" onClick={() => setSmartAsk(false)}>
          <div className="sheet" onClick={(e) => e.stopPropagation()}>
            <b><Sparkles size={16} /> Pencarian pintar</b>
            <p className="hint">Mencari berdasar MAKNA — “upacara bendera” juga menemukan item bertulis “hari kemerdekaan”, tanpa perlu kata yang sama. Saringan lain (kelas/project/perangkat/waktu) tetap bekerja.</p>
            <p className="fs-section">Jujur soal biaya</p>
            <p className="hint">• Sekali pakai pertama mengunduh ±136 MB (model 118 MB + kamus 17 MB + mesin 0,6 MB) — selanjutnya tersimpan di perangkat. Sebaiknya lewat wifi.<br />• Mesin wasm ±14 MB sudah ada bila pernah memakai Potong latar.<br />• AI bekerja DI PERANGKAT: teks nama/kelas/project/catatan TIDAK diunggah.<br />• Pencarian pertama membuat indeks per item — bisa 1–3 menit untuk ratusan foto (tergantung perangkat); layar tetap menyala.<br />• HP dengan RAM kecil bisa gagal memuat model — kalau gagal, matikan Pintar dan pakai pencarian biasa.</p>
            <div className="row" style={{ marginTop: 10 }}>
              <button className="btn primary" onClick={() => { setSmartAsk(false); setSmartOn(true); if (dq.trim()) void runSmart(); }}>Aktifkan</button>
              <button className="btn" onClick={() => setSmartAsk(false)}>Jangan dulu</button>
            </div>
          </div>
        </div>
      )}
      {ocrBulk.open && (
        <div className="modal" onClick={() => { if (!ocrBulk.busy) setOcrBulk((s) => ({ ...s, open: false })); }}>
          <div className="sheet" onClick={(e) => e.stopPropagation()}>
            <b><ScanText size={16} /> Indeks teks foto (OCR)<InfoDot title="Indeks teks foto (OCR)" text={'Mesin membaca tulisan di foto (pengumuman, spanduk, dokumen) lalu menyimpan teksnya di perangkat ini supaya kotak pencarian galeri bisa menemukannya. Foto asli tidak berubah; teks TIDAK diunggah. Kesalahan baca bisa diperbaiki lewat Detail foto → Baca teks → sunting → Perbarui.'} /></b>
            <div className="kv"><span>Sudah terindeks</span><b>{ocrIdx.size} foto</b></div>
            <div className="kv"><span>Menunggu indeks</span><b>{ocrPlan.targets.length} foto{ocrPlan.capped ? ` — ditutup ${OCR_BULK_MAX} per putaran, jalankan ulang untuk lanjut` : ''}</b></div>
            {ocrPlan.cloud > 0 && <div className="kv"><span>Perlu unduhan cloud</span><b>{ocrPlan.cloud} foto (memakai kuota internet)</b></div>}
            {ocrPlan.targets.length > 0 && (
              <p className="hint">Jujur soal biaya: pemakai pertama mengunduh ±5,3 MB (sekali saja); ±2–6 detik per foto di laptop, lebih lama di HP; layar ini jangan ditutup selama proses. Foto tanpa tulisan terbaca dihitung gagal — itu normal. Pencarian Pintar (R27) belum membaca teks OCR — kotak pencarian biasa yang membacanya.</p>
            )}
            {ocrBulk.busy ? (
              <>
                {ocrBulk.pct != null && (
                  <div className="meter" role="progressbar" aria-valuenow={ocrBulk.pct} aria-valuemin={0} aria-valuemax={100} aria-label="Progres indeks teks"><div style={{ width: `${ocrBulk.pct}%` }} /></div>
                )}
                <p className="hint">{ocrBulk.label}{ocrBulk.pct != null ? ` — ${ocrBulk.pct}%` : ''} — jangan tutup layar ini.</p>
                <p className="hint">Tersimpan {ocrBulk.ok} · gagal {ocrBulk.fail}{ocrBulk.skip ? ` · dilewati ${ocrBulk.skip}` : ''} dari {ocrBulk.total}</p>
                <button className="btn block" style={{ marginTop: 8 }} onClick={() => { ocrStop.current = true; }}>Hentikan (kemajuan tersimpan)</button>
              </>
            ) : (
              <>
                {ocrBulk.err && <p className="err-text" role="alert">{ocrBulk.err}</p>}
                {ocrBulk.done > 0 && <p className="hint">Putaran terakhir: {ocrBulk.ok} tersimpan ({ocrBulk.words} kata){ocrBulk.fail ? `, ${ocrBulk.fail} gagal` : ''}{ocrBulk.skip ? `, ${ocrBulk.skip} dilewati` : ''}.</p>}
                <div className="row" style={{ marginTop: 10 }}>
                  <button className="btn primary" disabled={!ocrPlan.targets.length} onClick={() => void runOcrBulk()}>
                    <ScanText size={16} />{ocrPlan.targets.length ? `Mulai baca ${ocrPlan.targets.length} foto` : 'Semua sudah terindeks'}
                  </button>
                  <button className="btn" onClick={() => setOcrBulk((s) => ({ ...s, open: false }))}>Tutup</button>
                </div>
              </>
            )}
          </div>
        </div>
      )}
      {phBulk.open && (
        <div className="modal" onClick={() => { if (!phBulk.busy) setPhBulk((s) => ({ ...s, open: false })); }}>
          <div className="sheet" onClick={(e) => e.stopPropagation()}>
            <b><Copy size={16} /> Cari foto kembar (pHash)<InfoDot title="Cari foto kembar (pHash)" text={'Sidik jari visual tiap foto dihitung di perangkat ini (foto dikecilkan ke 32×32 lalu DCT — cepat, tanpa unduhan mesin apa pun). Foto dengan kemiripan nyaris sama (retake, dobel unggah, salinan) ditandai badge ×N, bisa difilter lewat chip “Kembar”, dan daftarnya terlihat di Detail foto. Hash TIDAK diunggah; foto asli tidak berubah.'} /></b>
            <div className="kv"><span>Sudah terindeks</span><b>{phIdx.size} foto</b></div>
            <div className="kv"><span>Kembar terdeteksi</span><b>{twinCount.size} foto</b></div>
            <div className="kv"><span>Menunggu indeks</span><b>{phPlan.targets.length} foto{phPlan.capped ? ` — ditutup ${PH_BULK_MAX} per putaran, jalankan ulang untuk lanjut` : ''}</b></div>
            {phPlan.cloud > 0 && <div className="kv"><span>Perlu unduhan cloud</span><b>{phPlan.cloud} foto (memakai kuota internet)</b></div>}
            {phPlan.targets.length > 0 && (
              <p className="hint">Jujur soal biaya: cepat — ±0,1–0,5 detik per foto di laptop, sedikit lebih lama di HP; foto yang tinggal di cloud diunduh sementara untuk dihitung. Layar ini jangan ditutup selama proses. Tanda kembar muncul setelah proses selesai.</p>
            )}
            {phBulk.busy ? (
              <>
                {phBulk.total > 0 && (
                  <div className="meter" role="progressbar" aria-valuenow={Math.round((phBulk.done / phBulk.total) * 100)} aria-valuemin={0} aria-valuemax={100} aria-label="Progres indeks kembar"><div style={{ width: `${Math.round((phBulk.done / phBulk.total) * 100)}%` }} /></div>
                )}
                <p className="hint">{phBulk.label} — jangan tutup layar ini.</p>
                <p className="hint">Tersimpan {phBulk.ok} · gagal {phBulk.fail}{phBulk.skip ? ` · dilewati ${phBulk.skip}` : ''} dari {phBulk.total}</p>
                <button className="btn block" style={{ marginTop: 8 }} onClick={() => { phStop.current = true; }}>Hentikan (kemajuan tersimpan)</button>
              </>
            ) : (
              <>
                {phBulk.err && <p className="err-text" role="alert">{phBulk.err}</p>}
                {phBulk.done > 0 && <p className="hint">Putaran terakhir: {phBulk.ok} dihitung{phBulk.fail ? `, ${phBulk.fail} gagal` : ''}{phBulk.skip ? `, ${phBulk.skip} dilewati` : ''}.</p>}
                <div className="row" style={{ marginTop: 10 }}>
                  <button className="btn primary" disabled={!phPlan.targets.length} onClick={() => void runPhBulk()}>
                    <Copy size={16} />{phPlan.targets.length ? `Hitung ${phPlan.targets.length} foto` : 'Semua sudah terindeks'}
                  </button>
                  <button className="btn" onClick={() => setPhBulk((s) => ({ ...s, open: false }))}>Tutup</button>
                </div>
              </>
            )}
          </div>
        </div>
      )}
      {slBulk.open && (
        <div className="modal" onClick={() => { if (!slBulk.busy) setSlBulk((s) => ({ ...s, open: false })); }}>
          <div className="sheet" onClick={(e) => e.stopPropagation()}>
            <b><Tags size={16} /> Label pintar (saran AI)<InfoDot title="Label pintar (saran AI)" text={'Mesin AI pencari pintar membaca teks tiap foto — nama, kelas, project, catatan, dan hasil Indeks teks bila ada — lalu menyarankan label (mis. upacara, menggambar, dokumen) yang bisa difilter lewat baris chip di galeri. Semuanya dihitung DI PERANGKAT ini; label TIDAK diunggah, foto asli tidak berubah, dan tidak ada unduhan foto — foto yang ada di cloud pun tak perlu diunduh.'} /></b>
            <div className="kv"><span>Sudah dianalisis</span><b>{slIdx.size} foto</b></div>
            <div className="kv"><span>Berlabel</span><b>{slLabeled} foto</b></div>
            <div className="kv"><span>Menunggu</span><b>{slPlan.targets.length} foto{slPlan.capped ? ` — ditutup ${SL_BULK_MAX} per putaran, jalankan ulang untuk lanjut` : ''}{slPlan.noText ? ` · ${slPlan.noText} tanpa teks (dilewati)` : ''}</b></div>
            {slPlan.targets.length > 0 && (
              <p className="hint">Jujur soal biaya: pemakai pertama mesin mengunduh ±163 MB (sekali saja — lewat wifi); setelah itu ±0,3–1 detik per foto. Layar ini jangan ditutup selama proses. Label tiap foto bisa diperiksa & disunting lewat Detail foto → Label pintar.</p>
            )}
            {slBulk.busy ? (
              <>
                {slBulk.total > 0 && (
                  <div className="meter" role="progressbar" aria-valuenow={Math.round((slBulk.done / slBulk.total) * 100)} aria-valuemin={0} aria-valuemax={100} aria-label="Progres label pintar"><div style={{ width: `${Math.round((slBulk.done / slBulk.total) * 100)}%` }} /></div>
                )}
                <p className="hint">{slBulk.label} — jangan tutup layar ini.</p>
                <p className="hint">Tersimpan {slBulk.ok} · gagal {slBulk.fail}{slBulk.skip ? ` · dilewati ${slBulk.skip}` : ''} dari {slBulk.total}</p>
                <button className="btn block" style={{ marginTop: 8 }} onClick={() => { slStop.current = true; }}>Hentikan (kemajuan tersimpan)</button>
              </>
            ) : (
              <>
                {slBulk.err && <p className="err-text" role="alert">{slBulk.err}</p>}
                {slBulk.done > 0 && <p className="hint">Putaran terakhir: {slBulk.ok} dianalisis{slBulk.fail ? `, ${slBulk.fail} gagal` : ''}{slBulk.skip ? `, ${slBulk.skip} dilewati` : ''}.</p>}
                <div className="row" style={{ marginTop: 10 }}>
                  <button className="btn primary" disabled={!slPlan.targets.length} onClick={() => void runSlBulk()}>
                    <Tags size={16} />{slPlan.targets.length ? `Labeli ${slPlan.targets.length} foto` : 'Semua sudah dianalisis'}
                  </button>
                  <button className="btn" onClick={() => setSlBulk((s) => ({ ...s, open: false }))}>Tutup</button>
                </div>
              </>
            )}
          </div>
        </div>
      )}

      {gmode === 'folder' && (
        <div className="fbrowse">
          <div className="fcrumbs" aria-label="Lokasi folder saat ini">
            <button className={`fcrumb${curFolder === '' ? ' cur' : ''}${drag ? ' drop-hint' : ''}${drag?.over === 'root' ? ' drop-over' : ''}`} data-droptarget="root" onClick={() => setCurFolder('')}>Akar</button>
            {crumbs.map((c) => (
              <span key={c.id} className="fcrumbseg">
                <span className="fsep" aria-hidden="true"><ChevronRight size={13} /></span>
                <button className={`fcrumb${c.id === curFolder ? ' cur' : ''}${drag ? ' drop-hint' : ''}${drag?.over === c.id ? ' drop-over' : ''}`} data-droptarget={c.id} onClick={() => setCurFolder(c.id)}>{c.name}</button>
              </span>
            ))}
          </div>
          {/* R57: tombol folder IKON-SAJA (permintaan staf: ringkas di layar
              kecil) — keterangan penuh di tooltip (title) + label aksesibilitas. */}
          <div className="fbar" style={{ padding: '6px 0', border: 0, background: 'none' }}>
            <button className="btn ico" onClick={() => { setNewFolderName(''); setNewFolderOpen(true); }} disabled={folderBusy || folders === null} title="Folder baru — buat subfolder di sini" aria-label="Folder baru"><FolderPlus size={17} /></button>
            {clip && (
              <button className="btn primary" onClick={() => void pasteClip()} disabled={folderBusy || pasteBusy} title="Tempel salinan ke sini (berkas baru)">
                <ClipboardPaste size={16} />Tempel{clip.length ? ` (${clip.length})` : ''}
              </button>
            )}
            {curFolderRec && (
              <>
                <button className="btn ico primary" onClick={openShareFolder} disabled={folderBusy} title="Bagikan folder — tautan view-only untuk wali murid (isi folder saat ini, tanpa subfolder); pilih masa berlaku / PIN" aria-label="Bagikan folder"><Share2 size={17} /></button>
                <button className="btn ico" onClick={() => { setNoteText(curFolderRec.note ?? ''); setNoteFolder(curFolderRec); }} disabled={folderBusy} title="Catatan folder — pengingat (mis. seragam / urutan foto) yang tampil di galeri semua perangkat" aria-label="Catatan folder"><StickyNote size={17} /></button>
                <button className="btn ico" onClick={() => { setRenName(curFolderRec.name); setRenFolder(curFolderRec); }} disabled={folderBusy} title="Ubah nama folder ini" aria-label="Ubah nama"><Pencil size={17} /></button>
                <button className="btn ico danger" onClick={() => void deleteFolderAsk(curFolderRec)} disabled={folderBusy} title="Hapus folder — isi naik ke folder induk (tidak terhapus)" aria-label="Hapus folder"><Trash2 size={17} /></button>
              </>
            )}
            <span className="spacer" />
            {/* R29: status ringkas inline — dulu blok besar "Tidak ada subfolder" menutupi foto */}
            <span className="hint">{folders === null ? 'Memuat folder…' : subs.length === 0 ? (curFolder === '' ? 'belum ada folder' : 'belum ada subfolder') : `${subs.length} folder`}</span>
            <button className={`btn sm ${folderView === 'baris' ? 'primary' : ''}`} onClick={() => setFolderView('baris')} aria-pressed={folderView === 'baris'} title="Folder: baris ringkas" aria-label="Folder: baris"><List size={15} /></button>
            <button className={`btn sm ${folderView === 'kartu' ? 'primary' : ''}`} onClick={() => setFolderView('kartu')} aria-pressed={folderView === 'kartu'} title="Folder: kartu" aria-label="Folder: kartu"><LayoutGrid size={15} /></button>
          </div>
          {curFolderRec?.note && (
            <button className="fnote" onClick={() => { setNoteText(curFolderRec.note ?? ''); setNoteFolder(curFolderRec); }} title="Sunting catatan folder ini" aria-label="Sunting catatan folder">
              <StickyNote size={14} aria-hidden="true" />
              <span className="fnote-txt">{curFolderRec.note}</span>
            </button>
          )}
          {folders !== null && subs.length > 0 && (folderView === 'baris' ? (
            <div className="frows">
              {subs.map((f) => (
                <div key={f.id} className={'frow' + (drag ? ' drop-hint' : '') + (drag?.over === f.id ? ' drop-over' : '')} data-droptarget={f.id}>
                  <button className="frow-main" onClick={() => setCurFolder(f.id)} aria-label={`Buka folder ${f.name}`}>
                    <Folder size={16} aria-hidden="true" />
                    <span className="frow-name">{f.name}</span>{!!f.note && <span className="fnote-ic" title="Punya catatan" aria-label="Punya catatan"><StickyNote size={12} aria-hidden="true" /></span>}
                    <span className="frow-meta">{directCounts.get(f.id) ?? 0} item{subCounts.get(f.id) ? ` · ${subCounts.get(f.id)} sub` : ''}</span>
                    <ChevronRight size={14} className="frow-chev" aria-hidden="true" />
                  </button>
                  <button className="icon-btn frow-act" onClick={() => { setRenName(f.name); setRenFolder(f); }} disabled={folderBusy} aria-label={`Ubah nama folder ${f.name}`} title="Ubah nama"><Pencil size={14} /></button>
                  <button className="icon-btn frow-act" onClick={() => void deleteFolderAsk(f)} disabled={folderBusy} aria-label={`Hapus folder ${f.name}`} title="Hapus folder — isi naik ke induk"><Trash2 size={14} /></button>
                </div>
              ))}
            </div>
          ) : (
            <div className="fgrid">
              {subs.map((f) => (
                <FolderCard key={f.id} f={f} nFoto={directCounts.get(f.id) ?? 0} nSub={subCounts.get(f.id) ?? 0} busy={folderBusy}
                  onOpen={() => setCurFolder(f.id)}
                  onRename={() => { setRenName(f.name); setRenFolder(f); }}
                  onDelete={() => void deleteFolderAsk(f)} />
              ))}
            </div>
          ))}
          {curFolder === '' && photos.some((p) => !p.folderId) && (
            <p className="hint" style={{ padding: '0 0 4px' }}>Foto di bawah ini belum masuk folder mana pun (galeri akar). Pilih foto lalu tekan Folder… untuk memindahkan.</p>
          )}
        </div>
      )}
      <input ref={fileRef} type="file" accept="image/*,video/*,audio/*" multiple style={{ display: 'none' }} onChange={onUpload} />
      {(exp !== null || upl !== null) && <p className="hint" style={{ padding: '6px 12px', paddingTop: Math.max(6, padTop + 6), margin: 0 }}>{upl !== null ? `Mengimpor… ${upl}` : `Menyiapkan ZIP… ${exp}`}</p>}

      {photos.length === 0 ? (
        <div style={{ padding: 16, paddingTop: padTop + 16 }}>
          <p className="empty">Belum ada foto. Motret dari kamera, rekam audio lewat ikon mic, atau impor foto/video/audio dari perangkat.</p>
          <button className="btn block" onClick={() => fileRef.current?.click()} disabled={upl !== null}><Upload size={18} />Impor foto / video dari perangkat</button>
        </div>
      ) : sorted.length === 0 ? (
        <p className="hint" style={{ padding: '10px 14px', paddingTop: padTop + 10, textAlign: 'center' }}>{gmode === 'folder' && curFolder === '' && photos.length > 0 ? 'Semua foto sudah berada di folder — tidak ada foto lepas di galeri akar.' : 'Tidak ada yang cocok. Coba ubah pencarian atau saringan.'}</p>
      ) : view === 'tabel' ? (
        <div className="tscroll" style={{ paddingTop: padTop, '--thead-top': `${padTop}px` } as React.CSSProperties}>
          <table className="tbl">
            <thead>
              <tr>
                {selMode && <th />}
                <th />
                <th>Nama file</th><th>Anak</th><th>Kelas</th><th>Project</th><th>Catatan</th><th>Perangkat</th><th>Tanggal</th><th>Status</th>
              </tr>
            </thead>
            <tbody>
              {sorted.slice(0, rows).map((p) => (
                <Row key={p.id} p={p} syncTick={syncTick} selMode={selMode} selected={selIds.has(p.id)} active={dp && open === p.id} ocr={ocrIdx.has(p.id)} twin={twinCount.get(p.id)}
                  onToggle={() => toggleSel(p.id)} onOpen={() => openDetail(p.id)} onCtx={onCtx} />
              ))}
            </tbody>
          </table>
          {sorted.length > rows && (
            <button className="btn tmore" onClick={() => setRows((r) => r + 200)}>
              Tampilkan {Math.min(200, sorted.length - rows)} baris lagi ({rows} dari {sorted.length})
            </button>
          )}
        </div>
      ) : view === 'detail' ? (
        <div className="dscroll" style={{ paddingTop: padTop }}>
          {sorted.slice(0, rows).map((p) => (
            <DetailRow key={p.id} p={p} syncTick={syncTick} selMode={selMode} selected={selIds.has(p.id)} active={dp && open === p.id} ocrWords={ocrIdx.get(p.id)?.words ?? null} twin={twinCount.get(p.id)} slLabels={slIdx.get(p.id)?.labels}
              onToggle={() => toggleSel(p.id)} onOpen={() => openDetail(p.id)} onCtx={onCtx} />
          ))}
          {sorted.length > rows && (
            <button className="btn tmore" onClick={() => setRows((r) => r + 200)}>
              Tampilkan {Math.min(200, sorted.length - rows)} lagi ({rows} dari {sorted.length})
            </button>
          )}
        </div>
      ) : (
        <VirtualGrid items={sorted} keyOf={(p) => p.id} ariaLabel="Galeri" cols={colsSetting || undefined} topPad={padTop} onPinchCols={(d) => stepCols(d)}
          render={(p) => (
            <div className="celldragwrap" onPointerDown={dragOn ? (e) => dragStart(e, p) : undefined}>
              <Cell p={p} syncTick={syncTick} selMode={selMode} selected={selIds.has(p.id)} active={dp && open === p.id} ocr={ocrIdx.has(p.id)} twin={twinCount.get(p.id)}
                onToggle={() => toggleSel(p.id)} onOpen={() => openDetail(p.id)} onCtx={onCtx}
                onPeek={dragOn ? undefined : (q, x, y) => setPeek({ p: q, x, y })} onPeekMenu={dragOn ? undefined : (q, x, y) => onCtx(q, x, y)} /> {/* R93: menu muncul TANPA menutup pratinjau — tutup saat jari dilepas */}
            </div>
          )} />
      )}

      {selMode && (
        <div className="selbar">
          <div className="row" style={{ marginBottom: 6 }}>
            <button className="btn ico" onClick={exitSel} title="Batal" aria-label="Batal"><X size={16} /></button>
            <span className="hint" style={{ flex: 1, textAlign: 'center' }}><b>{selIds.size}</b> dipilih</span>
            <button className="btn ico" onClick={() => setSelIds(new Set(sorted.map((p) => p.id)))} title={`Pilih semua (${sorted.length})`} aria-label={`Pilih semua (${sorted.length})`}><CheckCheck size={16} /></button>
          </div>
          {/* R103: aksi pilihan jadi STRIP IKON + LABEL TEKS di bawahnya, bisa
              DIGESER ke kanan/kiri (scroll-snap, lihat .selstrip di app.css) —
              pengguna tahu tiap ikon apa tanpa menebak (permintaan pengguna:
              "biar user juga tahu itu menu yang mau dia klik itu aslinya menu apa"). */}
          <div className="selstrip" role="toolbar" aria-label="Aksi item terpilih — geser menyamping untuk menu lainnya">
            <button className="selact" disabled={!selIds.size || bulkBusy} onClick={doShareSel} title="Bagikan"><span className="selact-ic"><Share2 size={19} /></span><span className="selact-t">Bagikan</span></button>
            <button className="selact" disabled={!selIds.size || bulkBusy} onClick={doExportSel} title="Ekspor — unduh berkas terpilih"><span className="selact-ic"><Download size={19} /></span><span className="selact-t">Unduh</span></button>
            <button className="selact" disabled={!selIds.size || bulkBusy} onClick={() => setBulkProject(true)} title="Pindah ke project…"><span className="selact-ic"><FolderKanban size={19} /></span><span className="selact-t">Project</span></button>
            <button className="selact" disabled={!selIds.size || bulkBusy} onClick={() => { setBulkClassName(''); setBulkClass(true); }} title="Ubah kelas…"><span className="selact-ic"><Users size={19} /></span><span className="selact-t">Kelas</span></button>
            <button className="selact" disabled={!selIds.size || bulkBusy} title="Favorit" onClick={async () => { const n = await bulkStar(account.id, [...selIds], true); toast(n > 0 ? `${n} item ditandai favorit.` : 'Semua pilihan sudah favorit.', 'ok'); }}><span className="selact-ic"><Star size={19} /></span><span className="selact-t">Favorit</span></button>
            <button className="selact" disabled={!selIds.size || bulkBusy} title="Batal favorit — lepas bintang dari pilihan" onClick={async () => { const n = await bulkStar(account.id, [...selIds], false); toast(n > 0 ? `${n} item dilepas dari favorit.` : 'Tidak ada yang perlu dilepas.', 'info'); }}><span className="selact-ic"><StarOff size={19} /></span><span className="selact-t">Lepas ★</span></button>
            <button className="selact" disabled={!selIds.size || bulkBusy} onClick={salinSel} title="Salin ke papan — tempel di folder lain sebagai berkas baru"><span className="selact-ic"><Copy size={19} /></span><span className="selact-t">Salin</span></button>
            <button className="selact" disabled={!selIds.size || bulkBusy} onClick={() => setKolaseSel(photos.filter((p) => selIds.has(p.id) && p.kind === 'photo' && p.state !== 'delete_pending'))} title="Kolase — gabungkan foto terpilih jadi SATU foto kolase persegi (1:1) — karya baru, foto asli tidak diubah"><span className="selact-ic"><LayoutGrid size={19} /></span><span className="selact-t">Kolase</span></button>
            <button className="selact" disabled={!selIds.size || bulkBusy} onClick={() => setA4Sel(photos.filter((p) => selIds.has(p.id) && p.kind === 'photo' && p.state !== 'delete_pending'))} title="A4 — susun foto terpilih jadi lembar cetak A4 300 DPI (unduhan JPEG siap cetak)"><span className="selact-ic"><Printer size={19} /></span><span className="selact-t">A4</span></button>
            {ai.cutout && (
              <button className="selact" disabled={!selIds.size || bulkBusy} onClick={() => setCutSel(photos.filter((p) => selIds.has(p.id) && p.kind === 'photo' && p.state !== 'delete_pending'))} title="Potong latar — salinan baru dengan latar transparan (AI di perangkat)"><span className="selact-ic"><Scissors size={19} /></span><span className="selact-t">Potong bg</span></button>
            )}
            <button className="selact" disabled={!selIds.size || bulkBusy} onClick={() => setMoveOpen(true)} title="Pindah ke folder…"><span className="selact-ic"><FolderInput size={19} /></span><span className="selact-t">Folder</span></button>
            {trashF === 'trash' ? ( // R90: tampilan Sampah — pulihkan terpilih
              <button className="selact" disabled={!selIds.size || bulkBusy} onClick={doBulkRestore} title="Pulihkan terpilih ke galeri utama"><span className="selact-ic"><Undo2 size={19} /></span><span className="selact-t">Pulihkan</span></button>
            ) : ( // R90: galeri utama — masukkan terpilih ke sampah (bisa dipulihkan)
              <button className="selact" disabled={!selIds.size || bulkBusy} onClick={doBulkArchive} title="Masukkan terpilih ke Sampah — bisa dipulihkan kapan saja"><span className="selact-ic"><Archive size={19} /></span><span className="selact-t">Sampah</span></button>
            )}
            <button className="selact danger" disabled={!selIds.size || bulkBusy} onClick={doBulkRemove} title={trashF === 'trash' ? 'Hapus permanen' : 'Hapus'}><span className="selact-ic"><Trash2 size={19} /></span><span className="selact-t">{trashF === 'trash' ? 'Hapus permanen' : 'Hapus'}</span></button>
          </div>
        </div>
      )}

      {/* R107: kain fokus Quick Look — menutup SELURUH isi galeri di belakang
          kartu pratinjau (isi di-blur via CSS data-ql di .gal-wrap). Ketuk di
          mana pun di kain = tutup pratinjau (ditangani pendengar
          pointerdown-luar Quick Look); gestur tahan-lama di kartu lain jadi
          tak mungkin terjadi — kartu Quick Look tidak terganggu apa pun. */}
      {peek && <div className="ql-scrim" aria-hidden="true" />}
      </div>{/* .gal-wrap */}

      {showFilters && (
        <div className="modal" onClick={() => setShowFilters(false)}>
          <div className="sheet" onClick={(e) => e.stopPropagation()}>
            <b>Saring galeri</b>
            <p className="fs-section">Kelas</p>
            <div className="row wrap">
              <button className={`chip ${!clsF ? 'sel' : ''}`} onClick={() => setClsF('')}>Semua</button>
              {classes.map((c) => <button key={c} className={`chip ${clsF === c ? 'sel' : ''}`} onClick={() => setClsF(c)}>{c}</button>)}
            </div>
            <p className="fs-section">Perangkat pengambil</p>
            <div className="row wrap">
              <button className={`chip ${!dev ? 'sel' : ''}`} onClick={() => setDev('')}>Semua</button>
              {devices.map((d) => <button key={d.id} className={`chip ${dev === d.id ? 'sel' : ''}`} onClick={() => setDev(d.id)}>{d.label}</button>)}
            </div>
            <p className="fs-section">Tanda lokasi GPS</p>
            <div className="row wrap">
              <button className={`chip ${gpsF === '' ? 'sel' : ''}`} onClick={() => setGpsF('')}>Semua</button>
              <button className={`chip ${gpsF === 'with' ? 'sel' : ''}`} onClick={() => setGpsF('with')}>Dengan lokasi ({gpsCount})</button>
              <button className={`chip ${gpsF === 'without' ? 'sel' : ''}`} onClick={() => setGpsF('without')}>Tanpa lokasi</button>
            </div>
            <p className="hint">Tanda lokasi hanya tercatat pada foto yang diambil lewat kamera aplikasi (Rilis 18+) dengan izin lokasi aktif — tersimpan di perangkat ini, tidak diunggah.</p>
            <p className="fs-section">Favorit</p>
            <div className="row wrap" style={{ gap: 6 }}>
              <button className={`chip ${starF === '' ? 'sel' : ''}`} onClick={() => setStarF('')}>Semua</button>
              <button className={`chip ${starF === 'star' ? 'sel' : ''}`} onClick={() => setStarF('star')}><Star size={13} aria-hidden="true" /> Bintang favorit ({photos.filter((p) => p.starred && p.state !== 'delete_pending' && !p.archived).length})</button>
            </div>
            <p className="hint">Bintang favorit ditandai staf di galeri — tersimpan di cloud dan terlihat di semua perangkat.</p>
            <p className="fs-section">Sampah (R90)</p>
            <div className="row wrap" style={{ gap: 6 }}>
              <button className={`chip ${trashF === '' ? 'sel' : ''}`} onClick={() => setTrashF('')}>Galeri utama (tanpa item sampah)</button>
              <button className={`chip ${trashF === 'trash' ? 'sel' : ''}`} onClick={() => setTrashF('trash')}><Archive size={13} aria-hidden="true" /> Lihat Sampah ({trashCount})</button>
            </div>
            <p className="hint">Item yang dimasukkan ke sampah disembunyikan dari galeri utama di semua perangkat, tapi TIDAK dihapus — berkas dan kuota cloud tetap utuh sampai dihapus permanen dari dalam tampilan Sampah.</p>
            <p className="fs-section">Periode</p>
            <div className="row wrap">
              {PRESETS.map(([p, l]) => <button key={p} className={`chip ${preset === p ? 'sel' : ''}`} onClick={() => setPreset(p)}>{l}</button>)}
            </div>
            <p className="hint">Nama anak spesifik tinggal diketik di kotak pencarian.</p>
            <button className="btn block" style={{ marginTop: 10 }} onClick={() => { setClsF(''); setDev(''); setGpsF(''); setPreset(''); setStarF(''); setTrashF(''); }}>Reset saringan</button>
            <button className="btn primary block" style={{ marginTop: 8 }} onClick={() => setShowFilters(false)}>Selesai ({sorted.length} item)</button>
          </div>
        </div>
      )}

      {showSort && (
        <div className="modal" onClick={() => setShowSort(false)}>
          <button type="button" className="mx" onClick={() => setShowSort(false)} aria-label="Tutup" title="Tutup (Esc)">×</button>
          <div className="sheet" onClick={(e) => e.stopPropagation()}>
            <b>Urutkan</b>
            {SORTS.map(([k, l]) => (
              <button key={k} className="list-item" onClick={() => setSortKey(k)}>
                <span style={{ flex: 1 }}>{l}</span>
                {sortKey === k && <span className="chip sel">{sortDir === 'asc' ? '↑ naik' : '↓ turun'}</span>}
              </button>
            ))}
            <button className="btn block" style={{ marginTop: 8 }} onClick={() => setSortDir((d) => (d === 'asc' ? 'desc' : 'asc'))}>
              Balik arah: {sortDir === 'asc' ? 'naik → turun' : 'turun → naik'}
            </button>
          </div>
        </div>
      )}

      {bulkProject && (
        <div className="modal" onClick={() => setBulkProject(false)}>
          <div className="sheet" onClick={(e) => e.stopPropagation()}>
            <b>Pindahkan {selIds.size} item ke project:</b>
            <button className="list-item" onClick={() => applyBulkProject('')}><span style={{ flex: 1 }}>Tanpa project</span></button>
            {projects.map((p) => (
              <button key={p.id} className="list-item" onClick={() => applyBulkProject(p.name)}>
                <span style={{ flex: 1 }}>{p.name}</span>
              </button>
            ))}
            <button className="btn block" style={{ marginTop: 10 }} onClick={() => setBulkProject(false)}>Batal</button>
          </div>
        </div>
      )}

      {bulkClass && (
        <div className="modal dlg-modal" onClick={() => setBulkClass(false)}>
          <div className="sheet dlg" onClick={(e) => e.stopPropagation()}>
            <b>Ubah kelas {selIds.size} item</b>
            <div className="field" style={{ marginTop: 10 }}>
              <label htmlFor="bcls">Kelas baru (kosongkan untuk menghapus kelas)</label>
              <input id="bcls" className="input" value={bulkClassName} onChange={(e) => setBulkClassName(e.target.value)} placeholder="cth: 6B" />
              <div className="row wrap" style={{ marginTop: 6 }}>
                {classes.map((c) => <button key={c} className={`chip ${bulkClassName === c ? 'sel' : ''}`} onClick={() => setBulkClassName(c)}>{c}</button>)}
              </div>
            </div>
            <div className="row">
              <button className="btn primary" style={{ flex: 1 }} disabled={bulkBusy} onClick={applyBulkClass}>Terapkan</button>
              <button className="btn" onClick={() => setBulkClass(false)}>Batal</button>
            </div>
          </div>
        </div>
      )}

      {newFolderOpen && (
        <div className="modal dlg-modal" onClick={() => setNewFolderOpen(false)}>
          <div className="sheet dlg" onClick={(e) => e.stopPropagation()}>
            <b>Folder baru{curFolderRec ? ` di "${curFolderRec.name}"` : ' di akar'}</b>
            <p className="hint">Folder membantu menata foto per kegiatan/kelas. Foto TIDAK disalin — hanya ditandai letaknya, dan bisa dipindah kapan saja.</p>
            <div className="field" style={{ marginTop: 10 }}>
              <label htmlFor="r22nfd">Nama folder (1–60 karakter)</label>
              <input id="r22nfd" className="input" value={newFolderName} maxLength={60} autoFocus
                onChange={(e) => setNewFolderName(e.target.value)}
                onKeyDown={(e) => { if (e.key === 'Enter') void createFolderNow(); }}
                placeholder="cth: Dokumentasi Kelas 6A" />
            </div>
            <div className="row">
              <button className="btn primary" style={{ flex: 1 }} disabled={folderBusy || newFolderName.trim() === ''} onClick={() => void createFolderNow()}>{folderBusy ? 'Menyimpan…' : 'Buat folder'}</button>
              <button className="btn" onClick={() => setNewFolderOpen(false)}>Batal</button>
            </div>
          </div>
        </div>
      )}

      {renFolder && (
        <div className="modal dlg-modal" onClick={() => setRenFolder(null)}>
          <div className="sheet dlg" onClick={(e) => e.stopPropagation()}>
            <b>Ubah nama folder</b>
            <div className="field" style={{ marginTop: 10 }}>
              <label htmlFor="r22rfd">Nama baru (1–60 karakter)</label>
              <input id="r22rfd" className="input" value={renName} maxLength={60} autoFocus
                onChange={(e) => setRenName(e.target.value)}
                onKeyDown={(e) => { if (e.key === 'Enter') void renameFolderNow(); }}
                placeholder="nama folder" />
            </div>
            <div className="row">
              <button className="btn primary" style={{ flex: 1 }} disabled={folderBusy || renName.trim() === ''} onClick={() => void renameFolderNow()}>{folderBusy ? 'Menyimpan…' : 'Simpan'}</button>
              <button className="btn" onClick={() => setRenFolder(null)}>Batal</button>
            </div>
          </div>
        </div>
      )}

      {noteFolder && (
        <div className="modal dlg-modal" onClick={() => setNoteFolder(null)}>
          <div className="sheet dlg" onClick={(e) => e.stopPropagation()}>
            <b>Catatan folder &quot;{noteFolder.name}&quot;</b>
            <div className="field" style={{ marginTop: 10 }}>
              <label htmlFor="r59fnote">Catatan (maks {MAX_FOLDER_NOTE} karakter — tampil di galeri semua perangkat staf)</label>
              <textarea id="r59fnote" className="input" rows={4} maxLength={MAX_FOLDER_NOTE} autoFocus value={noteText}
                onChange={(e) => setNoteText(e.target.value)}
                placeholder={'mis. kelas 6A pakai seragam pramuka:\nfoto formal dulu, lalu candid kegiatan'} />
            </div>
            <div className="row">
              <button className="btn primary" style={{ flex: 1 }} disabled={folderBusy || sanitizeFolderNote(noteText) === (noteFolder.note ?? '')} onClick={() => void saveFolderNote()}>{folderBusy ? 'Menyimpan…' : 'Simpan'}</button>
              {!!noteFolder.note && <button className="btn danger" disabled={folderBusy} onClick={() => void saveFolderNote(true)}>Hapus</button>}
              <button className="btn" onClick={() => setNoteFolder(null)}>Tutup</button>
            </div>
          </div>
        </div>
      )}

      {moveOpen && (
        <div className="modal" onClick={() => setMoveOpen(false)}>
          <div className="sheet" onClick={(e) => e.stopPropagation()}>
            <b>Pindah {selIds.size} item ke folder</b>
            <p className="hint">Hanya item berstatus Cloud yang bisa dipindah. Letak folder tersimpan di server dan tersinkron ke semua perangkat.</p>
            <button className="list-item" disabled={moveBusy} onClick={() => void moveSel(null)}><span style={{ flex: 1 }}>— Keluar dari folder (galeri akar)</span></button>
            {(folders ?? []).map((f) => (
              <button key={f.id} className="list-item" disabled={moveBusy} onClick={() => void moveSel(f.id)}>
                <Folder size={16} />
                <span style={{ flex: 1 }}>{folderLabel(folders ?? [], f.id)}</span>
              </button>
            ))}
            <button className="btn block" style={{ marginTop: 10 }} onClick={() => setMoveOpen(false)}>Batal</button>
          </div>
        </div>
      )}

      {showDensity && (
        <div className="modal dlg-modal" onClick={() => setShowDensity(false)}>
          <div className="sheet dlg" onClick={(e) => e.stopPropagation()}>
            <b>Kepadatan kisi foto</b>
            <p className="hint">Jumlah kolom pada tampilan kisi — berlaku di galeri maupun folder. Tersimpan di perangkat ini.</p>
            <div className="row wrap" style={{ marginTop: 8 }}>
              <button className={`chip ${colsSetting === 0 ? 'sel' : ''}`} onClick={() => setColsSetting(0)}>Otomatis</button>
            </div>
            <div className="fslider" style={{ marginTop: 10 }}>
              <input type="range" min={3} max={16} step={1} disabled={colsSetting === 0}
                value={colsSetting === 0 ? 6 : colsSetting}
                onChange={(e) => setColsSetting(parseInt(e.target.value, 10) || 3)}
                aria-label="Jumlah kolom kisi" />
              <b className="fcolnum">{colsSetting === 0 ? 'oto' : colsSetting}</b>
            </div>
            <p className="hint">{colsSetting === 0 ? 'Otomatis: kolom mengikuti lebar layar (HP sekitar 3–4, PC sekitar 6–10).' : `${colsSetting} kolom — makin banyak kolom, makin kecil fotonya.`}</p>
            <button className="btn primary block" style={{ marginTop: 10 }} onClick={() => setShowDensity(false)}>Selesai</button>
          </div>
        </div>
      )}

      {clip && !selMode && (
        <div className="r23-clipchip" role="status" aria-label="Papan salin">
          <ClipboardPaste size={17} aria-hidden="true" />
          <span className="r23-clipinfo">
            <b>{clip.length} item di papan salin</b>
            <span className="r23-clipdest">{pasteBusy ? 'Menyalin…' : 'Tempel ke: ' + (gmode === 'folder' && curFolderRec ? curFolderRec.name : 'galeri akar')}</span>
          </span>
          <button className="btn primary" onClick={() => void pasteClip()} disabled={pasteBusy}>Tempel</button>
          <button className="icon-btn" onClick={() => setClip(null)} disabled={pasteBusy} aria-label="Kosongkan papan salin" title="Kosongkan papan salin"><X size={15} /></button>
        </div>
      )}
      {drag && (
        <div className="r23-dragghost" aria-hidden="true"
          ref={(el) => {
            ghostRef.current = el;
            const d = dragRef.current;
            if (el && d) el.style.transform = ghostPos(d);
          }}>
          <Grip size={15} />
          <span>{drag.count} item</span>
        </div>
      )}
      {/* R107: setiap aksi menu juga MENUTUP Quick Look bila sedang terbuka
          (menu lewat titik-tiga kartu) — supaya aksi tidak membuka panelnya
          DI ATAS latar yang masih blur. */}
      {ctx && <ContextMenu x={ctx.x} y={ctx.y}
        items={ctxItems(ctx.p).map((it) => ({ ...it, onClick: () => { setPeek(null); it.onClick(); } }))}
        onClose={() => setCtx(null)} />}
      {albumSel && <ShareLinkModal ready={albumSel.ready} skipped={albumSel.skipped} audio={albumSel.audio} defaultTitle={albumSel.folderName}
        onClose={() => setAlbumSel(null)}
        onDone={() => setAlbumSel(null)} />}
      {cutSel && <CutoutModal list={cutSel} onClose={() => setCutSel(null)} onFinished={() => { setCutSel(null); exitSel(); }} />}
      {editSel && <LazyModal><PhotoEditor p={editSel} onClose={() => setEditSel(null)} onSaved={() => setEditSel(null)} /></LazyModal>}
      {/* R52: kolase 1:1 + ekspor A4 300 DPI */}
      {kolaseSel && <LazyModal><KolaseMaker accountId={account.id} list={kolaseSel} onClose={() => setKolaseSel(null)} onFinished={() => { setKolaseSel(null); exitSel(); }} /></LazyModal>}
      {a4Sel && <LazyModal><A4ExportDialog list={a4Sel} onClose={() => setA4Sel(null)} onFinished={() => setA4Sel(null)} /></LazyModal>}
      {/* R57: key = id — saat pindah item (panah/usap) modal dibangun ulang
          supaya state internal (blob, panel alat, posisi pemutar) ikut reset. */}
      {sel && <Detail key={sel.id} ai={ai} p={sel} nav={detailNav} veEng={veEng} pane={dp} folderName={sel.folderId ? folders?.find((x) => x.id === sel.folderId)?.name : undefined} onClose={() => setOpen(null)} onEdit={() => { setOpen(null); go('review', sel.id); }}
        ocrEntry={ocrIdx.get(sel.id)} onSaveOcr={(t) => saveOcrText(sel, t)} onDeleteOcr={() => deleteOcrText(sel)}
        slEntry={slIdx.get(sel.id)} onSuggestSl={(onProgress) => slSuggest(sel, onProgress)} onSaveSl={(labels) => saveSlLabels(sel, labels)} onDeleteSl={() => deleteSlLabels(sel)}
        twinPeers={(() => { const g = twinCount.get(sel.id); if (!g || g.length < 2) return undefined; return photos.filter((q) => q.id !== sel.id && g.includes(q.id)).map((q) => ({ id: q.id, name: q.childName || q.filename || '—', at: q.capturedAt })); })()} />}
      {/* R104: Quick Look — tetap terbuka setelah jari dilepas; titik tiga di
          pojoknya membuka menu klik-kanan (menu tidak lagi muncul bersamaan).
          R107: menu lewat titik tiga TIDAK lagi menutup kartu — cincin
          penanda kini mengelilingi KARTU Quick Look itu sendiri (dulu kartu
          ditutup lebih dulu sehingga cincin nyasar ke kartu lain di bawahnya
          — akar keluhan "shape di tempat yang salah / isinya sudah nggak
          ada"); bila kartu kemudian ditutup, menu + cincin ikut menutup
          (ContextMenu memantau elemen asalnya). Aksi menu menutup kartu
          (lihat pembungkus items di atas). */}
      {peek && <QuickLook p={peek.p} px={peek.x} py={peek.y} onClose={() => setPeek(null)}
        onMenu={(x, y) => setCtx({ p: peek.p, x, y })} />}
      {dupOpen && dupHeld.length > 0 && <DupReview held={dupHeld} photos={photos} syncTick={syncTick} onClose={() => setDupOpen(false)} />}
    </div>
  );
}
R112EOF
echo "   [OK] src/screens/GalleryScreen.tsx"

cat > src/styles/app.css <<'R112EOF'
* { box-sizing: border-box; -webkit-tap-highlight-color: transparent; }
html, body, #root { height: 100%; margin: 0; }
body { background: var(--bg); color: var(--text); font-family: var(--font); font-size: var(--fs-m); overscroll-behavior: none; font-variant-numeric: tabular-nums; }
button, input, select { font: inherit; color: inherit; }
button { cursor: pointer; border: 0; background: none; }
:focus-visible { outline: 2px solid var(--accent); outline-offset: 2px; }

.app { height: 100dvh; display: flex; flex-direction: column; padding-top: var(--safe-t); background: var(--bg); }
.screen { flex: 1; min-height: 0; display: flex; flex-direction: column; }
.scroll { flex: 1; min-height: 0; overflow-y: auto; padding: var(--sp-4); padding-bottom: calc(var(--sp-4) + var(--safe-b)); }
/* R105: gulir tanpa padding sisi (tab Project/Nama anak/Checklist di layar Daftar)
   — TANPA kehilangan jarak bawah. Dulu layar-layar ini menulis style={{padding:0}}
   inline yang MENIMPA padding-bottom pil (R104) sehingga baris terakhir tak bisa
   naik dari balik pil navigasi. Kelas ini: sisi 0, bawah tetap aman (safe-area);
   di HP (<960px) aturan @media R104 menaikkan padding-bottom-nya lagi untuk pil. */
.scroll.nopad { padding: 0; padding-bottom: calc(var(--sp-4) + var(--safe-b)); }

/* bar */
.bar { display: flex; align-items: center; gap: var(--sp-2); min-height: 52px; padding: 0 var(--sp-3); background: var(--surface); border-bottom: 1px solid var(--line); z-index: var(--z-bar); }
.bar h1 { flex: 1; margin: 0; font-size: var(--fs-m); font-weight: 700; letter-spacing: .02em; }
.brand { font-weight: 800; letter-spacing: .14em; font-size: var(--fs-s); display: flex; align-items: center; gap: 8px; }
.brand i { width: 10px; height: 10px; border-radius: 50%; background: var(--accent); display: inline-block; }
.icon-btn { width: calc(44px * var(--ui-k)); height: calc(44px * var(--ui-k)); display: grid; place-items: center; border-radius: var(--r-m); color: var(--text); position: relative; }
.icon-btn:active { background: var(--line); }
.icon-btn.on { color: var(--accent); }
.chip { display: inline-flex; align-items: center; gap: 6px; min-height: calc(32px * var(--ui-k)); padding: 0 calc(10px * var(--ui-k)); border-radius: var(--r-s); border: 1px solid var(--line); font-size: var(--fs-xs); color: var(--text-2); background: var(--surface-2); max-width: 46vw; overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
.chip.sel { background: var(--accent-fill); color: var(--on-accent); border-color: transparent; font-weight: 700; }
.chip.ok { color: var(--ok); } .chip.warn { color: var(--warn); } .chip.err { color: var(--err); }
.spacer { flex: 1; }

/* tombol & form */
.btn { min-height: calc(38px * var(--ui-k)); padding: 0 calc(11px * var(--ui-k)); border-radius: var(--r-m); border: 1px solid var(--line); background: var(--surface); font-weight: 600; font-size: var(--fs-s); display: inline-flex; align-items: center; justify-content: center; gap: 6px; }
.btn.primary { background: var(--accent-fill); color: var(--on-accent); border-color: transparent; font-weight: 700; }
.btn.danger { color: var(--err); }
.btn:disabled { opacity: .45; cursor: not-allowed; }
.btn.block { width: 100%; }
.field { display: flex; flex-direction: column; gap: 6px; margin-bottom: var(--sp-4); }
.field label { font-size: var(--fs-xs); color: var(--text-2); text-transform: uppercase; letter-spacing: .08em; }
.input { height: var(--ctl-h); padding: 0 var(--sp-3); border-radius: var(--r-m); border: 1px solid var(--line); background: var(--surface-2); width: 100%; }
.input:focus { border-color: var(--accent); outline: none; box-shadow: 0 0 0 1px var(--accent); }
.input.big { height: calc(56px * var(--ui-k)); font-size: var(--fs-l); font-weight: 700; }
.hint { font-size: var(--fs-xs); color: var(--text-2); margin: 4px 0 0; }
.err-text { color: var(--err); font-size: var(--fs-s); margin: 6px 0; }
.muted { color: var(--text-2); } .dim { color: var(--text-3); }
.row { display: flex; align-items: center; gap: var(--sp-2); }
.row.wrap { flex-wrap: wrap; }
.panel { background: var(--surface); border: 1px solid var(--line); border-radius: var(--r-m); padding: var(--sp-4); margin-bottom: var(--sp-4); }
.kv { display: flex; justify-content: space-between; gap: 12px; padding: 10px 0; border-bottom: 1px solid var(--line); font-size: var(--fs-s); }
.kv:last-child { border: 0; } .kv b { font-weight: 600; text-align: right; }
.seg { display: flex; border: 1px solid var(--line); border-radius: var(--r-m); overflow: hidden; }
.seg button { flex: 1; min-height: calc(36px * var(--ui-k)); background: var(--surface-2); color: var(--text-2); font-weight: 600; font-size: var(--fs-s); }
.seg button.sel { background: var(--accent-fill); color: var(--on-accent); font-weight: 700; }
.tabs { display: flex; gap: 2px; padding: 0 var(--sp-2); background: var(--surface); border-bottom: 1px solid var(--line); overflow-x: auto; }
.tabs button { min-height: calc(46px * var(--ui-k)); padding: 0 calc(14px * var(--ui-k)); color: var(--text-2); font-weight: 600; font-size: var(--fs-s); border-bottom: 3px solid transparent; white-space: nowrap; }
.tabs button.sel { color: var(--text); border-bottom-color: var(--accent); }
.list-item { display: flex; align-items: center; gap: 12px; min-height: calc(52px * var(--ui-k)); padding: 6px var(--sp-3); border-bottom: 1px solid var(--line); width: 100%; text-align: left; }
.list-item:active, .list-item.sel { background: var(--surface); }
.empty { text-align: center; color: var(--text-2); padding: 40px 16px; }

/* auth */
.auth { max-width: 420px; margin: 0 auto; width: 100%; padding: var(--sp-5) var(--sp-4); }
.auth .brand { font-size: var(--fs-l); margin-bottom: 4px; }
.pin { letter-spacing: .5em; text-align: center; font-size: var(--fs-l); }

/* kamera */
.cam { flex: 1; min-height: 0; display: flex; flex-direction: column; background: #000; }
.preview { position: relative; flex: 1; min-height: 0; overflow: hidden; background: #000; }
.preview video { width: 100%; height: 100%; object-fit: cover; display: block; }
.preview video.mirror { transform: scaleX(-1); }
.grid-ov { position: absolute; inset: 0; pointer-events: none; background:
  linear-gradient(to right, transparent calc(33.33% - .5px), rgba(255,255,255,.35) calc(33.33% - .5px) calc(33.33% + .5px), transparent calc(33.33% + .5px) calc(66.66% - .5px), rgba(255,255,255,.35) calc(66.66% - .5px) calc(66.66% + .5px), transparent calc(66.66% + .5px)),
  linear-gradient(to bottom, transparent calc(33.33% - .5px), rgba(255,255,255,.35) calc(33.33% - .5px) calc(33.33% + .5px), transparent calc(33.33% + .5px) calc(66.66% - .5px), rgba(255,255,255,.35) calc(66.66% - .5px) calc(66.66% + .5px), transparent calc(66.66% + .5px)); }
.flash { position: absolute; inset: 0; background: #fff; opacity: 0; pointer-events: none; }
.flash.go { animation: flash var(--t-med) ease-out; }
@keyframes flash { 0% { opacity: .7; } 100% { opacity: 0; } }
.cam-msg { position: absolute; inset: 0; display: grid; place-content: center; text-align: center; padding: 24px; gap: 12px; color: #fff; background: #0a0a0a; }
.cam-msg p { margin: 0; color: #A0A0A0; font-size: var(--fs-s); max-width: 320px; }
.controls { display: grid; grid-template-columns: 1fr auto 1fr; align-items: center; padding: calc(14px * var(--ui-k)) calc(20px * var(--ui-k)) calc(10px * var(--ui-k)); background: var(--surface-2); border-top: 1px solid var(--line); }
.controls .side { display: flex; align-items: center; gap: 4px; }
.controls .side.r { justify-content: flex-end; }
/* R48: rana & klaster kamera ikut skala tampilan — target sentuh lebih besar di skala Besar/XL */
.shutter { width: calc(80px * var(--ui-k)); height: calc(80px * var(--ui-k)); border-radius: 50%; border: calc(4px * var(--ui-k)) solid var(--accent); display: grid; place-items: center; background: transparent; transition: transform var(--t-fast); }
.shutter::after { content: ''; width: calc(58px * var(--ui-k)); height: calc(58px * var(--ui-k)); border-radius: 50%; background: var(--accent); transition: transform var(--t-fast); }
.shutter:active::after { transform: scale(.88); }
.shutter:disabled { opacity: .4; }
.thumb-btn { width: calc(48px * var(--ui-k)); height: calc(48px * var(--ui-k)); border-radius: var(--r-s); border: 1px solid var(--line); background: var(--surface) center/cover no-repeat; display: grid; place-items: center; color: var(--text-2); }
.infobar { display: flex; align-items: center; gap: 10px; min-height: calc(36px * var(--ui-k)); padding: 6px 14px calc(6px + var(--safe-b)); background: var(--surface-2); font-size: var(--fs-xs); color: var(--text-2); white-space: nowrap; overflow: hidden; }
.infobar b { color: var(--text); font-weight: 600; overflow: hidden; text-overflow: ellipsis; }
.draft-banner { position: absolute; left: 12px; right: 12px; top: 12px; }
.draft-banner button { width: 100%; min-height: calc(44px * var(--ui-k)); border-radius: var(--r-m); background: var(--accent-fill); color: var(--on-accent); font-weight: 700; padding: 0 12px; }

/* review */
.review-img { background: #000; height: 36dvh; min-height: 160px; display: grid; place-items: center; }
.review-img img { max-width: 100%; max-height: 100%; object-fit: contain; }
.suggest { margin-top: 6px; border: 1px solid var(--line); border-radius: var(--r-m); overflow: hidden; background: var(--surface-2); }
.suggest button { width: 100%; text-align: left; min-height: calc(46px * var(--ui-k)); padding: 0 12px; border-bottom: 1px solid var(--line); display: flex; justify-content: space-between; align-items: center; }
.suggest button:last-child { border: 0; }
.footer { display: flex; gap: var(--sp-2); padding: var(--sp-3); padding-bottom: calc(var(--sp-3) + var(--safe-b)); background: var(--surface); border-top: 1px solid var(--line); }
.footer .btn.primary { flex: 1; }

/* galeri */
.grid { display: grid; grid-template-columns: repeat(3, 1fr); gap: 2px; }
.cell { position: relative; aspect-ratio: 1; background: var(--surface) center/cover no-repeat; border: 0; padding: 0; }
.cell .st { position: absolute; right: 6px; bottom: 6px; font-size: calc(10px * var(--ui-k)); font-weight: 700; padding: 2px 5px; border-radius: 4px; background: rgba(0,0,0,.72); color: #fff; }
.cell .st.synced { color: var(--ok); } .cell .st.failed { color: var(--err); } .cell .st.pend { color: var(--warn); }
.modal { position: fixed; inset: 0; z-index: var(--z-modal); background: rgba(0,0,0,.6); display: flex; align-items: flex-end; }
.sheet { width: 100%; max-height: 92dvh; overflow-y: auto; background: var(--surface); border-radius: var(--r-m) var(--r-m) 0 0; padding: var(--sp-4); padding-bottom: calc(var(--sp-4) + var(--safe-b)); }
.sheet img { width: 100%; border-radius: var(--r-s); background: #000; }
.sheet h2 { font-size: var(--fs-m); word-break: break-all; }

/* meter & toast */
.meter { height: 8px; border-radius: 4px; background: var(--line); overflow: hidden; margin: 10px 0; }
.meter div { height: 100%; background: var(--accent); }
.toast-wrap { position: fixed; left: 0; right: 0; bottom: calc(16px + var(--safe-b)); display: flex; flex-direction: column; align-items: center; gap: 8px; z-index: 100; pointer-events: none; }
.toast { max-width: 90vw; padding: 10px 16px; border-radius: var(--r-m); background: var(--surface); color: var(--text); border: 1px solid var(--line); box-shadow: 0 4px 16px rgba(0,0,0,.4); font-size: var(--fs-s); }
.toast.ok { border-color: var(--ok); } .toast.err { border-color: var(--err); }

/* rilis 3: banner "foto berikutnya" (checklist) */
.next-banner { position: absolute; left: 12px; right: 12px; bottom: 12px; display: flex; align-items: center; gap: 8px; min-height: 46px; padding: 4px 6px 4px 14px; border-radius: var(--r-m); background: rgba(0,0,0,.78); color: #fff; font-size: var(--fs-s); border: 1px solid rgba(255,255,255,.18); }
.next-banner button { width: 38px; height: 38px; border-radius: var(--r-s); color: #fff; font-size: 18px; flex: none; }

/* rilis 4: progres unggah + baris kemampuan perangkat */
.upbar-wrap { position: absolute; top: 0; left: 0; right: 0; height: 3px; background: rgba(255,255,255,.16); z-index: 4; }
.upbar { height: 100%; background: var(--accent); transition: width .25s ease-out; }
.caprow { display: flex; justify-content: space-between; align-items: center; gap: 10px; padding: 9px 0; border-bottom: 1px solid var(--line); font-size: var(--fs-s); }
.caprow:last-child { border: 0; }
.caprow .chip { flex: none; }

/* rilis 5: project (pendahuluan) */
.ptype { border: 1px solid var(--line); border-radius: var(--r-m); overflow: hidden; }
.ptype button { display: block; width: 100%; text-align: left; padding: 12px 14px; min-height: 44px; border-bottom: 1px solid var(--line); background: var(--surface-2); }
.ptype button:last-child { border-bottom: 0; }
.ptype button.sel { background: var(--accent-fill); color: var(--on-accent); }
.ptype .d { display: block; font-size: var(--fs-xs); opacity: .75; margin-top: 2px; }

/* rilis 5b: baris chip project di galeri */
.chips-row { display: flex; gap: 6px; padding: 8px 12px; overflow-x: auto; border-bottom: 1px solid var(--line); background: var(--surface); }

/* rilis 5: project (pendahuluan) */
.ptype { border: 1px solid var(--line); border-radius: var(--r-m); overflow: hidden; }
.ptype button { display: block; width: 100%; text-align: left; padding: 12px 14px; min-height: calc(44px * var(--ui-k)); border-bottom: 1px solid var(--line); background: var(--surface-2); }
.ptype button:last-child { border-bottom: 0; }
.ptype button.sel { background: var(--accent-fill); color: var(--on-accent); }
.ptype .d { display: block; font-size: var(--fs-xs); opacity: .75; margin-top: 2px; }

/* rilis 6: galeri pro — pencarian, saringan, grid virtual */
.gsearch { display: flex; align-items: center; gap: 8px; padding: 8px 12px; background: var(--surface); border-bottom: 1px solid var(--line); color: var(--text-2); }
.gsearch .input { flex: 1; min-width: 0; }
.fbar { display: flex; align-items: center; gap: 8px; padding: 8px 12px; background: var(--surface); border-bottom: 1px solid var(--line); }
.fbar .btn { min-height: calc(40px * var(--ui-k)); padding: 0 calc(12px * var(--ui-k)); font-size: var(--fs-s); }
.fs-section { font-size: var(--fs-xs); color: var(--text-2); text-transform: uppercase; letter-spacing: .08em; margin: 14px 0 6px; }
.vgrid { flex: 1; min-height: 0; overflow-y: auto; -webkit-overflow-scrolling: touch; padding: 2px; touch-action: pan-y; } /* R107: pan-y saja — cubit 2 jari tidak direbut browser (kepadatan kisi), gulir 1 jari tetap jalan */
.vgcell { position: absolute; }
.vgcell .cell { width: 100%; height: 100%; }

/* rilis 7: pilih banyak + aksi massal */
.selbar { border-top: 1px solid var(--line); background: var(--surface); padding: 8px 12px calc(8px + var(--safe-b)); }
.selbar .row { gap: 6px; }
.selcheck { position: absolute; top: 6px; left: 6px; width: 26px; height: 26px; border-radius: 50%; display: grid; place-items: center; font-size: 15px; font-weight: 700; border: 2px solid #fff; background: rgba(0,0,0,.55); color: #fff; }
.selcheck.on { background: var(--accent); border-color: var(--accent); }

/* ===== rilis 8: tampilan PC administratif (≥960px) + tabel galeri ===== */
.sidebar { display: none; }
@media (min-width: 960px) {
  .app { flex-direction: row; padding-top: 0; }
  .sidebar { display: flex; flex-direction: column; width: 224px; flex: none; background: var(--surface); border-right: 1px solid var(--line); padding: 14px 10px; }
  .sidebar .brand { padding: 0 12px; margin-bottom: 16px; }
  .sidebar nav { display: flex; flex-direction: column; gap: 4px; }
  .snav { display: flex; align-items: center; gap: 10px; min-height: 44px; padding: 0 12px; border-radius: var(--r-m); color: var(--text-2); font-weight: 600; }
  .snav:hover { background: var(--surface-2); }
  .snav.sel { background: var(--accent-fill); color: var(--on-accent); }
  .sfoot { margin-top: auto; padding: 12px 12px 4px; border-top: 1px solid var(--line); display: flex; flex-direction: column; gap: 2px; }
  .sfname { font-size: var(--fs-s); }
  .sfcode { letter-spacing: .08em; }
  .modal { align-items: center; justify-content: center; padding: 28px; }
  .sheet { width: auto; min-width: 320px; max-width: 780px; border-radius: var(--r-m); }
}

/* tabel galeri (mode Tabel) */
.tscroll { flex: 1; min-height: 0; overflow: auto; }
table.tbl { width: 100%; border-collapse: collapse; font-size: var(--fs-s); }
table.tbl th { position: sticky; top: var(--thead-top, 0px); z-index: 2; background: var(--surface); color: var(--text-2); font-size: var(--fs-xs); text-transform: uppercase; letter-spacing: .05em; } /* R107: top mengikuti kartu kepala melayang (--thead-top, dipasang .tscroll) */
table.tbl th, table.tbl td { text-align: left; padding: 7px 10px; border-bottom: 1px solid var(--line); white-space: nowrap; }
table.tbl tbody tr { cursor: pointer; }
table.tbl tbody tr:hover { background: var(--surface-2); }
tr.trsel { background: var(--accent-fill); }
tr.trsel td { color: var(--on-accent); }
tr.trsel .tchip { color: var(--on-accent) !important; }
.tthumb img { width: 40px; height: 40px; object-fit: cover; border-radius: 6px; display: block; background: var(--surface-2); }
.tthumb-ph { display: block; width: 40px; height: 40px; border-radius: 6px; background: var(--surface-2); }
.tfile, .tnote { max-width: 200px; overflow: hidden; text-overflow: ellipsis; }
.twhen { color: var(--text-2); }
.tchip { font-size: var(--fs-xs); font-weight: 700; }
.tchip.synced { color: var(--ok); } .tchip.failed { color: var(--err); } .tchip.pend { color: var(--warn); }
input[type='checkbox'] { accent-color: var(--accent); width: 18px; height: 18px; }
.tmore { display: block; margin: 12px auto; }

/* ===== rilis 9: perekaman video ===== */
.modepill { position: absolute; top: 12px; left: 50%; transform: translateX(-50%); display: flex; background: rgba(0,0,0,.72); border: 1px solid rgba(255,255,255,.18); border-radius: 999px; overflow: hidden; z-index: 4; }
.modepill button { min-height: 34px; padding: 0 16px; color: #fff; font-size: var(--fs-xs); font-weight: 700; letter-spacing: .06em; }
.modepill button.sel { background: var(--accent); }
.preview .draft-banner { top: 62px; } /* turunkan agar tidak menabrak modepill */
.recpill { position: absolute; top: 12px; left: 50%; transform: translateX(-50%); display: flex; align-items: center; gap: 8px; min-height: 34px; padding: 0 14px; border-radius: 999px; background: rgba(0,0,0,.72); color: #fff; font-size: var(--fs-xs); font-weight: 700; z-index: 4; border: 1px solid rgba(255,255,255,.18); }
.recdot { width: 9px; height: 9px; border-radius: 50%; background: #e5484d; animation: recblink 1.1s infinite; }
@keyframes recblink { 50% { opacity: .25; } }
.shutter.vid::after { background: #e5484d; }
.shutter.rec { border-color: #e5484d; }
.shutter.rec::after { border-radius: 10px; background: #e5484d; transform: scale(.6); }
.vidmark { position: absolute; top: 6px; left: 6px; width: 22px; height: 22px; border-radius: 50%; background: rgba(0,0,0,.6); color: #fff; display: grid; place-items: center; font-size: 10px; }
.review-img video { max-width: 100%; max-height: 100%; }
.sheet video { width: 100%; max-height: 56dvh; background: #000; border-radius: var(--r-s); }
.tvid { color: var(--accent); }

/* ===== rilis 10: review kokoh + frame video ===== */
.rev-media { background: #000; overflow: hidden; border-radius: var(--r-m); }
.rev-media img, .rev-media video { display: block; width: 100%; height: auto; max-height: 38dvh; object-fit: contain; }
@media (max-height: 480px) { .rev-media img, .rev-media video { max-height: 96px; } } /* keyboard terbuka → pratinjau mengecil */
.field label { font-weight: 700; }
.suggest { max-height: 240px; overflow-y: auto; box-shadow: 0 10px 28px rgba(0,0,0,.5); }

/* ===== rilis 11: remote shutter + unduh semua ===== */
.remotepill { position: absolute; top: 12px; right: 12px; display: flex; align-items: center; gap: 7px; min-height: 32px; padding: 0 12px; border-radius: 999px; background: rgba(0,0,0,.72); color: #fff; font-size: var(--fs-xs); font-weight: 700; letter-spacing: .05em; z-index: 4; border: 1px solid rgba(255,255,255,.18); }
.livedot { width: 9px; height: 9px; border-radius: 50%; background: var(--ok); animation: recblink 1.4s infinite; }
.desktop-only { display: none !important; }
@media (min-width: 960px) {
  .desktop-only { display: inline-flex !important; }
  .remotebtn { position: absolute; right: 16px; bottom: 16px; z-index: 6; }
}

/* ===== rilis 13: animasi halus (murni GPU: transform & opacity) =====
   Semua durasi 120–300 ms agar alur kerja lapangan tetap cepat.
   Pengguna yang menyalakan "kurangi animasi" di HP otomatis tanpa animasi
   (aturan global prefers-reduced-motion di tokens.css). ===== */
@keyframes slScreenIn { from { opacity: 0; transform: translateY(8px); } }
@keyframes slFade { from { opacity: 0; } }
@keyframes slSheet { from { opacity: 0; transform: translateY(26px); } }
@keyframes slToast { from { opacity: 0; transform: translateY(10px) scale(.97); } }
@keyframes slCell { from { opacity: 0; transform: scale(.965); } }
@keyframes slDrop { from { opacity: 0; transform: translateY(-8px); } }
@keyframes slPop { 0% { opacity: 0; transform: scale(.8); } 70% { opacity: 1; transform: scale(1.05); } 100% { opacity: 1; transform: scale(1); } }

/* R106: fill-mode DIGANTI both → backwards. Akar masalah nyata yang lama
   dilaporkan staf ("pil navigasi menutupi panel Saring/Urutkan, kartu pilih,
   kartu Detail, dsb."): animasi ber-fill `both` pada pembungkus layar ini
   MEMPERTAHANKAN stacking context SELAMANYA — semua layer fixed di dalam
   layar (modal z 50, Quick Look z 80, menu konteks z 9999) terjebak DI BAWAH
   pil navigasi (z 10, saudara .screen di .app). Fill `backwards` memberi
   visual masuk yang sama persis (keyframe only-from; nilai akhir = gaya
   alami elemen) tetapi melepaskan konteks itu setelah 0,22 dtk selesai —
   seluruh layer kembali naik di atas pil sesuai z-index masing-masing. */
.scr-enter { animation: slScreenIn .22s cubic-bezier(.2, .8, .3, 1) backwards; }
.toast { animation: slToast .22s cubic-bezier(.2, .8, .3, 1); }
.modal { animation: slFade .15s ease-out; }
.sheet { animation: slSheet .28s cubic-bezier(.2, .9, .25, 1); }
@media (min-width: 960px) { .sheet { animation: slPop .24s cubic-bezier(.2, .8, .3, 1); } }
.suggest { animation: slSheet .18s ease-out; }
.vgcell { animation: slCell .16s ease-out; }
.draft-banner, .next-banner, .modepill, .recpill, .remotepill { animation: slDrop .24s ease-out; }
.chip.sel { animation: slPop .25s cubic-bezier(.2, .8, .3, 1); }
.cell { transition: transform .12s ease; }
.cell:active { transform: scale(.97); }
.btn, .chip, .icon-btn, .list-item, .seg button { transition: transform .12s ease, background-color .15s ease, color .15s ease, border-color .15s ease, filter .15s ease; }
.btn:active, .chip:active, .seg button:active { transform: scale(.96); }
.icon-btn:active { transform: scale(.92); }
.tabs button { transition: color .18s ease, border-color .18s ease; }
.meter div { transition: width .45s cubic-bezier(.2, .8, .3, 1); }
@media (hover: hover) {
  .btn:hover { filter: brightness(1.08); }
  .icon-btn:hover { background: var(--line); }
  .list-item:hover { background: var(--surface-2); }
}

/* Nama aplikasi panjang tetap rapi (tidak menabrak chip status) */
.bar .brand { max-width: 32vw; overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
.sidebar .brand { overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
.adm-head .brand { overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }

/* ===== rilis 14: zoom & fokus sentuh ===== */
.preview { touch-action: none; } /* cubitan kita yang mengatur zoom, bukan browser */
.zoomchip { position: absolute; bottom: 12px; left: 50%; transform: translateX(-50%); min-height: 28px; padding: 0 12px; border-radius: 999px; background: rgba(0,0,0,.72); color: #fff; font-size: 12px; font-weight: 700; display: grid; place-items: center; z-index: 4; border: 1px solid rgba(255,255,255,.18); }
/* ---- R101: freeze-shot pasca-rana + chip proses ---------------------------- */
.freezeov { position: absolute; inset: 0; pointer-events: none; z-index: 3; overflow: hidden; background: #000; }
.freezeov canvas { width: 100%; height: 100%; object-fit: cover; display: block; }
.freezeov.mirror canvas { transform: scaleX(-1); }
.procchip { position: absolute; left: 50%; top: 50%; transform: translate(-50%, -50%); min-height: 34px; padding: 0 16px; border-radius: 999px; background: rgba(0,0,0,.74); color: #fff; font-size: 12px; font-weight: 700; letter-spacing: .04em; display: inline-flex; align-items: center; gap: 8px; z-index: 6; border: 1px solid rgba(255,255,255,.18); animation: slDrop .18s ease-out; pointer-events: none; }
.procchip::before { content: ''; width: 10px; height: 10px; border-radius: 50%; border: 2px solid rgba(255,255,255,.35); border-top-color: #fff; animation: r101spin .8s linear infinite; }
@keyframes r101spin { to { transform: rotate(360deg); } }
.focusring { position: absolute; width: 56px; height: 56px; border: 2px solid #fff; border-radius: 50%; pointer-events: none; animation: focuspop .8s ease-out forwards; z-index: 5; }
@keyframes focuspop { 0% { transform: scale(1.4); opacity: .95; } 70% { transform: scale(1); opacity: .9; } 100% { opacity: 0; } }

/* ===== rilis 15: keluhan lapangan ===== */
/* Tekan-lama: matikan seleksi teks & menu sentuh di seluruh aplikasi (kolom isian tetap normal) */
body { -webkit-user-select: none; user-select: none; -webkit-touch-callout: none; }
input, textarea, [contenteditable] { -webkit-user-select: text; user-select: text; }
button, .btn, .chip, .icon-btn, .tabs button, .seg button { touch-action: manipulation; }

/* Lanskap: kontrol menumpuk di dasar preview, bilah info disembunyikan */
@media (orientation: landscape) {
  .cam { position: relative; }
  .cam .controls {
    position: absolute; left: 0; right: 0; bottom: 0;
    background: linear-gradient(to top, rgba(0,0,0,.62), transparent);
    border-top: 0;
    padding: 10px 20px calc(10px + var(--safe-b));
  }
  .cam .infobar { display: none; }
}

/* Tombol "Frame" (muncul di atas rana saat merekam) */
.grabframe { min-height: 40px; padding: 0 16px; background: rgba(0,0,0,.6); color: #fff; border: 1px solid rgba(255,255,255,.28); font-size: 13px; font-weight: 700; border-radius: 999px; }

/* ===== rilis 16: impor manual + info sistem ===== */
.sysinfo { user-select: text; -webkit-user-select: text; } /* boleh disalin untuk laporan kendala */
.cmp-details { margin-top: 10px; }
.cmp-details summary { cursor: pointer; font-weight: 600; color: var(--text-2); min-height: calc(44px * var(--ui-k)); display: flex; align-items: center; }
.cmp-details .tbl { font-size: 12px; }

/* ===== Rilis 16b: kerapian mobile + menu klik kanan ===== */
.fbar { flex-wrap: wrap; row-gap: 8px; }
.fbar .btn { flex: 0 0 auto; white-space: nowrap; }
.sortbtn { max-width: 40vw; min-width: 0; overflow: hidden; }
.sortbtn .sortlbl { display: block; overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
.tabs { flex-wrap: nowrap; overflow-x: auto; scrollbar-width: none; }
.tabs::-webkit-scrollbar { display: none; }
.tabs button { flex: 0 0 auto; white-space: nowrap; }
.chips-row { flex-wrap: nowrap; overflow-x: auto; scrollbar-width: none; -webkit-overflow-scrolling: touch; }
.chips-row::-webkit-scrollbar { display: none; }
.chips-row .chip { flex: 0 0 auto; white-space: nowrap; }
.cell .st { max-width: calc(100% - 12px); overflow: hidden; text-overflow: ellipsis; white-space: nowrap; text-shadow: 0 1px 2px rgba(0,0,0,.85); }
.selbar { padding-bottom: calc(10px + env(safe-area-inset-bottom, 0px)); }
/* R104: menu klik-kanan jadi STRIP MENDATAR (slider kiri↔kanan) — ikon di atas,
   LABEL TEKS di bawah (user tahu fungsinya), digeser menyamping bila tak muat
   di layar kecil. Item mati (disabled) & aksi bahaya (danger) tetap dibedakan. */
.ctxmenu { position: fixed; z-index: 9999; max-width: min(94vw, 560px); padding: 8px 6px; border-radius: 14px; background: var(--bg-2, #1d1e24); border: 1px solid rgba(255,255,255,.08); box-shadow: 0 10px 30px rgba(0,0,0,.5); display: flex; gap: 2px; overflow-x: auto; overflow-y: hidden; -webkit-overflow-scrolling: touch; scroll-snap-type: x proximity; scrollbar-width: none; }
.ctxmenu::-webkit-scrollbar { display: none; }
.ctxitem { flex: none; display: flex; flex-direction: column; align-items: center; justify-content: center; gap: 5px; min-width: calc(64px * var(--ui-k)); max-width: calc(84px * var(--ui-k)); padding: 6px 6px 4px; border: 0; border-radius: 10px; background: transparent; color: var(--text-1, #ECEDEE); font: inherit; scroll-snap-align: start; cursor: pointer; }
.ctxitem-ic { display: grid; place-items: center; width: calc(34px * var(--ui-k)); height: calc(34px * var(--ui-k)); border-radius: 50%; background: rgba(255,255,255,.06); border: 1px solid rgba(255,255,255,.09); color: var(--text-1, #ECEDEE); }
.ctxitem-t { font-size: calc(10.5px * var(--ui-k)); font-weight: 600; line-height: 1.15; text-align: center; max-width: calc(80px * var(--ui-k)); overflow: hidden; display: -webkit-box; -webkit-line-clamp: 2; -webkit-box-orient: vertical; }
.ctxitem:disabled { opacity: .45; cursor: default; }
.ctxitem:not(:disabled):hover, .ctxitem:not(:disabled):active { background: rgba(255,255,255,.08); }
.ctxitem.danger { color: #ff7a76; }
.ctxitem.danger .ctxitem-ic { color: #ff7a76; border-color: rgba(255,122,118,.4); }
.ctxitem.danger:not(:disabled):hover { background: rgba(255,90,80,.12); }

/* ===== R106: penanda "menu ini punya siapa" — cincin di kartu/baris ASAL +
   panah di tepi menu yang menunjuknya (keluhan staf: "kadang kami bingung
   pop up menu right click punya foto/video yang mana — feel connected").
   Cincin: kotak fixed persis di atas item asal (dipasang ContextMenu sejak
   buka). Panah: segitiga 14×8 menempel di tepi atas (menu di bawah item,
   .atas) atau tepi bawah (menu di atas item, .bawah) badan menu — z 10000
   di atas menu (9999) supaya garis tepi menu terputus rapi di pangkalnya;
   warna isi = latar menu supaya terlihat satu kesatuan. */
.ctx-anchor { position: fixed; z-index: 9998; pointer-events: none; border-radius: 12px; box-shadow: 0 0 0 2.5px var(--accent, #FF4D00), 0 0 0 6.5px rgba(255, 77, 0, .28), 0 0 18px rgba(255, 77, 0, .3); animation: slFade .12s ease-out; }
.ctx-arrow { position: fixed; z-index: 10000; width: 0; height: 0; border-left: 7px solid transparent; border-right: 7px solid transparent; pointer-events: none; }
.ctx-arrow.atas { border-bottom: 8px solid var(--bg-2, #1d1e24); }
.ctx-arrow.bawah { border-top: 8px solid var(--bg-2, #1d1e24); }

/* ===== R107 (permintaan staf 2026-12-02) — KEPALA GALERI SATU KARTU PIL
   MELAYANG BERKACA + FOKUS QUICK LOOK + rapi-rapi kecil =====
   (A) KEPALA BERKELOMPOK: tab galeri, baris project/nama project, baris
       jumlah item, kepadatan kisi sampai pilihan tampilan Rincian digabung
       jadi SATU kartu kaca (pola pil navigasi: blur latar + tepi melengkung)
       yang MELAYANG DI DEPAN isi — konten yang digulir LEWAT DI BAWAH kaca
       kartu (jarak atas diberikan VirtualGrid topPad / padding .tscroll &
       .dscroll dari layar). Mode folder (.fm): kartu statis di alur. */
.gal-wrap { position: relative; flex: 1; min-height: 0; display: flex; flex-direction: column; }
/* R108 (permintaan staf): kartu pil kepala SEND-TO-BACK saat kartu Detail
   terbuka — z-index turun 60 -> 45, DI BAWAH .modal (z 50): dulu kaca pil
   menutupi tombol tutup kartu Detail. Tetap DI ATAS isi galeri, pil navigasi
   (z 10) & bilah pilih (z 11); Quick Look (kain z 70, kartu z 80), keyboard
   (z 90) & menu konteks (z 9999) tetap DI ATAS kartu pil. */
.ghead { position: absolute; top: 0; left: 0; right: 0; z-index: 45; padding: 8px 8px 0; pointer-events: none; }
.gal-wrap.fm .ghead { position: static; padding: 8px; pointer-events: auto; } /* mode folder: kartu biasa, tak melayang */
.ghead-card { pointer-events: auto; border-radius: 18px; background: color-mix(in srgb, var(--surface) 82%, transparent); -webkit-backdrop-filter: blur(16px) saturate(1.35); backdrop-filter: blur(16px) saturate(1.35); border: 1px solid var(--line); box-shadow: 0 12px 30px rgba(0,0,0,.34), 0 2px 8px rgba(0,0,0,.2); overflow: hidden; }
.ghead-card .tabs, .ghead-card .chips-row, .ghead-card .fbar, .ghead-card .gsearch, .ghead-card .dup-banner { background: transparent; border-bottom: 1px solid var(--line); }
.ghead-card .tabs { padding: 0 6px; }
.ghead-card .chips-row, .ghead-card .fbar, .ghead-card .gsearch, .ghead-card .dup-banner { padding-left: 10px; padding-right: 10px; }
/* (B) FOKUS QUICK LOOK: saat kartu Quick Look terbuka, SELURUH isi galeri di
       belakangnya di-BLUR + digelapkan kain .ql-scrim — menu klik-kanan
       tidak bisa muncul dari gestur tahan-lama (tertutup kain), kartu
       pratinjau tak terganggu apa pun. */
.ql-scrim { position: absolute; inset: 0; z-index: 70; background: rgba(8,8,12,.44); animation: slFade .12s ease-out; }
.gal-wrap[data-ql='1'] > :not(.modal):not(.ql-scrim) { filter: blur(6px) saturate(.92); pointer-events: none; }

/* ===== rilis 18: Mode PRO — panel, bingkai, pemantauan ===== */

/* Tombol PRO di pojok kiri atas pratinjau */
/* R103: PRO + ikon offline sejajar — pembungkus kiri-atas pratinjau (prochip kini statis di dalamnya) */
.chips-topleft { position: absolute; top: 12px; left: 12px; display: flex; align-items: center; gap: 8px; z-index: 4; }
.prochip { position: static; display: inline-flex; align-items: center; gap: 6px; min-height: 32px; padding: 0 14px; border-radius: 999px; background: rgba(0,0,0,.72); color: #fff; font-size: 12px; font-weight: 800; letter-spacing: .08em; z-index: 4; border: 1px solid rgba(255,255,255,.18); animation: slDrop .24s ease-out; }

/* Histogram mini di bawah tombol PRO */
.histchip { position: absolute; top: 52px; left: 12px; width: 108px; height: 44px; border-radius: 8px; background: rgba(0,0,0,.6); border: 1px solid rgba(255,255,255,.18); z-index: 4; pointer-events: none; }
.preview.with-hist .draft-banner { top: 104px; } /* jangan menabrak histogram */

/* Gaya grid tambahan */
.grid-ov.golden { background:
  linear-gradient(to right, transparent calc(38.2% - .5px), rgba(255,215,120,.5) calc(38.2% - .5px) calc(38.2% + .5px), transparent calc(38.2% + .5px) calc(61.8% - .5px), rgba(255,215,120,.5) calc(61.8% - .5px) calc(61.8% + .5px), transparent calc(61.8% + .5px)),
  linear-gradient(to bottom, transparent calc(38.2% - .5px), rgba(255,215,120,.5) calc(38.2% - .5px) calc(38.2% + .5px), transparent calc(38.2% + .5px) calc(61.8% - .5px), rgba(255,215,120,.5) calc(61.8% - .5px) calc(61.8% + .5px), transparent calc(61.8% + .5px)); }
.grid-ov.center { background:
  linear-gradient(to right, transparent calc(50% - .5px), rgba(255,255,255,.45) calc(50% - .5px) calc(50% + .5px), transparent calc(50% + .5px)),
  linear-gradient(to bottom, transparent calc(50% - .5px), rgba(255,255,255,.45) calc(50% - .5px) calc(50% + .5px), transparent calc(50% + .5px)),
  radial-gradient(circle at 50% 50%, transparent 46px, rgba(255,255,255,.35) 46px 47.5px, transparent 48px); }

/* Waterpas */
.levelov { position: absolute; inset: 0; pointer-events: none; z-index: 3; }
.levelline { position: absolute; left: 0; right: 0; top: 50%; height: 0; border-top: 1.5px solid #4ade80; transition: border-color .2s ease, transform .12s ease-out; }
.lvlbadge { position: absolute; top: calc(50% + 14px); left: 50%; transform: translateX(-50%); font-size: 12px; font-weight: 800; color: #4ade80; text-shadow: 0 1px 3px rgba(0,0,0,.8); }
.lvlhint { position: absolute; top: calc(50% - 30px); left: 50%; transform: translateX(-50%); font-size: 11px; color: rgba(255,255,255,.85); background: rgba(0,0,0,.6); padding: 3px 10px; border-radius: 999px; white-space: nowrap; }

/* Bingkai rasio — pas-di-kontainer (portrait dibatasi lebar, landscape dibatasi tinggi) */
.aspectov { position: absolute; inset: 0; overflow: hidden; pointer-events: none; z-index: 3; display: grid; place-items: center; }
.aspectov .aframe { position: relative; max-width: 100%; max-height: 100%; border: 1.5px solid rgba(255,255,255,.92); box-shadow: 0 0 0 9999px rgba(0,0,0,.35); }
@media (orientation: portrait) {
  .aspectov .aframe { width: 100%; height: auto; }
}
@media (orientation: landscape) {
  .aspectov .aframe { height: 100%; width: auto; }
}
.aspectov .aframe.a43 { aspect-ratio: 4 / 3; }
.aspectov .aframe.a169 { aspect-ratio: 16 / 9; }
.aspectov .aframe.a11 { aspect-ratio: 1 / 1; }
.aspectov .aframe::before, .aspectov .aframe::after { content: ''; position: absolute; width: 14px; height: 14px; border: 2px solid rgba(255,255,255,.95); }
.aspectov .aframe::before { top: -2px; left: -2px; border-right: 0; border-bottom: 0; }
.aspectov .aframe::after { bottom: -2px; right: -2px; border-left: 0; border-top: 0; }

/* Focus peaking (kanvas resolusi rendah, tampil blok — ciri khas kamera pro) */
.peakov { position: absolute; inset: 0; width: 100%; height: 100%; pointer-events: none; z-index: 2; opacity: 0; image-rendering: pixelated; }
.peakov.on { opacity: 1; }

/* ===== R82-apk Tahap 9: gaya kamera One UI (bersih) ===== */
/* Mode FOTO/VIDEO jadi teks polos terang (terpilih) / redup — tanpa pil gelap */
.cam:not(.cam-land) .modepill { top: auto; bottom: 10px; background: transparent; border: none; }
.modepill { background: transparent; border: none; box-shadow: none; }
.modepill button { color: rgba(255,255,255,.55); background: none; text-shadow: 0 1px 6px rgba(0,0,0,.8); }
.modepill button.sel { color: #fff; background: none; text-shadow: 0 1px 6px rgba(0,0,0,.8); }
.preview .draft-banner { top: 12px; } /* modepill pindah bawah — banner kembali atas */
/* Rana putih ala kamera bawaan (ring + inti putih) */
.shutter { border-color: rgba(255,255,255,.92); }
.shutter::after { background: rgba(255,255,255,.95); }
.shutter.vid::after { background: #e5484d; }
.shutter.rec::after { border-radius: 10px; background: #e5484d; transform: scale(.6); }
/* Pil zoom cepat 1×/2× */
.zoompills { display: flex; gap: 10px; }
.zoompills button { min-width: 42px; min-height: 42px; padding: 0 10px; border-radius: 999px; background: rgba(0,0,0,.55); border: 1px solid rgba(255,255,255,.18); color: rgba(255,255,255,.85); font-size: 13px; font-weight: 800; }
.zoompills button.sel { background: rgba(255,255,255,.92); border-color: transparent; color: #111; }

/* Hitung mundur timer */
.cdov { position: absolute; inset: 0; display: flex; flex-direction: column; align-items: center; justify-content: center; gap: 10px; z-index: 6; pointer-events: none; background: rgba(0,0,0,.18); }
.cdnum { font-size: 96px; font-weight: 800; color: #fff; line-height: 1; text-shadow: 0 4px 24px rgba(0,0,0,.6); animation: slPop .5s cubic-bezier(.2,.8,.3,1); }
.cdhint { font-size: 13px; color: rgba(255,255,255,.9); background: rgba(0,0,0,.55); padding: 4px 12px; border-radius: 999px; }

/* Cip timer di atas rana */
.timerchip { display: inline-flex; align-items: center; gap: 5px; min-height: 26px; padding: 0 10px; border-radius: 999px; background: rgba(0,0,0,.6); color: #fff; font-size: 12px; font-weight: 700; border: 1px solid rgba(255,255,255,.25); cursor: pointer; }

/* Panel PRO */
.prosheet { max-width: 620px; }
.prohead { display: flex; align-items: center; justify-content: space-between; gap: 10px; margin-bottom: 6px; }
.prohead h2 { display: flex; align-items: center; gap: 8px; margin: 0; }
.prorow { padding: 7px 0; border-bottom: 1px solid var(--line); }
.prorow:last-of-type { border-bottom: 0; }
.prolabel { display: flex; align-items: center; gap: 8px; font-size: var(--fs-s); font-weight: 600; margin-bottom: 6px; }
.proctl { display: flex; align-items: center; gap: 10px; }
.proctl input[type='range'] { flex: 1; min-width: 0; accent-color: var(--accent); }
.prores { font-size: 11px; font-weight: 700; padding: 2px 8px; border-radius: 999px; border: 1px solid var(--line); color: var(--text-2); }
.prores.applied { color: var(--ok); border-color: var(--ok); }
.prores.rejected { color: var(--err); border-color: var(--err); }
.prores.unsupported { color: var(--warn); border-color: var(--warn); }

/* Slider di panel PRO */
input[type='range'] { accent-color: var(--accent); }
/* ===== R18b: Album berbagi + tag momen + filter lokasi ===== */
/* (Blok idempoten — hanya ditambahkan sekali oleh blok kirim-an R18b.) */

/* Baris album di modal kelola */
.albrow { padding: 12px 0; border-bottom: 1px solid var(--line); }
.albrow:last-of-type { border-bottom: 0; }
.albhead { display: flex; align-items: center; justify-content: space-between; gap: 8px; flex-wrap: wrap; }
.albhead b { word-break: break-word; }
.albmeta { font-size: var(--fs-s); color: var(--text-2); margin-top: 2px; }
.albbtns { margin-top: 8px; }
.albbtns .btn { min-height: 30px; padding: 4px 10px; font-size: var(--fs-s); }
.btn.sm { min-height: 30px; padding: 4px 10px; font-size: var(--fs-s); }

/* Kartu QR — wajib latar terang agar terbaca pemindai */
.albqrwrap { display: flex; justify-content: center; margin-top: 12px; }
.albqr { background: #fff; border-radius: 10px; box-shadow: 0 2px 12px rgba(0,0,0,.25); display: block; }
.albcode { margin-top: 8px; font-family: var(--mono, monospace); font-size: 12px; word-break: break-all; text-align: center; color: var(--text-2); user-select: all; padding: 8px; border: 1px dashed var(--line); border-radius: 8px; }
.alb-sheet { max-width: 560px; }

/* Chip tag momen video */
.momchips { display: flex; flex-wrap: wrap; gap: 6px; }
.momchip { display: inline-flex; align-items: center; border: 1px solid var(--line); border-radius: 999px; overflow: hidden; background: var(--bg-2, rgba(255,255,255,.06)); }
.momjump { border: 0; background: transparent; color: inherit; padding: 4px 10px; font-size: var(--fs-s); font-weight: 600; cursor: pointer; }
.momjump:active { opacity: .6; }
.momdel { border: 0; background: transparent; color: var(--text-2); padding: 4px 8px; font-size: 15px; line-height: 1; cursor: pointer; border-left: 1px solid var(--line); }
.momdel:hover { color: var(--err); }

/* ===== R19: Studio video + tema kamera ===== */
/* (Blok idempoten — hanya ditambahkan sekali oleh blok kirim-an R19.) */

/* --- Strip film (FrameStrip) --- */
.fstrip-head { display: flex; align-items: baseline; gap: 8px; margin-bottom: 6px; flex-wrap: wrap; }
.fstrip-head b { font-size: var(--fs-s); }
.fstrip-row { overflow-x: auto; padding-bottom: 6px; scrollbar-width: thin; }
.fstrip-inner { position: relative; display: flex; gap: 4px; width: max-content; }
.fsthumb { flex: none; width: 84px; border-radius: 8px; overflow: hidden; border: 2px solid var(--line); background: var(--surface-2); padding: 0; }
.fsthumb img { display: block; width: 100%; aspect-ratio: 16/10; object-fit: cover; background: #000; }
.fsthumb span { display: block; font-size: 10px; color: var(--text-2); padding: 2px 4px; text-align: center; font-variant-numeric: tabular-nums; }
.fsthumb.on { border-color: var(--accent); }
.fsthumb.on span { color: var(--accent); font-weight: 700; }
.fsph { position: absolute; top: 0; bottom: 18px; width: 2px; background: #e5484d; z-index: 2; pointer-events: none; box-shadow: 0 0 5px rgba(229,72,77,.9); }
.fsskel { flex: none; height: 74px; border-radius: 8px; background: linear-gradient(100deg, var(--surface-2) 40%, var(--surface) 50%, var(--surface-2) 60%); background-size: 200% 100%; animation: fssk 1.2s infinite; }
@keyframes fssk { to { background-position: -200% 0; } }
.fs-step { display: flex; align-items: center; gap: 6px; margin: 8px 0 10px; }
.fs-step .fscur { flex: 1; text-align: center; font-weight: 700; font-variant-numeric: tabular-nums; font-size: var(--fs-s); }
.fs-step button { min-height: 36px; min-width: 54px; padding: 0 10px; border: 1px solid var(--line); border-radius: var(--r-s); background: var(--surface-2); font-variant-numeric: tabular-nums; font-size: var(--fs-s); }
.fscur2 { min-width: 64px; text-align: center; font-weight: 700; font-variant-numeric: tabular-nums; border: 1px solid var(--line); border-radius: var(--r-s); padding: 7px 8px; background: var(--surface-2); font-size: var(--fs-s); }

/* --- Panel potong video --- */
.trimrow { display: flex; align-items: center; gap: 6px; margin-top: 8px; flex-wrap: wrap; }
.trimrow .trimlab { width: 52px; font-size: var(--fs-xs); color: var(--text-2); text-transform: uppercase; letter-spacing: .06em; }
.trimrow > button:not(.btn) { min-height: 36px; min-width: 48px; padding: 0 10px; border: 1px solid var(--line); border-radius: var(--r-s); background: var(--surface-2); font-variant-numeric: tabular-nums; font-size: var(--fs-s); }
.trimwarn { font-size: var(--fs-xs); color: var(--text-2); border-left: 3px solid var(--warn); padding: 4px 0 4px 10px; margin-top: 10px; }

/* --- Tema tampilan kamera (kosmetik; FOCAS = bawaan, tanpa override) --- */
/* Minimal: ala kamera iPhone — bilah mengapung gelap, rana putih. */
.cam[data-camtheme='minimal'] .controls { margin: 0 10px 10px; border-radius: 18px; background: rgba(12,12,12,.94); border: 1px solid rgba(255,255,255,.16); }
.cam[data-camtheme='minimal'] .infobar { background: rgba(12,12,12,.94); }
.cam[data-camtheme='minimal'] .shutter { border: 3px solid #fff; }
.cam[data-camtheme='minimal'] .shutter::after { background: #fff; }
.cam[data-camtheme='minimal'] .shutter.vid::after { background: #e5484d; }
.cam[data-camtheme='minimal'] .shutter.rec { border-color: #e5484d; }
.cam[data-camtheme='minimal'] .modepill { background: rgba(0,0,0,.5); border-color: rgba(255,255,255,.32); }
.cam[data-camtheme='minimal'] .modepill button { min-height: 30px; padding: 0 14px; font-weight: 600; }
/* DSLR: ala LCD kamera — huruf monospace amber di panel gelap. */
.cam[data-camtheme='dslr'] .modepill { border-radius: 6px; }
.cam[data-camtheme='dslr'] .modepill button { font-family: var(--mono, monospace); letter-spacing: .1em; }
.cam[data-camtheme='dslr'] .recpill { border-radius: 6px; font-family: var(--mono, monospace); }
.cam[data-camtheme='dslr'] .infobar { background: #101010; font-family: var(--mono, monospace); color: #ffb454; }
.cam[data-camtheme='dslr'] .infobar b { color: #ffd9a0; }
.cam[data-camtheme='dslr'] .controls { border-top: 2px solid #ffb454; }
.cam[data-camtheme='dslr'] .shutter { border: 5px solid #ffb454; }
/* Lumix: aksen biru camcorder klasik. */
.cam[data-camtheme='lumix'] { --accent: #4CC2FF; --accent-fill: #4CC2FF; --on-accent: #04263C; }
.cam[data-camtheme='lumix'] .controls { background: #10141A; border-top: 1px solid #24425C; }
.cam[data-camtheme='lumix'] .infobar { background: #10141A; }
.cam[data-camtheme='lumix'] .shutter::after { background: #4CC2FF; }
.cam[data-camtheme='lumix'] .brand i { background: #4CC2FF; }

/* ===== R20: Suara & audio ===== */
/* (Blok idempoten — hanya ditambahkan sekali oleh blok kirim-an R20.) */

/* Kartu audio di kisi galeri (tanpa thumbnail — permukaan kalem + tanda nada) */
.cell.audcell { background: linear-gradient(160deg, var(--surface-2), var(--surface)); }
.audmark { position: absolute; left: 50%; top: 50%; transform: translate(-50%, -50%); font-size: 26px; line-height: 1; color: var(--text-2); pointer-events: none; opacity: .92; }

/* Pemutar audio di modal Detail */
.daud { width: 100%; margin: 6px 0 2px; }

/* Pemutar audio di layar Beri nama */
.rev-media audio { width: 100%; }

/* Modal perekam audio */
.arec { display: flex; flex-direction: column; align-items: center; gap: 12px; margin-top: 12px; }
.arec-time { display: flex; align-items: center; gap: 10px; font-size: 34px; font-weight: 700; font-variant-numeric: tabular-nums; letter-spacing: .04em; }
.arec-dot { width: 12px; height: 12px; border-radius: 50%; background: #e5484d; animation: arecblink 1.1s infinite; }
@keyframes arecblink { 50% { opacity: .25; } }
.arec-btn { width: 78px; height: 78px; border-radius: 50%; border: 0; background: var(--accent); color: var(--on-accent); display: inline-flex; align-items: center; justify-content: center; cursor: pointer; transition: transform .08s; }
.arec-btn:active { transform: scale(.94); }
.arec-btn.stop { width: 64px; height: 64px; background: #e5484d; color: #fff; }
.arec-prev { width: 100%; }

/* ===== R22: folder galeri (mode Folder) ===== */
/* (Blok idempoten — hanya ditambahkan sekali oleh blok kirim-an R22.) */

/* Breadcrumb lokasi folder */
.fbrowse { padding: 8px 12px 0; }
.fcrumbs { display: flex; align-items: center; flex-wrap: wrap; gap: 2px; min-height: 34px; }
.fcrumbseg { display: inline-flex; align-items: center; gap: 2px; min-width: 0; }
.fcrumb { min-height: calc(30px * var(--ui-k)); padding: 0 8px; border-radius: var(--r-m); font-size: var(--fs-s); font-weight: 600; color: var(--text-2); max-width: 40vw; overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
.fcrumb:active { background: var(--line); }
.fcrumb.cur { color: var(--text); font-weight: 700; }
.fsep { color: var(--text-3); display: inline-flex; }

/* Kisi kartu folder — R57: kartu MENDATAR, minmax lebih lebar supaya nama
   + jumlah item muat satu baris di samping ikon. */
.fgrid { display: grid; grid-template-columns: repeat(auto-fill, minmax(196px, 1fr)); gap: 8px; margin-top: 8px; }
.fcard { border: 1px solid var(--line); border-radius: var(--r-m); background: var(--surface); display: flex; flex-direction: column; overflow: hidden; }
/* R57 (permintaan staf iPhone SE): nama & jumlah item di KANAN ikon folder,
   satu baris + elipsis (…) bila melebihi lebar kartu. */
.fcard-main { padding: 10px; display: flex; flex-direction: row; align-items: center; gap: 10px; min-height: 0; color: var(--text); text-align: left; }
.fcard-main:active { background: var(--surface-2); }
.ftxt { flex: 1; min-width: 0; display: flex; flex-direction: column; gap: 2px; }
.fname { font-weight: 700; font-size: var(--fs-s); white-space: nowrap; overflow: hidden; text-overflow: ellipsis; }
.fmeta { font-size: var(--fs-xs); color: var(--text-2); white-space: nowrap; overflow: hidden; text-overflow: ellipsis; }
.fbtns { display: flex; border-top: 1px solid var(--line); }
.fbtns .icon-btn { flex: 1; width: auto; height: 38px; border-radius: 0; }

/* Slider kepadatan kisi */
.fslider { display: flex; align-items: center; gap: 10px; }
.fslider input[type='range'] { flex: 1; accent-color: var(--accent); }
.fcolnum { min-width: 34px; text-align: center; font-variant-numeric: tabular-nums; }
/* ===== R23: salin/tempel fisik + tarik-lepas ===== */
/* (Blok idempoten — hanya ditambahkan sekali oleh blok kirim-an R23.) */

/* Pembungkus sel foto (titik tekan untuk menyeret — hanya aktif di mode Folder) */
.celldragwrap { width: 100%; height: 100%; }

/* Selama menyeret: foto di bawah jari tidak bisa diklik/di-hover */
body.r23-dragging { user-select: none; -webkit-user-select: none; }
body.r23-dragging .cell { pointer-events: none; }

/* Hantu seret yang mengikuti jari/kursor */
.r23-dragghost { position: fixed; left: 0; top: 0; z-index: 70; pointer-events: none; display: inline-flex; align-items: center; gap: 6px; padding: 7px 12px; border-radius: 999px; background: var(--accent); color: var(--on-accent); font-size: var(--fs-s); font-weight: 700; box-shadow: 0 8px 22px rgba(0,0,0,.35); opacity: .95; will-change: transform; }

/* Titik jatuh: kartu folder + remah jalur (breadcrumb) */
.drop-hint { outline: 2px dashed var(--accent); outline-offset: -2px; }
.drop-over { outline: 2px solid var(--accent); outline-offset: -2px; background: var(--surface-2); }
.fcrumb.drop-over { background: var(--accent); color: var(--on-accent); }

/* Chip papan salin melayang (kanan bawah) */
.r23-clipchip { position: fixed; right: 12px; bottom: calc(78px + var(--safe-b, 0px)); z-index: 40; display: flex; align-items: center; gap: 8px; padding: 8px 10px; border-radius: var(--r-m); background: var(--surface); border: 1px solid var(--line); box-shadow: 0 8px 24px rgba(0,0,0,.3); max-width: min(92vw, 340px); }
.r23-clipinfo { display: flex; flex-direction: column; min-width: 0; line-height: 1.25; }
.r23-clipinfo b { font-size: var(--fs-s); }
.r23-clipdest { font-size: var(--fs-xs); color: var(--text-2); overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
/* ===== R24: potong latar (cutout AI di perangkat) ===== */
/* (Blok idempoten — hanya ditambahkan sekali oleh blok kirim-an R24 BLOK 2.) */

/* Chip pilihan model yang sedang tidak tersedia (cth. BiRefNet tanpa WebGPU) */
.chip:disabled { opacity: .45; cursor: not-allowed; }

/* ===== R29: overhau UI/UX seluler ===== */
/* (1) Baris atas galeri lebih ringkas di HP — foto tidak terdesak ke bawah.
      R48: tinggi tombol/chip sekarang mengikuti skala tampilan (var --ui-k). */
@media (max-width: 959.98px) {
  .chips-row { padding: 5px 10px; gap: 5px; }
  .chips-row .chip { min-height: calc(28px * var(--ui-k)); padding: 0 8px; font-size: 11.5px; gap: 4px; }
  .tabs button { min-height: calc(38px * var(--ui-k)); padding: 0 11px; font-size: var(--fs-xs); }
  .gsearch { padding: 6px 10px; }
  .fbar { padding: 5px 10px; }
  .fbar .btn { min-height: calc(38px * var(--ui-k)); padding: 0 10px; }
  .fgrid { grid-template-columns: repeat(auto-fill, minmax(168px, 1fr)); gap: 6px; }
  .fcard-main { padding: 8px; gap: 8px; }
  .empty { padding: 22px 12px; }
}

/* (2) Folder sebagai baris ringkas ala Explorer/Finder */
.frows { display: flex; flex-direction: column; margin-top: 6px; border-top: 1px solid var(--line); }
.frow { display: flex; align-items: center; border-bottom: 1px solid var(--line); }
.frow.drop-hint { outline: 2px dashed var(--accent); outline-offset: -2px; }
.frow.drop-over { outline: 2px solid var(--accent); outline-offset: -2px; background: var(--surface-2); }
.frow-main { flex: 1; min-width: 0; display: flex; align-items: center; gap: 8px; min-height: 44px; padding: 0 4px 0 2px; text-align: left; color: var(--text); }
.frow-main:active { background: var(--surface-2); }
.frow-name { font-weight: 600; font-size: var(--fs-s); overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
.frow-meta { font-size: var(--fs-xs); color: var(--text-2); white-space: nowrap; }
.frow-chev { color: var(--text-3); flex: none; }
.frow .icon-btn { width: 36px; height: 38px; flex: none; color: var(--text-2); }

/* (3) Dialog ringkas di tengah (pengganti alert/confirm browser + modal form kecil) */
.dlg-modal { align-items: center; justify-content: center; padding: 22px; }
.dlg-modal .sheet.dlg { width: auto; min-width: min(92vw, 330px); max-width: 430px; max-height: 84dvh; padding: 16px; border-radius: var(--r-m); }
@media (min-width: 960px) { .dlg-modal .sheet.dlg { animation: slPop .22s cubic-bezier(.2, .8, .3, 1); } }
.dlg .chip { min-height: 27px; padding: 0 8px; font-size: 11.5px; }
.dlg-card { width: min(92vw, 380px); background: var(--surface); border: 1px solid var(--line); border-radius: 16px; padding: 18px 16px 14px; box-shadow: 0 18px 50px rgba(0,0,0,.45); animation: slPop .2s cubic-bezier(.2, .8, .3, 1); }
.dlg-title { font-size: var(--fs-m); font-weight: 800; margin: 0 0 6px; }
.dlg-msg { font-size: var(--fs-s); color: var(--text-2); margin: 0 0 14px; white-space: pre-line; line-height: 1.5; }
.dlg-input { margin-bottom: 14px; }
.dlg-btns { display: flex; gap: 8px; }
.dlg-btns .btn { flex: 1; min-height: calc(42px * var(--ui-k)); }
.dlg-btns .btn.dlg-danger { background: #e5484d; color: #fff; border-color: transparent; font-weight: 700; }

/* (4) Navigasi bawah 4 tombol (HP/tablet) — PC tetap Sidebar. R48: Pengaturan
   pindah ke sheet Lainnya (menu jarang dipakai); tombol lebih tinggi & teks
   label lebih besar, semuanya ikut skala tampilan. */
/* R103: PILL NAVIGASI MENGAMBANG 5 TOMBOL (Galeri · Project · Kamera (tengah)
   · Pengaturan · WorkSpace) — melayang di atas konten.
   R104 (permintaan pengguna): .bnav-space DIHAPUS — dulu ia tampak sebagai
   "layer kotak hitam" permanen di bawah pil karena berada DI LUAR kontainer
   gulir layar. Kini konten mengalir sampai tepi bawah layar dan TERLIHAT di
   balik pil transparan; jarak agar konten terakhir tidak tertutup pil diberikan
   lewat padding-bottom kontainer gulir (aturan @media di bawah) — area gelap
   (latar aplikasi) baru TERLIHAT saat gulir mentok ke paling bawah. */
.app { --bnav-h: calc(62px * var(--ui-k)); }
.bnav { position: fixed; left: 14px; right: 14px; bottom: calc(12px + var(--safe-b)); display: flex; align-items: stretch; min-height: var(--bnav-h); padding: 6px 8px; background: var(--surface); background: color-mix(in srgb, var(--surface) 84%, transparent); -webkit-backdrop-filter: blur(16px) saturate(1.35); backdrop-filter: blur(16px) saturate(1.35); border: 1px solid var(--line); border-radius: 999px; box-shadow: 0 14px 34px rgba(0,0,0,.42), 0 2px 8px rgba(0,0,0,.24); z-index: var(--z-bar); }
.bnav-item { flex: 1; min-width: 0; display: flex; flex-direction: column; align-items: center; justify-content: center; gap: 2px; color: var(--text-2); font-size: calc(11px * var(--ui-k)); font-weight: 600; border-radius: calc(20px * var(--ui-k)); padding: 4px 0; }
.bnav-item .bnav-ic { display: grid; place-items: center; min-height: calc(26px * var(--ui-k)); }
.bnav-item.sel { color: var(--accent); }
.bnav-item:active { background: var(--line); }
/* tombol KAMERA (tengah) — lingkaran menonjol ke atas pil, ala menu apung */
.bnav-item.cam .bnav-ic { width: calc(52px * var(--ui-k)); height: calc(52px * var(--ui-k)); margin-top: calc(-22px * var(--ui-k)); border-radius: 50%; background: var(--accent); color: var(--on-accent); border: 4px solid var(--surface); box-shadow: 0 8px 20px rgba(0,0,0,.35); }
.bnav-item.cam.sel .bnav-ic { color: #fff; }
/* penahan ruang pil (.bnav-space) DIHAPUS R104 — lihat komentar blok di atas */
/* R104: jarak bawah konten gulir (hanya HP/tablet <960px, saat pil tampil).
   Konten TETAP mengalir sampai tepi bawah layar (foto terlihat di balik pil);
   padding hanya menambah ruang Gulir di ujung — saat mentok, konten terakhir
   bisa naik di atas pil dan area gelap di bawahnya terlihat. */
@media (max-width: 959.98px) {
  .app:not(.camfull) .screen .scroll,
  .app:not(.camfull) .screen .vgrid,
  .app:not(.camfull) .screen .tscroll,
  .app:not(.camfull) .screen .dscroll { padding-bottom: calc(var(--bnav-h) + 34px + var(--safe-b)); }
}
@media (min-width: 960px) { .bnav { display: none; } }

/* Banner saran pasang-aplikasi (di atas navigasi bawah) */
.pwabanner { display: flex; align-items: center; gap: 10px; margin: 0 10px 6px; padding: 9px 12px; border-radius: var(--r-m); background: var(--surface-2); border: 1px solid var(--line); font-size: var(--fs-s); animation: slDrop .24s ease-out; }
.pwabanner .hint { margin: 0; }

/* (5) UI1: Lanskap HP — navigasi bawah TETAP tampil, tapi ramping & ikon-saja.
   Dulu: rail ikon 58px di sisi kiri (menu Lainnya jadi TAK TERJANGKAU —
   Pengaturan/Keluar/Periksa pembaruan hilang di lanskap — dan rail memakan
   lebar pratinjau). Kini: nav bawah setinggi ±46px penuh fungsi seperti di
   potret; label disembunyikan, item terpilih diberi garis aksen bawah ikon.
   Seluruh sisa tinggi layar tetap untuk konten. */
@media (orientation: landscape) and (max-width: 959.98px) {
  .app { flex-direction: column; padding-top: var(--safe-t); --bnav-h: calc(46px * var(--ui-k)); }
  .app .screen { min-width: 0; }
  .sidebar { display: none; }
  .bnav { min-height: var(--bnav-h); padding: 3px 8px; bottom: calc(8px + var(--safe-b)); }
  .bnav-item { flex-direction: row; align-items: center; justify-content: center; gap: 7px; padding: 0 14px; }
  .bnav-item .bnav-ic { min-height: 22px; }
  .bnav-item.cam .bnav-ic { width: calc(32px * var(--ui-k)); height: calc(32px * var(--ui-k)); margin-top: 0; border-width: 0; box-shadow: 0 4px 12px rgba(0,0,0,.3); }
  .bnav-item > span:not(.bnav-ic) { display: none; }
  .bnav-item.sel .bnav-ic { position: relative; }
  .bnav-item.sel .bnav-ic::after { content: ''; position: absolute; left: 50%; transform: translateX(-50%); bottom: -4px; width: 16px; height: 3px; border-radius: 2px; background: var(--accent); }
  /* R104: .bnav-space dihapus — jarak mentok via padding kontainer gulir */
  /* toast & chip papan-salin tidak menutupi pil melayang */
  .toast-wrap { bottom: calc(var(--bnav-h) + 18px + var(--safe-b)); }
  .r23-clipchip { bottom: calc(var(--bnav-h) + 82px + var(--safe-b, 0px)); }
  /* sheet tak lagi menempel dasar layar pendek — jadi kartu tengah yang bisa digulir */
  .modal { align-items: center; padding: 14px; }
  .modal .sheet { width: min(600px, 100%); border-radius: var(--r-m); }
}

/* (6) Rana kamera TEPAT di tengah (absolut) + thumbnail galeri lebih kecil */
.controls { display: flex; justify-content: space-between; position: relative; }
.shutter-wrap { position: absolute; left: 50%; bottom: 14px; transform: translateX(-50%); display: flex; flex-direction: column; align-items: center; gap: 8px; z-index: 2; }
@media (orientation: landscape) { .shutter-wrap { bottom: calc(10px + var(--safe-b)); } }
@media (min-width: 960px) { .shutter-wrap { bottom: 18px; } }
.thumb-btn { width: calc(40px * var(--ui-k)); height: calc(40px * var(--ui-k)); }

/* (7) Stepper kepadatan kisi (+/-) */
.colstep { display: inline-flex; align-items: center; border: 1px solid var(--line); border-radius: var(--r-m); overflow: hidden; background: var(--surface-2); }
.colstep button { min-width: calc(34px * var(--ui-k)); min-height: calc(34px * var(--ui-k)); font-size: 17px; font-weight: 700; color: var(--text-2); }
.colstep button:disabled { opacity: .35; }
.colstep .colstep-n { min-width: calc(42px * var(--ui-k)); min-height: calc(34px * var(--ui-k)); font-weight: 700; font-variant-numeric: tabular-nums; color: var(--text); border-left: 1px solid var(--line); border-right: 1px solid var(--line); }

/* (8) Mode tampilan Rincian (thumbnail besar + info per baris) */
.dscroll { flex: 1; min-height: 0; overflow-y: auto; -webkit-overflow-scrolling: touch; }
.drow { display: flex; align-items: center; gap: 12px; width: 100%; min-height: calc(74px * var(--ui-k)); padding: 8px 12px; border-bottom: 1px solid var(--line); text-align: left; }
.drow:active, .drow.drow-sel { background: var(--surface-2); }
.drow-thumb { width: calc(56px * var(--ui-k)); height: calc(56px * var(--ui-k)); border-radius: 8px; object-fit: cover; background: var(--surface-2); flex: none; display: block; }
.drow-ph { display: grid; place-items: center; color: var(--text-2); font-size: 20px; }
.drow-body { flex: 1; min-width: 0; display: flex; flex-direction: column; gap: 2px; }
.drow-name { font-size: var(--fs-s); font-weight: 700; overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
.drow-sub { font-size: var(--fs-xs); color: var(--text-2); overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
.drow .selcheck { position: static; flex: none; }
.drow .tchip { flex: none; }

/* (9) Toast & chip papan salin tidak menabrak pil + tombol kamera menonjol (R103) */
@media (max-width: 959.98px) and (orientation: portrait) {
  .toast-wrap { bottom: calc(var(--bnav-h, 62px) + 38px + var(--safe-b)); }
  .r23-clipchip { bottom: calc(var(--bnav-h, 62px) + 104px + var(--safe-b, 0px)); }
}


/* ---- R30: korpus teks OCR — tanda "terindeks" + panel/dialog terkait ---- */
.ocrmark { position: absolute; top: 6px; right: 6px; width: 22px; height: 22px; border-radius: 50%; background: rgba(0,0,0,.6); color: #fff; display: grid; place-items: center; font-size: 9px; font-weight: 700; letter-spacing: .2px; pointer-events: none; }
.ocr-ic { color: var(--text-2); vertical-align: -1px; margin-right: 3px; }
.ocr-chip { display: inline-flex; align-items: center; gap: 3px; font-size: var(--fs-xs); color: var(--text-2); border: 1px solid var(--line); border-radius: 999px; padding: 1px 7px; width: fit-content; margin-top: 3px; }
.ocr-saved { display: flex; align-items: center; gap: 6px; margin: 8px 0 0; font-size: var(--fs-xs); color: var(--ok); font-weight: 600; }
.ocr-saved svg { flex: none; }
/* ---- R31: indeks pHash — tanda foto kembar (badge xN, ikon, chip, panel) ---- */
.twinmark { position: absolute; top: 6px; left: 6px; min-width: 22px; height: 22px; padding: 0 5px; border-radius: 999px; background: var(--accent); color: #fff; display: grid; place-items: center; font-size: 9px; font-weight: 700; pointer-events: none; z-index: 2; }
.twin-ic { color: var(--text-2); vertical-align: -1px; margin-right: 3px; }
.twin-chip { display: inline-flex; align-items: center; gap: 3px; font-size: var(--fs-xs); color: var(--text-2); border: 1px solid var(--line); border-radius: 999px; padding: 1px 7px; width: fit-content; margin-top: 3px; }
.twin-peer { display: inline-block; font-size: var(--fs-xs); color: var(--text-2); border: 1px solid var(--line); border-radius: 999px; padding: 1px 7px; margin: 6px 4px 0 0; }


/* ---- R32: label pintar — chip & tag label (filter baris, detail, saran) ---- */
.sl-chip { display: inline-flex; align-items: center; gap: 3px; font-size: var(--fs-xs); color: var(--text-2); border: 1px solid var(--line); border-radius: 999px; padding: 1px 7px; width: fit-content; margin-top: 3px; }
.sl-row { display: flex; flex-wrap: wrap; gap: 6px; margin-top: 8px; }
.sl-tag { display: inline-flex; align-items: center; gap: 4px; font-size: var(--fs-xs); color: var(--text-2); background: var(--surface-2); border: 1px solid var(--line); border-radius: 999px; padding: 3px 9px; cursor: default; }
button.sl-tag { cursor: pointer; }
.sl-tag.sel, button.sl-tag.sel { border-color: var(--accent); color: var(--accent); font-weight: 600; }
.sl-sim { font-size: 10px; color: var(--text-2); font-variant-numeric: tabular-nums; }
.sl-tag.sel .sl-sim, button.sl-tag.sel .sl-sim { color: var(--accent); }
/* ================= R33: dasbor penyimpanan (rincian lokal) ================= */
.sd-list { margin-top: 10px; }
.sd-row { padding: 8px 0 12px; border-bottom: 1px solid var(--line); font-size: var(--fs-s); }
.sd-row:last-child { border: 0; }
.sd-l { display: inline-block; max-width: 58%; }
.sd-n { color: var(--text-2); margin-left: 8px; font-variant-numeric: tabular-nums; }
.sd-b { float: right; font-weight: 600; font-variant-numeric: tabular-nums; }
.sd-bar { height: 6px; border-radius: 3px; background: var(--line); overflow: hidden; margin-top: 6px; clear: both; }
.sd-bar i { display: block; height: 100%; background: var(--accent); transition: width .45s cubic-bezier(.2, .8, .3, 1); }

/* ================= R35: saklar modul AI (Pengaturan → Penyimpanan → Modul AI) ================= */
.ai-list { margin-top: 10px; }
.ai-row { display: flex; align-items: center; gap: 12px; padding: 10px 0; border-bottom: 1px solid var(--line); }
.ai-row:last-child { border: 0; }
.ai-txt { flex: 1; min-width: 0; display: flex; flex-direction: column; gap: 2px; }
.ai-txt b { font-size: var(--fs-s); }
.ai-desc { color: var(--text-2); font-size: var(--fs-xs); line-height: 1.45; }
.ai-row input[type='checkbox'] { flex: none; }


/* ===== R36: tombol tutup X + Esc global + ikon info ===== */
/* X bulat kanan-atas layar — untuk overlay TANPA tombol tutup sendiri
   (Detail foto/video/audio, Rekam audio, Urutkan). Selalu terlihat walau
   sheet digulir. Esc menutup overlay teratas (mesin di Dialog.tsx). */
.mx { position: fixed; top: calc(var(--safe-t) + 10px); right: 10px; z-index: 2; width: 40px; height: 40px; display: inline-flex; align-items: center; justify-content: center; border-radius: 50%; border: 1px solid rgba(255,255,255,.45); background: rgba(0,0,0,.62); color: #fff; font-size: 22px; line-height: 1; cursor: pointer; padding: 0; backdrop-filter: blur(3px); }
.mx:hover { background: rgba(0,0,0,.82); }
.mx:active { transform: scale(.94); }
/* X kecil di pojok kartu dialog (appAlert/appConfirm/appPrompt) */
.dlg-card { position: relative; }
.dlg-x { position: absolute; top: 8px; right: 8px; width: 30px; height: 30px; display: inline-flex; align-items: center; justify-content: center; border-radius: 50%; border: 0; background: transparent; color: var(--text-2); font-size: 18px; line-height: 1; cursor: pointer; padding: 0; }
.dlg-x:hover { background: var(--surface-2); color: var(--text); }
.dlg-title, .dlg-msg { padding-right: 26px; }
/* Ikon info — penjelasan panjang (>= 2 kalimat) ada di balik ikon ini */
.idot { display: inline-flex; align-items: center; justify-content: center; width: 20px; height: 20px; margin-left: 6px; border-radius: 50%; border: 1px solid var(--line); background: transparent; color: var(--text-2); cursor: pointer; padding: 0; vertical-align: -4px; }
.idot:hover { color: var(--accent); border-color: var(--accent); }


/* ---- R37: lanskap HP — rana & kontrol kamera pindah ke SISI KANAN ----
   Jempol kanan menggapai rana tanpa menutupi bidangan; tombol kamera jadi
   kolom pil di sisi dalam rana; tombol sekunder jadi pil kolom di kiri;
   bilah info langsing kembali tampil; banner menghindari kedua kolom.
   Hanya lanskap HP/tablet (lebar <960px) — potret & desktop tak berubah. */
@media (orientation: landscape) and (max-width: 959.98px) {
  .r37land { --r37-land: 1; } /* penanda build R37 (tak dipakai elemen mana pun) */
  /* wadah kontrol: selebar layar, anak diposisikan manual, ketukan tembus ke pratinjau */
  .cam .controls { left: 0; right: 0; top: 0; bottom: 0; display: block; padding: 0; background: none; border-top: 0; pointer-events: none; }
  .cam[data-camtheme='minimal'] .controls,
  .cam[data-camtheme='lumix'] .controls { margin: 0; border: 0; border-radius: 0; background: none; }
  .cam[data-camtheme='dslr'] .controls { border-top: 0; background: none; }
  /* tombol sekunder (galeri / daftar anak / remote) — pil kolom kiri-tengah */
  .cam .controls .side { position: absolute; left: calc(10px + env(safe-area-inset-left, 0px)); top: 50%; transform: translateY(-50%); flex-direction: column; justify-content: center; pointer-events: auto; background: rgba(0,0,0,.45); border-radius: 999px; padding: 7px 4px; }
  /* tombol kamera (lampu / grid / ganti kamera) — pil kolom di sisi dalam rana */
  .cam .controls .side.r { position: absolute; right: calc(112px + env(safe-area-inset-right, 0px)); top: 50%; transform: translateY(-50%); flex-direction: column; justify-content: center; pointer-events: auto; background: rgba(0,0,0,.45); border-radius: 999px; padding: 7px 4px; }
  /* rana: tepi kanan, tengah vertikal */
  .cam .shutter-wrap { position: absolute; left: auto; right: calc(12px + env(safe-area-inset-right, 0px)); top: 50%; bottom: auto; transform: translate(0, -50%); }
  /* bilah info kembali tampil (langsing) */
  .cam .infobar { display: flex; min-height: 24px; padding: 2px 12px calc(2px + var(--safe-b)); }
  /* banner menunggu-nama & anak-berikutnya menghindari kedua kolom */
  .cam .draft-banner, .cam .next-banner { left: 64px; right: 170px; }
}

/* ---- R39: editor foto lengkap (modal Sunting foto) ----
   Panggung pratinjau: kanvas + overlay pangkas interaktif (pointer = mouse &
   sentuh). Kotak pangkas = garis aksen + garis bantu sepertiga + 8 pegangan;
   luar kotak digelapkan lewat bayangan besar (satu div, tanpa 4 masker). */
.pe-stage { position: relative; width: 100%; margin-top: 10px; display: grid; place-items: center; background: #000; border-radius: var(--r-s); overflow: hidden; }
.pe-stage canvas { display: block; border-radius: var(--r-s); }
.pe-ov { position: absolute; touch-action: none; cursor: grab; }
.pe-ov:active { cursor: grabbing; }
.pe-mask { position: absolute; pointer-events: none; box-shadow: 0 0 0 9999px rgba(0,0,0,.55); }
.pe-rect { position: absolute; pointer-events: none; border: 1.5px solid var(--accent); }
.pe-gv, .pe-gh { position: absolute; background: rgba(255,255,255,.4); pointer-events: none; }
.pe-gv { top: 0; bottom: 0; width: 1px; } .pe-gh { left: 0; right: 0; height: 1px; }
.pe-h { position: absolute; width: 14px; height: 14px; background: #fff; border: 1.5px solid var(--accent); border-radius: 3px; box-sizing: border-box; pointer-events: none; }
.pe-h.nw, .pe-h.se { cursor: nwse-resize; } .pe-h.ne, .pe-h.sw { cursor: nesw-resize; }
.pe-h.n, .pe-h.s { cursor: ns-resize; } .pe-h.e, .pe-h.w { cursor: ew-resize; }
.pe-tag { position: absolute; left: 8px; top: 8px; background: rgba(0,0,0,.7); color: #fff; font-size: var(--fs-xs); font-weight: 700; letter-spacing: .08em; padding: 3px 9px; border-radius: 999px; }
.pe-lab { display: flex; justify-content: space-between; font-size: var(--fs-xs); color: var(--text-2); margin: 8px 0 2px; }
.pe-lab b { color: var(--text); }
.pe-rng { width: 100%; accent-color: var(--accent); margin: 0; }

/* ===================== R50: favorit + anti-dobel (idempoten) ===================== */
.starmark { position: absolute; top: 6px; right: 6px; width: 22px; height: 22px; border-radius: 999px; background: rgba(0,0,0,.55); color: #ffb400; display: grid; place-items: center; font-size: 12px; pointer-events: none; z-index: 2; }
.tstar { color: #ffb400; }
.dup-banner { display: flex; flex-wrap: wrap; align-items: center; gap: 8px; margin: 0 0 10px; padding: 8px 12px; border: 1px solid var(--accent); border-radius: var(--r-m); }
.dup-banner b { flex: 1 1 auto; }
.dup-banner .hint { flex-basis: 100%; margin: 0; }
.dup-modal { display: flex; flex-direction: column; gap: 8px; }
.dup-compare { display: flex; gap: 12px; }
.dup-side { flex: 1; min-width: 0; display: flex; flex-direction: column; gap: 6px; }
.dup-side img, .dup-peer img { width: 100%; border-radius: 8px; display: block; }
.dup-peer { margin-bottom: 8px; }
.dup-ph { display: grid; place-items: center; min-height: 90px; color: var(--text-2); }
@media (max-width: 640px) { .dup-compare { flex-direction: column; } }

/* ---- R51: peringatan kuota - meter kuning >= 80%, merah >= 95% (dasbor + tabel admin) ---- */
.meter.warn div { background: var(--warn); }
.meter.err div { background: var(--err); }

/* ===================== UI1 (v2.50): PC dirapikan + galeri ringkas =====================
   (A) PC (>=960px): konten tidak lagi melebar tak berbatas sampai tepi monitor —
       dibatasi 1120px & dipusatkan; isi gulir 1000px; pratinjau ulas lebih besar;
       saran pasang-PWA disembunyikan (itu untuk HP; di PC dia bisa muncul sebagai
       kartu nyempil di kanan). Sidebar dipoles: item terpilih diberi garis aksen. */
@media (min-width: 960px) {
  .screen { max-width: 1120px; margin-inline: auto; width: 100%; }
  .screen .scroll, .screen .tscroll, .screen .dscroll { width: 100%; max-width: 1000px; margin-inline: auto; }
  .screen .scroll { padding: 20px 24px 32px; }
  .rev-media img, .rev-media video { max-height: min(56dvh, 560px); }
  .pwabanner { display: none; }
  .sidebar { width: 232px; padding: 16px 12px; }
  .sidebar .brand { padding: 2px 12px 14px; }
  .snav { border-radius: 10px; position: relative; }
  .snav.sel::before { content: ''; position: absolute; left: -12px; top: 50%; transform: translateY(-50%); width: 3px; height: 55%; border-radius: 0 3px 3px 0; background: var(--accent); }
}
/* pintasan Admin di sidebar PC (UI1) — selalu hijau lembut agar mudah dikenali */
.snav-admin:hover { background: var(--surface-2); color: var(--ok); }

/* (B) Tombol IKON-SAJA di baris aksi galeri (UI1): lebih ringkas, keterangan
       pindah ke tooltip + label aksesibilitas. Titik aksen = jumlah saringan
       aktif; tanda kecil naik/turun = arah urutan. */
.fbar-ic .btn { position: relative; min-height: calc(42px * var(--ui-k)); padding: 0 11px; }
.fbar-ic .btn[data-dir]::after { content: '↓'; font-size: 9.5px; font-weight: 800; color: var(--text-2); margin-left: -4px; align-self: flex-start; margin-top: 4px; }
.fbar-ic .btn[data-dir='asc']::after { content: '↑'; }
/* R106: tombol Urutkan pindah ke bar atas (ikon di samping Cari) — penanda
   arah urut jadi sudut kecil di pojok tombol ikon (dulu ::after sejajar di
   baris .fbar-ic yang sudah tidak ada). */
.bar .icon-btn[data-dir]::after { content: '↓'; position: absolute; right: 3px; bottom: 2px; font-size: 9px; font-weight: 800; font-style: normal; color: var(--text-2); line-height: 1; pointer-events: none; }
.bar .icon-btn[data-dir='asc']::after { content: '↑'; }
.fbdot { position: absolute; top: -5px; right: -5px; min-width: 16px; height: 16px; padding: 0 4px; border-radius: 999px; background: var(--accent); color: #fff; font-size: 10px; font-weight: 700; font-style: normal; display: grid; place-items: center; line-height: 1; pointer-events: none; }

/* ===== R55: Ruang Kendali (laptop) — tile CCTV + form + tombol JEPRET + strip pratinjau ===== */
.rk { width: 100%; max-width: 1180px; margin: 0 auto; padding: 18px 20px 32px; }
.rk-top { display: flex; align-items: flex-start; justify-content: space-between; gap: 12px; margin-bottom: 14px; flex-wrap: wrap; }
.rk-title { display: flex; align-items: center; gap: 9px; font-size: var(--fs-l); font-weight: 800; margin: 0 0 3px; }
.rk-pill { position: static; animation: none; }
.rk-grid { display: grid; grid-template-columns: minmax(0, 1fr) 360px; gap: 16px; align-items: start; }
@media (max-width: 900px) { .rk-grid { grid-template-columns: 1fr; } }
.rk-view { position: relative; padding: 0; overflow: hidden; background: #000; min-height: 280px; display: grid; place-items: center; }
.rk-view video, .rk-view img { width: 100%; max-height: min(58vh, 540px); object-fit: contain; display: block; background: #000; }
.rk-badge { position: absolute; top: 10px; left: 10px; display: flex; align-items: center; gap: 7px; min-height: 28px; padding: 0 11px; border-radius: 999px; background: rgba(0,0,0,.72); color: #fff; font-size: var(--fs-xs); font-weight: 700; letter-spacing: .05em; border: 1px solid rgba(255,255,255,.18); z-index: 2; }
.rk-noview { display: grid; place-items: center; gap: 12px; padding: 48px 28px; text-align: center; color: var(--text-2); }
.rk-nv-t { font-weight: 700; color: var(--text); margin: 0; }
.rk-nv-hint { max-width: 420px; }
.rk-jepret { width: 100%; min-height: calc(64px * var(--ui-k)); font-size: var(--fs-l); font-weight: 800; letter-spacing: .14em; }
.rk-jepret-hint { margin-top: 10px; }
.rk-shots { margin-top: 16px; }
.rk-strip { display: grid; grid-template-columns: repeat(auto-fill, minmax(86px, 1fr)); gap: 8px; }
.rk-shot { aspect-ratio: 1; border-radius: var(--r-s); overflow: hidden; border: 1px solid var(--line); background: var(--surface-2); display: grid; place-items: center; }
.rk-shot img { width: 100%; height: 100%; object-fit: cover; }
.rk-shot.none { opacity: .55; }
.rk-shot-none { font-weight: 800; color: var(--text-3); font-size: var(--fs-l); }
.rk-spin { width: 22px; height: 22px; border-radius: 50%; border: 3px solid var(--line); border-top-color: var(--accent); animation: rkRot 1s linear infinite; }
@keyframes rkRot { to { transform: rotate(360deg); } }

/* Tombol ikon-saja (bar aksi seleksi & detail galeri) — teks pindah ke title/aria-label. */
.btn.ico { min-height: calc(38px * var(--ui-k)); min-width: calc(38px * var(--ui-k)); padding: 0; gap: 0; }
.btn.ico:disabled { opacity: .45; }
/* Sunting foto — slider luruskan + perbaikan warna jadi 2 kolom (lebih ringkas). */
.pe-grid2 { display: grid; grid-template-columns: 1fr 1fr; column-gap: 18px; }
.pe-grid2 > div:only-child { grid-column: 1 / -1; }

/* R56: wave form real-time — rekaman suara (modal mic).
   R57: gelombang kini bergaya TIMELINE (mengalir kanan→kiri); pil perekaman
   video diganti meter puncak (lihat .peakmet di bawah). */
.arec-wave { width: 100%; height: 64px; display: block; margin: 10px 0 4px; border-radius: var(--r-m); background: var(--surface-2); }

/* ===== R57: rapikan UI (masukan staf) ===== */
/* Meter puncak L/R saat merekam video — semi-transparan, R107: TENGAH bawah
   frame (dulu pojok kiri), hijau→kuning→merah + label MONO / L R (digambar
   di kanvas; layout menyesuaikan ukuran kanvas otomatis). */
.peakmet { position: absolute; left: 50%; bottom: 12px; transform: translateX(-50%); width: 150px; height: 40px; pointer-events: none; z-index: 4; background: rgba(0,0,0,.6); border-radius: 999px; border: 1px solid rgba(255,255,255,.28); } /* R107 (permintaan staf): align TENGAH (dulu mepet kiri) + tinggi & kelangsingan sama dengan tombol Frame (min-height 40px, radius pil) — layout bilah mengikuti ukuran kanvas via peakLayout */

/* Kepala modal Detail: nama file paling atas + tombol info (i) + panah ‹ › */
.dhead { display: flex; align-items: center; gap: 8px; margin-bottom: 10px; }
.dhead .dfname { flex: 1; min-width: 0; font-size: var(--fs-m); overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
.dhead .icon-btn { flex: 0 0 auto; }
.dnav { flex: 0 0 auto; width: calc(36px * var(--ui-k)); height: calc(36px * var(--ui-k)); display: inline-flex; align-items: center; justify-content: center; border-radius: 999px; border: 1px solid var(--line); background: var(--surface); color: var(--text-2); }
.dnav:active { background: var(--surface-2); }
.dnav:disabled { opacity: .3; }
.dnav.dclose { border-color: #e5484d; background: #e5484d; color: #fff; box-shadow: 0 3px 12px rgba(229,72,77,.35); } /* R108 (permintaan staf): tombol tutup kartu Detail jadi MERAH — "ngasih tahu kalau itu tombol close" */
.dnav.dclose:active { background: #c93a3f; }

/* Media di modal Detail — usap horizontal utk pindah item (vertikal tetap scroll) */
/* R93: media Detail — GUTTER kiri/kanan + tinggi wajar: foto potret tidak
   lagi menutupi seluruh layar sehingga jempol punya celah untuk menggulir
   turun ke info (nama file, tombol sunting/unduh) — keluhan lapangan
   2026-11-23 "kalau gap/margin agak lebar, jempol mau scroll enak".
   .dzvp tetap touch-action:none (mesin zoom R61) tapi kini dibatasi
   tinggi; area gutter milik .dmedia (pan-y) = bisa menggulir halaman. */
.dmedia { touch-action: pan-y; padding: 0 24px; }
.dzvp { position: relative; touch-action: none; overflow: hidden; border-radius: var(--r-s); max-height: 66dvh; background: #000; display: flex; align-items: center; justify-content: center; }
.dzst { transform-origin: 0 0; will-change: transform; }
.dzst img, .dzst video { display: block; max-height: 66dvh; max-width: 100%; width: auto; height: auto; margin: 0 auto; }

/* Foto: editor + unduh 2 kolom (permintaan staf) */
.dtwo { display: grid; grid-template-columns: 1fr 1fr; gap: 8px; margin-top: 10px; }

/* Video/audio: strip alat ikon ringkas (akordeon — satu panel terbuka) */
.dtools { display: flex; gap: 6px; flex-wrap: wrap; margin-top: 10px; }

/* Rincian item (di balik tombol i) */
.dinfo { margin-top: 12px; border-top: 1px dashed var(--line); padding-top: 10px; }

/* Folder di layar kecil: daftar folder bisa DIGULIR sendiri supaya tidak
   mendorong foto ke luar layar (permintaan staf iPhone SE). */
@media (max-width: 560px) {
  .fbrowse .fgrid, .fbrowse .frows { max-height: 46vh; overflow-y: auto; -webkit-overflow-scrolling: touch; }
}

/* R58: perbaikan video iPhone — lencana format video (WebM tak bisa diputar di
   iPhone/iPad; MP4 aman). WebM = amber (peringatan), MP4 = hijau lembut. */
.vfmt { display: inline-block; padding: 1px 7px; border-radius: 999px; font-size: 10px; font-weight: 700; letter-spacing: .04em; line-height: 1.6; white-space: nowrap; }
.vfmt.mp4 { background: rgba(52, 199, 89, .16); color: #1e8e3e; }
.vfmt.webm { background: rgba(255, 214, 10, .22); color: #8a5a00; }
.vfmt.oncell { position: absolute; top: 7px; left: 33px; z-index: 1; box-shadow: 0 0 0 2px rgba(0, 0, 0, .35); }
.td .vfmt, .tfile .vfmt { font-size: 9px; padding: 0 5px; margin-right: 4px; vertical-align: 1px; }
.dhead .vfmt { flex: 0 0 auto; }

/* R58: catatan WebM di bawah media Detail — jujur: tak bisa diputar di iPhone,
   arah solusi jelas (konversi di sini / di perangkat lain). */
.webm-note { display: flex; gap: 8px; align-items: flex-start; margin: 10px 0 0; padding: 8px 11px; border-radius: 10px; background: rgba(255, 214, 10, .12); color: #8a5a00; font-size: var(--fs-s); line-height: 1.5; }
.webm-note svg { flex: 0 0 auto; margin-top: 2px; }

/* R93: Quick Look ala Finder Mac — KARTU KECIL (±⅓ layar, permintaan
   lapangan 2026-11-23 "jangan sebesar itu, cukup seperempat-sepertiga")
   di sisi BERLAWANAN titik tekan (.bawah = jari menekan paruh atas).
   Tampil selama jari masih menahan kartu; lepas/ggeser jauh = tutup.
   Menu konteks (1 dtk) muncul bersamaan & bertahan setelah jari diangkat. */
.qlk { position: fixed; left: 50%; top: max(14px, 9dvh); transform: translateX(-50%); z-index: 80; width: min(72vw, 330px); background: var(--surface); border: 1px solid var(--line); border-radius: var(--r-m); box-shadow: 0 14px 44px rgba(0, 0, 0, .55); padding: 8px; animation: qlkIn .14s ease-out; }
.qlk.bawah { top: auto; bottom: max(14px, 9dvh); }
/* R105: di HP kartu Quick Look bawah NAIK DI ATAS pil navigasi — dulu dasar
   kartu (kapsi nama) tertutup pil karena 9dvh < tinggi pil + jaraknya.
   Desktop (≥960px, tanpa pil) tak berubah. */
@media (max-width: 959.98px) {
  .qlk.bawah { bottom: calc(var(--bnav-h) + 26px + var(--safe-b)); }
}
/* R104: tombol TITIK TIGA (⋮) di pojok kartu — pembuka menu klik-kanan;
   menu konteks tidak lagi muncul bersama Quick Look (spesifikasi staf). */
.qlk-more { position: absolute; top: 6px; right: 6px; z-index: 3; width: 32px; height: 32px; display: grid; place-items: center; border-radius: 50%; border: 1px solid rgba(255,255,255,.16); background: rgba(0,0,0,.6); color: #fff; box-shadow: 0 2px 8px rgba(0,0,0,.4); }
.qlk-more:active { background: rgba(0,0,0,.82); }
.qlk-img { display: block; width: 100%; max-height: 42dvh; object-fit: contain; border-radius: calc(var(--r-m) - 4px); background: #000; }
.qlk-load { display: flex; align-items: center; justify-content: center; gap: 8px; color: var(--text-2); opacity: .85; font-size: var(--fs-s); min-height: 110px; }
.qlk-cap { display: flex; flex-direction: column; align-items: center; gap: 2px; max-width: 100%; text-align: center; color: var(--text-1); padding: 8px 4px 2px; }
.qlk-name { font-size: var(--fs-s); max-width: 100%; overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
.qlk-sub { font-size: var(--fs-xs); color: var(--text-2); }
.qlk-hint { font-size: var(--fs-xs); color: var(--text-3); }
@keyframes qlkIn { from { opacity: 0; transform: translateX(-50%) translateY(6px); } to { opacity: 1; transform: translateX(-50%); } }

/* R59: catatan folder — strip di bawah bar alat folder (ketuk utk sunting) +
   penanda kecil di kartu/baris folder yang punya catatan. */
.fnote { display: flex; align-items: flex-start; gap: 8px; width: 100%; margin: 0 0 8px; padding: 8px 11px; border-radius: 10px; background: rgba(127, 127, 127, .13); border: 1px dashed var(--line); color: var(--text-1); font-size: var(--fs-s); line-height: 1.45; text-align: left; }
.fnote-txt { flex: 1; min-width: 0; word-break: break-word; white-space: pre-line; }
.fnote svg { flex: 0 0 auto; margin-top: 2px; opacity: .75; }
.fnote-ic { vertical-align: -1.5px; opacity: .7; }
textarea.input { height: auto; min-height: 92px; padding: 8px var(--sp-3); resize: vertical; line-height: 1.45; }

/* ===== R60: dual pane galeri — R71 (OPSI B): zona dilebarkan ke ≥800px =====
   Detail foto jadi PANEL KANAN yang menempel (bukan kartu di tengah): kiri
   tetap kisi/daftar galeri yang hidup — klik kartu lain = item di panel
   kanan langsung berganti, panah ‹ › tetap jalan. Kartu yang sedang
   terbuka disorot; .sheet tetap overflow-y:auto = aman digulir di layar
   pendek (HP lanskap tinggi ~390px).
   R71: 800px = HP besar saat mendatar (812-844px) & tablet besar tegak
   (810-834px); HP kecil lanskap (667-768px) tetap modal penuh seperti biasa.
   Breakpoint PC lain (sidebar/bnav 960px) TIDAK ikut pindah — hanya zona
   dual pane. Selaras dengan src/lib/dualpane.ts (DUAL_PANE_MIN_PX) —
   satu angka, dua tempat, satu sumber. */
@media (min-width: 800px) {
  :root { --dp-w: clamp(340px, 36vw, 520px); }
  /* isi galeri digeser keluar dari balik panel kanan (bar alat ikut menyusut) */
  .screen.dp-open { padding-right: var(--dp-w); }
  /* chip papan-salin (fixed kanan-bawah) ikut digeser agar tombolnya tak tersembunyi panel */
  .screen.dp-open .r23-clipchip { right: calc(12px + var(--dp-w)); }
  /* panel kanan: modal jadi pane menempel + garis pemisah + bayangan kiri */
  .modal.dp { left: auto; right: 0; width: var(--dp-w); align-items: stretch; justify-content: flex-end; padding: 0; background: var(--surface); border-left: 1px solid var(--line); box-shadow: -14px 0 34px rgba(0, 0, 0, .3); animation: dpIn .18s ease-out; }
  .modal.dp .sheet { width: 100%; min-width: 0; max-width: none; height: 100%; max-height: none; border-radius: 0; animation: none; }
}
@keyframes dpIn { from { transform: translateX(26px); opacity: 0; } to { transform: none; opacity: 1; } }
/* penanda item yang sedang terbuka di panel kanan (kisi / baris tabel / baris rincian) */
.cell.dp-on { outline: 2px solid var(--accent); outline-offset: -2px; }
tr.dp-on { box-shadow: inset 3px 0 0 var(--accent); background: var(--surface-2); }
.drow.dp-on { outline: 2px solid var(--accent); outline-offset: -2px; }

/* ===== R61: rasa native + zoom gestural media Detail =====
   (1) Zoom halaman browser dimatikan global: meta viewport (index.html) +
       pan-x pan-y di bawah = GULIR tetap jalan, cubitan & ketuk-dua-kali
       browser MATI (iOS Safari 13+ juga patuh). Sabuk pengaman event
       gesturestart/ctrl+roda: src/lib/nativefeel.ts (main.tsx).
   (2) Area media Detail = domain mesin zoom (src/lib/pinchzoom.ts):
       panggung .dzst di-transform (origin 0 0 — matematika mesin), viewport
       .dzvp memotong & menerima gesture. */
html, body { touch-action: pan-x pan-y; overscroll-behavior-y: contain; }
/* R93 (sama dengan blok di atas — diulang di sini agar kaskade R61 tidak
   menimpa): .dzvp dibatasi tinggi + latar hitam; media max 66dvh. */
.dzvp { position: relative; touch-action: none; overflow: hidden; border-radius: var(--r-s); max-height: 66dvh; background: #000; display: flex; align-items: center; justify-content: center; }
.dzst { transform-origin: 0 0; will-change: transform; }
.dzst img, .dzst video { display: block; max-height: 66dvh; max-width: 100%; width: auto; height: auto; margin: 0 auto; }
/* tombol zoom mengambang — pojok kanan-atas area media */
.dzctl { position: absolute; right: 8px; top: 8px; display: flex; gap: 4px; z-index: 5; }
.dzb { min-width: calc(32px * var(--ui-k)); height: calc(32px * var(--ui-k)); padding: 0 calc(8px * var(--ui-k)); display: inline-flex; align-items: center; justify-content: center; border-radius: 999px; border: 1px solid var(--line); background: var(--surface); color: var(--text-2); font-size: var(--fs-s); font-weight: 700; box-shadow: 0 2px 8px rgba(0,0,0,.25); }
.dzb:active { background: var(--surface-2); }
.dzlab.on { color: var(--accent); border-color: var(--accent); }

/* ===== R104: strip aksi modal Detail — ikon + LABEL di bawah, geser menyamping =====
   Pola sama dengan .selstrip (R103): layar kecil tetap muat, fungsi tiap ikon
   terbaca tanpa menebak (permintaan staf ber-HP). */
.dacts { display: flex; gap: 2px; overflow-x: auto; overflow-y: hidden; -webkit-overflow-scrolling: touch; scroll-snap-type: x proximity; scrollbar-width: none; margin-top: 12px; padding: 2px 24px 2px 2px; }
.dacts::-webkit-scrollbar { display: none; }
.dact { flex: none; display: flex; flex-direction: column; align-items: center; gap: 5px; min-width: calc(64px * var(--ui-k)); padding: 4px 4px 2px; border: 0; border-radius: 14px; background: transparent; color: var(--text-2); font: inherit; scroll-snap-align: start; }
.dact:active { background: var(--line); }
.dact:disabled { opacity: .38; }
.dact-ic { width: calc(46px * var(--ui-k)); height: calc(46px * var(--ui-k)); border-radius: 50%; display: grid; place-items: center; background: var(--surface-2); border: 1px solid var(--line); color: var(--text-1); }
.dact-t { font-size: calc(10.5px * var(--ui-k)); font-weight: 700; max-width: calc(78px * var(--ui-k)); overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
.dact.danger { color: var(--err); }
.dact.danger .dact-ic { color: var(--err); border-color: var(--err); }

/* ===== R62: keyboard dalam aplikasi (src/lib/kbd.ts) =====
   Keyboard bawaan Android menyusutkan viewport -> UI bergeser saat mengetik.
   Solusi: inputmode="none" (keyboard OS tak muncul) + papan tombol overlay
   fixed di bawah -> viewport DIAM. Hanya perangkat sentuh (pointer coarse);
   PC tetap keyboard fisik. Dua papan: TEKS (QWERTY/123/#+=) & PIN (angka).
   z 90 = di atas modal (50) & Quick Look (80), di bawah menu konteks (9999). */
.kbd { position: fixed; left: 0; right: 0; bottom: 0; z-index: 90; display: flex; flex-direction: column; gap: calc(6px * var(--ui-k)); padding: calc(8px * var(--ui-k)) calc(6px * var(--ui-k)) calc(8px * var(--ui-k) + var(--safe-b, 0px)); background: var(--surface); border-top: 1px solid var(--line); box-shadow: 0 -10px 30px rgba(0, 0, 0, .3); user-select: none; -webkit-user-select: none; -webkit-tap-highlight-color: transparent; animation: kbdIn .14s ease-out; }
.kbd[hidden] { display: none; }
@keyframes kbdIn { from { transform: translateY(101%); } to { transform: none; } }
.kbdr { display: flex; gap: calc(5px * var(--ui-k)); }
.kbdk { flex: 1 1 0; min-width: 0; height: calc(46px * var(--ui-k)); display: inline-flex; align-items: center; justify-content: center; padding: 0; border-radius: calc(9px * var(--ui-k)); background: var(--surface-2); color: var(--text); border: 1px solid var(--line); font-family: var(--font); font-size: calc(17px * var(--ui-k)); font-weight: 500; line-height: 1; touch-action: manipulation; }
.kbdk:active { background: var(--accent-fill); color: var(--on-accent); border-color: var(--accent-fill); }
.kbdk.mod { flex: 1.5 1 0; color: var(--text-2); font-size: var(--fs-s); font-weight: 700; }
.kbdk.mod.on { color: var(--accent); border-color: var(--accent); }
.kbdk.space { flex: 5 1 0; color: var(--text-2); font-size: var(--fs-s); font-weight: 700; letter-spacing: .08em; }
.kbdk.go { background: var(--accent-fill); color: var(--on-accent); border-color: transparent; font-weight: 700; }
.kbdk.done { flex: 2 1 0; color: var(--text-2); font-size: var(--fs-s); font-weight: 700; }
/* baris angka papan PIN: tombol lebih besar & tebal */
.pinr .kbdk { height: calc(50px * var(--ui-k)); font-size: var(--fs-l); font-weight: 600; }

/* ===== R63: gerbang perangkat — mode terbatas (src/lib/devicegate.ts) =====
   Perangkat baru yang belum selesai diatur (nama sah + PWA terpasang):
   galeri hanya THUMBNAIL KABUR (server menolak /content & semua rute tulis),
   banner di atas layar menampilkan langkah yang kurang + hitung mundur
   sesi tamu 3 menit. Kelas .gated dipasang di akar layar Galeri. */
.gated .cell, .gated img { filter: blur(14px) saturate(.72); }
.gated .cell { background-blend-mode: normal; }
/* banner mode terbatas — di dalam kolom layar (di atas Bar), mendorong
   konten turun; tidak menutupi apa pun, aman di HP & layar lebar (dual pane) */
.gban { display: flex; flex-direction: column; gap: calc(6px * var(--ui-k)); padding: calc(10px * var(--ui-k)) calc(14px * var(--ui-k)); background: #3a2c10; color: #ffe9c2; border-bottom: 1px solid rgba(255, 210, 130, .35); font-size: var(--fs-s); }
.gban b { color: #ffd286; }
.gban ul { margin: 0; padding: 0; list-style: none; display: flex; flex-direction: column; gap: calc(4px * var(--ui-k)); }
.gban li { display: flex; gap: calc(8px * var(--ui-k)); align-items: flex-start; line-height: 1.45; }
.gban li i { flex: none; font-style: normal; font-weight: 800; color: #ffb84d; }
.gban li.ok { color: #b6e2a1; }
.gban li.ok i { color: #7fd65a; }
.gban-foot { display: flex; align-items: center; justify-content: space-between; gap: calc(8px * var(--ui-k)); flex-wrap: wrap; }
.gban-time { font-weight: 800; font-variant-numeric: tabular-nums; color: #ffd286; }
.gban .btn { background: #ffd286; color: #3a2c10; border-color: transparent; font-weight: 700; }
.gban .btn:active { background: #ffdf9e; }
/* panel status gerbang di Pengaturan (Identitas perangkat) */
.gpanel { border-color: rgba(255, 184, 77, .5); background: rgba(255, 184, 77, .07); display: flex; flex-direction: column; gap: calc(6px * var(--ui-k)); margin-top: calc(10px * var(--ui-k)); }

/* ---- R67: MODE LANSKAP RINGKAS — lanskap sentuh hanya untuk memotret ----
   Keputusan pengguna: daripada merapikan tata letak lanskap penuh yang "tidak
   akan pernah habis", lanskap HP/tablet sentuh dibuat SEDERHANA dan PASTI:
   (1) layar Kamera menampilkan HANYA rana + pilihan Foto/Video (pil atas) +
   grid + lampu + tombol info — kelas .cam-land dipasang lewat JS
   (useTouchLandscape, src/lib/orient.ts), BUKAN media query, supaya keputusan
   punya satu sumber kebenaran dan bisa diuji unit; (2) SEMUA layar lain
   (galeri/daftar/pengaturan/ulas/kendali) diganti kartu .landlock "putar HP
   ke posisi tegak" (App.tsx) — navigasi bawah & sidebar ikut hilang.
   PC/laptop (pointer fine) & posisi tegak TIDAK tersentuh sama sekali.
   Blok R65 (.glock/.bnav-lock/.snav-lock) dan R67-lama (perapian lanskap
   kamera) telah dicabut bersama basisnya — ini pengganti keduanya. */

/* (1) R68 — alat pindah ke POJOK KIRI ATAS sebagai rel vertikal (permintaan
   pengguna: "biar enak lihatnya"), rana bulat tetap kanan-bawah, pil
   Foto/Video tetap atas-tengah; menu PRO lanskap = ikon-saja 3×3 tanpa teks.
   Menimpa semua rule lanskap lama (.cam .controls R29/R37, tema kamera)
   karena lebih spesifik (.cam.cam-land ...) dan berada paling akhir. */
.cam.cam-land { position: relative; }
/* wadah overlay lanskap: ketukan tembus ke pratinjau kecuali tombolnya */
.cam.cam-land .land-ui { position: absolute; inset: 0; z-index: 5; pointer-events: none; }
.cam.cam-land .land-ui > * { pointer-events: auto; }
/* rel alat vertikal — pojok kiri-atas (lampu/grid/info/PRO) */
.cam.cam-land .land-rail {
  position: absolute; top: calc(10px + var(--safe-t));
  left: calc(10px + env(safe-area-inset-left, 0px));
  display: flex; flex-direction: column; align-items: center; gap: 4px;
  background: rgba(0, 0, 0, .55); border: 1px solid rgba(255, 255, 255, .16);
  border-radius: 999px; padding: 6px 5px;
}
/* rana bulat besar — pojok kanan-bawah (kini tanpa bar gradasi dasar) */
.cam.cam-land .land-ui .shutter-wrap {
  position: absolute; left: auto; right: calc(18px + env(safe-area-inset-right, 0px));
  bottom: calc(16px + var(--safe-b)); top: auto; transform: none;
}
.cam.cam-land .shutter { width: calc(66px * var(--ui-k)); height: calc(66px * var(--ui-k)); }
.cam.cam-land .shutter::after { width: calc(46px * var(--ui-k)); height: calc(46px * var(--ui-k)); }
/* menu PRO ringkas — HANYA ikon 3×3 tanpa teks; sejenak menggantikan rel
   (rel disembunyikan selama terbuka — JSX R68) supaya pojok tidak sesak */
.cam.cam-land .landpro {
  position: absolute; top: calc(10px + var(--safe-t));
  left: calc(10px + env(safe-area-inset-left, 0px));
  display: grid; grid-template-columns: repeat(3, calc(48px * var(--ui-k)));
  gap: 6px; padding: 10px;
  background: rgba(10, 10, 10, .88); border: 1px solid rgba(255, 255, 255, .18);
  border-radius: 16px; box-shadow: 0 12px 32px rgba(0, 0, 0, .5);
  backdrop-filter: blur(6px);
}
.cam.cam-land .landpro .icon-btn {
  width: calc(48px * var(--ui-k)); height: calc(48px * var(--ui-k));
  position: relative;
}
.cam.cam-land .landpro .icon-btn.on { background: rgba(255, 77, 0, .16); }
/* lencana nilai kecil (angka timer, rasio) — data, bukan label teks */
.cam.cam-land .lpbadge {
  position: absolute; right: -4px; bottom: -4px;
  min-width: 17px; height: 17px; padding: 0 4px;
  display: inline-flex; align-items: center; justify-content: center;
  border-radius: 999px; background: var(--accent); color: #fff;
  border: 2px solid #0a0a0a; font-size: 10px; font-weight: 800; line-height: 1;
  letter-spacing: 0; pointer-events: none;
}
/* pil Foto/Video & pil rekaman turun sedikit agar tidak menempel tepi atas */
.cam.cam-land .modepill, .cam.cam-land .recpill { top: calc(10px + var(--safe-t)); }

/* (2) kartu kunci portrait — menggantikan layar non-kamera saat lanskap
   sentuh (App.tsx LandLockCard). Full-screen, di bawah toast (z-100). */
.landlock {
  position: fixed; inset: 0; z-index: 85;
  display: grid; place-content: center; text-align: center;
  padding: 24px; gap: 12px; background: #0a0a0a; color: #fff;
}
.landlock h2 { margin: 0; font-size: var(--fs-l); }
.landlock p { margin: 0; color: #A0A0A0; font-size: var(--fs-s); max-width: 320px; margin-inline: auto; }
.landlock .btn { margin-top: 4px; justify-self: center; }
.landlock-hint { font-size: var(--fs-xs); color: #6E6E6E; }
.landlock-ic {
  display: inline-flex; align-items: center; justify-content: center;
  width: 56px; height: 56px; margin-inline: auto; border-radius: 50%;
  background: rgba(255, 77, 0, .14); color: var(--accent);
  animation: landTilt 2.6s ease-in-out infinite;
}
@keyframes landTilt {
  0%, 15% { transform: rotate(0deg); }
  45%, 65% { transform: rotate(90deg); }
  95%, 100% { transform: rotate(0deg); }
}

/* ---- R70: offline rapi (banner offline global + placeholder sel cloud) ---- */
.offban { display: flex; align-items: center; gap: 8px; margin: 0 var(--sp-3) var(--sp-2); padding: 8px 12px; border: 1px solid var(--line); border-left: 3px solid var(--warn); border-radius: var(--r-s); background: var(--surface-2); color: var(--text-2); font-size: var(--fs-s); }
.offban-dot { width: 8px; height: 8px; border-radius: 50%; background: var(--warn); flex: none; animation: offban-pulse 2s ease-in-out infinite; }
@keyframes offban-pulse { 0%, 100% { opacity: 1; } 50% { opacity: .35; } }
/* sel galeri: foto yang hanya ada di cloud (diambil perangkat lain) dan
   pratinjaunya belum pernah diunduh — tampil kartu "Di cloud" yang rapi,
   bukan kotak gelap kosong yang terkesan rusak */
.cell-ph { position: absolute; inset: 0; display: flex; flex-direction: column; align-items: center; justify-content: center; gap: 4px; color: var(--text-3); font-size: calc(10px * var(--ui-k)); font-weight: 700; letter-spacing: .02em; background: var(--surface-2); }
.cell-ph svg { opacity: .85; }

/* ===== R77a: PRATINJAU NATIVE DI BELAKANG WEBVIEW (Bug 1: UI tertutup) =====
   PreviewView kini lapisan paling bawah jendela; plugin Java membikin WebView
   transparan saat pratinjau tampil. Saat kamera native HIDUP, CameraScreen
   memasang kelas natcam di <html> — rantai latar DOM (body → .app → .cam →
   .preview) ikut transparan sehingga pratinjau terlihat menembus "jendela"
   itu, dan SEMUA kontrol web (pil FOTO/VIDEO, PRO, grid, cincin fokus,
   banner, rana) melapis DI ATAS pratinjau: terlihat & tersentuh.
   Di luar momen itu (PWA, kamera jeda/mulai) kelas tidak terpasang —
   tampilan & perilaku web NOL berubah.
   R77i: elemen <html> itu sendiri kini ikut transparan — latar kanvas
   dulu mewaris dari body (canvas background propagation); eksplisit =
   tak ada latar tersisa yang menutup jendela pratinjau. */
html.natcam,
html.natcam body,
html.natcam .app,
html.natcam .cam,
html.natcam .cam .preview { background: transparent; }

/* ===== R82-apk Tahap 10: tab Kamera FULLSCREEN (immersif) ===== */
.cam { position: relative; } /* acuan elemen melayang di atas pratinjau */
.cam .cam-gear { display: none; } /* default tersembunyi — hanya di mode fullscreen HP */
@media (max-width: 959.98px) {
  /* Kamera aktif (nav.screen === 'camera') → buang SEMUA chrome non-kamera:
     padding atas app, sidebar (PC lebar tetap dikecualikan lewat ambang ini),
     nav bawah, banner pasang PWA, bar atas & infobar. Pratinjau mengisi
     seluruh layar sampai bawah — status bar tetap milik sistem. */
  .app.camfull { padding-top: 0; }
  .app.camfull .sidebar,
  .app.camfull .bnav,
  .app.camfull .pwabanner { display: none !important; }
  .app.camfull .cam .bar,
  .app.camfull .cam .infobar { display: none; }
  /* Satu-satunya jalan ke Pengaturan dari tab kamera: gear melayang
     kanan-atas, di bawah status bar/lubang kamera (safe-area). */
  .app.camfull .cam .cam-gear {
    display: grid;
    position: absolute;
    top: calc(8px + env(safe-area-inset-top, 0px));
    right: calc(10px + env(safe-area-inset-right, 0px));
    z-index: var(--z-bar);
    color: #fff;
    background: rgba(0, 0, 0, .45);
    border: 1px solid rgba(255, 255, 255, .18);
    border-radius: 999px;
  }
  .app.camfull .cam .cam-gear:active { background: rgba(0, 0, 0, .7); }
}

/* ===== R82-apk Tahap 11: keterangan project naik ke ATAS + tombol sembunyikan =====
   Keluhan: banner "Pilih data anak & judul kegiatan…" (next-banner, dulu di
   bawah pratinjau) menimpa FOTO/VIDEO (modepill) & pil zoom 1×/2×. */
/* Banner pindah ke ATAS pratinjau — bawah kini bersih utk modepill + zoom. */
.cam:not(.cam-land) .preview .next-banner { top: 56px; bottom: auto; }
.cam:not(.cam-land) .preview .draft-banner { top: 108px; } /* tumpuk di bawah banner project */
/* Histogram aktif: chip hist paling atas, banner & draf turun di bawahnya */
.cam:not(.cam-land) .preview.with-hist .histchip { top: 52px; } /* R85: di bawah prochip — dulu menimpa */
.cam:not(.cam-land) .preview.with-hist .next-banner { top: 110px; }
.cam:not(.cam-land) .preview.with-hist .draft-banner { top: 162px; }
/* Mode fullscreen (Tahap 10): banner berhenti sebelum gear ⚙ melayang */
.app.camfull .cam .next-banner { right: calc(62px + env(safe-area-inset-right, 0px)); }
/* Tombol info transparan pengganti banner saat disembunyikan (kiri-atas) */
/* R85: tombol ⓘ info project turun ke bawah prochip — dulu satu titik
   dgn prochip (tertutup, tak bisa dibuka). */
.cam:not(.cam-land) .preinfo {
  position: absolute; top: 52px; left: 12px; width: 36px; height: 36px;
  color: #fff; background: transparent; border: 1px solid rgba(255, 255, 255, .25);
  border-radius: 999px; text-shadow: 0 1px 6px rgba(0, 0, 0, .8);
}
.cam:not(.cam-land) .preview.with-hist .preinfo { top: 104px; }
/* Chevron sembunyikan di ujung banner — lebih kecil dari tombol ✕ lepas pilihan */
.next-banner button[aria-label='Sembunyikan keterangan project'] { width: 30px; height: 30px; opacity: .75; }


/* ===== R85: tata letak kamera — pil zoom di pratinjau + dock ikon PRO ===== */
/* Pil zoom cepat pindah KE DALAM pratinjau, tepat di atas modepill FOTO/VIDEO
   (dulu di kolom rana — menumpuk & menimpa toggle mode). Cip indikator zoom
   (cubit) ikut naik supaya tidak menimpa modepill. */
.cam:not(.cam-land) .preview .zoompills { position: absolute; bottom: 56px; left: 50%; transform: translateX(-50%); z-index: 4; }
.cam:not(.cam-land) .preview .zoomchip { bottom: 108px; }

/* Dock ikon PRO (R85) — pengganti sheet besar yang menutupi layar.
   Ketuk ikon = nilai langsung berganti; ikon ber-slider membuka modal kecil. */
.prodim { position: absolute; inset: 0; z-index: 40; background: rgba(0,0,0,.32); animation: slFade .12s ease-out; }
.prodock { position: absolute; top: 52px; left: 12px; right: 12px; max-width: 300px; padding: 10px 12px 12px; border-radius: var(--r-m); background: rgba(16,17,20,.97); border: 1px solid rgba(255,255,255,.16); box-shadow: 0 10px 34px rgba(0,0,0,.5); animation: slDrop .18s ease-out; }
.prodock-head { display: flex; align-items: center; justify-content: space-between; gap: 8px; margin-bottom: 8px; color: #fff; }
.prodock-head b { display: inline-flex; align-items: center; gap: 6px; font-size: 12px; font-weight: 800; letter-spacing: .08em; }
.prodock-grid { display: grid; grid-template-columns: repeat(4, 1fr); gap: 8px; }
.pdico { position: relative; display: grid; place-items: center; min-width: 0; min-height: 48px; border-radius: 12px; background: rgba(255,255,255,.07); border: 1px solid rgba(255,255,255,.12); color: #fff; }
.pdico:active { background: rgba(255,255,255,.18); }
.pdico.on { border-color: var(--accent); color: var(--accent); }
.pdbadge { position: absolute; bottom: 3px; left: 50%; transform: translateX(-50%); max-width: 90%; overflow: hidden; text-overflow: ellipsis; white-space: nowrap; font-size: 9px; font-weight: 800; color: rgba(255,255,255,.85); }
.pdico.on .pdbadge { color: var(--accent); }

/* Modal kecil fokus PRO (preset/EV/ISO/WB/fokus/watermark/kemampuan) */
.prosub { max-width: 380px; }

/* ===== R86: MASUKAN LAPANGAN — pil mode terpisah (FOTO kiri, VIDEO kanan) ===== */
/* (A) Dua pil TERPISAH di kiri & kanan baris bawah pratinjau (coretan merah
   pengguna: "rawan salah pencet. sangat rawan") — tidak pernah bersebelahan.
   Aktif = pil putih pekat, senada pil zoom. Kontainer tidak menangkap sentuhan
   (pointer-events:none) — hanya pil yang bisa diketuk. */
.moderow { position: absolute; left: 14px; right: 14px; bottom: 10px; display: flex; justify-content: space-between; align-items: center; z-index: 4; pointer-events: none; }
.modebtn { pointer-events: auto; min-height: 40px; padding: 0 22px; border-radius: 999px; background: rgba(0,0,0,.55); border: 1px solid rgba(255,255,255,.22); color: rgba(255,255,255,.62); font-size: var(--fs-xs); font-weight: 800; letter-spacing: .07em; text-shadow: 0 1px 6px rgba(0,0,0,.8); transition: transform .12s ease, background-color .15s ease, color .15s ease, border-color .15s ease; animation: slPop .25s cubic-bezier(.2, .8, .3, 1); }
.modebtn:active { transform: scale(.96); }
.modebtn.sel { background: rgba(255,255,255,.94); border-color: transparent; color: #101114; text-shadow: none; }
.modebtn:disabled { opacity: .45; }
/* Lanskap: tetap DUA PIL terpisah (renggang) di atas-tengah — tak menabrak
   rel alat kiri-atas (R68). */
.cam.cam-land .moderow { left: 50%; right: auto; bottom: auto; top: calc(10px + var(--safe-t)); transform: translateX(-50%); justify-content: center; gap: 16px; width: max-content; }
/* Tema kamera hanya mewarnai ulang pil yang sama ("berlaku di setiap tema"). */
.cam[data-camtheme='minimal'] .modebtn { background: rgba(0,0,0,.5); border-color: rgba(255,255,255,.32); min-height: 32px; padding: 0 16px; font-weight: 600; }
.cam[data-camtheme='dslr'] .modebtn { border-radius: 6px; font-family: var(--mono, monospace); letter-spacing: .1em; }
.cam[data-camtheme='dslr'] .modebtn.sel { background: #ffb454; color: #17130a; text-shadow: none; }

/* ===== R87: PANDUAN RASIO (WYSIWYG jujur) + chip rasio ===== */
/* Area di luar bingkai jepret digelapkan (z-3: di atas grid, di bawah pil/
   banner/cip kontrol z-4+) — bingkai putih tipis menandai area yang tersimpan. */
.aspect-guide { position: absolute; inset: 0; pointer-events: none; z-index: 3; }
.ag-dim { position: absolute; background: rgba(0,0,0,.55); }
.ag-keep { position: absolute; border: 1.5px solid rgba(255,255,255,.7); border-radius: 2px; box-shadow: 0 0 0 1px rgba(0,0,0,.3); }
/* Chip rasio di kolom rana — kembar .timerchip, ketuk = ganti rasio. */
.aspectchip { display: inline-flex; align-items: center; gap: 5px; min-height: 26px; padding: 0 10px; border-radius: 999px; background: rgba(0,0,0,.6); color: #fff; font-size: 12px; font-weight: 700; border: 1px solid rgba(255,255,255,.25); cursor: pointer; }


/* ============================================================
   R95: rem sinkronisasi + ganti workspace + bagikan ke aplikasi
   ============================================================ */
/* banner rem Berhenti — senada offline (R70) tapi aksen netral-hijau
   (menandakan pilihan sadar, bukan gangguan jaringan) */
.syncban { border-left-color: var(--ok); }
.syncban .offban-dot { background: var(--ok); animation: none; }
/* baris workspace di Pengaturan → Akun: nama+kode kiri, aksi kanan */
.kv.wsline { align-items: center; padding: 6px 0; border-bottom: 1px solid var(--line); }
.kv.wsline:last-of-type { border-bottom: 0; }


/* ===== R98: cincin Quick Look (tahan 1→2,5 dtk) + preferensi keyboard ===== */
.peckring { position: absolute; inset: 0; margin: auto; width: 44px; height: 44px; pointer-events: none; z-index: 6; transform: rotate(-90deg); }
.peckring .pr-bg { fill: none; stroke: rgba(0, 0, 0, 0.55); stroke-width: 5; }
.peckring .pr-fg { fill: none; stroke: #4da3ff; stroke-width: 5; stroke-linecap: round; stroke-dasharray: 113; stroke-dashoffset: 113; animation: peckfill 650ms linear forwards; } /* R104: cincin mengisi 0,35→1 dtk (PEEK_RING_MS→PEEK_LOOK_MS) */
@keyframes peckfill { from { stroke-dashoffset: 113; } to { stroke-dashoffset: 0; } }
.kbd.apung { left: 50%; transform: translateX(-50%); bottom: 14px; width: min(94vw, 560px); border-radius: 16px; box-shadow: 0 12px 32px rgba(0, 0, 0, 0.4); padding-top: 18px; }
.kbdgrip { display: none; position: absolute; top: 4px; left: 50%; transform: translateX(-50%); width: 64px; height: 8px; border-radius: 6px; background: rgba(128, 128, 128, 0.6); cursor: grab; touch-action: none; }
.kbd.apung .kbdgrip { display: block; }
.kbd.t-rendah .kbdk { height: 34px; }
.kbd.t-tinggi .kbdk { height: 58px; }

/* R100[4]: keyboard internal — kolom terbawah sheet bisa naik di atas panel
   (tinggi panel diumumkan lewat var --kbd-h oleh lib/kbd.ts). */
.sheet { scroll-padding-bottom: var(--kbd-h, 0px); }
/* R100[2]: chip pindah workspace cepat (WsQuick) */
.wsquick { display: flex; flex-wrap: wrap; gap: 8px; margin: 8px 0; }

/* ===== R103: IKON OFFLINE PULSING + STRIP AKSI PILIHAN + IKON STATUS SIMPAN ===== */

/* OFFLINE — ikon kuning berdenyut semi-transparan DI SAMPING tombol PRO
   (pengganti banner offline global yang panjang — "biar lebih bersih").
   Ketuk = toast keterangan lengkap (lihat CameraScreen). */
.offchip { display: inline-flex; align-items: center; justify-content: center; gap: 6px; min-height: 32px; padding: 0 11px; border-radius: 999px; background: rgba(0,0,0,.45); color: #ffd24d; border: 1px solid rgba(255,210,77,.38); font-size: 12px; font-weight: 800; letter-spacing: .04em; z-index: 4; animation: offchipPulse 1.6s ease-in-out infinite; }
.offchip:active { background: rgba(0,0,0,.7); }
@keyframes offchipPulse { 0%, 100% { opacity: .55; } 50% { opacity: 1; } }
/* varian ikon-saja di rel lanskap (kiri-atas) */
.land-rail .offrail { color: #ffd24d; opacity: .8; border: 1px solid rgba(255,210,77,.35); animation: offchipPulse 1.6s ease-in-out infinite; }

/* IKON STATUS SIMPAN — panah "sedang mengunggah" berdenyut pelan
   (✓✓ / awan / server statis, lihat src/lib/syncbadge.ts) */
.st-up { animation: stUpPulse 1.15s ease-in-out infinite; }
@keyframes stUpPulse { 0%, 100% { opacity: 1; transform: translateY(0); } 50% { opacity: .4; transform: translateY(-1.5px); } }

/* STRIP AKSI MODE PILIH — ikon + label teks di bawahnya, DIGESER ke
   kanan/kiri (scroll-snap) supaya semua aksi muat & tiap ikon jelas apa */
.selstrip { display: flex; gap: 2px; overflow-x: auto; overflow-y: hidden; -webkit-overflow-scrolling: touch; scroll-snap-type: x proximity; scrollbar-width: none; padding: 2px 24px 2px 2px; }
.selstrip::-webkit-scrollbar { display: none; }
.selact { flex: none; display: flex; flex-direction: column; align-items: center; gap: 5px; min-width: calc(66px * var(--ui-k)); padding: 4px 4px 2px; border: 0; border-radius: 14px; background: transparent; color: var(--text-2); font: inherit; scroll-snap-align: start; }
.selact:active { background: var(--line); }
.selact:disabled { opacity: .38; }
.selact-ic { width: calc(46px * var(--ui-k)); height: calc(46px * var(--ui-k)); border-radius: 50%; display: grid; place-items: center; background: var(--surface-2); border: 1px solid var(--line); color: var(--text-1); }
.selact-t { font-size: calc(10.5px * var(--ui-k)); font-weight: 700; max-width: calc(78px * var(--ui-k)); overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
.selact.danger { color: var(--err); }
.selact.danger .selact-ic { color: var(--err); border-color: var(--err); }
/* gradasi tepi kanan strip = isyarat masih ada aksi lain (geser) */
.selbar { position: relative; }
/* R106 (permintaan staf: "cardnya di bring to front saja biar gampang"):
   kartu pilih-banyak NAIK DI ATAS pil navigasi — dulu pil (fixed, z 10)
   menutupi strip aksi .selstrip-nya; kini kartu ini menutupi pil selama mode
   pilih aktif (penuh lebar sampai tepi bawah layar, latar solid). */
.selbar { z-index: calc(var(--z-bar) + 1); }
.selbar::after { content: ''; position: absolute; top: 44px; right: 0; bottom: 0; width: 26px; background: linear-gradient(to right, transparent, var(--surface)); pointer-events: none; }

/* Banner pasang PWA — melayang TETAP di atas pil + tombol kamera menonjol */
@media (max-width: 959.98px) {
  .pwabanner { position: fixed; left: 14px; right: 14px; bottom: calc(var(--bnav-h, 62px) + 38px + var(--safe-b)); margin: 0; z-index: var(--z-bar); }
}


/* ============ R112: EDITOR VIDEO = OPENREEL (github.com/Augani/openreel-video) ============
   Editor built-in R109/R110/R111 ("Studio video", gaya .ve/.ve-*) DIPENSIUNKAN —
   editing pindah ke aplikasi OpenReel di /editor/ (dist dibangun CI, lihat
   scripts/editor/README.md). Seluruh kulit CSS editor lama dihapus dari sini. */
R112EOF
echo "   [OK] src/styles/app.css"

cat > tests/r98-lapangan.test.ts <<'R112EOF'
// R98: uji lapangan — Quick Look cincin 1→2,5 dtk, Simpan Paralel,
// preferensi keyboard (tinggi/apung), naik versi 2.94.
import { describe, expect, it } from 'vitest';
import { PEEK_DRIFT_PX, PEEK_LOOK_MS, PEEK_MOVE_PX, PEEK_RING_MS, peekAllowed } from '../src/lib/quicklook';
import { extFor, getParallelSaveMode, parallelFileName, setParallelSaveMode } from '../src/lib/parallelsave';
import { isTextEntryEl, readKbdPref, writeKbdPref } from '../src/lib/kbd';
import { APP_VERSION } from '../src/lib/settings';

describe('R98 — Quick Look: ambang (diperbarui R104 — spesifikasi staf 2026-12-01)', () => {
  it('cincin ±0,35 dtk; Quick Look 1 dtk; durasi isi 0,65 dtk', () => {
    expect(PEEK_RING_MS).toBe(350);
    expect(PEEK_LOOK_MS).toBe(1000);
    expect(PEEK_LOOK_MS - PEEK_RING_MS).toBe(650);
  });
  it('gerak dini >12px membatalkan; geser saat cincin >48px membatalkan', () => {
    expect(PEEK_MOVE_PX).toBe(12);
    expect(PEEK_DRIFT_PX).toBe(48);
  });
  it('gerbang tak berubah: foto/video boleh; audio/mode-pilih/mouse tidak', () => {
    expect(peekAllowed('photo', false, 'touch')).toBe(true);
    expect(peekAllowed('video', false, 'pen')).toBe(true);
    expect(peekAllowed('audio', false, 'touch')).toBe(false);
    expect(peekAllowed('photo', true, 'touch')).toBe(false);
    expect(peekAllowed('photo', false, 'mouse')).toBe(false);
  });
});

describe('R98 — Simpan Paralel', () => {
  it('mode bawaan = internal (perilaku lama)', () => { expect(getParallelSaveMode()).toBe('internal'); });
  const adaLS = typeof localStorage !== 'undefined';
  (adaLS ? it : it.skip)('putar-balik mode both lalu kembali internal', () => {
    setParallelSaveMode('both');
    expect(getParallelSaveMode()).toBe('both');
    setParallelSaveMode('internal');
    expect(getParallelSaveMode()).toBe('internal');
  });
  it('extFor menurut MIME (jpg/png/mp4/webm/m4a; fallback per jenis)', () => {
    expect(extFor('photo', 'image/jpeg')).toBe('jpg');
    expect(extFor('photo', 'image/png')).toBe('png');
    expect(extFor('video', 'video/mp4')).toBe('mp4');
    expect(extFor('video', 'video/webm')).toBe('webm');
    expect(extFor('audio', 'audio/mp4')).toBe('m4a');
    expect(extFor('photo')).toBe('jpg');
    expect(extFor('video')).toBe('mp4');
    expect(extFor('audio')).toBe('m4a');
  });
  it('parallelFileName: ocami-<tgl>-<jam>-<jenis>.<ext>', () => {
    const d = new Date(2026, 10, 25, 9, 5, 1);
    expect(parallelFileName('photo', d, 'image/jpeg')).toBe('ocami-20261125-090501-foto.jpg');
    expect(parallelFileName('video', d, 'video/webm')).toBe('ocami-20261125-090501-video.webm');
    expect(parallelFileName('audio', d)).toBe('ocami-20261125-090501-suara.m4a');
  });
});

describe('R98 — Keyboard: preferensi & daftar non-teks diperluas', () => {
  it('type date/month/week/time/datetime-local kini non-teks (papan tak muncul untuk pemilih native)', () => {
    for (const t of ['date', 'month', 'week', 'time', 'datetime-local']) {
      expect(isTextEntryEl({ tagName: 'input', type: t })).toBe(false);
    }
    expect(isTextEntryEl({ tagName: 'input', type: 'text' })).toBe(true);
  });
  it('readKbdPref bawaan: normal & tidak apung', () => {
    const p = readKbdPref();
    expect(p.tinggi).toBe('normal');
    expect(p.apung).toBe(false);
  });
  const adaLS = typeof localStorage !== 'undefined';
  (adaLS ? it : it.skip)('writeKbdPref → readKbdPref putar-balik', () => {
    writeKbdPref({ tinggi: 'tinggi', apung: true });
    const p = readKbdPref();
    expect(p.tinggi).toBe('tinggi');
    expect(p.apung).toBe(true);
    writeKbdPref({ tinggi: 'normal', apung: false });
  });
});

it('R98 — versi aplikasi (R104: kini 2.98 — quicklook 1 dtk + zoom titik jari; R108: 3.01; R109: 3.02; R110: 3.03; R111: 3.04; R112: 3.05 — Editor video OpenReel)', () => { expect(APP_VERSION).toBe('3.05'); });
R112EOF
echo "   [OK] tests/r98-lapangan.test.ts"

cat > tests/r103-uinav.test.ts <<'R112EOF'
// R103: uji murni — nav pill 5 tombol + ikon status simpan (WhatsApp) + lokasi blob.
//  (1) syncBadge: matriks status → jenis ikon (✓✓ perangkat+cloud, awan R2,
//      server gudang-saja, panah unggah, antre, gagal, teks khusus);
//  (2) syncBadgeTitle: keterangan panjang (tooltip) satu bahasa;
//  (3) mergeRemote: mediaDest dari feed R103+ menular ke rekaman lokal
//      (foto baru dari perangkat lain + pembaruan foto lama; feed lama tanpa
//      mediaDest TIDAK menghapus nilai yang sudah ada);
//  (4) naik versi 2.96 → 2.97.
import { describe, expect, it } from 'vitest';
import { syncBadge, syncBadgeTitle } from '../src/lib/syncbadge';
import { mergeRemote, type RemoteChange } from '../src/lib/merge';
import { APP_VERSION } from '../src/lib/settings';
import type { PhotoRec } from '../src/lib/types';

const base = {
  id: 'f1', accountId: 'a1', kind: 'photo' as const, childName: 'Anak', className: '6B',
  activityName: 'Kegiatan', capturedAt: 1, savedAt: 1, mime: 'image/jpeg', size: 100,
  filename: 'x.jpg', deviceId: 'd', deviceLabel: 'HP', state: 'synced' as const,
  loc: 'idb' as const, attempts: 0, nextRetryAt: 0,
};

describe('R103 — syncBadge: ikon status simpan (ala WhatsApp)', () => {
  it('tersimpan di perangkat + cloud → ✓✓ dua centang (double)', () => {
    expect(syncBadge({ state: 'synced', loc: 'idb', mediaDest: 'vps' }).kind).toBe('double');
    expect(syncBadge({ state: 'synced', loc: 'opfs', mediaDest: 'vps' }).kind).toBe('double');
    expect(syncBadge({ state: 'synced', loc: 'idb', mediaDest: undefined }).kind).toBe('double');
  });
  it('blob di R2 darurat → awan outline (cloud), MENIMPA segalanya', () => {
    expect(syncBadge({ state: 'synced', loc: 'idb', mediaDest: 'emerg' }).kind).toBe('cloud');
    expect(syncBadge({ state: 'synced', loc: 'none', mediaDest: 'emerg' }).kind).toBe('cloud');
  });
  it('hanya di gudang lembaga, tidak di perangkat → ikon server', () => {
    expect(syncBadge({ state: 'synced', loc: 'none', mediaDest: 'vps' }).kind).toBe('server');
    expect(syncBadge({ state: 'synced', loc: 'none', mediaDest: undefined }).kind).toBe('server');
  });
  it('mengunggah → panah naik; antre → antrean; gagal → seru', () => {
    expect(syncBadge({ state: 'uploading', loc: 'idb' }).kind).toBe('up');
    expect(syncBadge({ state: 'ready_to_upload', loc: 'idb' }).kind).toBe('queue');
    expect(syncBadge({ state: 'upload_failed', loc: 'idb' }).kind).toBe('warn');
  });
  it('status ber-teks tetap ber-teks', () => {
    expect(syncBadge({ state: 'needs_review', loc: 'idb' })).toEqual({ kind: 'text', text: 'Perlu nama' });
    expect(syncBadge({ state: 'quota_blocked', loc: 'idb' })).toEqual({ kind: 'text', text: 'Kuota penuh' });
    expect(syncBadge({ state: 'delete_pending', loc: 'idb' })).toEqual({ kind: 'text', text: 'Menghapus' });
  });
  it('urutan prioritas benar: emerg > loc-none > double', () => {
    // emerg lebih dulu — blob belum di gudang, apa pun keadaan perangkat
    expect(syncBadge({ state: 'synced', loc: 'none', mediaDest: 'emerg' }).kind).toBe('cloud');
    expect(syncBadge({ state: 'synced', loc: 'none', mediaDest: 'vps' }).kind).toBe('server');
    expect(syncBadge({ state: 'synced', loc: 'idb', mediaDest: 'vps' }).kind).toBe('double');
  });
});

describe('R103 — syncBadgeTitle: keterangan tooltip', () => {
  it('empat lokasi/status inti punya keterangan berbeda & menyebut lokasinya', () => {
    const tDouble = syncBadgeTitle({ state: 'synced', loc: 'idb', mediaDest: 'vps' });
    const tCloud = syncBadgeTitle({ state: 'synced', loc: 'idb', mediaDest: 'emerg' });
    const tServer = syncBadgeTitle({ state: 'synced', loc: 'none', mediaDest: 'vps' });
    const tUp = syncBadgeTitle({ state: 'uploading', loc: 'idb' });
    expect(tDouble).toContain('perangkat + cloud');
    expect(tCloud).toContain('R2');
    expect(tServer).toContain('gudang');
    expect(new Set([tDouble, tCloud, tServer, tUp]).size).toBe(4);
  });
});

describe('R103 — mergeRemote: lokasi blob (mediaDest) ikut feed', () => {
  const ch = (photo: Record<string, unknown>, version = 3): RemoteChange =>
    ({ id: 'f1', seq: 9, deleted: false, photo: { childName: 'Anak', className: '6B', activityName: 'K', note: '', capturedAt: 1, savedAt: 1, mime: 'image/jpeg', size: 100, version, deviceId: 'd', deviceLabel: 'HP', kind: 'photo', filename: 'x.jpg', ...photo } as RemoteChange['photo'] });

  it('foto BARU dari perangkat lain: mediaDest ikut tersimpan', () => {
    const r = mergeRemote(undefined, ch({ mediaDest: 'emerg' }), 'a1', 5);
    expect(r.type).toBe('put');
    if (r.type === 'put') expect(r.rec.mediaDest).toBe('emerg');
  });
  it('pembaruan: mediaDest baru menimpa; feed LAMA tanpa mediaDest mempertahankan nilai lama', () => {
    const existing: PhotoRec = { ...base, version: 2, mediaDest: 'vps' };
    const a = mergeRemote(existing, ch({ mediaDest: 'emerg' }), 'a1', 5);
    if (a.type === 'put') expect(a.rec.mediaDest).toBe('emerg');
    // feed pra-R103 (tanpa kolom) — jangan hapus mediaDest yang sudah ada
    const tanpa = ch({});
    const b = mergeRemote({ ...base, version: 2, mediaDest: 'emerg' }, tanpa, 'a1', 5);
    if (b.type === 'put') expect(b.rec.mediaDest).toBe('emerg');
  });
  it('rekaman unggahan-berjalan tidak pernah disentuh feed masuk', () => {
    const r = mergeRemote({ ...base, state: 'uploading', version: 1 }, ch({ mediaDest: 'vps' }), 'a1', 5);
    expect(r.type).toBe('skip');
  });
});

describe('R103 — versi aplikasi', () => {
  it('naik 2.96 → 2.97 (nav pill + ikon status + kartu rapi) — R112: kini 3.05 (Editor video = OpenReel di /editor/)', () => {
    expect(APP_VERSION).toBe('3.05');
  });
});
R112EOF
echo "   [OK] tests/r103-uinav.test.ts"

cat > tests/r106-frontlayer.test.ts <<'R112EOF'
// R106: EMPAT PERMINTAAN STAF 2026-12-02 — uji murni + pemeriksaan sumber.
//  (1) Pil navigasi tidak menutupi panel/kartu lagi — akar masalah: animasi
//      .scr-enter ber-fill `both` mempertahankan stacking context pembungkus
//      layar sehingga modal (z 50), Quick Look (z 80) & menu konteks (z 9999)
//      terjebak DI BAWAH pil (z 10). Fill kini `backwards` (visual sama,
//      konteks lepas setelah animasi selesai).
//  (2) Kartu pilih-banyak (.selbar) bring-to-front: z-index di atas pil.
//  (3) Saring/Urutkan/Pilih/Impor pindah ke bar atas samping tombol Cari.
//  (4) Menu klik-kanan ber-identitas: cincin aksen di item asal + panah di
//      tepi menu menunjuk item asalnya (lib/ctxarrow.ts).
import { describe, expect, it } from 'vitest';
import { readFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { CTX_ARROW_H, CTX_ARROW_MARGIN, CTX_ARROW_W, ctxArrowFor, ctxPlaceNear, type Rect } from '../src/lib/ctxarrow';
import { APP_VERSION } from '../src/lib/settings';

const src = (rel: string) => readFileSync(fileURLToPath(new URL(rel, import.meta.url)), 'utf8');
const rect = (left: number, top: number, width: number, height: number): Rect => ({ left, top, width, height });

describe('R106 — ctxArrowFor: arah & posisi panah menu → item asal', () => {
  const menu = rect(100, 300, 200, 60); // menu lebar 200 di y 300
  it('menu sepenuhnya DI BAWAH item → panah di tepi ATAS menu (menunjuk ke atas)', () => {
    const a = ctxArrowFor(menu, rect(150, 100, 80, 120)); // item berakhir di 220 < 300
    expect(a?.dir).toBe('atas');
    expect(a?.relX).toBe(90); // tengah item (190) - kiri menu (100)
  });
  it('menu sepenuhnya DI ATAS item → panah di tepi BAWAH menu', () => {
    const a = ctxArrowFor(rect(100, 50, 200, 60), rect(150, 200, 80, 60));
    expect(a?.dir).toBe('bawah');
  });
  it('menu tumpang-tindih item → tanpa panah (cincin saja yang menandai)', () => {
    expect(ctxArrowFor(rect(100, 100, 200, 60), rect(150, 120, 80, 40))).toBeNull();
  });
  it('panah diklem: tetap di dalam badan menu walau item jauh di kiri/kanan', () => {
    const min = CTX_ARROW_MARGIN + CTX_ARROW_W / 2;
    const kiri = ctxArrowFor(menu, rect(0, 100, 30, 40));
    expect(kiri?.relX).toBe(min);
    const kanan = ctxArrowFor(menu, rect(600, 100, 300, 40));
    expect(kanan?.relX).toBe(200 - min);
  });
  it('ukuran nol/kurus → null (tak ada panah yang bermakna)', () => {
    expect(ctxArrowFor(rect(0, 0, 0, 60), rect(0, 100, 10, 10))).toBeNull();
    expect(ctxArrowFor(menu, rect(0, 100, 10, 0))).toBeNull();
  });
});

describe('R106 — ctxPlaceNear: menu menempel di tepi item asal', () => {
  it('muat di bawah item → di bawah tepi item + jarak, panah atas, kiri mengikuti jari', () => {
    const p = ctxPlaceNear(200, 100, 200, 400, rect(100, 50, 80, 120), 400, 800);
    expect(p.dir).toBe('atas');
    expect(p.top).toBe(50 + 120 + 8); // tepi bawah item + CTX_GAP
    expect(p.left).toBe(100); // x 200 - setengah menu 100
  });
  it('tak muat di bawah → pindah DI ATAS item, panah bawah', () => {
    const p = ctxPlaceNear(200, 100, 200, 720, rect(100, 700, 80, 50), 400, 800);
    expect(p.dir).toBe('bawah');
    expect(p.top).toBe(700 - 8 - 100);
  });
  it('kedua-duanya tak muat → diklem tanpa panah (dir null, cincin tetap ada)', () => {
    const p = ctxPlaceNear(200, 400, 200, 400, rect(100, 380, 80, 40), 400, 500);
    expect(p.dir).toBeNull();
    expect(p.top).toBe(500 - 400 - 8); // diklem ke ruang tersisa
  });
  it('tanpa item dikenal → aturan lama R104: bawah titik; paruh bawah layar → di atas titik', () => {
    const bawah = ctxPlaceNear(200, 100, 200, 200, null, 400, 800);
    expect(bawah.top).toBe(214); // y + 14
    expect(bawah.dir).toBeNull();
    const atas = ctxPlaceNear(200, 100, 200, 700, null, 400, 800); // 700 > 0.55×800
    expect(atas.top).toBe(586); // y - tinggi - 14
  });
  it('kiri diklem ke dalam layar', () => {
    expect(ctxPlaceNear(200, 100, 30, 200, null, 400, 800).left).toBe(8);
    expect(ctxPlaceNear(200, 100, 380, 200, null, 400, 800).left).toBe(400 - 200 - 8);
  });
  it('konstanta panah masuk akal (segitiga kecil, tak menutupi menu)', () => {
    expect(CTX_ARROW_W).toBeLessThanOrEqual(16);
    expect(CTX_ARROW_H).toBeLessThanOrEqual(10);
    expect(CTX_ARROW_MARGIN).toBeGreaterThanOrEqual(8);
  });
});

describe('R106 — pemeriksaan sumber: pil tak lagi menutupi layer layar', () => {
  const css = src('../src/styles/app.css');
  const scrEnter = css.split('\n').find((l) => l.startsWith('.scr-enter {')) ?? '';
  it('animasi masuk layar ber-fill backwards — stacking context TIDAK dipertahankan', () => {
    expect(scrEnter).toContain('backwards');
    expect(scrEnter).not.toMatch(/\bboth\b/);
  });
  it('kartu pilih-banyak (.selbar) di atas pil: z-index = var(--z-bar) + 1', () => {
    expect(css).toContain('.selbar { z-index: calc(var(--z-bar) + 1); }');
  });
  it('cincin & panah penanda menu terdefinisi', () => {
    expect(css).toContain('.ctx-anchor {');
    expect(css).toContain('.ctx-arrow {');
    expect(css).toContain('.ctx-arrow.atas {');
    expect(css).toContain('.ctx-arrow.bawah {');
  });
  it('Saring/Urutkan kini tombol bar atas (icon-btn); baris .fbar alat pertama hilang', () => {
    const gal = src('../src/screens/GalleryScreen.tsx');
    expect(gal).toContain('className="icon-btn" onClick={() => setShowFilters(true)}');
    expect(gal).toContain('data-dir={sortDir} onClick={() => setShowSort(true)}');
    expect(gal).not.toContain('<button className="btn" onClick={() => setShowFilters(true)}');
    expect(gal).toContain('icon-btn" onClick={() => setSelMode(true)}');
    expect(gal).toContain('icon-btn" onClick={() => fileRef.current?.click()}');
  });
  it('ContextMenu memasang cincin + panah dan mengenali item asal lewat elementFromPoint', () => {
    const cm = src('../src/components/ContextMenu.tsx');
    expect(cm).toContain('ctx-anchor');
    expect(cm).toContain('ctx-arrow');
    expect(cm).toContain('document.elementFromPoint');
    expect(cm).toContain("ANCHOR_SEL = '.qlk, .celldragwrap, .cell, tbody tr, .drow'");
  });
  it('versi naik (R112: kini APP 3.05, paket 2.96.0, service worker v36 — Editor video OpenReel)', () => {
    expect(APP_VERSION).toBe('3.05');
    expect(JSON.parse(src('../package.json')).version).toBe('2.96.0');
    expect(src('../public/sw.js')).toContain("const VERSION = 'v36';");
  });
});
R112EOF
echo "   [OK] tests/r106-frontlayer.test.ts"

cat > tests/r107-qlfocus.test.ts <<'R112EOF'
// R107: DELAPAN PERMINTAAN STAF 2026-12-02 — uji murni + pemeriksaan sumber.
//  (1) CINCIN MENU TAK YATIM: cincin/panah penanda menu mengikuti ELEMEN asal
//      tiap bingkai; elemen lepas dari DOM (Quick Look ditutup) → menu ikut
//      menutup — akar keluhan "shape quicklook ada, tapi isinya sudah nggak
//      ada / shapenya masih ada di tempat yang salah".
//  (2) Menu lewat tombol TITIK-TIGA Quick Look tidak lagi menutup kartunya —
//      cincin mengelilingi kartu Quick Look, bukan nyasar ke kartu lain.
//  (3) Saat Quick Look terbuka: seluruh isi galeri di-blur (kain .ql-scrim) —
//      menu klik-kanan tak mungkin muncul dari gestur tahan-lama, kartu tak
//      terganggu apa pun.
//  (4) Kepala galeri (tab + project + jumlah item + kepadatan kisi + tampilan)
//      digabung jadi SATU KARTU PIL MELAYANG BERKACA — konten digulir LEWAT
//      DI BAWAH kacanya (VirtualGrid topPad).
//  (5) Meter audio rekaman video: align tengah + tinggi sama dengan tombol Frame.
//  (6) Kartu Detail: tombol tutup di samping kiri panah kanan (rapi)
//      — R108: pindah lagi ke KANAN panah + MERAH (permintaan lanjutan staf).
//  (7) Kartu Detail: usap ke bawah → mengikuti jari lalu menutup.
//  (8) Kepadatan kisi lewat CUBIT 2 jari di area grid: dibuka lebar = kolom
//      berkurang, disempitkan = kolom bertambah.
//  Versi naik: APP 3.00, paket 2.91.0, service worker v31 — R108: 3.01 / 2.92.0 / v32.
import { describe, expect, it } from 'vitest';
import { readFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { PINCH_STEP_RATIO, gridPinchActive, gridPinchBegin, gridPinchEnd, pinchColsStep } from '../src/lib/gridpinch';
import { SWIPE_CLOSE_PX, SWIPE_FLICK_MS, SWIPE_FLICK_PX, swipeDownClose } from '../src/lib/swipeclose';
import { rectsEqual } from '../src/lib/ctxarrow';
import { APP_VERSION } from '../src/lib/settings';

const src = (rel: string) => readFileSync(fileURLToPath(new URL(rel, import.meta.url)), 'utf8');

describe('R107 — pinchColsStep: cubit di area grid → kepadatan kolom', () => {
  it('cubit DIBUKA lebar (rasio ≥ ambang) → jumlah kolom BERKURANG (-1)', () => {
    expect(pinchColsStep(100, PINCH_STEP_RATIO * 100)).toBe(-1);
    expect(pinchColsStep(100, 150)).toBe(-1);
  });
  it('cubit DISEMPITKAN → jumlah kolom BERTAMBAH (+1)', () => {
    expect(pinchColsStep(100, 100 / PINCH_STEP_RATIO)).toBe(1);
    expect(pinchColsStep(150, 100)).toBe(1);
  });
  it('zona mati: gerakan kecil tidak melangkah (0) — tidak gampang tersenggol', () => {
    expect(pinchColsStep(100, 110)).toBe(0);
    expect(pinchColsStep(100, 95)).toBe(0);
    expect(pinchColsStep(100, 100)).toBe(0);
  });
  it('pembagian nol / jarak kosong aman', () => {
    expect(pinchColsStep(0, 100)).toBe(0);
    expect(pinchColsStep(100, 0)).toBe(0);
  });
  it('ambang wajar: 1.12–1.35 (cukup jauh dari 1 = tak tersenggol, tak terlalu jauh = terasa)', () => {
    expect(PINCH_STEP_RATIO).toBeGreaterThanOrEqual(1.12);
    expect(PINCH_STEP_RATIO).toBeLessThanOrEqual(1.35);
  });
  it('jari ke-2 mendarat → bendera cubit aktif; jari lepas → mati (kartu galeri membatalkan tekan-lama)', () => {
    expect(gridPinchActive()).toBe(false);
    gridPinchBegin();
    expect(gridPinchActive()).toBe(true);
    gridPinchEnd();
    expect(gridPinchActive()).toBe(false);
  });
});

describe('R107 — swipeDownClose: usap kartu Detail ke bawah', () => {
  it('dorongan jauh → tutup', () => {
    expect(swipeDownClose(SWIPE_CLOSE_PX, 900)).toBe(true);
    expect(swipeDownClose(120, 900)).toBe(true);
  });
  it('sentakan cepat (flick) → tutup meski tidak jauh', () => {
    expect(swipeDownClose(SWIPE_FLICK_PX, SWIPE_FLICK_MS)).toBe(true);
    expect(swipeDownClose(60, 150)).toBe(true);
  });
  it('usapan pelan/pendek → TIDAK menutup (kartu memantul kembali)', () => {
    expect(swipeDownClose(30, 500)).toBe(false);
    expect(swipeDownClose(70, 900)).toBe(false);
  });
  it('ambang masuk akal', () => {
    expect(SWIPE_CLOSE_PX).toBeGreaterThanOrEqual(64);
    expect(SWIPE_CLOSE_PX).toBeLessThanOrEqual(160);
    expect(SWIPE_FLICK_PX).toBeLessThan(SWIPE_CLOSE_PX);
    expect(SWIPE_FLICK_MS).toBeGreaterThanOrEqual(150);
  });
});

describe('R107 — rectsEqual: pelacak cincin tak mengguncang render saat item diam', () => {
  it('kotak sama = true; bergeser / berubah ukuran = false', () => {
    expect(rectsEqual({ left: 1, top: 2, width: 3, height: 4 }, { left: 1, top: 2, width: 3, height: 4 })).toBe(true);
    expect(rectsEqual({ left: 1, top: 2, width: 3, height: 4 }, { left: 2, top: 2, width: 3, height: 4 })).toBe(false);
    expect(rectsEqual({ left: 1, top: 2, width: 3, height: 4 }, { left: 1, top: 3, width: 3, height: 4 })).toBe(false);
    expect(rectsEqual({ left: 1, top: 2, width: 3, height: 4 }, { left: 1, top: 2, width: 4, height: 4 })).toBe(false);
    expect(rectsEqual({ left: 1, top: 2, width: 3, height: 4 }, { left: 1, top: 2, width: 3, height: 5 })).toBe(false);
  });
});

describe('R107 — pemeriksaan sumber: fokus Quick Look + kartu kepala melayang', () => {
  const css = src('../src/styles/app.css');
  const gal = src('../src/screens/GalleryScreen.tsx');
  const vg = src('../src/components/VirtualGrid.tsx');
  const cm = src('../src/components/ContextMenu.tsx');
  const cam = src('../src/screens/CameraScreen.tsx');

  it('kain fokus Quick Look: isi galeri di-blur saat data-ql; kain menutupi gestur di kartu lain', () => {
    expect(css).toContain('.ql-scrim {');
    expect(css).toContain(".gal-wrap[data-ql='1'] > :not(.modal):not(.ql-scrim) { filter: blur(6px) saturate(.92); pointer-events: none; }");
    expect(gal).toContain("data-ql={peek ? '1' : undefined}");
    expect(gal).toContain('ql-scrim');
  });
  it('kepala galeri = SATU kartu pil melayang berkaca; isi digulir DI BAWAHNYA (topPad)', () => {
    expect(css).toContain('.ghead-card {');
    expect(css).toContain('.ghead {');
    expect(css).toContain('.gal-wrap {');
    expect(gal).toContain('ghead-card');
    expect(gal).toContain('gheadRef');
    expect(vg).toContain('topPad');
    expect(vg).toContain('onPinchCols');
  });
  it('cincin menu mengikuti ELEMEN asal — elemen hilang = menu ikut tutup (cincin tak yatim)', () => {
    expect(cm).toContain('anchorElAt');
    expect(cm).toContain('isConnected');
    expect(cm).toContain('rectsEqual');
  });
  it('menu via titik-tiga TIDAK menutup kartu Quick Look; aksi menu menutupnya', () => {
    expect(gal).toContain('onMenu={(x, y) => setCtx({ p: peek.p, x, y })}');
    expect(gal).toContain('setPeek(null); it.onClick();');
  });
  it('kartu Detail: usap ke bawah menutup (tombol tutup kini KANAN panah + MERAH — R108, lihat r108-closefront)', () => {
    expect(gal).toContain('className="dnav dclose"');
    expect(gal).toContain('swipeDownClose');
    expect(gal).toContain('sdY');
    expect(gal).not.toContain('className="mx" onClick={onClose} aria-label="Tutup tampilan"');
  });
  it('meter audio video: align TENGAH + setinggi tombol Frame (40px)', () => {
    const pm = css.split('\n').find((l) => l.startsWith('.peakmet')) ?? '';
    expect(pm).toContain('left: 50%');
    expect(pm).toContain('translateX(-50%)');
    expect(pm).toContain('height: 40px');
    expect(cam).toContain('className="peakmet"');
  });
  it('cubit grid tidak memicu tekan-lama Quick Look / menu (Cell mengecek bendera cubit)', () => {
    expect(gal).toContain('gridPinchActive()');
    expect(gal).toContain('onPinchCols={(d) => stepCols(d)}');
  });
  it('versi naik (R112: kini APP 3.05, paket 2.96.0, service worker v36 — Editor video OpenReel)', () => {
    expect(APP_VERSION).toBe('3.05');
    expect(JSON.parse(src('../package.json')).version).toBe('2.96.0');
    expect(src('../public/sw.js')).toContain("const VERSION = 'v36';");
  });
});
R112EOF
echo "   [OK] tests/r107-qlfocus.test.ts"

cat > tests/r108-closefront.test.ts <<'R112EOF'
// R108: DUA PERMINTAAN STAF 2026-12-02 — pemeriksaan sumber + urutan-z.
//  (1) KARTU PIL KEPALA GALERI SEND-TO-BACK SAAT KARTU DETAIL TERBUKA —
//      keluhan staf: "card bagian atas... nutupin tombol close" saat membuka
//      konten apa pun di galeri. Akar: .ghead (kartu pil kepala, z 60) DI ATAS
//      .modal (kartu Detail, z 50) → kaca pil menutupi tombol tutup di kepala
//      kartu Detail. Fix: z-index .ghead turun 60 → 45 (DI BAWAH semua .modal
//      z 50); tetap DI ATAS isi galeri, pil navigasi (z 10) & bilah pilih
//      (z 11); Quick Look (kain .ql-scrim z 70, kartu .qlk z 80), keyboard
//      (z 90) & menu konteks (z 9999) tetap DI ATAS kartu pil.
//  (2) TOMBOL TUTUP KARTU DETAIL pindah ke KANAN tombol panah (Berikutnya)
//      — dulu di kiri panah, kerap salah ketuk — dan dibuat MERAH
//      (.dnav.dclose #e5484d) "ngasih tahu kalau itu tombol close".
//  Versi naik: APP 3.01, paket 2.92.0, service worker v32.
import { describe, expect, it } from 'vitest';
import { readFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { APP_VERSION } from '../src/lib/settings';

const src = (rel: string) => readFileSync(fileURLToPath(new URL(rel, import.meta.url)), 'utf8');
const css = src('../src/styles/app.css');
const tokens = src('../src/styles/tokens.css');
const gal = src('../src/screens/GalleryScreen.tsx');

/** angka z-index dari baris aturan CSS (var(--z-*) diselesaikan dari tokens.css) */
const zRule = (sel: string): number => {
  const line = css.split('\n').find((l) => l.startsWith(`${sel} {`)) ?? '';
  const raw = ((line.match(/z-index:\s*([^;]+);/) ?? [])[1] ?? '').trim();
  if (raw.startsWith('var(')) {
    const name = raw.slice(4, -1); // var(--z-modal) -> --z-modal
    const t = tokens.match(new RegExp(`${name.replace(/[-]/g, '\\-')}:\\s*(\\d+)`));
    return t ? Number(t[1]) : NaN;
  }
  return Number(raw);
};

describe('R108 — urutan-z: kartu Detail DI DEPAN kartu pil kepala galeri', () => {
  it('.ghead (pil kepala) DI BAWAH .modal (kartu Detail) — pil send-to-back saat Detail terbuka', () => {
    expect(zRule('.ghead')).toBeLessThan(zRule('.modal'));
  });
  it('pil kepala tetap DI ATAS pil navigasi & isi galeri (tidak mundur terlalu jauh)', () => {
    expect(zRule('.ghead')).toBeGreaterThan(zRule('.bnav'));
    expect(zRule('.ghead')).toBe(45); // angka pasti — penurunan 60 -> 45, di bawah modal z 50
  });
  it('Quick Look & kainnya tetap DI ATAS pil kepala (fokus R107 tak terganggu)', () => {
    expect(zRule('.ql-scrim')).toBeGreaterThan(zRule('.ghead'));
    expect(zRule('.qlk')).toBeGreaterThan(zRule('.ghead'));
  });
  it('baris .ghead memakai z-index 45 (nilai 60 yang lama benar-benar diganti)', () => {
    expect(css).toContain('.ghead { position: absolute; top: 0; left: 0; right: 0; z-index: 45; padding: 8px 8px 0; pointer-events: none; }');
    expect(css).not.toContain('z-index: 60; padding: 8px 8px 0');
  });
});

describe('R108 — tombol tutup kartu Detail: KANAN panah + MERAH', () => {
  const d0 = gal.indexOf('<div className="dhead">');
  const dhead = gal.slice(d0, gal.indexOf('</div>', d0));
  it('urutan tombol di kepala kartu: (i) info → panah Berikutnya → ✕ tutup PALING KANAN', () => {
    const iInfo = dhead.indexOf('aria-label="Info detail item"');
    const iNext = dhead.indexOf('aria-label="Item berikutnya"');
    const iClose = dhead.indexOf('aria-label="Tutup tampilan"');
    expect(iInfo).toBeGreaterThan(-1);
    expect(iNext).toBeGreaterThan(-1);
    expect(iClose).toBeGreaterThan(-1);
    expect(iInfo).toBeLessThan(iNext); // info tetap di kiri panah
    expect(iNext).toBeLessThan(iClose); // tutup DI KANAN panah (dulu di kiri)
  });
  it('tombol tutup MERAH — latar/batas #e5484d; ditekan tetap merah gelap', () => {
    const line = css.split('\n').find((l) => l.startsWith('.dnav.dclose')) ?? '';
    expect(line).toContain('#e5484d');
    const active = css.split('\n').find((l) => l.startsWith('.dnav.dclose:active')) ?? '';
    expect(active).toContain('#c93a3f');
  });
  it('merah khusus tombol tutup — tombol panah biasa tak berubah', () => {
    const nav = css.split('\n').find((l) => l.startsWith('.dnav {')) ?? '';
    expect(nav).not.toContain('#e5484d');
  });
});

describe('R108 — versi naik', () => {
  it('APP 3.05, paket 2.96.0, service worker v36 (R112: Editor video OpenReel)', () => {
    expect(APP_VERSION).toBe('3.05');
    expect(JSON.parse(src('../package.json')).version).toBe('2.96.0');
    expect(src('../public/sw.js')).toContain("const VERSION = 'v36';");
  });
});
R112EOF
echo "   [OK] tests/r108-closefront.test.ts"

cat > tests/r109-vedit.test.ts <<'R112EOF'
// R109: UJI JALUR FASE 2 (antrean render server) — R112 TRIM:
// editor built-in (renderer-HP vedit-overlay/vedit-render) dipensiunkan
// (editing pindah ke aplikasi OpenReel di /editor/), jadi bagian overlay &
// klien dihapus; YANG DIPERTAHANKAN (fase 2 tetap disiapkan):
// 1) Kontrak timeline JSON v1 (shared/vedit.ts — kontrak bersama): validasi
//    menyeluruh, durasi, jendela overlay [from,to), payload job, TTL
//    heartbeat node, klaim basi, batas ukuran simpan.
// 2) Antrean render server (worker/src/vedit.ts): rute terdaftar lengkap
//    (kontrak jalur staff + agen node), heartbeat + claim dengan D1 palsu.
import { afterEach, describe, expect, it, vi } from 'vitest';
import {
  captionAt, defaultVeditTimeline, overlaysAt, timelineJson, validateVeditTimeline,
  veditClaimStale, veditDuration, veditJobPayload, veditNodeOnline,
  VEDIT_BLUR_MAX, VEDIT_MIN_TRIM_SEC, VEDIT_NODE_TTL_MS, VEDIT_SCHEMA_VERSION,
  type VeditTimeline,
} from '../shared/vedit';
import { veditRoutes } from '../worker/src/vedit';
import type { PhotoRec } from '../src/lib/types';

afterEach(() => {
  vi.unstubAllGlobals();
});

const tlOk = (over: Partial<VeditTimeline> = {}): VeditTimeline => ({
  v: 1,
  srcPhotoId: 'src-1',
  trim: { from: 0, to: 10 },
  texts: [{ id: 't1', text: 'Halo', pos: 'bc', size: 0.07, color: '#ffffff', from: 0, to: 5 }],
  captions: [{ id: 'c1', text: 'Selamat datang', from: 1, to: 4 }],
  blurs: [{ id: 'b1', x: 0.1, y: 0.2, w: 0.3, h: 0.25, strength: 16 }],
  watermark: true,
  watermarkText: 'OCAMI',
  music: { name: 'lagu.webm', photoId: 'au-1', volume: 0.7, duck: true },
  ...over,
});

describe('R109 — kontrak timeline JSON v1 (bersama HP & server)', () => {
  it('timeline sah lolos validasi + durasi = jendela trim', () => {
    const tl = tlOk();
    const c = validateVeditTimeline(tl, 30);
    expect(c.ok).toBe(true);
    if (c.ok) expect(c.duration).toBe(10);
    expect(veditDuration(tl)).toBe(10);
  });

  it('versi salah / bentuk salah ditolak dengan pesan', () => {
    expect(validateVeditTimeline(null).ok).toBe(false);
    const bad = { ...tlOk(), v: 2 };
    expect(validateVeditTimeline(bad).ok).toBe(false);
    expect(validateVeditTimeline({ ...tlOk(), srcPhotoId: '' }).ok).toBe(false);
  });

  it('trim: terlalu pendek / negatif / melewati durasi sumber ditolak', () => {
    expect(validateVeditTimeline(tlOk({ trim: { from: 0, to: 0.5 } })).ok).toBe(false);
    expect(validateVeditTimeline(tlOk({ trim: { from: -1, to: 9 } })).ok).toBe(false);
    expect(validateVeditTimeline(tlOk({ trim: { from: 0, to: 11 } }), 10).ok).toBe(false);
    expect(validateVeditTimeline(tlOk({ trim: { from: 0, to: 10 } }), 10).ok).toBe(true);
    expect(VEDIT_MIN_TRIM_SEC).toBeGreaterThanOrEqual(1);
  });

  it('overlay: batas jumlah, teks kosong/kepanjangan, posisi & warna sah, jendela waktu', () => {
    const many = Array.from({ length: 17 }, (_, i) => ({ id: `c${i}`, text: `x${i}`, from: 0, to: 2 }));
    expect(validateVeditTimeline(tlOk({ captions: many })).ok).toBe(false);
    expect(validateVeditTimeline(tlOk({ texts: [{ ...tlOk().texts[0]!, text: '' }] })).ok).toBe(false);
    expect(validateVeditTimeline(tlOk({ texts: [{ ...tlOk().texts[0]!, text: 'x'.repeat(201) }] })).ok).toBe(false);
    expect(validateVeditTimeline(tlOk({ texts: [{ ...tlOk().texts[0]!, pos: 'xx' as never }] })).ok).toBe(false);
    expect(validateVeditTimeline(tlOk({ texts: [{ ...tlOk().texts[0]!, color: 'ffffff' }] })).ok).toBe(false);
    expect(validateVeditTimeline(tlOk({ texts: [{ ...tlOk().texts[0]!, to: 0 }] })).ok).toBe(false);
  });

  it('blur: di luar frame / kekuatan liar ditolak', () => {
    expect(validateVeditTimeline(tlOk({ blurs: [{ id: 'b', x: 0.8, y: 0, w: 0.5, h: 0.5, strength: 16 }] })).ok).toBe(false);
    expect(validateVeditTimeline(tlOk({ blurs: [{ id: 'b', x: 0, y: 0, w: 0.5, h: 0.5, strength: 3 }] })).ok).toBe(false);
    expect(validateVeditTimeline(tlOk({ blurs: [{ id: 'b', x: 0, y: 0, w: 0.5, h: 0.5, strength: VEDIT_BLUR_MAX + 1 }] })).ok).toBe(false);
  });

  it('musik & tanda air: volume liar / teks kepanjangan ditolak', () => {
    expect(validateVeditTimeline(tlOk({ music: { name: 'm', photoId: 'au', volume: 1.5, duck: false } })).ok).toBe(false);
    expect(validateVeditTimeline(tlOk({ watermarkText: 'x'.repeat(61) })).ok).toBe(false);
    expect(validateVeditTimeline(tlOk({ watermark: false })).ok).toBe(true);
  });

  it('jendela overlay [from,to): aktif di from, mati tepat di to; takarir terakhir menang', () => {
    const tl = tlOk();
    expect(overlaysAt(tl, 1).captions).toHaveLength(1);   // from → aktif
    expect(overlaysAt(tl, 4).captions).toHaveLength(0);   // to → mati
    expect(overlaysAt(tl, 0).texts).toHaveLength(1);
    expect(overlaysAt(tl, 5).texts).toHaveLength(0);
    const t2 = tlOk({ captions: [{ id: 'c1', text: 'a', from: 1, to: 4 }, { id: 'c2', text: 'b', from: 1, to: 4 }] });
    expect(captionAt(t2, 2)?.text).toBe('b');
  });

  it('payload job = photoId + salinan-dalam timeline (mutasi payload tak menyentuh asli)', () => {
    const tl = tlOk();
    const pl = veditJobPayload(tl);
    expect(pl.photoId).toBe('src-1');
    expect(pl.timeline.v).toBe(VEDIT_SCHEMA_VERSION);
    (pl.timeline as { trim: { to: number } }).trim.to = 99;
    expect(tl.trim.to).toBe(10);
  });

  it('default: watermark nyala, trim diklem ke durasi & plafon 5 menit', () => {
    const d = defaultVeditTimeline('p1', 90, 'Yayasan OCAMI');
    expect(d.watermark).toBe(true);
    expect(d.watermarkText).toBe('Yayasan OCAMI');
    expect(d.trim).toEqual({ from: 0, to: 90 });
    expect(defaultVeditTimeline('p1', 99999, 'x').trim.to).toBe(300);
    expect(defaultVeditTimeline('p1', 0.2, 'x').trim.to).toBeGreaterThanOrEqual(1);
  });

  it('heartbeat node & klaim basi (kontrak TTL fase 2)', () => {
    const t = 1_000_000;
    expect(veditNodeOnline(t - VEDIT_NODE_TTL_MS + 1, t)).toBe(true);
    expect(veditNodeOnline(t - VEDIT_NODE_TTL_MS, t)).toBe(false);
    expect(veditClaimStale(t - 31 * 60_000, t)).toBe(true);
    expect(veditClaimStale(t - 29 * 60_000, t)).toBe(false);
  });

  it('timelineJson: string JSON; terlalu besar melempar', () => {
    expect(typeof timelineJson(tlOk())).toBe('string');
    const huge = { ...tlOk(), watermarkText: 'x'.repeat(70_000) };
    expect(() => timelineJson(huge as VeditTimeline)).toThrow();
  });
});

describe('R109 — antrean render server: rute worker (kontrak jalur fase 2)', () => {
  const ROUTES = [
    'POST /api/vedit/jobs',
    'GET /api/vedit/jobs',
    'GET /api/vedit/jobs/:id',
    'POST /api/vedit/jobs/:id/cancel',
    'GET /api/vedit/nodes',
    'POST /api/vedit/nodes/:id/heartbeat',
    'POST /api/vedit/jobs/:id/claim',
    'POST /api/vedit/jobs/:id/result',
  ];
  it('semua rute terdaftar & polanya cocok dengan jalur sesungguhnya', () => {
    for (const r of ROUTES) {
      const [m, p] = r.split(' ');
      const hit = veditRoutes.find((x) => x.method === m && x.pattern.test(p));
      expect(hit, r).toBeTruthy();
    }
    expect(veditRoutes.length).toBe(ROUTES.length);
  });

  // D1 palsu — cukup untuk jalur agen node (tanpa sesi staff)
  function fakeDB() {
    const stmts: { sql: string; args: unknown[] }[] = [];
    const mk = (sql: string): Record<string, unknown> => ({
      bind: (...args: unknown[]) => { stmts.push({ sql, args }); return mk(sql); },
      first: async () => null,
      run: async () => ({ meta: { changes: 0 } }),
      all: async () => ({ results: [] }),
    });
    return { stmts, db: { prepare: (s: string) => mk(s), batch: async () => undefined } };
  }
  const KEY = 'k'.repeat(24);
  const call = async (path: string, body?: unknown) => {
    const { db, stmts } = fakeDB();
    const req = new Request(`https://app.test${path}`, {
      method: 'POST',
      headers: { 'x-node-key': KEY, 'content-type': 'application/json' },
      body: body === undefined ? undefined : JSON.stringify(body),
    });
    const hit = veditRoutes.find((x) => x.method === 'POST' && x.pattern.test(path));
    if (!hit) throw new Error('rute tidak ditemukan: ' + path);
    const m = hit.pattern.exec(path);
    const res = await hit.handler({ req, env: { DB: db, RENDER_NODE_KEYS: KEY } as never, ctx: {} as never, url: new URL(`https://app.test${path}`), params: m?.groups ?? {} });
    return { stmts, res };
  };

  it('heartbeat node: upsert label+caps+last_seen, TTL dibalas', async () => {
    const { res, stmts } = await call('/api/vedit/nodes/pc-media/heartbeat', { label: 'PC Media', caps: ['ffmpeg', 'remotion'] });
    const j = await res.json() as { ok: boolean; ttlMs: number };
    expect(j.ok).toBe(true);
    expect(j.ttlMs).toBe(VEDIT_NODE_TTL_MS);
    expect(stmts[0]!.sql).toContain('INSERT INTO vedit_nodes');
    expect(stmts[0]!.args[0]).toBe('pc-media');
    expect(String(stmts[0]!.args[1])).toBe('PC Media');
    expect(JSON.parse(String(stmts[0]!.args[2]))).toEqual(['ffmpeg', 'remotion']);
  });

  it('kunci node salah → 401; antrean kosong → pending:false', async () => {
    const bad = new Request('https://app.test/api/vedit/nodes/x/heartbeat', { method: 'POST', headers: { 'x-node-key': 'pendek' } });
    const hit = veditRoutes.find((x) => x.method === 'POST' && x.pattern.test('/api/vedit/nodes/x/heartbeat'))!;
    await expect(hit.handler({ req: bad, env: { DB: fakeDB().db, RENDER_NODE_KEYS: KEY } as never, ctx: {} as never, url: new URL('https://app.test/x'), params: { id: 'x' } })).rejects.toThrow();
    const { res } = await call('/api/vedit/jobs/next/claim');
    const j = await res.json() as { pending: boolean };
    expect(j.pending).toBe(false);
  });
});

R112EOF
echo "   [OK] tests/r109-vedit.test.ts"

cat > tests/r112-editor-wiring.test.ts <<'R112EOF'
// R112: UJI KABELAN EDITOR VIDEO OPENREEL — bagian TANPA dist (dist diuji di
// r112-editor-dist.test.ts yang hanya lulus setelah langkah unduh editor).
// Yang diuji di sini:
// 1) Tautan & gerbang: lib/editorlink (WebCodecs), tombol pil navigasi bawah,
//    alat video kartu Detail, menu konteks video — semuanya menuju /editor/.
// 2) Editor built-in lama (R109/R110/R111) benar-benar dicabut:
//    VideoEditor/VeditStudio/vedit-client/vedit-render/vedit-overlay + 2 test
//    lamanya hilang; FrameStrip (tinjau) + lib videoeditor (konversi MP4) +
//    lib videostudio (filmstrip/fmtDur) TETAP ada.
// 3) Fase 2 tetap disiapkan: shared/vedit.ts (kontrak timeline JSON v1) +
//    worker/src/vedit.ts (antrean render + node heartbeat) tak tersentuh.
// 4) Infrastruktur build CI ada: workflow + scripts/editor/* + editor-dist.sha
//    + up-gh tidak mengemas public/editor + .gitignore mengecualikannya.
// 5) SW v36 menangani /editor/ (navigasi jaringan-dulu, kunci cache tetap).
import { describe, expect, it } from 'vitest';
import { existsSync, readFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { openreelSupported, openVideoEditor } from '../src/lib/editorlink';

const root = fileURLToPath(new URL('..', import.meta.url));
const read = (p: string) => readFileSync(root + p, 'utf8');

describe('R112 tautan editor: lib/editorlink', () => {
  it('tanpa window (node): tidak didukung & tidak menavigasi', () => {
    expect(openreelSupported()).toBe(false);
    expect(openVideoEditor()).toBe(false);
  });
});

describe('R112 kabelan UI ke /editor/', () => {
  it('pil navigasi bawah punya tombol Editor yang membuka /editor/', () => {
    const nav = read('src/components/BottomNav.tsx');
    expect(nav).toContain("openVideoEditor, openreelSupported } from '../lib/editorlink'");
    expect(nav).toContain('<Clapperboard size={21} />');
    expect(nav).toContain('<span>Editor</span>');
  });
  it('kartu Detail video: alat + panel + tombol pembuka editor', () => {
    const g = read('src/screens/GalleryScreen.tsx');
    expect(g).toContain("import { openVideoEditor } from '../lib/editorlink'");
    expect(g).toContain("vtool === 'editor'");
    expect(g).toContain('onClick={goEditor}');
    expect(g).toContain('Buka Editor video');
  });
  it('menu konteks video membuka editor (tanpa gerbang mesin lama)', () => {
    const g = read('src/screens/GalleryScreen.tsx');
    expect(g).toContain(`label: 'Edit video…'`);
    expect(g).not.toContain('setVedSel');
  });
});

describe('R112 editor built-in lama dicabut, yang dipakai tetap', () => {
  it('berkas editor lama hilang', () => {
    for (const f of [
      'src/components/VideoEditor.tsx', 'src/components/VeditStudio.tsx',
      'src/lib/vedit-client.ts', 'src/lib/vedit-render.ts', 'src/lib/vedit-overlay.ts',
      'tests/r110-vedit-timeline.test.ts', 'tests/r111-capcutfeel.test.ts',
    ]) expect(existsSync(root + f), f).toBe(false);
  });
  it('galeri tidak lagi mengimpor/membuka komponen editor lama', () => {
    const g = read('src/screens/GalleryScreen.tsx');
    expect(g).not.toContain("'../components/VideoEditor'");
    expect(g).not.toContain("'../components/VeditStudio'");
    expect(g).not.toContain('setVeOpen');
    expect(g).not.toContain('setVsOpen');
    expect(g).not.toContain("vtool === 'trim'");
    expect(g).not.toContain("vtool === 'studio'");
  });
  it('yang masih dipakai tetap ada (FrameStrip tinjauan + konversi MP4 + filmstrip)', () => {
    for (const f of [
      'src/components/FrameStrip.tsx', 'src/lib/videoeditor.ts', 'src/lib/videostudio.ts',
    ]) expect(existsSync(root + f), f).toBe(true);
    expect(read('src/screens/ReviewScreen.tsx')).toContain("import('../components/FrameStrip')");
  });
});

describe('R112 fase 2 (render server) tetap disiapkan', () => {
  it('kontrak timeline JSON v1 + antrean worker tak tersentuh', () => {
    expect(read('shared/vedit.ts')).toContain('VeditTimeline');
    const w = read('worker/src/vedit.ts');
    expect(w).toContain('/api/vedit/jobs');
    expect(w).toContain('vedit_nodes');
  });
});

describe('R112 infrastruktur build CI editor', () => {
  it('workflow + resep build + SHA terpaku ada', () => {
    expect(read('.github/workflows/editor-build.yml')).toContain('Augani/openreel-video');
    for (const f of [
      'scripts/editor/build-openreel.sh', 'scripts/editor/patch-openreel.sh',
      'scripts/editor/postprocess-openreel.mjs', 'scripts/editor/vite.config.ocami.ts',
    ]) expect(existsSync(root + f), f).toBe(true);
    expect(read('editor-dist.sha').trim()).toMatch(/^[0-9a-f]{40}$/);
  });
  it('dist editor tidak ikut ter-push ke GitHub (hasil build, bukan sumber)', () => {
    expect(read('.gitignore')).toContain('public/editor/');
    expect(read('up-gh.sh')).toContain("--exclude='./public/editor'");
  });
});

describe('R112 SW v36 menangani /editor/', () => {
  it('versi naik + cabang khusus editor sebelum navigasi umum', () => {
    const sw = read('public/sw.js');
    expect(sw).toContain("const VERSION = 'v36'");
    expect(sw).toContain("url.pathname === '/editor' || url.pathname.startsWith('/editor/')");
    expect(sw).toContain("'/editor/index.html'");
    const navPos = sw.indexOf('if (req.mode === \'navigate\') {');
    const editorPos = sw.indexOf("url.pathname === '/editor'");
    expect(editorPos).toBeGreaterThan(-1);
    expect(editorPos).toBeLessThan(navPos);
  });
  it('headers editor: COOP/COEP + cache immutable untuk aset di-hash', () => {
    const h = read('public/_headers');
    expect(h).toContain('/editor/*');
    expect(h).toContain('Cross-Origin-Embedder-Policy: require-corp');
    expect(h).toContain('/editor/assets/*');
  });
});
R112EOF
echo "   [OK] tests/r112-editor-wiring.test.ts"

cat > tests/r112-editor-dist.test.ts <<'R112EOF'
// R112: UJI DIST EDITOR OPENREEL — hanya lulus SETELAH dist diekstrak ke
// public/editor/ (di VPS: langkah unduh r112.sh; di sandbox dist sengaja
// TIDAK ada — build butuh RAM 16 GB, urusan CI). Menjalankan suite penuh di
// VPS menjaga dist tak pernah absen saat deploy.
import { describe, expect, it } from 'vitest';
import { existsSync, readdirSync, readFileSync, statSync } from 'node:fs';
import { fileURLToPath } from 'node:url';

const root = fileURLToPath(new URL('..', import.meta.url));
const dist = root + 'public/editor/';
const exists = existsSync(dist + 'index.html');

describe('R112 dist editor OpenReel ada di public/editor/', () => {
  it('index.html ada + shell editor (root mount point)', () => {
    expect(exists, 'dist editor belum ada — jalankan langkah unduh editor (lihat scripts/editor/README.md)').toBe(true);
    const html = readFileSync(dist + 'index.html', 'utf8');
    expect(html).toContain('id="root"');
    expect(html).toContain('<title>Editor Video</title>');
  });
  it('semua rujukan path RELATIF (melayani di bawah /editor/) — tanpa absolut root', () => {
    expect(exists).toBe(true);
    const html = readFileSync(dist + 'index.html', 'utf8');
    expect(html).not.toMatch(/(?:src|href)="\//);
    expect(html).toMatch(/(?:src|href)="\.\/assets\//);
  });
  it('SW/_headers/_redirects/manifest bawaan OpenReel TIDAK ikut (dikelola aplikasi utama)', () => {
    expect(exists).toBe(true);
    for (const f of ['sw.js', '_headers', '_redirects', 'manifest.json']) {
      expect(existsSync(dist + f), `public/editor/${f} tidak boleh ada`).toBe(false);
    }
  });
  it('aset build ada + ort runtime (wasm AI) ikut terkemas', () => {
    expect(exists).toBe(true);
    const assets = readdirSync(dist + 'assets');
    expect(assets.filter((f) => f.endsWith('.js')).length).toBeGreaterThan(3);
    expect(existsSync(dist + 'ort/ort-wasm-simd-threaded.jsep.wasm')).toBe(true);
  });
  it('font terkurasi (bukan 271 berkas — sisanya on-demand dari Google Fonts)', () => {
    expect(exists).toBe(true);
    const woff = readdirSync(dist + 'fonts').filter((f) => f.endsWith('.woff2'));
    expect(woff.length).toBeGreaterThan(10);
    expect(woff.length).toBeLessThan(140);
  });
  it('pagar kuota aset Cloudflare: < 450 berkas total, tak ada berkas > 25 MiB', () => {
    expect(exists).toBe(true);
    const files: string[] = [];
    (function walk(d: string) { for (const e of readdirSync(d, { withFileTypes: true })) { const p = d + '/' + e.name; if (e.isDirectory()) walk(p); else files.push(p); } })(dist);
    expect(files.length).toBeLessThan(450);
    for (const f of files) expect(statSync(f).size, f).toBeLessThan(25 * 1024 * 1024);
  });
});
R112EOF
echo "   [OK] tests/r112-editor-dist.test.ts"

cat > .github/workflows/editor-build.yml <<'R112EOF'
# R112 — EDITOR VIDEO (OpenReel): bangun dist editor dan simpan ke cabang
# `editor-dist` (satu commit, tanpa history — repo tetap ramping).
#
# Kenapa di GitHub Actions, bukan di VPS: build openreel-video (±130 ribu
# baris + three.js + transformers) butuh > 4 GB RAM — sudah dicoba di mesin
# 4 GB dan GAGAL (OOM di fase transform). Runner Actions (publik, 16 GB)
# melewatkannya dengan mudah; repo ini publik jadi menitnya gratis.
#
# Pemicu:
#   * workflow_dispatch — dipanggil dari VPS oleh r112.sh (gh workflow run)
#     dengan input openreel_sha (commit openreel-video yang dipaku).
#   * push ke cabang test-editor-build — dipakai untuk memverifikasi resep
#     build ini dari cabang uji (hasilnya tetap disimpan ke editor-dist).
#
# Hasil: cabang `editor-dist` berisi editor-dist.tar.gz (dist siap ekstrak
# ke public/editor/) + editor-dist.sha (commit openreel yang dibangun —
# kunci pencocokan di r112.sh) + dist-file-count.txt (bukti jumlah file).
name: Editor Video Build (OpenReel)

on:
  workflow_dispatch:
    inputs:
      openreel_sha:
        description: 'Commit SHA Augani/openreel-video yang dibangun'
        required: true
        type: string
  push:
    branches: [test-editor-build]

concurrency:
  group: editor-dist-build
  cancel-in-progress: true

permissions:
  contents: write

jobs:
  build:
    name: Bangun dist editor
    runs-on: ubuntu-latest
    timeout-minutes: 40
    env:
      # Commit yang dipaku (default = versi terverifikasi R112)
      OPENREEL_SHA: ${{ inputs.openreel_sha || 'b8f00fd2f1aa3b40baaf5730eb34ca7ca1cd396f' }}
    steps:
      - name: Checkout repo galeri (resep build)
        uses: actions/checkout@v4

      - name: Checkout Augani/openreel-video pada commit terpaku
        uses: actions/checkout@v4
        with:
          repository: Augani/openreel-video
          ref: ${{ env.OPENREEL_SHA }}
          path: openreel

      - name: Pasang pnpm
        uses: pnpm/action-setup@v4
        with:
          version: 11.7.0

      - name: Pasang Node.js
        uses: actions/setup-node@v4
        with:
          node-version: '22'
          cache: 'pnpm'
          cache-dependency-path: openreel/pnpm-lock.yaml

      - name: Bangun dist editor (install + wasm + tambalan + vite + pasca-proses)
        run: bash scripts/editor/build-openreel.sh "$OPENREEL_SHA" openreel

      - name: Simpan artefak (cadangan 90 hari)
        uses: actions/upload-artifact@v4
        with:
          name: editor-dist
          path: |
            openreel/editor-dist.tar.gz
            openreel/editor-dist.sha
          retention-days: 90
          if-no-files-found: error

      - name: Dorong ke cabang editor-dist (history tunggal — repo tetap ramping)
        run: |
          set -euo pipefail
          cd openreel/apps/web/dist
          cp ../../editor-dist.sha .
          git init -q -b editor-dist
          git config user.name "fcam-ci"
          git config user.email "fcam-ci@users.noreply.github.com"
          git add -A
          git commit -q -m "editor-dist: built from openreel ${OPENREEL_SHA}"
          git remote add origin "https://x-access-token:${GITHUB_TOKEN}@github.com/${GITHUB_REPOSITORY}.git"
          git push -f origin editor-dist
        env:
          GITHUB_TOKEN: ${{ secrets.GITHUB_TOKEN }}
          OPENREEL_SHA: ${{ env.OPENREEL_SHA }}
R112EOF
echo "   [OK] .github/workflows/editor-build.yml"

cat > scripts/editor/README.md <<'R112EOF'
# Editor Video — OpenReel (R112)

Editor video aplikasi galeri sekolah kini adalah **OpenReel**
(github.com/Augani/openreel-video, MIT): editor penuh ala CapCut — linimasa
multi-jalur, teks/takarir, transisi, efek, keyframe, musik, ekspor MP4 — yang
berjalan 100% di perangkat pemakai (WebCodecs/WebGPU). Media tidak pernah
diunggah untuk diedit (sesuai UU PDP). Editor built-in R109/R110/R111
("Studio video") dipensiunkan; konversi WebM→MP4, FrameStrip (tinjau), dan
jalur render server fase 2 (timeline JSON v1 + /api/vedit/* + D1
vedit_jobs/vedit_nodes) TETAP dipakai.

## Di mana editor ini berada

- **Sumber**: `Augani/openreel-video` pada commit yang dipaku — lihat
  `editor-dist.sha` di akar repo (R112: `b8f00fd2…`).
- **Build**: `.github/workflows/editor-build.yml` (GitHub Actions — build
  butuh > 4 GB RAM; JANGAN build di VPS/HP). Hasil: cabang `editor-dist`
  (satu commit: `editor-dist.tar.gz` + `editor-dist.sha`).
- **Pemasangan di VPS**: r112.sh mengunduh cabang itu, mencocokkan
  `editor-dist.sha`, lalu mengekstrak ke `public/editor/` — ikut ter-deploy
  sebagai aset statis di path `/editor/`.
- **Buka dari aplikasi**: pil navigasi bawah → **Editor**; alat video di kartu
  Detail; menu konteks video. Semua menuju `/editor/` (halaman penuh).

## Memperbarui versi OpenReel

1. Pilih commit baru di Augani/openreel-video, tulis SHA lengkapnya ke
   `editor-dist.sha` (akar repo ini), commit + push.
2. Jalankan dari VPS (butuh `gh` ter-login, sudah ada):
   `gh workflow run "Editor Video Build (OpenReel)" --ref main -f openreel_sha=<SHA>`
3. Tunggu cabang `editor-dist` berisi SHA baru (± 5-10 menit), lalu ekstrak:
   `git fetch origin editor-dist --depth=1`
   `git show FETCH_HEAD:editor-dist.tar.gz > e.tgz && rm -rf public/editor && mkdir public/editor && tar -xzf e.tgz -C public/editor && rm e.tgz`
4. `npm run deploy`.

## Berkas di folder ini

- `build-openreel.sh` — resep build utama (dipakai workflow; install penuh →
  build:wasm (AssemblyScript) → tambalan → vite build → pasca-proses → kemas).
- `patch-openreel.sh` — tambalan integrasi: path absolut root → relatif di
  `index.html` (aman di /editor/) + mematikan manajer service worker bawaan
  (SW /editor/ dikelola `public/sw.js` aplikasi utama, bukan SW bawaan
  OpenReel yang mem-precache "/"). Gagal keras bila baris sasaran berubah.
- `vite.config.ocami.ts` — config build web-mode + base relatif + pelipatan
  chunk kecil + tanpa laporan gzip (hemat RAM build).
- `postprocess-openreel.mjs` — buang `sw.js`/`_headers`/`_redirects`/
  `manifest.json` dari dist, kurasi font (14 keluarga offline; sisanya
  on-demand dari Google Fonts — mekanisme asli OpenReel), judul "Editor
  Video", pagar ukuran (≤ 25 MiB/berkas, < 450 berkas, tanpa rujukan
  absolut root).

## Kenapa bukan build lokal di VPS

Sudah dicoba di mesin 4 GB RAM: `vite build` OOM di fase transform (graph
±130 ribu baris + three.js + transformers). Runner Actions publik (16 GB)
melewatinya mudah, gratis, dan tercatat. Dist = artefak build yang bisa
direproduksi ulang kapan pun dari SHA yang dipaku.
R112EOF
echo "   [OK] scripts/editor/README.md"

cat > scripts/editor/build-openreel.sh <<'R112EOF'
#!/usr/bin/env bash
# R112 — BANGUN DIST EDITOR VIDEO (OpenReel) untuk aplikasi galeri sekolah.
#
# Dipakai oleh .github/workflows/editor-build.yml (runner Actions, RAM 16 GB).
# JANGAN dijalankan di VPS/HP — build butuh lebih dari 4 GB RAM (sudah dicoba
# di mesin 4 GB: gagal OOM di fase transform). Rebuild cukup dari Actions.
#
# Pemakaian:  bash scripts/editor/build-openreel.sh <openreel_sha> <dir_openreel>
# Hasil:
#   <dir_openreel>/apps/web/dist        — dist siap ekstrak ke public/editor/
#   <dir_openreel>/editor-dist.tar.gz   — dist terkemas (untuk cabang editor-dist)
#   <dir_openreel>/editor-dist.sha      — commit openreel yang dibangun
set -euo pipefail
SHA="${1:?pemakaian: build-openreel.sh <openreel_sha> <dir_openreel>}"
SRC="${2:?pemakaian: build-openreel.sh <openreel_sha> <dir_openreel>}"
RESEP="$(cd "$(dirname "$0")" && pwd)"
cd "$SRC"

echo "== 1. pasang dependensi (penuh — build:wasm butuh devDeps @openreel/core) =="
pnpm install --frozen-lockfile

echo "== 2. bangun modul wasm (fft/wav/beat — AssemblyScript) =="
pnpm --filter @openreel/core build:wasm

echo "== 3. terapkan tambalan integrasi (path index.html + matikan SW bawaan) =="
bash "$RESEP/patch-openreel.sh" .

echo "== 4. vite build (config OCAMI: base relatif + hemat RAM) =="
cp "$RESEP/vite.config.ocami.ts" apps/web/vite.config.ocami.ts
( cd apps/web && NODE_OPTIONS=--max-old-space-size=7000 pnpm exec vite build --config vite.config.ocami.ts )

echo "== 5. pasca-proses (buang SW/_headers/_redirects/manifest, kurasi font, judul, pagar ukuran) =="
node "$RESEP/postprocess-openreel.mjs" apps/web/dist

echo "== 6. kemas =="
rm -f editor-dist.tar.gz
( cd apps/web/dist && tar -czf ../../editor-dist.tar.gz . )
echo "$SHA" > editor-dist.sha
echo "dist: $(du -sh apps/web/dist | cut -f1), $(find apps/web/dist -type f | wc -l) file, tar: $(du -sh editor-dist.tar.gz | cut -f1)"
echo "[OK] dist editor siap — commit openreel: $SHA"
R112EOF
echo "   [OK] scripts/editor/build-openreel.sh"

cat > scripts/editor/patch-openreel.sh <<'R112EOF'
#!/usr/bin/env bash
# R112 — TAMBALAN INTEGRASI atas pohon sumber Augani/openreel-video.
# Idempoten + gagal KERAS bila baris sasaran berubah di hulu (biar terlihat,
# bukan diam-diam tidak diterapkan).
#
# Pemakaian: bash patch-openreel.sh <akar openreel>
set -euo pipefail
ROOT="${1:?pemakaian: patch-openreel.sh <akar openreel>}"
cd "$ROOT"

# (1) index.html: rujukan path absolut root ("/favicon.svg" dst) dibuat
#     relatif — editor dilayani di bawah path /editor/, bukan di root domain.
#     (Trik yang sama dipakai build desktop mereka — desktopHtmlPlugin.)
sed -i 's|href="/favicon.svg"|href="./favicon.svg"|' apps/web/index.html
sed -i 's|href="/manifest.json"|href="./manifest.json"|' apps/web/index.html
sed -i 's|href="/icons/|href="./icons/|g' apps/web/index.html
sed -i 's|href="/fonts/google-fonts.css"|href="./fonts/google-fonts.css"|' apps/web/index.html

# (2) service worker bawaan DIMATIKAN: manajer SW mereka meregistrasi
#     "/sw.js" scope "/" = SW-nya aplikasi utama (FCAM). Kalau dibiarkan,
#     kode mereka bisa saja unregister/postMessage ke SW aplikasi — staf
#     bisa kehilangan PWA offline. SW /editor/ dikelola SW aplikasi utama
#     (public/sw.js v36); dist sw.js bawaan dibuang di postprocess.
sed -i 's|    return typeof navigator !== "undefined" \&\& "serviceWorker" in navigator;|    return false; // OCAMI: SW dikelola aplikasi utama (public/sw.js) — jangan disentuh|' apps/web/src/services/service-worker.ts

# Pagar: kedua tambalan HARUS benar-benar menempel (kalau tidak: hulu berubah).
grep -q 'href="./favicon.svg"' apps/web/index.html
grep -q 'return false; // OCAMI' apps/web/src/services/service-worker.ts
grep -q 'href="./fonts/google-fonts.css"' apps/web/index.html
echo "[OK] tambalan integrasi diterapkan (path relatif + SW bawaan mati)"
R112EOF
echo "   [OK] scripts/editor/patch-openreel.sh"

cat > scripts/editor/postprocess-openreel.mjs <<'R112EOF'
#!/usr/bin/env node
// R112 — PASCA-PROSES dist editor OpenReel sebelum dikemas.
//
// 1. Buang berkas yang TIDAK boleh ikut ke hosting /editor/:
//    - sw.js            → SW /editor/ dikelola SW aplikasi utama (public/sw.js
//                          v36); dua SW dengan path absolut root akan saling
//                          ganggu (SW bawaan OpenReel mem-precache "/" — shell
//                          aplikasi utama!).
//    - _headers/_redirects → aturan OpenReel "/*" (COOP/COEP/X-Frame-Options
//                          DENY untuk SEMUA path) akan menimpa aturan aplikasi
//                          utama. Atribut header editor dipasang di
//                          public/_headers (R112) dengan path /editor/*.
//    - manifest.json    → start_url-nya "/" (salah untuk subpath; editor
//                          dibuka dari dalam aplikasi, bukan PWA sendiri).
// 2. KURASI FONT: dari 55 keluarga (271 berkas woff2) disisakan 14 keluarga
//    yang paling terpakai (UI + teks video populer) — file dist turun ~200
//    berkas (batas aman kuota aset Cloudflare). Keluarga lain TIDAK hilang
//    dari editor: pemilih font tetap menawarkannya dan OpenReel mengambilnya
//    on-demand dari fonts.googleapis.com (logika asli mereka, project-fonts).
// 3. Judul + bahasa: "Editor Video", lang="id".
// 4. Pagar ukuran (kegagalan = build MERAH, terlihat di CI):
//    - tidak ada berkas > 25 MiB (batas aset Cloudflare Workers)
//    - total berkas < 450 (batas aman di bawah kuota 500 aset)
//    - index.html tidak lagi memuat rujukan absolut root ('src="/' / 'href="/')
// Pemakaian: node postprocess-openreel.mjs <dir_dist>
import { readdirSync, readFileSync, rmSync, statSync, writeFileSync } from 'node:fs';
import { join } from 'node:path';

const dist = process.argv[2];
if (!dist) { console.error('pemakaian: postprocess-openreel.mjs <dir_dist>'); process.exit(1); }

// --- 1. buang berkas yang tidak ikut -------------------------------------------------
for (const f of ['sw.js', '_headers', '_redirects', 'manifest.json']) {
  const p = join(dist, f);
  try { rmSync(p); console.log(`  buang: ${f}`); } catch { /* memang tak ada */ }
}

// --- 2. kurasi font -------------------------------------------------------------------
// UI pakai Inter (index.css/tailwind) + initialFamilies project-fonts.ts
// (Geist/Geist Mono tidak boleh hilang) + keluarga teks-video populer.
const KEEP_FAMILIES = new Set([
  'Inter', 'Geist', 'Geist Mono',
  'Poppins', 'Montserrat', 'Bebas Neue', 'Oswald', 'Lobster', 'Pacifico',
  'Dancing Script', 'Caveat', 'Anton', 'Bangers', 'Press Start 2P',
]);
const fontsDir = join(dist, 'fonts');
const cssPath = join(fontsDir, 'google-fonts.css');
if (readFileSync(cssPath, 'utf8').includes('@font-face')) {
  const css = readFileSync(cssPath, 'utf8');
  const blocks = css.split(/(?=@font-face)/g);
  const kept = [];
  const dropped = [];
  for (const b of blocks) {
    const fam = /font-family:\s*['"]([^'"]+)['"]/.exec(b)?.[1];
    if (!fam || KEEP_FAMILIES.has(fam)) kept.push(b); else dropped.push(b);
  }
  const urls = (text) => [...text.matchAll(/url\(\s*['"]?([^)'"\s]+\.woff2?)['"]?\s*\)/g)].map((m) => m[1].split('/').pop());
  const keepFiles = new Set(urls(kept.join('')));
  writeFileSync(cssPath, kept.join(''));
  let removed = 0;
  for (const f of readdirSync(fontsDir)) {
    if (f.endsWith('.woff2') && !keepFiles.has(f)) { rmSync(join(fontsDir, f)); removed++; }
  }
  console.log(`  font: ${keepFiles.size} berkas dipertahankan (${KEEP_FAMILIES.size} keluarga), ${removed} dibuang (sisanya on-demand dari Google Fonts)`);
}

// --- 3. judul + bahasa ----------------------------------------------------------------
const idx = join(dist, 'index.html');
let html = readFileSync(idx, 'utf8');
html = html.replace('<title>OpenReel Video - Professional Video Editor</title>', '<title>Editor Video</title>');
html = html.replace('<html lang="en">', '<html lang="id">');
// manifest.json sudah dibuang (PWA utama yang punya manifest) — buang juga
// tautannya supaya tidak ada 404 di konsol tiap buka editor.
html = html.replace(/\s*<link rel="manifest"[^>]*>/, '');
writeFileSync(idx, html);

// --- 4. pagar ukuran ------------------------------------------------------------------
const files = [];
(function walk(d) { for (const e of readdirSync(d, { withFileTypes: true })) { const p = join(d, e.name); if (e.isDirectory()) walk(p); else files.push(p); } })(dist);
for (const f of files) {
  const mb = statSync(f).size / (1024 * 1024);
  if (mb > 25) { console.error(`[GAGAL] berkas > 25 MiB: ${f} (${mb.toFixed(1)} MiB)`); process.exit(1); }
}
if (files.length >= 450) { console.error(`[GAGAL] dist ${files.length} berkas (batas aman 450)`); process.exit(1); }
html = readFileSync(idx, 'utf8');
const absRoot = /(?:src|href)="\//.exec(html);
if (absRoot) { console.error(`[GAGAL] index.html masih ada rujukan absolut root: ${absRoot[0]}`); process.exit(1); }
writeFileSync(join(dist, 'dist-file-count.txt'), `${files.length} file, ${(statSync(join(dist, 'index.html')).size > 0) ? 'html ok' : 'html kosong'}\n`);
console.log(`[OK] pasca-proses selesai: ${files.length} berkas, dist siap dikemas`);
R112EOF
echo "   [OK] scripts/editor/postprocess-openreel.mjs"

cat > scripts/editor/vite.config.ocami.ts <<'R112EOF'
// R112 — KONFIGURASI BUILD OCAMI untuk Augani/openreel-video (apps/web).
// Ditaruh ke apps/web/ oleh scripts/editor/build-openreel.sh lalu dipakai:
//   pnpm exec vite build --config vite.config.ocami.ts
// Dasar: vite.config.ts mode WEB milik mereka (mode desktop TIDAK — mode itu
// mengganti shell entri ke DesktopApp + protokol app://). Perbedaan khusus:
//   - base "./" → semua URL aset relatif — aman dilayani di bawah path /editor/.
//   - experimentalMinChunkSize 70.000 → lipat chunk kecil (teknik mode desktop
//     mereka) — jumlah chunk turun drastis; build muat di RAM lebih kecil.
//   - reportCompressedSize: false → vite tak lagi meng-gzip seluruh aset
//     di akhir build hanya untuk statistik (lonjakan CPU+RAM).
import { defineConfig } from "vite";
import react from "@vitejs/plugin-react";
import path from "path";
import { ortRuntimePlugin } from "./vite-plugins/ort-runtime";

export default defineConfig({
  base: "./",
  plugins: [react(), ortRuntimePlugin()],
  assetsInclude: ["**/*.wasm"],
  resolve: {
    // onnxruntime-web: satu runtime wasm diambil dari direktori ort/ (bukan dibundel per pengimpor).
    conditions: ["onnxruntime-web-use-extern-wasm"],
    dedupe: ["react", "react-dom"],
    alias: {
      react: path.resolve(__dirname, "./node_modules/react"),
      "react-dom": path.resolve(__dirname, "./node_modules/react-dom"),
      "@": path.resolve(__dirname, "./src"),
      "@openreel/i18n/react": path.resolve(__dirname, "../../packages/i18n/src/react.ts"),
      "@openreel/i18n/translate": path.resolve(__dirname, "../../packages/i18n/src/translate.ts"),
      "@openreel/i18n": path.resolve(__dirname, "../../packages/i18n/src"),
      "@openreel/core": path.resolve(__dirname, "../../packages/core/src"),
      "@openreel/collab": path.resolve(__dirname, "../../packages/collab/src"),
      "@openreel/agent": path.resolve(__dirname, "../../packages/agent/src"),
      "@openreel/ui": path.resolve(__dirname, "../../packages/ui/src"),
    },
  },
  worker: { format: "es" },
  optimizeDeps: {
    exclude: ["@ffmpeg/ffmpeg", "@ffmpeg/util", "@ffmpeg/core", "@ffmpeg/core-mt"],
  },
  build: {
    target: "esnext",
    reportCompressedSize: false,
    rollupOptions: {
      output: {
        experimentalMinChunkSize: 70_000,
        manualChunks: (id: string) => {
          if (/node_modules\/(?:react|react-dom|scheduler)\//.test(id)) return "react";
          if (id.includes("node_modules/zustand")) return "zustand";
          if (id.includes("node_modules/three")) return "three";
          if (id.includes("node_modules/@radix-ui")) return "radix";
        },
      },
    },
  },
});
R112EOF
echo "   [OK] scripts/editor/vite.config.ocami.ts"

cat > editor-dist.sha <<'R112EOF'
b8f00fd2f1aa3b40baaf5730eb34ca7ca1cd396f
R112EOF
echo "   [OK] editor-dist.sha"
chmod +x scripts/editor/build-openreel.sh scripts/editor/patch-openreel.sh up-gh.sh 2>/dev/null || true

echo "== 3. tsc (pintu cepat — sama dengan build) =="
npx tsc --noEmit -p tsconfig.json || DIE "tsc app merah"
npx tsc --noEmit -p worker/tsconfig.json || DIE "tsc worker merah"
echo "   [OK] tsc bersih"

echo "== 4. vitest seluruh suite KECUALI uji dist editor (dist = hasil CI, diunduh di langkah 6) =="
npx vitest run $(ls tests/*.test.ts | grep -v 'r112-editor-dist') > .r112-uji.log 2>&1
UJI=$?
tail -5 .r112-uji.log
[ $UJI -eq 0 ] || DIE "uji merah — lihat .r112-uji.log"
echo "   [OK] uji hijau"

echo "== 5. push sumber ke GitHub (workflow CI editor HARUS ada di GitHub dulu) =="
echo "    (jawab 'y' saat konfirmasi scan rahasia — JANGAN 'n': workflow CI harus ada di GitHub)"
bash up-gh.sh || DIE "push GitHub gagal — workflow editor belum ada di GitHub; cek koneksi lalu ulangi skrip ini (aman diulang)"

echo "== 6. dist editor: ambil dari cabang editor-dist (picu build CI bila belum ada) =="
SHA="$(cat editor-dist.sha)"
DGH="$(mktemp -d)"
git -C "$DGH" init -q
git -C "$DGH" remote add origin https://github.com/enesesjohan/fcam-rebuilt.git
MATCH=0
git -C "$DGH" fetch -q --depth=1 origin editor-dist 2>/dev/null || true
[ "$(git -C "$DGH" show FETCH_HEAD:editor-dist.sha 2>/dev/null)" = "$SHA" ] && MATCH=1
if [ $MATCH -ne 1 ]; then
  echo "    cabang editor-dist belum ada / SHA beda — picu build CI (openreel $SHA), ±5-10 menit"
  sleep 10  # beri GitHub waktu mendaftarkan workflow yang baru di-push
  gh workflow run "Editor Video Build (OpenReel)" -R enesesjohan/fcam-rebuilt --ref main -f openreel_sha="$SHA" \
    || DIE "gh CLI gagal (belum login?) — jalankan manual, lihat scripts/editor/README.md bagian 'Memperbarui versi OpenReel'"
  for i in $(seq 1 50); do
    sleep 30
    git -C "$DGH" fetch -q --depth=1 origin editor-dist 2>/dev/null || continue
    if [ "$(git -C "$DGH" show FETCH_HEAD:editor-dist.sha 2>/dev/null)" = "$SHA" ]; then MATCH=1; break; fi
    echo "    ...menunggu CI membangun (±$((i / 2)) menit berlalu)"
  done
fi
[ $MATCH -eq 1 ] || DIE "dist editor belum siap setelah ±25 menit — cek tab Actions di github.com/enesesjohan/fcam-rebuilt; setelah hijau ulangi skrip ini"
rm -rf public/editor && mkdir -p public/editor
git -C "$DGH" show FETCH_HEAD:editor-dist.tar.gz > "$DGH/e.tgz"
tar -xzf "$DGH/e.tgz" -C public/editor
rm -rf "$DGH"
echo "   [OK] dist editor terpasang: $(find public/editor -type f | wc -l) berkas (openreel $SHA) — tak ikut ter-push (artefak build)"

echo "== 7. uji dist editor (r112-editor-dist — hanya lulus dengan dist terpasang) =="
npx vitest run tests/r112-editor-dist.test.ts > .r112-dist-uji.log 2>&1
UJI=$?
tail -5 .r112-dist-uji.log
[ $UJI -eq 0 ] || DIE "uji dist editor merah — lihat .r112-dist-uji.log"
echo "   [OK] uji dist hijau"

echo "== 8. build + deploy =="
npm run deploy || DIE "deploy gagal — cek koneksi ke dash.cloudflare.com lalu ulangi skrip ini (aman diulang)."
echo "   [OK] deploy selesai — versi 2.96 + SW v36, R112 aktif"

echo ""
echo "[SELESAI] R112 terpasang — Editor video = OpenReel (ala CapCut, tanpa langganan):"
echo "  - Pil navigasi bawah: tombol Editor -> /editor/ (halaman penuh; kembali lewat tombol balik)"
echo "  - Alat video kartu Detail + menu konteks video -> Buka Editor video"
echo "  - Semua editing DI PERANGKAT (WebCodecs/WebGPU) — media tak pernah diunggah (UU PDP anak)"
echo "  - Editor lama R109-R111 dicabut; jalur fase 2 (antrean render server) tetap disiapkan"
echo "  - Dist dibangun CI dari commit terpaku (editor-dist.sha); pembaruan openreel lihat scripts/editor/README.md"
echo "  - SW v36: setelah pasang, restart aplikasi di HP 1-2x bila tampilan belum berganti"
echo "Sisa kerja manual: rm -f .r112-uji.log .r112-dist-uji.log  (opsional, hanya merapikan)"
