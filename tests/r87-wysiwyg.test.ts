// R87: uji murni WYSIWYG jujur (semua tanpa DOM):
//  (1) aspectGuideRect — panduan rasio di pratinjau (sadar-orientasi);
//  (2) wysiwygCropRect — potong dua-tahap still→aspek stream→aspek bidangan;
//  (3) bumpFlippedOrientation — penjaga orientasi frame saat bump resolusi.
import { describe, expect, it } from 'vitest';
import { aspectGuideRect, wysiwygCropRect } from '../src/camera/promode';
import { bumpFlippedOrientation } from '../src/camera/useCamera';

describe('R87 aspectGuideRect — panduan rasio di pratinjau', () => {
  it('pratinjau TEGAK + 4:3 → bingkai 3:4: lebar penuh, atas-bawah digelapkan', () => {
    expect(aspectGuideRect(390, 844, '4:3')).toEqual({ x: 0, y: 162, w: 390, h: 520 });
  });
  it('pratinjau MELINTANG + 4:3 → bingkai 4:3: tinggi penuh, kiri-kanan digelapkan', () => {
    expect(aspectGuideRect(844, 390, '4:3')).toEqual({ x: 162, y: 0, w: 520, h: 390 });
  });
  it('pratinjau tegak + 16:9 → bingkai 9:16; + 1:1 → kotak sisi terpendek', () => {
    expect(aspectGuideRect(390, 844, '16:9')).toEqual({ x: 0, y: 75, w: 390, h: 693 });
    expect(aspectGuideRect(390, 844, '1:1')).toEqual({ x: 0, y: 227, w: 390, h: 390 });
  });
  it('Bebas → null; rasio sudah pas dgn pratinjau → null (tanpa panduan)', () => {
    expect(aspectGuideRect(390, 844, 'free')).toBeNull();
    expect(aspectGuideRect(1080, 1440, '4:3')).toBeNull(); // 3:4 pas
  });
});

describe('R87 wysiwygCropRect — potong dua-tahap (still → aspek stream → bidangan)', () => {
  it('still 4:3 + stream 16:9 + pratinjau tegak = potongan pratinjau PERSIS (dulu hasil lebih luas)', () => {
    const r = wysiwygCropRect(4000, 3000, 1280, 720, 390, 844);
    expect(r).toEqual({ sx: 1480, sy: 375, sw: 1039, sh: 2250 });
    // fraksi lebar hasil = fraksi lebar pratinjau thd stream (bukti persis)
    expect(r!.sw / 4000).toBeCloseTo((390 / 844) / (1280 / 720), 3);
  });
  it('still & stream sama aspek → tahap-1 no-op (perilaku R86 tetap benar)', () => {
    expect(wysiwygCropRect(4000, 2250, 1280, 720, 390, 844)).toEqual({ sx: 1480, sy: 0, sw: 1039, sh: 2250 });
  });
  it('aspek stream tak diketahui (0) → langsung ke aspek bidangan', () => {
    expect(wysiwygCropRect(4000, 3000, 0, 0, 390, 844)).toEqual({ sx: 1306, sy: 0, sw: 1386, sh: 3000 });
  });
  it('tanpa kerja berarti → null', () => {
    expect(wysiwygCropRect(720, 1280, 720, 1280, 390, 693)).toBeNull();
  });
});

describe('R87 bumpFlippedOrientation — penjaga orientasi frame saat bump', () => {
  it('potret → melintang = TERBALIK (bump wajib dibatalkan)', () => {
    expect(bumpFlippedOrientation(480, 640, 3072, 2304)).toBe(true);
    expect(bumpFlippedOrientation(1280, 720, 720, 1280)).toBe(true);
  });
  it('orientasi sama = aman', () => {
    expect(bumpFlippedOrientation(480, 640, 2304, 3072)).toBe(false);
    expect(bumpFlippedOrientation(1280, 720, 1920, 1080)).toBe(false);
  });
  it('dimensi tak diketahui (0) = jangan menuduh (false)', () => {
    expect(bumpFlippedOrientation(0, 640, 100, 100)).toBe(false);
    expect(bumpFlippedOrientation(480, 640, 0, 0)).toBe(false);
  });
});
