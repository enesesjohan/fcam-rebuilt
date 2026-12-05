// R56: uji helper murni WaveMeter (sampleBars) — DOM/AudioContext tidak diuji di sini.
import { describe, expect, it } from 'vitest';
import { sampleBars } from '../src/lib/waveform';

const U8 = (arr: number[]) => new Uint8Array(arr);

describe('sampleBars — normalisasi FFT ke tinggi bar', () => {
  it('senyap total → semua bar minimal (0.04)', () => {
    const out = sampleBars(U8(new Array(256).fill(0)), 12);
    expect(out).toHaveLength(12);
    for (const v of out) expect(v).toBe(0.04);
  });

  it('berversi penuh → semua bar mentok 1 (dikunci atas)', () => {
    const out = sampleBars(U8(new Array(256).fill(255)), 8);
    expect(out).toHaveLength(8);
    for (const v of out) expect(v).toBe(1);
  });

  it('naik konsisten: data lebih keras → bar tidak pernah lebih pendek', () => {
    const pelan = sampleBars(U8(new Array(256).fill(60)), 10);
    const kencang = sampleBars(U8(new Array(256).fill(140)), 10);
    for (let i = 0; i < 10; i++) expect(kencang[i]).toBeGreaterThanOrEqual(pelan[i]);
  });

  it('bin atas (frekuensi tinggi) diabaikan — mengisi 40% bin teratas saja tetap senyap', () => {
    const a = new Array(256).fill(0);
    for (let i = 154; i < 256; i++) a[i] = 255; // di luar jendela 55%
    const out = sampleBars(U8(a), 10);
    for (const v of out) expect(v).toBe(0.04);
  });

  it('jumlah bar dikunci: 0 → 1 bar, 1000 → maksimal 96', () => {
    expect(sampleBars(U8([10]), 0)).toHaveLength(1);
    expect(sampleBars(U8(new Array(64).fill(80)), 1000)).toHaveLength(96);
  });

  it('array kosong / tidak valid → bar minimal, tidak melempar', () => {
    expect(sampleBars(new Uint8Array(0), 5)).toHaveLength(5);
    // @ts-expect-error uji defensif: pemanggil rusak
    expect(sampleBars(null, 4)).toHaveLength(4);
  });

  it('rata-rata jendela benar: isi tepat jendela bar pertama → bar 1 penuh, sisanya minimal', () => {
    // 256 bin → jendela 140; 36 bar → bar 0 = bin 0..2, bar 1 = bin 3..6, dst.
    const a = new Array(256).fill(0);
    for (let i = 0; i < 3; i++) a[i] = 255;
    const out = sampleBars(U8(a), 36);
    expect(out[0]).toBe(1);
    for (let i = 1; i < 36; i++) expect(out[i]).toBe(0.04);
  });

  it('jendela tumpang-tindih sebagian → bar berikut menyerap sisa amplitudo (tidak hilang)', () => {
    const a = new Array(256).fill(0);
    a[3] = 255; // bin pertama milik jendela bar 1
    const out = sampleBars(U8(a), 36);
    expect(out[0]).toBe(0.04);
    expect(out[1]).toBeGreaterThan(0.3); // 1 dari 4 bin terisi → terlihat, bukan hilang
  });
});
