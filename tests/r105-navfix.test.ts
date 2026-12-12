import { describe, expect, it } from 'vitest';
import { CLOSE_GRACE_MS, inGrace } from '../src/lib/closeguard';
import { getNavHidden, setNavHidden, subscribeNavHidden } from '../src/lib/navhide';

// R105 — perbaikan tiga keluhan staf (2026-12-02):
//  (1) pil menutupi kartu Detail -> pil disembunyikan saat Detail terbuka (navhide)
//  (2) baris terakhir daftar Project tertutup pil -> padding kembali (kelas .scroll.nopad)
//  (3) titik tiga Quick Look & menu konteks "kedip" -> masa rahia penutup (closeguard)

describe('R105: closeguard — masa rahia penutup otomatis (anti kedip)', () => {
  it('durasi masuk akal: ≥300 ms (menelan klik hantu iOS ≤300 ms) dan ≤700 ms (pengguna tak menunggu lama)', () => {
    expect(CLOSE_GRACE_MS).toBeGreaterThanOrEqual(300);
    expect(CLOSE_GRACE_MS).toBeLessThanOrEqual(700);
  });
  it('inGrace: benar saat barusan terbuka; salah setelah batas', () => {
    const t0 = 1_000_000;
    expect(inGrace(t0, t0)).toBe(true); // tepat saat terbuka
    expect(inGrace(t0, t0 + 50)).toBe(true);
    expect(inGrace(t0, t0 + CLOSE_GRACE_MS - 1)).toBe(true);
    expect(inGrace(t0, t0 + CLOSE_GRACE_MS)).toBe(false); // tepat di batas = sudah lewat
    expect(inGrace(t0, t0 + 60_000)).toBe(false);
  });
  it('inGrace memakai Date.now() bila now tak diberi (jendela nyata)', () => {
    const baru = Date.now();
    expect(inGrace(baru)).toBe(true); // kartu yang baru dibuka SELALU dalam masa rahia
  });
});

describe('R105: navhide — pil navigasi disembunyikan selama kartu Detail terbuka', () => {
  it('keadaan awal: pil tampil (tidak tersembunyi)', () => {
    setNavHidden(false); // pastikan keadaan bersih dari uji lain
    expect(getNavHidden()).toBe(false);
  });
  it('setNavHidden(true) memberi tahu pelanggan tepat satu kali; nilai sama tak memicu ulang', () => {
    let calls = 0;
    const un = subscribeNavHidden(() => { calls++; });
    setNavHidden(true);
    expect(getNavHidden()).toBe(true);
    expect(calls).toBe(1);
    setNavHidden(true); // nilai sama → tanpa pemberitahuan (tak guncang render)
    expect(calls).toBe(1);
    setNavHidden(false);
    expect(getNavHidden()).toBe(false);
    expect(calls).toBe(2);
    un();
    setNavHidden(true); // setelah berhenti langganan → tak dipanggil lagi
    setNavHidden(false);
    expect(calls).toBe(2);
    expect(getNavHidden()).toBe(false);
  });
  it('pola mount/unmount Detail: true saat buka, false saat tutup (berlipat pun aman)', () => {
    setNavHidden(true);
    setNavHidden(true); // Detail StrictMode dobel-mount
    expect(getNavHidden()).toBe(true);
    setNavHidden(false);
    setNavHidden(false); // dobel-unmount
    expect(getNavHidden()).toBe(false);
  });
});
