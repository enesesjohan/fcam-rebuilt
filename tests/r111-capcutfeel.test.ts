// R116 — PULIHAN: uji R110/R111 final; hanya asersi versi diperbarui ke
// paket 2.99.0 / SW v37 / APP 3.08 (R117: port OpenReel ke editor HP).
// R111: UJI CENGKERAMAN CAPCUT PASS 2 (masukan staf: "masih kurang feel
// CapCut-nya — ayo disempurnakan"). Yang diuji:
// 1) Geometri cubit-zoom MURNI (shared/vedit.ts — tanpa DOM): veClampPxps
//    menglem skala linimasa ke [24, 240] px/dtk dan menelan masukan liar.
// 2) Struktur tampilan: FILMSTRIP bingkai di klip video (decoder kedua),
//    tombol putar bulat + tombol tambah (+) di kolom kiri linimasa, lembar
//    Tambah apa?, chip waktu di pratinjau, tombol alat bulat, pendengar
//    sentuh non-pasif untuk cubit-zoom, jangkar titik cubit.
// 3) Mesin & kontrak fase 1/2 TETAP terpakai dan tak tersentuh
//    (drawVeditFrame, renderVeditOnDevice, enqueueVeditRender, galeri).
// 4) Regresi kontrak: helper baru tak mengubah validasi timeline v1.
import { describe, expect, it } from 'vitest';
import { readFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import {
  VEDIT_TL_MAX_PXPS, VEDIT_TL_MIN_PXPS,
  defaultVeditTimeline, validateVeditTimeline, veClampPxps,
} from '../shared/vedit';

const src = (rel: string) => readFileSync(fileURLToPath(new URL(rel, import.meta.url)), 'utf8');

describe('R111 — klem skala cubit-zoom (murni, tanpa DOM)', () => {
  it('veClampPxps: dalam rentang lolos; di luar diklem ke [MIN, MAKS]', () => {
    expect(veClampPxps(60)).toBe(60);                       // bebas — dalam rentang
    expect(veClampPxps(200)).toBe(200);
    expect(veClampPxps(1)).toBe(VEDIT_TL_MIN_PXPS);         // terlalu kecil → MIN
    expect(veClampPxps(100_000)).toBe(VEDIT_TL_MAX_PXPS);   // terlalu besar → MAKS
  });

  it('veClampPxps: masukan liar (NaN / negatif / 0 / persis batas) tak pernah melempar', () => {
    expect(veClampPxps(Number.NaN)).toBe(VEDIT_TL_MIN_PXPS);
    expect(veClampPxps(-5)).toBe(VEDIT_TL_MIN_PXPS);
    expect(veClampPxps(0)).toBe(VEDIT_TL_MIN_PXPS);
    expect(veClampPxps(VEDIT_TL_MIN_PXPS)).toBe(VEDIT_TL_MIN_PXPS);
    expect(veClampPxps(VEDIT_TL_MAX_PXPS)).toBe(VEDIT_TL_MAX_PXPS);
  });

  it('rentang cubit masuk akal: MAKS >= MIN, dan klip 0,3 dtk masih tergenggam (>= 72 px)', () => {
    expect(VEDIT_TL_MAX_PXPS).toBeGreaterThanOrEqual(VEDIT_TL_MIN_PXPS);
    expect(VEDIT_TL_MAX_PXPS).toBeLessThanOrEqual(600);
    expect(0.3 * VEDIT_TL_MAX_PXPS).toBeGreaterThanOrEqual(72); // klip terpendek tetap terlihat
  });
});

describe('R111 — struktur Studio pass 2 (berkas)', () => {
  it('FILMSTRIP ala CapCut di klip video: decoder kedua + strip terjangkar waktu sumber', () => {
    const c = src('../src/components/VeditStudio.tsx');
    expect(c).toContain('ve-fstrip');
    expect(c).toContain("createElement('video')");  // decoder KEDUA — pratinjau tak terganggu
    expect(c).toContain('toDataURL');                // potret bingkai kecil
    expect(c).toContain('-tl.trim.from * pxps');    // strip digeser mengikuti potongan (jangkar waktu)
  });

  it('tombol putar bulat + tombol tambah (+) DI LINIMASA ala CapCut', () => {
    const c = src('../src/components/VeditStudio.tsx');
    expect(c).toContain('ve-play');
    expect(c).toContain('togglePlay');   // tetap satu jalur putar/jeda (Spasi tak berubah)
    expect(c).toContain('ve-add');
    expect(c).toContain('ve-quick');    // lembar "Tambah apa?"
    for (const menu of ['Teks', 'Takarir', 'Musik latar', 'Blur privasi', 'Tanda air']) {
      expect(c, `menu tambah hilang: ${menu}`).toContain(menu);
    }
  });

  it('cubit-zoom linimasa: pendengar sentuh NON-PASIF + jangkar titik cubit', () => {
    const c = src('../src/components/VeditStudio.tsx');
    expect(c).toContain('touchmove');
    expect(c).toContain('passive: false');      // preventDefault cubitan diperbolehkan
    expect(c).toContain('pxpsU');                // skala cubitan staf
    expect(c).toContain('veClampPxps');          // diklem ke rentang aman
    expect(c).toContain('el.scrollLeft = ');     // jangkar: titik cubit tetap di waktu yang sama
  });

  it('dua jari di penggaris = cubit-zoom, BUKAN sapuan ganda', () => {
    const c = src('../src/components/VeditStudio.tsx');
    expect(c).toContain('tlPtrs');
    expect(c).toContain('size > 1');             // jari kedua membatalkan sapuan penggaris
  });

  it('chip waktu di pratinjau + tombol alat BULAT ikon+label', () => {
    const c = src('../src/components/VeditStudio.tsx');
    expect(c).toContain('ve-time');
    expect(c).toContain('ve-tb-i');
    expect(c).toContain('ve-tb-t');
  });

  it('gaya baru ada di app.css (filmstrip, putar, tambah, lembar tambah, chip waktu)', () => {
    const css = src('../src/styles/app.css');
    for (const m of ['.ve-fstrip', '.ve-play', '.ve-add', '.ve-quick-grid', '.ve-time', '.ve-tb-i']) {
      expect(css, `gaya hilang: ${m}`).toContain(m);
    }
  });

  it('mesin fase 1 & jalur fase 2 tetap terpakai (tak tersentuh)', () => {
    const c = src('../src/components/VeditStudio.tsx');
    expect(c).toContain('drawVeditFrame');
    expect(c).toContain("from '../lib/vedit-overlay'");
    expect(c).toContain("from '../lib/vedit-render'");
    expect(c).toContain('renderVeditOnDevice');
    expect(c).toContain('enqueueVeditRender');
    expect(c).toContain('api.veditNodes');
    expect(c).toContain('validateVeditTimeline');
  });

  it('galeri tetap membuka Studio (jalur masuk tak berubah)', () => {
    expect(src('../src/screens/GalleryScreen.tsx')).toContain('<VeditStudio');
  });

  it('regresi kontrak: helper baru tak mengubah timeline v1', () => {
    const tl = defaultVeditTimeline('src-1', 25, 'OCAMI');
    expect(validateVeditTimeline(tl, 25).ok).toBe(true);
    // skala hanyalah urusan tampilan — timeline tak punya field skala
    expect('pxps' in tl).toBe(false);
    expect('scale' in tl).toBe(false);
  });

  it('versi naik: package.json 3.0.5, SW v37, APP_VERSION 3.14 (R123: karaoke, SRT, proyek, zoom)', () => {
    expect(src('../package.json')).toContain('"version": "3.0.5"');
    expect(src('../public/sw.js')).toContain("const VERSION = 'v37'");
    expect(src('../src/lib/settings.ts')).toContain("APP_VERSION = '3.14'");
  });
});
