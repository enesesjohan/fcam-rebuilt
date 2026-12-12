import { describe, expect, it } from 'vitest';
import { validateAppName } from '../shared/validation';

describe('validateAppName (branding admin)', () => {
  it('nama valid dirapikan', () => {
    expect(validateAppName('  Kamera Al Furqon ')).toEqual({ ok: true, value: 'Kamera Al Furqon' });
  });
  it('terlalu pendek ditolak', () => {
    expect(validateAppName('A').ok).toBe(false);
    expect(validateAppName('').ok).toBe(false);
  });
  it('terlalu panjang ditolak (maks 40)', () => {
    expect(validateAppName('x'.repeat(40)).ok).toBe(true);
    expect(validateAppName('x'.repeat(41)).ok).toBe(false);
  });
  it('karakter berbahaya ditolak', () => {
    expect(validateAppName('App <script>').ok).toBe(false);
    expect(validateAppName('App "kutip"').ok).toBe(false);
    expect(validateAppName('a\u0000b').ok).toBe(false);
  });
  it('bukan string ditolak', () => {
    expect(validateAppName(undefined).ok).toBe(false);
    expect(validateAppName(123).ok).toBe(false);
  });
});
