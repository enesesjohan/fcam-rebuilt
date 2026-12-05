// R56: WaveMeter — penggambar gelombang audio REAL-TIME yang ringan.
// R57: dua gaya mengikuti masukan staf:
//  - WaveMeter  : gelombang TIMELINE — riwayat mengalir KANAN→KIRI seperti
//                 perekam suara iOS/WhatsApp; tinggi bar mengikuti naik-turun
//                 desibel suara yang masuk (dipakai modal Rekam audio).
//  - PeakMeter  : meter puncak gaya alat rekam — bar tersegmen hijau→kuning→
//                 merah + tanda puncak (peak-hold), label MONO atau L/R,
//                 dipakai saat merekam VIDEO (pojok kiri bawah, semi-transparan).
// Prinsip hemat sumber daya (tetap dari R56): analyser saja TANPA tersambung
// ke destination (tidak mengubah yang direkam MediaRecorder), gambar maksimal
// ±30 fps, dan berhenti total (raf dibatalkan, AudioContext ditutup) saat
// dilepas. Butuh izin mikrofon? Tidak — hanya menempel pada stream yang HIDUP.

/** Level RMS dari data domain-waktu (0..255, pusat 128) → 0..1.
 *  Gain 1.6 supaya suara bicara normal terlihat jelas (fungsi murni, ada uji). */
export function timeDomainLevel(buf: Uint8Array): number {
  if (!buf || buf.length === 0) return 0;
  let sum = 0;
  for (let i = 0; i < buf.length; i++) {
    const d = ((buf[i] ?? 128) - 128) / 128;
    sum += d * d;
  }
  return Math.min(1, Math.sqrt(sum / buf.length) * 1.6);
}

/** Puncak sesaat dari data domain-waktu → 0..1 (meter puncak). */
export function peakLevel(buf: Uint8Array): number {
  if (!buf || buf.length === 0) return 0;
  let mx = 0;
  for (let i = 0; i < buf.length; i++) {
    const d = Math.abs(((buf[i] ?? 128) - 128) / 128);
    if (d > mx) mx = d;
  }
  return Math.min(1, mx * 1.12); // sedikit gain — mic ponsel sering pelan
}

/** Tambah satu sampel level ke riwayat bergulir (terbaru di akhir array);
 *  panjang dibatasi `cap` — yang lama terdorong keluar (fungsi murni, ada uji). */
export function pushLevel(hist: number[], v: number, cap: number): number[] {
  const c = Math.max(1, Math.floor(cap));
  const clamped = Math.min(1, Math.max(0, Number.isFinite(v) ? v : 0));
  const base = hist.length >= c ? hist.slice(hist.length - c + 1) : hist.slice();
  base.push(clamped);
  return base;
}

/** Warna segmen meter puncak pada posisi 0..1 — hijau aman, kuning waspada,
 *  merah kepenuhan (ambang dipilih agar bicara normal hijau–kuning). */
export function segColor(frac: number): string {
  const f = Math.min(1, Math.max(0, frac));
  if (f < 0.62) return '#34c759'; // hijau
  if (f < 0.85) return '#ffd60a'; // kuning
  return '#ff453a'; // merah
}

/** Warna aksen tema — dibaca sekali (fallback amber). */
function accentColor(fallback = '#ff9f0a'): string {
  try {
    const v = getComputedStyle(document.documentElement).getPropertyValue('--accent').trim();
    return v || fallback;
  } catch { return fallback; }
}

/** Ukuran kanvas mengikuti CSS × dpr (maks 2). */
function fit(cv: HTMLCanvasElement): Fitted | null {
  const dpr = Math.min(2, window.devicePixelRatio || 1);
  const W = cv.clientWidth, H = cv.clientHeight;
  if (!W || !H) return null;
  const pw = Math.round(W * dpr), ph = Math.round(H * dpr);
  if (cv.width !== pw || cv.height !== ph) { cv.width = pw; cv.height = ph; }
  const g = cv.getContext('2d');
  if (!g) return null;
  return { g, pw, ph, dpr };
}

