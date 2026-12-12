import { useEffect, useMemo, useRef, useState, type ReactNode } from 'react';
import { gridPinchBegin, gridPinchEnd, pinchColsStep } from '../lib/gridpinch';

const GAP = 2;        // jarak antarsel (px)
const OVERSCAN = 8;   // R119: baris cadangan di luar layar — dinaikkan 4→8 karena
                      // baris KEPALA GRUP (R118) ikut terhitung cadangan: dengan
                      // grup tiap hari, OVERSCAN 4 hanya menyisakan 2-3 baris SEL
                      // di atas layar → sel terlihat MENGECAT di dalam layar saat
                      // menggulir ke atas (kedipan yang dilaporkan pengguna
                      // 2026-12-10: "muncul hilang muncul hilang... kaya lazy
                      // load gitu"). 8 baris cadangan memberi bantal SEL nyata.
export const VGRID_SEC_H = 46; // R118: tinggi baris kepala grup tanggal (grup hari)

/**
 * Galeri ribuan foto tanpa berat: hanya sel yang terlihat (plus cadangan) yang dirender.
 * Kolom menyesuaikan lebar layar; sel dibuat lebih besar di layar PC agar nyaman dilihat.
 *
 * R107: dua tambahan —
 *  - topPad: ruang kosong DI DALAM gulir sebelum sel pertama. Kepala galeri
 *    (tab + project + jumlah item + kepadatan kisi + pilihan tampilan) kini
 *    satu kartu pil MELAYANG DI DEPAN (pola pil navigasi) — isi galeri yang
 *    digulir LEWAT DI BAWAH kaca kartu, dimulai dari bawahnya kartu.
 *  - onPinchCols: CUBIT 2 jari di area grid mengubah kepadatan kisi — dibuka
 *    lebar = kolom berkurang, disempitkan = kolom bertambah (permintaan staf
 *    2026-12-02). Bendera gridPinch* memberi tahu kartu galeri bahwa cubit
 *    sedang berlangsung supaya tekan-lama Quick Look dibatalkan.
 *
 * R118: PENGELOMPOKAN PER TANGGAL + PIL TANGGAL MELAYANG (permintaan pengguna
 * 2026-12-10 — "dipisah pisah berdasarkan tanggal... 16 Oktober 2026... chip
 * kecil keterangan detail tanggalnya" + "pas scroll kebawah dimunculkan
 * tanggalnya secara detail... biar staf nyari item pakai scroll bar bisa
 * dengan cepat menuju tanggal tertentu"):
 *  - sectionKeyOf: beri kunci grup (mis. 'YYYY-MM_D' dari lib/dategroups)
 *    untuk tiap item — saat kunci berganti, VirtualGrid menyisipkan SATU
 *    BARIS KEPALA GRUP (label ramah + chip tanggal detail dari sectionInfoOf)
 *    selebar kisi. Tanpa prop ini perilaku LAMA utuh (kisi datar) — pemakai
 *    lain tidak terpengaruh.
 *  - PIL TANGGAL (.vgpin): selama menggulir, tanggal DETAIL grup yang sedang
 *    lewat tepi atas terpaku di bawah kartu kepala (pola Google Foto) — kepala
 *    grup sendiri tersembunyi begitu tergeser keluar; pil mengambil alih.
 *    Hilang saat kepala grupnya sendiri terlihat di tepi atas (tak bertumpuk).
 *
 * R119: ANTI-KEDIP SAAT MENGULIR — kisi virtual melepas sel yang keluar
 * jendela lalu MEMASANG ULANG saat sel itu kembali terlihat. Dua hal membuat
 * hal itu tampak berkedip (laporan pengguna 2026-12-10) dan keduanya dibereskan:
 *  (1) animasi masuk `.vgcell` (slCell: pudar dari opasitas 0) dulunya
 *      dijalankan ulang SETIAP pemasangan ulang sel — kini hanya pada muat
 *      pertama kisi (bendera `data-fresh` di bungkus, dilepas ±0,45 dtk
 *      kemudian); menggulir tidak lagi memutar animasi.
 *  (2) sel yang dipasang ulang kini mengecat gambar mini SIN kron dari
 *      tembolok URL RAM (peekThumbUrl di lib/photos.ts) — tidak lagi
 *      menunggu baca IndexedDB (dulu: kosong → isi → "kaya lazy load").
 *  (3) OVERSCAN 4→8 (lihat catatan di atas) — sel siap DI LUAR layar
 *      sebelum terlihat, juga saat menggulir ke atas.
 */
