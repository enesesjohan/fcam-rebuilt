// R61: mesin zoom gestural untuk media di Detail (foto & video) — klien murni.
// Prinsip ARBITRASI GESTURE (biar tidak bentrok dengan fitur lama):
//  - 1 jari saat scale = 1  → BUKAN milik mesin ini (biarkan usap antar-item R57
//    dan tekan-tahan R59 tetap jalan seperti biasa; mesin TIDAK mencegah apa pun).
//  - 2 jari (pinch)         → milik mesin ini: zoom di sekitar titik tengah dua jari.
//  - 1 jari saat scale > 1  → milik mesin ini: geser (pan) foto/video yang sedang zoom.
//  - double-tap             → toggle 1x <-> 2.5x pada titik tap (disambiguasi ~260 ms dari tap tunggal).
//  - wheel / trackpad       → zoom di posisi kursor (desktop; panel kanan dual-pane R60).
//  - lepas jari saat scale < 1 → karet gelang: snap balik ke 1x.
// Matematika inti = fungsi murni (teruji unit); kelas PinchZoom hanya pembungkus DOM tipis.

export interface ZoomState { s: number; tx: number; ty: number }
export interface Pt { x: number; y: number }
export interface Box { w: number; h: number }

/** R104: geometri nyata media di viewport — kunci zoom TEPAT DI TITIK JARI.
 *  - media : ukuran ASLI media (belum dikali scale) — dahulu kelas mengirim
 *            ukuran VIEWPORT ke fungsi murni (padahal paramernya ukuran konten)
 *            → jangkauan geser & klem salah saat media tidak memenuhi viewport.
 *  - view  : ukuran viewport (area yang memotong media).
 *  - off   : posisi layout media DI DALAM viewport (jarak pojok kiri-atas media
 *            ke pojok kiri-atas viewport, sebelum transform). Semua koordinat
 *            jari dikonversi ke ruang lokal media: lokal = viewport − off. */
export interface Geom { media: Box; view: Box; off: Pt }

export const Z_MIN = 1;      // batas bawah saat settle (karet gelang boleh turun di bawah ini SEBENTAR)
export const Z_RUBBER = 0.5; // boleh sejenak saat gesture, di-snap balik saat jari lepas
export const Z_MAX = 5;      // batas atas zoom
export const Z_TAP = 2.5;    // target zoom double-tap

export const clampScale = (s: number, min = Z_RUBBER, max = Z_MAX): number => Math.min(max, Math.max(min, s));

/** Jarak dua titik. */
export const dist = (a: Pt, b: Pt): number => Math.hypot(a.x - b.x, a.y - b.y);

/** Titik tengah dua titik. */
export const mid = (a: Pt, b: Pt): Pt => ({ x: (a.x + b.x) / 2, y: (a.y + b.y) / 2 });

/**
 * Zoom dengan mempertahankan titik (px,py) layar tetap menempel pada titisi konten yang sama
 * (transform: translate(tx,ty) scale(s), origin 0 0 → layar = t + s·konten).
 */
export function zoomAt(st: ZoomState, factor: number, px: number, py: number, max = Z_MAX): ZoomState {
  const s = clampScale(st.s * factor, Z_MIN, max);
  const k = s / st.s;
  return { s, tx: px - (px - st.tx) * k, ty: py - (py - st.ty) * k };
}

/** Batasi geseran supaya media tidak hilang dari layar (longgar `slack` px agar terasa elastis).
 *  R104: dengan `geom` klemnya AKURAT — tepi media tidak boleh melewati tepi viewport
 *  (media lebih kecil dari viewport → dikunci di tengah, boleh melenceng `slack`).
 *  Tanpa `geom` (kompat lama): box dianggap ukuran media = ukuran viewport. */
export function clampPan(st: ZoomState, box: Box, slack = 48, geom?: Geom): ZoomState {
  if (!geom) {
    const mx = (box.w * (Math.max(st.s, 1) - 1)) / 2 + slack;
    const my = (box.h * (Math.max(st.s, 1) - 1)) / 2 + slack;
    return { s: st.s, tx: Math.min(mx, Math.max(-mx, st.tx)), ty: Math.min(my, Math.max(-my, st.ty)) };
  }
  const axis = (t: number, m: number, v: number, o: number): number => {
    const penuh = m * st.s >= v;
    if (!penuh) {
      // media tidak menutupi viewport pada skala ini → tetap di tengah (± slack)
      const c = (v - m * st.s) / 2 - o;
      return Math.min(c + slack, Math.max(c - slack, t));
    }
    // media menutupi viewport → tepi kiri/atas media ≤ tepi kiri/atas viewport
    //   dan tepi kanan/bawah media ≥ tepi kanan/bawah viewport (± slack utk rasa elastis)
    const lo = v - o - m * st.s - slack;
    const hi = -o + slack;
    return Math.min(hi, Math.max(lo, t));
  };
  return { s: st.s, tx: axis(st.tx, box.w, geom.view.w, geom.off.x), ty: axis(st.ty, box.h, geom.view.h, geom.off.y) };
}

