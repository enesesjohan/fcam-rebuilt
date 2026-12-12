// R106: EMPAT PERMINTAAN STAF 2026-12-02 — uji murni + pemeriksaan sumber.
//  (1) Pil navigasi tidak menutupi panel/kartu lagi — akar masalah: animasi
//      .scr-enter ber-fill `both` mempertahankan stacking context pembungkus
//      layar sehingga modal (z 50), Quick Look (z 80) & menu konteks (z 9999)
//      terjebak DI BAWAH pil (z 10). Fill kini `backwards` (visual sama,
//      konteks lepas setelah animasi selesai).
//  (2) Kartu pilih-banyak (.selbar) bring-to-front: z-index di atas pil.
//  (3) Saring/Urutkan/Pilih/Impor pindah ke bar atas samping tombol Cari.
//  (4) Menu klik-kanan ber-identitas: cincin aksen di item asal + panah di
//      tepi menu menunjuk item asalnya (lib/ctxarrow.ts).
import { describe, expect, it } from 'vitest';
import { readFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { CTX_ARROW_H, CTX_ARROW_MARGIN, CTX_ARROW_W, ctxArrowFor, ctxPlaceNear, type Rect } from '../src/lib/ctxarrow';
import { APP_VERSION } from '../src/lib/settings';

const src = (rel: string) => readFileSync(fileURLToPath(new URL(rel, import.meta.url)), 'utf8');
const rect = (left: number, top: number, width: number, height: number): Rect => ({ left, top, width, height });

describe('R106 — ctxArrowFor: arah & posisi panah menu → item asal', () => {
  const menu = rect(100, 300, 200, 60); // menu lebar 200 di y 300
  it('menu sepenuhnya DI BAWAH item → panah di tepi ATAS menu (menunjuk ke atas)', () => {
    const a = ctxArrowFor(menu, rect(150, 100, 80, 120)); // item berakhir di 220 < 300
    expect(a?.dir).toBe('atas');
    expect(a?.relX).toBe(90); // tengah item (190) - kiri menu (100)
  });
  it('menu sepenuhnya DI ATAS item → panah di tepi BAWAH menu', () => {
    const a = ctxArrowFor(rect(100, 50, 200, 60), rect(150, 200, 80, 60));
    expect(a?.dir).toBe('bawah');
  });
  it('menu tumpang-tindih item → tanpa panah (cincin saja yang menandai)', () => {
    expect(ctxArrowFor(rect(100, 100, 200, 60), rect(150, 120, 80, 40))).toBeNull();
  });
  it('panah diklem: tetap di dalam badan menu walau item jauh di kiri/kanan', () => {
    const min = CTX_ARROW_MARGIN + CTX_ARROW_W / 2;
    const kiri = ctxArrowFor(menu, rect(0, 100, 30, 40));
    expect(kiri?.relX).toBe(min);
    const kanan = ctxArrowFor(menu, rect(600, 100, 300, 40));
    expect(kanan?.relX).toBe(200 - min);
  });
  it('ukuran nol/kurus → null (tak ada panah yang bermakna)', () => {
    expect(ctxArrowFor(rect(0, 0, 0, 60), rect(0, 100, 10, 10))).toBeNull();
    expect(ctxArrowFor(menu, rect(0, 100, 10, 0))).toBeNull();
  });
});

describe('R106 — ctxPlaceNear: menu menempel di tepi item asal', () => {
  it('muat di bawah item → di bawah tepi item + jarak, panah atas, kiri mengikuti jari', () => {
    const p = ctxPlaceNear(200, 100, 200, 400, rect(100, 50, 80, 120), 400, 800);
    expect(p.dir).toBe('atas');
    expect(p.top).toBe(50 + 120 + 8); // tepi bawah item + CTX_GAP
    expect(p.left).toBe(100); // x 200 - setengah menu 100
  });
  it('tak muat di bawah → pindah DI ATAS item, panah bawah', () => {
    const p = ctxPlaceNear(200, 100, 200, 720, rect(100, 700, 80, 50), 400, 800);
    expect(p.dir).toBe('bawah');
    expect(p.top).toBe(700 - 8 - 100);
  });
  it('kedua-duanya tak muat → diklem tanpa panah (dir null, cincin tetap ada)', () => {
    const p = ctxPlaceNear(200, 400, 200, 400, rect(100, 380, 80, 40), 400, 500);
    expect(p.dir).toBeNull();
    expect(p.top).toBe(500 - 400 - 8); // diklem ke ruang tersisa
  });
  it('tanpa item dikenal → aturan lama R104: bawah titik; paruh bawah layar → di atas titik', () => {
    const bawah = ctxPlaceNear(200, 100, 200, 200, null, 400, 800);
    expect(bawah.top).toBe(214); // y + 14
    expect(bawah.dir).toBeNull();
    const atas = ctxPlaceNear(200, 100, 200, 700, null, 400, 800); // 700 > 0.55×800
    expect(atas.top).toBe(586); // y - tinggi - 14
  });
  it('kiri diklem ke dalam layar', () => {
    expect(ctxPlaceNear(200, 100, 30, 200, null, 400, 800).left).toBe(8);
    expect(ctxPlaceNear(200, 100, 380, 200, null, 400, 800).left).toBe(400 - 200 - 8);
  });
  it('konstanta panah masuk akal (segitiga kecil, tak menutupi menu)', () => {
    expect(CTX_ARROW_W).toBeLessThanOrEqual(16);
    expect(CTX_ARROW_H).toBeLessThanOrEqual(10);
    expect(CTX_ARROW_MARGIN).toBeGreaterThanOrEqual(8);
  });
});

describe('R106 — pemeriksaan sumber: pil tak lagi menutupi layer layar', () => {
  const css = src('../src/styles/app.css');
  const scrEnter = css.split('\n').find((l) => l.startsWith('.scr-enter {')) ?? '';
  it('animasi masuk layar ber-fill backwards — stacking context TIDAK dipertahankan', () => {
    expect(scrEnter).toContain('backwards');
    expect(scrEnter).not.toMatch(/\bboth\b/);
  });
  it('kartu pilih-banyak (.selbar) di atas pil: z-index = var(--z-bar) + 1', () => {
    expect(css).toContain('.selbar { z-index: calc(var(--z-bar) + 1); }');
  });
  it('cincin & panah penanda menu terdefinisi', () => {
    expect(css).toContain('.ctx-anchor {');
    expect(css).toContain('.ctx-arrow {');
    expect(css).toContain('.ctx-arrow.atas {');
    expect(css).toContain('.ctx-arrow.bawah {');
  });
  it('Saring/Urutkan kini tombol bar atas (icon-btn); baris .fbar alat pertama hilang', () => {
    const gal = src('../src/screens/GalleryScreen.tsx');
    expect(gal).toContain('className="icon-btn" onClick={() => setShowFilters(true)}');
    expect(gal).toContain('data-dir={sortDir} onClick={() => setShowSort(true)}');
    expect(gal).not.toContain('<button className="btn" onClick={() => setShowFilters(true)}');
    expect(gal).toContain('icon-btn" onClick={() => setSelMode(true)}');
    expect(gal).toContain('icon-btn" onClick={() => fileRef.current?.click()}');
  });
  it('ContextMenu memasang cincin + panah dan mengenali item asal lewat elementFromPoint', () => {
    const cm = src('../src/components/ContextMenu.tsx');
    expect(cm).toContain('ctx-anchor');
    expect(cm).toContain('ctx-arrow');
    expect(cm).toContain('document.elementFromPoint');
    expect(cm).toContain("ANCHOR_SEL = '.qlk, .celldragwrap, .cell, tbody tr, .drow'");
  });
  it('versi naik (R123: kini APP 3.14, paket 3.0.5, SW v37 — karaoke, SRT, proyek, zoom; R122: 3.13 animasi, transisi, bentuk)', () => {
    expect(APP_VERSION).toBe('3.14');
    expect(JSON.parse(src('../package.json')).version).toBe('3.0.5');
    expect(src('../public/sw.js')).toContain("const VERSION = 'v37';");
  });
});
