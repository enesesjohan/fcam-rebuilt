// R81: uji unggah berkelah — mesin status bongkah (murni worker) + konstanta
// batas + matematika watchdog rekam. Semua TANPA workerd: fokus pada logika
// murni yang dipakai rute /chunk dan finalize.
import { describe, expect, it } from 'vitest';
import { parseChunkState, stateKeyOf, partKeyOf } from '../worker/src/uploads';
import { MAX_VIDEO_BYTES, MAX_SINGLE_PUT_BYTES, MAX_CHUNK_BYTES, MAX_VIDEO_PARTS } from '../shared/validation';
import { VIDEO_REC_SAFE_BYTES, VIDEO_REC_LIMIT_MS, videoMaxRecMs, videoSpec } from '../src/lib/compression';

const te = (s: string) => new TextEncoder().encode(s);

describe('R81: status bongkah (parseChunkState)', () => {
  it('valid: objek lengkap', () => {
    const st = parseChunkState(te(JSON.stringify({ n: 3, off: 24_000_000, dest: 'vps' })));
    expect(st).toEqual({ n: 3, off: 24_000_000, dest: 'vps' });
  });

  it('null: tidak ada / rusak', () => {
    expect(parseChunkState(null)).toBeNull();
    expect(parseChunkState(te('bukan json'))).toBeNull();
  });

  it('menolak bentuk salah (n/off bukan bilangan, dest asing)', () => {
    expect(parseChunkState(te(JSON.stringify({ n: -1, off: 0, dest: 'vps' })))).toBeNull();
    expect(parseChunkState(te(JSON.stringify({ n: 1.5, off: 0, dest: 'vps' })))).toBeNull();
    expect(parseChunkState(te(JSON.stringify({ n: 1, off: 'x', dest: 'vps' })))).toBeNull();
    expect(parseChunkState(te(JSON.stringify({ n: 1, off: 8, dest: 'cdrom' })))).toBeNull();
    expect(parseChunkState(te('{}'))).toBeNull();
  });

  it('dest emerg diterima (jalur darurat R2)', () => {
    const st = parseChunkState(te(JSON.stringify({ n: 0, off: 0, dest: 'emerg' })));
    expect(st?.dest).toBe('emerg');
  });
});

describe('R81: pola kunci penyimpanan', () => {
  const r2 = 'photos/ak-1/ph-2';
  it('state & part mengikuti r2_key', () => {
    expect(stateKeyOf(r2)).toBe('photos/ak-1/ph-2.cst');
    expect(partKeyOf(r2, 0)).toBe('photos/ak-1/ph-2.c0');
    expect(partKeyOf(r2, 37)).toBe('photos/ak-1/ph-2.c37');
  });
  it('kunci lolos regex ketat media.ts (titik & digit diperbolehkan)', () => {
    const re = /^(photos|thumbs|branding)\/[A-Za-z0-9._\-/]+$/;
    expect(re.test(partKeyOf(r2, 5))).toBe(true);
    expect(re.test(stateKeyOf(r2))).toBe(true);
  });
});

describe('R81: batas baru', () => {
  it('video 300 MB, jalur tunggal 80 MB, bongkah 10 MB, plafon 64 bongkah', () => {
    expect(MAX_VIDEO_BYTES).toBe(300_000_000);
    expect(MAX_SINGLE_PUT_BYTES).toBe(80_000_000);
    expect(MAX_CHUNK_BYTES).toBe(10_000_000);
    expect(MAX_VIDEO_PARTS).toBe(64);
  });
  it('video terbesar (12 Mbps × 3 menit) muat dalam plafon bongkah', () => {
    const bytes = 12_000_000 / 8 * 180; // 270 MB
    const parts = Math.ceil(bytes / 8_000_000);
    expect(parts).toBeLessThanOrEqual(MAX_VIDEO_PARTS);
  });
});

describe('R81: watchdog rekam — plafon 3 menit yang mengikat', () => {
  it('margin 290 MB', () => {
    expect(VIDEO_REC_SAFE_BYTES).toBe(290_000_000);
  });
  it('semua profil video dibatasi 3 menit (bukan lagi 78 MB ≈ 51 dtk)', () => {
    for (const s of [videoSpec('original'), videoSpec('high'), videoSpec('medium'), videoSpec('low')] as const) {
      expect(videoMaxRecMs(s)).toBe(VIDEO_REC_LIMIT_MS);
    }
  });
  it('margin benar-benar cukup utk video terbesar: 290 MB ≥ 12 Mbps × 180 dtk', () => {
    const need = (12_000_000 + 96_000) * 180 / 8;
    expect(VIDEO_REC_SAFE_BYTES).toBeGreaterThanOrEqual(need);
  });
});
