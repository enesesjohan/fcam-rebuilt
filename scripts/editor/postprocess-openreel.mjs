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
