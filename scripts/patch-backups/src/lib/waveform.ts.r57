// R56: WaveMeter — penggambar gelombang audio REAL-TIME yang ringan.
// Dipakai di dua tempat: modal rekam suara (AudioRecorder) dan pil perekaman
// video (CameraScreen). Prinsip hemat sumber daya:
//  - satu AnalyserNode fftSize 512 (256 bin), TIDAK tersambung ke destination
//    (tidak mengubah apa pun yang didengar/direkam MediaRecorder);
//  - menggambar maksimal ±30 fps (bukan tiap rAF) + canvas kecil;
//  - berhenti total (raf dibatalkan, AudioContext ditutup) saat dilepas.
// Butuh izin mikrofon? Tidak — hanya menempel pada stream yang SUDAH hidup.

/** Bar hasil pembacaan FFT (data byte 0..255) → tinggi bar 0..1.
 *  Fungsi murni (ada unit test): jendela merata pada 55% bin bawah
 *  (frekuensi tinggi nyaris selalu kosong pada suara bicara), lalu
 *  dinormalisasi + dikunci minimal 0.04 supaya bar selihat sekali tetap tampak. */
export function sampleBars(freq: Uint8Array, bars: number): number[] {
  const n = Math.max(1, Math.min(96, Math.floor(bars)));
  if (!freq || freq.length === 0) return new Array<number>(n).fill(0.04);
  const usable = Math.max(1, Math.floor(freq.length * 0.55));
  const out: number[] = [];
  for (let i = 0; i < n; i++) {
    const a = Math.floor((i * usable) / n);
    const b = Math.max(a + 1, Math.floor(((i + 1) * usable) / n));
    let sum = 0;
    for (let j = a; j < b; j++) sum += freq[j] ?? 0;
    const v = sum / (b - a) / 255;
    out.push(Math.min(1, Math.max(0.04, v * 1.35)));
  }
  return out;
}

/** Warna bar — dibaca sekali dari tema (fallback amber). */
function accentColor(fallback = '#ff9f0a'): string {
  try {
    const v = getComputedStyle(document.documentElement).getPropertyValue('--accent').trim();
    return v || fallback;
  } catch { return fallback; }
}

export class WaveMeter {
  private ctx: AudioContext | null = null;
  private src: MediaStreamAudioSourceNode | null = null;
  private an: AnalyserNode | null = null;
  private raf = 0;
  private last = 0;
  private paused = false;
  private cv: HTMLCanvasElement | null = null;
  private buf = new Uint8Array(0);
  private bars: number[] = [];
  private color = '#ff9f0a';

  /** Tempelkan ke stream yang sudah hidup + canvas tujuan. false = tidak didukung (diam saja). */
  attach(stream: MediaStream, cv: HTMLCanvasElement): boolean {
    try {
      const AC: typeof AudioContext | undefined = window.AudioContext || (window as unknown as { webkitAudioContext?: typeof AudioContext }).webkitAudioContext;
      if (!AC || !stream) return false;
      this.detach();
      const actx = new AC();
      const src = actx.createMediaStreamSource(stream);
      const an = actx.createAnalyser();
      an.fftSize = 512;
      an.smoothingTimeConstant = 0.75;
      src.connect(an); // sengaja TIDAK ke destination — hanya mengukur
      this.ctx = actx; this.src = src; this.an = an;
      this.buf = new Uint8Array(an.frequencyBinCount);
      this.cv = cv; this.paused = false; this.color = accentColor();
      void actx.resume?.().catch(() => { /* biarkan — beberapa browser menyala sendiri */ });
      this.raf = requestAnimationFrame(this.tick);
      return true;
    } catch {
      this.detach();
      return false;
    }
  }

  /** Jeda menggambar (mis. perekaman dijeda) — gambar terakhir dipertahankan. */
  setPaused(b: boolean) { this.paused = b; }

  detach() {
    if (this.raf) cancelAnimationFrame(this.raf);
    this.raf = 0;
    try { this.src?.disconnect(); } catch { /* */ }
    this.src = null; this.an = null; this.cv = null; this.bars = []; this.paused = false;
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
      an.getByteFrequencyData(this.buf);
      this.bars = sampleBars(this.buf, 36);
    }
    this.draw(cv, this.bars);
  };

  private draw(cv: HTMLCanvasElement, bars: number[]) {
    const dpr = Math.min(2, window.devicePixelRatio || 1);
    const W = cv.clientWidth, H = cv.clientHeight;
    if (!W || !H) return;
    const pw = Math.round(W * dpr), ph = Math.round(H * dpr);
    if (cv.width !== pw || cv.height !== ph) { cv.width = pw; cv.height = ph; }
    const g = cv.getContext('2d');
    if (!g) return;
    g.clearRect(0, 0, pw, ph);
    const n = bars.length || 1;
    const gap = Math.max(1, Math.round(dpr));
    const bw = (pw - gap * (n - 1)) / n;
    g.fillStyle = this.color;
    for (let i = 0; i < n; i++) {
      const v = bars[i] ?? 0.04;
      const h = Math.max(2 * dpr, v * ph);
      const x = i * (bw + gap);
      const y = (ph - h) / 2;
      if (typeof g.roundRect === 'function') {
        g.beginPath();
        g.roundRect(x, y, Math.max(1, bw), h, Math.min(bw / 2, 2 * dpr));
        g.fill();
      } else {
        g.fillRect(x, y, Math.max(1, bw), h);
      }
    }
  }
}
