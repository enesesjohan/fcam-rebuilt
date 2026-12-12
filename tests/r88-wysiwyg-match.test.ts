// R88: uji murni WYSIWYG TERJAMIN (semua tanpa DOM):
//  (1) rot90 — putar array 90/180/270° CW + bolak-balik;
//  (2) rectToStill — pemetaan rect ruang-terputar → ruang still asli
//      (identitas: crop(S_k, R_k) == rot90(crop(O, R_o), k));
//  (3) matchViewfinder — temukan ISI bidangan di dalam still: rotasi 0/90/180/
//      270° + skala 2×/3×, derau + perubahan terang, konten tak terkait
//      (ditolak), bidang datar (ditolak jujur), still lebih kecil (ditolak
//      cepat), still seukuran (skala ~1), waktu wajar;
//  (4) cropRotStill — pemulihan geometri = PERSIS operasi kanvas useCamera.
import { describe, expect, it } from 'vitest';
import { cropRotStill, matchViewfinder, rectToStill, rot90, type GrayImg } from '../src/camera/wysiwyg';

/** Adegan sintetis mirip foto: 24–36 "objek" (blob Gaussian rasional) acak
 *  + gradasi halus + derau ringan. Halus di semua skala (ramah pencarian
 *  kasar), unik secara lokal (puncak NCC tajam), dan TANPA periodisitas —
 *  adegan berbeda = tak berkorelasi (adegan sinus murni bisa "menyamar"
 *  cocok lewat pergeseran fase — bukan sifat foto asli). */
function scene(w: number, h: number, seed = 7): GrayImg {
  let s = seed >>> 0;
  const rnd = () => { s = (s * 1664525 + 1013904223) >>> 0; return s / 4294967296; };
  const n = 24 + Math.floor(rnd() * 12);
  const blobs: { cx: number; cy: number; sg: number; amp: number }[] = [];
  for (let i = 0; i < n; i++) {
    blobs.push({ cx: rnd() * w, cy: rnd() * h, sg: 5 + rnd() * 13, amp: (rnd() * 90 + 25) * (rnd() < 0.5 ? -1 : 1) });
  }
  const d = new Float32Array(w * h);
  for (let y = 0; y < h; y++) {
    for (let x = 0; x < w; x++) {
      let v = 128 + 8 * Math.sin(x * 0.05 + seed) + 6 * Math.cos(y * 0.07) + (rnd() * 2 - 1) * 22;
      for (const b of blobs) {
        const dx = x - b.cx, dy = y - b.cy;
        v += b.amp * Math.exp(-(dx * dx + dy * dy) / (2 * b.sg * b.sg));
      }
      d[y * w + x] = v;
    }
  }
  return { data: d, w, h };
}

function crop(img: GrayImg, x: number, y: number, w: number, h: number): GrayImg {
  const d = new Float32Array(w * h);
  for (let yy = 0; yy < h; yy++) {
    for (let xx = 0; xx < w; xx++) d[yy * w + xx] = img.data[(y + yy) * img.w + (x + xx)];
  }
  return { data: d, w, h };
}

function embed(still: GrayImg, p: GrayImg, ex: number, ey: number): void {
  for (let y = 0; y < p.h; y++) {
    for (let x = 0; x < p.w; x++) still.data[(ey + y) * still.w + (ex + x)] = p.data[y * p.w + x];
  }
}

/** Pembesaran nearest-neighbor faktor f (utk meniru still resolusi tinggi). */
function upscaleNN(p: GrayImg, f: number): GrayImg {
  const w = Math.round(p.w * f), h = Math.round(p.h * f);
  const d = new Float32Array(w * h);
  for (let y = 0; y < h; y++) {
    for (let x = 0; x < w; x++) {
      const sy = Math.min(p.h - 1, (y / f) | 0), sx = Math.min(p.w - 1, (x / f) | 0);
      d[y * w + x] = p.data[sy * p.w + sx];
    }
  }
  return { data: d, w, h };
}

describe('R88 rot90 — putar array CW', () => {
  it('2×3 abcdef: k=1 → [e c a / f d b], k=2 → [f e / d c / b a], k=3 → [b d f / a c e]; bolak-balik utuh', () => {
    const o = Float32Array.from([1, 2, 3, 4, 5, 6]); // a b / c d / e f  (w=2, h=3)
    const r1 = rot90(o, 2, 3, 1);
    expect(r1.w).toBe(3); expect(r1.h).toBe(2);
    expect(Array.from(r1.data)).toEqual([5, 3, 1, 6, 4, 2]);
    const r2 = rot90(o, 2, 3, 2);
    expect(r2.w).toBe(2); expect(r2.h).toBe(3);
    expect(Array.from(r2.data)).toEqual([6, 5, 4, 3, 2, 1]);
    const r3 = rot90(o, 2, 3, 3);
    expect(r3.w).toBe(3); expect(r3.h).toBe(2);
    expect(Array.from(r3.data)).toEqual([2, 4, 6, 1, 3, 5]);
    for (let k = 1; k < 4; k++) {
      const t = rot90(o, 2, 3, k);
      const back = rot90(t.data, t.w, t.h, 4 - k);
      expect(back.w).toBe(2); expect(back.h).toBe(3);
      expect(Array.from(back.data)).toEqual([1, 2, 3, 4, 5, 6]);
    }
  });
});