type Fitted = { g: CanvasRenderingContext2D; pw: number; ph: number; dpr: number };

/** Nyalakan AnalyserNode pada stream (tanpa destination). */
function makeAnalyser(actx: AudioContext, stream: MediaStream, fftSize: number): { src: MediaStreamAudioSourceNode; an: AnalyserNode } {
  const src = actx.createMediaStreamSource(stream);
  const an = actx.createAnalyser();
  an.fftSize = fftSize;
  an.smoothingTimeConstant = 0; // smoothing kita sendiri supaya peak jujur
  src.connect(an); // sengaja TIDAK ke destination — hanya mengukur
  return { src, an };
}

/* ------------------------------------------------------------------ */
/* WaveMeter — gelombang bergulir kanan→kiri (rekam suara)             */
/* ------------------------------------------------------------------ */
export class WaveMeter {
  private ctx: AudioContext | null = null;
  private src: MediaStreamAudioSourceNode | null = null;
  private an: AnalyserNode | null = null;
  private raf = 0;
  private last = 0;
  private paused = false;
  private cv: HTMLCanvasElement | null = null;
  private buf = new Uint8Array(0);
  private hist: number[] = [];
  private color = '#ff9f0a';

  /** Tempelkan ke stream yang sudah hidup + canvas tujuan. false = tidak didukung (diam saja). */
  attach(stream: MediaStream, cv: HTMLCanvasElement): boolean {
    try {
      const AC: typeof AudioContext | undefined = window.AudioContext || (window as unknown as { webkitAudioContext?: typeof AudioContext }).webkitAudioContext;
      if (!AC || !stream) return false;
      this.detach();
      const actx = new AC();
      const { src, an } = makeAnalyser(actx, stream, 2048); // domain-waktu: makin besar makin halus RMS
      this.ctx = actx; this.src = src; this.an = an;
      this.buf = new Uint8Array(an.fftSize);
      this.cv = cv; this.paused = false; this.hist = []; this.color = accentColor();
      void actx.resume?.().catch(() => { /* biarkan — beberapa browser menyala sendiri */ });
      this.raf = requestAnimationFrame(this.tick);
      return true;
    } catch {
      this.detach();
      return false;
    }
  }

  /** Jeda menggambar (mis. perekaman dijeda) — riwayat terakhir dipertahankan. */
  setPaused(b: boolean) { this.paused = b; }

  detach() {
    if (this.raf) cancelAnimationFrame(this.raf);
    this.raf = 0;
    try { this.src?.disconnect(); } catch { /* */ }
    this.src = null; this.an = null; this.cv = null; this.hist = []; this.paused = false;
    const c = this.ctx; this.ctx = null;
    if (c) { try { void c.close(); } catch { /* */ } }
  }

  private tick = (t: number) => {
    this.raf = requestAnimationFrame(this.tick);
    if (t - this.last < 33) return; // ±30 fps — cukup halus, hemat baterai
    this.last = t;
    const an = this.an, cv = this.cv;
    if (!an || !cv) return;
    if (!this.paused) {
      an.getByteTimeDomainData(this.buf);
      this.hist = pushLevel(this.hist, timeDomainLevel(this.buf), 720); // cap besar; dipangkas ulang saat menggambar
    }
    this.draw(cv);
  };

  private draw(cv: HTMLCanvasElement) {
    const f = fit(cv);
    if (!f) return;
    const { g, pw, ph, dpr } = f;
    g.clearRect(0, 0, pw, ph);
    const step = Math.max(3, Math.round(3 * dpr)); // lebar bar + jarak
    const cap = Math.max(1, Math.floor(pw / step));
    const hist = this.hist.length > cap ? this.hist.slice(this.hist.length - cap) : this.hist;
    const n = hist.length;
    if (!n) return;
    const bw = Math.max(1, step - Math.max(1, Math.round(dpr)));
    g.fillStyle = this.color;
    for (let i = 0; i < n; i++) {
      const v = hist[i];
      const h = Math.max(2 * dpr, v * (ph - 2 * dpr));
      const x = pw - (n - i) * step; // terbaru menempel kanan, lama mengalir ke kiri
      const y = (ph - h) / 2;        // simetris atas-bawah (gaya perekam suara)
      if (typeof g.roundRect === 'function') {
        g.beginPath();
        g.roundRect(x, y, bw, h, Math.min(bw / 2, 2 * dpr));
        g.fill();
      } else g.fillRect(x, y, bw, h);
    }
  }
}

