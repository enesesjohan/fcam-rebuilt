import { describe, expect, it } from 'vitest';
import { PEEK_MENU_MS, PEEK_MS, PEEK_MOVE_PX, peekAllowed } from '../src/lib/quicklook';

describe('peekAllowed (gerbang Quick Look — hanya foto + sentuhan/pen, bukan mode pilih)', () => {
  it('foto + sentuhan = boleh pratinjau', () => {
    expect(peekAllowed('photo', false, 'touch')).toBe(true);
  });
  it('foto + pena stylus = boleh pratinjau', () => {
    expect(peekAllowed('photo', false, 'pen')).toBe(true);
  });
  it('video tidak diintip (pratinjau diam tak memberi info — lewat Detail)', () => {
    expect(peekAllowed('video', false, 'touch')).toBe(false);
  });
  it('audio tidak diintip', () => {
    expect(peekAllowed('audio', false, 'touch')).toBe(false);
  });
  it('mode pilih-banyak: tahan lama tidak membuka pratinjau (ketuk = pilih)', () => {
    expect(peekAllowed('photo', true, 'touch')).toBe(false);
  });
  it('mouse tidak diintip (klik = buka Detail, klik kanan = menu — PC tak berubah)', () => {
    expect(peekAllowed('photo', false, 'mouse')).toBe(false);
  });
});

describe('ambang waktu Quick Look', () => {
  it('pratinjau muncul pada 0,4 detik (permintaan staf)', () => {
    expect(PEEK_MS).toBe(400);
  });
  it('menu konteks menyusul SETELAH pratinjau (tahan lebih lama)', () => {
    expect(PEEK_MENU_MS).toBe(1000);
    expect(PEEK_MENU_MS).toBeGreaterThan(PEEK_MS);
  });
  it('ambang gerak wajar: >12px sebelum 0,4 dtk dianggap menggulir, bukan menahan', () => {
    expect(PEEK_MOVE_PX).toBeGreaterThan(0);
    expect(PEEK_MOVE_PX).toBeLessThanOrEqual(20);
  });
});
