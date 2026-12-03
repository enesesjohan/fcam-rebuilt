import { describe, expect, it } from 'vitest';
import {
  watchLabel, shouldFallbackP2p, shouldRetryP2p, formBody,
  pushShot, resolveShot, timeoutShot, childClassFor, RATE_MS,
} from '../src/lib/livewatch';

describe('watchLabel (teks pill status Ruang Kendali)', () => {
  it('menunggu HP masuk mode Remote', () => {
    expect(watchLabel({ state: 'idle', hpAlive: false })).toBe('MENUNGGU HP');
    expect(watchLabel({ state: 'waiting', hpAlive: false })).toBe('MENUNGGU HP');
  });
  it('video P2P mengalir', () => {
    expect(watchLabel({ state: 'p2p', hpAlive: true })).toBe('SIAR P2P');
  });
  it('mode fallback snapshot (CCTV)', () => {
    expect(watchLabel({ state: 'snapshot', hpAlive: true })).toBe('SIAR SNAPSHOT');
  });
  it('menyambung (offer terkirim, menunggu answer)', () => {
    expect(watchLabel({ state: 'connecting', hpAlive: true })).toBe('MENYAMBUNG');
  });
  it('HP terlihat tapi belum menawar → SIAP', () => {
    expect(watchLabel({ state: 'waiting', hpAlive: true })).toBe('SIAP');
  });
  it('P2P tetap ditampilkan walau HP sesaat tak terlihat (video masih hidup)', () => {
    expect(watchLabel({ state: 'p2p', hpAlive: false })).toBe('SIAR P2P');
  });
});

describe('shouldFallbackP2p (menyerah ke snapshot bila offer macet)', () => {
  const T0 = 1_000_000;
  it('connecting macet > 8 dtk → fallback', () => {
    expect(shouldFallbackP2p('connecting', T0, T0 + 8001)).toBe(true);
  });
  it('tepat 8 dtk → belum (batas eksklusif)', () => {
    expect(shouldFallbackP2p('connecting', T0, T0 + 8000)).toBe(false);
  });
  it('belum ada offer / state lain → tidak', () => {
    expect(shouldFallbackP2p('connecting', 0, T0)).toBe(false);
    expect(shouldFallbackP2p('p2p', T0, T0 + 9999)).toBe(false);
    expect(shouldFallbackP2p('snapshot', T0, T0 + 9999)).toBe(false);
    expect(shouldFallbackP2p('waiting', T0, T0 + 9999)).toBe(false);
  });
});

describe('shouldRetryP2p (coba P2P lagi dari mode snapshot)', () => {
  const T0 = 1_000_000;
  it('snapshot + HP hidup + lewat 30 dtk → coba lagi', () => {
    expect(shouldRetryP2p('snapshot', true, T0, T0 + 30_001)).toBe(true);
  });
  it('tepat 30 dtk → belum (batas eksklusif)', () => {
    expect(shouldRetryP2p('snapshot', true, T0, T0 + 30_000)).toBe(false);
  });
  it('HP tak terlihat / state lain → tidak', () => {
    expect(shouldRetryP2p('snapshot', false, T0, T0 + 60_000)).toBe(false);
    expect(shouldRetryP2p('p2p', true, T0, T0 + 60_000)).toBe(false);
    expect(shouldRetryP2p('connecting', true, T0, T0 + 60_000)).toBe(false);
  });
});

describe('formBody (isi perintah jepret dari Ruang Kendali)', () => {
  it('trim + kosong → null (jalur lama di HP tak tersentuh)', () => {
    expect(formBody('  ', '', '   ')).toEqual({ childName: null, childClass: null, activity: null });
  });
  it('nilai wajar dipertahankan', () => {
    expect(formBody(' Aisyah ', 'A1', ' Bermain balon ')).toEqual({ childName: 'Aisyah', childClass: 'A1', activity: 'Bermain balon' });
  });
  it('dipotong sesuai batas worker (120/60/160)', () => {
    expect(formBody('x'.repeat(200), 'y'.repeat(100), 'z'.repeat(300))).toEqual({
      childName: 'x'.repeat(120), childClass: 'y'.repeat(60), activity: 'z'.repeat(160),
    });
  });
});

describe('pushShot / resolveShot / timeoutShot (strip pratinjau)', () => {
  const base = [
    { id: 'a', at: 1, data: 'data:image/jpeg;base64,AAA', status: 'done' as const },
    { id: 'b', at: 2, data: '', status: 'wait' as const },
  ];
  it('pushShot: entri baru di depan', () => {
    const next = pushShot(base, 'c', 3);
    expect(next[0]).toEqual({ id: 'c', at: 3, data: '', status: 'wait' });
    expect(next).toHaveLength(3);
  });
  it('pushShot: id sama tidak dobel (diperbarui di depan)', () => {
    const next = pushShot(base, 'b', 9);
    expect(next).toHaveLength(2);
    expect(next[0].id).toBe('b');
    expect(next[0].at).toBe(9);
  });
  it('pushShot: maks cap entri (terakhir terdorong keluar)', () => {
    let list: typeof base = [];
    for (let i = 0; i < 20; i += 1) list = pushShot(list, `id${i}`, i, 12);
    expect(list).toHaveLength(12);
    expect(list[0].id).toBe('id19');
    expect(list[11].id).toBe('id8');
  });
  it('resolveShot: pratinjau datang → selesai', () => {
    const next = resolveShot(base, 'b', 'data:image/jpeg;base64,BBB');
    expect(next[1]).toEqual({ id: 'b', at: 2, data: 'data:image/jpeg;base64,BBB', status: 'done' });
    expect(next[0].status).toBe('done'); // entri lain tak tersentuh
  });
  it('resolveShot: data kosong / id asing → tak berubah', () => {
    expect(resolveShot(base, 'b', '')).toBe(base);
    expect(resolveShot(base, 'zzz', 'data:image/jpeg;base64,C')).toBe(base);
  });
  it('timeoutShot: masih menunggu → tandai kosong; selesai tak tersentuh', () => {
    const next = timeoutShot(base, 'b');
    expect(next[1].status).toBe('none');
    expect(next[0].status).toBe('done');
    const again = timeoutShot(next, 'a');
    expect(again[0].status).toBe('done');
  });
});

describe('childClassFor (autofill kelas dari daftar anak)', () => {
  const kids = [
    { name: 'Aisyah', className: 'A1' },
    { name: 'Budi Santoso', className: 'B2' },
  ];
  it('cocok persis (huruf besar/kecil diabaikan)', () => {
    expect(childClassFor(kids, 'Aisyah')).toBe('A1');
    expect(childClassFor(kids, 'budi santoso')).toBe('B2');
    expect(childClassFor(kids, '  Aisyah  ')).toBe('A1');
  });
  it('tak ketemu / kosong → string kosong', () => {
    expect(childClassFor(kids, 'Cici')).toBe('');
    expect(childClassFor(kids, '')).toBe('');
    expect(childClassFor([], 'Aisyah')).toBe('');
  });
});

describe('konstanta protokol (kecocokan dgn R53/R54)', () => {
  it('RATE_MS 1200 = hint laju snapshot e2e R53 (T9)', () => {
    expect(RATE_MS).toBe(1200);
  });
});
