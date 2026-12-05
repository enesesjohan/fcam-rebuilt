#!/usr/bin/env bash
# =============================================================================
# R115 — TOMBOL EDITOR DIBENARKAN: SERVICE WORKER v36 -> v37
#
# Gejala (laporan lapangan 2026-12-05): klik tombol Editor di pil navigasi
# -> "This site can't be reached" (ERR_FAILED). Console:
#   "The FetchEvent for '.../editor/' resulted in a network error response:
#    a redirected response was used for a request whose redirect mode is
#    not 'follow'."
# Ctrl+Shift+R -> openreel TAMPIL normal (hard-reload melewati service
# worker; klik biasa tidak).
#
# Akar masalah (terbukti lewat curl di produksi, 2026-12-05):
#   GET /editor/            -> 200 LANGSUNG (deploy R114 ternyata masuk)
#   GET /editor/index.html  -> 307 -> /editor/   (pretty-URL hosting)
#   SW v36 meng-kanonisasi '/editor' & '/editor/' ke '/editor/index.html',
#   lalu fetch(path) mengikuti 307 itu -> respons redirected:true ->
#   dibalaskan ke NAVIGASI yang mode redirect-nya 'manual' (aturan browser
#   untuk navigasi yang dicegat SW) -> browser menolak -> ERR_FAILED,
#   tombol Editor mati total sampai hard-reload.
#
# Perbaikan (isi penuh, idempoten):
#   public/sw.js -> v37:
#     a) kunci kanonis navigasi editor = '/editor/' (yang 200-langsung),
#        BUKAN '/editor/index.html' yang di-307 hosting;
#     b) sabuk pengaman: bila respons tetap ter-redirect (hosting berubah
#        kelak), ambil ulang URL AKHIRnya -> respons bersih; respons
#        ter-redirect TIDAK PERNAH dibalaskan ke navigasi;
#     c) kunci cache lama '/editor/index.html' dipensiunkan saat aktivasi.
#   4 berkas uji yang mengunci versi/perilaku SW ikut ditulis ulang.
#
# Alur: pagar -> tulis ulang -> pintu cepat -> uji penuh -> deploy ->
#       push GitHub. Idempoten: boleh diulang kapan pun (pagar menerima
#       SW v36 pada jal pertama maupun v37 pada pengulangan).
# =============================================================================
set -u
cd /opt/fcam-rebuilt 2>/dev/null || cd "$(dirname "$0")" 2>/dev/null || exit 1

DIE(){ echo "   [STOP] $1 — deploy DIBATALKAN"; exit 1; }

echo "== 0. pagar: dist editor terpasang (R113) + SW masih di v36/v37 =="
[ -f public/editor/index.html ] || DIE "dist editor belum terpasang — jalankan dulu: bash r113.sh (idempoten)"
[ -f tests/r112-editor-dist.test.ts ] || DIE "uji dist tiada — jalankan dulu: bash r113.sh lalu r114.sh"
grep -q "const VERSION = 'v36'" public/sw.js 2>/dev/null || grep -q "const VERSION = 'v37'" public/sw.js 2>/dev/null \
  || DIE "SW bukan v36/v37 — jalankan dulu r112-r114 sebelum skrip ini"
grep -q '"version": "2.96.0"' package.json 2>/dev/null || DIE "Versi paket bukan 2.96.0 — jalankan dulu: bash r112.sh"
echo "   [OK] prasyarat terpenuhi"

echo "== 1. tulis ulang SW v37 + 4 berkas uji (isi penuh — idempoten) =="

