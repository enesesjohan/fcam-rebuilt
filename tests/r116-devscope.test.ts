// R116: UJI TAMPILAN PERANGKAT — default galeri = media PERANGKAT INI
// (permintaan staf 2026-12-09: dulu default-nya semua perangkat workspace).
// Murni (tanpa React/DOM) supaya cepat & jelas:
//   1) sanitizeScope / sanitizePins: nilai luar (localStorage rusak/legacy)
//      dibersihkan — scope default 'this', pin unik & maks 5;
//   2) scopeFilter: 'this' hanya perangkat ini; 'pinned' = ini + pin;
//      'all' = semua (perilaku lama); delete_pending ikut tersaring device
//      (penyaring status ada di lapis lain);
//   3) togglePin: perangkat sendiri tak bisa dipin; maks 5; lepas pin jalan;
//   4) countByDevice: hitung media aktif per perangkat;
//   5) persistensi: saveScope/savePins/loadScope/loadPins lewat localStorage
//      tiruan (pola uji R98 kbd);
//   6) kabelan galeri: pool memakai scopeFilter, chip scope + lembar pin ada.
import { describe, expect, it, vi } from 'vitest';
import { readFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import {
  countByDevice, DEV_SCOPE_LABEL, loadPins, loadScope, MAX_PINS,
  sanitizePins, sanitizeScope, savePins, saveScope, scopeFilter, togglePin,
} from '../src/lib/devscope';

const root = fileURLToPath(new URL('..', import.meta.url));
const read = (p: string) => readFileSync(root + p, 'utf8');

const M = (id: string, extra: Record<string, unknown> = {}) => ({ deviceId: id, ...extra });

describe('R116 — sanitasi nilai tersimpan', () => {
  it('sanitizeScope: nilai sah lolos; apa pun selain itu jatuh ke DEFAULT this', () => {
    expect(sanitizeScope('this')).toBe('this');
    expect(sanitizeScope('pinned')).toBe('pinned');
    expect(sanitizeScope('all')).toBe('all');
    expect(sanitizeScope('semua')).toBe('this');
    expect(sanitizeScope(null)).toBe('this');
    expect(sanitizeScope(undefined)).toBe('this');
    expect(sanitizeScope(7)).toBe('this');
  });
  it('sanitizePins: unik, hanya string sah, maks 5 — sisanya dibuang', () => {
    expect(sanitizePins(['a', 'b', 'a', 'c', 'b', 'd', 'e', 'f'])).toEqual(['a', 'b', 'c', 'd', 'e']);
    expect(sanitizePins(null)).toEqual([]);
    expect(sanitizePins('bukan array')).toEqual([]);
    expect(sanitizePins(['', 'x', 3])).toEqual(['x']);
    expect(sanitizePins([])).toEqual([]);
  });
});

describe('R116 — scopeFilter (default galeri = perangkat ini)', () => {
  const media = [
    M('hp-aku'), M('hp-aku'), M('iphone-bu'), M('pc-tu'), M('pc-tu'), M('pc-tu'),
    M('hp-aku', { state: 'delete_pending' }), // masih milik hp-aku (dilayani lapis status)
  ];
  it("scope 'this': hanya media perangkat INI (termasuk yang menghapus-pending — penyaring status di lapis lain)", () => {
    const r = scopeFilter(media, 'this', 'hp-aku', []);
    expect(r).toHaveLength(3);
    expect(r.every((x) => x.deviceId === 'hp-aku')).toBe(true);
  });
  it("scope 'pinned': perangkat ini + perangkat terpasang (pin)", () => {
    const r = scopeFilter(media, 'pinned', 'hp-aku', ['pc-tu']);
    expect(r).toHaveLength(6);
    expect(r.some((x) => x.deviceId === 'iphone-bu')).toBe(false);
  });
  it("scope 'all': semua perangkat workspace (perilaku lama)", () => {
    expect(scopeFilter(media, 'all', 'hp-aku', []).length).toBe(media.length);
  });
  it('pin yang sama dengan perangkat ini tak mengubah hasil', () => {
    const r = scopeFilter(media, 'pinned', 'hp-aku', ['hp-aku', 'pc-tu', 'iphone-bu', 'a', 'b', 'c', 'd']);
    // pin di atas maks (7) — togglePin takkan pernah menulis sebanyak itu,
    // tapi scopeFilter tetap kooperatif (ini himpunan, bukan error)
    expect(r).toHaveLength(7);
  });
  it('daftar kosong aman untuk semua scope', () => {
    expect(scopeFilter([], 'this', 'x', [])).toEqual([]);
    expect(scopeFilter([], 'pinned', 'x', ['a'])).toEqual([]);
    expect(scopeFilter([], 'all', 'x', [])).toEqual([]);
  });
});

describe('R116 — togglePin (pasang/lepas, maks 5, perangkat sendiri bebas-pesan)', () => {
  it('memasang & melepas perangkat lain', () => {
    const a = togglePin([], 'pc-tu', 'hp-aku');
    expect(a).toEqual(['pc-tu']);
    expect(togglePin(a, 'pc-tu', 'hp-aku')).toEqual([]);
  });
  it('perangkat ini tidak bisa dipin (selalu ikut otomatis)', () => {
    expect(togglePin([], 'hp-aku', 'hp-aku')).toEqual([]);
    expect(togglePin(['pc-tu'], 'hp-aku', 'hp-aku')).toEqual(['pc-tu']);
  });
  it('maksimum 5 perangkat lain — pin ke-6 ditolak diam-diam', () => {
    let pins: string[] = [];
    for (const d of ['a', 'b', 'c', 'd', 'e', 'f']) pins = togglePin(pins, d, 'hp-aku');
    expect(pins).toEqual(['a', 'b', 'c', 'd', 'e']);
    expect(MAX_PINS).toBe(5);
  });
  it('id kosong ditolak diam-diam', () => {
    expect(togglePin([], '', 'hp-aku')).toEqual([]);
  });
});

describe('R116 — countByDevice (hitung media aktif per perangkat)', () => {
  it('menghitung per perangkat; delete_pending tidak ikut', () => {
    const m = countByDevice([
      M('a'), M('a'), M('a', { state: 'delete_pending' }), M('b'), M('c', { state: 'delete_pending' }),
    ]);
    expect(m.get('a')).toBe(2);
    expect(m.get('b')).toBe(1);
    expect(m.has('c')).toBe(false);
  });
  it('label scope terdaftar lengkap (dipakai UI)', () => {
    expect(DEV_SCOPE_LABEL.this).toContain('Perangkat');
    expect(DEV_SCOPE_LABEL.pinned).toContain('dipasang');
    expect(DEV_SCOPE_LABEL.all).toContain('Semua');
  });
});

describe('R116 — persistensi per perangkat (localStorage)', () => {
  it('scope & pin tersimpan lalu terbaca kembali; nilai rusak kembali ke default', () => {
    const store: Record<string, string> = {};
    const fake = {
      getItem: (k: string) => (k in store ? store[k] : null),
      setItem: (k: string, v: string) => { store[k] = String(v); },
      removeItem: (k: string) => { delete store[k]; },
    } as unknown as Storage;
    vi.stubGlobal('localStorage', fake);
    try {
      saveScope('pinned');
      savePins(['pc-tu', 'iphone-bu', 'pc-tu', 'x', 'y', 'z', 'w']);
      expect(loadScope()).toBe('pinned');
      expect(loadPins()).toEqual(['pc-tu', 'iphone-bu', 'x', 'y', 'z']);
      // nilai rusak (legacy / tangan iseng)
      store['r116.scope'] = '{"hacked":true}';
      store['r116.pins'] = 'bukan-json';
      expect(loadScope()).toBe('this');
      expect(loadPins()).toEqual([]);
    } finally {
      vi.unstubAllGlobals();
    }
  });
});

describe('R116 — kabelan galeri (berkas)', () => {
  it('pool galeri memakai scopeFilter hanya di mode galeri (folder tak tersaring)', () => {
    const g = read('src/screens/GalleryScreen.tsx');
    expect(g).toContain('scopeFilter(base, devScope, myDev.id, pins)');
    expect(g).toContain("if (gmode !== 'galeri') return base;");
  });
  it('chip tampilan perangkat + lembar pin (maks 5) + saringan unduhan ada', () => {
    const g = read('src/screens/GalleryScreen.tsx');
    expect(g).toContain('sc-chip');
    expect(g).toContain('scopeChipLabel} ({scopeTotal})');
    expect(g).toContain('Tampilkan media dari…');
    expect(g).toContain('Pasang perangkat lain (maks {MAX_PINS})');
    expect(g).toContain("setDevScope('pinned')");
    expect(g).toContain("setLocF('local')");
    expect(g).toContain('Sudah diunduh ({localCount})');
    expect(g).toContain("locF === 'local' ? p.loc !== 'none' : true");
  });
  it('badge status kisi diperkecil jadi 1/2 (ikon 13 → 7)', () => {
    const g = read('src/screens/GalleryScreen.tsx');
    expect(g).toContain('{label(p, 7)}');
    expect(g).not.toContain('{label(p, 13)}');
    const css = read('src/styles/app.css');
    expect(css).toContain('font-size: calc(8px * var(--ui-k)); font-weight: 700; padding: 1px 3px;');
  });
});
