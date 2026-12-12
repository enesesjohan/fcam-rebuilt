// R101: uji murni freeze-shot (tanpa DOM):
//  (1) grayFromRgba — rumus luminansi BERSAMA thread-utama/worker; paritas
//      persis dgn rumus lama canvasGray (jika rumus berubah di salah satu
//      sisi, hasil NCC main vs worker akan menyimpang — uji ini pagar-nya);
//  (2) matchRectScaled — skala rect ruang-abu → ruang still penuh, paritas
//      dgn hitungan kx/ky lama di stillViaMatch (incl. kasus identitas dan
//      alur matchViewfinder → skala yang dipakai crop kanvas).
import { describe, expect, it } from 'vitest';
import { grayFromRgba, matchRectScaled } from '../src/camera/wysiwyg';

describe('R101 grayFromRgba (rumus bersama main/worker)', () => {
  it('warna dasar: merah/hijau/biru/abu → luminansi BT.601', () => {
    const d = new Uint8ClampedArray([
      255, 0, 0, 255,
      0, 255, 0, 255,
      0, 0, 255, 255,
      128, 128, 128, 255,
    ]);
    const g = grayFromRgba(d, 4, 1);
    expect(g.length).toBe(4);
    expect(g[0]).toBeCloseTo(0.299 * 255, 4);
    expect(g[1]).toBeCloseTo(0.587 * 255, 4);
    expect(g[2]).toBeCloseTo(0.114 * 255, 4);
    expect(g[3]).toBeCloseTo(0.299 * 128 + 0.587 * 128 + 0.114 * 128, 4);
  });

  it('paritas persis dgn rumus lama canvasGray pada 500 piksel acak', () => {
    let s = 12345 >>> 0;
    const rnd = () => { s = (s * 1664525 + 1013904223) >>> 0; return s / 4294967296; };
    const d = new Uint8ClampedArray(500 * 4);
    for (let i = 0; i < 500; i++) {
      d[i * 4] = rnd() * 256; d[i * 4 + 1] = rnd() * 256; d[i * 4 + 2] = rnd() * 256; d[i * 4 + 3] = 255;
    }
    const g = grayFromRgba(d, 500, 1);
    const lama = new Float32Array(500);
    for (let i = 0; i < 500; i++) lama[i] = 0.299 * d[i * 4] + 0.587 * d[i * 4 + 1] + 0.114 * d[i * 4 + 2];
    for (let i = 0; i < 500; i++) expect(g[i]).toBe(lama[i]); // identik bit-per-bit
  });

  it('panjang keluaran = w×h (grid 4×3)', () => {
    const d = new Uint8ClampedArray(4 * 3 * 4);
    const g = grayFromRgba(d, 4, 3);
    expect(g.length).toBe(12);
  });
});

describe('R101 matchRectScaled (paritas kx/ky lama di stillViaMatch)', () => {
  it('skala linier: rect ruang-512 → ruang still 4032×3024', () => {
    const r = matchRectScaled(10, 20, 128, 96, 512, 384, 4032, 3024);
    const kx = 4032 / 512, ky = 3024 / 384;
    expect(r.x).toBeCloseTo(10 * kx, 6);
    expect(r.y).toBeCloseTo(20 * ky, 6);
    expect(r.w).toBeCloseTo(128 * kx, 6);
    expect(r.h).toBeCloseTo(96 * ky, 6);
  });

  it('identitas bila dimensi abu = dimensi still', () => {
    const r = matchRectScaled(3, 5, 100, 50, 800, 600, 800, 600);
    expect(r.x).toBe(3); expect(r.y).toBe(5); expect(r.w).toBe(100); expect(r.h).toBe(50);
  });

  it('alur utuh: rect matchViewfinder ruang-abu → rect crop kanvas (matematika lama)', () => {
    const m = { x: 16, y: 9, w: 480, h: 270 };
    const gS = { w: 512, h: 288 };
    const stillC = { w: 1920, h: 1080 };
    const r = matchRectScaled(m.x, m.y, m.w, m.h, gS.w, gS.h, stillC.w, stillC.h);
    const kx = stillC.w / gS.w, ky = stillC.h / gS.h;
    expect(r.x).toBeCloseTo(m.x * kx, 8);
    expect(r.y).toBeCloseTo(m.y * ky, 8);
    expect(r.w).toBeCloseTo(m.w * kx, 8);
    expect(r.h).toBeCloseTo(m.h * ky, 8);
    // batas penolakan lama: crop ≥98% bidangan base diterima, lebih sempit ditolak (base menang)
    const baseC = { width: 960, height: 540 };
    const tolak = r.w < baseC.width * 0.98 || r.h < baseC.height * 0.98;
    expect(tolak).toBe(false); // rect hampir-penuh (1800×1012) jelas meliputi base 960×540
    const sempit = matchRectScaled(100, 56, 96, 54, gS.w, gS.h, stillC.w, stillC.h);
    expect(sempit.w < baseC.width * 0.98).toBe(true); // crop kecil → ditolak, sesuai aturan R88
  });
});