cat > public/sw.js <<'R115EOF'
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
const VERSION = 'v37'; // R115: TOMBOL EDITOR DIBENARKAN — klik Editor gagal total "ERR_FAILED: a redirected response was used for a request whose redirect mode is not 'follow'": SW mengambil html editor lewat '/editor/index.html' padahal hosting (Cloudflare assets) mem-307-nya KEMBALI ke '/editor/'; fetch mengikuti redirect lalu responsnya (redirected) dibalaskan ke navigasi — mode redirect navigasi 'manual', browser menolak (Ctrl+Shift+R lolos karena melewati SW). Kunci kanonis kini '/editor/' (200 langsung dari hosting) + sabuk pengaman: respons ter-redirect diambil ulang di URL akhirnya; kunci cache lama '/editor/index.html' dipensiunkan saat aktivasi. (v36: R112: EDITOR VIDEO = OPENREEL — aplikasi editor terpisah ala CapCut (github.com/Augani/openreel-video, dist dibangun CI dari commit terpaku) dilayani di /editor/; SW kini menangani /editor/ secara TERPISAH dari shell galeri (html editor jaringan-dulu + aset dist di-hash cache-dulu); editor built-in R109-R111 (Studio video) dipensiunkan. (v35: R111: CENGKERAMAN CAPCUT PASS 2 — Studio video: filmstrip bingkai asli di klip video (decoder kedua terpisah dari pratinjau), tombol PUTAR bulat + tombol TAMBAH (+ lembar Tambah apa?) di kolom kiri linimasa, CUBIT-ZOOM linimasa 24..240 px/dtk dengan titik cubit tetap di waktu yang sama, chip waktu di atas pratinjau, tombol alat bulat, klip teks/takarir jadi PIL ber-ikon, layar hitam pekat — MESIN & KONTRAK timeline JSON v1 TAK BERUBAH. (v34: R110: STUDIO VIDEO JADI TAMPILAN ALA CAPCUT — editor video LAYAR PENUH dengan LINIMASA VISUAL yang bisa diseret (penggaris detik + garis tunjuk merah, jalur VIDEO dengan pegangan potong, jalur TEKS/TAKARIR blok seret-tempeh, jalur BLUR privasi & MUSIK, tempelan-snap ke tepi klip lain, tombol urungkan, lembar Ekspor) — MESIN & KONTRAK TAK BERUBAH: timeline JSON v1, render di HP (mesin realtime) & antrean render server + node heartbeat tetap. (v33: R109: STUDIO VIDEO FASE 1 — editor video tingkat lanjut BUILT-IN (teks/takarir/blur privasi/musik/tanda air, pratinjau WYSIWYG), render di HP staff (mesin realtime) + ANTREAN RENDER SERVER & heartbeat node (jalur fase 2: timeline JSON v1 kontrak bersama, node ThinkPad/ThinkCentre/PC media menarik job lewat koneksi keluar). (v32: R108: kartu Detail DI DEPAN kartu pil kepala galeri (pil z 60->45, di bawah modal z 50 — kaca pil tak lagi menutupi tombol tutup) + tombol tutup kartu Detail pindah ke KANAN tombol panah (Berikutnya) & dibuat MERAH. (v31: R107: fokus Quick Look (kain .ql-scrim + blur isi) + kepala galeri jadi SATU kartu pil melayang berkaca (isi lewat di bawahnya) + cincin menu mengikuti elemen asal (tak yatim) + menu titik-tiga tak menutup kartu + tutup Detail di samping panah kanan & usap-ke-bawah + kepadatan kisi via cubit + meter audio video align tengah. (v30: R106: layer layar tak lagi terjebak di bawah pil (fill backwards) + kartu pilih di depan pil + alat galeri naik ke bar atas + menu klik-kanan ber-cincin & panah penanda item asal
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
    // R115: pensiunkan kunci cache editor lama (kanonis kini '/editor/').
    try { const c = await caches.open(STATIC); await c.delete(new Request('/editor/index.html')); } catch { /* */ }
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
      // setelah kunjungan pertama. R115: kunci kanonis = '/editor/' (bentuk
      // yang dilayani hosting 200-langsung). '/editor/index.html' justru
      // di-307 hosting KEMBALI ke '/editor/' — mengambil html lewat sana
      // menghasilkan respons IKUT-REDIRECT, dan respons itu DILARANG
      // dibalaskan ke navigasi (mode redirect navigasi 'manual' → browser
      // menolak: "a redirected response was used for a request whose
      // redirect mode is not 'follow'" → ERR_FAILED, tombol Editor mati
      // total sampai Ctrl+Shift+R yang melewati SW).
      const path = url.pathname === '/editor' ? '/editor/' : url.pathname;
      if (req.mode === 'navigate') {
        try {
          const ctl = new AbortController();
          const t = setTimeout(() => ctl.abort(), 6000);
          let res = await fetch(path, { signal: ctl.signal });
          // R115: sabuk pengaman — respons ter-redirect tak boleh dibalaskan
          // ke navigasi; ambil ulang URL AKHIRnya agar respons bersih.
          if (res.redirected) res = await fetch(res.url, { signal: ctl.signal });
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
R115EOF
echo "   [OK] public/sw.js"

cat > tests/r112-editor-wiring.test.ts <<'R115EOF'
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
// 5) SW v37 menangani /editor/ (navigasi jaringan-dulu; R115: kunci kanonis
//    '/editor/' — '/editor/index.html' di-307 hosting kembali ke '/editor/',
//    dan respons ikut-redirect itu pernah mematikan tombol Editor total).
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

describe('R112+R115 SW v37 menangani /editor/', () => {
  it('versi naik + cabang khusus editor sebelum navigasi umum', () => {
    const sw = read('public/sw.js');
    expect(sw).toContain("const VERSION = 'v37'");
    expect(sw).toContain("url.pathname === '/editor' || url.pathname.startsWith('/editor/')");
    // R115: kunci kanonis '/editor/' — '/editor/index.html' justru di-307
    // hosting kembali ke '/editor/', jadi mengambil html lewat index.html
    // menghasilkan respons ikut-redirect yang DILARANG dibalaskan ke navigasi
    // (mode redirect navigasi 'manual' → ERR_FAILED, tombol Editor mati).
    expect(sw).toContain("const path = url.pathname === '/editor' ? '/editor/' : url.pathname;");
    // R115: sabuk pengaman — respons ter-redirect diambil ulang di URL akhirnya.
    expect(sw).toContain('if (res.redirected) res = await fetch(res.url');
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
R115EOF
echo "   [OK] tests/r112-editor-wiring.test.ts"

cat > tests/r106-frontlayer.test.ts <<'R115EOF'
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
  it('versi naik (R115: kini APP 3.05, paket 2.96.0, service worker v37 — perbaikan buka Editor)', () => {
    expect(APP_VERSION).toBe('3.05');
    expect(JSON.parse(src('../package.json')).version).toBe('2.96.0');
    expect(src('../public/sw.js')).toContain("const VERSION = 'v37';");
  });
});
R115EOF
echo "   [OK] tests/r106-frontlayer.test.ts"

cat > tests/r107-qlfocus.test.ts <<'R115EOF'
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
  it('versi naik (R115: kini APP 3.05, paket 2.96.0, service worker v37 — perbaikan buka Editor)', () => {
    expect(APP_VERSION).toBe('3.05');
    expect(JSON.parse(src('../package.json')).version).toBe('2.96.0');
    expect(src('../public/sw.js')).toContain("const VERSION = 'v37';");
  });
});
R115EOF
echo "   [OK] tests/r107-qlfocus.test.ts"

cat > tests/r108-closefront.test.ts <<'R115EOF'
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
  it('APP 3.05, paket 2.96.0, service worker v37 (R115: perbaikan buka Editor — SW tak lagi membalas respons ter-redirect ke navigasi)', () => {
    expect(APP_VERSION).toBe('3.05');
    expect(JSON.parse(src('../package.json')).version).toBe('2.96.0');
    expect(src('../public/sw.js')).toContain("const VERSION = 'v37';");
  });
});
R115EOF
echo "   [OK] tests/r108-closefront.test.ts"

