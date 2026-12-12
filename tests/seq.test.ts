import { describe, expect, it } from 'vitest';
import { nextChild } from '../src/lib/seq';
import type { ChildRec } from '../src/lib/types';

const kid = (name: string, className: string): ChildRec =>
  ({ id: name, accountId: 'A', name, className, createdAt: 0, lastUsedAt: 0 });
const kids = [kid('Budi', '6A'), kid('Ahmad', '6A'), kid('Siti', '6A'), kid('Rina', '5B')];

describe('nextChild (mode berurutan)', () => {
  it('anak berikutnya setelah yang baru difoto, urut nama', () => {
    expect(nextChild(kids, new Set(['ahmad']), 'ahmad', '6A')?.name).toBe('Budi');
  });
  it('melewati yang sudah difoto', () => {
    expect(nextChild(kids, new Set(['ahmad', 'budi']), 'ahmad', '6A')?.name).toBe('Siti');
  });
  it('putar ke awal bila sisa ada di depan', () => {
    expect(nextChild(kids, new Set(['siti']), 'siti', '6A')?.name).toBe('Ahmad');
  });
  it('semua sudah difoto → null', () => {
    expect(nextChild(kids, new Set(['ahmad', 'budi', 'siti']), 'siti', '6A')).toBeNull();
  });
  it('hanya anak sekelas — Rina (5B) tidak ikut; setelah Ahmad, yang belum difoto adalah Budi', () => {
    expect(nextChild(kids, new Set(), 'ahmad', '6A')?.name).toBe('Budi');
    expect(nextChild(kids, new Set(), null, '5B')?.name).toBe('Rina');
  });
  it('nama tak dikenal / tanpa titik mulai → anak pertama yang belum difoto', () => {
    expect(nextChild(kids, new Set(['ahmad']), 'tidak-ada', '6A')?.name).toBe('Budi');
    expect(nextChild(kids, new Set(), null, '6A')?.name).toBe('Ahmad');
  });
  it('tanpa kelas → semua anak dalam lingkup', () => {
    expect(nextChild(kids, new Set(['ahmad']), 'ahmad')?.name).toBe('Budi');
  });
});
