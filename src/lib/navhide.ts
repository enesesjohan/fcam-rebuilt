// R105 (keluhan staf, 2026-12-02): pil navigasi menutupi kartu Detail
// foto/video/audio yang terbuka. Permintaan: "mending hide sekalian pill-nya;
// nanti saat card detail di-close, pill muncul lagi."
// Solusi: toko kecil (pub-sub) tanpa dependensi — kartu Detail memanggil
// setNavHidden(true) saat terbuka dan false saat tertutup (useEffect mount/
// unmount); BottomNav berlangganan lewat useSyncExternalStore dan tidak
// merender pil selama tersembunyi. Desktop tidak terpengaruh (pil sudah
// display:none di ≥960px lewat CSS).

let hidden = false;
const subs = new Set<() => void>();

/** Sembunyikan (true) atau tampilkan kembali (false) pil navigasi bawah. */
export function setNavHidden(v: boolean): void {
  if (v === hidden) return; // nilai sama — jangan guncang pelanggan
  hidden = v;
  for (const f of subs) f();
}

/** Langganan perubahan; kembalikan fungsi berhenti-langganan. */
export function subscribeNavHidden(f: () => void): () => void {
  subs.add(f);
  return () => { subs.delete(f); };
}

/** Snapshot untuk useSyncExternalStore. */
export function getNavHidden(): boolean {
  return hidden;
}
