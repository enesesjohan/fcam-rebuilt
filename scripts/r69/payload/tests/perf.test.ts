// R69: uji GUBERNUR PERFORMA — logika murni di src/lib/perf.ts.
// Empat keluhan lapangan (patah-patah/ngelag) ditambal lewat: deteksi perangkat
// lemah, mesin keputusan level gubernur, jarak analisis adaptif, dan gerbang
// pembaruan waterpass. Semua murni — DOM tak disentuh di sini.
import { describe, expect, it } from 'vitest';
import { analysisIntervalMs, isLowEndDevice, nextPerfLevel, PERF_THRESH, tiltShouldUpdate } from '../src/lib/perf';

describe('R69 isLowEndDevice — heuristik perangkat lemah', () => {
  it('RAM ≤ 3GB dianggap lemah (deviceMemory Chrome, satuan GB)', () => {
    expect(isLowEndDevice(2, 8)).toBe(true);
    expect(isLowEndDevice(3, 8)).toBe(true);
  });
  it('RAM > 3GB dan core > 4 dianggap mampu', () => {
    expect(isLowEndDevice(4, 6)).toBe(false);
    expect(isLowEndDevice(8, 8)).toBe(false);
  });
  it('core CPU ≤ 4 dianggap lemah meski RAM tak dilaporkan (Safari)', () => {
    expect(isLowEndDevice(undefined, 4)).toBe(true);
    expect(isLowEndDevice(undefined, 2)).toBe(true);
    expect(isLowEndDevice(undefined, 6)).toBe(false);
  });
  it('tak ada data sama sekali → asumsi mampu (gubernur runtime tetap berjaga)', () => {
    expect(isLowEndDevice(undefined, undefined)).toBe(false);
  });
  it('nilai tak sehat (0/NaN/negatif) diabaikan, bukan dianggap lemah', () => {
    expect(isLowEndDevice(0, 6)).toBe(false);
    expect(isLowEndDevice(NaN, 6)).toBe(false);
    expect(isLowEndDevice(8, 0)).toBe(false);
  });
});

describe('R69 nextPerfLevel — mesin keputusan gubernur fps', () => {
  it('fps sehat → tetap di level 0', () => {
    expect(nextPerfLevel(0, [29, 30, 28])).toEqual({ level: 0, action: 'tetap' });
  });
  it('fps < 22 tiga sampel berturut-turut → perketat ke level 1', () => {
    expect(nextPerfLevel(0, [30, 18, 19, 20])).toEqual({ level: 1, action: 'perketat' });
  });
  it('baru dua sampel buruk → belum (butuh 3, anti-flapping)', () => {
    expect(nextPerfLevel(0, [30, 18, 19])).toEqual({ level: 0, action: 'tetap' });
  });
  it('buruk + baik berselang → tidak eskalasi (harus BERTURUT-TURUT)', () => {
    expect(nextPerfLevel(0, [18, 30, 19, 30, 20])).toEqual({ level: 0, action: 'tetap' });
  });
  it('level 1 + fps < 15 tiga kali → turunkan resolusi ke level 2', () => {
    expect(nextPerfLevel(1, [12, 13, 14])).toEqual({ level: 2, action: 'turunkan-resolusi' });
  });
  it('level 1 + fps 16-21 (berat tapi tidak parah) → tetap (tidak buang resolusi)', () => {
    expect(nextPerfLevel(1, [18, 19, 20])).toEqual({ level: 1, action: 'tetap' });
  });
  it('level 2 + tetap buruk → tetap (tak ada lagi yang bisa dikorbankan)', () => {
    expect(nextPerfLevel(2, [10, 11, 10])).toEqual({ level: 2, action: 'tetap' });
  });
  it('pemulihan: 8 sampel sehat → longgarkan satu level', () => {
    expect(nextPerfLevel(1, [28, 29, 30, 28, 29, 30, 28, 29])).toEqual({ level: 0, action: 'longgarkan' });
    expect(nextPerfLevel(2, [28, 29, 30, 28, 29, 30, 28, 29])).toEqual({ level: 1, action: 'longgarkan' });
  });
  it('pemulihan baru 7 sampel sehat → belum (anti flip-flop)', () => {
    expect(nextPerfLevel(1, [28, 29, 30, 28, 29, 30, 28])).toEqual({ level: 1, action: 'tetap' });
  });
  it('sampel NaN/Infinity dibuang sebelum menilai', () => {
    expect(nextPerfLevel(0, [NaN, 18, 19, 20])).toEqual({ level: 1, action: 'perketat' });
    expect(nextPerfLevel(0, [Infinity, 30, 30, 30])).toEqual({ level: 0, action: 'tetap' });
  });
  it('level di luar 0..2 dijepit ke rentang sah', () => {
    expect(nextPerfLevel(7, [30])).toEqual({ level: 2, action: 'tetap' });
    expect(nextPerfLevel(-3, [30])).toEqual({ level: 0, action: 'tetap' });
  });
  it('array kosong → tetap', () => {
    expect(nextPerfLevel(0, [])).toEqual({ level: 0, action: 'tetap' });
  });
});

describe('R69 analysisIntervalMs — jarak analisis adaptif', () => {
  it('level 0 = 260ms (kadens normal R56)', () => {
    expect(analysisIntervalMs(0)).toBe(260);
  });
  it('level 1 & 2 = 520ms (hemat CPU saat HP kewalahan)', () => {
    expect(analysisIntervalMs(1)).toBe(520);
    expect(analysisIntervalMs(2)).toBe(520);
  });
});

describe('R69 tiltShouldUpdate — gerbang waterpass 60Hz', () => {
  it('pembacaan pertama selalu lolos', () => {
    expect(tiltShouldUpdate(null, 3.2, 0, 500)).toBe(true);
  });
  it('kurang dari 100ms sejak pembaruan terakhir → ditahan', () => {
    expect(tiltShouldUpdate(2.0, 5.0, 1000, 1040)).toBe(false);
  });
  it('≥100ms DAN geser ≥0,5° → lolos (ini yang mematikan badai re-render)', () => {
    expect(tiltShouldUpdate(2.0, 2.6, 1000, 1120)).toBe(true);
  });
  it('≥100ms tapi geser <0,5° → ditahan (layar diam, jangan render)', () => {
    expect(tiltShouldUpdate(2.0, 2.3, 1000, 1120)).toBe(false);
  });
  it('melewati titik datar (tanda berubah, dekat 0°) → lolos walau geser kecil', () => {
    expect(tiltShouldUpdate(0.2, -0.1, 1000, 1120)).toBe(true);
  });
  it('jauh dari titik datar → tanda tak relevan, geser kecil tetap ditahan', () => {
    expect(tiltShouldUpdate(12.0, 11.8, 1000, 1120)).toBe(false);
  });
  it('sudut NaN → ditahan', () => {
    expect(tiltShouldUpdate(2.0, NaN, 1000, 1120)).toBe(false);
  });
});

describe('R69 PERF_THRESH — ambang konsisten dengan mesin keputusan', () => {
  it('ambang eskalasi lebih longgar daripada ambang penurunan resolusi', () => {
    expect(PERF_THRESH.downscale).toBeLessThan(PERF_THRESH.tighten);
  });
  it('ambang pemulihan lebih tinggi daripada eskalasi (histeresis)', () => {
    expect(PERF_THRESH.recover).toBeGreaterThan(PERF_THRESH.tighten);
  });
});