/**
 * Hasil gerakan pinch: dua jari dari pasangan (a0,b0) ke (a1,b1).
 * Titik konten yang di bawah titik tengah AWAL berakhir tepat di titik tengah AKHIR
 * (dua jari membesar + bergeser = zoom sekaligus pan), lalu diklem.
 * R104: semua titik DI RUANG LOKAL MEDIA (viewport − off); `box` = ukuran media.
 */
export function pinchUpdate(prev: ZoomState, a0: Pt, b0: Pt, a1: Pt, b1: Pt, box: Box, max = Z_MAX, geom?: Geom): ZoomState {
  const d0 = Math.max(1, dist(a0, b0));
  const d1 = Math.max(1, dist(a1, b1));
  const s = clampScale(prev.s * (d1 / d0), Z_RUBBER, max);
  const k = s / prev.s;
  const m0 = mid(a0, b0);
  const m1 = mid(a1, b1);
  return clampPan({ s, tx: m1.x - k * (m0.x - prev.tx), ty: m1.y - k * (m0.y - prev.ty) }, box, 48, geom);
}

/** Geser satu jari (hanya relevan saat scale > 1). R104: box = ukuran media. */
export function panBy(st: ZoomState, dx: number, dy: number, box: Box, slack = 48, geom?: Geom): ZoomState {
  return clampPan({ ...st, tx: st.tx + dx, ty: st.ty + dy }, box, slack, geom);
}

/** Double-tap: sudah zoom → balik 1x; belum → zoom ke `target` pada titik tap.
 *  R104: `box` = ukuran media; titik tap di ruang lokal media. */
export function doubleTap(st: ZoomState, px: number, py: number, box: Box, target = Z_TAP, geom?: Geom): ZoomState {
  if (st.s > 1.05) return { s: 1, tx: 0, ty: 0 };
  return clampPan(zoomAt({ s: 1, tx: 0, ty: 0 }, target, px, py), box, 48, geom);
}

/** Faktor zoom per step wheel (deltaY < 0 = scroll atas = perbesar). */
export const wheelFactor = (deltaY: number): number => Math.exp(-deltaY * 0.0015);

/** Jari lepas: kalau sempat turun di bawah 1x (karet gelang) → snap balik ke 1x. */
export function settle(st: ZoomState): ZoomState {
  return st.s < Z_MIN ? { s: 1, tx: 0, ty: 0 } : st;
}

/** CSS transform untuk elemen media. */
export const transformCss = (st: ZoomState): string =>
  `translate(${st.tx.toFixed(2)}px, ${st.ty.toFixed(2)}px) scale(${st.s.toFixed(4)})`;

/** Interpolasi ease-out kubik untuk animasi snap (t dijemakan 0..1). */
export const tween = (from: number, to: number, t: number): number =>
  from + (to - from) * (1 - Math.pow(1 - Math.min(1, Math.max(0, t)), 3));

export interface PinchZoomOpts {
  max?: number;
  /** Callback zoom berubah (untuk indikator/tombol reset di UI Detail). */
  onZoom?: (st: ZoomState) => void;
  /** Tap tunggal — sudah disambiguasi dari double-tap (tunda ~260 ms). */
  onTap?: (p: Pt) => void;
  /** Double-tap terdeteksi pada titik (koordinat lokal elemen). */
  onDoubleTap?: (p: Pt) => void;
}

/**
 * Pembungkus DOM tipis. Pasang di VIEWPORT (elemen pembungkus media, diberi
 * `touch-action: none` oleh integrasi) + TARGET (elemen yang di-transform).
 * Semua logika matematika memakai fungsi murni di atas — kelas ini hanya
 * melacak pointer dan menerapkan hasil.
 */
