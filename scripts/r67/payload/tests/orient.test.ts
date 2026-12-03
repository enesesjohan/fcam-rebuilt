import { describe, expect, it } from 'vitest';
import { TOUCH_LANDSCAPE_QUERY, touchLandscapeActive } from '../src/lib/orient';

// R67: mode lanskap ringkas — keputusan PURE (dua masukan) dipisah dari
// komponen persis seperti dualpane.test.ts (R60), supaya nalar "siapa yang
// masuk mode ringkas" terkunci sendiri di dalam uji, bukan di kepala reviewer.
describe('touchLandscapeActive (mode ringkas = sentuh + mendatar; PC bebas)', () => {
  it('HP/tablet diputar mendatar = mode ringkas AKTIF (sasaran R67)', () => {
    expect(touchLandscapeActive(true, true)).toBe(true);
  });
  it('HP/tablet tegak (portrait) = aplikasi normal, tak ada mode ringkas', () => {
    expect(touchLandscapeActive(false, true)).toBe(false);
  });
  it('PC/laptop layar lebar (mouse) = TIDAK ikut mode ringkas', () => {
    expect(touchLandscapeActive(true, false)).toBe(false);
  });
  it('PC/laptop tegak = tidak terpengaruh', () => {
    expect(touchLandscapeActive(false, false)).toBe(false);
  });
  it('mode ringkas butuh KEDUA syarat — satu saja tidak pernah cukup', () => {
    expect(touchLandscapeActive(true, false) || touchLandscapeActive(false, true)).toBe(false);
  });
});

describe('TOUCH_LANDSCAPE_QUERY (satu sumber kebenaran)', () => {
  it('memuat syarat landscape DAN pointer kasar (perangkat sentuh)', () => {
    expect(TOUCH_LANDSCAPE_QUERY).toContain('(orientation: landscape)');
    expect(TOUCH_LANDSCAPE_QUERY).toContain('(pointer: coarse)');
  });
  it('syarat digabung "and" — bukan daftar media-type yang berarti ATAU', () => {
    expect(TOUCH_LANDSCAPE_QUERY).toContain(' and ');
    expect(TOUCH_LANDSCAPE_QUERY).not.toContain(',');
  });
  it('bukan sekadar (orientation: landscape) — itu akan menyeret PC juga', () => {
    expect(TOUCH_LANDSCAPE_QUERY === '(orientation: landscape)').toBe(false);
  });
});
