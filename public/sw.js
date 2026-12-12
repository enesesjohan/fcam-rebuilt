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
