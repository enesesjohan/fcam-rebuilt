import { describe, expect, it } from 'vitest';
import { DUAL_PANE_MIN_PX, DUAL_PANE_QUERY, dualPaneActive } from '../src/lib/dualpane';

describe('dualPaneActive (gerbang dual pane — hanya layar lebar)', () => {
  it('HP umum (390) = satu panel, tak berubah perilaku', () => {
    expect(dualPaneActive(390)).toBe(false);
  });
  it('HP lebar (430) & tablet tegak (768) tetap satu panel', () => {
    expect(dualPaneActive(430)).toBe(false);
    expect(dualPaneActive(768)).toBe(false);
  });
  it('tepat di bawah ambang (959) = belum dual pane', () => {
    expect(dualPaneActive(DUAL_PANE_MIN_PX - 1)).toBe(false);
  });
  it('tepat di ambang (960) = dual pane aktif', () => {
    expect(dualPaneActive(DUAL_PANE_MIN_PX)).toBe(true);
  });
  it('iPad mendatar (1024/1194) = dual pane (sasaran batch 5)', () => {
    expect(dualPaneActive(1024)).toBe(true);
    expect(dualPaneActive(1194)).toBe(true);
  });
  it('PC laptop/lebar (1280/1920) = dual pane', () => {
    expect(dualPaneActive(1280)).toBe(true);
    expect(dualPaneActive(1920)).toBe(true);
  });
  it('lebar 0/negatif = false (jaring pengaman)', () => {
    expect(dualPaneActive(0)).toBe(false);
    expect(dualPaneActive(-1)).toBe(false);
  });
});

describe('ambang & query dual pane (konsisten dgn app.css)', () => {
  it('ambang 960px = breakpoint PC aplikasi (sidebar muncul, bnav hilang)', () => {
    expect(DUAL_PANE_MIN_PX).toBe(960);
  });
  it('query media dihasilkan dari angka yang sama — satu sumber kebenaran', () => {
    expect(DUAL_PANE_QUERY).toBe('(min-width: 960px)');
  });
  it('ambang genap & wajar (bukan angka acak)', () => {
    expect(DUAL_PANE_MIN_PX % 10).toBe(0);
    expect(DUAL_PANE_MIN_PX).toBeGreaterThan(760);
    expect(DUAL_PANE_MIN_PX).toBeLessThan(1200);
  });
});