export class PinchZoom {
  private pointers = new Map<number, Pt>();
  private st: ZoomState = { s: 1, tx: 0, ty: 0 };
  private panStart: { p: Pt; st: ZoomState } | null = null;
  private pinchStart: { a: Pt; b: Pt; st: ZoomState } | null = null;
  private downAt = 0;
  private moved = false;
  private lastTap: { t: number; p: Pt } | null = null;
  private tapTimer: ReturnType<typeof setTimeout> | null = null;
  private el: HTMLElement | null = null;
  private target: HTMLElement | null = null;
  private box: Box = { w: 1, h: 1 };
  // R104: geometri nyata (ukuran media + posisi layout di viewport) — kunci zoom di titik jari
  private off: Pt = { x: 0, y: 0 };
  private media: Box = { w: 1, h: 1 };
  private cleanups: Array<() => void> = [];
  private opts: Required<Pick<PinchZoomOpts, 'max'>> & PinchZoomOpts;

  constructor(opts: PinchZoomOpts = {}) {
    this.opts = { max: opts.max ?? Z_MAX, ...opts };
  }

  get state(): ZoomState { return { ...this.st }; }
  get isZoomed(): boolean { return this.st.s > 1.01; }

  attach(el: HTMLElement, target: HTMLElement): this {
    if (this.el) this.detach();
    this.el = el;
    this.target = target;
    this.refresh();
    const onDown = (e: PointerEvent) => this.onDown(e);
    const onMove = (e: PointerEvent) => this.onMove(e);
    const onUp = (e: PointerEvent) => this.onUp(e);
    const onWheel = (e: WheelEvent) => {
      // wheel di area media = zoom kita (bawaan browser sudah dibunuh global oleh R61 lapis CSS/meta)
      e.preventDefault();
      this.refresh();
      const r = this.el!.getBoundingClientRect();
      const p = this.toLocal(e.clientX - r.left, e.clientY - r.top);
      this.apply(zoomAt(this.st, wheelFactor(e.deltaY), p.x, p.y, this.opts.max));
    };
    el.addEventListener('pointerdown', onDown);
    el.addEventListener('pointermove', onMove);
    el.addEventListener('pointerup', onUp);
    el.addEventListener('pointercancel', onUp);
    el.addEventListener('wheel', onWheel, { passive: false });
    this.cleanups.push(() => {
      el.removeEventListener('pointerdown', onDown);
      el.removeEventListener('pointermove', onMove);
      el.removeEventListener('pointerup', onUp);
      el.removeEventListener('pointercancel', onUp);
      el.removeEventListener('wheel', onWheel);
    });
    // R104: ukuran media berubah setelah berkas termuat / jendela diubah —
    // ukur ulang geometri otomatis (transform TIDAK memicu ResizeObserver,
    // jadi aman terhadap zoom yang sedang berjalan).
    const ro = new ResizeObserver(() => this.refresh());
    ro.observe(el);
    ro.observe(target);
    this.cleanups.push(() => ro.disconnect());
    return this;
  }

  detach(): void {
    if (this.tapTimer) clearTimeout(this.tapTimer);
    this.cleanups.forEach((f) => f());
    this.cleanups = [];
    this.pointers.clear();
    this.panStart = null;
    this.pinchStart = null;
    this.el = null;
    this.target = null;
  }

  /** Ukur ulang viewport (panggil saat ganti media / resize panel).
   *  R104: sekaligus mengukur ukuran ASLI media + posisi layout-nya di viewport.
   *  Posisi layout dipulihkan dari rect sekarang dikurangi translate yang aktif
   *  (transform-origin 0 0 → pojok kiri-atas berpindah persis sebesar translate). */
  refresh(): void {
    if (!this.el || !this.target) return;
    const r = this.el.getBoundingClientRect();
    const tr = this.target.getBoundingClientRect();
    const s = this.st.s > 0.01 ? this.st.s : 1;
    this.off = { x: (tr.left - this.st.tx) - r.left, y: (tr.top - this.st.ty) - r.top };
    this.media = { w: Math.max(1, tr.width / s), h: Math.max(1, tr.height / s) };
    this.box = { w: Math.max(1, r.width), h: Math.max(1, r.height) };
  }

  /** R104: geometri untuk fungsi murni — undefined bila belum terpasang. */
  private geom(): Geom | undefined {
    if (!this.el || !this.target) return undefined;
    return { media: this.media, view: this.box, off: this.off };
  }

  /** R104: koordinat viewport → koordinat lokal media (asal transform). */
  private toLocal(vx: number, vy: number): Pt {
    return { x: vx - this.off.x, y: vy - this.off.y };
  }

  /** Snap balik ke 1x (tombol reset / ganti item). */
  reset(): void { this.apply({ s: 1, tx: 0, ty: 0 }); }

