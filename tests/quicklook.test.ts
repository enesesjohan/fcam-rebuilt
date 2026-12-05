import { describe, expect, it } from 'vitest';
import { PEEK_DRIFT_PX, PEEK_LOOK_MS, PEEK_MENU_MS, PEEK_MOVE_PX, PEEK_MS, PEEK_RING_MS, PEEK_TAP_MS, peekAllowed } from '../src/lib/quicklook';

describe('peekAllowed (gerbang Quick Look — foto ATAU video + sentuhan/pen, bukan mode pilih)', () => {
  it('foto + sentuhan = boleh', () => { expect(peekAllowed('photo', false, 'touch')).toBe(true); });
  it('foto + pena stylus = boleh', () => { expect(peekAllowed('photo', false, 'pen')).toBe(true); });
  it('video + sentuhan = boleh (R93)', () => { expect(peekAllowed('video', false, 'touch')).toBe(true); });
  it('video + pena = boleh (R93)', () => { expect(peekAllowed('video', false, 'pen')).toBe(true); });
  it('audio tidak diintip (tetap lewat Detail)', () => { expect(peekAllowed('audio', false, 'touch')).toBe(false); });
  it('mode pilih-banyak: tidak membuka Quick Look (ketuk = pilih)', () => {
    expect(peekAllowed('photo', true, 'touch')).toBe(false);
    expect(peekAllowed('video', true, 'touch')).toBe(false);
  });
  it('mouse tidak diintip (PC tak berubah)', () => {
    expect(peekAllowed('photo', false, 'mouse')).toBe(false);
    expect(peekAllowed('video', false, 'mouse')).toBe(false);
  });
});

describe('R104: ambang Quick Look — cincin 0,35→1 dtk; lepas dini = menu (spesifikasi staf 2026-12-01)', () => {
  it('cincin muncul pada ±0,35 detik', () => { expect(PEEK_RING_MS).toBe(350); });
  it('Quick Look terbuka pada 1 detik — cincin mengisi 0,35→1 dtk', () => {
    expect(PEEK_LOOK_MS).toBe(1000);
    expect(PEEK_LOOK_MS - PEEK_RING_MS).toBe(650);
  });
  it('Quick Look terbuka TANPA menu konteks (menu hanya lewat titik tiga / lepas dini)', () => {
    // penanda desain: ambang menu (lepas dini) HARUS di bawah ambang Quick Look
    expect(PEEK_MENU_MS).toBeLessThan(PEEK_LOOK_MS);
    expect(PEEK_TAP_MS).toBeLessThan(PEEK_RING_MS);
  });
  it('ketukan < PEEK_TAP_MS tetap ketukan biasa (buka Detail), bukan menu', () => {
    expect(PEEK_TAP_MS).toBe(250);
    expect(PEEK_TAP_MS).toBeGreaterThanOrEqual(200);
  });
  it('alias kompat menunjuk ambang baru (PEEK_MS = Quick Look; PEEK_MENU_MS = lepas dini)', () => {
    expect(PEEK_MS).toBe(PEEK_LOOK_MS);
    expect(PEEK_MENU_MS).toBe(PEEK_TAP_MS);
  });
  it('ambang gerak: >12px sebelum cincin = menggulir', () => {
    expect(PEEK_MOVE_PX).toBeGreaterThan(0);
    expect(PEEK_MOVE_PX).toBeLessThanOrEqual(20);
  });
  it('cincin aktif lalu bergeser >48px = batal', () => {
    expect(PEEK_DRIFT_PX).toBeGreaterThan(PEEK_MOVE_PX);
    expect(PEEK_DRIFT_PX).toBeLessThanOrEqual(64);
  });
});
