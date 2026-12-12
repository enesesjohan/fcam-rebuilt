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
  on-demand dari Google Fonts — mekanisme asli OpenReel; R115: berkas woff2
  yang dirujuk css MANA PUN di dist tidak dibuang — dulu
  `jetbrains-mono-latin.woff2` terbuang padahal dirujuk
  `reference-workspace.css` → 404 di /editor/fonts/ tiap buka editor),
  judul "Editor Video", pagar ukuran (≤ 25 MiB/berkas, < 550 berkas
  (R115; dist asli = tepat 450 — pagar lama 450 akan gagal), tanpa rujukan
  absolut root).

## Kenapa bukan build lokal di VPS

Sudah dicoba di mesin 4 GB RAM: `vite build` OOM di fase transform (graph
±130 ribu baris + three.js + transformers). Runner Actions publik (16 GB)
melewatinya mudah, gratis, dan tercatat. Dist = artefak build yang bisa
direproduksi ulang kapan pun dari SHA yang dipaku.