type Row =
  | { kind: 'head'; top: number; sec: string }
  | { kind: 'cells'; top: number; sec: string; start: number; count: number };

export interface VGridSectionInfo { label: string; detail?: string }

export function VirtualGrid<T>({
  items, render, keyOf, ariaLabel, cols: colsWanted, topPad = 0, onPinchCols,
  sectionKeyOf, sectionInfoOf,
}: {
  items: T[];
  render: (item: T, index: number) => ReactNode;
  keyOf: (item: T, index: number) => string;
  ariaLabel: string;
  cols?: number; // R22: jumlah kolom tetap (kepadatan kisi); tanpa ini = otomatis
  topPad?: number; // R107: jarak atas DI DALAM guliran (kartu kepala melayang)
  onPinchCols?: (step: -1 | 1) => void; // R107: cubit → ubah jumlah kolom (-1 = berkurang)
  sectionKeyOf?: (item: T, index: number) => string | null; // R118: kunci grup (mis. hari 'YYYY-MM-DD'); null = tanpa kepala
  sectionInfoOf?: (key: string) => VGridSectionInfo; // R118: label ramah + tanggal detail per kunci
}) {
  const ref = useRef<HTMLDivElement>(null);
  const [scrollTop, setScrollTop] = useState(0);
  const [vh, setVh] = useState(640);
  const [cw, setCw] = useState(360);
  // R119: bendera "baru terpasang" — animasi sel (slCell) hanya absah selama
  // bendera ini menyala (±0,45 dtk sejak kisi muncul); setelah itu sel yang
  // dipasang ulang oleh jendela virtual TANPA animasi → tak berkedip saat gulir.
  const [fresh, setFresh] = useState(true);
  useEffect(() => { const t = window.setTimeout(() => setFresh(false), 450); return () => window.clearTimeout(t); }, []);

  useEffect(() => {
    const el = ref.current;
    if (!el) return;
    let raf = 0;
    const onScroll = () => {
      if (raf) return;
      raf = requestAnimationFrame(() => { raf = 0; setScrollTop(el.scrollTop); });
    };
    el.addEventListener('scroll', onScroll, { passive: true });
    const ro = new ResizeObserver(() => { setVh(el.clientHeight); setCw(el.clientWidth); });
    ro.observe(el);
    setVh(el.clientHeight); setCw(el.clientWidth);
    return () => { el.removeEventListener('scroll', onScroll); ro.disconnect(); if (raf) cancelAnimationFrame(raf); };
  }, []);

  // R107: jejak pointer aktif di area grid — untuk cubit 2 jari (kepadatan kisi).
  const pts = useRef(new Map<number, { x: number; y: number }>());
  const pinchBase = useRef(0); // jarak dua jari saat langkah terakhir
  const jarakDua = () => {
    const it = [...pts.current.values()];
    if (it.length < 2) return 0;
    return Math.hypot(it[0].x - it[1].x, it[0].y - it[1].y);
  };
  const lepasJari = (id: number) => {
    pts.current.delete(id);
    if (pts.current.size < 2) { pinchBase.current = 0; gridPinchEnd(); }
  };

  const minCell = cw >= 700 ? 150 : 110; // sel besar untuk PC, kecil untuk HP
  const cols = colsWanted && colsWanted > 0 ? Math.max(1, colsWanted) : Math.max(1, Math.floor((cw + GAP) / (minCell + GAP))); // R22: kepadatan manual
  const step = Math.max(1, (cw + GAP) / cols); // lebar sel + jarak antarkolom

  // R118: rencana baris — kepala grup menyisip di antara baris sel; tinggi
  // baris sel = step, kepala = VGRID_SEC_H. Tanpa sectionKeyOf: semua baris
  // sel murni (tata letak sama persis versi R107 — tak ada regresi).
  const plan = useMemo<Row[]>(() => {
    const rows: Row[] = [];
    let top = 0;
    let cur: string | null = null;
    let start = -1;
    const flush = (end: number) => {
      while (start >= 0 && start < end) {
        const n = Math.min(cols, end - start);
        rows.push({ kind: 'cells', top, sec: cur ?? '', start, count: n });
        start += n;
        top += step;
      }
      start = -1;
    };
    for (let i = 0; i < items.length; i++) {
      const k = sectionKeyOf ? sectionKeyOf(items[i]!, i) : null;
      if (k !== null && k !== cur) {
        flush(i); // tutup baris sel grup lama sebelum kepala grup baru
        cur = k;
        rows.push({ kind: 'head', top, sec: k });
        top += VGRID_SEC_H;
        start = i;
      } else if (start < 0) {
        start = i;
      }
    }
    flush(items.length);
    return rows;
  }, [items, sectionKeyOf, cols, step]);
  const totalH = plan.length ? plan[plan.length - 1]!.top + (plan[plan.length - 1]!.kind === 'head' ? VGRID_SEC_H : step) : 0;

  // Jendela tampak (koordinat konten, di bawah kartu kepala melayang).
  const viewTop = scrollTop - topPad;
  const viewBottom = viewTop + vh;

  // Baris tampak + cadangan OVERSCAN; tops monoton → cari biner lalu jalan.
  const vis: Row[] = [];
  let first = 0; // baris pertama yang ujung bawahnya melewati tepi atas
  if (plan.length) {
    let lo = 0;
    let hi = plan.length - 1;
    first = plan.length - 1;
    while (lo <= hi) {
      const mid = (lo + hi) >> 1;
      const bot = plan[mid]!.top + (plan[mid]!.kind === 'head' ? VGRID_SEC_H : step);
      if (bot > viewTop) { first = mid; hi = mid - 1; } else lo = mid + 1;
    }
    for (let r = Math.max(0, first - OVERSCAN); r < plan.length; r++) {
      const row = plan[r]!;
      if (row.top >= viewBottom + step * OVERSCAN) break; // R119: cadangan bawah diperluas (kepala grup tak lagi memakan jatah sel)
      vis.push(row);
    }
  }

  // R118: PIL TANGGAL — grup yang sedang memotong tepi atas layar. Bila baris
  // di tepi itu adalah KEPALA grup sendiri (masih terlihat), pil disembunyikan
  // supaya tidak dobel; bila baris sel → pil menampilkan tanggal detail grup.
  let pinSec: string | null = null;
  if (sectionInfoOf && plan.length && viewTop > 0) {
    const hit = plan[first]!;
    if (hit.kind === 'cells') pinSec = hit.sec;
  }

  return (
    <div className="vgridwrap" data-fresh={fresh ? '1' : undefined}>
      <div ref={ref} className="vgrid" role="grid" aria-label={ariaLabel}
        onPointerDown={(e) => {
          pts.current.set(e.pointerId, { x: e.clientX, y: e.clientY });
          if (pts.current.size === 2) { pinchBase.current = jarakDua(); gridPinchBegin(); }
        }}
        onPointerMove={(e) => {
          if (!pts.current.has(e.pointerId)) return;
          pts.current.set(e.pointerId, { x: e.clientX, y: e.clientY });
          if (pts.current.size >= 2 && pinchBase.current > 0) {
            const s = pinchColsStep(pinchBase.current, jarakDua());
            if (s !== 0) {
              if (onPinchCols) onPinchCols(s);
              pinchBase.current = jarakDua(); // langkah baru → rasio baru
              try { navigator.vibrate?.(8); } catch { /* iPhone tak punya getar */ }
            }
          }
        }}
        onPointerUp={(e) => lepasJari(e.pointerId)}
        onPointerCancel={(e) => lepasJari(e.pointerId)}
      >
        {topPad > 0 && <div style={{ height: topPad }} aria-hidden="true" />}
        <div style={{ position: 'relative', height: totalH }}>
          {vis.map((row) => {
            if (row.kind === 'head') {
              const info = sectionInfoOf ? sectionInfoOf(row.sec) : { label: row.sec };
              return (
                <div key={`sec-${row.sec}`} className="vgsec" style={{ top: row.top, height: VGRID_SEC_H }}>
                  <div className="dayhead">
                    <b>{info.label}</b>
                    {info.detail && <span className="daychip">{info.detail}</span>}
                  </div>
                </div>
              );
            }
            return [...Array(row.count)].map((_, c) => {
              const idx = row.start + c;
              return (
                <div key={keyOf(items[idx]!, idx)} className="vgcell" style={{ top: row.top, left: c * step, width: step - GAP, height: step - GAP }}>
                  {render(items[idx]!, idx)}
                </div>
              );
            });
          })}
        </div>
      </div>
      {/* R118: pil tanggal melayang — terpaku di bawah kartu kepala galeri. */}
      {pinSec && sectionInfoOf && (() => {
        const info = sectionInfoOf(pinSec);
        return (
          <div className="vgpin" style={{ top: topPad > 0 ? Math.max(4, topPad - 8) : 4 }} aria-hidden="true">
            <b>{info.label}</b>
            {info.detail && <span className="vgpin-d">{info.detail}</span>}
          </div>
        );
      })()}
    </div>
  );
}