/** R86: tata letak meter puncak KOMPAK — pil ramping (CSS 112×40) seukuran
 *  tombol Ambil Frame: 12 segmen, label L/R/MONO mengecil, dua baris muat
 *  rapi. Murni — diuji di tests/r86-lapangan.test.ts. */
export function peakLayout(pw: number, ph: number, dpr: number, stereo: boolean): { rows: number; pad: number; labW: number; rowH: number; barW: number; segN: number; segGap: number; segW: number; segH: number } {
  const rows = stereo ? 2 : 1;
  const pad = Math.max(2, Math.round(2.5 * dpr));
  const labW = Math.round((stereo ? 12 : 26) * dpr);
  const rowH = (ph - pad * (rows + 1)) / rows;
  const barW = Math.max(0, pw - labW - pad * 2);
  const segN = 12;
  const segGap = Math.max(1, Math.round(dpr));
  const segW = (barW - segGap * (segN - 1)) / segN;
  const segH = Math.max(2, rowH - segGap * 2);
  return { rows, pad, labW, rowH, barW, segN, segGap, segW, segH };
}

/* ------------------------------------------------------------------ */
/* PeakMeter — meter puncak L/R hijau→kuning→merah (rekam video)       */
/* ------------------------------------------------------------------ */
export class PeakMeter {
  private ctx: AudioContext | null = null;
  private src: MediaStreamAudioSourceNode | null = null;
  private anL: AnalyserNode | null = null;
  private anR: AnalyserNode | null = null;
  private raf = 0;
  private last = 0;
  private cv: HTMLCanvasElement | null = null;
  private bL = new Uint8Array(0);
  private bR = new Uint8Array(0);
  private disp = [0, 0];
  private hold = [0, 0];
  private holdAt = [0, 0];
  private stereo = false;

  attach(stream: MediaStream, cv: HTMLCanvasElement): boolean {
    try {
      const AC: typeof AudioContext | undefined = window.AudioContext || (window as unknown as { webkitAudioContext?: typeof AudioContext }).webkitAudioContext;
      if (!AC || !stream) return false;
      this.detach();
      const actx = new AC();
      const src = actx.createMediaStreamSource(stream);
      const split = actx.createChannelSplitter(2);
      src.connect(split); // mengukur saja — tidak ke destination
      const anL = actx.createAnalyser(); anL.fftSize = 1024; anL.smoothingTimeConstant = 0;
      const anR = actx.createAnalyser(); anR.fftSize = 1024; anR.smoothingTimeConstant = 0;
      split.connect(anL, 0); split.connect(anR, 1);
      this.ctx = actx; this.src = src; this.anL = anL; this.anR = anR;
      this.bL = new Uint8Array(anL.fftSize);
      this.bR = new Uint8Array(anR.fftSize);
      this.cv = cv; this.disp = [0, 0]; this.hold = [0, 0]; this.holdAt = [0, 0];
      // Deteksi saluran: settings.channelCount jujur di Chrome; kalau tidak
      // dilaporkan (Safari lama) anggap mono — bisa "naik kelas" live bila
      // saluran kanan terbukti bersuara (lihat tick).
      let ch = 1;
      try { const s = stream.getAudioTracks()[0]?.getSettings?.(); if (s && typeof s.channelCount === 'number' && s.channelCount >= 2) ch = 2; } catch { /* mono */ }
      this.stereo = ch >= 2;
      void actx.resume?.().catch(() => { /* */ });
      this.raf = requestAnimationFrame(this.tick);
      return true;
    } catch {
      this.detach();
      return false;
    }
  }

