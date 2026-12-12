// R60: Dual pane galeri — di layar lebar (PC / tablet mendatar), Detail foto
// menjadi panel kanan yang menempel; kisi galeri di kiri tetap hidup (klik
// kartu lain = item di panel kanan berganti, tanpa buka-tutup modal).
// R71 (OPSI B, permintaan pengguna): ambang diturunkan 960 -> 800px supaya
// HP besar saat DIPUTAR MENDATAR & tablet besar tegak juga dapat dua panel.
// Ambang & keputusan dipisah dari komponen supaya bisa diuji unit
// (tests/dualpane.test.ts); komponen tinggal memakai angka & fungsi ini.
import { useEffect, useState } from 'react';

/** Batas dual pane — R71 (OPSI B): 800px.
 *  800 = lebar terkecil HP modern saat diputar mendatar (812-844px) dan
 *  tablet besar tegak (iPad 10.2" 810px); HP kecil lanskap (667-768px)
 *  tetap satu panel. Breakpoint PC lain (sidebar/bnav 960px) TIDAK ikut
 *  pindah — hanya zona dual pane galeri yang dilebarkan. */
export const DUAL_PANE_MIN_PX = 800;

/** Media query pendeteksi layar lebar (dipakai useDualPane & selaras dgn
 *  @media (min-width: 800px) di app.css — satu angka, dua tempat, satu sumber;
 *  960px tetap = breakpoint sidebar/bnav PC, tidak ikut pindah). */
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
