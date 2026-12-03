import { describe, expect, it } from 'vitest';
import { isProjectType, MAX_NOTE, PROJECT_TYPES, validateNameOrEmpty, validateNote } from '../shared/validation';

describe('validasi project & catatan', () => {
  it('nama anak boleh kosong khusus foto dokumentasi umum', () => {
    expect(validateNameOrEmpty('')).toEqual({ ok: true, value: '' });
    expect(validateNameOrEmpty(undefined)).toEqual({ ok: true, value: '' });
    expect(validateNameOrEmpty(null)).toEqual({ ok: true, value: '' });
    expect(validateNameOrEmpty('Ahmad Fauzan')).toEqual({ ok: true, value: 'Ahmad Fauzan' });
    expect(validateNameOrEmpty('A').ok).toBe(false);      // bila diisi, tetap divalidasi ketat
    expect(validateNameOrEmpty('<x>').ok).toBe(false);
  });
  it('catatan: opsional, dirapikan, dipangkas ke batas', () => {
    expect(validateNote('Ingin jadi astronaut')).toEqual({ ok: true, value: 'Ingin jadi astronaut' });
    expect(validateNote('  spasi   berlebih  ')).toEqual({ ok: true, value: 'spasi berlebih' });
    expect(validateNote('')).toEqual({ ok: true, value: '' });
    expect(validateNote('a\u0000b').ok).toBe(false);      // karakter kontrol ditolak
    const r = validateNote('x'.repeat(500));
    expect(r.ok).toBe(true);
    if (r.ok) expect(r.value.length).toBe(MAX_NOTE);
  });
  it('jenis project hanya nilai yang dikenal', () => {
    expect(isProjectType('per_anak')).toBe(true);
    expect(isProjectType('per_anak_catatan')).toBe(true);
    expect(isProjectType('umum')).toBe(true);
    expect(isProjectType('haha')).toBe(false);
    expect(isProjectType(undefined)).toBe(false);
    expect(PROJECT_TYPES.length).toBe(3);
  });
});
