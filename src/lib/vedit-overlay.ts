// R116 — PULIHAN EDITOR MOBILE ALA CAPCUT (keputusan pengguna 2026-12-09):
// R112 memensiunkan Studio video karena OpenReel (/editor/) menggantikannya,
// tapi OpenReel dioptimalkan layar lebar — di HP tampilannya rusak (R115
// menggerbangnya PC-saja). Maka HP memakai Studio BUILT-IN ini kembali.
// Berkas ini dipulihkan APA ADANYA dari kondisi final R109 (R111 tidak
// menyentuhnya) — mesin & kontrak timeline JSON v1 tak berubah.
// R109 — LUKIS OVERLAY TIMELINE STUDIO VIDEO ke kanvas 2D.
// Dipakai DUA kali dengan hasil yang identik:
//   1) PRATINJAU di layar (VeditStudio: canvas di atas <video>),
//   2) RENDER AKHIR di perangkat (vedit-client.ts: kanvas yang direkam).
// Bagian MURNI (matematika posisi/ukuran — tanpa kanvas) dipisah di atas
// supaya bisa diuji unit tanpa peramban; bagian kanvas di bawah.
import {
  captionAt, isEmojiOnly, overlaysAt, veAnimState, veKaraokeWord, veTransAmount,
  type VeditBlur, type VeditCaption, type VeditShape, type VeditText,
  type VeditTimeline, VEDIT_BLUR_MAX, type VeditTrans,
} from '../../shared/vedit';

export interface VeditDims { w: number; h: number }
export interface PxRect { x: number; y: number; w: number; h: number }

export const VEDIT_FONT_STACK = '"Noto Sans", "Segoe UI", system-ui, sans-serif';
/** Warna garis luar teks — kontras di hampir semua latar. */
export const TEXT_OUTLINE = 'rgba(0,0,0,0.85)';

// ==== R117 — PORT OPENREEL: penyesuai warna ("color grading" lite) ============
// OpenReel (packages/core: brightness/contrast/saturation per klip) dipindah
// ke model kita: satu penyesuai untuk SATU video sumber, diterapkan persis di
// kanvas — pratinjau & hasil identik (WYSIWYG tetap).

/** Deteksi dukungan ctx.filter (jujur — dipakai UI untuk menyembunyikan alat
 *  bila peramban tak sanggup; Safari lama diam-diam mengabaikannya). */
let filterOk: boolean | null = null;
export function veditFilterSupported(): boolean {
  if (filterOk !== null) return filterOk;
  try {
    const c = document.createElement('canvas'); c.width = 2; c.height = 2;
    const cx = c.getContext('2d');
    if (!cx) { filterOk = false; return false; }
    cx.filter = 'blur(1px)';
    filterOk = cx.filter === 'blur(1px)';
  } catch { filterOk = false; }
  return filterOk;
}

/** CSS filter canvas dari penyesuai (murni): tiap sumbu -0.5..0.5 →
 *  brightness/contrast/saturate 0.5..1.5. Netral semua → '' (tanpa biaya).
 *  Masukan liar ditelan (diklem) — tak pernah melempar. */
export function veAdjustCss(a?: { bright: number; contrast: number; sat: number } | null): string {
  if (!a) return '';
  const k = (v: unknown): number => {
    const n = typeof v === 'number' && Number.isFinite(v) ? v : 0;
    return 1 + Math.max(-0.5, Math.min(0.5, n));
  };
  const b = k(a.bright), c = k(a.contrast), s = k(a.sat);
  if (b === 1 && c === 1 && s === 1) return '';
  return `brightness(${b.toFixed(3)}) contrast(${c.toFixed(3)}) saturate(${s.toFixed(3)})`;
}

// ==== R120 — PORT OPENREEL "filter presets": saringan siap-pakai ============
// OpenReel menawarkan saringan sekali ketukan (B&W, hangat, dingin, vintage);
// dipindah ke model kita sebagai MEDAN OPSIONAL `tl.filter` + fungsi murni
// ini. Pratinjau & hasil IDENTIK karena keduanya lewat drawVeditFrame.
// Fungsi dipilih dari yang didukung kanvas 2D di SEMUA peramban modern
// (grayscale/sepia/saturate/contrast/brightness); hue-rotate sengaja
// dihindari demi konsistensi lintas mesin.

