// R116 — PULIHAN: uji R110/R111 final; hanya asersi versi diperbarui ke
// paket 2.99.0 / SW v37 / APP 3.08 (R117: port OpenReel ke editor HP).
// R110: UJI STUDIO VIDEO TAMPILAN ALA CAPCUT.
// 1) Geometri linimasa (shared/vedit.ts — MURNI, tanpa DOM): loncatan centang
//    penggaris (veTickStep), tempelan-snap (veSnap), geser/ubah-tepi klip
//    (veMoveClip / veResizeClip) — semua bisa diuji tanpa kanvas.
// 2) Struktur tampilan: komponen memakai linimasa + penggaris + garis tunjuk
//    + pegangan potong; gaya gelap .ve-* ada; galeri tetap membuka Studio;
//    mesin fase 1 (drawVeditFrame, renderVeditOnDevice) & jalur fase 2
//    (enqueueVeditRender, api.veditNodes) TIDAK tersentuh.
// 3) Regresi kontrak: helper baru tidak mengubah validasi timeline v1.
import { describe, expect, it } from 'vitest';
import { readFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import {
  VEDIT_TL_MIN_CLIP, VEDIT_TL_MIN_PXPS, VEDIT_TL_SNAP_PX,
  defaultVeditTimeline, validateVeditTimeline,
  veMoveClip, veResizeClip, veSnap, veTickStep,
} from '../shared/vedit';

const src = (rel: string) => readFileSync(fileURLToPath(new URL(rel, import.meta.url)), 'utf8');

describe('R110 — geometri linimasa (murni, tanpa DOM)', () => {
  it('veTickStep: label penggaris selalu lega (>=56px antar label) di semua skala', () => {
    expect(veTickStep(120)).toBe(0.5); // 60px per label
    expect(veTickStep(60)).toBe(1);   // 60px
    expect(veTickStep(30)).toBe(2);   // 60px
    expect(veTickStep(10)).toBe(10);  // 100px
    expect(veTickStep(1)).toBe(60);   // fallback terjauh
    expect(veTickStep(56 / 15)).toBe(15); // tepat 56px → 15 dtk lolos
  });

  it('veTickStep tak pernah melempar pada masukan liar', () => {
    expect(Number.isFinite(veTickStep(0))).toBe(true);
    expect(Number.isFinite(veTickStep(-5))).toBe(true);
    expect(Number.isFinite(veTickStep(1e9))).toBe(true);
  });

  it('veSnap: menempel ke kandidat terdekat dalam toleransi; di luar toleransi bebas', () => {
    expect(veSnap(4.2, [4, 10], 0.3)).toBe(4);   // 4.2 dekat 4
    expect(veSnap(4.2, [10], 0.3)).toBe(4.2);    // tak ada yang dekat
    expect(veSnap(1.0, [0, 2], 0.05)).toBe(1);   // tak lompat liar
    expect(veSnap(0.02, [0, 5], 0.05)).toBe(0);  // nol ikut menempel (<=)
    expect(veSnap(7.68, [7.5, 8], 0.2)).toBe(7.5); // kandidat TERDEKAT yang menang
  });

  it('veMoveClip: geser menjaga PANJANG, diklem ke [0, max]', () => {
    expect(veMoveClip(2, 5, 1.5, 20)).toEqual({ from: 3.5, to: 6.5 });
    expect(veMoveClip(2, 5, -3, 20)).toEqual({ from: 0, to: 3 });   // mentok kiri
    expect(veMoveClip(2, 5, 100, 20)).toEqual({ from: 17, to: 20 }); // mentok kanan (20-3=17)
    expect(veMoveClip(2, 5, 0.4, 20)).toEqual({ from: 2.4, to: 5.4 });
  });

  it('veMoveClip: klip sepanjang video tidak bisa digeser', () => {
    expect(veMoveClip(0, 30, 5, 30)).toEqual({ from: 0, to: 30 });
    expect(veMoveClip(0, 30, -5, 30)).toEqual({ from: 0, to: 30 });
  });

  it('veResizeClip: tepi satunya diam; panjang minimal dijaga', () => {
    expect(veResizeClip(2, 5, 'l', -10, 20)).toEqual({ from: 0, to: 5 });    // mentok 0
    expect(veResizeClip(2, 5, 'r', 100, 20)).toEqual({ from: 2, to: 20 });   // mentok max
    expect(veResizeClip(2, 5, 'l', 1, 20)).toEqual({ from: 3, to: 5 });
    expect(veResizeClip(2, 5, 'l', 4, 20)).toEqual({ from: 4.7, to: 5 });    // min 0.3 dtk
    expect(veResizeClip(2, 5, 'r', -10, 20)).toEqual({ from: 2, to: 2.3 });  // min 0.3 dtk
  });

  it('konstanta skala & sapuan masuk akal (piksel per detik, px snap, detik min)', () => {
    expect(VEDIT_TL_MIN_PXPS).toBeGreaterThanOrEqual(12); // klip tetap tergenggam jari
    expect(VEDIT_TL_SNAP_PX).toBeGreaterThan(0);
    expect(VEDIT_TL_SNAP_PX).toBeLessThanOrEqual(16);     // snap tak makan setengah layar
    expect(VEDIT_TL_MIN_CLIP).toBeGreaterThan(0);
  });
});

describe('R110 — regresi kontrak timeline v1 (helper baru tak merusak validasi)', () => {
  it('timeline bawaan + hasil geser/resize tetap lolos validasi', () => {
    const tl = defaultVeditTimeline('src-1', 30, 'OCAMI');
    expect(validateVeditTimeline(tl, 30).ok).toBe(true);
    const w = veMoveClip(1, 4, 2, 30);   // geser jadi 3..6
    expect(w).toEqual({ from: 3, to: 6 });
    expect(veSnap(w.from, [0, 30, 1, 4], 0.05)).toBe(3); // bebas — bukan menempel liar
  });
});

describe('R110 — struktur tampilan Studio ala CapCut (berkas)', () => {
  it('VeditStudio: linimasa + penggaris + garis tunjuk + pegangan potong + snap + urungkan', () => {
    const c = src('../src/components/VeditStudio.tsx');
    for (const m of ['ve-ruler', 've-ph', 've-grip', 've-clip', 've-scroll', 've-tools', 've-insp', 've-sheet',
      'pxps', 'veTickStep', 'veSnap', 'veMoveClip', 'veResizeClip', 'pushHist', 'undo', 'Ekspor']) {
      expect(c, `penanda hilang: ${m}`).toContain(m);
    }
  });

  it('mesin fase 1 & jalur fase 2 tetap terpakai (tak tersentuh)', () => {
    const c = src('../src/components/VeditStudio.tsx');
    expect(c).toContain('drawVeditFrame');
    expect(c).toContain("from '../lib/vedit-overlay'");
    expect(c).toContain("from '../lib/vedit-render'");
    expect(c).toContain('renderVeditOnDevice');
    expect(c).toContain('enqueueVeditRender');
    expect(c).toContain('api.veditNodes');
    expect(c).toContain('validateVeditTimeline');
  });

  it('gaya gelap ala CapCut ada di app.css (blok .ve lengkap, .vs- lama habis)', () => {
    const css = src('../src/styles/app.css');
    for (const m of ['.ve {', '.ve-tools', '.ve-ruler', '.ve-clip', '.ve-ph', '.ve-sheet', '.ve-insp', '.ve-grip']) {
      expect(css, `gaya hilang: ${m}`).toContain(m);
    }
    expect(css).not.toContain('.vs-');
  });

  it('galeri tetap membuka Studio (jalur masuk tak berubah)', () => {
    expect(src('../src/screens/GalleryScreen.tsx')).toContain('<VeditStudio');
  });

  it('versi naik (R123: kini 3.0.5 / SW v37 / APP 3.14 — karaoke, SRT, proyek, zoom; R122: animasi, transisi, bentuk)', () => {
    expect(src('../package.json')).toContain('"version": "3.0.5"');
    expect(src('../public/sw.js')).toContain("const VERSION = 'v37'");
    expect(src('../src/lib/settings.ts')).toContain("APP_VERSION = '3.14'");
  });
});
