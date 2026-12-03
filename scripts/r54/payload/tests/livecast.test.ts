import { describe, expect, it } from 'vitest';
import { LADDER, castLabel, clampRateMs, shouldStepDown } from '../src/lib/livecast';

describe('clampRateMs (hint laju snapshot dari laptop)', () => {
  it('nilai wajar diterima apa adanya', () => {
    expect(clampRateMs(1200)).toBe(1200);
    expect(clampRateMs(300)).toBe(300);
    expect(clampRateMs(10_000)).toBe(10_000);
  });
  it('di luar batas diklem ke [300, 10000]', () => {
    expect(clampRateMs(50)).toBe(300);
    expect(clampRateMs(1)).toBe(300);
    expect(clampRateMs(999_999)).toBe(10_000);
  });
  it('bukan angka → default 1500', () => {
    expect(clampRateMs(undefined)).toBe(1500);
    expect(clampRateMs('cepat' as unknown)).toBe(1500);
    expect(clampRateMs(NaN)).toBe(1500);
    expect(clampRateMs(Infinity)).toBe(1500);
  });
  it('dibulatkan ke ms bulat', () => {
    expect(clampRateMs(1234.6)).toBe(1235);
  });
});

describe('shouldStepDown (keputusan turun tangga kualitas)', () => {
  it('bitrate mentok → turun', () => {
    expect(shouldStepDown({ bitrateKbps: 80, rttMs: 120, lossPct: 0 })).toBe(true);
    expect(shouldStepDown({ bitrateKbps: 119 })).toBe(true);
  });
  it('RTT payah → turun', () => {
    expect(shouldStepDown({ bitrateKbps: 400, rttMs: 900 })).toBe(true);
  });
  it('kehilangan paket >8% → turun', () => {
    expect(shouldStepDown({ bitrateKbps: 400, rttMs: 100, lossPct: 9 })).toBe(true);
    expect(shouldStepDown({ bitrateKbps: 400, rttMs: 100, lossPct: 8 })).toBe(false);
  });
  it('jaringan sehat → tetap', () => {
    expect(shouldStepDown({ bitrateKbps: 400, rttMs: 120, lossPct: 1 })).toBe(false);
    expect(shouldStepDown({})).toBe(false);
    expect(shouldStepDown({ bitrateKbps: null, rttMs: null, lossPct: null })).toBe(false);
  });
  it('tepat di ambang tidak turun (batas eksklusif)', () => {
    expect(shouldStepDown({ bitrateKbps: 120 })).toBe(false);
    expect(shouldStepDown({ rttMs: 800 })).toBe(false);
  });
});

describe('LADDER (tangga encoding adaptif)', () => {
  it('monoton turun: kbps & fps turun, scale naik', () => {
    for (let i = 1; i < LADDER.length; i += 1) {
      expect(LADDER[i].kbps).toBeLessThan(LADDER[i - 1].kbps);
      expect(LADDER[i].fps).toBeLessThan(LADDER[i - 1].fps);
      expect(LADDER[i].scale).toBeGreaterThan(LADDER[i - 1].scale);
    }
  });
  it('rung awal = 500kbps / 15fps (desain CCTV 480p)', () => {
    expect(LADDER[0]).toEqual({ kbps: 500, fps: 15, scale: 2 });
  });
});

describe('castLabel (teks pill status siar)', () => {
  it('laptop belum terlihat → REMOTE AKTIF (teks lama)', () => {
    expect(castLabel({ pcAlive: false, p2p: 'idle', fallback: false })).toBe('REMOTE AKTIF');
  });
  it('tersambung P2P', () => {
    expect(castLabel({ pcAlive: true, p2p: 'connected', fallback: false })).toBe('REMOTE · SIAR P2P');
  });
  it('mode fallback snapshot', () => {
    expect(castLabel({ pcAlive: true, p2p: 'failed', fallback: true })).toBe('REMOTE · SIAR SNAPSHOT');
    expect(castLabel({ pcAlive: true, p2p: 'connecting', fallback: true })).toBe('REMOTE · SIAR SNAPSHOT');
  });
  it('menyambung (offer dijawab, belum tersambung)', () => {
    expect(castLabel({ pcAlive: true, p2p: 'connecting', fallback: false })).toBe('REMOTE · MENYAMBUNG');
    expect(castLabel({ pcAlive: true, p2p: 'idle', fallback: false })).toBe('REMOTE · MENYAMBUNG');
  });
});