/** CSS filter canvas dari saringan (murni). '' = tanpa saringan (Normal).
 *  Kunci tak dikenal ditelan jadi '' — tak pernah melempar. */
export function veFilterCss(filter?: string | null): string {
  switch (filter) {
    case 'bw': return 'grayscale(1) contrast(1.06)';
    case 'hangat': return 'sepia(.26) saturate(1.16) brightness(1.04)';
    case 'dingin': return 'saturate(.92) brightness(1.05) contrast(1.04)';
    case 'vintage': return 'sepia(.4) saturate(.85) contrast(.95) brightness(1.06)';
    default: return '';
  }
}

/** Gabungan saringan + penyesuai jadi SATU string ctx.filter (murni).
 *  Keduanya opsional; hasil '' bila tak ada satu pun → tanpa biaya mesin. */
export function veFrameFx(tl: { filter?: string | null; adjust?: { bright: number; contrast: number; sat: number } | null }): string {
  return [veFilterCss(tl.filter), veAdjustCss(tl.adjust)].filter(Boolean).join(' ');
}

/** Bantalan kotak latar teks (murni) — relatif ukuran font. */
export function textBgPad(fs: number): { px: number; py: number } {
  return { px: Math.max(4, Math.round(fs * 0.32)), py: Math.max(2, Math.round(fs * 0.16)) };
}

// ---------- MURNI (teruji unit) ----------

/** Kotak blur ternormalisasi → piksel frame (diklem agar tak keluar frame).
 *  Guard minimal 1 px dipakai di domain PIKSEL — bukan fraksi. */
export function blurPxRect(b: VeditBlur, dims: VeditDims): PxRect {
  const cx = Math.max(0, Math.min(1, b.x));
  const cy = Math.max(0, Math.min(1, b.y));
  const x = cx * dims.w;
  const y = cy * dims.h;
  const w = Math.max(1, Math.min(1 - cx, b.w) * dims.w);
  const h = Math.max(1, Math.min(1 - cy, b.h) * dims.h);
  return { x: Math.round(x), y: Math.round(y), w: Math.round(w), h: Math.round(h) };
}

/** Ukuran font teks (px) dari ukuran relatif tinggi frame. */
export function fontSizeFor(size: number, dims: VeditDims): number {
  return Math.max(10, Math.round(size * dims.h));
}

/** Jangkar 9 posisi → titik pijak + geser (fraksi). murni. */
export function textAnchor(pos: VeditText['pos']): { ax: number; ay: number; dx: number; dy: number } {
  const A: Record<string, { ax: number; ay: number; dx: number; dy: number }> = {
    tl: { ax: 0, ay: 0, dx: 0.03, dy: 0.05 },
    tc: { ax: 0.5, ay: 0, dx: 0, dy: 0.05 },
    tr: { ax: 1, ay: 0, dx: -0.03, dy: 0.05 },
    ml: { ax: 0, ay: 0.5, dx: 0.03, dy: 0 },
    mc: { ax: 0.5, ay: 0.5, dx: 0, dy: 0 },
    mr: { ax: 1, ay: 0.5, dx: -0.03, dy: 0 },
    bl: { ax: 0, ay: 1, dx: 0.03, dy: -0.07 },
    bc: { ax: 0.5, ay: 1, dx: 0, dy: -0.07 },
    br: { ax: 1, ay: 1, dx: -0.03, dy: -0.07 },
  };
  return A[pos] ?? A.mc;
}

/** Layout tanda air (kanan-bawah, kecil, tak menutupi takarir). Murni. */
export function watermarkLayout(dims: VeditDims, text: string): { x: number; y: number; size: number; text: string } {
  const size = Math.max(11, Math.round(dims.h * 0.028));
  return { x: Math.round(dims.w - dims.w * 0.02), y: Math.round(dims.h - dims.h * 0.025), size, text: text || 'OCAMI' };
}