echo "== 2. pintu cepat: sintaks + kunci perbaikan ada, kanonisasi lama hilang =="
node --check public/sw.js || DIE "sw.js tak valid (node --check)"
grep -q "const VERSION = 'v37'" public/sw.js || DIE "SW bukan v37 — penulisan ulang gagal"
grep -q "const path = url.pathname === '/editor' ? '/editor/' : url.pathname;" public/sw.js \
  || DIE "kunci kanonis '/editor/' hilang dari sw.js"
grep -q 'if (res.redirected) res = await fetch(res.url' public/sw.js \
  || DIE "sabuk pengaman res.redirected hilang dari sw.js"
if grep -q "'/editor/index.html' : url.pathname" public/sw.js; then
  DIE "kanonisasi lama ke /editor/index.html masih ada — penukaran berkas gagal"
fi
echo "   [OK] sw.js v37 valid"

echo "== 3. uji penuh (suite lengkap; dist editor sudah terpasang oleh R113) =="
npx vitest run > .r115-uji.log 2>&1
UJI=$?
tail -6 .r115-uji.log
[ $UJI -eq 0 ] || DIE "uji merah — lihat .r115-uji.log"
echo "   [OK] semua uji hijau"

echo "== 4. build + deploy (SW v37 aktif — tombol Editor dibenarkan) =="
npm run deploy || DIE "deploy gagal — cek koneksi ke dash.cloudflare.com lalu ulangi skrip ini (aman diulang)."
echo "   [OK] deploy selesai — SW v37 aktif"

