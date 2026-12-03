// R106 (permintaan staf, 2026-12-02): menu klik-kanan sering membingungkan —
// "pop up menu ini punya foto/video yang mana?" Kini menu DITANDAI dua lapis:
//  (1) CINCIN AKSEN mengelilingi kartu/baris asalnya (.ctx-anchor), dan
//  (2) PANAH kecil di tepi menu yang MENUNJUK item asalnya (.ctx-arrow) —
//      "feel connected".
// Geometri penempatan & panah dipisah dari komponen supaya teruji unit.

/** Kotak dalam koordinat viewport (getBoundingClientRect). */
export interface Rect { left: number; top: number; width: number; height: number }

export type CtxArrowDir = 'atas' | 'bawah';

/** Jarak menu dari tepi item asalnya (px). */
export const CTX_GAP = 8;
/** Lebar total segitiga panah (border kiri+kanan 7px). */
export const CTX_ARROW_W = 14;
/** Tinggi segitiga panah (border atas/bawah 8px). */
export const CTX_ARROW_H = 8;
/** Jarak minimal panah dari ujung-ujung menu (px). */
export const CTX_ARROW_MARGIN = 12;

/** R107: apakah dua kotak identik? Pelacak cincin memakai ini agar tidak
 *  mengguncang render ketika item asal diam di tempat (kotak tak berubah). */
export function rectsEqual(a: Rect, b: Rect): boolean {
  return a.left === b.left && a.top === b.top && a.width === b.width && a.height === b.height;
}

/** Arah & posisi-x panah penghubung menu → item asal, atau null bila menu
 *  TUMPANG-TINDIH dengan item (panah tak bermakna — cincin saja yang menandai).
 *  relX = posisi panah DIUKUR DARI SISI KIRI menu (sudah diklem agar panah
 *  tidak jatuh di luar badan menu). */
export function ctxArrowFor(menu: Rect, anchor: Rect): { relX: number; dir: CtxArrowDir } | null {
  if (menu.width <= 0 || menu.height <= 0 || anchor.width <= 0 || anchor.height <= 0) return null;
  const menuBottom = menu.top + menu.height;
  const anchorBottom = anchor.top + anchor.height;
  let dir: CtxArrowDir;
  if (menu.top >= anchorBottom) dir = 'atas'; // menu di BAWAH item → panah di tepi atas menu, menunjuk ke atas
  else if (anchor.top >= menuBottom) dir = 'bawah'; // menu di ATAS item → panah di tepi bawah menu
  else return null; // tumpang tindih → tanpa panah
  const cx = anchor.left + anchor.width / 2 - menu.left; // titik tengah item, relatif kiri menu
  const min = CTX_ARROW_MARGIN + CTX_ARROW_W / 2;
  const max = Math.max(min, menu.width - CTX_ARROW_MARGIN - CTX_ARROW_W / 2);
  return { relX: Math.min(Math.max(cx, min), max), dir };
}

export interface CtxPlace { left: number; top: number; dir: CtxArrowDir | null }

/** Menempatkan menu berukuran menuW×menuH:
 *  - item asal DIKENAL (anchor) → menempel di tepi item: di BAWAH bila muat,
 *    di ATAS bila tidak; panah menghadap item ('atas' = panah di tepi atas
 *    menu; 'bawah' = di tepi bawah). Bila terpaksa diklem hingga tumpang
 *    tindih dengan item → dir null (cincin saja).
 *  - item TAK dikenal → aturan lama R104: di bawah titik tekan, naik ke atas
 *    titik bila titiknya di paruh bawah layar; dir null (tanpa panah).
 *  left selalu mengikuti titik jari (x) diklem ke dalam layar. */
export function ctxPlaceNear(menuW: number, menuH: number, x: number, y: number,
  anchor: Rect | null, vw: number, vh: number): CtxPlace {
  const left = Math.min(Math.max(8, x - menuW / 2), Math.max(8, vw - menuW - 8));
  const clampTop = (t: number) => Math.min(Math.max(8, t), Math.max(8, vh - menuH - 8));
  if (anchor && menuW > 0 && menuH > 0 && vw >= menuW + 16 && vh >= menuH + 16) {
    const anchorBottom = anchor.top + anchor.height;
    const bawah = anchorBottom + CTX_GAP;
    if (bawah + menuH <= vh - 8) {
      return { left, top: bawah, dir: 'atas' }; // menu di bawah item → panah di tepi atas menu
    }
    const atas = anchor.top - CTX_GAP - menuH;
    if (atas >= 8) {
      return { left, top: atas, dir: 'bawah' }; // menu di atas item → panah di tepi bawah menu
    }
    // keduanya tak muat tanpa tabrakan → diklem di tempat terluang paling dekat
    return { left, top: clampTop(bawah), dir: null };
  }
  const top = y > vh * 0.55 ? y - menuH - 14 : y + 14;
  return { left, top: clampTop(top), dir: null };
}
