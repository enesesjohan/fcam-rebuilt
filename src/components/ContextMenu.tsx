import { ReactNode, useEffect, useLayoutEffect, useRef, useState } from 'react';
import { inGrace } from '../lib/closeguard';
import { ctxPlaceNear, ctxArrowFor, rectsEqual, CTX_ARROW_H, CTX_ARROW_W, type Rect } from '../lib/ctxarrow';

export interface CtxItem { label: string; icon?: ReactNode; danger?: boolean; disabled?: boolean; onClick: () => void }

/** Elemen ASAL menu yang dikenali (R106): kartu Quick Look, pembungkus sel
 *  galeri, sel galeri, baris tabel, baris tampilan rincian. Menu menempel di
 *  tepinya dan diberi cincin + panah penanda. */
const ANCHOR_SEL = '.qlk, .celldragwrap, .cell, tbody tr, .drow';

/** Ambil ELEMEN item asal menu DI TITIK TEKAN — dipanggil saat render PERTAMA
 *  (menu belum terpasang di DOM) supaya elementFromPoint masih mengenali
 *  kartu/baris di bawah jari, bukan menu itu sendiri. R107: ELEMEN disimpan
 *  (bukan sekadar kotaknya) supaya cincin bisa MENGIKUTI item asal secara
 *  langsung dan tahu bila item lepas dari DOM (kartu Quick Look ditutup —
 *  menu ikut menutup, tidak ada lagi "shape orange" yatim di tempat kosong). */
function anchorElAt(x: number, y: number): HTMLElement | null {
  try {
    const el = document.elementFromPoint(x, y) as HTMLElement | null;
    if (!el || el.closest('.ctxmenu')) return null;
    const a = el.closest(ANCHOR_SEL) as HTMLElement | null;
    return a ?? el;
  } catch { return null; }
}

/** Kotak viewport sebuah elemen (null bila kosong/tak terlihat). */
function rectOfEl(el: HTMLElement | null): Rect | null {
  if (!el) return null;
  const r = el.getBoundingClientRect();
  if (r.width <= 0 || r.height <= 0) return null;
  return { left: r.left, top: r.top, width: r.width, height: r.height };
}

/** Menu klik kanan ala aplikasi asli. Menu bawaan browser dimatikan di App.tsx;
 *  layar-layar memanggil komponen ini lewat onContextMenu milik item mereka.
 *  R104: menu jadi STRIP MENDATAR (slider) — item ikon + label teks di bawahnya,
 *  bisa DIGESER ke kiri/kanan bila tidak muat (perangkat layar kecil) — pola
 *  .selstrip/.dacts (R103).
 *  R105: masa rahia 420 ms anti "kedip" (peristiwa hantu iOS menutup menu yang
 *  baru terpasang) — lihat lib/closeguard.ts.
 *  R106 (keluhan staf: "kadang kami bingung pop up menu ini punya siapa"):
 *   - CINCIN AKSEN mengelilingi kartu/baris ASAL menu (.ctx-anchor), dan
 *   - PANAH kecil di tepi menu MENUNJUK item asalnya (.ctx-arrow) — feel
 *     connected. Menu kini menempel di TEPI item (bukan lagi di titik jari)
 *     sehingga panahnya selalu bermakna; tanpa item dikenali, aturan lama
 *     (bawah/atas titik tekan) tetap dipakai. */
