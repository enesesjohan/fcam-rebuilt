// Service worker R70 (v17) — APP SHELL SELALU SEGAR + offline yang rapi.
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
const VERSION = 'v17';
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
    for (const ic of ['/icons/icon-192.png', '/icons/icon-512.png']) {
      try {
        if (await cache.match(ic)) continue;
        const r = await fetch(ic, { cache: 'reload' });
        if (r.ok) await cache.put(ic, r);
      } catch { /* */ }
    }
    // Pangkas: aset yang tak dirujuk html mana pun yang ter-cache, plus semua
    // URL berquery. Html lama yang masih ter-cache menjaga asetnya tetap hidup;
    // begitu diganti html baru, aset build lama pensiun di siklus berikutnya.
    const keep = new Set(['/icons/icon-192.png', '/icons/icon-512.png']);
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
  const req = e.request;
  const url = new URL(req.url);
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
