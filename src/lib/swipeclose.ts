// R107 (permintaan staf, 2026-12-02): kartu Detail (foto/video/audio) yang
// terbuka saat membuka file di galeri ditambah gesture — "bila user swipe ke
// bawah dari pada card itu maka akan dia swipe kebawah itu card dan close".
// Kartu MENGIKUTI jari selama usap, lalu:
//  - terdorong jauh (≥ SWIPE_CLOSE_PX), ATAU
//  - sentakan cepat (flick: ≥ SWIPE_FLICK_PX dalam ≤ SWIPE_FLICK_MS)
// → kartu ditutup; selain itu kartu memantul kembali ke tempatnya.
// Ambang & keputusan dipisah dari komponen supaya teruji unit.

export const SWIPE_CLOSE_PX = 88; // usap sejauh ini = tutup (kartu ikut jari)
export const SWIPE_FLICK_PX = 42; // sentakan sejauh ini...
export const SWIPE_FLICK_MS = 260; // ...dalam waktu sesingkat ini = tutup juga
export const SWIPE_START_PX = 14; // gerakan di bawah ini belum dianggap usap
export const SWIPE_DOMINANT = 1.3; // usap ke bawah harus dominan vertikal (vs menyamping: pindah item R57)

/** Apakah usap ke bawah cukup untuk menutup kartu? */
export function swipeDownClose(dy: number, durMs: number): boolean {
  if (dy >= SWIPE_CLOSE_PX) return true;
  return dy >= SWIPE_FLICK_PX && durMs <= SWIPE_FLICK_MS;
}