export function ContextMenu({ x, y, items, onClose }: { x: number; y: number; items: CtxItem[]; onClose: () => void }) {
  const ref = useRef<HTMLDivElement>(null);
  const [pos, setPos] = useState({ left: x, top: y });
  const [openedAt] = useState(() => Date.now()); // R105: masa rahia anti-kedip
  const pdownDalam = useRef(false); // R105: pointerdown terakhir di dalam menu (di luar masa rahia)?
  // R106: item asal — DIAMBIL SAAT RENDER PERTAMA (sebelum menu dipasang).
  // R107: elemen asal disimpan; kotaknya diikuti TIAP BINGKAI selama menu hidup.
  const [anchorEl] = useState<HTMLElement | null>(() => anchorElAt(x, y));
  const [anchor, setAnchor] = useState<Rect | null>(() => rectOfEl(anchorEl));
  const [arrow, setArrow] = useState<{ left: number; top: number; dir: 'atas' | 'bawah' } | null>(null);

  // Jaga menu tetap berada di dalam layar + menempel ke tepi item asalnya.
  useLayoutEffect(() => {
    const el = ref.current;
    if (!el) return;
    const r = el.getBoundingClientRect();
    const vw = window.innerWidth, vh = window.innerHeight;
    const place = ctxPlaceNear(r.width, r.height, x, y, anchor, vw, vh);
    setPos({ left: place.left, top: place.top });
    if (place.dir) {
      const a = ctxArrowFor({ left: place.left, top: place.top, width: r.width, height: r.height }, anchor!);
      if (a) {
        // panah digambar MELAMPAUI tepi menu 7px, 1px menumpuk tepi menu agar tak ada celah
        setArrow({
          left: place.left + a.relX - CTX_ARROW_W / 2,
          top: a.dir === 'atas' ? place.top - (CTX_ARROW_H - 1) : place.top + r.height - 1,
          dir: a.dir,
        });
        return;
      }
    }
    setArrow(null);
  }, [x, y, anchor]);

  // R107: CINCIN MENGIKUTI ITEM ASAL — tiap bingkai kotak elemen asal dibaca
  // ulang: item bergeser → cincin, panah & posisi menu ikut menempel. Elemen
  // LEPAS DARI DOM (kartu Quick Look ditutup, sel/baris digulir keluar dan
  // divirtualisasi) → menu ditutup SEGERA — cincin orange tidak pernah lagi
  // tertinggal sendirian di tempat yang isinya sudah tidak ada (keluhan staf
  // 2026-12-02: "shape quicklook ada, tapi isinya sudah nggak ada").
  useEffect(() => {
    if (!anchorEl) return;
    let raf = 0;
    let hidup = true;
    const ikut = () => {
      if (!hidup) return;
      if (!anchorEl.isConnected) { onClose(); return; } // item asal hilang → menu ikut tutup
      const r = rectOfEl(anchorEl);
      if (r) setAnchor((prev) => (prev && rectsEqual(prev, r) ? prev : r));
      raf = requestAnimationFrame(ikut);
    };
    raf = requestAnimationFrame(ikut);
    return () => { hidup = false; cancelAnimationFrame(raf); };
  }, [anchorEl, onClose]);

  useEffect(() => {
    const down = (e: PointerEvent) => {
      if (inGrace(openedAt)) return; // R105: ketukan hantu saat menu baru terbuka — abaikan
      if (ref.current && !ref.current.contains(e.target as Node)) onClose();
    };
    const key = (e: KeyboardEvent) => { if (e.key === 'Escape') onClose(); };
    const scroll = (e: Event) => {
      if (inGrace(openedAt)) return; // R105: masa rahia
      // R105: scroll yang berasal dari menu itu sendiri (geser menyamping) bukan alasan menutup
      if (ref.current && e.target instanceof Node && ref.current.contains(e.target)) return;
      onClose();
    };
    const resize = () => { if (!inGrace(openedAt)) onClose(); };
    document.addEventListener('pointerdown', down, true);
    document.addEventListener('keydown', key);
    window.addEventListener('resize', resize);
    window.addEventListener('scroll', scroll, true);
    return () => {
      document.removeEventListener('pointerdown', down, true);
      document.removeEventListener('keydown', key);
      window.removeEventListener('resize', resize);
      window.removeEventListener('scroll', scroll, true);
    };
  }, [onClose, openedAt]);

  return (
    <>
      {/* R106: cincin penanda — kartu/baris ASAL menu disorot aksen */}
      {anchor && (
        <div className="ctx-anchor" style={{ left: anchor.left, top: anchor.top, width: anchor.width, height: anchor.height }}
          aria-hidden="true" />
      )}
      {/* R106: panah penghubung — SAUDARA menu (bukan anaknya: menu overflow-x
          auto akan memotong panah yang menjulur keluar), z di atas menu */}
      {arrow && <span className={`ctx-arrow ${arrow.dir}`} style={{ left: arrow.left, top: arrow.top }} aria-hidden="true" />}
      <div ref={ref} className="ctxmenu" style={{ left: pos.left, top: pos.top }} role="menu"
        onContextMenu={(e) => e.preventDefault()}
        onPointerDownCapture={(e) => {
          // R105: catat apakah tekanan terakhir sah (di dalam menu, di luar masa rahia)
          pdownDalam.current = !inGrace(openedAt) && (ref.current?.contains(e.target as Node) ?? false);
        }}
        onClickCapture={(e) => {
          // R105: klik tanpa tekan-dalam yang sah = klik hantu (retarget iOS) —
          // telan supaya item pertama tidak menyala sendiri lalu menutup menu.
          if (e.detail > 0 && !pdownDalam.current) { e.preventDefault(); e.stopPropagation(); }
        }}>
        {items.map((it, i) => (
          <button key={i} role="menuitem" className={`ctxitem ${it.danger ? 'danger' : ''}`} disabled={it.disabled} title={it.label}
            onClick={() => { onClose(); it.onClick(); }}>
            <span className="ctxitem-ic" aria-hidden="true">{it.icon}</span>
            <span className="ctxitem-t">{it.label}</span>
          </button>
        ))}
      </div>
    </>
  );
}
