// R57: uji helper murni waveform — timeDomainLevel / peakLevel / pushLevel /
// segColor (R56 sampleBars dipensiunkan bersama gaya bar-statik). DOM/AudioContext
// tidak diuji di sini.
import { describe, expect, it } from 'vitest';
import { timeDomainLevel, peakLevel, pushLevel, segColor } from '../src/lib/waveform';

const U8 = (arr: number[]) => new Uint8Array(arr);
const SILENT = (n = 1024) => U8(new Array(n).fill(128)); // domain-waktu: 128 = nol

describe('timeDomainLevel — RMS domain-waktu (waveform bergulir)', () => {
  it('senyap total (semua 128) → 0', () => {
    expect(timeDomainLevel(SILENT())).toBe(0);
  });

  it('ayun penuh ±128 → mentok 1', () => {
    const a: number[] = [];
    for (let i = 0; i < 1024; i++) a.push(i % 2 ? 0 : 255);
    expect(timeDomainLevel(U8(a))).toBe(1);
  });

  it('lebih keras → level lebih tinggi (monoton naik)', () => {
    const mk = (amp: number) => U8(new Array(512).fill(0).map((_, i) => 128 + Math.round(amp * Math.sin(i / 8))));
    const pelan = timeDomainLevel(mk(25));
    const sedang = timeDomainLevel(mk(60));
    const kencang = timeDomainLevel(mk(120));
    expect(sedang).toBeGreaterThan(pelan);
    expect(kencang).toBeGreaterThan(sedang);
  });

  it('array kosong / tidak valid → 0, tidak melempar', () => {
    expect(timeDomainLevel(new Uint8Array(0))).toBe(0);
    // @ts-expect-error uji defensif: pemanggil rusak
    expect(timeDomainLevel(null)).toBe(0);
  });
});

describe('peakLevel — puncak sesaat (meter puncak)', () => {
  it('senyap total → 0', () => {
    expect(peakLevel(SILENT())).toBe(0);
  });

  it('satu sampel mentok → level nyaris 1 (puncak tertangkap)', () => {
    const a = new Array(1024).fill(128);
    a[500] = 255;
    expect(peakLevel(U8(a))).toBeGreaterThan(0.98);
  });

  it('puncak lebih tinggi → level lebih tinggi', () => {
    const mk = (v: number) => { const a = new Array(1024).fill(128); a[10] = 128 + v; return U8(a); };
    expect(peakLevel(mk(60))).toBeGreaterThan(peakLevel(mk(20)));
  });

  it('array kosong → 0', () => {
    expect(peakLevel(new Uint8Array(0))).toBe(0);
  });
});

describe('pushLevel — riwayat bergulir kanan→kiri', () => {
  it('sampel baru menempel di AKHIR array (sisi kanan kanvas)', () => {
    const h = pushLevel([0.1, 0.2], 0.5, 10);
    expect(h).toHaveLength(3);
    expect(h[h.length - 1]).toBe(0.5);
  });

  it('melewati kapasitas → yang tertua terdorong keluar, panjang tetap cap', () => {
    let h: number[] = [];
    for (let i = 0; i < 12; i++) h = pushLevel(h, i / 11, 5);
    expect(h).toHaveLength(5);
    expect(h[0]).toBeCloseTo(7 / 11, 5); // 0..11 → sisa 7..11
    expect(h[h.length - 1]).toBe(1);
  });

  it('nilai dijepit 0..1 dan NaN/Infinity (data tidak sah) dibuang jadi 0', () => {
    expect(pushLevel([], 5, 3)[0]).toBe(1);
    expect(pushLevel([], -2, 3)[0]).toBe(0);
    expect(pushLevel([], Number.NaN, 3)[0]).toBe(0);
    expect(pushLevel([], Number.POSITIVE_INFINITY, 3)[0]).toBe(0);
  });

  it('cap 0 / negatif → dianggap 1 (selalu simpan sampel terakhir)', () => {
    const h = pushLevel([0.3, 0.4], 0.9, 0);
    expect(h).toHaveLength(1);
    expect(h[0]).toBe(0.9);
  });
});

describe('segColor — zona warna meter puncak', () => {
  it('zona aman hijau, waspada kuning, kepenuhan merah', () => {
    expect(segColor(0)).toBe('#34c759');
    expect(segColor(0.5)).toBe('#34c759');
    expect(segColor(0.7)).toBe('#ffd60a');
    expect(segColor(0.95)).toBe('#ff453a');
  });

  it('input di luar 0..1 dijepit, tidak melempar', () => {
    expect(segColor(-3)).toBe('#34c759');
    expect(segColor(2)).toBe('#ff453a');
  });
});
