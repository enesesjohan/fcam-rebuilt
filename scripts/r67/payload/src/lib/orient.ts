// R67: MODE LANSKAP RINGKAS — keputusan pengguna: perangkat SENTUH (HP/tablet)
// yang diputar MENDATAR masuk mode "hanya memotret". Layar Kamera menampilkan
// SEKUMPULAN tombol kecil saja (rana, pilihan Foto/Video, grid, lampu, tombol
// info — lihat CameraScreen), sedangkan SEMUA layar lain (galeri, daftar,
// pengaturan, ulas, ruang kendali) diganti kartu "putar kembali ke tegak"
// (App.tsx). Menyusun tata letak lanskap yang lengkap ditunda: "kapan-kapan
// saja kita ngurusin mode lanskap ini" — permintaan pengguna.
// PC/laptop (pointer fine) TIDAK terpengaruh sama sekali: mode ini butuh
// landscape AND pointer kasar, jadi "layar lebar" saja tidak pernah cukup
// (dual pane R60 & Ruang Kendali R55 tetap normal di PC/tablet pointer fine).
// Pola = dualpane.ts (R60): keputusan murni dipisah dari komponen supaya bisa
// diuji unit (tests/orient.test.ts); komponen tinggal memakai angka & hook ini.
// Sejarah: R65 dulu mengunci GALERI saja (kartu .glock + lencana gembok di
// navigasi); R67 menyederhanakan jadi aturan tunggal ini untuk semua layar.
import { useEffect, useState } from 'react';

/** Media query mode lanskap ringkas: layar mendatar DAN perangkat sentuh.
 *  pointer:coarse = input utama jari (HP/tablet); mouse/trackpad = fine.
 *  Satu sumber kebenaran — dipakai useTouchLandscape dan selaras dengan
 *  touchLandscapeActive di bawah. */
export const TOUCH_LANDSCAPE_QUERY = '(orientation: landscape) and (pointer: coarse)';

/** Apakah perangkat sedang dalam mode lanskap ringkas? Murni fungsi dua
 *  masukan — gampang diuji. Keduanya wajib benar: portrait sentuh = mati
 *  (HP normal), landscape mouse = mati (PC/laptop bebas). */
export function touchLandscapeActive(landscape: boolean, coarsePointer: boolean): boolean {
  return landscape && coarsePointer;
}

/** Hook React: pantau orientasi real-time lewat matchMedia — mode ringkas
 *  otomatis hidup/mati saat perangkat diputar, TANPA reload dan tanpa
 *  membongkar state layar. Aman di lingkungan tanpa window (uji unit):
 *  balik false. */
export function useTouchLandscape(): boolean {
  const [land, setLand] = useState(() => typeof window !== 'undefined' && typeof window.matchMedia === 'function' && window.matchMedia(TOUCH_LANDSCAPE_QUERY).matches);
  useEffect(() => {
    if (typeof window === 'undefined' || typeof window.matchMedia !== 'function') return;
    const mq = window.matchMedia(TOUCH_LANDSCAPE_QUERY);
    const fn = () => setLand(mq.matches);
    fn();
    mq.addEventListener('change', fn);
    return () => mq.removeEventListener('change', fn);
  }, []);
  return land;
}
