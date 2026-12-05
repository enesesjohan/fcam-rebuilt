// R78: ekuivalensi editDistance berpita (banded + berhenti dini) vs DP penuh.
// Keputusan pemanggil pencarian selalu "d <= max", jadi untuk SEMUA pasangan
// string kecil: (banded <= max) ⇔ (penuh <= max), dan saat d <= max nilainya
// harus sama persis. Nilai > max boleh berupa apa pun asal > max.
import { describe, expect, it } from 'vitest';
import { editDistance } from '../shared/validation';

const full = (a: string, b: string): number => editDistance(a, b);

function* words(len: number): Generator<string> {
  for (const s of ['a', 'b', 'c']) {
    if (len === 1) yield s;
    else for (const t of words(len - 1)) yield s + t;
  }
}

describe('R78: editDistance berpita ekuivalen DP penuh', () => {
  it('semua pasangan kata len 0..3 × max 0..3', () => {
    const A = ['', ...[...words(1)], ...[...words(2)], ...[...words(3)]];
    for (const a of A) {
      for (const b of A) {
        const dFull = full(a, b);
        for (let max = 0; max <= 3; max++) {
          const dBanded = editDistance(a, b, max);
          if (dFull <= max) expect(dBanded, `${a}/${b}/${max}`).toBe(dFull);
          else expect(dBanded, `${a}/${b}/${max}`).toBeGreaterThan(max);
        }
      }
    }
  });

  it('tanpa max: hasil identik dengan DP penuh asli', () => {
    expect(full('kitten', 'sitting')).toBe(3);
    expect(full('bunga', 'bugna')).toBe(2); // transposisi = 2 substitusi (Levenshtein murni, bukan Damerau)
    expect(full('abc', '')).toBe(3);
    expect(full('', 'xyz')).toBe(3);
    expect(full('sama', 'sama')).toBe(0);
  });

  it('kasus tepat di batas pita', () => {
    expect(editDistance('abcd', 'ab', 2)).toBe(2);
    expect(editDistance('ab', 'abcd', 2)).toBe(2);
    expect(editDistance('abcde', 'axcxe', 2)).toBe(2);
    expect(editDistance('abcde', 'xxxxx', 2)).toBeGreaterThan(2);
    expect(editDistance('', '', 0)).toBe(0);
    expect(editDistance('a', '', 0)).toBeGreaterThan(0);
  });
});