echo "== 5. push sumber ke GitHub (sinkron — sw.js v37 + uji ikut) =="
echo "    (jawab 'y' saat konfirmasi scan rahasia)"
bash up-gh.sh || DIE "push GitHub gagal — cek koneksi lalu ulangi skrip ini (aman diulang)"

cat <<'PESAN'

[SELESAI] R115 terpasang — tombol Editor dibenarkan (SW v36 -> v37).
Akar masalah (terbukti curl di lapangan):
  - '/editor/' balas 200 LANGSUNG; '/editor/index.html' justru di-307 hosting
    KEMBALI ke '/editor/' (pretty-URL).
  - SW v36 mengambil html editor lewat '/editor/index.html' -> fetch mengikuti
    307 -> respons hasil-redirect dibalaskan ke navigasi (mode redirect
    navigasi 'manual') -> browser menolak -> ERR_FAILED.
  - Ctrl+Shift+R lolos karena hard-reload MELEWATI service worker.
Perbaikan: kunci kanonis '/editor/' + sabuk pengaman (respons ter-redirect
diambil ulang di URL akhirnya) + kunci cache lama dipensiunkan saat aktivasi.

VERIFIKASI di HP/PC (penting — SW perlu berganti dulu ke v37):
  1. Tutup PENUH aplikasi/tab, buka lagi (atau Pengaturan -> Periksa pembaruan;
     1-2 restart bila perlu).
  2. Klik tombol Editor di pil navigasi bawah -> openreel HARUS terbuka
     TANPA hard-reload dan TANPA "This site can't be reached".
  3. Kembali ke OCAM: tombol balik browser/Android (editor memang halaman
     penuh aplikasi terpisah — menu OCAM sengaja tak tampil di dalamnya).

Catatan console yang BUKAN bug (aman diabaikan):
  - beacon.min.js ERR_BLOCKED_BY_CLIENT  = ad-blocker di browser itu.
  - powerPreference ignored on Windows   = warning WebGPU Chrome di Windows.
  - "[SW Manager] Service workers not supported" = artefak mode emulasi
    perangkat DevTools (di perangkat nyata tidak muncul).
  - jetbrains-mono-latin.woff2 404     = keanehan build openreel upstream
    (font fallback monospace tetap terpakai; kosmetik, tak mengganggu edit).

Sisa kerja manual (opsional): rm -f .r115-uji.log ; rm -rf /opt/fcam-rebuilt/.gh-pak
PESAN
