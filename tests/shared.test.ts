import { describe, expect, it } from 'vitest';
import { buildFilename, formatStamp, sanitizeSegment, uniqueFilename } from '../shared/filename';
import { backoffMs } from '../shared/backoff';
import { availableBytes, canReserve, QUOTA_BYTES } from '../shared/quota';
import { canTransition } from '../shared/states';
import { detectMime, isSafeFilename, isValidSize, MAX_PHOTO_BYTES, validateClass, validateName } from '../shared/validation';
import { resolveTheme } from '../src/lib/settings';

describe('filename', () => {
  it('format timestamp lokal (UTC+7)', () => {
    const ms = Date.UTC(2026, 9, 12, 2, 15, 30); // 09:15:30 WIB
    expect(formatStamp(ms, -420)).toBe('20261012_091530');
  });
  it('contoh nama file sesuai spesifikasi', () => {
    const ms = Date.UTC(2026, 9, 12, 2, 15, 30);
    expect(buildFilename({ capturedAt: ms, offsetMin: -420, childName: 'Ahmad Fauzan', className: '6A', mime: 'image/jpeg' }, 1)).toBe('20261012_091530_Ahmad_Fauzan_6A_001.jpg');
  });
  it('nama file dengan angka (permintaan lapangan)', () => {
    const ms = Date.UTC(2026, 9, 12, 2, 15, 30);
    expect(buildFilename({ capturedAt: ms, offsetMin: -420, childName: 'Ahmad Fauzan 2', className: '6A', mime: 'image/jpeg' }, 1)).toBe('20261012_091530_Ahmad_Fauzan_2_6A_001.jpg');
  });
  it('sanitasi path traversal & karakter kontrol', () => {
    expect(sanitizeSegment('../../etc/passwd')).toBe('etc_passwd');
    expect(sanitizeSegment('a\u0000b/c\\d')).toBe('a_b_c_d');
    expect(sanitizeSegment('///')).toBe('Tanpa_Nama');
    expect(sanitizeSegment('x'.repeat(200)).length).toBeLessThanOrEqual(40);
  });
  it('unik: tidak menimpa dan menaikkan nomor urut', () => {
    const p = { capturedAt: 1_000_000, offsetMin: 0, childName: 'Siti', mime: 'image/jpeg' };
    const first = uniqueFilename(p, []);
    const second = uniqueFilename(p, [first]);
    const third = uniqueFilename(p, [first.toUpperCase(), second]);
    expect(new Set([first, second, third]).size).toBe(3);
  });
});

describe('validasi', () => {
  it('nama anak — huruf', () => {
    expect(validateName('  Ahmad   Fauzan ')).toEqual({ ok: true, value: 'Ahmad Fauzan' });
    expect(validateName("D'Angelo-Putri").ok).toBe(true);
  });
  it('nama anak — BOLEH ANGKA (keluhan lapangan)', () => {
    expect(validateName('Ahmad Fauzan 2')).toEqual({ ok: true, value: 'Ahmad Fauzan 2' });
    expect(validateName('Tim 4A').ok).toBe(true);
    expect(validateName('R2').ok).toBe(true);
    expect(validateName('Ahmad 12 Juni').ok).toBe(true);
  });
  it('nama anak — tetap menolak yang berbahaya', () => {
    expect(validateName('A').ok).toBe(false);
    expect(validateName('<script>').ok).toBe(false);
    expect(validateName('a\u0000b').ok).toBe(false);
    expect(validateName('x'.repeat(61)).ok).toBe(false);
    expect(validateName(undefined).ok).toBe(false);
  });
  it('kelas opsional', () => {
    expect(validateClass('').ok).toBe(true);
    expect(validateClass('6A').ok).toBe(true);
    expect(validateClass('../x').ok).toBe(false);
  });
  it('magic bytes & ukuran', () => {
    expect(detectMime(new Uint8Array([0xff, 0xd8, 0xff, 0xe0]))).toBe('image/jpeg');
    expect(detectMime(new Uint8Array([0x89, 0x50, 0x4e, 0x47, 13, 10, 26, 10]))).toBe('image/png');
    expect(detectMime(new Uint8Array([1, 2, 3, 4]))).toBeNull();
    expect(isValidSize(MAX_PHOTO_BYTES)).toBe(true);
    expect(isValidSize(MAX_PHOTO_BYTES + 1)).toBe(false);
    expect(isValidSize(0)).toBe(false);
  });
  it('nama file aman', () => {
    expect(isSafeFilename('20261012_091530_Ahmad_2_6A_001.jpg')).toBe(true);
    expect(isSafeFilename('../x.jpg')).toBe(false);
    expect(isSafeFilename('a/b.jpg')).toBe(false);
  });
});

describe('status foto', () => {
  it('transisi valid dan tidak valid', () => {
    expect(canTransition('needs_review', 'ready_to_upload')).toBe(true);
    expect(canTransition('needs_review', 'synced')).toBe(false);
    expect(canTransition('uploading', 'synced')).toBe(true);
    expect(canTransition('synced', 'uploading')).toBe(false);
    expect(canTransition('synced', 'delete_pending')).toBe(true);
    expect(canTransition('delete_pending', 'synced')).toBe(false);
  });
});

describe('backoff & kuota', () => {
  it('backoff naik eksponensial dan dibatasi', () => {
    const mid = () => 0.5;
    expect(backoffMs(1, mid)).toBe(5000);
    expect(backoffMs(2, mid)).toBe(10000);
    expect(backoffMs(3, mid)).toBe(20000);
    expect(backoffMs(50, mid)).toBe(900000);
  });
  it('perhitungan kuota', () => {
    expect(QUOTA_BYTES).toBe(1_000_000_000);
    expect(canReserve(0, 0, 25_000_000)).toBe(true);
    expect(canReserve(990_000_000, 5_000_000, 5_000_001)).toBe(false);
    expect(canReserve(990_000_000, 5_000_000, 5_000_000)).toBe(true);
    expect(canReserve(0, 0, 0)).toBe(false);
    expect(availableBytes(900_000_000, 200_000_000)).toBe(0);
  });
});

describe('tema', () => {
  it('auto mengikuti sistem', () => {
    expect(resolveTheme('auto', true)).toBe('light');
    expect(resolveTheme('auto', false)).toBe('dark');
    expect(resolveTheme('dark', true)).toBe('dark');
    expect(resolveTheme('light', false)).toBe('light');
  });
});
