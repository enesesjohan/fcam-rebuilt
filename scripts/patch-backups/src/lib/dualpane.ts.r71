// R60: Dual pane galeri — di layar lebar (PC / tablet mendatar), Detail foto
// menjadi panel kanan yang menempel; kisi galeri di kiri tetap hidup (klik
// kartu lain = item di panel kanan berganti, tanpa buka-tutup modal).
// Ambang & keputusan dipisah dari komponen supaya bisa diuji unit
// (tests/dualpane.test.ts); komponen tinggal memakai angka & fungsi ini.
import { useEffect, useState } from 'react';

/** Batas dual pane = breakpoint PC aplikasi (sidebar muncul, bnav hilang).
 *  HP (<960) & tablet tegak (768) tetap satu panel; PC & tablet mendatar
 *  (iPad landscape 1024+) memakai dua panel. */
export const DUAL_PANE_MIN_PX = 960;

/** Media query pendeteksi layar lebar (dipakai useDualPane & selaras dgn
 *  @media (min-width: 960px) di app.css — satu angka, dua tempat, satu sumber). */
export const DUAL_PANE_QUERY = `(min-width: ${DUAL_PANE_MIN_PX}px)`;

/** Apakah selebar ini layak dual pane? Murni fungsi lebar — gampang diuji. */
export function dualPaneActive(width: number): boolean {
  return width >= DUAL_PANE_MIN_PX;
}

/** Hook React: pantau lebar layar real-time lewat matchMedia — panel otomatis
 *  muncul/hilang saat jendela diubah ukurannya atau tablet diputar, TANPA
 *  reload. Aman di lingkungan tanpa window (uji unit): balik false. */
export function useDualPane(): boolean {
  const [on, setOn] = useState(() => typeof window !== 'undefined' && typeof window.matchMedia === 'function' && window.matchMedia(DUAL_PANE_QUERY).matches);
  useEffect(() => {
    if (typeof window === 'undefined' || typeof window.matchMedia !== 'function') return;
    const mq = window.matchMedia(DUAL_PANE_QUERY);
    const fn = () => setOn(mq.matches);
    fn();
    mq.addEventListener('change', fn);
    return () => mq.removeEventListener('change', fn);
  }, []);
  return on;
}
