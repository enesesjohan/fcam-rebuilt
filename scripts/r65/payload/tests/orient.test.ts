import { describe, expect, it } from 'vitest';
import { GALLERY_LOCK_QUERY, galleryLockActive } from '../src/lib/orient';

// R65: kunci orientasi galeri — keputusan PURE (dua masukan) dipisah dari
// komponen persis seperti dualpane.test.ts (R60), supaya nalar "siapa yang
// terkunci" terkunci sendiri di dalam uji, bukan di kepala reviewer.
describe('galleryLockActive (terkunci = sentuh + mendatar; PC bebas)', () => {
  it('HP/tablet diputar mendatar = TERKUNCI (sasaran R65)', () => {
    expect(galleryLockActive(true, true)).toBe(true);
  });
  it('HP/tablet tegak (portrait) = galeri normal, tak ada kartu', () => {
    expect(galleryLockActive(false, true)).toBe(false);
  });
  it('PC/laptop layar lebar (mouse) = TIDAK ikut terkunci', () => {
    expect(galleryLockActive(true, false)).toBe(false);
  });
  it('PC/laptop tegak = tidak terkunci', () => {
    expect(galleryLockActive(false, false)).toBe(false);
  });
  it('kunci butuh KEDUA syarat — satu saja tidak pernah cukup', () => {
    expect(galleryLockActive(true, false) || galleryLockActive(false, true)).toBe(false);
  });
});

describe('GALLERY_LOCK_QUERY (satu sumber kebenaran)', () => {
  it('memuat syarat landscape DAN pointer kasar (perangkat sentuh)', () => {
    expect(GALLERY_LOCK_QUERY).toContain('(orientation: landscape)');
    expect(GALLERY_LOCK_QUERY).toContain('(pointer: coarse)');
  });
  it('syarat digabung "and" — bukan daftar media-type yang berarti ATAU', () => {
    expect(GALLERY_LOCK_QUERY).toContain(' and ');
    expect(GALLERY_LOCK_QUERY).not.toContain(',');
  });
  it('bukan sekadar (orientation: landscape) — itu akan mengunci PC juga', () => {
    expect(GALLERY_LOCK_QUERY === '(orientation: landscape)').toBe(false);
  });
});
