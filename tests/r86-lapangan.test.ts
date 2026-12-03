// R86: uji murni masukan lapangan (semua tanpa DOM):
//  (1) cropRect SADAR-ORIENTASI — kanvas tegak + 4:3 = 3:4 tegak;
//  (2) coverRect WYSIWYG — still sensor melintang → potongan tegak se-aspek pratinjau;
//  (3) uploadPlan — mode hemat-kamera (berkelah 512 KB + jeda ±200 KB/s);
//  (4) holdActiveAt/noteCapture — jeda 12 dtk pasca-jepret;
//  (5) peakLayout — meter puncak kompak 112×40 seukuran tombol Frame.
import { describe, expect, it } from 'vitest';
import { cropRect, coverRect } from '../src/camera/promode';
import { peakLayout } from '../src/lib/waveform';
import { uploadPlan, uploadHoldActive, holdActiveAt, noteCapture, slowLinkActive, setCameraSyncBusy, CAPTURE_HOLD_MS, SLOW_CHUNK_BYTES, SLOW_BYTES_PER_SEC } from '../src/lib/sync';

describe('R86 cropRect — rasio ikut orientasi bidangan', () => {
  it('kanvas TEGAK + 4:3 → hasil 3:4 TEGAK (bukan 4:3 melintang)', () => {
    const r = cropRect(720, 1280, '4:3');
    expect(r).not.toBeNull();
    expect(r!.sw / r!.sh).toBeCloseTo(3 / 4, 2);
    expect(r!.sw).toBe(720); // lebar utuh — potong atas-bawah
    expect(r!.sy).toBe(Math.floor((1280 - 960) / 2));
  });
  it('kanvas TEGAK + 16:9 → hasil 9:16 tegak', () => {
    const r = cropRect(1000, 2000, '16:9');
    expect(r).not.toBeNull();
    expect(r!.sw / r!.sh).toBeCloseTo(9 / 16, 2);
  });
  it('kanvas tegak yang sudah pas rasio → null (tanpa kerja)', () => {
    expect(cropRect(1080, 1920, '16:9')).toBeNull();
  });
  it('kanvas MELINTANG (16:9) + 4:3 → tetap 4:3 melintang (perilaku lama)', () => {
    const r = cropRect(1280, 720, '4:3');
    expect(r!.sw / r!.sh).toBeCloseTo(4 / 3, 2);
    expect(r!.sw).toBe(960); // potong kiri-kanan
  });
  it('kanvas melintang yang sudah pas 4:3 → null (tanpa kerja)', () => {
    expect(cropRect(4000, 3000, '4:3')).toBeNull();
  });
  it('1:1 tak terpengaruh orientasi; free → null', () => {
    expect(cropRect(720, 1280, '1:1')!.sh).toBe(720);
    expect(cropRect(720, 1280, 'free')).toBeNull();
  });
});

describe('R86 coverRect — WYSIWYG (still sensor penuh → bidangan pratinjau)', () => {
  it('still 4000×3000 (melintang) + pratinjau 390×844 (tegak) → potongan TEGAK se-aspek pratinjau', () => {
    const r = coverRect(4000, 3000, 390, 844);
    expect(r.sw / r.sh).toBeCloseTo(390 / 844, 2);
    expect(r.sw).toBe(1386); // 390×3000/844 — lebar dipotong tengah
    expect(r.sh).toBe(3000); // tinggi sensor dipakai penuh
    expect(r.sx).toBe(1306); // (4000 − 1386,26)/2 — pakai sw belum-dibulatkan
  });
  it('rasio sama → tanpa potong (seluruh frame terlihat)', () => {
    const r = coverRect(1280, 720, 640, 360);
    expect(r.sw).toBe(1280);
    expect(r.sh).toBe(720);
  });
  it('dimensi nol → aman (frame utuh)', () => {
    const r = coverRect(0, 720, 100, 100);
    expect(r.sw).toBe(0);
  });
});

describe('R86 uploadPlan — mode hemat selama kamera terbuka', () => {
  it('kamera tertutup: foto biasa → SATU PUT (perilaku lama)', () => {
    expect(uploadPlan(3_000_000, 'photo', false).chunked).toBe(false);
  });
  it('kamera terbuka: foto 3 MB → BERKELAH 512 KB + jeda sesuai ±200 KB/s', () => {
    const p = uploadPlan(3_000_000, 'photo', true);
    expect(p.chunked).toBe(true);
    expect(p.chunkSize).toBe(SLOW_CHUNK_BYTES);
    expect(p.minMsPerChunk).toBe(Math.round((SLOW_CHUNK_BYTES / SLOW_BYTES_PER_SEC) * 1000));
    expect(p.minMsPerChunk).toBe(2560);
  });
  it('kamera terbuka: foto kecil (≤512 KB) → tetap satu put (tak layak dipecah)', () => {
    expect(uploadPlan(400_000, 'photo', true).chunked).toBe(false);
  });
  it('video besar, kamera tertutup → berkelah 8 MB TANPA jeda (R81 murni)', () => {
    const p = uploadPlan(60_000_000, 'video', false);
    expect(p.chunked).toBe(true);
    expect(p.chunkSize).toBe(8_000_000);
    expect(p.minMsPerChunk).toBe(0);
  });
  it('video besar, kamera terbuka → berkelah pelan 512 KB', () => {
    const p = uploadPlan(60_000_000, 'video', true);
    expect(p.chunked).toBe(true);
    expect(p.chunkSize).toBe(SLOW_CHUNK_BYTES);
    expect(p.minMsPerChunk).toBeGreaterThan(0);
  });
});

describe('R86 holdActiveAt / noteCapture — jeda 12 dtk pasca-jepret', () => {
  it('holdActiveAt: true sebelum jatuh tempo, false tepat/sesudahnya', () => {
    const t0 = 1_000_000;
    expect(holdActiveAt(t0 + CAPTURE_HOLD_MS - 1, t0 + CAPTURE_HOLD_MS)).toBe(true);
    expect(holdActiveAt(t0 + CAPTURE_HOLD_MS, t0 + CAPTURE_HOLD_MS)).toBe(false);
  });
  it('noteCapture → uploadHoldActive() true sampai jatuh tempo', () => {
    noteCapture();
    expect(uploadHoldActive()).toBe(true);
  });
  it('slowLinkActive mengikuti setCameraSyncBusy', () => {
    setCameraSyncBusy(true);
    expect(slowLinkActive()).toBe(true);
    setCameraSyncBusy(false);
    expect(slowLinkActive()).toBe(false);
  });
});

describe('R86 peakLayout — meter puncak kompak (pil 112×40 @dpr2 = 224×80)', () => {
  it('stereo: 2 baris, 12 segmen, label sempit, semua ukuran positif', () => {
    const L = peakLayout(224, 80, 2, true);
    expect(L.rows).toBe(2);
    expect(L.segN).toBe(12);
    expect(L.labW).toBe(24);
    expect(L.rowH).toBeGreaterThan(0);
    expect(L.segW).toBeGreaterThan(0);
    expect(L.segH).toBeGreaterThan(0);
  });
  it('mono: 1 baris, label MONO lebih lebar, segmen tegak tinggi', () => {
    const L = peakLayout(224, 80, 2, false);
    expect(L.rows).toBe(1);
    expect(L.labW).toBe(52);
    expect(L.segH).toBeGreaterThan(L.segW);
  });
  it('dpr 1 tetap waras (semua positif)', () => {
    const L = peakLayout(112, 40, 1, true);
    expect(L.segW).toBeGreaterThan(0);
    expect(L.rowH).toBeGreaterThan(0);
  });
});
