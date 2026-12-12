// R105 (keluhan staf, 2026-12-02): tombol TITIK TIGA di Quick Look dan menu
// klik-kanan "kedip" — muncul sepersekian detik lalu hilang sendiri.
//
// Penyebabnya: kartu/menu DIBUKA DI TENGAH GESTUR sentuhan (tahan-lama → kartu
// terbuka saat jari masih di layar; menu terbuka tepat saat jari dilepas).
// iOS Safari lalu memuntahkan peristiwa hantu dari gestur itu sendiri:
//  - klik sintetis yang diarahkan ulang (retarget) ke elemen yang BARU SAJA
//    muncul di bawah titik jari (menu dipasang 6-14px dari titik tekan!),
//  - pointerdown hantu saat DOM di bawah jari berganti,
//  - scroll penyesuaian tata letak.
// Peristiwa hantu itu menabrak saluran penutup otomatis (ketuk-di-luar,
// klik item pertama, scroll) → kartu/menu mati lagi seketika = "kedip".
//
// Perisai: MASA RAHIA. Selama CLOSE_GRACE_MS sejak kartu/menu terbuka, SEMUA
// saluran penutup otomatis diabaikan. Penutup yang disengaja tetap hidup
// (tombol ✕ / Esc / ketuk kartu setelah masa rahia / item menu). Angka 420 ms
// dipilih: klik hantu iOS datang ≤ ±300 ms sejak pelepasan jari, sedangkan
// ketukan sungguhan berikutnya sulit terjadi lebih cepat dari itu.

export const CLOSE_GRACE_MS = 420;

/** Apakah kartu/menu yang terbuka pada `openedAtMs` masih dalam masa rahia? */
export function inGrace(openedAtMs: number, nowMs: number = Date.now()): boolean {
  return nowMs - openedAtMs < CLOSE_GRACE_MS;
}
