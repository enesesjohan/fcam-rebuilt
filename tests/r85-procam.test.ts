// R85: uji unit perbaikan kamera — semua fungsi murni (tanpa DOM).
// (1) photoBumpTarget kini MENJAGA RASIO pratinjau (param curH) — akar bug
//     lapangan "kamera zoom sendiri setelah foto di project autosave":
//     pemulihan pasca-bump di sebagian perangkat memotong trek resolusi
//     tinggi ke rasio pratinjau; rasio target = rasio pratinjau → potongan
//     itu jatuh di area yang sama → bidangan tidak bergeser.
// (2) bumpRestoreStuck — deteksi trek yang gagal dipulihkan (pemicu
//     penyelamatan buka-ulang sesi di restoreAfterBump, rate-limit 10 dtk).
// (3) quickZoomSteps / zoomStepActive — pil zoom 1×/2× sadar-rentang:
//     sebagian perangkat melaporkan zoom dalam persen (100–400); pil lama
//     membandingkan nilai literal 1/2 sehingga tak pernah terpilih.
import { describe, expect, it } from 'vitest';
import { bumpRestoreStuck, photoBumpTarget, quickZoomSteps, zoomStepActive } from '../src/camera/useCamera';

describe('R85 photoBumpTarget — jaga rasio pratinjau', () => {
  it('pratinjau 16:9 → target bump 16:9 (lebar sensor penuh)', () => {
    expect(photoBumpTarget(4096, 3072, 1920, 1080)).toEqual({ w: 4096, h: 2304 });
  });
  it('kemampuan tinggi terbatas → rasio tetap dijaga (lebar ikut turun)', () => {
    expect(photoBumpTarget(4096, 2160, 1920, 1080)).toEqual({ w: 3840, h: 2160 });
  });
  it('tanpa kenaikan lebar → null (tidak perlu bump)', () => {
    expect(photoBumpTarget(1920, 1080, 1920, 1080)).toBeNull();
  });
  it('curH tidak diketahui (0 / tak diberikan) → perilaku lama 4:3', () => {
    expect(photoBumpTarget(4096, 3072, 1920, 0)).toEqual({ w: 4096, h: 3072 });
    expect(photoBumpTarget(null, null, 1920)).toEqual({ w: 4096, h: 3072 });
  });
  it('pratinjau 4:3 → target 4:3 penuh', () => {
    expect(photoBumpTarget(4096, 3072, 4000, 3000)).toEqual({ w: 4096, h: 3072 });
  });
});

describe('R85 bumpRestoreStuck — deteksi gagal pulih pasca-bump', () => {
  it('trek masih di resolusi bump → true (perlu penyelamatan)', () => {
    expect(bumpRestoreStuck(1920, 4096)).toBe(true);
  });
  it('pulih tepat / mirip (toleransi 1,25×) → false', () => {
    expect(bumpRestoreStuck(1920, 1920)).toBe(false);
    expect(bumpRestoreStuck(1920, 2304)).toBe(false);
  });
  it('ukuran tidak terbaca → false (jangan menyelamatkan buta)', () => {
    expect(bumpRestoreStuck(0, 4096)).toBe(false);
    expect(bumpRestoreStuck(1920, 0)).toBe(false);
  });
  it('resolusi lebih KECIL dari sebelumnya → false (bukan masalah bump)', () => {
    expect(bumpRestoreStuck(1920, 1280)).toBe(false);
  });
});

describe('R85 quickZoomSteps — pil zoom sadar rentang perangkat', () => {
  it('rentang 1–4 → pil 1× dan 2×', () => {
    expect(quickZoomSteps({ min: 1, max: 4, step: 0.1 })).toEqual([
      { label: '1×', value: 1 }, { label: '2×', value: 2 },
    ]);
  });
  it('rentang persen 100–400 → nilai 100/200 (tetap terbaca 1×/2×)', () => {
    expect(quickZoomSteps({ min: 100, max: 400, step: 1 })).toEqual([
      { label: '1×', value: 100 }, { label: '2×', value: 200 },
    ]);
  });
  it('maksimum < 2× minimum → hanya pil 1×', () => {
    expect(quickZoomSteps({ min: 1, max: 1.5, step: 0.1 })).toEqual([{ label: '1×', value: 1 }]);
  });
  it('rentang null → tanpa pil', () => {
    expect(quickZoomSteps(null)).toEqual([]);
  });
});

describe('R85 zoomStepActive — status pil dinormalisasi ke zr.min', () => {
  it('rentang persen: zoom 100 = pil 1×; zoom 200 = pil 2×; 150 bukan', () => {
    expect(zoomStepActive(100, { min: 100 }, 100)).toBe(true);
    expect(zoomStepActive(200, { min: 100 }, 200)).toBe(true);
    expect(zoomStepActive(150, { min: 100 }, 200)).toBe(false);
  });
  it('rentang biasa: zoom 1 & 1.05 = pil 1×; 1.2 bukan', () => {
    expect(zoomStepActive(1, { min: 1 }, 1)).toBe(true);
    expect(zoomStepActive(1.05, { min: 1 }, 1)).toBe(true);
    expect(zoomStepActive(1.2, { min: 1 }, 1)).toBe(false);
  });
  it('tanpa rentang → bandingkan literal', () => {
    expect(zoomStepActive(1, null, 1)).toBe(true);
    expect(zoomStepActive(2, null, 1)).toBe(false);
  });
});
