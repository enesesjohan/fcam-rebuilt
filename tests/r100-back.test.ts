// R100[3]: uji inti murni backstack — keputusan tutup-overlay vs navigasi layar.
import { describe, expect, it } from 'vitest';
import { bsPutus } from '../src/lib/backstack';

describe('R100 backstack — bsPutus (murni)', () => {
  it('tanpa overlay: popstate tidak menutup apa pun (navigasi layar biasa)', () => {
    expect(bsPutus(0, 0)).toEqual({ tutup: false, silentBaru: 0 });
  });
  it('dengan overlay terbuka: popstate menutup overlay teratas', () => {
    expect(bsPutus(1, 0)).toEqual({ tutup: true, silentBaru: 0 });
    expect(bsPutus(3, 0)).toEqual({ tutup: true, silentBaru: 0 });
  });
  it('konsumsi senyap (UI-close memanggil history.back): tidak menutup overlay lain', () => {
    expect(bsPutus(2, 1)).toEqual({ tutup: false, silentBaru: 0 });
    expect(bsPutus(1, 1)).toEqual({ tutup: false, silentBaru: 0 });
  });
  it('silent bertumpuk dikonsumsi satu per satu', () => {
    expect(bsPutus(2, 2)).toEqual({ tutup: false, silentBaru: 1 });
    expect(bsPutus(2, 1)).toEqual({ tutup: false, silentBaru: 0 });
  });
});
