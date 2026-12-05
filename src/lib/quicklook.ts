// R104: QUICK LOOK — SPESIFIKASI BARU (staf, 2026-12-01): tahan foto/video
// → cincin progres muncul pada ±0,35 dtk dan BERJALAN mengisi sampai 1 dtk;
// TAHAN sampai 1 dtk penuh → Quick Look terbuka TANPA menu konteks (menu tidak
// lagi muncul bersamaan). Di pojok kartu Quick Look ada tombol TITIK TIGA (⋮)
// yang membuka menu klik-kanan. LEPAS SEBELUM 1 dtk (≥ PEEK_TAP_MS) → menu
// klik-kanan biasa muncul seperti biasa. Ketukan SANGAT singkat (< PEEK_TAP_MS)
// tetap ketukan biasa = buka Detail (tidak berubah).
// R98 sebelumnya: cincin 1→2,5 dtk; lepas 1–2,5 dtk = menu; tahan 2,5 dtk =
// Quick Look + menu bersamaan.
// Ambang & keputusan dipisah dari komponen supaya teruji unit
// (tests/quicklook.test.ts diperbarui untuk R104).
export const PEEK_TAP_MS = 250; // ketukan lebih pendek dari ini = ketukan biasa (buka Detail)
export const PEEK_RING_MS = 350; // cincin muncul & mulai berjalan
export const PEEK_LOOK_MS = 1000; // Quick Look terbuka (cincin mengisi 0,35→1 dtk) — TANPA menu
export const PEEK_MOVE_PX = 12; // geser >12px SEBELUM cincin = maksud menggulir → batal
export const PEEK_DRIFT_PX = 48; // cincin/Quick Look aktif lalu jari bergeser >48px = batal

/** Boleh Quick Look? FOTO dan VIDEO (R93), bukan saat mode pilih-banyak,
 *  dan bukan mouse (PC sudah punya klik kanan + klik biasa membuka Detail).
 *  Audio tetap lewat Detail. */
export function peekAllowed(kind: 'photo' | 'video' | 'audio', selMode: boolean, pointerType: string): boolean {
  return (kind === 'photo' || kind === 'video') && !selMode && pointerType !== 'mouse';
}

// ---- kompat (nilai baru; hanya untuk importor luar jika masih ada) ----
export const PEEK_MS = PEEK_LOOK_MS; // dahulu 400 (pratinjau sambil menahan)
export const PEEK_MENU_MS = PEEK_TAP_MS; // R104: lepas ≥ ini & < PEEK_LOOK_MS = menu klik-kanan
