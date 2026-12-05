import { describe, expect, it } from 'vitest';
import { COMPRESSION_TIERS, VIDEO_PROFILES, isCompressionTier, planImageResize, specFor, videoSpec } from '../src/lib/compression';

describe('tingkat kompresi (5 pilihan admin)', () => {
  it('lima tingkat dikenal & nilai asing ditolak', () => {
    expect(COMPRESSION_TIERS).toEqual(['original', 'low', 'medium', 'high', 'extreme']);
    expect(isCompressionTier('medium')).toBe(true);
    expect(isCompressionTier('turbo')).toBe(false);
    expect(isCompressionTier(undefined)).toBe(false);
  });
  it('makin ekstrem makin hemat: kualitas foto turun berurutan', () => {
    const o = specFor('original'), l = specFor('low'), m = specFor('medium'), h = specFor('high'), e = specFor('extreme');
    expect(o.jpegQ).toBeGreaterThan(l.jpegQ);
    expect(l.jpegQ).toBeGreaterThan(m.jpegQ);
    expect(m.jpegQ).toBeGreaterThan(h.jpegQ);
    expect(h.jpegQ).toBeGreaterThan(e.jpegQ);
  });
  it('R40 ladder video: tiap profil, bitrate turun makin ekstrem', () => {
    for (const p of VIDEO_PROFILES) {
      const o = videoSpec('original', p), l = videoSpec('low', p), m = videoSpec('medium', p), h = videoSpec('high', p), e = videoSpec('extreme', p);
      expect(o.bps).toBeGreaterThan(l.bps);
      expect(l.bps).toBeGreaterThan(m.bps);
      expect(m.bps).toBeGreaterThan(h.bps);
      expect(h.bps).toBeGreaterThan(e.bps);
    }
  });
  it('R40 profil video: B (kualitas) di atas A di atas C (hemat) di semua tier', () => {
    for (const t of COMPRESSION_TIERS) {
      expect(videoSpec(t, 'b').bps).toBeGreaterThan(videoSpec(t, 'a').bps);
      expect(videoSpec(t, 'a').bps).toBeGreaterThan(videoSpec(t, 'c').bps);
    }
  });
  it('batas dimensi: medium 2560, extreme 1280, tanpa batas untuk asli/rendah', () => {
    expect(specFor('original').maxDim).toBeNull();
    expect(specFor('low').maxDim).toBeNull();
    expect(specFor('medium').maxDim).toBe(2560);
    expect(specFor('extreme').maxDim).toBe(1280);
  });
});

describe('planImageResize (fungsi murni)', () => {
  it('tidak mengubah bila sudah di bawah batas', () => {
    expect(planImageResize(1000, 800, 1280)).toEqual({ w: 1000, h: 800 });
  });
  it('memperkecil proporsional dari sisi terpanjang', () => {
    expect(planImageResize(4000, 3000, 1280)).toEqual({ w: 1280, h: 960 });
    expect(planImageResize(3000, 4000, 1280)).toEqual({ w: 960, h: 1280 });
  });
  it('tidak pernah memperbesar', () => {
    expect(planImageResize(640, 480, 2560)).toEqual({ w: 640, h: 480 });
  });
  it('batas null = tanpa perubahan', () => {
    expect(planImageResize(8000, 6000, null)).toEqual({ w: 8000, h: 6000 });
  });
});