/** Layout takarir (tengah-bawah, satu baris panjang dibungkus 2 baris). Murni. */
export function captionLayout(dims: VeditDims, text: string): { lines: string[]; y: number; size: number } {
  const size = Math.max(12, Math.round(dims.h * 0.05));
  const maxChars = Math.max(12, Math.round((dims.w / size) * 1.15));
  const words = text.split(/\s+/);
  const lines: string[] = [];
  let cur = '';
  for (const w of words) {
    if ((cur + ' ' + w).trim().length > maxChars && cur) { lines.push(cur); cur = w; }
    else cur = (cur ? cur + ' ' : '') + w;
    if (lines.length === 2) break;
  }
  if (cur && lines.length < 2) lines.push(cur);
  return { lines: lines.slice(0, 2), y: Math.round(dims.h - dims.h * 0.06), size };
}

/** Faktor mozaik blur dari strength (px sisi-pendek 720) untuk dims frame. */
export function pixelFactorFor(strength: number, dims: VeditDims): number {
  const s = Math.max(1, Math.min(VEDIT_BLUR_MAX, strength));
  return Math.max(2, Math.round((s / 720) * dims.h));
}

// ---------- KANVAS (pratinjau & render — sama persis) ----------

/** Mozaik (pixelate) satu kotak — deterministik, jalan di SEMUA peramban
 *  (ctx.filter blur belum seragam di iOS Safari lama; mozaik privasi cukup
 *  dan jauh lebih murah). Downscale → upscale tanpa penghalusan. */
export function pixelateRect(ctx: CanvasRenderingContext2D, r: PxRect, factor: number, tmp: HTMLCanvasElement): void {
  const iw = Math.max(1, Math.round(r.w / factor));
  const ih = Math.max(1, Math.round(r.h / factor));
  tmp.width = iw; tmp.height = ih;
  const tctx = tmp.getContext('2d');
  if (!tctx) return;
  tctx.imageSmoothingEnabled = false;
  tctx.drawImage(ctx.canvas, r.x, r.y, r.w, r.h, 0, 0, iw, ih);
  ctx.save();
  ctx.imageSmoothingEnabled = false;
  ctx.drawImage(tmp, 0, 0, iw, ih, r.x, r.y, r.w, r.h);
  ctx.restore();
}

// ==== R122 — PORT OPENREEL PASS 4: lukis animasi/transisi/efek/bentuk/putar ====

/** Satu BENTUK overlay (port "shape tools" OpenReel) — kotak/bulat/panah/
 *  bintang polos pada jangkar 9 posisi (sama dengan teks). Murni kanvas —
 *  dipakai pratinjau & render (identik). */