  /** Tombol +/− : zoom di pusat viewport. */
  zoomBy(factor: number): void {
    this.refresh();
    const c = this.toLocal(this.box.w / 2, this.box.h / 2);
    this.apply(zoomAt(this.st, factor, c.x, c.y, this.opts.max));
  }

  /** Ganti media / item: paksa kembali 1x tanpa callback. */
  hardReset(): void {
    this.st = { s: 1, tx: 0, ty: 0 };
    this.pointers.clear();
    this.panStart = null;
    this.pinchStart = null;
    this.apply(this.st, true);
  }

  private apply(st: ZoomState, silent = false): void {
    this.st = st;
    if (this.target) this.target.style.transform = transformCss(st);
    if (!silent) this.opts.onZoom?.(this.state);
  }

  private onDown(e: PointerEvent): void {
    if (!this.el) return;
    this.refresh(); // R104: geometri terkini (media bisa saja baru selesai termuat)
    const r = this.el.getBoundingClientRect();
    const p = this.toLocal(e.clientX - r.left, e.clientY - r.top);
    this.pointers.set(e.pointerId, p);
    try { this.el.setPointerCapture(e.pointerId); } catch { /* abaikan: pointer sudah lepas */ }
    this.downAt = Date.now();
    this.moved = false;
    if (this.pointers.size === 2) {
      const [a, b] = [...this.pointers.values()];
      this.pinchStart = { a, b, st: this.st };
      this.panStart = null; // pinch menang atas pan
    } else if (this.pointers.size === 1 && this.st.s > 1.01) {
      this.panStart = { p, st: this.st };
    }
  }

  private onMove(e: PointerEvent): void {
    if (!this.el || !this.pointers.has(e.pointerId)) return;
    const r = this.el.getBoundingClientRect();
    const p = this.toLocal(e.clientX - r.left, e.clientY - r.top);
    const prev = this.pointers.get(e.pointerId)!;
    if (Math.hypot(p.x - prev.x, p.y - prev.y) > 2) this.moved = true;
    this.pointers.set(e.pointerId, p);
    if (this.pointers.size >= 2 && this.pinchStart) {
      const pts = [...this.pointers.values()];
      const { a, b, st } = this.pinchStart;
      this.apply(pinchUpdate(st, a, b, pts[0], pts[1], this.media, this.opts.max, this.geom()));
      e.preventDefault();
    } else if (this.pointers.size === 1 && this.panStart) {
      const { p: p0, st: s0 } = this.panStart;
      this.apply(panBy(s0, p.x - p0.x, p.y - p0.y, this.media, 48, this.geom()));
      e.preventDefault();
    }
  }

  private onUp(e: PointerEvent): void {
    const had = this.pointers.delete(e.pointerId);
    if (!had || !this.el) return;
    const wasPinch = !!this.pinchStart;
    if (this.pointers.size === 0) {
      const quick = Date.now() - this.downAt < 260;
      if (wasPinch || this.panStart) {
        this.apply(settle(this.st)); // karet gelang: <1x → snap 1x
      } else if (quick && !this.moved) {
        this.handleTap(e);
      }
      this.pinchStart = null;
      this.panStart = null;
    } else if (this.pointers.size === 1) {
      // dari pinch → pan: jangkar ulang ke jari tersisa
      const [p] = [...this.pointers.values()];
      this.pinchStart = null;
      this.panStart = this.st.s > 1.01 ? { p, st: this.st } : null;
    }
  }

  private handleTap(e: PointerEvent): void {
    if (!this.el) return;
    const r = this.el.getBoundingClientRect();
    const p = this.toLocal(e.clientX - r.left, e.clientY - r.top);
    const t = Date.now();
    const last = this.lastTap;
    this.lastTap = { t, p };
    if (last && t - last.t < 300 && Math.hypot(p.x - last.p.x, p.y - last.p.y) < 32) {
      // double-tap: batalkan tap tunggal yang tertunda, jalankan aksi zoom
      if (this.tapTimer) { clearTimeout(this.tapTimer); this.tapTimer = null; }
      this.lastTap = null;
      this.apply(doubleTap(this.st, p.x, p.y, this.media, this.opts.max >= Z_TAP ? Z_TAP : this.opts.max, this.geom()));
      this.opts.onDoubleTap?.(p);
    } else {
      // tap tunggal: tunda untuk memberi ruang kemungkinan tap kedua
      if (this.tapTimer) clearTimeout(this.tapTimer);
      this.tapTimer = setTimeout(() => { this.tapTimer = null; this.opts.onTap?.(p); }, 260);
    }
  }
}
