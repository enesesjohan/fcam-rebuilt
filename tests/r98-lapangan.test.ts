// R98: uji lapangan — Quick Look cincin 1→2,5 dtk, Simpan Paralel,
// preferensi keyboard (tinggi/apung), naik versi 2.94.
import { describe, expect, it } from 'vitest';
import { PEEK_DRIFT_PX, PEEK_LOOK_MS, PEEK_MOVE_PX, PEEK_RING_MS, peekAllowed } from '../src/lib/quicklook';
import { extFor, getParallelSaveMode, parallelFileName, setParallelSaveMode } from '../src/lib/parallelsave';
import { isTextEntryEl, readKbdPref, writeKbdPref } from '../src/lib/kbd';
import { APP_VERSION } from '../src/lib/settings';

describe('R98 — Quick Look: ambang (diperbarui R104 — spesifikasi staf 2026-12-01)', () => {
  it('cincin ±0,35 dtk; Quick Look 1 dtk; durasi isi 0,65 dtk', () => {
    expect(PEEK_RING_MS).toBe(350);
    expect(PEEK_LOOK_MS).toBe(1000);
    expect(PEEK_LOOK_MS - PEEK_RING_MS).toBe(650);
  });
  it('gerak dini >12px membatalkan; geser saat cincin >48px membatalkan', () => {
    expect(PEEK_MOVE_PX).toBe(12);
    expect(PEEK_DRIFT_PX).toBe(48);
  });
  it('gerbang tak berubah: foto/video boleh; audio/mode-pilih/mouse tidak', () => {
    expect(peekAllowed('photo', false, 'touch')).toBe(true);
    expect(peekAllowed('video', false, 'pen')).toBe(true);
    expect(peekAllowed('audio', false, 'touch')).toBe(false);
    expect(peekAllowed('photo', true, 'touch')).toBe(false);
    expect(peekAllowed('photo', false, 'mouse')).toBe(false);
  });
});

describe('R98 — Simpan Paralel', () => {
  it('mode bawaan = internal (perilaku lama)', () => { expect(getParallelSaveMode()).toBe('internal'); });
  const adaLS = typeof localStorage !== 'undefined';
  (adaLS ? it : it.skip)('putar-balik mode both lalu kembali internal', () => {
    setParallelSaveMode('both');
    expect(getParallelSaveMode()).toBe('both');
    setParallelSaveMode('internal');
    expect(getParallelSaveMode()).toBe('internal');
  });
  it('extFor menurut MIME (jpg/png/mp4/webm/m4a; fallback per jenis)', () => {
    expect(extFor('photo', 'image/jpeg')).toBe('jpg');
    expect(extFor('photo', 'image/png')).toBe('png');
    expect(extFor('video', 'video/mp4')).toBe('mp4');
    expect(extFor('video', 'video/webm')).toBe('webm');
    expect(extFor('audio', 'audio/mp4')).toBe('m4a');
    expect(extFor('photo')).toBe('jpg');
    expect(extFor('video')).toBe('mp4');
    expect(extFor('audio')).toBe('m4a');
  });
  it('parallelFileName: ocami-<tgl>-<jam>-<jenis>.<ext>', () => {
    const d = new Date(2026, 10, 25, 9, 5, 1);
    expect(parallelFileName('photo', d, 'image/jpeg')).toBe('ocami-20261125-090501-foto.jpg');
    expect(parallelFileName('video', d, 'video/webm')).toBe('ocami-20261125-090501-video.webm');
    expect(parallelFileName('audio', d)).toBe('ocami-20261125-090501-suara.m4a');
  });
});

describe('R98 — Keyboard: preferensi & daftar non-teks diperluas', () => {
  it('type date/month/week/time/datetime-local kini non-teks (papan tak muncul untuk pemilih native)', () => {
    for (const t of ['date', 'month', 'week', 'time', 'datetime-local']) {
      expect(isTextEntryEl({ tagName: 'input', type: t })).toBe(false);
    }
    expect(isTextEntryEl({ tagName: 'input', type: 'text' })).toBe(true);
  });
  it('readKbdPref bawaan: normal & tidak apung', () => {
    const p = readKbdPref();
    expect(p.tinggi).toBe('normal');
    expect(p.apung).toBe(false);
  });
  const adaLS = typeof localStorage !== 'undefined';
  (adaLS ? it : it.skip)('writeKbdPref → readKbdPref putar-balik', () => {
    writeKbdPref({ tinggi: 'tinggi', apung: true });
    const p = readKbdPref();
    expect(p.tinggi).toBe('tinggi');
    expect(p.apung).toBe(true);
    writeKbdPref({ tinggi: 'normal', apung: false });
  });
});

it('R98 — versi aplikasi (R104: kini 2.98 — quicklook 1 dtk + zoom titik jari; R108: 3.01; R109: 3.02; R110: 3.03; R111: 3.04; R112: 3.05; R115: 3.06; R116: 3.07; R117: 3.08 — port OpenReel + unduh tanpa ZIP; R118: 3.09 — galeri per tanggal + pil nav naik; R119: 3.10 — galeri anti-kedip; R120: 3.11 — kepala lengket tabel/rincian + editor ringkas; R121: 3.12 — stiker, grid posisi, pratinjau musik; R122: 3.13 — animasi, transisi, bentuk; R123: 3.14 — karaoke, SRT, proyek, zoom)', () => { expect(APP_VERSION).toBe('3.14'); });