  detach() {
    if (this.raf) cancelAnimationFrame(this.raf);
    this.raf = 0;
    try { this.src?.disconnect(); } catch { /* */ }
    this.src = null; this.anL = null; this.anR = null; this.cv = null;
    const c = this.ctx; this.ctx = null;
    if (c) { try { void c.close(); } catch { /* */ } }
  }

  private tick = (t: number) => {
    this.raf = requestAnimationFrame(this.tick);
    if (t - this.last < 33) return; // ±30 fps
    this.last = t;
    const cv = this.cv, aL = this.anL, aR = this.anR;
    if (!cv || !aL || !aR) return;
    aL.getByteTimeDomainData(this.bL);
    aR.getByteTimeDomainData(this.bR);
    const lv = [peakLevel(this.bL), peakLevel(this.bR)];
    if (!this.stereo && lv[1] > 0.02) this.stereo = true; // kanan ternyata hidup → tampilkan L/R
    for (let c = 0; c < 2; c++) {
      // serang instan, lepas perlahan (~250 ms) — perilaku meter analog
      this.disp[c] = Math.max(lv[c], this.disp[c] * 0.86);
      if (lv[c] >= this.hold[c]) { this.hold[c] = lv[c]; this.holdAt[c] = t; }
      else if (t - this.holdAt[c] > 700) this.hold[c] = Math.max(this.disp[c], this.hold[c] - 0.03);
    }
    this.draw(cv);
  };

  private draw(cv: HTMLCanvasElement) {
    const f = fit(cv);
    if (!f) return;
    const { g, pw, ph, dpr } = f;
    g.clearRect(0, 0, pw, ph);
    // R86: tata letak kompak via peakLayout (murni, diuji) — pil ramping
    // 112×40 seukuran tombol Ambil Frame (dulu kotak 138×40, 16 segmen).
    const L = peakLayout(pw, ph, dpr, this.stereo);
    for (let r = 0; r < L.rows; r++) {
      const chIdx = this.stereo ? r : 0;
      const y = L.pad + r * (L.rowH + L.pad);
      // label saluran
      g.font = '700 ' + Math.max(7, Math.round((this.stereo ? 7.5 : 8.5) * dpr)) + 'px -apple-system, system-ui, sans-serif';
      g.textBaseline = 'middle';
      g.fillStyle = 'rgba(255,255,255,.75)';
      g.fillText(this.stereo ? (r === 0 ? 'L' : 'R') : 'MONO', L.pad, y + L.rowH / 2);
      // bar tersegmen
      const lit = this.disp[chIdx] * L.segN;
      for (let s = 0; s < L.segN; s++) {
        const x = L.labW + L.pad + s * (L.segW + L.segGap);
        const on = s < lit;
        g.fillStyle = on ? segColor(s / (L.segN - 1)) : 'rgba(255,255,255,.13)';
        if (typeof g.roundRect === 'function') {
          g.beginPath();
          g.roundRect(x, y + (L.rowH - L.segH) / 2, Math.max(1, L.segW), L.segH, Math.min(L.segW / 2, 2 * dpr));
          g.fill();
        } else g.fillRect(x, y + (L.rowH - L.segH) / 2, Math.max(1, L.segW), L.segH);
      }
      // tanda puncak (peak-hold) — segmen terang pada level tertinggi
      const hp = Math.min(L.segN - 1, Math.floor(this.hold[chIdx] * L.segN));
      if (this.hold[chIdx] > 0.03) {
        g.fillStyle = '#ffffff';
        const x = L.labW + L.pad + hp * (L.segW + L.segGap);
        if (typeof g.roundRect === 'function') {
          g.beginPath();
          g.roundRect(x, y + (L.rowH - L.segH) / 2, Math.max(1, L.segW), L.segH, Math.min(L.segW / 2, 2 * dpr));
          g.fill();
        } else g.fillRect(x, y + (L.rowH - L.segH) / 2, Math.max(1, L.segW), L.segH);
      }
    }
  }
}
