// R121 — UJI SEMPURNAKAN EDITOR PASS 3 (stiker, grid posisi, pratinjau musik).
// (1) MURNI: isEmojiOnly (Extended_Pictographic, ZWJ, VS16, keycap) — semua
//     VEDIT_STICKERS WAJIB lolos; campuran huruf/emoji ditolak; panjang > 12
//     ditolak. Rentang ukuran naik 0.14 → 0.20 (VEDIT_TEXT_SIZE_*): 0.20 sah,
//     0.21 ditolak, data lama (0.07 bawaan) tetap sah — melonggarkan, bukan
//     memindahkan pagar.
// (2) STRUKTUR mesin: overlay melukis stiker TANPA outline/latar (isEmojiOnly
//     dipakai di drawVeditFrame); render memutar musik LOOP (ms.loop = true).
// (3) STRUKTUR UI: panel Stiker (VEDIT_STICKERS + addSticker + ve-stkgrid),
//     grid posisi 3×3 menggantikan <select> mentah, chip warna cepat, tombol
//     Duplikat, PRATINJAU MUSIK (<audio> + musPos + sinkron putar/jeda/seek),
//     volume WYSIWYG (v.volume mengikuti tl.vol × duck), lencana panggung,
//     pratinjau mini saringan (fthumb + veFilterCss).
// (4) REGRESI: timeline lama tetap sah; kontrak v1 tak bertambah medan wajib.
import { describe, expect, it } from 'vitest';
import { readFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { APP_VERSION } from '../src/lib/settings';
import {
  VEDIT_STICKERS, VEDIT_TEXT_SIZE_MAX, VEDIT_TEXT_SIZE_MIN, VEDIT_TEXT_POS,
  defaultVeditTimeline, isEmojiOnly, validateVeditTimeline,
} from '../shared/vedit';

const src = (rel: string) => readFileSync(fileURLToPath(new URL(rel, import.meta.url)), 'utf8');

describe('R121 — isEmojiOnly (murni)', () => {
  it('SEMUA stiker di VEDIT_STICKERS lolos isEmojiOnly', () => {
    expect(VEDIT_STICKERS.length).toBeGreaterThanOrEqual(16);
    expect(new Set(VEDIT_STICKERS).size).toBe(VEDIT_STICKERS.length); // tak ada kembar
    for (const e of VEDIT_STICKERS) expect(isEmojiOnly(e), `stiker bukan emoji murni: ${e}`).toBe(true);
  });

  it('gabungan beberapa emoji tetap stiker; campuran huruf/angka ditolak', () => {
    expect(isEmojiOnly('⭐✨')).toBe(true);
    expect(isEmojiOnly('Halo')).toBe(false);
    expect(isEmojiOnly('a⭐')).toBe(false);
    expect(isEmojiOnly('⭐b')).toBe(false);
    expect(isEmojiOnly('')).toBe(false);
    expect(isEmojiOnly('⭐ 1')).toBe(false); // angka/spasi = teks, bukan stiker
  });

  it('string terlalu panjang ditolak tanpa melempar; masukan liar ditelan', () => {
    expect(isEmojiOnly('⭐'.repeat(7))).toBe(true);   // masih wajar (<= 12)
    expect(isEmojiOnly('⭐'.repeat(13))).toBe(false); // > 12 → bukan stiker
    expect(isEmojiOnly(null as unknown as string)).toBe(false);
    expect(isEmojiOnly(undefined as unknown as string)).toBe(false);
    expect(isEmojiOnly(42 as unknown as string)).toBe(false);
  });
});

describe('R121 — rentang ukuran stiker besar (murni)', () => {
  it('VEDIT_TEXT_SIZE_* = 0.03..0.20; 0.20 sah, 0.21 ditolak', () => {
    expect(VEDIT_TEXT_SIZE_MIN).toBe(0.03);
    expect(VEDIT_TEXT_SIZE_MAX).toBe(0.20);
    const tl = defaultVeditTimeline('src-1', 30, 'OCAMI');
    expect(validateVeditTimeline({ ...tl, texts: [{ id: 't1', text: '⭐', pos: 'mc', size: 0.20, color: '#ffffff', from: 0, to: 5 }] }, 30).ok).toBe(true);
    expect(validateVeditTimeline({ ...tl, texts: [{ id: 't1', text: '⭐', pos: 'mc', size: 0.21, color: '#ffffff', from: 0, to: 5 }] }, 30).ok).toBe(false);
  });

  it('data lama (ukuran 0.07 bawaan) tetap sah — melonggarkan, bukan memindah pagar', () => {
    const tl = defaultVeditTimeline('src-1', 30, 'OCAMI');
    expect(validateVeditTimeline({ ...tl, texts: [{ id: 't1', text: 'Judul', pos: 'bc', size: 0.07, color: '#ffffff', from: 0, to: 5 }] }, 30).ok).toBe(true);
    expect(validateVeditTimeline(tl, 30).ok).toBe(true);
  });
});

describe('R121 — mesin: stiker tanpa outline, musik berulang (struktur)', () => {
  it('vedit-overlay: isEmojiOnly dipakai; outline & latar DILOMPATI untuk stiker', () => {
    const o = src('../src/lib/vedit-overlay.ts');
    expect(o).toContain('isEmojiOnly');
    expect(o).toContain('const sticker = isEmojiOnly(tx.text);');
    expect(o).toContain('if (!sticker && tx.bg) {');   // latar hanya utk teks biasa
    expect(o).toContain('if (!sticker) {');           // outline hanya utk teks biasa
  });

  it('vedit-client: musik pendek BERULANG sampai hasil selesai (ms.loop)', () => {
    expect(src('../src/lib/vedit-client.ts')).toContain('ms.loop = true;');
  });
});

describe('R121 — UI Studio: panel & kontrol baru (struktur)', () => {
  it('panel Stiker: daftar emoji + addSticker + gaya', () => {
    const c = src('../src/components/VeditStudio.tsx');
    expect(c).toContain('addSticker');
    expect(c).toContain('ve-stkgrid');
    expect(c).toContain('VEDIT_STICKERS.map');
    const css = src('../src/styles/app.css');
    for (const m of ['.ve-stkgrid', '.ve-stk ']) {
      expect(css, `gaya hilang: ${m}`).toContain(m);
    }
  });

  it('Stiker masuk strip alat + lembar Tambah cepat (menu lama tetap)', () => {
    const c = src('../src/components/VeditStudio.tsx');
    expect(c).toMatch(/id: 'stiker', Ic: Smile, lab: 'Stiker'/);
    expect(c).toContain("{ k: 'stiker' }");
    for (const menu of ['Teks', 'Takarir', 'Stiker', 'Musik latar', 'Blur privasi', 'Tanda air']) {
      expect(c, `menu tambah hilang: ${menu}`).toContain(menu);
    }
  });

  it('posisi teks: grid 3×3 menggantikan <select> mentah', () => {
    const c = src('../src/components/VeditStudio.tsx');
    expect(c).toContain('ve-pos3');
    expect(c).toContain('VEDIT_TEXT_POS.map((pp)');
    expect(c).not.toContain('<select aria-label="Posisi teks"'); // select mentah dilarang
    expect(c).toContain('POS_LABEL'); // label manusiawi (bukan tl/tc/tr mentah)
    expect(VEDIT_TEXT_POS.length).toBe(9);
    const css = src('../src/styles/app.css');
    for (const m of ['.ve-pos3 ', '.ve-pos3-b']) {
      expect(css, `gaya hilang: ${m}`).toContain(m);
    }
  });

  it('chip warna cepat + pemilih warna bebas tetap', () => {
    const c = src('../src/components/VeditStudio.tsx');
    expect(c).toContain('TEXT_COLORS');
    expect(c).toContain('ve-chipcol');
    expect(src('../src/styles/app.css')).toContain('.ve-chip');
    expect(c).toContain('type="color"'); // pemilih bebas tak dibuang
  });

  it('Duplikat teks & takarir sekali ketuk', () => {
    const c = src('../src/components/VeditStudio.tsx');
    expect(c).toContain('const dupText = (id: string)');
    expect(c).toContain('const dupCaption = (id: string)');
    expect(c).toContain('Duplikat');
  });

  it('PRATINJAU MUSIK: <audio> loop + sinkron putar/jeda/seek + offset hasil', () => {
    const c = src('../src/components/VeditStudio.tsx');
    expect(c).toContain('<audio ref={musicRef}');
    expect(c).toContain('loop preload="auto"');
    expect(c).toContain('const musPos = (): number');
    expect(c).toContain('musicRef.current?.pause();');
    expect(c).toContain('a.play().catch');
    expect(c).toContain('a.currentTime = musPos()');
  });

  it('volume WYSIWYG: pratinjau mengikuti tl.vol × duck', () => {
    const c = src('../src/components/VeditStudio.tsx');
    expect(c).toContain('v.volume = vol *');
    expect(c).toContain('a.volume = Math.max(0, Math.min(1, tl.music.volume))');
  });

  it('lencana panggung + pratinjau mini saringan', () => {
    const c = src('../src/components/VeditStudio.tsx');
    expect(c).toContain('ve-badges');
    expect(c).toContain('const fthumb =');
    expect(c).toContain('veFilterCss(f.key)');
    expect(c).toContain('ve-fp');
    const css = src('../src/styles/app.css');
    for (const m of ['.ve-badges', '.ve-fp', '.ve-spd-b.pv']) {
      expect(css, `gaya hilang: ${m}`).toContain(m);
    }
  });
});

describe('R121 — regresi kontrak', () => {
  it('timeline default TANPA medan baru — data lama tetap dimengerti', () => {
    const tl = defaultVeditTimeline('src-1', 30, 'OCAMI');
    expect(validateVeditTimeline(tl, 30).ok).toBe(true);
    expect('speed' in tl).toBe(false);
    expect('filter' in tl).toBe(false);
  });

  it('mesin & jalur fase 2 tetap terpakai UI (tak tersentuh)', () => {
    const c = src('../src/components/VeditStudio.tsx');
    expect(c).toContain('drawVeditFrame');
    expect(c).toContain('renderVeditOnDevice');
    expect(c).toContain('enqueueVeditRender');
    expect(c).toContain('api.veditNodes');
  });
});

describe('R121 — versi', () => {
  it('APP 3.12, paket 3.0.3, SW tetap v37', () => {
    expect(APP_VERSION).toBe('3.14');
    expect(JSON.parse(src('../package.json')).version).toBe('3.0.5');
    expect(src('../public/sw.js')).toContain("const VERSION = 'v37'");
  });
});
