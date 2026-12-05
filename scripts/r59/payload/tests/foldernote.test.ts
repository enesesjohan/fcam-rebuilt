import { describe, expect, it } from 'vitest';
import { MAX_FOLDER_NOTE, sanitizeFolderNote } from '../src/lib/folders';

describe('sanitizeFolderNote (cermin klien validasi server R59)', () => {
  it('teks biasa lolos apa adanya', () => {
    expect(sanitizeFolderNote('kelas 6A — seragam pramuka')).toBe('kelas 6A — seragam pramuka');
  });
  it('spasi & baris baru di ujung dipangkas', () => {
    expect(sanitizeFolderNote('  baca dulu \n ')).toBe('baca dulu');
  });
  it('baris baru DI TENGAH tetap diizinkan (catatan multi-baris)', () => {
    expect(sanitizeFolderNote('baris 1\nbaris 2')).toBe('baris 1\nbaris 2');
  });
  it('karakter kendali dibuang (tab, bell, ESC) tapi baris baru selamat', () => {
    expect(sanitizeFolderNote('a\tb\u0007c\u001bd\ne')).toBe('abcd\ne');
  });
  it('Unicode di-NFC (e + aksen menyatu jadi é) — konsisten dgn server', () => {
    expect(sanitizeFolderNote('caf\u0065\u0301')).toBe('caf\u00e9');
  });
  it('teks lebih dari 280 karakter dipotong jadi tepat 280', () => {
    const panjang = 'x'.repeat(400);
    expect(sanitizeFolderNote(panjang)).toHaveLength(MAX_FOLDER_NOTE);
  });
  it('string kosong / spasi saja jadi kosong (hapus catatan)', () => {
    expect(sanitizeFolderNote('')).toBe('');
    expect(sanitizeFolderNote('   \n  ')).toBe('');
  });
  it('batas sama dgn server (280) — sinkron dgn worker/src/folders.ts', () => {
    expect(MAX_FOLDER_NOTE).toBe(280);
  });
});
