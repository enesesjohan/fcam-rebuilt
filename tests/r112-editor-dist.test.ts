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
  it('R115: font yang dirujuk css editor ada — jetbrains-mono tak lagi 404', () => {
    // Di sandbox dist sengaja tiada (build = urusan CI) — lompat; di VPS wajib.
    if (!exists) return;
    expect(existsSync(dist + 'fonts/jetbrains-mono-latin.woff2'), 'fonts/jetbrains-mono-latin.woff2 harus ada (R115: dirujuk reference-workspace.css — dulu 404)').toBe(true);
  });
  it('R116: jembatan galeri→editor ada di dist — ocami-bridge.js + tag script', () => {
    // Di sandbox dist sengaja tiada (build = urusan CI) — lompat; di VPS wajib.
    if (!exists) return;
    expect(existsSync(dist + 'ocami-bridge.js'), 'ocami-bridge.js harus ada (R116: terima video dari galeri, BroadcastChannel)').toBe(true);
    expect(readFileSync(dist + 'index.html', 'utf8')).toContain('./ocami-bridge.js');
  });
  it('pagar kuota aset Cloudflare: < 550 berkas total, tak ada berkas > 25 MiB', () => {
    expect(exists).toBe(true);
    const files: string[] = [];
    (function walk(d: string) { for (const e of readdirSync(d, { withFileTypes: true })) { const p = d + '/' + e.name; if (e.isDirectory()) walk(p); else files.push(p); } })(dist);
    // R114: dist asli openreel b8f00fd2 = 450 berkas — batas lama <450 mepet
    // tepat (450 tak < 450) dan merahkan uji. <550 = pagar anti-bengkak
    // (node_modules bocor = ribuan berkas), bukan larangan platform.
    expect(files.length).toBeLessThan(550);
    for (const f of files) expect(statSync(f).size, f).toBeLessThan(25 * 1024 * 1024);
  });
});
