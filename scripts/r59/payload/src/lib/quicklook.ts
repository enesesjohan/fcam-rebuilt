// R59: Quick Look — tahan kartu foto di kisi galeri untuk pratinjau cepat.
// Ambang waktu & keputusan dipisah dari komponen supaya bisa diuji unit
// (tests/quicklook.test.ts); komponen tinggal memakai angka & fungsi ini.
export const PEEK_MS = 400; // tahan 0,4 detik -> pratinjau besar muncul
export const PEEK_MENU_MS = 1000; // tahan 1 detik -> menu konteks (menggantikan pratinjau)
export const PEEK_MOVE_PX = 12; // jari bergeser > 12px sebelum 0,4 dtk = maksud menggulir, batal

/** Boleh pratinjau cepat? Hanya FOTO (video/audio lewat Detail — pratinjau
 *  diam tak memberi info), bukan saat mode pilih-banyak, dan bukan mouse
 *  (PC sudah punya klik kanan + klik biasa membuka Detail). */
export function peekAllowed(kind: 'photo' | 'video' | 'audio', selMode: boolean, pointerType: string): boolean {
  return kind === 'photo' && !selMode && pointerType !== 'mouse';
}
