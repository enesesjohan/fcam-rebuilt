// R118 — UJI GALERI PER TANGGAL + PIL NAV NAIK (permintaan pengguna 2026-12-10).
//  (1) Murni lib/dategroups: kunci hari lokal, jarak hari-kalender, label ramah
//      (Hari Ini/Kemarin/Kemarin Lusa/Minggu Lalu/Dua Minggu Lalu/Sebulan yang
//      lalu/bulan-tahun/Setahun yang lalu), tanggal detail "16 Oktober 2026",
//      dan pembangun grup tampilan Rincian.
//  (2) Struktur: VirtualGrid memuat kepala seksi (sectionKeyOf/sectionInfoOf)
//      + pil tanggal melayang (.vgpin) tanpa mengubah jalur kisi datar lama;
//      galeri memasang kunci/label; tampilan Rincian berkepala lengket; CSS
//      lengkap (kepala grup, chip, pil, bungkus kisi).
//  (3) Pil navigasi bawah dinaikkan (12→32px potret; 8→28px lanskap) + semua
//      offset pengikut (padding mentok-bawah, toast, chip papan-salin, banner
//      pasang-aplikasi) ikut naik — tak ada yang tertutup pil yang baru.
import { describe, expect, it } from 'vitest';
import { readFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import {
  VGRID_SEC_H,
} from '../src/components/VirtualGrid';
import {
  buildDayGroups, dayDistance, dayGroupInfo, dayKeyToTs, detailDayLabel,
  friendlyDayLabel, localDayKey, monthYearLabel,
} from '../src/lib/dategroups';

const src = (rel: string) => readFileSync(fileURLToPath(new URL(rel, import.meta.url)), 'utf8');
// Titik nol uji: 10 Desember 2026, siang (waktu lokal perangkat — bebas Zona).
const HARI = (y: number, m: number, d: number, jam = 12) => new Date(y, m - 1, d, jam).getTime();
const NOW = HARI(2026, 12, 10);

describe('R118 — kunci hari lokal & jarak hari (dategroups murni)', () => {
  it('localDayKey: format YYYY-MM-DD; jam berapa pun sehari = satu kunci', () => {
    expect(localDayKey(HARI(2026, 10, 16, 0))).toBe('2026-10-16');
    expect(localDayKey(HARI(2026, 10, 16, 23))).toBe('2026-10-16');
    expect(localDayKey(HARI(2026, 1, 2, 5))).toBe('2026-01-02');
  });

  it('localDayKey: tengah malam memisah hari (23:00 vs 00:01)', () => {
    expect(localDayKey(HARI(2026, 10, 16, 23))).not.toBe(localDayKey(HARI(2026, 10, 17, 0)));
    expect(localDayKey(HARI(2026, 10, 16, 23))).toBe('2026-10-16');
    expect(localDayKey(HARI(2026, 10, 17, 0))).toBe('2026-10-17');
  });

  it('dayKeyToTs: pulang ke hari yang sama (jarak 0) — kunci bisa dibalik', () => {
    expect(dayDistance(dayKeyToTs('2026-10-16'), NOW)).toBeGreaterThanOrEqual(0);
    expect(localDayKey(dayKeyToTs('2026-10-16'))).toBe('2026-10-16');
    expect(Number.isNaN(dayKeyToTs('bukan-tanggal'))).toBe(true); // masukan liar → NaN, bukan lemparan
  });

  it('dayDistance: jarak hari-kalender — kemarin=1, kemarin lusa=2, masa depan negatif', () => {
    expect(dayDistance(NOW, NOW)).toBe(0);
    expect(dayDistance(HARI(2026, 12, 9), NOW)).toBe(1);
    expect(dayDistance(HARI(2026, 12, 8), NOW)).toBe(2);
    expect(dayDistance(HARI(2026, 12, 11), NOW)).toBe(-1);
    // lintas bulan & tahun — murni kalender, bukan 24 jam
    expect(dayDistance(HARI(2026, 11, 30), NOW)).toBe(10);
    expect(dayDistance(HARI(2025, 12, 10), NOW)).toBe(365);
  });

  it('detailDayLabel & monthYearLabel: bahasa Indonesia penuh', () => {
    expect(detailDayLabel(HARI(2026, 10, 16))).toBe('16 Oktober 2026');
    expect(detailDayLabel(HARI(2026, 1, 2))).toBe('2 Januari 2026');
    expect(monthYearLabel(HARI(2026, 10, 16))).toBe('Oktober 2026');
    expect(monthYearLabel(HARI(2024, 12, 31))).toBe('Desember 2024');
  });
});

describe('R118 — label ramah grup hari (peta rentang)', () => {
  it('0=Hari Ini · 1=Kemarin · 2=Kemarin Lusa', () => {
    expect(friendlyDayLabel(NOW, NOW)).toBe('Hari Ini');
    expect(friendlyDayLabel(HARI(2026, 12, 9), NOW)).toBe('Kemarin');
    expect(friendlyDayLabel(HARI(2026, 12, 8), NOW)).toBe('Kemarin Lusa');
  });

  it('3..7=Minggu Lalu (tepat di tepi 3 dan 7)', () => {
    expect(friendlyDayLabel(HARI(2026, 12, 7), NOW)).toBe('Minggu Lalu');
    expect(friendlyDayLabel(HARI(2026, 12, 3), NOW)).toBe('Minggu Lalu');
  });

  it('8..14=Dua Minggu Lalu (tepat di tepi 8 dan 14)', () => {
    expect(friendlyDayLabel(HARI(2026, 12, 2), NOW)).toBe('Dua Minggu Lalu');
    expect(friendlyDayLabel(HARI(2026, 11, 26), NOW)).toBe('Dua Minggu Lalu');
  });

  it('15..29=Sebulan yang lalu (tepat di tepi 15 dan 28)', () => {
    expect(friendlyDayLabel(HARI(2026, 11, 25), NOW)).toBe('Sebulan yang lalu');
    expect(friendlyDayLabel(HARI(2026, 11, 12), NOW)).toBe('Sebulan yang lalu');
  });

  it('30..364 = bulan-tahun; 365..729=Setahun yang lalu; ≥730 = bulan-tahun', () => {
    expect(friendlyDayLabel(HARI(2026, 11, 10), NOW)).toBe('November 2026');
    expect(friendlyDayLabel(HARI(2025, 12, 10), NOW)).toBe('Setahun yang lalu');
    expect(friendlyDayLabel(HARI(2024, 12, 10), NOW)).toBe('Desember 2024');
  });

  it('masa depan (jam perangkat salah): jujur tampilkan tanggal detail', () => {
    expect(friendlyDayLabel(HARI(2026, 12, 11), NOW)).toBe('11 Desember 2026');
    expect(friendlyDayLabel(HARI(2027, 3, 1), NOW)).toBe('1 Maret 2027');
  });

  it('dayGroupInfo: kunci + label + detail lengkap satu panggilan', () => {
    const g = dayGroupInfo(HARI(2026, 10, 16), NOW);
    expect(g.key).toBe('2026-10-16');
    expect(g.label).toBe('Oktober 2026'); // 55 hari → label bulan-tahun
    expect(g.detail).toBe('16 Oktober 2026');
  });
});

describe('R118 — buildDayGroups (tampilan Rincian)', () => {
  it('kosong → kosong; satu hari → satu grup', () => {
    expect(buildDayGroups([], () => 0, NOW)).toEqual([]);
    const g = buildDayGroups([{ t: HARI(2026, 10, 16, 8) }], (x) => x.t, NOW);
    expect(g).toHaveLength(1);
    expect(g[0].items).toHaveLength(1);
    expect(g[0].key).toBe('2026-10-16');
  });

  it('sehari penuh = satu grup; urutan & anggota terjaga', () => {
    const items = [HARI(2026, 10, 16, 7), HARI(2026, 10, 16, 9), HARI(2026, 10, 16, 21)].map((t) => ({ t }));
    const g = buildDayGroups(items, (x) => x.t, NOW);
    expect(g).toHaveLength(1);
    expect(g[0].items.map((x) => x.t)).toEqual(items.map((x) => x.t));
  });

  it('hari berlainan → grup terpisah mengikuti urutan masukan (termasuk terbaru-dulu)', () => {
    const items = [{ t: HARI(2026, 12, 10) }, { t: HARI(2026, 12, 9) }, { t: HARI(2026, 12, 9, 20) }, { t: HARI(2026, 10, 16) }];
    const g = buildDayGroups(items, (x) => x.t, NOW);
    expect(g.map((x) => x.key)).toEqual(['2026-12-10', '2026-12-09', '2026-10-16']);
    expect(g.map((x) => x.items.length)).toEqual([1, 2, 1]);
    expect(g.map((x) => x.label)).toEqual(['Hari Ini', 'Kemarin', 'Oktober 2026']);
  });
});

describe('R118 — struktur: VirtualGrid + galeri + CSS', () => {
  it('VirtualGrid: prop seksi (sectionKeyOf/sectionInfoOf) + kepala .vgsec/.dayhead/.daychip', () => {
    const vg = src('../src/components/VirtualGrid.tsx');
    for (const m of ['sectionKeyOf', 'sectionInfoOf', 'VGRID_SEC_H', 'vgsec', 'dayhead', 'daychip']) {
      expect(vg, `penanda hilang: ${m}`).toContain(m);
    }
    expect(VGRID_SEC_H).toBeGreaterThanOrEqual(36); // ruang cukup label+chip
    expect(VGRID_SEC_H).toBeLessThanOrEqual(64);
  });

  it('VirtualGrid: pil tanggal melayang .vgpin — terpaku, bukan tergulir; tanpa seksi = kisi datar lama', () => {
    const vg = src('../src/components/VirtualGrid.tsx');
    expect(vg).toContain('vgridwrap');
    expect(vg).toContain('vgpin');
    expect(vg).toContain('vgpin-d');
    expect(vg).toContain("kind: 'cells'");
    expect(vg).toContain("kind: 'head'");
    expect(vg).toContain("hit.kind === 'cells'"); // pil hanya dari baris sel
  });

  it('galeri: grup aktif hanya saat urutan waktu ambil; kunci/label terpasang di kisi & Rincian', () => {
    const g = src('../src/screens/GalleryScreen.tsx');
    for (const m of [
      "const grouped = sortKey === 'captured' && !smartLive",
      'sectionKeyOf={grouped ? secKeyOf : undefined}',
      'sectionInfoOf={grouped ? secInfoOf : undefined}',
      'const secKeyOf = useCallback',
      'const detailGroups = useMemo(',
      'dayhead-row',
      'buildDayGroups(',
    ]) {
      expect(g, `penanda hilang: ${m}`).toContain(m);
    }
  });

  it('CSS: kepala grup + chip + pil tanggal + bungkus kisi lengkap', () => {
    const css = src('../src/styles/app.css');
    for (const m of [
      '.vgridwrap { position: relative;',
      '.vgsec { position: absolute;',
      '.dayhead { display: inline-flex;',
      '.daychip { font-size:',
      '.vgpin { position: absolute;',
      '.dayhead-row { position: sticky;',
    ]) {
      expect(css, `gaya hilang: ${m}`).toContain(m);
    }
  });

  it('pil navigasi bawah NAIK: potret 12→32px; lanskap 8→28px; pengikut ikut naik', () => {
    const css = src('../src/styles/app.css');
    expect(css).toContain('.bnav { position: fixed; left: 14px; right: 14px; bottom: calc(32px + var(--safe-b));');
    expect(css).toContain('.bnav { min-height: var(--bnav-h); padding: 3px 8px; bottom: calc(28px + var(--safe-b)); }');
    expect(css).toContain('padding-bottom: calc(var(--bnav-h) + 54px + var(--safe-b));'); // jarak mentok-bawah
    expect(css).toContain('.toast-wrap { bottom: calc(var(--bnav-h, 62px) + 58px + var(--safe-b)); }');
    expect(css).toContain('.r23-clipchip { bottom: calc(var(--bnav-h, 62px) + 124px + var(--safe-b, 0px)); }');
    expect(css).toContain('.pwabanner { position: fixed; left: 14px; right: 14px; bottom: calc(var(--bnav-h, 62px) + 58px + var(--safe-b));');
  });

  it('versi naik: paket 3.0.5 · APP 3.14 · SW tetap v37 (R123: karaoke, SRT, proyek, zoom)', () => {
    expect(src('../package.json')).toContain('"version": "3.0.5"');
    expect(src('../src/lib/settings.ts')).toContain("APP_VERSION = '3.14'");
    expect(src('../public/sw.js')).toContain("const VERSION = 'v37'");
  });
});
