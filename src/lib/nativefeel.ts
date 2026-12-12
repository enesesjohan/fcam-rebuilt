// R61: rasa native — matikan zoom HALAMAN oleh browser, supaya aplikasi terasa
// seperti app terpasang. Tiga lapis saling melengkapi:
//  (1) meta viewport `maximum-scale=1, user-scalable=no` di index.html — Android patuh;
//  (2) CSS `touch-action: pan-x pan-y` global (blok R61 di app.css) — gulir tetap
//      jalan, cubitan & ketuk-dua-kali browser MATI (termasuk iOS Safari 13+);
//  (3) modul ini = sabuk pengaman untuk celah yang tersisa:
//      - `gesturestart`/`gesturechange` Safari (iOS mode browser mengabaikan
//        user-scalable=no demi aksesibilitas — event ini kita blok);
//      - ctrl/cmd + roda mouse desktop (zoom halaman browser).
// Catatan desain: PWA standalone memang sudah tanpa zoom halaman; lapisan ini
// menjaga pengguna yang membuka lewat tab browser. Aksesibilitas zoom TEKS
// (tingkat OS) tidak tersentuh — hanya zoom gestural halaman yang dimatikan.
// Area pengecualian: elemen dengan touch-action sendiri (kamera `.preview`,
// editor `.pe-ov`, media Detail `.dzvp`) tetap diatur aturannya masing-masing.

/** Apakah event wheel adalah zoom (ctrl/cmd ditekan)? Predikat murni (teruji). */
export const isZoomWheel = (e: { ctrlKey: boolean; metaKey: boolean }): boolean => e.ctrlKey || e.metaKey;

const pasangSebelumnya = new WeakSet<Document>();

/**
 * Pasang pemblokir sekali per dokumen (idempoten). Mengembalikan fungsi bongkar
 * (dipakai uji unit; aplikasi nyata memasang sekali di main.tsx tanpa membongkar).
 */
export function installNativeFeel(doc: Document = (typeof document !== 'undefined' ? document : undefined as unknown as Document)): () => void {
  if (!doc || typeof doc.addEventListener !== 'function') return () => { /* lingkungan tanpa DOM (uji helper) */ };
  if (pasangSebelumnya.has(doc)) return () => { /* sudah terpasang — jangan dobel */ };
  pasangSebelumnya.add(doc);
  const blok = (e: Event) => e.preventDefault();
  const blokWheelZoom = (e: WheelEvent) => { if (isZoomWheel(e)) e.preventDefault(); };
  doc.addEventListener('gesturestart', blok, { passive: false });
  doc.addEventListener('gesturechange', blok, { passive: false });
  doc.addEventListener('wheel', blokWheelZoom, { passive: false });
  return () => {
    doc.removeEventListener('gesturestart', blok);
    doc.removeEventListener('gesturechange', blok);
    doc.removeEventListener('wheel', blokWheelZoom);
    pasangSebelumnya.delete(doc);
  };
}
