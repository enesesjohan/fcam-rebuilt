// R61: uji unit mesin zoom gestural — semua fungsi murni (tanpa DOM).
import { describe, expect, it } from 'vitest';
import {
  Z_MAX, Z_MIN, Z_RUBBER, clampPan, clampScale, doubleTap, dist, mid, panBy, pinchUpdate,
  settle, transformCss, tween, wheelFactor, zoomAt, type Box, type ZoomState,
} from '../src/lib/pinchzoom';

const BOX: Box = { w: 400, h: 300 };
const ID: ZoomState = { s: 1, tx: 0, ty: 0 };

describe('R61 pinchzoom — dasar', () => {
  it('clampScale: dijemakan ke batas min/max', () => {
    expect(clampScale(3)).toBe(3);
    expect(clampScale(99)).toBe(Z_MAX);
    expect(clampScale(0.3)).toBe(Z_RUBBER); // karet gelang boleh sejenak
    expect(clampScale(0.3, Z_MIN, Z_MAX)).toBe(Z_MIN); // klem normal tidak turun <1
  });

  it('dist & mid: geometri dua titik', () => {
    expect(dist({ x: 0, y: 0 }, { x: 3, y: 4 })).toBe(5);
    expect(mid({ x: 0, y: 0 }, { x: 10, y: 20 })).toEqual({ x: 5, y: 10 });
  });

  it('transformCss: format translate+scale stabil', () => {
    expect(transformCss(ID)).toBe('translate(0.00px, 0.00px) scale(1.0000)');
    expect(transformCss({ s: 2, tx: -12.5, ty: 4 })).toBe('translate(-12.50px, 4.00px) scale(2.0000)');
  });

  it('tween: ujung-ujung tepat, tengah mendekat melandai (ease-out)', () => {
    expect(tween(1, 3, 0)).toBe(1);
    expect(tween(1, 3, 1)).toBe(3);
    const t05 = tween(1, 3, 0.5);
    expect(t05).toBeGreaterThan(2); // lebih dari setengah jalan di tengah
    expect(t05).toBeLessThan(3);
  });
});

describe('R61 pinchzoom — zoomAt (poros tetap)', () => {
  it('titik poros layar tetap menempel pada konten yang sama', () => {
    // konten di bawah (100,50): p = (100-tx)/s = 100
    const z = zoomAt({ s: 1, tx: 0, ty: 0 }, 2, 100, 50);
    expect(z.s).toBe(2);
    // layar = t + s·konten → 100 = tx + 2·100 → tx = -100
    expect(z.tx).toBeCloseTo(-100);
    expect(z.ty).toBeCloseTo(-50);
  });

  it('faktor 1 = tidak berubah; terklem di Z_MAX', () => {
    const st: ZoomState = { s: 2, tx: 30, ty: -20 };
    expect(zoomAt(st, 1, 10, 10)).toEqual(st);
    const maxed = zoomAt(st, 10, 10, 10);
    expect(maxed.s).toBe(Z_MAX);
  });
});

describe('R61 pinchzoom — clampPan', () => {
  it('menahan media tetap terlihat (batas dimensi·(s−1)/2 + slack)', () => {
    const c = clampPan({ s: 2, tx: 9999, ty: -9999 }, BOX, 0);
    expect(c.tx).toBe((400 * 1) / 2);
    expect(c.ty).toBe(-(300 * 1) / 2);
  });

  it('scale 1: hanya longgar slack yang diizinkan', () => {
    const c = clampPan({ s: 1, tx: 1000, ty: 0 }, BOX, 48);
    expect(c.tx).toBe(48);
  });

  it('posisi sah tidak digeser', () => {
    const st = { s: 3, tx: 10, ty: -10 };
    expect(clampPan(st, BOX, 48)).toEqual(st);
  });
});

describe('R61 pinchzoom — pinchUpdate', () => {
  it('dua jari diam = tidak berubah', () => {
    const a = { x: 100, y: 100 }, b = { x: 200, y: 100 };
    expect(pinchUpdate(ID, a, b, a, b, BOX)).toEqual(ID);
  });

  it('membesar 2x mengikuti rasio jarak, titik tengah tetap', () => {
    // jari membuka dari jarak 100 → 200 di sekitar (150,150)
    const z = pinchUpdate(ID, { x: 100, y: 150 }, { x: 200, y: 150 }, { x: 50, y: 150 }, { x: 250, y: 150 }, BOX);
    expect(z.s).toBeCloseTo(2);
    // konten di bawah titik tengah awal (150) harus tetap di 150
    expect(z.tx + z.s * 150).toBeCloseTo(150);
  });

  it('mengecil di bawah 1x diizinkan sejenak (karet gelang), tidak pernah < Z_RUBBER', () => {
    const z = pinchUpdate(ID, { x: 100, y: 150 }, { x: 300, y: 150 }, { x: 195, y: 150 }, { x: 205, y: 150 }, BOX);
    expect(z.s).toBeGreaterThanOrEqual(Z_RUBBER);
    expect(z.s).toBeLessThan(1);
  });

  it('dua jari bergeser tanpa membuka = pan murni', () => {
    const st: ZoomState = { s: 2, tx: 0, ty: 0 };
    const z = pinchUpdate(st, { x: 100, y: 100 }, { x: 200, y: 100 }, { x: 140, y: 140 }, { x: 240, y: 140 }, BOX);
    expect(z.s).toBeCloseTo(2);
    expect(z.tx).toBeCloseTo(40);
    expect(z.ty).toBeCloseTo(40);
  });

  it('terklem di Z_MAX saat jari membuka lebar', () => {
    const z = pinchUpdate(ID, { x: 190, y: 150 }, { x: 210, y: 150 }, { x: 0, y: 150 }, { x: 400, y: 150 }, BOX);
    expect(z.s).toBe(Z_MAX);
  });
});

describe('R61 pinchzoom — pan, double-tap, wheel, settle', () => {
  it('panBy menumpuk dan terklem', () => {
    const z = panBy({ s: 2, tx: 0, ty: 0 }, 100, 50, BOX, 0);
    expect(z.tx).toBe(100);
    expect(z.ty).toBe(50);
    const z2 = panBy(z, 99999, 0, BOX, 0);
    expect(z2.tx).toBe((400 * 1) / 2);
  });

  it('doubleTap dari 1x → 2.5x pada titik tap', () => {
    const z = doubleTap(ID, 120, 60, BOX);
    expect(z.s).toBeCloseTo(2.5);
    expect(z.tx + z.s * 120).toBeCloseTo(120); // konten bawah tap tetap di tap
    expect(z.ty + z.s * 60).toBeCloseTo(60);
  });

  it('doubleTap saat sudah zoom → balik 1x persis', () => {
    expect(doubleTap({ s: 3.7, tx: -400, ty: 250 }, 10, 10, BOX)).toEqual(ID);
  });

  it('wheelFactor: scroll atas memperbesar, bawah memperkecil, kecil-kecil (halus)', () => {
    expect(wheelFactor(-100)).toBeGreaterThan(1);
    expect(wheelFactor(100)).toBeLessThan(1);
    expect(wheelFactor(-100)).toBeCloseTo(Math.exp(0.15));
    expect(wheelFactor(0)).toBe(1);
  });

  it('settle: karet gelang <1x snap ke 1x; ≥1x dibiarkan', () => {
    expect(settle({ s: 0.72, tx: 15, ty: -5 })).toEqual(ID);
    expect(settle({ s: 1.4, tx: 30, ty: 30 })).toEqual({ s: 1.4, tx: 30, ty: 30 });
  });
});
