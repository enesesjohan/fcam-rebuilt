import { describe, expect, it } from 'vitest';
import { parseChildLines } from '../shared/childlist';

describe('parseChildLines (impor daftar anak)', () => {
  it('satu nama per baris tanpa kelas', () => {
    const r = parseChildLines('Ahmad Fauzan\nBudi Santoso\n\nSiti Aminah');
    expect(r.added.map((a) => a.name)).toEqual(['Ahmad Fauzan', 'Budi Santoso', 'Siti Aminah']);
    expect(r.added.every((a) => a.className === '')).toBe(true);
  });
  it('kelas di kolom kedua: koma, tab, titik-koma, pipa', () => {
    const r = parseChildLines('Ahmad, 6A\nBudi\t5B\nSiti;4C\nRina | 3A');
    expect(r.added.map((a) => a.className)).toEqual(['6A', '5B', '4C', '3A']);
  });
  it('kelas dalam kurung dan penomoran daftar dibuang', () => {
    const r = parseChildLines('1. Ahmad Fauzan (6A)\n2) Budi (5B)');
    expect(r.added).toEqual([{ name: 'Ahmad Fauzan', className: '6A' }, { name: 'Budi', className: '5B' }]);
  });
  it('baris kepala tabel dilewati', () => {
    const r = parseChildLines('Nama\nKelas\nAhmad, 6A');
    expect(r.skippedHeaders).toBe(2);
    expect(r.added.length).toBe(1);
  });
  it('duplikat dalam tempelan dilaporkan, tidak dobel masuk', () => {
    const r = parseChildLines('Siti Aminah\nsiti aminah\nSiti Aminah, 6A');
    expect(r.added.length).toBe(1);
    expect(r.duplicates.length).toBe(2);
  });
  it('baris tidak valid dilaporkan dengan nomor baris dan alasan', () => {
    const r = parseChildLines('Ahmad\nA\nBudi, kelasnya-angka-123456');
    expect(r.added.map((a) => a.name)).toEqual(['Ahmad']);
    expect(r.invalid.length).toBe(2);
    expect(r.invalid[0].line).toBe(2);
  });
});
