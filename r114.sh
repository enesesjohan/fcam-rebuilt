#!/usr/bin/env bash
# =============================================================================
# R114 — PERBAIKAN PAGAR UJI DIST (R112/R113) + DEPLOY PENUNTAS
#
# R113 SUKSES: CI hijau (±2 menit), cabang editor-dist terbentuk, dist 450
# berkas terpasang di public/editor/. Yang merah cuma UJInya sendiri:
# 'expect(files.length).toBeLessThan(450)' — dist asli openreel b8f00fd2 =
# TEPAT 450 berkas (450 tak < 450). Dist-nya sehat dan terverifikasi:
# 450 berkas, terbesar 20,6 MiB (ort wasm AI, < 25 MiB), tanpa
# sw/_headers/_redirects/manifest, semua path relatif, judul benar.
# Batas 450 itu kaleng-kalengan R112 — pagar anti-bengkak, BUKAN batas
# platform (kuota aset Cloudflare: 20.000 berkas/proyek, 25 MiB/berkas).
#
# R114 menaikkan pagar ke < 550 (teruji di dist asli: 6/6 hijau), lalu
# menuntaskan yang tertunda: uji dist hijau -> push sumber (sinkron) ->
# deploy. Tanpa perubahan aplikasi sama sekali (1 baris uji + komentar) —
# versi tetap paket 2.96.0 / APP 3.05 / SW v36 (deploy R112 yang tertunda).
#
# SYARAT: R113 sudah jalan (dist terpasang + workflow benar) — pagar
#         langkah 0 memeriksa. Idempoten: boleh dijalankan ulang.
# =============================================================================
set -u
cd /opt/fcam-rebuilt 2>/dev/null || cd "$(dirname "$0")" 2>/dev/null || exit 1

DIE(){ echo "   [STOP] $1 — deploy DIBATALKAN"; exit 1; }

echo "== 0. pagar: R113 harus sudah jalan (dist terpasang + workflow benar) =="
[ -f public/editor/index.html ] || DIE "Dist editor belum terpasang — jalankan dulu: bash r113.sh sampai langkah pasang dist."
grep -q 'test -s editor-dist.tar.gz' .github/workflows/editor-build.yml || DIE "Workflow editor masih versi rusak R112 — jalankan dulu: bash r113.sh."
grep -q 'ROOT/editor-dist.tar.gz' scripts/editor/build-openreel.sh || DIE "Resep build masih versi rusak R112 — jalankan dulu: bash r113.sh."
grep -q '"version": "2.96.0"' package.json 2>/dev/null || DIE "Versi paket bukan 2.96.0 (R112) — jalankan dulu: bash r112.sh lalu r113.sh."
grep -q "const VERSION = 'v36'" public/sw.js 2>/dev/null || DIE "SW bukan v36 (R112) — jalankan dulu: bash r112.sh lalu r113.sh."
echo "   [OK] R113 sudah jalan"

echo "== 1. tulis ulang uji dist dengan pagar yang benar (isi penuh — idempoten) =="

cat > tests/r112-editor-dist.test.ts <<'R114EOF'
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
R114EOF
echo "   [OK] tests/r112-editor-dist.test.ts"

echo "== 2. uji dist editor (dist terpasang oleh r113 — harus hijau) =="
npx vitest run tests/r112-editor-dist.test.ts > .r114-uji.log 2>&1
UJI=$?
tail -5 .r114-uji.log
[ $UJI -eq 0 ] || DIE "uji dist masih merah — lihat .r114-uji.log (kali ini pagar sudah benar: dist bermasalah NYATA, jangan deploy)"
echo "   [OK] uji dist hijau"

echo "== 3. push sumber ke GitHub (sinkron — uji versi benar ikut) =="
echo "    (jawab 'y' saat konfirmasi scan rahasia)"
bash up-gh.sh || DIE "push GitHub gagal — cek koneksi lalu ulangi skrip ini (aman diulang)"

echo "== 4. build + deploy =="
npm run deploy || DIE "deploy gagal — cek koneksi ke dash.cloudflare.com lalu ulangi skrip ini (aman diulang)."
echo "   [OK] deploy selesai — versi 2.96 + SW v36, R112 kini AKTIF PENUH"

echo ""
echo "[SELESAI] R114 terpasang — R112/R113 (Editor video = OpenReel) kini lengkap:"
echo "  - Uji dist hijau: pagar berkas dinaikkan 450 -> < 550 (yang lama mepet tepat, bukan dist-nya yang rusak)"
echo "  - Pil navigasi bawah: tombol Editor -> /editor/ (halaman penuh; kembali lewat tombol balik)"
echo "  - Alat video kartu Detail + menu konteks video -> Buka Editor video"
echo "  - Semua editing DI PERANGKAT (WebCodecs/WebGPU) — media tak pernah diunggah (UU PDP anak)"
echo "  - Pembaruan openreel berikutnya: lihat scripts/editor/README.md"
echo "  - SW v36: setelah pasang, restart aplikasi di HP 1-2x bila tampilan belum berganti"
echo "Catatan: r112.sh versi TERBARU (dari asisten) sudah membawa semua perbaikan dan"
echo "        aman dijalankan ulang; salinan r112.sh LAMA di VPS (workflow rusak) jangan dipakai."
echo "Sisa kerja manual: rm -f .r114-uji.log  (opsional, hanya merapikan)"
