import { useEffect, useRef, useState, type ReactNode } from 'react';
import { gridPinchBegin, gridPinchEnd, pinchColsStep } from '../lib/gridpinch';

const GAP = 2;        // jarak antarsel (px)
const OVERSCAN = 4;   // baris cadangan di luar layar agar scroll mulus

/**
 * Galeri ribuan foto tanpa berat: hanya sel yang terlihat (plus cadangan) yang dirender.
 * Kolom menyesuaikan lebar layar; sel dibuat lebih besar di layar PC agar nyaman dilihat.
 *
 * R107: dua tambahan —
 *  - topPad: ruang kosong DI DALAM gulir sebelum sel pertama. Kepala galeri
 *    (tab + project + jumlah item + kepadatan kisi + pilihan tampilan) kini
 *    satu kartu pil MELAYANG DI DEPAN (pola pil navigasi) — isi galeri yang
 *    digulir LEWAT DI BAWAH kaca kartu, dimulai dari bawahnya kartu.
 *  - onPinchCols: CUBIT 2 jari di area grid mengubah kepadatan kisi — dibuka
 *    lebar = kolom berkurang, disempitkan = kolom bertambah (permintaan staf
 *    2026-12-02). Bendera gridPinch* memberi tahu kartu galeri bahwa cubit
 *    sedang berlangsung supaya tekan-lama Quick Look dibatalkan.
 */
export function VirtualGrid<T>({
  items, render, keyOf, ariaLabel, cols: colsWanted, topPad = 0, onPinchCols,
}: {
  items: T[];
  render: (item: T, index: number) => ReactNode;
  keyOf: (item: T, index: number) => string;
  ariaLabel: string;
  cols?: number; // R22: jumlah kolom tetap (kepadatan kisi); tanpa ini = otomatis
  topPad?: number; // R107: jarak atas DI DALAM guliran (kartu kepala melayang)
  onPinchCols?: (step: -1 | 1) => void; // R107: cubit → ubah jumlah kolom (-1 = berkurang)
}) {
  const ref = useRef<HTMLDivElement>(null);
  const [scrollTop, setScrollTop] = useState(0);
  const [vh, setVh] = useState(640);
  const [cw, setCw] = useState(360);

  useEffect(() => {
    const el = ref.current;
    if (!el) return;
    let raf = 0;
    const onScroll = () => {
      if (raf) return;
      raf = requestAnimationFrame(() => { raf = 0; setScrollTop(el.scrollTop); });
    };
    el.addEventListener('scroll', onScroll, { passive: true });
    const ro = new ResizeObserver(() => { setVh(el.clientHeight); setCw(el.clientWidth); });
    ro.observe(el);
    setVh(el.clientHeight); setCw(el.clientWidth);
    return () => { el.removeEventListener('scroll', onScroll); ro.disconnect(); if (raf) cancelAnimationFrame(raf); };
  }, []);

  // R107: jejak pointer aktif di area grid — untuk cubit 2 jari (kepadatan kisi).
  const pts = useRef(new Map<number, { x: number; y: number }>());
  const pinchBase = useRef(0); // jarak dua jari saat langkah terakhir
  const jarakDua = () => {
    const it = [...pts.current.values()];
    if (it.length < 2) return 0;
    return Math.hypot(it[0].x - it[1].x, it[0].y - it[1].y);
  };
  const lepasJari = (id: number) => {
    pts.current.delete(id);
    if (pts.current.size < 2) { pinchBase.current = 0; gridPinchEnd(); }
  };

  const minCell = cw >= 700 ? 150 : 110; // sel besar untuk PC, kecil untuk HP
  const cols = colsWanted && colsWanted > 0 ? Math.max(1, colsWanted) : Math.max(1, Math.floor((cw + GAP) / (minCell + GAP))); // R22: kepadatan manual
  const step = Math.max(1, (cw + GAP) / cols); // lebar sel + jarak antarkolom
  const rows = Math.ceil(items.length / cols);
  const firstRow = Math.max(0, Math.floor((scrollTop - topPad) / step) - OVERSCAN); // R107: kurangi jarak kartu kepala
  const lastRow = Math.min(rows, Math.ceil((scrollTop + vh - topPad) / step) + OVERSCAN);
  const start = firstRow * cols;
  const end = Math.min(items.length, lastRow * cols);
  const slice = items.slice(start, end);

  return (
    <div ref={ref} className="vgrid" role="grid" aria-label={ariaLabel}
      onPointerDown={(e) => {
        pts.current.set(e.pointerId, { x: e.clientX, y: e.clientY });
        if (pts.current.size === 2) { pinchBase.current = jarakDua(); gridPinchBegin(); }
      }}
      onPointerMove={(e) => {
        if (!pts.current.has(e.pointerId)) return;
        pts.current.set(e.pointerId, { x: e.clientX, y: e.clientY });
        if (pts.current.size >= 2 && pinchBase.current > 0) {
          const s = pinchColsStep(pinchBase.current, jarakDua());
          if (s !== 0) {
            if (onPinchCols) onPinchCols(s);
            pinchBase.current = jarakDua(); // langkah baru → rasio baru
            try { navigator.vibrate?.(8); } catch { /* iPhone tak punya getar */ }
          }
        }
      }}
      onPointerUp={(e) => lepasJari(e.pointerId)}
      onPointerCancel={(e) => lepasJari(e.pointerId)}
    >
      {topPad > 0 && <div style={{ height: topPad }} aria-hidden="true" />}
      <div style={{ position: 'relative', height: rows * step }}>
        {slice.map((it, i) => {
          const idx = start + i;
          const row = Math.floor(idx / cols);
          const col = idx % cols;
          return (
            <div key={keyOf(it, idx)} className="vgcell" style={{ top: row * step, left: col * step, width: step - GAP, height: step - GAP }}>
              {render(it, idx)}
            </div>
          );
        })}
      </div>
    </div>
  );
}