describe('R88 rectToStill — pemetaan rect ruang terputar → still asli', () => {
  it('identitas crop utk tiap k: crop(S_k, R_k) == rot90(crop(O, R_o), k) DAN rectToStill(R_k) == R_o', () => {
    const O: GrayImg = { data: new Float32Array(40 * 30).map((_, i) => i), w: 40, h: 30 };
    const Ro = { x: 5, y: 7, w: 20, h: 12 };
    // pemetaan MAJU R_o → R_k (ruang S_k) — turunan langsung dari rot90
    const fwd = [
      { x: Ro.x, y: Ro.y, w: Ro.w, h: Ro.h },
      { x: 30 - (Ro.y + Ro.h), y: Ro.x, w: Ro.h, h: Ro.w },            // k=1
      { x: 40 - (Ro.x + Ro.w), y: 30 - (Ro.y + Ro.h), w: Ro.w, h: Ro.h }, // k=2
      { x: Ro.y, y: 40 - (Ro.x + Ro.w), w: Ro.h, h: Ro.w },             // k=3
    ];
    for (let k = 0; k < 4; k++) {
      const Sk = rot90(O.data, O.w, O.h, k);
      const Rk = fwd[k];
      const lhs = crop(Sk, Rk.x, Rk.y, Rk.w, Rk.h);
      const rhs = rot90(crop(O, Ro.x, Ro.y, Ro.w, Ro.h).data, Ro.w, Ro.h, k);
      expect(lhs.w).toBe(rhs.w);
      expect(lhs.h).toBe(rhs.h);
      expect(Array.from(lhs.data)).toEqual(Array.from(rhs.data));
      const back = rectToStill(Rk.x, Rk.y, Rk.w, Rk.h, k, O.w, O.h);
      expect(back).toEqual(Ro);
    }
  });
});

