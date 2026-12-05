// R108: DUA PERMINTAAN STAF 2026-12-02 — pemeriksaan sumber + urutan-z.
//  (1) KARTU PIL KEPALA GALERI SEND-TO-BACK SAAT KARTU DETAIL TERBUKA —
//      keluhan staf: "card bagian atas... nutupin tombol close" saat membuka
//      konten apa pun di galeri. Akar: .ghead (kartu pil kepala, z 60) DI ATAS
//      .modal (kartu Detail, z 50) → kaca pil menutupi tombol tutup di kepala
//      kartu Detail. Fix: z-index .ghead turun 60 → 45 (DI BAWAH semua .modal
//      z 50); tetap DI ATAS isi galeri, pil navigasi (z 10) & bilah pilih
//      (z 11); Quick Look (kain .ql-scrim z 70, kartu .qlk z 80), keyboard
//      (z 90) & menu konteks (z 9999) tetap DI ATAS kartu pil.
//  (2) TOMBOL TUTUP KARTU DETAIL pindah ke KANAN tombol panah (Berikutnya)
//      — dulu di kiri panah, kerap salah ketuk — dan dibuat MERAH
//      (.dnav.dclose #e5484d) "ngasih tahu kalau itu tombol close".
//  Versi naik: APP 3.01, paket 2.92.0, service worker v32.
import { describe, expect, it } from 'vitest';
import { readFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { APP_VERSION } from '../src/lib/settings';

const src = (rel: string) => readFileSync(fileURLToPath(new URL(rel, import.meta.url)), 'utf8');
const css = src('../src/styles/app.css');
const tokens = src('../src/styles/tokens.css');
const gal = src('../src/screens/GalleryScreen.tsx');

/** angka z-index dari baris aturan CSS (var(--z-*) diselesaikan dari tokens.css) */
const zRule = (sel: string): number => {
  const line = css.split('\n').find((l) => l.startsWith(`${sel} {`)) ?? '';
  const raw = ((line.match(/z-index:\s*([^;]+);/) ?? [])[1] ?? '').trim();
  if (raw.startsWith('var(')) {
    const name = raw.slice(4, -1); // var(--z-modal) -> --z-modal
    const t = tokens.match(new RegExp(`${name.replace(/[-]/g, '\\-')}:\\s*(\\d+)`));
    return t ? Number(t[1]) : NaN;
  }
  return Number(raw);
};

describe('R108 — urutan-z: kartu Detail DI DEPAN kartu pil kepala galeri', () => {
  it('.ghead (pil kepala) DI BAWAH .modal (kartu Detail) — pil send-to-back saat Detail terbuka', () => {
    expect(zRule('.ghead')).toBeLessThan(zRule('.modal'));
  });
  it('pil kepala tetap DI ATAS pil navigasi & isi galeri (tidak mundur terlalu jauh)', () => {
    expect(zRule('.ghead')).toBeGreaterThan(zRule('.bnav'));
    expect(zRule('.ghead')).toBe(45); // angka pasti — penurunan 60 -> 45, di bawah modal z 50
  });
  it('Quick Look & kainnya tetap DI ATAS pil kepala (fokus R107 tak terganggu)', () => {
    expect(zRule('.ql-scrim')).toBeGreaterThan(zRule('.ghead'));
    expect(zRule('.qlk')).toBeGreaterThan(zRule('.ghead'));
  });
  it('baris .ghead memakai z-index 45 (nilai 60 yang lama benar-benar diganti)', () => {
    expect(css).toContain('.ghead { position: absolute; top: 0; left: 0; right: 0; z-index: 45; padding: 8px 8px 0; pointer-events: none; }');
    expect(css).not.toContain('z-index: 60; padding: 8px 8px 0');
  });
});

describe('R108 — tombol tutup kartu Detail: KANAN panah + MERAH', () => {
  const d0 = gal.indexOf('<div className="dhead">');
  const dhead = gal.slice(d0, gal.indexOf('</div>', d0));
  it('urutan tombol di kepala kartu: (i) info → panah Berikutnya → ✕ tutup PALING KANAN', () => {
    const iInfo = dhead.indexOf('aria-label="Info detail item"');
    const iNext = dhead.indexOf('aria-label="Item berikutnya"');
    const iClose = dhead.indexOf('aria-label="Tutup tampilan"');
    expect(iInfo).toBeGreaterThan(-1);
    expect(iNext).toBeGreaterThan(-1);
    expect(iClose).toBeGreaterThan(-1);
    expect(iInfo).toBeLessThan(iNext); // info tetap di kiri panah
    expect(iNext).toBeLessThan(iClose); // tutup DI KANAN panah (dulu di kiri)
  });
  it('tombol tutup MERAH — latar/batas #e5484d; ditekan tetap merah gelap', () => {
    const line = css.split('\n').find((l) => l.startsWith('.dnav.dclose')) ?? '';
    expect(line).toContain('#e5484d');
    const active = css.split('\n').find((l) => l.startsWith('.dnav.dclose:active')) ?? '';
    expect(active).toContain('#c93a3f');
  });
  it('merah khusus tombol tutup — tombol panah biasa tak berubah', () => {
    const nav = css.split('\n').find((l) => l.startsWith('.dnav {')) ?? '';
    expect(nav).not.toContain('#e5484d');
  });
});

describe('R108 — versi naik', () => {
  it('APP 3.05, paket 2.96.0, service worker v37 (R115: perbaikan buka Editor — SW tak lagi membalas respons ter-redirect ke navigasi)', () => {
    expect(APP_VERSION).toBe('3.05');
    expect(JSON.parse(src('../package.json')).version).toBe('2.96.0');
    expect(src('../public/sw.js')).toContain("const VERSION = 'v37';");
  });
});
