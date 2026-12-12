// R122 — UJI PORT OPENREEL PASS 4 (animasi teks, transisi, efek, putar/balik,
// fade suara, latar hasil, bentuk). Permintaan pengguna 2026-12-12: "bukan
// openreel github dan ambil serta kerjakan lagi fitur fitur openreel yang
// masih belum ada di menu ocami video editor" — dipilih 7 yang MASIH belum
// ada di menu vedit dan aman di mesin kanvas 2D realtime:
//   (1) MURNI: veAnimState — 6 animasi masuk (pop/naik/samping/fade/ketik/
//       mantul): identitas setelah 0,5 dtk, keadaan awal ≠ identitas, ketik
//       menghitung karakter, kunci asing/masukan liar ditelan.
//   (2) MURNI: veTransAmount — jendela masuk (1→0) & keluar (0→1), tanpa
//       transisi = null, di luar jendela = 0, irisan pendek: yang kuat menang.
//   (3) MURNI: veFadeFactor — 0 di ujung, 1 di tengah, linear di ramp;
//       veRotDims — 90/270 menukar, 0/180 tetap, liar ditelan.
//   (4) VALIDASI: medan baru opsional (data lama sah); kunci asing ditolak
//       (anim/trans/fx/rot/flip/volFade/bentuk); bentuk ikut pagar overlay.
//   (5) STRUKTUR mesin: overlay memakai veAnimState/drawTransCover/vignette/
//       putar-balik/drawVeditShape; client: fade suara asli + latar hasil +
//       dims rotasi; UI: panel Animasi/Transisi/Efek/Putar&Balik/Bentuk +
//       jalur bentuk + lembar Tambah & Ekspor (latar hasil) + kanvas sementara
//       mozaik pratinjau (perbaikan bug tmp).
//   (6) REGRESI: timeline default TANPA medan baru; overlaysAt mengembalikan
//       shapes (kosong utk data lama); kontrak v1 tak bertambah medan wajib.
import { describe, expect, it } from 'vitest';
import { readFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { APP_VERSION } from '../src/lib/settings';
import {
  defaultVeditTimeline, overlaysAt, validateVeditTimeline, veditOutSec,
  VEDIT_ANIMS, VEDIT_ANIM_SEC, VEDIT_FX, VEDIT_SHAPES, VEDIT_TRANS, VEDIT_TRANS_SEC,
  VEDIT_SHAPE_SIZE_MAX, VEDIT_SHAPE_SIZE_MIN, VEDIT_TEXT_POS,
  veAnimState, veFadeFactor, veRotDims, veTransAmount,
  type VeditText,
} from '../shared/vedit';

const src = (rel: string) => readFileSync(fileURLToPath(new URL(rel, import.meta.url)), 'utf8');

const TL = () => defaultVeditTimeline('src-1', 30, 'OCAMI');
const TX = (over: Partial<VeditText> = {}): VeditText => ({
  id: 't1', text: 'Halo sekolah', pos: 'bc', size: 0.07, color: '#ffffff', from: 5, to: 10, ...over,
});

describe('R122 — veAnimState (murni)', () => {
  it('6 animasi terdaftar; identitas penuh SETELAH 0,5 dtk & TANPA anim', () => {
    expect(VEDIT_ANIMS.map((a) => a.key)).toEqual(['pop', 'naik', 'samping', 'fade', 'ketik', 'mantul', 'elastis', 'glitch']); // R123: +2
    expect(VEDIT_ANIM_SEC).toBe(0.5);
    for (const a of VEDIT_ANIMS.map((x) => x.key)) {
      const st = veAnimState(TX({ anim: a }), 5 + VEDIT_ANIM_SEC + 1);
      expect(st.scale, `${a} scale`).toBeCloseTo(1, 5);
      expect(st.dx, `${a} dx`).toBeCloseTo(0, 5);
      expect(st.dy, `${a} dy`).toBeCloseTo(0, 5); // -0 (mantul) dianggap 0
      expect(st.alpha, `${a} alpha`).toBe(1);
    }
    const no = veAnimState(TX(), 5.1); // tanpa anim → identitas di titik mana pun
    expect(no).toEqual({ scale: 1, dx: 0, dy: 0, alpha: 1, chars: Number.POSITIVE_INFINITY });
  });

  it('keadaan AWAL tiap animasi beda dari identitas (animasinya terasa)', () => {
    expect(veAnimState(TX({ anim: 'pop' }), 5).scale).toBeLessThan(0.6);           // mulai kecil
    expect(veAnimState(TX({ anim: 'naik' }), 5).dy).toBeGreaterThan(0.1);         // mulai di bawah
    expect(veAnimState(TX({ anim: 'samping' }), 5).dx).toBeGreaterThan(0.1);     // mulai dari samping
    expect(veAnimState(TX({ anim: 'fade' }), 5).alpha).toBeLessThan(0.05);       // mulai hampir transparan
    expect(veAnimState(TX({ anim: 'mantul' }), 5).dy).toBeLessThan(-0.2);         // mulai DI ATAS (jatuh)
  });

  it('ketik: karakter bertahap; minimal 1; selesai = seluruh teks', () => {
    const tx = TX({ text: 'Bismillah', anim: 'ketik', from: 5, to: 10 });
    expect(veAnimState(tx, 5).chars).toBe(1);                    // detik pertama: 1 karakter
    expect(veAnimState(tx, 5.5).chars).toBeGreaterThanOrEqual(2); // setengah jalan ≥ 2
    expect(veAnimState(tx, 7.5).chars).toBe(9);                  // habis rentang ketik (2 dtk)
    expect(veAnimState(tx, 9).chars).toBe(9);
  });

  it('masukan liar ditelan — tak pernah melempar', () => {
    const st = veAnimState({ ...TX(), anim: 'terbang' as never }, 6);
    expect(st.scale).toBe(1);
    expect(veAnimState(TX({ anim: 'pop' }), Number.NaN).scale).toBeGreaterThan(0); // NaN → p klem 0
    expect(veAnimState({ ...TX(), anim: 'pop' }, 100).scale).toBe(1);              // jauh setelah jendela
  });
});

describe('R122 — veTransAmount (murni)', () => {
  it('transisi masuk: kuat 1 di awal potongan → 0 setelah 0,6 dtk', () => {
    const tl = { ...TL(), transIn: 'gelap' as const };
    expect(veTransAmount(tl, 0)).toEqual({ kind: 'gelap', edge: 'in', p: 1 });
    expect(veTransAmount(tl, 0.3).p).toBeCloseTo(0.5, 5);
    expect(veTransAmount(tl, 0.6).p).toBe(0);
    expect(veTransAmount(tl, 5).kind).toBeNull();
  });

  it('transisi keluar: 0 sebelum jendela → 1 di akhir potongan', () => {
    const tl = { ...TL(), transOut: 'terang' as const };
    expect(veTransAmount(tl, 29.5).p).toBeCloseTo(1 - (30 - 29.5) / VEDIT_TRANS_SEC, 5);
    expect(veTransAmount(tl, 29.9999).p).toBeCloseTo(1, 3);
    // irisan jendela pendek (klip 1 dtk, keduanya nyala): yang KUAT menang —
    // di 29,05 transisi masuk lebih kuat; di 29,9 transisi keluar lebih kuat.
    const keduanya = { ...tl, transIn: 'gelap' as const, trim: { from: 29, to: 30 } };
    const di05 = veTransAmount(keduanya, 29.05);
    expect(di05.kind).toBe('gelap');
    expect(di05.edge).toBe('in');
    expect(di05.p).toBeCloseTo(1 - 0.05 / VEDIT_TRANS_SEC, 10);
    expect(veTransAmount(keduanya, 29.9).kind).toBe('terang');
    expect(veTransAmount(keduanya, 29.9).edge).toBe('out');
  });

  it('tanpa transisi = null di titik mana pun', () => {
    expect(veTransAmount(TL(), 0)).toEqual({ kind: null, edge: null, p: 0 });
    expect(veTransAmount(TL(), 29.9)).toEqual({ kind: null, edge: null, p: 0 });
  });

  it('5 kunci transisi terdaftar (Gelap/Terang/Sapu/Geser/Lingkar — R123 menambah 2)', () => {
    expect(VEDIT_TRANS.map((x) => x.key)).toEqual(['gelap', 'terang', 'sapu', 'geser', 'lingkar']);
    expect(VEDIT_TRANS_SEC).toBe(0.6);
  });
});

describe('R122 — veFadeFactor & veRotDims (murni)', () => {
  it('fade: 0 di kedua ujung, 1 di tengah, linear di ramp', () => {
    expect(veFadeFactor(10, 0)).toBe(0);
    expect(veFadeFactor(10, 10)).toBe(0);
    expect(veFadeFactor(10, 5)).toBe(1);
    const r = Math.max(0.15, Math.min(0.6, 10 / 4));
    expect(veFadeFactor(10, r / 2)).toBeCloseTo(0.5, 5);
    expect(veFadeFactor(10, 10 - r / 2)).toBeCloseTo(0.5, 5);
  });

  it('fade: masukan liar ditelan (0/negatif → 0)', () => {
    expect(veFadeFactor(0, 1)).toBe(0); // span tak valid → p>=span
    expect(veFadeFactor(10, -1)).toBe(0);
    expect(veFadeFactor(Number.NaN, 1)).toBe(0);
  });

  it('rotDims: 90/270 menukar lebar×tinggi; 0/180/absen tetap', () => {
    expect(veRotDims(1920, 1080, 0)).toEqual({ w: 1920, h: 1080 });
    expect(veRotDims(1920, 1080, 180)).toEqual({ w: 1920, h: 1080 });
    expect(veRotDims(1920, 1080)).toEqual({ w: 1920, h: 1080 });
    expect(veRotDims(1920, 1080, 90)).toEqual({ w: 1080, h: 1920 });
    expect(veRotDims(1920, 1080, 270)).toEqual({ w: 1080, h: 1920 });
    expect(veRotDims(1920, 1080, 45 as unknown as never)).toEqual({ w: 1920, h: 1080 }); // liar ditelan
  });
});

describe('R122 — validasi medan baru (opsional; data lama sah)', () => {
  it('timeline default TANPA medan R122 — dan tetap sah', () => {
    const tl = TL();
    expect(validateVeditTimeline(tl, 30).ok).toBe(true);
    expect('shapes' in tl).toBe(false);
    expect(tl.transIn).toBeUndefined();
    expect(tl.transOut).toBeUndefined();
    expect(tl.fx).toBeUndefined();
    expect(tl.rot).toBeUndefined();
    expect(tl.volFade).toBeUndefined();
  });

  it('semua medan baru sah bila diisi benar; veditOutSec tak terpengaruh', () => {
    const tl = {
      ...TL(),
      transIn: 'gelap' as const, transOut: 'sapu' as const, fx: 'vignette' as const,
      rot: 90 as const, flipH: true, flipV: false, volFade: true,
      shapes: [{ id: 's1', kind: 'bintang' as const, pos: 'mc' as const, size: 0.2, color: '#ffd43b', from: 0, to: 3 }],
    };
    expect(validateVeditTimeline(tl, 30).ok).toBe(true);
    expect(veditOutSec(tl)).toBe(30);
  });

  it('kunci asing & jenis salah ditolak: anim/trans/fx/rot/flip/volFade', () => {
    const bad = (over: Record<string, unknown>) => validateVeditTimeline({ ...TL(), ...over }, 30).ok === false;
    expect(bad({ texts: [{ ...TX(), anim: 'zoom' as never }] })).toBe(true);
    expect(bad({ transIn: 'blur' })).toBe(true);
    expect(bad({ transOut: 'kilat' })).toBe(true);
    expect(bad({ fx: 'glow' })).toBe(true);
    expect(bad({ rot: 45 })).toBe(true);
    expect(bad({ flipH: 'ya' as never })).toBe(true);
    expect(bad({ volFade: 1 as never })).toBe(true);
  });

  it('bentuk: sah bila benar; jenis/ukuran/warna/posisi/jendela salah ditolak', () => {
    const good = { id: 's1', kind: 'panah', pos: 'br', size: 0.3, color: '#339af0', from: 1, to: 4 };
    expect(validateVeditTimeline({ ...TL(), shapes: [good] }, 30).ok).toBe(true);
    expect(VEDIT_SHAPES.map((s) => s.key)).toEqual(['kotak', 'bulat', 'panah', 'bintang']);
    expect(VEDIT_SHAPE_SIZE_MIN).toBe(0.05);
    expect(VEDIT_SHAPE_SIZE_MAX).toBe(0.45);
    expect(validateVeditTimeline({ ...TL(), shapes: [{ ...good, kind: 'segitiga' as never }] }, 30).ok).toBe(false);
    expect(validateVeditTimeline({ ...TL(), shapes: [{ ...good, size: 0.9 }] }, 30).ok).toBe(false);
    expect(validateVeditTimeline({ ...TL(), shapes: [{ ...good, color: 'biru' }] }, 30).ok).toBe(false);
    expect(validateVeditTimeline({ ...TL(), shapes: [{ ...good, pos: 'xx' as never }] }, 30).ok).toBe(false);
    expect(validateVeditTimeline({ ...TL(), shapes: [{ ...good, from: 4, to: 4 }] }, 30).ok).toBe(false);
    expect(validateVeditTimeline({ ...TL(), shapes: 'kotak' as never }, 30).ok).toBe(false);
  });

  it('bentuk IKUT pagar overlay gabungan (maks 16)', () => {
    const mk = (n: number) => Array.from({ length: n }, (_, i) => ({ id: `s${i}`, kind: 'kotak' as const, pos: 'mc' as const, size: 0.1, color: '#ffffff', from: i, to: i + 1 }));
    expect(validateVeditTimeline({ ...TL(), shapes: mk(16) }, 30).ok).toBe(true);        // 16 = PAS pagar
    expect(validateVeditTimeline({ ...TL(), shapes: mk(17) }, 30).ok).toBe(false);       // 17 = tolak
    const texts = [{ ...TX({ from: 0, to: 1 }) }, { ...TX({ id: 't2', from: 1, to: 2 }) }];
    expect(validateVeditTimeline({ ...TL(), texts, shapes: mk(15) }, 30).ok).toBe(false); // 2 teks + 15 bentuk = 17 → tolak
  });

  it('overlaysAt mengembalikan shapes — kosong untuk timeline lama', () => {
    const sh = { id: 's1', kind: 'bulat' as const, pos: 'mc' as const, size: 0.2, color: '#ffffff', from: 2, to: 5 };
    const at = overlaysAt({ ...TL(), shapes: [sh] }, 3);
    expect(at.shapes).toHaveLength(1);
    expect(overlaysAt({ ...TL(), shapes: [sh] }, 6).shapes).toHaveLength(0);
    expect(overlaysAt(TL(), 3).shapes).toEqual([]);
  });
});

describe('R122 — struktur mesin (berkas)', () => {
  it('vedit-overlay: animasi dipakai di lukisan teks; transisi & vignette & putar/balik & bentuk ada', () => {
    const o = src('../src/lib/vedit-overlay.ts');
    expect(o).toContain('veAnimState(tx, t)');
    expect(o).toContain('drawTransCover(ctx, dims, veTransAmount(tl, t));');
    expect(o).toContain("tl.fx === 'vignette'");
    expect(o).toContain('ctx.rotate((rot * Math.PI) / 180)');
    expect(o).toContain('tl.flipH ? -1 : 1, tl.flipV ? -1 : 1');
    expect(o).toContain('drawVeditShape(ctx, sh, dims)');
    expect(o).toContain('typeof opts.bg === \'string\'');  // latar hasil (dipakai jalur render)
  });

  it('vedit-overlay: jangkar lama tetap (saringan/stiker)', () => {
    const o = src('../src/lib/vedit-overlay.ts');
    expect(o).toContain("const fxCss = veditFilterSupported() ? veFrameFx(tl) : '';");
    expect(o).toContain('const sticker = isEmojiOnly(tx.text);');
    expect(o).toContain('if (!sticker && tx.bg) {');
    expect(o).toContain('if (!sticker) {');
  });

  it('vedit-client: fade suara asli + latar hasil + dims ikut putaran', () => {
    const k = src('../src/lib/vedit-client.ts');
    expect(k).toContain('__veditStartVidFade');
    expect(k).toContain('linearRampToValueAtTime(volBase');
    expect(k).toContain('outBg?: string | null');
    expect(k).toContain('{ bg: opts.outBg }');
    expect(k).toContain('opts.outRatio, tl.rot)');
    expect(k).toContain('ms.loop = true;'); // R121 utuh
  });

  it('vedit-render & vedit-client meneruskan latar hasil', () => {
    expect(src('../src/lib/vedit-render.ts')).toContain('outBg?: string | null');
    expect(src('../src/lib/vedit-render.ts')).toContain('outRatio?: \'1:1\' | \'9:16\' | null');
  });
});

describe('R122 — struktur UI Studio (berkas)', () => {
  it('panel klip: transisi masuk/keluar, efek layar, putar & balik, fade suara', () => {
    const c = src('../src/components/VeditStudio.tsx');
    for (const m of ['Transisi masuk', 'Transisi keluar', 'Efek layar', 'Putar &amp; balik',
      'Pudarkan suara video di awal &amp; akhir', 'VEDIT_TRANS.map', 'VEDIT_FX.map',
      'veRotDims(meta.w, meta.h, tl?.rot)', 'veFadeFactor(outSpan', 'Balik ↔', 'Balik ↕']) {
      expect(c, `penanda hilang: ${m}`).toContain(m);
    }
  });

  it('panel teks: animasi masuk (port "text animations" OpenReel)', () => {
    const c = src('../src/components/VeditStudio.tsx');
    expect(c).toContain('VEDIT_ANIMS.map');
    expect(c).toContain('aria-label="Animasi teks"');
    expect(c).toContain("anim: a.key");
  });

  it('BENTUK (port "shape tools"): alat, lembar tambah, panel, jalur linimasa, klip bisa diseret', () => {
    const c = src('../src/components/VeditStudio.tsx');
    for (const m of ['const addShape = (kind: VeditShapeKind)', 'id: \'bentuk\', Ic: Shapes, lab: \'Bentuk\'',
      'aria-label="Tambah bentuk"', 've-row s', 've-clip sh', 'Jalur bentuk', 'clipDown(\'shape\'',
      'putShape', 'VEDIT_SHAPE_SIZE_MAX']) {
      expect(c, `penanda hilang: ${m}`).toContain(m);
    }
    const css = src('../src/styles/app.css');
    expect(css).toContain('.ve-row.s { height: 34px; }');
    expect(css).toContain('.ve-clip.sh { background: #0d4440;');
  });

  it('lembar Ekspor: latar hasil (port "background generator"); mesin menerimanya', () => {
    const c = src('../src/components/VeditStudio.tsx');
    for (const m of ['Latar hasil', 'EXPORT_BGS', 'outBg: expBg']) {
      expect(c, `penanda hilang: ${m}`).toContain(m);
    }
  });

  it('lencana panggung ikut memuat putaran/efek/transisi', () => {
    const c = src('../src/components/VeditStudio.tsx');
    expect(c).toContain("badges.push(`${tl.rot}°`)");
    expect(c).toContain("badges.push('Transisi')");
  });

  it('PERBAIKAN BUG: kanvas sementara mozaik pratinjau SENDIRI (bukan kanvas pratinjau)', () => {
    const c = src('../src/components/VeditStudio.tsx');
    expect(c).toContain('tmpCvRef.current = document.createElement(\'canvas\')');
    expect(c).toContain('drawVeditFrame(ctx, v, meta.w, meta.h, tl, v.currentTime, pvDims, tmpCvRef.current)');
    expect(c).not.toContain('drawVeditFrame(ctx, v, meta.w, meta.h, tl, v.currentTime, pvDims, cv)');
  });

  it('jangkar uji lama tetap utuh (tak ada regresi fitur R110-R121)', () => {
    const c = src('../src/components/VeditStudio.tsx');
    for (const m of ['ve-fstrip', 've-play', 've-add', 've-quick', 've-time', 've-tb-i', 've-tb-t',
      'Teks', 'Takarir', 'Musik latar', 'Blur privasi', 'Tanda air', 'Stiker',
      'VEDIT_SPEEDS', 've-spd', 'Kecepatan', 'Volume suara asli', 'Penyesuai warna',
      'Latar teks', 'Tanpa latar', 'Pudarkan musik di awal & akhir', 'EXPORT_PRESETS',
      'veditOutSec', 'playbackRate', 'Hemat 480p', 'Tajam 1080p', 'Rasio hasil',
      'outRatio: expRatio || undefined', 'addSticker', 've-stkgrid', 'dupText', 'dupCaption',
      '<audio ref={musicRef}', 've-badges', 've-pos3']) {
      expect(c, `jangkar lama hilang: ${m}`).toContain(m);
    }
  });
});

describe('R122 — versi', () => {
  it('APP 3.13, paket 3.0.4, SW tetap v37', () => {
    expect(APP_VERSION).toBe('3.14');
    expect(JSON.parse(src('../package.json')).version).toBe('3.0.5');
    expect(src('../public/sw.js')).toContain("const VERSION = 'v37'");
    expect(VEDIT_TEXT_POS.length).toBe(9);
  });
});