describe('R88 matchViewfinder — temukan ISI bidangan di dalam still', () => {
  it('still berisi konten bidangan terputar k×90° & skala 2× → ditemukan utk SEMUA k, rect + geometri PERSIS', () => {
    for (let k = 0; k < 4; k++) {
      const still = scene(400, 300, 7);
      const base = crop(scene(300, 200, 42), 40, 30, 120, 72); // "yang dilihat pengguna" — tegak, dari adegan lain (kecocokan UNIK)
      const emb = rot90(base.data, base.w, base.h, (4 - k) % 4);
      const big = upscaleNN({ data: emb.data, w: emb.w, h: emb.h }, 2);
      embed(still, big, 140, 40);
      const m = matchViewfinder(base, still);
      expect(m.ok).toBe(true);
      expect(m.rot).toBe(k);
      expect(Math.abs(m.x - 140)).toBeLessThanOrEqual(4);
      expect(Math.abs(m.y - 40)).toBeLessThanOrEqual(4);
      expect(Math.abs(m.w - big.w)).toBeLessThanOrEqual(6);
      expect(Math.abs(m.h - big.h)).toBeLessThanOrEqual(6);
      // pemulihan geometri (= operasi kanvas useCamera): hasil = base ×2.
      // k ganjil: crop (big.w×big.h) diputar 90° → dimensi hasil TERTUKAR.
      const got = cropRotStill(still, m);
      expect(got.w).toBe(k % 2 === 0 ? big.w : big.h);
      expect(got.h).toBe(k % 2 === 0 ? big.h : big.w);
      let cocok = 0, n = 0;
      for (let y = 0; y < base.h; y++) {
        for (let x = 0; x < base.w; x++) {
          const a = base.data[y * base.w + x];
          const b = got.data[(2 * y) * got.w + (2 * x)];
          n++;
          if (Math.abs(a - b) < 30) cocok++;
        }
      }
      expect(cocok / n).toBeGreaterThan(0.95);
    }
  });

  it('still + derau ±12 & perubahan terang afine (×1.15 + 20) → tetap ditemukan di semua orientasi', () => {
    for (let k = 0; k < 4; k++) {
      const still = scene(440, 340, 11);
      const base = crop(scene(320, 240, 43), 60, 50, 110, 80);
      const emb = rot90(base.data, base.w, base.h, (4 - k) % 4);
      const big = upscaleNN({ data: emb.data, w: emb.w, h: emb.h }, 2);
      embed(still, big, 200, 90);
      for (let i = 0; i < still.data.length; i++) {
        const noise = ((i * 2654435761) % 25) - 12; // derau deterministik ±12
        still.data[i] = Math.max(0, Math.min(255, still.data[i] * 1.15 + 20 + noise));
      }
      const m = matchViewfinder(base, still);
      expect(m.ok).toBe(true);
      expect(m.rot).toBe(k);
      expect(Math.abs(m.x - 200)).toBeLessThanOrEqual(5);
      expect(Math.abs(m.y - 90)).toBeLessThanOrEqual(5);
    }
  });

  it('skala 3× (bump resolusi tinggi) → tetap ditemukan, rect ≈ 3× base', () => {
    const still = scene(480, 360, 13);
    const base = crop(scene(240, 180, 44), 30, 20, 90, 60);
    const big = upscaleNN({ data: base.data, w: base.w, h: base.h }, 3);
    embed(still, big, 150, 80);
    const m = matchViewfinder(base, still);
    expect(m.ok).toBe(true);
    expect(m.rot).toBe(0);
    expect(Math.abs(m.x - 150)).toBeLessThanOrEqual(6);
    expect(Math.abs(m.y - 80)).toBeLessThanOrEqual(6);
    expect(Math.abs(m.w - big.w)).toBeLessThanOrEqual(10);
    expect(Math.abs(m.h - big.h)).toBeLessThanOrEqual(10);
  });

  it('still seukuran bidangan (skala ~1) → ditemukan, rect = seluruh still', () => {
    const still = scene(200, 150, 21);
    const m = matchViewfinder(still, still);
    expect(m.ok).toBe(true);
    expect(m.rot).toBe(0);
    expect(m.x).toBeLessThanOrEqual(2);
    expect(m.y).toBeLessThanOrEqual(2);
    expect(m.w).toBeGreaterThan(190);
    expect(m.h).toBeGreaterThan(140);
  });

  it('still HANYA memuat 75% bidangan (FOV sempit — kasus HAL "zoom sendiri") → DITOLAK', () => {
    // Di produksi base & still SELALU adegan yang sama; kegagalan nyata =
    // jalur still diberi crop/FOV LEBIH SEMPIT oleh HAL (keluhan lapangan).
    // Tidak ada jendela yang bisa memuat SELURUH isi bidangan → wajib ditolak
    // → pemanggil memakai base (inilah jaminan "hasil tak pernah lebih sempit").
    const stillFull = scene(400, 300, 7);
    const base = crop(scene(300, 200, 42), 40, 30, 120, 72);
    const big = upscaleNN(base, 2); // 240×144 tertanam di (140,40)
    embed(stillFull, big, 140, 40);
    const still = crop(stillFull, 140 + 30, 40 + 18, 180, 108); // tengah 75% embed saja
    expect(matchViewfinder(base, still).ok).toBe(false);
    // varian: FOV sempit + pinggiran adegan lain (lebih mirip sensor penuh)
    const still2 = crop(stillFull, 170, 20, 230, 200); // memotong 12,5% kiri embed
    expect(matchViewfinder(base, still2).ok).toBe(false);
  });

  it('bidangan DATAR (tanpa tekstur) → jujur ok=false (tak bisa diverifikasi)', () => {
    const still = scene(400, 300, 7);
    const flat: GrayImg = { data: new Float32Array(120 * 80).fill(128), w: 120, h: 80 };
    expect(matchViewfinder(flat, still).ok).toBe(false);
  });

  it('still LEBIH KECIL dari bidangan di SEMUA orientasi → ditolak cepat tanpa galat', () => {
    const still = scene(30, 20, 7); // 30×20 — tak mungkin memuat base 120×80
    const base = scene(120, 80, 7);
    expect(matchViewfinder(base, still).ok).toBe(false);
  });

  it('waktu wajar: still 512×384 + base 96×170 → < 5 dtk (CI longgar)', () => {
    const still = scene(512, 384, 5);
    const base = crop(scene(240, 360, 45), 20, 10, 96, 170);
    embed(still, upscaleNN(base, 2), 200, 30); // kecocokan unik ×2
    const t0 = Date.now();
    const m = matchViewfinder(base, still);
    expect(m.ok).toBe(true);
    expect(Date.now() - t0).toBeLessThan(5000);
  });
});

describe('R88 cropRotStill — pemulihan geometri (= operasi kanvas useCamera)', () => {
  it('rect langsung tanpa pencocokan: crop+putar k=2 == rot90(crop(O), 2)', () => {
    const O = scene(60, 50, 3);
    const m = { ok: true, score: 1, rot: 2 as 0 | 1 | 2 | 3, x: 10, y: 5, w: 20, h: 12 };
    const got = cropRotStill(O, m);
    expect(got.w).toBe(20);
    expect(got.h).toBe(12);
    const expect_ = rot90(crop(O, 10, 5, 20, 12).data, 20, 12, 2);
    expect(Array.from(got.data)).toEqual(Array.from(expect_.data));
  });
});
