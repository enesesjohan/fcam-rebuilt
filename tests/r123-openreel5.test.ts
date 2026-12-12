// R123 — UJI PORT OPENREEL PASS 5 + PERINGKAS UI. Permintaan pengguna
// 2026-12-12: "pelajari dan ambil lagi fiturnya dan tambah lagi fitur video
// editornya dan kamu peringkas lagi UI nya" — yang diambil dari OpenReel
// (github.com/Augani/openreel-video) yang belum ada di vedit:
//   (1) MURNI: parseSrt — impor SRT (blok indeks/panah, koma ATAU titik
//       desimal, CRLF/BOM, tag dibuang, klem durasi, min jendela, maks 40,
//       sampah → kosong tanpa melempar).
//   (2) MURNI: veKaraokeWord/veKaraokeCount — kata aktif karaoke mengikuti
//       waktu (0..n-1, -1 bila bukan karaoke/luar jendela/NaN).
//   (3) MURNI: animasi Elastis & Glitch — identitas SETELAH jendela 0,5 dtk
//       (glitch dx=0 persis; deterministik per t), daftar jadi 8.
//   (4) VALIDASI: medan baru opsional (zoom 1..2.5, karaoke boolean pada
//       takarir) — data lama sah; nilai asing ditolak.
//   (5) STRUKTUR: overlay (veBgFill/gradasi/zoom/geser/lingkar/karaoke),
//       UI (tab Klip/Warna/Efek, zoom chips, panel Takarir + SRT + karaoke,
//       ULANGI, simpan/buka proyek, latar gradasi), CSS (ve-tab/ve-srt/
//       ve-grad).
//   (6) REGRESI: timeline default tanpa medan baru tetap sah; kontrak v1
//       tak bertambah medan wajib; jangkar lama utuh.
import { describe, expect, it } from 'vitest';
import { readFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { APP_VERSION } from '../src/lib/settings';
import {
  defaultVeditTimeline, overlaysAt, validateVeditTimeline, veditOutSec,
  VEDIT_ANIMS, VEDIT_ANIM_SEC, VEDIT_FX, VEDIT_SHAPES, VEDIT_TRANS, VEDIT_TRANS_SEC,
  parseSrt, veAnimState, veKaraokeCount, veKaraokeWord,
  type VeditText,
} from '../shared/vedit';

const src = (rel: string) => readFileSync(fileURLToPath(new URL(rel, import.meta.url)), 'utf8');

const TL = () => defaultVeditTimeline('src-1', 30, 'OCAMI');
const TX = (over: Partial<VeditText> = {}): VeditText => ({
  id: 't1', text: 'Halo sekolah', pos: 'bc', size: 0.07, color: '#ffffff', from: 5, to: 10, ...over,
});

describe('R123 — parseSrt (murni: port "SRT import" OpenReel)', () => {
  it('dua blok standar terbaca: waktu koma, indeks dibuang, teks utuh', () => {
    const r = parseSrt('1\n00:00:01,000 --> 00:00:03,500\nHalo semuanya\n\n2\n00:00:04,000 --> 00:00:06,000\nSelamat datang\n', 30);
    expect(r).toEqual([
      { text: 'Halo semuanya', from: 1, to: 3.5 },
      { text: 'Selamat datang', from: 4, to: 6 },
    ]);
  });

  it('toleran: titik desimal, CRLF, BOM, tanpa indeks, tag dibuang', () => {
    const r = parseSrt('\uFEFF00:00:01.250 --> 00:00:02.750\r\n<i>bismillah</i> mulai\r\n\r\n00:00:03.000 --> 00:00:04.000\r\ntes kedua\r\n', 30);
    expect(r).toEqual([
      { text: 'bismillah mulai', from: 1.25, to: 2.75 },
      { text: 'tes kedua', from: 3, to: 4 },
    ]);
  });

  it('sampah & string kosong → daftar kosong; tak pernah melempar', () => {
    expect(parseSrt('', 30)).toEqual([]);
    expect(parseSrt(null, 30)).toEqual([]);
    expect(parseSrt(123, 30)).toEqual([]);
    expect(parseSrt('bukan srt sama sekali\nbaris kedua', 30)).toEqual([]);
    expect(parseSrt('1\nbukan --> waktu\n00:00:99,000 --> 00:00:99,500\nx', 30)).toEqual([]);
  });

  it('diklem ke durasi sumber; jendela sekejap dipanjangkan 0,3 dtk; maks 40 butir', () => {
    // akhir melewati durasi → diklem ke 30
    const r = parseSrt('00:00:29,000 --> 00:00:59,000\nujung\n', 30);
    expect(r).toEqual([{ text: 'ujung', from: 29, to: 30 }]);
    // jendela 0,1 dtk → DIPANJANGKAN ke 0,3 dtk (minimal terbaca), bukan dibuang
    expect(parseSrt('00:00:05,000 --> 00:00:05,100\nsekejap\n', 30)).toEqual([{ text: 'sekejap', from: 5, to: 5.3 }]);
    // 45 blok valid → hanya 40 pertama
    const fmt = (sec: number) => {
      const h = Math.floor(sec / 3600), m = Math.floor((sec % 3600) / 60);
      const s = Math.floor(sec % 60), ms = Math.round((sec - Math.floor(sec)) * 1000);
      return `${String(h).padStart(2, '0')}:${String(m).padStart(2, '0')}:${String(s).padStart(2, '0')},${String(ms).padStart(3, '0')}`;
    };
    const many = Array.from({ length: 45 }, (_, i) =>
      `${i + 1}\n${fmt(i * 0.5)} --> ${fmt(i * 0.5 + 0.4)}\nkata ${i}\n`).join('\n\n');
    const got = parseSrt(many, 30);
    expect(got).toHaveLength(40);
    expect(got[0]).toEqual({ text: 'kata 0', from: 0, to: 0.4 });
    expect(got[39]).toEqual({ text: 'kata 39', from: 19.5, to: 19.9 });
    // teks kosong (hanya tag) → dibuang
    expect(parseSrt('1\n00:00:01,000 --> 00:00:02,000\n<i></i>\n', 30)).toEqual([]);
  });
});

describe('R123 — karaoke (murni: port "karaoke-style subtitles" OpenReel)', () => {
  const cp = { text: 'satu dua tiga empat', from: 5, to: 10, karaoke: true as const };

  it('kata aktif maju seiring waktu; terakhir bertahan sampai ujung', () => {
    expect(veKaraokeWord(cp, 5.0)).toBe(0);                    // kata pertama sejak awal
    expect(veKaraokeWord(cp, 6.2)).toBeLessThanOrEqual(1);      // ± kata kedua
    expect(veKaraokeWord(cp, 7.6)).toBeGreaterThanOrEqual(2);    // paruh kedua
    expect(veKaraokeWord(cp, 9.999)).toBe(3);                    // kata terakhir
    // monoton tak melompat mundur
    let last = -1;
    for (let t = 5; t < 10; t += 0.25) {
      const k = veKaraokeWord(cp, t);
      expect(k).toBeGreaterThanOrEqual(last);
      last = k;
    }
  });

  it('bukan karaoke / luar jendela / masukan liar → -1', () => {
    expect(veKaraokeWord({ ...cp, karaoke: false }, 6)).toBe(-1);
    expect(veKaraokeWord(cp, 4.9)).toBe(-1);
    expect(veKaraokeWord(cp, 10)).toBe(-1);
    expect(veKaraokeWord(cp, Number.NaN)).toBe(-1);
  });

  it('veKaraokeCount — spasi memisah; kosong tetap 1 (aman)', () => {
    expect(veKaraokeCount('satu dua tiga')).toBe(3);
    expect(veKaraokeCount('  bismillah  ')).toBe(1);
    expect(veKaraokeCount('')).toBe(1);
    expect(veKaraokeCount(String(null))).toBe(1); // 'null' = satu kata
  });
});

describe('R123 — animasi Elastis & Glitch (murni)', () => {
  it('8 animasi terdaftar; semua identitas SETELAH jendela 0,5 dtk', () => {
    expect(VEDIT_ANIMS.map((a) => a.key)).toEqual(['pop', 'naik', 'samping', 'fade', 'ketik', 'mantul', 'elastis', 'glitch']);
    expect(VEDIT_ANIM_SEC).toBe(0.5);
    for (const a of VEDIT_ANIMS.map((x) => x.key)) {
      const st = veAnimState(TX({ anim: a }), 5 + VEDIT_ANIM_SEC + 1);
      expect(st.scale, `${a} scale`).toBeCloseTo(1, 5);
      expect(st.dx, `${a} dx`).toBeCloseTo(0, 5);
      expect(st.dy, `${a} dy`).toBeCloseTo(0, 5);
      expect(st.alpha, `${a} alpha`).toBe(1);
    }
  });

  it('elastis: mulai kecil, sempat melewati 1 (overshoot), diam tepat 1', () => {
    const e0 = veAnimState(TX({ anim: 'elastis' }), 5.02);
    expect(e0.scale).toBeLessThan(0.75);
    let over = false;
    for (let t = 5; t <= 5.5; t += 0.02) if (veAnimState(TX({ anim: 'elastis' }), t).scale > 1.01) over = true;
    expect(over).toBe(true); // easeOutElastic menembus 1 sebelum tenang
    expect(veAnimState(TX({ anim: 'elastis' }), 5.5).scale).toBe(1); // p klem 1 → tepat 1
  });

  it('glitch: getar terbatas, DETERMINISTIK per t, dan persis 0 di akhir jendela', () => {
    const mid = veAnimState(TX({ anim: 'glitch' }), 5.12);
    expect(Math.abs(mid.dx)).toBeGreaterThan(0); // awal animasi pasti bergetar
    expect(Math.abs(mid.dx)).toBeLessThanOrEqual(0.035 + 1e-9);
    // deterministik: t sama → hasil sama (pratinjau == hasil)
    expect(veAnimState(TX({ anim: 'glitch' }), 5.1234).dx)
      .toBe(veAnimState(TX({ anim: 'glitch' }), 5.1234).dx);
    expect(veAnimState(TX({ anim: 'glitch' }), 5.5).dx).toBe(0);
    expect(veAnimState(TX({ anim: 'glitch' }), 9).dx).toBe(0);
  });
});

describe('R123 — validasi medan baru (opsional; data lama sah)', () => {
  it('timeline default TANPA medan R123 — dan tetap sah', () => {
    const tl = TL();
    expect(validateVeditTimeline(tl, 30).ok).toBe(true);
    expect(tl.zoom).toBeUndefined();
    expect(tl.captions).toEqual([]);
  });

  it('zoom 1..2.5 sah; di luar rentang / jenis salah ditolak', () => {
    const bad = (over: Record<string, unknown>) => validateVeditTimeline({ ...TL(), ...over }, 30).ok === false;
    expect(validateVeditTimeline({ ...TL(), zoom: 1.25 }, 30).ok).toBe(true);
    expect(validateVeditTimeline({ ...TL(), zoom: 2.5 }, 30).ok).toBe(true);
    expect(bad({ zoom: 3 })).toBe(true);
    expect(bad({ zoom: 0.5 })).toBe(true);
    expect(bad({ zoom: 'besar' as never })).toBe(true);
  });

  it('karaoke takarir: boolean sah; jenis lain ditolak; data lama sah', () => {
    const caps = [{ id: 'c1', text: 'Halo', from: 1, to: 3, karaoke: true }];
    expect(validateVeditTimeline({ ...TL(), captions: caps }, 30).ok).toBe(true);
    const bad = [{ id: 'c1', text: 'Halo', from: 1, to: 3, karaoke: 'ya' as never }];
    expect(validateVeditTimeline({ ...TL(), captions: bad }, 30).ok).toBe(false);
    const lama = [{ id: 'c1', text: 'Halo', from: 1, to: 3 }];
    expect(validateVeditTimeline({ ...TL(), captions: lama }, 30).ok).toBe(true);
  });

  it('5 kunci transisi terdaftar (Gelap/Terang/Sapu/Geser/Lingkar) + animasi 8', () => {
    expect(VEDIT_TRANS.map((x) => x.key)).toEqual(['gelap', 'terang', 'sapu', 'geser', 'lingkar']);
    expect(VEDIT_TRANS_SEC).toBe(0.6);
    expect(validateVeditTimeline({ ...TL(), transIn: 'geser', transOut: 'lingkar' }, 30).ok).toBe(true);
    expect(validateVeditTimeline({ ...TL(), transIn: 'kilat' as never }, 30).ok).toBe(false);
  });
});

describe('R123 — struktur mesin & UI (berkas)', () => {
  it('kontrak: parseSrt + karaoke + zoom diekspor murni; anim elastis/glitch di mesin murni', () => {
    const s = src('../shared/vedit.ts');
    for (const m of ['export function parseSrt', 'export function veKaraokeWord', 'export function veKaraokeCount', 'zoom?: number', 'karaoke?: boolean', "case 'elastis'", "case 'glitch'"]) {
      expect(s, `penanda hilang: ${m}`).toContain(m);
    }
  });

  it('overlay: zoom digunakan di k; gradasi + karaoke + transisi baru dilukis', () => {
    const o = src('../src/lib/vedit-overlay.ts');
    for (const m of ['VEDIT_BG_GRADS', 'export function veBgFill', 'veBgFill(ctx, dims', '* zoom',
      'veKaraokeWord(cap, t)', "'#ffe066'", "tr.kind === 'geser'", "tr.kind === 'lingkar'"]) {
      expect(o, `penanda hilang: ${m}`).toContain(m);
    }
    // jangkar lama utuh (r122)
    expect(o).toContain('veAnimState(tx, t)');
    expect(o).toContain('drawTransCover(ctx, dims, veTransAmount(tl, t));');
    expect(o).toContain('if (!sticker && tx.bg) {');
  });

  it('UI: tab Klip/Warna/Efek + zoom + panel Takarir (SRT + karaoke) + ulangi + proyek', () => {
    const c = src('../src/components/VeditStudio.tsx');
    for (const m of ['ve-tabs', 'role="tab"', 'aria-label="Bagian suntingan klip"', 'EXPORT_ZOOMS', 'aria-label="Zoom video"',
      '{ k: \'takarir\' }', 'Impor SRT', 've-srt', 'doSrtImport', 'aria-label="Gaya takarir"', 'Karaoke',
      'Redo2', 'redoRef', 'saveProject', 'openProject', 'ocami-vedit', 'Buka proyek', 'g-biru', 'g-senja',
      'badges.push(`${tl.zoom}×`)']) {
      expect(c, `penanda hilang: ${m}`).toContain(m);
    }
    // jangkar lama utuh (r110-r122)
    for (const m of ['ve-fstrip', 've-play', 've-add', 've-quick', 've-tb-i', 've-tb-t', 've-stkgrid',
      've-pos3', 'dupText', 'dupCaption', 've-badges', 'EXPORT_BGS', 'outBg: expBg',
      'Transisi masuk', 'Efek layar', 'Putar &amp; balik', 'Balik ↔', 'Musik latar']) {
      expect(c, `jangkar lama hilang: ${m}`).toContain(m);
    }
  });

  it('CSS: tab + textarea SRT + titik gradasi', () => {
    const css = src('../src/styles/app.css');
    for (const m of ['.ve-tabs {', '.ve-tab {', '.ve-tab.on', '.ve-srt {', '.ve-grad {']) {
      expect(css, `penanda hilang: ${m}`).toContain(m);
    }
  });
});

describe('R123 — regresi kontrak v1', () => {
  it('medan baru opsional: overlaysAt/veditOutSec tak tersentuh untuk data lama', () => {
    const tl = TL();
    expect(overlaysAt(tl, 1)).toEqual({ texts: [], captions: [], shapes: [] });
    expect(veditOutSec(tl)).toBe(30);
    expect(validateVeditTimeline({ ...tl, zoom: 1.25, speed: 1.5 }, 30).ok).toBe(true);
    expect(veditOutSec({ ...tl, speed: 1.5, zoom: 2 })).toBe(20); // zoom TIDAK mengubah durasi
  });

  it('versi naik: APP 3.14, paket 3.0.5, service worker v37', () => {
    expect(APP_VERSION).toBe('3.14');
    expect(JSON.parse(src('../package.json')).version).toBe('3.0.5');
    expect(src('../public/sw.js')).toContain("const VERSION = 'v37'");
  });
});