export function drawVeditShape(ctx: CanvasRenderingContext2D, sh: VeditShape, dims: VeditDims): void {
  const a = textAnchor(sh.pos);
  const cx = dims.w * a.ax + dims.w * a.dx;
  const cy = dims.h * a.ay + dims.h * a.dy;
  const h = Math.max(4, (typeof sh.size === 'number' && Number.isFinite(sh.size) ? sh.size : 0.2) * dims.h);
  ctx.save();
  ctx.fillStyle = /^#[0-9a-fA-F]{6}$/.test(sh.color) ? sh.color : '#ffd43b';
  if (sh.kind === 'kotak') {
    const r = Math.round(h * 0.18);
    ctx.beginPath();
    ctx.roundRect ? ctx.roundRect(cx - h / 2, cy - h / 2, h, h, r) : ctx.rect(cx - h / 2, cy - h / 2, h, h);
    ctx.fill();
  } else if (sh.kind === 'bulat') {
    ctx.beginPath();
    ctx.ellipse(cx, cy, h / 2, h / 2, 0, 0, Math.PI * 2);
    ctx.fill();
  } else if (sh.kind === 'panah') {
    // panah menunjuk ke kanan — badan + kepala segitiga (lebar total ≈ 1,7×h)
    const L = h * 1.7, b = h * 0.42;
    ctx.beginPath();
    ctx.moveTo(cx - L / 2, cy - b / 2);
    ctx.lineTo(cx + L / 2 - h * 0.55, cy - b / 2);
    ctx.lineTo(cx + L / 2 - h * 0.55, cy - h / 2);
    ctx.lineTo(cx + L / 2, cy);
    ctx.lineTo(cx + L / 2 - h * 0.55, cy + h / 2);
    ctx.lineTo(cx + L / 2 - h * 0.55, cy + b / 2);
    ctx.lineTo(cx - L / 2, cy + b / 2);
    ctx.closePath();
    ctx.fill();
  } else { // bintang — 5 ujung, rasio dalam 0.42
    ctx.beginPath();
    for (let i = 0; i < 10; i++) {
      const ang = -Math.PI / 2 + (i * Math.PI) / 5;
      const rr = i % 2 === 0 ? h / 2 : h / 2 * 0.42;
      const px = cx + Math.cos(ang) * rr, py = cy + Math.sin(ang) * rr;
      if (i === 0) ctx.moveTo(px, py); else ctx.lineTo(px, py);
    }
    ctx.closePath();
    ctx.fill();
  }
  ctx.restore();
}

/** Tutupan TRANSISI masuk/keluar (port "transitions" OpenReel) — digambar
 *  PALING AKHIR di atas semua lapisan (pola CapCut: dip-to-black/white &
 *  wipe menutup seluruh komposit). 'gelap'/'terang' = alfa penuh bidang;
 *  'sapu' = bidai penghapus (masuk: terbuka dari kiri; keluar: menutup dari kiri);
 *  R123: 'geser' = bidai vertikal (masuk: menyusut ke bawah; keluar: menutup dari atas);
 *  'lingkar' = iris lingkaran di tengah (evenodd — lubang mengecil/membesar). */
export function drawTransCover(ctx: CanvasRenderingContext2D, dims: VeditDims, tr: { kind: VeditTrans | null; edge: 'in' | 'out' | null; p: number }): void {
  if (!tr.kind || !(tr.p > 0)) return;
  const p = Math.max(0, Math.min(1, tr.p));
  if (tr.kind === 'sapu') {
    const x0 = tr.edge === 'out' ? 0 : (1 - p) * dims.w;
    ctx.fillStyle = '#000';
    ctx.fillRect(x0, 0, p * dims.w, dims.h);
  } else if (tr.kind === 'geser') {
    // R123: sapuan VERTIKAL — beda rasa dari 'sapu' yang mendatar.
    const h = p * dims.h;
    const y0 = tr.edge === 'out' ? 0 : dims.h - h;
    ctx.fillStyle = '#000';
    ctx.fillRect(0, y0, dims.w, h);
  } else if (tr.kind === 'lingkar') {
    // R123: iris lingkaran — lubang (1-p)·R di tengah; penuh tertutup di p=1.
    const R = Math.hypot(dims.w, dims.h) / 2;
    const r = (1 - p) * R;
    ctx.fillStyle = '#000';
    ctx.beginPath();
    ctx.rect(0, 0, dims.w, dims.h);
    if (r > 0.5) ctx.arc(dims.w / 2, dims.h / 2, r, 0, Math.PI * 2, true);
    ctx.fill('evenodd');
  } else {
    ctx.fillStyle = tr.kind === 'gelap' ? `rgba(0,0,0,${p.toFixed(4)})` : `rgba(255,255,255,${p.toFixed(4)})`;
    ctx.fillRect(0, 0, dims.w, dims.h);
  }
}

// ==== R123 — PORT OPENREEL PASS 5: LATAR GRADASI + ZOOM + KARAOKE ============

/** Latar gradasi (port "background generator: gradients" OpenReel) — kunci
 *  yang sah di sisi mesin; UI menawarkan daftar yang sama. Murni data. */
