// R78: benchmark internal — beban data galeri pada perangkat dengan ribuan foto.
// Mengukur biaya listPhotos-like (getAllFromIndex + sort), photoMatches, dan
// tokensMatch dengan data sintetis 1k/5k/10k. Bukan unit test — hanya laporan.
import { describe, it } from 'vitest';
import { buildSearchIndex, photoMatches, sortPhotos, tokenize, type Filters } from '../src/lib/search';
import type { PhotoRec } from '../src/lib/types';

const KLASA = ['A1', 'A2', 'B1', 'B2', 'C1'];
const PROJ = ['HUT RI', 'Manasik', 'Field Trip', 'Ekstrakurikuler'];
const NAMA = ['Ahmad', 'Bunga', 'Citra', 'Dedi', 'Eka', 'Fajar', 'Gita', 'Hana'];

function mkPhotos(n: number): PhotoRec[] {
  const out: PhotoRec[] = [];
  for (let i = 0; i < n; i++) {
    out.push({
      id: `p${i}`,
      accountId: 'acc1',
      kind: 'photo',
      mime: 'image/jpeg',
      loc: 'opfs',
      state: 'ready',
      childName: `${NAMA[i % NAMA.length]} ${i % 97}`,
      extraNames: i % 5 === 0 ? [`${NAMA[(i + 1) % NAMA.length]} ${i % 89}`] : [],
      className: KLASA[i % KLASA.length],
      activityName: PROJ[i % PROJ.length],
      note: i % 7 === 0 ? 'catatan kegiatan lapangan hari ini' : '',
      deviceId: `dev${i % 12}`,
      deviceLabel: `Perangkat ${i % 12}`,
      filename: `IMG_2026${String(100 + (i % 999))}.jpg`,
      capturedAt: 1_700_000_000_000 + i * 60_000,
      savedAt: 1_700_000_000_000 + i * 60_000,
      attempts: 0,
      nextRetryAt: 0,
      size: 2_000_000,
      width: 1920,
      height: 1080,
    } as unknown as PhotoRec);
  }
  return out;
}

function bench(label: string, ms: number, n: number, iters: number) {
  const per = (ms / iters).toFixed(2);
  const perThousand = n ? ((ms / iters) / (n / 1000)).toFixed(3) : '-';
  console.log(`  ${label.padEnd(46)} n=${String(n).padStart(6)}  ${(ms / iters).toFixed(2).padStart(9)} ms/putaran  ${perThousand} ms/1000 foto`);
}

const F: Filters = { tokens: [], className: 'B1', project: '', device: '', from: null, to: null };
const FQ: Filters = { tokens: ['bunga'], className: '', project: '', device: '', from: null, to: null };

describe('R78 benchmark data galeri', () => {
  it('listPhotos-like sort + filter galeri', () => {
    for (const n of [1_000, 5_000, 10_000]) {
      const photos = mkPhotos(n);

      // 1) listPhotos: getAllFromIndex (disimulasikan sebagai salinan array) + sort capturedAt desc
      let t0 = performance.now();
      const ITERS = 30;
      for (let i = 0; i < ITERS; i++) {
        const all = photos.slice(); // biaya getAllFromIndex
        all.sort((a, b) => b.capturedAt - a.capturedAt);
      }
      bench('listPhotos (getAll + sort desc)', performance.now() - t0, n, ITERS);

      // 2) filter kelas (panggilan per render galeri)
      t0 = performance.now();
      for (let i = 0; i < ITERS; i++) {
        photos.filter((p) => photoMatches(p, F));
      }
      bench('photoMatches filter kelas', performance.now() - t0, n, ITERS);

      // 3) pencarian teks dengan toleransi salah ketik (edit distance)
      const tokens = tokenize('bunga');
      t0 = performance.now();
      const Q = 3; // pencarian lebih mahal — 3 putaran cukup
      for (let i = 0; i < Q; i++) {
        photos.filter((p) => photoMatches(p, { ...FQ, tokens }));
      }
      bench('photoMatches cari teks (edit distance)', performance.now() - t0, n, Q);

      // 3b) R78 jalur cepat: indeks dibangun SEKALI per daftar foto, lalu
      // tiap ketukan cukup includes + keanggotaan kata; fuzzy di-cache per token.
      t0 = performance.now();
      const index = buildSearchIndex(photos);
      const tIndex = performance.now() - t0;
      t0 = performance.now();
      for (let i = 0; i < Q; i++) {
        photos.filter((p) => photoMatches(p, { ...FQ, tokens }, undefined, index));
      }
      bench('photoMatches cari teks R78 (jalur cepat)', performance.now() - t0, n, Q);
      bench('build indeks R78 (sekali per daftar)', tIndex, n, 1);

      // 4) sortPhotos util aplikasi
      t0 = performance.now();
      for (let i = 0; i < ITERS; i++) {
        sortPhotos(photos.slice(), 'captured', 'desc');
      }
      bench('sortPhotos util', performance.now() - t0, n, ITERS);
    }
  }, 120_000);
});
