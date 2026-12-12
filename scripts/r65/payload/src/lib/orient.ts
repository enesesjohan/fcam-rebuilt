// R65: KUNCI ORIENTASI GALERI — di perangkat SENTUH (HP/tablet) galeri hanya
// boleh dipakai tegak (portrait). Saat diputar mendatar, galeri ditutup kartu
// "putar perangkat ke tegak" (pola visual .cam-msg) — state galeri TIDAK
// dibongkar: begitu diputar balik, kartu hilang dan posisi (folder, mode
// tampilan, pilihan, Detail) lanjut seperti semula. PC/laptop (mouse) TIDAK
// terpengaruh sama sekali: kunci hanya aktif bila landscape AND pointer kasar,
// jadi "layar lebar" saja tidak pernah cukup untuk mengunci (dual pane R60
// tetap jalan normal di PC/tablet landscape bertanda pointer fine).
// Pola = dualpane.ts (R60): keputusan murni dipisah dari komponen supaya bisa
// diuji unit (tests/orient.test.ts); komponen tinggal memakai angka & hook ini.
import { useEffect, useState } from 'react';

/** Media query kunci galeri: layar mendatar DAN perangkat sentuh.
 *  pointer:coarse = input utama jari (HP/tablet); mouse/trackpad = fine.
 *  Satu sumber kebenaran — dipakai useGalleryLock dan selaras dengan nalar
 *  galleryLockActive di bawah. */
export const GALLERY_LOCK_QUERY = '(orientation: landscape) and (pointer: coarse)';

/** Apakah galeri harus dikunci? Murni fungsi dua masukan — gampang diuji.
 *  Keduanya wajib benar: portrait sentuh = buka (HP normal), landscape
 *  mouse = buka (PC/laptop bebas). */
export function galleryLockActive(landscape: boolean, coarsePointer: boolean): boolean {
  return landscape && coarsePointer;
}

/** Hook React: pantau orientasi real-time lewat matchMedia — kartu kunci
 *  otomatis muncul/hilang saat perangkat diputar, TANPA reload dan tanpa
 *  membongkar state galeri. Aman di lingkungan tanpa window (uji unit):
 *  balik false. */
export function useGalleryLock(): boolean {
  const [lock, setLock] = useState(() => typeof window !== 'undefined' && typeof window.matchMedia === 'function' && window.matchMedia(GALLERY_LOCK_QUERY).matches);
  useEffect(() => {
    if (typeof window === 'undefined' || typeof window.matchMedia !== 'function') return;
    const mq = window.matchMedia(GALLERY_LOCK_QUERY);
    const fn = () => setLock(mq.matches);
    fn();
    mq.addEventListener('change', fn);
    return () => mq.removeEventListener('change', fn);
  }, []);
  return lock;
}
