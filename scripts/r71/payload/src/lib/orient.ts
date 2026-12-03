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

// ===== R71 (OPSI B): kunci lanskap R67 kini tahu LEBAR layar =====
// Galeri dibebaskan dari kartu "putar tegak" BILA layar cukup lebar untuk
// dual pane (>= 800px, dari useDualPane) — HP besar lanskap & tablet besar
// tetap menikmati galeri hidup penuh (dual pane R60). Layar lain (daftar,
// pengaturan, ulas, kendali) TETAP mengikuti R67 seperti sediakala, dan HP
// kecil lanskap (<800px) tetap dikunci semua layarnya — tak ada tampilan
// baru yang tak teruji. Fungsi murni tiga masukan — pola R60/R67: nalar
// terkunci di uji (tests/orient.test.ts), komponen tinggal memakai.
/** Apakah layar ini harus diganti kartu "putar kembali ke tegak"?
 *  - landscape false (tegak / PC pointer-fine)    -> tak pernah dikunci
 *  - screen 'camera'                             -> tak pernah dikunci (inti R67)
 *  - screen 'gallery' + wide (dual pane >=800px)  -> R71: dibebaskan
 *  - lainnya                                      -> dikunci (R67 seperti sediakala) */
export function landBlockActive(screen: string, landscape: boolean, wide: boolean): boolean {
  if (!landscape) return false;
  if (screen === 'camera') return false;
  if (screen === 'gallery' && wide) return false;
  return true;
}
