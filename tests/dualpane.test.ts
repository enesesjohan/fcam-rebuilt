import { describe, expect, it } from 'vitest';
import { DUAL_PANE_MIN_PX, DUAL_PANE_QUERY, dualPaneActive } from '../src/lib/dualpane';

// R71 (OPSI B): ambang 960 -> 800. Sasaran: HP besar saat mendatar (812-844px)
// & tablet besar tegak (810-834px). HP kecil lanskap (667-768px) tetap satu panel.
describe('dualPaneActive (gerbang dual pane — layar cukup lebar, R71: >=800px)', () => {
  it('HP umum tegak (390) & HP lebar tegak (430) = satu panel, tak berubah perilaku', () => {
    expect(dualPaneActive(390)).toBe(false);
    expect(dualPaneActive(430)).toBe(false);
  });
  it('HP KECIL saat mendatar (667/740/768) tetap satu panel (tak dipaksa dual pane)', () => {
    expect(dualPaneActive(667)).toBe(false);
    expect(dualPaneActive(740)).toBe(false);
    expect(dualPaneActive(768)).toBe(false);
  });
  it('tepat di bawah ambang (799) = belum dual pane', () => {
    expect(dualPaneActive(DUAL_PANE_MIN_PX - 1)).toBe(false);
  });
  it('tepat di ambang (800) = dual pane aktif', () => {
    expect(dualPaneActive(DUAL_PANE_MIN_PX)).toBe(true);
  });
  it('HP BESAR saat mendatar (812/844) = dual pane (sasaran utama R71)', () => {
    expect(dualPaneActive(812)).toBe(true);
    expect(dualPaneActive(844)).toBe(true);
  });
  it('tablet besar tegak (810/834) = dual pane (bonus R71, tinggi layar cukup)', () => {
    expect(dualPaneActive(810)).toBe(true);
    expect(dualPaneActive(834)).toBe(true);
  });
  it('iPad mendatar (1024/1194) & PC (1280/1920) = dual pane (seperti R60)', () => {
    expect(dualPaneActive(1024)).toBe(true);
    expect(dualPaneActive(1194)).toBe(true);
    expect(dualPaneActive(1280)).toBe(true);
    expect(dualPaneActive(1920)).toBe(true);
  });
  it('lebar 0/negatif = false (jaring pengaman)', () => {
    expect(dualPaneActive(0)).toBe(false);
    expect(dualPaneActive(-1)).toBe(false);
  });
});

describe('ambang & query dual pane (konsisten dgn app.css)', () => {
  it('ambang R71 = 800px — zona dual pane saja; sidebar/bnav PC tetap 960px', () => {
    expect(DUAL_PANE_MIN_PX).toBe(800);
    expect(DUAL_PANE_MIN_PX).toBeLessThan(960); // zona dual pane memang DI DALAM breakpoint PC
  });
  it('query media dihasilkan dari angka yang sama — satu sumber kebenaran', () => {
    expect(DUAL_PANE_QUERY).toBe('(min-width: 800px)');
  });
  it('ambang genap & wajar (bukan angka acak)', () => {
    expect(DUAL_PANE_MIN_PX % 10).toBe(0);
    expect(DUAL_PANE_MIN_PX).toBeGreaterThan(760);
    expect(DUAL_PANE_MIN_PX).toBeLessThan(900);
  });
});
