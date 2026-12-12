// R107 (permintaan staf, 2026-12-02): KEPADATAN KISI lewat gesture CUBIT di
// wilayah area grid galeri — "tombol kepadatan kisi atau jumlah kolom itu
// trigger nya bisa pakai pinch cubit layar… kalau dicubit lebar maka dia
// ngurang, dan apabila dicubit mengecilkan maka dia nambah":
//  - cubit DIJAUHKAN (dua jari membuka) → jumlah kolom BERKURANG (sel membesar),
//  - cubit DIDEKATKAN (dua jari menyempit) → jumlah kolom BERTAMBAH (sel mengecil).
// Logika langkah dipisah dari komponen supaya teruji unit; bendera global
// memberi tahu kartu galeri bahwa cubit sedang berlangsung (tekan-lama Quick
// Look di kartu dibatalkan — cubit 2 jari bukan tekan-lama).

/** Rasio jarak dua jari yang harus dilampaui sebelum melangkah ±1 kolom
 *  (zona mati di bawahnya = tidak gampang tersenggol). */
export const PINCH_STEP_RATIO = 1.18;

/** Keputusan langkah dari gestur cubit: -1 = kolom BERKURANG, +1 = kolom
 *  BERTAMBAH, 0 = belum melangkah (gerakan masih di zona mati). */
export function pinchColsStep(baseDist: number, dist: number): -1 | 0 | 1 {
  if (baseDist <= 0 || dist <= 0) return 0;
  const r = dist / baseDist;
  if (r >= PINCH_STEP_RATIO) return -1; // dibuka lebar → kolom berkurang
  if (r <= 1 / PINCH_STEP_RATIO) return 1; // disempitkan → kolom bertambah
  return 0;
}

let pinching = false;

/** Ditandai VirtualGrid saat cubit 2 jari aktif di area grid. */
export function gridPinchBegin() { pinching = true; }

/** Jari kurang dari 2 → cubit selesai. */
export function gridPinchEnd() { pinching = false; }

/** Benarkah sedang ada cubit grid? Dipakai kartu galeri (Cell) untuk
 *  membatalkan tekan-lama/cincin Quick Look dan mencegah menu klik-kanan
 *  muncul dari pelepasan jari di tengah cubit. */
export function gridPinchActive(): boolean { return pinching; }
