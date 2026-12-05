import { describe, expect, it } from 'vitest';
import { TOUCH_LANDSCAPE_QUERY, touchLandscapeActive, landBlockActive } from '../src/lib/orient';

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

// R71 (OPSI B): kunci lanskap R67 kini tahu lebar — GALERI dibebaskan bila
// layar layak dual pane (>=800px dari useDualPane). Tiga masukan murni.
describe('landBlockActive (R71: galeri lanskap lebar dibebaskan, sisanya R67)', () => {
  it('HP besar lanskap di GALERI (lebar >=800px) = galeri tetap hidup (sasaran R71)', () => {
    expect(landBlockActive('gallery', true, true)).toBe(false);
  });
  it('HP kecil lanskap di GALERI (lebar <800px) = tetap kartu putar-tegak (R67 tak berubah)', () => {
    expect(landBlockActive('gallery', true, false)).toBe(true);
  });
  it('layar lain TETAP dikunci walau lebar (R67 berlaku penuh — tak ada tampilan baru)', () => {
    for (const s of ['lists', 'settings', 'review', 'kendali'] as const) {
      expect(landBlockActive(s, true, true)).toBe(true);
      expect(landBlockActive(s, true, false)).toBe(true);
    }
  });
  it('kamera tak pernah dikunci (inti R67)', () => {
    expect(landBlockActive('camera', true, true)).toBe(false);
    expect(landBlockActive('camera', true, false)).toBe(false);
  });
  it('tegak / PC pointer-fine (landscape=false) = tak ada kunci sama sekali', () => {
    expect(landBlockActive('gallery', false, true)).toBe(false);
    expect(landBlockActive('lists', false, false)).toBe(false);
    expect(landBlockActive('settings', false, true)).toBe(false);
  });
  it('galeri dibebaskan butuh KEDUA syarat: mendatar DAN lebar', () => {
    expect(landBlockActive('gallery', false, true)).toBe(false); // tegak: bukan kartu, memang galeri biasa
    expect(landBlockActive('gallery', true, false)).toBe(true);  // sempit: kartu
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
