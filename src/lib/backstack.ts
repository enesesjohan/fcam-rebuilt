// R100[3]: BACK BERTAHAP — tombol back menutup overlay TERATAS dulu, baru
// navigasi layar per layar. Sebelumnya overlay (dialog/sheet/modal) tidak
// terdaftar ke history: back "melewati" overlay dan memindahkan layar di
// belakangnya. Pola standar PWA:
//  - elemen overlay .modal yang MUNCUL di DOM -> push entri history
//    (penanda slOv membawa state layar saat itu, jadi popstate ke entri
//    itu TIDAK memindahkan layar);
//  - popstate saat masih ada .modal -> "klik" backdrop .modal TERATAS —
//    mekanisme yang sama dengan Esc global R36 (Dialog.tsx), sehingga
//    penjaga "busy" tiap modal tetap dihormati;
//  - overlay ditutup lewat UI (tombol X / Esc / klik luar) -> entrinya
//    dikonsumsi senyap (history.back()) supaya tidak ada entri basi.
// Batas yang disadari (uji lapangan): modal "sibuk" yang menolak tutup
// tetap menolak (satu entri terpakai, tekan back lagi); remount overlay
// (React ganti key) terhitung tutup+buka -> bisa tersisa satu entri basi
// (ekstra satu back; tidak ada data hilang). LockScreen R43 bila memakai
// kelas .modal ikut "diklik" tapi menolak tutup (aman — tetap mengunci).
// Inti keputusan murni (teruji di tests/r100-back.test.ts) + pemasangan
// DOM yang tipis (idempoten; dipasang sekali di App.tsx).
/** Keputusan satu popstate: tutup overlay teratas, atau biarkan navigasi layar? */
export function bsPutus(jumlahOverlay: number, silent: number): { tutup: boolean; silentBaru: number } {
  if (silent > 0) return { tutup: false, silentBaru: silent - 1 };
  return { tutup: jumlahOverlay > 0, silentBaru: silent };
}
let silent = 0;
let tutupViaBack = 0;
let terpasang = false;
/** Pasang backstack sekali per dokumen. Mengembalikan pembongkar (dipakai uji). */
export function initBackstack(doc: any = (typeof document !== 'undefined' ? document : undefined)): () => void {
  if (!doc || !doc.body || typeof doc.querySelectorAll !== 'function' || terpasang) {
    return () => { /* lingkungan uji / sudah terpasang */ };
  }
  terpasang = true;
  const view: any = doc.defaultView;
  const jumlahOverlay = (): number => {
    try { return doc.querySelectorAll('.modal').length; } catch { return 0; }
  };
  const tutupTeratas = (): void => {
    try {
      const ms = doc.querySelectorAll('.modal');
      const top = ms && ms.length ? ms[ms.length - 1] : null;
      if (top && typeof top.dispatchEvent === 'function') {
        const ME = (view && view.MouseEvent) || (typeof MouseEvent !== 'undefined' ? MouseEvent : undefined);
        if (ME) top.dispatchEvent(new ME('click', { bubbles: true, cancelable: true }));
      }
    } catch { /* usaha terbaik */ }
  };
  const pushEntri = (): void => {
    try {
      const st = (view && view.history && view.history.state) || {};
      view.history.pushState({ ...st, slOv: true }, '');
    } catch { /* lingkungan uji */ }
  };
  const konsumsiSenyap = (): void => {
    try {
      if (view.history.state && view.history.state.slOv) { silent += 1; view.history.back(); }
    } catch { /* lingkungan uji */ }
  };
  let pengamat: any = null;
  if (typeof MutationObserver !== 'undefined') {
    pengamat = new MutationObserver((daftar: any) => {
      for (const m of daftar ?? []) {
        if (!m || m.type !== 'childList') continue;
        for (const n of m.addedNodes ?? []) {
          if (!n || n.nodeType !== 1) continue;
          let ada = false;
          try { ada = !!(n.classList && n.classList.contains('modal')); } catch { /* */ }
          if (!ada && typeof n.querySelectorAll === 'function') {
            try { ada = n.querySelectorAll('.modal').length > 0; } catch { /* */ }
          }
          if (ada) pushEntri();
        }
        for (const n of m.removedNodes ?? []) {
          if (!n || n.nodeType !== 1) continue;
          let ada = false;
          try { ada = !!(n.classList && n.classList.contains('modal')); } catch { /* */ }
          if (!ada && typeof n.querySelectorAll === 'function') {
            try { ada = n.querySelectorAll('.modal').length > 0; } catch { /* */ }
          }
          if (!ada) continue;
          if (tutupViaBack > 0) { tutupViaBack -= 1; continue; } // entri sudah dikonsumsi oleh back itu sendiri
          konsumsiSenyap();
        }
      }
    });
    pengamat.observe(doc.body, { childList: true, subtree: true });
  }
  const onPop = (): void => {
    const p = bsPutus(jumlahOverlay(), silent);
    silent = p.silentBaru;
    if (p.tutup) { tutupViaBack += 1; tutupTeratas(); }
  };
  if (view && typeof view.addEventListener === 'function') view.addEventListener('popstate', onPop);
  return () => {
    if (pengamat && typeof pengamat.disconnect === 'function') pengamat.disconnect();
    if (view && typeof view.removeEventListener === 'function') view.removeEventListener('popstate', onPop);
    terpasang = false;
  };
}