export const VEDIT_BG_GRADS: readonly { key: string; label: string; a: string; b: string }[] = [
  { key: 'g-biru', label: 'Gradasi Biru', a: '#0b2545', b: '#8ecae6' },
  { key: 'g-senja', label: 'Gradasi Senja', a: '#ff9e00', b: '#ff5d8f' },
];

/** Lukis latar kanvas (murni kanvas): '#rrggbb' polos, kunci gradasi, atau
 *  hitam bila tak dikenal. Tidak pernah melempar. */
export function veBgFill(ctx: CanvasRenderingContext2D, dims: VeditDims, bg: string | null | undefined): void {
  if (typeof bg === 'string' && /^#[0-9a-fA-F]{6}$/.test(bg)) {
    ctx.fillStyle = bg;
  } else if (typeof bg === 'string') {
    const g = VEDIT_BG_GRADS.find((x) => x.key === bg);
    if (g) {
      const lg = ctx.createLinearGradient(0, 0, 0, dims.h);
      lg.addColorStop(0, g.a);
      lg.addColorStop(1, g.b);
      ctx.fillStyle = lg;
    } else ctx.fillStyle = '#000';
  } else ctx.fillStyle = '#000';
  ctx.fillRect(0, 0, dims.w, dims.h);
}

/** Satu bingkai komposit lengkap: video + efek layar + blur + bentuk + teks +
 *  takarir + tanda air + transisi. t = detik ABSOLUT video sumber. Dipakai
 *  pratinjau & render final (identik — WYSIWYG).
 *  R122: opts.bg = warna latar kanvas (port "background" OpenReel; bawaan
 *  hitam) — dipakai jalur render saat rasio hasil 1:1/9:16 menghasilkan bar. */
