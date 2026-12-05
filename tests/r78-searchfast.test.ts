// R78: ekuivalensi jalur cepat pencarian — hasil filter R78 (blob + includes)
// HARUS identik dengan jalur lama (fields + edit distance) untuk data acak,
// termasuk typo (fuzzy), banyak token, dan teks OCR. Semantik tidak boleh
// berubah sedikit pun; benchmark hanya melaporkan kecepatan.
import { describe, expect, it } from 'vitest';
import { buildSearchIndex, photoMatches, tokenize, type Filters } from '../src/lib/search';
import type { PhotoRec } from '../src/lib/types';

const KLASA = ['A1', 'A2', 'B1', 'B2'];
const PROJ = ['HUT RI', 'Manasik', 'Field Trip'];
const NAMA = ['Ahmad', 'Bunga', 'Citra', 'Dedi', 'Eka', 'Fajar'];

// PRNG deterministik (mulberry32) — laporan/tes bisa diulang persis.
function prng(seed: number) { return () => { seed |= 0; seed = (seed + 0x6d2b79f5) | 0; let t = Math.imul(seed ^ (seed >>> 15), 1 | seed); t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t; return ((t ^ (t >>> 14)) >>> 0) / 4294967296; }; }

function mkPhotos(n: number, rand: () => number): PhotoRec[] {
  const out: PhotoRec[] = [];
  for (let i = 0; i < n; i++) {
    out.push({
      id: `p${i}`,
      accountId: 'acc1',
      kind: rand() < 0.2 ? 'video' : 'photo',
      mime: 'image/jpeg',
      loc: 'opfs',
      state: 'ready',
      childName: rand() < 0.15 ? '' : `${NAMA[Math.floor(rand() * NAMA.length)]} ${Math.floor(rand() * 50)}`,
      extraNames: rand() < 0.3 ? [`${NAMA[Math.floor(rand() * NAMA.length)]} ${Math.floor(rand() * 50)}`] : [],
      className: KLASA[Math.floor(rand() * KLASA.length)],
      activityName: rand() < 0.2 ? '' : PROJ[Math.floor(rand() * PROJ.length)],
      note: rand() < 0.4 ? 'catatan lapangan ' + Math.floor(rand() * 99) : '',
      deviceId: `dev${Math.floor(rand() * 6)}`,
      deviceLabel: `Perangkat ${Math.floor(rand() * 6)}`,
      filename: `IMG_${Math.floor(rand() * 9999)}.jpg`,
      capturedAt: 1_700_000_000_000 + Math.floor(rand() * 3_000_000_000),
      savedAt: 1_700_000_000_000,
      attempts: 0,
      nextRetryAt: 0,
    } as unknown as PhotoRec);
  }
  return out;
}

const QUERIES = ['bunga', 'bugna', 'citrra', 'manask', 'hut ri', 'lapangan 42', 'a'];
const OCR = new Map<string, string>([['p0', 'rapor semester ganjil'], ['p3', 'banner wisuda']]);

describe('R78: ekuivalensi pencarian cepat vs lama', () => {
  it('keputusan filter identik pada 400 foto acak × 7 kueri', () => {
    const rand = prng(20261112);
    const photos = mkPhotos(400, rand);
    for (const q of QUERIES) {
      const tokens = tokenize(q);
      const index = buildSearchIndex(photos, OCR);
      for (const cls of ['', 'B1']) {
        for (const proj of ['', 'Manasik']) {
          const f: Filters = { tokens, className: cls, project: proj, device: '', from: null, to: null };
          for (const p of photos) {
            const lama = photoMatches(p, f, OCR);
            const baru = photoMatches(p, f, OCR, index);
            expect(baru, `${q}/${cls}/${proj}/${p.id}`).toBe(lama);
          }
        }
      }
    }
  });

  it('tanpa OCR: identik juga', () => {
    const rand = prng(77);
    const photos = mkPhotos(200, rand);
    const tokens = tokenize('eka');
    const index = buildSearchIndex(photos);
    const f: Filters = { tokens, className: '', project: '', device: '', from: null, to: null };
    for (const p of photos) expect(photoMatches(p, f, undefined, index)).toBe(photoMatches(p, f));
  });

  it('typo memicu fuzzy: kata salah ketik tetap menemukan foto yang benar', () => {
    const rand = prng(9);
    const photos = mkPhotos(300, rand);
    const index = buildSearchIndex(photos);
    // 'bugna' (typo 'bunga', jarak 1) harus cocok dengan foto yang memuat 'bunga'
    const f: Filters = { tokens: tokenize('bugna'), className: '', project: '', device: '', from: null, to: null };
    const hasil = photos.filter((p) => photoMatches(p, f, undefined, index));
    const adaBunga = photos.some((p) => p.childName.toLowerCase().includes('bunga') && hasil.includes(p));
    expect(adaBunga).toBe(true);
    // dan jumlah hasil harus sama dengan jalur lambat (kebenaran penuh)
    expect(hasil.length).toBe(photos.filter((p) => photoMatches(p, f)).length);
  });
});
