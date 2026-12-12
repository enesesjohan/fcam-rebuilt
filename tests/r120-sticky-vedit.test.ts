// R120 — UJI KEPALA LENGKET TABEL/RINCIAN + LEMBAR PERANGKAT + EDITOR RINGKAS.
// (1) AKAR MASALAH STICKY (laporan pengguna 2026-12-10: "headernya terlalu
//     kebawah... harusnya sticky di bawah pill group" + "stickynya terlalu
//     ke bawah dan bentuknya tidak pill-like"): kotak batasan anak sticky
//     dimulai dari KOTAK KONTEN wadah gulirnya — dengan padding-top = padTop
//     di .tscroll/.dscroll, kepala TIDAK PERNAH bisa naik lebih tinggi dari
//     padTop dan menggantung ~padTop di bawahnya (persis screenshot: kepala
//     nyangkut di tengah daftar menutupi baris ke-3/4). Uji menegaskan pola
//     obat: padding-top DIGANTI SPACER DIV (pola VirtualGrid topPad).
// (2) Kepala tanggal Rincian jadi PIL (pola .vgpin kisi) — bukan bar penuh.
// (3) Lembar "Tampilkan media dari…": tombol X MERAH BULAT + genggam
//     seret-turun menutup (dy > 90 px = tutup).
// (4) Port OpenReel R120: saringan (filter presets) + rasio hasil (canvas
//     format) di editor HP — murni + struktur; teks menu diringkas.
import { describe, expect, it } from 'vitest';
import { readFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import {
  defaultVeditTimeline, validateVeditTimeline, VEDIT_FILTERS,
} from '../shared/vedit';
import { veFilterCss, veFrameFx } from '../src/lib/vedit-overlay';
import { veditOutDims } from '../src/lib/vedit-client';

const src = (rel: string) => readFileSync(fileURLToPath(new URL(rel, import.meta.url)), 'utf8');

describe('R120 — akar masalah sticky: spacer div menggantikan padding-top wadah gulir', () => {
  it('tabel: .tscroll TANPA padding-top + spacer div + thead tetap sticky', () => {
    const g = src('../src/screens/GalleryScreen.tsx');
    // wadah tak lagi menaruh padding-top (biar sticky tak terbatah oleh koten konten)
    expect(g).not.toContain("className=\"tscroll\" style={{ paddingTop: padTop");
    expect(g).not.toContain("className=\"dscroll\" style={{ paddingTop: padTop");
    // jarak atas kini anak biasa di alur — pola yang sudah terbukti di kisi
    expect(g).toContain('<div style={{ height: padTop }} aria-hidden="true" />');
    // kepala kolom tetap sticky mengikuti kartu pil (--thead-top)
    expect(g).toContain("'--thead-top': `${padTop}px`");
    expect(g).toContain('dayhead-row'); // kepala tanggal rincian tetap lengket
  });

  it('CSS: kepala tanggal rincian = PIL (kaca + sudut bundar), bukan bar penuh', () => {
    const css = src('../src/styles/app.css');
    expect(css).toContain('.dayhead-row { position: sticky;');
    expect(css).toContain('.dayhead-row .dayhead { padding: 6px 13px; border-radius: 999px;');
    expect(css).toContain('.dayhead-row .dayhead');
    // tak ada lagi bar penuh berkaca gelap dengan garis bawah melebar
    expect(css).not.toContain('.dayhead-row { position: sticky; z-index: 3; display: flex; align-items: flex-end; padding: 9px 12px 7px; background:');
  });
});

describe('R120 — lembar "Tampilkan media dari…": X merah bulat + seret-turun menutup', () => {
  it('tombol X MERAH BULAT ada di pojok kanan-atas lembar', () => {
    const g = src('../src/screens/GalleryScreen.tsx');
    expect(g).toContain('sheet-xbtn');
    expect(g).toContain('aria-label="Tutup lembar perangkat"');
    const css = src('../src/styles/app.css');
    expect(css).toContain('.sheet-xbtn { position: absolute; top: 10px; right: 10px;');
    expect(css).toContain('background: #e5484d;');
    expect(css).toContain('.sheet-xbtn'); // merah bulat: radius 50%
  });

  it('genggam seret-turun: hanya ke bawah; lepas > 90 px menutup, di bawahnya memantul', () => {
    const g = src('../src/screens/GalleryScreen.tsx');
    for (const m of ['scopeGripDown', 'scopeGripMove', 'scopeGripUp', 'scopeDy', 'sheet-grip', 'dy > 90) setScopeOpen(false)']) {
      expect(g, `penanda hilang: ${m}`).toContain(m);
    }
    expect(g).toContain('Math.max(0, e.clientY - g.y0)'); // seret ke ATAS tidak ikut (batal)
    const css = src('../src/styles/app.css');
    expect(css).toContain('.sheet-grip { display: flex; justify-content: center; padding: 4px 0 10px; touch-action: none;');
    expect(css).toContain('.sheet.dragging');
  });
});

describe('R120 — port OpenReel: saringan (filter presets) di mesin & kontrak', () => {
  it('timeline lama tanpa `filter` tetap sah — absen = Normal', () => {
    const tl = defaultVeditTimeline('src-1', 30, 'OCAMI');
    expect(validateVeditTimeline(tl, 30).ok).toBe(true);
    expect(tl.filter).toBeUndefined();
  });

  it('kunci sah diterima, kunci asing ditolak', () => {
    const tl = defaultVeditTimeline('src-1', 30, 'OCAMI');
    for (const f of VEDIT_FILTERS) {
      expect(validateVeditTimeline({ ...tl, filter: f.key }, 30).ok).toBe(true);
    }
    expect(VEDIT_FILTERS.map((f) => f.label)).toEqual(['B&W', 'Hangat', 'Dingin', 'Vintage']);
    expect(validateVeditTimeline({ ...tl, filter: 'blur9' }, 30).ok).toBe(false);
  });

  it('veFilterCss murni: tiap kunci → css kanvas; tak dikenal → kosong', () => {
    expect(veFilterCss('bw')).toContain('grayscale(1)');
    expect(veFilterCss('hangat')).toContain('sepia(');
    expect(veFilterCss('dingin')).toContain('brightness(');
    expect(veFilterCss('vintage')).toContain('sepia(.4)');
    expect(veFilterCss('normal')).toBe('');
    expect(veFilterCss(null)).toBe('');
    expect(veFilterCss(undefined)).toBe('');
  });

  it('veFrameFx menggabung saringan + penyesuai; keduanya kosong → tanpa biaya', () => {
    expect(veFrameFx({})).toBe('');
    expect(veFrameFx({ filter: 'bw' })).toBe(veFilterCss('bw'));
    expect(veFrameFx({ adjust: { bright: 0.2, contrast: 0, sat: 0 } })).toContain('brightness(1.200)');
    const both = veFrameFx({ filter: 'hangat', adjust: { bright: 0, contrast: 0.1, sat: 0 } });
    expect(both).toContain('sepia(');
    expect(both).toContain('contrast(1.100)');
  });

  it('drawVeditFrame memakai veFrameFx (saringan hanya pada bingkai video)', () => {
    const o = src('../src/lib/vedit-overlay.ts');
    expect(o).toContain('const fxCss = veditFilterSupported() ? veFrameFx(tl) : \'\';');
  });
});

describe('R120 — port OpenReel: rasio hasil (canvas format) di jalur render', () => {
  it('veditOutDims: tanpa rasio = perilaku lama persis (aspek sumber)', () => {
    expect(veditOutDims(1920, 1080, 720)).toEqual({ w: 720, h: 404 });
    expect(veditOutDims(1280, 720, null)).toEqual({ w: 1280, h: 720 });
  });

  it('veditOutDims: 1:1 kotak — sisi panjang mengikuti klem, rasio 1', () => {
    const d = veditOutDims(1920, 1080, 720, '1:1');
    expect(d).toEqual({ w: 720, h: 720 });
    expect(d.w % 2).toBe(0);
  });

  it('veditOutDims: 9:16 tegak — sisi panjang = tinggi, lebar = 9/16 × tinggi', () => {
    const d = veditOutDims(1920, 1080, 720, '9:16');
    expect(d).toEqual({ w: 404, h: 720 });
    expect(d.h % 2).toBe(0);
    expect(d.w % 2).toBe(0);
  });

  it('struktur: UI + dispatcher + mesin meneruskan outRatio', () => {
    expect(src('../src/components/VeditStudio.tsx')).toContain('outRatio: expRatio || undefined');
    expect(src('../src/lib/vedit-render.ts')).toContain('outRatio?: \'1:1\' | \'9:16\' | null');
    expect(src('../src/lib/vedit-client.ts')).toContain('ratio?: VeditOutRatio | null');
    expect(src('../src/lib/vedit-client.ts')).toContain('opts.outRatio');
  });
});

describe('R120 — editor diringkas: teks menu diminimalkan (jangkar lama utuh)', () => {
  it('tombol & petunjuk kini pendek; sub-teks lembar tambah hilang', () => {
    const c = src('../src/components/VeditStudio.tsx');
    for (const m of ['Awal di sini', 'Akhir di sini', 'Ke garis tunjuk', 'Saringan', 'Rasio hasil']) {
      expect(c, `penanda hilang: ${m}`).toContain(m);
    }
    expect(c).not.toContain('Jadikan awal di sini');
    expect(c).not.toContain(' judul/nama anak di atas video');
    expect(c).not.toContain('Timeline dikirim ke antrean; node sekolah');
  });

  it('jangkar uji lama (R111/R117) tetap utuh — tak ada regresi fitur', () => {
    const c = src('../src/components/VeditStudio.tsx');
    for (const m of ['ve-fstrip', 've-play', 've-add', 've-quick', 've-time', 've-tb-i', 've-tb-t',
      'Teks', 'Takarir', 'Musik latar', 'Blur privasi', 'Tanda air',
      'VEDIT_SPEEDS', 've-spd', 'Kecepatan', 'Volume suara asli', 'Penyesuai warna',
      'Latar teks', 'Tanpa latar', 'Pudarkan musik di awal & akhir', 'EXPORT_PRESETS',
      'veditOutSec', 'playbackRate', 'Hemat 480p', 'Tajam 1080p']) {
      expect(c, `jangkar lama hilang: ${m}`).toContain(m);
    }
  });
});

describe('R120 — versi naik (R123: paket 3.0.5 · APP 3.14 · SW tetap v37 — karaoke, SRT, proyek, zoom)', () => {
  it('semua sumber menyebut versi baru', () => {
    expect(src('../package.json')).toContain('"version": "3.0.5"');
    expect(src('../src/lib/settings.ts')).toContain("APP_VERSION = '3.14'");
    expect(src('../public/sw.js')).toContain("const VERSION = 'v37'");
  });
});