export function drawVeditFrame(
  ctx: CanvasRenderingContext2D,
  video: CanvasImageSource,
  srcW: number, srcH: number,
  tl: VeditTimeline, t: number,
  dims: VeditDims,
  tmp?: HTMLCanvasElement,
  opts?: { bg?: string | null },
): void {
  // 1) dasar: latar kanvas (R122: bg opsional — pola lama = hitam; R123: kunci
  //     gradasi g-biru/g-senja dikenal veBgFill, port "background gradients").
  ctx.setTransform(1, 0, 0, 1, 0, 0);
  veBgFill(ctx, dims, opts && typeof opts.bg === 'string' ? opts.bg : null);
  if (srcW > 0 && srcH > 0) {
    // R122 — PUTAR & BALIK (port "transform: rotation/flip" OpenReel):
    // video digambar DALAM transformasi; overlay (teks/takarir/bentuk/blur)
    // tetap TEGAK di ruang hasil — persis perilaku CapCut.
    const rot = tl.rot ?? 0;
    const swap = rot === 90 || rot === 270;
    // R123 — ZOOM (port "crop & transform: scale" OpenReel): video
    // diperbesar dari tengah, tepi terpotong; overlay tetap menempel kanvas.
    const zoom = typeof tl.zoom === 'number' && Number.isFinite(tl.zoom) && tl.zoom >= 1 && tl.zoom <= 2.5 ? tl.zoom : 1;
    const k = Math.min((swap ? dims.h : dims.w) / srcW, (swap ? dims.w : dims.h) / srcH) * zoom;
    const dw = srcW * k, dh = srcH * k;
    // R117 (penyesuai warna) + R120 (saringan port OpenReel — B&W/hangat/
    // dingin/vintage): keduanya hanya pada bingkai VIDEO (blur/teks/takarir/
    // tanda air tetap kontras) & hanya bila peramban sanggup; pratinjau &
    // hasil identik karena keduanya lewat fungsi ini.
    const fxCss = veditFilterSupported() ? veFrameFx(tl) : '';
    ctx.save();
    if (fxCss) ctx.filter = fxCss;
    ctx.translate(dims.w / 2, dims.h / 2);
    if (rot) ctx.rotate((rot * Math.PI) / 180);
    if (tl.flipH || tl.flipV) ctx.scale(tl.flipH ? -1 : 1, tl.flipV ? -1 : 1);
    ctx.drawImage(video, -dw / 2, -dh / 2, dw, dh);
    ctx.restore();
  }
  // 1b) R122 — EFEK LAYAR vignette (port "video effects" OpenReel): sudut
  //     digelapkan lembut; di bawah overlay supaya teks tetap terbaca.
  if (tl.fx === 'vignette') {
    const g = ctx.createRadialGradient(dims.w / 2, dims.h / 2, Math.min(dims.w, dims.h) * 0.44, dims.w / 2, dims.h / 2, Math.max(dims.w, dims.h) * 0.72);
    g.addColorStop(0, 'rgba(0,0,0,0)');
    g.addColorStop(1, 'rgba(0,0,0,0.42)');
    ctx.fillStyle = g;
    ctx.fillRect(0, 0, dims.w, dims.h);
  }
  // 2) blur privasi (aktif sepanjang hasil — privasi tidak berjendela waktu)
  if (tmp) for (const b of tl.blurs) pixelateRect(ctx, blurPxRect(b, dims), pixelFactorFor(b.strength, dims), tmp);
  const ov = overlaysAt(tl, t);
  // 2b) R122 — BENTUK (port "shape tools") — berjendela waktu seperti teks,
  //     digambar DI BAWAH teks (pola CapCut: grafis lalu tulisan).
  for (const sh of ov.shapes) drawVeditShape(ctx, sh, dims);
  // 3) teks berjendela waktu (R117: kotak latar opsional ala CapCut/OpenReel —
  //     teks judul dengan latar terang lebih terbaca di video ramai).
  //     R121: STIKER (teks emoji-saja) dilukis TANPA garis luar & tanpa kotak
  //     latar — glif emoji sudah berwarna; outline hanya membuatnya kotor.
  //     R122: ANIMASI MASUK (port "text animations" OpenReel) — pop/naik/
  //     samping/fade/ketik/mantul selama 0,5 dtk pertama jendelanya.
  for (const tx of ov.texts) {
    const sticker = isEmojiOnly(tx.text);
    const st = veAnimState(tx, t);
    const shown = st.chars === Number.POSITIVE_INFINITY ? tx.text : tx.text.slice(0, st.chars);
    const fs = fontSizeFor(tx.size, dims);
    const a = textAnchor(tx.pos);
    ctx.save();
    // pindah ke titik jangkar + offset animasi; teks dilukis di (0,0) supaya
    // skala/geser animasi berporos di posisinya sendiri.
    ctx.translate(dims.w * a.ax + dims.w * a.dx + st.dx * dims.w, dims.h * a.ay + dims.h * a.dy + st.dy * dims.h);
    if (st.scale !== 1) ctx.scale(st.scale, st.scale);
    if (st.alpha !== 1) ctx.globalAlpha *= Math.max(0, Math.min(1, st.alpha));
    ctx.font = `700 ${fs}px ${VEDIT_FONT_STACK}`;
    ctx.textAlign = a.ax === 0 ? 'left' : a.ax === 1 ? 'right' : 'center';
    ctx.textBaseline = 'top';
    if (!sticker && tx.bg) {
      const tw = ctx.measureText(shown).width;
      const pad = textBgPad(fs);
      // tepi kotak mengikuti jangkar teks: kiri/kanan = dari tepi, tengah = dihitung
      const left = a.ax === 0 ? -pad.px : a.ax === 1 ? pad.px - tw - pad.px * 2 : -tw / 2 - pad.px;
      const rr = Math.round(fs * 0.22);
      const w = tw + pad.px * 2, h = fs + pad.py * 2;
      ctx.globalAlpha *= 0.92;
      ctx.fillStyle = tx.bg;
      ctx.beginPath();
      ctx.roundRect ? ctx.roundRect(left, -pad.py, w, h, rr) : ctx.rect(left, -pad.py, w, h);
      ctx.fill();
      ctx.globalAlpha /= 0.92;
    }
    if (!sticker) {
      ctx.lineWidth = Math.max(2, fs * 0.12);
      ctx.strokeStyle = TEXT_OUTLINE;
      ctx.strokeText(shown, 0, 0);
    }
    ctx.fillStyle = tx.color;
    ctx.fillText(shown, 0, 0);
    ctx.restore();
  }
  // 4) takarir aktif (satu yang menang — bawah tengah)
  const cap = captionAt(tl, t);
  if (cap) {
    const lay = captionLayout(dims, cap.text);
    ctx.font = `600 ${lay.size}px ${VEDIT_FONT_STACK}`;
    ctx.textBaseline = 'alphabetic';
    // R123 — KARAOKE (port "karaoke-style subtitles" OpenReel): kata disorot
    // satu-satu sepanjang jendelanya — yang sudah "dinyanyikan" (indeks <=
    // kata aktif) KUNING, yang belum putih pudar. Pemenggalan baris tetap
    // pakai captionLayout (2 baris maks) supaya teks panjang tak meluber;
    // posisi kata diukur per-bingkai (pratinjau & hasil identik).
    const kw = veKaraokeWord(cap, t);
    if (kw >= 0) {
      ctx.textAlign = 'left';
      let gi = 0;
      const sp = ctx.measureText(' ').width;
      lay.lines.forEach((ln, i) => {
        const y = lay.y - (lay.lines.length - 1 - i) * lay.size * 1.18;
        const words = ln.split(/\s+/).filter(Boolean);
        const ws = words.map((w) => ctx.measureText(w).width);
        const total = ws.reduce((a, b) => a + b, 0) + sp * Math.max(0, words.length - 1);
        let x = dims.w / 2 - total / 2;
        words.forEach((w, k) => {
          ctx.lineWidth = Math.max(2, lay.size * 0.14);
          ctx.strokeStyle = TEXT_OUTLINE;
          ctx.strokeText(w, x, y);
          ctx.fillStyle = gi + k <= kw ? '#ffe066' : 'rgba(255,255,255,0.55)';
          ctx.fillText(w, x, y);
          x += (ws[k] ?? 0) + sp;
        });
        gi += words.length;
      });
      ctx.textAlign = 'center';
    } else {
      // takarir biasa (perilaku lama — utuh)
      ctx.textAlign = 'center';
      lay.lines.forEach((ln, i) => {
        const y = lay.y - (lay.lines.length - 1 - i) * lay.size * 1.18;
        ctx.lineWidth = Math.max(2, lay.size * 0.14);
        ctx.strokeStyle = TEXT_OUTLINE;
        ctx.strokeText(ln, dims.w / 2, y);
        ctx.fillStyle = '#fff';
        ctx.fillText(ln, dims.w / 2, y);
      });
    }
  }
  // 5) tanda air yayasan
  if (tl.watermark) {
    const wm = watermarkLayout(dims, tl.watermarkText);
    ctx.font = `500 ${wm.size}px ${VEDIT_FONT_STACK}`;
    ctx.textAlign = 'right';
    ctx.textBaseline = 'alphabetic';
    ctx.fillStyle = 'rgba(255,255,255,0.75)';
    ctx.shadowColor = 'rgba(0,0,0,0.6)';
    ctx.shadowBlur = Math.max(2, wm.size * 0.3);
    ctx.fillText(wm.text, wm.x, wm.y);
    ctx.shadowBlur = 0;
  }
  // 6) R122 — TRANSISI masuk/keluar (port "transitions" OpenReel): tutupan
  //    PALING AKHIR — menutup SEMUA lapisan (pola CapCut dip-to-black/white).
  drawTransCover(ctx, dims, veTransAmount(tl, t));
}

/** Takarir aktif pada detik t — dipakai UI untuk pratinjau cepat (murni). */
export function captionTextAt(tl: VeditTimeline, t: number): string | null {
  const c: VeditCaption | null = captionAt(tl, t);
  return c ? c.text : null;
}

/** Daftar teks aktif pada detik t (murni — untuk uji jendela). */
export function activeTexts(tl: VeditTimeline, t: number): VeditText[] {
  return overlaysAt(tl, t).texts;
}
