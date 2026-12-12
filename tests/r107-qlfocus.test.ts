// R107: DELAPAN PERMINTAAN STAF 2026-12-02 — uji murni + pemeriksaan sumber.
//  (1) CINCIN MENU TAK YATIM: cincin/panah penanda menu mengikuti ELEMEN asal
//      tiap bingkai; elemen lepas dari DOM (Quick Look ditutup) → menu ikut
//      menutup — akar keluhan "shape quicklook ada, tapi isinya sudah nggak
//      ada / shapenya masih ada di tempat yang salah".
//  (2) Menu lewat tombol TITIK-TIGA Quick Look tidak lagi menutup kartunya —
//      cincin mengelilingi kartu Quick Look, bukan nyasar ke kartu lain.
//  (3) Saat Quick Look terbuka: seluruh isi galeri di-blur (kain .ql-scrim) —
//      menu klik-kanan tak mungkin muncul dari gestur tahan-lama, kartu tak
//      terganggu apa pun.
//  (4) Kepala galeri (tab + project + jumlah item + kepadatan kisi + tampilan)
//      digabung jadi SATU KARTU PIL MELAYANG BERKACA — konten digulir LEWAT
//      DI BAWAH kacanya (VirtualGrid topPad).
//  (5) Meter audio rekaman video: align tengah + tinggi sama dengan tombol Frame.
//  (6) Kartu Detail: tombol tutup di samping kiri panah kanan (rapi)
//      — R108: pindah lagi ke KANAN panah + MERAH (permintaan lanjutan staf).
//  (7) Kartu Detail: usap ke bawah → mengikuti jari lalu menutup.
//  (8) Kepadatan kisi lewat CUBIT 2 jari di area grid: dibuka lebar = kolom
//      berkurang, disempitkan = kolom bertambah.
//  Versi naik: APP 3.00, paket 2.91.0, service worker v31 — R108: 3.01 / 2.92.0 / v32.
import { describe, expect, it } from 'vitest';
import { readFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { PINCH_STEP_RATIO, gridPinchActive, gridPinchBegin, gridPinchEnd, pinchColsStep } from '../src/lib/gridpinch';
import { SWIPE_CLOSE_PX, SWIPE_FLICK_MS, SWIPE_FLICK_PX, swipeDownClose } from '../src/lib/swipeclose';
import { rectsEqual } from '../src/lib/ctxarrow';
import { APP_VERSION } from '../src/lib/settings';

const src = (rel: string) => readFileSync(fileURLToPath(new URL(rel, import.meta.url)), 'utf8');

describe('R107 — pinchColsStep: cubit di area grid → kepadatan kolom', () => {
  it('cubit DIBUKA lebar (rasio ≥ ambang) → jumlah kolom BERKURANG (-1)', () => {
    expect(pinchColsStep(100, PINCH_STEP_RATIO * 100)).toBe(-1);
    expect(pinchColsStep(100, 150)).toBe(-1);
  });
  it('cubit DISEMPITKAN → jumlah kolom BERTAMBAH (+1)', () => {
    expect(pinchColsStep(100, 100 / PINCH_STEP_RATIO)).toBe(1);
    expect(pinchColsStep(150, 100)).toBe(1);
  });
  it('zona mati: gerakan kecil tidak melangkah (0) — tidak gampang tersenggol', () => {
    expect(pinchColsStep(100, 110)).toBe(0);
    expect(pinchColsStep(100, 95)).toBe(0);
    expect(pinchColsStep(100, 100)).toBe(0);
  });
  it('pembagian nol / jarak kosong aman', () => {
    expect(pinchColsStep(0, 100)).toBe(0);
    expect(pinchColsStep(100, 0)).toBe(0);
  });
  it('ambang wajar: 1.12–1.35 (cukup jauh dari 1 = tak tersenggol, tak terlalu jauh = terasa)', () => {
    expect(PINCH_STEP_RATIO).toBeGreaterThanOrEqual(1.12);
    expect(PINCH_STEP_RATIO).toBeLessThanOrEqual(1.35);
  });
  it('jari ke-2 mendarat → bendera cubit aktif; jari lepas → mati (kartu galeri membatalkan tekan-lama)', () => {
    expect(gridPinchActive()).toBe(false);
    gridPinchBegin();
    expect(gridPinchActive()).toBe(true);
    gridPinchEnd();
    expect(gridPinchActive()).toBe(false);
  });
});

describe('R107 — swipeDownClose: usap kartu Detail ke bawah', () => {
  it('dorongan jauh → tutup', () => {
    expect(swipeDownClose(SWIPE_CLOSE_PX, 900)).toBe(true);
    expect(swipeDownClose(120, 900)).toBe(true);
  });
  it('sentakan cepat (flick) → tutup meski tidak jauh', () => {
    expect(swipeDownClose(SWIPE_FLICK_PX, SWIPE_FLICK_MS)).toBe(true);
    expect(swipeDownClose(60, 150)).toBe(true);
  });
  it('usapan pelan/pendek → TIDAK menutup (kartu memantul kembali)', () => {
    expect(swipeDownClose(30, 500)).toBe(false);
    expect(swipeDownClose(70, 900)).toBe(false);
  });
  it('ambang masuk akal', () => {
    expect(SWIPE_CLOSE_PX).toBeGreaterThanOrEqual(64);
    expect(SWIPE_CLOSE_PX).toBeLessThanOrEqual(160);
    expect(SWIPE_FLICK_PX).toBeLessThan(SWIPE_CLOSE_PX);
    expect(SWIPE_FLICK_MS).toBeGreaterThanOrEqual(150);
  });
});

describe('R107 — rectsEqual: pelacak cincin tak mengguncang render saat item diam', () => {
  it('kotak sama = true; bergeser / berubah ukuran = false', () => {
    expect(rectsEqual({ left: 1, top: 2, width: 3, height: 4 }, { left: 1, top: 2, width: 3, height: 4 })).toBe(true);
    expect(rectsEqual({ left: 1, top: 2, width: 3, height: 4 }, { left: 2, top: 2, width: 3, height: 4 })).toBe(false);
    expect(rectsEqual({ left: 1, top: 2, width: 3, height: 4 }, { left: 1, top: 3, width: 3, height: 4 })).toBe(false);
    expect(rectsEqual({ left: 1, top: 2, width: 3, height: 4 }, { left: 1, top: 2, width: 4, height: 4 })).toBe(false);
    expect(rectsEqual({ left: 1, top: 2, width: 3, height: 4 }, { left: 1, top: 2, width: 3, height: 5 })).toBe(false);
  });
});

describe('R107 — pemeriksaan sumber: fokus Quick Look + kartu kepala melayang', () => {
  const css = src('../src/styles/app.css');
  const gal = src('../src/screens/GalleryScreen.tsx');
  const vg = src('../src/components/VirtualGrid.tsx');
  const cm = src('../src/components/ContextMenu.tsx');
  const cam = src('../src/screens/CameraScreen.tsx');

  it('kain fokus Quick Look: isi galeri di-blur saat data-ql; kain menutupi gestur di kartu lain', () => {
    expect(css).toContain('.ql-scrim {');
    expect(css).toContain(".gal-wrap[data-ql='1'] > :not(.modal):not(.ql-scrim) { filter: blur(6px) saturate(.92); pointer-events: none; }");
    expect(gal).toContain("data-ql={peek ? '1' : undefined}");
    expect(gal).toContain('ql-scrim');
  });
  it('kepala galeri = SATU kartu pil melayang berkaca; isi digulir DI BAWAHNYA (topPad)', () => {
    expect(css).toContain('.ghead-card {');
    expect(css).toContain('.ghead {');
    expect(css).toContain('.gal-wrap {');
    expect(gal).toContain('ghead-card');
    expect(gal).toContain('gheadRef');
    expect(vg).toContain('topPad');
    expect(vg).toContain('onPinchCols');
  });
  it('cincin menu mengikuti ELEMEN asal — elemen hilang = menu ikut tutup (cincin tak yatim)', () => {
    expect(cm).toContain('anchorElAt');
    expect(cm).toContain('isConnected');
    expect(cm).toContain('rectsEqual');
  });
  it('menu via titik-tiga TIDAK menutup kartu Quick Look; aksi menu menutupnya', () => {
    expect(gal).toContain('onMenu={(x, y) => setCtx({ p: peek.p, x, y })}');
    expect(gal).toContain('setPeek(null); it.onClick();');
  });
  it('kartu Detail: usap ke bawah menutup (tombol tutup kini KANAN panah + MERAH — R108, lihat r108-closefront)', () => {
    expect(gal).toContain('className="dnav dclose"');
    expect(gal).toContain('swipeDownClose');
    expect(gal).toContain('sdY');
    expect(gal).not.toContain('className="mx" onClick={onClose} aria-label="Tutup tampilan"');
  });
  it('meter audio video: align TENGAH + setinggi tombol Frame (40px)', () => {
    const pm = css.split('\n').find((l) => l.startsWith('.peakmet')) ?? '';
    expect(pm).toContain('left: 50%');
    expect(pm).toContain('translateX(-50%)');
    expect(pm).toContain('height: 40px');
    expect(cam).toContain('className="peakmet"');
  });
  it('cubit grid tidak memicu tekan-lama Quick Look / menu (Cell mengecek bendera cubit)', () => {
    expect(gal).toContain('gridPinchActive()');
    expect(gal).toContain('onPinchCols={(d) => stepCols(d)}');
  });
  it('versi naik (R123: kini APP 3.14, paket 3.0.5, SW v37 — karaoke, SRT, proyek, zoom; R122: 3.13 animasi, transisi, bentuk)', () => {
    expect(APP_VERSION).toBe('3.14');
    expect(JSON.parse(src('../package.json')).version).toBe('3.0.5');
    expect(src('../public/sw.js')).toContain("const VERSION = 'v37';");
  });
});
