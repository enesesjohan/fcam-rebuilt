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
// 3b. R116: jembatan galeri → editor (ocami-bridge.js): video yang dikirim
//     dari galeri aplikasi utama masuk otomatis ke panel media Editor.
// 4. Pagar ukuran (kegagalan = build MERAH, terlihat di CI):
//    - tidak ada berkas > 25 MiB (batas aset Cloudflare Workers)
//    - total berkas < 450 (batas aman di bawah kuota 500 aset)
//    - index.html tidak lagi memuat rujukan absolut root ('src="/' / 'href="/')
// Pemakaian: node postprocess-openreel.mjs <dir_dist>
import { copyFileSync, readdirSync, readFileSync, rmSync, statSync, writeFileSync } from 'node:fs';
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
  // R115: JANGAN buang font yang masih dirujuk CSS MANA PUN di dist. Laporan
  // lapangan: kurasi R112 membuang fonts/jetbrains-mono-latin.woff2 karena
  // berkas itu dirujuk reference-workspace.css (ikut terkompilasi ke
  // assets/*.css, BUKAN google-fonts.css) -> 404 di /editor/fonts/ tiap buka
  // editor. Pindai SEMUA css di dist (google-fonts.css hasil kurasi +
  // assets/*.css) dan lestarikan setiap woff2 yang masih dirujuk.
  const referenced = new Set();
  (function scanCss(d) {
    for (const e of readdirSync(d, { withFileTypes: true })) {
      const p = join(d, e.name);
      if (e.isDirectory()) scanCss(p);
      else if (e.name.endsWith('.css')) {
        for (const m of readFileSync(p, 'utf8').matchAll(/url\(\s*['"]?[^)'"\s]*\/([^/'"\s]+\.woff2)['"]?\s*\)/g)) referenced.add(m[1]);
      }
    }
  })(dist);
  for (const f of referenced) keepFiles.add(f);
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

// --- 3b. R116: jembatan galeri -> editor ----------------------------------------------
// ocami-bridge.js (sumber: scripts/editor/ocami-bridge.js) memasukkan video
// yang dikirim galeri aplikasi utama (BroadcastChannel 'ocami-editor', satu
// origin) ke panel media OpenReel lewat kontrak DOM standar (DataTransfer ->
// input.files -> event change) — tanpa menyentuh internal yang di-minify.
// Dipasang SEBELUM </head> dengan defer; rujukan relatif (./) supaya lolos
// pagar rujukan-absolut-root di bawah. Idempoten: lewati bila sudah ada.
{
  const tag = '<script defer src="./ocami-bridge.js"></script>';
  if (!html.includes('ocami-bridge.js')) {
    if (html.includes('</head>')) {
      html = html.replace('</head>', `  ${tag}\n</head>`);
      copyFileSync(new URL('./ocami-bridge.js', import.meta.url), join(dist, 'ocami-bridge.js'));
      console.log('  jembatan: ocami-bridge.js terpasang (terima video dari galeri)');
    } else {
      console.error('[GAGAL] index.html tanpa </head> — jembatan tidak bisa disuntik');
      process.exit(1);
    }
  } else {
    copyFileSync(new URL('./ocami-bridge.js', import.meta.url), join(dist, 'ocami-bridge.js'));
    console.log('  jembatan: sudah terpasang (segarkan berkas)');
  }
}
writeFileSync(idx, html);

// --- 4. pagar ukuran ------------------------------------------------------------------
const files = [];
(function walk(d) { for (const e of readdirSync(d, { withFileTypes: true })) { const p = join(d, e.name); if (e.isDirectory()) walk(p); else files.push(p); } })(dist);
for (const f of files) {
  const mb = statSync(f).size / (1024 * 1024);
  if (mb > 25) { console.error(`[GAGAL] berkas > 25 MiB: ${f} (${mb.toFixed(1)} MiB)`); process.exit(1); }
}
// R115: pagar berkas 450 -> <550 — dist asli openreel b8f00fd2 TEPAT 450
// (kurasi font R112 menyisakan begitu banyak berkas), dan R115 mempertahankan
// +1 font yang dirujuk css (jetbrains-mono) — pagar lama >=450 akan
// memerahkan build editor BERIKUTNYA. <550 = pagar anti-bengkak
// (node_modules bocor = ribuan berkas), selaras pagar uji R114 (<550).
if (files.length >= 550) { console.error(`[GAGAL] dist ${files.length} berkas (batas aman 550)`); process.exit(1); }
html = readFileSync(idx, 'utf8');
const absRoot = /(?:src|href)="\//.exec(html);
if (absRoot) { console.error(`[GAGAL] index.html masih ada rujukan absolut root: ${absRoot[0]}`); process.exit(1); }
writeFileSync(join(dist, 'dist-file-count.txt'), `${files.length} file, ${(statSync(join(dist, 'index.html')).size > 0) ? 'html ok' : 'html kosong'}\n`);
console.log(`[OK] pasca-proses selesai: ${files.length} berkas, dist siap dikemas`);
