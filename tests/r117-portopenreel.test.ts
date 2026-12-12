// R117 — UJI PORT FITUR OPENREEL KE EDITOR HP + GALERI TANPA-ZIP + POSISI CEKLIS.
// (1) KONTRAK timeline v1 + medan opsional baru (speed/vol/adjust/bg/fade):
//     data lama TETAP sah (tanpa migrasi), data baru diperiksa bantunya —
//     murni di shared/vedit.ts, bisa diuji tanpa DOM.
// (2) Helper murni port OpenReel: veAdjustCss (color grading lite) dan
//     textBgPad di vedit-overlay; veditOutSec (durasi hasil ÷ kecepatan).
// (3) Unduh banyak TANPA ZIP (photos.ts): uniqueExportName bebas tabrakan;
//     deteksi File System Access; jalur sekuensial + jalur folder.
// (4) Struktur: panel & chip Studio memuat kecepatan/volume/penyesuai warna/
//     preset ekspor; lembar pilih cara unduh galeri berisi EDUKASI izin
//     peramban + dua jalur; ceklis seleksi pindah ke kanan-atas.
import { describe, expect, it } from 'vitest';
import { readFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import {
  VEDIT_SPEEDS, defaultVeditTimeline, validateVeditTimeline, veditOutSec,
} from '../shared/vedit';
import { textBgPad, veAdjustCss, veditFilterSupported } from '../src/lib/vedit-overlay';
import { uniqueExportName } from '../src/lib/photos';

const src = (rel: string) => readFileSync(fileURLToPath(new URL(rel, import.meta.url)), 'utf8');

describe('R117 — kontrak v1 + medan opsional port OpenReel', () => {
  it('timeline lama (tanpa medan baru) tetap lolos validasi — tanpa migrasi', () => {
    const tl = defaultVeditTimeline('src-1', 30, 'OCAMI');
    expect(validateVeditTimeline(tl, 30).ok).toBe(true);
    expect('speed' in tl).toBe(false); // medan baru opsional — bawaan tak menulisnya
    expect(tl.speed).toBeUndefined();
    expect(tl.vol).toBeUndefined();
    expect(tl.adjust).toBeUndefined();
  });

  it('speed sah 0.25..2 lolos; di luar rentang ditolak', () => {
    const tl = defaultVeditTimeline('src-1', 30, 'OCAMI');
    expect(validateVeditTimeline({ ...tl, speed: 0.25 }, 30).ok).toBe(true);
    expect(validateVeditTimeline({ ...tl, speed: 2 }, 30).ok).toBe(true);
    expect(validateVeditTimeline({ ...tl, speed: 3 }, 30).ok).toBe(false);
    expect(validateVeditTimeline({ ...tl, speed: 0 }, 30).ok).toBe(false);
  });

  it('vol 0..1 dan adjust -0.5..0.5 diperiksa bantunya', () => {
    const tl = defaultVeditTimeline('src-1', 30, 'OCAMI');
    expect(validateVeditTimeline({ ...tl, vol: 0 }, 30).ok).toBe(true);
    expect(validateVeditTimeline({ ...tl, vol: 1.5 }, 30).ok).toBe(false);
    expect(validateVeditTimeline({ ...tl, adjust: { bright: 0.5, contrast: -0.5, sat: 0 } }, 30).ok).toBe(true);
    expect(validateVeditTimeline({ ...tl, adjust: { bright: 0.9, contrast: 0, sat: 0 } }, 30).ok).toBe(false);
    expect(validateVeditTimeline({ ...tl, adjust: { bright: 0, contrast: 'x' as unknown as number, sat: 0 } }, 30).ok).toBe(false);
  });

  it('teks: bg #rrggbb opsional sah; bukan hex ditolak', () => {
    const tl = defaultVeditTimeline('src-1', 30, 'OCAMI');
    const t = { ...tl, texts: [{ id: 't1', text: 'Halo', pos: 'bc' as const, size: 0.07, color: '#ffffff', from: 0, to: 5, bg: '#ffcc00' }] };
    expect(validateVeditTimeline(t, 30).ok).toBe(true);
    const bad = { ...tl, texts: [{ id: 't1', text: 'Halo', pos: 'bc' as const, size: 0.07, color: '#ffffff', from: 0, to: 5, bg: 'kuning' }] };
    expect(validateVeditTimeline(bad, 30).ok).toBe(false);
  });

  it('musik: fade opsional boolean — salah jenis ditolak', () => {
    const tl = defaultVeditTimeline('src-1', 30, 'OCAMI');
    const m = { name: 'lagu.mp3', photoId: 'au-1', volume: 0.7, duck: true, fade: true };
    expect(validateVeditTimeline({ ...tl, music: m }, 30).ok).toBe(true);
    const bad = { ...tl, music: { ...m, fade: 'yes' as unknown as boolean } };
    expect(validateVeditTimeline(bad, 30).ok).toBe(false);
  });

  it('veditOutSec: jendela trim ÷ kecepatan; tanpa speed = jendela penuh', () => {
    const tl = defaultVeditTimeline('src-1', 30, 'OCAMI'); // trim 0..30
    expect(veditOutSec(tl)).toBe(30);
    expect(veditOutSec({ ...tl, speed: 2 })).toBe(15);
    expect(veditOutSec({ ...tl, speed: 0.25 })).toBe(120);
    expect(veditOutSec({ ...tl, speed: 0 })).toBe(30); // masukan liar ditelan → 1x
    expect(veditOutSec({ ...tl, speed: Number.NaN })).toBe(30);
  });

  it('VEDIT_SPEEDS: rentang 0.25..2, naik monoton, memuat 1', () => {
    expect(VEDIT_SPEEDS[0]).toBe(0.25);
    expect(VEDIT_SPEEDS[VEDIT_SPEEDS.length - 1]).toBe(2);
    expect(VEDIT_SPEEDS).toContain(1);
    for (let i = 1; i < VEDIT_SPEEDS.length; i++) expect(VEDIT_SPEEDS[i]! > VEDIT_SPEEDS[i - 1]!).toBe(true);
  });
});

describe('R117 — helper murni port OpenReel (vedit-overlay)', () => {
  it('veAdjustCss: kosong/netral → tanpa biaya; tiap sumbu dipetakan 0.5..1.5', () => {
    expect(veAdjustCss(undefined)).toBe('');
    expect(veAdjustCss(null)).toBe('');
    expect(veAdjustCss({ bright: 0, contrast: 0, sat: 0 })).toBe('');
    expect(veAdjustCss({ bright: 0.5, contrast: 0, sat: 0 })).toContain('brightness(1.500)');
    expect(veAdjustCss({ bright: 0, contrast: -0.5, sat: 0 })).toContain('contrast(0.500)');
    expect(veAdjustCss({ bright: 0, contrast: 0, sat: 0.25 })).toContain('saturate(1.250)');
  });

  it('veAdjustCss: masukan liar diklem, tak pernah melempar', () => {
    const a = veAdjustCss({ bright: 99 as unknown as number, contrast: -99 as unknown as number, sat: Number.NaN });
    expect(a).toContain('brightness(1.500)');
    expect(a).toContain('contrast(0.500)');
    expect(a).toContain('saturate(1.000)');
  });

  it('textBgPad: bantalan positif relatif ukuran font', () => {
    const p = textBgPad(50);
    expect(p.px).toBeGreaterThan(0);
    expect(p.py).toBeGreaterThan(0);
    expect(textBgPad(50).px).toBeGreaterThanOrEqual(textBgPad(20).px);
  });

  it('veditFilterSupported: diuji aman tanpa DOM (node → false, bukan lemparan)', () => {
    expect(typeof veditFilterSupported).toBe('function');
    expect(typeof veditFilterSupported()).toBe('boolean'); // tak boleh melempar di node
  });
});

describe('R117 — unduh banyak tanpa ZIP (photos.ts)', () => {
  it('uniqueExportName: nama bebas tabrakan; huruf besar-kecil dianggap sama', () => {
    const used = new Set<string>();
    expect(uniqueExportName(used, 'a.jpg')).toBe('a.jpg');
    expect(uniqueExportName(used, 'a.jpg')).toBe('a_2.jpg');
    expect(uniqueExportName(used, 'A.JPG')).toBe('A_3.JPG');
    expect(uniqueExportName(used, 'b.mp4')).toBe('b.mp4');
    expect(used.size).toBe(4);
  });

  it('uniqueExportName: nama tanpa ekstensi tetap aman', () => {
    const used = new Set<string>(['catatan']);
    expect(uniqueExportName(used, 'catatan')).toBe('catatan_2');
  });

  it('sumber menyediakan dua jalur: folder (File System Access) & unduhan beruntun', () => {
    const c = src('../src/lib/photos.ts');
    expect(c).toContain('showDirectoryPicker');
    expect(c).toContain('exportSelectedFiles');
    expect(c).toContain('pickExportDir');
    expect(c).toContain('bulkSaveSupported');
    expect(c).toContain('createWritable'); // tulis langsung ke folder pilihan
  });
});

describe('R117 — struktur Studio & galeri (berkas)', () => {
  it('VeditStudio: panel klip memuat kecepatan, volume, penyesuai warna, latar teks, fade, preset', () => {
    const c = src('../src/components/VeditStudio.tsx');
    for (const m of ['VEDIT_SPEEDS', 've-spd', 'Kecepatan', 'Volume suara asli', 'Penyesuai warna',
      'Latar teks', 'Tanpa latar', 'Pudarkan musik di awal & akhir', 'EXPORT_PRESETS', 'veditOutSec',
      'playbackRate', 'Hemat 480p', 'Tajam 1080p']) {
      expect(c, `penanda hilang: ${m}`).toContain(m);
    }
  });

  it('mesin render menerapkan speed/pitch/volume/fade/preset — pratinjau & hasil satu jalur', () => {
    const k = src('../src/lib/vedit-client.ts');
    for (const m of ['preservesPitch', 'playbackRate = speed', 'outMaxDim', 'outBps', 'linearRampToValueAtTime']) {
      expect(k, `penanda hilang: ${m}`).toContain(m);
    }
    expect(src('../src/lib/vedit-overlay.ts')).toContain('veAdjustCss');
    expect(src('../src/lib/vedit-render.ts')).toContain('outMaxDim'); // dispatcher meneruskan preset
  });

  it('galeri: lembar pilih cara unduh — edukasi izin peramban + ZIP tetap tersedia', () => {
    const g = src('../src/screens/GalleryScreen.tsx');
    for (const m of ['expPick', 'doExportSelFiles', 'doExportSelZip', 'Berkas terpisah (tanpa ZIP)',
      'Izinkan situs ini mengunduh beberapa berkas', 'Satu berkas ZIP', 'pickExportDir']) {
      expect(g, `penanda hilang: ${m}`).toContain(m);
    }
  });

  it('ceklis seleksi: pindah ke kanan-atas (CSS) & lencana Aa mengalah saat mode pilih', () => {
    const css = src('../src/styles/app.css');
    expect(css).toContain('.selcheck { position: absolute; top: 6px; right: 6px;');
    const g = src('../src/screens/GalleryScreen.tsx');
    expect(g).toContain("{ocr && !selMode && <span className=\"ocrmark\"");
    expect(g).toContain('className={`selcheck'); // ceklis tetap dipakai di sel & detail row
  });

  it('gaya baru ada: chip kecepatan/preset + lembar pilih cara unduh', () => {
    const css = src('../src/styles/app.css');
    for (const m of ['.ve-spd', '.ve-spd-b', '.expm', '.expm-edu', '.expm-btns']) {
      expect(css, `gaya hilang: ${m}`).toContain(m);
    }
  });

  it('versi naik: paket 3.0.5 · APP 3.14 · SW tetap v37 (R123: karaoke, SRT, proyek, zoom)', () => {
    expect(src('../package.json')).toContain('"version": "3.0.5"');
    expect(src('../src/lib/settings.ts')).toContain("APP_VERSION = '3.14'");
    expect(src('../public/sw.js')).toContain("const VERSION = 'v37'");
  });
});
